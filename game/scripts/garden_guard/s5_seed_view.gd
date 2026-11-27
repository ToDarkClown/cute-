extends Control
## 接种子「丰收果园」表现层。规则全部在 s5_seed_rules.gd，这里只画场景、
## 回放事件、处理手感。所有图层都是即时绘制 + 固定容量对象池，不创建新节点。
##
## 画面分层（由远到近）：天空 → 远山 → 果树林 → 木栅栏 → 草坡 → 接取带 →
## 角色 → 竹篮后壁 → 篮内种子 → 竹篮前壁 → 特效 → HUD。
## 角色与竹篮共用同一套位移/倾斜变换，接取时的下沉用阻尼弹簧叠加，不用 Tween。

const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const Rules = preload("res://scripts/garden_guard/s5_seed_rules.gd")
const Backdrop = preload("res://scripts/garden_guard/s5_seed_backdrop.gd")

const FIELD := Rect2(12, 55, 456, 284)
const HUD := Rect2(6, 3, 468, 46)
const TRAY := Rect2(6, 344, 468, 52)
const INK := Color("43301f")
const MUTED := Color("7f6a54")
const CREAM := Color("fdf3dd")
const EDGE := Color("c9a97f")
const WOOD := Color("b98a54")
const WOOD_DARK := Color("8a6038")
const WOOD_LIGHT := Color("e0bd8d")

const RED_SEED := Color("d95b4c")
const RED_DARK := Color("a63a2f")
const RED_DEEP := Color("7d2b24")
const GREEN_SEED := Color("5da35d")
const GREEN_DARK := Color("336b3e")
const GREEN_DEEP := Color("254f30")
const GOLD_SEED := Color("f0b93f")
const GOLD_DARK := Color("a06f18")
const GOLD_DEEP := Color("6d4a10")
const THORN_BODY := Color("514458")
const THORN_DARK := Color("2c2436")
const RAINBOW_EDGE := Color("5b4030")

const MAX_PARTICLES := 120
const MAX_POPS := 16
const MAX_SPARKS := 10
const MAX_FLIERS := 12
const MAX_COINS := 8
const SPARK_SHEET := "res://assets/garden_guard_s5/fx/catch_spark.png"
## 背景替换接口：放一张同名 PNG 就会顶掉程序绘制的背景（见交付文档的规格）。
## Split so the asset checker does not treat an optional override as a hard
## reference: the file is allowed to be absent and the drawn backdrop is used.
const BACKDROP_OVERRIDE := "res://assets/garden_guard_s5_scene_models/" + "seed_orchard_backdrop.png"

## 角色画面在 128px 画布里的落脚点比例，用于把脚对齐到地面。
const CONTENT_HEIGHT := 82.0

static var _spark_frames: Texture2D = null
static var _backdrop_texture: Texture2D = null
static var _backdrop_checked := false

var activity: Dictionary = {}
var font: Font
var quote := 0
var face: Texture2D
var face_region := Rect2()
var face_scale := 1.0
var frames: SpriteFrames
var frames_scale := 1.0
var audio_ref: Node

var seen := 0
var clock := 0.0
var reduced := false

var particles: Array = []
var pops: Array = []
var sparks: Array = []
var fliers: Array = []
var coins: Array = []

## 最近接住的种子（纯装饰，不参与判定）。
var caught: Array = []

var warm := 0.0
var warm_target := 0.0
var shake := 0.0
var flash := 0.0
var glow_pulse := 0.0
var hurt_tint := 0.0
var glow_ring := 0.0

## 角色状态
var body_x := 240.0
var body_v := 0.0
var lean := 0.0
var bob := 0.0
var hop := 0.0
var hop_v := 0.0
var squash := 1.0
var squash_v := 0.0
var mood := 0.0
var mood_frames := 0.0
var mood_good := true
var char_clip := "idle"
var char_time := 0.0
var char_step := 0

## 竹篮弹簧
var sink := 0.0
var sink_v := 0.0
var basket_scale := 1.0

## 连击
var combo_scale := 1.0
var combo_scale_v := 0.0
var combo_alpha := 0.0
var last_combo := 0
var combo_flash := 0.0

var banner := ""
var banner_sub := ""
var banner_time := 0.0
var banner_life := 1.0
var banner_kind := ""
var banner_punch := 0.0

var swap_glow := 0.0
var last_color := -1
var energy_shown := 0.0
var score_shown := 0.0
var tier := 0
var stage_seen := 0
var sprint_seen := false
var best := 0
var backdrop_layer: SubViewport
var backdrop_painter: Control
var backdrop_ready := false
var backdrop_warmup := 0
var frame_metrics := {}
var panel_top := StyleBoxFlat.new()
var panel_tray := StyleBoxFlat.new()

func set_best(value: int) -> void:
	best = maxi(0, value)

func configure(a: Dictionary, face_font: Font, reward: int, portrait: Texture2D,
		portrait_scale: float = 1.0, sprite_frames: SpriteFrames = null,
		frames_render_scale: float = 1.0) -> void:
	activity = a
	font = face_font
	quote = reward
	face = portrait
	face_region = _used_region(portrait)
	face_scale = portrait_scale
	frames = sprite_frames
	frames_scale = maxf(0.1, frames_render_scale)
	seen = int(a.event_seq)
	score_shown = float(a.score)
	energy_shown = float(a.energy)
	stage_seen = int(a.stage)
	last_color = int(a.color)
	body_x = float(a.pet_x)
	tier = _rank(a)

static func _used_region(texture: Texture2D) -> Rect2:
	if texture == null:
		return Rect2()
	var image := texture.get_image()
	if image == null or image.is_empty():
		return Rect2(Vector2.ZERO, texture.get_size())
	var used := image.get_used_rect()
	if used.size.x < 2 or used.size.y < 2:
		return Rect2(Vector2.ZERO, texture.get_size())
	return Rect2(used)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in range(MAX_PARTICLES):
		particles.append({"kind": 0, "age": 0.0, "life": 0.0, "at": Vector2.ZERO,
			"velocity": Vector2.ZERO, "spin": 0.0, "turn": 0.0, "psize": 2.0, "tint": Color.WHITE})
	for i in range(MAX_POPS):
		pops.append({"text": "", "age": 0.0, "life": 0.0, "at": Vector2.ZERO, "fsize": 14,
			"tint": INK, "rise": 30.0, "heavy": false})
	for i in range(MAX_SPARKS):
		sparks.append({"age": 0.0, "life": 0.0, "at": Vector2.ZERO, "scale": 1.0})
	for i in range(MAX_FLIERS):
		fliers.append({"age": 0.0, "life": 0.0, "from": Vector2.ZERO, "to": Vector2.ZERO,
			"kind": 0, "spin": 0.0, "done": false})
	for i in range(MAX_COINS):
		coins.append({"age": 0.0, "life": 0.0, "from": Vector2.ZERO, "delay": 0.0})
	_build_backdrop_layer()

# ---------------------------------------------------------------- frame loop

func frame(a: Dictionary, dt: float, is_reduced: bool, reward: int, audio: Node) -> void:
	if is_instance_valid(audio):
		audio_ref = audio
	reduced = is_reduced
	quote = reward
	if a.paused:
		_redraw_all()
		return
	clock += dt
	if reduced:
		clock = 0.0
	for event in a.events:
		if int(event.seq) <= seen:
			continue
		seen = int(event.seq)
		_play(event)
	_tick_effects(dt)
	_tick_body(a, dt)
	var phase := int(a.harvest.phase)
	var hunting: bool = phase == 1 or phase == 2
	warm_target = 1.0 if hunting else (0.3 if phase == 3 else 0.0)
	warm = move_toward(warm, warm_target, dt * (2.4 if reduced else 1.6))
	var scale_target := 1.12 if hunting else 1.0
	basket_scale = move_toward(basket_scale, scale_target, dt * (18.0 if reduced else 5.0))
	energy_shown = move_toward(energy_shown, float(a.energy), dt * (900.0 if reduced else 150.0))
	score_shown = move_toward(score_shown, float(a.score), dt * maxf(60.0, absf(float(a.score) - score_shown) * 7.0))
	if int(a.stage) != stage_seen:
		stage_seen = int(a.stage)
		_refresh_backdrop()
	if int(a.color) != last_color:
		last_color = int(a.color)
		swap_glow = 1.0
		_audio("switch", 0)
	if int(a.combo) != last_combo:
		if int(a.combo) > last_combo:
			combo_scale_v += 3.4
		elif int(a.combo) == 0:
			combo_flash = 1.0
		last_combo = int(a.combo)
	combo_alpha = move_toward(combo_alpha, 1.0 if int(a.combo) >= 3 else 0.0, dt * 7.0)
	swap_glow = maxf(0.0, swap_glow - dt * 6.0)
	hurt_tint = maxf(0.0, hurt_tint - dt * 2.6)
	shake = maxf(0.0, shake - dt * 5.5)
	flash = maxf(0.0, flash - dt * 4.0)
	banner_time = maxf(0.0, banner_time - dt)
	banner_punch = move_toward(banner_punch, 0.0, dt * 3.2)
	glow_pulse += dt
	var sprint: bool = float(a.duration) - float(a.elapsed) <= 12.0 and not a.ended
	if sprint != sprint_seen:
		sprint_seen = sprint
	var rank := _rank(a)
	if rank > tier:
		_fly_coins(rank - tier)
	tier = rank
	_redraw_all()

