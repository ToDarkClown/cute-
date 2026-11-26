shader_type canvas_item;

// 卡包流光：高阶卡包让包装表面有缓慢流动的镭射色，低阶包保持纯色。
// Polygon2D 传给 CanvasItem Shader 的 UV 已归一化。
uniform float strength = 0.0;
uniform float speed = 0.2;
uniform float warm : hint_range(0.0, 1.0) = 0.0;
varying vec4 wrapper_tint;

void vertex() {
	wrapper_tint = COLOR;
}

void fragment() {
	vec2 uv = UV;
	vec4 c = texture(TEXTURE, uv);
	if (strength <= 0.001) {
		COLOR = c * wrapper_tint;
	} else {
		float t = fract(uv.y * 0.85 - TIME * speed + sin(uv.x * 3.2 + TIME * speed * 2.5) * 0.07);
		vec3 flow = 0.5 + 0.5 * cos(6.28318 * (t + vec3(0.0, 0.33, 0.67)));
		flow = mix(flow, vec3(1.0, 0.8, 0.38), warm);
		float m = smoothstep(0.05, 0.5, c.a);
		// 乘法为主、加法只留一点碎光：直接叠色会把画好的皮纹糊成一团金色
		float lum = dot(flow, vec3(0.299, 0.587, 0.114));
		vec3 tinted = c.rgb * (1.0 + (lum - 0.5) * 0.62) + flow * 0.14;
		c.rgb = mix(c.rgb, tinted, strength * m);
		COLOR = c * wrapper_tint;
	}
}
