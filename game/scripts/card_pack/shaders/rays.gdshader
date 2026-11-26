shader_type canvas_item;
render_mode blend_add, unshaded;

// 卡后放射光束。参考 Card Shop Simulator Kit 的 csk_rays.gdshader（MIT, Shapita），
// 由 spatial 改为 canvas_item，铺一块方形控件即可，UV 中心对准卡心。
uniform vec4 color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform float amount : hint_range(0.0, 1.5) = 1.0;
uniform float rays = 14.0;
uniform float speed = 0.35;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float beam = pow(abs(sin(a * rays * 0.5 + TIME * speed)), 6.0) * 0.8
		+ pow(abs(sin(a * rays * 0.25 - TIME * speed * 0.7)), 10.0) * 0.6;
	float fall = 1.0 - smoothstep(0.12, 1.0, r);
	float core = (1.0 - smoothstep(0.0, 0.42, r)) * 0.5;
	COLOR = vec4(color.rgb, (beam * fall + core) * amount * color.a * COLOR.a);
}
