extends SceneTree
## 真实 Windows 鼠标与键盘驱动的泡泡龙交互验收。
## 顶栏窗口控制命中、右下角手柄拖动缩放、缩放后输入坐标、按钮点击不触发发射。
## Run: python -X utf8 tools/run_s5_bubble_native.py

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe
const Bubble = Rules.Bubble
const View = preload("res://scripts/garden_guard/s5_bubble_view.gd")

const NAMES := ["Settings", "Minimize", "Volume", "Exit"]
const VK_SPACE := 0x20
const VK_X := 0x58

var app: Node
var driver := ""
var report := ""
var serial := 0
var checks := 0
var failures: Array[String] = []
var captures: Array[String] = []
var notes: Array[String] = []
var started := 0
var watching := false

func watch_position() -> void:
	var last: Vector2i = app.companion_window.position
	while true:
		await process_frame
		if not is_instance_valid(app) or app.companion_window == null:
			return
		var now: Vector2i = app.companion_window.position
		if not watching:
			last = now
			continue
		if now == last:
			continue
		var life: Variant = app.desktop_view.pet_life
		var life_state: String = str(life.state) if is_instance_valid(life) else "none"
		var window: Window = app.companion_window
		notes.append("POS %s -> %s life=%s pressed=%s dragging=%s opening=%s hidden=%s handle=%s origin=%s anchor=%s screen=%s area=%s desk=%s" % [last, now,
			life_state, app.desktop_view.pressed, app.desktop_view.dragging, app.arcade_opening_position,
			app.hidden_arcade_position, app.window_drag_handle, app.window_drag_origin, app.pet_anchor,
			window.current_screen, DisplayServer.screen_get_usable_rect(window.current_screen),
			app.desk_furniture.area])
		last = now

func _initialize() -> void:
	run.call_deferred()

func frames(count: int = 3) -> void:
	for i in range(count):
		await process_frame

func note(text: String) -> void:
	notes.append("[%6.2f] %s" % [(Time.get_ticks_msec() - started) / 1000.0, text])

func check(condition: bool, message: String) -> bool:
	checks += 1
	note(("PASS " if condition else "FAIL ") + message)
	if not condition:
		failures.append(message)
		printerr(message)
	return condition

func act() -> Dictionary:
	return app.model.state.camp.activity

func view() -> Node:
	return app.desktop_view.get_child(0)

func cab() -> Node:
	return view().garden_bubble_view

func capture(label: String) -> void:
	await frames(2)
	await RenderingServer.frame_post_draw
	var image: Image = app.current_window().get_texture().get_image()
	if image == null or image.is_empty():
		failures.append("capture " + label)
		return
	if image.save_png(report.get_base_dir().path_join(label + ".png")) == OK:
		captures.append(label)
	else:
		failures.append("save " + label)

func hwnd_of(node: Node) -> int:
	var window: Window = node.get_window()
	return DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, window.get_window_id())

func client(node: CanvasItem, local: Vector2) -> Array:
	var window: Window = node.get_window()
	var transform: Transform2D = window.get_final_transform() * node.get_global_transform_with_canvas()
	var p: Vector2 = transform * local
	return [hwnd_of(node), roundi(p.x), roundi(p.y)]

func center_of(control: Control) -> Array:
	return client(control, control.size * .5)

func screen_of(node: CanvasItem, local: Vector2) -> Array:
	var window: Window = node.get_window()
	var transform: Transform2D = window.get_final_transform() * node.get_global_transform_with_canvas()
	var p: Vector2 = transform * local
	return [window.position.x + roundi(p.x), window.position.y + roundi(p.y)]

func native(action: String, points: Array = [], extra: Dictionary = {}) -> Dictionary:
	serial += 1
	var payload := {"seq": serial, "action": action, "points": points, "pid": OS.get_process_id()}
	for key in extra:
		payload[key] = extra[key]
	var sender := FileAccess.open(driver.path_join("request.json"), FileAccess.WRITE)
	sender.store_string(JSON.stringify(payload))
	sender.close()
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		var text := FileAccess.get_file_as_string(driver.path_join("response.json"))
		if text.is_empty():
			continue
		var response: Variant = JSON.parse_string(text)
		if response is Dictionary and int(response.get("seq", -1)) == serial:
			await frames(4)
			if not check(response.get("ok", false), action + " driver: " + str(response.get("message", ""))):
				return {}
			return response
	check(false, "Windows input driver timed out on " + action)
	return {}

func tolerance() -> float:
	var window: Window = app.companion_window
	return 0.8 / (float(window.size.x) / 480.0) + 0.4

func restart(ready: bool = false) -> void:
	app.model.camp_goals.stop_activity()
	await frames(2)
	if not app.model.camp_goals.start_activity("play_bubble"):
		failures.append("start bubble")
		return
	app.resize_companion()
	await frames(10)
	app.dismiss_resource_floats()
	if ready:
		act().ready_for = 0.0

