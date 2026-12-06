extends SceneTree
## S7-3 小游戏结算美术证据。走真实 app + 真实结算链路（start_activity → Rules.end → camp_tick），
## 只改结算前的成绩/金币字段，不绕过任何钱包逻辑。Run:
## godot --path game --script res://tests/s7_3_result_shot.gd -- <report.json> --test-user [--tag=before]

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe
const EconomyArcade = preload("res://scripts/garden_guard/economy/arcade_registry.gd")

var app: Node
var folder := ""
var tag := "run"
var failures: Array[String] = []
var shots := 0
var log_rows: Array = []

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 3) -> void:
	for i in range(count):
		await process_frame

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(2)
		return
	for arg in args:
		if arg.begins_with("--tag="):
			tag = arg.substr(6)
	var report := args[0]
	folder = report.get_base_dir().path_join("s7-3-result").path_join(tag)
	DirAccess.make_dir_recursive_absolute(folder)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://s7_3_result_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(10)
	app.switch_mode("pet")
	app.model.state.profile.coins = 6100
	await frames(4)

	# 五款游戏 × 典型状态
	await page("play_pea", "01-pea-normal", {"score": 268, "catches": 163, "goldens": 6,
		"harvests": 5, "best_combo": 41, "stage": 8, "won": true, "credit": 268, "ms": 118000})
	await page("play_pea", "02-pea-zero", {"score": 0, "catches": 4, "goldens": 0,
		"harvests": 0, "best_combo": 0, "stage": 1, "won": true, "credit": 0, "ms": 30000})
	await page("play_pea", "03-pea-record", {"score": 720, "catches": 268, "goldens": 24,
		"harvests": 12, "best_combo": 96, "stage": 12, "won": true, "credit": 720, "ms": 120000,
		"best_before": {"arcade_best": {"play_pea": 300}}})
	await page("play_bubble", "04-bubble-normal", {"score": 240, "best_combo": 4,
		"won": false, "credit": 240, "ms": 96000, "bubble": {"max_pop": 6, "max_fall": 4,
		"reached": 4, "cleared": 3, "reason": "泡泡到达警戒线"}})
	await page("play_bubble", "05-bubble-zero", {"score": 0, "best_combo": 0,
		"won": false, "credit": 0, "ms": 12000, "bubble": {"max_pop": 0, "max_fall": 0,
		"reached": 1, "cleared": 0, "reason": "泡泡到达警戒线"}})
	await page("play_ball", "06-ball-normal", {"score": 380, "best_combo": 7, "stage": 3,
		"won": false, "credit": 380, "ms": 150000})
	await page("play_ball", "07-ball-record", {"score": 920, "best_combo": 18, "stage": 3,
		"won": true, "credit": 920, "ms": 170000,
		"best_before": {"breakout_best": {"stage": 1, "combo": 2, "cleared": 0}}})
	await page("play_pinball", "08-pinball-normal", {"score": 210, "best_combo": 9,
		"won": false, "credit": 210, "ms": 140000, "missions": 3})
	await page("play_pinball", "09-pinball-zero", {"score": 0, "best_combo": 0,
		"won": false, "credit": 0, "ms": 9000, "missions": 0})
	await page("play_marble", "10-marble-page", {"score": 460, "best_combo": 8, "level": 3,
		"wave": 2, "waves": 3, "level_done": true, "won": true, "credit": 460, "ms": 130000})
	# 连珠小径局内弹窗：通关与失守都留在同一局里
	await popup("play_marble", "11-marble-popup-clear", {"level": 3, "score": 320,
		"best_combo": 6, "done": true, "ms": 118000})
	await popup("play_marble", "12-marble-popup-fail", {"level": 4, "score": 180,
		"best_combo": 3, "done": false, "ms": 96000})
	# 长数字：大额金币 + 六位余额
	app.model.state.profile.coins = 1234567
	await page("play_pea", "13-pea-long", {"score": 9980, "catches": 620, "goldens": 120,
		"harvests": 40, "best_combo": 240, "stage": 12, "won": true, "credit": 9980, "ms": 120000})
	# 大字号：同一套版式在 large_text 下不能挤爆
	app.model.state.settings.large_text = true
	app.model.state.profile.coins = 6100
	await page("play_pinball", "16-pinball-large-text", {"score": 210, "best_combo": 9,
		"won": false, "credit": 210, "ms": 140000, "missions": 3})
	await popup("play_marble", "17-marble-popup-large-text", {"level": 4, "score": 180,
		"best_combo": 3, "done": false, "ms": 96000})
	# 窗口缩放：1:1 逻辑尺寸里看细节，2 倍尺寸里看伸缩。
	var saved: Vector2i = app.companion_window.size
	for spec in [["14-pea-native-480x400", Vector2i(480, 400)], ["15-pea-large-960x800", Vector2i(960, 800)]]:
		app.companion_window.size = spec[1]
		await frames(8)
		await capture(spec[0])
	app.companion_window.size = saved
	await frames(3)
	write_report(report)

func write_report(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"tag": tag, "shots": shots, "failures": failures,
		"rows": log_rows}, "  "))
	file.close()
	if failures.is_empty():
		print("S7-3 result shots: ", shots, " images -> ", folder)
	else:
		print("S7-3 result shots FAILED: ", failures)
	quit(0 if failures.is_empty() else 1)

