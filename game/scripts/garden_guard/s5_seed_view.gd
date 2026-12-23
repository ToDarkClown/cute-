extends Control
## 接种子「丰收果园」表现层。规则全部在 s5_seed_rules.gd，这里只画场景、
## 回放事件、处理手感。
##
## 美术全部来自烘焙好的位图（见 tools/build_seed_art_v2.py）：
##   背景一张插画；篮子拆成「后半 / 内衬布 / 前壁 / 布唇」四层，种子落在两层之间；
##   五颗种子各一张贴图。程序只负责摆位、状态色、光影和 UI 排版。
##
## 画面分层（由远到近）：插画背景 → 丰收环境光 → 篮子投影 → 篮身后半 → 内衬布 →
## 下落的种子 → 篮内种子 → 飞入篮口的种子 → 篮身前壁 → 布唇 → 特效 → HUD → 状态条。

const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const Rules = preload("res://scripts/garden_guard/s5_seed_rules.gd")
const Paint = preload("res://scripts/garden_guard/s5_seed_paint.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")

const FIELD := Rect2(0, 0, 480, 400)
const INK := Paint.INK
const INK_SOFT := Paint.INK_SOFT
const MUTED := Paint.INK_MUTED
const CREAM := Paint.CREAM

## 篮口位置：判定带 CATCH_TOP..CATCH_BOTTOM 就落在这条口沿内侧。
const RIM_Y := 292.0

const MAX_PARTICLES := 120
const MAX_POPS := 16
const MAX_SPARKS := 10
const MAX_FLIERS := 12
const MAX_COINS := 8
const SPARK_SHEET := "res://assets/garden_guard_s5/fx/catch_spark.png"

## 背景插画：一张完整的田园空地图，960x800（逻辑画布的 2 倍），
## 由 tools/build_seed_art_v2.py 从原画裁切、调色后输出。
const BACKDROP := "res://assets/garden_guard_s5_seed_v2/backdrop.png"

static var _spark_frames: Texture2D = null
static var _backdrop_texture: Texture2D = null
static var _backdrop_checked := false

var activity: Dictionary = {}
var font: Font
var bold_font: Font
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

## 篮子状态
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
var combo_title := ""
var combo_title_time := 0.0

var last_color := -1
var energy_shown := 0.0
var score_shown := 0.0
var tier := 0
var stage_seen := 0
var sprint_seen := false
var best := 0
var toolbar_dressed := false
var toolbar_tries := 0
var ribbon_styles: Dictionary = {}

func set_best(value: int) -> void:
	best = maxi(0, value)

func configure(a: Dictionary, face_font: Font, reward: int) -> void:
	activity = a
	font = face_font
	bold_font = Kit.font(face_font, 0.55)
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
			"kind": 0, "spin": 0.0, "done": false, "heavy": false, "points": 1})
	for i in range(MAX_COINS):
		coins.append({"age": 0.0, "life": 0.0, "from": Vector2.ZERO, "delay": 0.0})

# ---------------------------------------------------------------- frame loop

func frame(a: Dictionary, dt: float, is_reduced: bool, reward: int, audio: Node) -> void:
	if is_instance_valid(audio):
		audio_ref = audio
	reduced = is_reduced
	quote = reward
	if a.paused:
		queue_redraw()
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
	var scale_target := 1.04 if hunting else 1.0
	basket_scale = move_toward(basket_scale, scale_target, dt * (18.0 if reduced else 6.0))
	energy_shown = move_toward(energy_shown, float(a.energy), dt * (900.0 if reduced else 150.0))
	score_shown = move_toward(score_shown, float(a.score), dt * maxf(60.0, absf(float(a.score) - score_shown) * 7.0))
	stage_seen = int(a.stage)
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
	combo_title_time = maxf(0.0, combo_title_time - dt)
	banner_punch = move_toward(banner_punch, 0.0, dt * 3.2)
	glow_pulse += dt
	sprint_seen = float(a.duration) - float(a.elapsed) <= 12.0 and not a.ended
	var rank := _rank(a)
	if rank > tier:
		_fly_coins(rank - tier)
	tier = rank
	_dress_toolbar()
	queue_redraw()

## 底部三个功能按钮由外层工具栏创建，这里收紧尺寸与位置：
## 落在 seed_bar 右侧点线分隔 (x=340) 与默认缩放手柄 (x=446) 之间，沿用套件圆钮样式。
func _dress_toolbar() -> void:
	if toolbar_dressed or toolbar_tries > 240:
		return
	toolbar_tries += 1
	var parent := get_parent()
	if parent == null:
		return
	var bar := parent.find_child("ArcadeToolbar", false, false) as HBoxContainer
	if bar == null:
		return
	toolbar_dressed = true
	var count := 0
	for child in bar.get_children():
		if child is Button:
			var button: Button = child
			button.custom_minimum_size = Vector2(28, 28)
			count += 1
	bar.add_theme_constant_override("separation", 4)
	if count > 0:
		var total_w := 28.0 * float(count) + 4.0 * float(count - 1)
		bar.position = Vector2(438.0 - total_w, 356.0)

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
	bob = 0.0 if reduced else sin(clock * 1.9) * 0.6
	# 阻尼弹簧：接取下沉、连击弹跳都是冲量 + 弹簧，天然可叠加。
	hop_v += (-hop * 240.0 - hop_v * 19.0) * dt
	hop = clampf(hop + hop_v * dt, -3.0, 6.0)
	squash_v += (-(squash - 1.0) * 300.0 - squash_v * 21.0) * dt
	squash = clampf(squash + squash_v * dt, 0.88, 1.12)
	sink_v += (-sink * 210.0 - sink_v * 17.0) * dt
	sink = clampf(sink + sink_v * dt, -3.0, 9.0)
	combo_scale_v += (-(combo_scale - 1.0) * 220.0 - combo_scale_v * 18.0) * dt
	combo_scale = clampf(combo_scale + combo_scale_v * dt, 0.9, 1.4)
	glow_ring = maxf(0.0, glow_ring - dt * 1.1)
	combo_flash = maxf(0.0, combo_flash - dt * 2.0)

