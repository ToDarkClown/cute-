shader_type canvas_item;
render_mode unshaded;

uniform vec4 panel_rect;
uniform float corner_radius;
varying vec2 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec2 half_size = panel_rect.zw * 0.5;
	vec2 corner = abs(local_position - panel_rect.xy - half_size) - half_size + corner_radius;
	float edge = corner_radius - length(max(corner, vec2(0.0))) - min(max(corner.x, corner.y), 0.0);
	COLOR.a *= smoothstep(0.0, max(fwidth(edge), 0.001), edge);
}
