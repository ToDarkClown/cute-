extends RefCounted
## M18 Dynamic QQ-Show renderer attached under an actor's AnimatedSprite2D.
## BackLayer (show_behind_parent = true): backdrop_fx, fake-PNG plate, rear orbit half.
## FrontLayer (show_behind_parent = false): front orbit half, weather_fx, overhead_fx.
## Pure Node2D drawing -> never enlarges S6 desktop pet mouse_passthrough_polygon.

const Motion = preload("res://scripts/garden_guard/m18_accessory_motion.gd")
const AbstractSkins18 = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const ShaderFinishes18 = preload("res://scripts/garden_guard/m18_shader_finishes.gd")
const FONT_PATH := "res://assets/fonts/noto_sans_cjk_sc_regular.otf"
const MOOD_LINES := ["摸鱼中...", "别打我", "稳住能赢", "下班没?", "想吃萝卜", "全村希望"]
const ORBIT_WORDS := ["摸", "鱼", "暴", "富"]
const DISCO_PALETTE := [Color("ff4fc3"), Color("4df2ff"), Color("ffe84d"), Color("78ff5e")]

static var _text_widths := {}
static var _badge_boxes := {}
static var _font: Font
static var _bold: FontVariation

static func _badge_style(key: String, bg: Color, edge: Color, radius: int) -> StyleBoxFlat:
	if not _badge_boxes.has(key):
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = edge
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(radius)
		_badge_boxes[key] = sb
	return _badge_boxes[key]

const DesktopFit = preload("res://scripts/garden_guard/m18_desktop_fit.gd")
var desktop_fit: DesktopFit
var body: AnimatedSprite2D
var back_layer: Node2D
var front_layer: Node2D
var neon_wing_layer: Node2D
var neon_copy_back: Node2D
var neon_copy_front: Node2D
var companion_id := ""
var weather_id := ""
var overhead_id := ""
var backdrop_id := ""
var fakepng := false
var clock := 0.0
var units := 1.0
var flip_x := 1.0
var reduced_motion := false
var compact_mode := false
var dense_wave := false
var in_battle := false
var enemy_wearer := false
var hp_ratio := 1.0
var _phase_seed := 0.0
var _dense_accum := 0.0
var _force_redraw := true
var motion := Motion.new()


class LayerCanvas extends Node2D:
	var owner_fx: RefCounted
	var is_front := false
	func _draw() -> void:
		if owner_fx != null and owner_fx.desktop_fit == null:
			if is_front:
				owner_fx._draw_front(self)
			else:
				owner_fx._draw_back(self)


class NeonPieceCanvas extends Node2D:
	var owner_fx: RefCounted
	var kind := ""
	func _draw() -> void:
		if owner_fx == null or owner_fx.desktop_fit != null:
			return
		match kind:
			"wing": owner_fx.motion.draw_wings(self)
			"copy_back": owner_fx.motion.draw_flight(self, false)
			"copy_front": owner_fx.motion.draw_flight(self, true)


static func _ensure_fonts() -> void:
	if _bold != null:
		return
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH) as Font
		_bold = FontVariation.new()
		_bold.base_font = _font
		_bold.variation_embolden = 0.65


func bind(sprite: AnimatedSprite2D) -> void:
	_ensure_fonts()
	body = sprite
	_phase_seed = float(posmod(sprite.get_instance_id(), 97)) * 0.17
	if not is_instance_valid(back_layer):
		back_layer = LayerCanvas.new()
		back_layer.name = "M18BackFX"
		back_layer.owner_fx = self
		back_layer.is_front = false
		back_layer.show_behind_parent = true
		body.add_child(back_layer)
	if not is_instance_valid(front_layer):
		front_layer = LayerCanvas.new()
		front_layer.name = "M18FrontFX"
		front_layer.owner_fx = self
		front_layer.is_front = true
		front_layer.show_behind_parent = false
		body.add_child(front_layer)
	if body.has_meta(&"m18_desktop_owner") and desktop_fit == null:
		desktop_fit = DesktopFit.new()
		desktop_fit.bind(self, body.get_meta(&"m18_desktop_owner"))