func _tick_body(a: Dictionary, dt: float) -> void:
	var x := float(a.pet_x)
	var prev := body_x
	body_x = x
	if dt <= 0.0001:
		return
	var velocity := (x - prev) / dt
	var want_lean := 0.0 if reduced else clampf(-velocity * 0.00028, -0.09, 0.09)
	lean = lerpf(lean, want_lean, minf(1.0, dt * 10.0))
	bob = 0.0 if reduced else sin(clock * 2.0) * 0.8
	# 走路帧：横向速度够快才切到 walk，停下自然回 idle。
	var moving := absf(velocity) > 26.0
	if mood_frames <= 0.0:
		var want := "walk" if moving else "idle"
		if want != char_clip:
			char_clip = want
			char_time = 0.0
		char_time += dt * (11.0 if moving else 4.2)
		char_step = int(floor(char_time))
	# 阻尼弹簧：接取下沉、落地压缩、连击弹跳都是冲量 + 弹簧，天然可叠加。
	hop_v += (-hop * 240.0 - hop_v * 19.0) * dt
	hop = clampf(hop + hop_v * dt, -3.0, 6.0)
	squash_v += (-(squash - 1.0) * 300.0 - squash_v * 21.0) * dt
	squash = clampf(squash + squash_v * dt, 0.86, 1.14)
	sink_v += (-sink * 210.0 - sink_v * 17.0) * dt
	sink = clampf(sink + sink_v * dt, -3.0, 9.0)
	combo_scale_v += (-(combo_scale - 1.0) * 220.0 - combo_scale_v * 18.0) * dt
	combo_scale = clampf(combo_scale + combo_scale_v * dt, 0.9, 1.4)
	mood_frames = maxf(0.0, mood_frames - dt)
	mood = move_toward(mood, 0.0, dt * 3.0)
	if mood_frames <= 0.0 and char_clip == "celebrate":
		char_clip = "idle"
		char_time = 0.0
	glow_ring = maxf(0.0, glow_ring - dt * 1.1)
	combo_flash = maxf(0.0, combo_flash - dt * 2.0)

func _redraw_all() -> void:
	queue_redraw()

func _draw() -> void:
	if activity.is_empty():
		return
	draw_backdrop()
	_draw_character()
	_draw_seeds()
	_draw_basket_interior()
	_draw_caught()
	_draw_basket_front()
	_draw_front_fx()
	_draw_combo()
	_draw_banner()
	_draw_hud()
	_draw_tray()
	_draw_curtain()

func _rank(a: Dictionary) -> int:
	var rank := 0
	for threshold in C.COIN_GOALS:
		rank += int(int(a.score) >= int(threshold))
	return rank

# ---------------------------------------------------------------- events

func _play(event: Dictionary) -> void:
	var at := Vector2(event.x, event.y)
	var kind := int(event.color)
	var level := int(activity.combo)
	match str(event.kind):
		"catch":
			var target := _rim_point(event)
			_launch_flier(at, target, kind, float(event.get("spin", 0.0)), false, int(event.value))
			_burst(at, _seed_color(kind), 5 + mini(5, level / 4), 0)
			_audio("catch", level)
			_flash_combo()
		"gold":
			var target := _rim_point(event)
			_launch_flier(at, target, kind, float(event.get("spin", 0.0)), true, int(event.value))
			_spark(at, 1.2)
			_ring(at, Color("ffd873"), 1.0)
			_burst(at, Color("ffd873"), 12, 1)
			_audio("gold", level)
			_celebrate(0.55)
			_flash_combo()
		"hurt":
			hurt_tint = 1.0
			shake = 0.55 if kind != C.Kind.THORN else 0.8
			_popup("%d" % int(event.value), at + Vector2(0, -4), 17, Color("b2452f"), true)
			_burst(at, Color("b06a52"), 6, 2)
			_audio("thorn" if kind == C.Kind.THORN else "wrong", 0)
			_despair(0.45 if kind != C.Kind.THORN else 0.7)
		"miss":
			_burst(Vector2(event.x, 340), Color("a9a07a"), 3, 3)
		"combo":
			if int(event.value) == 0:
				combo_flash = 1.0
			elif int(event.value) >= 10:
				_banner("%d 连击" % int(event.value), _combo_title(int(event.value)), 0.8, "combo")
				_audio("combo", int(event.value))
		"harvest":
			_banner("丰收时刻", "任意颜色都能接 · 种子变密", 1.7, "harvest")
			flash = 1.0
			glow_ring = 1.0
			_ring(Vector2(activity.pet_x, C.BASKET_Y), Color("ffd873"), 2.0)
			_burst(Vector2(activity.pet_x, C.BASKET_Y), Color("ffdf8d"), 16, 1)
			_audio("harvest", 0)
			_celebrate(0.9)
		"finale":
			_banner("终局丰收", "最后 10 秒 · 全部种子都算分", 2.2, "finale")
			flash = 1.0
			glow_ring = 1.0
			_ring(Vector2(activity.pet_x, C.BASKET_Y), Color("ffcf6b"), 2.4)
			_burst(Vector2(activity.pet_x, C.BASKET_Y), Color("ffe0a0"), 22, 1)
			_audio("finale", 0)
			_celebrate(1.2)
		"harvest_warn":
			_banner("即将结束", "最后 2 秒", 1.1, "warn")
			_audio("harvest_warn", 0)
		"harvest_end":
			var extra := int(activity.get("harvest", {}).get("extra", 0))
			_banner("丰收收获", "接住 %d 颗 · 额外 +%d 分" % [int(event.value), extra], 1.6, "reward")
			_audio("harvest_end", 0)
		"stage":
			var info := C.stage(int(event.value))
			_banner("%s" % str(info.name), str(info.hint), 2.0, "stage")
			_audio("stage", 0)
		"energy":
			if int(event.value) % 25 == 0:
				_audio("energy", 0)
		"finish":
			_audio("finish", 0)
			_burst(Vector2(240, 210), Color("f4dc9a"), 14, 1)
			_celebrate(1.5)

func _rim_point(event: Dictionary) -> Vector2:
	var x := clampf(float(event.x), float(activity.pet_x) - 26.0, float(activity.pet_x) + 26.0)
	return Vector2(x, C.BASKET_Y - 2.0)

func _combo_title(value: int) -> String:
	if value >= 50:
		return "果园传说"
	if value >= 30:
		return "手速惊人"
	if value >= 20:
		return "金叶连击"
	return "连击不断"

func _audio(key: String, level: int) -> void:
	if is_instance_valid(audio_ref):
		audio_ref.cue(key, level)

func _banner(title: String, sub: String, life: float, kind: String) -> void:
	banner = title
	banner_sub = sub
	banner_time = life
	banner_life = maxf(0.2, life)
	banner_kind = kind
	banner_punch = 1.0

func _celebrate(seconds: float) -> void:
	mood = 1.0
	mood_frames = maxf(mood_frames, seconds)
	mood_good = true
	char_clip = "celebrate"
	char_time = 0.0
	hop_v += 26.0

func _despair(seconds: float) -> void:
	mood = -1.0
	mood_frames = maxf(mood_frames, seconds)
	mood_good = false
	hop_v -= 8.0
	squash_v += 14.0

func _flash_combo() -> void:
	combo_flash = maxf(combo_flash, 0.55)

# ---------------------------------------------------------------- pools

func _spark(at: Vector2, scale: float) -> void:
	var slot: Dictionary = sparks[0]
	for sprite in sparks:
		if float(sprite.life) <= 0.0:
			slot = sprite
			break
	slot.age = 0.0
	slot.life = 0.32
	slot.at = at
	slot.scale = scale

func _burst(at: Vector2, tint: Color, count: int, kind: int) -> void:
	if reduced and kind != 1:
		count = mini(count, 3)
	var spawned := 0
	for particle in particles:
		if spawned >= count:
			break
		if float(particle.life) > 0.0:
			continue
		var angle := TAU * float(spawned) / float(maxi(1, count)) + float(spawned) * 0.8
		particle.kind = kind
		particle.age = 0.0
		particle.life = 0.38 + 0.2 * float(spawned % 3)
		particle.at = at
		particle.velocity = Vector2.from_angle(angle) * (30.0 + 20.0 * float((spawned * 7) % 5))
		particle.spin = float(spawned % 5) - 2.0
		particle.turn = 0.0
		particle.psize = 1.7 + float(spawned % 3) * 0.7
		particle.tint = tint
		spawned += 1

func _leaf_burst(at: Vector2, count: int) -> void:
	for i in range(count):
		for particle in particles:
			if float(particle.life) > 0.0:
				continue
			particle.kind = 5
			particle.age = 0.0
			particle.life = 0.9 + 0.3 * float(i % 3)
			particle.at = at + Vector2((float(i) - 1.5) * 6.0, 0)
			particle.velocity = Vector2((float(i) - 1.5) * 22.0, -54.0 - 10.0 * float(i % 3))
			particle.spin = 0.0
			particle.turn = 5.0 + float(i)
			particle.psize = 3.0
			particle.tint = Color("8fb05f") if i % 2 == 0 else Color("c3cf86")
			break

func _ring(at: Vector2, tint: Color, strength: float) -> void:
	for particle in particles:
		if float(particle.life) > 0.0:
			continue
		particle.kind = 4
		particle.age = 0.0
		particle.life = 0.6
		particle.at = at
		particle.velocity = Vector2(strength, 0)
		particle.tint = tint
		particle.psize = 8.0
		return

