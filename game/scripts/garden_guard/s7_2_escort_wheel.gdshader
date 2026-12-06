shader_type canvas_item;

uniform float turn = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 center = vec2(0.286, 0.747);
	vec2 radius = vec2(0.149, 0.236);
	vec2 from_center = (UV - center) / radius;
	float inside_rim = 1.0 - smoothstep(0.74, 0.91, length(from_center));
	vec4 color = texture(TEXTURE, UV);
	if (inside_rim > 0.0) {
		float c = cos(turn);
		float s = sin(turn);
		vec2 spokes = mat2(vec2(c, s), vec2(-s, c)) * from_center;
		color.rgb = mix(color.rgb, texture(TEXTURE, center + spokes * radius).rgb, inside_rim);
	}
	COLOR = color * tint;
}
