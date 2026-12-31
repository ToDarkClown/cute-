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

# M21: the alpha falloff (isolated to each original animation cell) is already
# baked into the projected PNG. Finishes light the core, glass and halo together:
# no extra node, draw call, viewport, runtime blur or per-wearer shader material.
static var _tube_shaders: Dictionary = {}
static var _tube_materials: Dictionary = {}

static func tube_material(id:String,units:float,reduced:bool)->ShaderMaterial:
	var key:=id+"/"+str(units)+"/"+str(reduced)
	if _tube_materials.has(key):return _tube_materials[key]
	if not _tube_shaders.has(id):
		var base:=_shader_for(id)
		if base==null:return null
		var code:=base.code
		match id:
			"holo":
				code=code.replace("COLOR = vec4(mixed, src.a) * vtint;","""
				float lum = max(src.r,max(src.g,src.b));
				float white = min(src.r,min(src.g,src.b));
				vec3 gas = (0.08+0.92*pow(holo,vec3(1.7)))*(0.34+0.73*lum);
				gas = mix(gas, vec3(1.), 0.82*smoothstep(0.70,0.98,white));
				gas = mix(gas*0.46,gas,smoothstep(0.14,0.51,lum));
				COLOR = vec4(gas+band*vec3(0.20,0.17,0.22),src.a)*vtint;""")
			"gold":
				code=code.replace("COLOR = vec4(gold, src.a) * vtint;","""
				float low = min(src.r,min(src.g,src.b));
				gold=mix(gold,vec3(1.,0.99,0.88),smoothstep(0.72,0.98,low)*0.8);
				COLOR=vec4(gold,src.a)*vtint;""")
			"missing":
				code=code.replace("COLOR = vec4(pat * scan, src.a) * vtint;","""
				float core=smoothstep(0.72,0.98,min(src.r,min(src.g,src.b)));
				vec3 tube=mix(pat*scan,mix(vec3(0.79,0.48,1.),vec3(1.,0.86,1.),chk),core*0.8);
				COLOR=vec4(tube,src.a)*vtint;""")
			"glitch":
				code=code.replace("vec4 base = texture(TEXTURE, UV + vec2(shift, 0.0));","""
				vec2 lo=floor(UV*4.0)*0.25+TEXTURE_PIXEL_SIZE*.5;
				vec2 hi=lo+0.25-TEXTURE_PIXEL_SIZE;
				vec4 base = texture(TEXTURE, clamp(UV + vec2(shift,0.0),lo,hi));""")
				code=code.replace("UV + vec2(shift + split, 0.0)", "clamp(UV + vec2(shift + split, 0.0),lo,hi)")
				code=code.replace("UV + vec2(shift - split, 0.0)", "clamp(UV + vec2(shift - split, 0.0),lo,hi)")
			"mosaic":
				code=code.replace("vec4 src = texture(TEXTURE, q);","""
				vec2 lo=floor(UV*4.)*0.25+TEXTURE_PIXEL_SIZE*.5;
				vec2 hi=lo+0.25-TEXTURE_PIXEL_SIZE;
				vec4 pixelated=texture(TEXTURE,clamp(q,lo,hi));
				vec4 filament=texture(TEXTURE,UV);
				// Preserve the pixel grid; a partially visible tube cannot vanish
				// just because a square centre hits transparent paper.
				vec4 src=mix(pixelated,filament,0.31);
				src.a=max(pixelated.a,filament.a*0.36);""")
		var sh:=Shader.new();sh.code=code;_tube_shaders[id]=sh
	var mat:=ShaderMaterial.new();mat.shader=_tube_shaders[id]
	mat.set_shader_parameter("unit_scale",maxf(0.5,units))
	mat.set_shader_parameter("motion_scale",0.0 if reduced else 1.0)
	mat.set_meta(&"m21_tube_finish",id)
	_tube_materials[key]=mat
	return mat


# Procedural high-intensity neon tube shader (gl_compatibility safe, zero PNG edits).
# Opaque viewports (battle/shop/garden) use blend_premul_alpha for both hyper-saturated
# inner corona (crisp even on white snow/cream UI) and true additive outer light spill.
# Transparent pet windows use straight blend_mix so Windows DWM composites pure bright glow.
const NEON_HEADER_PREMUL := """
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
const bool STRAIGHT_ALPHA = false;
"""

