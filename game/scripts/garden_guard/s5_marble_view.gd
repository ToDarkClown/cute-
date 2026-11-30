extends Control
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const CoinFormat = preload("res://scripts/garden_guard/economy/rules.gd")
## Presentation for 连珠小径. The activity owns every rule; this view only plays
## back numbered events and draws the garden the chain travels through.

const Rules = preload("res://scripts/garden_guard/s5_marble.gd")
const MarbleLevels = preload("res://scripts/garden_guard/s5_marble_levels.gd")
const Track = Rules.Track

const FIELD := Rect2(13, 56, 454, 283)
const INK := Color("3f3126")
const MUTED := Color("6b5a45")
const GOLD := Color("f4c15c")
const COLORS := [Color("e05a4c"), Color("4f97d6"), Color("57a862"),
	Color("e6b23c"), Color("9670cb"), Color("e08a3c")]
const SHADE := [Color("8d2f28"), Color("2c6394"), Color("2f6b39"),
	Color("98701d"), Color("5e4489"), Color("96501f")]
const SPECIAL_TINT := [Color("e05a4c"), Color("6f7480"), Color("9fd4e6"), Color("8fd6c4")]
const BEAD_SIZE := 96
const PITCH := Rules.PITCH
const TARGET := Vector2(341, 24)
const FX := 72
const PARTICLES := 128
const COINS := 8

## Launcher rig, measured from the pivot in the barrel's own frame.
const BARREL_MOUTH := 38.0
const BEAD_SEAT := 38.0
const CRADLE := Vector2(46, 7)
const RECOIL_DIST := 5.0
const RECOIL_OUT := 0.05
const RECOIL_BACK := 0.15
const RELOAD_TIME := 0.17
const SWAP_TIME := 0.16

static var _textures: Dictionary = {}
static var _gloss: Texture2D

var activity: Dictionary
var font: Font
var reduced := false
var audio_ref: Node
var route: Dictionary = {}
var last_aim := Vector2.INF
var seen := 0
var quote := 0
var shown_coin := 0.0
var coin_anim := 1.0
var coin_from := 0
var coin_to := 0
var recoil_age := 99.0
var flash := 0.0
var swap_time := 0.0
var load_age := 1.0
var shake := 0.0
var danger_pulse := 0.0
var banner := ""
var banner_kind := ""
var banner_time := 0.0
var clock := 0.0
var combo_time := 0.0
var combo_value := 0
var combo_score := 0
var last_second := -1
var last_modes := -1
var vis: Dictionary = {}
var inserts: Dictionary = {}
var ins_time: Dictionary = {}
var shot_at := Vector2.INF
var shot_age := 0.0
var chain_count := 0
var squeezes: Array[Dictionary] = []
var ghosts: Array[Dictionary] = []

var backdrop := Node2D.new()
var live := Node2D.new()
var bead_layer := Node2D.new()
## The launcher sits above the beads but is redrawn only when it actually
## moves, which keeps an idle cabinet cheap.
var rig := Node2D.new()
var front := Node2D.new()
var rig_key := 1e30
var effects: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var coins: Array[Dictionary] = []
var effect_index := 0
var particle_index := 0
var coin_index := 0
var panels := {}
## Level result layer: drawn above everything, with real buttons under it.
var overlay := Node2D.new()
var result_buttons: Array[Button] = []
var next_button: Button
var retry_button: Button
var exit_button: Button
var exit_cb: Callable = Callable()
var level_seen := -1
var combos_done := 0
var pop_total := 0

func configure(a: Dictionary, face: Font, reward: int) -> void:
	activity = a
	font = face
	seen = a.event_seq
	quote = reward
	shown_coin = reward
	coin_to = reward
	load_age = 1.0
	recoil_age = 99.0
	shot_at = Vector2.INF

## The track of the level currently on screen. Cached inside the rules module.
func track() -> Dictionary:
	return Rules.track_data(activity)

func launcher() -> Vector2:
	return Rules.launcher(activity)

func wave_count() -> int:
	return maxi(1, MarbleLevels.waves_of(Rules.level_config(activity)).size())

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size.x < 1.0 or size.y < 1.0:
		size = Vector2(480, 400)
	# The cabinet is a screen: a marble that leaves the field must not paint over
	# the frame or the window behind it.
	clip_contents = true
	add_child(backdrop)
	backdrop.draw.connect(draw_backdrop)
	add_child(live)
	live.draw.connect(draw_live)
	add_child(bead_layer)
	bead_layer.draw.connect(draw_beads)
	add_child(rig)
	rig.draw.connect(draw_rig)
	add_child(front)
	front.draw.connect(draw_front)
	for i in range(FX):
		effects.append({"kind": "", "age": 0.0, "life": 0.0, "at": Vector2.ZERO, "delay": 0.0,
			"color": 0, "value": 0, "tier": 0, "text": "", "from": Vector2.ZERO, "size": 0.0})
	for i in range(PARTICLES):
		particles.append({"kind": 0, "age": 0.0, "life": 0.0, "at": Vector2.ZERO,
			"velocity": Vector2.ZERO, "spin": 0.0, "size": 0.0, "tint": Color.WHITE,
			"delay": 0.0})
	for i in range(COINS):
		coins.append({"age": 0.0, "life": 0.0, "delay": 0.0, "from": Vector2.ZERO})
	add_child(overlay)
	overlay.draw.connect(draw_overlay)
	overlay.visible = false
	build_result_buttons()
	backdrop.queue_redraw()
	front.queue_redraw()
	bead_layer.queue_redraw()

## The three decisions a finished level offers. They are real buttons so the
## cabinet's own pointer routing keeps working; the card itself is painted.
func build_result_buttons() -> void:
	next_button = result_button("下一关", Rect2(84, 286, 146, 36), func(): _advance(), true)
	retry_button = result_button("重试本关", Rect2(84, 286, 146, 36), func(): _retry(), true)
	exit_button = result_button("返回小院", Rect2(250, 286, 146, 36), func(): _exit(), false)

func result_button(text: String, rect: Rect2, action: Callable, primary: bool) -> Button:
	var node := Button.new()
	node.text = text
	node.position = rect.position
	node.size = rect.size
	node.focus_mode = Control.FOCUS_NONE
	node.add_theme_font_size_override("font_size", 15)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("e4eacb") if primary else Color("f6e7c6")
	style.border_color = Color("818e56") if primary else Color("a8793c")
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.shadow_color = Color(0.24, 0.17, 0.09, 0.22)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 2)
	node.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate()
	hover.bg_color = Color("d5e0b4") if primary else Color("ffefd2")
	hover.border_color = Color("68763e") if primary else Color("8a5a24")
	node.add_theme_stylebox_override("hover", hover)
	var pressed := style.duplicate()
	pressed.bg_color = Color("c8d39c") if primary else Color("e8d3a9")
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_color_override("font_color", Color("4a3118"))
	node.add_theme_color_override("font_hover_color", Color("3a2410"))
	node.pressed.connect(action)
	node.visible = false
	add_child(node)
	result_buttons.append(node)
	return node

func _advance() -> void:
	if Rules.next_level(activity):
		reset_level_view()
		audio("stage", 0)

func _retry() -> void:
	if Rules.retry_level(activity):
		reset_level_view()
		audio("stage", 0)

func _exit() -> void:
	if not activity.ended:
		Rules.finish(activity, bool(activity.get("level_done", false)))
	if exit_cb.is_valid():
		exit_cb.call()

## Clears everything that belongs to the map that just left the screen.
func reset_level_view() -> void:
	vis.clear()
	inserts.clear()
	ins_time.clear()
	ghosts.clear()
	squeezes.clear()
	for effect in effects:
		effect.life = 0.0
	for particle in particles:
		particle.life = 0.0
	for coin in coins:
		coin.life = 0.0
	combo_time = 0.0
	combo_value = 0
	combo_score = 0
	banner = ""
	banner_time = 0.0
	chain_count = 0
	level_seen = -1
	shot_at = Vector2.INF
	shot_age = 0.0
	backdrop.queue_redraw()
	live.queue_redraw()
	bead_layer.queue_redraw()
	front.queue_redraw()
	rig.queue_redraw()

# ---------------------------------------------------------------- materials

## Two layers per bead: a surface that can spin with the roll, and one fixed
## specular sheet that keeps the light in the upper left no matter how far the
## bead has travelled. `bead_texture` bakes both together for still images.
static func bead_texture(color: int, special: int = 0) -> Texture2D:
	return _bake(color, special, true)

static func bead_surface(color: int, special: int = 0) -> Texture2D:
	return _bake(color, special, false)

static func _bake(color: int, special: int, glossy: bool) -> Texture2D:
	var key := "%d|%d|%d" % [color, special, 1 if glossy else 0]
	if _textures.has(key):
		return _textures[key]
	var image := Image.create(BEAD_SIZE, BEAD_SIZE, false, Image.FORMAT_RGBA8)
	var tint: Color = COLORS[clampi(color, 0, COLORS.size() - 1)]
	var body_tint := tint
	var light := Vector3(-0.40, -0.50, 0.77).normalized()
	var half := (light + Vector3(0, 0, 1)).normalized()
	var pixel := 2.0 / BEAD_SIZE
	var bounce := Vector3(0.24, 0.90, 0.36).normalized()
	for y in range(BEAD_SIZE):
		for x in range(BEAD_SIZE):
			var u := (float(x) + 0.5) / BEAD_SIZE * 2.0 - 1.0
			var v := (float(y) + 0.5) / BEAD_SIZE * 2.0 - 1.0
			var r2 := u * u + v * v
			if r2 >= 1.0:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var r := sqrt(r2)
			var z := sqrt(maxf(0.0, 1.0 - r2))
			var normal := Vector3(u, v, z)
			var diffuse: float = clampf(normal.dot(light), 0.0, 1.0)
			var facing: float = clampf(normal.dot(half), 0.0, 1.0)
			var tight: float = pow(facing, 220.0)
			var soft: float = pow(facing, 14.0)
			var body: Color = body_tint * (0.54 + 0.62 * diffuse)
			body += body_tint.darkened(0.45) * (1.0 - z) * 0.30
			body += body_tint * 0.14 * clampf(normal.dot(bounce), 0.0, 1.0)
			body = body.lerp(body_tint.lightened(0.42), pow(1.0 - r2, 2.6) * 0.26)
			# A cool rim light on the shadow side keeps the volume readable.
			var rim_light: float = pow(clampf(normal.dot(Vector3(-0.72, 0.62, 0.30).normalized()), 0.0, 1.0), 3.0)
			body += body_tint.lightened(0.55) * rim_light * smoothstep(0.55, 0.98, r) * 0.45
			var emblem := motif(color, special, u * 1.55, v * 1.55) * z
			if emblem < 0.0:
				body = body.darkened(0.24 * minf(1.0, -emblem * 12.0 + 0.45))
			body += Color(1.0, 0.99, 0.94) * smoothstep(0.02, 0.0, absf(emblem)) * 0.07 * z
			var colour := body
			if glossy:
				colour += Color(1.0, 0.99, 0.95) * (tight * 0.75 + soft * 0.16)
			var rim: float = smoothstep(0.88, 1.0, r)
			colour = colour.lerp(body_tint.darkened(0.66), rim * 0.62)
			colour *= 1.0 - smoothstep(0.968, 1.0, r) * 0.16
			colour.a = clampf((0.985 - r) / pixel, 0.0, 1.0)
			image.set_pixel(x, y, colour)
	var texture := ImageTexture.create_from_image(image)
	_textures[key] = texture
	return texture

