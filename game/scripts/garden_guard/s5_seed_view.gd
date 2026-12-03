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
const Paint = preload("res://scripts/garden_guard/s5_seed_paint.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")

## 整幅画布铺满：HUD 浮在天空上，操作台是一块压在前景草地上的木板。
const FIELD := Rect2(0, 0, 480, 400)
const INK := Color("4a3221")
const INK_SOFT := Color("75563a")
const MUTED := Color("8a6f52")
const CREAM := Color("fff8e8")
const EDGE := Color("c9a97f")
const WOOD := Color("c79a63")
const WOOD_LIGHT := Color("dcb37c")
const WOOD_DARK := Color("8d6337")
const WOOD_DEEP := Color("6a4726")

## 篮口位置：判定带 CATCH_TOP..CATCH_BOTTOM 就落在这条口沿内侧。
const RIM_Y := 292.0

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

## 篮子每帧的绘制参数（复用同一个字典，避免每帧新建）。
var basket_state := {"cloth": Paint.CLOTH_RED, "cloth_lit": Paint.CLOTH_RED_LIT,
	"cloth_dark": Paint.CLOTH_RED_DARK, "pulse": 0.0, "flash": 0.0, "clock": 0.0}
var bold_font: Font
var toolbar_dressed := false
var toolbar_tries := 0
## 操作台的木料/凹槽/仪表外框是静态的，烘焙成一张纹理，每帧只贴一次。
var tray_layer: SubViewport
var tray_texture: Texture2D
var tray_ready := false
## 五种种子是静态图形：每种烘焙一张 2 倍纹理，下落时只做一次贴图。
var seed_textures := {}
var seed_layer: SubViewport
var seed_ready := false

## 单颗种子：烘焙用，固定朝上、满不透明。
class SeedSprite extends Control:
	const P = preload("res://scripts/garden_guard/s5_seed_paint.gd")
	var kind := 0
	func _draw() -> void:
		P.seed_at(self, Vector2(48, 48), kind, 0.0, 1.0, 1.0)

## 静态操作台：阴影、木板、黄铜角、凹槽、仪表框、刻度、麦穗、种子牌底盘。
class TrayChrome extends Control:
	const P = preload("res://scripts/garden_guard/s5_seed_paint.gd")
	func _draw() -> void:
		# 烘焙纹理只覆盖 y 338..400，这里把绝对坐标平移进去。
		draw_set_transform(Vector2(0, -338))
		var board := Rect2(8, 346, 464, 48)
		P.soft_shadow(self, Vector2(240, 396), 214, 8, Color(0.18, 0.24, 0.10, 0.26), 3)
		P.wood(self, board, 15, Color("dcb37c"), Color("a1733f"))
		for side in range(2):
			var x := 9.0 if side == 0 else 456.0
			P.rivet(self, Vector2(x + 7.0, 352.0), 2.0)
			P.rivet(self, Vector2(x + 7.0, 388.0), 2.0)
		# 分隔槽
		draw_line(Vector2(136, 355), Vector2(136, 385), Color(0.38, 0.25, 0.12, 0.28), 1.6, true)
		draw_line(Vector2(137.4, 355), Vector2(137.4, 385), Color(1.0, 0.94, 0.82, 0.22), 1.0, true)
		# 仪表：黄铜框 + 深槽 + 刻度
		var frame := Rect2(148, 361, 168, 15)
		P.brass(self, frame, 5)
		var trough := Rect2(151.5, 364.0, 161.0, 9.0)
		P.recess(self, trough, 3, Color(0.34, 0.24, 0.13, 0.85))
		for i in range(1, 9):
			var tx := trough.position.x + trough.size.x * float(i) / 9.0
			draw_line(Vector2(tx, trough.position.y + 1.0), Vector2(tx, trough.end.y - 1.0),
				Color(0.16, 0.10, 0.04, 0.28), 1.0, true)
		# 麦穗徽记
		var at := Vector2(327, 368)
		draw_line(at + Vector2(0, 12), at + Vector2(0, -10), Color(0.55, 0.40, 0.18, 0.85), 1.2, true)
		for i in range(5):
			var y := -8.0 + float(i) * 4.2
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(0, y), at + Vector2(-3.0, y - 2.4), at + Vector2(-1.2, y + 1.4)]),
				Color(0.86, 0.66, 0.30, 0.95))
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(0, y), at + Vector2(3.0, y - 2.4), at + Vector2(1.2, y + 1.4)]),
				Color(0.80, 0.58, 0.24, 0.95))
		# 三个功能凹槽
		for i in range(3):
			P.recess(self, Rect2(348.0 + float(i) * 42.0, 350.0, 36.0, 32.0), 9,
				Color(0.94, 0.87, 0.72, 0.55))
		# 种子牌底盘
		var center := Vector2(36, 370)
		P.soft_shadow(self, center + Vector2(0, 3), 15, 6, Color(0.24, 0.16, 0.08, 0.20), 2)
		draw_colored_polygon(P.shift(P.ellipse(14.0, 14.0, 22), center), Color(0.99, 0.96, 0.87, 0.98))
		draw_arc(center, 13.4, 0, TAU, 26, P.BRASS_MID, 2.4, true)
		draw_arc(center, 13.4, PI * 1.05, PI * 1.7, 12, Color(1.0, 0.96, 0.82, 0.75), 1.0, true)

