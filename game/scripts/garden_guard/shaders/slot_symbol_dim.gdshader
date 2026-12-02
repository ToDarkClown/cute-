shader_type canvas_item;
uniform float dim = 0.0;
// 符号窗的裁剪矩形（画布坐标 x, y, w, h）与这个图标左上角的位置。
uniform vec4 window_rect = vec4(0.0, 0.0, 100000.0, 100000.0);
uniform vec2 origin = vec2(0.0, 0.0);
uniform float zoom = 1.0;

varying vec2 at_canvas;

void vertex() {
	at_canvas = origin + VERTEX * zoom;
}

void fragment() {
	if (at_canvas.x < window_rect.x || at_canvas.y < window_rect.y
			|| at_canvas.x > window_rect.x + window_rect.z
			|| at_canvas.y > window_rect.y + window_rect.w) {
		discard;
	}
	float gray = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, vec3(gray), dim * 0.75) * (1.0 - dim);
}
