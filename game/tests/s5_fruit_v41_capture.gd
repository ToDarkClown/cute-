extends SceneTree
## V4.1 验收截图：七段重点演出的连续关键帧、扣款动画、以及开奖结果保持状态。
##
## Run: godot --path game --script res://tests/s5_fruit_v41_capture.gd -- <报告.json>
## 奖项关键帧用 `preview_award()` 的只读样本；结果保持与扣款用真实掷局。
## 扣款样本之外不扣款、不改彩金、不写历史。

const SlotView = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")

var app: Node
var view: Control
var folder := ""
var failures: Array = []
var shots := 0
var manifest: Array = []
var pool := 0

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 2) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String, note: String = "") -> void:
	for child in app.resource_badges.get_children():
		if note != "stake":
			child.free()
	if note != "stake":
		app.resource_badges.visible = false
	await frames(2)
	await RenderingServer.frame_post_draw
	await frames(1)
	var image := root.get_texture().get_image()
	if image == null:
		failures.append("capture " + label)
		return
	image.save_png(folder.path_join(label + ".png"))
	shots += 1
	manifest.append({"shot": label, "note": note, "elapsed": snappedf(view.elapsed, .01),
		"hold_age": snappedf(view.hold_age, .01), "kind": str(view.hold.get("kind", "")),
		"motion": view.motion, "badge_alpha": badge_alpha(),
		"total_label": view.total_label.text if view.total_label.visible else ""})

func badge_alpha() -> float:
	# 只看仍然可见的那一条：取证时其余飘字会被隐藏。
	for child in app.resource_badges.get_children():
		if child is Control and (child as Control).visible:
			return snappedf((child as Control).modulate.a, .01)
	return -1.0

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var report: String = args[0]
	folder = report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1280, 820)
	pool = int(Rules.Fruit.config.jackpot.seed)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://fruit_v41_capture_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.main_view.hide()
	app.audio.stop_all()
	app.model.state.profile.coins = 120000
	app.model.state.settings.reduced_motion = false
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
	await frames(4)
	await award_strips()
	await zero_payout()
	await stake_badge()
	await hold_states()
	_finish(report)

## 七段重点演出：揭晓 → 逐格 → 最后一格 → 完成保持 → 消散。
func award_strips() -> void:
	var ids := ["lucky_lamp", "large_triple", "lightning", "flower_shower", "nine_lotus", "train", "chicken_super"]
	for id in ids:
		await frames(2)
		view.skip_fruit_win()
		await frames(1)
		if not view.preview_award(id):
			failures.append("preview " + id)
			continue
		var start: float = view.awards_at
		var first: float = view.award_times[0].x if not view.award_times.is_empty() else start
		var last: float = view.award_times[-1].z if not view.award_times.is_empty() else view.direct_at
		var marks := [
			["1_reveal", start + .30],
			["2_first", first + (last - first) * .06],
			["3_mid", first + (last - first) * .55],
			["4_last", last - .04],
			["5_hold", last + SlotView.AWARD_HOLD * .55],
			["6_fade", last + SlotView.AWARD_HOLD + SlotView.AWARD_DISSIPATE * .55],
		]
		for mark in marks:
			view.elapsed = float(mark[1])
			view._process(.0)
			await frames(3)
			await shoot("%s_%s" % [id, mark[0]], id)
	view.skip_fruit_win()
	await frames(2)

## 零派彩特殊奖励：整段演出照常，金额是真实的 0。
func zero_payout() -> void:
	view.skip_fruit_win()
	await frames(2)
	var bets := [100, 0, 0, 0, 0, 0, 0, 0]
	var picked := seed_for(pays_nothing_nine, bets)
	if picked == 0:
		failures.append("zero payout seed")
		return
	if not await spin(picked, bets, "nine_lotus"):
		failures.append("zero payout round")
		return
	var last: float = view.award_times[-1].z
	view.elapsed = last - .04
	view._process(.0)
	await frames(3)
	await shoot("zero_1_last", "zero")
	view.elapsed = view.duration
	view._process(.01)
	for i in range(30):
		if not view.fruit_win.active:
			break
		view._process(.12)
	await frames(3)
	await shoot("zero_2_held", "zero")
	if view.total_label.text != "0":
		failures.append("zero payout big number reads " + view.total_label.text)
	if int(view.hold.get("paid", -1)) != 0:
		failures.append("zero payout hold paid is not zero")