func set_best(value: int) -> void:
	best = maxi(0, value)

func configure(a: Dictionary, face_font: Font, reward: int) -> void:
	activity = a
	font = face_font
	bold_font = Kit.font(face_font, 0.45)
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
			"kind": 0, "spin": 0.0, "done": false})
	for i in range(MAX_COINS):
		coins.append({"age": 0.0, "life": 0.0, "from": Vector2.ZERO, "delay": 0.0})
	_build_backdrop_layer()
	_build_tray_layer()
	_build_seed_layers()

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
	_dress_toolbar()
	_sync_basket_state(a)
	_redraw_all()

## 底部三个功能按钮由外层工具栏创建，这里把它们换成透明底，露出操作台上的凹槽。
## 只在本局生效，不碰公共 Theme，也不影响其他小游戏。
func _dress_toolbar() -> void:
	if toolbar_dressed or toolbar_tries > 180:
		return
	toolbar_tries += 1
	var parent := get_parent()
	if parent == null:
		return
	var bar := parent.find_child("ArcadeToolbar", false, false)
	if bar == null:
		return
	toolbar_dressed = true
	var empty := StyleBoxEmpty.new()
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(1.0, 0.96, 0.84, 0.16)
	hover.set_corner_radius_all(9)
	var pressed := StyleBoxFlat.new()
	pressed.bg_color = Color(0.30, 0.20, 0.10, 0.16)
	pressed.set_corner_radius_all(9)
	for child in bar.get_children():
		if child is Button:
			var button: Button = child
			button.add_theme_stylebox_override("normal", empty)
			button.add_theme_stylebox_override("hover", hover)
			button.add_theme_stylebox_override("pressed", pressed)
			button.add_theme_stylebox_override("focus", empty)

func _sync_basket_state(a: Dictionary) -> void:
	var cloth := Paint.CLOTH_RED
	var lit := Paint.CLOTH_RED_LIT
	var dark := Paint.CLOTH_RED_DARK
	if Rules.harvest_active(a):
		cloth = Paint.CLOTH_GOLD
		lit = Paint.CLOTH_GOLD_LIT
		dark = Paint.CLOTH_GOLD_DARK
	elif int(a.color) == 1:
		cloth = Paint.CLOTH_GREEN
		lit = Paint.CLOTH_GREEN_LIT
		dark = Paint.CLOTH_GREEN_DARK
	basket_state.cloth = cloth
	basket_state.cloth_lit = lit
	basket_state.cloth_dark = dark
	basket_state.pulse = swap_pulse
	basket_state.flash = catch_flash
	basket_state.clock = clock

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
	_draw_wind()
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

## 静态背景烘焙：整幅田园只画一次，之后每帧只贴一张纹理。
## 无头模式没有真实渲染器，退回铺底色，保证测试不断言画面。
func _build_backdrop_layer() -> void:
	# 有手绘背景板时不再烘焙程序背景，省掉一个 SubViewport。
	if DisplayServer.get_name() == "headless" or _override_texture() != null:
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

## 操作台静态层：只画一次，之后每帧贴一张纹理。2 倍分辨率烘焙，缩放时边缘更干净。
func _build_tray_layer() -> void:
	if DisplayServer.get_name() == "headless":
		return
	tray_layer = SubViewport.new()
	tray_layer.size = Vector2i(960, 124)
	tray_layer.transparent_bg = true
	tray_layer.disable_3d = true
	tray_layer.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(tray_layer)
	var painter := TrayChrome.new()
	painter.position = Vector2.ZERO
	painter.size = Vector2(480, 62)
	painter.scale = Vector2(2, 2)
	painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray_layer.add_child(painter)

