extends Control
## 接种子「丰收果园」表现层。规则全部在 s5_seed_rules.gd，这里只画场景、
## 回放事件、处理手感。
##
## 美术基于已登记位图 + CanvasItem 绘本增强（零新增磁盘贴图）：
##   背景插画 + 四农时天色 + 可视化风丝 + 顶部摇曳树冠（含 0.35s 抖枝预告）；
##   竹篮四层联动弹性形变（squash）+ 翻边双编码绣章 + 16 颗满筐堆叠；
##   达标大弧线飞币、刹那换色双色光环、擦刺微风弧、封篮满载礼炮与连击震碎残影。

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

const MAX_PARTICLES := 160
const MAX_POPS := 20
const MAX_SPARKS := 12
const MAX_FLIERS := 14
const MAX_COINS := 12
const MAX_CAUGHT := 16
const CANOPY_WARN := 0.35
const SPARK_SHEET := "res://assets/garden_guard_s5/fx/catch_spark.png"
const BACKDROP := "res://assets/garden_guard_s5_seed_v2/backdrop.png"

## 满筐 16 颗堆叠槽位（x_offset, y_offset, rot, scale_mult）：底排 6 → 中排 5 → 顶排 5。
const CAUGHT_SLOTS := [
	[-26.0, 6.0, -0.35, 0.31], [-15.5, 6.5, -0.18, 0.32], [-5.0, 7.0, -0.05, 0.32],
	[5.5, 7.0, 0.08, 0.32], [16.0, 6.5, 0.20, 0.32], [26.0, 6.0, 0.36, 0.31],
	[-21.0, 1.0, -0.26, 0.33], [-10.5, 1.5, -0.12, 0.34], [0.0, 2.0, 0.03, 0.34],
	[10.5, 1.5, 0.14, 0.34], [21.0, 1.0, 0.28, 0.33],
	[-15.5, -4.0, -0.20, 0.34], [-7.5, -4.5, -0.08, 0.35], [0.5, -5.0, 0.02, 0.36],
	[8.5, -4.5, 0.12, 0.35], [16.0, -4.0, 0.22, 0.34],
]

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
var grazes: Array = []

## 篮内满筐果堆（最多 16 颗，纯装饰不参与判定）。
var caught: Array = []

## 顶部树冠 0.35s 预告缓存与抖枝落叶去重。
var canopy_alerts: Array = []
var canopy_leaf_cd: Dictionary = {}

var warm := 0.0
var warm_target := 0.0
var stage_blend := 1.0
var wind_visual := 1.0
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

## 连击与断连震碎残影
var combo_scale := 1.0
var combo_scale_v := 0.0
var combo_alpha := 0.0
var last_combo := 0
var combo_flash := 0.0
var combo_halve_flash := 0.0
var broken_combo := 0
var broken_combo_time := 0.0

## 90s 封篮礼炮
var finish_salvo := 0.0
var finish_wave_timer := 0.0
var finish_waves_left := 0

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
var energy_cell := 0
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
	energy_cell = _energy_cells_filled(a)
	stage_seen = int(a.stage)
	stage_blend = float(C.stage_of(int(a.stage)))
	wind_visual = float(a.get("wind_dir", 1.0))
	last_color = int(a.color)
	last_combo = int(a.combo)
	body_x = float(a.pet_x)
	tier = _rank(a)
	caught.clear()
	canopy_alerts.clear()
	canopy_leaf_cd.clear()
	grazes.clear()
	broken_combo = 0
	broken_combo_time = 0.0
	combo_halve_flash = 0.0
	finish_salvo = 0.0
	finish_waves_left = 0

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
			"kind": 0, "spin": 0.0, "done": false, "heavy": false, "king": false, "points": 1})
	for i in range(MAX_COINS):
		coins.append({"age": 0.0, "life": 0.0, "from": Vector2.ZERO, "ctrl": Vector2.ZERO,
			"delay": 0.0, "landed": false, "idx": 0})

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
	_tick_canopy(a, dt)
	_tick_finish_salvo(dt)
	var phase := int(a.harvest.phase)
	var hunting: bool = phase == 1 or phase == 2
	warm_target = 1.0 if hunting else (0.3 if phase == 3 else 0.0)
	warm = move_toward(warm, warm_target, dt * (2.4 if reduced else 1.6))
	var target_stage := float(C.stage_of(int(a.stage)))
	stage_blend = move_toward(stage_blend, target_stage, dt * (6.0 if reduced else 0.9))
	wind_visual = move_toward(wind_visual, float(a.get("wind_dir", 1.0)), dt * 2.5)
	var scale_target := 1.04 if hunting else 1.0
	basket_scale = move_toward(basket_scale, scale_target, dt * (18.0 if reduced else 6.0))
	energy_shown = move_toward(energy_shown, float(a.energy), dt * (900.0 if reduced else 150.0))
	score_shown = move_toward(score_shown, float(a.score), dt * maxf(60.0, absf(float(a.score) - score_shown) * 7.0))
	stage_seen = int(a.stage)
	# 每多点亮一颗芽苞播递增叮咚音（不再 % 25 == 0 哑火）。
	if hunting:
		energy_cell = 0
	else:
		var now_cell := _energy_cells_filled(a)
		if now_cell > energy_cell:
			_audio("energy", now_cell)
		energy_cell = now_cell
	if int(a.color) != last_color:
		last_color = int(a.color)
		swap_pulse = 1.0
		_audio("switch_green" if last_color == 1 else "switch_red", last_color)
	if int(a.combo) != last_combo:
		if int(a.combo) > last_combo:
			combo_scale_v += 3.4
		elif int(a.combo) == 0 and last_combo >= 3 and broken_combo_time <= 0.0:
			_trigger_combo_shatter(last_combo)
		last_combo = int(a.combo)
	combo_alpha = move_toward(combo_alpha, 1.0 if int(a.combo) >= 3 else 0.0, dt * 7.0)
	swap_pulse = maxf(0.0, swap_pulse - dt * 9.0)
	hurt_tint = maxf(0.0, hurt_tint - dt * 2.6)
	catch_flash = maxf(0.0, catch_flash - dt * 5.0)
	shake = maxf(0.0, shake - dt * 5.2)
	flash = maxf(0.0, flash - dt * 4.0)
	banner_time = maxf(0.0, banner_time - dt)
	combo_title_time = maxf(0.0, combo_title_time - dt)
	banner_punch = move_toward(banner_punch, 0.0, dt * 3.2)
	broken_combo_time = maxf(0.0, broken_combo_time - dt)
	combo_halve_flash = maxf(0.0, combo_halve_flash - dt * 1.8)
	glow_pulse += dt
	sprint_seen = float(a.duration) - float(a.elapsed) <= 12.0 and not a.ended
	var rank := _rank(a)
	if rank > tier:
		_fly_coins(rank - tier)
		_popup("目标达成!", Vector2(400.0, 56.0), 13, Paint.GOLD_DEEP, true)
	tier = rank
	_dress_toolbar()
	queue_redraw()

