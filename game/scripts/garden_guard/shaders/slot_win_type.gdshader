shader_type canvas_item;
render_mode unshaded;

uniform float baseline_height = 40.0;
uniform float gleam = -1.0;
varying vec2 glyph_position;

void vertex() {
	glyph_position = VERTEX;
}

void fragment() {
	float gold_ink = smoothstep(0.58, 0.85, COLOR.r);
	float vertical = clamp(glyph_position.y / baseline_height, 0.0, 1.0);
	vec3 gold = mix(vec3(1.0, 0.97, 0.83), vec3(1.0, 0.69, 0.27), vertical);
	float scan = (1.0 - smoothstep(0.0, 24.0, abs(glyph_position.x - glyph_position.y * 0.65 - gleam)));
	COLOR.rgb = mix(COLOR.rgb, mix(gold, vec3(1.0, 0.99, 0.93), scan * 0.66), gold_ink);
}