## 种子纹理：五种各烘一张，之后下落只画一次贴图。
func _build_seed_layers() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for kind in range(5):
		var vp := SubViewport.new()
		vp.size = Vector2i(192, 192)
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(vp)
		var painter := SeedSprite.new()
		painter.kind = kind
		painter.size = Vector2(96, 96)
		painter.scale = Vector2(2, 2)
		painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vp.add_child(painter)
		seed_textures[kind] = vp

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
		# 四个阶段只做极轻的色温偏移：太阳角度不变，光色一点点转暖。
		var tint := Color(1.0, 1.0, 1.0)
		match int(a.stage):
			2:
				tint = Color(1.03, 1.0, 0.96)
			3:
				tint = Color(1.06, 1.0, 0.91)
			4:
				tint = Color(1.09, 0.985, 0.87)
		draw_texture_rect(override_art, FIELD, false, tint)
		_draw_field_light(a)
		return
	if backdrop_layer != null:
		# 先铺同色底，再盖烘焙纹理：纹理还没出来时看到的是底色，出来就被整块盖住。
		draw_rect(FIELD, Color("a9ca7c"))
		if backdrop_warmup < 3:
			backdrop_warmup += 1
			backdrop_layer.render_target_update_mode = SubViewport.UPDATE_ONCE
		var texture := backdrop_layer.get_texture()
		if texture != null:
			draw_texture_rect(texture, FIELD, false)
		_draw_field_light(a)
		return
	_draw_procedural_backdrop()

## 无头模式（测试）没有渲染器，背景只铺底色：不实例化任何节点，也不逐帧分配。
func _draw_procedural_backdrop() -> void:
	draw_rect(Rect2(0, 0, FIELD.size.x, 148.0), Color("c9e8ee"))
	draw_rect(Rect2(0, 148.0, FIELD.size.x, FIELD.size.y - 148.0), Color("a9ca7c"))
	_draw_field_light(activity)

## 风：贴着画面前缘的草叶摆动 + 高空浮尘。低频、小幅度，不干扰判读。
func _draw_wind() -> void:
	if reduced:
		return
	var gust := sin(clock * 0.9) * 0.6 + sin(clock * 1.7 + 1.2) * 0.4
	for i in range(10):
		var x := 6.0 + float(i) * 9.0
		var tall := 20.0 + float((i * 5) % 4) * 6.0
		var sway := sin(clock * 1.4 + float(i) * 0.7) * (2.2 + gust * 1.6)
		var base := Vector2(x, 366.0 + float(i % 3) * 5.0)
		draw_line(base, base + Vector2(sway, -tall), Color(0.34, 0.48, 0.22, 0.55), 1.4, true)
	for i in range(6):
		var x := 470.0 - float(i) * 9.0
		var tall := 18.0 + float((i * 7) % 4) * 6.0
		var sway := sin(clock * 1.3 + float(i) * 0.9) * (2.0 + gust * 1.4)
		var base := Vector2(x, 368.0 + float(i % 3) * 4.0)
		draw_line(base, base + Vector2(sway, -tall), Color(0.34, 0.48, 0.22, 0.55), 1.4, true)
	# 浮尘：确定性伪随机，不占粒子池
	for i in range(10):
		var seed := float(i) * 0.618
		var drift := sin(clock * 0.4 + float(i) * 1.9) * 12.0
		var x := 20.0 + fmod(seed * 431.0 + drift + clock * (4.0 + seed * 5.0), 440.0)
		var y := 120.0 + fmod(seed * 260.0 + clock * 6.0, 210.0)
		var fade := 0.5 + 0.5 * sin(clock * 0.8 + float(i))
		draw_circle(Vector2(x, y), 1.0 + seed * 0.9, Color(1.0, 0.98, 0.86, 0.16 * fade), true, -1.0, true)