func _energy_cells_filled(a: Dictionary) -> int:
	var need := C.energy_need(int(a.harvests))
	var ratio := clampf(float(a.energy) / maxf(1.0, need), 0.0, 1.0)
	return clampi(int(floor(ratio * float(C.ENERGY_CELLS) + 0.0001)), 0, C.ENERGY_CELLS)

## 顶部 0.35s 抖枝预告：实时扫描 a.queue，提前抖枝 + 飘落 1~2 片绿叶 + 亮起对应色光苞。
func _tick_canopy(a: Dictionary, dt: float) -> void:
	canopy_alerts.clear()
	for key in canopy_leaf_cd.keys():
		var left := float(canopy_leaf_cd[key]) - dt
		if left <= 0.0:
			canopy_leaf_cd.erase(key)
		else:
			canopy_leaf_cd[key] = left
	var queue: Array = a.get("queue", [])
	for entry in queue:
		if not entry is Dictionary:
			continue
		var wait := float(entry.get("t", 9.0))
		if wait <= CANOPY_WARN:
			var ax := float(entry.get("x", 240.0))
			var kind := int(entry.get("kind", 0))
			var is_king := bool(entry.get("king", false))
			var progress := clampf(1.0 - wait / CANOPY_WARN, 0.0, 1.0)
			canopy_alerts.append({"x": ax, "kind": kind, "p": progress, "king": is_king})
			if not reduced:
				var bucket := int(round(ax / 24.0))
				if not canopy_leaf_cd.has(bucket):
					canopy_leaf_cd[bucket] = 0.42
					_canopy_leaf_drop(Vector2(ax, 66.0), 2 if is_king else 1)

func _canopy_leaf_drop(at: Vector2, count: int) -> void:
	var spawned := 0
	for particle in particles:
		if spawned >= count:
			break
		if float(particle.life) > 0.0:
			continue
		particle.kind = 5
		particle.age = 0.0
		particle.life = 0.85 + 0.25 * float(spawned)
		particle.at = at + Vector2((float(spawned) - 0.5) * 10.0, 0.0)
		particle.velocity = Vector2(wind_visual * 18.0 + (float(spawned) - 0.5) * 24.0, 12.0 + float(spawned) * 10.0)
		particle.spin = 2.6 if spawned % 2 == 0 else -2.6
		particle.turn = float(spawned) * 1.4
		particle.psize = 2.8
		particle.tint = Color("7fb552") if spawned % 2 == 0 else Color("a8cc68")
		spawned += 1

func _tick_finish_salvo(dt: float) -> void:
	if finish_salvo <= 0.0:
		return
	finish_salvo = maxf(0.0, finish_salvo - dt)
	finish_wave_timer -= dt
	if finish_waves_left > 0 and finish_wave_timer <= 0.0:
		finish_waves_left -= 1
		finish_wave_timer = 0.24
		var center := _basket_origin() + Vector2(0.0, -14.0)
		if reduced:
			_ring(center, Paint.GOLD, 2.2)
			_burst(center, Color("ffe294"), 6, 0)
			finish_waves_left = 0
		else:
			var offsets := [Vector2(-60, -70), Vector2(60, -78), Vector2(0, -104)]
			var origin: Vector2 = center + offsets[finish_waves_left % offsets.size()]
			origin.x = clampf(origin.x, 76.0, 404.0)
			origin.y = clampf(origin.y, 110.0, 250.0)
			_salvo_burst(origin, 14)
			_ring(origin, Paint.GOLD, 1.45)

func _salvo_burst(at: Vector2, count: int) -> void:
	var palette := [Color("ffcf56"), Color("e86b58"), Color("78ba5c"), Color("fff0a8"), Color("f59cb8")]
	var spawned := 0
	for particle in particles:
		if spawned >= count:
			break
		if float(particle.life) > 0.0:
			continue
		var ang := -PI * 0.5 + (float(spawned) / float(maxi(1, count - 1)) - 0.5) * 2.5
		var spd := 68.0 + 48.0 * float((spawned * 5) % 4)
		particle.kind = 6
		particle.age = 0.0
		particle.life = 0.72 + 0.18 * float(spawned % 3)
		particle.at = at
		particle.velocity = Vector2.from_angle(ang) * spd
		particle.spin = 4.0 if spawned % 2 == 0 else -4.0
		particle.turn = float(spawned) * 0.7
		particle.psize = 3.2
		particle.tint = palette[spawned % palette.size()]
		spawned += 1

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
	var want_lean := 0.0 if reduced else clampf(-velocity * 0.00016, -0.055, 0.055)
	lean = lerpf(lean, want_lean, minf(1.0, dt * 10.0))
	bob = 0.0 if reduced else sin(clock * 1.9) * 0.6
	hop_v += (-hop * 240.0 - hop_v * 19.0) * dt
	hop = clampf(hop + hop_v * dt, -3.5, 6.5)
	squash_v += (-(squash - 1.0) * 300.0 - squash_v * 21.0) * dt
	squash = clampf(squash + squash_v * dt, 0.86, 1.14)
	sink_v += (-sink * 210.0 - sink_v * 17.0) * dt
	sink = clampf(sink + sink_v * dt, -3.0, 9.0)
	combo_scale_v += (-(combo_scale - 1.0) * 220.0 - combo_scale_v * 18.0) * dt
	combo_scale = clampf(combo_scale + combo_scale_v * dt, 0.88, 1.42)
	glow_ring = maxf(0.0, glow_ring - dt * 1.1)
	combo_flash = maxf(0.0, combo_flash - dt * 3.2)

func _draw() -> void:
	if activity.is_empty():
		return
	draw_backdrop()
	_draw_wind_and_canopy()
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

func _basket_scale() -> float:
	return basket_scale * (1.0 + (0.0 if reduced else swap_pulse * 0.032))

func _basket_squash() -> float:
	return 1.0 if reduced else squash

# ---------------------------------------------------------------- events

