shader_type canvas_item;
render_mode unshaded;

// Keeps route/pad contrast in darkness. Actors and UI are rendered above this pass.
uniform sampler2D readability : filter_linear, repeat_disable;
uniform vec4 lamps[7];  // origin.xy, radius, warm light strength
uniform vec4 motes[12]; // origin.xy, radius, local firefly light strength
uniform bool localized_torchlight = false;

float pool(vec2 p, vec4 source, vec2 stretch) {
	vec2 offset = (p - source.xy) * stretch;
	float d = dot(offset, offset) / max(source.z * source.z, 1.0);
	return source.w * (1.0 - smoothstep(0.0, 1.0, d));
}

float localized_torch_pool(vec2 p, vec4 source) {
	vec2 offset = (p - source.xy) * vec2(0.94, 1.15);
	float distance_to_edge = length(offset) / max(0.71 * source.z, 1.0);
	// A compact warm core and a long feathered shoulder. This fades illumination,
	// not the road texture, silhouettes, or the readability mask.
	float shoulder = 1.0 - smoothstep(0.095, 1.0, distance_to_edge);
	return source.w * shoulder * (0.55 + 0.45 * shoulder);
}

void fragment() {
	vec2 p = UV * vec2(960.0, 540.0);
	float safe_ground = texture(readability, UV).r;
	float amber = 0.0;
	for (int i = 0; i < 7; ++i) {
		// Continuous overlap, not a brightest-light boundary across the road.
		float light_weight = localized_torchlight ? localized_torch_pool(p, lamps[i]) : pool(p, lamps[i], vec2(0.94, 1.15));
		amber += (1.0 - amber) * light_weight;
	}
	float lime = 0.0;
	for (int i = 0; i < 12; ++i) {
		lime += (1.0 - lime) * pool(p, motes[i], vec2(1.0, 1.13));
	}
	float darkness = 0.85 * (1.0 - safe_ground) * (1.0 - amber) * (1.0 - lime);
	float warm_tint = 0.18 * amber;
	float green_tint = 0.12 * lime;
	float opacity = darkness + warm_tint + green_tint;
	// Leave a little cool detail in the deepest shade; do not add a blur pass.
	vec3 night = localized_torchlight ? vec3(0.027, 0.048, 0.104) : vec3(0.018, 0.032, 0.083);
	vec3 weighted = darkness * night
		+ warm_tint * vec3(1.0, 0.58, 0.20)
		+ green_tint * vec3(0.59, 0.76, 0.33);
	COLOR = vec4(weighted / max(opacity, 0.001), opacity);
}
