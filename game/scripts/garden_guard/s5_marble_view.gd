extends Control
const ResultPanel = preload("res://scripts/garden_guard/s5_arcade_result_panel.gd")
## Presentation for 连珠小径. The activity owns every rule; this view only plays
## back numbered events and draws the garden the chain travels through.

const Rules = preload("res://scripts/garden_guard/s5_marble.gd")
const MarbleLevels = preload("res://scripts/garden_guard/s5_marble_levels.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
const Track = Rules.Track

const FOOTER_Y := 355
const FIELD := Rect2(13, 56, 454, 283)
const INK := Color("4a3221")
const MUTED := Color("6b5a45")
const GOLD := Color("f4c15c")
const COLORS := [Color("e05a4c"), Color("4f97d6"), Color("57a862"),
	Color("e6b23c"), Color("9670cb"), Color("e08a3c")]
const SHADE := [Color("8d2f28"), Color("2c6394"), Color("2f6b39"),
	Color("98701d"), Color("5e4489"), Color("96501f")]
const MARBLE_KEYS := ["red", "blue", "green", "yellow", "purple", "orange"]
const SPECIAL_KEYS := ["", "bomb", "freeze", "retro"]
const PITCH := Rules.PITCH
const TARGET := Vector2(360, 27)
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
var track_line := Line2D.new()
var live := Node2D.new()
var bead_layer := Node2D.new()
## The launcher sits above the beads but is redrawn only when it actually
## moves, which keeps an idle cabinet cheap.
var rig := Node2D.new()
var front := Node2D.new()
var frame_layer := Node2D.new()
var rig_key := 1e30
var frame_hud_key := ""
var frame_top_fx := false
var frost_age := 0.0
var banner_styles: Dictionary = {}
var effects: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var coins: Array[Dictionary] = []
var effect_index := 0
var particle_index := 0
var coin_index := 0
var panels := {}
## 关卡结束层：公共结算组件（popup）+ 真实按钮。
var result_buttons: Array[Button] = []
var next_button: Button
var retry_button: Button
var exit_button: Button
var exit_cb: Callable = Callable()
## 局内结算换成了公共结算组件（popup 模式），关卡结束层不再单独画一套卡片。
var result_panel: Control
var result_key := ""
var app_ref: Node
var level_seen := -1
var combos_done := 0
var pop_total := 0
var stream_t := -1.0
var heartbeat_cd := 0.0
var plaque_clean_style: StyleBoxTexture = null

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
	if is_inside_tree():
		sync_track_line()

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
	track_line.name = "TrackLine"
	track_line.width = 48.0
	track_line.texture = Journal.texture("scene/marble/track_strip")
	track_line.texture_mode = Line2D.LINE_TEXTURE_TILE
	track_line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	track_line.joint_mode = Line2D.LINE_JOINT_ROUND
	track_line.begin_cap_mode = Line2D.LINE_CAP_NONE
	track_line.end_cap_mode = Line2D.LINE_CAP_NONE
	add_child(track_line)
	add_child(live)
	live.draw.connect(draw_live)
	add_child(bead_layer)
	bead_layer.draw.connect(draw_beads)
	add_child(rig)
	rig.scale = Vector2.ONE * Rules.LAUNCHER_SCALE
	rig.draw.connect(draw_rig)
	add_child(front)
	front.draw.connect(draw_front)
	add_child(frame_layer)
	frame_layer.draw.connect(draw_frame_layer)
	for i in range(FX):
		effects.append({"kind": "", "age": 0.0, "life": 0.0, "at": Vector2.ZERO, "delay": 0.0,
			"color": 0, "value": 0, "tier": 0, "text": "", "from": Vector2.ZERO, "size": 0.0})
	for i in range(PARTICLES):
		particles.append({"kind": 0, "age": 0.0, "life": 0.0, "at": Vector2.ZERO,
			"velocity": Vector2.ZERO, "spin": 0.0, "size": 0.0, "tint": Color.WHITE,
			"delay": 0.0})
	for i in range(COINS):
		coins.append({"age": 0.0, "life": 0.0, "delay": 0.0, "from": Vector2.ZERO})
	build_result_buttons()
	sync_track_line()
	backdrop.queue_redraw()
	front.queue_redraw()
	bead_layer.queue_redraw()
	frame_layer.queue_redraw()

## The three decisions a finished level offers. They are real buttons so the
## cabinet's own pointer routing keeps working; the card itself is painted.
func build_result_buttons() -> void:
	next_button = result_button("下一关", Rect2(84, 272, 146, 36), func(): _advance(), true)
	retry_button = result_button("重试本关", Rect2(84, 272, 146, 36), func(): _retry(), true)
	exit_button = result_button("返回小院", Rect2(250, 272, 146, 36), func(): _exit(), false)

func result_button(text: String, rect: Rect2, action: Callable, primary: bool) -> Button:
	var node := Button.new()
	node.text = text
	node.position = rect.position
	node.size = rect.size
	node.focus_mode = Control.FOCUS_NONE
	node.add_theme_font_size_override("font_size", 14)
	# 和整页结算同一套按钮材质，只去掉描边之外的装饰。
	ResultPanel.style_action(node, ResultPanel.THEMES["play_marble"], primary)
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
	frame_hud_key = ""
	frame_top_fx = false
	sync_track_line()
	backdrop.queue_redraw()
	live.queue_redraw()
	bead_layer.queue_redraw()
	front.queue_redraw()
	rig.queue_redraw()
	frame_layer.queue_redraw()

# ---------------------------------------------------------------- materials

static func marble_surface(color: int) -> Texture2D:
	return Journal.texture("scene/marble/marble_" + MARBLE_KEYS[clampi(color, 0, MARBLE_KEYS.size() - 1)])

static func marble_special(special: int) -> Texture2D:
	if special <= 0 or special >= SPECIAL_KEYS.size():
		return null
	return Journal.texture("scene/marble/marble_" + SPECIAL_KEYS[special])

static func marble_gloss() -> Texture2D:
	return Journal.texture("scene/marble/marble_gloss")

func draw_marble(canvas: CanvasItem, at: Vector2, color: int, special: int = 0,
		size_px: float = 31.0, alpha: float = 1.0, roll: float = 0.0, tangent: Vector2 = Vector2.RIGHT, wild: bool = false) -> void:
	# @2x textures are 64x64 with a 62 px visible marble diameter.
	var k := size_px / 62.0
	var r := size_px * 0.5
	var mod := Color(1, 1, 1, alpha)
	if wild:
		# Morning Dew Rainbow Marble: iridescent rotating halo + pearl core!
		var hue := fposmod(clock * 0.65, 1.0)
		var irid := Color.from_hsv(hue, 0.55, 1.0, alpha)
		canvas.draw_circle(at, r, irid, true, -1, true)
		canvas.draw_arc(at, r * 0.72, clock * 3.0, clock * 3.0 + PI * 1.4, 20, Color.from_hsv(fposmod(hue + 0.35, 1.0), 0.7, 1.0, alpha), 2.8, true)
		canvas.draw_circle(at + Vector2(-r * 0.25, -r * 0.28), r * 0.32, Color(1.0, 1.0, 1.0, 0.85 * alpha), true, -1, true)
		return
	var surf := marble_surface(color)
	if surf != null:
		canvas.draw_set_transform(at, roll, Vector2(k, k))
		canvas.draw_texture(surf, Vector2(-32.0, -32.0), mod)
	canvas.draw_set_transform(Vector2.ZERO)
	# Visible 3D tangent-rolling marbled glint (makes even concentric red beads visibly roll!)
	if special == Rules.SPECIAL_NONE and alpha > 0.3:
		var band_phase := sin(roll)
		var glint_off := tangent * (band_phase * r * 0.46)
		var glint_a := (1.0 - absf(band_phase) * 0.65) * 0.30 * alpha
		canvas.draw_circle(at + glint_off, r * 0.24, Color(1.0, 0.99, 0.94, glint_a), true, -1, true)
	# Translucent crystal-core special markings: keeps 100% of bead base color instantly readable!
	if special != Rules.SPECIAL_NONE:
		var pulse := 0.75 + 0.25 * sin(clock * 7.0) if not reduced else 0.9
		match special:
			Rules.SPECIAL_BOMB:
				canvas.draw_arc(at, r * 0.78, 0.0, TAU, 22, Color(1.0, 0.82, 0.32, 0.95 * pulse * alpha), 2.4, true)
				canvas.draw_circle(at, r * 0.26, Color(1.0, 0.96, 0.72, 0.9 * alpha), true, -1, true)
				for k_ray in range(4):
					var ang := clock * 2.5 + float(k_ray) * PI * 0.5
					var dir := Vector2.from_angle(ang)
					canvas.draw_line(at + dir * (r * 0.34), at + dir * (r * 0.66), Color(1.0, 0.92, 0.56, 0.9 * alpha), 1.6, true)
			Rules.SPECIAL_FREEZE:
				canvas.draw_arc(at, r * 0.78, 0.0, TAU, 22, Color(0.68, 0.95, 1.0, 0.95 * pulse * alpha), 2.4, true)
				for k_ray in range(3):
					var ang := float(k_ray) * PI / 3.0 + clock * 0.6
					var dir := Vector2.from_angle(ang)
					canvas.draw_line(at - dir * (r * 0.52), at + dir * (r * 0.52), Color(0.90, 0.99, 1.0, 0.92 * alpha), 1.5, true)
			Rules.SPECIAL_RETRO:
				canvas.draw_arc(at, r * 0.78, 0.0, TAU, 22, Color(0.84, 0.66, 1.0, 0.95 * pulse * alpha), 2.4, true)
				var back_dir := -tangent
				var side_dir := tangent.orthogonal()
				for step_c: float in [-1.5, 3.5]:
					var tip: Vector2 = at + back_dir * (r * 0.22 + step_c)
					canvas.draw_polyline(PackedVector2Array([
						tip - back_dir * 4.2 + side_dir * 4.2,
						tip,
						tip - back_dir * 4.2 - side_dir * 4.2
					]), Color(0.98, 0.93, 1.0, 0.95 * alpha), 1.8, true)
	canvas.draw_set_transform(at, 0.0, Vector2(k, k))
	var gloss := marble_gloss()
	if gloss != null:
		canvas.draw_texture(gloss, Vector2(-32.0, -32.0), mod)
	canvas.draw_set_transform(Vector2.ZERO)

func sync_track_line() -> void:
	if activity.is_empty():
		return
	var data := track()
	if data.has("points"):
		track_line.points = data.points

func meadow_theme_id() -> String:
	var cfg := Rules.level_config(activity)
	if cfg.has("meadow"):
		return "scene/marble/meadow_" + str(cfg.meadow)
	var tpl := String(cfg.get("template", "s_curve"))
	if tpl in ["moss_loop", "spiral"]:
		return "scene/marble/meadow_moss"
	if tpl == "double_arc":
		return "scene/marble/meadow_dusk"
	return "scene/marble/meadow_spring"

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
	var meadow := Journal.texture(meadow_theme_id())
	if meadow != null:
		canvas.draw_texture_rect(meadow, FIELD, false)
	else:
		canvas.draw_rect(FIELD, Color("93b169"))
	draw_pond(canvas)

## The pond is a garden feature, not a fixed decoration: a generated track may
## run straight through it. The water moves to the first candidate that stays
## clear of both the chain and the launcher, and is dropped if none is free.
const POND_SPOTS := [Vector2(118, 224), Vector2(362, 164), Vector2(148, 146), Vector2(332, 248), Vector2(246, 202)]

var pond_at := Vector2.INF

func pond_center() -> Vector2:
	if pond_at.is_finite():
		return pond_at
	var data := track()
	var start := launcher()
	for spot in POND_SPOTS:
		if spot.distance_to(start) < 68.0:
			continue
		if data.get("points", PackedVector2Array()).size() < 4:
			pond_at = spot
			return pond_at
		var near := Track.nearest(data, spot)
		if Track.point_at(data, near).distance_to(spot) > 46.0:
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
	canvas.draw_set_transform(center, 0.0, Vector2(1.0, 33.0 / 60.0))
	canvas.draw_arc(Vector2.ZERO, 57.0, 0.4, 2.7, 24, Color("6f8a5a", 0.5), 1.8, true)
	canvas.draw_set_transform(Vector2.ZERO)

# ---------------------------------------------------------------- live layer

func draw_live() -> void:
	if activity.is_empty():
		return
	var canvas := live
	var data := track()
	var start_at := Track.point_at(data, 0.0) - Track.tangent_at(data, 0.0) * 10.0
	var end := Track.point_at(data, data.length)
	var center := end + Track.tangent_at(data, data.length) * 6.0
	var pulse: float = 0.5 + 0.5 * sin(clock * 2.1)
	var marble: Dictionary = activity.get("marble", {}) if activity.has("marble") else {}
	var danger: float = clampf(float(marble.get("danger", 0.0)), 0.0, 1.0)
	var heat: float = smoothstep(0.72, 1.0, danger)
	var entry: float = clampf(float(marble.get("entry", 0.0)), 0.0, 1.0)
	# Water ripple in the pond sits under the track end holes.
	var pond := pond_center()
	if pond_fits():
		canvas.draw_set_transform(pond, 0.0, Vector2(1.0, 33.0 / 60.0))
		for i in range(3):
			var phase := fmod(clock * 0.32 + float(i) * 0.33, 1.0)
			canvas.draw_arc(Vector2.ZERO, 12.0 + phase * 30.0, 0, TAU, 24, Color(0.85, 0.95, 0.92, 0.22 * (1.0 - phase)), 1.4, true)
		canvas.draw_set_transform(Vector2.ZERO)
	var burrow := Journal.texture("scene/marble/start_burrow")
	if burrow != null:
		canvas.draw_texture_rect(burrow, Rect2(start_at - Vector2(26, 27), Vector2(52, 52)), false)
	var hole_calm := Journal.texture("scene/marble/end_hole_0")
	if hole_calm != null:
		canvas.draw_texture_rect(hole_calm, Rect2(center - Vector2(28, 25), Vector2(56, 56)), false)
	if heat > 0.01:
		var hole_hot := Journal.texture("scene/marble/end_hole_1")
		if hole_hot != null:
			canvas.draw_texture_rect(hole_hot, Rect2(center - Vector2(28, 25), Vector2(56, 56)), false, Color(1, 1, 1, heat))
	# While a wave is rolling in the grotto mouth breathes warm air.
	if entry > 0.01:
		var mouth := Track.point_at(data, 0.0)
		var shimmer: float = 0.55 + 0.45 * sin(clock * 9.0)
		canvas.draw_circle(mouth, 17.0 + 7.0 * entry, Color(1.0, 0.93, 0.74, 0.10 * entry * shimmer), true, -1, true)
		canvas.draw_arc(mouth, 20.0 + 4.0 * shimmer, 0, TAU, 22, Color(1.0, 0.95, 0.78, 0.18 * entry), 1.6, true)
	if heat > 0.01:
		var glow_tex := Journal.texture("scene/marble/danger_glow")
		if glow_tex != null:
			canvas.draw_texture_rect(glow_tex, FIELD, false, Color(1, 1, 1, heat * (0.75 + 0.25 * pulse)))

# ---------------------------------------------------------------- beads

func bead_position(bead: Dictionary) -> Vector2:
	return Track.point_at(track(), float(bead.s))

func draw_beads() -> void:
	if activity.is_empty():
		return
	var beads: Array = activity.marble.beads
	var data := track()
	var offset := Vector2.ZERO
	if not reduced and shake > 0.0:
		var amp := minf(4.2, shake * 18.0)
		offset = Vector2(sin(shake * 160.0) * amp, cos(shake * 195.0) * amp * 0.6)
	# Render rich dual magnetic energy strands + lock-on rings + streaming sparks across matching-color gaps!
	var groups := Rules.group_bounds(beads)
	if groups.size() > 1 and not reduced:
		var charging: bool = float(activity.marble.get("mag_charge", 0.0)) > 0.0
		for g in range(1, groups.size()):
			var front_idx: int = groups[g - 1][1]
			var rear_idx: int = groups[g][0]
			if int(beads[front_idx].color) != int(beads[rear_idx].color):
				continue
			var s_front: float = float(vis.get(int(beads[front_idx].id), float(beads[front_idx].s)))
			var s_rear: float = float(vis.get(int(beads[rear_idx].id), float(beads[rear_idx].s)))
			var p_front := Track.point_at(data, s_front) + offset
			var p_rear := Track.point_at(data, s_rear) + offset
			var strand_col := tint(int(beads[rear_idx].color)).lightened(0.45)
			var pulse_ring: float = 0.72 + 0.28 * sin(clock * 24.0)
			# Glowing lock-on attraction halos around both opposing gap beads
			for end_pt: Vector2 in [p_front, p_rear]:
				bead_layer.draw_arc(end_pt, 17.5 + (2.0 * pulse_ring if charging else 0.8), 0.0, TAU, 24,
					Color(strand_col, 0.86), 2.4, true)
				bead_layer.draw_arc(end_pt, 20.5, 0.0, TAU, 24, Color(1.0, 0.96, 0.78, 0.42 * pulse_ring), 1.4, true)
			# Dual curved sinusoidal magnetic strands hugging the track curve between front and rear
			var strand_a := PackedVector2Array()
			var strand_b := PackedVector2Array()
			var seg_steps := 10
			for k in range(seg_steps + 1):
				var u: float = float(k) / float(seg_steps)
				var s_at: float = lerpf(s_front, s_rear, u)
				var pt := Track.point_at(data, s_at) + offset
				var perp := Track.tangent_at(data, s_at).orthogonal()
				var env := sin(PI * u)
				var wave := sin(u * TAU * 1.5 - clock * 26.0) * (5.8 if charging else 4.2) * env
				strand_a.append(pt + perp * wave)
				strand_b.append(pt - perp * wave * 0.85)
			bead_layer.draw_polyline(strand_a, Color(strand_col, 0.85), 2.8, true)
			bead_layer.draw_polyline(strand_b, Color(1.0, 0.97, 0.80, 0.72), 1.8, true)
			# Animated golden attraction sparks racing from FRONT toward REAR to clearly show pullback direction!
			for sp_i in range(3):
				var sp_u: float = fposmod(clock * 2.6 + float(sp_i) / 3.0, 1.0)
				var sp_pt := Track.point_at(data, lerpf(s_front, s_rear, sp_u)) + offset
				var sp_r: float = (2.8 if charging else 3.4) * sin(PI * sp_u)
				if sp_r > 0.4:
					bead_layer.draw_circle(sp_pt, sp_r + 1.4, Color(strand_col, 0.45), true, -1, true)
					bead_layer.draw_circle(sp_pt, sp_r, Color(1.0, 0.99, 0.88, 0.95), true, -1, true)
	var frozen: float = float(activity.marble.get("freeze", 0.0))
	for i in range(beads.size() - 1, -1, -1):
		var bead: Dictionary = beads[i]
		var id := int(bead.id)
		var shown: float = float(vis.get(id, float(bead.s)))
		var at := Track.point_at(data, shown) + offset
		var tang := Track.tangent_at(data, shown)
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
			Color(0.14, 0.18, 0.08, 0.24), true, -1, true)
		var special := int(bead.special)
		var roll := 0.0 if special != Rules.SPECIAL_NONE else fmod(shown / Rules.BEAD_RADIUS, TAU)
		draw_marble(bead_layer, at, int(bead.color), special, size, 1.0, roll, tang)
		# Per-bead frost shell while frozen (instead of covering the turret face!)
		if frozen > 0.0:
			var fa := clampf(frozen / 0.45, 0.0, 1.0)
			bead_layer.draw_arc(at, size * 0.50, 0.0, TAU, 20, Color(0.76, 0.96, 1.0, 0.80 * fa), 2.0, true)
			bead_layer.draw_circle(at + Vector2(-4.5, -4.5), 2.4, Color(1.0, 1.0, 1.0, 0.72 * fa), true, -1, true)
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
	if int(Rules.level_config(activity).get("gen", 1)) >= 2:
		return launcher() - aim_direction() * 28.0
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
	draw_marble(canvas, at, color, special, size, alpha, 0.0)