## The fixed highlight sheet. Drawn unrotated on top of the spinning surface,
## so a rolling bead never drags its light source around with it.
static func gloss_texture() -> Texture2D:
	if _gloss != null:
		return _gloss
	var image := Image.create(BEAD_SIZE, BEAD_SIZE, false, Image.FORMAT_RGBA8)
	var light := Vector3(-0.40, -0.50, 0.77).normalized()
	var half := (light + Vector3(0, 0, 1)).normalized()
	for y in range(BEAD_SIZE):
		for x in range(BEAD_SIZE):
			var u := (float(x) + 0.5) / BEAD_SIZE * 2.0 - 1.0
			var v := (float(y) + 0.5) / BEAD_SIZE * 2.0 - 1.0
			var r2 := u * u + v * v
			if r2 >= 1.0:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var facing: float = clampf(Vector3(u, v, sqrt(maxf(0.0, 1.0 - r2))).dot(half), 0.0, 1.0)
			var tight: float = pow(facing, 220.0)
			var soft: float = pow(facing, 14.0)
			var alpha: float = clampf(tight * 0.82 + soft * 0.18, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 0.99, 0.95, alpha))
	_gloss = ImageTexture.create_from_image(image)
	return _gloss

## Signed distance of the embossed emblem, negative inside the shape.
static func motif(color: int, special: int, u: float, v: float) -> float:
	if special == Rules.SPECIAL_BOMB:
		return absf(sqrt(u * u + v * v) - 0.30) - 0.10
	if special == Rules.SPECIAL_FREEZE:
		var best := 1.0
		for i in range(3):
			var angle := PI * float(i) / 3.0
			var axis := Vector2(cos(angle), sin(angle))
			best = minf(best, absf(Vector2(u, v).dot(axis.orthogonal())))
		return best - 0.085
	if special == Rules.SPECIAL_RETRO:
		var spiral := Vector2(u + 0.16, v + 0.16 + 0.10 * cos(u * 4.0))
		return absf(spiral.length() - 0.30) - 0.085
	match color:
		0:
			return absf(sqrt(u * u + v * v) - 0.32) - 0.095
		1:
			return (absf(u) + absf(v)) * 0.70 - 0.36
		2:
			return maxf(absf(v) * 1.0, absf(u) * 0.87 + v * 0.5) - 0.34
		3:
			return pow(absf(u), 0.55) + pow(absf(v), 0.55) - 0.68
		4:
			return maxf(Vector2(u + 0.09, v).length() - 0.35, -(Vector2(u - 0.10, v).length() - 0.26))
		_:
			var near := 1.0
			for i in range(3):
				var angle := TAU * float(i) / 3.0 - PI * 0.5
				near = minf(near, Vector2(u, v).distance_to(Vector2(cos(angle), sin(angle)) * 0.20) - 0.115)
			return near

func tint(color: int) -> Color:
	if color >= 0 and color < COLORS.size():
		return COLORS[color]
	return COLORS[0]

# ---------------------------------------------------------------- panels

func panel(canvas: CanvasItem, rect: Rect2, fill: Color, border: Color, radius: int, depth: int = 0) -> void:
	var key := "%s|%s|%d|%d" % [fill.to_html(), border.to_html(), radius, depth]
	var style: StyleBoxFlat = panels.get(key)
	if style == null:
		style = StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = border
		style.set_border_width_all(1)
		style.set_corner_radius_all(radius)
		if depth > 0:
			style.shadow_color = Color("3a342b40")
			style.shadow_size = depth
			style.shadow_offset = Vector2(0, depth * 0.6)
		panels[key] = style
	canvas.draw_style_box(style, rect)

