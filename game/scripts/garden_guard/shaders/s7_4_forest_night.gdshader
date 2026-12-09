shader_type canvas_item;
render_mode unshaded;

// Keeps route/pad contrast in darkness. Actors and UI are rendered above this pass.
uniform sampler2D readability : filter_linear, repeat_disable;
uniform vec4 lamps[7];  // origin.xy, radius, warm light strength
uniform vec4 motes[12]; // origin.xy, radius, local firefly light strength

float pool(vec2 p, vec4 source, vec2 stretch) {
	vec2 offset = (p - source.xy) * stretch;
	float d = dot(offset, offset) / max(source.z * source.z, 1.0);
	return source.w * (1.0 - smoothstep(0.0, 1.0, d));
}

void fragment() {
	vec2 p = UV * vec2(960.0, 540.0);
	float safe_ground = texture(readability, UV).r;
	float amber = 0.0;
	for (int i = 0; i < 7; ++i) {
		// Continuous overlap, not a brightest-light boundary across the road.
		amber += (1.0 - amber) * pool(p, lamps[i], vec2(0.94, 1.15));
	}
	float lime = 0.0;
	for (int i = 0; i < 12; ++i) {
		lime += (1.0 - lime) * pool(p, motes[i], vec2(1.0, 1.13));
	}
	float darkness = 0.85 * (1.0 - safe_ground) * (1.0 - amber) * (1.0 - lime);
	float warm_tint = 0.18 * amber;
	float green_tint = 0.12 * lime;
	float opacity = darkness + warm_tint + green_tint;
	vec3 night = vec3(0.018, 0.032, 0.083);
	vec3 weighted = darkness * night
		+ warm_tint * vec3(1.0, 0.58, 0.20)
		+ green_tint * vec3(0.59, 0.76, 0.33);
	COLOR = vec4(weighted / max(opacity, 0.001), opacity);
}