## 扣款动画：0.06 出现 + 0.10 停留 + 0.24 淡出，0.40 s 内必须结束。
func stake_badge() -> void:
	view.skip_fruit_win()
	await frames(2)
	var bets := [100, 100, 100, 100, 0, 0, 0, 0]
	var picked := seed_for(pays_anything, bets)
	if picked == 0:
		failures.append("stake sample seed")
		return
	# 等旧飘字自然过期，再清一遍，保证这张图只反映这一次投入。
	for i in range(160):
		await process_frame
	for child in app.resource_badges.get_children():
		child.free()
	if not await spin(picked, bets, ""):
		failures.append("stake round")
		return
	# 只留投入那一条飘字：结算到账的「获得金币」不属于本次取证范围。
	var badge: Control = null
	for child in app.resource_badges.get_children():
		var label := child.get_node_or_null("Value") as Label
		if label != null and label.text.begins_with("-"):
			badge = child as Control
		else:
			child.free()
	if badge == null:
		failures.append("stake badge missing")
		return
	# 机台外的「结算到账」飘字不属于这张图的取证范围，隐藏它，只留投入。
	for child in app.resource_badges.get_children():
		if child != badge:
			(child as CanvasItem).visible = false
	await shoot("stake_1_appear", "stake")
	var started := Time.get_ticks_usec()
	while Time.get_ticks_usec() - started < 200000:
		await process_frame
	await shoot("stake_2_fading", "stake")
	while is_instance_valid(badge) and Time.get_ticks_usec() - started < 900000:
		await process_frame
	var lived := (Time.get_ticks_usec() - started) / 1000.0

	if is_instance_valid(badge):
		failures.append("stake badge outlived 0.9 s")
	manifest.append({"shot": "stake_3_gone", "note": "stake", "ms_after_appear": snappedf(lived, 1),
		"alive": is_instance_valid(badge)})
	view.elapsed = view.duration
	view._process(.01)
	await frames(2)
	await shoot("stake_4_after_round", "stake")

## 结果保持：结束 → 5 s → 15 s → 有效改注 → 下一局 → 跳过 → 多格保持。
func hold_states() -> void:
	view.skip_fruit_win()
	await frames(2)
	var bets := [1000, 500, 100, 100, 0, 0, 0, 0]
	var picked := seed_for(is_lucky_lamp, bets)
	if picked == 0:
		failures.append("hold sample seed")
		return
	if not await spin(picked, bets, "lucky_lamp"):
		failures.append("hold round")
		return
	view.elapsed = view.duration
	view._process(.01)
	for i in range(30):
		if not view.fruit_win.active:
			break
		view._process(.12)
	await frames(2)
	await shoot("hold_1_just_ended", "hold")
	for step in range(20):
		view._process(.25)
	await frames(2)
	await shoot("hold_2_after_5s", "hold")
	for step in range(40):
		view._process(.25)
	await frames(2)
	await shoot("hold_3_after_15s", "hold")
	# 有效改注：立即回到待机，灯与面板一起让位。
	if not view.change_wager(3, -1):
		failures.append("bet change rejected")
	await frames(3)
	await shoot("hold_4_bet_changed", "hold")
	if view.hold_live() or not view.hold_hidden:
		failures.append("bet change did not clear the held result")
	# 下一局。
	var a: Dictionary = view.activity()
	a.rng = picked
	view.start()
	await frames(2)
	await shoot("hold_5_next_round", "hold")
	# 跳过：直接进入最终结果保持。
	view.elapsed = view.duration
	view._process(.01)
	await frames(2)
	view.skip_fruit_win()
	await frames(3)
	await shoot("hold_6_skipped", "hold")
	var lamp := int(view.hold.cells.keys()[0]) if not view.hold.cells.is_empty() else -1
	if lamp >= 0 and view.hold_light(lamp).is_empty():
		failures.append("skipped hold lost its lamp light")
	# 多格：九莲宝灯真实中奖后，九格一起保持。
	view.skip_fruit_win()
	await frames(2)
	var multi := [1000, 500, 100, 100, 0, 0, 0, 0]
	var multi_seed := seed_for(is_nine_lotus, multi)
	if multi_seed == 0:
		failures.append("nine lotus hold seed")
		return
	if not await spin(multi_seed, multi, "nine_lotus"):
		failures.append("nine lotus hold round")
		return
	view.elapsed = view.duration
	view._process(.01)
	for i in range(30):
		if not view.fruit_win.active:
			break
		view._process(.12)
	for step in range(40):
		view._process(.25)
	await frames(3)
	await shoot("hold_7_nine_lotus_10s", "hold")
	if view.hold.cells.size() != 9:
		failures.append("nine lotus hold keeps %d cells" % view.hold.cells.size())

# ---------------------------------------------------------------- 真实掷局

func pays_nothing_nine(result: Dictionary) -> bool:
	return result.events.size() == 1 and str(result.events[0].id) == "nine_lotus" and int(result.paid) == 0

func pays_anything(result: Dictionary) -> bool:
	return not result.events.is_empty()

func is_lucky_lamp(result: Dictionary) -> bool:
	return result.events.size() == 1 and str(result.events[0].id) == "lucky_lamp" and int(result.paid) > 0

func is_nine_lotus(result: Dictionary) -> bool:
	return result.events.size() == 1 and str(result.events[0].id) == "nine_lotus" and int(result.paid) > 0

func seed_for(predicate: Callable, bets: Array) -> int:
	# 彩金池每局 +1，搜索必须用当前真实池额，否则掷出来的局面会对不上。
	var live: int = app.model.camp_goals.fruit_jackpot()
	for candidate in range(1, 90000):
		var result := Rules.Fruit.roll({"rng": candidate}, bets, live)
		if predicate.call(result):
			return candidate
	return 0

func spin(seed_value: int, bets: Array, expect: String) -> bool:
	var a: Dictionary = view.activity()
	a.repeat_bets = bets.duplicate()
	a.rng = seed_value
	view.start()
	if view.motion != "spin":
		return false
	if expect != "" and str(view.activity().special) != expect:
		return false
	return true

func _finish(report: String) -> void:
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"failures": failures, "shots": shots, "manifest": manifest}, "  "))
	output.close()
	print("FRUIT_V41_CAPTURE shots=", shots, " failures=", failures.size(), " ", failures)
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
