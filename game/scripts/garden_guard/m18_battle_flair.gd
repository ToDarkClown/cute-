extends RefCounted
## M18 Global Battle Flair:
## 1) Custom Projectile Rendering (slipper/brick, Chinese word barrage, coins)
## 2) Enemy KO Kill Effects (Merit +1, Comic DUANG!/寄!, Ascending Soul)
## 3) Global Cursor Trail & Click Ripple Overlay (pure non-blocking HUD layer)

const FONT_PATH := "res://assets/fonts/noto_sans_cjk_sc_regular.otf"
const PROJ_WORDS := ["打你", "退!", "走开", "吃招"]
const KO_DUANG_WORDS := ["DUANG!", "寄!", "KO!", "咚!"]

static var _bold: FontVariation


static func _font() -> Font:
	if _bold == null and ResourceLoader.exists(FONT_PATH):
		var f := load(FONT_PATH) as Font
		_bold = FontVariation.new()
		_bold.base_font = f
		_bold.variation_embolden = 0.72
	return _bold


static func _outlined_text(c: CanvasItem, pos: Vector2, text: String, sz: int, fill: Color, outline: Color) -> void:
	var f := _font()
	if f == null:
		return
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var base := Vector2(pos.x - w * 0.5, pos.y + sz * 0.34)
	for d in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(-1.5, -1.5), Vector2(1.5, 1.5)]:
		c.draw_string(f, base + d, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, outline)
	c.draw_string(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, fill)


