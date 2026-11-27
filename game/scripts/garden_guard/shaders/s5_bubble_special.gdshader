shader_type canvas_item;
render_mode unshaded;

// Shared material for the three prize bubbles. `kind` selects the body recipe;
// 0 = bomb (dark metal), 1 = rainbow (hard colour segments), 2 = gold.
// Every branch keeps a dark outline and a single upper-left highlight so the
// bubble still reads as a marble at 28 pixels across.

uniform int kind = 0;
uniform float gloss : hint_range(0.0, 1.0) = 0.66;

vec3 hue(float h) {
	vec3 k = clamp(abs(fract(h + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	return k;
}

void fragment() {
	vec4 tint = COLOR;
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float px = max(fwidth(radius), 0.0009);
	float disc = 1.0 - smoothstep(1.0 - px * 1.0, 1.0, radius);

	vec3 normal = vec3(p, sqrt(max(0.0, 1.0 - radius * radius)));
	vec3 key = normalize(vec3(-0.44, -0.54, 0.72));
	float wrap = clamp(0.5 + 0.5 * dot(normal, key), 0.0, 1.0);

	vec3 base = tint.rgb;
	vec3 body;
	if (kind == 1) {
		// Six hard wedges: colour separation survives every window scale.
		float turn = atan(p.y, p.x) / 6.2831853 + 0.5;
		float sector = floor(turn * 6.0);
		base = mix(hue(sector / 6.0 + 0.01), vec3(1.0), 0.04);
		body = base * (0.70 + 0.46 * wrap);
		// Thin seams between the wedges keep the segments legible.
		float seam = 0.5 - abs(fract(turn * 6.0) - 0.5);
		body *= mix(0.62, 1.0, smoothstep(0.008, 0.045, seam));
		body *= mix(1.0, 0.70, smoothstep(-0.10, 0.92, p.y) * 0.9);
	} else if (kind == 2) {
		base = vec3(0.972, 0.740, 0.262);
		body = base * (0.74 + 0.44 * wrap);
		body *= mix(1.0, 0.70, smoothstep(-0.10, 0.92, p.y) * 0.9);
		// Gold bounce along the lower rim, never across the coin face.
		float ring = smoothstep(0.62, 0.73, radius) * (1.0 - smoothstep(0.83, 0.90, radius));
		ring *= smoothstep(0.10, 0.45, p.y);
		body = mix(body, vec3(1.0, 0.90, 0.52), ring * 0.75);
	} else {
		base = vec3(0.216, 0.243, 0.290);
		body = base * (0.86 + 0.90 * wrap);
		body *= mix(1.0, 0.62, smoothstep(-0.10, 0.95, p.y) * 0.9);
		// Metal sheen band across the sphere.
		float sheen = smoothstep(0.30, 0.02, abs(p.y + 0.34 + p.x * 0.28));
		body = mix(body, vec3(0.72, 0.78, 0.86), sheen * 0.30);
		// Brushed metal streaks, no band across the middle where the icon sits.
		float streak = sin(p.x * 26.0 + p.y * 34.0) * 0.5 + 0.5;
		streak *= smoothstep(0.30, 0.95, radius) * (1.0 - smoothstep(0.86, 1.0, radius));
		body = mix(body, body * 1.35 + vec3(0.03), streak * 0.10);
	}

	// Inner rim light.
	float inner = smoothstep(1.0 - px * 3.0, 1.0 - px * 1.8, radius);
	body = mix(body, base * 1.22 + vec3(0.03), inner * 0.26);

	// One shared highlight keeps all prize bubbles in the same light.
	vec2 hq = p - vec2(-0.35, -0.39);
	float cs = cos(-0.58);
	float sn = sin(-0.58);
	hq = mat2(vec2(cs, -sn), vec2(sn, cs)) * hq;
	float hd = length(hq / vec2(0.168, 0.096));
	float hl = 1.0 - smoothstep(0.80, 0.99, hd);
	body = mix(body, vec3(1.0), hl * gloss);
	body = mix(body, vec3(1.0), (1.0 - smoothstep(0.032, 0.070, length(p - vec2(0.44, 0.10)))) * 0.42 * gloss);

	float outline = smoothstep(1.0 - px * 2.35, 1.0 - px * 1.05, radius);
	body = mix(body, base * 0.40 + vec3(0.01), outline * 0.95);

	COLOR = vec4(clamp(body, 0.0, 1.0), disc * tint.a);
}
