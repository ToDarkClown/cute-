extends Control
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
const CoinFormat = preload("res://scripts/garden_guard/economy/rules.gd")
## Presentation for the garden bubble shooter. The activity owns every rule;
## this view only plays back numbered events with a shared bubble material.
##
## 渲染：静态木框按「实际输出像素」烘焙（窗口 0.6~2.5 倍各用自己的分辨率），
## 泡泡、瞄准线、仪表与全部文字直接画在画布上，由引擎按当前缩放光栅化，
## 所以任何窗口尺寸下都是清晰的。烘焙只在窗口缩放停止后重建一次。

const Rules = preload("res://scripts/garden_guard/s5_bubble_rules.gd")
const Grid = Rules.Grid
const Cabinet = preload("res://scripts/garden_guard/s5_bubble_cabinet.gd")
const Glass = preload("res://scripts/garden_guard/shaders/s5_bubble_glass.gdshader")
const Special = preload("res://scripts/garden_guard/shaders/s5_bubble_special.gdshader")
const DewV3 = preload("res://scripts/garden_guard/shaders/s5_bubble_dew_v3.gdshader")
## 鼠标可操作的台面范围，必须与 Cabinet.RECESS 一致。
const FIELD := Rect2(38, 52, 404, 262)
## 下一颗泡泡的储珠杯中心与可点击范围。
const LOADED_RADIUS := 13.5
const SHOT_RADIUS := 13.0
const NEXT_RADIUS := 12.5
const ORB_UV_SCALE := 2.16
const NEXT := Vector2(322, 356)
const NEXT_HIT := Rect2(296, 326, 138, 60)
const HEADER_CENTER := 212.0
const HEADER_WIDTH := 160.0
const INK := Color("4a3826")
const MUTED := Color("7a6448")
const GOLD := Color("f7c359")
const ALERT := Color("c8603f")
const READY := Color("8a5aa0")
## 暖润琉璃露珠高区分暖园色板（与 s5_bubble_dew_v3.gdshader 及瞄准/碎屑粒子一致）
const COLORS := [
	Color(0.92, 0.30, 0.39),
	Color(0.24, 0.72, 0.38),
	Color(0.22, 0.57, 0.92),
	Color(0.63, 0.39, 0.89),
	Color(0.95, 0.70, 0.14),
	Color(0.95, 0.47, 0.16),
]
const BALL_IDS := [
	"scene/bubble/bub_ball_0_red",
	"scene/bubble/bub_ball_1_green",
	"scene/bubble/bub_ball_2_blue",
	"scene/bubble/bub_ball_3_lilac",
	"scene/bubble/bub_ball_4_yellow",
	"scene/bubble/bub_ball_5_orange",
]
const SYM_IDS := [
	"scene/bubble/bub_sym_0_radish",
	"scene/bubble/bub_sym_1_leaf",
	"scene/bubble/bub_sym_2_droplet",
	"scene/bubble/bub_sym_3_star",
	"scene/bubble/bub_sym_4_flower",
	"scene/bubble/bub_sym_5_fruit",
]
const POP_IDS := [
	"scene/bubble/bub_pop_0",
	"scene/bubble/bub_pop_1",
	"scene/bubble/bub_pop_2",
	"scene/bubble/bub_pop_3",
]
const BOMB_BODY := Color("4a525e")
const RAINBOW_BODY := Color("f4eee2")
const LOW_PARTICLES := 36
const FULL_PARTICLES := 112
const FX_LIMIT := 96
const COIN_LIMIT := 6
const LILY_X := [119.8, 179.9, 240.0, 300.1, 360.2]
const LILY_RX := 23.0
const LILY_MULTS := ["×1", "×2", "×3", "×2", "×1"]
const LILY_Y := 304.0
# Hits inside this short window still share the purse and a single chime.
# Visual flight length is independent: a real 12+ clear gets a 3.15 s stream.
const BIG_CLEAR_FLIGHT := 3.15
const BIG_CLEAR_TRAVEL := 1.05
const COIN_WINDOW := .84
const END_SECONDS := 1.12
const SWAP_TIME := 0.17
const BAKE_SETTLE := .20

var font: Font
var activity: Dictionary
var reduced := false
var symbols := false
var light_fx := false
var text_scale := 1.0
var route := {}
var last_aim := Vector2.INF
var revision := -1
var seen := 0
var shown_reward := 2.0
var reward_target := 2
var coin_origin := Vector2.INF
var coin_pulse := 0.0
var coin_flight := 0.0
var coin_delta := 0
var coin_home := Vector2(HEADER_CENTER - 40.0, 33.0)
var recoil := 0.0
var swap_time := 0.0
var reload_time := 0.0
var shake := 0.0
var banner := ""
var banner_time := 0.0
var notice_kind := ""
var clock := 0.0
var preview := {}
var preview_key := ""
var hover_next := false
var last_misses := 0
var last_energy := 0
var press_alert := 0.0
var energy_glow := 0.0
var energy_from := 0.0
var ready_pulse := 0.0
var end_age := -1.0
var end_cause := ""
var end_point := Vector2(240, 240)
var end_launched := false
var impact := Vector2.INF
var impact_time := 0.0
var impact_start := Vector2.INF
var last_second := -1
var last_modes := -1
var last_preview := false
var effects: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var coins: Array[Dictionary] = []
var effect_index := 0
var particle_index := 0
var coin_index := 0
var drop_chimed := false
var drop_step := 0
var pop_step := 0
var stage_enter := 0.0
var lily_bounce := [0.0, 0.0, 0.0, 0.0, 0.0]
var lily_glow := [0.0, 0.0, 0.0, 0.0, 0.0]
var avalanche_cells := {}
var avalanche_key := ""
var audio_ref: Node
var backdrop: Node2D
var moving_layer := Node2D.new()
var board_clip: Control
var board_orbs: MultiMeshInstance2D
var rig_layer: Node2D
var ammo_orbs: MultiMeshInstance2D
var dew_material: ShaderMaterial
var _board_shadows: Array[Dictionary] = []
var _gold_overlays: Array[Dictionary] = []
var _avalanche_overlays: Array[Vector2] = []
var _ammo_shadows: Array[Dictionary] = []
var glass_layer: Node2D
var bomb_layer: Node2D
var rainbow_layer: Node2D
var gold_layer: Node2D
var foreground := Node2D.new()
var white: ImageTexture
var panels := {}
var bake_layer: SubViewport
var bake_sprite: Sprite2D
var bake_ms := 0.0
var baked_px := 0.0
var scale_wait := 0.0
var baking := false

func configure(a: Dictionary, face: Font, reward: int) -> void:
	activity = a
	font = face
	seen = a.event_seq
	reward_target = reward
	shown_reward = reward
	# Adopt the resumed run instead of replaying its gauges from zero.
	last_energy = int(a.bubble.energy)
	energy_from = float(last_energy)
	last_misses = int(a.misses)

static func _make_orb_quad() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([
		Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5),
		Vector2(-0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5),
	])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0),
		Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
	])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _make_orb_batch(quad: ArrayMesh, capacity: int) -> MultiMeshInstance2D:
	var mmi := MultiMeshInstance2D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	mmi.multimesh = mm
	mmi.material = dew_material
	return mmi

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	backdrop = Cabinet.new()
	backdrop.name = "CabinetLive"
	add_child(backdrop)
	add_child(moving_layer)
	moving_layer.draw.connect(draw_play_layer)
	var tex := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	tex.fill(Color.WHITE)
	white = ImageTexture.create_from_image(tex)
	if use_v2_balls():
		dew_material = bubble_material(DewV3)
		var quad := _make_orb_quad()
		board_clip = Control.new()
		board_clip.name = "BubbleBoardClip"
		board_clip.position = Cabinet.RECESS.position
		board_clip.size = Cabinet.RECESS.size
		board_clip.clip_contents = true
		board_clip.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(board_clip)
		board_orbs = _make_orb_batch(quad, 256)
		board_clip.add_child(board_orbs)
		rig_layer = Node2D.new()
		rig_layer.name = "BubbleRigLayer"
		add_child(rig_layer)
		rig_layer.draw.connect(draw_rig_layer)
		ammo_orbs = _make_orb_batch(quad, 16)
		add_child(ammo_orbs)
	else:
		glass_layer = Node2D.new()
		add_child(glass_layer)
		glass_layer.material = bubble_material(Glass)
		bomb_layer = special_layer(0)
		rainbow_layer = special_layer(1)
		gold_layer = special_layer(2)
		glass_layer.draw.connect(draw_bubbles.bind(glass_layer, -1))
		bomb_layer.draw.connect(draw_bubbles.bind(bomb_layer, Rules.BOMB))
		rainbow_layer.draw.connect(draw_bubbles.bind(rainbow_layer, Rules.RAINBOW))
		gold_layer.draw.connect(draw_bubbles.bind(gold_layer, Rules.GOLD))
	add_child(foreground)
	foreground.draw.connect(draw_foreground)
	for i in range(FX_LIMIT):
		effects.append({"kind": "", "age": 0.0, "life": 0.0, "at": Vector2.ZERO, "delay": 0.0,
			"color": 0, "value": 0, "tier": 0, "text": "", "gold": false, "variant": 0.0, "fired": false})
	for i in range(FULL_PARTICLES):
		particles.append({"kind": 0, "age": 0.0, "life": 0.0, "at": Vector2.ZERO,
			"velocity": Vector2.ZERO, "spin": 0.0, "size": 0.0, "tint": Color.WHITE})
	for i in range(COIN_LIMIT):
		coins.append({"age": 0.0, "life": 0.0, "delay": 0.0, "from": Vector2.ZERO})
	if not activity.is_empty():
		queue_all_layers()
	bake_cabinet.call_deferred()

func use_v2_balls() -> bool:
	return Journal.texture(BALL_IDS[0]) != null

func queue_all_layers() -> void:
	if use_v2_balls():
		if dew_material != null:
			dew_material.set_shader_parameter("u_time", 0.0 if reduced else clock)
		_sync_orb_batches()
		if rig_layer != null:
			rig_layer.queue_redraw()
	else:
		if glass_layer != null:
			glass_layer.queue_redraw()
		if bomb_layer != null:
			bomb_layer.queue_redraw()
		if rainbow_layer != null:
			rainbow_layer.queue_redraw()
		if gold_layer != null:
			gold_layer.queue_redraw()
	foreground.queue_redraw()
	moving_layer.queue_redraw()

func bubble_material(source: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = source
	return material

func special_layer(kind: int) -> Node2D:
	var node := Node2D.new()
	var material := bubble_material(Special)
	material.set_shader_parameter("kind", kind)
	node.material = material
	add_child(node)
	return node

# ---------------------------------------------------------------- 设备分辨率烘焙

## 当前画布到实际屏幕的缩放：1.0 / 1.5 / 2.0 / 2.5 倍窗口下分别是 1 / 1.5 / 2 / 2.5。
func device_scale() -> float:
	var screen := get_viewport().get_screen_transform() * get_global_transform()
	var factor := maxf(screen.get_scale().x, screen.get_scale().y)
	if factor < .2:
		factor = maxf(1.0, float(get_window().size.x) / 480.0)
	return clampf(factor, .6, 4.0)

## 窗口缩放停止后重建一次静态纹理；拖动过程中沿用上一张，不每帧重建。
func _watch_scale(dt: float) -> void:
	var factor := device_scale()
	if baking:
		return
	if absf(factor - baked_px) <= .02 and bake_layer != null:
		scale_wait = 0.0
		return
	scale_wait += dt
	if scale_wait >= BAKE_SETTLE:
		scale_wait = 0.0
		bake_cabinet.call_deferred()

func bake_cabinet() -> void:
	if DisplayServer.get_name() == "headless" or baking or not is_inside_tree():
		return
	var factor := device_scale()
	var size := Vector2i(roundi(480.0 * factor), roundi(400.0 * factor))
	if size.x < 200 or size.y < 160:
		return
	baking = true
	var started := Time.get_ticks_usec()
	var scale_px := float(size.x) / 480.0
	var bake := SubViewport.new()
	bake.size = size
	bake.transparent_bg = true
	bake.disable_3d = true
	bake.msaa_2d = Viewport.MSAA_DISABLED
	bake.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(bake)
	# 另起一份机柜画进视口，画面上的那份一直留着，避免烘焙期间闪空。
	var painter := Cabinet.new()
	painter.scale = Vector2(scale_px, scale_px)
	bake.add_child(painter)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or is_queued_for_deletion():
		baking = false
		return
	var sprite := Sprite2D.new()
	sprite.name = "CabinetBaked"
	sprite.texture = bake.get_texture()
	sprite.centered = false
	sprite.scale = Vector2.ONE / scale_px
	sprite.show_behind_parent = true
	# 纹理按设备像素对齐，避免非整数倍窗口下二次插值发虚。
	var screen := get_viewport().get_screen_transform() * get_global_transform()
	var grid := maxf(.01, screen.get_scale().x)
	sprite.position = (Vector2(roundf(screen.origin.x), roundf(screen.origin.y)) - screen.origin) / grid
	add_child(sprite)
	# 视口留着（停止更新）：ViewportTexture 由它持有，纹理不能随节点一起释放。
	bake.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var previous := bake_layer
	var previous_sprite := bake_sprite
	bake_layer = bake
	bake_sprite = sprite
	baked_px = factor
	if backdrop != null:
		backdrop.visible = false
	if previous_sprite != null and previous_sprite != sprite:
		previous_sprite.queue_free()
	if previous != null and previous != bake:
		previous.queue_free()
	baking = false
	# 只记机柜自己的绘制耗时：两个等帧不算在烘焙成本里。
	bake_ms = painter.draw_ms if painter.draw_ms > 0.0 else snappedf((Time.get_ticks_usec() - started) / 1000.0, .01)

# ---------------------------------------------------------------- 颜色与文字

func tint(color: int) -> Color:
	match color:
		Rules.BOMB: return BOMB_BODY
		Rules.RAINBOW: return RAINBOW_BODY
		Rules.GOLD: return Color("f8c34c")
	if color >= 0 and color < COLORS.size():
		return COLORS[color]
	return COLORS[0]

func aim_shade(color: int) -> Color:
	match color:
		Rules.BOMB: return Color("76808d")
		Rules.RAINBOW: return Color("c76ba0")
		Rules.GOLD: return GOLD
	return tint(color)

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
			style.shadow_color = Color("3a342b38")
			style.shadow_size = depth
			style.shadow_offset = Vector2(0, depth * 0.5)
		panels[key] = style
	canvas.draw_style_box(style, rect)

func px(size: int) -> int:
	return maxi(8, roundi(float(size) * text_scale))

func width_of(message: String, size: int) -> float:
	return font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func copy(canvas: CanvasItem, message: String, at: Vector2, size: int, color: Color, center: bool = false) -> void:
	var text_x := at.x - (width_of(message, size) * .5 if center else 0.0)
	canvas.draw_string(font, Vector2(text_x, at.y), message, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

## 字号自动收窄到给定宽度：数值增长不会挤压旁边的按钮。
func fit(message: String, size: int, room: float, floor_size: int = 8) -> int:
	var current := size
	while current > floor_size and width_of(message, current) > room:
		current -= 1
	return current

func ellipse(canvas: CanvasItem, center: Vector2, rx: float, ry: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(20):
		var angle := TAU * i / 20.0
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	canvas.draw_colored_polygon(points, color)

func draw_coin(canvas: CanvasItem, at: Vector2, radius: float, opacity: float = 1.0, tilt: float = 1.0) -> void:
	var coin_tex := Journal.texture("scene/bubble/bub_coin_icon")
	if coin_tex != null:
		var side := radius * 2.2
		canvas.draw_texture_rect(coin_tex, Rect2(at - Vector2(side * .5, side * .5), Vector2(side, side)),
			false, Color(1, 1, 1, opacity))
		return
	canvas.draw_circle(at + Vector2(0, radius * .12), radius, Color("9a621d", opacity), true, -1, true)
	canvas.draw_circle(at, radius * .96, Color("dca63c", opacity), true, -1, true)
	canvas.draw_circle(at - Vector2(0, radius * .09), radius * .80, Color(GOLD, opacity), true, -1, true)
	canvas.draw_arc(at - Vector2(0, radius * .09), radius * .60, PI * .95, PI * 1.95, 12,
		Color("ffeead", opacity * .9), maxf(1.0, radius * .14), true)
	canvas.draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -radius * .44),
		at + Vector2(radius * .32, 0),
		at + Vector2(0, radius * .44),
		at + Vector2(-radius * .32, 0)]), Color("9c6021", opacity))
	canvas.draw_circle(at - Vector2(radius * .30, radius * .34), maxf(1.0, radius * .14),
		Color("fff4c8", opacity * .85), true, -1, true)