func configure(outfit: Dictionary) -> void:
	motion.configure(outfit)
	companion_id = String(outfit.get("companion_fx", ""))
	weather_id = String(outfit.get("weather_fx", ""))
	overhead_id = String(outfit.get("overhead_fx", ""))
	backdrop_id = String(outfit.get("backdrop_fx", ""))
	fakepng = String(outfit.get("color", "")) == "m18_finish_fakepng"
	var any_active := has_any()
	if is_instance_valid(back_layer):
		back_layer.visible = any_active
	if is_instance_valid(front_layer):
		front_layer.visible = any_active
	_sync_neon_pieces()
	redraw()


func _use_neon_wing() -> bool:
	return motion.styles.get("wing_fx", "") == "tube" and AbstractSkins18.tube_revision()


func _use_neon_copy() -> bool:
	return motion.styles.get("companion_fx", "") == "copy" and AbstractSkins18.tube_revision()


func _sync_neon_pieces() -> void:
	var want_wing := _use_neon_wing() and desktop_fit == null
	var want_copy := _use_neon_copy() and desktop_fit == null
	var straight := is_instance_valid(body) and body.get_viewport() != null and body.get_viewport().transparent_bg
	var mat: ShaderMaterial = ShaderFinishes18.neon_material("default", 1.0, reduced_motion, 1.0, straight) if (want_wing or want_copy) else null
	if want_wing and not is_instance_valid(neon_wing_layer) and is_instance_valid(back_layer):
		neon_wing_layer = NeonPieceCanvas.new()
		neon_wing_layer.name = "M18NeonWing"
		neon_wing_layer.owner_fx = self
		neon_wing_layer.kind = "wing"
		back_layer.add_child(neon_wing_layer)
	if is_instance_valid(neon_wing_layer):
		neon_wing_layer.visible = want_wing
		neon_wing_layer.material = mat if want_wing else null
	if want_copy and not is_instance_valid(neon_copy_back) and is_instance_valid(back_layer) and is_instance_valid(front_layer):
		neon_copy_back = NeonPieceCanvas.new()
		neon_copy_back.name = "M18NeonCopyBack"
		neon_copy_back.owner_fx = self
		neon_copy_back.kind = "copy_back"
		back_layer.add_child(neon_copy_back)
		neon_copy_front = NeonPieceCanvas.new()
		neon_copy_front.name = "M18NeonCopyFront"
		neon_copy_front.owner_fx = self
		neon_copy_front.kind = "copy_front"
		front_layer.add_child(neon_copy_front)
	for piece in [neon_copy_back, neon_copy_front]:
		if is_instance_valid(piece):
			piece.visible = want_copy
			piece.material = mat if want_copy else null


func has_any() -> bool:
	return not companion_id.is_empty() or not weather_id.is_empty() \
		or not overhead_id.is_empty() or not backdrop_id.is_empty() or fakepng or motion.styles.has("wing_fx")


func trigger_hit() -> void:
	motion.trigger_hit()
	redraw()


func _side_title() -> bool:
	return in_battle and dense_wave and enemy_wearer


func _storm_offset() -> Vector2:
	# Keep the center overhead lane for a title, or the real mechanic badge in
	# a crowd. Rain and lightning originate at their own relocated cloud.
	# The helicopter hovers by the rear shoulder even when no title is worn.
	if companion_id == "m18_comp_heli" and desktop_fit == null:
		return Vector2(62, 16)
	if overhead_id.is_empty():
		return Vector2.ZERO
	return Vector2(58 if _side_title() else -54, 22)


func set_combat_context(hp: float, battle: bool, compact: bool, dense: bool = false) -> void:
	hp_ratio = clampf(hp, 0.0, 1.0)
	if battle != in_battle or compact != compact_mode or dense != dense_wave:
		_force_redraw = true
	in_battle = battle
	compact_mode = compact
	dense_wave = dense