func _draw() -> void:
	if activity.is_empty():
		return
	draw_backdrop()
	_draw_field_light()
	_draw_basket_shadow()
	_draw_basket_back()
	# 丰收 / 终局彩带留在种子后面，让 y=76 出生点下落的种子始终留在彩带前景。
	_draw_harvest_banner_ribbon()
	_draw_seeds()
	_draw_caught()
	_draw_fliers(_shake_offset())
	_draw_basket_front()
	_draw_front_fx()
	Paint.game_frame(self, warm, clock, reduced)
	_draw_combo()
	# 关卡提示、倒计时警告与全部横幅文字画在前景，避免下落种子遮挡文字。
	_draw_banner_foreground()
	_draw_hud()
	_draw_bar()
	_draw_curtain()
	_draw_pause()

func _rank(a: Dictionary) -> int:
	var rank := 0
	for threshold in C.COIN_GOALS:
		rank += int(int(a.score) >= int(threshold))
	return rank

func _cloth_color(a: Dictionary) -> int:
	if Rules.harvest_active(a):
		return 2
	return 1 if int(a.color) == 1 else 0

# ---------------------------------------------------------------- events

func _play(event: Dictionary) -> void:
	var at := Vector2(event.x, event.y)
	var kind := int(event.color)
	var level := int(activity.combo)
	match str(event.kind):
		"catch":
			_launch_flier(at, _rim_point(event), kind, float(event.get("spin", 0.0)), false, int(event.value))
			_burst(at, Paint.seed_color(kind), 5 + mini(5, level / 5), 0)
			_audio("catch", level)
			_flash_combo()
		"gold":
			_launch_flier(at, _rim_point(event), kind, float(event.get("spin", 0.0)), true, int(event.value))
			_spark(at, 1.2)
			_ring(at, Paint.GOLD, 1.0)
			_burst(at, Paint.GOLD, 12, 0)
			_popup("+%d" % int(event.value), at + Vector2(0, -6), 20, Paint.GOLD_DEEP, true)
			_audio("gold", level)
			_celebrate()
			_flash_combo()
		"hurt":
			hurt_tint = 1.0
			shake = 0.55 if kind != C.Kind.THORN else 0.8
			_popup("%d" % int(event.value), at + Vector2(0, -4), 17, Paint.RED_DEEP, true)
			_burst(at, Color("8d5b63"), 6, 2)
			_audio("thorn" if kind == C.Kind.THORN else "wrong", 0)
			_despair()
		"miss":
			if not bool(event.get("opt", false)):
				_burst(Vector2(event.x, 340), Color("a9a07a"), 3, 3)
		"combo":
			if int(event.value) == 0:
				combo_flash = 1.0
			elif int(event.value) >= 5:
				combo_title = _combo_title(int(event.value))
				combo_title_time = 1.3
				_audio("combo", int(event.value))
		"harvest":
			_banner("丰收时刻", "任意颜色都能接 · 种子变密", 1.9, "harvest")
			flash = 1.0
			glow_ring = 1.0
			_ring(Vector2(activity.pet_x, RIM_Y), Paint.GOLD, 2.2)
			_burst(Vector2(activity.pet_x, RIM_Y), Color("ffe3a2"), 18, 0)
			_leaf_burst(Vector2(activity.pet_x, RIM_Y), 5)
			_audio("harvest", 0)
			_celebrate()
		"finale":
			_banner("终局丰收", "最后 10 秒 · 全部种子都算分", 2.4, "finale")
			flash = 1.0
			glow_ring = 1.0
			_ring(Vector2(activity.pet_x, RIM_Y), Paint.GOLD, 2.6)
			_burst(Vector2(activity.pet_x, RIM_Y), Color("ffe8b4"), 22, 0)
			_leaf_burst(Vector2(activity.pet_x, RIM_Y), 4)
			_audio("finale", 0)
			_celebrate()
		"harvest_warn":
			_banner("即将结束", "最后 2 秒", 1.1, "warn")
			_audio("harvest_warn", 0)
		"harvest_end":
			var extra := int(activity.get("harvest", {}).get("extra", 0))
			_banner("丰收结算", "接住 %d 颗 · 额外 +%d 分" % [int(event.value), extra], 1.6, "reward")
			_popup("+%d" % extra, Vector2(activity.pet_x, RIM_Y - 16), 21, Paint.GOLD_DEEP, true)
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
			_burst(Vector2(240, 210), Color("f4dc9a"), 12, 0)

func _rim_point(event: Dictionary) -> Vector2:
	var x := clampf(float(event.x), float(activity.pet_x) - 27.0, float(activity.pet_x) + 27.0)
	return Vector2(x, RIM_Y + 3.0)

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

## 接住好东西：篮子向上一顶 + 压缩回弹。
func _celebrate() -> void:
	hop_v += 22.0
	squash_v -= 6.0

## 接错：向下沉、压扁，再轻微晃一下。
func _despair() -> void:
	hop_v -= 9.0
	squash_v += 14.0
	sink_v += 15.0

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
		particle.life = 0.34 + 0.18 * float(spawned % 3)
		particle.at = at
		particle.velocity = Vector2.from_angle(angle) * (26.0 + 22.0 * float((spawned * 7) % 5))
		particle.spin = float(spawned % 5) - 2.0
		particle.turn = 0.0
		particle.psize = 1.8 + float(spawned % 3) * 0.7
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
			particle.velocity = Vector2((float(i) - 1.5) * 20.0, -50.0 - 10.0 * float(i % 3))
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
		particle.life = 0.55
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
		if float(popup.life) > 0.0 and Vector2(popup.at).distance_to(at) < 26.0:
			stacked += 1
	slot.text = text
	slot.age = 0.0
	slot.life = 0.66
	slot.at = at + Vector2(0, -8.0 * float(stacked))
	slot.fsize = fsize
	slot.tint = tint
	slot.rise = 34.0 if heavy else 26.0
	slot.heavy = heavy