func press_offset() -> float:
	return -Grid.ROW_HEIGHT * clampf(float(activity.bubble.press) / Rules.PRESS_TIME, 0.0, 1.0) \
		if activity.bubble.press <= Rules.PRESS_TIME and not reduced else 0.0

func frame(a: Dictionary, dt: float, quiet_motion: bool, quote: int, audio: Node) -> void:
	reduced = quiet_motion
	audio_ref = audio
	_watch_scale(dt)
	var step := 0.0 if a.paused else dt
	var second := floori(a.elapsed)
	var modes := int(symbols) + 2 * int(light_fx) + 4 * int(reduced) + 8 * int(a.paused)
	var has_preview: bool = Rules.can_play(a) and (int(a.color) == Rules.BOMB or int(a.color) == Rules.RAINBOW)
	var needs_redraw: bool = second != last_second or modes != last_modes or has_preview != last_preview \
		or not a.shot.is_empty() or a.bubble.press > 0.0 or banner_time > 0.0 \
		or recoil > 0.0 or swap_time > 0.0 or reload_time > 0.0 or shake > 0.0 or impact_time > 0.0 \
		or coin_pulse > 0.0 or coin_flight > 0.0 or press_alert > 0.0 or energy_glow > 0.0 \
		or ready_pulse > 0.0 or hover_next or end_age >= 0.0 or stage_enter > 0.0 \
		or not avalanche_cells.is_empty() or not reduced
	for li in range(5):
		if lily_bounce[li] > 0.0 or lily_glow[li] > 0.0:
			lily_bounce[li] = maxf(0.0, lily_bounce[li] - step * 3.4)
			lily_glow[li] = maxf(0.0, lily_glow[li] - step * 2.1)
			needs_redraw = true
	if stage_enter > 0.0:
		stage_enter = maxf(0.0, stage_enter - step * 2.4)
		needs_redraw = true
	last_second = second
	last_modes = modes
	last_preview = has_preview
	clock += step
	if end_age >= 0.0 and not a.ended:
		end_age = -1.0
		end_cause = ""
		end_launched = false
	if a.ended:
		if end_age < 0.0:
			clear_coin_feedback()
			reward_target = quote
			shown_reward = quote
			end_age = 0.0
			end_cause = a.get("end_cause", "line")
			banner = ""
			banner_time = 0.0
			end_point = lowest_bubble()
			end_launched = true
			if audio_ref != null:
				audio_ref.cue("fail", 0)
		for effect in effects:
			if effect.life <= 0.0:
				continue
			needs_redraw = true
			var previous: float = effect.age
			effect.age += step
			if effect.kind == "pop" and not effect.fired and effect.age - effect.delay >= .10:
				effect.fired = true
				burst(effect)
			if effect.kind == "drop" and previous < effect.life and effect.age >= effect.life:
				drop_lands(effect, audio)
			if effect.age >= effect.life:
				effect.life = 0.0
		for particle in particles:
			if particle.life > 0.0:
				needs_redraw = true
				particle.age += step
				if particle.age >= particle.life:
					particle.life = 0.0
		end_age += step
		recoil = maxf(0.0, recoil - step)
		impact_time = maxf(0.0, impact_time - step)
		shake = maxf(0.0, shake - step)
		preview = {}
		preview_key = ""
		queue_all_layers()
		return
	for effect in effects:
		if effect.life <= 0.0:
			continue
		needs_redraw = true
		var previous: float = effect.age
		effect.age += step
		if effect.kind == "pop" and not effect.fired and effect.age - effect.delay >= .10:
			effect.fired = true
			burst(effect)
		if effect.kind == "drop" and previous < effect.life and effect.age >= effect.life:
			drop_lands(effect, audio)
		if effect.age >= effect.life:
			effect.life = 0.0
	for particle in particles:
		if particle.life > 0.0:
			needs_redraw = true
			particle.age += step
			if particle.age >= particle.life:
				particle.life = 0.0
	for coin in coins:
		if coin.life > 0.0:
			needs_redraw = true
			coin.age += step
			if reduced or coin.age >= coin.life:
				coin.life = 0.0
	var cleared := 0
	var bell := "coin"
	var pitch := 0
	if not a.paused:
		for event in a.events:
			if event.seq <= seen:
				continue
			needs_redraw = true
			seen = event.seq
			match event.kind:
				"pop":
					cleared += int(event.value)
					coin_origin = Vector2(event.x, event.y)
				"combo", "reward":
					# Both use the coin bell. Keep the highest-priority cue only.
					if bell == "coin" or event.kind == "reward":
						bell = event.kind
						pitch = int(event.value)
				"stage":
					cleared = 0
			receive(event, audio)
	# The economy releases the time-capped estimate in +1 steps even while
	# idle. Only a real match starts FX; the estimate itself is never delayed.
	var gained := quote - reward_target
	if cleared > 0 and gained > 0 and coin_flight <= 0.0:
		award_coins(gained, cleared)
		if audio != null:
			audio.cue(bell, pitch)
	elif coin_flight > 0.0:
		coin_delta = maxi(0, coin_delta + gained)
	if gained != 0:
		needs_redraw = true
		reward_target = quote
		shown_reward = quote
	recoil = maxf(0.0, recoil - step)
	swap_time = maxf(0.0, swap_time - step)
	reload_time = maxf(0.0, reload_time - step)
	shake = maxf(0.0, shake - step)
	banner_time = maxf(0.0, banner_time - step)
	impact_time = maxf(0.0, impact_time - step)
	coin_pulse = 0.0 if reduced else maxf(0.0, coin_pulse - step)
	coin_flight = maxf(0.0, coin_flight - step)
	press_alert = maxf(0.0, press_alert - step)
	energy_glow = maxf(0.0, energy_glow - step)
	ready_pulse = maxf(0.0, ready_pulse - step)
	var aim := Vector2(a.aim[0], a.aim[1])
	if aim != last_aim or a.bubble.revision != revision:
		needs_redraw = true
		if Rules.can_play(a):
			route = Rules.preview(a)
			last_aim = aim
			revision = a.bubble.revision
		if has_preview:
			var key := "%d|%.2f|%.2f|%d" % [a.bubble.revision, aim.x, aim.y, a.color]
			if key != preview_key:
				preview_key = key
				preview = Rules.preview_outcome(a)
			avalanche_cells.clear()
			avalanche_key = ""
		else:
			if not preview.is_empty():
				preview = {}
				preview_key = ""
			# Live avalanche detachment preview: when a normal shot would detach >= 3 hanging bubbles,
			# make those hanging bubbles gently tremble with a warm golden shimmer!
			if Rules.can_play(a) and not route.is_empty() and route.cell != Grid.INVALID:
				var akey := "%d|%d|%d|%d" % [a.bubble.revision, route.cell.x, route.cell.y, int(a.color)]
				if akey != avalanche_key:
					avalanche_key = akey
					avalanche_cells.clear()
					var plan_res := Rules.plan(Grid.indexed(a.grid), a.bubble.parity, route.cell, route.contact, int(a.color))
					if plan_res.loose.size() >= 3:
						for lcell: Vector2i in plan_res.loose:
							avalanche_cells[lcell] = true
			else:
				avalanche_cells.clear()
				avalanche_key = ""
	elif not has_preview and not preview.is_empty():
		preview = {}
		preview_key = ""
		needs_redraw = true
	if a.misses != last_misses:
		if a.misses > last_misses and a.misses >= Rules.MISSES_TO_PRESS - 1:
			press_alert = .55
			needs_redraw = true
		last_misses = a.misses
	var energy: int = a.bubble.energy
	if energy != last_energy:
		if energy > last_energy:
			energy_from = float(last_energy)
			energy_glow = .45
			if audio_ref != null:
				audio_ref.cue("energy", energy)
		else:
			energy_from = float(energy)
		if energy >= Rules.ENERGY_TARGET:
			ready_pulse = .8
		last_energy = energy
		needs_redraw = true
	if needs_redraw:
		queue_all_layers()

func lowest_bubble() -> Vector2:
	var lowest := Grid.position(Vector2i(0, 0), activity.bubble.parity)
	for item in activity.grid:
		var p := Grid.position(Vector2i(item.col, item.row), activity.bubble.parity)
		if p.y > lowest.y:
			lowest = p
	return lowest

func clear_coin_feedback() -> void:
	coin_flight = 0.0
	coin_pulse = 0.0
	coin_delta = 0
	for coin in coins:
		coin.life = 0.0

func award_coins(amount: int, cleared: int = 3) -> void:
	coin_delta = amount
	coin_flight = COIN_WINDOW
	if reduced:
		return
	coin_pulse = .52
	var origin := coin_origin if coin_origin.is_finite() else Vector2(240, 210)
	var count := mini(COIN_LIMIT, 2 + ceili(cleared / 3.0))
	var size_mix := smoothstep(3.0, 12.0, float(cleared))
	var travel := lerpf(.54, BIG_CLEAR_TRAVEL, size_mix)
	var spacing := lerpf(.045, (BIG_CLEAR_FLIGHT - BIG_CLEAR_TRAVEL) / (COIN_LIMIT - 1), size_mix)
	# A new burst replaces any remaining animation, never a backlog of coins.
	for old_coin in coins:
		old_coin.life = 0.0
	for i in range(count):
		var coin := coins[coin_index % COIN_LIMIT]
		coin_index += 1
		coin.age = 0.0
		coin.delay = i * spacing
		coin.life = travel + coin.delay
		coin.from = origin

func _orb_kind(color: int) -> int:
	if color == Rules.BOMB:
		return 6
	if color == Rules.RAINBOW:
		return 7
	if color == Rules.GOLD:
		return 8
	return clampi(color, 0, 5)

func _push_orb(mm: MultiMesh, idx: int, at: Vector2, color: int, radius: float, gold: bool = false,
		opacity: float = 1.0, stretch: float = 1.0, angle: float = 0.0, dim: float = 0.0) -> int:
	if mm == null or idx >= mm.instance_count:
		return idx
	var sx := 1.0 / sqrt(maxf(.45, stretch))
	var side := radius * ORB_UV_SCALE
	var xf := Transform2D(angle, at) * Transform2D.IDENTITY.scaled(Vector2(side * sx, side * stretch))
	mm.set_instance_transform_2d(idx, xf)
	var base := Color.WHITE if color >= Rules.BOMB else tint(color)
	mm.set_instance_color(idx, Color(base.r, base.g, base.b, opacity))
	mm.set_instance_custom_data(idx, Color(
		float(_orb_kind(color)),
		1.0 if symbols else 0.0,
		dim,
		1.0 if (gold and color < Rules.BOMB) else 0.0
	))
	return idx + 1

