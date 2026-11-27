extends SceneTree
## 开发期截图工具（不进发布路径）。
## godot --path game --script res://tests/seed_shot.gd -- --out <dir>

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe
const Seed = preload("res://scripts/garden_guard/s5_seed_rules.gd")
const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const SeedView = preload("res://scripts/garden_guard/s5_seed_view.gd")
const SeedAudio = preload("res://scripts/garden_guard/s5_seed_audio.gd")
const Art = preload("res://scripts/garden_guard/art_library.gd")

var out_dir := "user://shots"
var font: Font
var chrome: Control
var view: SeedView
var audio: Node
var activity: Dictionary
var portrait: Texture2D
var life: SpriteFrames

func _initialize() -> void:
	call_deferred("_run")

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
	var art := Art.new()
	portrait = art.portrait("bigmouth")
	life = art.life_frames("bigmouth")
	audio = SeedAudio.new()
	audio.set("muted", true)
	root.add_child(audio)
	await idle_shots()
	await catch_shots()
	await pattern_shots()
	await harvest_shots()
	await finale_shots()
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
	view.configure(activity, font, 4, portrait, 1.0, life, 1.0)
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
		inject(0, 132.0, 120.0 + float(i) * 40.0, 124.0)
	inject(2, 344.0, 118.0, 124.0)
	inject(1, 344.0, 190.0, 124.0)
	await shot("seed_pattern_fork")
	await build(11, 3)
	inject(4, 336.0, 150.0, 124.0)
	inject(1, 132.0, 140.0, 124.0)
	inject(1, 132.0, 196.0, 124.0)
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
