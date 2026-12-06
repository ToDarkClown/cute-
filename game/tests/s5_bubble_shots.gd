extends SceneTree
## 田园泡泡龙实机取证：全部画面来自真实 app 窗口与真实存档字段的渲染。
## Run: godot --path game --script res://tests/s5_bubble_shots.gd -- <报告路径> [输出子目录]

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe
const Bubble = Rules.Bubble
const Grid = Bubble.Grid

var app: Node
var folder := ""
var failures: Array[String] = []
var shot_count := 0
var manifest: Array = []
var performance := {}
var sizes := {}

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
	manifest.append({"file": label + ".png", "note": note, "size": [image.get_width(), image.get_height()]})

func activity() -> Dictionary:
	return app.model.state.camp.activity

func arena() -> Node:
	return app.desktop_view.get_child(0)

func cabinet() -> Node:
	return arena().garden_bubble_view

func set_size(target: Vector2i) -> void:
	app.companion_window.size = target
	await frames(3)
	app.resize_companion()
	await frames(6)

func restart(ready: bool = false) -> void:
	app.model.camp_goals.stop_activity()
	await frames(2)
	if not app.model.camp_goals.start_activity("play_bubble"):
		failures.append("start bubble")
		return
	app.resize_companion()
	await frames(8)
	app.dismiss_resource_floats()
	if ready:
		activity().ready_for = 0.0

func corner_check(scale: float) -> void:
	var view: Node = arena()
	var toolbar: Node = view.get_node_or_null("ArcadeToolbar")
	var grip: Control = app.arcade_resize_grip
	if toolbar == null or grip == null:
		failures.append("corner: missing toolbar or grip at " + str(scale))
		return
	var grip_rect := grip.get_global_rect()
	sizes["grip_rect_%.1f" % scale] = [grip_rect.position.x, grip_rect.position.y, grip_rect.size.x, grip_rect.size.y]
	for kind in ["Minimize", "Volume", "Exit", "Settings"]:
		var control: Control = toolbar.get_node_or_null(kind)
		if control == null:
			continue
		if control.get_global_rect().intersects(grip_rect):
			failures.append("corner: %s overlaps grip at %.1fx" % [kind, scale])
	var swap: Control = view.get_node_or_null("BubbleNextSwap")
	if swap != null and swap.get_global_rect().intersects(grip_rect):
		failures.append("corner: next slot overlaps grip at %.1fx" % scale)