func sync(delta: float, paused: bool, reduced: bool, frame_units: float, origin: Vector2, flip: Vector2) -> void:
	if not has_any():
		return
	# Layer scale flips immediately. Refresh counter-flipped text on the same tick.
	if flip.x != flip_x or reduced != reduced_motion:
		_force_redraw = true
	reduced_motion = reduced
	units = maxf(0.5, frame_units)
	flip_x = flip.x
	if not paused and not reduced:
		clock += minf(delta, 0.08)
	if not motion.styles.is_empty():
		motion.sync(body, 0.0 if paused else minf(delta, 0.08), clock + _phase_seed,
			flip_x, in_battle and (compact_mode or dense_wave), reduced, units)
	var throttle_enemy := desktop_fit == null and in_battle and dense_wave and enemy_wearer and not _force_redraw
	var should_redraw := true
	if throttle_enemy:
		_dense_accum += maxf(delta, 0.0)
		if _dense_accum < (1.0 / 15.0):
			should_redraw = false
		else:
			_dense_accum = fmod(_dense_accum, 1.0 / 15.0)
	else:
		_dense_accum = 0.0
	for layer in [back_layer, front_layer]:
		if not is_instance_valid(layer):
			continue
		layer.visible = true
		layer.position = origin * flip
		layer.scale = Vector2(units * flip.x, units * flip.y)
		layer.self_modulate = body.self_modulate if is_instance_valid(body) else Color.WHITE
		if in_battle and dense_wave and enemy_wearer:
			layer.self_modulate.a *= .56
		if desktop_fit == null and should_redraw:
			layer.queue_redraw()
	if desktop_fit == null and (_use_neon_wing() or _use_neon_copy()):
		_sync_neon_pieces()
		if should_redraw:
			for piece in [neon_wing_layer, neon_copy_back, neon_copy_front]:
				if is_instance_valid(piece) and piece.visible:
					piece.queue_redraw()
	if should_redraw:
		_force_redraw = false
	if desktop_fit != null:
		desktop_fit.sync(self)


func redraw() -> void:
	_force_redraw = true
	if is_instance_valid(back_layer):
		back_layer.queue_redraw()
	if is_instance_valid(front_layer):
		front_layer.queue_redraw()
	for piece in [neon_wing_layer, neon_copy_back, neon_copy_front]:
		if is_instance_valid(piece) and piece.visible:
			piece.queue_redraw()


func _draw_text_upright(c: CanvasItem, pos: Vector2, text: String, sz: int, fill: Color, outline: Color) -> void:
	if _bold == null:
		return
	# Cache only this small fixed vocabulary (digits, labels and four glyphs).
	var label_key := text+":"+str(sz)
	if not _text_widths.has(label_key):
		_text_widths[label_key] = _bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	var w := float(_text_widths[label_key])
	c.draw_set_transform(pos, 0.0, Vector2(flip_x, 1.0))
	var base := Vector2(-w * 0.5, sz * 0.34)
	if outline.a > 0.01:
		c.draw_string_outline(_bold, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 1, outline)
	c.draw_string(_bold, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, fill)
	c.draw_set_transform(Vector2.ZERO)


