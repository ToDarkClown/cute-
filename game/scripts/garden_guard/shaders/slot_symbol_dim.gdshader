shader_type canvas_item;
uniform float dim = 0.0;

void fragment() {
	float gray = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, vec3(gray), dim * 0.75) * (1.0 - dim);
}