func _launch_flier(from: Vector2, to: Vector2, kind: int, spin: float, heavy: bool, points: int) -> void:
	var slot: Dictionary = fliers[0]
	for flier in fliers:
		if float(flier.life) <= 0.0:
			slot = flier
			break
	slot.age = 0.0
	slot.life = 0.16 if heavy else 0.14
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
		var pull := 120.0 if int(particle.kind) == 0 else (60.0 if int(particle.kind) == 5 else 0.0)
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
	sink_v += 44.0 if heavy else 26.0
	squash_v += 5.0 if heavy else 2.2
	hop_v += 6.0 if heavy else 2.5
	catch_flash = maxf(catch_flash, 0.7 if not heavy else 1.0)
	_burst(Vector2(at.x, at.y - 2.0), Paint.seed_color(kind).lightened(0.12), 4, 0)
	_leaf_burst(Vector2(at.x, at.y - 4.0), 1 if not heavy else 2)
	if not heavy and points > 0:
		var tint: Color = Paint.seed_color(kind).darkened(0.18)
		if kind == C.Kind.RAINBOW:
			tint = Color("8a5f14")
		_popup("+%d" % points, Vector2(at.x, at.y - 20.0), 15, tint, false)
	caught.append({"kind": kind, "age": 0.0})
	if heavy:
		_spark(at, 1.0)

# ---------------------------------------------------------------- backdrop

func _override_texture() -> Texture2D:
	if _backdrop_checked:
		return _backdrop_texture
	_backdrop_checked = true
	if ResourceLoader.exists(BACKDROP):
		_backdrop_texture = load(BACKDROP)
	return _backdrop_texture

func draw_backdrop() -> void:
	var art := _override_texture()
	if art == null:
		# 无头模式或素材缺失：铺两块底色，测试不断言画面。
		draw_rect(Rect2(0, 0, 480, 210), Color("cfe3d2"))
		draw_rect(Rect2(0, 210, 480, 190), Color("a8c07a"))
		return
	# 四个阶段只做极轻的色温偏移：太阳角度不变，光色一点点转暖。
	var tint := Color(1.0, 1.0, 1.0)
	match int(activity.get("stage", 1)):
		2:
			tint = Color(1.02, 1.0, 0.97)
		3:
			tint = Color(1.04, 1.0, 0.94)
		4:
			tint = Color(1.06, 0.99, 0.90)
	# 丰收 / 终局：整幅画转成暖金色的夕照调子（是给画本身调色，不是叠一层黄罩）。
	if warm > 0.01:
		tint = tint.lerp(Color(1.11, 0.925, 0.73), warm * 0.86)
	draw_texture_rect(art, FIELD, false, tint)

func _draw_field_light() -> void:
	var a := activity
	if warm > 0.01:
		# 丰收：从篮子向上散开的暖光 + 光尘，不做整屏黄色遮罩。
		var origin := Vector2(float(a.pet_x), RIM_Y - 4.0)
		var r := 250.0
		draw_texture_rect(Paint.TEX_GLOW, Rect2(origin.x - r, origin.y - r * 0.9, r * 2, r * 1.8), false,
			Color(1.0, 0.94, 0.74, 0.46 * warm))

		# 飘落的花瓣：丰收时环境里一直有东西在动，但数量克制
		for i in range(7):
			var sp := float(i) * 0.37 + 0.11
			var px := 40.0 + fmod(sp * 397.0 + sin(clock * 0.6 + float(i)) * 26.0, 400.0)
			var fall := fmod(clock * (18.0 + sp * 16.0) + sp * 320.0, 360.0)
			var py := -10.0 + fall
			var sway := sin(clock * 1.2 + float(i) * 1.4) * 0.7
			var alpha_p := 0.55 * warm * clampf(fall / 40.0, 0.0, 1.0) * clampf((360.0 - fall) / 60.0, 0.0, 1.0)
			draw_set_transform(Vector2(px, py), sway, Vector2(1.0, 1.0))
			draw_texture_rect(Paint.TEX_PETAL, Rect2(-7, -10, 14, 20), false,
				Color(1.0, 0.90, 0.58, alpha_p * 1.25))
			draw_set_transform(Vector2.ZERO)
		for i in range(7):
			var angle := TAU * float(i) / 7.0 + glow_pulse * 0.08
			var spread := 0.10
			draw_colored_polygon(PackedVector2Array([
				origin + Vector2.from_angle(angle - spread) * 26.0,
				origin + Vector2.from_angle(angle - spread) * 230.0,
				origin + Vector2.from_angle(angle + spread) * 230.0,
				origin + Vector2.from_angle(angle + spread) * 26.0]),
				Color(1.0, 0.92, 0.62, 0.075 * warm))
		# 光尘：从下往上飘，靠近篮子最亮
		for i in range(18):
			var seed := float(i) * 0.618
			var drift_x := sin(clock * 0.5 + float(i) * 1.7) * 10.0
			var x := 20.0 + fmod(seed * 451.0 + drift_x, 440.0)
			var rise := fmod(clock * (14.0 + seed * 12.0) + seed * 260.0, 250.0)
			var y := 330.0 - rise
			var fade := clampf(rise / 40.0, 0.0, 1.0) * clampf((250.0 - rise) / 90.0, 0.0, 1.0)
			var dot := 3.4 + seed * 3.0
			draw_texture_rect(Paint.TEX_DOT, Rect2(x - dot, y - dot, dot * 2, dot * 2), false,
				Color(1.0, 0.95, 0.72, 0.85 * warm * fade))
		# 画面边缘的暖光圈：四条软边，像夕照从画面外渗进来
		var edge := 26.0
		for i in range(3):
			var inset := edge * float(i)
			var alpha_edge := (0.17 - 0.045 * float(i)) * warm
			draw_texture_rect(Paint.TEX_GLOW, Rect2(inset, inset - 40, 480 - inset * 2, 80), false,
				Color(1.0, 0.84, 0.50, alpha_edge))
			draw_texture_rect(Paint.TEX_GLOW, Rect2(inset, 400 - inset - 40, 480 - inset * 2, 80), false,
				Color(1.0, 0.86, 0.54, alpha_edge))
			draw_texture_rect(Paint.TEX_GLOW, Rect2(inset - 40, inset, 80, 400 - inset * 2), false,
				Color(1.0, 0.84, 0.50, alpha_edge))
			draw_texture_rect(Paint.TEX_GLOW, Rect2(480 - inset - 40, inset, 80, 400 - inset * 2), false,
				Color(1.0, 0.84, 0.50, alpha_edge))
		if glow_ring > 0.0:
			var k := 1.0 - glow_ring
			draw_arc(origin, 24.0 + k * 200.0, 0, TAU, 40,
				Color(1.0, 0.88, 0.54, 0.34 * glow_ring), 2.0 + 4.0 * glow_ring, true)
	if sprint_seen and not bool(a.ended):
		# 冲刺只提示在顶部一条窄光带上，频率压到 0.7Hz，不闪。
		var pulse := 0.5 + 0.5 * sin(clock * 4.4)
		draw_rect(Rect2(0, 0, 480, 3), Color(0.90, 0.44, 0.26, 0.16 * (0.55 + 0.45 * pulse)))