func _play(event: Dictionary) -> void:
	var at := Vector2(event.x, event.y)
	var kind := int(event.color)
	var level := int(activity.combo)
	match str(event.kind):
		"catch":
			var is_perfect := bool(event.get("perfect", false))
			_launch_flier(at, _rim_point(event), kind, float(event.get("spin", 0.0)), false, false, int(event.value))
			_burst(at, Paint.seed_color(kind), 5 + mini(5, int(floor(float(level) / 5.0))), 0)
			if not is_perfect:
				_audio("catch", level)
			else:
				_audio("catch", level + 2)
			_flash_combo()
		"gold":
			var is_king := bool(event.get("king", false))
			_launch_flier(at, _rim_point(event), kind, float(event.get("spin", 0.0)), true, is_king, int(event.value))
			_spark(at, 1.55 if is_king else 1.2)
			_ring(at, Paint.GOLD, 1.65 if is_king else 1.0)
			if is_king:
				_ring(at, Color("fff0a6"), 1.05)
				_burst(at, Paint.GOLD, 18, 0)
				_leaf_burst(at, 7)
				shake = maxf(shake, 0.72)
				flash = maxf(flash, 0.65)
				_popup("金橡果王 +%d" % int(event.value), at + Vector2(0, -10), 19, Color("a85b08"), true)
				_audio("gold_king", level)
			else:
				_burst(at, Paint.GOLD, 12, 0)
				_popup("+%d" % int(event.value), at + Vector2(0, -6), 20, Paint.GOLD_DEEP, true)
				_audio("gold", level)
			_celebrate()
			_flash_combo()
		"perfect":
			# 刹那换色「妙手！」：双色花瓣光环 + 亮金提示 + 风铃泛音
			var c_main: Color = Paint.RED if kind == C.Kind.RED else Paint.GREEN
			var c_alt: Color = Paint.GREEN if kind == C.Kind.RED else Paint.RED
			_ring(at, c_main, 1.25)
			_ring(at, c_alt, 0.85)
			_burst(at, c_main.lightened(0.22), 5, 0)
			_burst(at, c_alt.lightened(0.22), 5, 0)
			_leaf_burst(at + Vector2(0, -4), 2)
			_popup("妙手! +%d" % int(event.value), Vector2(clampf(at.x, 66.0, 414.0), RIM_Y - 34.0),
				15, Color("b86f0c"), true)
			_audio("perfect", level)
			hop_v += 11.0
			squash_v -= 5.0
			_flash_combo()
		"near_miss":
			# 灵巧擦刺 Near-Miss：微风弧光 + 清脆风哨 + 灵巧提示
			var side := 1.0 if at.x >= float(activity.pet_x) else -1.0
			grazes.append({"at": at, "side": side, "age": 0.0, "life": 0.34})
			_burst(at, Color("8fd0a8"), 5, 0)
			_popup("灵巧 +%d" % int(event.value), Vector2(clampf(at.x, 62.0, 418.0), RIM_Y - 26.0),
				13, Color("3c7d52"), false)
			_audio("near_miss", 0)
		"hurt":
			hurt_tint = 1.0
			shake = 0.55 if kind != C.Kind.THORN else 0.82
			_popup("%d" % int(event.value), at + Vector2(0, -4), 17, Paint.RED_DEEP, true)
			_burst(at, Color("8d5b63"), 6, 2)
			_audio("thorn" if kind == C.Kind.THORN else "wrong", 0)
			_despair()
		"miss":
			if not bool(event.get("opt", false)):
				_burst(Vector2(event.x, 340), Color("a9a07a"), 4, 3)
				_popup("MISS", Vector2(clampf(float(event.x), 56.0, 424.0), 336.0), 11, Color("9e6258"), false)
				_audio("miss", 0)
		"combo":
			var val := int(event.value)
			if bool(event.get("halved", false)):
				combo_halve_flash = 0.72
				combo_scale_v -= 2.4
				_popup("连击减半", Vector2(clampf(float(activity.pet_x), 74.0, 406.0), RIM_Y - 30.0),
					13, Color("b36614"), true)
				_audio("halve", 0)
			elif val == 0:
				var prev := int(event.get("prev", last_combo))
				if prev >= 3:
					_trigger_combo_shatter(prev)
			elif val >= 5:
				combo_title = _combo_title(val)
				combo_title_time = 1.35
				_audio("combo", val)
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
			_leaf_burst(Vector2(activity.pet_x, RIM_Y), 5)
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
			# 芽苞递增叮咚已由 frame() 精确按格数触发，避免 % 25 哑火与重复发声。
			pass
		"finish":
			_audio("finish", 0)
			finish_salvo = 0.85
			finish_waves_left = 3
			finish_wave_timer = 0.0
			_celebrate()
			_popup("满载而归!", Vector2(clampf(float(activity.pet_x), 88.0, 392.0), RIM_Y - 46.0),
				19, Paint.GOLD_DEEP, true)

func _trigger_combo_shatter(prev: int) -> void:
	broken_combo = prev
	broken_combo_time = 0.48
	if not reduced:
		_burst(Vector2(442.0, 162.0), Color("b85d52"), 5, 2)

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

## 接住好东西：篮子向上一顶 + 弹性挤压回弹。
func _celebrate() -> void:
	hop_v += 22.0
	squash_v -= 7.5

## 接错：向下沉、压扁，再轻微晃一下。
func _despair() -> void:
	hop_v -= 9.0
	squash_v += 15.0
	sink_v += 15.0

func _flash_combo() -> void:
	combo_flash = 1.0

# ---------------------------------------------------------------- pools

func _spark(at: Vector2, scale: float) -> void:
	var slot: Dictionary = sparks[0]
	for sprite in sparks:
		if float(sprite.life) <= 0.0:
			slot = sprite
			break
	slot.age = 0.0
	slot.life = 0.34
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
		particle.life = 0.36 + 0.18 * float(spawned % 3)
		particle.at = at
		var spd := 30.0 + 24.0 * float((spawned * 7) % 5)
		particle.velocity = Vector2.from_angle(angle) * spd + Vector2(0.0, -24.0 if kind == 0 else 0.0)
		particle.spin = float(spawned % 5) - 2.0
		particle.turn = 0.0
		particle.psize = 1.8 + float(spawned % 3) * 0.7
		particle.tint = tint
		spawned += 1

func _leaf_burst(at: Vector2, count: int) -> void:
	if reduced:
		count = mini(count, 2)
	for i in range(count):
		for particle in particles:
			if float(particle.life) > 0.0:
				continue
			particle.kind = 5
			particle.age = 0.0
			particle.life = 0.92 + 0.28 * float(i % 3)
			particle.at = at + Vector2((float(i) - float(count - 1) * 0.5) * 6.0, 0)
			particle.velocity = Vector2((float(i) - float(count - 1) * 0.5) * 26.0, -54.0 - 12.0 * float(i % 3))
			particle.spin = 3.2 if i % 2 == 0 else -3.2
			particle.turn = float(i) * 1.1
			particle.psize = 3.0
			particle.tint = Color("8fb05f") if i % 2 == 0 else Color("d8cb6e")
			break

func _ring(at: Vector2, tint: Color, strength: float) -> void:
	for particle in particles:
		if float(particle.life) > 0.0:
			continue
		particle.kind = 4
		particle.age = 0.0
		particle.life = 0.52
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
	slot.life = 0.68 if heavy else 0.56
	slot.at = at + Vector2(0, -11.0 * float(stacked))
	slot.fsize = fsize
	slot.tint = tint
	slot.rise = 34.0 if heavy else 22.0
	slot.heavy = heavy