const NEON_HEADER_STRAIGHT := """
shader_type canvas_item;
render_mode unshaded, blend_mix;
const bool STRAIGHT_ALPHA = true;
"""

const NEON_COMMON := """
uniform float motion_scale = 1.0;
uniform float unit_scale = 1.0;
uniform float grid_cells = 4.0;

varying vec2 local_pos;
varying vec4 vtint;

void vertex() {
	local_pos = VERTEX / max(0.25, unit_scale);
	vtint = COLOR;
}

vec3 rainbow(float t) {
	return 0.55 + 0.45 * cos(6.28318 * (t + vec3(0.0, 0.33, 0.67)));
}

// Preserves each pixel's real hue (cyan, lime-yellow, orange, red, purple, gold, emerald)
// while pushing saturation to hyper-vivid electric neon and excluding shadows/dark ink.
// Pure white pre-drawn tube centerlines stay neutral white (never tinted cyan).
vec4 neon_extract(vec4 c, out float sat_w) {
	sat_w = 0.0;
	if (c.a < 0.04) {
		return vec4(0.0);
	}
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float chroma = mx - mn;
	float alpha_ok = smoothstep(0.30, 0.66, c.a);
	float bright_ok = smoothstep(0.48, 0.73, mx);
	float not_shadow = smoothstep(0.09, 0.24, chroma + max(0.0, mn - 0.54));
	float em = alpha_ok * bright_ok * not_shadow;
	sat_w = smoothstep(0.05, 0.22, chroma);
	vec3 norm_col = c.rgb / max(mx, 0.001);
	vec3 pure_col = (c.rgb - mn) / max(chroma, 0.001);
	// Push pure electric chroma strongly so every tube hue stays ultra-vivid even on snow/cream.
	vec3 electric = mix(norm_col, pure_col, 0.84 * sat_w);
	electric = mix(electric, vec3(1.0), smoothstep(0.76, 0.94, mn) * (1.0 - sat_w * 0.75));
	electric = pow(clamp(electric, 0.0, 1.0), vec3(1.06));
	return vec4(electric, em);
}

vec4 compose_neon(vec4 src, vec4 ns, float src_sat, float core_fill, float g_near, vec3 c_near, float g_wide, vec3 c_wide,
		vec2 cell_uv, float edge_fade, float t, vec3 override_hue, float override_mix, float extra_glint, float rim_boost) {
	float pulse = (motion_scale < 0.01) ? 1.04 : (0.95 + 0.11 * sin(t * 2.9) + 0.03 * sin(t * 7.1));
	float sweep_pos = (motion_scale < 0.01) ? 0.36 : (fract(t * 0.38) * 2.8 - 0.9);
	float diag = cell_uv.x * 0.72 + cell_uv.y * 0.56;
	float sweep = exp(-pow((diag - sweep_pos) * 5.2, 2.0));
	float flow = 0.5 + 0.5 * sin(diag * 15.0 - t * 4.5);
	float flare = pulse * (1.0 + 0.28 * sweep + extra_glint * 0.36);

	float w_sum = g_near * 1.85 + g_wide * 0.85;
	vec3 halo_raw = (c_near * 1.85 + c_wide * 0.85) / max(w_sum, 0.001);
	vec3 halo_col = mix(pow(clamp(halo_raw, 0.0, 1.0), vec3(1.06)), override_hue, override_mix);

	// For pixels on a pre-drawn white core (low saturation), inherit the surrounding tube's true hue
	// for the wall color while keeping the blazing white filament core intact.
	vec3 base_electric = mix(halo_col, ns.rgb, clamp(src_sat * 1.25, 0.0, 1.0));
	vec3 electric = mix(base_electric, override_hue, override_mix);
	float em = ns.a;
	float mn = min(src.r, min(src.g, src.b));
	float white_src = smoothstep(0.72, 0.92, mn);

	// Razor-tight blazing white-hot filament strictly down the inner centerline of thin neon strokes;
	// thick filled areas (e.g. Chicken Stick's solid basketball) have high g_wide and keep their
	// vivid neon hue & painted seam ribs instead of blowing out to solid white.
	float thin_tube = 1.0 - smoothstep(0.60, 0.86, g_wide);
	float inner_core = smoothstep(0.68, 0.97, core_fill) * (0.12 + 0.88 * thin_tube);
	float orig_luma = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	float rib_boost = (1.0 - thin_tube) * smoothstep(0.62, 0.88, orig_luma);
	float core = clamp(inner_core * 0.86 + white_src * 0.78 + rib_boost * 0.68 + (sweep * 0.36 + extra_glint * 0.42) * smoothstep(0.46, 0.82, core_fill) * (0.35 + 0.65 * thin_tube), 0.0, 1.0);
	float edge_ring = smoothstep(0.65, 0.18, core_fill) * rim_boost;
	vec3 rim_col = pow(clamp(electric, 0.0, 1.0), vec3(1.28)) * 0.92;
	float fill_shade = mix(0.68 + 0.44 * smoothstep(0.32, 0.76, orig_luma), 1.0, thin_tube);
	vec3 wall_col = mix(electric * fill_shade * (1.04 + 0.10 * flow + 0.20 * sweep) * pulse, rim_col, edge_ring * 0.50);
	vec3 tube_col = mix(wall_col, vec3(1.0, 1.0, 0.99), core * 0.88);
	vec3 body_rgb = mix(src.rgb, clamp(tube_col, 0.0, 1.18), em);

	float h_near = smoothstep(0.015, 0.62, g_near) * edge_fade;
	float h_wide = pow(clamp(g_wide * 1.25, 0.0, 1.0), 0.80) * edge_fade;

	// Gently turn 1px dark outlines hugging pre-drawn neon tubes into glowing neon glass rim,
	// while keeping solid dark hair/sunglasses/dynamite (low core_fill) crisp and dark.
	float hairline = (1.0 - em) * smoothstep(0.30, 0.58, core_fill) * smoothstep(0.20, 0.54, g_near);
	body_rgb = mix(body_rgb, halo_col * 0.95, hairline * 0.74);

	// Neutralize subtle warm-beige ambient map self_modulate on self-lit neon,
	// while keeping hurt red flash, boost glow, and death fade intact.
	float calm_tint = smoothstep(0.84, 0.93, min(vtint.r, vtint.g));
	vec3 eff_tint = mix(vtint.rgb, max(vtint.rgb, vec3(1.0)), 0.85 * calm_tint * clamp(em + hairline + h_near + h_wide, 0.0, 1.0));

	if (STRAIGHT_ALPHA) {
		// Transparent desktop pet / garden window: pure straight-alpha vivid neon glow (zero grey fog).
		float halo_a = clamp(h_near * 0.62 + h_wide * 0.26, 0.0, 0.82) * min(1.15, flare);
		vec3 halo_bright = clamp(mix(halo_col, vec3(1.0), 0.14 * h_near) * 1.08, 0.0, 1.0);
		float out_a = src.a + halo_a * (1.0 - src.a);
		vec3 out_rgb = (src.a > 0.001)
			? mix(halo_bright, clamp(body_rgb, 0.0, 1.0), smoothstep(0.05, 0.65, src.a))
			: halo_bright;
		return vec4(out_rgb * eff_tint, out_a * vtint.a);
	}

	// Opaque game viewport (blend_premul_alpha):
	// Tight inner corona carries rich saturated chroma alpha so neon pops even on pure snow/cream,
	// while wide Gaussian bloom stays nearly pure additive so light radiates cleanly over maps.
	vec3 halo_rgb = (halo_col * h_near * 1.04 + halo_col * h_wide * 0.66) * flare;
	float halo_a = clamp(h_near * 0.56 + h_wide * 0.11, 0.0, 0.74);

	vec3 over_bloom = halo_col * (h_near * 0.16 + h_wide * 0.08) * src.a * max(em, hairline * 0.7) * flare;
	vec3 out_rgb = body_rgb * src.a + over_bloom + halo_rgb * (1.0 - src.a);
	float out_a = src.a + halo_a * (1.0 - src.a);
	return vec4(out_rgb * eff_tint * vtint.a, out_a * vtint.a);
}
"""

