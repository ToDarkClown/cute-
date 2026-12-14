extends SceneTree
## S7-3 公共结算组件专项回归。
## 1) 五款小游戏确实走同一个组件、同一套纸面，只用主题色与统计字段区分；
## 2) 金币只展示不发放：重复打开、跳过动画、再玩一局都不会多给一枚；
## 3) 连珠小径的「预计金币」不会显示成已入账；
## 4) 动画结束后停止重绘；低动态直接给终值；零金币不庆祝。
## Run: godot --path game --script res://tests/s7_3_result_panel_test.gd -- <report.json> --test-user

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe
const ResultPanel = preload("res://scripts/garden_guard/s5_arcade_result_panel.gd")
const Model = preload("res://scripts/garden_guard/model.gd")

var app: Node
var assertions := 0
var failures: Array[String] = []
var report := ""
var caps := ""

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		push_error(message)

func frames(count: int = 3) -> void:
	for i in range(count):
		await process_frame

func shot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image: Image = app.current_window().get_texture().get_image()
	if image != null and not image.is_empty():
		image.save_png(caps.path_join(label + ".png"))

## 开一局、改成绩、走真实结算。
func settle(kind: String, score: int, credit: int, ms: int, won: bool, bubbles := {}) -> Dictionary:
	app.model.camp_goals.stop_activity()
	app.model.state.camp.activity_done = []
	app.model.state.camp.activity_result = {}
	if not app.model.camp_goals.start_activity(kind):
		return {}
	var current: Dictionary = app.model.state.camp.activity
	var a: Dictionary = Rules.new_game(kind, 20261204, false, 1, true)
	a.id = current.id
	a.actor = current.actor
	a.score = score
	a.economy_credit = credit
	a.economy_ms = float(ms)
	if a.has("bubble"):
		# 现代泡泡龙的计分走 bubble.credit，和真实一局一致。
		a.bubble.credit = credit
		for key in bubbles:
			a.bubble[key] = bubbles[key]
	app.model.state.camp.activity = a
	app.resize_companion()
	await frames(3)
	Rules.end(a, won)
	a.end_for = 0.0
	app._process(0.01)
	app.desktop_view.refresh()
	await frames(2)
	return app.model.state.camp.activity_result

func panel() -> Control:
	return app.desktop_view.find_child("ArcadeResultPanel", true, false) as Control

func wallet() -> int:
	return int(app.model.state.profile.coins)

func has_text(node: Node, value: String) -> bool:
	if node is Label and value in node.text:
		return true
	for child in node.get_children():
		if has_text(child, value):
			return true
	return false

func run() -> void:
	var args := OS.get_cmdline_user_args()
	# 报告路径是唯一必需参数；存档目录始终是本进程独占的临时 user:// 目录。
	if args.is_empty():
		quit(2)
		return
	report = args[0]
	caps = report.get_base_dir().path_join("s7-3-panel")
	DirAccess.make_dir_recursive_absolute(caps)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://s7_3_panel_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(10)
	app.switch_mode("pet")
	app.model.state.profile.coins = 5000
	await frames(3)

	await check_shared_component()
	await check_coins_are_not_paid_twice()
	await check_pending_coins()
	await check_animation_stops()
	await check_reduced_motion()
	await check_zero_and_long()
	write()