func _launch_flier(from: Vector2, to: Vector2, kind: int, spin: float, heavy: bool, king: bool, points: int) -> void:
	var slot: Dictionary = fliers[0]
	for flier in fliers:
		if float(flier.life) <= 0.0:
			slot = flier
			break
	slot.age = 0.0
	slot.life = 0.17 if heavy else 0.14
	slot.from = from
	slot.to = to
	slot.kind = kind
	slot.spin = spin
	slot.done = false
	slot.heavy = heavy
	slot.king = king
	slot.points = points

## 达标大弧线飞币：从当前篮口高弧飞向右上得分卡，每枚入账瞬间触发清脆金币音与金星。
func _fly_coins(tier_gain: int) -> void:
	var total := mini(MAX_COINS, maxi(1, tier_gain) * 4)
	var start := _basket_origin() + Vector2(0.0, -10.0)
	var target := Vector2(424.0, 24.0)
	var spawned := 0
	for coin in coins:
		if spawned >= total:
			break
		if float(coin.life) > 0.0:
			continue
		var spread := (float(spawned) - float(total - 1) * 0.5) * 18.0
		coin.age = 0.0
		coin.delay = 0.06 * float(spawned)
		coin.life = coin.delay + (0.42 if reduced else 0.68)
		coin.from = start + Vector2(spread * 0.4, 0.0)
		coin.ctrl = Vector2(clampf(lerpf(start.x, target.x, 0.35) + spread * 1.2, 60.0, 420.0),
			minf(start.y, target.y) + 46.0 - 110.0 - float(spawned % 2) * 24.0)
		coin.landed = false
		coin.idx = spawned
		spawned += 1

func _tick_effects(dt: float) -> void:
	for sprite in sparks:
		if float(sprite.life) > 0.0:
			sprite.age = float(sprite.age) + dt
			if float(sprite.age) >= float(sprite.life):
				sprite.life = 0.0
	for particle in particles:
		if float(particle.life) <= 0.0:
			continue
		particle.age = float(particle.age) + dt
		if float(particle.age) >= float(particle.life):
			particle.life = 0.0
			continue
		var pkind := int(particle.kind)
		# 修复粒子重力方向：Godot 2D 坐标系 Y 轴向下为正，重力应 + Vector2(0, pull) * dt！
		var pull := 165.0 if pkind == 0 else (95.0 if pkind == 5 else (130.0 if pkind == 6 else 0.0))
		var vel := Vector2(particle.velocity) + Vector2(0.0, pull) * dt
		if pkind == 5:
			vel.y = minf(vel.y, 76.0)
			vel.x = lerpf(vel.x, wind_visual * 16.0 + sin(float(particle.age) * 6.5 + float(particle.turn)) * 24.0,
				minf(1.0, dt * 3.5))
		elif pkind == 6:
			vel.x *= maxf(0.0, 1.0 - dt * 1.8)
			vel.y = minf(vel.y, 92.0)
		particle.velocity = vel
		particle.at = Vector2(particle.at) + vel * dt
		particle.turn = float(particle.turn) + float(particle.spin) * dt
	for popup in pops:
		if float(popup.life) > 0.0:
			popup.age = float(popup.age) + dt
			if float(popup.age) >= float(popup.life):
				popup.life = 0.0
	for graze in grazes:
		graze.age = float(graze.age) + dt
	grazes = grazes.filter(func(g): return float(g.age) < float(g.life))
	for coin in coins:
		if float(coin.life) <= 0.0:
			continue
		coin.age = float(coin.age) + dt
		if float(coin.age) >= float(coin.life):
			if not bool(coin.landed):
				coin.landed = true
				_audio("coin", int(coin.idx))
				_burst(Vector2(424.0, 24.0), Color("ffe082"), 4, 0)
			coin.life = 0.0
	for flier in fliers:
		if float(flier.life) <= 0.0:
			continue
		flier.age = float(flier.age) + dt
		var t := clampf(float(flier.age) / maxf(0.001, float(flier.life)), 0.0, 1.0)
		if t >= 1.0 and not bool(flier.done):
			flier.done = true
			flier.life = 0.0
			_land(Vector2(flier.to), int(flier.kind), bool(flier.heavy), bool(flier.get("king", false)),
				int(flier.get("points", 1)))
	# 满筐果堆永久保留至 16 颗（仅推进落入弹性 age，不再超时清空）。
	for entry in caught:
		entry.age = minf(10.0, float(entry.age) + dt)
	while caught.size() > MAX_CAUGHT:
		caught.pop_front()

## 种子落进篮子的瞬间：下沉冲量 + 弹性形变 + 粒子 + 分数弹出。
func _land(at: Vector2, kind: int, heavy: bool, king: bool, points: int) -> void:
	sink_v += 52.0 if king else (42.0 if heavy else 25.0)
	squash_v += 8.0 if king else (5.5 if heavy else 2.8)
	hop_v += 8.0 if king else (6.0 if heavy else 2.5)
	catch_flash = maxf(catch_flash, 1.0 if heavy else 0.72)
	_burst(Vector2(at.x, at.y - 2.0), Paint.seed_color(kind).lightened(0.14), 6 if king else 4, 0)
	_leaf_burst(Vector2(at.x, at.y - 4.0), 3 if king else (2 if heavy else 1))
	if not heavy and points > 0:
		var tint: Color = Paint.seed_color(kind).darkened(0.18)
		if kind == C.Kind.RAINBOW:
			tint = Color("8a5f14")
		_popup("+%d" % points, Vector2(at.x, at.y - 20.0), 15, tint, false)
	caught.append({"kind": kind, "age": 0.0, "king": king})
	if heavy:
		_spark(at, 1.25 if king else 1.0)

# ---------------------------------------------------------------- backdrop & living orchard

func _override_texture() -> Texture2D:
	if _backdrop_checked:
		return _backdrop_texture
	_backdrop_checked = true
	if ResourceLoader.exists(BACKDROP):
		_backdrop_texture = load(BACKDROP)
	return _backdrop_texture

## 四农时天色：晨露淡青 → 明午暖阳 → 金风斜阳 → 暮色琥珀（平滑过渡，清晰可见）。
func _stage_tint() -> Color:
	var palette := [
		Color(0.92, 1.02, 1.06), # 1 晨露淡青
		Color(1.04, 1.02, 0.94), # 2 明午暖阳
		Color(1.09, 0.93, 0.77), # 3 金风斜阳
		Color(1.03, 0.80, 0.67), # 4 暮色琥珀
	]
	var pos := clampf(stage_blend - 1.0, 0.0, 3.0)
	var lo := int(floor(pos))
	var hi := mini(3, lo + 1)
	return palette[lo].lerp(palette[hi], pos - float(lo))