func copy(canvas: CanvasItem, message: String, at: Vector2, px: int, color: Color, center: bool = false) -> void:
	var text_x := at.x - (font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * .5 if center else 0.0)
	canvas.draw_string(font, Vector2(text_x, at.y), message, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func ellipse(canvas: CanvasItem, center: Vector2, rx: float, ry: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(22):
		var angle := TAU * i / 22.0
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	canvas.draw_colored_polygon(points, color)

# ---------------------------------------------------------------- backdrop

func draw_backdrop() -> void:
	var canvas := backdrop
	panel(canvas, Rect2(3, 3, 474, 394), Color("f7efdb"), Color("b98f61"), 16)
	# Header rail and footer tray sit behind the real labels and buttons.
	panel(canvas, Rect2(9, 5, 462, 46), Color("f3e3c3"), Color("d2ac7b"), 11)
	canvas.draw_line(Vector2(14, 47), Vector2(466, 47), Color("dcc099"), 1)
	canvas.draw_line(Vector2(14, 48), Vector2(466, 48), Color("fbf1d8"), 1)
	panel(canvas, Rect2(9, 51, 462, 292), Color("6f5638"), Color("59452c"), 12)
	panel(canvas, Rect2(12, 54, 456, 286), Color("7d6440"), Color("8f7550"), 10)
	# Grass: warm bands instead of a flat fill.
	for i in range(38):
		var y := float(FIELD.position.y) + i * (FIELD.size.y / 38.0)
		var f := float(i) / 37.0
		var band := Color("93b169").lerp(Color("7ea058"), f)
		canvas.draw_rect(Rect2(FIELD.position.x, y, FIELD.size.x, FIELD.size.y / 38.0 + 1.0), band)
	# Terrain patches: broad soft light and shade, never a flat lawn.
	ellipse(canvas, Vector2(150, 132), 98, 54, Color(0.86, 0.93, 0.62, 0.16))
	ellipse(canvas, Vector2(358, 250), 96, 52, Color(0.42, 0.56, 0.28, 0.13))
	ellipse(canvas, Vector2(250, 300), 128, 33, Color(0.42, 0.56, 0.28, 0.10))
	ellipse(canvas, Vector2(398, 98), 58, 34, Color(0.90, 0.95, 0.68, 0.12))
	# Soft sun from the upper left, kept inside the frame.
	for i in range(16):
		var radius := 100.0 - i * 5.0
		canvas.draw_circle(Vector2(176, 158), radius, Color(1.0, 0.98, 0.80, 0.016), true, -1, true)
	draw_pond(canvas)
	draw_meadow(canvas)
	draw_track(canvas)
	draw_grotto(canvas)
	draw_hollow(canvas)
	# Vignette keeps the eye inside the field.
	for i in range(9):
		var alpha := 0.055 - i * 0.006
		canvas.draw_line(Vector2(FIELD.position.x, FIELD.position.y + i), Vector2(FIELD.end.x, FIELD.position.y + i), Color(0.12, 0.18, 0.08, alpha), 1)
		canvas.draw_line(Vector2(FIELD.position.x, FIELD.end.y - i), Vector2(FIELD.end.x, FIELD.end.y - i), Color(0.12, 0.18, 0.08, alpha), 1)

## The pond is a garden feature, not a fixed decoration: a generated track may
## run straight through it. The water moves to the first candidate that stays
## clear of both the chain and the launcher, and is dropped if none is free.
const POND_SPOTS := [Vector2(246, 202), Vector2(152, 212), Vector2(330, 188)]

var pond_at := Vector2.INF

func pond_center() -> Vector2:
	if pond_at.is_finite():
		return pond_at
	var data := track()
	var start := launcher()
	for spot in POND_SPOTS:
		if spot.distance_to(start) < 96.0:
			continue
		if data.get("points", PackedVector2Array()).size() < 4:
			pond_at = spot
			return pond_at
		var near := Track.nearest(data, spot)
		if Track.point_at(data, near).distance_to(spot) > 74.0:
			pond_at = spot
			return pond_at
	pond_at = Vector2(0, 0)
	return pond_at

func pond_fits() -> bool:
	return pond_center() != Vector2(0, 0)

func draw_pond(canvas: CanvasItem) -> void:
	if not pond_fits():
		return
	var center := pond_center()
	ellipse(canvas, center + Vector2(0, 3), 64, 36, Color("5f7c46", 0.32))
	ellipse(canvas, center, 60, 33, Color("7d9a76"))
	ellipse(canvas, center, 56, 30, Color("8fb0a4"))
	ellipse(canvas, center + Vector2(0, -1), 52, 27, Color("9cbab0"))
	ellipse(canvas, center + Vector2(-6, -7), 32, 15, Color("b3cbc0", 0.7))
	for i in range(3):
		var at := center + Vector2(-30 + i * 26, -4 + i * 7)
		ellipse(canvas, at, 8, 4.2, Color("6f9b5e"))
		canvas.draw_circle(at + Vector2(2, -1.4), 2.2, Color("c8dfae", 0.9), true, -1, true)
	canvas.draw_arc(center, 57, 0.4, 2.7, 18, Color("6f8a5a", 0.5), 1.6, true)

func draw_meadow(canvas: CanvasItem) -> void:
	var rng := RandomNumberGenerator.new()
	var cfg := Rules.level_config(activity)
	rng.seed = int(cfg.get("decor", {}).get("seed", 20261127)) if not cfg.is_empty() else 20261127
	# Fine grass strokes give the lawn a woven texture instead of a flat fill.
	for i in range(260):
		var at := Vector2(rng.randf_range(16, 462), rng.randf_range(60, 334))
		if near_track(at, 22.0):
			continue
		var lean := rng.randf_range(-1.6, 1.6)
		var height := rng.randf_range(2.0, 4.4)
		canvas.draw_line(at, at + Vector2(lean, -height),
			Color(0.30, 0.42, 0.18, rng.randf_range(0.05, 0.13)), 1.1, true)
	# Framing bushes along the outer edges keep the eye inside the field.
	for spot in [Vector2(28, 318), Vector2(96, 331), Vector2(388, 332), Vector2(448, 306),
			Vector2(452, 76), Vector2(30, 210), Vector2(206, 331), Vector2(300, 334)]:
		draw_bush(canvas, spot, 9.5)
	for i in range(74):
		var at := Vector2(rng.randf_range(24, 456), rng.randf_range(64, 330))
		if near_track(at, 26.0):
			continue
		var kind := rng.randi() % 5
		match kind:
			0, 1:
				draw_tuft(canvas, at, rng.randf_range(4.0, 7.0), rng.randf() < 0.5)
			2:
				draw_flower(canvas, at, Color("f3e6a0") if rng.randf() < 0.5 else Color("eab6c8"))
			3:
				draw_pebble(canvas, at, rng.randf_range(2.0, 3.6))
			_:
				draw_bush(canvas, at, rng.randf_range(7.0, 11.0))

func near_track(point: Vector2, margin: float) -> bool:
	var points: PackedVector2Array = track().points
	for i in range(0, points.size(), 3):
		if points[i].distance_to(point) < margin:
			return true
	return false

func draw_tuft(canvas: CanvasItem, at: Vector2, size: float, dark: bool) -> void:
	var tint := Color("77955196") if not dark else Color("5d7a3f96")
	var blades := 3 + int(size) % 2
	for i in range(blades):
		var lean := (float(i) - float(blades - 1) * 0.5) * 0.42
		var base := at + Vector2(lean * size * 0.8, 0.0)
		var tip := at + Vector2(lean * size * 2.0, -size * (1.0 + 0.28 * absf(lean)))
		var side := Vector2(0.9, 0.0)
		canvas.draw_colored_polygon(PackedVector2Array([base - side, base + side, tip]), tint)
		canvas.draw_line(base.lerp(tip, 0.15), tip, Color(1.0, 1.0, 0.9, 0.16), 0.8, true)

func draw_flower(canvas: CanvasItem, at: Vector2, petal: Color) -> void:
	canvas.draw_line(at, at + Vector2(0, 5), Color("5f8a4a"), 1.4, true)
	for i in range(5):
		var angle := TAU * float(i) / 5.0
		canvas.draw_circle(at + Vector2.from_angle(angle) * 2.6, 1.9, petal, true, -1, true)
	canvas.draw_circle(at, 1.4, Color("f6d268"), true, -1, true)

func draw_pebble(canvas: CanvasItem, at: Vector2, size: float) -> void:
	ellipse(canvas, at + Vector2(0, size * 0.5), size, size * 0.5, Color(0.16, 0.20, 0.10, 0.16))
	ellipse(canvas, at, size, size * 0.78, Color("b6ae94"))
	ellipse(canvas, at - Vector2(size * 0.2, size * 0.2), size * 0.55, size * 0.4, Color("d3ccb2"))

func draw_bush(canvas: CanvasItem, at: Vector2, size: float) -> void:
	ellipse(canvas, at + Vector2(0, size * 0.55), size * 1.1, size * 0.45, Color(0.14, 0.20, 0.09, 0.18))
	for i in range(3):
		canvas.draw_circle(at + Vector2(-size * 0.45 + i * size * 0.45, -size * 0.1 + absf(i - 1) * size * 0.18),
			size * 0.62, Color("5f8244") if i % 2 == 0 else Color("6d9149"), true, -1, true)
	canvas.draw_circle(at + Vector2(-size * 0.2, -size * 0.35), size * 0.34, Color("7fa457", 0.85), true, -1, true)

func draw_track(canvas: CanvasItem) -> void:
	var points: PackedVector2Array = track().points
	canvas.draw_polyline(points, Color(0.13, 0.18, 0.08, 0.28), 52, true)
	canvas.draw_polyline(points, Color("6a5033"), 47, true)
	canvas.draw_polyline(points, Color("ab8b5c"), 43, true)
	canvas.draw_polyline(points, Color("82663f"), 39, true)
	canvas.draw_polyline(points, Color("c1a97a"), 36, true)
	canvas.draw_polyline(points, Color("cdb88c"), 26, true)
	# Worn centre line, subtle tonal drifts and embedded stones.
	canvas.draw_polyline(points, Color("dccb9f", 0.55), 10, true)
	var tones := RandomNumberGenerator.new()
	tones.seed = 5511
	var drift := 8.0
	while drift < track().length:
		var at_point := Track.point_at(track(), drift)
		var shade := Color(0.55, 0.44, 0.26, tones.randf_range(0.03, 0.07))
		ellipse(canvas, at_point + Track.normal_at(track(), drift)
			* tones.randf_range(-6.0, 6.0), tones.randf_range(9.0, 18.0), tones.randf_range(5.0, 9.0), shade)
		drift += tones.randf_range(26.0, 48.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8842
	var total: float = track().length
	var at := 6.0
	while at < total:
		var point := Track.point_at(track(), at)
		var normal := Track.normal_at(track(), at)
		var offset := rng.randf_range(-11.0, 11.0)
		var size := rng.randf_range(1.0, 2.1)
		ellipse(canvas, point + normal * offset, size * 1.3, size, Color("a08a62", 0.32))
		ellipse(canvas, point + normal * offset - Vector2(0, size * 0.4), size * 0.8, size * 0.55,
			Color("e8dab2", 0.26))
		at += rng.randf_range(11.0, 19.0)
	# Grass fringe so the path grows out of the meadow.
	at = 4.0
	while at < total:
		for side: float in [-1.0, 1.0]:
			var point := Track.point_at(track(), at + side * 3.0)
			var normal := Track.normal_at(track(), at)
			var edge := point + normal * side * 19.0
			canvas.draw_line(edge, edge + normal * side * 4.0 + Vector2(0, -2.0), Color("6d8e4b", 0.8), 1.4, true)
		at += 13.0
	# Loose stones that have rolled off the path edge.
	var stones := RandomNumberGenerator.new()
	stones.seed = 9931
	at = 16.0
	while at < total - 12.0:
		var point := Track.point_at(track(), at)
		var normal := Track.normal_at(track(), at)
		var side := -1.0 if stones.randf() < 0.5 else 1.0
		draw_pebble(canvas, point + normal * side * stones.randf_range(19.0, 24.0),
			stones.randf_range(1.5, 3.0))
		at += stones.randf_range(38.0, 76.0)

func draw_grotto(canvas: CanvasItem) -> void:
	var data := track()
	var mouth := Track.point_at(data, 0.0) - Track.tangent_at(data, 0.0) * 10.0
	var tangent := Track.tangent_at(data, 0.0)
	ellipse(canvas, mouth + Vector2(0, 8), 30, 14, Color(0.10, 0.14, 0.06, 0.30))
	# A mossy stone arch: outer boulders, a dark throat, hanging vines.
	for i in range(9):
		var angle := PI * 0.92 + float(i) * 0.30
		var at := mouth + Vector2.from_angle(angle) * 22.0
		ellipse(canvas, at, 7.0, 6.2, Color("6d5a3c"))
		ellipse(canvas, at - Vector2(0.6, 1.2), 5.4, 4.6, Color("8d7a55"))
	ellipse(canvas, mouth, 21, 19, Color("3c3323"))
	ellipse(canvas, mouth, 16.5, 15, Color("1d1a12"))
	ellipse(canvas, mouth + tangent * 3.0, 11, 10, Color("0e0d09"))
	for i in range(6):
		var angle := PI * 1.12 + float(i) * 0.16
		var from := mouth + Vector2.from_angle(angle) * 18.0
		var droop := Vector2.from_angle(angle + 0.55) * 9.0
		canvas.draw_line(from, from + droop, Color("5f7a41"), 2.0, true)
		canvas.draw_circle(from + droop, 2.2, Color("84a45c"), true, -1, true)
	canvas.draw_arc(mouth, 20, PI * 1.02, PI * 1.98, 16, Color("7f9a58", 0.9), 2.4, true)

func draw_hollow(canvas: CanvasItem) -> void:
	var data := track()
	var end := Track.point_at(data, data.length)
	var tangent := Track.tangent_at(data, data.length)
	var center := end + tangent * 6.0
	ellipse(canvas, center + Vector2(0, 7), 27, 12, Color(0.10, 0.14, 0.06, 0.30))
	ellipse(canvas, center, 24, 22, Color("6c5137"))
	ellipse(canvas, center, 21, 19, Color("a67f4f"))
	for i in range(3):
		canvas.draw_arc(center, 19.0 - i * 4.5, 0, TAU, 26, Color("8a6739", 0.55), 1.4, true)
	ellipse(canvas, center - tangent * 2.0, 14, 13, Color("35271b"))
	ellipse(canvas, center - tangent * 2.0, 10.5, 9.5, Color("1c150f"))
	# Mushrooms and moss tell the player this end is alive.
	for i in range(3):
		var at := center + Vector2(-17 + i * 15, 15 + (i % 2) * 3)
		canvas.draw_line(at, at + Vector2(0, -4), Color("e8dcc0"), 1.6, true)
		ellipse(canvas, at + Vector2(0, -5), 3.4, 2.4, Color("d5645a") if i % 2 == 0 else Color("e0a35a"))
	canvas.draw_arc(center, 23, PI * 0.15, PI * 0.85, 12, Color("7f9a5c", 0.8), 2.2, true)

# ---------------------------------------------------------------- live layer

func draw_live() -> void:
	var canvas := live
	var data := track()
	var end := Track.point_at(data, data.length)
	var center := end + Track.tangent_at(data, data.length) * 6.0
	var pulse: float = 0.5 + 0.5 * sin(clock * 2.1)
	var marble: Dictionary = activity.get("marble", {}) if activity.has("marble") else {}
	var danger: float = clampf(float(marble.get("danger", 0.0)), 0.0, 1.0)
	var heat: float = smoothstep(0.72, 1.0, danger)
	var entry: float = clampf(float(marble.get("entry", 0.0)), 0.0, 1.0)
	# While a wave is rolling in the grotto mouth breathes warm air.
	if entry > 0.01:
		var mouth := Track.point_at(data, 0.0)
		var shimmer: float = 0.55 + 0.45 * sin(clock * 9.0)
		canvas.draw_circle(mouth, 17.0 + 7.0 * entry, Color(1.0, 0.93, 0.74, 0.10 * entry * shimmer), true, -1, true)
		canvas.draw_arc(mouth, 20.0 + 4.0 * shimmer, 0, TAU, 22, Color(1.0, 0.95, 0.78, 0.18 * entry), 1.6, true)
	# The hollow breathes; it only turns hot when the chain is close.
	canvas.draw_circle(center, 15.0 + pulse * 2.0, Color(0.22, 0.13, 0.08, 0.28), true, -1, true)
	var glow := Color("f0b163").lerp(Color("e2603f"), heat)
	var alpha: float = (0.10 + 0.10 * pulse) * (0.5 + heat)
	canvas.draw_circle(center, 26.0 + pulse * 6.0 + heat * 10.0, Color(glow, alpha), true, -1, true)
	if heat > 0.02:
		var vines := 7
		for i in range(vines):
			var angle := PI * 0.15 + float(i) * PI * 0.7 / float(vines - 1)
			var reach := 24.0 - heat * 7.0
			var from := center + Vector2.from_angle(angle) * reach
			var to := center + Vector2.from_angle(angle) * (reach + 8.0 + pulse * 2.0)
			canvas.draw_line(from, to, Color(0.28, 0.20, 0.12, 0.35 + heat * 0.5), 2.0, true)
	# Water ripple in the pond.
	var pond := pond_center()
	for i in range(3 if pond_fits() else 0):
		var phase := fmod(clock * 0.32 + float(i) * 0.33, 1.0)
		canvas.draw_arc(pond, 12.0 + phase * 30.0, 0, TAU, 22, Color(0.85, 0.95, 0.92, 0.20 * (1.0 - phase)), 1.2, true)

# ---------------------------------------------------------------- beads

func bead_position(bead: Dictionary) -> Vector2:
	return Track.point_at(track(), float(bead.s))

func draw_beads() -> void:
	if activity.is_empty():
		return
	var beads: Array = activity.marble.beads
	var offset := Vector2.ZERO
	if not reduced and shake > 0.0:
		offset = Vector2(sin(shake * 160.0) * minf(2.4, shake * 12.0), 0.0)
	for i in range(beads.size() - 1, -1, -1):
		var bead: Dictionary = beads[i]
		var id := int(bead.id)
		var shown: float = float(vis.get(id, float(bead.s)))
		var at := Track.point_at(track(), shown) + offset
		var radius := 15.5
		var size := radius * 2.0
		var compression := squeeze_at(at)
		if inserts.has(id) and not reduced:
			var travel: float = clampf(float(ins_time.get(id, 1.0)), 0.0, 1.0)
			at = (inserts[id] as Vector2).lerp(at, ease(travel, 0.4))
			# A short swell on arrival reads as the marble settling into its seat.
			size *= 1.0 + 0.07 * sin(PI * clampf(travel, 0.0, 1.0))
		elif compression > 0.0:
			size *= 1.0 - 0.075 * compression
		bead_layer.draw_circle(at + Vector2(1.2, 4.4), radius * 0.90 * (size / (radius * 2.0)),
			Color(0.14, 0.18, 0.08, 0.22), true, -1, true)
		var special := int(bead.special)
		# Roll follows the arc length: forward while the chain advances, backward
		# during a retro pull, and perfectly still while the chain is frozen.
		var roll := 0.0 if special != Rules.SPECIAL_NONE else fmod(shown / Rules.BEAD_RADIUS, TAU)
		var scale := size / float(BEAD_SIZE)
		bead_layer.draw_set_transform(at, roll, Vector2(scale, scale))
		bead_layer.draw_texture(bead_surface(int(bead.color), special),
			Vector2(-BEAD_SIZE * 0.5, -BEAD_SIZE * 0.5))
		bead_layer.draw_set_transform(Vector2.ZERO)
		# The specular sheet is stamped upright on top: the highlight stays in
		# the upper left while the surface underneath spins.
		bead_layer.draw_texture_rect(gloss_texture(), Rect2(at - Vector2.ONE * size * 0.5, Vector2.ONE * size), false)
	draw_ghosts(bead_layer, offset)

## How much a collapse is pinching this spot: beads near a closing seam squash
## for a tenth of a second, then spring back.
func squeeze_at(at: Vector2) -> float:
	var pinch := 0.0
	for squeeze in squeezes:
		var t: float = clampf(float(squeeze.age) / maxf(0.01, float(squeeze.life)), 0.0, 1.0)
		var distance: float = at.distance_to(squeeze.at)
		if distance > 30.0:
			continue
		pinch = maxf(pinch, (1.0 - distance / 30.0) * (1.0 - t))
	return pinch

func draw_ghosts(canvas: CanvasItem, offset: Vector2) -> void:
	for entry in ghosts:
		var age: float = float(entry.age) - float(entry.delay)
		if age < 0.0 or age >= float(entry.life):
			continue
		var k: float = clampf(age / maxf(0.01, float(entry.life)), 0.0, 1.0)
		var at: Vector2 = entry.at + offset
		var size: float = 31.0 * (1.0 + 0.11 * k)
		draw_bead(canvas, at, int(entry.color), int(entry.special), size, 1.0 - 0.30 * k)
		canvas.draw_arc(at, size * 0.5, 0, TAU, 24, Color(1.0, 0.99, 0.90, 0.15 + 0.65 * k), 1.4 + 1.4 * k, true)

# ---------------------------------------------------------------- launcher, aim, hud

func aim_angle() -> float:
	return float(activity.get("aim_angle", -PI * 0.5))

func aim_direction() -> Vector2:
	return Vector2.from_angle(aim_angle())

func cradle_point() -> Vector2:
	return launcher() + CRADLE

## Analytic recoil: a 5 px kick along the barrel, back at rest in ~0.15 s with a
## sub-pixel forward overshoot. It is a function of age, so a second shot while
## the first is still returning can never stack displacement.
func recoil_offset() -> float:
	var t := recoil_age
	if t >= RECOIL_OUT + RECOIL_BACK:
		return 0.0
	if t < RECOIL_OUT:
		return RECOIL_DIST * ease(clampf(t / RECOIL_OUT, 0.0, 1.0), 0.45)
	var u := clampf((t - RECOIL_OUT) / RECOIL_BACK, 0.0, 1.0)
	return RECOIL_DIST * (1.0 - ease(u, 0.35)) - 1.3 * sin(PI * u) * (1.0 - u)

## Slide with a small elastic overshoot at the seat.
func load_ease(t: float) -> float:
	var u := clampf(t, 0.0, 1.0) - 1.0
	return 1.0 + 2.4 * u * u * u + 1.4 * u * u

func draw_bead(canvas: CanvasItem, at: Vector2, color: int, special: int = 0,
		size: float = 31.0, alpha: float = 1.0) -> void:
	var texture := bead_texture(color, special)
	var k := size / float(BEAD_SIZE)
	canvas.draw_set_transform(at, 0.0, Vector2(k, k))
	canvas.draw_texture(texture, Vector2(-BEAD_SIZE * 0.5, -BEAD_SIZE * 0.5), Color(1, 1, 1, alpha))
	canvas.draw_set_transform(Vector2.ZERO)

func draw_rig() -> void:
	if activity.is_empty() or not activity.has("marble"):
		return
	draw_launcher(rig)

func draw_front() -> void:
	if activity.is_empty():
		return
	draw_aim(front)
	draw_shot(front)
	draw_particles(front)
	for effect in effects:
		if effect.life > 0.0:
			draw_effect(effect)
	draw_coins(front)
	draw_status(front)
	draw_banner(front)
	draw_level_chip(front)

func draw_aim(canvas: CanvasItem) -> void:
	if not activity.shot.is_empty() or activity.ended or activity.paused:
		return
	if activity.ready_for > 0.0 or activity.stage_wait > 0.0:
		return
	var data := track()
	var preview: Dictionary = Rules.preview(activity)
	var direction := aim_direction()
	var origin := launcher() + direction * Rules.MUZZLE
	var length: float = origin.distance_to(preview.point)
	var shade := tint(int(activity.color))
	var travelled := 12.0
	while travelled < length - 4.0:
		var fade: float = 1.0 - 0.45 * clampf(travelled / maxf(40.0, length), 0.0, 1.0)
		var at := origin + direction * travelled
		canvas.draw_circle(at, 2.8, Color(shade.darkened(0.55), 0.14 * fade), true, -1, true)
		canvas.draw_circle(at, 1.7, Color(shade.lightened(0.42), 0.62 * fade), true, -1, true)
		travelled += 9.0
	if int(preview.index) >= 0:
		var bead: Dictionary = activity.marble.beads[int(preview.index)]
		var center := bead_position(bead)
		var tangent := Track.tangent_at(data, float(bead.s))
		var side: float = 1.0 if (preview.point - center).dot(tangent) > 0.0 else -1.0
		var slot := center + tangent * side * PITCH * 0.5
		# A quiet ring at the seam: it marks the slot without covering a bead.
		canvas.draw_arc(slot, 12.0, 0, TAU, 20, Color(1.0, 0.98, 0.86, 0.42), 1.4, true)
		canvas.draw_circle(slot, 3.0, Color(shade, 0.30), true, -1, true)

## The marble in flight. Same texture, same 31 px size as the chain, with a
## short tapered trail that stops the moment the shot resolves.
func draw_shot(canvas: CanvasItem) -> void:
	if activity.shot.is_empty() or activity.paused:
		return
	var shot: Dictionary = activity.shot
	var at := Vector2(shot.x, shot.y)
	var direction := Vector2(shot.vx, shot.vy).normalized()
	var shade := tint(int(shot.color))
	# A miss dissolves over the last few pixels before the arena edge: it never
	# gets sliced by the cabinet frame and never looks stopped by a wall.
	var inside := minf(minf(at.x - FIELD.position.x, FIELD.end.x - at.x),
		minf(at.y - FIELD.position.y, FIELD.end.y - at.y))
	var fade := smoothstep(0.0, 16.0, inside)
	if fade <= 0.01:
		return
	if not reduced:
		# Comet tail: overlapping soft discs, brightest at the marble and gone by
		# the tail. Discs rather than a polyline because a 15 px wide line is
		# drowned out by the grass; the discs keep their own falloff.
		var fresh := clampf(shot_age / 0.04, 0.0, 1.0)
		var steps := 12
		for i in range(steps):
			var k := float(i) / float(steps - 1)
			var spot := at - direction * (15.5 + k * 34.0)
			var radius := 7.8 * (1.0 - k * 0.84)
			var alpha: float = (0.48 * pow(1.0 - k, 1.6) + 0.04) * fresh * fade
			canvas.draw_circle(spot, radius, Color(shade, alpha), true, -1, true)
			if i < steps - 4:
				canvas.draw_circle(spot, radius * 0.46, Color(shade.lightened(0.62), minf(1.0, alpha * 1.7)), true, -1, true)
		# A short hot core keeps the head crisp against the grass.
		canvas.draw_line(at - direction * 9.0, at - direction * 26.0,
			Color(shade.lightened(0.72), 0.55 * fresh * fade), 2.4, true)
		# A couple of sparks riding the tail keep the speed readable.
		for i in range(3):
			var k: float = fmod(clock * 6.0 + float(i) * 0.33, 1.0)
			var spark := at - direction * (7.0 + k * 26.0) + direction.orthogonal() * (2.4 - k * 4.8)
			canvas.draw_circle(spark, 1.6 * (1.0 - k), Color(1.0, 0.98, 0.88, 0.60 * (1.0 - k) * fade), true, -1, true)
	draw_bead(canvas, at, int(shot.color), 0, 31.0, fade)
	if not reduced:
		canvas.draw_arc(at, 15.4, 0, TAU, 24, Color(1.0, 1.0, 1.0, 0.16 * fade), 1.2, true)

func draw_launcher(canvas: CanvasItem) -> void:
	var direction := aim_direction()
	var pull := 0.0 if reduced else recoil_offset()
	var pivot := launcher() - direction * pull
	draw_base(canvas)
	draw_barrel(canvas, pivot, direction)
	if not activity.ended:
		draw_loaded(canvas, pivot, direction)
		draw_next(canvas)
	draw_muzzle(canvas, pivot, direction)

func draw_base(canvas: CanvasItem) -> void:
	var at := launcher()
	# Contact shadow: fixed, so a firing barrel never drags the frame around.
	ellipse(canvas, at + Vector2(0, 27), 37, 10, Color(0.12, 0.16, 0.08, 0.20))
	ellipse(canvas, at + Vector2(0, 25), 28, 7, Color(0.12, 0.16, 0.08, 0.15))
	# Wooden drum, not a floating plate: a wall, a lit top and a brass band.
	canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-25, 10), at + Vector2(25, 10),
		at + Vector2(22, 24), at + Vector2(-22, 24)]), Color("5a3d1f"))
	canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-25, 10), at + Vector2(-11, 10),
		at + Vector2(-10, 24), at + Vector2(-22, 24)]), Color("8a6534"))
	ellipse(canvas, at + Vector2(0, 24), 22, 6, Color("4a3118"))
	ellipse(canvas, at + Vector2(0, 10), 25.5, 9, Color("6b4a28"))
	ellipse(canvas, at + Vector2(0, 8.6), 25.5, 9, Color("b3894c"))
	ellipse(canvas, at + Vector2(0, 7.6), 20, 6.4, Color("cf9f5f"))
	canvas.draw_arc(at + Vector2(0, 8.6), 22.0, PI * 0.10, PI * 0.90, 18, Color("e2bd7c", 0.55), 1.4, true)
	for side: float in [-1.0, 1.0]:
		var bolt := at + Vector2(side * 13.0, 17.0)
		canvas.draw_circle(bolt, 2.8, Color("4a3118"), true, -1, true)
		canvas.draw_circle(bolt - Vector2(0, 0.7), 1.6, Color("e2bd7c"), true, -1, true)
	# Brass socket the claw turns in.
	ellipse(canvas, at + Vector2(0, 2), 14.5, 6.6, Color("4a3118"))
	ellipse(canvas, at + Vector2(0, 1.2), 12.0, 5.4, Color("8a6534"))
	ellipse(canvas, at + Vector2(0, 0.6), 8.4, 3.6, Color("2f2317"))
	draw_cradle(canvas)

