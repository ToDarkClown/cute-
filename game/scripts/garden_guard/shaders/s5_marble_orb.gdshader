shader_type canvas_item;
render_mode unshaded;

// Direction C (古园青苔石雕) 3D spherical-rolling relic enamel marble shader.
// Per-instance data via MultiMeshInstance2D:
//   COLOR           = vec4(base_rgb, alpha)
//   INSTANCE_CUSTOM = vec4(roll_rad, tangent_angle_rad, glyph_id_0_to_6, special_plus_freeze)
//     glyph_id: 0..5 = red/blue/green/yellow/purple/orange carved gold-inlay glyph, 6 = wild rainbow
//     special_plus_freeze: floor(w) = special (0 none, 1 bomb, 2 freeze, 3 retro),
//                          fract(w) / 0.9 = global freeze frost shell alpha (0..1)

uniform float u_time = 0.0;
varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h);
}

float glyph_sdf(vec2 gp, int id) {
	if (id == 0) {
		// Concentric solar seal (red)
		float ring = abs(length(gp) - 0.30) - 0.048;
		float dot_c = length(gp) - 0.115;
		return min(ring, dot_c);
	} else if (id == 1) {
		// Carved diamond lozenge (blue)
		float d = (abs(gp.x) * 1.15 + abs(gp.y) * 0.95) - 0.36;
		return d;
	} else if (id == 2) {
		// Three-leaf clover trefoil (green)
		float d = 1.0;
		for (int i = 0; i < 3; i++) {
			float ang = -1.5707963 + float(i) * 2.0943951;
			vec2 c = vec2(cos(ang), sin(ang)) * 0.165;
			d = min(d, length(gp - c) - 0.155);
		}
		return d;
	} else if (id == 3) {
		// Four-pointed radiant star (yellow)
		vec2 q = abs(gp);
		float s = pow(max(q.x, 0.0001), 0.62) + pow(max(q.y, 0.0001), 0.62) - 0.56;
		return s * 0.45;
	} else if (id == 4) {
		// Crescent moon (purple)
		float outer_c = length(gp - vec2(-0.04, 0.0)) - 0.30;
		float inner_c = length(gp - vec2(0.11, -0.05)) - 0.255;
		return max(outer_c, -inner_c);
	} else {
		// Triple seed triad (orange)
		float d = 1.0;
		for (int i = 0; i < 3; i++) {
			float ang = -1.5707963 + float(i) * 2.0943951;
			vec2 c = vec2(cos(ang), sin(ang)) * 0.205;
			d = min(d, length(gp - c) - 0.115);
		}
		return d;
	}
}