# ---------------------------------------------------------------- 篮子

func _basket_origin() -> Vector2:
	return Vector2(body_x, RIM_Y) + Vector2(0, bob + hop + sink * 0.55) + _shake_offset() * 0.5

func _draw_basket_shadow() -> void:
	var lift := maxf(0.0, hop) + maxf(0.0, sink) * 0.4
	Paint.basket_shadow(self, _basket_origin(), basket_scale, lift)

func _draw_basket_back() -> void:
	var at := _basket_origin()
	var state := _cloth_color(activity)
	Paint.basket_back(self, at, basket_scale * (1.0 + swap_pulse * 0.02), lean)
	Paint.cloth_well(self, at, basket_scale * (1.0 + swap_pulse * 0.02), lean, state)

## 篮里的种子：越靠后越小、越暗，形成堆叠的深度。
func _draw_caught() -> void:
	if caught.is_empty():
		return
	var at := _basket_origin()
	var scale := basket_scale
	for i in range(caught.size()):
		var entry: Dictionary = caught[i]
		var age := float(entry.age)
		var fade := clampf((2.6 - age) / 0.6, 0.0, 1.0)
		var settle := clampf(age / 0.18, 0.0, 1.0)
		var slot := i - float(caught.size() - 1) * 0.5
		var back := 1.0 - clampf(absf(slot) / 2.0, 0.0, 1.0) * 0.18
		var pos := at + Vector2(slot * 10.0 * scale, (1.0 - (1.0 - settle) * 9.0) * scale)
		Paint.seed_at(self, pos, int(entry.kind), slot * 0.35, scale * (0.30 + 0.05 * settle) * back, fade)

func _draw_basket_front() -> void:
	var at := _basket_origin()
	var state := _cloth_color(activity)
	Paint.basket_front(self, at, basket_scale, lean)
	Paint.cloth_drape(self, at, basket_scale, lean, state)
	# 颜色状态：口沿上一圈柔和的状态光，红/绿/金各一种，快速移动时也能读出来。
	var tint: Color = Paint.RED if state == 0 else (Paint.GREEN if state == 1 else Paint.GOLD)
	var strength := 0.22 + swap_pulse * 1.8 + catch_flash * 0.5 + (0.55 if state == 2 else 0.0)
	Paint.rim_light(self, at, basket_scale, tint, strength)

# ---------------------------------------------------------------- 种子

func _draw_seeds() -> void:
	var a := activity
	var offset := _shake_offset() * 0.4
	for seed in a.seeds:
		var at := Vector2(seed.x, seed.y) + offset
		var alpha := clampf(float(seed.t) / 0.16, 0.0, 1.0)
		if float(seed.y) > C.CATCH_BOTTOM:
			alpha *= clampf((C.MISS_Y - float(seed.y)) / 14.0, 0.0, 1.0)
		var sway := 0.0 if reduced else sin(float(seed.t) * 1.7 + float(seed.phase)) * 0.12
		var angle := float(seed.spin) * float(seed.t) * 0.38 + sway
		var kind := int(seed.kind)
		if kind == C.Kind.RAINBOW and not reduced:
			_draw_rainbow_trail(at, angle, alpha)
		Paint.seed_glow(self, at, kind, 1.0, alpha * 0.9)
		Paint.seed_at(self, at, kind, angle, 1.0, alpha)

## 彩虹种子的拖尾：几片很淡的彩光跟在后面，不改变轮廓判读。
func _draw_rainbow_trail(at: Vector2, angle: float, alpha: float) -> void:
	if alpha < 0.5:
		return
	for i in range(3):
		var off := Vector2(-angle * 5.0 * float(i + 1), -10.0 * float(i + 1) - 2.0)
		var r := 9.0 - float(i) * 2.2
		var tint: Color = [Color(1.0, 0.72, 0.78), Color(0.72, 0.92, 0.78), Color(0.78, 0.80, 1.0)][i]
		draw_texture_rect(Paint.TEX_DOT, Rect2(at.x + off.x - r, at.y + off.y - r, r * 2, r * 2), false,
			Color(tint, (0.26 - float(i) * 0.07) * alpha))

