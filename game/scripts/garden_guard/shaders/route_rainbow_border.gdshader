shader_type canvas_item;
render_mode unshaded;

uniform vec2 card_size = vec2(300.0, 292.0);

void fragment() {
	vec2 p = abs((UV - 0.5) * card_size) - (card_size * 0.5 - 16.0);
	float distance_to_edge = length(max(p, vec2(0.0))) + min(max(p.x, p.y), 0.0) - 15.5;
	float border = (1.0 - smoothstep(-0.8, 0.5, distance_to_edge))
		* smoothstep(-4.5, -3.3, distance_to_edge);
	float hue = (UV.x * 0.8 + UV.y * 0.55 - TIME * 0.20) * TAU;
	vec3 rainbow = 0.62 + 0.32 * cos(hue + vec3(0.0, 4.19, 2.09));
	float gleam = pow(0.5 + 0.5 * cos(hue * 2.0), 12.0);
	COLOR = vec4(mix(rainbow, vec3(1.0, 0.98, 0.86), gleam * 0.6), border);
}