func reset_profiles() -> void:
	app.model.camp_goals.stop_activity()
	app.model.state.camp.activity_done = []
	app.model.state.camp.play_rewards = []
	app.model.state.camp.activity_result = {}
	app.model.state.profile.supply = 1

## 整页结算：替换成可控 rng 的新局，写入成绩后走 Rules.end。
func page(kind: String, label: String, spec: Dictionary) -> void:
	reset_profiles()
	for key in spec.get("best_before", {}):
		app.model.state.camp[key] = spec.best_before[key].duplicate(true)
	if not app.model.camp_goals.start_activity(kind):
		failures.append(label + ": cannot start")
		return
	var current: Dictionary = app.model.state.camp.activity
	var a: Dictionary = Rules.new_game(kind, 987654, false, int(spec.get("stage", 1)), true)
	a.id = current.id
	a.actor = current.actor
	if kind == "play_marble":
		# 连珠小径的关卡是存档决定的，起始关按真实进度取。
		a.level = int(spec.get("level", 1))
		a.wave = int(spec.get("wave", 1))
		a.level_done = bool(spec.get("level_done", false))
	if spec.has("best_combo"):
		a.best_combo = int(spec.best_combo)
	for field in ["catches", "goldens", "harvests"]:
		if spec.has(field) and a.has(field):
			a[field] = int(spec[field])
	if spec.has("bubble") and a.has("bubble"):
		a.bubble.max_pop = int(spec.bubble.max_pop)
		a.bubble.max_fall = int(spec.bubble.max_fall)
		a.bubble.reached = int(spec.bubble.reached)
		a.bubble.cleared = int(spec.bubble.cleared)
		a.bubble.credit = int(spec.get("credit", 0))
		a.feedback = str(spec.bubble.reason)
	if spec.has("breakout") and a.has("breakout"):
		a.breakout.left = int(spec.breakout.left)
	if spec.has("missions") and a.has("pinball"):
		a.pinball.completed = int(spec.missions)
	a.score = int(spec.get("score", 0))
	a.economy_ms = float(spec.get("ms", 60000))
	a.economy_credit = int(spec.get("credit", 0))
	a.ready_for = 0.0
	a.won = bool(spec.get("won", false))
	app.model.state.camp.activity = a
	app.resize_companion()
	await frames(4)
	if kind == "play_marble":
		Rules.Marble.finish(a, bool(spec.get("won", false)))
	else:
		Rules.end(a, bool(spec.get("won", false)))
	a.end_for = 0.0
	app._process(0.01)
	app.desktop_view.refresh()
	await frames(2)
	var result: Dictionary = app.model.state.camp.activity_result
	if result.is_empty():
		print("SETTLE FAILED ", label, " activity empty=", app.model.state.camp.activity.is_empty(),
			" keys=", app.model.state.camp.activity.keys(), " model err=", app.model.last_error,
			" store=", app.store.error)
	log_rows.append({"label": label, "kind": kind, "coins": result.get("coins", -1),
		"score": result.get("score", -1), "reward": result.get("reward", -1),
		"full": result.get("full", false), "token": result.get("token_earned", false)})
	await capture(label)
	await create_timer(1.6).timeout
	await capture(label + "-settled")
	if label == "10-marble-page":
		for child in app.desktop_view.get_children():
			if child is Control and child.visible:
				print("  child ", child.name, " ", child.get_class(), " rect=", child.get_rect(),
					" a=", child.modulate.a, " labels=", child.find_children("*", "Label", true, false).size())

## 连珠小径局内弹窗：不结算，只让关卡结束层出现。
func popup(kind: String, label: String, spec: Dictionary) -> void:
	reset_profiles()
	if not app.model.camp_goals.start_activity(kind):
		failures.append(label + ": cannot start")
		return
	var current: Dictionary = app.model.state.camp.activity
	var a: Dictionary = Rules.new_game(kind, 4567, false, int(spec.get("level", 1)), false)
	a.id = current.id
	a.actor = current.actor
	a.level = int(spec.get("level", 1))
	a.score = int(spec.get("score", 0))
	a.best_combo = int(spec.get("best_combo", 0))
	a.economy_credit = int(spec.get("score", 0))
	a.economy_ms = float(spec.get("ms", 120000))
	a.level_done = bool(spec.get("done", false))
	a.hold_result = not bool(spec.get("done", false))
	a.won = bool(spec.get("done", false))
	if not a.level_done:
		a.ended = true
	app.model.state.camp.activity = a
	app.resize_companion()
	await frames(6)
	await capture(label + "-settled")

func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	if label.find("01-pea") >= 0:
		for node in app.find_children("*", "Control", true, false):
			if node.get_class() == "ResourceFloat" or str(node.name).begins_with("ResourceFloat"):
				print("FLOAT ", node.get_parent().name, " a=", node.modulate.a, " text=", node.get_node("Value").text,
					" small=", app.small_mode(), " mode=", app.model.state.model if false else app.model.state.mode,
					" flag=", app.desktop_view.get("result_page_open"))
	var image: Image = app.current_window().get_texture().get_image()
	if image == null or image.is_empty():
		failures.append("empty capture " + label)
		return
	if image.save_png(folder.path_join(label + ".png")) != OK:
		failures.append("save capture " + label)
		return
	shots += 1