func draw_backdrop() -> void:
	var art := _override_texture()
	if art == null:
		var sky_tints := [Color("c5e4e2"), Color("d7e8ce"), Color("ebd4a7"), Color("d9b293")]
		var si := clampi(C.stage_of(int(activity.get("stage", 1))) - 1, 0, 3)
		draw_rect(Rect2(0, 0, 480, 210), sky_tints[si])
		draw_rect(Rect2(0, 210, 480, 190), Color("a8c07a"))
		return
	var tint := _stage_tint()
	# 丰收 / 终局：整幅画叠加璀璨夕照暖金调子。
	if warm > 0.01:
		tint = tint.lerp(Color(1.12, 0.92, 0.71), warm * 0.82)
	draw_texture_rect(art, FIELD, false, tint)
	# 农时天光层次（极克制的柔光带，不遮挡种子辨识）
	var pos := clampf(stage_blend - 1.0, 0.0, 3.0)
	if pos < 0.85:
		# 阶段 1 晨露淡青雾光
		var m := 1.0 - pos / 0.85
		draw_texture_rect(Paint.TEX_GLOW, Rect2(-40, 12, 560, 130), false,
			Color(0.76, 0.96, 1.0, 0.16 * m * (1.0 - warm * 0.7)))
	elif pos >= 1.5 and pos < 2.6:
		# 阶段 3 金风斜阳斜射光
		var g := 1.0 - absf(pos - 2.0) / 0.6
		draw_colored_polygon(PackedVector2Array([
			Vector2(310, 40), Vector2(480, 40), Vector2(290, 340), Vector2(140, 340)
		]), Color(1.0, 0.82, 0.44, 0.075 * clampf(g, 0.0, 1.0)))
	if pos > 2.2:
		# 阶段 4 暮色琥珀霞晕
		var dusk := clampf((pos - 2.2) / 0.8, 0.0, 1.0)
		draw_texture_rect(Paint.TEX_GLOW, Rect2(-30, 8, 540, 145), false,
			Color(0.95, 0.56, 0.38, 0.16 * dusk * (1.0 - warm * 0.4)))

func _draw_wind_and_canopy() -> void:
	var a := activity
	var st := C.stage_of(int(a.stage))
	var wstr := C.wind_strength(st)
	Paint.wind_streams(self, clock, wind_visual, wstr, st, reduced)
	Paint.canopy(self, clock, wind_visual, wstr, st, warm, reduced, canopy_alerts)

func _draw_field_light() -> void:
	var a := activity
	if warm > 0.01:
		var origin := Vector2(float(a.pet_x), RIM_Y - 4.0)
		var r := 250.0
		draw_texture_rect(Paint.TEX_GLOW, Rect2(origin.x - r, origin.y - r * 0.9, r * 2, r * 1.8), false,
			Color(1.0, 0.94, 0.74, 0.46 * warm))
		if not reduced:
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
			var angle := TAU * float(i) / 7.0 + (0.0 if reduced else glow_pulse * 0.08)
			var spread := 0.10
			draw_colored_polygon(PackedVector2Array([
				origin + Vector2.from_angle(angle - spread) * 26.0,
				origin + Vector2.from_angle(angle - spread) * 230.0,
				origin + Vector2.from_angle(angle + spread) * 230.0,
				origin + Vector2.from_angle(angle + spread) * 26.0]),
				Color(1.0, 0.92, 0.62, 0.075 * warm))
		if not reduced:
			for i in range(18):
				var seed_v := float(i) * 0.618
				var drift_x := sin(clock * 0.5 + float(i) * 1.7) * 10.0
				var x := 20.0 + fmod(seed_v * 451.0 + drift_x, 440.0)
				var rise := fmod(clock * (14.0 + seed_v * 12.0) + seed_v * 260.0, 250.0)
				var y := 330.0 - rise
				var fade := clampf(rise / 40.0, 0.0, 1.0) * clampf((250.0 - rise) / 90.0, 0.0, 1.0)
				var dot := 3.4 + seed_v * 3.0
				draw_texture_rect(Paint.TEX_DOT, Rect2(x - dot, y - dot, dot * 2, dot * 2), false,
					Color(1.0, 0.95, 0.72, 0.85 * warm * fade))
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
		var pulse := 0.5 + 0.5 * (0.0 if reduced else sin(clock * 4.4))
		draw_rect(Rect2(0, 0, 480, 3), Color(0.90, 0.44, 0.26, 0.16 * (0.55 + 0.45 * pulse)))

# ---------------------------------------------------------------- 篮子

func _basket_origin() -> Vector2:
	return Vector2(body_x, RIM_Y) + Vector2(0, bob + hop + sink * 0.55) + _shake_offset() * 0.5

func _draw_basket_shadow() -> void:
	var lift := maxf(0.0, hop) + maxf(0.0, sink) * 0.4
	Paint.basket_shadow(self, _basket_origin(), _basket_scale(), lift)

func _draw_basket_back() -> void:
	var at := _basket_origin()
	var state := _cloth_color(activity)
	var sc := _basket_scale()
	var sq := _basket_squash()
	Paint.basket_back(self, at, sc, lean, sq)
	Paint.cloth_well(self, at, sc, lean, state, sq)

## 篮内满筐果堆（最多 16 颗）：按底/中/顶三排错落堆叠，越往后期越硕果累累。
func _draw_caught() -> void:
	if caught.is_empty():
		return
	var at := _basket_origin()
	var sc := _basket_scale()
	var sq := _basket_squash()
	var sx := sc * (2.0 - sq)
	var sy := sc * sq
	for i in range(caught.size()):
		var entry: Dictionary = caught[i]
		var slot: Array = CAUGHT_SLOTS[mini(i, CAUGHT_SLOTS.size() - 1)]
		var settle := clampf(float(entry.age) / 0.18, 0.0, 1.0)
		var local := Vector2(float(slot[0]) * sx, (float(slot[1]) - (1.0 - settle) * 9.0) * sy).rotated(lean)
		var pos := at + local
		var is_king := bool(entry.get("king", false))
		var mult := float(slot[3]) * (1.15 if is_king else 1.0)
		Paint.seed_at(self, pos, int(entry.kind), float(slot[2]) + lean, sc * mult * (0.85 + 0.15 * settle), 1.0)