# Unit stamps: preserve the star/heart silhouettes with AA, but submit a single
# textured rect rather than reconstructing and tessellating every small particle.
static var _shape_stamps := {}
static func _stamp(kind: String) -> Texture2D:
	if _shape_stamps.has(kind):
		return _shape_stamps[kind]
	var pts := PackedVector2Array()
	var n := 8 if kind=="star" else 16
	for i in n:
		var t := TAU*i/n
		if kind=="star":
			pts.append(Vector2.from_angle(t)*(1.0 if i%2==0 else 0.34))
		else:
			var x := 16.0*pow(sin(t),3.0)
			var y := -(13.0*cos(t)-5.0*cos(2*t)-2.0*cos(3*t)-cos(4*t))
			pts.append(Vector2(x,y)/17.0)
	var img := Image.create_empty(48,48,false,Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var coverage := 0.0
			for sample: Vector2 in [Vector2(0.25,0.25),Vector2(0.75,0.25),Vector2(0.25,0.75),Vector2(0.75,0.75)]:
				if Geometry2D.is_point_in_polygon((Vector2(x,y)+sample-Vector2(24,24))/23.0,pts):
					coverage += 0.25
			img.set_pixel(x,y,Color(1,1,1,coverage))
	var tex := ImageTexture.create_from_image(img)
	_shape_stamps[kind] = tex
	return tex


static func _star4(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	var ext := Vector2.ONE*(r*24.0/23.0)
	c.draw_texture_rect(_stamp("star"),Rect2(at-ext,ext*2.0),false,col)


static func _heart(c: CanvasItem, at: Vector2, s: float, col: Color) -> void:
	var ext := Vector2.ONE*(s*24.0/23.0)
	c.draw_texture_rect(_stamp("heart"),Rect2(at-ext,ext*2.0),false,col)


# ------------------------------------------------------------------ Back Layer
func _draw_back(c: CanvasItem) -> void:
	if fakepng:
		_draw_fakepng_plate(c)
	if motion.styles.has("backdrop_fx"):
		motion.draw_base(c)
	elif not backdrop_id.is_empty():
		_draw_backdrop(c, backdrop_id)
	if not _use_neon_wing():
		motion.draw_wings(c)
	if motion.styles.has("companion_fx"):
		if not _use_neon_copy():
			motion.draw_flight(c, false)
	elif not companion_id.is_empty():
		_draw_companion(c, companion_id, false)


func _draw_fakepng_plate(c: CanvasItem) -> void:
	var rect := Rect2(-46, -46, 92, 92)
	var cell := 11.5
	for gy in 8:
		for gx in 8:
			var light := (gx + gy) % 2 == 0
			c.draw_rect(Rect2(rect.position.x + gx * cell, rect.position.y + gy * cell, cell, cell),
				Color("ededed", 0.92) if light else Color("bebebe", 0.92))
	c.draw_rect(rect, Color("666666", 0.85), false, 1.8)
	_draw_text_upright(c, Vector2(-28, -36), "PNG", 9, Color("444444"), Color.WHITE)


func _draw_backdrop(c: CanvasItem, id: String) -> void:
	var alpha := 0.42 if (in_battle and compact_mode) else 0.92
	var t := clock + _phase_seed
	match id:
		"m18_back_magic":
			c.draw_set_transform(Vector2(0, 44), 0.0, Vector2(1.0, 0.36))
			c.draw_circle(Vector2.ZERO, 50.0, Color("5bc8ff", 0.14 * alpha), true, -1, true)
			c.draw_arc(Vector2.ZERO, 48.0, 0, TAU, 36, Color("82d8ff", 0.88 * alpha), 2.4, true)
			c.draw_arc(Vector2.ZERO, 37.0, 0, TAU, 32, Color("ffe880", 0.72 * alpha), 1.6, true)
			for off in [t * 0.75, t * 0.75 + PI / 3.0]:
				var tri := PackedVector2Array()
				for i in 4:
					tri.append(Vector2.from_angle(off + float(i) * TAU / 3.0) * 44.0)
				c.draw_polyline(tri, Color("a8e8ff", 0.78 * alpha), 1.8, true)
			c.draw_set_transform(Vector2.ZERO)
		"m18_back_disco":
			c.draw_set_transform(Vector2(0, 44), 0.0, Vector2(1.0, 0.38))
			var beat := int(floor(t * 2.6))
			for gy in range(-1, 2):
				for gx in range(-1, 2):
					var col: Color = DISCO_PALETTE[posmod(gx + gy * 2 + beat, 4)]
					c.draw_rect(Rect2(gx * 24 - 11, gy * 24 - 11, 22, 22), Color(col.r, col.g, col.b, 0.68 * alpha))
			c.draw_rect(Rect2(-38, -38, 76, 76), Color(1, 1, 1, 0.6 * alpha), false, 2.0)
			c.draw_set_transform(Vector2.ZERO)
		"m18_back_buddha":
			var ctr := Vector2(0, -4)
			var rays := 10
			for i in rays:
				var a := t * 0.55 + float(i) * TAU / float(rays)
				var p := PackedVector2Array([ctr, ctr + Vector2.from_angle(a - 0.13) * 64.0, ctr + Vector2.from_angle(a + 0.13) * 64.0])
				c.draw_colored_polygon(p, Color("ffe066", 0.34 * alpha))
			c.draw_circle(ctr, 26.0, Color("fff5c2", 0.28 * alpha), true, -1, true)
		"m18_back_cloud":
			var bob := sin(t * 2.2) * 2.5
			var base := Vector2(0, 45 + bob)
			for p in [[Vector2(-26, 2), 16.0], [Vector2(0, -4), 21.0], [Vector2(26, 2), 16.0], [Vector2(-12, 6), 15.0], [Vector2(14, 6), 15.0]]:
				c.draw_circle(base + p[0], p[1], Color("fff9eb", 0.92 * alpha), true, -1, true)
				c.draw_arc(base + p[0], p[1], 0, TAU, 18, Color("e8b95b", 0.65 * alpha), 1.6, true)


# ------------------------------------------------------------------ Front Layer
func _draw_front(c: CanvasItem) -> void:
	if motion.styles.has("companion_fx"):
		if not _use_neon_copy():
			motion.draw_flight(c, true)
	elif not companion_id.is_empty():
		_draw_companion(c, companion_id, true)
	if not weather_id.is_empty():
		_draw_weather(c, weather_id)
	if not (_side_title() and compact_mode):
		if motion.styles.has("overhead_fx"):
			motion.draw_title(c, _side_title())
		elif not overhead_id.is_empty():
			_draw_overhead(c, overhead_id)


# ------------------------------------------------------------------ Companion (3D Orbit Split)
func _draw_companion(c: CanvasItem, id: String, front_pass: bool) -> void:
	var t := clock + _phase_seed
	match id:
		"m18_comp_fairy":
			var ang := t * 2.1
			var depth := sin(ang)
			if (depth >= 0.0) != front_pass:
				return
			var pos := Vector2(cos(ang) * 52.0, -14.0 + sin(ang * 2.0) * 14.0 + depth * 8.0)
			var sc := 1.08 if front_pass else 0.82
			# Stardust trail behind fairy
			for k in range(1, 5):
				var pa := ang - float(k) * 0.22
				var tp := Vector2(cos(pa) * 52.0, -14.0 + sin(pa * 2.0) * 14.0 + sin(pa) * 8.0)
				_star4(c, tp, (4.8 - float(k) * 0.8) * sc, Color("fff399", 0.72 - float(k) * 0.14))
			var flap := sin(t * 18.0) * 5.0
			c.draw_colored_polygon(PackedVector2Array([pos, pos + Vector2(-13, -11 + flap) * sc, pos + Vector2(-15, 2) * sc]), Color("8be9ff", 0.88))
			c.draw_colored_polygon(PackedVector2Array([pos, pos + Vector2(13, -11 + flap) * sc, pos + Vector2(15, 2) * sc]), Color("8be9ff", 0.88))
			c.draw_circle(pos, 11.0 * sc, Color("fff399", 0.34), true, -1, true)
			c.draw_circle(pos, 6.2 * sc, Color("fff7b8"), true, -1, true)
			c.draw_circle(pos, 3.2 * sc, Color.WHITE, true, -1, true)
		"m18_comp_planets":
			var specs := [
				[0.0, 1.7, 50.0, 16.0, -16.0, Color("7cc8ff"), 6.5],
				[2.1, 2.2, 46.0, 20.0, 6.0, Color("ff99cc"), 5.8],
				[4.2, 1.4, 54.0, 14.0, -28.0, Color("ffe270"), 5.2],
			]
			for sp in specs:
				var a := t * float(sp[1]) + float(sp[0])
				var d := sin(a)
				if (d >= 0.0) != front_pass:
					continue
				var pos := Vector2(cos(a) * float(sp[2]), float(sp[4]) + d * float(sp[3]))
				var r := float(sp[6]) * (1.08 if front_pass else 0.80)
				c.draw_circle(pos, r + 1.5, Color("2e1d26", 0.7), true, -1, true)
				c.draw_circle(pos, r, sp[5], true, -1, true)
				c.draw_circle(pos + Vector2(-r * 0.28, -r * 0.28), r * 0.32, Color.WHITE, true, -1, true)
		"m18_comp_ufo":
			var a := t * 1.45
			var d := sin(a)
			if (d >= 0.0) != front_pass:
				return
			var pos := Vector2(cos(a) * 52.0, -34.0 + d * 11.0)
			var sc := 1.06 if front_pass else 0.84
			if front_pass and cos(a) > -0.35 and cos(a) < 0.35:
				c.draw_colored_polygon(PackedVector2Array([pos + Vector2(-6, 5), pos + Vector2(6, 5), pos + Vector2(22, 54), pos + Vector2(-22, 54)]), Color("6fffb0", 0.22))
			c.draw_circle(pos + Vector2(0, -4) * sc, 8.0 * sc, Color("a8f5ff"), true, -1, true)
			c.draw_set_transform(pos, 0.0, Vector2(sc, sc * 0.42))
			c.draw_circle(Vector2.ZERO, 16.0, Color("3b4654"), true, -1, true)
			c.draw_circle(Vector2.ZERO, 14.0, Color("cfdbe6"), true, -1, true)
			c.draw_set_transform(Vector2.ZERO)
			for lx in [-7.0, 0.0, 7.0]:
				c.draw_circle(pos + Vector2(lx, 1) * sc, 2.2 * sc, Color("6fffb0"), true, -1, true)
		"m18_comp_mosquito":
			for idx in 2:
				var a := t * (3.6 + float(idx) * 0.9) + float(idx) * PI
				var d := sin(a)
				if (d >= 0.0) != front_pass:
					continue
				var pos := Vector2(cos(a) * (46.0 + float(idx) * 8.0), -18.0 + sin(a * 3.0) * 14.0)
				for k in range(1, 4):
					var pa := a - float(k) * 0.16
					var tp := Vector2(cos(pa) * (46.0 + float(idx) * 8.0), -18.0 + sin(pa * 3.0) * 14.0)
					c.draw_circle(tp, 1.4, Color("3a3532", 0.55 - float(k) * 0.14), true, -1, true)
				var wf := sin(t * 36.0 + float(idx)) * 3.0
				c.draw_circle(pos + Vector2(-4, -4 + wf), 4.0, Color(1, 1, 1, 0.85), true, -1, true)
				c.draw_circle(pos + Vector2(4, -4 - wf), 4.0, Color(1, 1, 1, 0.85), true, -1, true)
				c.draw_circle(pos, 3.2, Color("26201e"), true, -1, true)
		"m18_comp_words":
			for idx in 4:
				var a := t * 1.55 + float(idx) * PI * 0.5
				var d := sin(a)
				if (d >= 0.0) != front_pass:
					continue
				var pos := Vector2(cos(a) * 52.0, -4.0 + d * 16.0)
				var sz := 16 if front_pass else 12
				var col := Color("ffe35c") if front_pass else Color("d9b85c", 0.78)
				_draw_text_upright(c, pos, ORBIT_WORDS[idx], sz, col, Color("4a1814"))


# ------------------------------------------------------------------ Weather / Falling QQ-Show
func _draw_weather(c: CanvasItem, id: String) -> void:
	var t := clock + _phase_seed
	var count := 9
	if in_battle and compact_mode:
		count = 3
	elif dense_wave:
		count = 5
	match id:
		"m18_weather_stars":
			for i in count:
				var p := fposmod(t * (0.48 + float(i % 3) * 0.14) + float(i) * 0.19, 1.0)
				var x := sin(float(i) * 4.7 + p * 3.0) * 44.0
				var y := lerpf(-66.0, 48.0, p)
				var a := sin(p * PI) * (0.65 + 0.35 * sin(t * 7.0 + float(i)))
				var r := 4.5 + float(i % 3) * 2.2
				_star4(c, Vector2(x, y), r, Color("ffe866", a) if i % 2 == 0 else Color(1, 1, 1, a))
		"m18_weather_money":
			for i in count:
				var p := fposmod(t * (0.42 + float(i % 3) * 0.12) + float(i) * 0.23, 1.0)
				var x := sin(float(i) * 3.3 + p * 5.0) * 46.0
				var y := lerpf(-66.0, 48.0, p)
				var a := sin(p * PI)
				if i % 2 == 0:
					c.draw_set_transform(Vector2(x, y), sin(p * 8.0 + float(i)) * 0.65, Vector2.ONE)
					c.draw_rect(Rect2(-7, -4, 14, 8), Color("4fd165", a))
					c.draw_rect(Rect2(-7, -4, 14, 8), Color("195c26", a), false, 1.2)
					c.draw_set_transform(Vector2.ZERO)
				else:
					c.draw_circle(Vector2(x, y), 4.8, Color("ffd952", a), true, -1, true)
					c.draw_arc(Vector2(x, y), 4.8, 0, TAU, 12, Color("8a500c", a), 1.2, true)
		"m18_weather_storm":
			var offset := _storm_offset()
			var cloud := Vector2(0, -64 + (0.0 if reduced_motion else sin(t*2.0)*2.0)) + offset
			for cp in [[Vector2(-15, 2), 11.0], [Vector2(0, -3), 14.0], [Vector2(15, 2), 11.0]]:
				c.draw_circle(cloud + cp[0], cp[1], Color("5a6f8a", 0.94), true, -1, true)
			var drops := mini(count, 6)
			for i in drops:
				var p := fposmod(t * 1.65 + float(i) * 0.17, 1.0)
				var rx := -20.0 + float(i) * 8.0 - p * 8.0
				var ry := lerpf(-52.0, 42.0, p)
				c.draw_line(Vector2(rx, ry)+offset, Vector2(rx - 3.0, ry + 8.0)+offset, Color("8cd8ff", sin(p * PI) * 0.9), 1.8, true)
			if not reduced_motion and fposmod(t, 2.8) < 0.18:
				var bolt := PackedVector2Array([cloud + Vector2(2, 6), cloud + Vector2(-6, 22), cloud + Vector2(3, 22), cloud + Vector2(-4, 40)])
				c.draw_polyline(bolt, Color("fff059"), 2.8, true)
		"m18_weather_matrix":
			for i in count:
				var p := fposmod(t * (0.65 + float(i % 3) * 0.16) + float(i) * 0.15, 1.0)
				var x := -42.0 + float(i) * (84.0 / maxf(1.0, float(count - 1)))
				var y := lerpf(-64.0, 46.0, p)
				var ch := "1" if (i + int(t * 5.0)) % 2 == 0 else "0"
				_draw_text_upright(c, Vector2(x, y), ch, 11, Color("3dff8b", sin(p * PI)), Color("092b18", sin(p * PI)))
		"m18_weather_hearts":
			for i in count:
				var p := fposmod(t * (0.45 + float(i % 3) * 0.1) + float(i) * 0.21, 1.0)
				var x := sin(float(i) * 5.1 + p * 4.0) * 42.0
				var y := lerpf(40.0, -68.0, p)
				var a := sin(p * PI)
				_heart(c, Vector2(x, y), 5.5 + float(i % 3) * 1.8, Color("ff7eb8" if i % 2 == 0 else "ffc2e0", a))


# ------------------------------------------------------------------ Overhead Floating (Zero Hat-Fit Issues!)
func _draw_overhead(c: CanvasItem, id: String) -> void:
	var t := clock + _phase_seed
	var sc := 0.84 if (in_battle and compact_mode) else 1.0
	var top := Vector2(0, -68.0 + (0.0 if reduced_motion else sin(t*2.4)*2.2))
	if _side_title():
		top = Vector2(-31,-35)
		sc *= 0.82
	match id:
		"m18_over_vip", "m18_over_boss":
			var is_vip := id == "m18_over_vip"
			var text := "尊贵VIP8" if is_vip else "村口一霸"
			var bg := Color("33101a", 0.92) if is_vip else Color("2b190d", 0.92)
			var edge := Color("ff596c") if is_vip else Color("ff8c29")
			var txt_col := Color("ffe875") if is_vip else Color("fff3c4")
			var hw := 36.0 * sc
			var hh := 11.5 * sc
			var rect := Rect2(top.x - hw, top.y - hh, hw * 2.0, hh * 2.0)
			var sb := _badge_style("vip" if is_vip else "boss", bg, edge, 10)
			c.draw_style_box(sb, rect)
			# Sweeping shimmer streak
			if not reduced_motion:
				var sweep := lerpf(-hw + 6.0, hw - 6.0, fposmod(t * 0.55, 1.0))
				c.draw_line(Vector2(top.x + sweep - 4.0, top.y - hh + 2.0), Vector2(top.x + sweep + 4.0, top.y + hh - 2.0), Color(1, 1, 1, 0.35), 4.0, true)
			_draw_text_upright(c, top, text, roundi(12.0 * sc), txt_col, Color("240a0e"))
		"m18_over_wifi":
			var bars := 3 if hp_ratio > 0.6 else (2 if hp_ratio > 0.3 else 1)
			var bar_col := Color("4ee37a") if bars == 3 else (Color("ffb84d") if bars == 2 else Color("ff4747"))
			if bars == 1 and not reduced_motion and fposmod(t * 3.5, 1.0) > 0.5:
				bar_col.a = 0.25
			var rect := Rect2(top.x - 18.0 * sc, top.y - 9.0 * sc, 32.0 * sc, 18.0 * sc)
			c.draw_rect(rect, Color("1a2621", 0.9))
			c.draw_rect(rect, Color.WHITE, false, 1.8)
			c.draw_rect(Rect2(rect.end.x, top.y - 4.0 * sc, 4.0 * sc, 8.0 * sc), Color.WHITE)
			for i in bars:
				c.draw_rect(Rect2(rect.position.x + (3.0 + float(i) * 9.5) * sc, rect.position.y + 3.0 * sc, 7.2 * sc, 12.0 * sc), bar_col)
		"m18_over_mood":
			var idx := posmod(int(floor(t * 0.22)), MOOD_LINES.size())
			var line: String = MOOD_LINES[idx]
			var hw := 34.0 * sc
			var hh := 11.0 * sc
			var sb := _badge_style("mood", Color("fffbf0", 0.95), Color("5c4230"), 9)
			c.draw_style_box(sb, Rect2(top.x - hw, top.y - hh, hw * 2.0, hh * 2.0))
			c.draw_colored_polygon(PackedVector2Array([Vector2(top.x - 4, top.y + hh), Vector2(top.x + 4, top.y + hh), Vector2(top.x, top.y + hh + 5)]), Color("5c4230"))
			_draw_text_upright(c, top, line, roundi(11.0 * sc), Color("4a3122"), Color.TRANSPARENT)
		"m18_over_halo":
			var pulse := 1.0 + sin(t * 3.2) * 0.06
			c.draw_set_transform(top + Vector2(0, 6), 0.0, Vector2(sc * pulse, sc * 0.36 * pulse))
			c.draw_arc(Vector2.ZERO, 24.0, 0, TAU, 28, Color("ffe770", 0.35), 7.5, true)
			c.draw_arc(Vector2.ZERO, 24.0, 0, TAU, 28, Color("fff08a"), 3.6, true)
			c.draw_arc(Vector2.ZERO, 24.0, 0, TAU, 28, Color.WHITE, 1.5, true)
			c.draw_set_transform(Vector2.ZERO)