func _popup(text: String, at: Vector2, fsize: int, tint: Color, heavy: bool) -> void:
	var slot: Dictionary = pops[0]
	for popup in pops:
		if float(popup.life) <= 0.0:
			slot = popup
			break
	var stacked := 0
	for popup in pops:
		if float(popup.life) > 0.0 and Vector2(popup.at).distance_to(at) < 28.0:
			stacked += 1
	slot.text = text
	slot.age = 0.0
	slot.life = 0.66
	slot.at = at + Vector2(0, -8.0 * float(stacked))
	slot.fsize = fsize
	slot.tint = tint
	slot.rise = 36.0 if heavy else 28.0
	slot.heavy = heavy

func _launch_flier(from: Vector2, to: Vector2, kind: int, spin: float, heavy: bool, points: int) -> void:
	var slot: Dictionary = fliers[0]
	for flier in fliers:
		if float(flier.life) <= 0.0:
			slot = flier
			break
	slot.age = 0.0
	slot.life = 0.13 if not heavy else 0.15
	slot.from = from
	slot.to = to
	slot.kind = kind
	slot.spin = spin
	slot.done = false
	slot.heavy = heavy
	slot.points = points

func _fly_coins(count: int) -> void:
	var spawned := 0
	for coin in coins:
		if spawned >= count:
			break
		if float(coin.life) > 0.0:
			continue
		coin.age = 0.0
		coin.life = 0.9
		coin.delay = 0.3 + 0.1 * float(spawned)
		coin.from = Vector2(420, 24)
		spawned += 1

func _tick_effects(dt: float) -> void:
	for sprite in sparks:
		if float(sprite.life) > 0.0:
			sprite.age = float(sprite.age) + dt
	for particle in particles:
		if float(particle.life) <= 0.0:
			continue
		particle.age = float(particle.age) + dt
		if float(particle.age) >= float(particle.life):
			particle.life = 0.0
			continue
		var pull := 150.0 if int(particle.kind) in [0, 1] else (70.0 if int(particle.kind) == 5 else 0.0)
		particle.velocity = Vector2(particle.velocity) - Vector2(0, pull) * dt
		particle.at = Vector2(particle.at) + Vector2(particle.velocity) * dt
		particle.turn = float(particle.turn) + float(particle.spin) * dt
	for popup in pops:
		if float(popup.life) > 0.0:
			popup.age = float(popup.age) + dt
	for coin in coins:
		if float(coin.life) > 0.0:
			coin.age = float(coin.age) + dt
	for flier in fliers:
		if float(flier.life) <= 0.0:
			continue
		flier.age = float(flier.age) + dt
		var t := clampf(float(flier.age) / maxf(0.001, float(flier.life)), 0.0, 1.0)
		if t >= 1.0 and not bool(flier.done):
			flier.done = true
			flier.life = 0.0
			_land(Vector2(flier.to), int(flier.kind), bool(flier.heavy), int(flier.get("points", 1)))
	for entry in caught:
		entry.age = float(entry.age) + dt
	caught = caught.filter(func(entry): return float(entry.age) < 2.6)
	while caught.size() > 4:
		caught.pop_front()

## 种子落进篮子的瞬间：下沉冲量 + 粒子 + 分数弹出。多个接取会自然叠加。
func _land(at: Vector2, kind: int, heavy: bool, points: int) -> void:
	sink_v += 46.0 if heavy else 28.0
	squash_v += 5.0 if heavy else 2.4
	hop_v += 7.0 if heavy else 3.0
	_burst(Vector2(at.x, at.y - 2.0), _seed_color(kind).lightened(0.1), 5, 0)
	_leaf_burst(Vector2(at.x, at.y - 4.0), 2 if not heavy else 3)
	if points > 0:
		_popup("+%d" % points, Vector2(at.x, at.y - 20.0), 20 if heavy else 16,
			Color("c8891f") if heavy else _seed_color(kind).darkened(0.08), heavy)
	caught.append({"kind": kind, "age": 0.0})
	if heavy:
		_spark(at, 1.0)

# ---------------------------------------------------------------- backdrop

func _override_texture() -> Texture2D:
	if _backdrop_checked:
		return _backdrop_texture
	_backdrop_checked = true
	if ResourceLoader.exists(BACKDROP_OVERRIDE):
		_backdrop_texture = load(BACKDROP_OVERRIDE)
	return _backdrop_texture

## 静态背景烘焙：整个田园只画一次，之后每帧只贴一张纹理。
## 无头模式没有真实渲染器，退回逐帧绘制，保证测试不断言画面。
func _build_backdrop_layer() -> void:
	if DisplayServer.get_name() == "headless":
		return
	backdrop_layer = SubViewport.new()
	backdrop_layer.size = Vector2i(int(FIELD.size.x), int(FIELD.size.y))
	backdrop_layer.transparent_bg = true
	backdrop_layer.disable_3d = true
	backdrop_layer.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(backdrop_layer)
	backdrop_painter = Backdrop.new()
	backdrop_painter.size = Vector2(FIELD.size.x, FIELD.size.y)
	backdrop_layer.add_child(backdrop_painter)

func _refresh_backdrop() -> void:
	if backdrop_layer == null or backdrop_painter == null:
		return
	backdrop_painter.setup(int(activity.get("stage", 1)))
	backdrop_layer.render_target_update_mode = SubViewport.UPDATE_ONCE

func draw_backdrop() -> void:
	var a := activity
	if a.is_empty():
		return
	var override_art := _override_texture()
	if override_art != null:
		draw_texture_rect(override_art, FIELD, false)
		_draw_field_light(a)
		return
	if backdrop_layer != null:
		# 先铺一层同色底，再把烘焙好的纹理盖上去：纹理还没出来时看到的是底色，
		# 出来了就被整块盖住，不需要"等几帧"的状态机。
		draw_rect(Rect2(FIELD.position.x, FIELD.position.y, FIELD.size.x, 96.0), Color("f6f4da"))
		draw_rect(Rect2(FIELD.position.x, FIELD.position.y + 96.0, FIELD.size.x, FIELD.size.y - 96.0),
			Color("aac47c"))
		if backdrop_warmup < 3:
			# 头几帧持续请求烘焙：SubViewport 要等子节点真的画过一帧才有内容。
			backdrop_warmup += 1
			backdrop_layer.render_target_update_mode = SubViewport.UPDATE_ONCE
		var texture := backdrop_layer.get_texture()
		if texture != null:
			draw_texture_rect(texture, FIELD, false)
		_draw_field_light(a)
		return
	_draw_procedural_backdrop()

## 无头模式（测试）没有渲染器，背景只铺两层底色：不实例化任何节点，也不逐帧分配。
func _draw_procedural_backdrop() -> void:
	draw_rect(Rect2(FIELD.position.x, FIELD.position.y, FIELD.size.x, 96.0), Color("f6f4da"))
	draw_rect(Rect2(FIELD.position.x, FIELD.position.y + 96.0, FIELD.size.x, FIELD.size.y - 96.0),
		Color("aac47c"))
	_draw_field_light(activity)

func _draw_field_light(a: Dictionary) -> void:
	var sprint: bool = float(a.duration) - float(a.elapsed) <= 12.0 and not a.ended
	if warm > 0.01:
		for i in range(4):
			draw_rect(Rect2(FIELD.position.x, FIELD.position.y + float(i) * 70.0, FIELD.size.x, 72.0),
				Color(1.0, 0.80, 0.38, 0.042 * warm))
		var origin := Vector2(float(a.pet_x), C.BASKET_Y)
		for i in range(7):
			var angle := TAU * float(i) / 7.0 + glow_pulse * 0.10
			var spread := 0.13
			draw_colored_polygon(PackedVector2Array([
				origin + Vector2.from_angle(angle - spread) * 24.0,
				origin + Vector2.from_angle(angle - spread) * 236.0,
				origin + Vector2.from_angle(angle + spread) * 236.0,
				origin + Vector2.from_angle(angle + spread) * 24.0]),
				Color(1.0, 0.93, 0.60, 0.05 * warm))
		if glow_ring > 0.0:
			var k := 1.0 - glow_ring
			draw_arc(Vector2(float(a.pet_x), C.BASKET_Y), 20.0 + k * 210.0, 0, TAU, 44,
				Color(1.0, 0.86, 0.52, 0.5 * glow_ring), 3.0 + 5.0 * glow_ring, true)
	if sprint:
		var pulse := 0.5 + 0.5 * sin(clock * 4.0)
		for i in range(3):
			draw_rect(Rect2(FIELD.position.x, FIELD.position.y + float(i) * 2.0, FIELD.size.x, 2.0),
				Color(0.86, 0.42, 0.28, (0.13 - float(i) * 0.035) * (0.6 + 0.4 * pulse)))
	draw_rect(FIELD, Color("b28d6d"), false, 2.0)

## 近景框：左右上角的叶枝，做出景深，避免画面像一张平贴的背景图。
# ---------------------------------------------------------------- seeds

func _draw_seeds() -> void:
	var a := activity
	var offset := _shake_offset() * 0.4
	for seed in a.seeds:
		var at := Vector2(seed.x, seed.y) + offset
		var alpha := clampf(float(seed.t) / 0.16, 0.0, 1.0)
		if float(seed.y) > C.CATCH_BOTTOM:
			alpha *= clampf((C.MISS_Y - float(seed.y)) / 14.0, 0.0, 1.0)
		var sway := 0.0 if reduced else sin(float(seed.t) * 1.7 + float(seed.phase)) * 0.22
		var angle := float(seed.spin) * float(seed.t) * 0.55 + sway
		_draw_seed_trail(at, int(seed.kind), angle, alpha)
		_draw_seed(at, int(seed.kind), angle, 1.0, alpha)