func _draw_basket_front() -> void:
	var at := _basket_origin()
	var state := _cloth_color(activity)
	var sc := _basket_scale()
	var sq := _basket_squash()
	Paint.basket_front(self, at, sc, lean, sq)
	Paint.cloth_drape(self, at, sc, lean, state, sq)
	var tint: Color = Paint.RED if state == 0 else (Paint.GREEN if state == 1 else Paint.GOLD)
	var strength := 0.24 + swap_pulse * 1.8 + catch_flash * 0.55 + (0.55 if state == 2 else 0.0)
	Paint.rim_light(self, at, sc, tint, strength, lean, sq)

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
		var is_king := bool(seed.get("king", false))
		if kind == C.Kind.RAINBOW and not reduced:
			_draw_rainbow_trail(at, angle, alpha)
		if is_king:
			Paint.king_aura(self, at, angle, clock, alpha, reduced)
			Paint.seed_at(self, at, kind, angle, 1.24, alpha)
			Paint.king_crown(self, at, angle, alpha)
		else:
			Paint.seed_glow(self, at, kind, 1.0, alpha * 0.9)
			Paint.seed_at(self, at, kind, angle, 1.0, alpha)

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
		var base_s := 1.22 if bool(flier.get("king", false)) else 1.0
		var scale := lerpf(base_s, 0.62, ease(t, 0.5))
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
	_draw_grazes(offset)
	_draw_particles(offset)
	_draw_coins(offset)
	_draw_pops(offset)
	if hurt_tint > 0.0:
		draw_rect(FIELD, Color(0.72, 0.24, 0.20, 0.08 * hurt_tint))
	if flash > 0.0:
		draw_rect(FIELD, Color(1.0, 0.94, 0.74, 0.10 * flash))

func _draw_grazes(offset: Vector2) -> void:
	for g in grazes:
		var t := clampf(float(g.age) / maxf(0.001, float(g.life)), 0.0, 1.0)
		var alpha := (1.0 - t) * 0.88
		var at := Vector2(g.at) + offset
		var side := float(g.side)
		var r := 16.0 + 14.0 * t
		var start_a := (-0.95 if side > 0.0 else PI - 0.65)
		var end_a := (0.65 if side > 0.0 else PI + 0.95)
		draw_arc(at, r, start_a, end_a, 18, Color(0.65, 0.94, 0.78, alpha), 3.0 * (1.0 - t * 0.5), true)
		draw_arc(at, r - 3.5, start_a + 0.15, end_a - 0.15, 16, Color(1.0, 1.0, 0.94, alpha * 0.85), 1.4, true)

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
				draw_arc(at, radius, 0, TAU, 28, Color(tint, (1.0 - t) * 0.72), 2.2, true)
			1:
				var r := float(particle.psize) * 2.6
				draw_texture_rect(Paint.TEX_DOT, Rect2(at.x - r, at.y - r, r * 2, r * 2), false,
					Color(tint, alpha))
			2:
				draw_line(at, at + Vector2(particle.velocity).normalized() * 5.0, Color(tint, alpha), 1.8, true)
			5, 6:
				# 叶片 / 礼炮花瓣：梭形贴图，伴随自然重力与转角飘落
				var extent := 7.6 if int(particle.kind) == 6 else 7.0
				draw_set_transform(at, float(particle.turn), Vector2(1.0, 1.0))
				draw_texture_rect(Paint.TEX_PETAL, Rect2(-extent * 0.4, -extent * 0.6, extent * 0.8, extent * 1.2),
					false, Color(tint, alpha * 0.95))
				draw_set_transform(Vector2.ZERO)
			_:
				var r2 := float(particle.psize) * 1.6
				draw_texture_rect(Paint.TEX_DOT, Rect2(at.x - r2, at.y - r2, r2 * 2, r2 * 2), false,
					Color(tint, alpha * 0.9))

func _draw_coins(offset: Vector2) -> void:
	var target := Vector2(424.0, 24.0)
	for coin in coins:
		if float(coin.life) <= 0.0 or float(coin.age) < float(coin.delay):
			continue
		var span: float = maxf(0.001, float(coin.life) - float(coin.delay))
		var k := clampf((float(coin.age) - float(coin.delay)) / span, 0.0, 1.0)
		var u := ease(k, 0.48)
		var from: Vector2 = coin.from
		var ctrl: Vector2 = coin.ctrl
		var at := from.lerp(ctrl, u).lerp(ctrl.lerp(target, u), u) + offset
		if not reduced:
			# 柔和金色尾迹
			var prev_u := maxf(0.0, u - 0.09)
			var tail := from.lerp(ctrl, prev_u).lerp(ctrl.lerp(target, prev_u), prev_u) + offset
			draw_line(tail, at, Color(1.0, 0.86, 0.36, 0.45 * (1.0 - k * 0.5)), 3.2, true)
		var spin_x := 1.0 if reduced else maxf(0.42, absf(cos(k * TAU * 2.5)))
		draw_set_transform(at, 0.0, Vector2(spin_x, 1.0))
		draw_circle(Vector2.ZERO, 6.2, Color("c48519"), true, -1.0, true)
		draw_circle(Vector2.ZERO, 5.0, Color("f6c847"), true, -1.0, true)
		draw_circle(Vector2(-0.8, -0.8), 2.8, Color("fff1b4"), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)

func _draw_pops(offset: Vector2) -> void:
	for popup in pops:
		if float(popup.life) <= 0.0:
			continue
		var t := float(popup.age) / maxf(0.001, float(popup.life))
		var at := Vector2(popup.at) + offset - Vector2(0, float(popup.rise) * ease(t, 0.4))
		var alpha := 1.0 - smoothstep(0.55, 1.0, t)
		var fsize := int(popup.fsize)
		if t < 0.16 and not reduced:
			fsize = int(round(float(popup.fsize) * (1.24 - 0.24 * (t / 0.16))))
		_outlined(str(popup.text), at, fsize, Color(popup.tint, alpha), Color(1.0, 0.99, 0.93, alpha * 0.95), 1.5)

# ---------------------------------------------------------------- 连击与提示

