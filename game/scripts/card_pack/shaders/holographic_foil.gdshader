shader_type canvas_item;
render_mode blend_mix;

// 内层全息材质。算法参考 Card Shop Simulator Kit 的 csk_foil.gdshader（MIT, Shapita），
// 由 spatial 改为 canvas_item：用 tilt_xy 代替 VIEW·TANGENT，用 mix 覆盖代替 ALBEDO 混合，
// 这样卡面被"染色"而不是被加色冲白。
uniform float foil_strength = 0.0;      // 0..1 按星级
uniform float rainbow_scale = 1.5;
uniform vec2 tilt_xy = vec2(0.0);        // -1..1
uniform float glitter = 1.0;
uniform vec4 highlight_color : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform vec4 glow_color : source_color = vec4(0.0);
uniform sampler2D foil_mask : hint_default_white, filter_linear, repeat_disable;
uniform bool use_mask = false;
uniform vec2 card_size = vec2(280.0, 392.0);
uniform float shine_offset = 0.0;
uniform float time_scale = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 hsv(float h, float s, float v) {
	vec3 k = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	return v * mix(vec3(1.0), k, s);
}

void fragment() {
	vec2 uv = UV;

	// 遮罩：有贴图用贴图，否则用"中央插画 + 四边等宽框"
	float mask;
	float border = 0.0;
	if (use_mask) {
		mask = texture(foil_mask, uv).r;
	} else {
		vec2 q = abs(uv - vec2(0.5)) * 2.0;
		float d = length(q);
		float edge = max(q.x, q.y);
		mask = (1.0 - smoothstep(0.5, 0.9, d)) * 0.34;
		border = smoothstep(0.84, 0.88, edge) * (1.0 - smoothstep(0.93, 0.98, edge));
		mask = max(mask, border);
	}

	vec2 tilt = tilt_xy;
	float t = TIME * time_scale;

	// 彩虹：位置 + 倾斜 + 缓慢漂移共同决定色相
	float h = fract((uv.x * 0.7 + uv.y * 0.9) * rainbow_scale + tilt.x * 0.95 - tilt.y * 0.7 + t * 0.04 + shine_offset);
	vec3 film = hsv(h, 0.62, 1.0);

	// 锐利扫光带：8 次幂，比 smoothstep 窄得多，倾斜时整条带横移
	float band_pos = fract(uv.x * 0.6 + uv.y * 0.8 - tilt.x * 0.85 + tilt.y * 0.5 + t * 0.11 + shine_offset);
	float band = pow(1.0 - abs(band_pos - 0.5) * 2.0, 8.0);

	// 细闪：每片有独立朝向，倾斜时才会亮起来
	vec2 cell = floor(uv * vec2(150.0, 210.0));
	float r1 = hash(cell);
	float r2 = hash(cell + 17.0);
	float flake = step(0.975, r1);
	float facing = pow(max(0.0, sin(r2 * 60.0 + tilt.x * 38.0 + tilt.y * 27.0)), 48.0);
	float sparkle = flake * facing * glitter;

	// 卡面外缘一圈辉光
	float edge_glow = smoothstep(0.86, 1.0, max(abs(uv.x - 0.5), abs(uv.y - 0.5)) * 2.0);

	vec3 col = film * (0.9 + band * 1.1);
	col += highlight_color.rgb * band * 0.55;
	col += vec3(1.0) * sparkle * 1.6;
	col += glow_color.rgb * glow_color.a * edge_glow * 1.4;

	float a = mask * foil_strength * (0.3 + band * 0.55 + sparkle * 0.9);
	a = max(a, border * foil_strength * 0.62);
	a = clamp(a, 0.0, 0.86);
	COLOR = vec4(col, a);
}