func draw_barrel(canvas: CanvasItem, pivot: Vector2, direction: Vector2) -> void:
	canvas.draw_set_transform(pivot, direction.angle() + PI * 0.5)
	# A real wooden tube instead of a short cradle. It is longer than the bead
	# seat and slightly wider, so the barrel walls stay visible on both sides of
	# the loaded marble and the firing direction is never in doubt.
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-14.0, 9), Vector2(14.0, 9),
		Vector2(20.0, -39.0), Vector2(-20.0, -39.0)]), Color("3f2c19"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-11.6, 8), Vector2(11.6, 8),
		Vector2(17.2, -39.0), Vector2(-17.2, -39.0)]), Color("a8793c"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-9.2, 8), Vector2(-4.8, 8),
		Vector2(-8.6, -39.0), Vector2(-13.6, -39.0)]), Color("c39a58"))
	# Grain lines and three brass bands: cheap detail that reads as machinery.
	for grain_x: float in [-4.0, 4.5]:
		canvas.draw_line(Vector2(grain_x, 6.0), Vector2(grain_x, -36.0), Color("8a6534", 0.55), 1.2, true)
	for band_y: float in [1.0, -30.0]:
		var half: float = 13.0 + (1.0 - band_y) * 0.12
		canvas.draw_line(Vector2(-half, band_y), Vector2(half, band_y), Color("6b4a28"), 3.6, true)
		canvas.draw_line(Vector2(-half, band_y - 1.0), Vector2(half, band_y - 1.0),
			Color("e2bd7c", 0.85), 1.3, true)
	# Trunnion at the pivot so the tube visibly turns in the base socket.
	canvas.draw_circle(Vector2.ZERO, 9.5, Color("5a3d1f"), true, -1, true)
	canvas.draw_circle(Vector2.ZERO, 6.6, Color("8a6534"), true, -1, true)
	canvas.draw_circle(Vector2(-2.0, -2.0), 2.4, Color("e2bd7c", 0.75), true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)