## 连击：贴在右侧，避开中央下落带。解封 30+/50+ 金穗与星冠分层；
## 接入 combo_flash 白金闪亮；断连时保留旧连击数 0.48s 做红灰震碎下坠残影。
func _draw_combo() -> void:
	var a := activity
	var value := int(a.combo)
	var offset := _shake_offset()
	var right := 462.0
	var baseline := 176.0 + offset.y

	# 断连红灰震碎下坠残影（0.48s）
	if value < 3 and broken_combo_time > 0.0 and broken_combo >= 3:
		var t := 1.0 - clampf(broken_combo_time / 0.48, 0.0, 1.0)
		var jitter_x := 0.0 if reduced else sin(t * 52.0) * (1.0 - t) * 4.2
		var drop_y := (0.0 if reduced else t * t * 24.0)
		var alpha_b := (1.0 - t) * 0.92
		var tint_b := Color("b84336").lerp(Color("7b7168"), t)
		var text_b := str(broken_combo)
		var fsize_b := 30
		var pos_b := Vector2(right + jitter_x, baseline + drop_y)
		_outlined("断连", Vector2(pos_b.x, pos_b.y - fsize_b - 4.0), 9,
			Color(tint_b, alpha_b), Color(1.0, 0.96, 0.92, alpha_b * 0.8), 1.1, true)
		_outlined(text_b, pos_b, fsize_b, Color(tint_b, alpha_b),
			Color(1.0, 0.94, 0.90, alpha_b * 0.85), 1.3, true)
		if not reduced:
			# 震碎斜裂痕
			var tw := _text_width(text_b, fsize_b, true)
			var mid := Vector2(pos_b.x - tw * 0.5, pos_b.y - fsize_b * 0.35)
			draw_line(mid + Vector2(-9.0, -8.0), mid + Vector2(9.0, 8.0),
				Color(1.0, 0.92, 0.86, alpha_b * 0.85), 1.6, true)
		return

	if combo_alpha <= 0.02 or value < 3:
		return
	var tier_index := 0
	for step in C.COMBO_STEPS:
		if value >= step:
			tier_index += 1
	# 完整 6 档（0: 3..4, 1: 5..9, 2: 10..19, 3: 20..29, 4: 30..49, 5: 50+）
	var sizes := [24.0, 27.0, 31.0, 35.0, 39.0, 44.0]
	var tints := [
		Color("3b3026"), Color("6b451c"), Color("8a5312"),
		Color("b26d10"), Color("c86812"), Color("db7c0a"),
	]
	var ti := clampi(tier_index, 0, 5)
	var fsize := int(round(sizes[ti] * (1.0 if reduced else combo_scale)))
	var tint: Color = tints[ti]
	# 真正渲染 combo_flash：接住瞬间白金闪亮！
	if combo_flash > 0.01:
		tint = tint.lerp(Color("fff4c2"), combo_flash * 0.62)
	elif combo_halve_flash > 0.01:
		tint = tint.lerp(Color("d97626"), combo_halve_flash * 0.5)
	var alpha := clampf(combo_alpha * 1.6, 0.0, 1.0)
	var tw := _text_width(str(value), fsize, true)

	# 奶油柔光底
	var gw := 54.0 + float(fsize) * 0.52
	draw_texture_rect(Paint.TEX_GLOW, Rect2(right - gw, baseline - fsize * 0.8 - gw * 0.3,
		gw * 2.0, gw * 1.4), false, Color(1.0, 0.98, 0.90, (0.42 + combo_flash * 0.25) * alpha))

	# 20+ / 30+ / 50+ 分层光晕与金穗装饰
	if ti >= 3:
		var glow := 0.5 + 0.5 * (0.0 if reduced else sin(clock * 4.2))
		var r := float(fsize) * (1.2 + float(ti - 3) * 0.22)
		var aura_col := Color(1.0, 0.80, 0.32) if ti >= 5 else Color(1.0, 0.84, 0.42)
		draw_texture_rect(Paint.TEX_GLOW, Rect2(right - r, baseline - fsize * 0.7 - r * 0.5,
			r * 2.0, r * 1.6), false, Color(aura_col, (0.20 + float(ti - 3) * 0.09) * alpha * (0.65 + 0.35 * glow)))
		var deco_pos := Vector2(right - tw - 11.0, baseline - fsize * 0.36)
		if ti >= 4:
			Paint.combo_wheat(self, deco_pos, 1.0 + float(ti - 4) * 0.16, alpha, ti)
		else:
			_left_leaf(deco_pos, 1.05, alpha)
	if ti >= 5 and not reduced:
		# 50+ 传说档：环绕微光星点
		for i in range(4):
			var ang := clock * 1.8 + float(i) * TAU * 0.25
			var sp := Vector2(right - tw * 0.5, baseline - fsize * 0.42) \
				+ Vector2(cos(ang) * (tw * 0.62 + 8.0), sin(ang) * (float(fsize) * 0.52))
			var sr := 2.2 + 0.9 * sin(clock * 5.0 + float(i))
			draw_texture_rect(Paint.TEX_DOT, Rect2(sp.x - sr, sp.y - sr, sr * 2.0, sr * 2.0), false,
				Color(1.0, 0.95, 0.65, 0.88 * alpha))

	if combo_flash > 0.05 and not reduced:
		var fr := float(fsize) * 0.95
		draw_texture_rect(Paint.TEX_GLOW, Rect2(right - tw * 0.5 - fr, baseline - fsize * 0.4 - fr * 0.6,
			fr * 2.0, fr * 1.2), false, Color(1.0, 0.96, 0.76, 0.40 * combo_flash * alpha))

	_outlined("连击", Vector2(right, baseline - fsize - 4.0), 9,
		Color(0.32, 0.23, 0.13, alpha), Color(1.0, 0.985, 0.93, alpha * 0.95), 1.1, true)
	var outline_c := Color(1.0, 0.985, 0.93, alpha * 0.98).lerp(Color(1.0, 0.90, 0.48, alpha),
		clampf(combo_flash * 0.65 + (0.35 if ti >= 5 else 0.0), 0.0, 0.8))
	_outlined(str(value), Vector2(right, baseline), fsize, Color(tint, alpha), outline_c,
		1.4 + (0.35 if ti >= 4 else 0.0), true)
	if combo_title_time > 0.0 and not combo_title.is_empty():
		var ta := minf(1.0, combo_title_time * 2.0) * alpha
		_outlined(combo_title, Vector2(right, baseline + 15.0), 10,
			Color(0.42, 0.28, 0.12, ta), Color(1.0, 0.98, 0.90, ta * 0.9), 1.0, true)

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

func _is_harvest_banner() -> bool:
	return banner_kind in ["harvest", "finale"]

func _banner_metrics() -> Dictionary:
	var alpha := minf(1.0, banner_time * 2.4) * minf(1.0, (banner_life - banner_time) * 8.0 + 0.2)
	var punch := 1.0 + (0.0 if reduced else banner_punch * 0.10)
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
		_outlined(banner_sub, Vector2(240.0, 108.0), 11,
			Color(0.28, 0.20, 0.13, alpha * 0.98), Color(1.0, 0.99, 0.95, alpha * 0.96), 1.6)

# ---------------------------------------------------------------- HUD

func _draw_hud() -> void:
	var a := activity
	_stage_card(a)
	_timer_dial(a)
	_score_card(a)

func _stage_card(a: Dictionary) -> void:
	var card_tex := Journal.texture("scene/seed/seed_card_stage")
	if card_tex != null:
		draw_texture_rect(card_tex, Rect2(8, 6, 136, 44), false)
	else:
		Paint.card(self, Rect2(10, 8, 132, 38), 12, Color(1.0, 0.995, 0.97, 0.94), Paint.BORDER, 4)
	var stage_no := C.stage_of(int(a.stage))
	copy("阶段 %d / %d" % [stage_no, C.STAGE_COUNT], Vector2(21, 21), 9, MUTED)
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