func _draw_fliers(offset: Vector2) -> void:
	for flier in fliers:
		if float(flier.life) <= 0.0:
			continue
		var t := clampf(float(flier.age) / maxf(0.001, float(flier.life)), 0.0, 1.0)
		var from: Vector2 = flier.from
		var to: Vector2 = flier.to
		var ctrl := from + Vector2((to.x - from.x) * 0.25, -5.0)
		var pos := from.lerp(ctrl, t).lerp(ctrl.lerp(to, t), t) + offset
		var scale := lerpf(1.0, 0.62, ease(t, 0.5))
		var alpha := lerpf(1.0, 0.0, maxf(0.0, (t - 0.68) / 0.32))
		Paint.seed_at(self, pos, int(flier.kind), float(flier.spin) + t * 1.6, scale, alpha)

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
		draw_rect(FIELD, Color(0.72, 0.24, 0.20, 0.08 * hurt_tint))
	if flash > 0.0:
		draw_rect(FIELD, Color(1.0, 0.94, 0.74, 0.10 * flash))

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
		var extent := 28.0 * float(sprite.scale) * lerpf(0.7, 1.0, minf(1.0, t * 3.0))
		var alpha := 1.0 - maxf(0.0, (t - 0.6) / 0.4)
		draw_texture_rect_region(_spark_frames,
			Rect2(Vector2(sprite.at) + offset - Vector2(extent, extent) * 0.5, Vector2(extent, extent)),
			Rect2(frame * 128, 0, 128, 128), Color(1, 1, 1, alpha * 0.9))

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
				draw_arc(at, radius, 0, TAU, 28, Color(tint, (1.0 - t) * 0.7), 2.2, true)
			1:
				var r := float(particle.psize) * 2.6
				draw_texture_rect(Paint.TEX_DOT, Rect2(at.x - r, at.y - r, r * 2, r * 2), false,
					Color(tint, alpha))
			2:
				draw_line(at, at + Vector2(particle.velocity).normalized() * 4.0, Color(tint, alpha), 1.6, true)
			5:
				# 叶片：小梭形贴图，边转边飘
				var dir := Vector2(particle.velocity).normalized()
				var extent := 7.0
				draw_set_transform(at, atan2(dir.y, dir.x) + PI * 0.5, Vector2(1.0, 1.0))
				draw_texture_rect(Paint.TEX_PETAL, Rect2(-extent * 0.4, -extent * 0.6, extent * 0.8, extent * 1.2),
					false, Color(tint, alpha * 0.95))
				draw_set_transform(Vector2.ZERO)
			_:
				# 碎屑：一点柔光，不用多边形
				var r2 := float(particle.psize) * 1.6
				draw_texture_rect(Paint.TEX_DOT, Rect2(at.x - r2, at.y - r2, r2 * 2, r2 * 2), false,
					Color(tint, alpha * 0.9))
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
			fsize = int(round(float(popup.fsize) * (1.24 - 0.24 * (t / 0.16))))
		_outlined(str(popup.text), at, fsize, Color(popup.tint, alpha), Color(1.0, 0.99, 0.93, alpha * 0.95), 1.5)

# ---------------------------------------------------------------- 连击与提示

## 连击：贴在右侧，避开中央下落带。字号、颜色、叶片装饰随段位递进。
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
	var sizes := [25.0, 28.0, 32.0, 36.0, 40.0]
	var tints := [Color("3b3026"), Color("6b451c"), Color("8a5312"), Color("a86a12"), Color("b8721a")]
	var fsize := int(round(sizes[clampi(tier_index, 0, 4)] * combo_scale))
	var tint: Color = tints[clampi(tier_index, 0, 4)]
	var alpha := combo_alpha
	var right := 462.0
	var baseline := 176.0 + offset.y
	alpha = clampf(alpha * 1.6, 0.0, 1.0)
	# 奶油柔光底：保证数字压在任何背景上都读得清，但不做成卡片
	var gw := 54.0 + float(fsize) * 0.5
	draw_texture_rect(Paint.TEX_GLOW, Rect2(right - gw, baseline - fsize * 0.8 - gw * 0.3,
		gw * 2.0, gw * 1.4), false, Color(1.0, 0.98, 0.90, 0.42 * alpha))
	if tier_index >= 3:
		var glow := 0.5 + 0.5 * sin(clock * 4.2)
		var r := float(fsize) * 1.2
		draw_texture_rect(Paint.TEX_GLOW, Rect2(right - r, baseline - fsize * 0.7 - r * 0.5,
			r * 2.0, r * 1.6), false, Color(1.0, 0.82, 0.40, 0.20 * alpha * (0.6 + 0.4 * glow)))
		_left_leaf(Vector2(right - _text_width(str(value), fsize, true) - 9.0, baseline - fsize * 0.34),
			1.0 + float(tier_index - 3) * 0.12, alpha)
	_outlined("连击", Vector2(right, baseline - fsize - 4.0), 9.0,
		Color(0.32, 0.23, 0.13, alpha), Color(1.0, 0.985, 0.93, alpha * 0.95), 1.1, true)
	_outlined(str(value), Vector2(right, baseline), fsize, Color(tint, alpha),
		Color(1.0, 0.985, 0.93, alpha * 0.98), 1.4, true)
	if combo_title_time > 0.0 and not combo_title.is_empty():
		var ta := minf(1.0, combo_title_time * 2.0) * alpha
		_outlined(combo_title, Vector2(right, baseline + 15.0), 9.5,
			Color(0.42, 0.28, 0.12, ta), Color(1.0, 0.98, 0.90, ta * 0.9), 1.0, true)

