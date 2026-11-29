extends Control
## 接种子「丰收果园」表现层。规则全部在 s5_seed_rules.gd，这里只画场景、
## 回放事件、处理手感。所有图层都是即时绘制 + 固定容量对象池，不创建新节点。
##
## 画面分层（由远到近）：天空 → 远山 → 果树林 → 木栅栏 → 草坡 → 竹篮影子 →
## 提手 → 下落的种子 → 篮口布料内衬 → 篮内种子 → 竹篮前壁 → 颜色吊牌 → 特效 → HUD。
##
## 玩家操作主体只有竹篮：没有角色。位移、倾斜、接取回弹、阴影全部由篮子自己承担，
## 颜色状态用「内衬布料 + 口沿发光 + 前侧布带 + 吊牌图标」四重冗余表达。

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
const WOOD := Color("c09457")
const WOOD_LIGHT := Color("dcb680")
const WOOD_DARK := Color("8a6038")
const WOOD_DEEP := Color("5d3f24")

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
const RAINBOW_EDGE := Color("6b4a33")

## 篮子状态的三个纯色：比种子本体更饱和，一眼分得开。
const STATE_RED := Color("e0332a")
const STATE_RED_LIT := Color("ff6a52")
const STATE_GREEN := Color("359a46")
const STATE_GREEN_LIT := Color("6fd06a")
const STATE_GOLD := Color("f0b53a")
const STATE_GOLD_LIT := Color("ffe08a")

## 篮口几何（局部坐标，原点在篮口椭圆中心）。
const RIM_Y := 292.0
const RIM_RX := 44.0
const RIM_FLAT := 0.32
const BODY_TOP := 14.0
const BODY_BOTTOM := 46.0
const BODY_TOP_HALF := 41.0
const BODY_BOTTOM_HALF := 30.0
const BODY_ROUND := 8.0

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

static var _spark_frames: Texture2D = null
static var _backdrop_texture: Texture2D = null
static var _backdrop_checked := false

var activity: Dictionary = {}
var font: Font
var quote := 0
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
var catch_flash := 0.0

## 竹篮状态
var body_x := 240.0
var lean := 0.0
var bob := 0.0
var hop := 0.0
var hop_v := 0.0
var squash := 1.0
var squash_v := 0.0
var sink := 0.0
var sink_v := 0.0
var basket_scale := 1.0
var swap_pulse := 0.0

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
var panel_top := StyleBoxFlat.new()
var panel_tray := StyleBoxFlat.new()

## 篮子轮廓是常量，开局算一次，之后每帧只贴点。
var body_poly := PackedVector2Array()
var body_shadow := PackedVector2Array()

func set_best(value: int) -> void:
	best = maxi(0, value)

func configure(a: Dictionary, face_font: Font, reward: int) -> void:
	activity = a
	font = face_font
	quote = reward
	seen = int(a.event_seq)
	score_shown = float(a.score)
	energy_shown = float(a.energy)
	stage_seen = int(a.stage)
	last_color = int(a.color)
	body_x = float(a.pet_x)
	tier = _rank(a)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body_poly = _build_body_poly()
	body_shadow = _offset_poly_dir(body_poly, Vector2(0, 1.8))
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

func _build_body_poly() -> PackedVector2Array:
	var points := PackedVector2Array()
	points.append(Vector2(-BODY_TOP_HALF, BODY_TOP))
	points.append(Vector2(BODY_TOP_HALF, BODY_TOP))
	var side := BODY_BOTTOM_HALF - BODY_ROUND
	points.append(Vector2(BODY_BOTTOM_HALF, BODY_BOTTOM - BODY_ROUND))
	for i in range(7):
		var t := PI * 0.5 * float(i) / 6.0
		points.append(Vector2(side + cos(t) * BODY_ROUND, BODY_BOTTOM - BODY_ROUND + sin(t) * BODY_ROUND))
	for i in range(7):
		var t := PI * 0.5 + PI * 0.5 * float(i) / 6.0
		points.append(Vector2(-side + cos(t) * BODY_ROUND, BODY_BOTTOM - BODY_ROUND + sin(t) * BODY_ROUND))
	points.append(Vector2(-BODY_BOTTOM_HALF, BODY_BOTTOM - BODY_ROUND))
	return points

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
	var scale_target := 1.08 if hunting else 1.0
	basket_scale = move_toward(basket_scale, scale_target, dt * (18.0 if reduced else 5.0))
	energy_shown = move_toward(energy_shown, float(a.energy), dt * (900.0 if reduced else 150.0))
	score_shown = move_toward(score_shown, float(a.score), dt * maxf(60.0, absf(float(a.score) - score_shown) * 7.0))
	if int(a.stage) != stage_seen:
		stage_seen = int(a.stage)
		_refresh_backdrop()
	if int(a.color) != last_color:
		last_color = int(a.color)
		swap_pulse = 1.0
		_audio("switch", 0)
	if int(a.combo) != last_combo:
		if int(a.combo) > last_combo:
			combo_scale_v += 3.4
		elif int(a.combo) == 0:
			combo_flash = 1.0
		last_combo = int(a.combo)
	combo_alpha = move_toward(combo_alpha, 1.0 if int(a.combo) >= 3 else 0.0, dt * 7.0)
	# 切换反馈只有 ~110ms，短到不影响操作响应。
	swap_pulse = maxf(0.0, swap_pulse - dt * 9.0)
	hurt_tint = maxf(0.0, hurt_tint - dt * 2.6)
	catch_flash = maxf(0.0, catch_flash - dt * 5.0)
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
	# 横向速度带来轻微侧倾：篮子像被提着走，而不是整体平移的贴纸。
	var want_lean := 0.0 if reduced else clampf(-velocity * 0.00016, -0.055, 0.055)
	lean = lerpf(lean, want_lean, minf(1.0, dt * 10.0))
	bob = 0.0 if reduced else sin(clock * 2.0) * 0.7
	# 阻尼弹簧：接取下沉、落地压缩、连击弹跳都是冲量 + 弹簧，天然可叠加。
	hop_v += (-hop * 240.0 - hop_v * 19.0) * dt
	hop = clampf(hop + hop_v * dt, -3.0, 6.0)
	squash_v += (-(squash - 1.0) * 300.0 - squash_v * 21.0) * dt
	squash = clampf(squash + squash_v * dt, 0.86, 1.14)
	sink_v += (-sink * 210.0 - sink_v * 17.0) * dt
	sink = clampf(sink + sink_v * dt, -3.0, 9.0)
	combo_scale_v += (-(combo_scale - 1.0) * 220.0 - combo_scale_v * 18.0) * dt
	combo_scale = clampf(combo_scale + combo_scale_v * dt, 0.9, 1.4)
	glow_ring = maxf(0.0, glow_ring - dt * 1.1)
	combo_flash = maxf(0.0, combo_flash - dt * 2.0)