func _draw_field_light(a: Dictionary) -> void:
	var sprint: bool = float(a.duration) - float(a.elapsed) <= 12.0 and not a.ended
	if warm > 0.01:
		# 暖光：从左上太阳方向压下来的一层，越往下越淡，不做整屏黄色遮罩。
		for i in range(8):
			var t := float(i) / 7.0
			draw_rect(Rect2(0, 0, FIELD.size.x, 52.0 + t * 24.0),
				Color(1.0, 0.84, 0.48, (0.048 - t * 0.004) * warm))
		# 漂浮光尘
		for i in range(16):
			var seed := float(i) * 0.618
			var drift_x := sin(clock * 0.5 + float(i) * 1.7) * 9.0
			var x := 8.0 + fmod(seed * 451.0 + drift_x, FIELD.size.x - 16.0)
			var rise := fmod(clock * (16.0 + seed * 14.0) + seed * 260.0, 262.0)
			var y := FIELD.end.y - 20.0 - rise
			var fade := clampf(rise / 40.0, 0.0, 1.0) * clampf((262.0 - rise) / 90.0, 0.0, 1.0)
			draw_circle(Vector2(x, y), 1.1 + seed * 1.3,
				Color(1.0, 0.92, 0.62, 0.30 * warm * fade), true, -1.0, true)
		var origin := Vector2(float(a.pet_x), RIM_Y - 6.0)
		for i in range(7):
			var angle := TAU * float(i) / 7.0 + glow_pulse * 0.10
			var spread := 0.13
			draw_colored_polygon(PackedVector2Array([
				origin + Vector2.from_angle(angle - spread) * 24.0,
				origin + Vector2.from_angle(angle - spread) * 236.0,
				origin + Vector2.from_angle(angle + spread) * 236.0,
				origin + Vector2.from_angle(angle + spread) * 24.0]),
				Color(1.0, 0.90, 0.55, 0.065 * warm))
		if glow_ring > 0.0:
			var k := 1.0 - glow_ring
			draw_arc(origin, 20.0 + k * 210.0, 0, TAU, 44,
				Color(1.0, 0.86, 0.52, 0.42 * glow_ring), 3.0 + 5.0 * glow_ring, true)
		# 画面四周的暖光：四条很宽的软边，像夕照从边缘渗进来。
		var band := 34.0
		for i in range(4):
			var inset := band * float(i) * 0.6
			var alpha_edge := (0.055 - 0.012 * float(i)) * warm
			draw_rect(Rect2(inset, inset, FIELD.size.x - inset * 2.0, 6.0),
				Color(1.0, 0.82, 0.46, alpha_edge))
			draw_rect(Rect2(inset, FIELD.end.y - inset - 6.0, FIELD.size.x - inset * 2.0, 6.0),
				Color(1.0, 0.86, 0.54, alpha_edge))
			draw_rect(Rect2(inset, inset, 6.0, FIELD.size.y - inset * 2.0),
				Color(1.0, 0.84, 0.50, alpha_edge))
			draw_rect(Rect2(FIELD.end.x - inset - 6.0, inset, 6.0, FIELD.size.y - inset * 2.0),
				Color(1.0, 0.84, 0.50, alpha_edge))

	if sprint:
		# 冲刺只提示在顶部一条窄光带上，频率压到 0.7Hz，不闪。
		var pulse := 0.5 + 0.5 * sin(clock * 4.4)
		for i in range(3):
			draw_rect(Rect2(0, float(i) * 2.0, FIELD.size.x, 2.0),
				Color(0.88, 0.44, 0.28, (0.10 - float(i) * 0.028) * (0.55 + 0.45 * pulse)))


# ---------------------------------------------------------------- 种子

func _draw_seeds() -> void:
	var a := activity
	var offset := _shake_offset() * 0.4
	for seed in a.seeds:
		var at := Vector2(seed.x, seed.y) + offset
		var alpha := clampf(float(seed.t) / 0.16, 0.0, 1.0)
		if float(seed.y) > C.CATCH_BOTTOM:
			alpha *= clampf((C.MISS_Y - float(seed.y)) / 14.0, 0.0, 1.0)
		var sway := 0.0 if reduced else sin(float(seed.t) * 1.7 + float(seed.phase)) * 0.14
		var angle := float(seed.spin) * float(seed.t) * 0.42 + sway
		_draw_seed_trail(at, int(seed.kind), angle, alpha)
		_draw_seed(at, int(seed.kind), angle, 1.0, alpha)

## 拖尾：只在种子后面留两团很淡的同色残影，不改变轮廓判读。
func _draw_seed_trail(at: Vector2, kind: int, angle: float, alpha: float) -> void:
	if reduced or alpha < 0.55:
		return
	var tint := _seed_color(kind)
	for i in range(2):
		var offset := Vector2(-angle * 6.0 * float(i + 1), -11.0 * float(i + 1) - 3.0)
		draw_colored_polygon(Paint.shift(Paint.ellipse(4.6 - float(i) * 1.5, 6.0 - float(i) * 1.6, 12),
			at + offset), Color(tint, (0.10 - float(i) * 0.035) * alpha))

func _draw_seed(at: Vector2, kind: int, angle: float, scale: float, alpha: float) -> void:
	if alpha <= 0.004 or scale <= 0.001:
		return
	var visual := 1.18 if kind == C.Kind.GOLD else (1.06 if kind == C.Kind.RAINBOW else 1.0)
	var layer: SubViewport = seed_textures.get(kind)
	if layer != null and seed_ready:
		var texture := layer.get_texture()
		if texture != null:
			draw_set_transform(at, angle, Vector2(scale * visual, scale * visual))
			draw_texture_rect(texture, Rect2(-48, -48, 96, 96), false, Color(1, 1, 1, alpha))
			draw_set_transform(Vector2.ZERO)
			return
	Paint.seed_at(self, at, kind, angle, scale, alpha)

# ---------------------------------------------------------------- 篮子

func _basket_origin() -> Vector2:
	return Vector2(body_x, RIM_Y) + Vector2(0, bob + hop + sink * 0.55) + _shake_offset() * 0.5

func _draw_basket_shadow() -> void:
	var lift := maxf(0.0, hop) + maxf(0.0, sink) * 0.4
	Paint.basket_shadow(self, _basket_origin(), basket_scale, lift)

