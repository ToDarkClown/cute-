shader_type canvas_item;
render_mode unshaded, blend_mix;

// Paper and stamped foil share one surface. The portrait and type sit above it.
// Hash carried over from the card foil adapted from Shapita's Card Shop Simulator Kit (MIT).
uniform vec2 card_size = vec2(280.0, 392.0);
uniform int star = 1;
uniform bool gold_revealed = false;
uniform vec4 rim : source_color = vec4(0.53, 0.44, 0.33, 1.0);
uniform vec4 paper : source_color = vec4(0.99, 0.96, 0.90, 1.0);
uniform vec2 tilt_xy = vec2(0.0);
uniform float attention = 0.0;
uniform float time_scale = 1.0;
uniform sampler2D foil_mask : hint_default_white, filter_linear, repeat_disable;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float rounded_distance(vec2 p, vec2 half_size, float radius) {
	vec2 q = abs(p) - half_size + vec2(radius);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

vec3 spectrum(float h) {
	return 0.58 + 0.29 * cos(6.283185 * (h + vec3(0.03, 0.34, 0.65)));
}

void fragment() {
	vec2 p = UV * card_size;
	float edge = -rounded_distance(p - card_size * 0.5, card_size * 0.5, 13.0);
	float opacity = smoothstep(-0.15, 0.8, edge);
	float rank = float(star);
	float t = TIME * time_scale;
	vec3 tint = rim.rgb;
	vec2 field = (p - vec2(140.0, 170.0) + tilt_xy * 7.0) / vec2(106.0, 110.0);
	float radius = length(field);
	float medallion = 1.0 - smoothstep(0.77, 1.06, radius);
	float art_zone = smoothstep(54.0, 74.0, p.y) * (1.0 - smoothstep(266.0, 286.0, p.y));
	float grain = hash(floor(p * vec2(1.5, 2.0))) - 0.5;
	float fibers = hash(floor(p * vec2(0.31, 1.8))) - 0.5;
	vec3 color = paper.rgb * (1.015 - UV.y * 0.08 + grain * 0.038 + fibers * 0.013);
	color = mix(color, tint, medallion * (0.073 + rank * 0.023));
	color += (1.0 - smoothstep(0.0, 0.88, radius)) * 0.055;
	if (star >= 2) {
		float angle = atan(field.y, field.x);
		float rays = pow(0.5 + 0.5 * cos(angle * (12.0 + rank) + t * 0.55), 5.0);
		color = mix(color, tint, rays * art_zone * medallion * smoothstep(0.24, 0.73, radius) * step(2.5, rank) * 0.20);
		vec2 cell = floor((p + vec2(t * 1.8, t * -4.2)) / 22.0);
		float seed = hash(cell);
		vec2 point = fract((p + vec2(t * 1.8, t * -4.2)) / 22.0)
			- vec2(0.22 + seed * 0.55, 0.25 + hash(cell + 2.0) * 0.5);
		float glint = (1.0 - smoothstep(0.01, 0.08, length(point)))
			* step(star == 2 ? 0.95 : 0.87, seed) * (0.52 + 0.48 * cos(t * 1.55 + seed * 25.0));
		color += glint * art_zone * medallion * (star == 2 ? 0.105 : 0.18 + rank * 0.038);
	}

	vec2 light_center = vec2(0.50, 0.43) + tilt_xy * vec2(0.31, 0.29);
	vec2 local_light = UV - light_center;
	float spot = exp(-dot(local_light, local_light) * 13.0) * attention;
	float reflect_angle = UV.x * 0.75 + UV.y * 0.62 - dot(tilt_xy, vec2(0.53, -0.3));
	float sweep = exp(-pow((fract(reflect_angle - t * 0.11) - 0.5) * 5.6, 2.0));
	color += art_zone * (spot * (0.025 + rank * 0.014)
		+ step(2.5, rank) * sweep * medallion * 0.055);
	float foil = texture(foil_mask, UV).r;
	vec3 film = spectrum(reflect_angle * 2.3 + t * 0.044 + radius * 0.56);
	if (star >= 4) {
		// Diffraction is visible on engraved rings and angled facets in the foil.
		float grooves = pow(0.5 + 0.5 * cos(radius * 47.0 + field.x * 5.0), 3.0);
		vec2 facets_uv = field * 2.9 + vec2(field.y, -field.x) * 0.75;
		float facets = hash(floor(facets_uv));
		float diffraction = grooves * (0.52 + 0.48 * facets) * art_zone * foil;
		float film_mix = diffraction * medallion * (0.19 + spot * 0.44 + sweep * 0.12);
		color = mix(color, film * 0.77 + tint * 0.29, film_mix);
	}

	float width = 1.8 + rank * 0.64;
	float frame = 1.0 - smoothstep(width, width + 0.65, edge);
	vec3 metal = tint;
	if (star >= 2) {
		float breath = 0.5 + 0.5 * cos(t * 1.9);
		float bevel = smoothstep(0.35, 1.35, edge) * (1.0 - smoothstep(width * 0.67, width, edge));
		metal = tint * (0.73 + UV.x * 0.15) + bevel * (0.23 + breath * 0.04);
		metal += sweep * (0.03 + rank * 0.018) + spot * 0.22;
	}
	if (star >= 4) {
		metal = mix(metal, film, (0.20 + spot * 0.35 + sweep * 0.25) * foil);
	}
	if (star == 5) {
		float ridge = 1.0 - smoothstep(0.50, 0.95, abs(edge - 2.2));
		metal += ridge * vec3(0.30, 0.25, 0.12) + sweep * vec3(0.19, 0.15, 0.05);
		if (gold_revealed) {
			metal += ridge * vec3(0.13, 0.10, 0.04);
		}
	}
	color = mix(color, metal, frame);
	float inner = 1.0 - smoothstep(0.4, 0.98, abs(edge - (width + 3.1)));
	color = mix(color, star == 5 ? vec3(0.63, 0.40, 0.13) : tint, inner * (0.21 + rank * 0.073));
	COLOR = vec4(color, opacity);
}
