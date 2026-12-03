extends SceneTree
## Normal button and keyboard handlers driven by Windows cursor and key events.

const Lobby = preload("res://scripts/garden_guard/s7_arcade_lobby.gd")

var app: Node
var driver: String
var report: String
var serial := 0
var checks := 0
var failures: Array[String] = []
var captures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in range(count):
		await process_frame

func check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures.append(message)
		printerr(message)
	return condition

func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var screenshot := root.get_texture().get_image()
	if check(screenshot.save_png(report.get_base_dir().path_join(label + ".png")) == OK, "save " + label):
		captures.append(label)

func input_to(targets: Array, action: String) -> bool:
	var points: Array = []
	for node in targets:
		if not check(is_instance_valid(node) and node.is_visible_in_tree(), "visible control for " + action):
			return false
		var window: Window = node.get_window()
		var hwnd := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, window.get_window_id())
		var transform: Transform2D = window.get_final_transform() * node.get_global_transform_with_canvas()
		var center: Vector2 = transform * (node.size * .5)
		points.append([hwnd, roundi(center.x), roundi(center.y)])
	serial += 1
	var sender := FileAccess.open(driver.path_join("request.json"), FileAccess.WRITE)
	sender.store_string(JSON.stringify({"seq": serial, "points": points, "action": action, "pid": OS.get_process_id()}))
	sender.close()
	var deadline := Time.get_ticks_msec() + 3500
	while Time.get_ticks_msec() < deadline:
		await process_frame
		var payload := FileAccess.get_file_as_string(driver.path_join("response.json"))
		if payload.is_empty():
			continue
		var response: Variant = JSON.parse_string(payload)
		if response is Dictionary and int(response.get("seq", -1)) == serial:
			await frames(4)
			return check(response.get("ok", false), action + ": " + str(response.get("message", "")))
	return check(false, "Windows input driver timed out")

func launch(button: Control, id: String) -> bool:
	if not await input_to([button], "click"):
		return false
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		var kind: String = app.model.state.camp.activity.get("kind", "")
		if (id == "play_pack" and app.card_stage and is_instance_valid(app.card_opening)) or (kind == id and app.companion_window.visible):
			break
		await process_frame
	var entered: bool = app.card_stage if id == "play_pack" else app.model.state.camp.activity.get("kind", "") == id and app.companion_window.visible
	if not check(entered and not app.arcade_hub.visible and not app.arcade_hub.is_processing(), "entered " + id + " and paused lobby"):
		return false
	await frames(14)
	var exit_button: Control
	if id == "play_pack":
		exit_button = app.card_opening.find_child("CardPackExit", true, false)
	else:
		var toolbar: Node = app.desktop_view.find_child("ArcadeToolbar", true, false)
		exit_button = toolbar.get_node_or_null("Exit") if toolbar else null
	if not await input_to([exit_button], "click"):
		return false
	deadline = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		if app.arcade_hub.visible and not app.companion_window.visible and not app.card_stage:
			return check(true, "returned from " + id)
		await process_frame
	return check(false, "returned from " + id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3 or "--test-user" not in args or DisplayServer.get_name() == "headless":
		quit(2)
		return
	report = args[0]
	driver = args[1]
	if "--swap" in args:
		Lobby.data()["featured"] = [{"id": "play_pinball", "slot": "hero"},
			{"id": "play_pack", "slot": "side"}, {"id": "play_ball", "slot": "side"}]
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	while app.main_view.get_node_or_null("ArcadeMenuButton") == null:
		await process_frame
	await frames(12)
	app.close_modal()
	root.position = Vector2i(100, 95)
	root.size = Vector2i(1280, 720)
	root.grab_focus()
	await frames(12)
	var hub: Control = app.arcade_hub
	var main_button: Button = app.main_view.get_node("ArcadeMenuButton")
	await input_to([main_button], "move")
	if not await input_to([main_button], "click") or not check(hub.visible, "mouse opens lobby from campaign"):
		print("S7 native entry: button=", main_button.get_global_rect(), " mouse=", root.get_mouse_position(),
			" hovered=", root.gui_get_hovered_control(), " focus=", root.has_focus(),
			" modal=", app.modal_open, " battle effect=", is_instance_valid(app.battle_result_effect))
		await capture("native_entry_failure")
		finish()
		return
	await frames(8)
	if "--swap" in args:
		await capture("featured_swap")
		check(hub.stalls.size() == 9 and hub.grid.get_child_count() == 6, "swap preserves nine unique entries")
		await launch(hub.cta, "play_pinball")
		if failures.is_empty():
			await launch(hub.stalls["play_pack"].action, "play_pack")
		if failures.is_empty():
			await launch(hub.stalls["play_ball"].action, "play_ball")
		finish()
		return
	var action_order: Array = []
	for id in hub.stalls:
		var card: Control = hub.stalls[id]
		action_order.append(card.action)
		if not await input_to([card.action], "move"):
			finish()
			return
		await create_timer(.65).timeout
		check(card.hovered_now and card.hover > .5, "native hover " + id)
		await capture("hover_" + id)
		if not await launch(card.action, id):
			finish()
			return
	var rapid: Array = action_order.duplicate()
	rapid.append(hub.back)
	await input_to(rapid, "sweep")
	await create_timer(.28).timeout
	for card in hub.stalls.values():
		check(not card.hovered_now and card.hover == 0.0, "quick cross-card input releases hover")
	if not await launch(hub.recent_hit, str(hub.recent[0])) or not await launch(hub.cta, "play_bubble"):
		finish()
		return
	await input_to([hub.back], "escape")
	if not check(not hub.visible and app.main_view.visible, "Windows Escape returns to the campaign"):
		finish()
		return
	app.model.state.settings.large_text = true
	app.model.state.settings.reduced_motion = true
	app.refresh_text_size()
	await frames(4)
	main_button = app.main_view.get_node("ArcadeMenuButton")
	if not await input_to([main_button], "click") or not check(hub.visible, "large text opens lobby"):
		finish()
		return
	var tile: Control = hub.stalls["play_marble"]
	await input_to([tile.action], "move")
	check(tile.hovered_now and tile.loop_tween == null and not hub.is_processing(), "reduced motion disables continuous FX")
	await capture("large_text_reduced_motion")
	await launch(tile.action, "play_marble")
	await input_to([hub.back], "click")
	check(not hub.visible and app.main_view.visible, "large text back button returns to campaign")
	finish()

func finish() -> void:
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": checks, "failures": failures, "captures": captures}, "\t"))
	output.close()
	app.audio.stop_all()
	app.queue_free()
	await frames(3)
	quit(0 if failures.is_empty() else 1)