func draw_rig() -> void:
	if activity.is_empty() or not activity.has("marble"):
		return
	# Keep the level's pivot fixed while scaling the entire launcher assembly.
	rig.position = launcher() * (1.0 - Rules.LAUNCHER_SCALE)
	draw_launcher(rig)

func draw_front() -> void:
	if activity.is_empty():
		return
	draw_burrow_caps(front)
	draw_berry(front)
	draw_clear_stream(front)
	draw_aim(front)
	draw_shot(front)
	draw_particles(front)
	for effect in effects:
		if effect.life > 0.0 and effect.kind != "fly":
			draw_effect(front, effect)
	draw_status(front)
	draw_banner(front)
	if bool(activity.get("paused", false)) and not bool(activity.get("ended", false)) and not bool(activity.get("level_done", false)):
		draw_pause(front)

## Foreground burrow archway lips drawn ABOVE bead_layer so beads physically emerge from & enter the holes!
func draw_burrow_caps(canvas: CanvasItem) -> void:
	var data := track()
	var start_pt := Track.point_at(data, 0.0)
	var start_t := Track.tangent_at(data, 0.0)
	var start_at := start_pt - start_t * 11.0
	var s_perp := start_t.orthogonal()
	# Mossy stone arch lip over start grotto
	canvas.draw_arc(start_at, 19.0, (-start_t).angle() - 1.15, (-start_t).angle() + 1.15, 16, Color("5c4832"), 6.5, true)
	canvas.draw_arc(start_at, 19.0, (-start_t).angle() - 1.05, (-start_t).angle() + 1.05, 14, Color("7ba05c"), 3.2, true)
	# Tree burrow hood + active suction vortex over end hole
	var end_pt := Track.point_at(data, data.length)
	var end_t := Track.tangent_at(data, data.length)
	var end_at := end_pt + end_t * 7.0
	var danger: float = clampf(float(activity.marble.get("danger", 0.0)), 0.0, 1.0)
	if danger > 0.65 or danger_pulse > 0.0:
		var heat := maxf(smoothstep(0.65, 1.0, danger), clampf(danger_pulse / 1.2, 0.0, 1.0))
		for k in range(2):
			var phase := fposmod(clock * 1.8 + float(k) * 0.5, 1.0)
			var vr := lerpf(28.0, 6.0, phase)
			canvas.draw_arc(end_at, vr, clock * 4.0 + float(k) * PI, clock * 4.0 + float(k) * PI + PI * 1.25, 18,
				Color(Color("ff7a4a"), heat * sin(PI * phase) * 0.68), 2.2, true)
	canvas.draw_arc(end_at, 20.0, end_t.angle() - 1.1, end_t.angle() + 1.1, 16, Color("4a3220"), 6.5, true)
	canvas.draw_arc(end_at, 20.0, end_t.angle() - 0.95, end_t.angle() + 0.95, 14, Color("8d6644"), 2.6, true)