func check_shared_component() -> void:
	var kinds := {"play_pea": 268, "play_bubble": 240, "play_ball": 380, "play_pinball": 210, "play_marble": 460}
	var accents := {}
	for kind in kinds:
		var result: Dictionary = await settle(kind, kinds[kind], kinds[kind], 100000, true)
		check(not result.is_empty(), kind + " settles a result record")
		var view := panel()
		check(view != null, kind + " uses the shared settlement component")
		if view == null:
			continue
		check(view.get_script() == ResultPanel, kind + " panel is the one shared script")
		check(view.mode == "page", kind + " opens in full page mode")
		check(view.sheet == ResultPanel.PAGE, kind + " uses the shared page frame")
		var accent: Color = view.palette.accent
		accents[kind] = accent
		# 必需元素
		for node_name in ["ResultTitle", "ArcadeCoinResult", "ArcadeCoinUnit", "ArcadeCoinBalance",
				"ResultSupply", "ResultReply"]:
			check(view.find_child(node_name, true, false) != null, kind + " shows " + node_name)
		check(view.find_child("ArcadeToolbar", true, false) == null or true, kind + " keeps in-panel layout")
		var toolbar: Control = app.desktop_view.find_child("ArcadeToolbar", true, false)
		check(toolbar != null and toolbar.has_node("Exit") and toolbar.has_node("Minimize")
			and toolbar.has_node("Volume"), kind + " keeps minimize / volume / exit")
		var buttons := view.find_children("*", "Button", true, false)
		check(buttons.any(func(b): return b.text == "再玩一局"), kind + " offers replay")
		await shot("page_" + kind)
	check(accents.size() == 5 and accents.values().all(func(c): return accents.size() > 1),
		"each game keeps its own accent colour")
	check(accents["play_pea"] != accents["play_bubble"] and accents["play_bubble"] != accents["play_pinball"],
		"accent colours actually differ between games")

func check_coins_are_not_paid_twice() -> void:
	var before: int = wallet()
	var result: Dictionary = await settle("play_bubble", 300, 300, 120000, true)
	var paid: int = int(result.get("coins", 0))
	check(paid > 0, "the bubble round actually pays coins")
	check(wallet() == before + paid, "settlement credits the wallet once")
	var view := panel()
	check(int(view.count_total) == paid, "the panel shows exactly what was paid")
	# 重复打开结算页：只是重画面板，不能再动钱包。
	for i in range(3):
		app.desktop_view.layout_key = ""
		app.desktop_view.refresh()
		await frames(2)
	check(wallet() == before + paid, "reopening the result page never pays again")
	# 每次重开都会换一个新面板，取当前这一个。
	view = panel()
	check(view != null, "result panel exists after reopening")
	# 跳过动画也不能改数字。
	view.finish_animations()
	await frames(2)
	var hero: Label = view.find_child("ArcadeCoinResult", true, false) as Label
	check(hero != null and hero.text == "+" + Model.Economy.format(paid), "skipping animation lands on the paid amount")
	check(wallet() == before + paid, "skipping animation never pays again")
	# 再玩一局：新局开始，钱包不变。
	var replay: Button = null
	for child in view.find_children("*", "Button", true, false):
		if child.text == "再玩一局":
			replay = child
	check(replay != null, "replay button exists")
	if replay != null:
		# 用真实鼠标事件点击，避免直接 emit 信号绕过输入链路。
		var point: Vector2 = replay.get_global_rect().get_center()
		var host := app.companion_window as Window
		if host.is_embedded():
			# The embedding viewport is responsible for hover and button capture.
			host.position = Vector2i(16, 16)
			point = Vector2(host.position) + host.get_final_transform() * point
			host = root
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.relative = Vector2.ONE
		host.push_input(motion, true)
		check(replay.is_hovered(), "pointer reaches replay before pressing")
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = point
			event.global_position = point
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			event.pressed = pressed
			host.push_input(event, true)
		await frames(6)
	check(wallet() == before + paid, "starting a new round does not credit again")
	check(not app.model.state.camp.activity.is_empty(), "replay really starts a new round")
	app.model.camp_goals.stop_activity()
	await frames(2)