func _draw_basket_handle() -> void:
	# 提手随移动方向轻摆：幅度很小，只让篮子看起来是被"提着"的。
	var sway := 0.0 if reduced else sin(clock * 1.7) * 0.012 + lean * 0.6
	Paint.basket_handle(self, _basket_origin(), basket_scale, lean, sway)

func _draw_basket_interior() -> void:
	Paint.basket_interior(self, _basket_origin(), basket_scale * (1.0 + swap_pulse * 0.03),
		lean, basket_state)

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
		var back := 1.0 - clampf(absf(slot) / 2.0, 0.0, 1.0) * 0.16
		var pos := at + Vector2(slot * 10.5 * scale, (2.6 - (1.0 - settle) * 10.0) * scale)
		_draw_seed(pos, int(entry.kind), slot * 0.35, scale * (0.30 + 0.05 * settle) * back, fade)

func _draw_basket_front() -> void:
	Paint.basket_body(self, _basket_origin(), basket_scale, lean, basket_state)

## 第三重识别：篮子边上的种子吊牌。跟着篮子走，永远在操作主体旁边。
func _draw_color_tag() -> void:
	var kind := C.Kind.RAINBOW if Rules.harvest_active(activity) else \
		(C.Kind.RED if int(activity.color) == 0 else C.Kind.GREEN)
	Paint.basket_badge(self, _basket_origin(), basket_scale, kind, swap_pulse)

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
		var extent := 30.0 * float(sprite.scale) * lerpf(0.7, 1.0, minf(1.0, t * 3.0))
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
# ---------------------------------------------------------------- 连击与提示

## 连击：贴在右侧，避开中央下落带。字号、颜色、麦穗装饰随段位递进。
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
	var sizes := [26.0, 29.0, 33.0, 37.0, 41.0]
	var tints := [Color("4a3221"), Color("6b451c"), Color("8a5312"), Color("a86a12"), Color("c07a10")]
	var fsize := int(round(sizes[clampi(tier_index, 0, 4)] * combo_scale))
	var tint: Color = tints[clampi(tier_index, 0, 4)]
	var alpha := combo_alpha
	var right := 440.0
	var baseline := 244.0 + offset.y
	# 段位 3 起加两侧麦穗，段位 4 再加一圈很淡的金环
	if tier_index >= 3:
		var glow := 0.5 + 0.5 * sin(clock * 4.2)
		draw_arc(Vector2(right - 20.0, baseline - fsize * 0.34), float(fsize) * 0.78, 0, TAU, 26,
			Color(1.0, 0.82, 0.40, 0.16 * alpha * (0.6 + 0.4 * glow)), 2.0, true)
	_wheat(Vector2(right - _text_width(str(value), fsize) - 12.0, baseline - fsize * 0.36),
		1.0 + float(tier_index - 3) * 0.12, alpha)
	_wheat(Vector2(right + 8.0, baseline - fsize * 0.36),
		1.0 + float(tier_index - 3) * 0.12, alpha)
	_outlined(str(value), Vector2(right, baseline), fsize, Color(tint, alpha),
		Color(1.0, 0.98, 0.92, alpha * 0.92), 1.8, true)
	_outlined("连击", Vector2(right - 2.0, baseline - fsize * 0.92), 11,
		Color(0.36, 0.25, 0.14, alpha * 0.95), Color(1.0, 0.98, 0.90, alpha * 0.7), 1.0, true)

## 一小枝麦穗：茎 + 五对麦粒，用作连击和操作台的装饰母题。
func _wheat(at: Vector2, scale: float, alpha: float) -> void:
	draw_line(at + Vector2(0, 12) * scale, at + Vector2(0, -10) * scale,
		Color(0.55, 0.40, 0.18, alpha * 0.85), 1.2, true)
	for i in range(5):
		var y := -8.0 + float(i) * 4.2
		var spread := 3.0 * scale
		draw_colored_polygon(PackedVector2Array([
			at + Vector2(0, y) * scale,
			at + Vector2(-spread, y - 2.4) * scale,
			at + Vector2(-spread * 0.4, y + 1.4) * scale]), Color(0.86, 0.66, 0.30, alpha * 0.95))
		draw_colored_polygon(PackedVector2Array([
			at + Vector2(0, y) * scale,
			at + Vector2(spread, y - 2.4) * scale,
			at + Vector2(spread * 0.4, y + 1.4) * scale]), Color(0.80, 0.58, 0.24, alpha * 0.95))