func set_size(target: Vector2i) -> void:
	app.companion_window.size = target
	await frames(3)
	app.resize_companion()
	await frames(8)

func settle() -> void:
	var a := act()
	for i in range(8):
		if Bubble.can_play(a):
			break
		Rules.tick(a, 0.5)
	a.ready_for = 0.0
	await frames(4)

func wait_until(condition: Callable, limit: int = 4000) -> bool:
	var deadline := Time.get_ticks_msec() + limit
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await process_frame
	return false

func layout_checks(tag: String) -> void:
	var toolbar: Node = view().get_node_or_null("ArcadeToolbar")
	var grip: Control = app.arcade_resize_grip
	if not check(toolbar != null and grip != null, tag + ": toolbar and grip exist"):
		return
	var grip_rect := grip.get_global_rect()
	check(grip_rect == Rect2(444, 366, 26, 26), tag + ": grip keeps its corner pad " + str(grip_rect))
	var previous_right := 0.0
	for kind: String in NAMES:
		var control: Control = toolbar.get_node_or_null(kind)
		if not check(control != null, tag + ": " + kind + " exists"):
			continue
		var rect := control.get_global_rect()
		check(rect.size.x >= 30.0 and rect.size.y >= 20.0, tag + ": " + kind + " keeps a usable hit area " + str(rect))
		check(rect.position.x >= previous_right, tag + ": " + kind + " does not overlap the previous control")
		check(rect.end.y <= 46.0 and rect.end.x <= 472.0, tag + ": " + kind + " stays inside the header")
		check(not rect.intersects(grip_rect), tag + ": " + kind + " does not overlap the grip")
		previous_right = rect.end.x
	var settings: Control = toolbar.get_node("Settings")
	check(settings.get_global_rect().position.x >= View.HEADER_CENTER + View.HEADER_WIDTH * .5,
		tag + ": window controls stay clear of the score block")
	var swap: Control = view().get_node_or_null("BubbleNextSwap")
	if swap != null:
		check(not swap.get_global_rect().intersects(grip_rect), tag + ": the next slot does not overlap the grip")

