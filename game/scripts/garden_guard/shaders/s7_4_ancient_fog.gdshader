shader_type canvas_item;
render_mode unshaded;

uniform sampler2D clear_board : filter_linear, repeat_disable;
uniform float wave_opacity : hint_range(0.5, 1.0) = 1.0;
varying vec2 board_uv;
varying vec4 fog_modulate;

void vertex() {
	board_uv = VERTEX / vec2(960.0, 540.0);
	fog_modulate = COLOR;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float small_ribbon = texture(TEXTURE, UV).a;
	float envelope = (1.0 - smoothstep(0.15, 1.0, abs(p.x))) *
		(1.0 - smoothstep(0.20, 1.0, abs(p.y)));
	float fold = p.y - 0.21 * sin(p.x * 5.8) - 0.08 * sin(p.x * 11.0);
	float upper = fold + 0.31 + 0.08 * cos(p.x * 9.0);
	float lower = fold - 0.25 - 0.07 * sin(p.x * 12.0);
	float fog = 0.34 * exp(-3.2 * fold * fold)
		+ 0.26 * exp(-18.0 * upper * upper) + 0.18 * exp(-13.0 * lower * lower)
		+ 0.56 * small_ribbon;
	float clear = 1.0 - texture(clear_board, board_uv).r;
	// COLOR coming into fragment has the source texture multiplied into it.
	// Varying modulation from vertex keeps the broad plume independent of PNG alpha.
	COLOR = vec4(fog_modulate.rgb, fog_modulate.a * clamp(fog, 0.0, 0.86) * envelope * clear * wave_opacity);
}
