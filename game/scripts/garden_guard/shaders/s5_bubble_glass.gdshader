shader_type canvas_item;
render_mode unshaded;

// High-definition jelly-crystal marble. One shared material serves every
// normal bubble; the per-bubble colour arrives through COLOR (the draw tint).
// Edge widths are measured with screen-space derivatives so the outline stays
// roughly one device pixel wide at any window scale.

uniform float gloss : hint_range(0.0, 1.0) = 0.68;
uniform float vividness : hint_range(1.0, 1.5) = 1.14;
uniform float body_light : hint_range(0.5, 1.1) = 0.66;
uniform float body_gain : hint_range(0.1, 0.8) = 0.46;

void fragment() {
	vec4 tint = COLOR;
	float opacity = tint.a;
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float px = max(fwidth(radius), 0.0009);
	float disc = 1.0 - smoothstep(1.0 - px * 1.0, 1.0, radius);

	vec3 base = tint.rgb;
	// Sphere normal, key light from the upper left.
	vec3 normal = vec3(p, sqrt(max(0.0, 1.0 - radius * radius)));
	vec3 key = normalize(vec3(-0.44, -0.54, 0.72));
	float wrap = clamp(0.5 + 0.5 * dot(normal, key), 0.0, 1.0);

	vec3 body = base * (body_light + body_gain * wrap);
	// Contact shade along the lower half, kept inside the hue family.
	body *= mix(1.0, 0.60, smoothstep(-0.10, 0.92, p.y) * 0.95);

	// Thin inner glass rim: lightens the colour, never greys it.
	float inner = smoothstep(1.0 - px * 3.0, 1.0 - px * 1.8, radius);
	body = mix(body, base * 1.26 + vec3(0.03), inner * 0.36);

	// Main highlight: a hard-centred, tilted ellipse over the upper left.
	vec2 hq = p - vec2(-0.35, -0.39);
	float cs = cos(-0.58);
	float sn = sin(-0.58);
	hq = mat2(vec2(cs, -sn), vec2(sn, cs)) * hq;
	float hd = length(hq / vec2(0.172, 0.100));
	float hl = 1.0 - smoothstep(0.80, 0.99, hd);
	float core = 1.0 - smoothstep(0.12, 0.78, hd);
	// A wide, very soft halo around the highlight: reads as a curved
	// reflection instead of a sticker, and stays under the hard core.
	float halo = 1.0 - smoothstep(0.75, 1.85, hd);
	body = mix(body, vec3(1.0, 0.985, 0.95), halo * 0.13 * gloss);

	// Two small secondary glints, clearly weaker than the main highlight.
	float glint_a = 1.0 - smoothstep(0.034, 0.082, length(p - vec2(0.42, 0.12)));
	float glint_b = 1.0 - smoothstep(0.020, 0.050, length(p - vec2(-0.50, 0.24)));

	// Short bounce arc hugging the lower rim, shifted off-centre so it reads as
	// a reflection from the surface below rather than a row of smiling mouths.
	float arc = smoothstep(0.648, 0.706, radius) * (1.0 - smoothstep(0.792, 0.846, radius));
	arc *= (1.0 - smoothstep(0.10, 0.48, abs(p.x - 0.13))) * smoothstep(0.16, 0.42, p.y);

	body = mix(body, vec3(1.0, 0.985, 0.95), hl * (0.80 + 0.16 * core) * gloss);
	body = mix(body, vec3(1.0), (glint_a * 0.62 + glint_b * 0.44) * gloss);
	body = mix(body, mix(base, vec3(1.0), 0.46), arc * 0.58);

	// Outline: a darkened copy of the hue, about one pixel wide.
	float outline = smoothstep(1.0 - px * 2.35, 1.0 - px * 1.05, radius);
	body = mix(body, base * 0.46 + vec3(0.012), outline * 0.94);

	// Keep the palette vivid after all the light mixing.
	float luma = dot(body, vec3(0.299, 0.587, 0.114));
	body = mix(vec3(luma), body, vividness);

	COLOR = vec4(clamp(body, 0.0, 1.0), disc * opacity);
}