static func _star4(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var rad := r if i % 2 == 0 else r * 0.34
		pts.append(at + Vector2.from_angle(float(i) * PI * 0.25) * rad)
	c.draw_colored_polygon(pts, col)


static func _heart(c: CanvasItem, at: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var t := TAU * float(i) / 16.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(at + Vector2(x, y) * (s / 17.0))
	c.draw_colored_polygon(pts, col)


# ------------------------------------------------------------------ 1. Custom Projectiles
static func draw_custom_shot(c: CanvasItem, skin_id: String, shot: Dictionary, head: Vector2, heading: float, progress: float, fade: float, shot_index: int) -> bool:
	if skin_id.is_empty() or String(shot.get("style", "")) == "mend":
		return false
	var ink := Color(0.20, 0.12, 0.08, fade)
	match skin_id:
		"m18_proj_slipper":
			var rot := heading + progress * 14.0
			c.draw_set_transform(head, rot, Vector2.ONE)
			if shot_index % 2 == 0:
				# Iconic spinning blue-and-white flip-flop slipper
				var sb := StyleBoxFlat.new()
				sb.bg_color = Color("4da6ff", fade)
				sb.border_color = ink
				sb.set_border_width_all(2)
				sb.set_corner_radius_all(6)
				c.draw_style_box(sb, Rect2(-5.5, -10.5, 11.0, 21.0))
				c.draw_rect(Rect2(-5.0, -2.5, 10.0, 5.0), Color(1, 1, 1, fade))
			else:
				# Spinning red brick
				c.draw_rect(Rect2(-9.0, -5.5, 18.0, 11.0), Color("cf593c", fade))
				c.draw_rect(Rect2(-9.0, -5.5, 18.0, 11.0), ink, false, 2.0)
				c.draw_line(Vector2(-3, -5.5), Vector2(-3, 5.5), Color("f2b99b", fade * 0.8), 1.4)
			c.draw_set_transform(Vector2.ZERO)
			return true
		"m18_proj_words":
			var word: String = PROJ_WORDS[posmod(shot_index, PROJ_WORDS.size())]
			_star4(c, head - Vector2.from_angle(heading) * 10.0, 5.0, Color("ffe86b", fade * 0.75))
			_outlined_text(c, head, word, 15, Color("ffe86b", fade), Color("8f1a22", fade))
			return true
		"m18_proj_coins":
			var spin_w := maxf(0.28, absf(cos(progress * 18.0)))
			_star4(c, head - Vector2.from_angle(heading) * 11.0, 4.5, Color("fff3a8", fade * 0.8))
			c.draw_set_transform(head, 0.0, Vector2(spin_w, 1.0))
			c.draw_circle(Vector2.ZERO, 7.2, Color("8a4f0a", fade), true, -1, true)
			c.draw_circle(Vector2.ZERO, 5.6, Color("ffd647", fade), true, -1, true)
			c.draw_circle(Vector2(-1.4, -1.6), 2.0, Color("fff8cf", fade), true, -1, true)
			c.draw_set_transform(Vector2.ZERO)
			return true
	return false


# ------------------------------------------------------------------ 2. Enemy KO Effects
class KOOverlay extends Node2D:
	const MAX_ITEMS := 12
	var items: Array[Dictionary] = []
	var reduced_motion := false
	var _counter := 0

	func clear() -> void:
		items.clear()
		queue_redraw()

	func spawn_ko(skin_id: String, at: Vector2, reduced: bool = false) -> void:
		if skin_id.is_empty():
			return
		reduced_motion = reduced
		if items.size() >= MAX_ITEMS:
			items.pop_front()
		_counter += 1
		items.append({
			"skin": skin_id,
			"pos": at,
			"age": 0.0,
			"dur": 0.85 if not reduced else 0.48,
			"seed": _counter,
		})
		queue_redraw()

	func advance(delta: float) -> void:
		if items.is_empty():
			return
		var dt := minf(delta, 0.08)
		var next: Array[Dictionary] = []
		for row in items:
			row.age = float(row.age) + dt
			if row.age < row.dur:
				next.append(row)
		items = next
		queue_redraw()

	func _draw() -> void:
		for row in items:
			var p := clampf(float(row.age) / maxf(0.01, float(row.dur)), 0.0, 1.0)
			var fade := 1.0 - smoothstep(0.62, 1.0, p)
			var pos: Vector2 = row.pos
			var skin := String(row.skin)
			var seed_i := int(row.seed)
			match skin:
				"m18_ko_merit":
					var rise := (0.0 if reduced_motion else 32.0 * ease(p, 0.45))
					var ring_r := 14.0 + p * 26.0
					draw_arc(pos, ring_r, 0, TAU, 28, Color("ffe266", fade * 0.85), 3.0, true)
					for k in 4:
						var a := float(k) * PI * 0.5 + p * 2.4
						_ko_star4(self, pos + Vector2.from_angle(a) * (ring_r * 0.85), 4.5 * fade, Color("fff3a6", fade))
					_ko_text(self, pos + Vector2(0, -18.0 - rise), "功德 +1", 20, Color("ffe359", fade), Color("4f290a", fade))
				"m18_ko_duang":
					var pop := 0.5 + 0.65 * ease(minf(1.0, p * 4.5), 0.35)
					var word: String = KO_DUANG_WORDS[posmod(seed_i, KO_DUANG_WORDS.size())]
					var burst := PackedVector2Array()
					for i in 14:
						var rad := (28.0 if i % 2 == 0 else 18.0) * pop
						burst.append(pos + Vector2(0, -14) + Vector2.from_angle(float(i) * TAU / 14.0) * rad)
					draw_colored_polygon(burst, Color("ff4757", fade * 0.92))
					burst.append(burst[0])
					draw_polyline(burst, Color("3b0a12", fade), 2.2, true)
					_ko_text(self, pos + Vector2(0, -14), word, roundi(19.0 * clampf(pop, 0.7, 1.15)), Color("ffeb59", fade), Color("3b0a12", fade))
				"m18_ko_soul":
					var lift := (6.0 if reduced_motion else 48.0 * p)
					var sway := 0.0 if reduced_motion else sin(p * 11.0 + float(seed_i)) * 7.0
					var at := pos + Vector2(sway, -14.0 - lift)
					draw_circle(at, 12.0, Color("dff7ff", fade * 0.9), true, -1, true)
					draw_colored_polygon(PackedVector2Array([at + Vector2(-12, 0), at + Vector2(12, 0), at + Vector2(9, 15), at + Vector2(3, 11), at + Vector2(-3, 16), at + Vector2(-9, 11)]), Color("dff7ff", fade * 0.9))
					draw_circle(at + Vector2(-4, -1), 2.0, Color("241715", fade), true, -1, true)
					draw_circle(at + Vector2(4, -1), 2.0, Color("241715", fade), true, -1, true)
					draw_set_transform(at + Vector2(0, -16), 0.0, Vector2(1.0, 0.36))
					draw_arc(Vector2.ZERO, 9.0, 0, TAU, 18, Color("ffe866", fade), 2.2, true)
					draw_set_transform(Vector2.ZERO)

	static func _ko_star4(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 8:
			pts.append(at + Vector2.from_angle(float(i) * PI * 0.25) * (r if i % 2 == 0 else r * 0.34))
		c.draw_colored_polygon(pts, col)

	static func _ko_text(c: CanvasItem, pos: Vector2, text: String, sz: int, fill: Color, outline: Color) -> void:
		var f: Font = load(FONT_PATH) as Font
		if f == null:
			return
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var base := Vector2(pos.x - w * 0.5, pos.y + sz * 0.34)
		for d in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
			c.draw_string(f, base + d, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, outline)
		c.draw_string(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, fill)


# ------------------------------------------------------------------ 3. Global Cursor Trail & Click Ripples
class CursorOverlay extends Control:
	const MAX_TRAIL := 24
	const MAX_RIPPLES := 6
	var skin_id := ""
	var reduced_motion := false
	var active_enabled := true
	var trail: Array[Dictionary] = []
	var ripples: Array[Dictionary] = []
	var _last_pos := Vector2(-999, -999)
	var _seed := 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func configure(id: String, enabled: bool, reduced: bool) -> void:
		skin_id = id
		active_enabled = enabled
		reduced_motion = reduced
		visible = enabled and not id.is_empty()
		if not visible:
			trail.clear()
			ripples.clear()

	func _input(event: InputEvent) -> void:
		if not active_enabled or skin_id.is_empty():
			return
		if event is InputEventMouseMotion and not reduced_motion:
			var p: Vector2 = event.position
			if p.distance_to(_last_pos) >= 14.0:
				_last_pos = p
				_seed += 1
				if trail.size() >= MAX_TRAIL:
					trail.pop_front()
				trail.append({"pos": p, "vel": Vector2(sin(float(_seed) * 2.7) * 14.0, 18.0 if skin_id == "m18_cursor_stars" else -16.0), "age": 0.0, "dur": 0.45, "size": 5.5 + float(_seed % 3) * 1.8, "seed": _seed})
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_seed += 1
			if ripples.size() >= MAX_RIPPLES:
				ripples.pop_front()
			ripples.append({"pos": event.position, "age": 0.0, "dur": 0.42 if not reduced_motion else 0.25, "seed": _seed})

	func _process(delta: float) -> void:
		if trail.is_empty() and ripples.is_empty():
			return
		var dt := minf(delta, 0.06)
		var nt: Array[Dictionary] = []
		for row in trail:
			row.age = float(row.age) + dt
			row.pos = Vector2(row.pos) + Vector2(row.vel) * dt
			if row.age < row.dur:
				nt.append(row)
		trail = nt
		var nr: Array[Dictionary] = []
		for row in ripples:
			row.age = float(row.age) + dt
			if row.age < row.dur:
				nr.append(row)
		ripples = nr
		queue_redraw()

	func _draw() -> void:
		if skin_id.is_empty():
			return
		var stars := skin_id == "m18_cursor_stars"
		for row in trail:
			var p := float(row.age) / maxf(0.01, float(row.dur))
			var a := (1.0 - p) * 0.92
			var col := (Color("ffe461", a) if int(row.seed) % 2 == 0 else Color("9eeeff", a)) if stars else (Color("ff7ab8", a) if int(row.seed) % 2 == 0 else Color("ffd6ea", a))
			if stars:
				_c_star4(self, row.pos, float(row.size) * (1.0 - p * 0.45), col)
			else:
				_c_heart(self, row.pos, float(row.size) * (1.0 - p * 0.35), col)
		for row in ripples:
			var p := float(row.age) / maxf(0.01, float(row.dur))
			var a := (1.0 - p) * 0.85
			var rad := 8.0 + p * 30.0
			draw_arc(row.pos, rad, 0, TAU, 28, Color("ffe461" if stars else "ff7ab8", a), 2.4, true)
			if not reduced_motion:
				var count := 6
				for i in count:
					var ang := float(i) * TAU / float(count) + float(row.seed) * 0.4
					var pt: Vector2 = Vector2(row.pos) + Vector2.from_angle(ang) * (rad * 1.15)
					if stars:
						_c_star4(self, pt, 5.2 * (1.0 - p * 0.5), Color("fff199", a))
					else:
						_c_heart(self, pt, 5.5 * (1.0 - p * 0.45), Color("ff99c8", a))

	static func _c_star4(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 8:
			pts.append(at + Vector2.from_angle(float(i) * PI * 0.25) * (r if i % 2 == 0 else r * 0.34))
		c.draw_colored_polygon(pts, col)

	static func _c_heart(c: CanvasItem, at: Vector2, s: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 16:
			var t := TAU * float(i) / 16.0
			pts.append(at + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * (s / 17.0))
		c.draw_colored_polygon(pts, col)
