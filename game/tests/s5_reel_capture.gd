extends SceneTree
## 摇杆老虎机美术取证：待机、跑灯、中奖、结果保持与几处放大结构。
##
## Run: godot --path game --script res://tests/s5_reel_capture.gd -- <报告.json>
## 只读已提交的快照；不开始新回合以外的操作，不写钱包、不写历史。

const SlotView = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Registry = preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")

var app: Node
var view: Control
var folder := ""
var failures: Array = []
var shots := 0
var manifest: Array = []
var assertions := 0
var native_window: Window
var native_sizes: Array[Vector2i] = []
var edge_portrait_samples := 0
var spin_performance := {}

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 2) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String, note: String = "") -> void:
	for child in app.resource_badges.get_children():
		child.free()
	app.resource_badges.visible = false
	save_shot(label, await rendered(root), note)

func rendered(window: Window) -> Image:
	await frames(2)
	await RenderingServer.frame_post_draw
	return window.get_texture().get_image()

func save_shot(label: String, image: Image, note: String = "") -> void:
	if image == null or image.save_png(folder.path_join(label + ".png")) != OK:
		failures.append("capture " + label)
		return
	shots += 1
	manifest.append({"shot": label, "note": note, "size": str(image.get_size())})

## 以某个倍率放大一块区域：取证用的结构特写。
func zoom_shot(label: String, region: Rect2, zoom: float, note: String = "") -> void:
	view.scale = Vector2.ONE * zoom
	view.position = -region.position * zoom
	await shoot(label, note)
	view.scale = Vector2.ONE
	view.position = Vector2(260, 0)

func seed_for_lines(count: int) -> int:
	for candidate in range(1, 100000):
		var game := Rules.new_game(Rules.REELS, candidate)
		Rules.reel_outcome(game)
		if Rules.winning_lines(game.grid).size() == count:
			return candidate
	return 1

func begin(seed_value: int) -> void:
	var a: Dictionary = app.model.state.camp.activity
	a.rng = seed_value
	view.start()
	await frames(2)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var report: String = args[0]
	folder = report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://reel_capture_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.main_view.hide()
	app.audio.stop_all()
	app.model.state.profile.coins = 200000000
	app.model.state.settings.reduced_motion = false
	if not app.model.camp_goals.start_activity(Rules.REELS):
		failures.append("start reels")
		_finish(report)
		return
	view = SlotView.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	view.set_process_unhandled_key_input(false)
	view.position = Vector2(260, 0)
	await frames(6)
	await shoot("00_idle", "完整机台待机")
	await zoom_shot("01_window", Rect2(30, 180, 460, 330), 1.9, "3×3 符号窗结构")
	await zoom_shot("02_lever", Rect2(480, 180, 236, 330), 2.0, "摇杆机械结构")
	await zoom_shot("03_brass", Rect2(20, 90, 380, 90), 2.6, "黄铜边与数码窗")
	await zoom_shot("04_rules", Rect2(18, 495, 300, 210), 2.3, "底部连线说明")
	# 跑灯：杆子按下、格子下行。
	await begin(seed_for_lines(3))
	view.set_process(false)
	view.elapsed = .42
	view.refresh()
	await shoot("05_spin", "跑灯中（摇杆已按下）")
	# 三线中奖。
	view.set_process(true)
	view.elapsed = view.duration
	await frames(4)
	view.set_process(false)
	view.reel_win.advance(.9)
	view.refresh()
	await shoot("06_win_three", "三线中奖演出")
	await zoom_shot("07_win_zoom", Rect2(30, 130, 680, 380), 1.6, "中奖连线放大")
	view.reel_win.advance(3.0)
	view.refresh()
	await frames(3)
	await shoot("08_result", "开奖结果保持")
	# 八线大奖。
	app.model.camp_goals.stop_activity()
	app.model.camp_goals.start_activity(Rules.REELS)
	await frames(3)
	await begin(seed_for_lines(8))
	view.set_process(true)
	view.elapsed = view.duration
	await frames(4)
	view.set_process(false)
	view.reel_win.advance(1.6)
	view.refresh()
	await shoot("09_win_eight", "满盘中奖"
		)
	await native_sequence()
	_finish(report)

