extends RefCounted
## M18 Dynamic Full-Body Shader Finishes (gl_compatibility safe).
## Uses VERTEX local coordinates so checkers, holo bands, and gold sweeps scale
## identically across 128px, 192px, 256px, and 512px atlases.

const SHADER_HOLO := """
shader_type canvas_item;
uniform float motion_scale = 1.0;
uniform float unit_scale = 1.0;
varying vec2 local_pos;
varying vec4 vtint;
void vertex() {
	local_pos = VERTEX / max(0.25, unit_scale);
	vtint = COLOR;
}
vec3 rainbow(float t) {
	return 0.55 + 0.45 * cos(6.28318 * (t + vec3(0.0, 0.33, 0.67)));
}
void fragment() {
	vec4 src = texture(TEXTURE, UV);
	float t = TIME * motion_scale;
	float diag = (local_pos.x * 0.013 + local_pos.y * 0.016) - t * 0.42;
	vec3 holo = rainbow(diag);
	float band = smoothstep(0.76, 0.98, sin(diag * 6.28318));
	float luma = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	vec3 mixed = mix(src.rgb, holo * (0.48 + luma * 0.72), 0.52);
	mixed += vec3(0.95, 0.98, 1.0) * band * 0.32;
	COLOR = vec4(mixed, src.a) * vtint;
}
"""

const SHADER_GOLD := """
shader_type canvas_item;
uniform float motion_scale = 1.0;
uniform float unit_scale = 1.0;
varying vec2 local_pos;
varying vec4 vtint;
void vertex() {
	local_pos = VERTEX / max(0.25, unit_scale);
	vtint = COLOR;
}
void fragment() {
	vec4 src = texture(TEXTURE, UV);
	float luma = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	vec3 dark_gold = vec3(0.42, 0.24, 0.04);
	vec3 mid_gold = vec3(0.95, 0.74, 0.18);
	vec3 hi_gold = vec3(1.0, 0.97, 0.75);
	vec3 gold = mix(dark_gold, mid_gold, smoothstep(0.08, 0.62, luma));
	gold = mix(gold, hi_gold, smoothstep(0.62, 0.95, luma));
	float sweep_phase = fract(TIME * 0.42 * motion_scale) * 260.0 - 130.0;
	float dist = abs((local_pos.x + local_pos.y * 0.6) - sweep_phase);
	float glint = (1.0 - smoothstep(4.0, 22.0, dist)) * (0.45 + 0.55 * step(0.1, motion_scale));
	gold += vec3(1.0, 0.99, 0.85) * glint * 0.68;
	COLOR = vec4(gold, src.a) * vtint;
}
"""

const SHADER_MISSING := """
shader_type canvas_item;
uniform float motion_scale = 1.0;
uniform float unit_scale = 1.0;
varying vec2 local_pos;
varying vec4 vtint;
void vertex() {
	local_pos = VERTEX / max(0.25, unit_scale);
	vtint = COLOR;
}
void fragment() {
	vec4 src = texture(TEXTURE, UV);
	vec2 cell = floor(local_pos / 11.0);
	float chk = mod(cell.x + cell.y, 2.0);
	vec3 magenta = vec3(0.98, 0.05, 0.88);
	vec3 dark = vec3(0.11, 0.07, 0.16);
	float luma = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	vec3 pat = mix(dark, magenta, chk) * (0.65 + luma * 0.48);
	float scan = 0.92 + 0.08 * sin(local_pos.y * 1.4 - TIME * 5.0 * motion_scale);
	COLOR = vec4(pat * scan, src.a) * vtint;
}
"""

const SHADER_GLITCH := """
shader_type canvas_item;
uniform float motion_scale = 1.0;
uniform float unit_scale = 1.0;
varying vec2 local_pos;
varying vec4 vtint;
void vertex() {
	local_pos = VERTEX / max(0.25, unit_scale);
	vtint = COLOR;
}
void fragment() {
	float t = TIME * motion_scale;
	float pulse = smoothstep(0.84, 0.92, fract(t * 0.55)) * (1.0 - smoothstep(0.96, 1.0, fract(t * 0.55)));
	float row = floor(local_pos.y / 9.0);
	float h = fract(sin(row * 91.7 + floor(t * 14.0) * 13.3) * 43758.5);
	float shift = (h - 0.5) * 2.0 * pulse * TEXTURE_PIXEL_SIZE.x * 9.0 * max(1.0, unit_scale);
	float split = (1.5 + 4.5 * pulse) * TEXTURE_PIXEL_SIZE.x * max(1.0, unit_scale);
	vec4 base = texture(TEXTURE, UV + vec2(shift, 0.0));
	float r = texture(TEXTURE, UV + vec2(shift + split, 0.0)).r;
	float b = texture(TEXTURE, UV + vec2(shift - split, 0.0)).b;
	vec3 col = vec3(r, base.g, b);
	float scan = 0.94 + 0.06 * sin(local_pos.y * 1.8);
	COLOR = vec4(col * scan, base.a) * vtint;
}
"""

const SHADER_MOSAIC := """
shader_type canvas_item;
uniform float motion_scale = 1.0;
uniform float unit_scale = 1.0;
varying vec4 vtint;
void vertex() {
	vtint = COLOR;
}
void fragment() {
	vec2 step_uv = TEXTURE_PIXEL_SIZE * (7.5 * max(1.0, unit_scale));
	vec2 q = (floor(UV / step_uv) + 0.5) * step_uv;
	vec4 src = texture(TEXTURE, q);
	COLOR = src * vtint;
}
"""

static var _shaders: Dictionary = {}


static func _shader_for(shader_id: String) -> Shader:
	if _shaders.has(shader_id):
		return _shaders[shader_id]
	var code := ""
	match shader_id:
		"holo": code = SHADER_HOLO
		"gold": code = SHADER_GOLD
		"missing": code = SHADER_MISSING
		"glitch": code = SHADER_GLITCH
		"mosaic": code = SHADER_MOSAIC
		_: return null
	var sh := Shader.new()
	sh.code = code
	_shaders[shader_id] = sh
	return sh


static func make_material(shader_id: String, units: float, reduced: bool) -> ShaderMaterial:
	var sh := _shader_for(shader_id)
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("unit_scale", maxf(0.5, units))
	mat.set_shader_parameter("motion_scale", 0.0 if reduced else 1.0)
	return mat


static func update_material(mat: Material, units: float, reduced: bool) -> void:
	if mat is ShaderMaterial:
		mat.set_shader_parameter("unit_scale", maxf(0.5, units))
		mat.set_shader_parameter("motion_scale", 0.0 if reduced else 1.0)
