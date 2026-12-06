extends SceneTree
## 开发期截图工具（不进发布路径）。
## godot --path game --script res://tests/seed_shot.gd -- --out <dir>

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe
const Seed = preload("res://scripts/garden_guard/s5_seed_rules.gd")
const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const SeedView = preload("res://scripts/garden_guard/s5_seed_view.gd")
const SeedAudio = preload("res://scripts/garden_guard/s5_seed_audio.gd")

var out_dir := "user://shots"
var font: Font
var chrome: Control
var view: SeedView
var audio: Node
var activity: Dictionary

func _initialize() -> void:
	call_deferred("_run")



## 五种种子的阵型 + 高连击，用于交付验收。
func showcase_shots() -> void:
	await build(11, 3)
	activity.stage = 3
	activity.color = 0
	inject(0, 118.0, 96.0, 0.0)
	inject(1, 190.0, 150.0, 0.0)
	inject(2, 262.0, 108.0, 0.0)
	inject(3, 330.0, 158.0, 0.0)
	inject(4, 396.0, 118.0, 0.0)
	activity.combo = 32
	activity.best_combo = 32
	for i in range(3):
		view.frame(activity, 1.0 / 60.0, false, 4, audio)
		activity.combo = 32
	view.set("combo_title", "手速惊人")
	view.set("combo_title_time", 1.3)
	view.set("combo_scale", 1.06)
	for i in range(2):
		view.frame(activity, 1.0 / 60.0, false, 4, audio)
		activity.combo = 32
	await shot("seed_mixed")
## 篮口边缘：篮子推到最左/最右，种子落在判定边缘，检查视觉开口与判定是否一致。
func edge_shots() -> void:
	await build(17)
	activity.pet_x = C.PET_MIN
	view.set("body_x", C.PET_MIN)
	view.set("last_color", activity.color)
	inject(0, C.PET_MIN + C.CATCH_HALF - 0.5, C.CATCH_TOP + 1.0, 0.0)
	view.frame(activity, 1.0 / 60.0, false, 4, audio)
	await shot("seed_edge_left")
	var before: int = int(activity.catches)
	Rules.tick(activity, 1.0 / 120.0)
	view.frame(activity, 1.0 / 120.0, false, 4, audio)
	print("edge_left catch=", int(activity.catches) - before)
	await zoom("seed_edge_left_zoom", Rect2i(0, 235, 190, 115))
	await build(17)
	activity.pet_x = C.PET_MAX
	view.set("body_x", C.PET_MAX)
	view.set("last_color", activity.color)
	inject(0, C.PET_MAX - C.CATCH_HALF + 0.5, C.CATCH_TOP + 1.0, 0.0)
	view.frame(activity, 1.0 / 60.0, false, 4, audio)
	await shot("seed_edge_right")
	var before_r: int = int(activity.catches)
	Rules.tick(activity, 1.0 / 120.0)
	view.frame(activity, 1.0 / 120.0, false, 4, audio)
	print("edge_right catch=", int(activity.catches) - before_r)
	await zoom("seed_edge_right_zoom", Rect2i(290, 235, 190, 115))


## 素材总览：五颗种子在真实绘制管线下的大图与实际尺寸对照。
class Gallery extends Control:
	const P = preload("res://scripts/garden_guard/s5_seed_paint.gd")
	var face: Font
	var bold: Font
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 480, 400), Color("f7f1e1"))
		draw_rect(Rect2(0, 0, 480, 44), Color("fdf7e8"))
		draw_string(bold, Vector2(20, 29), "五种种子 · 素材总览", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("3b3026"))
		var names := ["红种子", "绿种子", "黄金种子", "彩虹种子", "荆棘种子"]
		for i in range(5):
			var x := 52.0 + float(i) * 94.0
			P.seed_at(self, Vector2(x, 132), i, -0.06, 2.5, 1.0)
			draw_string(face, Vector2(x - 24.0, 196), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("5a4a3a"))
			draw_string(face, Vector2(x - 24.0, 210), "4 倍", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("8a7663"))
			# 实际游戏尺寸
			P.seed_at(self, Vector2(x, 262), i, -0.06, 1.0, 1.0)
			draw_string(face, Vector2(x - 24.0, 292), "实际尺寸", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("8a7663"))
		# 落地时的 0.3 倍
		for i in range(5):
			P.seed_at(self, Vector2(64.0 + float(i) * 88.0, 330), i, 0.2, 0.32, 1.0)
		draw_string(face, Vector2(20, 356), "篮内尺寸", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("8a7663"))
		draw_string(face, Vector2(20, 384), "同一光源（左上）、同一套描边与体积处理；黄金最亮、荆棘最暗，靠轮廓区分。",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("8a7663"))

