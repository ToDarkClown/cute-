shader_type canvas_item;
render_mode unshaded, blend_mix;

// 外层透视：作用在 SubViewportContainer 的整张 quad 上。
// flip_deg 决定正/反面与 UV 方向；tilt_deg 只做检视倾斜，两者分开避免 Tween 抢同一参数。
uniform vec2 rect_size = vec2(280.0, 392.0);
uniform float flip_deg = 180.0;      // 180 = 背面朝相机，0 = 正面朝相机
uniform vec2 tilt_deg = vec2(0.0);   // x 俯仰，y 侧倾（度）
uniform float focal = 900.0;         // 越小透视越强
uniform float card_scale = 1.0;
varying vec4 card_tint;
varying vec3 projected_uv;

mat3 rot_x(float a) {
	float c = cos(a), s = sin(a);
	return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c));
}
mat3 rot_y(float a) {
	float c = cos(a), s = sin(a);
	return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
}

void vertex() {
	card_tint = COLOR;
	vec2 local = (UV - vec2(0.5)) * rect_size;
	vec3 p = vec3(local, 0.0);
	mat3 m = rot_y(radians(flip_deg + tilt_deg.y)) * rot_x(radians(tilt_deg.x));
	p = m * p;
	// 相机在 +focal，朝 -z 看；限制最近深度，避免侧边时被无限放大
	float depth = max(focal - p.z, focal * 0.35);
	float persp = focal / depth;
	VERTEX = p.xy * persp * card_scale + rect_size * 0.5;
	projected_uv = vec3(UV * persp, persp);
}

void fragment() {
	float y = mod(flip_deg, 360.0);
	bool rear = (y > 90.0 && y < 270.0);
	vec2 uv = projected_uv.xy / projected_uv.z;
	if (rear) {
		uv.x = 1.0 - uv.x;
	}
	COLOR = texture(TEXTURE, uv) * card_tint;
}
