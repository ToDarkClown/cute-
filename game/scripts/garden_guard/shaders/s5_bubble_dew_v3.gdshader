shader_type canvas_item;
render_mode unshaded;

// Garden Bubble Shooter V3 · 暖润琉璃露珠 (Sunlit Blown-Glass Dewdrop Orbs)
// Single GPU MultiMeshInstance2D pass serving all 6 normal colors + bomb / rainbow / gold.
// Per-instance attributes:
//   COLOR           = vec4(base_rgb, opacity)
//   INSTANCE_CUSTOM = vec4(kind_0_to_8, sym_mode_0_or_1, dim_0_to_1, gold_flag_0_or_1)
//     kind 0..5 = normal bubble color & garden glass motif
//     kind 6    = glossy cast-iron garden bomb with brass fuse collar & glowing spark
//     kind 7    = opalescent crystal prism rainbow orb with 4-point star gem
//     kind 8    = 3D honey-gold crystal orb enclosing sculpted sprout coin

uniform float u_time = 0.0;
varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h);
}

float glyph_sdf(vec2 gp, int id, float sc) {
	vec2 q = gp / sc;
	float r = length(q);
	if (id == 0) {
		// Radish / berry ring + core
		return min(abs(r - 0.30) - 0.048, r - 0.12) * sc;
	} else if (id == 1) {
		// Three-leaf garden clover
		float d = 1.0;
		for (int i = 0; i < 3; i++) {
			float a = -1.5707963 + float(i) * 2.0943951;
			d = min(d, length(q - vec2(cos(a), sin(a)) * 0.175) - 0.16);
		}
		return d * sc;
	} else if (id == 2) {
		// Crystal water diamond
		return ((abs(q.x) * 1.16 + abs(q.y) * 0.92) - 0.37) * sc;
	} else if (id == 3) {
		// Crescent wisteria moon
		float outer_c = length(q - vec2(-0.04, 0.0)) - 0.31;
		float inner_c = length(q - vec2(0.11, -0.05)) - 0.26;
		return max(outer_c, -inner_c) * sc;
	} else if (id == 4) {
		// Four-petal blossom star
		vec2 aq = max(abs(q), vec2(0.0001));
		return ((pow(aq.x, 0.62) + pow(aq.y, 0.62) - 0.56) * 0.45) * sc;
	}
	// Citrus triad
	float d = 1.0;
	for (int i = 0; i < 3; i++) {
		float a = -1.5707963 + float(i) * 2.0943951;
		d = min(d, length(q - vec2(cos(a), sin(a)) * 0.205) - 0.115);
	}
	return d * sc;
}