func _sync_orb_batches() -> void:
	_board_shadows.clear()
	_gold_overlays.clear()
	_avalanche_overlays.clear()
	_ammo_shadows.clear()
	if activity.is_empty() or board_orbs == null or ammo_orbs == null:
		return
	var bmm := board_orbs.multimesh
	var amm := ammo_orbs.multimesh
	var b_idx := 0
	var a_idx := 0
	var clip_off := Cabinet.RECESS.position
	var fade := end_fade()
	var dim := end_desaturate()
	for item in activity.grid:
		var cell := Vector2i(item.col, item.row)
		var center := Grid.position(cell, activity.bubble.parity)
		var stretch := 1.0
		if not reduced and impact_time > 0.0:
			var dist := center.distance_to(impact)
			if dist < 2.0:
				stretch = 1.0 - .14 * (impact_time / .12)
			elif dist < Grid.PITCH * 1.85:
				var ring_k := (1.0 - dist / (Grid.PITCH * 1.85)) * sin(PI * clampf(impact_time / .12, 0.0, 1.0))
				stretch = 1.0 + 0.075 * ring_k
		var opacity := 1.0 + press_offset() / Grid.ROW_HEIGHT if item.row == 0 else 1.0
		var pos := piece_position(item)
		if stage_enter > 0.0 and not reduced:
			var row_t := clampf(stage_enter * 1.35 - float(item.row) * 0.12, 0.0, 1.0)
			pos.y -= row_t * row_t * 24.0
			opacity *= (1.0 - row_t * 0.65)
		var impending: bool = avalanche_cells.has(cell) and Rules.can_play(activity)
		if impending and not reduced:
			pos.x += sin(clock * 28.0 + float(item.id) * 1.9) * 1.15
			pos.y += cos(clock * 22.0 + float(item.id)) * 0.75
		var op := opacity * fade
		var is_gold := bool(item.get("gold", false))
		if op > 0.2 and pos.y >= Cabinet.RECESS.position.y + 4.0:
			_board_shadows.append({"at": pos, "r": Grid.RADIUS, "a": op})
		b_idx = _push_orb(bmm, b_idx, pos - clip_off, item.color, Grid.RADIUS, is_gold, op, stretch, 0.0, dim)
		if is_gold and int(item.color) < Rules.BOMB and op > 0.05:
			_gold_overlays.append({"at": pos, "r": Grid.RADIUS, "a": op})
		if impending:
			_avalanche_overlays.append(pos)
	for effect in effects:
		if effect.life <= 0.0:
			continue
		match effect.kind:
			"pop":
				var t: float = effect.age - effect.delay
				if t < 0.0 or t >= .165:
					continue
				var scale_v := 1.0
				var squash := 1.0
				if t < .05:
					var k := t / .05
					scale_v = 1.0 - .05 * k
					squash = 1.0 + .09 * k
				elif t < .11:
					var k := (t - .05) / .06
					scale_v = lerpf(.95, 1.18, ease(k, .45))
					squash = lerpf(1.09, .93, k)
				else:
					var k := (t - .11) / .055
					scale_v = lerpf(1.18, 1.28, k)
					squash = lerpf(.93, 1.0, k)
				var alpha := 1.0 - smoothstep(.105, .165, t)
				if alpha > 0.0:
					var p_at: Vector2 = effect.at + board_shift()
					b_idx = _push_orb(bmm, b_idx, p_at - clip_off, effect.color, Grid.RADIUS * scale_v,
						bool(effect.gold), alpha, squash)
			"drop":
				var waiting: bool = effect.age < effect.delay
				var pos := drop_position(effect)
				var spin: float = effect.age * effect.variant * .06 if not reduced else 0.0
				var squash := .94
				if waiting and not reduced:
					pos.x += sin(clock * 34.0 + effect.variant) * 1.4
					pos.y += 2.4 * smoothstep(0.0, maxf(.01, effect.delay), effect.age)
					squash = 1.04
				var sill := 1.0 - smoothstep(304.0, 314.0, pos.y)
				if sill <= 0.02:
					continue
				if not reduced and effect.age - effect.delay > .06:
					for i in range(1, 3):
						b_idx = _push_orb(bmm, b_idx, pos - Vector2(effect.variant * .02, i * 8.0) - clip_off,
							effect.color, Grid.RADIUS * (.94 - i * .10), false, .22 * sill / i)
				_board_shadows.append({"at": pos, "r": Grid.RADIUS * .92, "a": .98 * sill})
				b_idx = _push_orb(bmm, b_idx, pos - clip_off, effect.color, Grid.RADIUS * .92,
					bool(effect.gold), .98 * sill, squash, spin)
	bmm.visible_instance_count = b_idx

	var ammo := ammo_positions()
	_ammo_shadows.append({"at": ammo[1], "r": NEXT_RADIUS, "a": 1.0, "slot": 1})
	a_idx = _push_orb(amm, a_idx, ammo[1], activity.next, NEXT_RADIUS, false)
	if activity.shot.is_empty():
		_ammo_shadows.append({"at": ammo[0], "r": LOADED_RADIUS, "a": 1.0, "slot": 0})
		a_idx = _push_orb(amm, a_idx, ammo[0], activity.color, LOADED_RADIUS, false)
	else:
		var s: Dictionary = activity.shot
		var compression: float = 1.0 - .24 * (1.0 - s.windup / Rules.WINDUP) \
			if s.windup > 0.0 and not reduced else 1.0
		var s_at := Vector2(s.x, s.y)
		_ammo_shadows.append({"at": s_at, "r": SHOT_RADIUS, "a": 1.0, "slot": 0})
		a_idx = _push_orb(amm, a_idx, s_at, s.color, SHOT_RADIUS, false, 1.0, compression)
	amm.visible_instance_count = a_idx

func draw_play_layer() -> void:
	if activity.is_empty():
		return
	if not use_v2_balls():
		launcher(moving_layer)
		aim_marks(moving_layer)
		return
	draw_pond_atmosphere(moving_layer)
	draw_danger_v2(moving_layer)
	draw_lily_pads(moving_layer)
	for sh in _board_shadows:
		var r: float = sh.r
		moving_layer.draw_circle(Vector2(sh.at) + Vector2(r * 0.08, r * 0.14), r * 0.92,
			Color(0.055, 0.165, 0.15, 0.26 * float(sh.a)), true, -1, true)

func draw_rig_layer() -> void:
	if activity.is_empty() or not use_v2_balls():
		return
	var coin_tex := Journal.texture("scene/bubble/bub_coin_icon")
	if coin_tex != null:
		for g in _gold_overlays:
			var side: float = float(g.r) * 0.95
			var at: Vector2 = g.at
			rig_layer.draw_texture_rect(coin_tex, Rect2(at - Vector2(side * .5, side * .5), Vector2(side, side)),
				false, Color(1.0, 1.0, 1.0, float(g.a)))
	for av_pos in _avalanche_overlays:
		var pulse := 0.55 + 0.45 * sin(clock * 9.0 + av_pos.x * 0.08) if not reduced else 0.8
		rig_layer.draw_arc(av_pos, Grid.RADIUS + 1.1, 0.0, TAU, 20, Color("ffe38a", 0.78 * pulse), 1.8, true)
	draw_live_vine(rig_layer)
	launcher_base_v2(rig_layer)
	draw_bunny_gunner(rig_layer)
	for sh in _ammo_shadows:
		if int(sh.slot) == 1:
			var r: float = sh.r
			rig_layer.draw_circle(Vector2(sh.at) + Vector2(r * 0.08, r * 0.14), r * 0.92,
				Color(0.055, 0.165, 0.15, 0.24), true, -1, true)
	launcher_barrel_v2(rig_layer)
	for sh in _ammo_shadows:
		if int(sh.slot) == 0:
			var r: float = sh.r
			rig_layer.draw_circle(Vector2(sh.at) + Vector2(r * 0.08, r * 0.14), r * 0.92,
				Color(0.055, 0.165, 0.15, 0.26), true, -1, true)

func board_max_row() -> int:
	var m := 0
	for item in activity.grid:
		m = maxi(m, int(item.row))
	return m

func draw_pond_atmosphere(canvas: CanvasItem) -> void:
	# Subtle pond depth vignette, gentle surface ripples, and restrained 淡竹细栏 inner bounce rails.
	canvas.draw_rect(FIELD, Color(0.06, 0.24, 0.26, 0.11))
	if not reduced:
		for i in range(3):
			var phase := fposmod(clock * 0.24 + float(i) * 0.33, 1.0)
			var cx := 105.0 + float(i) * 135.0
			var cy := 252.0 + float(i % 2) * 26.0
			var r := 8.0 + phase * 34.0
			var a := sin(PI * phase) * 0.11
			canvas.draw_arc(Vector2(cx, cy), r, 0.0, TAU, 24, Color(0.86, 0.99, 1.0, a), 1.1, true)
	# Restrained sunlit side-wing shading & warm bamboo bounce rails at Grid.LANE_LEFT / Grid.LANE_RIGHT.
	if Grid.LANE_LEFT > FIELD.position.x + 12.0:
		var side_col := Color(0.22, 0.345, 0.305, 0.09)
		canvas.draw_rect(Rect2(FIELD.position.x, FIELD.position.y, Grid.LANE_LEFT - FIELD.position.x, FIELD.size.y), side_col)
		canvas.draw_rect(Rect2(Grid.LANE_RIGHT, FIELD.position.y, FIELD.end.x - Grid.LANE_RIGHT, FIELD.size.y), side_col)
		var top_y := FIELD.position.y + 8.0
		var bot_y := FIELD.end.y - 2.0
		var h := bot_y - top_y
		for bx: float in [Grid.LANE_LEFT, Grid.LANE_RIGHT]:
			canvas.draw_rect(Rect2(bx - 1.5, top_y, 3.0, h), Color(0.62, 0.494, 0.33, 0.42))
			canvas.draw_rect(Rect2(bx - 0.5, top_y, 1.0, h), Color(1.0, 0.973, 0.91, 0.55))
			var ny := top_y + 42.0
			while ny < bot_y - 20.0:
				canvas.draw_rect(Rect2(bx - 2.0, ny, 4.0, 1.5), Color(0.478, 0.369, 0.227, 0.48))
				ny += 52.0

func draw_lily_pads(canvas: CanvasItem) -> void:
	# 5 elastic score lily pads along the bottom pond edge that catch avalanche bubbles!
	for i in range(5):
		var bounce: float = lily_bounce[i]
		var glow: float = lily_glow[i]
		var dip := sin(PI * bounce) * 5.2
		var rx := LILY_RX + sin(PI * bounce) * 3.2
		var ry := 8.6 - sin(PI * bounce) * 1.6
		var c := Vector2(LILY_X[i], LILY_Y + dip)
		var is_center := i == 2
		var pad_col := Color("4f9658") if is_center else (Color("5aa062") if i in [1, 3] else Color("63a668"))
		if glow > 0.0:
			pad_col = pad_col.lerp(Color("d6f592"), glow * 0.52)
			canvas.draw_arc(c, rx + 4.0 + (1.0 - glow) * 14.0, 0.0, TAU, 24, Color(0.88, 1.0, 0.92, glow * 0.48), 1.5, true)
		ellipse(canvas, c + Vector2(0, 2.2), rx, ry, Color(0.09, 0.22, 0.16, 0.28))
		ellipse(canvas, c, rx, ry, pad_col)
		ellipse(canvas, c + Vector2(0, -0.8), rx * 0.84, ry * 0.72, pad_col.lightened(0.14))
		# Small notch cut on the lily pad rim
		canvas.draw_colored_polygon(PackedVector2Array([
			c, c + Vector2(rx * 0.78, -ry * 0.55), c + Vector2(rx * 0.94, ry * 0.15)
		]), Color(0.12, 0.34, 0.34, 0.45))
		var mult_col := Color("fff2b6") if is_center else Color("eefbe0")
		copy(canvas, LILY_MULTS[i], c + Vector2(0, 3.2), 9, Color(mult_col, 0.72 + glow * 0.28), true)

func draw_live_vine(canvas: CanvasItem) -> void:
	# Physical top vine overlay that shivers and drops petals during press warning / descent!
	var press: float = float(activity.bubble.press)
	var trembling := press > Rules.PRESS_TIME or (notice_kind == "warn" and banner_time > 0.0)
	var amp := (sin(clock * 54.0) * 2.2 if trembling and not reduced else 0.0)
	var offset_y := press_offset() * 0.35 + amp * 0.4
	var vine := Journal.texture("scene/bubble/bub_vine_beam")
	if vine != null and (trembling or press > 0.0):
		canvas.draw_set_transform(Cabinet.RECESS.position + Vector2(amp, offset_y), 0.0, Vector2(0.5, 0.5))
		canvas.draw_texture_rect(vine, Rect2(Vector2.ZERO, Vector2(Cabinet.RECESS.size.x * 2.0, 36.0)), true,
			Color(1.0, 0.90 if trembling else 1.0, 0.86 if trembling else 1.0, 0.95))
		canvas.draw_set_transform(Vector2.ZERO)

func draw_bunny_gunner(canvas: CanvasItem) -> void:
	# Cute living Dango Bunny operator tucked behind the launcher base, reacting to aim/pops/danger!
	var worry: bool = int(activity.misses) >= Rules.MISSES_TO_PRESS - 1 or float(activity.bubble.press) > 0.0 or end_age >= 0.0 or board_max_row() >= Grid.DANGER_ROW - 2
	var happy: bool = (not worry) and (coin_pulse > 0.0 or ready_pulse > 0.0 or (banner_time > 0.0 and notice_kind in ["ready", "clear", "stage"]))
	if not worry and not happy:
		for e in effects:
			if e.life > 0.0 and e.kind in ["pop", "drop"]:
				happy = true
				break
	var aim_dir := Grid.direction(Vector2(activity.aim[0], activity.aim[1]))
	var lean_x := clampf(aim_dir.x * 4.0, -3.5, 3.5)
	var hop := 0.0 if reduced else (absf(sin(clock * 11.0)) * 3.8 if happy else sin(clock * 2.6) * 0.9)
	var center := Vector2(240.0 + lean_x * 0.5, 353.0 - hop)
	# Soft bunny ears peeking above launcher rim
	for side: float in [-1.0, 1.0]:
		var ear_tilt: float = side * (0.28 if worry else 0.16) + lean_x * 0.04
		var ear_base := center + Vector2(side * 7.0, -9.0)
		canvas.draw_set_transform(ear_base, ear_tilt)
		ellipse(canvas, Vector2(0, -6.5), 3.5, 7.8, Color("fff7eb"))
		ellipse(canvas, Vector2(0, -6.2), 1.8, 4.8, Color("f6b8be"))
		canvas.draw_set_transform(Vector2.ZERO)
	# Round mochi bunny head
	canvas.draw_circle(center, 11.2, Color("c4a88e"), true, -1, true)
	canvas.draw_circle(center, 10.2, Color("fffaf0"), true, -1, true)
	# Cheeks
	for side: float in [-1.0, 1.0]:
		canvas.draw_circle(center + Vector2(side * 5.6 + lean_x * 0.2, 2.0), 2.1, Color("f7a9b4", 0.65), true, -1, true)
	# Expressive eyes
	var eye_col := Color("433022")
	for side: float in [-1.0, 1.0]:
		var ex: float = center.x + side * 3.8 + lean_x * 0.35
		var ey: float = center.y - 0.8
		if happy:
			canvas.draw_arc(Vector2(ex, ey + 1.0), 2.2, PI * 1.15, PI * 1.85, 8, eye_col, 1.4, true)
		elif worry:
			canvas.draw_circle(Vector2(ex, ey), 1.9, eye_col, true, -1, true)
			canvas.draw_circle(Vector2(ex + 0.5, ey - 0.6), 0.6, Color.WHITE, true, -1, true)
		else:
			canvas.draw_circle(Vector2(ex, ey), 1.6, eye_col, true, -1, true)
	if worry:
		# Tiny blue sweat drop
		var sw := center + Vector2(9.2, -5.0 + (0.0 if reduced else sin(clock * 12.0) * 1.2))
		canvas.draw_circle(sw, 1.8, Color("7ad7ff", 0.88), true, -1, true)

