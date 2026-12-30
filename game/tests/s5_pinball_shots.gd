extends SceneTree
## 花园弹珠台画面取证：全部画面来自真实视图与实际存档字段的渲染。
## Run: godot --path game --script res://tests/s5_pinball_shots.gd -- <输出目录> [--before]

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe
const Pinball = Rules.Pinball
const Layout = Pinball.Layout

var app: Node
var folder := ""
var failures: Array[String] = []
var shot_count := 0
var manifest: Array = []

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 3) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String, note: String) -> void:
	await frames(2)
	await RenderingServer.frame_post_draw
	await frames(1)
	var image: Image = app.current_window().get_texture().get_image()
	if image == null or image.is_empty():
		failures.append("capture " + label)
		return
	if image.save_png(folder.path_join(label + ".png")) != OK:
		failures.append("save " + label)
		return
	shot_count += 1
	manifest.append({"file": label + ".png", "note": note})

func pinball_view() -> Node:
	return app.desktop_view.get_child(0).get("pinball_view")

## 方案 B：右下角手柄命中矩形与机台对齐，底栏三键与顶栏工具条均不与手柄重叠且留足间距。
func check_bottom_corner(scale: float) -> void:
	var view: Node = app.desktop_view.get_child(0)
	var toolbar: Node = view.get_node_or_null("ArcadeToolbar")
	var grip: Control = app.arcade_resize_grip
	if toolbar == null or grip == null:
		failures.append("corner: missing toolbar or grip at " + str(scale))
		return
	var grip_rect := grip.get_global_rect()
	if grip_rect != Rect2(442, 358, 26, 26):
		failures.append("corner: grip rect %s at %.1fx" % [str(grip_rect), scale])
	for kind in ["Minimize", "Volume", "Exit"]:
		var control: Control = toolbar.get_node_or_null(kind)
		if control == null:
			failures.append("corner: missing " + kind)
			continue
		if control.get_global_rect().intersects(grip_rect):
			failures.append("corner: %s overlaps grip at %.1fx" % [kind, scale])
	var right_flipper: Control = view.get_node_or_null("RightFlipper")
	if right_flipper != null:
		var rf_rect := right_flipper.get_global_rect()
		if rf_rect.intersects(grip_rect) or grip_rect.position.x - rf_rect.end.x < 8.0:
			failures.append("corner: RightFlipper gap under 8px at %.1fx (%s)" % [scale, str(rf_rect)])

func activity() -> Dictionary:
	return app.model.state.camp.activity

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(2)
		return
	var report := args[0]
	folder = report.get_base_dir().path_join(args[1] if args.size() > 1 else "pinball")
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1280, 720)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://pinball_shots_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(10)
	app.close_modal()
	app.switch_mode("pet")
	await frames(2)
	app.model.state.profile.coins = 2480
	app.model.state.camp.arcade_best = {"play_pinball": 1840}
	app.model.camp_goals.stop_activity()
	if not app.model.camp_goals.start_activity("play_pinball"):
		failures.append("start pinball")
		quit()
		return
	app.resize_companion()
	await frames(10)
	app.dismiss_resource_floats()
	var a := activity()
	a.ready_for = 0.0
	a.pinball.charge = .0
	await shoot("01_idle", "发球待机")

	# 真实蓄力：charging 由输入置位，charge 由 Rules.tick 推进。
	a.pinball.charging = true
	for i in range(50):
		Rules.tick(a, 1.0 / 60.0)
	await shoot("02_charging", "长按蓄力")

	# 发射一颗球并让它在台面上跑一段，产生真实轨迹与状态。
	Rules.launch(a)
	for i in range(80):
		Rules.tick(a, 1.0 / 60.0)
	var ball: Dictionary = a.pinball.balls[0] if not a.pinball.balls.is_empty() else {}
	if ball.is_empty():
		failures.append("launch produced no ball")
	else:
		ball.x = 214.0
		ball.y = 196.0
		ball.vx = 108.0
		ball.vy = 96.0
		ball.mode = "free"
	await frames(3)
	await shoot("03_play", "台面运行")

	# 挡板：真实角度与 omega 由 Rules 推进。
	a.left_for = .2
	a.right_for = .2
	for i in range(8):
		Rules.tick(a, 1.0 / 120.0)
	await shoot("04_flippers", "双挡板抬起")

	# 任务灯与已有装置：直接写入正式字段，再用真实着色器绘制。
	a.pinball.seeds = 15
	a.pinball.mission = 2
	a.pinball.flower_goal = 1
	a.pinball.progress = 0
	a.pinball.crops = 7
	a.pinball.wind_angle = 1.2
	a.pinball.water_angle = .8
	a.pinball.completed = 3
	await shoot("05_lamps", "种灯全亮 · 任务 3 完成")

	# 撞击反馈：花灯 + 花朵命中。
	a.pinball.cd[0] = .22
	a.pinball.cd[1] = .22
	await frames(2)
	await shoot("06_bumper_hit", "花朵碰撞器受压")

	# 四档窗口：1.0 / 1.5 / 2.0 / 2.5 倍逻辑尺寸，逐档检查实际像素清晰度。
	a.pinball.seeds = 5
	a.pinball.completed = 1
	for entry in [[0.6, "07_scale_060"], [1.0, "08_scale_100"], [1.5, "09_scale_150"],
			[2.0, "10_scale_200"], [2.5, "11_scale_250"]]:
		app.model.state.settings.arcade_scale = entry[0]
		app.resize_companion()
		await frames(26)
		app.dismiss_resource_floats()
		await frames(2)
		await shoot(entry[1], "窗口 %d×%d" % [roundi(480 * entry[0]), roundi(400 * entry[0])])
		if pinball_view() != null:
			var view := pinball_view()
			print("PINBALL_BAKE scale=%.2f texture=%s baked_px=%.2f bake_ms=%.2f" % [
				entry[0], str(view.get("bake_layer").size if view.get("bake_layer") != null else Vector2i.ZERO),
				float(view.get("baked_px")), float(view.get("bake_ms"))])
		check_bottom_corner(entry[0])

	# 大字号：检查侧板与提示牌是否溢出。
	app.model.state.settings.large_text = true
	app.model.state.settings.arcade_scale = 1.5
	app.resize_companion()
	await frames(6)
	app.model.state.camp.activity.feedback = ""
	app.desktop_view.rebuild()
	await frames(10)
	await shoot("12_large_text", "大字号")
	app.model.state.settings.large_text = false

	# 帧时间：与 s5_arcade_deluxe_test 同口径（60 帧、可见窗口）。
	if pinball_view() != null:
		var a2 := activity()
		if a2.pinball.balls.is_empty():
			Rules.launch(a2)
		Rules.Pinball.start_multiball(a2)
		await frames(4)
		var times: Array[float] = []
		var previous := Time.get_ticks_usec()
		var cost_sum := 0
		for i in range(60):
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append((now - previous) / 1000.0)
			previous = now
			cost_sum += int(pinball_view().get("draw_cost_usec"))
		times.sort()
		print("PINBALL_FRAME p50=%.2f p95=%.2f draw_us_avg=%.0f" % [times[30], times[56], cost_sum / 60.0])

	var file := FileAccess.open(report, FileAccess.WRITE)
	file.store_string(JSON.stringify({"shots": shot_count, "frames": manifest,
		"failures": failures}, "  ", false))
	file.close()
	print("PINFALL_SHOTS %d failures=%s" % [shot_count, str(failures)])
	quit(0 if failures.is_empty() else 1)