func gallery_shot() -> void:
	var holder := Control.new()
	holder.size = Vector2(480, 400)
	root.add_child(holder)
	var g := Gallery.new()
	g.size = Vector2(480, 400)
	g.face = font
	g.bold = load("res://scripts/garden_guard/s5_ui_kit.gd").font(font, 0.55)
	holder.add_child(g)
	await shot("seed_gallery")
	holder.queue_free()
	await process_frame
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--out" and i + 1 < args.size():
			out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	root.transparent_bg = true
	root.size = Vector2i(480, 400)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = Vector2i(480, 400)
	await process_frame
	await process_frame
	font = load("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
	audio = SeedAudio.new()
	audio.set("muted", true)
	root.add_child(audio)
	await idle_shots()
	await catch_shots()
	await pattern_shots()
	await harvest_shots()
	await finale_shots()
	await showcase_shots()
	await gallery_shot()
	await edge_shots()
	quit(0)

func build(seed_value: int = 11, stage: int = 1) -> void:
	activity = Rules.new_game("play_pea", seed_value, false)
	activity.ready_for = 0.0
	activity.stage = clampi(stage, 1, C.STAGE_COUNT)
	activity.spawn_in = 99.0
	activity.queue = []
	if view != null:
		chrome.queue_free()
		await process_frame
	chrome = Control.new()
	chrome.size = Vector2(480, 400)
	chrome.theme = theme()
	root.add_child(chrome)
	view = SeedView.new()
	view.position = Vector2.ZERO
	view.size = Vector2(480, 400)
	chrome.add_child(view)
	view.configure(activity, font, 4)
	view.set_best(268)

func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 18
	for type in ["Label", "Button"]:
		t.set_color("font_color", type, Color("493126"))
		t.set_font("font", type, font)
	return t

func settle(frames: int) -> void:
	for i in range(frames):
		Rules.tick(activity, 1.0 / 60.0)
		view.frame(activity, 1.0 / 60.0, false, 4, audio)
	await process_frame
	await process_frame

func shot(name: String) -> void:
	await process_frame
	await process_frame
	var image: Image = root.get_texture().get_image()
	image.save_png(out_dir + "/" + name + ".png")

func zoom(name: String, region: Rect2i) -> void:
	await process_frame
	var image: Image = root.get_texture().get_image()
	var crop := image.get_region(region)
	crop.resize(region.size.x * 3, region.size.y * 3, Image.INTERPOLATE_NEAREST)
	crop.save_png(out_dir + "/" + name + ".png")

func inject(kind: int, x: float, y: float, fall: float = 120.0, wave: float = 0.0, phase: float = 0.0) -> void:
	activity.seeds.append({"id": Seed.next_id(activity), "x": x, "y": y, "fall": fall, "vx": 0.0,
		"dvx": 0.0, "wave": wave, "phase": phase, "kind": kind, "spin": 0.35, "t": 1.4})

# ---------------------------------------------------------------- shots

func idle_shots() -> void:
	await build(11)
	await settle(70)
	await shot("seed_idle")
	await zoom("seed_basket_zoom", Rect2i(150, 235, 180, 110))
	await zoom("seed_hud_zoom", Rect2i(0, 0, 480, 66))
	await zoom("seed_tray_zoom", Rect2i(0, 330, 480, 70))
	# 绿色状态：和红色用同一套三重提示，确认两种颜色都一眼可辨。
	activity.color = 1
	await settle(10)
	await shot("seed_idle_green")
	await zoom("seed_basket_green_zoom", Rect2i(150, 235, 180, 110))
	await zoom("seed_scene_zoom", Rect2i(10, 50, 460, 160))
	await zoom("seed_sun_zoom", Rect2i(330, 50, 130, 100))
	await build(11)
	activity.ready_for = 2.4
	await settle(3)
	await shot("seed_ready")

func catch_shots() -> void:
	await build(11)
	activity.color = 0
	activity.pet_x = 240.0
	inject(0, 236.0, 268.0)
	var before: int = int(activity.score)
	var guard := 0
	while activity.score == before and guard < 240:
		guard += 1
		Rules.tick(activity, 1.0 / 120.0)
		view.frame(activity, 1.0 / 120.0, false, 4, audio)
	await shot("seed_catch_0")
	await zoom("seed_catch_zoom", Rect2i(160, 230, 170, 110))
	for i in range(10):
		Rules.tick(activity, 1.0 / 60.0)
		view.frame(activity, 1.0 / 60.0, false, 4, audio)
	await shot("seed_catch_1")
	# 连击文字
	activity.combo = 12
	activity.best_combo = 12
	for i in range(5):
		Rules.tick(activity, 1.0 / 60.0)
		view.frame(activity, 1.0 / 60.0, false, 4, audio)
		activity.combo = 12
	await shot("seed_combo")
	await zoom("seed_combo_zoom", Rect2i(150, 96, 190, 96))
	# 黄金种子
	inject(2, 240.0, 282.0)
	var score_before: int = int(activity.score)
	guard = 0
	while activity.score == score_before and guard < 240:
		guard += 1
		Rules.tick(activity, 1.0 / 120.0)
		view.frame(activity, 1.0 / 120.0, false, 4, audio)
	await shot("seed_gold")
	await zoom("seed_gold_zoom", Rect2i(165, 215, 165, 120))

## 六种阵型各来一张：连珠 / 交替 / 波浪 / 分叉 / 荆棘 / 黄金
func pattern_shots() -> void:
	await build(11, 2)
	var stream := [[120, 110], [142, 132], [164, 154], [186, 176]]
	for i in range(stream.size()):
		inject(0, float(stream[i][0]) + 60.0, float(stream[i][1]), 118.0)
	await shot("seed_pattern_stream")
	await build(11, 2)
	for i in range(4):
		inject(i % 2, 200.0 + float(i) * 12.0, 96.0 + float(i) * 34.0, 116.0)
	await shot("seed_pattern_alternate")
	await build(11, 3)
	for i in range(5):
		inject(1, 120.0 + float(i) * 46.0, 104.0 + float(i) * 30.0, 124.0, 42.0, float(i) * 0.95)
	await shot("seed_pattern_wave")
	await build(11, 3)
	for i in range(3):
		inject(0, 128.0, 120.0 + float(i) * 34.0, 124.0)
	inject(2, 352.0, 118.0, 124.0)
	inject(2, 352.0, 176.0, 124.0)
	await shot("seed_pattern_fork")
	await build(11, 3)
	inject(4, 240.0, 120.0, 124.0)
	inject(1, 124.0, 150.0, 124.0)
	inject(1, 356.0, 190.0, 124.0)
	await shot("seed_pattern_thorn")
	await build(11, 4)
	inject(2, 150.0, 120.0, 138.0)
	inject(2, 240.0, 96.0, 138.0)
	inject(2, 330.0, 140.0, 138.0)
	await shot("seed_pattern_gold")
	# 彩虹种子特写：确认是种子形状而不是彩色圆靶
	await build(11)
	inject(3, 180.0, 170.0, 0.0)
	inject(3, 240.0, 150.0, 0.0)
	inject(3, 300.0, 176.0, 0.0)
	for i in range(4):
		view.frame(activity, 1.0 / 60.0, false, 4, audio)
	await shot("seed_rainbow")
	await zoom("seed_rainbow_zoom", Rect2i(140, 120, 200, 110))

func harvest_shots() -> void:
	await build(11)
	activity.energy = C.energy_need(0) - C.ENERGY_GAIN
	activity.color = 0
	inject(0, 240.0, 292.0)
	activity.pet_x = 240.0
	for i in range(8):
		Rules.tick(activity, 1.0 / 120.0)
		view.frame(activity, 1.0 / 120.0, false, 4, audio)
	print("phase=", activity.harvest, " energy=", activity.energy)
	await shot("seed_harvest_enter")
	for i in range(160):
		Rules.tick(activity, 1.0 / 60.0)
		view.frame(activity, 1.0 / 60.0, false, 4, audio)
	await shot("seed_harvest_active")
	await zoom("seed_harvest_zoom", Rect2i(120, 190, 240, 160))
	activity.harvest.t = C.HARVEST_DURATION - C.HARVEST_WARN - 0.2
	for i in range(24):
		Rules.tick(activity, 1.0 / 60.0)
		view.frame(activity, 1.0 / 60.0, false, 4, audio)
	await shot("seed_harvest_warn")
	for i in range(90):
		Rules.tick(activity, 1.0 / 60.0)
		view.frame(activity, 1.0 / 60.0, false, 4, audio)
	print("phase_after=", activity.harvest, " seeds=", activity.seeds.size())
	await shot("seed_harvest_end")

func finale_shots() -> void:
	await build(21, 4)
	activity.elapsed = C.FINALE_AT - 0.4
	activity.combo = 18
	activity.best_combo = 18
	for i in range(40):
		Rules.tick(activity, 1.0 / 60.0)
		view.frame(activity, 1.0 / 60.0, false, 4, audio)
	print("finale=", activity.harvest)
	await shot("seed_finale")
	await zoom("seed_finale_zoom", Rect2i(90, 100, 300, 190))
	# 最后 12 秒的冲刺 HUD
	await build(21, 4)
	activity.elapsed = C.DURATION - 8.0
	activity.score = 226
	activity.combo = 24
	activity.best_combo = 24
	await settle(20)
	await shot("seed_sprint")
	await zoom("seed_sprint_hud", Rect2i(0, 0, 480, 66))