## 一片小叶子：连击段位装饰，也用作状态条的图标。
func _left_leaf(at: Vector2, scale: float, alpha: float) -> void:
	draw_set_transform(at, -0.6, Vector2(scale, scale))
	draw_texture_rect(Paint.TEX_PETAL, Rect2(-4.0, -9.0, 8.0, 18.0), false, Color(0.42, 0.62, 0.30, alpha * 0.95))
	draw_set_transform(Vector2.ZERO)

func _ribbon_style(id: String) -> StyleBoxTexture:
	if ribbon_styles.has(id):
		return ribbon_styles[id]
	var base := Journal.style(id)
	if base == null:
		return null
	var copy := base.duplicate() as StyleBoxTexture
	ribbon_styles[id] = copy
	return copy

## 提示：彩带位于 HUD 下方，绘在种子层之后让下落种子留在前景。
func _is_harvest_banner() -> bool:
	return banner_kind in ["harvest", "finale"]

func _banner_metrics() -> Dictionary:
	var alpha := minf(1.0, banner_time * 2.4) * minf(1.0, (banner_life - banner_time) * 8.0 + 0.2)
	var punch := 1.0 + banner_punch * 0.10
	var tint := INK
	var ribbon_id := "scene/seed/seed_ribbon_leaf"
	match banner_kind:
		"harvest":
			tint = Color("8a4b10")
			ribbon_id = "scene/seed/seed_ribbon_gold"
		"finale":
			tint = Color("93400e")
			ribbon_id = "scene/seed/seed_ribbon_gold"
		"reward":
			tint = Color("7a5a18")
			ribbon_id = "scene/seed/seed_ribbon_gold"
		"warn":
			tint = Color("7a3c26")
			ribbon_id = "scene/seed/seed_ribbon_rose"
		"combo":
			tint = Color("7a5218")
			ribbon_id = "scene/seed/seed_ribbon_leaf"
	var fsize := int(round(18.0 * punch))
	if _is_harvest_banner():
		fsize = int(round(20.0 * punch))
	var rw := clampf(maxf(200.0, _text_width(banner, fsize, true) + 72.0), 200.0, 340.0)
	return {
		"alpha": alpha,
		"tint": tint,
		"ribbon_id": ribbon_id,
		"fsize": fsize,
		"rw": rw,
	}

func _draw_banner_ribbon(m: Dictionary) -> void:
	var ribbon := _ribbon_style(str(m.ribbon_id))
	if ribbon != null:
		ribbon.modulate_color = Color(1.0, 1.0, 1.0, float(m.alpha))
		draw_style_box(ribbon, Rect2(240.0 - float(m.rw) * 0.5, 58.0, float(m.rw), 44.0))

func _draw_harvest_banner_ribbon() -> void:
	if banner_time <= 0.0 or banner.is_empty() or not _is_harvest_banner():
		return
	_draw_banner_ribbon(_banner_metrics())

func _draw_banner_foreground() -> void:
	if banner_time <= 0.0 or banner.is_empty():
		return
	var m := _banner_metrics()
	if not _is_harvest_banner():
		_draw_banner_ribbon(m)
	var alpha: float = m.alpha
	var at := Vector2(240.0, 82.5)
	_outlined(banner, at, int(m.fsize), Color(m.tint, alpha), Color(1.0, 0.99, 0.95, alpha * 0.98), 2.2)
	if not banner_sub.is_empty():
		_outlined(banner_sub, Vector2(240.0, 108.0), 10.5,
			Color(0.28, 0.20, 0.13, alpha * 0.98), Color(1.0, 0.99, 0.95, alpha * 0.96), 1.6)

# ---------------------------------------------------------------- HUD

func _draw_hud() -> void:
	var a := activity
	_stage_card(a)
	_timer_dial(a)
	_score_card(a)