func draw_loaded(canvas: CanvasItem, pivot: Vector2, direction: Vector2) -> void:
	var seat := pivot + direction * BEAD_SEAT
	var shelf := cradle_point()
	var current := int(activity.color)
	if not reduced and swap_time > 0.0:
		var k: float = 1.0 - clampf(swap_time / SWAP_TIME, 0.0, 1.0)
		var travel := ease(k, 0.42)
		var lift := sin(PI * k)
		# The two marbles pass above and below each other: a 34 px gap keeps
		# them from melting together while they trade places.
		draw_bead(canvas, shelf.lerp(seat, travel) + Vector2(0, -17.0 * lift), current, 0, 31.0)
		draw_bead(canvas, seat.lerp(shelf, travel) + Vector2(0, 17.0 * lift), int(activity.next), 0, 31.0)
		return
	if not reduced and load_age < 1.0:
		var travel := load_ease(load_age)
		var at := shelf.lerp(seat, travel)
		var swell := 1.0 + 0.05 * sin(PI * clampf(load_age, 0.0, 1.0))
		draw_bead(canvas, at, current, 0, 31.0 * swell)
		return
	# Contact shadow under the seated bead keeps it from floating in the bore.
	ellipse(canvas, seat + Vector2(1.0, 3.4), 12.0, 5.0, Color(0.10, 0.07, 0.04, 0.30))
	draw_bead(canvas, seat, current, 0, 31.0)

func draw_muzzle(canvas: CanvasItem, pivot: Vector2, direction: Vector2) -> void:
	# Mouth ring, drawn after the bead: the marble sits in the bore with its
	# front half exposed, and this ring is what says "this is the opening".
	canvas.draw_set_transform(pivot + direction * BARREL_MOUTH, direction.angle() + PI * 0.5)
	canvas.draw_arc(Vector2.ZERO, 18.6, 0, TAU, 30, Color("3f2c19"), 5.4, true)
	canvas.draw_arc(Vector2.ZERO, 18.2, 0, TAU, 30, Color("8a6534"), 3.0, true)
	canvas.draw_arc(Vector2.ZERO, 18.0, PI * 1.08, PI * 1.92, 20, Color("e2bd7c", 0.9), 1.4, true)
	canvas.draw_set_transform(Vector2.ZERO)
	if flash <= 0.0:
		return
	var at := pivot + direction * (BARREL_MOUTH + 15.0)
	var k: float = clampf(flash / 0.09, 0.0, 1.0)
	canvas.draw_circle(at, 5.0 + 8.0 * (1.0 - k), Color(1.0, 0.94, 0.72, k * 0.55), true, -1, true)
	canvas.draw_circle(at, 2.6 + 4.0 * (1.0 - k), Color(1.0, 0.99, 0.90, k * 0.85), true, -1, true)
	for i in range(4):
		var angle := direction.angle() + (float(i) - 1.5) * 0.30
		var reach := 8.0 + 6.0 * (1.0 - k) + float(i % 2) * 3.0
		canvas.draw_line(at, at + Vector2.from_angle(angle) * reach,
			Color(1.0, 0.97, 0.82, k * 0.5), 1.5, true)

## A small wooden loading slot bolted to the right of the base: the reserve
## marble belongs to the machine instead of floating over the toolbar.
func draw_cradle(canvas: CanvasItem) -> void:
	var at := launcher()
	var shelf := cradle_point()
	# Bracket: two ribs from the drum's shoulder out to the cup.
	canvas.draw_colored_polygon(PackedVector2Array([
		at + Vector2(17, 12), shelf + Vector2(9, 3), shelf + Vector2(9, 9), at + Vector2(20, 21)]),
		Color("4a3118"))
	canvas.draw_colored_polygon(PackedVector2Array([
		at + Vector2(17, 13), shelf + Vector2(8, 4), shelf + Vector2(8, 8), at + Vector2(19, 20)]),
		Color("8a6534"))
	canvas.draw_circle(at + Vector2(18, 17), 2.1, Color("e2bd7c"), true, -1, true)
	ellipse(canvas, shelf + Vector2(0, 12), 16, 5.5, Color(0.12, 0.16, 0.08, 0.18))
	# Shallow bowl; its front lip is drawn after the marble so the bead sits in it.
	ellipse(canvas, shelf + Vector2(0, 6), 15.5, 8.4, Color("4a3118"))
	ellipse(canvas, shelf + Vector2(0, 4.6), 14.4, 7.6, Color("6b4a28"))
	ellipse(canvas, shelf + Vector2(0, 3.6), 11.0, 5.2, Color("3a2a17"))
	canvas.draw_arc(shelf + Vector2(0, 4.6), 14.4, PI * 0.05, PI * 0.95, 18, Color("e2bd7c", 0.55), 1.3, true)