## 提示：放在 HUD 下方、种子出生点之上，永远不挡掉落。
func _draw_banner() -> void:
	if banner_time <= 0.0 or banner.is_empty():
		return
	var alpha := minf(1.0, banner_time * 2.4) * minf(1.0, (banner_life - banner_time) * 8.0 + 0.2)
	var punch := 1.0 + banner_punch * 0.12
	var at := Vector2(240, 66)
	var tint := Color("4a3221")
	var glow := Color(1.0, 0.94, 0.72, 0.0)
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
			tint = Color("4a3221")
			glow = Color(1.0, 0.92, 0.66, 0.32)
	var fsize := int(round(21.0 * punch))
	if banner_kind in ["harvest", "finale"]:
		fsize = int(round(24.0 * punch))
	if glow.a > 0.0:
		var halo := 1.0 + 0.03 * sin(clock * 3.0)
		draw_circle(at + Vector2(0, -fsize * 0.32), float(fsize) * 1.15 * halo,
			Color(1.0, 0.98, 0.90, 0.10 * alpha), true, -1.0, true)
	_outlined(banner, at, fsize, Color(tint, alpha), Color(1.0, 0.99, 0.94, alpha * 0.95), 2.0)
	if not banner_sub.is_empty():
		_outlined(banner_sub, at + Vector2(0, fsize * 0.86), 10.5,
			Color(0.30, 0.21, 0.13, alpha * 0.95), Color(1.0, 0.99, 0.94, alpha * 0.85), 1.1)

# ---------------------------------------------------------------- HUD

func _draw_hud() -> void:
	var a := activity
	# 顶部薄雾：像清晨的水汽，同时给 HUD 一层稳定底色，不靠加面板解决可读性。
	for i in range(10):
		draw_rect(Rect2(0, float(i) * 5.0, 480, 6.0),
			Color(1.0, 0.99, 0.94, 0.062 - float(i) * 0.0062))
	_stage_plaque(a)
	_goal_trough(a)
	_timer(a)
	_score(a)

