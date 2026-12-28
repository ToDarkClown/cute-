shader_type canvas_item;
render_mode unshaded;
// Local Y, not atlas UV: a cropped E0 sheet and a 128 px packed form use the same travelling seam.
uniform float top_px = -64.0;
uniform float height_px = 128.0;
uniform float progress : hint_range(-0.1, 1.1) = 0.0;
uniform bool arriving = false;
uniform vec4 rim : source_color = vec4(0.99, 0.92, 0.68, 1.0);
varying float body_y;
void vertex() {
	body_y = (VERTEX.y-top_px)/max(1.0,height_px);
}
void fragment() {
	float y = 1.0-body_y + 0.024*sin(13.0*body_y + UV.x*10.0);
	float d = progress-y;
	float cover = smoothstep(-0.02,0.02,d);
	float seam = (1.0-smoothstep(0.016,0.145,abs(d)));
	float core = (1.0-smoothstep(0.01,0.055,abs(d)));
	COLOR.rgb = mix(COLOR.rgb,rim.rgb,seam*0.92);
	COLOR.rgb = mix(COLOR.rgb,vec3(1.0,0.99,0.91),core*0.85);
	COLOR.a *= arriving ? cover : (1.0-cover);
}