## 左上：阶段与阶段进度。奶油纸卡片贴图，四个点表示走到第几段。
func _stage_card(a: Dictionary) -> void:
	var card_tex := Journal.texture("scene/seed/seed_card_stage")
	if card_tex != null:
		draw_texture_rect(card_tex, Rect2(8, 6, 136, 44), false)
	else:
		Paint.card(self, Rect2(10, 8, 132, 38), 12, Color(1.0, 0.995, 0.97, 0.94), Paint.BORDER, 4)
	var stage_no := C.stage_of(int(a.stage))
	copy("阶段 %d / %d" % [stage_no, C.STAGE_COUNT], Vector2(21, 21), 8.5, MUTED)
	var info := C.stage(stage_no)
	draw_string(_bold(), Vector2(21, 37), str(info.name),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	for i in range(C.STAGE_COUNT):
		var at := Vector2(104.0 + float(i) * 8.4, 17.0)
		var done := stage_no > i
		var current := stage_no == i + 1
		if done:
			draw_circle(at, 2.5, Color(0.86, 0.74, 0.50, 0.9), true, -1.0, true)
		elif current:
			draw_circle(at, 3.2, Paint.GOLD, true, -1.0, true)
			draw_circle(at + Vector2(-0.7, -0.8), 1.1, Color(1, 0.99, 0.92, 0.95), true, -1.0, true)
		else:
			draw_circle(at, 2.2, Color(0.78, 0.73, 0.63, 0.5), true, -1.0, true)

## 中央：剩余时间。圆章贴图 + 进度细弧。
func _timer_dial(a: Dictionary) -> void:
	var hunting := Rules.harvest_active(a)
	var center := Vector2(240, 29)
	var radius := 23.0
	var badge_tex := Journal.texture("scene/seed/seed_timer_badge_harvest" if hunting else "scene/seed/seed_timer_badge")
	if badge_tex != null:
		draw_texture_rect(badge_tex, Rect2(center.x - 28.0, center.y - 27.0, 56.0, 56.0), false)
	else:
		Paint.soft_shadow(self, center + Vector2(0, 2), 24, 22, Color(0.24, 0.20, 0.12, 0.18), 2)
		draw_circle(center, radius, Color(1.0, 0.995, 0.97, 0.95), true, -1.0, true)
		draw_arc(center, radius - 0.6, 0, TAU, 44, Color(Paint.BORDER, 0.95), 1.2, true)
	var left := maxf(0.0, float(a.duration) - float(a.elapsed))
	var ratio := clampf(left / maxf(1.0, float(a.duration)), 0.0, 1.0)
	var ring: Color = Paint.LEAF if left > 12.0 else Paint.RED
	var label := "剩余"
	var text := "%d" % int(ceil(left))
	if hunting:
		ring = Paint.GOLD
		label = "丰收"
		text = "%.1f" % Rules.harvest_left(a)
	elif left <= 12.0:
		ring = Paint.RED
		var pulse := 0.5 + 0.5 * sin(clock * 2.6)
		draw_arc(center, radius + 2.0, 0, TAU, 40, Color(Paint.RED, 0.10 + 0.14 * pulse), 2.0, true)
	draw_arc(center, radius - 3.4, -PI * 0.5, -PI * 0.5 + TAU * ratio, 40, Color(ring, 0.9), 2.4, true)
	copy_centered(label, Vector2(center.x, 21), 7.0, Color(0.40, 0.34, 0.25, 0.85))
	var size := 15 if hunting else 16
	draw_string(_bold(), Vector2(center.x - _text_width(text, size, true) * 0.5, 38), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)

## 右上：得分 + 补给目标进度。目标条凹槽已绘在卡片贴图里，此处只画金色填充。
func _score_card(a: Dictionary) -> void:
	var card_tex := Journal.texture("scene/seed/seed_card_score")
	if card_tex != null:
		draw_texture_rect(card_tex, Rect2(336, 6, 136, 44), false)
	else:
		Paint.card(self, Rect2(338, 8, 132, 38), 12, Color(1.0, 0.995, 0.97, 0.94), Paint.BORDER, 4)
	var low: int = int(C.COIN_GOALS[0])
	var high: int = int(C.COIN_GOALS[C.COIN_GOALS.size() - 1])
	var score := int(a.score)
	var target := low
	var progress := clampf(float(score) / float(maxi(1, low)), 0.0, 1.0)
	if score >= high:
		target = high
		progress = 1.0
	elif score >= low:
		target = high
		progress = clampf(float(score - low) / float(maxi(1, high - low)), 0.0, 1.0)
	copy("得分", Vector2(349, 23), 8.5, MUTED)
	var shown := int(round(score_shown))
	var text := str(shown)
	var tint := INK
	if score < shown:
		tint = Paint.RED
	var w := _text_width(text, 20, true)
	draw_string(_bold(), Vector2(459 - w, 33), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, tint)
	copy("目标 %d" % target, Vector2(349, 42), 7.5, Color(0.44, 0.36, 0.26, 0.8))
	var bar := Rect2(392, 38.5, 66, 3)
	if card_tex == null:
		draw_rect(bar, Color(0.87, 0.82, 0.71, 0.9))
	if progress > 0.01:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y)), Paint.GOLD)

# ---------------------------------------------------------------- 状态条

## 底部：奶油白状态条贴图 —— 当前颜色 / 丰收能量 / 功能按钮。
func _draw_bar() -> void:
	var a := activity
	var hunting := Rules.harvest_active(a)
	var bar_tex := Journal.texture("scene/seed/seed_bar")
	if bar_tex != null:
		draw_texture_rect(bar_tex, Rect2(9, 345, 462, 53), false)
	else:
		Paint.card(self, Rect2(12, 348, 456, 44), 16, Color(1.0, 0.99, 0.96, 0.93), Paint.BORDER, 6)
	# 左：当前颜色。整块色块在凹座内填色，叠外框贴图，再放种子图标。
	var state := _cloth_color(a)
	var tint: Color = Paint.RED if state == 0 else (Paint.GREEN if state == 1 else Paint.GOLD)
	var chip := Rect2(24, 355, 34, 30)
	var chip_frame := Journal.texture("scene/seed/seed_chip_frame")
	if chip_frame != null:
		Paint.card(self, chip.grow(-1.0), 10, tint, Color.TRANSPARENT, 0, 0)
		draw_texture_rect(chip_frame, Rect2(22, 353, 38, 35), false)
	else:
		Paint.card(self, chip, 11, tint, tint.darkened(0.22), 0, 1)
	var icon_kind := C.Kind.RAINBOW if hunting else (C.Kind.RED if state == 0 else C.Kind.GREEN)
	Paint.seed_at(self, chip.get_center() + Vector2(0, 1), icon_kind, -0.06, 0.98, 1.0)
	var title := "红色种子" if state == 0 else "绿色种子"
	if hunting:
		title = "任意颜色"
	elif state == 1:
		title = "绿色种子"
	draw_string(_bold(), Vector2(66, 370), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12.5, INK)
	copy("左键 / 空格" if not hunting else "丰收中", Vector2(66, 383), 8.5, Color(0.40, 0.33, 0.24, 0.85))
	_energy_meter(a, hunting)