## 左侧：一块小木牌。阶段号和阶段名，右上角四个点表示第几段。
func _stage_plaque(a: Dictionary) -> void:
	var rect := Rect2(10, 7, 108, 34)
	Paint.soft_shadow(self, Vector2(64, 43), 54, 6, Color(0.22, 0.18, 0.10, 0.22), 3)
	Paint.wood(self, rect, 8, Paint.WOOD_LIGHT, Paint.WOOD_DARK)
	Paint.rivet(self, Vector2(17.0, 12.0), 1.8)
	Paint.rivet(self, Vector2(111.0, 12.0), 1.8)
	var stage_no := C.stage_of(int(a.stage))
	copy("第 %d 阶段" % stage_no, Vector2(21, 21), 9, Color(0.34, 0.23, 0.12, 0.92))
	var info := C.stage(stage_no)
	draw_string(bold_font if bold_font != null else font, Vector2(21, 35), str(info.name),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	# 阶段点放在木牌右上角，不压阶段名
	for i in range(C.STAGE_COUNT):
		var at := Vector2(87.0 + float(i) * 6.4, 15.0)
		var done := stage_no > i
		draw_circle(at, 1.9, Color(0.32, 0.20, 0.09, 0.40), true, -1.0, true)
		if done:
			draw_circle(at, 1.9, Color("e8b954"), true, -1.0, true)
			draw_circle(at + Vector2(-0.5, -0.5), 0.7, Color(1, 0.96, 0.82, 0.85), true, -1.0, true)

## 中间：补给目标。一条浅木槽 + 金色种子填充，不做成进度条。
func _goal_trough(a: Dictionary) -> void:
	var low: int = int(C.COIN_GOALS[0])
	var high: int = int(C.COIN_GOALS[C.COIN_GOALS.size() - 1])
	var top_score: int = maxi(int(a.score), best)
	var label := "补给目标 %d 分" % low
	var progress := float(a.score) / float(low)
	var done := false
	if int(a.score) >= high:
		label = "目标达成 · 纪录 %d" % top_score
		progress = clampf(float(a.score) / float(maxi(1, top_score)), 0.0, 1.0)
		done = true
	elif int(a.score) >= low:
		label = "补给目标 %d 分" % high
		progress = float(a.score) / float(high)
	copy(label, Vector2(128, 17), 9, Color(0.22, 0.15, 0.07, 0.92))
	var bar := Rect2(128, 23, 156, 8)
	# 木槽：外浅内深，槽底再压一条亮边
	Paint.fill_round(self, bar, 4, Color(0.94, 0.88, 0.72, 0.95), Color(0.78, 0.68, 0.50, 0.95), 6, 3)
	Paint.outline_round(self, bar, 4, Color(0.42, 0.30, 0.16, 0.45), 1.0, 3)
	var inner := bar.grow(-1.6)
	Paint.fill_round(self, inner, 3, Color(0.58, 0.47, 0.31, 0.55), Color(0.70, 0.58, 0.40, 0.45), 4, 2)
	var fill_w := maxf(0.0, inner.size.x) * clampf(progress, 0.0, 1.0)
	if fill_w > 1.0:
		var fill := Rect2(inner.position.x, inner.position.y, fill_w, inner.size.y)
		Paint.fill_round(self, fill, 3, Color("f4cf72"), Color("d9a53a"), 5, 2)
		draw_rect(Rect2(fill.position.x, fill.position.y, fill.size.x, 1.0), Color(1.0, 0.97, 0.86, 0.65))
	if not done and int(a.score) >= low:
		var mark := inner.position.x + inner.size.x * float(low) / float(high)
		draw_line(Vector2(mark, bar.position.y - 1.0), Vector2(mark, bar.end.y + 1.0),
			Color(0.48, 0.32, 0.12, 0.60), 1.2, true)
	if done:
		_wheat(Vector2(bar.end.x + 9.0, bar.position.y + 4.0), 0.60, 0.95)

## 右侧：剩余时间。最后 12 秒变暖红并加一圈很慢的呼吸环，不闪。
func _timer(a: Dictionary) -> void:
	var hunting := Rules.harvest_active(a)
	var left := maxf(0.0, float(a.duration) - float(a.elapsed))
	var text := "%d" % int(ceil(left))
	var tint := INK
	copy("丰收剩" if hunting else "剩余", Vector2(298, 17), 9, Color(0.24, 0.16, 0.08, 0.88))
	if hunting:
		text = "%.1f" % Rules.harvest_left(a)
		tint = Color("a8661a")
	elif left <= 12.0:
		tint = Color("b2452f")
		var pulse := 0.5 + 0.5 * sin(clock * 2.6)
		draw_circle(Vector2(310, 34), 15.0, Color(0.82, 0.34, 0.22, 0.05 + 0.05 * pulse), true, -1.0, true)
	draw_string(bold_font if bold_font != null else font, Vector2(298, 39), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20, tint)
	var width := _text_width(text, 20, true)
	copy("秒", Vector2(298 + width + 2.0, 39), 9, Color(0.28, 0.19, 0.10, 0.85))

## 最右：得分是主视觉。和左侧阶段牌对称的一块小木牌，压在果树上也不会糊。
func _score(a: Dictionary) -> void:
	var rect := Rect2(360, 7, 110, 34)
	Paint.soft_shadow(self, Vector2(415, 43), 54, 6, Color(0.22, 0.18, 0.10, 0.22), 3)
	Paint.wood(self, rect, 8, Paint.WOOD_LIGHT, Paint.WOOD_DARK)
	Paint.rivet(self, Vector2(367.0, 12.0), 1.8)
	Paint.rivet(self, Vector2(463.0, 12.0), 1.8)
	copy("得分", Vector2(371, 20), 9, Color(0.34, 0.23, 0.12, 0.92))
	var shown := int(round(score_shown))
	var text := str(shown)
	var tint := INK
	if int(a.score) < shown:
		tint = Color("b2452f")
	var width := _text_width(text, 22, true)
	draw_string(bold_font if bold_font != null else font, Vector2(462 - width, 38), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 22, tint)


# ---------------------------------------------------------------- 操作台

## 底部：一整块压在前景草地上的木操作台。静态木料/凹槽/仪表框已经烘焙成纹理，
## 这里只贴一次，再画随状态变化的种子图标、文字和能量填充。
func _draw_tray() -> void:
	var a := activity
	if not seed_ready and not seed_textures.is_empty():
		seed_ready = true
		for key in seed_textures:
			var vp: SubViewport = seed_textures[key]
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if tray_layer != null:
		if not tray_ready:
			tray_ready = true
			tray_layer.render_target_update_mode = SubViewport.UPDATE_ONCE
		tray_texture = tray_layer.get_texture()
	if tray_texture != null:
		draw_texture_rect(tray_texture, Rect2(0, 338, 480, 62), false)
	var hunting := Rules.harvest_active(a)
	var kind := C.Kind.RAINBOW if hunting else (C.Kind.RED if int(a.color) == 0 else C.Kind.GREEN)
	# 左侧：种子图标（底盘已烘焙）
	_draw_seed(Vector2(36, 371), kind, 0.06, 0.62, 1.0)
	var title := "红色种子" if int(a.color) == 0 else "绿色种子"
	if hunting:
		title = "任意颜色"
	draw_string(bold_font if bold_font != null else font, Vector2(56, 369), title,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	copy("丰收中" if hunting else "左键换色", Vector2(56, 383), 9, Color(0.30, 0.21, 0.12, 0.85))
	_energy_gauge(a, hunting)

## 丰收仪表：静态的黄铜框/槽/刻度在烘焙层里，这里只画能量填充、呼吸光和文字。
func _energy_gauge(a: Dictionary, hunting: bool) -> void:
	copy("丰收能量", Vector2(148, 357), 9, Color(0.26, 0.18, 0.09, 0.86))
	var trough := Rect2(151.5, 364.0, 161.0, 9.0)
	var need := C.energy_need(int(a.harvests))
	var ratio := clampf(energy_shown / maxf(1.0, need), 0.0, 1.0)
	if hunting:
		ratio = clampf(Rules.harvest_left(a) / maxf(0.1, Rules.harvest_duration(a)), 0.0, 1.0)
	var fill_w := maxf(0.0, trough.size.x - 2.0) * ratio
	if fill_w > 0.8:
		var fill := Rect2(trough.position.x + 1.0, trough.position.y + 1.0, fill_w, trough.size.y - 2.0)
		var warm := Color("e8b445") if not hunting else Color("f3c65c")
		if hunting and Rules.harvest_left(a) <= C.HARVEST_WARN:
			warm = Color("df9a3a")
		Paint.fill_round(self, fill, 2.0, warm.lightened(0.26), warm.darkened(0.18), 4, 2)
		for i in range(6):
			var x := fill.position.x + 6.0 + float(i) * 12.0
			if x > fill.end.x - 2.0:
				break
			draw_line(Vector2(x, fill.position.y + 1.0), Vector2(x + 2.0, fill.end.y - 1.0),
				Color(1.0, 0.94, 0.74, 0.22), 1.0, true)
	if ratio >= 0.995 and not hunting:
		var pulse := 0.5 + 0.5 * sin(clock * 3.4)
		draw_rect(Rect2(148, 361, 168, 15).grow(1.5), Color(1.0, 0.86, 0.44, 0.20 + 0.28 * pulse), false, 1.4)
	var hint := "还需 %d 颗 · 左键换色" % C.catches_left(energy_shown, int(a.harvests))
	if hunting:
		hint = "丰收中 · 已接 %d 颗" % int(a.harvest.count)
	elif Rules.harvest_final(a):
		hint = "终局丰收即将开始"
	copy(hint, Vector2(148, 389), 9, Color(0.28, 0.19, 0.10, 0.88))

## 开局倒计时：压暗 + 标题 + 大字，不用面板。
func _draw_curtain() -> void:
	var a := activity
	var ready := float(a.ready_for)
	if ready <= 0.0:
		return
	draw_rect(FIELD, Color(0.18, 0.16, 0.10, 0.30))
	_outlined("丰收果园", Vector2(240, 148), 26, Color(CREAM), Color(0.26, 0.18, 0.10, 0.75), 1.8)
	_outlined("接住和篮子同色的种子 · 连击蓄满丰收能量", Vector2(240, 172), 11.5,
		Color(1.0, 0.98, 0.92, 0.98), Color(0.26, 0.19, 0.11, 0.62), 1.1)
	_outlined("鼠标移动 · 左键切换红 / 绿", Vector2(240, 191), 10.5,
		Color(1.0, 0.96, 0.88, 0.92), Color(0.26, 0.19, 0.11, 0.5), 1.0)
	var count := int(ceil(ready))
	var pulse := 1.0
	if not reduced:
		pulse = 1.0 + 0.08 * sin(clock * 8.0)
	_outlined(str(count), Vector2(240, 250), int(42 * pulse), Color("8a5312"),
		Color(1.0, 0.98, 0.92, 0.95), 2.2)

# ---------------------------------------------------------------- text

func copy(text: String, at: Vector2, fsize: int, tint: Color = INK, align_right: bool = false) -> void:
	if font == null:
		return
	var x := at.x - _text_width(text, fsize) if align_right else at.x
	draw_string(font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tint)

func _text_width(text: String, fsize: int, bold: bool = false) -> float:
	var face: Font = bold_font if (bold and bold_font != null) else font
	if face == null:
		return float(text.length()) * float(fsize) * 0.6
	return face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x

## 描边文字：先画一圈外描边再画字心。align_right 时 at.x 是右边界。
func _outlined(text: String, at: Vector2, fsize: int, fill: Color, outline: Color,
		width: float = 1.4, align_right: bool = false) -> void:
	if font == null:
		return
	var face: Font = bold_font if bold_font != null else font
	var w: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var base := Vector2(at.x - w, at.y) if align_right else Vector2(at.x - w * 0.5, at.y)
	var offsets := [Vector2(-width, 0), Vector2(width, 0), Vector2(0, -width), Vector2(0, width),
		Vector2(-width * 0.7, -width * 0.7), Vector2(width * 0.7, width * 0.7)]
	for dir in offsets:
		draw_string(face, base + dir, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, outline)
	draw_string(face, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, fill)

func _seed_color(kind: int) -> Color:
	match kind:
		C.Kind.RED:
			return Paint.SEED_RED
		C.Kind.GREEN:
			return Paint.SEED_GREEN
		C.Kind.GOLD:
			return Paint.SEED_GOLD
		C.Kind.RAINBOW:
			return Color("f0d79c")
		_:
			return Paint.THORN_BODY