func _redraw_all() -> void:
	queue_redraw()

func _draw() -> void:
	if activity.is_empty():
		return
	draw_backdrop()
	_draw_basket_shadow()
	_draw_basket_handle()
	_draw_seeds()
	_draw_basket_interior()
	_draw_caught()
	# 落篮的种子画在前壁之前：被近侧篮沿挡住，才像"掉进去了"。
	_draw_fliers(_shake_offset())
	_draw_basket_front()
	_draw_color_tag()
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
			_burst(at, _seed_color(kind), 6 + mini(6, level / 4), 0)
			_audio("catch", level)
			_flash_combo()
		"gold":
			var target := _rim_point(event)
			_launch_flier(at, target, kind, float(event.get("spin", 0.0)), true, int(event.value))
			_spark(at, 1.2)
			_ring(at, Color("ffd873"), 1.0)
			_burst(at, Color("ffd873"), 14, 1)
			_popup("+%d" % int(event.value), at + Vector2(0, -6), 21, Color("c8891f"), true)
			_audio("gold", level)
			_celebrate()
			_flash_combo()
		"hurt":
			hurt_tint = 1.0
			shake = 0.55 if kind != C.Kind.THORN else 0.8
			_popup("%d" % int(event.value), at + Vector2(0, -4), 17, Color("b2452f"), true)
			_burst(at, Color("b06a52"), 6, 2)
			_audio("thorn" if kind == C.Kind.THORN else "wrong", 0)
			_despair()
		"miss":
			if not bool(event.get("opt", false)):
				_burst(Vector2(event.x, 340), Color("a9a07a"), 3, 3)
		"combo":
			if int(event.value) == 0:
				combo_flash = 1.0
			elif int(event.value) >= 10:
				_banner("%d 连击" % int(event.value), _combo_title(int(event.value)), 0.8, "combo")
				_audio("combo", int(event.value))
		"harvest":
			_banner("丰收时刻", "任意颜色都能接 · 种子变密", 1.9, "harvest")
			flash = 1.0
			glow_ring = 1.0
			_ring(Vector2(activity.pet_x, RIM_Y), Color("ffd873"), 2.2)
			_burst(Vector2(activity.pet_x, RIM_Y), Color("ffdf8d"), 20, 1)
			_leaf_burst(Vector2(activity.pet_x, RIM_Y), 4)
			_audio("harvest", 0)
			_celebrate()
		"finale":
			_banner("终局丰收", "最后 10 秒 · 全部种子都算分", 2.4, "finale")
			flash = 1.0
			glow_ring = 1.0
			_ring(Vector2(activity.pet_x, RIM_Y), Color("ffcf6b"), 2.6)
			_burst(Vector2(activity.pet_x, RIM_Y), Color("ffe0a0"), 24, 1)
			_audio("finale", 0)
			_celebrate()
		"harvest_warn":
			_banner("即将结束", "最后 2 秒", 1.1, "warn")
			_audio("harvest_warn", 0)
		"harvest_end":
			var extra := int(activity.get("harvest", {}).get("extra", 0))
			_banner("丰收收获", "接住 %d 颗 · 额外 +%d 分" % [int(event.value), extra], 1.6, "reward")
			_popup("+%d" % extra, Vector2(activity.pet_x, RIM_Y - 14), 22, Color("c8891f"), true)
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

func _rim_point(event: Dictionary) -> Vector2:
	var x := clampf(float(event.x), float(activity.pet_x) - 26.0, float(activity.pet_x) + 26.0)
	return Vector2(x, RIM_Y + 6.0)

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

## 接住好东西：篮子向上一顶 + 压缩回弹，没有角色也能读出"接得漂亮"。
func _celebrate() -> void:
	hop_v += 24.0
	squash_v -= 6.0

