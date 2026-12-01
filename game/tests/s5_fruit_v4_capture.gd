extends SceneTree
## 第二阶段实体机台验收截图。直接挂载正式视图，不改任何规则或钱包。
## Run: godot --path game --script res://tests/s5_fruit_v4_capture.gd -- <报告.json> [--only=name]

const SlotView = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")

var app: Node
var view: Control
var folder := ""
var failures: Array = []
var shots := 0

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 3) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String) -> void:
	# 连续自动开奖会堆一串金币飘字；截图前清掉，机台本身的读数不受影响。
	for child in app.resource_badges.get_children():
		child.free()
	app.resource_badges.visible = false
	await frames(2)
	await RenderingServer.frame_post_draw
	await frames(2)
	var image := root.get_texture().get_image()
	if image == null:
		failures.append("capture " + label)
		return
	image.save_png(folder.path_join(label + ".png"))
	shots += 1

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var report: String = args[0]
	folder = report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1280, 820)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://fruit_v4_capture_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.main_view.hide()
	app.audio.stop_all()
	app.model.state.profile.coins = 1200000
	if not app.model.camp_goals.start_activity(Rules.FRUIT):
		failures.append("start fruit")
		_finish(report)
		return
	# 用真实回合填充图鉴与历史；全部走正式开奖与存档事务。
	for i in range(320):
		var live: Dictionary = app.model.state.camp.activity
		if live.is_empty():
			break
		live.repeat_bets = [100, 100, 100, 100, 100, 100, 100, 100]
		app.model.camp_goals.play_cabinet_round(live.id, live.round_revision)
	await frames(4)
	app.model.state.camp.activity = {}
	app.model.state.profile.coins = 58600
	if not app.model.camp_goals.start_activity(Rules.FRUIT):
		failures.append("restart fruit")
		_finish(report)
		return
	view = SlotView.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	var vis: Vector2 = root.get_visible_rect().size
	var fit: float = minf(1.0, minf(vis.x / 790.0, vis.y / 740.0))
	view.scale = Vector2.ONE * fit
	view.position = (vis - Vector2(SlotView.CANVAS) * fit) * .5
	app.resource_badges.position = Vector2(-4000, -4000)
	view.set_process_unhandled_key_input(false)
	print("CAPTURE_VIEW ", vis, " fit ", fit)
	await frames(8)

	await shoot("01_idle")

	for index in [0, 2, 3, 5]:
		view.adjust_bet(index, 1)
	view.adjust_bet(4, 1)
	view.adjust_bet(4, 1)
	await frames(4)
	await shoot("02_bets")

	# 真实跑灯：直接调用已提交的正式开奖，再推进表现时间轴。
	view.preview_enabled = true
	view.preview_fruit_win(1)
	view.elapsed = 2.10
	view._process(0.0)
	await frames(2)
	await shoot("03_running")

	view.elapsed = view.duration
	view._process(0.01)
	view._process(.34)
	await frames(2)
	await shoot("04_landed")

	await _run_sample(11, "05_large_triple", .9)
	await _run_sample(9, "06_train", 2.2)
	await _run_sample(17, "07_super", 1.2)
	await _run_jackpot("08_jackpot")

	view.preview_fruit_win(-1)
	await frames(2)
	view.fruit_preview.clear()
	view.fruit_win.clear()
	view.motion = ""
	view.refresh()
	await frames(3)
	view.open_codex()
	await frames(4)
	await shoot("09_codex")
	view.codex.close()
	view.open_ledger()
	await frames(4)
	await shoot("10_ledger")
	view.ledger.close()
	await frames(3)
	await shoot("11_idle_again")
	_finish(report)

func _run_sample(index: int, label: String, into: float) -> void:
	view.skip_fruit_win()
	await frames(2)
	view.preview_fruit_win(index)
	if view.motion != "spin":
		failures.append("sample " + label)
		return
	view.elapsed = view.awards_at + into
	view._process(0.01)
	view._process(0.0)
	await frames(3)
	await shoot(label)
	view.skip_fruit_win()
	await frames(2)

func _run_jackpot(label: String) -> void:
	view.skip_fruit_win()
	await frames(2)
	if not view.preview_award("jackpot"):
		failures.append("preview jackpot")
		return
	view.elapsed = view.awards_at + .8
	view._process(0.01)
	await frames(3)
	await shoot(label)
	view.skip_fruit_win()
	await frames(2)

func _finish(report: String) -> void:
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"failures": failures, "shots": shots}))
	output.close()
	print("FRUIT_V4_CAPTURE ", shots, " ", JSON.stringify(failures))
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
