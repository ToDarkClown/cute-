extends SceneTree
## V4 第三阶段验收截图：22 种奖项演出、格位透光、数码管间距、派奖完成与庆祝。
## Run: godot --path game --script res://tests/s5_fruit_show_capture.gd -- <报告.json>
## 只挂载正式视图，快照全部来自 `Rules.Fruit.preview()`；不扣款、不改彩金、不写历史。

const SlotView = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")

var app: Node
var view: Control
var folder := ""
var failures: Array = []
var shots := 0

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 2) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String) -> void:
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
	app.store.folder = "user://fruit_show_capture_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.main_view.hide()
	app.audio.stop_all()
	app.model.state.profile.coins = 58600
	if not app.model.camp_goals.start_activity(Rules.FRUIT):
		failures.append("start fruit")
		_finish(report)
		return
	view = SlotView.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	view.set_process_unhandled_key_input(false)
	view.preview_enabled = true
	var vis: Vector2 = root.get_visible_rect().size
	var fit: float = minf(1.0, minf(vis.x / 790.0, vis.y / 740.0))
	view.scale = Vector2.ONE * fit
	view.position = (vis - Vector2(SlotView.CANVAS) * fit) * .5
	app.resource_badges.position = Vector2(-4000, -4000)
	await frames(8)

	await shoot("00_idle")

	# 已下注 / 未下注：只改本局的下注预设，不扣款。
	for index in [0, 1, 3, 4, 6]:
		view.adjust_bet(index, 1)
	await frames(3)
	await shoot("01_bets")

	# 普通跑灯：把时间轴推到灯头在盘面上。
	view.preview_fruit_win(4)
	view.elapsed = 1.72
	view._process(0.0)
	await frames(2)
	await shoot("02_running")

	# 普通停灯：停在真实倍率格。
	view.elapsed = view.SPIN_TIME + .55
	view._process(0.0)
	await frames(2)
	await shoot("03_stopped")

	# 派奖格揭晓：停在 9 号派奖格。
	view.skip_fruit_win()
	await frames(2)
	view.preview_fruit_win(1)
	view.elapsed = view.SPIN_TIME + .30
	view._process(0.0)
	await frames(2)
	await shoot("04_prize_cell")

	await awards()
	await completion()
	await celebration()
	await digits()
	await overlays()
	_finish(report)

## 22 种奖项各一张，取该奖项中段落最密的一刻。
func awards() -> void:
	var ids: Array = Rules.Fruit.catalog(Rules.Fruit.history_default()).map(func(entry): return str(entry.id))
	var index := 0
	for id in ids:
		index += 1
		view.skip_fruit_win()
		await frames(1)
		if not view.preview_award(id):
			failures.append("preview " + id)
			continue
		var start: float = view.awards_at
		var end: float = view.award_times[-1].z if not view.award_times.is_empty() else view.direct_at
		view.elapsed = lerpf(start, end, .62)
		view._process(0.0)
		await frames(3)
		await shoot("%02d_%s" % [index, id])
		# 派奖完成的那一下。
		view.elapsed = (view.award_times[-1].z if not view.award_times.is_empty() else view.direct_at) + .10
		view._process(0.0)
		await frames(3)
		await shoot("%02d_%s_done" % [index, id])
	view.skip_fruit_win()
	await frames(2)

func completion() -> void:
	view.skip_fruit_win()
	await frames(2)
	view.preview_award("small_four")
	view.elapsed = view.award_times[-1].z + .12
	view._process(0.0)
	await frames(3)
	await shoot("30_small_done")
	view.skip_fruit_win()
	await frames(2)

## 实际高额盈利：真实大满贯样本 + 完整庆祝。
func celebration() -> void:
	view.skip_fruit_win()
	await frames(2)
	view.preview_fruit_win(13)
	if view.motion != "spin":
		failures.append("sample grand slam")
		return
	view.elapsed = view.duration
	view._process(.01)
	for i in range(9):
		view._process(.16)
	await frames(3)
	await shoot("31_celebration")
	view.skip_fruit_win()
	await frames(2)

## 数码管：钱包十种金额 + 彩金四位补零。
func digits() -> void:
	var amounts := [100, 999, 1000, 9999, 10000, 99999, 999999, 1000000, 999999999, 1000000000]
	for amount in amounts:
		app.model.state.profile.coins = amount
		view.refresh()
		view.queue_redraw()
		await frames(2)
		await shoot("40_digits_%d" % amount)
	app.model.state.profile.coins = 58600
	# 彩金四位补零：直接把测试存档里的池额设成 100 / 500，只影响这块玻璃上的读数。
	if not app.model.state.camp.has("fruit_v4"):
		app.model.state.camp["fruit_v4"] = Rules.Fruit.history_default()
	var book: Dictionary = app.model.state.camp.fruit_v4
	for pool in [100, 500]:
		book.pool = pool
		view.queue_redraw()
		await frames(2)
		await shoot("41_jackpot_%d" % pool)
	book.pool = 4200
	view.refresh()
	await frames(2)

func overlays() -> void:
	view.skip_fruit_win()
	view.fruit_preview.clear()
	view.fruit_win.clear()
	view.motion = ""
	view.refresh()
	await frames(3)
	view.open_codex()
	await frames(4)
	await shoot("50_codex")
	view.codex.scroll = 48.0
	view.codex.queue_redraw()
	await shoot("50_codex_partial")
	view.codex.scroll_to(view.codex.LIST.end.y, 0)
	view.codex.queue_redraw()
	await shoot("50_codex_bottom")
	if view.codex != null:
		view.codex.close()
	view.open_ledger()
	await frames(4)
	await shoot("51_ledger")
	if view.ledger != null:
		view.ledger.close()
	await frames(2)

func _finish(report: String) -> void:
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"failures": failures, "shots": shots}))
	output.close()
	print("FRUIT_SHOW_CAPTURE ", shots, " ", JSON.stringify(failures))
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