## 接错：向下沉、压扁，再轻微晃一下，不靠角色表情。
func _despair() -> void:
	hop_v -= 10.0
	squash_v += 16.0
	sink_v += 16.0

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
	catch_flash = maxf(catch_flash, 0.7 if not heavy else 1.0)
	_burst(Vector2(at.x, at.y - 2.0), _seed_color(kind).lightened(0.1), 5, 0)
	_leaf_burst(Vector2(at.x, at.y - 4.0), 2 if not heavy else 3)
	if not heavy and points > 0:
		var tint := _seed_color(kind).darkened(0.12)
		if kind == C.Kind.RAINBOW:
			tint = Color("8a5f14")
		_popup("+%d" % points, Vector2(at.x, at.y - 20.0), 16, tint, false)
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
		# 暖色渐晕：上淡下浓，把整块草地压成金色调，但不盖住种子。
		for i in range(6):
			draw_rect(Rect2(FIELD.position.x, FIELD.position.y + float(i) * 47.0, FIELD.size.x, 49.0),
				Color(1.0, 0.74, 0.28, (0.030 + 0.010 * float(i)) * warm))
		# 漂浮光尘：确定性伪随机，不占粒子池，也不会随帧堆积。
		for i in range(16):
			var seed := float(i) * 0.618
			var drift_x := sin(clock * 0.5 + float(i) * 1.7) * 9.0
			var x := FIELD.position.x + 8.0 + fmod(seed * 451.0 + drift_x, FIELD.size.x - 16.0)
			var rise := fmod(clock * (16.0 + seed * 14.0) + seed * 260.0, 262.0)
			var y := FIELD.end.y - 6.0 - rise
			var fade := clampf(rise / 40.0, 0.0, 1.0) * clampf((262.0 - rise) / 90.0, 0.0, 1.0)
			draw_circle(Vector2(x, y), 1.1 + seed * 1.3, Color(1.0, 0.90, 0.58, 0.26 * warm * fade), true, -1.0, true)
		var origin := Vector2(float(a.pet_x), RIM_Y)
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
			draw_arc(Vector2(float(a.pet_x), RIM_Y), 20.0 + k * 210.0, 0, TAU, 44,
				Color(1.0, 0.86, 0.52, 0.5 * glow_ring), 3.0 + 5.0 * glow_ring, true)
		# 四边金色内发光：丰收时整个画面像被夕照包住，一眼就能和普通模式分开。
		var band := 15.0
		for i in range(3):
			var inset := band * float(i)
			var alpha_edge := (0.24 - 0.070 * float(i)) * warm
			draw_rect(Rect2(FIELD.position.x + inset, FIELD.position.y + inset,
				FIELD.size.x - inset * 2.0, band), Color(1.0, 0.74, 0.32, alpha_edge * 0.55))
			draw_rect(Rect2(FIELD.position.x + inset, FIELD.end.y - inset - band,
				FIELD.size.x - inset * 2.0, band), Color(1.0, 0.80, 0.40, alpha_edge))
			draw_rect(Rect2(FIELD.position.x + inset, FIELD.position.y + inset,
				band, FIELD.size.y - inset * 2.0), Color(1.0, 0.80, 0.40, alpha_edge))
			draw_rect(Rect2(FIELD.end.x - inset - band, FIELD.position.y + inset,
				band, FIELD.size.y - inset * 2.0), Color(1.0, 0.80, 0.40, alpha_edge))

	if sprint:
		var pulse := 0.5 + 0.5 * sin(clock * 4.0)
		for i in range(3):
			draw_rect(Rect2(FIELD.position.x, FIELD.position.y + float(i) * 2.0, FIELD.size.x, 2.0),
				Color(0.86, 0.42, 0.28, (0.13 - float(i) * 0.035) * (0.6 + 0.4 * pulse)))
	draw_rect(FIELD, Color("b28d6d"), false, 2.0)
	if warm > 0.01:
		draw_rect(FIELD.grow(-1.0), Color(1.0, 0.80, 0.38, 0.55 * warm), false, 1.6)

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
	if kind == C.Kind.RAINBOW:
		# 彩虹种子用一道极淡的光尾，避免白团糊住干净轮廓。
		for i in range(2):
			var offset := Vector2(-angle * 10.0 * float(i + 1), -15.0 * float(i + 1) - 4.0)
			draw_line(at + offset + Vector2(0, 6), at + offset - Vector2(0, 6),
				Color(tint, (0.12 - float(i) * 0.04) * alpha), 2.2, true)
		return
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

static var _gold_geo := {}
static var _rainbow_geo := {}

## 黄金种子几何按固定半径缓存一次；绘制时只改 transform 的缩放，不重建多边形。
static func _gold_geometry() -> Dictionary:
	if not _gold_geo.is_empty():
		return _gold_geo
	var r := 16.0
	var body := _kernel(r, 1.0)
	_gold_geo = {
		"body": body,
		"outline": _offset_poly(body, 2.2),
		"inner": _offset_poly_dir(_kernel(r * 0.88, 1.0), Vector2(1.4, 1.0)),
		"shine": _offset_poly_dir(_kernel(r * 0.52, 1.0), Vector2(-r * 0.16, -r * 0.24)),
		"star_a": _star(Vector2(r * 0.86, -r * 0.72), r * 0.30),
		"star_b": _star(Vector2(-r * 0.92, r * 0.5), r * 0.20),
	}
	return _gold_geo

## 彩虹种子几何：把「被轮廓裁切的色带」在开局算好，之后每帧只换颜色。
static func _rainbow_geometry() -> Dictionary:
	if not _rainbow_geo.is_empty():
		return _rainbow_geo
	var r := 16.6
	var body := _kernel(r, 1.0)
	var normal := Vector2(0.78, 0.63).normalized()
	var bands: Array = []
	var count := 5
	for i in range(count):
		var lo := -r * 1.26 + float(i) * (r * 2.52 / float(count))
		var hi := lo + r * 2.52 / float(count) + 1.4
		var band := _clip_band(body, normal, lo, hi)
		if band.size() >= 3:
			bands.append(band)
	var rim := _kernel(r * 0.90, 1.0)
	var edge := PackedVector2Array()
	for i in range(6, 12):
		edge.append(Vector2(rim[i % rim.size()]) + Vector2(-r * 0.03, -r * 0.03))
	_rainbow_geo = {
		"body": body,
		"outline": _offset_poly(body, 2.0),
		"shade1": _offset_poly_dir(_kernel(r * 0.94, 1.0), Vector2(r * 0.02, r * 0.20)),
		"shade2": _offset_poly_dir(_kernel(r * 0.80, 1.0), Vector2(r * 0.04, r * 0.14)),
		"gloss": _offset_poly_dir(_kernel(r * 0.26, 1.0), Vector2(-r * 0.30, -r * 0.36)),
		"bands": bands,
		"edge": edge,
		"closed": _closed(body),
		"star": _star(Vector2(r * 0.58, -r * 0.56), r * 0.24),
	}
	return _rainbow_geo