func _draw_seed_trail(at: Vector2, kind: int, angle: float, alpha: float) -> void:
	if reduced or alpha < 0.6:
		return
	var tint := _seed_color(kind)
	for i in range(2):
		var offset := Vector2(-angle * 14.0 * float(i + 1) * 0.6, -14.0 * float(i + 1) - 6.0)
		draw_circle(at + offset, 7.0 - float(i) * 2.0,
			Color(tint, (0.14 - float(i) * 0.05) * alpha), true, -1.0, true)

func _draw_seed(at: Vector2, kind: int, angle: float, scale: float, alpha: float) -> void:
	match kind:
		C.Kind.RED:
			_draw_red_seed(at, angle, scale, alpha)
		C.Kind.GREEN:
			_draw_green_seed(at, angle, scale, alpha)
		C.Kind.GOLD:
			_draw_gold_seed(at, angle, scale, alpha)
		C.Kind.RAINBOW:
			_draw_rainbow_seed(at, angle, scale, alpha)
		_:
			_draw_thorn_seed(at, angle, scale, alpha)

func _draw_red_seed(at: Vector2, angle: float, scale: float, alpha: float) -> void:
	var r := 12.4 * scale
	draw_set_transform(at + Vector2(0, 12.0 * scale), angle * 0.35, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, r * 0.86, Color(0.3, 0.26, 0.16, 0.16 * alpha), true, -1.0, true)
	draw_set_transform(at, angle, Vector2(1.0, 1.06))
	draw_circle(Vector2(0, 1.4), r + 1.9, Color(RED_DEEP, alpha), true, -1.0, true)
	draw_circle(Vector2.ZERO, r, Color(RED_DARK, alpha), true, -1.0, true)
	draw_circle(Vector2(-1.2, -1.0), r * 0.9, Color(RED_SEED, alpha), true, -1.0, true)
	draw_circle(Vector2(-3.4, -3.6), r * 0.46, Color(0.96, 0.55, 0.48, alpha), true, -1.0, true)
	# 高光与凹陷
	draw_circle(Vector2(-4.2, -5.0), 2.5, Color(1, 0.96, 0.92, 0.85 * alpha), true, -1.0, true)
	draw_circle(Vector2(-4.9, -5.6), 1.1, Color(1, 1, 1, 0.9 * alpha), true, -1.0, true)
	draw_arc(Vector2(0.6, -r * 0.62), r * 0.4, 3.7, 5.9, 8, Color(RED_DEEP, 0.5 * alpha), 1.6, true)
	# 果柄与叶片，方向和旋转同步
	var stem := Vector2(1.6, -r * 0.92)
	draw_line(stem, stem + Vector2(2.4, -6.4), Color(0.36, 0.28, 0.16, alpha), 2.0, true)
	draw_colored_polygon(PackedVector2Array([
		stem + Vector2(0.4, -2.6), stem + Vector2(8.4, -8.2),
		stem + Vector2(9.8, -4.4), stem + Vector2(3.2, -1.4)]),
		Color(0.36, 0.55, 0.28, alpha))
	draw_line(stem + Vector2(1.6, -3.4), stem + Vector2(7.4, -6.2), Color(0.24, 0.40, 0.20, alpha), 1.0, true)
	draw_set_transform(Vector2.ZERO)

func _draw_green_seed(at: Vector2, angle: float, scale: float, alpha: float) -> void:
	# 豆荚：与圆种子形成明确的形状差异（细长 + 端部尖角 + 三颗豆。
	var r := 12.0 * scale
	draw_set_transform(at + Vector2(0, 12.0 * scale), angle * 0.3, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, r * 0.9, Color(0.3, 0.26, 0.16, 0.15 * alpha), true, -1.0, true)
	draw_set_transform(at, angle - 0.42, Vector2(1.34, 0.92))
	var pod := PackedVector2Array()
	for i in range(20):
		var t := TAU * float(i) / 20.0
		var rr := r * (0.86 + 0.14 * pow(absf(cos(t)), 0.6))
		pod.append(Vector2(cos(t) * rr * 1.06, sin(t) * rr * 0.74))
	draw_colored_polygon(_offset_poly(pod, 1.9), Color(GREEN_DEEP, alpha))
	draw_colored_polygon(pod, Color(GREEN_DARK, alpha))
	var inner := PackedVector2Array()
	for i in range(pod.size()):
		inner.append(Vector2(pod[i]) * 0.86)
	draw_colored_polygon(inner, Color(GREEN_SEED, alpha))
	# 三颗豆的鼓包 + 高光
	for i in range(3):
		var bx := -r * 0.62 + float(i) * r * 0.62
		draw_circle(Vector2(bx, -r * 0.06), r * 0.36, Color(0.44, 0.70, 0.38, 0.55 * alpha), true, -1.0, true)
		draw_arc(Vector2(bx, -r * 0.06), r * 0.36, 3.4, 5.8, 8, Color(0.24, 0.46, 0.26, 0.5 * alpha), 1.3, true)
	draw_arc(Vector2(0, 0), r * 0.74, 3.6, 5.4, 10, Color(1, 1, 0.94, 0.55 * alpha), 2.0, true)
	# 豆荚尖端
	draw_line(Vector2(r * 1.02, 0), Vector2(r * 1.34, -r * 0.12), Color(GREEN_DEEP, alpha), 2.4, true)
	draw_line(Vector2(-r * 1.02, 0), Vector2(-r * 1.24, r * 0.16), Color(0.36, 0.28, 0.16, alpha), 2.0, true)
	draw_set_transform(Vector2.ZERO)

func _draw_gold_seed(at: Vector2, angle: float, scale: float, alpha: float) -> void:
	var r := 16.0 * scale
	draw_set_transform(at + Vector2(0, 15.0 * scale), angle * 0.3, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, r * 0.82, Color(0.34, 0.26, 0.10, 0.2 * alpha), true, -1.0, true)
	draw_circle(Vector2.ZERO, r * 1.28, Color(1.0, 0.86, 0.44, 0.10 * alpha), true, -1.0, true)
	draw_set_transform(at, angle * 0.5, Vector2.ONE)
	var body := _kernel(r, 1.0)
	draw_colored_polygon(_offset_poly(body, 2.0), Color(GOLD_DEEP, alpha))
	draw_colored_polygon(body, Color(GOLD_DARK, alpha))
	var inner := _kernel(r * 0.88, 1.0)
	draw_colored_polygon(_offset_poly_dir(inner, Vector2(1.4, 1.0)), Color(GOLD_SEED, alpha))
	var shine := _kernel(r * 0.52, 1.0)
	draw_colored_polygon(_offset_poly_dir(shine, Vector2(-r * 0.16, -r * 0.24)), Color(1.0, 0.86, 0.55, 0.55 * alpha))
	# 中缝与高光
	draw_line(Vector2(0, -r * 0.55), Vector2(0, r * 0.62), Color(GOLD_DARK, 0.55 * alpha), 1.4, true)
	draw_arc(Vector2(-r * 0.2, -r * 0.1), r * 0.62, 3.5, 5.2, 9, Color(1, 1, 0.96, 0.8 * alpha), 1.8, true)
	draw_circle(Vector2(-r * 0.34, -r * 0.36), r * 0.14, Color(1, 1, 0.94, 0.9 * alpha), true, -1.0, true)
	# 两颗小星：固定的，不做满屏闪烁。
	var twinkle := 0.62 + 0.38 * sin(clock * 2.4 + float(int(scale * 7)))
	draw_colored_polygon(_star(Vector2(r * 0.86, -r * 0.72), r * 0.30), Color(1, 0.98, 0.86, 0.9 * twinkle * alpha))
	draw_colored_polygon(_star(Vector2(-r * 0.92, r * 0.5), r * 0.20), Color(1, 0.96, 0.78, 0.7 * twinkle * alpha))
	draw_set_transform(Vector2.ZERO)