func native_sequence() -> void:
	view.free()
	app.model.camp_goals.stop_activity()
	app.launch_arcade_activity(Registry.game(Rules.REELS), 1, "main_menu")
	await frames(8)
	native_window = app.companion_window
	view = app.desktop_view.get_child(0)
	view.set_process(false)
	var idle := await rendered(native_window)
	save_shot("10_native_idle", idle, "透明原生窗口")
	var corners := [Vector2i.ZERO, Vector2i(idle.get_width() - 1, 0),
		Vector2i(0, idle.get_height() - 1), idle.get_size() - Vector2i.ONE]
	for corner in corners:
		check(idle.get_pixelv(corner).a < .1, "transparent native corner %s" % corner)

	var button_center := SlotView.ReelCabinet.BIG.get_center()
	var move := InputEventMouseMotion.new()
	move.position = button_center + app.companion_root.position
	native_window.push_input(move, true)
	await frames()
	check(view.start_button.is_hovered(), "real start hit rectangle receives hover")
	save_shot("11_button_hover", await rendered(native_window), "主按钮悬停")
	var activity: Dictionary = view.activity()
	activity.rng = seed_for_lines(1)
	var before: int = app.model.state.profile.coins
	var click := InputEventMouseButton.new()
	click.position = move.position
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	native_window.push_input(click, true)
	await frames()
	check(view.start_button.is_pressed() and view.motion.is_empty(), "pressed cap before release")
	save_shot("12_button_pressed", await rendered(native_window), "主按钮按住")
	click.pressed = false
	native_window.push_input(click, true)
	await frames()
	check(view.motion == "spin" and view.start_button.disabled, "release starts and disables the button")
	check(activity.paid == 50 and app.model.state.profile.coins == before - 50, "50 payout on 100 stake posts a net debit of 50")
	check(view.reel_shown_payout() == 0, "next reel animation starts with a blank payout count")
	var stake_badge: Control = app.slot_stake_badge
	var value := stake_badge.get_node_or_null("Value") as Label if is_instance_valid(stake_badge) else null
	check(value != null and value.text == "-100 金币" and app.resource_badges.get_child_count() == 1,
		"one shared deduction shows the full stake")
	check(value != null and app.resource_badges.get_parent() == app.companion_root,
		"shared deduction emitted in the native cabinet")
	view.start()
	check(app.slot_stake_badge == stake_badge and app.model.state.profile.coins == before - 50,
		"repeat while spinning keeps the same badge and wallet")
	view.elapsed = .12
	view.refresh()
	await create_timer(.07).timeout
	save_shot("13_stake_and_pulled", await rendered(native_window), "扣款飘字、摇杆按下、主按键运行暗态")
	await create_timer(.40).timeout
	check(not is_instance_valid(stake_badge), "shared stake badge expires")

	for size in [Vector2i(646, 612), Vector2i(798, 756), Vector2i(1026, 972)]:
		native_window.size = size
		await frames(12)
		native_sizes.append(native_window.size)
		for elapsed in [.045, .075, .105, .135, .31, .55, .76, 1.02, 1.27, 1.49, 1.644]:
			view.elapsed = elapsed
			view.refresh()
			var label := "roll_%d_%04d" % [native_window.size.x, roundi(elapsed * 1000.0)]
			await check_aperture(label, elapsed < .14)
	check(edge_portrait_samples > 0, "visible parts of moving portraits reach the viewport edge")
	view.finish_motion()
	view.refresh()
	view.set_process(true)
	await create_timer(.5).timeout
	save_shot("14_small_counting", await rendered(native_window), "单线小额派彩计数")
	await create_timer(2.5).timeout
	check(not view.reel_win.active and view.reel_shown_payout() == 50
		and app.model.state.profile.coins == before - 50, "natural completion leaves gross 50 and the settled wallet")
	save_shot("15_small_payout", await rendered(native_window), "投入 100，获得 50")
	view.set_process(false)
	await result_round(0, "16_no_reward", false)
	await result_round(2, "17_positive_payout", true)
	await result_round(8, "18_eight_lines", true)
	check(Rules.schedule.reels.payout_numerators.count(Rules.schedule.reels.payout_denominator) == 0
		and SlotView.reel_result_text(100) == "获得 100 金币",
		"stake-equal gross presentation is correct and the current reel paytable has no break-even outcome")
	await sample_spin()

