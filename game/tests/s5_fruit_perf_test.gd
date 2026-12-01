extends SceneTree
## 实体机台的短时性能采样。只测表现层帧时间，不做挂机长测。
## Run: godot --path game --script res://tests/s5_fruit_perf_test.gd -- <report.json>

const SlotView = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")

const SAMPLE_SECONDS := 2.0
const STATES := ["idle", "running", "train", "grand_slam", "codex"]

var app: Node
var view: Control
var report := {}
var failures: Array = []

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 3) -> void:
	for i in range(count):
		await process_frame

func run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(1280, 820)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://fruit_perf_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.main_view.hide()
	app.audio.stop_all()
	app.model.state.profile.coins = 90000
	app.model.state.camp.activity = {}
	if not app.model.camp_goals.start_activity(Rules.FRUIT):
		failures.append("start")
		_finish(args[0])
		return
	view = SlotView.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	var vis: Vector2 = root.get_visible_rect().size
	var fit: float = minf(1.0, minf(vis.x / 790.0, vis.y / 740.0))
	view.scale = Vector2.ONE * fit
	view.position = (vis - Vector2(SlotView.CANVAS) * fit) * .5
	view.set_process_unhandled_key_input(false)
	await frames(6)
	report["window"] = [root.size.x, root.size.y]
	report["canvas"] = [SlotView.CANVAS.x, SlotView.CANVAS.y]
	report["fit"] = fit
	await sample("idle")

	view.preview_enabled = true
	view.preview_fruit_win(1)
	view.elapsed = 2.10
	view._process(0.0)
	await frames(2)
	await sample("running")

	view.skip_fruit_win()
	await frames(2)
	view.preview_fruit_win(9)
	view.elapsed = view.awards_at + 1.4
	view._process(0.01)
	await frames(2)
	await sample("train")

	view.skip_fruit_win()
	await frames(2)
	view.preview_fruit_win(12)
	view.elapsed = view.awards_at + .6
	view._process(0.01)
	await frames(2)
	await sample("grand_slam")

	# 第三阶段最重的两种演出：九莲宝灯的九朵光花、超级大奖的整圈导轨。
	view.skip_fruit_win()
	await frames(2)
	view.preview_award("nine_lotus")
	view.elapsed = view.awards_at + .9
	view._process(0.01)
	await frames(2)
	await sample("nine_lotus")

	view.skip_fruit_win()
	await frames(2)
	view.preview_fruit_win(17)
	view.elapsed = view.awards_at + 1.6
	view._process(0.01)
	await frames(2)
	await sample("super")

	# 开奖结果保持：真实中奖一局演完之后的持续灯光，也必须在预算内。
	view.skip_fruit_win()
	await frames(2)
	await sample_hold()
	view.skip_fruit_win()
	await frames(2)
	view.open_codex()
	await frames(3)
	await sample("codex")
	if view.codex != null:
		view.codex.close()

	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"states": report, "failures": failures}))
	output.close()
	print("FRUIT_PERF ", JSON.stringify(report))
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)

## 真实掷一局幸运送灯，演出结束后采样「结果保持」状态的帧率。
func sample_hold() -> void:
	var live: int = app.model.camp_goals.fruit_jackpot()
	var bets: Array = [1000, 500, 100, 100, 0, 0, 0, 0]
	var picked := 0
	for candidate in range(1, 20000):
		var rolled := Rules.Fruit.roll({"rng": candidate}, bets, live)
		if rolled.events.size() == 1 and str(rolled.events[0].id) == "lucky_lamp" and int(rolled.paid) > 0:
			picked = candidate
			break
	if picked == 0:
		failures.append("hold sample seed")
		return
	var activity: Dictionary = view.activity()
	activity.repeat_bets = bets.duplicate()
	activity.rng = picked
	view.start()
	await frames(1)
	if view.motion != "spin":
		failures.append("hold sample round")
		return
	view.elapsed = view.duration
	view._process(.01)
	for i in range(40):
		if not view.fruit_win.active:
			break
		view._process(.12)
	await frames(2)
	if not view.hold_live():
		failures.append("hold sample state")
		return
	await sample("hold")

func sample(label: String) -> void:
	await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var previous := start
	var samples := PackedFloat64Array()
	while Time.get_ticks_usec() - start < int(SAMPLE_SECONDS * 1000000.0):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now - previous) / 1000.0)
		previous = now
	samples.sort()
	var total := float(previous - start) / 1000000.0
	report[label] = {
		"frames": samples.size(),
		"fps": snappedf(samples.size() / maxf(total, .001), .01),
		"p95_ms": snappedf(samples[int((samples.size() - 1) * .95)], .01),
		"max_ms": snappedf(samples[-1], .01),
		"over_33ms": count_over(samples, 33.4),
	}
	if samples[int((samples.size() - 1) * .95)] > 33.4:
		failures.append(label + " p95 above 30 FPS budget")

func count_over(values: PackedFloat64Array, limit: float) -> int:
	var total := 0
	for value in values:
		if value > limit:
			total += 1
	return total

func _finish(path: String) -> void:
	var output := FileAccess.open(path, FileAccess.WRITE)
	output.store_string(JSON.stringify({"states": report, "failures": failures}))
	output.close()
	quit(1)