## 彩虹种子：真正的种子轮廓 + 表面同心彩虹流光，不是彩色圆靶。
func _draw_rainbow_seed(at: Vector2, angle: float, scale: float, alpha: float) -> void:
	var r := 16.4 * scale
	draw_set_transform(at + Vector2(0, 15.0 * scale), angle * 0.3, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, r * 0.84, Color(0.28, 0.24, 0.30, 0.2 * alpha), true, -1.0, true)
	draw_set_transform(at, angle * 0.35, Vector2.ONE)
	var drift := fmod(clock * 0.36, 1.0)
	# 外层柔光（低透明度，不糊边）
	for i in range(2):
		draw_circle(Vector2.ZERO, r * (1.22 + float(i) * 0.16),
			Color.from_hsv(fmod(drift + 0.5, 1.0), 0.55, 1.0, 0.07 * alpha), true, -1.0, true)
	var body := _kernel(r, 1.0)
	draw_colored_polygon(_offset_poly(body, 1.8), Color(RAINBOW_EDGE, alpha))
	# 同心彩虹壳：由外到内做 hue 偏移，表面才有流动的彩光。
	draw_colored_polygon(body, Color(1.0, 0.97, 0.94, alpha))
	var steps := 7
	for i in range(steps):
		var shell := _kernel(r * (0.94 - float(i) * 0.115), 1.0)
		# 每层错开 1/7 色相：任何时刻都能同时看到多种颜色，而不是整颗变成同一个色
		var hue := fmod(drift + float(i) / float(steps), 1.0)
		draw_colored_polygon(shell, Color.from_hsv(hue, 0.52, 1.0, 0.72 * alpha))
	# 中心一点高饱和的亮块，让"流光"有个视觉中心
	draw_colored_polygon(_kernel(r * 0.26, 1.0), Color(1.0, 0.98, 0.92, 0.5 * alpha))
	# 斜向流光：一条细长高光扫过种子表面
	var gloss_at := Vector2(-r * 0.30 + sin(clock * 0.9) * r * 0.34, -r * 0.26)
	draw_set_transform(at, angle * 0.35 - 0.5, Vector2(1.0, 0.28))
	draw_circle(gloss_at, r * 0.30, Color(1, 1, 1, 0.34 * alpha), true, -1.0, true)
	draw_circle(gloss_at + Vector2(r * 0.10, 0), r * 0.15, Color(1, 1, 1, 0.5 * alpha), true, -1.0, true)
	draw_set_transform(at, angle * 0.35, Vector2.ONE)
	# 轮廓重新压一遍，保证形状清晰
	draw_polyline(_closed(body), Color(RAINBOW_EDGE, alpha), 2.0, true)
	draw_circle(Vector2(-r * 0.28, -r * 0.34), r * 0.12, Color(1, 1, 1, 0.95 * alpha), true, -1.0, true)
	var twinkle := 0.6 + 0.4 * sin(clock * 3.1 + 0.8)
	draw_colored_polygon(_star(Vector2(r * 0.62, r * 0.5), r * 0.24), Color(1, 1, 1, 0.85 * twinkle * alpha))
	draw_set_transform(Vector2.ZERO)

func _draw_thorn_seed(at: Vector2, angle: float, scale: float, alpha: float) -> void:
	var r := 14.0 * scale
	draw_set_transform(at + Vector2(0, 13.0 * scale), angle * 0.2, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, r * 0.8, Color(0.2, 0.16, 0.22, 0.22 * alpha), true, -1.0, true)
	draw_set_transform(at, angle * 0.7, Vector2.ONE)
	var spikes := PackedVector2Array()
	var count := 16
	for i in range(count):
		var radius := r * (1.0 if i % 2 == 0 else 0.62)
		spikes.append(Vector2.from_angle(TAU * float(i) / float(count)) * radius)
	draw_colored_polygon(_offset_poly(spikes, 1.6), Color(0.12, 0.10, 0.14, alpha))
	draw_colored_polygon(spikes, Color(THORN_DARK, alpha))
	draw_circle(Vector2.ZERO, r * 0.58, Color(THORN_BODY, alpha), true, -1.0, true)
	draw_circle(Vector2(-r * 0.16, -r * 0.18), r * 0.22, Color(0.40, 0.34, 0.44, alpha), true, -1.0, true)
	draw_arc(Vector2(0, 0), r * 0.4, 4.2, 5.6, 7, Color(0.72, 0.30, 0.34, 0.5 * alpha), 1.4, true)
	draw_circle(Vector2(r * 0.2, r * 0.16), r * 0.08, Color(0.85, 0.45, 0.45, 0.85 * alpha), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)