func hover_checks(tag: String) -> void:
	var toolbar: Node = view().get_node("ArcadeToolbar")
	var shots: int = act().shots
	for kind: String in NAMES:
		var control: Button = toolbar.get_node(kind)
		if not await native("move", [center_of(control)]):
			return
		await frames(3)
		check(control.is_hovered(), tag + ": the real pointer reaches " + kind)
		check(act().shots == shots, tag + ": hovering " + kind + " never fires")
	# 键与键之间的留白不属于任何按钮。
	var first: Control = toolbar.get_node("Settings")
	var second: Control = toolbar.get_node("Minimize")
	var gap := Vector2((first.get_global_rect().end.x + second.get_global_rect().position.x) * .5,
		first.get_global_rect().get_center().y)
	await native("move", [client(view(), gap)])
	await frames(3)
	for kind: String in NAMES:
		var other: Button = toolbar.get_node(kind)
		check(not other.is_hovered(), tag + ": " + kind + " is not hit through the gap")
	check(act().shots == shots, tag + ": hovering the gap never fires")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3 or "--test-user" not in args or DisplayServer.get_name() == "headless":
		# 真实鼠标与真实窗口：无窗口模式直接退出，不做假证据。
		quit(2)
		return
	report = args[0]
	driver = args[1]
	started = Time.get_ticks_msec()
	root.position = Vector2i(100, 95)
	root.size = Vector2i(1280, 720)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://bubble_native_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(10)
	app.close_modal()
	app.switch_mode("pet")
	await frames(2)
	app.model.state.profile.coins = 2480
	await restart(true)
	var window: Window = app.companion_window
	await set_size(Vector2i(720, 600))
	# 窗口必须完整落在屏幕内、并且四周留出余量，否则真实光标点不到所有控件，
	# 拖动也会被 clamp_window() 拉回工作区边界。
	var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
	window.position = usable.position + Vector2i(240, 160)
	await frames(8)
	note("WINDOW pos=%s size=%s borderless=%s scale=%.3f area=%s" % [window.position, window.size, window.borderless,
		float(window.size.x) / 480.0, usable])
	check(window.visible and window.borderless, "the cabinet window is visible and borderless")
	check(window.size == Vector2i(720, 600), "the cabinet window starts at 720x600")
	check(window.content_scale_size == Vector2i(480, 400), "the logical canvas stays 480x400")
	var hwnd := hwnd_of(view())
	var state := await native("state", [], {"hwnd": hwnd})
	check(state.get("visible", false) and not state.get("iconic", false), "Windows sees the cabinet window")
	await capture("native_01_start")

	# ---- 1. 顶栏窗口控制：独立命中区 ----
	layout_checks("1.5x")
	await hover_checks("1.5x")
	var toolbar: Node = view().get_node("ArcadeToolbar")
	var volume_panel: Control = view().get_node("ArcadeVolumeSettings")
	var shots: int = act().shots
	var origin := window.position
	await native("click", [center_of(toolbar.get_node("Settings"))])
	await frames(4)
	check(view().settings_open, "real click opens the settings panel")
	check(act().shots == shots, "the settings click never fires")
	check(window.position == origin, "the settings click never moves the window")
	await capture("native_02_settings")
	await native("click", [center_of(toolbar.get_node("Settings"))])
	await frames(4)
	check(not view().settings_open, "the second real click closes the settings panel")
	check(act().shots == shots, "closing the settings panel never fires")
	await native("click", [center_of(toolbar.get_node("Volume"))])
	await frames(4)
	check(volume_panel.visible, "real click opens the volume panel")
	check(act().shots == shots, "the volume click never fires")
	await capture("native_03_volume")
	await native("click", [center_of(toolbar.get_node("Volume"))])
	await frames(4)
	check(not volume_panel.visible, "the second real click closes the volume panel")
	check(act().shots == shots, "closing the volume panel never fires")

	# ---- 2. 最小化与恢复 ----
	await native("click", [center_of(toolbar.get_node("Minimize"))])
	await wait_until(func(): return window.mode == Window.MODE_MINIMIZED)
	await frames(6)
	state = await native("state", [], {"hwnd": hwnd})
	check(state.get("iconic", false), "Windows reports the window minimized after a real click")
	check(act().shots == shots, "the minimize click never fires")
	await native("restore", [], {"hwnd": hwnd})
	await wait_until(func(): return window.mode != Window.MODE_MINIMIZED)
	await frames(12)
	state = await native("state", [], {"hwnd": hwnd})
	check(not state.get("iconic", true) and state.get("visible", false), "the driver restores the window")
	await set_size(Vector2i(720, 600))

	# ---- 3. 标题栏拖动区仍然可用，且不与窗口控制冲突 ----
	var handles: Array = app.desktop_view.find_children("WindowDragHandle", "Control", true, false)
	var handle: Control = null
	for item: Control in handles:
		note("HANDLE %s visible=%s" % [item.get_global_rect(), item.is_visible_in_tree()])
		if item.is_visible_in_tree() and item.get_global_rect().position.y <= 1.0:
			handle = item
	note("OPENING POSITION %s" % [app.arcade_opening_position])
	check(handle != null, "the header drag region exists")
	if handle != null:
		check(handle.get_global_rect().end.x <= (toolbar.get_node("Settings") as Control).get_global_rect().position.x,
			"the drag region stops before the window controls")
		var before := window.position
		var from: Array = screen_of(view(), Vector2(120, 22))
		var to: Array = [int(from[0]) + 36, int(from[1]) + 22]
		note("HEADER DRAG from=%s to=%s handle=%s" % [from, to, handle.get_global_rect()])
		handle.gui_input.connect(func(event: InputEvent): notes.append("HANDLE EVENT %s" % [event]))
		watch_position()
		watching = true
		await native("drag", [], {"hwnd": hwnd, "screen_points": [from, to]})
		watching = false
		await frames(8)
		check(window.position != before, "dragging the header moves the window")
		check(act().shots == shots, "dragging the header never fires")
		note("HEADER DRAG %s -> %s" % [before, window.position])
		window.position = before
		await frames(6)

	# ---- 4. 瞄准与发射的输入坐标 ----
	await settle()
	var target := Vector2(150, 180)
	await native("move", [client(view(), target)])
	await frames(4)
	var aim := Vector2(act().aim[0], act().aim[1])
	check(aim.distance_to(target) <= tolerance(), "the real pointer aims at the same logical point %s vs %s" % [aim, target])
	check(act().shots == shots, "moving the pointer never fires")
	await native("click", [client(view(), target)])
	await frames(3)
	check(act().shots == shots + 1, "a real click fires exactly one bubble")
	if not act().shot.is_empty():
		var launch := Vector2(act().shot.launch_aim[0], act().shot.launch_aim[1])
		check(launch.distance_to(target) <= tolerance(), "the shot launches along the aimed direction %s" % [launch])
	await capture("native_04_flight")
	await settle()
	shots = act().shots

	# ---- 5. 下一颗储珠槽与键盘 ----
	var swap: Control = view().get_node("BubbleNextSwap")
	var pair: Array = [act().color, act().next]
	if pair[0] == pair[1]:
		act().next = (int(act().next) + 1) % 4
		pair = [act().color, act().next]
	await frames(3)
	await native("click", [center_of(swap)])
	await frames(4)
	check([act().color, act().next] == [pair[1], pair[0]], "a real click on the next slot swaps the two bubbles")
	check(act().shots == shots, "the swap click never fires")
	await native("key", [], {"hwnd": hwnd, "vk": VK_X})
	await frames(4)
	check([act().color, act().next] == pair, "the real X key swaps them back")
	check(act().shots == shots, "the X key never fires")
	await native("key", [], {"hwnd": hwnd, "vk": VK_SPACE})
	await frames(4)
	check(act().shots == shots + 1, "the real Space key fires exactly one bubble")
	await settle()
	shots = act().shots

	# ---- 6. 右下角手柄：真实拖动缩放 ----
	var grip: Control = app.arcade_resize_grip
	var size_before := window.size
	var pair_before: Array = [act().color, act().next]
	var grab := center_of(grip)
	var walk: Array = [grab]
	for step in range(1, 7):
		walk.append([grab[0], grab[1] - 12 * step, grab[2] - 10 * step])
	await native("drag", walk)
	await frames(10)
	note("GRIP DRAG %s -> %s" % [size_before, window.size])
	check(window.size != size_before, "dragging the grip resizes the window")
	check(absf(float(window.size.x) / maxf(1.0, float(window.size.y)) - 1.2) <= 0.02, "the resize keeps the cabinet aspect ratio")
	check(act().shots == shots, "the grip drag never fires")
	check(not view().settings_open and not volume_panel.visible, "the grip drag never opens a panel")
	check([act().color, act().next] == pair_before, "the grip drag never swaps the bubbles")
	await capture("native_05_resized")
	layout_checks("resized")
	await hover_checks("resized")

	# ---- 7. 缩放后的输入坐标 ----
	await settle()
	shots = act().shots
	var target2 := Vector2(300, 140)
	await native("move", [client(view(), target2)])
	await frames(4)
	var aim2 := Vector2(act().aim[0], act().aim[1])
	check(aim2.distance_to(target2) <= tolerance(), "after resizing the pointer still maps to %s (got %s)" % [target2, aim2])
	await native("click", [client(view(), target2)])
	await frames(3)
	check(act().shots == shots + 1, "after resizing a real click still fires once")
	await settle()
	shots = act().shots

	# ---- 8. 拖到最小支持尺寸再验一遍 ----
	var grab2 := center_of(app.arcade_resize_grip)
	var need := (Vector2(Vector2i(288, 240) - window.size) * 1.2).round()
	var walk2: Array = [grab2]
	for step in range(1, 13):
		walk2.append([grab2[0], grab2[1] + roundi(need.x * step / 12.0), grab2[2] + roundi(need.y * step / 12.0)])
	await native("drag", walk2)
	await frames(12)
	note("GRIP MIN %s" % [window.size])
	check(window.size == Vector2i(288, 240), "dragging inward clamps to the 0.6x minimum " + str(window.size))
	check(act().shots == shots, "the minimum drag never fires")
	await capture("native_06_minimum")
	layout_checks("0.6x")
	await hover_checks("0.6x")
	await settle()
	shots = act().shots
	var target3 := Vector2(200, 200)
	await native("move", [client(view(), target3)])
	await frames(4)
	var aim3 := Vector2(act().aim[0], act().aim[1])
	check(aim3.distance_to(target3) <= tolerance(), "at the minimum size the pointer still maps to %s (got %s)" % [target3, aim3])
	await native("click", [center_of(toolbar.get_node("Settings"))])
	await frames(4)
	check(view().settings_open and act().shots == shots, "the settings gear still works at the minimum size")
	await native("click", [center_of(toolbar.get_node("Settings"))])
	await frames(4)
	check(not view().settings_open and act().shots == shots, "the gear closes again at the minimum size")

	# ---- 9. 退出 ----
	var live := act()
	var shots_before_exit: int = live.shots
	await native("click", [center_of(toolbar.get_node("Exit"))])
	await wait_until(func(): return String(app.model.state.camp.activity.get("kind", "")) != "play_bubble")
	await frames(8)
	check(String(app.model.state.camp.activity.get("kind", "")) != "play_bubble", "a real click on Exit leaves the bubble cabinet")
	check(live.shots == shots_before_exit, "the exit click never fires")
	await capture("native_07_exit")
	note("DONE checks=%d failures=%d" % [checks, failures.size()])
	finish()

func finish() -> void:
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": checks, "failures": failures, "captures": captures,
		"notes": notes}, "\t"))
	output.close()
	var text := FileAccess.open(report.get_base_dir().path_join("native-mouse-log.txt"), FileAccess.WRITE)
	text.store_string("\n".join(notes))
	text.close()
	app.audio.stop_all()
	app.queue_free()
	await frames(3)
	quit(0 if failures.is_empty() else 1)