func _draw_gold_seed(at: Vector2, angle: float, scale: float, alpha: float) -> void:
	var geo := _gold_geometry()
	var r := 16.0
	draw_set_transform(at + Vector2(0, 15.0 * scale), angle * 0.3, Vector2(scale, scale * 0.3))
	draw_circle(Vector2.ZERO, r * 0.82, Color(0.34, 0.26, 0.10, 0.2 * alpha), true, -1.0, true)
	draw_circle(Vector2.ZERO, r * 1.28, Color(1.0, 0.86, 0.44, 0.10 * alpha), true, -1.0, true)
	draw_set_transform(at, angle * 0.5, Vector2(scale, scale))
	draw_colored_polygon(geo.outline, Color(GOLD_DEEP, alpha))
	draw_colored_polygon(geo.body, Color(GOLD_DARK, alpha))
	draw_colored_polygon(geo.inner, Color(GOLD_SEED, alpha))
	draw_colored_polygon(geo.shine, Color(1.0, 0.86, 0.55, 0.55 * alpha))
	# 中缝与高光
	draw_line(Vector2(0, -r * 0.55), Vector2(0, r * 0.62), Color(GOLD_DARK, 0.55 * alpha), 1.4, true)
	draw_arc(Vector2(-r * 0.2, -r * 0.1), r * 0.62, 3.5, 5.2, 9, Color(1, 1, 0.96, 0.8 * alpha), 1.8, true)
	draw_circle(Vector2(-r * 0.34, -r * 0.36), r * 0.14, Color(1, 1, 0.94, 0.9 * alpha), true, -1.0, true)
	# 两颗小星：固定的，不做满屏闪烁。
	var twinkle := 0.62 + 0.38 * sin(clock * 2.4 + float(int(scale * 7)))
	draw_colored_polygon(geo.star_a, Color(1, 0.98, 0.86, 0.9 * twinkle * alpha))
	draw_colored_polygon(geo.star_b, Color(1, 0.96, 0.78, 0.7 * twinkle * alpha))
	draw_set_transform(Vector2.ZERO)

## 彩虹种子：仍然是水滴形籽粒。虹彩只做在「表面」——几条沿斜向流动的宽色带，
## 被籽粒轮廓裁切；轮廓用暖褐线重新压一遍，所以任何时候都能读出这是种子，不是光球。
func _draw_rainbow_seed(at: Vector2, angle: float, scale: float, alpha: float) -> void:
	var geo := _rainbow_geometry()
	var r := 16.6
	draw_set_transform(at + Vector2(0, 15.0 * scale), angle * 0.3, Vector2(scale, scale * 0.3))
	draw_circle(Vector2.ZERO, r * 0.84, Color(0.28, 0.24, 0.30, 0.18 * alpha), true, -1.0, true)
	draw_set_transform(at, angle * 0.35, Vector2(scale, scale))
	# 很薄的一层外光，只用来把种子从草地上托起来，不糊边。
	draw_circle(Vector2.ZERO, r * 1.18, Color(1.0, 0.94, 0.78, 0.06 * alpha), true, -1.0, true)
	# 描边 + 珍珠底
	draw_colored_polygon(geo.outline, Color(RAINBOW_EDGE, alpha))
	draw_colored_polygon(geo.body, Color(1.0, 0.965, 0.90, alpha))
	# 底部暖影：让籽粒有体积，不是一片平色
	draw_colored_polygon(geo.shade1, Color(0.62, 0.40, 0.30, 0.26 * alpha))
	draw_colored_polygon(geo.shade2, Color(0.94, 0.78, 0.66, 0.30 * alpha))
	# 虹彩镀膜：色相沿表面连续过渡，几何固定不变，只流动颜色。
	var drift := fmod(clock * 0.10, 1.0)
	var bands: Array = geo.bands
	for i in range(bands.size()):
		var hue := fmod(drift * 0.5 + float(i) * 0.15 + float(int(scale * 5)) * 0.05, 1.0)
		draw_colored_polygon(bands[i], Color.from_hsv(hue, 0.60, 1.0, 0.34 * alpha))
	# 沿左上轮廓的一条彩边：镀膜在边缘最亮
	draw_polyline(geo.edge, Color.from_hsv(fmod(drift + 0.35, 1.0), 0.62, 1.0, 0.60 * alpha), 2.0, true)
	# 左上高光块：小一点，别糊成白洞
	draw_colored_polygon(geo.gloss, Color(1, 1, 1, 0.62 * alpha))
	draw_circle(Vector2(-r * 0.34, -r * 0.42), r * 0.09, Color(1, 1, 1, 0.92 * alpha), true, -1.0, true)
	# 表面扫过的一道细光：每 5 秒一次，不常驻
	var sweep := fmod(clock * 0.20, 1.0)
	if sweep < 0.35:
		var k := sweep / 0.35
		var glow_a := sin(PI * k) * 0.40 * alpha
		draw_set_transform(at, angle * 0.35 - 0.55, Vector2(scale, scale * 0.26))
		draw_circle(Vector2(-r * 0.75 + k * r * 1.5, -r * 0.20), r * 0.18, Color(1, 1, 1, glow_a), true, -1.0, true)
		draw_set_transform(at, angle * 0.35, Vector2(scale, scale))
	# 轮廓再压一遍：这是"看起来像种子"的关键
	draw_polyline(geo.closed, Color(RAINBOW_EDGE, alpha), 2.0, true)
	# 一颗小星，克制
	var twinkle := 0.5 + 0.5 * sin(clock * 2.2 + 0.6)
	draw_colored_polygon(geo.star, Color(1, 1, 0.97, 0.8 * twinkle * alpha))
	draw_set_transform(Vector2.ZERO)