# Godot 4 canvas_item shaders require sampling built-in TEXTURE directly in fragment().
# 8 tight taps (r=1.22px) measure crisp stroke centerline; 32 Golden-Angle Vogel disk taps
# (r=1.2px..7.4px) produce butter-smooth 2D Gaussian bloom even at 300% desktop pet zoom.
# Color accumulation is chroma-weighted so white centerlines radiate pure tube hue, not white/cyan.
const NEON_GATHER_INLINE := """
	float core_fill = 0.0;
	const vec2 C8[8] = vec2[](
		vec2(1.0, 0.0), vec2(0.7071, 0.7071), vec2(0.0, 1.0), vec2(-0.7071, 0.7071),
		vec2(-1.0, 0.0), vec2(-0.7071, -0.7071), vec2(0.0, -1.0), vec2(0.7071, -0.7071)
	);
	for (int i = 0; i < 8; i++) {
		vec2 su = sample_center + C8[i] * px * 1.22;
		float inside = step(pad_min.x, su.x) * step(su.x, pad_max.x) * step(pad_min.y, su.y) * step(su.y, pad_max.y);
		float sw_tmp;
		vec4 s = neon_extract(texture(TEXTURE, clamp(su, pad_min, pad_max)) * inside, sw_tmp);
		core_fill += s.a;
	}
	core_fill *= 0.125;

	float g_near = 0.0; vec3 c_near = vec3(0.0); float norm_near = 0.0; float cnorm_near = 0.0;
	float g_wide = 0.0; vec3 c_wide = vec3(0.0); float norm_wide = 0.0; float cnorm_wide = 0.0;
	for (int i = 0; i < 32; i++) {
		float fi = float(i) + 0.5;
		float r = 1.20 + 6.20 * sqrt(fi / 32.0);
		float ang = fi * 2.3999632;
		vec2 su = sample_center + vec2(cos(ang), sin(ang)) * px * r;
		float inside = step(pad_min.x, su.x) * step(su.x, pad_max.x) * step(pad_min.y, su.y) * step(su.y, pad_max.y);
		float sw;
		vec4 s = neon_extract(texture(TEXTURE, clamp(su, pad_min, pad_max)) * inside, sw);
		float cw = 0.04 + 0.96 * sw;
		float wn = exp(-(r * r) / 8.5);
		float ww = exp(-(r * r) / 34.0);
		g_near += s.a * wn;
		c_near += s.rgb * (s.a * wn * cw);
		norm_near += wn;
		cnorm_near += s.a * wn * cw;
		g_wide += s.a * ww;
		c_wide += s.rgb * (s.a * ww * cw);
		norm_wide += ww;
		cnorm_wide += s.a * ww * cw;
	}
	g_near /= max(norm_near, 0.001);
	c_near = (c_near / max(cnorm_near, 0.0001)) * g_near;
	g_wide /= max(norm_wide, 0.001);
	c_wide = (c_wide / max(cnorm_wide, 0.0001)) * g_wide;
"""

