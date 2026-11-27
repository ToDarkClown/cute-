shader_type canvas_item;
render_mode unshaded;

uniform int tier = 0;
uniform bool reduced_motion = false;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float ray_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float corner_radius = 0.0;
uniform float panel_aspect = 0.0;

vec3 rainbow(float phase) {
	return 0.66 + 0.34 * cos(TAU * (phase + vec3(0.0, 0.67, 0.33)));
}

// Normalized distance along the four sides, starting at the top-right corner.
float perimeter(vec2 p) {
	if (abs(p.x) >= abs(p.y)) {
		return p.x > 0.0 ? (p.y + 1.0) * 0.125 : 0.5 + (1.0 - p.y) * 0.125;
	}
	return p.y > 0.0 ? 0.25 + (1.0 - p.x) * 0.125 : 0.75 + (p.x + 1.0) * 0.125;
}

void fragment() {
	float aspect = panel_aspect > 0.0 ? panel_aspect : SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 square = UV * 2.0 - 1.0;
	vec2 point = square * vec2(aspect, 1.0);
	vec2 corner = abs(point) - vec2(aspect, 1.0) + corner_radius;
	float edge = corner_radius - length(max(corner, vec2(0.0))) - min(max(corner.x, corner.y), 0.0);
	float radius = length(point);
	float angle = atan(point.y, point.x);
	float pose = reduced_motion ? 0.24 : progress;
	float envelope = (0.80 + 0.20 * smoothstep(0.0, 0.08, progress))
		* (1.0 - smoothstep(0.38, 1.0, progress));
	vec3 tint;
	float alpha;
	if (tier == 3) {
		float turn = angle - pose * TAU;
		float spokes = pow(0.5 + 0.5 * cos(turn * 9.0), 4.0);
		float streaks = pow(0.5 + 0.5 * cos(turn * 18.0 + 0.6), 9.0);
		float rays = (0.12 + 0.38 * spokes + 0.17 * streaks) * smoothstep(0.10, 1.15, radius) * ray_opacity;
		vec3 ray_color = rainbow(turn / TAU * 2.0 + 0.12);

		float flow = perimeter(square) - pose * 1.8;
		float glints = pow(0.5 + 0.5 * cos(TAU * flow * 3.0), 5.0);
		// Keep a solid rainbow band all the way around, with a bright moving crest and a soft inner glow.
		float band = 1.0 - smoothstep(0.026, 0.062, edge);
		float glow = (1.0 - smoothstep(0.015, 0.16, edge)) * (0.13 + 0.25 * glints);
		float crest = exp(-abs(edge - 0.015) * 84.0);
		float border = band * (0.60 + 0.24 * glints) + glow + crest * 0.12;
		border = min(border, 1.0);
		vec3 edge_color = rainbow(flow * 2.0 + 0.15);
		edge_color = mix(edge_color, vec3(1.0), glints * (0.24 + 0.24 * crest));
		alpha = rays + border * (1.0 - rays);
		tint = mix(ray_color, edge_color, border / max(alpha, 0.001));
	} else {
		float ring_radius = mix(0.29, 0.86, pose);
		float ring = exp(-abs(radius - ring_radius) * 26.0);
		float halo = exp(-radius * radius * 3.6);
		tint = vec3(0.69, 0.91, 0.77);
		alpha = halo * 0.20 + ring * 0.13;
		if (tier >= 1) {
			tint = vec3(1.0, 0.77, 0.35);
			alpha = halo * 0.27 + ring * 0.27;
		}
		if (tier == 2) {
			float outer_ring = exp(-abs(radius - ring_radius - 0.22) * 25.0);
			float beams = pow(0.5 + 0.5 * cos(angle * 8.0 - pose * 5.0), 6.0);
			tint = mix(vec3(1.0, 0.66, 0.31), vec3(1.0, 0.94, 0.63), beams);
			alpha = halo * 0.29 + ring * 0.32 + outer_ring * 0.21 + beams * exp(-radius * 0.9) * 0.36;
		}
	}
	float mask = corner_radius > 0.0 ? smoothstep(0.0, fwidth(edge), edge) : 1.0;
	COLOR = vec4(tint, alpha * envelope * mask);
}