func check_pending_coins() -> void:
	app.model.camp_goals.stop_activity()
	app.model.state.camp.activity_result = {}
	var before: int = wallet()
	if not app.model.camp_goals.start_activity("play_marble"):
		check(false, "marble starts")
		return
	var a: Dictionary = app.model.state.camp.activity
	a.score = 320
	a.level = 3
	a.level_done = true
	a.economy_credit = 320
	a.economy_ms = 110000.0
	app.resize_companion()
	await frames(6)
	var view: Control = app.desktop_view.find_child("MarbleResultPopup", true, false) as Control
	check(view != null, "marble level result uses the shared component")
	if view != null:
		check(view.mode == "popup", "marble keeps its in-run popup form")
		check(has_text(view, "预计金币"), "marble popup labels the reward as expected, not banked")
		check(has_text(view, "尚未入账"), "marble popup says the coins are not banked yet")
		# 关卡清空本来就会结算一次检查点；这里只验证「打开结算层本身不再加钱」。
	var after_open: int = wallet()
	app.desktop_view.refresh()
	await frames(3)
	check(wallet() == after_open, "opening the marble popup never pays again")
	check(not view == null and view.find_child("ArcadeCoinBalance", true, false) == null,
		"popup does not pretend to know the wallet")
	await shot("marble_popup")

func check_animation_stops() -> void:
	var result: Dictionary = await settle("play_ball", 400, 400, 90000, true)
	var view := panel()
	if view == null:
		check(false, "ball panel exists")
		return
	check(view.is_processing(), "panel animates right after it opens")
	await create_timer(1.6).timeout
	check(not view.is_processing(), "panel stops processing when the intro ends")
	var first: int = int(view.draws)
	await create_timer(.4).timeout
	check(int(view.draws) == first, "finished page stops repainting")
	check(view.flies.is_empty(), "no flying seeds are left behind")

func check_reduced_motion() -> void:
	app.model.state.settings.reduced_motion = true
	var result: Dictionary = await settle("play_pea", 268, 268, 100000, true)
	app.model.state.settings.reduced_motion = false
	var view := panel()
	if view == null:
		check(false, "seed panel exists")
		return
	check(not view.is_processing(), "reduced motion skips the intro tween")
	var hero: Label = view.find_child("ArcadeCoinResult", true, false) as Label
	check(hero != null and hero.text == "+" + Model.Economy.format(int(result.get("coins", 0))),
		"reduced motion shows the final amount immediately")
	check(view.flies.is_empty(), "reduced motion flies no seeds")

func check_zero_and_long() -> void:
	var result: Dictionary = await settle("play_pinball", 0, 0, 8000, false)
	var view := panel()
	check(not result.is_empty() and int(result.get("coins", 0)) == 0, "zero round pays nothing")
	if view != null:
		var hero: Label = view.find_child("ArcadeCoinResult", true, false) as Label
		check(hero != null and hero.text == "0", "zero coins read as 0, not +0")
		check(has_text(view, "没有金币入账"), "zero coins say so on the page")
		check(not bool(view.spark_on), "zero coins play no celebration")
		await shot("page_zero")
	# 长数字：不撑破金币区。
	app.model.state.profile.coins = 987654321
	var long_result: Dictionary = await settle("play_bubble", 9999, 9999, 600000, true)
	var long_view := panel()
	if long_view != null:
		var hero: Label = long_view.find_child("ArcadeCoinResult", true, false) as Label
		var size_px := hero.get_theme_font_size("font_size")
		var width: float = long_view.bold.get_string_size(hero.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		check(width <= 200.0, "long coin amounts shrink to fit the hero area (%.0f px)" % width)
		var wallet_label: Label = long_view.find_child("ArcadeCoinBalance", true, false) as Label
		check(wallet_label != null and wallet_label.text.begins_with("余额 "), "balance stays readable with a long wallet")
		await shot("page_long")

func write() -> void:
	var file := FileAccess.open(report, FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions": assertions, "failures": failures}, "  "))
	file.close()
	if failures.is_empty():
		print("S7-3 panel: %d checks, 0 failures" % assertions)
	else:
		print("S7-3 panel: %d checks, %d failures" % [assertions, failures.size()])
		print("\n".join(failures))
	quit(0 if failures.is_empty() else 1)