const NEON_CELL_SETUP := """
	vec2 cell_size = vec2(1.0 / max(1.0, grid_cells));
	vec2 cell_min = floor(UV * grid_cells) * cell_size;
	vec2 cell_max = cell_min + cell_size;
	vec2 pad_min = cell_min + TEXTURE_PIXEL_SIZE * 0.5;
	vec2 pad_max = cell_max - TEXTURE_PIXEL_SIZE * 0.5;
	vec2 cell_texels = (1.0 / max(TEXTURE_PIXEL_SIZE, vec2(0.00001))) / max(1.0, grid_cells);
	vec2 px = TEXTURE_PIXEL_SIZE * (min(cell_texels.x, cell_texels.y) / 128.0);
	vec2 dist_edge = min(UV - cell_min, cell_max - UV) / max(px, vec2(0.00001));
	float edge_fade = smoothstep(0.0, 2.5, min(dist_edge.x, dist_edge.y));
	vec2 cell_uv = (UV - cell_min) / cell_size;
"""

const NEON_FRAG_DEFAULT := """
void fragment() {
""" + NEON_CELL_SETUP + """
	vec2 sample_center = clamp(UV, pad_min, pad_max);
	vec4 src = texture(TEXTURE, sample_center);
	float src_sat;
	vec4 ns = neon_extract(src, src_sat);
""" + NEON_GATHER_INLINE + """
	COLOR = compose_neon(src, ns, src_sat, core_fill, g_near, c_near, g_wide, c_wide, cell_uv, edge_fade, TIME * motion_scale, vec3(0.0), 0.0, 0.0, 1.0);
}
"""