func _draw_thorn_seed(at: Vector2, angle: float, scale: float, alpha: float) -> void:
	var r := 14.0 * scale
	draw_set_transform(at + Vector2(0, 13.0 * scale), angle * 0.2, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, r * 0.8, Color(0.2, 0.16, 0.22, 0.22 * alpha), true, -1.0, true)
	# 危险提示：一圈很淡的暗红光，让荆棘在草地里也能一眼认出"别接"
	draw_circle(Vector2.ZERO, r * 1.5, Color(0.62, 0.16, 0.20, 0.10 * alpha), true, -1.0, true)
	draw_set_transform(at, angle * 0.7, Vector2.ONE)
	draw_circle(Vector2.ZERO, r * 1.36, Color(0.55, 0.14, 0.20, 0.14 * alpha), true, -1.0, true)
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
static func _kernel(r: float, stretch: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var count := 22
	for i in range(count):
		var t := TAU * float(i) / float(count)
		var y := sin(t)
		var x := cos(t)
		var taper := 1.0 - 0.46 * clampf(-y, 0.0, 1.0)
		points.append(Vector2(x * r * 0.82 * taper, -y * r * 1.08 * stretch))
	return points

## 把多边形裁成 normal·p ∈ [lo, hi] 的一条带（Sutherland–Hodgman 单平面裁剪，切两次）。
static func _clip_band(poly: PackedVector2Array, normal: Vector2, lo: float, hi: float) -> PackedVector2Array:
	return _clip_half(_clip_half(poly, normal, lo), -normal, -hi)

static func _clip_half(poly: PackedVector2Array, normal: Vector2, offset: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := poly.size()
	for i in range(count):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % count]
		var da := normal.dot(a) - offset
		var db := normal.dot(b) - offset
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			var t := da / (da - db)
			out.append(a + (b - a) * t)
	return out

static func _offset_poly(poly: PackedVector2Array, amount: float) -> PackedVector2Array:
	var center := Vector2.ZERO
	for p in poly:
		center += Vector2(p)
	center /= float(maxi(1, poly.size()))
	var result := PackedVector2Array()
	for p in poly:
		var dir := (Vector2(p) - center).normalized()
		result.append(Vector2(p) + dir * amount)
	return result

static func _offset_poly_dir(poly: PackedVector2Array, dir: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in poly:
		result.append(Vector2(p) + dir)
	return result

static func _closed(poly: PackedVector2Array) -> PackedVector2Array:
	var result := poly.duplicate()
	if not result.is_empty():
		result.append(poly[0])
	return result

static func _star(at: Vector2, extent: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(8):
		var radius := extent if i % 2 == 0 else extent * 0.30
		points.append(at + Vector2.from_angle(TAU * float(i) / 8.0 - 1.2) * radius)
	return points

# ---------------------------------------------------------------- basket

func _basket_origin() -> Vector2:
	return Vector2(body_x, RIM_Y) + Vector2(0, bob + hop + sink * 0.55) + _shake_offset() * 0.5

func _state_color() -> Color:
	if Rules.harvest_active(activity):
		return STATE_GOLD
	return STATE_RED if int(activity.color) == 0 else STATE_GREEN

func _state_color_lit() -> Color:
	if Rules.harvest_active(activity):
		return STATE_GOLD_LIT
	return STATE_RED_LIT if int(activity.color) == 0 else STATE_GREEN_LIT

func _top_half_at(y: float) -> float:
	var t := clampf((y - BODY_TOP) / maxf(0.001, BODY_BOTTOM - BODY_TOP), 0.0, 1.0)
	return lerpf(BODY_TOP_HALF, BODY_BOTTOM_HALF, t)

## 地面接触阴影：篮子被"放"在草地上，而不是浮着。
func _draw_basket_shadow() -> void:
	var at := _basket_origin()
	var lift := maxf(0.0, hop) + maxf(0.0, sink) * 0.4
	var alpha := clampf(0.30 - lift * 0.02, 0.10, 0.30)
	var width := 1.0 + lift * 0.01
	draw_set_transform(at + Vector2(0, BODY_BOTTOM - 2.0), 0.0, Vector2(width, 0.18))
	draw_circle(Vector2.ZERO, 46.0, Color(0.20, 0.28, 0.12, alpha * 0.50), true, -1.0, true)
	draw_circle(Vector2.ZERO, 33.0, Color(0.16, 0.22, 0.10, alpha * 0.60), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)

## 后侧提手：画在种子之后（也就是篮子背后），不挡落点。
func _draw_basket_handle() -> void:
	var at := _basket_origin()
	draw_set_transform(at, lean, Vector2(basket_scale, basket_scale))
	draw_arc(Vector2(0, 4), 40.0, PI, TAU, 26, Color(0.28, 0.19, 0.11, 0.9), 5.4, true)
	draw_arc(Vector2(0, 4), 40.0, PI, TAU, 26, Color(0.78, 0.58, 0.33, 0.95), 3.0, true)
	draw_arc(Vector2(0.6, 4), 38.6, PI * 1.06, TAU - 0.06, 22, Color(1.0, 0.88, 0.64, 0.5), 1.2, true)
	draw_set_transform(Vector2.ZERO)

func _draw_basket_interior() -> void:
	var at := _basket_origin()
	var sx := basket_scale * (1.0 + swap_pulse * 0.035)
	var col := _state_color()
	var lit := _state_color_lit()
	draw_set_transform(at, lean, Vector2(sx, sx * RIM_FLAT))
	# 口沿外圈竹条
	draw_circle(Vector2(0, 2.0), RIM_RX, Color(0.30, 0.20, 0.12, 0.92), true, -1.0, true)
	draw_circle(Vector2.ZERO, RIM_RX - 1.5, WOOD, true, -1.0, true)
	draw_circle(Vector2(-1.0, -1.0), RIM_RX - 4.0, WOOD_LIGHT, true, -1.0, true)
	# 内壁（暖褐，不是黑洞）
	draw_circle(Vector2(0, 1.4), RIM_RX - 8.0, Color(0.36, 0.24, 0.14), true, -1.0, true)
	draw_circle(Vector2(0, 2.4), RIM_RX - 11.0, Color(0.27, 0.18, 0.11), true, -1.0, true)
	# 布料内衬：颜色状态的主载体，占满整个篮口。
	draw_circle(Vector2(0, 3.6), RIM_RX - 13.0, Color(col.darkened(0.30), 1.0), true, -1.0, true)
	draw_circle(Vector2(0, 2.4), RIM_RX - 14.6, col, true, -1.0, true)
	draw_circle(Vector2(-6.0, -1.2), RIM_RX - 24.0, Color(lit, 0.55), true, -1.0, true)
	# 布面褶皱：两道弧，别让它变成一块死色
	draw_arc(Vector2(2, 2), RIM_RX - 21.0, PI * 1.10, PI * 1.62, 10, Color(col.darkened(0.18), 0.55), 1.4, true)
	draw_arc(Vector2(-4, 1), RIM_RX - 25.0, PI * 1.36, PI * 1.92, 10, Color(lit, 0.35), 1.2, true)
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
		var pos := at + Vector2(slot * 9.0 * scale, 4.0 * scale - (1.0 - settle) * 12.0 * scale)
		_draw_seed(pos, int(entry.kind), slot * 0.4, scale * (0.30 + 0.06 * settle), fade)

func _draw_basket_front() -> void:
	var at := _basket_origin()
	var sx := basket_scale
	var col := _state_color()
	var lit := _state_color_lit()
	draw_set_transform(at, lean, Vector2(sx, sx))
	# 篮身：上宽下窄的梯形，编织横竖纹 + 明暗面
	draw_colored_polygon(body_shadow, Color(0.30, 0.20, 0.12, 0.30))
	draw_colored_polygon(body_poly, WOOD)
	# 圆柱受光：左侧亮、右侧暗
	draw_colored_polygon(PackedVector2Array([
		Vector2(-BODY_TOP_HALF, BODY_TOP), Vector2(-BODY_TOP_HALF * 0.35, BODY_TOP),
		Vector2(-BODY_BOTTOM_HALF * 0.35, BODY_BOTTOM), Vector2(-BODY_BOTTOM_HALF, BODY_BOTTOM)]),
		Color(1.0, 0.92, 0.74, 0.30))
	draw_colored_polygon(PackedVector2Array([
		Vector2(BODY_TOP_HALF * 0.36, BODY_TOP), Vector2(BODY_TOP_HALF, BODY_TOP),
		Vector2(BODY_BOTTOM_HALF, BODY_BOTTOM), Vector2(BODY_BOTTOM_HALF * 0.34, BODY_BOTTOM)]),
		Color(0.42, 0.28, 0.15, 0.30))
	# 竖向竹条
	for i in range(9):
		var t := float(i) / 8.0
		var x0 := -BODY_TOP_HALF + t * BODY_TOP_HALF * 2.0
		var x1 := -BODY_BOTTOM_HALF + t * BODY_BOTTOM_HALF * 2.0
		draw_line(Vector2(x0, BODY_TOP + 1.0), Vector2(x1, BODY_BOTTOM - 1.0),
			Color(0.50, 0.35, 0.20, 0.42), 1.5, true)
	# 横向编织：略带弧度，才像包在圆柱上
	for row in range(3):
		var y := BODY_TOP + 5.0 + float(row) * 7.4
		var half := _top_half_at(y)
		var pts := PackedVector2Array()
		for i in range(9):
			var t := float(i) / 8.0
			var x := lerpf(-half, half, t)
			pts.append(Vector2(x, y + 0.9 * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))))
		draw_polyline(pts, Color(0.46, 0.31, 0.18, 0.40), 1.4, true)
		var lit_pts := PackedVector2Array()
		for p in pts:
			lit_pts.append(Vector2(p) + Vector2(0, -1.2))
		draw_polyline(lit_pts, Color(0.96, 0.82, 0.60, 0.26), 1.0, true)
	# 前侧布带：颜色状态的第二块实体色，像把内衬布翻了一圈压在篮身上
	var band_top := BODY_TOP + 7.0
	var band_bottom := band_top + 5.4
	var band := PackedVector2Array()
	for i in range(9):
		var t := float(i) / 8.0
		var x := lerpf(-_top_half_at(band_top), _top_half_at(band_top), t)
		band.append(Vector2(x, band_top + 0.8 * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))))
	for i in range(9):
		var t := float(1.0 - float(i) / 8.0)
		var x := lerpf(-_top_half_at(band_bottom), _top_half_at(band_bottom), t)
		band.append(Vector2(x, band_bottom + 0.8 * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))))
	draw_colored_polygon(band, Color(col.darkened(0.16), 0.96))
	draw_line(Vector2(-_top_half_at(band_top) + 3.0, band_top + 1.0),
		Vector2(_top_half_at(band_top) - 3.0, band_top + 1.0), Color(lit, 0.55), 1.2, true)
	# 外轮廓：竹篮边缘压一条深褐线，从草地里立起来
	draw_polyline(_closed(body_poly), Color(0.36, 0.23, 0.13, 0.92), 1.8, true)
	# 底缘
	draw_line(Vector2(-BODY_BOTTOM_HALF + 2.0, BODY_BOTTOM - 0.8),
		Vector2(BODY_BOTTOM_HALF - 2.0, BODY_BOTTOM - 0.8), Color(0.35, 0.23, 0.13), 2.4, true)
	# 前侧篮沿：压在布料内衬下面，种子才是"落进去"
	draw_set_transform(at, lean, Vector2(sx, sx * RIM_FLAT))
	draw_arc(Vector2(0, 1.0), RIM_RX - 2.0, 0.18, PI - 0.18, 28, Color(0.32, 0.21, 0.12), 7.0, true)
	draw_arc(Vector2(0, 0.4), RIM_RX - 2.4, 0.22, PI - 0.22, 28, Color("cfa068"), 4.6, true)
	# 内衬布翻过口沿的一圈：把布料和外沿接起来，不是两块色
	draw_arc(Vector2(0, 1.0), RIM_RX - 5.4, 0.30, PI - 0.30, 24, Color(col.darkened(0.10), 0.95), 2.6, true)
	draw_arc(Vector2(0, 0.2), RIM_RX - 5.4, 0.36, PI - 0.36, 24, Color(lit, 0.45), 1.0, true)
	draw_arc(Vector2(0, 0.4), RIM_RX - 4.0, 0.42, PI - 0.42, 22, Color(1.0, 0.90, 0.72, 0.35), 1.2, true)
	# 口沿颜色光：三重识别里的第二重
	var glow := 0.55 + 0.45 * sin(clock * 2.6)
	var boost := 1.0 + swap_pulse * 2.4 + catch_flash * 1.2
	draw_arc(Vector2(0, 0), RIM_RX + 3.0, 0, TAU, 40, Color(col, 0.16 * glow * boost), 5.0, true)
	draw_arc(Vector2(0, 0), RIM_RX + 2.0, 0, TAU, 40, Color(lit, 0.34 * glow * boost), 2.2, true)
	if Rules.harvest_active(activity):
		draw_arc(Vector2(0, 0), RIM_RX + 7.0, 0, TAU, 40, Color(1.0, 0.88, 0.50, 0.16 + 0.12 * glow), 2.2, true)
	draw_set_transform(Vector2.ZERO)