## Timed Golden Dew Berry target floating in open meadow space
func draw_berry(canvas: CanvasItem) -> void:
	var berry: Dictionary = activity.marble.get("berry", {})
	if berry.is_empty():
		return
	var at := Vector2(float(berry.x), float(berry.y))
	var ttl := float(berry.ttl)
	var bob := 0.0 if reduced else sin(clock * 5.2) * 3.0
	var pos := at + Vector2(0, bob)
	var alpha := clampf(ttl / 0.8, 0.0, 1.0)
	var pulse := 0.75 + 0.25 * sin(clock * 8.0) if not reduced else 0.9
	canvas.draw_circle(pos, 17.5 + pulse * 3.5, Color(GOLD, 0.16 * alpha), true, -1, true)
	canvas.draw_arc(pos, 15.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(ttl / 7.5, 0.0, 1.0), 24,
		Color(GOLD, 0.85 * alpha), 2.0, true)
	canvas.draw_circle(pos, 10.5, Color("d88f1e", alpha), true, -1, true)
	canvas.draw_circle(pos + Vector2(-1.5, -2.0), 7.8, Color("ffd966", alpha), true, -1, true)
	canvas.draw_circle(pos + Vector2(-3.5, -4.0), 3.0, Color(1.0, 1.0, 0.92, 0.9 * alpha), true, -1, true)
	# Twin green dew leaves on top
	ellipse(canvas, pos + Vector2(-3.0, -10.5), 4.5, 2.2, Color("5ba852", alpha))
	ellipse(canvas, pos + Vector2(3.5, -10.5), 4.5, 2.2, Color("72be62", alpha))