func draw_next(canvas: CanvasItem) -> void:
	var shelf := cradle_point()
	var seat := shelf + Vector2(0, 2.0)
	if not reduced and swap_time > 0.0:
		# The swap already draws both marbles on their arcs.
		draw_lip(canvas, shelf)
		copy(canvas, "下一颗", shelf + Vector2(28, 0), 9, Color("6b5a45"))
		return
	var appear := 1.0 if reduced else smoothstep(0.22, 0.60, load_age)
	if appear > 0.01:
		var size := 31.0 * (0.6 + 0.4 * appear)
		draw_bead(canvas, seat, int(activity.next), 0, size, appear)
	draw_lip(canvas, shelf)
	copy(canvas, "下一颗", shelf + Vector2(28, 0), 9, Color("6b5a45"))

func draw_lip(canvas: CanvasItem, shelf: Vector2) -> void:
	canvas.draw_arc(shelf + Vector2(0, 3.0), 14.6, PI * 0.06, PI * 0.94, 18, Color("8a6534"), 3.0, true)
	canvas.draw_arc(shelf + Vector2(0, 5.4), 13.4, PI * 0.10, PI * 0.90, 16, Color("4a3118", 0.55), 1.2, true)

func draw_status(canvas: CanvasItem) -> void:
	var m: Dictionary = activity.marble
	var beads: Array = m.beads
	# Wave / remaining beads chip in the top-left of the field.
	# Danger arc by the hollow.
	var danger: float = clampf(float(m.danger), 0.0, 1.0)
	if danger > 0.55:
		var data := track()
		var center := Track.point_at(data, data.length) + Track.tangent_at(data, data.length) * 6.0
		var heat: float = smoothstep(0.55, 1.0, danger)
		canvas.draw_arc(center, 28.0, -PI * 0.9, -PI * 0.9 + TAU * danger, 26,
			Color(Color("f0c05e").lerp(Color("e05a44"), heat), 0.75), 2.4, true)
	if combo_time > 0.0 and combo_value >= 2:
		var t: float = 1.0 - combo_time / 0.95
		var alpha: float = 1.0 - smoothstep(0.6, 1.0, t)
		var pop: float = 1.0 + 0.22 * (1.0 - smoothstep(0.0, 0.18, t))
		var text := "COMBO ×%d" % combo_value
		# Each tier is visibly bigger. The number is the message; the halo and
		# the shards around it are only there to make it readable over grass.
		var px := 16 if combo_value < 3 else 22 if combo_value == 3 else 27
		var gold: bool = combo_value >= 3
		canvas.draw_set_transform(Vector2(240, 98), 0.0, Vector2(pop, pop))
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if gold:
			# A warm halo instead of a flash: it reads at a glance and never
			# covers the chain the player is still aiming at.
			canvas.draw_circle(Vector2(0, -px * 0.3), 34.0 + 8.0 * pop, Color(GOLD, alpha * 0.13), true, -1, true)
			canvas.draw_circle(Vector2(0, -px * 0.3), 22.0 + 6.0 * pop, Color(1.0, 0.94, 0.68, alpha * 0.16), true, -1, true)
		canvas.draw_string_outline(font, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3,
			Color(0.20, 0.12, 0.04, alpha * 0.9))
		canvas.draw_string(font, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px,
			Color(GOLD if not gold else Color("ffe08a"), alpha))
		# From a three-chain on, the points banked by this chain are shown as a
		# second, quieter line so the total never has to be guessed.
		if combo_value >= 3 and combo_score > 0:
			var sub := "连锁 +%d" % combo_score
			var sub_px := 13
			var sub_w := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_px).x
			var sub_y := float(px) + 3.0
			canvas.draw_string_outline(font, Vector2(-sub_w * 0.5, sub_y), sub,
				HORIZONTAL_ALIGNMENT_LEFT, -1, sub_px, 4, Color(0.22, 0.14, 0.05, alpha * 0.8))
			canvas.draw_string(font, Vector2(-sub_w * 0.5, sub_y), sub,
				HORIZONTAL_ALIGNMENT_LEFT, -1, sub_px, Color("ffe6a8", alpha))
		canvas.draw_set_transform(Vector2.ZERO)
	draw_freeze(canvas)

func draw_freeze(canvas: CanvasItem) -> void:
	var freeze: float = float(activity.marble.freeze)
	if freeze <= 0.0:
		return
	var alpha: float = clampf(freeze / 0.5, 0.0, 1.0) * 0.35
	canvas.draw_rect(FIELD, Color(0.68, 0.88, 0.95, alpha * 0.35))
	for i in range(10):
		var angle := TAU * float(i) / 10.0
		var at := Vector2(240, 196) + Vector2.from_angle(angle) * 120.0
		canvas.draw_line(at, at + Vector2.from_angle(angle) * 10.0, Color(0.85, 0.97, 1.0, alpha), 1.6, true)

# ---------------------------------------------------------------- effects

func take_effect(kind: String, at: Vector2, color: int, life: float, value: int = 0) -> Dictionary:
	var effect := effects[effect_index]
	effect_index = (effect_index + 1) % effects.size()
	effect.kind = kind
	effect.at = at
	effect.color = color
	effect.life = life
	effect.age = 0.0
	effect.delay = 0.0
	effect.value = value
	effect.tier = 0
	effect.text = ""
	effect.from = at
	effect.size = 0.0
	return effect

func spawn_particles(at: Vector2, color: Color, count: int, kind: int, spread: float = 1.0,
		delay: float = 0.0) -> void:
	var amount := mini(3, count) if reduced else count
	for i in range(amount):
		var particle := particles[particle_index % PARTICLES]
		particle_index = (particle_index + 1) % PARTICLES
		var angle := TAU * float(i) / float(maxi(1, amount)) + at.x * 0.05
		particle.kind = kind
		particle.at = at
		particle.velocity = Vector2.from_angle(angle) * (78.0 + float(i % 5) * 42.0) * spread + Vector2(0, -26)
		particle.age = 0.0
		particle.delay = delay
		particle.life = 0.24 + float(i % 4) * 0.07 + delay
		particle.tint = color
		particle.size = 2.6 + float(i % 3) * 1.1
		particle.spin = (float(i % 2) * 2.0 - 1.0) * 7.0

func burst(at: Vector2, color: int, tier: int, gold: bool = false, delay: float = 0.0) -> void:
	var shade := tint(color) if not gold else GOLD
	spawn_particles(at, shade, 8 + tier * 3, 0, 1.7, delay)
	spawn_particles(at, shade.lightened(0.5), 4 + tier * 2, 1, 1.8, delay)
	var flash := take_effect("flash", at, color, 0.16 + delay, tier)
	flash.delay = delay
	flash.tier = tier
	var ring := take_effect("ring", at, color, 0.24 + delay, 1)
	ring.delay = delay
	ring.tier = maxi(1, tier)

## The bead that is about to burst: it swells to ~110 % with a hot rim for a
## couple of frames, then hands over to the shards. Replaces the drawn bead with
## no gap, so a pop never looks like a bead blinking out of existence.
func ghost(at: Vector2, color: int, special: int, delay: float = 0.0) -> void:
	ghosts.append({"at": at, "color": color, "special": special, "age": 0.0,
		"life": 0.10, "delay": delay})

func receive(event: Dictionary) -> void:
	var at := Vector2(event.x, event.y)
	match event.kind:
		"shoot":
			recoil_age = 0.0
			flash = 0.09
			load_age = 0.0
			shot_age = 0.0
			spawn_particles(at, tint(int(event.color)).lightened(0.4), 3, 1, 0.6)
			audio("shoot", 0)
		"swap":
			swap_time = SWAP_TIME
			audio("swap", 0)
		"attach":
			var index: int = int(event.value)
			var beads: Array = activity.marble.beads
			if index >= 0 and index < beads.size():
				var id := int(beads[index].id)
				# Start the slide from where the marble was last drawn, not from
				# the analytic contact point: the two are a frame apart.
				inserts[id] = at
				if shot_at.is_finite() and shot_at.distance_to(at) < 44.0:
					inserts[id] = shot_at
				ins_time[id] = 0.0
			var ring := take_effect("ring", at, int(event.color), 0.22, 1)
			ring.tier = 1
			ring.size = 1.0
			spawn_particles(at, tint(int(event.color)).lightened(0.35), 3, 1, 0.7)
			shake = maxf(shake, 0.05)
			audio("attach", index)
		"pop":
			var count: int = int(event.value)
			pop_total += count
			var tier: int = 1 if count < 5 else 2 if count < 8 else 3
			var balls: Array = event.balls
			for i in range(balls.size()):
				var ball: Dictionary = balls[i]
				var point := Vector2(ball.x, ball.y)
				var stagger := minf(0.06, float(i) * 0.012) if not reduced else 0.0
				ghost(point, int(ball.color), int(ball.get("special", 0)), stagger)
				burst(point, int(ball.color), tier, false, stagger + 0.075)
			var center := take_effect("ring", at, int(event.color), 0.26 + tier * 0.04, tier)
			center.tier = tier
			shake = maxf(shake, 0.10 + 0.05 * tier)
			audio("pop", count)
			var text := "%+d" % (count * 10)
			var spot := Vector2(clampf(at.x, 44, 436), clampf(at.y - 20.0, 88, 306))
			var score := take_effect("text", spot, int(event.color), 0.66, count * 10)
			score.text = text
			score.tier = 0 if count < 5 else 1
		"chain":
			combo_value = int(event.value)
			combo_time = 0.95
			combo_score = int(activity.get("combo_score", 0))
			var wave := take_effect("wave", at, combo_value, 0.30, combo_value)
			wave.tier = mini(4, combo_value)
			# Each tier gets its own weight: two is a local snap, three shakes
			# the cabinet a little, four and above is an event.
			shake = maxf(shake, 0.10 + 0.08 * float(mini(4, combo_value)))
			if combo_value >= 3:
				var ring := take_effect("ring", at, 3, 0.46, combo_value)
				ring.tier = 4
				ring.delay = 0.04
			if combo_value >= 4:
				# Gold shards plus a cool inner ring: the high chains read even
				# over the busiest part of the track.
				for i in range(3):
					spawn_particles(at + Vector2.from_angle(float(i) * 2.1) * 12.0,
						GOLD, 5, 2, 1.5)
				var hot := take_effect("ring", at, 3, 0.5, combo_value)
				hot.tier = 5
			audio("chain", combo_value)
			if combo_value >= 4:
				audio("grand", combo_value)
		"merge":
			var contact := take_effect("ring", at, int(event.color), 0.20, 1)
			contact.tier = 1
			contact.size = 0.6
			squeezes.append({"at": at, "age": 0.0, "life": 0.14})
			spawn_particles(at, Color("efe3c4"), 2, 1, 0.5)
			audio("merge", 0)
		"bomb":
			var blast := take_effect("wave", at, 0, 0.34, 4)
			blast.tier = 4
			spawn_particles(at, Color("ffd27a"), 16, 2, 1.5)
			shake = maxf(shake, 0.34)
			audio("bomb", 0)
		"freeze":
			banner = "冰封 · 珠链暂停"
			banner_kind = "freeze"
			banner_time = 1.2
			audio("freeze", 0)
		"retro":
			banner = "回溯 · 珠链倒退"
			banner_kind = "retro"
			banner_time = 1.2
			audio("retro", 0)
		"warn":
			banner = "危险 · 珠链接近树洞"
			banner_kind = "warn"
			banner_time = 1.4
			danger_pulse = 1.2
			audio("warn", 0)
		"level":
			var cfg := Rules.level_config(activity)
			banner = "第 %d 关 · %s" % [int(event.value), str(cfg.get("name", ""))]
			banner_kind = "level"
			banner_time = 1.6
			audio("stage", 0)
		"level_clear":
			banner = "第 %d 关通关" % int(event.value)
			banner_kind = "clear"
			banner_time = 1.2
			shake = maxf(shake, 0.2)
			audio("clear", 0)
		"clear":
			banner = "第 %d 波清空" % int(event.value)
			banner_kind = "clear"
			banner_time = 1.15
			shake = maxf(shake, 0.18)
			for i in range(4):
				var ring := take_effect("ring", at, i % 2, 0.5 + i * 0.08, 3)
				ring.tier = 3
				ring.delay = i * 0.05
			audio("clear", 0)
		"stage":
			banner = "第 %d 波" % int(event.value)
			banner_kind = "stage"
			banner_time = 1.0
			audio("stage", 0)
		"finish":
			banner = ""
			banner_kind = ""
			banner_time = 0.0
			audio("finish", 0)
		"miss":
			spawn_particles(at, Color("e8ddc2"), 3, 1, 0.5)
			audio("miss", 0)
		"hurt":
			shake = maxf(shake, 0.5)
			danger_pulse = 1.4
			audio("hurt", 0)
		"score":
			pass