func timings(label: String, light: bool, ammo: int = -1) -> void:
	var view: Node = cabinet()
	var audio: Node = arena().garden_bubble_audio
	view.light_fx = light
	var a := activity()
	if ammo >= 0:
		a.color = ammo
	var frame_ms: Array[float] = []
	var previous := Time.get_ticks_usec()
	for i in range(120):
		if i % 12 == 0:
			view.receive({"kind": "pop", "x": 240.0, "y": 173.0, "color": 1, "value": 22,
				"balls": Bubble.snapshot(Grid.indexed(a.grid), Grid.indexed(a.grid), 0).slice(0, 22)}, audio)
		a.aim = [140.0 + i * 1.75, 165.0]
		view.frame(a, 1.0 / 60.0, false, 4, audio)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frame_ms.append((now - previous) / 1000.0)
		previous = now
	frame_ms.sort()
	performance[label] = {"p50_ms": frame_ms[60], "p95_ms": frame_ms[113], "max_ms": frame_ms[-1]}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		# 全部画面必须来自真实窗口渲染：无窗口模式直接退出，不做假证据。
		quit(2)
		return
	var report := args[0]
	folder = report.get_base_dir().path_join(args[1] if args.size() > 1 else "bubble")
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1280, 720)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://bubble_shots_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(10)
	app.close_modal()
	app.switch_mode("pet")
	await frames(2)
	app.model.state.profile.coins = 2480
	await restart(true)
	var window: Window = app.companion_window
	sizes["default"] = [window.size.x, window.size.y]
	sizes["logical"] = [window.content_scale_size.x, window.content_scale_size.y]

	# 01 正常待发射
	activity().aim = [240.0, 96.0]
	await frames(4)
	await shoot("01_idle", "正常尺寸 · 待发射")

	# 02 瞄准与墙面反弹
	activity().aim = [150.0, 120.0]
	await frames(4)
	await shoot("02_aim_bounce", "瞄准线与墙面反弹")

	# 03 临近下压
	activity().misses = Bubble.MISSES_TO_PRESS - 1
	cabinet().last_misses = activity().misses - 1
	activity().bubble.press = 0.5
	await frames(4)
	await shoot("03_press_warn", "临近下压提示")
	activity().bubble.press = 0.0

	# 04 下压进行中
	activity().misses = Bubble.MISSES_TO_PRESS
	activity().bubble.press = 0.14
	await frames(3)
	await shoot("04_pressing", "下压滑动过程")
	activity().bubble.press = 0.0

	# 05 能量满 · 特殊泡泡就绪
	var a := activity()
	a.misses = 0
	cabinet().last_misses = 0
	a.bubble.energy = Bubble.ENERGY_TARGET
	cabinet().last_energy = Bubble.ENERGY_TARGET - 1
	a.color = Bubble.BOMB
	a.next = Bubble.RAINBOW
	a.aim = [250.0, 140.0]
	await frames(4)
	await shoot("05_special_ready", "能量满 · 炸弹与彩虹")

	# 06 普通能量进度
	a.bubble.energy = 3
	cabinet().last_energy = 3
	a.color = 2
	a.next = 4
	a.aim = [240.0, 96.0]
	await frames(4)
	await shoot("06_energy_mid", "能量条中间值")

	# 07 设置面板
	var view: Node = arena()
	var gear: Control = view.get_node_or_null("ArcadeToolbar/Settings")
	if gear == null:
		for node in view.find_children("*", "Button", true, false):
			if str(node.text).contains("设置"):
				gear = node
				break
	if gear != null:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
		event.position = gear.get_global_rect().get_center()
		window.push_input(event, true)
		event.pressed = false
		window.push_input(event, true)
		await frames(6)
	await shoot("07_settings", "设置面板")
	if view.get("settings_open") == true:
		view.close_settings()
		await frames(3)

	# 08 最小窗口
	await set_size(Vector2i(288, 240))
	sizes["small"] = [window.size.x, window.size.y]
	corner_check(.6)
	await shoot("08_small", "最小支持窗口 0.6×")

	# 09 最大窗口
	await set_size(Vector2i(1200, 1000))
	sizes["large"] = [window.size.x, window.size.y]
	corner_check(2.5)
	await shoot("09_large", "最大窗口 2.5×")

	# 10 中间档位
	await set_size(Vector2i(960, 800))
	sizes["medium"] = [window.size.x, window.size.y]
	await shoot("10_medium", "2.0× 窗口")
	await set_size(Vector2i(720, 600))
	sizes["restored"] = [window.size.x, window.size.y]
	corner_check(1.5)

	# 11 实际发射飞行中
	a = activity()
	a.aim = [300.0, 110.0]
	await frames(2)
	Rules.input(a, Vector2(300.0, 110.0), true, false)
	for i in range(6):
		Rules.tick(a, 1.0 / 60.0)
	await frames(2)
	await shoot("11_shot_flight", "实际发射飞行中")

	# 12 消除与掉落
	a.shot = {}
	a.ended = false
	a.stage_wait = 0
	a.bubble.press = 0
	a.score = 0
	a.combo = 1
	a.grid.clear()
	a.bubble.parity = 0
	a.bubble.revision += 1
	for cell: Array in [[2, 0, 0], [2, 1, 1], [3, 1, 1], [3, 2, 2, true], [4, 2, 3], [4, 3, 3]]:
		Bubble.add(a, Vector2i(cell[0], cell[1]), cell[2], cell.size() == 4)
	Bubble.resolve(a, Vector2i(1, 1), Vector2i(2, 1), 1, Vector2.ZERO)
	await frames(12)
	await shoot("12_pop", "消除瞬间")
	await frames(24)
	await shoot("13_drop", "悬空掉落")

	# 14 警戒线失败
	Bubble.prepare(a)
	a.bubble.credit = 0
	Bubble.add(a, Vector2i(5, Grid.DANGER_ROW), 0)
	Bubble.check_line(a)
	await create_timer(.68).timeout
	await shoot("14_failure_line", "触及警戒线")

	# 15/16 极限角度瞄准：发射器不得穿模或脱离底座
	await restart(true)
	a = activity()
	a.aim = [40.0, 300.0]
	await frames(4)
	await shoot("15_aim_limit_left", "左极限角度瞄准")
	a.aim = [440.0, 300.0]
	await frames(4)
	await shoot("16_aim_limit_right", "右极限角度瞄准")

	# 性能：正常游玩 + 连续消除
	await restart(true)
	activity().aim = [240.0, 96.0]
	await frames(6)
	await timings("full", false)
	await timings("light", true)
	await timings("special", false, Bubble.BOMB)
	performance["renderer"] = RenderingServer.get_video_adapter_name()
	performance["window"] = [window.size.x, window.size.y]
	# 静态机柜烘焙：只记机柜自身绘制耗时与当前烘焙纹理尺寸。
	performance["bake_ms"] = snappedf(cabinet().bake_ms, .01)
	sizes["bake_texture"] = [roundi(480.0 * cabinet().baked_px), roundi(400.0 * cabinet().baked_px)]

	var out := {"shots": shot_count, "manifest": manifest, "sizes": sizes,
		"performance": performance, "failures": failures}
	var file := FileAccess.open(report, FileAccess.WRITE)
	file.store_string(JSON.stringify(out, "\t"))
	file.close()
	print("bubble shots: %d images, %d failures" % [shot_count, failures.size()])
	for item in failures:
		printerr(item)
	quit(0 if failures.is_empty() else 1)