## Emerald Stream Sweep racing down the cleared stone path on wave/level victory!
func draw_clear_stream(canvas: CanvasItem) -> void:
	if stream_t < 0.0 or stream_t >= 1.0 or reduced:
		return
	var data := track()
	var length := float(data.length)
	var head_s := stream_t * length
	for i in range(10):
		var s := head_s - float(i) * 18.0
		if s < 0.0 or s > length:
			continue
		var p := Track.point_at(data, s)
		var k := 1.0 - float(i) / 10.0
		canvas.draw_circle(p, 5.0 + 7.5 * k, Color(0.54, 0.96, 0.74, 0.58 * k), true, -1, true)
		canvas.draw_circle(p, 2.5 + 3.5 * k, Color(1.0, 0.98, 0.84, 0.85 * k), true, -1, true)

func draw_pause(canvas: CanvasItem) -> void:
	canvas.draw_rect(FIELD, Color(0.14, 0.11, 0.07, 0.42))
	var card := Rect2(120, 152, 240, 92)
	panel(canvas, card, Color("fff8e9"), Color("b59066"), 12, 2)
	if font == null:
		return
	var title := "暂停"
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	canvas.draw_string(font, Vector2(240.0 - tw * 0.5, 184.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
	var sub := "按 P 或点击暂停键继续"
	var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	canvas.draw_string(font, Vector2(240.0 - sw * 0.5, 207.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MUTED)
	var info := "第 %d 关 · 第 %d/%d 波" % [int(activity.get("level", 1)), clampi(int(activity.get("stage", 1)), 1, wave_count()), wave_count()]
	var iw := font.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	canvas.draw_string(font, Vector2(240.0 - iw * 0.5, 228.0), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("48967d"))

func _clean_plaque_style() -> StyleBoxTexture:
	if plaque_clean_style != null:
		return plaque_clean_style
	var base := Journal.style("scene/marble/hud_plaque")
	if base == null:
		return null
	var copy := base.duplicate() as StyleBoxTexture
	if copy.texture != null:
		var img := copy.texture.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			var w := img.get_width()
			var h := img.get_height()
			var x0 := maxi(0, w - 38)
			var y1 := mini(h, 23)
			# Mirror spotless top-left corner onto top-right green-cloth tape region (keeps bottom-right clover intact).
			for y in range(y1):
				for x in range(x0, w):
					img.set_pixel(x, y, img.get_pixel(w - 1 - x, y))
			copy.texture = ImageTexture.create_from_image(img)
	plaque_clean_style = copy
	return plaque_clean_style

func draw_frame_layer() -> void:
	var frame_tex := Journal.texture("scene/marble/cabinet_frame")
	if frame_tex != null:
		frame_layer.draw_texture_rect(frame_tex, Rect2(Vector2.ZERO, Vector2(480, 400)), false)
	var plaque := _clean_plaque_style()
	if plaque != null:
		frame_layer.draw_style_box(plaque, Rect2(16, 5, 158, 44))
	var score_box := Journal.style("scene/marble/hud_score")
	if score_box != null:
		frame_layer.draw_style_box(score_box, Rect2(344, 5, 120, 44))
	var progress_box := Journal.style("scene/marble/hud_progress")
	if progress_box != null:
		frame_layer.draw_style_box(progress_box, Rect2(192, FOOTER_Y, 78, 29))
	if not activity.is_empty():
		var total := wave_count()
		var wave := clampi(int(activity.get("stage", 1)), 1, total)
		var done: bool = bool(activity.get("level_done", false))
		var pip_done := Journal.texture("scene/marble/wave_pip_done")
		var pip_now := Journal.texture("scene/marble/wave_pip_now")
		var pip_todo := Journal.texture("scene/marble/wave_pip_todo")
		var step_x := 8.5 if total >= 4 else 9.5
		var center_x := 213.5 if total >= 4 else 215.5
		for i in range(total):
			var pip_tex := pip_done if (done or i < wave - 1) else (pip_now if i == wave - 1 else pip_todo)
			if pip_tex != null:
				var cx := center_x + step_x * float(i) - step_x * 0.5 * float(total - 1)
				frame_layer.draw_texture_rect(pip_tex, Rect2(cx - 6.0, FOOTER_Y + 8.5, 12.0, 12.0), false)
		var count_icon := Journal.texture("scene/marble/hud_count_icon")
		if count_icon != null:
			frame_layer.draw_texture_rect(count_icon, Rect2(236.0, FOOTER_Y + 8.5, 16.0, 12.0), false)
		var m: Dictionary = activity.get("marble", {})
		var left: int = (m.get("beads", []) as Array).size() + int(m.get("pending", 0))
		var total_b: int = maxi(1, int(m.get("total_wave_beads", maxi(1, left))))
		var clear_ratio: float = clampf(1.0 - float(left) / float(total_b), 0.0, 1.0)
		# Crisp emerald wave clear progress bar tucked beneath the wave pips
		var bar_r := Rect2(198.0, FOOTER_Y + 23.0, 66.0, 3.5)
		frame_layer.draw_rect(bar_r, Color("d4c4a2"))
		if clear_ratio > 0.01:
			frame_layer.draw_rect(Rect2(bar_r.position, Vector2(bar_r.size.x * clear_ratio, bar_r.size.y)), Color("4ea876"))
		if font != null:
			var text := str(left)
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			frame_layer.draw_string(font, Vector2(265.0 - w, FOOTER_Y + 19.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	draw_coins(frame_layer)
	for effect in effects:
		if effect.life > 0.0 and effect.kind == "fly":
			draw_effect(frame_layer, effect)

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
	draw_marble(canvas, at, int(shot.color), 0, 31.0, fade, 0.0, direction, bool(shot.get("wild", false)))
	if not reduced:
		canvas.draw_arc(at, 15.4, 0, TAU, 24, Color(1.0, 1.0, 1.0, 0.16 * fade), 1.2, true)

func draw_launcher(canvas: CanvasItem) -> void:
	var direction := aim_direction()
	var pull := 0.0 if reduced else recoil_offset()
	var pivot := launcher() - direction * pull
	draw_base(canvas)
	draw_next(canvas)
	draw_barrel(canvas, pivot, direction)
	if not activity.ended:
		draw_loaded(canvas, pivot, direction)
	draw_muzzle(canvas, pivot, direction)

func draw_base(canvas: CanvasItem) -> void:
	var at := launcher()
	var base_tex := Journal.texture("scene/marble/launcher_base")
	if base_tex != null:
		canvas.draw_texture_rect(base_tex, Rect2(at - Vector2(32, 30), Vector2(64, 64)), false)

func draw_barrel(canvas: CanvasItem, pivot: Vector2, direction: Vector2) -> void:
	var barrel_tex := Journal.texture("scene/marble/launcher_barrel")
	if barrel_tex == null:
		return
	canvas.draw_set_transform(pivot, direction.angle() + PI * 0.5)
	canvas.draw_texture_rect(barrel_tex, Rect2(-26, -60, 52, 76), false)
	canvas.draw_set_transform(Vector2.ZERO)

func draw_loaded(canvas: CanvasItem, pivot: Vector2, direction: Vector2) -> void:
	var seat := pivot + direction * BEAD_SEAT
	var shelf := cradle_point()
	var current := int(activity.color)
	var wild_now: bool = bool(activity.marble.get("wild_loaded", false))
	if not reduced and swap_time > 0.0:
		var k: float = 1.0 - clampf(swap_time / SWAP_TIME, 0.0, 1.0)
		var travel := ease(k, 0.42)
		var lift := sin(PI * k)
		# Normal-axis swap arc relative to barrel direction so horizontal & vertical aim both arc cleanly!
		var side_vec := direction.orthogonal() * 16.0 * lift
		draw_marble(canvas, shelf.lerp(seat, travel) + side_vec, current, 0, 31.0, 1.0, 0.0, direction, wild_now)
		draw_bead(canvas, seat.lerp(shelf, travel) - side_vec, int(activity.next), 0, 31.0)
		return
	if not reduced and load_age < 1.0:
		var travel := load_ease(load_age)
		var at := shelf.lerp(seat, travel)
		var swell := 1.0 + 0.05 * sin(PI * clampf(load_age, 0.0, 1.0))
		draw_marble(canvas, at, current, 0, 31.0 * swell, 1.0, 0.0, direction, wild_now)
		return
	# Contact shadow under the seated bead keeps it from floating in the bore.
	ellipse(canvas, seat + Vector2(1.0, 3.4), 12.0, 5.0, Color(0.10, 0.07, 0.04, 0.30))
	draw_marble(canvas, seat, current, 0, 31.0, 1.0, 0.0, direction, wild_now)

func draw_muzzle(canvas: CanvasItem, pivot: Vector2, direction: Vector2) -> void:
	# Mouth ring, drawn after the bead so the marble sits inside the bore.
	var muzzle_tex := Journal.texture("scene/marble/launcher_muzzle")
	if muzzle_tex != null:
		canvas.draw_set_transform(pivot, direction.angle() + PI * 0.5)
		canvas.draw_texture_rect(muzzle_tex, Rect2(-26, -60, 52, 76), false)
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

func draw_next(canvas: CanvasItem) -> void:
	var shelf := cradle_point()
	if int(Rules.level_config(activity).get("gen", 1)) >= 2:
		# Woven rear basket cradle + swaying carrot leaf tuft integrated with turret rotation
		var dir := aim_direction()
		var back := -dir
		var perp := dir.orthogonal()
		for leaf_s: float in [-1.0, 0.0, 1.0]:
			var l_ang := back.angle() + leaf_s * 0.42 + (0.0 if reduced else sin(clock * 4.0 + leaf_s) * 0.06)
			var l_tip := shelf + Vector2.from_angle(l_ang) * 19.0
			canvas.draw_line(shelf + back * 7.0, l_tip, Color("4c8b48"), 3.6, true)
			canvas.draw_line(shelf + back * 8.0, l_tip, Color("7bc066"), 1.8, true)
		canvas.draw_circle(shelf + Vector2(0, 2.0), 14.0, Color("5a442d"), true, -1, true)
		canvas.draw_circle(shelf, 12.2, Color("a97d4d"), true, -1, true)
		canvas.draw_circle(shelf, 10.0, Color("e8d5a8"), true, -1, true)
		canvas.draw_arc(shelf, 11.2, 0.0, TAU, 18, Color("775332"), 1.5, true)
		if not activity.ended and not (not reduced and swap_time > 0.0):
			draw_bead(canvas, shelf, int(activity.next), 0, 19.0)
		return
	var cup_back := Journal.texture("scene/marble/launcher_cup_back")
	if cup_back != null:
		canvas.draw_texture_rect(cup_back, Rect2(shelf - Vector2(32, 8), Vector2(52, 28)), false)
	if not activity.ended and not (not reduced and swap_time > 0.0):
		var appear := 1.0 if reduced else smoothstep(0.22, 0.60, load_age)
		if appear > 0.01:
			var size := 31.0 * (0.6 + 0.4 * appear)
			draw_bead(canvas, shelf + Vector2(0, 2.0), int(activity.next), 0, size, appear)
	var cup_front := Journal.texture("scene/marble/launcher_cup_front")
	if cup_front != null:
		canvas.draw_texture_rect(cup_front, Rect2(shelf - Vector2(32, 8), Vector2(52, 28)), false)
	if not activity.ended:
		var tag_tex := Journal.texture("scene/marble/launcher_next_tag")
		if tag_tex != null:
			canvas.draw_texture_rect(tag_tex, Rect2(shelf + Vector2(23, -11), Vector2(36, 16)), false)
		copy(canvas, "下一颗", shelf + Vector2(28, 0), 9, Color("6b5a45"))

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
	# Soft icy frame border tint + delicate corner frost crystals (per-bead frost shells handle beads; never cover turret face!)
	var alpha: float = clampf(freeze / 0.5, 0.0, 1.0)
	canvas.draw_rect(FIELD, Color(0.62, 0.88, 0.98, alpha * 0.11))
	canvas.draw_rect(FIELD.grow(-2.0), Color(0.80, 0.96, 1.0, alpha * 0.55), false, 3.0)
	var f0 := Journal.texture("scene/marble/fx_frost_0")
	var f1 := Journal.texture("scene/marble/fx_frost_1")
	var ftex := f0 if (int(floor(clock * 4.0)) % 2 == 0 or f1 == null) else f1
	if ftex != null:
		var corners := [Vector2(FIELD.position.x + 12.0, FIELD.position.y + 12.0),
			Vector2(FIELD.end.x - 12.0, FIELD.position.y + 12.0),
			Vector2(FIELD.position.x + 12.0, FIELD.end.y - 12.0),
			Vector2(FIELD.end.x - 12.0, FIELD.end.y - 12.0)]
		for c_pt: Vector2 in corners:
			canvas.draw_texture_rect(ftex, Rect2(c_pt - Vector2(9.0, 9.0), Vector2(18.0, 18.0)), false, Color(1.0, 1.0, 1.0, alpha * 0.65))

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
	var pop := take_effect("pop_fx", at, color, 4.0 / 24.0 + delay, tier)
	pop.delay = delay
	pop.tier = tier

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
		"mag_pull":
			audio("mag_pull", int(event.value))
		"gap_shot":
			banner = "穿隙狙击！+%d" % int(event.value)
			banner_kind = "clear"
			banner_time = 0.95
			spawn_particles(at, GOLD, 12, 2, 1.4)
			audio("gap_shot", int(event.value))
		"berry_spawn":
			spawn_particles(at, GOLD, 6, 2, 0.8)
		"berry_hit":
			spawn_particles(at, GOLD, 14, 2, 1.5)
			var bring := take_effect("ring", at, 3, 0.34, 2)
			bring.tier = 2
			audio("berry_hit", int(event.value))
		"rainbow_ready":
			banner = "晨露彩虹珠就绪！"
			banner_kind = "clear"
			banner_time = 1.05
			spawn_particles(at, Color("ffdd88"), 14, 2, 1.3)
			audio("rainbow_ready", 0)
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
			var contact := take_effect("ring", at, int(event.color), 0.24, int(event.value))
			contact.tier = 2 if int(event.value) >= 2 else 1
			contact.size = 0.9 if int(event.value) >= 2 else 0.6
			squeezes.append({"at": at, "age": 0.0, "life": 0.16})
			spawn_particles(at, Color("ffe7a8") if int(event.value) >= 2 else Color("efe3c4"), 6 if int(event.value) >= 2 else 2, 1, 0.9)
			if int(event.value) >= 2:
				shake = maxf(shake, 0.12)
			audio("merge", int(event.value))
		"bomb":
			var blast := take_effect("blast_fx", at, 0, 4.0 / 20.0, 4)
			blast.tier = 4
			spawn_particles(at, Color("ffd27a"), 16, 2, 1.5)
			shake = maxf(shake, 0.34)
			audio("bomb", 0)
		"freeze":
			frost_age = 0.0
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
			banner = "第 %d 关通关！" % int(event.value)
			banner_kind = "clear"
			banner_time = 1.2
			stream_t = 0.0
			shake = maxf(shake, 0.24)
			audio("clear", 0)
		"clear":
			banner = "第 %d 波清空！" % int(event.value)
			banner_kind = "clear"
			banner_time = 1.15
			stream_t = 0.0
			shake = maxf(shake, 0.20)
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
			# Use the ACTUAL multiplied score from rules (fixing flat count*10 display!)
			var pts := int(event.value)
			if pts > 0:
				var spot := Vector2(clampf(at.x, 44, 436), clampf(at.y - 20.0, 88, 306))
				var score_fx := take_effect("text", spot, int(event.color), 0.72, pts)
				score_fx.text = "%+d" % pts
				score_fx.tier = 1 if pts >= 60 else 0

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

func draw_effect(canvas: CanvasItem, effect: Dictionary) -> void:
	var elapsed: float = effect.age - effect.delay
	var t: float = clampf(elapsed / maxf(0.01, effect.life - effect.delay), 0.0, 1.0)
	if effect.age < effect.delay:
		return
	var at: Vector2 = effect.at
	var shade := tint(effect.color)
	match effect.kind:
		"pop_fx":
			var idx := clampi(int(floor(elapsed * 24.0)), 0, 3)
			var tex := Journal.texture("scene/marble/fx_pop_%d" % idx)
			if tex != null:
				canvas.draw_texture_rect(tex, Rect2(at - Vector2(20, 20), Vector2(40, 40)), false, shade)
		"blast_fx":
			var idx := clampi(int(floor(elapsed * 20.0)), 0, 3)
			var tex := Journal.texture("scene/marble/fx_blast_%d" % idx)
			if tex != null:
				canvas.draw_texture_rect(tex, Rect2(at - Vector2(40, 40), Vector2(80, 80)), false, Color("ffe9a8"))
		"ring":
			var radius: float = (8.0 + ease(t, 0.35) * (18.0 + 8.0 * float(effect.tier))) * (0.7 + 0.3 * float(effect.size))
			canvas.draw_arc(at, radius, 0, TAU, 26, Color(shade.lightened(0.15), (1.0 - t) * 0.8), 2.4 - 1.2 * t, true)
		"wave":
			var radius: float = 12.0 + ease(t, 0.3) * (54.0 + 10.0 * float(effect.tier))
			canvas.draw_circle(at, radius, Color(shade, (1.0 - t) * 0.16), true, -1, true)
			canvas.draw_arc(at, radius, 0, TAU, 30, Color(shade.lightened(0.4), (1.0 - t) * 0.55), 2.0, true)
			if effect.tier >= 3:
				canvas.draw_arc(at, radius * 0.62, 0, TAU, 26, Color(GOLD, (1.0 - t) * 0.5), 1.6, true)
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
			canvas.draw_string_outline(font, fly_at - Vector2(fly_width * 0.5, 0), fly_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fly_px, 4, Color(0.22, 0.14, 0.05, fly_alpha * 0.8))
			canvas.draw_string(font, fly_at - Vector2(fly_width * 0.5, 0), fly_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fly_px, Color(1.0, 0.87, 0.55, fly_alpha))
		"text":
			var alpha: float = 1.0 - smoothstep(0.5, 1.0, t)
			if alpha <= 0.01:
				return
			var pos := at - Vector2(0, t * 26.0)
			var px := 13 if effect.tier == 0 else 16
			var colour: Color = Color("5a462c") if effect.tier == 0 else Color("a2641f")
			var width := font.get_string_size(effect.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			canvas.draw_string_outline(font, pos - Vector2(width * 0.5, 0), effect.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(1.0, 0.97, 0.86, alpha * 0.85))
			canvas.draw_string(font, pos - Vector2(width * 0.5, 0), effect.text,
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

## 关卡结算：交给公共结算组件（popup 模式）。所有数字都从本局状态读，
## 重开或重复打开不会改数、也不会再发一次金币。
func _sync_result_panel(a: Dictionary, show_result: bool, done: bool) -> void:
	if result_panel != null and is_instance_valid(result_panel):
		result_panel.visible = show_result
	if not show_result or app_ref == null:
		result_key = ""
		return
	var key := "%d/%s/%d" % [int(a.get("id", 0)), done, int(a.get("level", 1))]
	if key == result_key:
		return
	result_key = key
	if is_instance_valid(result_panel):
		result_panel.queue_free()
	result_panel = ResultPanel.new()
	result_panel.name = "MarbleResultPopup"
	add_child(result_panel)
	# 面板压在珠盘之上、按钮之下。
	for node in result_buttons:
		if is_instance_valid(node):
			move_child(result_panel, node.get_index())
			break
	if app_ref != null and app_ref.has_method("dismiss_resource_floats"):
		app_ref.dismiss_resource_floats()
	result_panel.setup(app_ref, popup_payload(a, done))

func popup_payload(a: Dictionary, done: bool) -> Dictionary:
	var level := int(a.get("level", 1))
	var quote_now := int(round(shown_coin))
	return {
		"kind": "play_marble",
		"mode": "popup",
		"rect": Rect2(56, 58, 368, 258),
		"title": "第 %d 关" % level,
		"status": "珠链已清空" if done else "珠链到达树洞",
		"chip": {"label": "通关", "tone": "clear"} if done else {"label": "失守", "tone": "failed"},
		"coins": maxi(0, quote_now),
		"coins_paid": false,
		"coin_from": 0,
		"balance": -1,
		"coin_note": "离开小游戏时结算 · 尚未入账",
		"stats": [["总得分", "%d 分" % int(a.get("score", 0))],
			["最高连击", "×%d" % int(a.get("best_combo", 0))],
			["消除珠子", "%d 颗" % pop_total]],
	}

func draw_banner(canvas: CanvasItem) -> void:
	if banner_time <= 0.0 or banner.is_empty():
		return
	var alpha: float = clampf(banner_time / 0.22, 0.0, 1.0)
	var px := 19
	var tone := "leaf"
	match banner_kind:
		"clear": tone = "wheat"
		"warn": tone = "rose"
		"freeze": tone = "sky"
		"retro": tone = "lilac"
	var width := font.get_string_size(banner, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var box_w := maxf(260.0, width + 100.0)
	var base_box := Journal.style("scene/marble/banner_" + tone)
	if base_box != null:
		var box: StyleBoxTexture = banner_styles.get(tone)
		if box == null:
			box = base_box.duplicate() as StyleBoxTexture
			banner_styles[tone] = box
		box.modulate_color = Color(1, 1, 1, alpha)
		canvas.draw_style_box(box, Rect2(240.0 - box_w * 0.5, 98.0, box_w, 56.0))
	var at := Vector2(240.0 - width * 0.5, 130.0)
	if banner_kind == "level":
		var hint := str(Rules.level_config(activity).get("hint", ""))
		if not hint.is_empty():
			at.y -= 6
			var hint_w := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var hint_at := Vector2(240.0 - hint_w * 0.5, 145)
			canvas.draw_string_outline(font, hint_at, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0.20,0.19,0.12,alpha))
			canvas.draw_string(font, hint_at, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1,0.98,0.85,alpha))
	canvas.draw_string_outline(font, at, banner, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0.28, 0.18, 0.10, alpha * 0.9))
	canvas.draw_string(font, at, banner, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("fff9e9", alpha))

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
		frame_hud_key = ""
		sync_track_line()
		backdrop.queue_redraw()
		live.queue_redraw()
		frame_layer.queue_redraw()
	# Respect level_done_for / end_for so the result popup never covers the final blast & Emerald Stream!
	var done: bool = bool(a.get("level_done", false))
	var failed: bool = bool(a.ended) and not bool(a.get("won", false))
	var done_ready: bool = done and float(a.get("level_done_for", 0.0)) <= 0.0
	var fail_ready: bool = failed and float(a.get("end_for", 0.0)) <= 0.0
	var show_result := not a.is_empty() and (done_ready or fail_ready)
	next_button.visible = show_result and done
	retry_button.visible = show_result and failed
	exit_button.visible = show_result
	_sync_result_panel(a, show_result, done)
	if stream_t >= 0.0:
		stream_t += step * 1.45
		if stream_t >= 1.0:
			stream_t = -1.0
	# Subtle danger heartbeat when chain head crosses 82% of the path
	var d_ratio: float = float(a.marble.get("danger", 0.0)) if a.has("marble") else 0.0
	if d_ratio >= 0.82 and not a.paused and not a.ended and not done:
		heartbeat_cd -= step
		if heartbeat_cd <= 0.0:
			heartbeat_cd = lerpf(0.75, 0.42, clampf((d_ratio - 0.82) / 0.18, 0.0, 1.0))
			audio("heartbeat", int((d_ratio - 0.82) * 50.0))
	else:
		heartbeat_cd = 0.0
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
	if float(a.marble.get("freeze", 0.0)) > 0.0:
		frost_age += step
	else:
		frost_age = 0.0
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
	if int(a.marble.get("mag_gap", -1)) >= 0 or float(a.marble.get("kb_left", 0.0)) > 0.0 or float(a.marble.get("retro", 0.0)) > 0.0:
		rate = maxf(rate, 54.0)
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
	var left_now := beads.size() + int(a.marble.get("pending", 0))
	var hud_key := "%d/%d/%d/%s" % [int(a.get("stage", 1)), wave_count(), left_now, done]
	var top_fx_alive := coins.any(func(c): return float(c.life) > 0.0) or effects.any(func(e): return float(e.life) > 0.0 and e.kind == "fly")
	if hud_key != frame_hud_key or top_fx_alive or frame_top_fx:
		frame_hud_key = hud_key
		frame_top_fx = top_fx_alive
		frame_layer.queue_redraw()
	# The rig only repaints when the barrel moves, reloads, swaps or recoils.
	var key: float = aim_angle() * 500.0 + minf(recoil_age, 0.30) * 240.0 + load_age * 60.0 \
		+ swap_time * 80.0 + flash * 120.0 + float(activity.get("color", 0)) * 0.13 \
		+ float(activity.get("next", 0)) * 0.017 + (0.005 if bool(activity.marble.get("wild_loaded", false)) else 0.0)
	if absf(key - rig_key) > 0.0005 or bool(activity.marble.get("wild_loaded", false)):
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