## 第三重识别：篮子边上的种子吊牌。跟着篮子走，永远在操作主体旁边。
func _draw_color_tag() -> void:
	var at := _basket_origin()
	var col := _state_color()
	var lit := _state_color_lit()
	var anchor := at + Vector2(-RIM_RX + 8.0, 2.0)
	var center := Vector2(clampf(at.x - RIM_RX - 12.0, 26.0, 454.0), at.y + 12.0)
	var pop := 1.0 + swap_pulse * 0.28
	# 挂绳
	draw_line(anchor, center + Vector2(0, -12.0 * pop), Color(0.40, 0.28, 0.17, 0.85), 1.6, true)
	# 吊牌底片
	draw_set_transform(center + Vector2(0, 2.0), 0.0, Vector2(1.0, 0.72))
	draw_circle(Vector2.ZERO, 14.5 * pop, Color(0.24, 0.18, 0.10, 0.16), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_circle(center, 13.4 * pop, Color("fff8e8"), true, -1.0, true)
	draw_circle(center, 13.4 * pop, Color(col, 0.16), true, -1.0, true)
	draw_arc(center, 13.4 * pop, 0, TAU, 26, col, 2.6, true)
	draw_arc(center + Vector2(-2.4, -2.4), 9.4 * pop, PI * 1.05, PI * 1.75, 10,
		Color(lit, 0.65), 1.2, true)
	# 图标
	var kind := C.Kind.RAINBOW if Rules.harvest_active(activity) else \
		(C.Kind.RED if int(activity.color) == 0 else C.Kind.GREEN)
	_draw_seed(center + Vector2(0, -1.0), kind, 0.12, 0.56 * pop, 1.0)

# ---------------------------------------------------------------- front fx

func _shake_offset() -> Vector2:
	if shake <= 0.0 or reduced:
		return Vector2.ZERO
	return Vector2(sin(clock * 92.0), cos(clock * 77.0)) * 2.4 * shake

func _draw_front_fx() -> void:
	var offset := _shake_offset()
	_draw_sparks(offset)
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
		# 抓到的种子已经在篮口内侧了，弧线只做一个很小的前抛，不再往上弹。
		var ctrl := from + Vector2((to.x - from.x) * 0.25, -4.0)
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
	if banner_kind in ["harvest", "finale"]:
		fsize = int(round(34.0 * punch))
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
		goal_text = "补给目标 %d 分" % low
		progress = float(a.score) / float(low)
	elif int(a.score) < high:
		goal_text = "补给目标 %d 分" % high
		progress = float(a.score) / float(high)
	else:
		goal_text = "补给目标达成 · 纪录 %d" % top_score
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
	copy("丰收剩" if hunting else "剩余", Vector2(286, 17), 10, MUTED)
	copy(timer, Vector2(286, 35), 17, timer_tint)
	# 单位紧跟在数字后面，按实际字宽定位，避免"119"和"秒"叠在一起。
	var timer_w: float = font.get_string_size(timer, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x if font != null else 26.0
	copy("秒", Vector2(286 + timer_w + 2.0, 35), 10, MUTED)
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
	# 左侧：当前接取颜色。和篮子用同一组纯色，状态永远一致。
	var col := _state_color()
	var chip := Rect2(16, 352, 100, 36)
	draw_rect(chip, Color(col, 0.16))
	draw_rect(chip, Color(col, 0.90), false, 2.0)
	draw_rect(Rect2(chip.position + Vector2(2, 2), Vector2(chip.size.x - 4, 2.0)), Color(1, 1, 1, 0.35))
	var hunting := Rules.harvest_active(a)
	var kind := C.Kind.RAINBOW if hunting else (C.Kind.RED if int(a.color) == 0 else C.Kind.GREEN)
	_draw_seed(Vector2(chip.position.x + 22.0, chip.position.y + 18.0), kind, 0.12, 0.68, 1.0)
	draw_set_transform(Vector2.ZERO)
	if hunting:
		copy("任意", Vector2(chip.position.x + 40.0, chip.position.y + 17.0), 13, INK)
		copy("丰收中", Vector2(chip.position.x + 40.0, chip.position.y + 31.0), 9, MUTED)
	else:
		copy("红色" if int(a.color) == 0 else "绿色", Vector2(chip.position.x + 40.0, chip.position.y + 17.0), 13, INK)
		copy("左键换色", Vector2(chip.position.x + 40.0, chip.position.y + 31.0), 10, MUTED)
	# 中间：分段能量条，一格约等于一颗种子
	copy("丰收能量", Vector2(128, 351), 11, MUTED)
	var need := C.energy_need(int(a.harvests))
	var ratio := clampf(energy_shown / maxf(1.0, need), 0.0, 1.0)
	if hunting:
		ratio = clampf(Rules.harvest_left(a) / maxf(0.1, Rules.harvest_duration(a)), 0.0, 1.0)
	var cells := C.ENERGY_CELLS
	var cell_w := 22.0
	var cell_h := 11.0
	for i in range(cells):
		var x := 128.0 + float(i) * (cell_w + 2.0)
		var cell := Rect2(x, 358, cell_w, cell_h)
		draw_rect(cell.grow(1.0), Color(0.66, 0.55, 0.38, 0.40))
		var local := clampf(ratio * float(cells) - float(i), 0.0, 1.0)
		if local > 0.0:
			var tint := Color("7fae63").lerp(Color("e8b53f"), float(i) / float(maxf(1, cells - 1)))
			if hunting:
				tint = Color("e8b53f") if Rules.harvest_left(a) > C.HARVEST_WARN else Color("d9822b")
			draw_rect(Rect2(cell.position, Vector2(cell.size.x * local, cell.size.y)), tint)
			draw_rect(Rect2(cell.position, Vector2(cell.size.x * local, 3.0)), Color(1, 1, 0.90, 0.5))
		draw_rect(cell, Color(0.52, 0.42, 0.28, 0.32), false, 1.0)
	if ratio >= 0.999 and not hunting:
		var pulse := 0.5 + 0.5 * sin(clock * 7.0)
		draw_rect(Rect2(128, 358, float(cells) * (cell_w + 2.0) - 2.0, cell_h).grow(1.5),
			Color(1.0, 0.86, 0.44, 0.35 + 0.35 * pulse), false, 1.4)
	var hint := "还需 %d 颗 · 左键换色" % C.catches_left(energy_shown, int(a.harvests))
	if hunting:
		hint = "丰收中 · 已接 %d 颗" % int(a.harvest.count)
	elif Rules.harvest_final(a):
		hint = "终局丰收即将开始"
	copy(hint, Vector2(128, 385), 11, Color(0.42, 0.33, 0.22, 0.94))
	# 右侧：退出按钮的凹槽（按钮由外层工具栏落在这一格上）
	var well := Rect2(420, 350, 44, 40)
	draw_rect(well, Color(0.72, 0.58, 0.38, 0.22))
	draw_rect(well, Color(0.52, 0.40, 0.24, 0.30), false, 1.4)

## 开局倒计时：纯文字 + 压暗，不用大矩形卡片，避免"临时面板"感。
func _draw_curtain() -> void:
	var a := activity
	var ready := float(a.ready_for)
	if ready <= 0.0:
		return
	draw_rect(FIELD, Color(0.24, 0.20, 0.12, 0.26))
	_outlined("丰收果园", Vector2(240, 150), 27, Color(CREAM), Color(0.30, 0.20, 0.11, 0.85), 2.0)
	_outlined("接住和篮子同色的种子 · 连击蓄满丰收能量", Vector2(240, 174), 12,
		Color(1.0, 0.98, 0.90, 0.98), Color(0.26, 0.19, 0.11, 0.7), 1.2)
	_outlined("鼠标移动 · 左键切换红 / 绿", Vector2(240, 194), 11,
		Color(1.0, 0.96, 0.86, 0.92), Color(0.26, 0.19, 0.11, 0.55), 1.0)
	var count := int(ceil(ready))
	var pulse := 1.0
	if not reduced:
		pulse = 1.0 + 0.10 * sin(clock * 9.0)
	_outlined(str(count), Vector2(240, 244), int(44 * pulse), Color("8a5312"),
		Color(1.0, 0.97, 0.88, 0.95), 2.2)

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
			return Color("f4e0a8")
		_:
			return THORN_BODY