func draw_danger_v2(canvas: CanvasItem) -> void:
	var warning: bool = activity.misses >= Rules.MISSES_TO_PRESS - 1 or end_age >= 0.0 or board_max_row() >= Grid.DANGER_ROW - 2
	var line_tex := Journal.texture("scene/bubble/bub_danger_line_warn" if warning else "scene/bubble/bub_danger_line")
	var y := danger_y()
	var line_l := Grid.LANE_LEFT + 2.0
	var line_r := Grid.LANE_RIGHT - 2.0
	if line_tex != null:
		canvas.draw_set_transform(Vector2(line_l, y - 3.0), 0.0, Vector2(0.5, 0.5))
		canvas.draw_texture_rect(line_tex, Rect2(Vector2.ZERO, Vector2((line_r - line_l) * 2.0, 12.0)), true)
		canvas.draw_set_transform(Vector2.ZERO)
	if warning and not reduced:
		var pulse := 0.25 + 0.25 * sin(clock * 8.0)
		canvas.draw_line(Vector2(line_l, y), Vector2(line_r, y), Color("ff7852", pulse), 2.2, true)
	var flag_l := Journal.texture("scene/bubble/bub_danger_flag_l")
	if flag_l != null:
		canvas.draw_texture_rect(flag_l, Rect2(line_l - 8.0, y - 16.0, 14.0, 18.0), false)
	var flag_r := Journal.texture("scene/bubble/bub_danger_flag_r")
	if flag_r != null:
		canvas.draw_texture_rect(flag_r, Rect2(line_r - 6.0, y - 16.0, 14.0, 18.0), false)

func ball_texture_for(color: int) -> Texture2D:
	match color:
		Rules.BOMB: return Journal.texture("scene/bubble/bub_ball_bomb")
		Rules.RAINBOW: return Journal.texture("scene/bubble/bub_ball_rainbow")
		Rules.GOLD: return Journal.texture("scene/bubble/bub_ball_coin")
	if color >= 0 and color < BALL_IDS.size():
		return Journal.texture(BALL_IDS[color])
	return Journal.texture(BALL_IDS[0])

func draw_v2_ball(canvas: CanvasItem, at: Vector2, color: int, radius: float, gold: bool = false,
		opacity: float = 1.0, stretch: float = 1.0, angle: float = 0.0, dim: float = 0.0) -> void:
	var tex := ball_texture_for(color)
	if tex == null:
		return
	var mod := Color(1.0, 1.0, 1.0, opacity)
	if dim > 0.0:
		mod = mod.lerp(Color(0.76, 0.76, 0.78, opacity), dim)
	var sx := 1.0 / sqrt(maxf(.45, stretch))
	# Soft ground/board contact shadow (always world-aligned, never rotates with spin)
	if opacity > 0.25:
		canvas.draw_circle(at + Vector2(1.2, 2.6), radius * 0.92, Color(0.08, 0.17, 0.16, 0.22 * opacity), true, -1, true)
	canvas.draw_set_transform(at, angle, Vector2(sx, stretch))
	var box := Rect2(Vector2(-radius, -radius), Vector2(radius * 2.0, radius * 2.0))
	canvas.draw_texture_rect(tex, box, false, mod)
	if gold and color < Rules.BOMB:
		var coin_mark := Journal.texture("scene/bubble/bub_mark_coin")
		if coin_mark != null:
			canvas.draw_texture_rect(coin_mark, box, false, mod)
	if (symbols or not gold) and color >= 0 and color < SYM_IDS.size():
		var sym := Journal.texture(SYM_IDS[color])
		if sym != null:
			var side := (12.0 if symbols else 10.5) * (radius / Grid.RADIUS)
			if not symbols:
				mod.a *= .38
			canvas.draw_texture_rect(sym, Rect2(Vector2(-side * .5, -side * .5), Vector2(side, side)), false, mod)
	canvas.draw_set_transform(Vector2.ZERO)
	# Luminous Fresnel crystal dewdrop layer: fixed-sky specular + pond bounce arc + gemstone rim
	if dim < 0.4 and opacity > 0.2:
		var base_tint := tint(color)
		canvas.draw_arc(at, radius - 1.0, 0.0, TAU, 24, Color(base_tint.darkened(0.32), 0.36 * opacity), 1.2, true)
		# Fixed upper-left sky highlight (stays world-aligned even if bubble spins!)
		var hi_pos := at + Vector2(-radius * 0.34, -radius * 0.36)
		canvas.draw_circle(hi_pos, radius * 0.22, Color(1.0, 1.0, 1.0, 0.48 * opacity), true, -1, true)
		canvas.draw_circle(hi_pos + Vector2(radius * 0.18, -radius * 0.08), radius * 0.09, Color(1.0, 1.0, 1.0, 0.72 * opacity), true, -1, true)
		# Lower pond-water bounce crescent
		canvas.draw_arc(at, radius * 0.76, PI * 0.14, PI * 0.84, 14, Color(base_tint.lightened(0.55), 0.44 * opacity), 1.6, true)
		if gold or color == Rules.RAINBOW or color == Rules.BOMB:
			var shimmer := 0.55 + 0.45 * sin(clock * 6.5 + at.x * 0.1) if not reduced else 0.75
			var rim_c := Color("ffe38a") if gold else (Color("ff9ce8") if color == Rules.RAINBOW else Color("ff9e58"))
			canvas.draw_arc(at, radius + 0.8, 0.0, TAU, 24, Color(rim_c, 0.45 * shimmer * opacity), 1.6, true)

func draw_v2_board(canvas: CanvasItem) -> void:
	var fade := end_fade()
	var dim := end_desaturate()
	for item in activity.grid:
		var cell := Vector2i(item.col, item.row)
		var center := Grid.position(cell, activity.bubble.parity)
		var stretch := 1.0
		if not reduced and impact_time > 0.0:
			var dist := center.distance_to(impact)
			if dist < 2.0:
				stretch = 1.0 - .14 * (impact_time / .12)
			elif dist < Grid.PITCH * 1.85:
				# 2-ring jelly shock ripple radiating through neighboring bubbles
				var ring_k := (1.0 - dist / (Grid.PITCH * 1.85)) * sin(PI * clampf(impact_time / .12, 0.0, 1.0))
				stretch = 1.0 + 0.075 * ring_k
		var opacity := 1.0 + press_offset() / Grid.ROW_HEIGHT if item.row == 0 else 1.0
		var pos := piece_position(item)
		# Wave-in entrance on new stage
		if stage_enter > 0.0 and not reduced:
			var row_t := clampf(stage_enter * 1.35 - float(item.row) * 0.12, 0.0, 1.0)
			pos.y -= row_t * row_t * 24.0
			opacity *= (1.0 - row_t * 0.65)
		# Live avalanche detachment shimmer preview (>=3 hanging bubbles gently tremble!)
		var impending: bool = avalanche_cells.has(cell) and Rules.can_play(activity)
		if impending and not reduced:
			pos.x += sin(clock * 28.0 + float(item.id) * 1.9) * 1.15
			pos.y += cos(clock * 22.0 + float(item.id)) * 0.75
		draw_v2_ball(canvas, pos, item.color, Grid.RADIUS, bool(item.get("gold", false)),
			opacity * fade, stretch, 0.0, dim)
		if impending:
			var pulse := 0.55 + 0.45 * sin(clock * 9.0 + float(item.col)) if not reduced else 0.8
			canvas.draw_arc(pos, Grid.RADIUS + 1.2, 0.0, TAU, 20, Color("ffe38a", 0.78 * pulse), 1.9, true)
	for effect in effects:
		if effect.life <= 0.0:
			continue
		match effect.kind:
			"pop":
				var t: float = effect.age - effect.delay
				if t < 0.0 or t >= .165:
					continue
				var scale_v := 1.0
				var squash := 1.0
				if t < .05:
					var k := t / .05
					scale_v = 1.0 - .05 * k
					squash = 1.0 + .09 * k
				elif t < .11:
					var k := (t - .05) / .06
					scale_v = lerpf(.95, 1.18, ease(k, .45))
					squash = lerpf(1.09, .93, k)
				else:
					var k := (t - .11) / .055
					scale_v = lerpf(1.18, 1.28, k)
					squash = lerpf(.93, 1.0, k)
				var alpha := 1.0 - smoothstep(.105, .165, t)
				if alpha > 0.0:
					draw_v2_ball(canvas, effect.at + board_shift(), effect.color, Grid.RADIUS * scale_v,
						bool(effect.gold), alpha, squash)
			"drop":
				var waiting: bool = effect.age < effect.delay
				var pos := drop_position(effect)
				var spin: float = effect.age * effect.variant * .06 if not reduced else 0.0
				var squash := .94
				if waiting and not reduced:
					pos.x += sin(clock * 34.0 + effect.variant) * 1.4
					pos.y += 2.4 * smoothstep(0.0, maxf(.01, effect.delay), effect.age)
					squash = 1.04
				# Keep full visibility all the way down to the lily pads at y = 304!
				var sill := 1.0 - smoothstep(304.0, 314.0, pos.y)
				if sill <= 0.02:
					continue
				if not reduced and effect.age - effect.delay > .06:
					for i in range(1, 3):
						draw_v2_ball(canvas, pos - Vector2(effect.variant * .02, i * 8.0), effect.color,
							Grid.RADIUS * (.94 - i * .10), false, .22 * sill / i)
				draw_v2_ball(canvas, pos, effect.color, Grid.RADIUS * .92, bool(effect.gold),
					.98 * sill, squash, spin)

func launcher_base_v2(canvas: CanvasItem) -> void:
	var worry: bool = activity.misses >= Rules.MISSES_TO_PRESS - 1 or activity.bubble.press > 0.0 or end_age >= 0.0
	var happy := false
	if not worry:
		if (banner_time > 0.0 and notice_kind in ["ready", "clear", "stage"]) or coin_pulse > 0.0 or ready_pulse > 0.0:
			happy = true
		else:
			for e in effects:
				if e.life > 0.0 and e.kind in ["pop", "drop"]:
					happy = true
					break
	var id := "scene/bubble/bub_launcher_base_worry" if worry else ("scene/bubble/bub_launcher_base_happy" if happy else "scene/bubble/bub_launcher_base")
	var base := Journal.texture(id)
	if base != null:
		canvas.draw_texture_rect(base, Rect2(208, 324, 64, 40), false)

func launcher_barrel_v2(canvas: CanvasItem) -> void:
	var barrel := Journal.texture("scene/bubble/bub_launcher_barrel")
	if barrel == null:
		return
	var direction := Grid.direction(Vector2(activity.aim[0], activity.aim[1]))
	if not activity.shot.is_empty():
		var target: Array = activity.shot.points[1]
		direction = (Vector2(target[0], target[1]) - Grid.ORIGIN).normalized()
	var force := 0.0 if reduced else sin(PI * recoil / .24) * 6.0
	var pivot := Grid.ORIGIN - direction * force
	canvas.draw_set_transform(pivot, direction.angle() + PI * .5)
	canvas.draw_texture_rect(barrel, Rect2(-12.0, -48.0, 24.0, 48.0), false)
	canvas.draw_set_transform(Vector2.ZERO)

func aim_marks(canvas: CanvasItem) -> void:
	if not Rules.can_play(activity) or route.is_empty():
		return
	var points: PackedVector2Array = route.points
	var spacing := 10.5
	var path_length := 0.0
	for i in range(1, points.size()):
		path_length += points[i - 1].distance_to(points[i])
	if path_length <= 0.0:
		return
	var traveled := 0.0
	var flow := 0.0 if reduced else fposmod(clock * 28.0, spacing)
	var offset := (50.0 if use_v2_balls() else 26.0) - spacing + flow
	if offset < (42.0 if use_v2_balls() else 20.0):
		offset += spacing
	var shade := aim_shade(activity.color)
	for i in range(1, points.size()):
		var span := points[i - 1].distance_to(points[i])
		while offset < span:
			var fade := 1.0 - (traveled + offset) / path_length
			var p := points[i - 1].lerp(points[i], offset / span)
			# Luminous flowing water-droplet beads: clear all the way to the landing spot!
			var r := 2.1 + fade * 1.15
			canvas.draw_circle(p, r + 0.9, Color(shade.darkened(.65), .24 + fade * .16), true, -1, true)
			canvas.draw_circle(p, r, Color(shade.lightened(.22), .78 + fade * .22), true, -1, true)
			canvas.draw_circle(p + Vector2(-0.5, -0.6), r * 0.42, Color(1.0, 1.0, 1.0, 0.72), true, -1, true)
			offset += spacing
		offset -= span
		traveled += span
	# Bounce contacts get a clear break so the ricochet reads instantly.
	for i in range(1, points.size() - 1):
		var p := points[i]
		canvas.draw_circle(p, 4.2, Color(shade.darkened(.5), .30), true, -1, true)
		canvas.draw_arc(p, 4.2, 0.0, TAU, 12, Color(shade.lightened(.55), .95), 1.4, true)
	if route.cell == Grid.INVALID:
		var p := points[-1]
		canvas.draw_line(p - Vector2(4, 4), p + Vector2(4, 4), Color("a35a4a"), 2, true)
		canvas.draw_line(p - Vector2(4, -4), p + Vector2(4, -4), Color("a35a4a"), 2, true)

