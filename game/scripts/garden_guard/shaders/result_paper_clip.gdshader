shader_type canvas_item;
render_mode unshaded;

// 只做一件事：把结算纸面裁成圆角矩形。
// 纸面的受光、云斑、颗粒、纤维都是矩形纹理层，如果不在片元里裁形状，
// 四角会在圆角之外露出一块方形的纸色（窗口是透明的，一眼就能看到）。
// 用样式盒自带的圆角做不到（纹理层不是样式盒），所以在这里按局部坐标做 SDF。

uniform vec2 sheet_center = vec2(240.0, 200.0);
uniform vec2 sheet_half = vec2(228.0, 192.0);
uniform float radius = 20.0;
uniform float feather = 1.0;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 q = abs(local - sheet_center) - sheet_half + vec2(radius);
	float distance = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	COLOR.a *= 1.0 - smoothstep(-feather, 0.0, distance);
}