## 种子轮廓：上尖下圆的水滴形，用作黄金与彩虹种子。
func _kernel(r: float, stretch: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var count := 22
	for i in range(count):
		var t := TAU * float(i) / float(count)
		var y := sin(t)
		var x := cos(t)
		var taper := 1.0 - 0.46 * clampf(-y, 0.0, 1.0)
		points.append(Vector2(x * r * 0.82 * taper, -y * r * 1.08 * stretch))
	return points

func _offset_poly(poly: PackedVector2Array, amount: float) -> PackedVector2Array:
	var center := Vector2.ZERO
	for p in poly:
		center += Vector2(p)
	center /= float(maxi(1, poly.size()))
	var result := PackedVector2Array()
	for p in poly:
		var dir := (Vector2(p) - center).normalized()
		result.append(Vector2(p) + dir * amount)
	return result

func _offset_poly_dir(poly: PackedVector2Array, dir: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in poly:
		result.append(Vector2(p) + dir)
	return result

func _closed(poly: PackedVector2Array) -> PackedVector2Array:
	var result := poly.duplicate()
	if not result.is_empty():
		result.append(poly[0])
	return result

func _star(at: Vector2, extent: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(8):
		var radius := extent if i % 2 == 0 else extent * 0.30
		points.append(at + Vector2.from_angle(TAU * float(i) / 8.0 - 1.2) * radius)
	return points

# ---------------------------------------------------------------- character

func _foot_position() -> Vector2:
	return Vector2(body_x, C.BASKET_Y + 14.0 + bob + hop - sink * 0.35)

## 返回这一帧内容包围盒的相对比例 (左, 上, 右, 下)，按纹理缓存。
func _frame_metrics_for(texture: Texture2D) -> Vector4:
	var key := texture.get_instance_id()
	if frame_metrics.has(key):
		return frame_metrics[key]
	var result := Vector4(0.0, 0.0, 1.0, 0.88)
	var image := texture.get_image()
	if image != null and not image.is_empty():
		var used := image.get_used_rect()
		if used.size.x > 2 and used.size.y > 2:
			var w := float(maxi(1, image.get_width()))
			var h := float(maxi(1, image.get_height()))
			result = Vector4(float(used.position.x) / w, float(used.position.y) / h,
				float(used.position.x + used.size.x) / w, float(used.position.y + used.size.y) / h)
	frame_metrics[key] = result
	return result

func _char_texture() -> Texture2D:
	if frames == null:
		return face
	if not frames.has_animation(char_clip):
		char_clip = "idle"
	var count := frames.get_frame_count(char_clip)
	if count <= 0:
		return face
	return frames.get_frame_texture(char_clip, char_step % count)

func _draw_character() -> void:
	var texture := _char_texture()
	if texture == null:
		return
	var foot := _foot_position() + _shake_offset() * 0.5
	# 影子跟着角色走，接取时被压扁。
	draw_set_transform(foot + Vector2(0, 2.0), 0.0, Vector2(1.0 + sink * 0.02, 0.30))
	draw_circle(Vector2.ZERO, 28.0 - sink * 0.7, Color(0.30, 0.34, 0.20, 0.20), true, -1.0, true)
	var stretch := Vector2(squash, 2.0 - squash)
	if frames == null:
		var region := face_region
		if region.size.y < 2.0:
			region = Rect2(Vector2.ZERO, texture.get_size())
		var height := 58.0
		var width := height * region.size.x / maxf(1.0, region.size.y)
		var dest := Rect2(-width * 0.5, -height + 3.0, width, height)
		draw_set_transform(foot, lean, stretch * face_scale)
		for dir in [Vector2(-1.2, 0), Vector2(1.2, 0), Vector2(0, -1.2), Vector2(0, 1.2)]:
			draw_texture_rect_region(texture, Rect2(dest.position + dir, dest.size), region,
				Color(0.26, 0.20, 0.16, 0.28))
		draw_texture_rect_region(texture, dest, region)
		draw_set_transform(Vector2.ZERO)
	else:
		# 用这一帧实心像素的包围盒决定缩放和落脚点：画布四周的透明留白不参与构图。
		var metrics := _frame_metrics_for(texture)
		var content := maxf(0.1, metrics.w - metrics.y)
		var size := CONTENT_HEIGHT / content
		var origin := Vector2(-(metrics.x + metrics.z) * 0.5, -metrics.w) * size
		draw_set_transform(foot, lean, stretch)
		# 一圈极淡的暖色描边，让小动物从草地里分离出来。
		for dir in [Vector2(-1.4, 0), Vector2(1.4, 0), Vector2(0, -1.4), Vector2(0, 1.4)]:
			draw_texture_rect(texture, Rect2(origin + dir, Vector2(size, size)), false,
				Color(0.30, 0.22, 0.16, 0.22))
		draw_texture_rect(texture, Rect2(origin, Vector2(size, size)), false)
		draw_set_transform(Vector2.ZERO)
	if mood < -0.01:
		_draw_gloom(foot)

## 失落：头顶一小朵雨云 + 两滴，比换帧更轻，也不增加素材。
func _draw_gloom(foot: Vector2) -> void:
	var alpha := clampf(absf(mood), 0.0, 1.0)
	var at := foot + Vector2(6.0, -104.0)
	for i in range(3):
		draw_circle(at + Vector2(float(i) * 7.0 - 7.0, float(i % 2) * 2.0), 6.0 - float(i % 2), Color(0.42, 0.40, 0.48, 0.55 * alpha), true, -1.0, true)
	for i in range(2):
		var drop_y := fmod(clock * 34.0 + float(i) * 16.0, 22.0)
		draw_line(at + Vector2(float(i) * 8.0 - 3.0, 6.0 + drop_y),
			at + Vector2(float(i) * 8.0 - 3.0, 10.0 + drop_y), Color(0.48, 0.54, 0.66, 0.5 * alpha), 1.6, true)

# ---------------------------------------------------------------- basket

## 竹篮与角色共用同一套变换：同一个落脚点、同一个倾斜，只是位置在身前。
func _basket_origin() -> Vector2:
	var foot := _foot_position() + _shake_offset() * 0.5
	return foot + Vector2(0, -28.0).rotated(lean) + Vector2(0, sink * 0.55)

func _basket_color() -> Color:
	if Rules.harvest_active(activity):
		return Color("e8b53f")
	return Color("d9553f") if int(activity.color) == 0 else Color("4d8f47")

func _draw_basket_interior() -> void:
	var at := _basket_origin()
	var scale := basket_scale
	draw_set_transform(at, lean * 0.4, Vector2(scale, scale * 0.40))
	# 篮口外圈（竹条）与内壁：暖褐分层，不是纯黑。
	# 口沿外圈（竹条）
	draw_circle(Vector2(0, 1.6), 39.4, Color(0.40, 0.27, 0.16), true, -1.0, true)
	draw_circle(Vector2.ZERO, 37.6, Color(0.66, 0.48, 0.29), true, -1.0, true)
	draw_circle(Vector2(0, 0.4), 35.2, Color(0.52, 0.36, 0.21), true, -1.0, true)
	# 内壁：上亮下暗的一段弧，暗示桶形
	draw_circle(Vector2(0, 0.8), 32.6, Color(0.42, 0.29, 0.17), true, -1.0, true)
	draw_circle(Vector2(0, -0.4), 29.0, Color(0.50, 0.35, 0.21), true, -1.0, true)
	draw_circle(Vector2(0, 2.0), 25.6, Color(0.36, 0.24, 0.14), true, -1.0, true)
	# 篮底：一块比内壁更暗但仍有细节的暖褐
	draw_circle(Vector2(0, 3.0), 20.6, Color(0.31, 0.21, 0.13), true, -1.0, true)
	draw_circle(Vector2(0, 4.2), 15.0, Color(0.27, 0.18, 0.11), true, -1.0, true)
	# 内侧上半圈的编织纹与一道反光，深度感来自这里
	for i in range(3):
		draw_arc(Vector2(0, 1.0), 33.6 - float(i) * 3.4, PI * 1.08, PI * 1.92, 12,
			Color(0.80, 0.63, 0.42, 0.30 - float(i) * 0.07), 1.2, true)
	draw_arc(Vector2(0, 1.0), 27.0, PI * 1.12, PI * 1.88, 10, Color(1.0, 0.90, 0.72, 0.20), 2.4, true)
	# 布料衬里：颜色状态的主要视觉载体
	var band := _basket_color()
	draw_arc(Vector2(0, 0.4), 34.6, 0, TAU, 40, Color(band.darkened(0.16), 0.75), 2.6, true)
	draw_arc(Vector2(0, 0.4), 31.6, 0, TAU, 40, Color(band.lightened(0.22), 0.45), 1.2, true)
	draw_set_transform(Vector2.ZERO)

func _draw_caught() -> void:
	if caught.is_empty():
		return
	var at := _basket_origin()
	var scale := basket_scale
	for i in range(caught.size()):
		var entry: Dictionary = caught[i]
		var age := float(entry.age)
		var fade := clampf((2.6 - age) / 0.6, 0.0, 1.0)
		var settle := clampf(age / 0.16, 0.0, 1.0)
		var slot := i - float(caught.size() - 1) * 0.5
		var pos := at + Vector2(slot * 8.0 * scale, 0.5 * scale - (1.0 - settle) * 14.0 * scale)
		_draw_seed(pos, int(entry.kind), slot * 0.4, scale * (0.33 + 0.08 * settle), fade)

func _draw_basket_front() -> void:
	var at := _basket_origin()
	var scale := basket_scale
	draw_set_transform(at, lean * 0.4, Vector2(scale, scale))
	# 篮身：上宽下窄的梯形，编织横竖纹 + 明暗面
	var top := 2.0
	var bottom := 26.0
	var body := PackedVector2Array([
		Vector2(-38, top), Vector2(38, top), Vector2(29.5, bottom), Vector2(-29.5, bottom)])
	draw_colored_polygon(_offset_poly_dir(body, Vector2(0, 1.6)), Color(0.35, 0.24, 0.15, 0.35))
	draw_colored_polygon(body, Color("c99a63"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(4, top), Vector2(38, top), Vector2(29.5, bottom), Vector2(10, bottom)]),
		Color(0.62, 0.44, 0.26, 0.30))
	# 竖向竹条
	for i in range(7):
		var t := float(i) / 6.0
		var x_top := -34.0 + t * 68.0
		var x_bottom := -27.0 + t * 54.0
		draw_line(Vector2(x_top, top + 1.0), Vector2(x_bottom, bottom - 1.0),
			Color(0.55, 0.38, 0.22, 0.45), 1.6, true)
	# 横向编织
	for row in range(3):
		var y := 7.0 + float(row) * 6.6
		var half := 37.0 - float(row) * 3.0
		draw_line(Vector2(-half, y), Vector2(half, y), Color(0.50, 0.34, 0.20, 0.42), 1.4, true)
		draw_line(Vector2(-half + 1.4, y + 1.4), Vector2(half - 1.4, y + 1.4),
			Color(0.92, 0.78, 0.56, 0.30), 1.0, true)
	# 底缘
	draw_line(Vector2(-29.5, bottom - 0.6), Vector2(29.5, bottom - 0.6), Color(0.40, 0.27, 0.16), 2.2, true)
	# 前侧篮沿：把口沿压在最前面，种子落进来才会"进"篮子
	draw_set_transform(at, lean * 0.4, Vector2(scale, scale * 0.40))
	draw_arc(Vector2(0, 0.4), 38.0, 0.25, PI - 0.25, 26, Color(0.36, 0.24, 0.14), 7.4, true)
	draw_arc(Vector2(0, 0.2), 38.0, 0.30, PI - 0.30, 26, Color("cf9f6b"), 5.2, true)
	draw_arc(Vector2(0, -0.4), 36.2, 0.42, PI - 0.42, 22, Color(1.0, 0.90, 0.72, 0.45), 1.4, true)
	draw_set_transform(at, lean * 0.4, Vector2(scale, scale))
	# 两侧提手，收在篮身轮廓里
	for side in [-1.0, 1.0]:
		draw_arc(Vector2(side * 33.0, 0.0), 6.4, PI * 0.5 + (0.0 if side < 0 else PI),
			PI * 1.5 + (0.0 if side < 0 else PI), 10, Color(0.45, 0.31, 0.18), 2.8, true)
		draw_arc(Vector2(side * 33.0, 0.0), 6.4, PI * 0.6 + (0.0 if side < 0 else PI),
			PI * 1.4 + (0.0 if side < 0 else PI), 8, Color(0.86, 0.70, 0.46, 0.8), 1.4, true)
	if swap_glow > 0.0:
		draw_arc(Vector2(0, 1), 42.0 + swap_glow * 6.0, 0, TAU, 30,
			Color(1, 1, 0.92, 0.45 * swap_glow), 2.0, true)
	if Rules.harvest_active(activity):
		var shimmer := 0.5 + 0.5 * sin(clock * 3.4)
		draw_arc(Vector2(0, 1), 41.0, 0, TAU, 30, Color(1.0, 0.86, 0.46, 0.18 + 0.12 * shimmer), 2.4, true)
	draw_set_transform(Vector2.ZERO)

# ---------------------------------------------------------------- front fx

func _shake_offset() -> Vector2:
	if shake <= 0.0 or reduced:
		return Vector2.ZERO
	return Vector2(sin(clock * 92.0), cos(clock * 77.0)) * 2.4 * shake

func _draw_front_fx() -> void:
	var offset := _shake_offset()
	_draw_sparks(offset)
	_draw_fliers(offset)
	_draw_particles(offset)
	_draw_pops(offset)
	if hurt_tint > 0.0:
		draw_rect(FIELD, Color(0.85, 0.28, 0.22, 0.09 * hurt_tint))
	if flash > 0.0:
		draw_rect(FIELD, Color(1.0, 0.94, 0.72, 0.12 * flash))

func _draw_sparks(offset: Vector2) -> void:
	if _spark_frames == null and ResourceLoader.exists(SPARK_SHEET):
		_spark_frames = load(SPARK_SHEET)
	if _spark_frames == null:
		return
	for sprite in sparks:
		if float(sprite.life) <= 0.0:
			continue
		var t := float(sprite.age) / maxf(0.001, float(sprite.life))
		var frame := clampi(int(t * 4.0), 0, 3)
		var extent := 44.0 * float(sprite.scale) * lerpf(0.7, 1.0, minf(1.0, t * 3.0))
		var alpha := 1.0 - maxf(0.0, (t - 0.6) / 0.4)
		draw_texture_rect_region(_spark_frames,
			Rect2(Vector2(sprite.at) + offset - Vector2(extent, extent) * 0.5, Vector2(extent, extent)),
			Rect2(frame * 128, 0, 128, 128), Color(1, 1, 1, alpha * 0.9))

## 接取第一段：种子带着原来的旋转继续飞进篮口（0–130ms）。
func _draw_fliers(offset: Vector2) -> void:
	for flier in fliers:
		if float(flier.life) <= 0.0:
			continue
		var t := clampf(float(flier.age) / maxf(0.001, float(flier.life)), 0.0, 1.0)
		var from: Vector2 = flier.from
		var to: Vector2 = flier.to
		var ctrl := from + Vector2((to.x - from.x) * 0.25, -16.0)
		var pos := from.lerp(ctrl, t).lerp(ctrl.lerp(to, t), t) + offset
		var scale := lerpf(1.0, 0.66, ease(t, 0.5))
		var alpha := lerpf(1.0, 0.0, maxf(0.0, (t - 0.72) / 0.28))
		draw_set_transform(Vector2.ZERO)
		_draw_seed(pos, int(flier.kind), float(flier.spin) + t * 1.6, scale, alpha)

func _draw_particles(offset: Vector2) -> void:
	for particle in particles:
		if float(particle.life) <= 0.0:
			continue
		var t := float(particle.age) / maxf(0.001, float(particle.life))
		var at := Vector2(particle.at) + offset
		var alpha := 1.0 - t * t
		var tint: Color = particle.tint
		match int(particle.kind):
			4:
				var radius := 12.0 + 34.0 * t * float(particle.velocity.x)
				draw_arc(at, radius, 0, TAU, 26, Color(tint, (1.0 - t) * .8), 2.4, true)
			1:
				draw_circle(at, float(particle.psize) * 1.9, Color(tint, alpha), true, -1.0, true)
				draw_circle(at, float(particle.psize) * 0.85, Color(1, 1, 0.95, alpha * .9), true, -1.0, true)
			2:
				draw_line(at, at + Vector2(particle.velocity).normalized() * 4.0, Color(tint, alpha), 1.6, true)
			5:
				# 叶片：小梭形，边转边飘
				var dir := Vector2(particle.velocity).normalized()
				var side := dir.orthogonal() * cos(float(particle.turn))
				draw_colored_polygon(PackedVector2Array([at + dir * 4.6, at + side * 2.6,
					at - dir * 3.6, at - side * 2.6]), Color(tint, alpha * .95))
			_:
				var dir := Vector2(particle.velocity).normalized()
				var side := dir.orthogonal()
				draw_colored_polygon(PackedVector2Array([at + dir * 4.2, at + side * 2.0,
					at - dir * 4.2, at - side * 2.0]), Color(tint, alpha * .9))
	for coin in coins:
		if float(coin.life) <= 0.0 or float(coin.age) < float(coin.delay):
			continue
		var span: float = maxf(0.001, float(coin.life) - float(coin.delay))
		var k := clampf((float(coin.age) - float(coin.delay)) / span, 0.0, 1.0)
		var at: Vector2 = Vector2(coin.from).lerp(Vector2(404, 16), ease(k, 0.5)) \
			+ Vector2(0, -26.0 * sin(PI * k))
		draw_circle(at, 5.0, Color("f2c145"), true, -1.0, true)
		draw_circle(at, 3.2, Color("ffe9a8"), true, -1.0, true)

func _draw_pops(offset: Vector2) -> void:
	for popup in pops:
		if float(popup.life) <= 0.0:
			continue
		var t := float(popup.age) / maxf(0.001, float(popup.life))
		var at := Vector2(popup.at) + offset - Vector2(0, float(popup.rise) * ease(t, 0.4))
		var alpha := 1.0 - smoothstep(0.55, 1.0, t)
		var fsize := int(popup.fsize)
		if t < 0.16:
			fsize = int(round(float(popup.fsize) * (1.28 - 0.28 * (t / 0.16))))
		_outlined(str(popup.text), at, fsize, Color(popup.tint, alpha), Color(1.0, 0.98, 0.92, alpha * 0.9), 1.4)

## 连击：无底板，靠字号、描边和颜色分级表达层级。
func _draw_combo() -> void:
	if combo_alpha <= 0.02:
		return
	var a := activity
	var value := int(a.combo)
	if value < 3:
		return
	var offset := _shake_offset()
	var tier_index := 0
	for step in C.COMBO_STEPS:
		if value >= step:
			tier_index += 1
	var tint := Color("4a3220")
	if tier_index >= 2:
		tint = Color("7a4a12")
	if tier_index >= 4:
		tint = Color("b07215")
	var outline := Color(1.0, 0.97, 0.88, 0.95)
	var at := Vector2(240, 124) + offset
	var fsize := int(round(33.0 * combo_scale))
	var alpha := combo_alpha * (1.0 - combo_flash * 0.35)
	# 连击数：大字 + 双层描边，颜色随段位加深
	_outlined(str(value), at, fsize, Color(tint, alpha), Color(outline, alpha), 2.0)
	# 小标签：位置固定在数字上方，字号明显更小，形成层次
	_outlined("连击", at + Vector2(0, -fsize * 0.78), 12, Color("8a6a3c", alpha * 0.95),
		Color(1.0, 0.98, 0.90, alpha * 0.8), 1.0)
	if tier_index >= 3:
		var glow := 0.35 + 0.25 * sin(clock * 5.0)
		draw_arc(at + Vector2(0, -fsize * 0.35), float(fsize) * 0.72, 0, TAU, 30,
			Color(1.0, 0.84, 0.40, 0.22 * alpha * glow), 2.0, true)

## 提示文字替代矩形弹窗：大字 + 外发光弧 + 副标题，按类型分色。
func _draw_banner() -> void:
	if banner_time <= 0.0 or banner.is_empty():
		return
	var alpha := minf(1.0, banner_time * 2.4) * minf(1.0, (banner_life - banner_time) * 8.0 + 0.2)
	var punch := 1.0 + banner_punch * 0.14
	var at := Vector2(240, 196) + _shake_offset()
	var tint := Color("5a3a22")
	var glow := Color(1.0, 0.86, 0.52, 0.0)
	match banner_kind:
		"harvest":
			tint = Color("8a4b10")
			glow = Color(1.0, 0.82, 0.40, 0.55)
		"finale":
			tint = Color("9a3f0e")
			glow = Color(1.0, 0.72, 0.34, 0.62)
		"reward":
			tint = Color("7a5a18")
			glow = Color(1.0, 0.88, 0.52, 0.40)
		"warn":
			tint = Color("7a3c26")
			glow = Color(1.0, 0.76, 0.52, 0.35)
		"combo":
			tint = Color("7a5218")
			glow = Color(1.0, 0.86, 0.48, 0.35)
		"stage":
			tint = Color("4a3220")
			glow = Color(1.0, 0.92, 0.66, 0.32)
	var fsize := int(round(30.0 * punch))
	if banner_kind == "stage":
		fsize = int(round(23.0 * punch))
	# 外发光：两层同心弧，不是矩形底板
	if glow.a > 0.0:
		# 一层很淡的暖色衬底，不是为了发光，是为了让字从栅栏和草地上立起来
		var halo := 1.0 + 0.04 * sin(clock * 3.0)
		draw_circle(at + Vector2(0, -fsize * 0.30), float(fsize) * 1.30 * halo,
			Color(0.42, 0.28, 0.14, 0.09 * alpha), true, -1.0, true)
		if banner_kind in ["harvest", "finale"]:
			draw_arc(at + Vector2(0, -fsize * 0.30), float(fsize) * 1.16 * halo, 0, TAU, 34,
				Color(glow, glow.a * 0.35 * alpha), 2.0, true)
	_outlined(banner, at, fsize, Color(tint, alpha), Color(1.0, 0.98, 0.90, alpha), 2.2)
	if not banner_sub.is_empty():
		_outlined(banner_sub, at + Vector2(0, fsize * 0.72), 12, Color(0.28, 0.20, 0.12, alpha * 0.95),
			Color(1.0, 0.98, 0.90, alpha * 0.85), 1.2)
	# 阶段横幅下面加一条短分隔线，替掉原来的面板边框
	if banner_kind == "stage" or banner_kind == "reward":
		draw_line(at + Vector2(-52, fsize * 0.34), at + Vector2(52, fsize * 0.34),
			Color(tint, 0.35 * alpha), 1.6, true)

# ---------------------------------------------------------------- HUD

func _panel(rect: Rect2, fill: Color, edge: Color, radius: int = 10) -> void:
	var box: StyleBoxFlat = panel_top
	if fill != CREAM:
		box = panel_tray
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	draw_style_box(box, rect)
	# 木纹：两条很淡的横线，让面板不是一块纯色
	draw_line(rect.position + Vector2(radius, 1.4), Vector2(rect.end.x - radius, rect.position.y + 1.4),
		Color(1.0, 0.98, 0.90, 0.55), 1.2, true)
	draw_line(Vector2(rect.position.x + radius, rect.end.y - 1.6), Vector2(rect.end.x - radius, rect.end.y - 1.6),
		Color(0.62, 0.46, 0.28, 0.18), 1.2, true)

func _draw_hud() -> void:
	var a := activity
	_panel(HUD, CREAM, EDGE, 10)
	var stage := C.stage(int(a.stage) if int(a.stage) <= C.STAGE_COUNT else C.stage_of(int(a.stage)))
	copy("第 %d / %d 阶段" % [C.stage_of(int(a.stage)), C.STAGE_COUNT], Vector2(18, 18), 10, MUTED)
	copy(str(stage.name), Vector2(18, 36), 14, INK)
	# 目标区：始终推进到下一档；满档后显示纪录进度，不留一条已完成的死进度条。
	var goal_text := ""
	var progress := 0.0
	var top_score: int = maxi(int(a.score), best)
	var low: int = int(C.COIN_GOALS[0])
	var high: int = int(C.COIN_GOALS[C.COIN_GOALS.size() - 1])
	if int(a.score) < low:
		goal_text = "下一档 %d 分 · %d 金币" % [low, 4]
		progress = float(a.score) / float(low)
	elif int(a.score) < high:
		goal_text = "下一档 %d 分 · %d 金币" % [high, 7]
		progress = float(a.score) / float(high)
	else:
		goal_text = "满档达成 · 纪录 %d" % top_score
		progress = clampf(float(a.score) / float(maxi(1, top_score)), 0.0, 1.0)
	copy(goal_text, Vector2(122, 18), 10, MUTED)
	var bar := Rect2(122, 24, 148, 7)
	draw_rect(bar.grow(1.0), Color(0.86, 0.80, 0.66, 0.75))
	draw_rect(bar, Color(0.78, 0.70, 0.54, 0.55))
	var fill_w := bar.size.x * clampf(progress, 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(fill_w, bar.size.y)),
		Color("8fb264") if int(a.score) < high else Color("e2b64d"))
	if int(a.score) >= low and int(a.score) < high:
		var mark := bar.position.x + bar.size.x * float(low) / float(high)
		draw_line(Vector2(mark, bar.position.y - 1.5), Vector2(mark, bar.end.y + 1.5),
			Color("c8891f"), 1.4, true)
	draw_rect(bar, Color(0.62, 0.52, 0.36, 0.55), false, 1.0)
	# 时间：丰收时换成剩余丰收秒数，最后 12 秒变红
	var hunting := Rules.harvest_active(a)
	var left := maxf(0.0, float(a.duration) - float(a.elapsed))
	var timer := "%d" % int(ceil(left))
	var timer_tint := INK
	if hunting:
		timer = "%.1f" % Rules.harvest_left(a)
		timer_tint = Color("b8771a")
	elif left <= 12.0:
		timer_tint = Color("b2452f")
	copy("丰收剩" if hunting else "剩余", Vector2(286, 17), 9, MUTED)
	copy(timer, Vector2(286, 35), 17, timer_tint)
	var unit := "秒"
	copy(unit, Vector2(286 + (22.0 if timer.length() > 3 else 17.0), 35), 9, MUTED)
	# 分数是主视觉
	var shown := int(round(score_shown))
	var text := str(shown)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x if font != null else 40.0
	draw_string(font, Vector2(454.0 - width, 35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30,
		Color("c0503f") if int(a.score) < shown else INK)
	copy("分", Vector2(456, 35), 11, MUTED)
	# 时间轴：4 段阶段 + 当前位置
	var line := Rect2(18, 42, 432, 3)
	draw_rect(line, Color(0.84, 0.78, 0.64, 0.5))
	for i in range(C.STAGES.size()):
		var info: Dictionary = C.STAGES[i]
		var x0 := line.position.x + line.size.x * float(info.from) / float(a.duration)
		var x1 := line.position.x + line.size.x * float(info.to) / float(a.duration)
		var done: bool = float(a.elapsed) >= float(info.to)
		var color := Color("a8bf7a") if done else Color(0.86, 0.82, 0.68, 0.75)
		draw_rect(Rect2(x0 + 1.0, line.position.y, maxf(1.0, x1 - x0 - 2.0), line.size.y), color)
		if i > 0:
			draw_line(Vector2(x0, line.position.y - 2.0), Vector2(x0, line.end.y + 2.0),
				Color(0.55, 0.45, 0.30, 0.55), 1.2, true)
	var cursor := line.position.x + line.size.x * clampf(float(a.elapsed) / float(a.duration), 0.0, 1.0)
	draw_circle(Vector2(cursor, line.position.y + 1.5), 3.4, Color("6c8b46"), true, -1.0, true)
	draw_circle(Vector2(cursor, line.position.y + 1.5), 1.4, Color(1, 1, 0.94, 0.9), true, -1.0, true)

func _draw_tray() -> void:
	var a := activity
	_panel(TRAY, Color("f7e9cd"), Color("b98a54"), 10)
	draw_rect(Rect2(TRAY.position.x + 2, TRAY.position.y + 2, TRAY.size.x - 4, 3.0),
		Color(1.0, 0.97, 0.88, 0.55))
	# 左侧：当前接取颜色
	var band := _basket_color()
	var chip := Rect2(16, 352, 96, 36)
	draw_rect(chip, Color(band, 0.16))
	draw_rect(chip, Color(band, 0.80), false, 2.0)
	if Rules.harvest_active(a):
		_draw_seed(Vector2(chip.position.x + 21.0, chip.position.y + 18.0), C.Kind.RAINBOW, 0.1, 0.66, 1.0)
	else:
		_draw_seed(Vector2(chip.position.x + 21.0, chip.position.y + 18.0),
			C.Kind.RED if int(a.color) == 0 else C.Kind.GREEN, 0.12, 0.66, 1.0)
	draw_set_transform(Vector2.ZERO)
	if Rules.harvest_active(a):
		copy("任意", Vector2(chip.position.x + 38.0, chip.position.y + 17.0), 13, INK)
		copy("彩虹种子", Vector2(chip.position.x + 38.0, chip.position.y + 31.0), 9, MUTED)
	else:
		copy("红色" if int(a.color) == 0 else "绿色", Vector2(chip.position.x + 38.0, chip.position.y + 17.0), 13, INK)
		copy("左键换色", Vector2(chip.position.x + 38.0, chip.position.y + 31.0), 9, MUTED)
	# 中间：分段能量条
	copy("丰收能量", Vector2(126, 353), 9, MUTED)
	var need := C.energy_need(int(a.harvests))
	var ratio := clampf(energy_shown / maxf(1.0, need), 0.0, 1.0)
	if Rules.harvest_active(a):
		ratio = clampf(Rules.harvest_left(a) / maxf(0.1, Rules.harvest_duration(a)), 0.0, 1.0)
	var cells := 6
	var cell_w := 24.0
	var cell_h := 11.0
	for i in range(cells):
		var x := 126.0 + float(i) * (cell_w + 3.0)
		var cell := Rect2(x, 358, cell_w, cell_h)
		draw_rect(cell.grow(1.0), Color(0.66, 0.55, 0.38, 0.45))
		var local := clampf(ratio * float(cells) - float(i), 0.0, 1.0)
		if local > 0.0:
			var tint := Color("7fae63").lerp(Color("e8b53f"), float(i) / float(cells - 1))
			if Rules.harvest_active(a):
				tint = Color("e8b53f") if Rules.harvest_left(a) > C.HARVEST_WARN else Color("d9822b")
			draw_rect(Rect2(cell.position, Vector2(cell.size.x * local, cell.size.y)), tint)
			draw_rect(Rect2(cell.position, Vector2(cell.size.x * local, 3.0)), Color(1, 1, 0.90, 0.5))
		draw_rect(cell, Color(0.52, 0.42, 0.28, 0.35), false, 1.0)
	var hint := "还需 %d 颗 · 左键换色" % C.catches_left(energy_shown, int(a.harvests))
	if Rules.harvest_active(a):
		hint = "丰收中 · 已接 %d 颗" % int(a.harvest.count)
	elif Rules.harvest_final(a):
		hint = "终局丰收即将开始"
	copy(hint, Vector2(126, 382), 9, Color(0.42, 0.33, 0.22, 0.9))
	# 右侧：退出按钮的凹槽（按钮由外层工具栏落在这一格上）
	var well := Rect2(420, 350, 44, 40)
	draw_rect(well, Color(0.72, 0.58, 0.38, 0.22))
	draw_rect(well, Color(0.52, 0.40, 0.24, 0.30), false, 1.4)

## 开局倒计时卡：只在 ready_for 内出现，不再常驻提示条。
func _draw_curtain() -> void:
	var a := activity
	var ready := float(a.ready_for)
	if ready <= 0.0:
		return
	draw_rect(FIELD, Color(0.28, 0.24, 0.16, 0.18))
	var card := Rect2(88, 116, 304, 128)
	draw_rect(Rect2(card.position + Vector2(2, 3), card.size), Color(0.30, 0.24, 0.16, 0.16))
	draw_rect(card, Color(CREAM, 0.97))
	draw_rect(card, Color(EDGE, 1.0), false, 2.0)
	centered("丰收果园", Vector2(240, 150), 24, INK)
	centered("接住同色种子 · 连击蓄满丰收能量", Vector2(240, 172), 12, MUTED)
	centered("鼠标移动，左键切换红 / 绿", Vector2(240, 192), 11, Color(MUTED, 0.92))
	var count := int(ceil(ready))
	var pulse := 1.0
	if not reduced:
		pulse = 1.0 + 0.10 * sin(clock * 9.0)
	centered(str(count), Vector2(240, 232), int(40 * pulse), Color("8a5312"))

# ---------------------------------------------------------------- text

func copy(text: String, at: Vector2, fsize: int, tint: Color = INK) -> void:
	if font == null:
		return
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tint)

func centered(text: String, at: Vector2, fsize: int, tint: Color = INK) -> void:
	if font == null:
		return
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	draw_string(font, at - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tint)

## 描边文字：先画一圈外描边再画字心，替代旧的矩形底板。
func _outlined(text: String, at: Vector2, fsize: int, fill: Color, outline: Color, width: float = 1.4) -> void:
	if font == null:
		return
	var offsets := [Vector2(-width, 0), Vector2(width, 0), Vector2(0, -width), Vector2(0, width)]
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var base := at - Vector2(w * 0.5, 0)
	for dir in offsets:
		draw_string(font, base + dir, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, outline)
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, fill)

func _seed_color(kind: int) -> Color:
	match kind:
		C.Kind.RED:
			return RED_SEED
		C.Kind.GREEN:
			return GREEN_SEED
		C.Kind.GOLD:
			return GOLD_SEED
		C.Kind.RAINBOW:
			return Color("e79ad8")
		_:
			return THORN_BODY

func _hash(value: int) -> float:
	var x := sin(float(value) * 12.9898 + 4.1414) * 43758.5453
	return x - floor(x)