## 丰收能量：九枚芽苞贴在 seed_bar 烘焙好的藤蔓上；满格时末格点亮光晕贴图。
func _energy_meter(a: Dictionary, hunting: bool) -> void:
	var need := C.energy_need(int(a.harvests))
	var ratio := clampf(energy_shown / maxf(1.0, need), 0.0, 1.0)
	if hunting:
		ratio = clampf(Rules.harvest_left(a) / maxf(0.1, Rules.harvest_duration(a)), 0.0, 1.0)
	var x0 := 150.0
	var x1 := 304.0
	var y := 374.0
	copy("丰收能量" if not hunting else "丰收倒计时", Vector2(x0, 361), 8.5, Color(0.40, 0.33, 0.24, 0.85))
	var hint := "还需 %d 颗" % C.catches_left(energy_shown, int(a.harvests))
	if hunting:
		hint = "已接 %d 颗" % int(a.harvest.count)
	elif Rules.harvest_final(a):
		hint = "终局丰收即将开始"
	var hw := _text_width(hint, 8.5)
	copy(hint, Vector2(x1 - hw, 361), 8.5, Color(0.44, 0.36, 0.26, 0.8))
	var cells := C.ENERGY_CELLS
	var span := x1 - x0
	var tex_empty := Journal.texture("scene/seed/seed_bead_empty")
	var tex_filled := Journal.texture("scene/seed/seed_bead_filled")
	var tex_glow := Journal.texture("scene/seed/seed_bead_glow")
	for i in range(cells):
		var t := float(i) / float(maxi(1, cells - 1))
		var at := Vector2(x0 + span * t, y + sin(t * PI * 2.0) * 0.9)
		var fill := clampf(ratio * float(cells) - float(i), 0.0, 1.0)
		if tex_empty != null:
			draw_texture_rect(tex_empty, Rect2(at.x - 7.0, at.y - 7.0, 14.0, 14.0), false)
		if fill > 0.02 and tex_filled != null:
			var s := 0.75 + 0.25 * fill
			draw_texture_rect(tex_filled, Rect2(at.x - 8.0 * s, at.y - 10.0 * s, 16.0 * s, 16.0 * s), false)
	if ratio >= 0.995 and tex_glow != null:
		var pulse := 0.5 + 0.5 * sin(clock * 3.4)
		draw_texture_rect(tex_glow, Rect2(x1 - 13.0, y - 13.0, 26.0, 26.0), false,
			Color(1.0, 1.0, 1.0, 0.72 + 0.28 * pulse))

## 开局倒计时：压暗 + 标题 + 大字，不用面板。
func _draw_curtain() -> void:
	var a := activity
	var ready := float(a.ready_for)
	if ready <= 0.0:
		return
	draw_rect(FIELD, Color(0.16, 0.16, 0.10, 0.34))
	_outlined("接种子", Vector2(240, 150), 27, Color(Paint.CREAM), Color(0.22, 0.17, 0.10, 0.72), 2.0)
	_outlined("接住和篮子同色的种子 · 连击蓄满丰收能量", Vector2(240, 174), 10.5,
		Color(1.0, 0.99, 0.94, 0.98), Color(0.24, 0.18, 0.11, 0.6), 1.1)
	_outlined("鼠标 / A D 移动 · 左键 / 空格换色 · P 暂停", Vector2(240, 192), 9.5,
		Color(1.0, 0.97, 0.90, 0.92), Color(0.24, 0.18, 0.11, 0.5), 1.0)
	var count := int(ceil(ready))
	var pulse := 1.0
	if not reduced:
		pulse = 1.0 + 0.06 * sin(clock * 8.0)
	_outlined(str(count), Vector2(240, 252), int(42 * pulse), Color("8a5312"),
		Color(1.0, 0.99, 0.94, 0.95), 2.2)

func _draw_pause() -> void:
	var a := activity
	if a.is_empty() or not bool(a.get("paused", false)) or bool(a.get("ended", false)):
		return
	draw_rect(Rect2(12, 55, 456, 286), Color(0.14, 0.11, 0.07, 0.42))
	var card := Rect2(120, 152, 240, 92)
	Paint.card(self, card, 12, Color("fff8e9"), Paint.BORDER, 5, 1)
	draw_string(_bold(), Vector2(240 - _text_width("暂停", 20, true) * 0.5, 184), "暂停", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
	copy_centered("按 P 或点击暂停键继续", Vector2(240, 208), 11, INK_SOFT)
	var left_sec := int(ceil(maxf(0.0, float(a.get("duration", C.DURATION)) - float(a.get("elapsed", 0.0)))))
	copy_centered("剩余 %d 秒 · 最高连击 ×%d" % [left_sec, int(a.get("best_combo", 0))], Vector2(240, 229), 11, Color("6f8f4f"))

# ---------------------------------------------------------------- text

func _bold() -> Font:
	return bold_font if bold_font != null else font

func copy(text: String, at: Vector2, fsize: int, tint: Color = INK) -> void:
	if font == null:
		return
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tint)

func copy_centered(text: String, at: Vector2, fsize: int, tint: Color) -> void:
	if font == null:
		return
	var w := _text_width(text, fsize)
	draw_string(font, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tint)

func _text_width(text: String, fsize: int, bold: bool = false) -> float:
	var face: Font = _bold() if bold else font
	if face == null:
		return float(text.length()) * float(fsize) * 0.6
	return face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x

## 描边文字：先画一圈外描边再画字心。align_right 时 at.x 是右边界。
func _outlined(text: String, at: Vector2, fsize: int, fill: Color, outline: Color,
		width: float = 1.4, align_right: bool = false) -> void:
	if font == null:
		return
	var face: Font = _bold()
	var w: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var base := Vector2(at.x - w, at.y) if align_right else Vector2(at.x - w * 0.5, at.y)
	var offsets := [Vector2(-width, 0), Vector2(width, 0), Vector2(0, -width), Vector2(0, width),
		Vector2(-width * 0.7, -width * 0.7), Vector2(width * 0.7, width * 0.7)]
	for dir in offsets:
		draw_string(face, base + dir, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, outline)
	draw_string(face, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, fill)