## 发射器：坐在口袋里的转盘上，两根木叉夹住当前泡泡，尖端指向瞄准方向。
## 旋转中心、炮口视觉位置与逻辑发射点 Grid.ORIGIN 完全一致。
func launcher(canvas: CanvasItem) -> void:
	var direction := Grid.direction(Vector2(activity.aim[0], activity.aim[1]))
	if not activity.shot.is_empty():
		var target: Array = activity.shot.points[1]
		direction = (Vector2(target[0], target[1]) - Grid.ORIGIN).normalized()
	var force := 0.0 if reduced else sin(PI * recoil / .24) * 6.0
	var pivot := Grid.ORIGIN - direction * force
	canvas.draw_set_transform(pivot, direction.angle() + PI * .5)
	# 后座：木托本体，泡泡坐在它前面。
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(-13.5, 4), Vector2(13.5, 4), Vector2(11.5, 23), Vector2(-11.5, 23)]), Color("8f6f48"))
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(-11.8, 5.2), Vector2(11.8, 5.2), Vector2(10.0, 21.6), Vector2(-10.0, 21.6)]), Color("c9a878"))
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(-11.8, 5.2), Vector2(-5.0, 5.2), Vector2(-4.2, 21.6), Vector2(-10.0, 21.6)]), Color("dcc096"))
	canvas.draw_line(Vector2(1.6, 7), Vector2(1.2, 20), Color("a5855a", .55), 1.0, true)
	# 两根木叉：夹在泡泡两侧，向前伸出，尖端收圆。
	for side: float in [-1.0, 1.0]:
		var x := side * 18.5
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(x - 3.6, 14), Vector2(x + 3.6, 14), Vector2(x + 2.6, -14),
			Vector2(x, -19), Vector2(x - 2.6, -14)]), Color("8f6f48"))
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(x - 2.5, 13), Vector2(x + 2.5, 13), Vector2(x + 1.6, -13.4),
			Vector2(x, -16.6), Vector2(x - 1.6, -13.4)]), Color("d2b284"))
		canvas.draw_line(Vector2(x - 1.4, 12), Vector2(x - 1.0, -13), Color("efe0bf", .75), 1.0, true)
	# 准星：一颗小象牙钉，标出真实出射方向。
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(-2.6, -17.5), Vector2(2.6, -17.5), Vector2(0, -24.0)]), Color("8f6f48"))
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(-1.6, -18.2), Vector2(1.6, -18.2), Vector2(0, -22.6)]), Color("f6ecd6"))
	canvas.draw_set_transform(Vector2.ZERO)

func family_of(color: int) -> int:
	return color if color >= Rules.BOMB else -1

func draw_ball_to(layer: Node2D, at: Vector2, color: int, radius: float, opacity: float = 1.0,
		stretch: float = 1.0, rotation: float = 0.0) -> void:
	shade_ball_to(layer, at, tint(color), radius, opacity, stretch, rotation)

func shade_ball_to(layer: Node2D, at: Vector2, shade: Color, radius: float, opacity: float = 1.0,
		stretch: float = 1.0, rotation: float = 0.0) -> void:
	layer.draw_set_transform(at, rotation, Vector2(1.0 / sqrt(maxf(.45, stretch)), stretch))
	layer.draw_texture_rect(white, Rect2(Vector2(-radius, -radius), Vector2.ONE * radius * 2.0),
		false, Color(shade, opacity))
	layer.draw_set_transform(Vector2.ZERO)

func board_shift() -> Vector2:
	if reduced:
		return Vector2.ZERO
	var amplitude := minf(4.2, shake * 22.0)
	if end_age >= .14 and end_age <= .48:
		amplitude += 1.8 * (1.0 - smoothstep(.14, .48, end_age))
	var t := shake * 143.0 + end_age * 96.0
	return Vector2(sin(t) * amplitude, cos(t * 1.37) * amplitude * 0.62)

func piece_position(item: Dictionary) -> Vector2:
	var center := Grid.position(Vector2i(item.col, item.row), activity.bubble.parity)
	if not reduced and impact_time > 0.0:
		var dist := center.distance_to(impact)
		if dist < 2.0:
			center = center.lerp(impact_start, smoothstep(.06, .12, impact_time))
		elif dist < Grid.PITCH * 1.85:
			var push := (center - impact).normalized() * (1.0 - dist / (Grid.PITCH * 1.85)) * 2.8 * sin(PI * clampf(impact_time / .12, 0.0, 1.0))
			center += push
	var travel := press_offset()
	return center + board_shift() + end_offset(item) + Vector2(0, maxf(travel, -12.0) if item.row == 0 else travel)

## Failure exit: the field empties from the top down without touching the rules.
func end_offset(item: Dictionary) -> Vector2:
	if end_age < 0.0 or reduced:
		return Vector2.ZERO
	var t := clampf((end_age - .28 - item.row * .055) / .30, 0.0, 1.0)
	if t <= 0.0:
		return Vector2.ZERO
	return Vector2(0, 620.0 * t * t)

func end_fade() -> float:
	if end_age < 0.0 or reduced:
		return 1.0
	var t := clampf((end_age - .44) / .46, 0.0, 1.0)
	return 1.0 - smoothstep(0.35, 1.0, t)

func end_desaturate() -> float:
	if end_age < 0.0 or reduced:
		return 0.0
	return smoothstep(.22, .72, end_age) * .55

func swap_curve(p: float) -> float:
	# Ease-out-back: the bubble arrives, nudges past the seat, then settles.
	var k := 1.18
	var x := clampf(p, 0.0, 1.0) - 1.0
	return 1.0 + (k + 1.0) * x * x * x + k * x * x

func ammo_positions() -> Array[Vector2]:
	if swap_time > 0.0 and not reduced:
		var p := 1.0 - swap_time / SWAP_TIME
		var blend := swap_curve(p)
		var lift := sin(PI * clampf(p, 0.0, 1.0))
		# Both bubbles hop over the shelf; never dip into the wooden rail.
		return [Grid.ORIGIN.lerp(NEXT, blend) - Vector2(0, lift * 13.0),
			NEXT.lerp(Grid.ORIGIN, blend) - Vector2(0, lift * 6.0)]
	var roll := smoothstep(0.0, .24, reload_time) if not reduced else 0.0
	return [Grid.ORIGIN.lerp(NEXT, roll) - Vector2(0, sin(PI * roll) * 15), NEXT]

func draw_bubbles(layer: Node2D, family: int) -> void:
	if activity.is_empty():
		return
	# One shared material per family; every bubble is a single tinted quad.
	var fade := end_fade()
	var dim := end_desaturate()
	for item in activity.grid:
		if family_of(item.color) != family:
			continue
		var center := Grid.position(Vector2i(item.col, item.row), activity.bubble.parity)
		var stretch := 1.0 - .10 * impact_time / .12 if not reduced and center.is_equal_approx(impact) else 1.0
		var opacity := 1.0 + press_offset() / Grid.ROW_HEIGHT if item.row == 0 else 1.0
		var shade := tint(item.color)
		if dim > 0.0:
			var luma := shade.get_luminance()
			shade = shade.lerp(Color(luma, luma, luma * .97), dim)
		shade_ball_to(layer, piece_position(item), shade, Grid.RADIUS, opacity * fade, stretch)
	var ammo := ammo_positions()
	if family_of(activity.next) == family:
		draw_ball_to(layer, ammo[1], activity.next, 13.0)
	if activity.shot.is_empty():
		if family_of(activity.color) == family:
			draw_ball_to(layer, ammo[0], activity.color, LOADED_RADIUS)
	else:
		var s: Dictionary = activity.shot
		if family_of(s.color) == family:
			var compression: float = 1.0 - .24 * (1.0 - s.windup / Rules.WINDUP) \
				if s.windup > 0.0 and not reduced else 1.0
			draw_ball_to(layer, Vector2(s.x, s.y), s.color, 15.0, 1.0, compression)
	for effect in effects:
		if effect.life <= 0.0 or family_of(effect.color) != family:
			continue
		match effect.kind:
			"pop": draw_pop_body(layer, effect)
			"drop":
				var waiting: bool = effect.age < effect.delay
				var pos := drop_position(effect)
				var spin: float = effect.age * effect.variant * .06 if not reduced else 0.0
				# Phase one: a short unstable sink before gravity takes over.
				var squash := .94
				if waiting and not reduced:
					pos.y += 2.4 * smoothstep(0.0, maxf(.01, effect.delay), effect.age)
					squash = 1.03
				# Fade into the field sill instead of spilling over the HUD.
				var sill := 1.0 - smoothstep(280.0, 300.0, pos.y)
				if sill <= 0.02:
					continue
				if not reduced and effect.age - effect.delay > .06:
					# Two faint ghosts sell the fall without a blur pass.
					for i in range(1, 3):
						draw_ball_to(layer, pos - Vector2(effect.variant * .02, i * 8.0), effect.color,
							Grid.RADIUS * (.94 - i * .10), .18 * sill / i)
				draw_ball_to(layer, pos, effect.color, Grid.RADIUS * .92, .95 * sill, squash, spin)

func draw_pop_body(layer: Node2D, effect: Dictionary) -> void:
	var t: float = effect.age - effect.delay
	if t < 0.0 or t >= .165:
		return
	var scale := 1.0
	var squash := 1.0
	if t < .05:
		var k := t / .05
		scale = 1.0 - .05 * k
		squash = 1.0 + .09 * k
	elif t < .11:
		var k := (t - .05) / .06
		scale = lerpf(.95, 1.18, ease(k, .45))
		squash = lerpf(1.09, .93, k)
	else:
		var k := (t - .11) / .055
		scale = lerpf(1.18, 1.28, k)
		squash = lerpf(.93, 1.0, k)
	var alpha := 1.0 - smoothstep(.105, .165, t)
	if alpha <= 0.0:
		return
	draw_ball_to(layer, effect.at + board_shift(), effect.color, Grid.RADIUS * scale, alpha, squash)

func take_effect(kind: String, at: Vector2, color: int, lifetime: float, value: int = 0) -> Dictionary:
	var effect := effects[effect_index]
	effect_index = (effect_index + 1) % effects.size()
	effect.kind = kind
	effect.at = at
	effect.color = color
	effect.life = lifetime
	effect.age = 0.0
	effect.delay = 0.0
	effect.value = value
	effect.gold = false
	effect.variant = 0.0
	effect.fired = false
	effect.text = ""
	effect.tier = 0
	return effect

func tier(size_of_clear: int) -> int:
	if size_of_clear >= 20: return 4
	if size_of_clear >= 11: return 3
	if size_of_clear >= 7: return 2
	if size_of_clear >= 4: return 1
	return 0

func receive(e: Dictionary, audio: Node) -> void:
	var at := Vector2(e.x, e.y)
	match e.kind:
		"shoot":
			recoil = .24
		"bounce":
			# Wall ricochet water-splash ring + droplets + crisp droplet bounce tone!
			var ring_b := take_effect("ring", at, e.color, .22, 1)
			ring_b.tier = 1
			ring_b.variant = 1.0
			spawn_sparks(at, e.color, 5, false)
			if audio != null and audio.has_method("play_tone"):
				audio.play_tone("wall_bounce", int(e.seq))
		"swap":
			swap_time = SWAP_TIME
		"attach":
			impact = at
			var contact: Dictionary = e.balls[0]
			impact_start = Vector2(contact.x, contact.y)
			impact_time = .12
			reload_time = .24
		"pop":
			pop_step = 0
			var strength := tier(e.value)
			var cadence: float = [.032, .028, .022, .016, .013][strength]
			# Keep the particle budget sane when a whole wall goes at once.
			var per_ball := clampi(int((92.0 + strength * 12.0) / maxf(1.0, float(e.balls.size()))), 3, 9)
			# Stagger by distance so the wave reads as one burst.
			for ball in e.balls:
				var p := Vector2(ball.x, ball.y)
				var pop := take_effect("pop", p, ball.color, .34, strength)
				pop.delay = minf(.13, cadence * roundf(at.distance_to(p) / Grid.PITCH)) if not reduced else 0.0
				pop.gold = ball.get("gold", false)
				pop.variant = float(per_ball)
			shake = [0.0, .065, .11, .15, .19][strength] if not reduced else 0.0
			# The halo grows by tier: a small local puff, then a full ring.
			var ring := take_effect("ring", at, Rules.GOLD if strength >= 3 else e.color, .26 + .035 * strength, strength)
			ring.tier = strength
			ring.variant = 1.0 if strength <= 1 else 0.0
			if strength >= 3:
				var blast := take_effect("wave", at, Rules.GOLD if strength >= 4 else e.color,
					.28 if strength == 3 else .36, strength)
				blast.tier = strength
			if strength >= 4:
				var second := take_effect("wave", at, Rules.RAINBOW, .34, 4)
				second.delay = .09
				spawn_sparks(at, Rules.GOLD, 26, true)
				spawn_sparks(at + Vector2(0, 26), Rules.RAINBOW, 12, true)
				small_text(at - Vector2(0, 38), "泡泡大丰收！", 4)
				audio.cue("harvest", strength)
			elif strength == 3:
				spawn_sparks(at, Rules.GOLD, 16, true)
				small_text(at - Vector2(0, 34), "满屏连锁 ×%d" % int(e.value), 3)
				audio.cue("harvest", strength)
			elif strength == 2:
				var shock := take_effect("wave", at, e.color, .24, 2)
				shock.tier = 2
				spawn_sparks(at, Rules.GOLD, 8, true)
				small_text(at - Vector2(0, 30), "大消除 ×%d" % int(e.value), 1)
		"fall":
			drop_chimed = false
			drop_step = 0
			for i in range(e.balls.size()):
				var ball: Dictionary = e.balls[i]
				var p := Vector2(ball.x, ball.y)
				var delay := .06 + (i % 7) * .026
				var flight := sqrt(maxf(30.0, LILY_Y - p.y) / 640.0)
				var drop := take_effect("drop", p, ball.color, delay + flight if not reduced else .25)
				drop.delay = delay
				drop.gold = ball.get("gold", false)
				drop.variant = (i % 7 - 3) * 11.0
			# One main tally plus a quieter score line, never four cards.
			var main := take_effect("text", Vector2(240, 244), Rules.GOLD, 1.18, e.value)
			main.delay = .58 if not reduced else .18
			main.tier = 3
			main.text = "雪崩掉落 ×%d" % e.balls.size()
			var points := take_effect("text", Vector2(240, 270), 0, .98, e.value)
			points.delay = .68 if not reduced else .22
			points.tier = 1
			points.text = "+%d 分" % e.value
			var gold_balls := 0
			for ball in e.balls:
				gold_balls += int(ball.get("gold", false))
			if gold_balls > 0:
				var extra := take_effect("text", Vector2(240, 290), Rules.GOLD, .98, gold_balls * Rules.GOLD_CREDIT)
				extra.delay = .76 if not reduced else .26
				extra.tier = 1
				extra.text = "+%d 奖励分" % (gold_balls * Rules.GOLD_CREDIT)
		"breeze":
			small_text(Vector2(240, 146), "晨风收尾！", 3)
			spawn_sparks(Vector2(240, 132), Rules.GOLD, 14, true)
			if audio != null and audio.has_method("play_tone"):
				audio.play_tone("breeze_clear", 0)
		"score":
			if e.value > 0:
				var score_tier: int = 3 if e.value >= 180 else 2 if e.value >= 90 else int(e.value >= 40)
				var score := take_effect("text", free_text_at(at + Vector2(24, -20)), e.color, .60, e.value)
				score.tier = score_tier
				score.text = "+%d" % e.value
		"combo":
			var combo := take_effect("text", free_text_at(at + Vector2(-12, 24)), Rules.GOLD, .86, e.value)
			combo.tier = 2
			combo.text = "连击 ×%d" % e.value
			# Decoupled musical combo chord so fast chains & capped scores always sing!
			if audio != null and audio.has_method("play_tone"):
				audio.play_tone("combo_chord", int(e.value))
		"bomb":
			var ring := take_effect("ring", at, Rules.BOMB, .40, 4)
			ring.tier = 4
			var wave := take_effect("wave", at, Rules.GOLD, .30, 4)
			wave.tier = 4
			spawn_sparks(at, Rules.GOLD, 18, true)
			small_text(at - Vector2(0, 34), "炸弹引爆", 3)
		"rainbow":
			for shade in [0, 2, 4, 3]:
				var ribbon := take_effect("ring", at, shade, .40, 1)
				ribbon.delay = shade * .014 if not reduced else 0.0
			spawn_sparks(at, Rules.RAINBOW, 14, true)
		"gold":
			var prize := take_effect("text", free_text_at(at + Vector2(0, -26)), Rules.GOLD, .90, e.value)
			prize.tier = 1 if not maxed() else 0
			prize.text = "奖励分 +%d" % (e.value * Rules.GOLD_CREDIT)
			spawn_sparks(at, Rules.GOLD, 8, true)
		"power_ready":
			banner = "炸弹泡泡就绪" if e.color == Rules.BOMB else "彩虹泡泡就绪"
			notice_kind = "ready"
			banner_time = 1.05
		"warn":
			banner = "花藤即将下压！"
			notice_kind = "warn"
			banner_time = Rules.WARNING_TIME + 0.16
			if not reduced:
				for k in range(6):
					spawn_sparks(Vector2(70.0 + k * 68.0, 62.0), 1, 2, false)
		"descend":
			shake = .18
		"clear":
			banner = "清场！下一关"
			notice_kind = "clear"
			banner_time = Rules.CLEAR_TIME
			var ring := take_effect("ring", at, Rules.GOLD, .60, 4)
			ring.tier = 4
			var wave := take_effect("wave", at, Rules.GOLD, .44, 4)
			wave.tier = 4
			shake = 0.0 if reduced else .15
			spawn_sparks(at - Vector2(65, 15), Rules.GOLD, 24, true)
			spawn_sparks(at + Vector2(65, 15), Rules.RAINBOW, 24, true)
			audio.cue("harvest", 4)
		"stage":
			# A new board owns the field: nothing from the previous level may
			# linger over it, so pending labels, drops and coin flights stop.
			for effect in effects:
				if effect.life > 0.0 and effect.kind in ["text", "drop"]:
					effect.life = 0.0
			clear_coin_feedback()
			preview = {}
			preview_key = ""
			avalanche_cells.clear()
			avalanche_key = ""
			stage_enter = 0.0 if reduced else 1.0
			var record: bool = int(activity.bubble.get("new_best", 0)) == int(e.value)
			var lvl_name := Rules.Levels.level_name(Rules.Levels.config_for(int(e.value), int(activity.world_seed)))
			banner = ("第 %d 关 · %s · 新高" % [e.value, lvl_name]) if record else ("第 %d 关 · %s" % [e.value, lvl_name])
			notice_kind = "stage"
			banner_time = .88
			if record:
				spawn_sparks(Vector2(240, 170), Rules.GOLD, 10, true)
	if e.kind not in ["combo", "reward"]:
		audio.cue(e.kind, e.value)