const NEON_FRAG_HOLO := """
void fragment() {
""" + NEON_CELL_SETUP + """
	float t = TIME * motion_scale;
	float diag = (local_pos.x * 0.013 + local_pos.y * 0.016) - t * 0.42;
	vec3 holo = pow(clamp(rainbow(diag), 0.0, 1.0), vec3(1.38));
	float band = smoothstep(0.76, 0.98, sin(diag * 6.28318));
	vec2 sample_center = clamp(UV, pad_min, pad_max);
	vec4 src = texture(TEXTURE, sample_center);
	float src_sat;
	vec4 ns = neon_extract(src, src_sat);
""" + NEON_GATHER_INLINE + """
	COLOR = compose_neon(src, ns, src_sat, core_fill, g_near, c_near, g_wide, c_wide, cell_uv, edge_fade, t, holo, 0.96, band, 1.0);
}
"""

const NEON_FRAG_GOLD := """
void fragment() {
""" + NEON_CELL_SETUP + """
	float t = TIME * motion_scale;
	float sweep_phase = fract(t * 0.42) * 260.0 - 130.0;
	float dist = abs((local_pos.x + local_pos.y * 0.6) - sweep_phase);
	float glint = (1.0 - smoothstep(4.0, 22.0, dist)) * (0.45 + 0.55 * step(0.1, motion_scale));
	vec2 sample_center = clamp(UV, pad_min, pad_max);
	vec4 src = texture(TEXTURE, sample_center);
	float src_sat;
	vec4 ns = neon_extract(src, src_sat);
	float luma = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	vec3 gold_body = mix(vec3(0.56, 0.30, 0.02), vec3(1.0, 0.76, 0.06), smoothstep(0.12, 0.72, luma));
	vec4 gold_src = vec4(mix(src.rgb, gold_body, 0.92), src.a);
""" + NEON_GATHER_INLINE + """
	COLOR = compose_neon(gold_src, ns, src_sat, core_fill, g_near, c_near, g_wide, c_wide, cell_uv, edge_fade, t, vec3(1.0, 0.72, 0.04), 0.98, glint, 1.35);
}
"""

const NEON_FRAG_MISSING := """
void fragment() {
""" + NEON_CELL_SETUP + """
	float t = TIME * motion_scale;
	vec2 cell = floor(local_pos / 11.0);
	float chk = mod(cell.x + cell.y, 2.0);
	vec3 magenta = vec3(1.0, 0.06, 0.90);
	vec3 dark = vec3(0.14, 0.06, 0.22);
	float scan = 0.92 + 0.08 * sin(local_pos.y * 1.4 - t * 5.0);
	vec2 sample_center = clamp(UV, pad_min, pad_max);
	vec4 src = texture(TEXTURE, sample_center);
	float src_sat;
	vec4 ns = neon_extract(src, src_sat);
	vec4 pat_src = vec4(mix(dark, magenta, chk) * scan, src.a);
""" + NEON_GATHER_INLINE + """
	vec3 override_c = mix(vec3(0.52, 0.10, 0.96), magenta, chk);
	COLOR = compose_neon(pat_src, vec4(ns.rgb, ns.a * (0.42 + 0.58 * chk)), src_sat, core_fill, g_near, c_near, g_wide, c_wide, cell_uv, edge_fade, t, override_c, 0.96, 0.0, 1.0);
}
"""

