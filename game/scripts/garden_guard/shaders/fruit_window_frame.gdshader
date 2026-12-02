shader_type canvas_item;
render_mode unshaded;

uniform vec2 canvas_size;
uniform bool backdrop = false;
uniform float backdrop_offset_y = 0.0;
uniform bool extend_header = false;
uniform sampler2D header_source : filter_linear, repeat_disable;
varying vec2 local_point;

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	vec2 point = local_point + vec2(0.0, backdrop_offset_y) - canvas_size * 0.5;
	vec2 edge = abs(point) - (canvas_size * 0.5 - vec2(14.0));
	float depth = 14.0 - (length(max(edge, vec2(0.0))) + min(max(edge.x, edge.y), 0.0));
	float light = clamp(0.52 - 0.24 * (point.x / canvas_size.x + point.y / canvas_size.y) * 2.0, 0.12, 0.94);
	vec3 copper = mix(vec3(0.43, 0.22, 0.10), vec3(1.0, 0.81, 0.48), light);
	vec3 enamel = mix(vec3(0.27, 0.065, 0.038), vec3(0.64, 0.21, 0.12), light);
	vec3 tone = vec3(0.12, 0.063, 0.043);
	tone = mix(tone, copper * 0.70, smoothstep(0.0, 0.75, depth));
	tone = mix(tone, copper, smoothstep(0.85, 1.50, depth));
	tone = mix(tone, enamel, smoothstep(2.0, 2.8, depth));
	tone = mix(tone, copper * 0.82, smoothstep(6.0, 6.65, depth));
	tone = mix(tone, vec3(0.14, 0.067, 0.043), smoothstep(7.0, 8.0, depth));
	float coverage = smoothstep(0.0, 1.0, depth);
	if (backdrop) {
		if (extend_header) {
			vec2 source_uv = vec2(UV.x, (1.0 - UV.y) * 10.0 / float(textureSize(header_source, 0).y));
			COLOR = texture(header_source, source_uv);
		}
		COLOR.a *= coverage;
	} else {
		float alpha = (1.0 - smoothstep(8.6, 11.0, depth)) * coverage;
		COLOR = vec4(tone, alpha);
	}
}