func maxed() -> bool:
	return Rules.rank(activity.bubble.credit) >= Rules.COIN_GOALS.size()

func free_text_at(at: Vector2) -> Vector2:
	# Keep one line per spot: clamp inside field before testing clashes, and step
	# downward near the ceiling so top-row bursts never stack on y = 74.
	var pos := Vector2(clampf(at.x, FIELD.position.x + 48.0, FIELD.end.x - 48.0),
		clampf(at.y, FIELD.position.y + 30.0, FIELD.end.y - 36.0))
	var step_y := 27.0 if pos.y < FIELD.position.y + 92.0 else -27.0
	for attempt in range(5):
		var clash := false
		for effect in effects:
			if effect.life <= 0.0 or effect.kind != "text":
				continue
			if effect.age > effect.life - .16:
				continue
			var drawn_y: float = effect.at.y - (0.0 if reduced else maxf(0.0, effect.age - effect.delay) * (18.0 if effect.tier <= 1 else 24.0))
			if absf(effect.at.x - pos.x) < 116.0 and (absf(effect.at.y - pos.y) < 28.0 or absf(drawn_y - pos.y) < 28.0):
				clash = true
				break
		if not clash:
			break
		pos.y = clampf(pos.y + step_y, FIELD.position.y + 30.0, FIELD.end.y - 36.0)
	return pos

func small_text(at: Vector2, message: String, text_tier: int) -> void:
	var effect := take_effect("text", free_text_at(at), Rules.GOLD if text_tier >= 2 else 0, .86, 0)
	effect.tier = text_tier
	effect.text = message

func spawn_sparks(at: Vector2, color: int, count: int, stars: bool) -> void:
	var capacity := LOW_PARTICLES if light_fx else FULL_PARTICLES
	var amount := mini(3, count) if reduced else count
	for i in range(amount):
		var spark := particles[particle_index % capacity]
		particle_index = (particle_index + 1) % capacity
		var angle := TAU * i / float(amount) + at.x * .4
		spark.kind = 2 if stars and i % 3 == 0 else 1
		spark.at = at
		spark.velocity = Vector2.from_angle(angle) * (46.0 + (i % 5) * 24.0)
		spark.age = 0.0
		spark.life = .18 + (i % 4) * .04
		spark.tint = tint(color).lightened(.45)
		spark.size = 1.5 + (i % 3) * 0.6
		spark.spin = 0.0

func spawn_shards(at: Vector2, color: int, count: int) -> void:
	var capacity := LOW_PARTICLES if light_fx else FULL_PARTICLES
	var amount := mini(3, count) if reduced else count
	var base := tint(color)
	for i in range(amount):
		var shard := particles[particle_index % capacity]
		particle_index = (particle_index + 1) % capacity
		var angle := TAU * i / float(amount) + at.y * .31
		shard.kind = 0
		shard.at = at
		shard.velocity = Vector2.from_angle(angle) * (74.0 + (i % 4) * 30.0) + Vector2(0, -22)
		shard.age = 0.0
		shard.life = .26 + (i % 3) * .05
		shard.tint = base
		shard.size = 3.4 + (i % 3) * 1.2
		shard.spin = (i % 2 * 2 - 1) * 6.0

func burst(effect: Dictionary) -> void:
	var strength: int = maxi(1, effect.value)
	var budget: int = maxi(3, int(effect.variant))
	# Every bubble pops on its own: a hot flash, jelly shards, sparks and a
	# short ring, plus an ascending pentatonic crystal waterdrop tone!
	spawn_shards(effect.at, Rules.GOLD if effect.gold else effect.color, budget)
	spawn_sparks(effect.at, effect.color, 2 + mini(3, strength), strength >= 3)
	var flash := take_effect("flash", effect.at, Rules.GOLD if effect.gold else effect.color, .18, strength)
	flash.tier = strength
	var ring := take_effect("ring", effect.at, Rules.GOLD if effect.gold else effect.color, .20, 1)
	ring.tier = 1
	ring.variant = 1.0
	if audio_ref != null and audio_ref.has_method("play_tone") and not reduced:
		audio_ref.play_tone("pop_note", pop_step)
		pop_step += 1

func drop_position(effect: Dictionary) -> Vector2:
	var t := maxf(0.0, effect.age - effect.delay)
	if reduced:
		return effect.at + Vector2(0, t * 24.0)
	return Vector2(clampf(effect.at.x + t * effect.variant, Grid.LEFT, Grid.RIGHT),
		minf(LILY_Y, effect.at.y + 640.0 * t * t))

func drop_lands(effect: Dictionary, audio: Node) -> void:
	var at := drop_position(effect)
	# Find closest score lily pad and bounce it elastically with pond splash + ascending marimba!
	var pad_idx := 0
	var best_dx := INF
	for i in range(5):
		var dx := absf(at.x - LILY_X[i])
		if dx < best_dx:
			best_dx = dx
			pad_idx = i
	lily_bounce[pad_idx] = 1.0
	lily_glow[pad_idx] = 1.0
	var pad_at := Vector2(LILY_X[pad_idx], LILY_Y)
	spawn_sparks(pad_at, Rules.GOLD if effect.gold else effect.color, 5, effect.gold)
	spawn_shards(pad_at, effect.color, 3)
	var ring := take_effect("ring", pad_at, effect.color, .26, 1)
	ring.tier = 1
	# Keep single legacy rustle for strict audio contract while every lily splash sings!
	if not drop_chimed and not reduced:
		audio.cue("drop_land", 0)
		drop_chimed = true
	if audio != null and audio.has_method("play_tone") and not reduced:
		audio.play_tone("lily_splash", drop_step)
		drop_step += 1

func mark(canvas: CanvasItem, at: Vector2, color: int, radius: float, opacity: float = 1.0) -> void:
	if color < Rules.BOMB and not symbols:
		return
	var ink := Color("2c3b34", opacity)
	var halo := Color("fff8e4", opacity * .9)
	var r := radius * .40
	match color:
		Rules.BOMB:
			# Fuse and spark do the reading work; the body is already dark metal.
			canvas.draw_circle(at + Vector2(1, -1), radius * .13, Color("d9ab52", opacity), true, -1, true)
			canvas.draw_polyline(PackedVector2Array([at + Vector2(1, -2), at + Vector2(5, -7),
				at + Vector2(4, -11)]), Color("ffe9b4", opacity), 2.0, true)
			canvas.draw_circle(at + Vector2(6.5, -13), radius * .16, Color(GOLD, opacity), true, -1, true)
			canvas.draw_circle(at + Vector2(6.5, -13), radius * .07, Color("fffce6", opacity), true, -1, true)
			canvas.draw_circle(at + Vector2(-radius * .22, radius * .20), radius * .10,
				Color("d5dde6", opacity * .5), true, -1, true)
		Rules.RAINBOW:
			# The body shader already paints the segments, so only a thin rim is added.
			canvas.draw_arc(at, radius * .55, 0.0, TAU, 26, Color("fffaf0", opacity * .45), 1.2, true)
		Rules.GOLD:
			draw_coin(canvas, at, radius * .46, opacity)
		0:
			canvas.draw_circle(at, r * .72, halo, false, 3, true)
			canvas.draw_circle(at, r * .72, ink, false, 1.8, true)
		1:
			canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, r * .8),
				at + Vector2(-r, r * .8)]), ink)
		2:
			canvas.draw_rect(Rect2(at - Vector2.ONE * r * .72, Vector2.ONE * r * 1.44), ink, false, 2, true)
		3:
			canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0),
				at + Vector2(0, r), at + Vector2(-r, 0)]), ink)
		4:
			canvas.draw_line(at - Vector2(r, 0), at + Vector2(r, 0), ink, 2, true)
			canvas.draw_line(at - Vector2(0, r), at + Vector2(0, r), ink, 2, true)
		5:
			for offset in [-.5, .5]:
				canvas.draw_line(at + Vector2(-r, offset * r), at + Vector2(r, offset * r), ink, 2, true)

func draw_foreground() -> void:
	var a := activity
	if a.is_empty():
		return
	var ammo := ammo_positions()
	if use_v2_balls():
		aim_marks(foreground)
	draw_preview()
	if not use_v2_balls():
		for item in a.grid:
			if item.gold or item.color >= Rules.BOMB or symbols:
				mark(foreground, piece_position(item), item.color, Grid.RADIUS)
	if Rules.can_play(a) and not route.is_empty() and route.cell != Grid.INVALID:
		draw_ghost(Grid.position(route.cell, a.bubble.parity), a.color)
	if hover_next and Rules.can_play(a) and not reduced:
		var hover_tex := Journal.texture("scene/bubble/bub_slot_cup_hover")
		if hover_tex != null:
			foreground.draw_texture_rect(hover_tex, Rect2(298, 332, 48, 48), false)
		else:
			foreground.draw_arc(ammo[1], Cabinet.SLOT_CUP_RADIUS + .5, 0, TAU, 32, Color("fff6dc", .85), 2.0, true)
			foreground.draw_arc(ammo[1], Cabinet.SLOT_CUP_RADIUS + 2.2, 0, TAU, 32, Color("c99a52", .75), 1.2, true)
	if not use_v2_balls():
		mark(foreground, ammo[1], a.next, 13.0)
		if a.shot.is_empty():
			mark(foreground, ammo[0], a.color, LOADED_RADIUS)
		else:
			mark(foreground, Vector2(a.shot.x, a.shot.y), a.shot.color, 15)
	draw_particles()
	for effect in effects:
		if effect.life > 0.0:
			draw_effect(effect)
	draw_end_fx()
	draw_hud()

## Predicted blast / match. Reads the same plan the resolution uses, and only
## draws: nothing here mutates the grid, score, energy or the random stream.
func draw_preview() -> void:
	if preview.is_empty() or not Rules.can_play(activity):
		return
	var parity: int = activity.bubble.parity
	var pulse := 1.0 if reduced else .74 + .26 * sin(clock * 5.4)
	if preview.kind == "rainbow":
		var direct: Array = preview.direct
		if direct.is_empty():
			# No honest match: mark only the seat, never a fake clear.
			var seat := Grid.position(preview.cell, parity)
			foreground.draw_arc(seat, Grid.RADIUS + 1.6, 0, TAU, 28, Color(RAINBOW_BODY, .5), 1.4, true)
			return
		var shade: Color = COLORS[preview.color] if preview.color >= 0 and preview.color < COLORS.size() else GOLD
		for cell in direct:
			var p := Grid.position(cell, parity) + board_shift()
			foreground.draw_circle(p, Grid.RADIUS - 2.2, Color(shade, .10), true, -1, true)
			foreground.draw_arc(p, Grid.RADIUS - 1.4, 0, TAU, 26, Color(shade.darkened(.42), .42), 3.4, true)
			foreground.draw_arc(p, Grid.RADIUS - 1.4, 0, TAU, 26, Color(shade.lightened(.10), .95 * pulse), 2.0, true)
		var land := Grid.position(preview.cell, parity) + board_shift()
		foreground.draw_arc(land, Grid.RADIUS + 2.2, 0, TAU, 30, Color(shade, .58), 1.6, true)
		for cell in preview.loose:
			var lp := Grid.position(cell, parity) + board_shift()
			foreground.draw_arc(lp, Grid.RADIUS - 1.2, 0, TAU, 24, Color("ffe182", .78 * pulse), 1.8, true)
		return
	var center := Grid.position(preview.cell, parity) + board_shift()
	bomb_hex(center, Grid.RADIUS * 1.32, Color("f2a44c", .24 + .10 * pulse))
	for cell in preview.direct:
		var p := Grid.position(cell, parity) + board_shift()
		foreground.draw_circle(p, Grid.RADIUS - 2.0, Color(GOLD, .12), true, -1, true)
		foreground.draw_arc(p, Grid.RADIUS - 1.2, 0, TAU, 26, Color("c98a2e", .55), 3.4, true)
		foreground.draw_arc(p, Grid.RADIUS - 1.2, 0, TAU, 26, Color("f3b04a", .95 * pulse), 2.0, true)
	for cell in preview.loose:
		var p := Grid.position(cell, parity) + board_shift()
		foreground.draw_arc(p, Grid.RADIUS - 1.2, 0, TAU, 24, Color("dda052", .46), 1.5, true)