const NEON_FRAG_GLITCH := """
void fragment() {
""" + NEON_CELL_SETUP + """
	float t = TIME * motion_scale;
	float g_pulse = smoothstep(0.84, 0.92, fract(t * 0.55)) * (1.0 - smoothstep(0.96, 1.0, fract(t * 0.55)));
	float row = floor(local_pos.y / 9.0);
	float h = fract(sin(row * 91.7 + floor(t * 14.0) * 13.3) * 43758.5);
	float shift = (h - 0.5) * 2.0 * g_pulse * px.x * 7.5;
	float split = (1.6 + 4.2 * g_pulse) * px.x;
	vec2 u_base = UV + vec2(shift, 0.0);
	float in_b = step(pad_min.x, u_base.x) * step(u_base.x, pad_max.x);
	vec2 u_r = u_base + vec2(split, 0.0);
	float in_r = step(pad_min.x, u_r.x) * step(u_r.x, pad_max.x);
	vec2 u_bl = u_base - vec2(split, 0.0);
	float in_bl = step(pad_min.x, u_bl.x) * step(u_bl.x, pad_max.x);
	vec4 base = texture(TEXTURE, clamp(u_base, pad_min, pad_max)) * in_b;
	vec4 sr = texture(TEXTURE, clamp(u_r, pad_min, pad_max)) * in_r;
	vec4 sb = texture(TEXTURE, clamp(u_bl, pad_min, pad_max)) * in_bl;
	vec4 src = vec4(vec3(sr.r, base.g, sb.b) * (0.94 + 0.06 * sin(local_pos.y * 1.8)), max(base.a, max(sr.a, sb.a) * 0.55));
	float src_sat;
	vec4 ns = neon_extract(src, src_sat);
	vec2 sample_center = clamp(u_base, pad_min, pad_max);
""" + NEON_GATHER_INLINE + """
	COLOR = compose_neon(src, ns, src_sat, core_fill, g_near, c_near, g_wide, c_wide, cell_uv, edge_fade, t, vec3(0.0), 0.0, g_pulse, 1.0);
}
"""

const NEON_FRAG_MOSAIC := """
void fragment() {
""" + NEON_CELL_SETUP + """
	vec2 step_uv = px * 6.5;
	vec2 q = cell_min + (floor((UV - cell_min) / step_uv) + 0.5) * step_uv;
	vec2 q_clamped = clamp(q, pad_min, pad_max);
	vec4 pix = texture(TEXTURE, q_clamped);
	vec4 fil = texture(TEXTURE, clamp(UV, pad_min, pad_max));
	vec4 src = mix(pix, fil, 0.28);
	src.a = max(pix.a, fil.a * 0.38);
	float src_sat;
	vec4 ns = neon_extract(src, src_sat);
	vec2 sample_center = q_clamped;
""" + NEON_GATHER_INLINE + """
	COLOR = compose_neon(src, ns, src_sat, core_fill, g_near, c_near, g_wide, c_wide, cell_uv, edge_fade, TIME * motion_scale, vec3(0.0), 0.0, 0.0, 1.0);
}
"""

static var _neon_shaders: Dictionary = {}
static var _neon_materials: Dictionary = {}


static func _neon_shader_for(finish_id: String, straight_alpha: bool = false) -> Shader:
	var mode := finish_id if finish_id in ["default", "holo", "gold", "missing", "glitch", "mosaic"] else "default"
	var key := mode + ("_straight" if straight_alpha else "_premul")
	if _neon_shaders.has(key):
		return _neon_shaders[key]
	var frag := NEON_FRAG_DEFAULT
	match mode:
		"holo": frag = NEON_FRAG_HOLO
		"gold": frag = NEON_FRAG_GOLD
		"missing": frag = NEON_FRAG_MISSING
		"glitch": frag = NEON_FRAG_GLITCH
		"mosaic": frag = NEON_FRAG_MOSAIC
	var sh := Shader.new()
	sh.code = (NEON_HEADER_STRAIGHT if straight_alpha else NEON_HEADER_PREMUL) + NEON_COMMON + frag
	_neon_shaders[key] = sh
	return sh


static func neon_material(finish_id: String, units: float, reduced: bool, grid_cells: float = 4.0, straight_alpha: bool = false) -> ShaderMaterial:
	var mode := finish_id if finish_id in ["default", "holo", "gold", "missing", "glitch", "mosaic"] else "default"
	var key := "%s/%.2f/%s/%.1f/%s" % [mode, maxf(0.5, units), str(reduced), grid_cells, str(straight_alpha)]
	if _neon_materials.has(key):
		return _neon_materials[key]
	var mat := ShaderMaterial.new()
	mat.shader = _neon_shader_for(mode, straight_alpha)
	mat.set_shader_parameter("unit_scale", maxf(0.5, units))
	mat.set_shader_parameter("motion_scale", 0.0 if reduced else 1.0)
	mat.set_shader_parameter("grid_cells", maxf(1.0, grid_cells))
	if mode != "default":
		mat.set_meta(&"m21_tube_finish", mode)
	mat.set_meta(&"m21_neon_shader", mode)
	_neon_materials[key] = mat
	return mat