void fragment() {
	vec4 tint = COLOR;
	float opacity = tint.a;
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float px = max(fwidth(r), 0.002);
	float disc = 1.0 - smoothstep(1.0 - px * 1.15, 1.0, r);
	if (disc <= 0.001) {
		discard;
	}

	float roll = v_custom.x;
	float tang_ang = v_custom.y;
	int glyph_id = int(floor(v_custom.z + 0.5));
	int special = int(floor(v_custom.w + 0.001));
	float freeze_a = clamp((v_custom.w - floor(v_custom.w + 0.001)) / 0.9, 0.0, 1.0);

	// 3D hemisphere normal (+z toward viewer, +y downward in 2D screen space)
	vec3 N = vec3(p, sqrt(max(0.0, 1.0 - r * r)));

	// Track-aligned orthonormal frame (T = travel direction, B = across track)
	vec2 T = vec2(cos(tang_ang), sin(tang_ang));
	vec2 B = vec2(-T.y, T.x);
	float nt = dot(p, T);
	float nb = dot(p, B);
	float nz = N.z;

	// True 3D spherical rotation rolling forward along +T
	float cr = cos(roll);
	float sr = sin(roll);
	float rt = nt * cr - nz * sr;
	float rz = nt * sr + nz * cr;
	float rb = nb;

	// Global fixed sunlight from upper-left
	vec3 key_dir = normalize(vec3(-0.42, -0.50, 0.76));
	float ndl = clamp(dot(N, key_dir), 0.0, 1.0);
	float wrap = clamp(0.42 + 0.58 * dot(N, key_dir), 0.0, 1.0);

	// Base material: wild rainbow dewdrop vs polished relic enamel gem
	vec3 base = tint.rgb;
	vec3 body;
	if (glyph_id >= 6) {
		float h = fract(u_time * 0.42 + atan(rb, rt) * 0.15915 + rz * 0.28);
		base = hsv2rgb(vec3(h, 0.68, 0.98));
		body = base * (0.58 + 0.56 * wrap);
		// Rotating pearl iridescent ring
		float irid_ring = 1.0 - smoothstep(0.04, 0.11, abs(r - 0.64));
		float irid_ang = fract((atan(p.y, p.x) + u_time * 2.4) * 0.15915);
		body = mix(body, vec3(1.0, 0.98, 0.90), irid_ring * smoothstep(0.15, 0.85, irid_ang) * 0.55);
	} else {
		// Subtle 3D rolling enamel/jade marbling so rolling is visible everywhere on the orb
		float vein1 = sin(rt * 6.4 + rb * 4.2 + sin(rz * 5.2) * 1.3) * 0.5 + 0.5;
		float vein2 = cos(rb * 7.8 - rt * 3.6 + rz * 4.4) * 0.5 + 0.5;
		float marble_mod = mix(0.91, 1.11, vein1 * 0.6 + vein2 * 0.4);
		vec3 rich_base = base * marble_mod;

		// Spherical diffuse + deeper shadow falloff at lower-right
		body = rich_base * (0.44 + 0.72 * wrap);
		body *= mix(1.0, 0.56, smoothstep(-0.08, 0.92, p.y * 0.8 + p.x * 0.35));

		// Warm subsurface caustic bounce glow on lower-right curve
		float caustic = smoothstep(0.28, 0.84, r) * smoothstep(-0.1, 0.72, p.y * 0.75 + p.x * 0.55);
		body += (base * 0.55 + vec3(0.22, 0.18, 0.08)) * caustic * 0.36;

		// Carved antique-gold medallion ring + double-coded relic glyph on both poles
		float pole_vis = smoothstep(0.16, 0.42, abs(rz));
		vec2 gp = vec2(rt, rb);
		float g_rad = length(gp);
		float ring_sdf = abs(g_rad - 0.54) - 0.032;
		float sym_sdf = glyph_sdf(gp, glyph_id);
		float carved_sdf = min(ring_sdf, sym_sdf);

		// Subtle recessed carved shadow just off the glyph edge
		float shadow_sdf = min(abs(length(gp - vec2(0.03, 0.03)) - 0.54) - 0.032,
			glyph_sdf(gp - vec2(0.03, 0.03), glyph_id));
		float groove = (1.0 - smoothstep(-0.02, 0.055, shadow_sdf)) * pole_vis;
		body *= mix(1.0, 0.58, groove * 0.55);

		// Equatorial etched gold thread (makes full 360 rolling unmistakably 3D)
		float eq_line = (1.0 - smoothstep(0.022, 0.068, abs(rz))) * (0.45 + 0.55 * sin(atan(rb, rt) * 8.0) * 0.5 + 0.25);
		float inlay_mask = (1.0 - smoothstep(-0.02, 0.038, carved_sdf)) * pole_vis;

		vec3 gold_col = vec3(1.0, 0.88, 0.54) * (0.62 + 0.52 * wrap);
		body = mix(body, gold_col, clamp(inlay_mask * 0.82 + eq_line * 0.26, 0.0, 0.86));
	}

	// Translucent special power overlays (100% preserves base color identity!)
	if (special == 1) {
		// Bomb: pulsing golden-ember relic ring + 4 rotating spark rays
		float pulse = 0.72 + 0.28 * sin(u_time * 7.5);
		float b_ring = 1.0 - smoothstep(0.035, 0.095, abs(r - 0.74));
		float core_dot = 1.0 - smoothstep(0.14, 0.26, r);
		float ray = 0.0;
		for (int k = 0; k < 4; k++) {
			float a = u_time * 2.2 + float(k) * 1.5707963;
			vec2 d = vec2(cos(a), sin(a));
			ray = max(ray, 1.0 - smoothstep(0.028, 0.065, sd_segment(p, d * 0.34, d * 0.66)));
		}
		vec3 ember = vec3(1.0, 0.84, 0.34);
		body = mix(body, ember, clamp((b_ring * 0.88 + ray * 0.82) * pulse, 0.0, 0.92));
		body = mix(body, vec3(1.0, 0.97, 0.78), core_dot * 0.85 * pulse);
	} else if (special == 2) {
		// Freeze: crystalline cyan frost star + icy sheen
		float pulse = 0.76 + 0.24 * sin(u_time * 6.0);
		float f_ring = 1.0 - smoothstep(0.035, 0.095, abs(r - 0.75));
		float star = 0.0;
		for (int k = 0; k < 3; k++) {
			float a = u_time * 0.55 + float(k) * 1.0471975;
			vec2 d = vec2(cos(a), sin(a));
			star = max(star, 1.0 - smoothstep(0.026, 0.062, sd_segment(p, -d * 0.52, d * 0.52)));
		}
		body = mix(body, vec3(0.64, 0.94, 1.0), f_ring * 0.85 * pulse + 0.14);
		body = mix(body, vec3(0.92, 0.99, 1.0), star * 0.88);
	} else if (special == 3) {
		// Retro: luminous lavender-gold rewind chevrons pointing backward (-T)
		float pulse = 0.75 + 0.25 * sin(u_time * 6.8);
		float r_ring = 1.0 - smoothstep(0.035, 0.095, abs(r - 0.75));
		vec2 lp = vec2(dot(p, -T), dot(p, B));
		float chev = 1.0;
		for (int k = 0; k < 2; k++) {
			float off = -0.14 + float(k) * 0.34;
			vec2 tip = vec2(off + 0.16, 0.0);
			chev = min(chev, sd_segment(lp, tip + vec2(-0.24, -0.24), tip));
			chev = min(chev, sd_segment(lp, tip + vec2(-0.24, 0.24), tip));
		}
		float chev_m = 1.0 - smoothstep(0.035, 0.08, chev);
		body = mix(body, vec3(0.84, 0.68, 1.0), r_ring * 0.82 * pulse);
		body = mix(body, vec3(1.0, 0.94, 0.82), chev_m * 0.92);
	}

	// Global freeze overlay shell (all beads glaze over cleanly when freeze is active)
	if (freeze_a > 0.01) {
		float rim_ice = smoothstep(0.62, 0.96, r);
		float sheen = 1.0 - smoothstep(0.08, 0.32, abs(p.x + p.y + 0.18));
		body = mix(body, vec3(0.76, 0.96, 1.0), (rim_ice * 0.62 + sheen * 0.26) * freeze_a);
	}

	// Crisp fixed upper-left enamel/glass specular highlight + soft halo + pinpoint glint
	vec2 hq = p - vec2(-0.34, -0.38);
	float cs = cos(-0.62);
	float sn = sin(-0.62);
	hq = mat2(vec2(cs, -sn), vec2(sn, cs)) * hq;
	float hd = length(hq / vec2(0.24, 0.135));
	float spec = 1.0 - smoothstep(0.68, 1.0, hd);
	float spec_core = 1.0 - smoothstep(0.10, 0.62, hd);
	float halo = 1.0 - smoothstep(0.70, 1.85, hd);
	float glint_pin = 1.0 - smoothstep(0.04, 0.10, length(p - vec2(-0.44, -0.45)));
	float glint_sub = 1.0 - smoothstep(0.03, 0.085, length(p - vec2(0.40, 0.26)));

	body = mix(body, vec3(1.0, 0.985, 0.94), halo * 0.14);
	body = mix(body, vec3(1.0, 0.99, 0.96), spec * (0.58 + 0.26 * spec_core));
	body = mix(body, vec3(1.0), glint_pin * 0.72 + glint_sub * 0.34);

	// Subtle cool-darkened stone-matched outer edge (clean separation, never muddy cartoon outline)
	float rim_edge = smoothstep(1.0 - px * 2.5, 1.0 - px * 0.9, r);
	body = mix(body, base * 0.28 + vec3(0.02, 0.03, 0.025), rim_edge * 0.90);

	// Gentle saturation boost so orbs pop vividly against dark mossy stone courtyard
	float luma = dot(body, vec3(0.299, 0.587, 0.114));
	body = mix(vec3(luma), body, 1.12);

	COLOR = vec4(clamp(body, 0.0, 1.0), disc * opacity);
}