## 中央：剩余时间。修正丰收期间圆环弧长严格按 harvest_left / harvest_duration 绘制。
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
		var h_left := Rules.harvest_left(a)
		var h_span := maxf(0.1, Rules.harvest_duration(a))
		ratio = clampf(h_left / h_span, 0.0, 1.0)
		ring = Paint.GOLD if h_left > C.HARVEST_WARN else Color("e07b28")
		label = "终局" if Rules.harvest_final(a) else "丰收"
		text = "%.1f" % h_left
		if h_left <= C.HARVEST_WARN and not reduced:
			var wp := 0.5 + 0.5 * sin(clock * 6.0)
			draw_arc(center, radius + 1.8, 0, TAU, 40, Color(ring, 0.12 + 0.16 * wp), 1.8, true)
	elif left <= 12.0:
		ring = Paint.RED
		var pulse := 0.5 + 0.5 * (0.0 if reduced else sin(clock * 2.6))
		draw_arc(center, radius + 2.0, 0, TAU, 40, Color(Paint.RED, 0.10 + 0.14 * pulse), 2.0, true)
	draw_arc(center, radius - 3.4, -PI * 0.5, -PI * 0.5 + TAU * ratio, 40, Color(ring, 0.92), 2.4, true)
	copy_centered(label, Vector2(center.x, 21), 8, Color(0.40, 0.34, 0.25, 0.85))
	var size := 15 if hunting else 16
	draw_string(_bold(), Vector2(center.x - _text_width(text, size, true) * 0.5, 38), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)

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
	copy("得分", Vector2(349, 23), 9, MUTED)
	var shown := int(round(score_shown))
	var text := str(shown)
	var tint := INK
	if score < shown:
		tint = Paint.RED
	var w := _text_width(text, 20, true)
	draw_string(_bold(), Vector2(459 - w, 33), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, tint)
	copy("目标 %d" % target, Vector2(349, 42), 8, Color(0.44, 0.36, 0.26, 0.8))
	var bar := Rect2(392, 38.5, 66, 3)
	if card_tex == null:
		draw_rect(bar, Color(0.87, 0.82, 0.71, 0.9))
	if progress > 0.01:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y)), Paint.GOLD)

# ---------------------------------------------------------------- 状态条

## 底部状态条：左＝当前颜色（含双编码徽章与丰收复归色角标），中＝9 颗芽苞能量条，右＝功能钮。
func _draw_bar() -> void:
	var a := activity
	var hunting := Rules.harvest_active(a)
	var bar_tex := Journal.texture("scene/seed/seed_bar")
	if bar_tex != null:
		draw_texture_rect(bar_tex, Rect2(9, 345, 462, 53), false)
	else:
		Paint.card(self, Rect2(12, 348, 456, 44), 16, Color(1.0, 0.99, 0.96, 0.93), Paint.BORDER, 6)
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
	Paint.seed_at(self, chip.get_center() + Vector2(0, 1), icon_kind, -0.06, 0.94, 1.0)
	# 左下角标呼应篮布双编码徽章
	Paint.chip_emblem(self, chip.position + Vector2(29.0, 24.5), state, 0.56)

	var title := "红色种子" if state == 0 else ("绿色种子" if state == 1 else "任意颜色")
	draw_string(_bold(), Vector2(66, 369), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	if hunting:
		# 丰收期间清晰标出「丰收后恢复：红 / 绿」角标，避免丰收结束瞬间忘色误接。
		var restore_red := int(a.color) == 0
		var badge_col: Color = Paint.RED if restore_red else Paint.GREEN
		var badge_rect := Rect2(65.0, 373.0, 74.0, 14.0)
		var warn_blink := Rules.harvest_left(a) <= C.HARVEST_WARN and not reduced
		var bg_alpha := 0.20 + (0.14 * (0.5 + 0.5 * sin(clock * 8.0)) if warn_blink else 0.0)
		Paint.card(self, badge_rect, 6, Color(badge_col, bg_alpha), Color(badge_col, 0.58), 0, 1)
		draw_circle(Vector2(72.0, 380.0), 3.1, badge_col, true, -1.0, true)
		copy("恢复：%s" % ("红" if restore_red else "绿"), Vector2(78.0, 383.0), 8, badge_col.darkened(0.22))
	else:
		copy("左键 / 空格换色", Vector2(66, 383), 8, Color(0.40, 0.33, 0.24, 0.85))
	_energy_meter(a, hunting)

## 丰收能量：9 枚芽苞；修正原不可达的 harvest_final 预告死分支，改为距终局 <= 8s 倒计时提示。
func _energy_meter(a: Dictionary, hunting: bool) -> void:
	var need := C.energy_need(int(a.harvests))
	var ratio := clampf(energy_shown / maxf(1.0, need), 0.0, 1.0)
	if hunting:
		ratio = clampf(Rules.harvest_left(a) / maxf(0.1, Rules.harvest_duration(a)), 0.0, 1.0)
	var x0 := 150.0
	var x1 := 304.0
	var y := 374.0
	copy("丰收能量" if not hunting else ("终局倒计时" if Rules.harvest_final(a) else "丰收倒计时"),
		Vector2(x0, 361), 9, Color(0.40, 0.33, 0.24, 0.85))
	var to_finale := C.FINALE_AT - float(a.elapsed)
	var hint := "还需 %d 颗" % C.catches_left(energy_shown, int(a.harvests))
	var hint_col := Color(0.44, 0.36, 0.26, 0.85)
	if hunting:
		hint = "已接 %d 颗" % int(a.harvest.count)
	elif not bool(a.get("finale_done", false)) and to_finale > 0.0 and to_finale <= 8.0:
		hint = "终局 %ds 后开启" % int(ceil(to_finale))
		hint_col = Color("a65214")
	var hw := _text_width(hint, 9)
	copy(hint, Vector2(x1 - hw, 361), 9, hint_col)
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
		var pulse := 0.5 + 0.5 * (0.0 if reduced else sin(clock * 3.4))
		draw_texture_rect(tex_glow, Rect2(x1 - 13.0, y - 13.0, 26.0, 26.0), false,
			Color(1.0, 1.0, 1.0, 0.72 + 0.28 * pulse))

func _draw_curtain() -> void:
	var a := activity
	var ready := float(a.ready_for)
	if ready <= 0.0:
		return
	draw_rect(FIELD, Color(0.16, 0.16, 0.10, 0.34))
	_outlined("接种子", Vector2(240, 150), 27, Color(Paint.CREAM), Color(0.22, 0.17, 0.10, 0.72), 2.0)
	_outlined("接住同色种子 · 刹那换色触发妙手加分", Vector2(240, 174), 11,
		Color(1.0, 0.99, 0.94, 0.98), Color(0.24, 0.18, 0.11, 0.6), 1.1)
	_outlined("鼠标 / A D 移动 · 左键 / 空格换色 · P 暂停", Vector2(240, 192), 10,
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