void fragment() {
	vec4 tint = COLOR;
	float opacity = tint.a;
	// Quad is scaled by radius * 2.16 so r = 1.0 is exact bubble radius and bomb fuse fits cleanly.
	vec2 p = (UV * 2.0 - 1.0) * 1.08;
	float r = length(p);
	float px = max(fwidth(r), 0.004);
	float disc = 1.0 - smoothstep(1.0 - px * 1.3, 1.0, r);

	int kind = int(floor(v_custom.x + 0.5));
	float bold_sym = v_custom.y;
	float dim = clamp(v_custom.z, 0.0, 1.0);
	float is_gold_mark = v_custom.w;

	// Bomb fuse & spark live slightly outside r = 1.0 in the upper-right corner.
	if (kind != 6 && disc <= 0.001) {
		discard;
	}

	float nz = sqrt(max(0.0, 1.0 - min(r * r, 1.0)));
	vec3 key_dir = normalize(vec3(-0.43, -0.51, 0.74));
	float ndl = dot(vec3(p, nz), key_dir);
	vec3 body = vec3(0.0);
	float out_alpha = disc;

	if (kind == 6) {
		// Glossy 3D cast-iron garden bomb with brass fuse collar & glowing ember spark
		float wrap = clamp(0.34 + 0.66 * ndl, 0.0, 1.0);
		vec3 iron = vec3(0.23, 0.26, 0.32);
		body = iron * (0.42 + 0.92 * wrap);
		float rim_l = smoothstep(0.55, 0.94, r) * smoothstep(0.10, 0.80, p.y * 0.7 + p.x * 0.5);
		body += vec3(0.42, 0.30, 0.20) * rim_l * 0.50;

		float pulse = 0.84 + 0.16 * sin(u_time * 7.2);
		float core_r = length(p - vec2(0.03, 0.05));
		float ember = (1.0 - smoothstep(0.12, 0.42, core_r)) * pulse;
		float ring = 1.0 - smoothstep(0.02, 0.058, abs(core_r - 0.33));
		body += vec3(1.0, 0.46, 0.12) * ember * 0.68;
		body = mix(body, vec3(1.0, 0.85, 0.44), ring * 0.80);

		vec2 hq = p - vec2(-0.34, -0.36);
		float cs = cos(-0.62);
		float sn = sin(-0.62);
		hq = mat2(vec2(cs, -sn), vec2(sn, cs)) * hq;
		float hd = length(hq / vec2(0.27, 0.15));
		float spec = (1.0 - smoothstep(0.62, 1.0, hd)) * 0.76;
		float glint = 1.0 - smoothstep(0.03, 0.085, length(p - vec2(-0.42, -0.44)));
		body = mix(body, vec3(0.96, 0.98, 1.0), spec);
		body = mix(body, vec3(1.0), glint * 0.85);

		float rim_e = smoothstep(1.0 - px * 2.8, 1.0 - px * 0.75, r);
		body = mix(body, vec3(0.07, 0.08, 0.11), rim_e * 0.92);

		// Sculpted brass fuse cap + curved fuse + glowing ember star at upper-right
		vec2 fp = p - vec2(0.56, -0.58);
		float fcs = cos(-0.7854);
		float fsn = sin(-0.7854);
		vec2 rfp = mat2(vec2(fcs, -fsn), vec2(fsn, fcs)) * fp;
		float cap_d = max(abs(rfp.x) - 0.15, abs(rfp.y) - 0.10);
		float cap_m = 1.0 - smoothstep(-px, px * 1.2, cap_d);
		float cap_rim = (1.0 - smoothstep(-px, px * 1.4, abs(cap_d) - 0.022)) * (1.0 - step(0.025, cap_d));
		vec3 brass = mix(vec3(0.78, 0.56, 0.24), vec3(0.30, 0.18, 0.08), cap_rim);

		float cord_d = sd_segment(p, vec2(0.64, -0.66), vec2(0.84, -0.82));
		float cord_m = 1.0 - smoothstep(0.032, 0.032 + px * 1.4, cord_d);
		vec2 spark_c = vec2(0.86, -0.82);
		float sp_r = length(p - spark_c);
		float sp_glow = (1.0 - smoothstep(0.05, 0.24 * pulse, sp_r)) * 0.78;
		float sp_mid = 1.0 - smoothstep(0.04, 0.125 * pulse, sp_r);
		float sp_hot = 1.0 - smoothstep(0.015, 0.055, sp_r);

		// Composite brass collar + fuse + glowing spark over bomb body
		vec3 acc_col = body;
		float acc_a = disc;
		float add_cap = cap_m;
		acc_col = mix(acc_col, brass, add_cap);
		acc_a = max(acc_a, add_cap);
		acc_col = mix(acc_col, vec3(1.0, 0.88, 0.60), cord_m);
		acc_a = max(acc_a, cord_m);
		acc_col = mix(acc_col, vec3(1.0, 0.64, 0.20), sp_glow);
		acc_a = max(acc_a, sp_glow * 0.92);
		acc_col = mix(acc_col, vec3(1.0, 0.91, 0.50), sp_mid);
		acc_a = max(acc_a, sp_mid);
		acc_col = mix(acc_col, vec3(1.0, 1.0, 0.96), sp_hot);
		acc_a = max(acc_a, sp_hot);
		body = acc_col;
		out_alpha = acc_a;
		if (out_alpha <= 0.001) {
			discard;
		}
	} else if (kind == 7) {
		// 3D Opalescent Crystal Prism Rainbow Orb
		float wrap = clamp(0.50 + 0.50 * ndl, 0.0, 1.0);
		float ang = atan(p.y, p.x) + r * 0.75 + u_time * 0.85;
		vec3 rainbow = vec3(
			0.58 + 0.38 * cos(ang),
			0.58 + 0.38 * cos(ang + 2.0943951),
			0.58 + 0.38 * cos(ang + 4.1887902)
		);
		float mix_p = 1.0 - smoothstep(0.18, 0.82, r);
		body = mix(rainbow, vec3(1.0, 0.98, 0.94), mix_p * 0.55) * (0.64 + 0.52 * wrap);

		// Crisp 4-point star gem in center
		vec2 aq = max(abs(p), vec2(0.0001));
		float star_d = (pow(aq.x, 0.58) + pow(aq.y, 0.58) - 0.54) * 0.45;
		vec2 aqs = max(abs(p - vec2(0.03, 0.03)), vec2(0.0001));
		float star_sh = (pow(aqs.x, 0.58) + pow(aqs.y, 0.58) - 0.54) * 0.45;
		body *= mix(1.0, 0.70, 1.0 - smoothstep(-0.02, 0.05, star_sh));
		float star = 1.0 - smoothstep(-0.02, 0.032, star_d);
		body = mix(body, vec3(1.0, 0.995, 0.96), star * 0.92);

		vec2 hq = p - vec2(-0.34, -0.37);
		float cs = cos(-0.60);
		float sn = sin(-0.60);
		hq = mat2(vec2(cs, -sn), vec2(sn, cs)) * hq;
		float hd = length(hq / vec2(0.26, 0.14));
		body = mix(body, vec3(1.0), (1.0 - smoothstep(0.64, 1.0, hd)) * 0.80);

		float rim_e = smoothstep(1.0 - px * 2.8, 1.0 - px * 0.75, r);
		body = mix(body, rainbow * 0.42 + vec3(0.12, 0.10, 0.14), rim_e * 0.90);
	} else if (kind == 8) {
		// 3D Golden Honey-Crystal Sprout Coin Orb
		float wrap = clamp(0.42 + 0.58 * ndl, 0.0, 1.0);
		vec3 gold_base = vec3(0.96, 0.71, 0.16);
		body = gold_base * (0.45 + 0.75 * wrap);
		float shade = smoothstep(-0.10, 0.92, p.y * 0.80 + p.x * 0.34);
		body *= (1.0 - 0.38 * shade);
		float caustic = smoothstep(0.32, 0.88, r) * smoothstep(-0.04, 0.75, p.y * 0.80 + p.x * 0.45);
		float caustic_arc = smoothstep(0.62, 0.76, r) * (1.0 - smoothstep(0.85, 0.95, r)) * smoothstep(0.14, 0.68, p.y * 0.82 + p.x * 0.42);
		body += vec3(0.52, 0.40, 0.12) * caustic * 0.45;
		body += vec3(0.78, 0.70, 0.34) * caustic_arc * 0.55;

		float coin_ring = 1.0 - smoothstep(0.02, 0.052, abs(r - 0.55));
		float coin_hi = 1.0 - smoothstep(0.02, 0.052, abs(length(p + vec2(0.025, 0.025)) - 0.55));
		body = mix(body, vec3(1.0, 0.94, 0.64), coin_hi * 0.35);
		body = mix(body, vec3(0.52, 0.30, 0.06), coin_ring * 0.72);

		// Sculpted garden sprout relief
		float stem_d = sd_segment(p, vec2(0.0, 0.30), vec2(0.0, -0.18)) - 0.038;
		float leaf_l = length((p - vec2(-0.15, -0.15)) / vec2(0.16, 0.11)) - 1.0;
		float leaf_r = length((p - vec2(0.16, -0.22)) / vec2(0.17, 0.11)) - 1.0;
		float spr_m = 1.0 - smoothstep(-0.02, 0.03, min(stem_d, min(leaf_l, leaf_r) * 0.12));
		body = mix(body, vec3(0.46, 0.26, 0.05), spr_m * 0.88);

		vec2 hq = p - vec2(-0.35, -0.38);
		float cs = cos(-0.60);
		float sn = sin(-0.60);
		hq = mat2(vec2(cs, -sn), vec2(sn, cs)) * hq;
		float hd = length(hq / vec2(0.25, 0.135));
		body = mix(body, vec3(1.0, 0.99, 0.92), (1.0 - smoothstep(0.64, 1.0, hd)) * 0.80);
		float glint_a = 1.0 - smoothstep(0.032, 0.088, length(p - vec2(-0.44, -0.45)));
		body = mix(body, vec3(1.0), glint_a * 0.85);

		float rim_e = smoothstep(1.0 - px * 2.9, 1.0 - px * 0.75, r);
		body = mix(body, vec3(0.40, 0.23, 0.05), rim_e * 0.92);
	} else {
		// 暖润琉璃露珠 — Sunlit translucent blown-glass / jelly sphere
		float wrap = clamp(0.45 + 0.55 * ndl, 0.0, 1.0);
		vec3 base = tint.rgb;

		body = base * (0.48 + 0.68 * wrap);
		float shade = smoothstep(-0.10, 0.92, p.y * 0.80 + p.x * 0.34);
		body *= (1.0 - 0.38 * shade);

		// Luminous inner translucent core
		float core = 1.0 - smoothstep(0.0, 0.72, length(p + vec2(0.13, 0.15)));
		body += (base * 0.30 + vec3(0.19, 0.18, 0.15)) * core * 0.36;

		// Lower-right subsurface caustic refraction bounce
		float caustic = smoothstep(0.28, 0.86, r) * smoothstep(-0.05, 0.75, p.y * 0.78 + p.x * 0.50);
		float caustic_arc = smoothstep(0.61, 0.75, r) * (1.0 - smoothstep(0.84, 0.95, r)) * smoothstep(0.14, 0.68, p.y * 0.82 + p.x * 0.42);
		body += (base * 0.52 + vec3(0.36, 0.34, 0.24)) * caustic * 0.43;
		body += (base * 0.40 + vec3(0.60, 0.58, 0.49)) * caustic_arc * 0.54;

		// Thin luminous glass Fresnel rim
		float fresnel = smoothstep(0.73, 0.94, r) * (1.0 - smoothstep(0.94, 1.0, r));
		body += (base * 0.38 + vec3(0.42, 0.42, 0.38)) * fresnel * 0.42;

		// Inner glass emblem: delicate frosted watermark normally, crisp ivory seal when Symbols ON
		if (bold_sym > 0.5) {
			float sym_d = glyph_sdf(p, kind, 0.96);
			float ring_d = abs(r - 0.54) - 0.028;
			float carved = min(sym_d, ring_d);
			float sh_d = min(glyph_sdf(p - vec2(0.03, 0.03), kind, 0.96), abs(length(p - vec2(0.03, 0.03)) - 0.54) - 0.028);
			body *= (1.0 - 0.46 * (1.0 - smoothstep(-0.02, 0.05, sh_d)));
			float inlay = 1.0 - smoothstep(-0.018, 0.034, carved);
			body = mix(body, vec3(1.0, 0.98, 0.90), inlay * 0.90);
		} else if (is_gold_mark < 0.5) {
			float sym_d = glyph_sdf(p, kind, 0.80);
			float sh_d = glyph_sdf(p - vec2(0.022, 0.022), kind, 0.80);
			body *= (1.0 - 0.14 * (1.0 - smoothstep(-0.018, 0.046, sh_d)));
			float inlay = 1.0 - smoothstep(-0.018, 0.044, sym_d);
			body = mix(body, vec3(1.0, 0.99, 0.94), inlay * 0.22);
		}

		// Curved skylight highlight + soft halo + twin pinpoint dewdrop glints
		vec2 hq = p - vec2(-0.35, -0.38);
		float cs = cos(-0.60);
		float sn = sin(-0.60);
		hq = mat2(vec2(cs, -sn), vec2(sn, cs)) * hq;
		float hd = length(hq / vec2(0.25, 0.135));
		float spec = (1.0 - smoothstep(0.64, 1.0, hd)) * (0.72 + 0.26 * (1.0 - smoothstep(0.10, 0.60, hd)));
		float halo = (1.0 - smoothstep(0.66, 1.86, hd)) * 0.18;
		float glint_a = 1.0 - smoothstep(0.034, 0.090, length(p - vec2(-0.44, -0.45)));
		float glint_b = 1.0 - smoothstep(0.025, 0.072, length(p - vec2(0.40, 0.26)));

		vec3 w_sun = vec3(1.0, 0.995, 0.96);
		body = mix(body, w_sun, halo);
		body = mix(body, w_sun, spec);
		body = mix(body, vec3(1.0), clamp(glint_a * 0.88 + glint_b * 0.42, 0.0, 1.0));

		// Gold-marked normal bubble gets a warm shimmering golden rim inside the glass contour
		if (is_gold_mark > 0.5) {
			float shimmer = 0.72 + 0.28 * sin(u_time * 5.8);
			float g_ring = smoothstep(0.76, 0.88, r) * (1.0 - smoothstep(0.92, 0.98, r));
			body = mix(body, vec3(1.0, 0.89, 0.46), g_ring * 0.82 * shimmer);
		}

		// Hue-matched crisp thin glass contour (clean separation over pale pond)
		float rim_e = smoothstep(1.0 - px * 2.9, 1.0 - px * 0.75, r);
		vec3 rim_col = base * 0.32 + vec3(0.04);
		body = mix(body, rim_col, rim_e * 0.92);

		float luma = dot(body, vec3(0.299, 0.587, 0.114));
		body = mix(vec3(luma), body, 1.15);
	}

	if (dim > 0.001) {
		float luma = dot(body, vec3(0.299, 0.587, 0.114));
		body = mix(body, vec3(luma, luma, luma * 0.97), dim);
	}

	COLOR = vec4(clamp(body, 0.0, 1.0), out_alpha * opacity);
}