func audio(cue: String, amount: int) -> void:
	if audio_ref != null:
		audio_ref.cue(cue, amount)

## Banked chain points fly to the cabinet counter as one short golden card.
## Presentation only: the score was committed the moment the beads popped.
func spawn_fly(amount: int) -> void:
	var effect := take_effect("fly", Vector2(240, 128), 0, 1.05, amount)
	effect.text = "+%d" % amount
	effect.tier = 3
	effect.from = Vector2(240, 128)

func draw_effect(effect: Dictionary) -> void:
	var t: float = clampf((effect.age - effect.delay) / maxf(0.01, effect.life - effect.delay), 0.0, 1.0)
	if effect.age < effect.delay:
		return
	var at: Vector2 = effect.at
	var shade := tint(effect.color)
	match effect.kind:
		"flash":
			var k: float = clampf((effect.age - effect.delay) / 0.16, 0.0, 1.0)
			front.draw_circle(at, 6.0 + 10.0 * k, Color(1, 1, 1, (1.0 - k) * 0.30), true, -1, true)
			front.draw_circle(at, 3.0 + 5.0 * k, Color(1.0, 0.99, 0.92, (1.0 - k) * 0.9), true, -1, true)
		"ring":
			var radius: float = (8.0 + ease(t, 0.35) * (18.0 + 8.0 * float(effect.tier))) * (0.7 + 0.3 * float(effect.size))
			front.draw_arc(at, radius, 0, TAU, 26, Color(shade.lightened(0.15), (1.0 - t) * 0.8), 2.4 - 1.2 * t, true)
		"wave":
			var radius: float = 12.0 + ease(t, 0.3) * (54.0 + 10.0 * float(effect.tier))
			front.draw_circle(at, radius, Color(shade, (1.0 - t) * 0.16), true, -1, true)
			front.draw_arc(at, radius, 0, TAU, 30, Color(shade.lightened(0.4), (1.0 - t) * 0.55), 2.0, true)
			if effect.tier >= 3:
				front.draw_arc(at, radius * 0.62, 0, TAU, 26, Color(GOLD, (1.0 - t) * 0.5), 1.6, true)
		"fly":
			var fly_alpha: float = 1.0 - smoothstep(0.78, 1.0, t)
			if fly_alpha <= 0.01:
				return
			var fly_from: Vector2 = effect.from
			var fly_to := TARGET + Vector2(0, 6)
			var fly_control := Vector2(fly_from.x, minf(fly_from.y, fly_to.y) - 46.0)
			var fly_at: Vector2 = fly_from.lerp(fly_control, t).lerp(fly_control.lerp(fly_to, t), t)
			var fly_px := 16
			var fly_text: String = effect.text
			var fly_width := font.get_string_size(fly_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fly_px).x
			front.draw_string_outline(font, fly_at - Vector2(fly_width * 0.5, 0), fly_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fly_px, 4, Color(0.22, 0.14, 0.05, fly_alpha * 0.8))
			front.draw_string(font, fly_at - Vector2(fly_width * 0.5, 0), fly_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fly_px, Color(1.0, 0.87, 0.55, fly_alpha))
		"text":
			var alpha: float = 1.0 - smoothstep(0.5, 1.0, t)
			if alpha <= 0.01:
				return
			var pos := at - Vector2(0, t * 26.0)
			var px := 13 if effect.tier == 0 else 16
			var colour: Color = Color("5a462c") if effect.tier == 0 else Color("a2641f")
			var width := font.get_string_size(effect.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			front.draw_string_outline(font, pos - Vector2(width * 0.5, 0), effect.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(1.0, 0.97, 0.86, alpha * 0.85))
			front.draw_string(font, pos - Vector2(width * 0.5, 0), effect.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(colour, alpha))

func draw_particles(canvas: CanvasItem) -> void:
	for particle in particles:
		if particle.life <= 0.0:
			continue
		var t: float = particle.age - particle.delay
		if t < 0.0:
			continue
		var span: float = maxf(0.01, particle.life - particle.delay)
		var k: float = clampf(t / span, 0.0, 1.0)
		var at: Vector2 = particle.at if reduced else particle.at + particle.velocity * t \
			+ Vector2(0, 260.0 * t * t)
		if not FIELD.grow(10.0).has_point(at):
			continue
		var alpha: float = 1.0 - k * k
		var shade := Color(particle.tint, alpha)
		match particle.kind:
			0:
				# Glass shard: a wedge with a lit inner facet.
				var radius: float = particle.size * (1.0 - k * 0.3)
				var angle: float = particle.spin * t + particle.velocity.angle()
				var side := Vector2.from_angle(angle + 1.1) * radius
				var tip := at + Vector2.from_angle(angle) * radius * 1.9
				canvas.draw_colored_polygon(PackedVector2Array([tip, at + side, at - side]), Color(particle.tint.darkened(0.05), alpha))
				canvas.draw_colored_polygon(PackedVector2Array([at.lerp(tip, 0.5), at + side * 0.45, at - side * 0.45]),
					Color(particle.tint.lightened(0.5), alpha * 0.75))
			1:
				var tail: Vector2 = particle.velocity * 0.02
				canvas.draw_line(at, at - tail, shade, maxf(1.0, particle.size * 0.8), true)
				canvas.draw_circle(at, maxf(0.7, particle.size * 0.5), Color(particle.tint.lightened(0.6), alpha), true, -1, true)
			_:
				var r: float = particle.size * (1.2 - k * 0.5)
				for i in range(2):
					var axis := Vector2.from_angle(float(i) * PI * 0.5)
					canvas.draw_line(at - axis * r * 2.0, at + axis * r * 2.0, shade, 1.3, true)
				canvas.draw_circle(at, maxf(0.8, r * 0.5), Color(1, 0.98, 0.9, alpha), true, -1, true)

func draw_coins(canvas: CanvasItem) -> void:
	for coin in coins:
		if coin.life <= 0.0:
			continue
		var t: float = coin.age - coin.delay
		if t < 0.0:
			continue
		var k: float = clampf(t / maxf(0.01, coin.life - coin.delay), 0.0, 1.0)
		var eased := ease(k, 0.55)
		var control := Vector2((float(coin.from.x) + TARGET.x) * 0.5, minf(float(coin.from.y), TARGET.y) - 52.0)
		var from: Vector2 = coin.from
		var at: Vector2 = from.lerp(control, eased).lerp(control.lerp(TARGET, eased), eased)
		draw_coin(canvas, at, 7.0 - 1.5 * k, 1.0 - smoothstep(0.85, 1.0, k))

func draw_coin(canvas: CanvasItem, at: Vector2, radius: float, alpha: float) -> void:
	canvas.draw_circle(at + Vector2(0, radius * 0.14), radius, Color(0.55, 0.34, 0.10, alpha), true, -1, true)
	canvas.draw_circle(at, radius * 0.94, Color(0.86, 0.65, 0.24, alpha), true, -1, true)
	canvas.draw_circle(at - Vector2(0, radius * 0.1), radius * 0.78, Color(GOLD, alpha), true, -1, true)
	canvas.draw_arc(at - Vector2(0, radius * 0.12), radius * 0.56, PI * 1.0, PI * 1.9, 10, Color(1.0, 0.95, 0.72, alpha * 0.9), maxf(1.0, radius * 0.16), true)

## Wave pips under the top edge of the field. A cleared wave lights up, the
## current one is a solid gold bead, and future waves stay hollow. Kept on the
## right so it never sits on the mouth of the track.
func draw_level_chip(canvas: CanvasItem) -> void:
	var total := wave_count()
	if total <= 0:
		return
	var wave := clampi(int(activity.get("stage", 1)), 1, total)
	var done: bool = activity.get("level_done", false)
	var width := float(total) * 15.0
	var x := 450.0 - width
	canvas.draw_rect(Rect2(x - 8.0, 58.0, width + 14.0, 16.0), Color(0.98, 0.95, 0.84, 0.5))
	for i in range(total):
		var at := Vector2(x + float(i) * 15.0 + 5.0, 66.0)
		if done or i < wave - 1:
			canvas.draw_circle(at, 4.2, Color("c9a45f"), true, -1, true)
			canvas.draw_circle(at - Vector2(0, 0.8), 2.4, Color("f8dfa4"), true, -1, true)
		elif i == wave - 1:
			canvas.draw_circle(at, 5.4, Color("7d6440"), true, -1, true)
			canvas.draw_circle(at, 3.4, Color("f4c15c"), true, -1, true)
		else:
			canvas.draw_arc(at, 4.0, 0, TAU, 12, Color("8a6a3c", 0.55), 1.3, true)

## Result card. Everything on it is read from the round state, so reopening it
## can never change a number or pay a coin twice.
func draw_overlay() -> void:
	if activity.is_empty():
		return
	var done: bool = activity.get("level_done", false)
	var failed: bool = activity.ended and not bool(activity.get("won", false))
	if not done and not failed:
		return
	var c := overlay
	panel(c, Rect2(3, 3, 474, 394), Color(0.12, 0.10, 0.06, 0.42), Color.TRANSPARENT, 16)
	panel(c, Rect2(56, 57, 368, 281), Color("fdf4dd"), Color("c9a97f"), 14, 9)
	var level := int(activity.get("level", 1))
	var title := "第 %d 关 · 通关" % level if done else "第 %d 关 · 失守" % level
	copy(c, title, Vector2(78, 89), 22, INK)
	copy(c, "珠链已清空" if done else "珠链到达树洞", Vector2(306, 88), 13,
		Color("5f733d") if done else Color("954b38"))
	panel(c, Rect2(76, 105, 184, 94), Color("fbeac0"), Color("dbb771"), 11)
	copy(c, "预计金币", Vector2(91, 126), 12, MUTED)
	draw_coin(c, Vector2(109, 160), 13, 1.0)
	copy(c, "+" + CoinFormat.format(roundi(shown_coin)), Vector2(130, 173), 35, Kit.COIN_INK)
	copy(c, "离开小游戏时结算", Vector2(91, 189), 11, MUTED)
	panel(c, Rect2(269, 105, 135, 94), Color("f8efd9"), Color("dcc59a"), 11)
	copy(c, "总得分", Vector2(285, 127), 12, MUTED)
	copy(c, "%d 分" % int(activity.score), Vector2(285, 169), 21, INK)
	panel(c, Rect2(76, 209, 328, 56), Color("f9f1de"), Color("ddc8a7"), 9)
	c.draw_line(Vector2(239, 221), Vector2(239, 253), Color("dfcdb1"), 1)
	copy(c, "最高连击", Vector2(158, 230), 11, MUTED, true)
	copy(c, "×%d" % int(activity.get("best_combo", 0)), Vector2(158, 253), 16, INK, true)
	copy(c, "消除珠子", Vector2(322, 230), 11, MUTED, true)
	copy(c, "%d 颗" % pop_total, Vector2(322, 253), 16, INK, true)

func draw_banner(canvas: CanvasItem) -> void:
	if banner_time <= 0.0 or banner.is_empty():
		return
	var alpha: float = clampf(banner_time / 0.22, 0.0, 1.0)
	var px := 19
	var tint_colour := Color("f6e6bd")
	if banner_kind == "warn":
		tint_colour = Color("ffd2c0")
	elif banner_kind == "freeze":
		tint_colour = Color("d6f2ff")
	elif banner_kind == "retro":
		tint_colour = Color("d8fff2")
	var width := font.get_string_size(banner, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2(240 - width * 0.5, 130)
	canvas.draw_string_outline(font, at, banner, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0.20, 0.14, 0.06, alpha * 0.8))
	canvas.draw_string(font, at, banner, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(tint_colour, alpha))

# ---------------------------------------------------------------- frame

func frame(a: Dictionary, dt: float, quiet_motion: bool, reward: int, audio: Node) -> void:
	activity = a
	reduced = quiet_motion
	audio_ref = audio
	var step: float = 0.0 if a.paused else dt
	clock += step
	# A new map means a new backdrop, a new track and no leftover animations.
	var level_now := int(a.get("level", 1))
	if level_now != level_seen:
		if level_seen >= 0:
			vis.clear()
			inserts.clear()
			ins_time.clear()
			chain_count = 0
			shot_at = Vector2.INF
		level_seen = level_now
		pond_at = Vector2.INF
		backdrop.queue_redraw()
		live.queue_redraw()
	# The result card is a real layer with real buttons.
	var done: bool = a.get("level_done", false)
	var failed: bool = a.ended and not bool(a.get("won", false))
	var show_result := not a.is_empty() and (done or failed)
	overlay.visible = show_result
	next_button.visible = show_result and done
	retry_button.visible = show_result and failed
	exit_button.visible = show_result
	if show_result:
		overlay.queue_redraw()
	if not a.paused:
		for event in a.events:
			if event.seq > seen:
				seen = event.seq
				receive(event)
	for effect in effects:
		if effect.life <= 0.0:
			continue
		effect.age += step
		if effect.age >= effect.life:
			effect.life = 0.0
	for particle in particles:
		if particle.life > 0.0:
			particle.age += step
			if particle.age >= particle.life:
				particle.life = 0.0
	for coin in coins:
		if coin.life > 0.0:
			coin.age += step
			if coin.age >= coin.life:
				coin.life = 0.0
	recoil_age += step
	flash = maxf(0.0, flash - step)
	swap_time = maxf(0.0, swap_time - step)
	var was_loading := load_age
	load_age = minf(1.0, load_age + step / RELOAD_TIME)
	if was_loading < 1.0 and load_age >= 1.0 and not a.ended:
		audio("load", 0)
	shake = maxf(0.0, shake - step)
	danger_pulse = maxf(0.0, danger_pulse - step)
	banner_time = maxf(0.0, banner_time - step)
	var combo_before := combo_time
	combo_time = maxf(0.0, combo_time - step)
	# The chain is over: let the banked points fly to the cabinet's coin tray.
	# Purely decorative, the score was already committed by the rules layer.
	if combo_before > 0.0 and combo_time <= 0.0 and int(a.get("combo_score", 0)) > 0 and not reduced:
		spawn_fly(int(a.get("combo_score", 0)))
	combo_score = int(a.get("combo_score", 0))
	for i in range(ghosts.size() - 1, -1, -1):
		ghosts[i].age = float(ghosts[i].age) + step
		if float(ghosts[i].age) - float(ghosts[i].delay) >= float(ghosts[i].life):
			ghosts.remove_at(i)
	for i in range(squeezes.size() - 1, -1, -1):
		squeezes[i].age = float(squeezes[i].age) + step
		if float(squeezes[i].age) >= float(squeezes[i].life):
			squeezes.remove_at(i)
	# The marble in flight is the only thing that can hold the trail: it stops
	# the instant the shot resolves and the last position is kept for the insert.
	if a.shot.is_empty():
		shot_age = 0.0
	else:
		var shot: Dictionary = a.shot
		var at := Vector2(shot.x, shot.y)
		shot_at = at
		shot_age += step
	# A bead pushed out of the grotto kicks up a little moss dust.
	var live_beads: Array = a.marble.beads
	if live_beads.size() > chain_count and not reduced and float(a.marble.get("entry", 0.0)) > 0.0:
		var mouth := Track.point_at(track(), 0.0)
		spawn_particles(mouth, Color("d9cba6"), 2, 1, 0.35)
	chain_count = live_beads.size()
	if reward != quote:
		var gained := reward - quote
		coin_from = quote
		coin_to = reward
		quote = reward
		coin_anim = 0.0
		if gained > 0:
			spend_coins(gained)
	coin_anim = minf(1.0, coin_anim + step / 0.5)
	shown_coin = float(reward) if reduced else lerpf(float(coin_from), float(coin_to), smoothstep(0.25, 1.0, coin_anim))
	# Rendered arc positions trail the logical ones so insertion and absorption
	# never snap, without ever feeding back into the rules. A fast chain (the
	# entry rush, a retro pull) is followed tightly instead of dragging behind,
	# otherwise the marble visibly hits something the rules disagree with.
	var beads: Array = a.marble.beads
	var next: Dictionary = {}
	var chain_speed: float = float(a.marble.get("move_speed", a.marble.speed))
	var rate: float = 26.0 + smoothstep(40.0, 210.0, chain_speed) * 220.0
	var ease_factor: float = 1.0 if reduced else 1.0 - exp(-rate * dt)
	for bead in beads:
		var id := int(bead.id)
		var logical := float(bead.s)
		if inserts.has(id):
			var travel: float = clampf(float(ins_time.get(id, 0.0)) + dt / 0.11, 0.0, 1.0)
			ins_time[id] = travel
			next[id] = logical
			if travel >= 1.0:
				inserts.erase(id)
				ins_time.erase(id)
			continue
		var current: float = float(vis.get(id, logical))
		var eased: float = lerpf(current, logical, ease_factor)
		next[id] = logical if absf(eased - logical) < 0.05 else eased
	vis = next
	# A bead that was removed mid-insert must not leave a dangling animation.
	if inserts.size() > vis.size():
		for id in inserts.keys():
			if not vis.has(id):
				inserts.erase(id)
				ins_time.erase(id)
	bead_layer.queue_redraw()
	front.queue_redraw()
	live.queue_redraw()
	# The rig only repaints when the barrel moves, reloads, swaps or recoils.
	var key: float = aim_angle() * 500.0 + minf(recoil_age, 0.30) * 240.0 + load_age * 60.0 \
		+ swap_time * 80.0 + flash * 120.0 + float(activity.get("color", 0)) * 0.13 \
		+ float(activity.get("next", 0)) * 0.017
	if absf(key - rig_key) > 0.0005:
		rig_key = key
		rig.queue_redraw()

func spend_coins(amount: int) -> void:
	var origin := Vector2(300, 330)
	var count := mini(COINS, 2 + amount)
	for i in range(count):
		var coin := coins[coin_index % COINS]
		coin_index += 1
		coin.age = 0.0
		coin.delay = float(i) * 0.05
		coin.life = 0.5 + float(coin.delay)
		coin.from = origin
	if audio_ref != null:
		audio_ref.cue("coin", amount)