func bomb_hex(center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(6):
		points.append(center + Vector2.from_angle(TAU * i / 6.0 + PI / 6.0) * radius)
	foreground.draw_colored_polygon(points, Color(color, color.a * .22))
	points.append(points[0])
	foreground.draw_polyline(points, color, 1.8, true)

func end_message() -> String:
	match end_cause:
		"blocked":
			return "没有空位可停靠"
	return "泡泡触及警戒线"

func danger_y() -> float:
	return Grid.CEILING + Grid.DANGER_ROW * Grid.ROW_HEIGHT

func draw_end_fx() -> void:
	if end_age < 0.0:
		return
	var line_y := danger_y()
	var flash := 1.0 - smoothstep(.05, .44, end_age)
	if flash > .01:
		foreground.draw_dashed_line(Vector2(FIELD.position.x + 5, line_y), Vector2(FIELD.end.x - 5, line_y),
			Color(ALERT, .9 * flash), 2.0, 6.0, true, true)
		for item in activity.grid:
			if item.row >= Grid.DANGER_ROW - 1:
				var p := piece_position(item)
				foreground.draw_circle(p, Grid.RADIUS + 2.0 + 7.0 * (1.0 - flash),
					Color(1, .96, .88, .30 * flash), true, -1, true)
	if end_age > .14 and end_age < .52:
		var k := clampf((end_age - .14) / .38, 0.0, 1.0)
		field_ring(end_point, 8.0 + 90.0 * ease(k, .3),
			Color(ALERT.lightened(.20), (1.0 - k) * .5), 2.6 - 1.4 * k)
	if end_age > .44:
		foreground.draw_rect(Rect2(FIELD.position.x + 4, FIELD.position.y + 4, FIELD.size.x - 8, FIELD.size.y - 8),
			Color("f6ecd8", smoothstep(.44, .95, end_age) * .18))
	if end_age > .56:
		var alpha := smoothstep(.56, .80, end_age)
		var message := end_message()
		var size := px(13)
		var width := width_of(message, size) + 22
		var at := Vector2(240 - width * .5, 248)
		panel(foreground, Rect2(at.x, at.y, width, 21), Color("fbeec8", alpha),
			Color(ALERT.darkened(.12), alpha), 8)
		copy(foreground, message, at + Vector2(11, 15), size, Color(INK, alpha))

func draw_ghost(at: Vector2, color: int) -> void:
	var shade := aim_shade(color)
	foreground.draw_circle(at, Grid.RADIUS - 1.8, Color(shade, .16), true, -1, true)
	var segments := 16
	for i in range(segments):
		if i % 2 == 1:
			continue
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		foreground.draw_arc(at, Grid.RADIUS - 1.0, a0, a1, 3,
			Color(shade.darkened(.48), .95), 2.2, true)
	foreground.draw_circle(at, 2.2, Color(shade.darkened(.5), .7), true, -1, true)

func draw_particles() -> void:
	for spark in particles:
		if spark.life <= 0.0:
			continue
		var p: Vector2 = spark.at if reduced else Vector2(spark.at) + Vector2(spark.velocity) * spark.age \
			+ Vector2(0, 300 * spark.age * spark.age)
		if not FIELD.grow(8).has_point(p):
			continue
		var k: float = clampf(spark.age / spark.life, 0.0, 1.0)
		var alpha: float = (1.0 - k * k)
		var shade := Color(spark.tint, alpha)
		if spark.kind == 0:
			# Jelly shard: a small rotating wedge with a lit inner facet.
			var r: float = spark.size * (1.0 - k * .30)
			var angle: float = spark.spin * spark.age + spark.velocity.angle()
			var side := Vector2.from_angle(angle + 1.0) * r
			var tip := p + Vector2.from_angle(angle) * r * 1.7
			foreground.draw_colored_polygon(PackedVector2Array([tip, p + side, p - side]),
				Color(spark.tint.darkened(.06), alpha))
			foreground.draw_colored_polygon(PackedVector2Array([
				p.lerp(tip, .5), p + side * .45, p - side * .45]),
				Color(spark.tint.lightened(.48), alpha * .75))
		elif spark.kind == 2:
			var r: float = spark.size * (1.1 - k * .5)
			for i in range(2):
				var a := i * PI * .5
				var dir := Vector2.from_angle(a)
				foreground.draw_line(p - dir * r * 2.2, p + dir * r * 2.2, shade, 1.3, true)
			foreground.draw_circle(p, maxf(.8, r * .5), Color(spark.tint.lightened(.7), alpha), true, -1, true)
		else:
			# Short motion streak rather than a round dot.
			var tail: Vector2 = spark.velocity * .022
			foreground.draw_line(p, p - tail, shade, maxf(1.0, spark.size * .9), true)
			foreground.draw_circle(p, maxf(.7, spark.size * .55), Color(spark.tint.lightened(.6), alpha), true, -1, true)

func draw_effect(e: Dictionary) -> void:
	var color := tint(e.color)
	var at := Vector2(e.at) + board_shift()
	match e.kind:
		"flash":
			var t: float = e.age - e.delay
			if t < 0.0:
				return
			var k: float = clampf(t / .18, 0.0, 1.0)
			var frame_idx := clampi(int(k * 4.0), 0, 3)
			var pop_tex := Journal.texture(POP_IDS[frame_idx])
			if pop_tex != null:
				var pop_side := Grid.RADIUS * 2.35
				foreground.draw_texture_rect(pop_tex, Rect2(at - Vector2(pop_side * .5, pop_side * .5), Vector2(pop_side, pop_side)),
					false, Color(color.lightened(.18), 1.0 - k * .25))
			else:
				foreground.draw_circle(at, 5.0 + 9.0 * k, Color(1, 1, 1, (1.0 - k) * .34), true, -1, true)
				foreground.draw_circle(at, 3.0 + 5.0 * k, Color(1, 1, 0.95, (1.0 - k) * .95), true, -1, true)
		"ring":
			var t: float = e.age - e.delay
			if t < 0.0:
				return
			var k: float = clampf(t / maxf(.01, e.life - e.delay), 0.0, 1.0)
			var small: bool = e.variant > 0.5
			var radius: float = 5.0 + ease(k, .35) * 13.0 if small \
				else 8.0 + ease(k, .35) * (22.0 + 9.0 * e.tier)
			var alpha: float = (1.0 - k) * (1.0 - k) * (.92 if small else .85)
			var rim := color.darkened(.04) if small else color.lightened(.12)
			field_ring(at, radius, Color(rim, alpha), (2.4 if small else 2.8) - 1.2 * k)
		"wave":
			var t: float = e.age - e.delay
			if t < 0.0:
				return
			var k: float = clampf(t / .26, 0.0, 1.0)
			foreground.draw_circle(at, 10.0 + 52.0 * ease(k, .3), Color(color, (1.0 - k) * .22), true, -1, true)
			field_ring(at, 12.0 + 60.0 * ease(k, .3), Color(color.lightened(.4), (1.0 - k) * .5), 2.0)
		"drop":
			if e.gold:
				draw_coin(foreground, drop_position(e), 6, .95)
		"text":
			var t: float = e.age - e.delay
			if t < 0.0:
				return
			var life: float = e.life - e.delay
			var k: float = clampf(t / maxf(.01, life), 0.0, 1.0)
			var alpha: float = 1.0 - smoothstep(.55, 1.0, k)
			var rise: float = 0.0 if reduced else t * (18.0 if e.tier <= 1 else 24.0)
			# Reserve the label's own size so tier text never leaves the field,
			# then spend the remaining headroom on the rise. A label that starts
			# near the ceiling simply rises less instead of being clipped.
			var size := tier_px(e.tier)
			var width := width_of(e.text, size)
			var margin: float = width * .5 + 6.0
			var left := FIELD.position.x + 6.0 + margin
			var right := FIELD.end.x - 6.0 - margin
			if left > right:
				left = FIELD.get_center().x
				right = FIELD.get_center().x
			var roof: float = FIELD.position.y + 8.0 + size * 0.72
			var y := clampf(at.y, roof, 296.0)
			y -= rise * clampf((y - roof) / 30.0, 0.0, 1.0)
			var pos := Vector2(clampf(at.x, left, right), y)
			var pop: float = 1.0 if reduced else 1.0 + .16 * (1.0 - smoothstep(0.0, .16, t))
			draw_reward_text(e.text, pos, e.tier, alpha, pop)

func tier_px(text_tier: int) -> int:
	match text_tier:
		1: return 15
		2: return 19
		3: return 24
		4: return 29
	return 13

func field_ring(center: Vector2, radius: float, color: Color, thickness: float) -> void:
	var bounds := FIELD.grow(-2)
	if bounds.encloses(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)):
		foreground.draw_arc(center, radius, 0, TAU, 32, color, thickness, true)
		return
	var previous := center + Vector2(radius, 0)
	for i in range(1, 33):
		var next := center + Vector2.from_angle(TAU * i / 32.0) * radius
		if bounds.has_point(previous) and bounds.has_point(next):
			foreground.draw_line(previous, next, color, thickness, true)
		previous = next

func draw_reward_text(message: String, at: Vector2, text_tier: int, alpha: float, pop: float) -> void:
	if message.is_empty() or alpha <= 0.01:
		return
	var size := tier_px(text_tier)
	var fill := Color("3f5844")
	var line := 2
	var line_color := Color("fff6df")
	var shadow := 0
	match text_tier:
		1:
			fill = Color("a8621d")
			line = 3
			line_color = Color("fff3d4")
		2:
			fill = Color("f6b23c")
			line = 4
			line_color = Color("5c3510")
			shadow = 2
		3:
			fill = Color("fbc44a")
			line = 5
			line_color = Color("54300c")
			shadow = 3
		4:
			fill = Color("ffd76a")
			line = 6
			line_color = Color("4a2a08")
			shadow = 3
	var width := width_of(message, size)
	foreground.draw_set_transform(at, 0.0, Vector2(pop, pop))
	var pos := Vector2(-width * .5, 0)
	if shadow > 0:
		foreground.draw_string(font, pos + Vector2(0, shadow + 1), message, HORIZONTAL_ALIGNMENT_LEFT, -1,
			size, Color(0.16, 0.10, 0.05, alpha * .32))
	if line > 0:
		foreground.draw_string_outline(font, pos, message, HORIZONTAL_ALIGNMENT_LEFT, -1, size, line,
			Color(line_color, alpha * .92))
	if text_tier >= 2:
		foreground.draw_string(font, pos - Vector2(0, 1), message, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
			Color(fill.lightened(.35), alpha * .55))
	foreground.draw_string(font, pos, message, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(fill, alpha))
	if text_tier >= 3:
		# Drawn in local transformed space (origin is already at `at`!) — fixes off-screen star bug!
		for i in range(4):
			var side := -1.0 if i % 2 == 0 else 1.0
			var offset := Vector2(side * (width * .5 + 8 + i * 3), -6 - i * 4)
			var r: float = 3.2 - i * .35
			foreground.draw_line(offset - Vector2(r, 0), offset + Vector2(r, 0),
				Color(1, .96, .78, alpha * .92), 1.4, true)
			foreground.draw_line(offset - Vector2(0, r), offset + Vector2(0, r),
				Color(1, .96, .78, alpha * .92), 1.4, true)
	foreground.draw_set_transform(Vector2.ZERO)

func draw_coins() -> void:
	for coin in coins:
		if coin.life <= 0.0:
			continue
		var t: float = coin.age - coin.delay
		if t < 0.0:
			continue
		var k: float = clampf(t / maxf(.01, coin.life - coin.delay), 0.0, 1.0)
		var eased := ease(k, .55)
		var target := coin_home
		var control := Vector2((coin.from.x + target.x) * .5, minf(coin.from.y, target.y) - 46)
		var p: Vector2 = coin.from.lerp(control, eased).lerp(control.lerp(target, eased), eased)
		var fade := 1.0 - smoothstep(.82, 1.0, k)
		draw_coin(foreground, p, 8.0 - 2.0 * k, fade, 1.0)

# ---------------------------------------------------------------- 顶部信息条

