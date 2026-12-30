shader_type canvas_item;
render_mode unshaded;

// Direction C (古园青苔石雕) chiseled stone-and-antique-gold curved trench shader.
// Applied to an exact arc-length ArrayMesh ribbon built from Track.points:
//   UV.x    = arc-length distance s in logical pixels (zero stretching on curves!)
//   UV.y    = cross-section v in [0.0, 1.0] spanning [-HALF_W, +HALF_W]
//   COLOR.r = world-space cross-normal.x * 0.5 + 0.5
//   COLOR.g = world-space cross-normal.y * 0.5 + 0.5
//   COLOR.b = normalized track progress s / total_length
//   COLOR.a = 1.0

uniform sampler2D stone_tex : repeat_enable, filter_linear_mipmap;
uniform float u_time = 0.0;
uniform float u_danger = 0.0;
uniform float u_length = 800.0;
uniform float u_half_w = 24.0;
uniform float u_reduced = 0.0;

uniform vec3 u_curb_tint = vec3(0.56, 0.62, 0.54);
uniform vec3 u_moss_tint = vec3(0.28, 0.48, 0.22);
uniform vec3 u_floor_tint = vec3(0.16, 0.21, 0.18);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h);
}

void fragment() {
	float s = UV.x;
	float v = UV.y;
	float u = (v - 0.5) * 2.0 * u_half_w; // [-24, +24] logical px from track centerline
	float d = abs(u);
	float side = sign(u);
	float px = max(fwidth(d), 0.22);

	// Reconstruct world-space cross-section normal (pointing from centerline toward +u)
	vec2 wn = normalize(COLOR.rg * 2.0 - 1.0);
	vec2 sun2d = normalize(vec2(-0.62, -0.78));
	// Directional sun catch along cross-section wall (+1 = directly facing upper-left sun)
	float sun_side = dot(wn * side, sun2d);

	// Seamless hand-painted stone mineral texture sampled in exact arc-length coordinates
	vec2 stone_uv = vec2(s / 128.0, (u + 32.0) / 128.0);
	vec3 tex_a = texture(stone_tex, stone_uv).rgb;
	vec3 tex_b = texture(stone_tex, stone_uv * 2.15 + vec2(0.37, 0.61)).rgb;
	float grain = dot(tex_a, vec3(0.299, 0.587, 0.114)) * 0.72 + dot(tex_b, vec3(0.299, 0.587, 0.114)) * 0.28;
	float detail = clamp((grain - 0.5) * 1.35 + 1.0, 0.68, 1.32);

	// End caps fade cleanly over 2px inside portal hoods
	float end_fade = smoothstep(0.0, 2.0, s) * smoothstep(0.0, 2.0, u_length - s);

	vec3 col = vec3(0.0);
	float alpha = end_fade;

	// ---- Region 1: Tight ground contact shadow just outside stone curb (d > 21.0) ----
	if (d > 21.0) {
		float sh_t = clamp((d - 21.0) / 3.0, 0.0, 1.0);
		float sh_a = pow(1.0 - sh_t, 2.4) * 0.42 * end_fade;
		// Slight directional bias: deeper shadow on lower-right side
		sh_a *= mix(0.75, 1.25, clamp(-sun_side * 0.5 + 0.5, 0.0, 1.0));
		col = vec3(0.02, 0.04, 0.03);
		alpha = sh_a;
	}
	// ---- Region 2: Chiseled mossy stone masonry curb (16.4 <= d <= 21.0) ----
	else if (d >= 16.4) {
		float curb_t = (d - 16.4) / 4.6; // 0 = inner gold lip, 1 = outer stone edge

		// Staggered stone masonry blocks along arc-length s (26px per carved block)
		float block_len = 26.0;
		float s_off = s + (side > 0.0 ? 13.0 : 0.0);
		float block_id = floor(s_off / block_len);
		float block_u = fract(s_off / block_len) * block_len;
		float block_tone = mix(0.89, 1.11, hash12(vec2(block_id, side + 2.0)));

		// Distance to nearest block mortar joint
		float joint_d = min(block_u, block_len - block_u);
		float mortar = 1.0 - smoothstep(0.45, 1.25, joint_d);
		// Subtle sunlit bevel highlight right beside each mortar crack
		float joint_hi = (1.0 - smoothstep(1.0, 2.4, block_u)) * 0.16;

		// Outer & inner chiseled bevel profile across curb thickness
		float crown = sin(curb_t * 3.1415926);
		float bevel_slope = (curb_t - 0.5) * 2.0; // -1 inner edge, +1 outer edge
		float light_mod = 0.78 + 0.24 * crown + bevel_slope * sun_side * 0.18 + joint_hi;

		col = u_curb_tint * detail * block_tone * light_mod;
		// Dark carved mortar seam
		col = mix(col, u_curb_tint * 0.26, mortar * 0.78);

		// Organic creeping moss tucked near mortar seams & outer stone lip (textured, never circles!)
		float moss_noise = dot(tex_b, vec3(0.25, 0.65, 0.10));
		float moss_seed = hash12(vec2(block_id * 1.7, side * 3.1 + 7.0));
		float moss_zone = (mortar * 0.75 + smoothstep(0.55, 0.98, curb_t) * 0.55) * step(0.44, moss_seed);
		float moss_mask = smoothstep(0.36, 0.68, moss_zone * (0.6 + moss_noise * 0.95));
		vec3 moss_col = u_moss_tint * (0.78 + 0.44 * moss_noise);
		col = mix(col, moss_col, clamp(moss_mask * 0.85, 0.0, 0.85));

		// Razor-sharp chiseled outer edge outline + bright sunlit catch bevel
		float outer_dark = smoothstep(20.1, 20.95, d);
		float outer_spec = (1.0 - smoothstep(0.0, 1.1, abs(d - 19.8))) * clamp(sun_side, 0.0, 1.0);
		col = mix(col, col * 1.28 + vec3(0.06, 0.07, 0.05), outer_spec * 0.45);
		col = mix(col, vec3(0.07, 0.10, 0.08), outer_dark * 0.82);

		// Crisp anti-aliased outer edge transition
		alpha *= 1.0 - smoothstep(21.0 - px, 21.0, d);
	}
	// ---- Region 3: Brushed antique-gold carved inner molding (14.8 <= d < 16.4) ----
	else if (d >= 14.8) {
		float gt = (d - 14.8) / 1.6; // 0 = trench edge, 1 = curb edge
		float ridge = sin(gt * 3.1415926);
		float metallic = 0.72 + 0.36 * ridge + sun_side * 0.18 + (detail - 1.0) * 0.32;
		vec3 gold_dark = vec3(0.44, 0.31, 0.12);
		vec3 gold_mid = vec3(0.76, 0.59, 0.29);
		vec3 gold_hi = vec3(0.96, 0.86, 0.56);
		col = mix(gold_dark, gold_mid, clamp(metallic, 0.0, 1.0));
		col = mix(col, gold_hi, smoothstep(0.78, 1.12, metallic) * 0.65);
		// Fine dark seam on both sides of the gold inlay strip
		float seam = 1.0 - smoothstep(0.0, 0.28, min(gt, 1.0 - gt));
		col = mix(col, vec3(0.08, 0.09, 0.07), seam * 0.62);
	}
	// ---- Region 4: Deep concave 3D carved stone trench floor (d < 14.8) ----
	else {
		// Smooth concave hemisphere trough normal (walls tilt inward toward centerline)
		float norm_u = u / 14.8; // [-1, +1]
		float wall_curve = norm_u * norm_u;
		// Concave wall faces INWARD (-side * wn):
		// Upper-left wall casts deep recessed shadow; lower-right wall catches soft grazing sun!
		float concave_sun = dot(-wn * norm_u, sun2d);
		float wall_ao = mix(1.0, 0.42, smoothstep(0.55, 1.0, abs(norm_u)));
		float trough_light = (0.76 + 0.32 * concave_sun * smoothstep(0.15, 0.95, abs(norm_u))) * wall_ao;

		// Subtle recessed wall shadow cast from the upper-left stone lip onto the floor
		float cast_sh = smoothstep(0.25, 0.95, dot(wn * norm_u, sun2d));
		trough_light *= mix(1.0, 0.58, cast_sh * 0.72);

		// Fine stone floor texture + subtle smooth-worn center marble path
		float center_worn = 1.0 - smoothstep(2.0, 9.5, d);
		col = u_floor_tint * mix(detail, 0.96 + (detail - 1.0) * 0.45, center_worn) * trough_light;
		// Subtle warm-tinted worn center stone sheen + tiny carved center guide groove
		col += u_floor_tint * 0.14 * center_worn;
		float center_groove = 1.0 - smoothstep(0.6, 1.8, d);
		col *= mix(1.0, 0.74, center_groove * 0.55);

		// Subtle carved slab seams across the trench floor every 32px
		float floor_joint = min(fract(s / 32.0), 1.0 - fract(s / 32.0)) * 32.0;
		float fj_mask = 1.0 - smoothstep(0.35, 1.15, floor_joint);
		col *= mix(1.0, 0.74, fj_mask * 0.5);

		// Engraved glowing ancient chevron runes along the final 280px of the stone trench
		float dist_to_end = u_length - s;
		if (dist_to_end > 14.0 && dist_to_end < 284.0) {
			float cell_len = 24.0;
			float cell_idx = floor(s / cell_len);
			vec2 rp = vec2(fract(s / cell_len) * cell_len - cell_len * 0.5, u);
			// Chevron pointing forward (+x in s)
			float cd = min(
				sd_segment(rp, vec2(-3.2, -4.4), vec2(2.6, 0.0)),
				sd_segment(rp, vec2(-3.2, 4.4), vec2(2.6, 0.0))
			);
			float rune_carve = 1.0 - smoothstep(0.85, 1.65, cd);
			float rune_core = 1.0 - smoothstep(0.45, 1.15, cd);
			float rune_glow = 1.0 - smoothstep(0.8, 4.6, cd);

			float heat = smoothstep(0.50, 1.0, u_danger);
			float phase = u_reduced > 0.5 ? 0.75 : (0.5 + 0.5 * sin(u_time * 9.0 - cell_idx * 0.72));
			float end_fade_r = smoothstep(284.0, 240.0, dist_to_end);

			// Carved dark groove under rune
			col *= mix(1.0, 0.52, rune_carve * 0.75 * end_fade_r);
			// Serene carved jade-gold glow when calm -> fiery molten amber-crimson wave under danger
			vec3 calm_col = vec3(0.58, 0.72, 0.52);
			vec3 warn_col = vec3(1.0, 0.42, 0.16);
			vec3 rune_col = mix(calm_col, warn_col, heat);
			float energy = (0.22 + heat * (0.42 + 0.48 * phase)) * end_fade_r;
			col += rune_col * rune_core * energy * 1.15;
			col += warn_col * rune_glow * heat * phase * 0.28 * end_fade_r;
		}
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), alpha);
}