func sample_spin() -> void:
	# Real-time frame timing stays separate from GPU readback and PNG writes.
	view.activity().rng = seed_for_lines(0)
	view.set_process(true)
	view.start()
	await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var previous := start
	var times := PackedFloat64Array()
	while view.motion == "spin":
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now - previous) / 1000.0)
		previous = now
	times.sort()
	if not times.is_empty():
		spin_performance = {"fps": times.size() * 1000000.0 / (previous - start),
			"frames": times.size(), "p95_ms": times[int((times.size() - 1) * .95)], "max_ms": times[-1]}
	check(times.size() > 10, "real-time spin produces enough performance samples")

func result_round(lines: int, label: String, skip: bool) -> void:
	var activity: Dictionary = view.activity()
	var before: int = app.model.state.profile.coins
	var stake := int(activity.stake)
	activity.rng = seed_for_lines(lines)
	view.start()
	check(view.reel_shown_payout() == 0, "old result clears on a new spin " + label)
	var paid := Rules.reel_payout(stake, lines)
	check(int(activity.paid) == paid and app.model.state.profile.coins == before - stake + paid,
		"committed wallet and gross amount " + label)
	view.finish_motion()
	view.refresh()
	if lines == 8:
		await create_timer(.43).timeout
		view.reel_win.advance(view.reel_win.resonance + .11)
		view.refresh()
		await check_aperture("win_aperture_eight", false)
	if skip:
		view.start()
	check(view.reel_shown_payout() == paid and app.model.state.profile.coins == before - stake + paid,
		"final gross display and unchanged committed wallet " + label)
	await create_timer(.43).timeout
	save_shot(label, await rendered(native_window), "连线 %d，投入 %d，实际派彩 %d" % [lines, stake, paid])

func check_aperture(label: String, check_portrait: bool) -> void:
	var painted := await rendered(native_window)
	var surface: TextureRect = view.reel_surface
	surface.hide()
	var bare := await rendered(native_window)
	surface.show()
	var transform := native_window.get_stretch_transform() * view.get_global_transform()
	var aperture := transform * SlotView.ReelCabinet.GLASS
	var first := Vector2i(aperture.position.floor())
	var last := Vector2i(aperture.end.ceil())
	var width := painted.get_width()
	var height := painted.get_height()
	var outside := [Rect2i(0, 0, width, first.y), Rect2i(0, last.y, width, height - last.y),
		Rect2i(0, first.y, first.x, last.y - first.y), Rect2i(last.x, first.y, width - last.x, last.y - first.y)]
	var unchanged := true
	for region: Rect2i in outside:
		unchanged = unchanged and painted.get_region(region).get_data() == bare.get_region(region).get_data()
	check(unchanged, "native pixels outside the fixed aperture are identical " + label)
	check(painted.get_region(Rect2i(first, last - first)).get_data() != bare.get_region(Rect2i(first, last - first)).get_data(),
		"surface actually contributes pixels inside the aperture " + label)
	if check_portrait:
		await assert_edge_portraits()
	save_shot(label, painted, "原生窗口逐帧比较，关闭转轮层后，窗外像素必须一致")

func assert_edge_portraits() -> void:
	var viewport: SubViewport = view.reel_viewport
	var original := viewport.get_texture().get_image()
	var portraits: Array[TextureRect] = []
	for strip in view.strips_tiles:
		for tile in strip:
			var icon: TextureRect = tile.get_child(0)
			portraits.append(icon)
			icon.hide()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var faces := viewport.get_texture().get_image()
	for icon in portraits:
		icon.show()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var first := Rect2i(0, 0, original.get_width(), 4)
	var last := Rect2i(0, original.get_height() - 4, original.get_width(), 4)
	if original.get_region(first).get_data() != faces.get_region(first).get_data() or (
		original.get_region(last).get_data() != faces.get_region(last).get_data()):
		edge_portrait_samples += 1

func _finish(report: String) -> void:
	var file := FileAccess.open(report, FileAccess.WRITE)
	file.store_string(JSON.stringify({"shots": shots, "assertions": assertions, "failures": failures,
		"native_sizes": native_sizes.map(func(size): return str(size)),
		"edge_portrait_samples": edge_portrait_samples, "spin_performance": spin_performance, "manifest": manifest}))
	file.close()
	if not failures.is_empty():
		push_error(str(failures))
	quit(1 if not failures.is_empty() else 0)