## 顶栏：左侧名称与关卡，中间得分与预计金币，右侧留给窗口控制按钮。
## 三块各自有固定宽度，数值变长只收字号，不会挤到按钮。
func draw_header(a: Dictionary) -> void:
	var title_size := fit("田园泡泡龙", px(15), 96.0)
	copy(foreground, "田园泡泡龙", Vector2(14, 22), title_size, INK)
	var stage_text := "第 %d 关" % int(a.stage)
	copy(foreground, stage_text, Vector2(15, 37), fit(stage_text, px(11), 96.0), MUTED)

	var in_flight := 0
	for effect in effects:
		if effect.kind == "text" and effect.life > 0.0 and effect.age < effect.delay and effect.tier == 3:
			in_flight += int(effect.value)
	var score_text := "%d 分" % maxi(0, int(a.score) - in_flight)
	var score_size := fit(score_text, px(15), HEADER_WIDTH, 10)
	copy(foreground, score_text, Vector2(HEADER_CENTER, 20.5), score_size, INK, true)

	var purse_text := "预计 %s 金币" % CoinFormat.format(roundi(shown_reward))
	# While coins fly in, the purse itself reports the gain.
	if coin_flight > 0.0 and coin_delta > 0:
		purse_text = "预计 +%s" % CoinFormat.format(coin_delta)
	var purse_size := fit(purse_text, px(10), HEADER_WIDTH - 20.0, 8)
	var purse_width := width_of(purse_text, purse_size)
	var icon_x := HEADER_CENTER - (purse_width + 14.0) * .5 + 5.5
	var bump := 1.0 + .30 * sin(clampf(coin_pulse / .52, 0.0, 1.0) * PI)
	coin_home = Vector2(icon_x, 30.0)
	draw_coin(foreground, coin_home, 5.5 * bump, 1.0)
	copy(foreground, purse_text, Vector2(icon_x + 9.0, 33.5), purse_size, Kit.COIN_INK)
	var goal: int = Rules.COIN_GOALS[Rules.rank(a.bubble.credit)] \
		if Rules.rank(a.bubble.credit) < Rules.COIN_GOALS.size() else Rules.COIN_GOALS[-1]
	var progress := 1.0 if maxed() else clampf(float(a.bubble.credit) / goal, 0.0, 1.0)
	var bar_w := 146.0
	var bar_x := HEADER_CENTER - bar_w * .5
	var bar_y := 38.5
	foreground.draw_line(Vector2(bar_x, bar_y), Vector2(bar_x + bar_w, bar_y), Color("e5d5b7"), 2.2, true)
	if progress > 0.005:
		foreground.draw_line(Vector2(bar_x, bar_y), Vector2(bar_x + bar_w * progress, bar_y),
			Color("c98f2f") if maxed() else Color("bd8c38"), 2.2, true)

# ---------------------------------------------------------------- 底栏三区

func draw_hud() -> void:
	var a := activity
	draw_header(a)
	var warning: bool = a.misses >= Rules.MISSES_TO_PRESS - 1
	if not use_v2_balls():
		var line_tint := Color("b3705a") if warning else Color("a9915f")
		if end_age >= 0.0 and end_age < .6:
			line_tint = ALERT.lerp(Color("a9915f"), smoothstep(.1, .6, end_age))
		foreground.draw_dashed_line(Vector2(FIELD.position.x + 5, danger_y()),
			Vector2(FIELD.end.x - 5, danger_y()), line_tint, 1.2, 6.0, true, true)
	draw_gauges(a, warning)
	draw_slot(a)
	draw_plate(a)
	draw_coins()
	if big_notice() and not a.paused:
		draw_banner()
	if a.paused and not a.ended:
		draw_pause(a)

func draw_pause(a: Dictionary) -> void:
	foreground.draw_rect(FIELD, Color(Color("241c13"), .42))
	var card := Rect2(120, 142, 240, 92)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fff8e9")
	style.border_color = Color("b59066")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	foreground.draw_style_box(style, card)
	copy(foreground, "暂停", Vector2(240, 174), px(20), INK, true)
	copy(foreground, "按 P 或点击暂停键继续", Vector2(240, 198), px(11), MUTED, true)
	copy(foreground, "第 %d 关 · %s" % [int(a.stage), Rules.Levels.level_name(Rules.Levels.config_for(int(a.stage), int(a.world_seed)))],
		Vector2(240, 220), px(11), Color("6f8f4f"), true)

## 下压与能量：下压是离散木块，能量是连续进度条，两者形状与配色都不同。
func draw_gauges(a: Dictionary, warning: bool) -> void:
	var tray := Cabinet.GAUGE_PANEL
	var left := tray.position.x + 10.0
	var row_a := tray.position.y + 22.0
	var row_b := tray.position.y + 53.0
	copy(foreground, "下压", Vector2(left, row_a), fit("下压", px(11), 26.0), MUTED)
	var pip_x := left + 30.0
	var has_v2_gauge := Journal.texture("scene/bubble/bub_gauge_panel") != null
	var bead_on := Journal.texture("scene/bubble/bub_bead_on")
	var bead_warn := Journal.texture("scene/bubble/bub_bead_warn")
	for i in range(Rules.MISSES_TO_PRESS):
		var pip := Rect2(pip_x + i * 19.0, row_a - 10.0, 15.0, 11.0)
		if not has_v2_gauge:
			panel_draw(pip, 3, Color("d8c8a6"), Color("bfa980"))
		if i < a.misses:
			var bead := bead_warn if warning else bead_on
			if bead != null:
				foreground.draw_texture_rect(bead, Rect2(pip.position - Vector2(2, 2), Vector2(19, 16)), false)
			else:
				panel_draw(pip, 3, Color("c96a48") if warning else Color("86a05c"), Color("9c4a2e") if warning else Color("5f7a3c"))
				foreground.draw_line(pip.position + Vector2(3, 2.0), Vector2(pip.end.x - 3, pip.position.y + 2.0),
					Color(1, 1, 1, .35), 1.0, true)
	if press_alert > 0.0:
		# One short highlight as the next miss would press, never a long flash.
		var k: float = press_alert / .55
		foreground.draw_rect(Rect2(pip_x - 2.0, row_a - 12.0, 99.0, 15.0), Color(1, .93, .74, .45 * k))
	var left_text := "剩 %d 次" % maxi(0, Rules.MISSES_TO_PRESS - int(a.misses))
	copy(foreground, left_text, Vector2(pip_x + 97.0, row_a), fit(left_text, px(10), 40.0, 8),
		Color("a9522e") if warning else MUTED)

	copy(foreground, "能量", Vector2(left, row_b), fit("能量", px(11), 26.0), MUTED)
	var track := Rect2(pip_x, row_b - 10.0, 93.0, 11.0)
	if not has_v2_gauge:
		panel_draw(track, 5, Color("d8c8a6"), Color("bfa980"))
	var grow: float = 1.0 if reduced or energy_glow <= 0.0 else ease(1.0 - energy_glow / .45, .45)
	var to_ratio := clampf(a.bubble.energy / float(Rules.ENERGY_TARGET), 0.0, 1.0)
	var from_ratio := clampf(energy_from / float(Rules.ENERGY_TARGET), 0.0, to_ratio)
	var filled: float = (track.size.x - 4.0) * lerpf(from_ratio, to_ratio, grow)
	if filled > 1.0:
		var ready_now: bool = a.bubble.energy >= Rules.ENERGY_TARGET
		var fill_id := "scene/bubble/bub_energy_fill_ready" if ready_now else "scene/bubble/bub_energy_fill"
		var fill_style := Journal.style(fill_id)
		var fill_rect := Rect2(track.position + Vector2(2, 2), Vector2(filled, track.size.y - 4.0))
		if fill_style != null and filled >= 8.0:
			foreground.draw_style_box(fill_style, fill_rect)
		elif Journal.texture(fill_id) != null:
			foreground.draw_texture_rect(Journal.texture(fill_id), fill_rect, false)
		else:
			panel_draw(fill_rect, 4, Color("a877c0") if ready_now else Color("9a79ab"), Color("7d4d95"))
			foreground.draw_line(track.position + Vector2(4, 4.0), Vector2(track.position.x + 2.0 + filled - 2.0, track.position.y + 4.0),
				Color(1, 1, 1, .35), 1.0, true)
	if energy_glow > 0.0 and filled > (track.size.x - 4.0) * from_ratio:
		foreground.draw_rect(Rect2(track.position.x + 2.0 + (track.size.x - 4.0) * from_ratio, track.position.y + 2.0,
			minf(filled - (track.size.x - 4.0) * from_ratio, 24.0), track.size.y - 4.0),
			Color(1, .96, .86, .62 * energy_glow / .45))
	for i in range(1, Rules.ENERGY_TARGET):
		var x := track.position.x + 2.0 + (track.size.x - 4.0) * i / Rules.ENERGY_TARGET
		foreground.draw_line(Vector2(x, track.position.y + 2.0), Vector2(x, track.end.y - 2.0),
			Color("f6ecd6", .75), 1.0, true)
	var lamp := Vector2(pip_x + 103.0, row_b - 5.0)
	var lamp_on := Journal.texture("scene/bubble/bub_lamp_on")
	var lamp_off := Journal.texture("scene/bubble/bub_lamp_off")
	var special_ready: bool = a.bubble.energy >= Rules.ENERGY_TARGET or int(a.color) >= Rules.BOMB or int(a.next) >= Rules.BOMB
	if special_ready:
		var beat: float = 1.0 if reduced else 1.0 + .16 * sin(clock * 6.0 if ready_pulse <= 0.0 else minf(1.0, ready_pulse / .8) * PI)
		if lamp_on != null:
			var side := 16.0 * beat
			foreground.draw_texture_rect(lamp_on, Rect2(lamp - Vector2(side * .5, side * .5), Vector2(side, side)), false)
		else:
			foreground.draw_circle(lamp, 4.2 * beat, Color("7d4d95"), true, -1, true)
			foreground.draw_circle(lamp - Vector2(1.0, 1.2), 2.2 * beat, Color("d9b8ec"), true, -1, true)
		copy(foreground, "就绪", Vector2(lamp.x + 8.0, row_b), fit("就绪", px(10), 28.0, 8), Color("7d4d95"))
		if ready_pulse > 0.0:
			foreground.draw_arc(lamp, 7.0 + 5.0 * (1.0 - ready_pulse / .8),
				0, TAU, 18, Color(1, 1, 1, .55 * ready_pulse / .8), 1.4, true)
	else:
		if lamp_off != null:
			foreground.draw_texture_rect(lamp_off, Rect2(lamp - Vector2(8, 8), Vector2(16, 16)), false)
		else:
			foreground.draw_circle(lamp, 4.2, Color("cdbb98"), true, -1, true)
			foreground.draw_circle(lamp - Vector2(1.0, 1.2), 2.2, Color("e6d9bb"), true, -1, true)

func panel_draw(rect: Rect2, radius: int, fill: Color, border: Color) -> void:
	panel(foreground, rect, fill, border, radius)

## 储珠槽：杯里是下一颗，右侧是「下一颗」与换色提示。
func draw_slot(a: Dictionary) -> void:
	var tray := Cabinet.SLOT_PANEL
	var text_x := tray.position.x + 58.0
	copy(foreground, "下一颗", Vector2(text_x, tray.position.y + 28.0), fit("下一颗", px(12), 80.0), INK)
	var hint := "点击 / X 换色"
	var hint_size := fit(hint, px(10), 82.0, 8)
	copy(foreground, hint, Vector2(text_x, tray.position.y + 48.0), hint_size,
		Color("8a6a33") if hover_next else MUTED)
	if hover_next:
		foreground.draw_line(Vector2(text_x, tray.position.y + 51.0),
			Vector2(text_x + width_of(hint, hint_size), tray.position.y + 51.0), Color("c99a52", .7), 1.0)
	if not Rules.can_play(a):
		foreground.draw_arc(NEXT, Cabinet.SLOT_CUP_RADIUS + .5, 0, TAU, 32, Color(INK, .10), 1.2, true)

## 状态铭牌：常驻文字只出现在这里，不压台面、不压警戒线。
func plate_text() -> String:
	if activity.is_empty() or activity.ended or activity.stage_wait > 0.0:
		return ""
	if activity.bubble.press > Rules.PRESS_TIME or (notice_kind == "warn" and banner_time > 0.0):
		return "即将下压"
	if notice_kind == "ready" and banner_time > 0.0:
		return "炸弹就绪" if banner.contains("炸弹") else "彩虹就绪"
	if activity.ready_for > 0.0:
		return "准备发射"
	if not activity.shot.is_empty():
		return "飞行中"
	if Rules.can_play(activity):
		return "左键发射"
	return ""

func draw_plate(a: Dictionary) -> void:
	var message := plate_text()
	if message.is_empty():
		return
	var rect := Cabinet.PLATE
	var warn: bool = message == "即将下压"
	var ready: bool = message.ends_with("就绪")
	var ink := MUTED
	var plate_id := "scene/bubble/bub_plate_warn" if warn else ("scene/bubble/bub_plate_ready" if ready else "scene/bubble/bub_plate")
	var plate_style := Journal.style(plate_id)
	if warn:
		ink = Color("a9522e")
	elif ready:
		ink = Color("7d4d95")
	if plate_style != null:
		foreground.draw_style_box(plate_style, Rect2(rect.position.x - 2.0, rect.position.y - 1.0, rect.size.x + 4.0, rect.size.y + 4.0))
	elif warn:
		panel_draw(rect.grow(-1.0), 4, Color("f7d8c6"), Color("b56b48"))
	elif ready:
		panel_draw(rect.grow(-1.0), 4, Color("efe0f4"), Color("a877c0"))
	var size := fit(message, px(10), rect.size.x - 20.0, 8)
	copy(foreground, message, Vector2(rect.get_center().x, rect.position.y + 12.0), size, ink, true)

## 清场、换关这类短时大标题仍然压在台面中央，出现完就消失。
## 失败提示由 draw_end_fx 自己负责，这里不重复。
func big_notice() -> bool:
	if activity.is_empty() or activity.ended:
		return false
	return activity.stage_wait > 0.0 or notice_kind == "clear" or notice_kind == "stage" or (notice_kind == "warn" and banner_time > 0.0)

func banner_text() -> String:
	if activity.stage_wait > 0.0:
		return "清场！下一关"
	return banner

func draw_banner() -> void:
	var message := banner_text()
	if message.is_empty():
		return
	var base_px := 20 if notice_kind == "warn" else (21 if message.length() > 8 else 23)
	var size := fit(message, px(base_px), 368.0, 12)
	var alpha := 1.0
	if notice_kind != "clear":
		alpha = clampf(banner_time / .22, 0.0, 1.0)
	var width := width_of(message, size)
	var outline_col := Color("6e2216", alpha * .86) if notice_kind == "warn" else Color("33261a", alpha * .78)
	var text_col := Color("ffe2cc", alpha) if notice_kind == "warn" else Color("fff6dd", alpha)
	foreground.draw_string_outline(font, Vector2(240 - width * .5, 182), message,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, outline_col)
	foreground.draw_string(font, Vector2(240 - width * .5, 182), message,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, text_col)
	if notice_kind == "stage" and int(activity.bubble.get("new_best", 0)) == int(activity.stage):
		# A short static spark line: no loop, no extra card, no payout.
		var sparkle := Color(1.0, .94, .70, alpha * .9)
		for i in range(2):
			var side := -1.0 if i == 0 else 1.0
			var at := Vector2(240 + side * (width * .5 + 16), 182 - size * .6)
			foreground.draw_line(at - Vector2(5, 0), at + Vector2(5, 0), sparkle, 1.2, true)
			foreground.draw_line(at - Vector2(0, 5), at + Vector2(0, 5), sparkle, 1.2, true)
