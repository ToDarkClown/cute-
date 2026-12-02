shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform vec2 aperture_size;

void fragment() {
	vec2 corner = abs((UV - vec2(0.5)) * aperture_size) - aperture_size * 0.5 + 12.0;
	float edge = 12.0 - length(max(corner, vec2(0.0))) - min(max(corner.x, corner.y), 0.0);
	COLOR *= smoothstep(0.0, max(fwidth(edge), 0.001), edge);
}
