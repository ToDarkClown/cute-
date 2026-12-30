extends "res://tests/s75_arcade_volume_test.gd"
## Regression test: top-bar buttons (?, Pause, Minimize, Volume, Exit) in arcade cabinets
## must stay clickable and never be intercepted by WindowDragHandle, while header drag still works.

func hover_target(point: Vector2) -> Control:
	motion(point)
	return win.gui_get_hovered_control()

func verify_button_not_blocked(btn: Button, tag: String) -> void:
	check(btn != null and btn.is_visible_in_tree(), tag + " visible")
	if btn == null:
		return
	var pt := at(btn)
	var hovered := hover_target(pt)
	check(hovered == btn, tag + " hovered instead of drag handle (got %s)" % [hovered.name if hovered != null else "null"])
	check(btn.mouse_default_cursor_shape != Control.CURSOR_MOVE, tag + " cursor is not move")
	press(pt, true)
	check(app.window_drag_handle == null and btn.is_pressed(), tag + " press hits button without starting window drag")
	# Move pointer away while held so releasing does not trigger pressed on Minimize/Exit/toggles.
	motion(Vector2(-10, -10), true)
	press(Vector2(-10, -10), false)
	await frames(2)

func verify_drag_point(local_pt: Vector2, tag: String) -> void:
	var pt := at(host, local_pt)
	motion(pt)
	press(pt, true)
	check(is_instance_valid(app.window_drag_handle), tag + " starts window drag at " + str(local_pt))
	press(pt, false)
	check(app.window_drag_handle == null, tag + " releases window drag at " + str(local_pt))
	await frames(1)

func verify_craft_help(help_btn: Button, pop: Control, tag: String) -> void:
	await verify_button_not_blocked(help_btn, tag + " help")
	click(at(help_btn))
	await frames(2)
	check(pop != null and pop.visible, tag + " help click opens popover")
	if pop != null and pop.visible:
		var close_btn: Button = null
		for child in pop.get_children():
			if child is Button:
				close_btn = child
				break
		check(close_btn != null, tag + " help popover has close button")
		if close_btn != null:
			click(at(close_btn))
			await frames(2)
			check(not pop.visible, tag + " help popover close button works")

func verify_pause_toggle(pause_btn: Button, tag: String) -> void:
	await verify_button_not_blocked(pause_btn, tag + " pause")
	var active: Dictionary = app.model.state.camp.activity
	active.ready_for = 0.0
	var before := bool(active.paused)
	click(at(pause_btn))
	await frames(2)
	check(bool(active.paused) == (not before), tag + " pause button toggles paused")
	click(at(pause_btn))
	await frames(2)
	check(bool(active.paused) == before, tag + " second pause click restores running")

func verify_volume_toggle(tag: String) -> void:
	await verify_button_not_blocked(button, tag + " volume")
	click(at(button))
	await frames(2)
	check(panel.visible, tag + " volume button opens settings")
	click(at(button))
	await frames(2)
	check(not panel.visible, tag + " second volume click closes settings")

func verify_exit_click(tag: String) -> void:
	var exit_btn: Button = host.get_node("ArcadeToolbar/Exit")
	await verify_button_not_blocked(exit_btn, tag + " exit")
	click(at(exit_btn))
	await frames(6)
	check(app.arcade_hub.is_visible_in_tree() and app.model.state.camp.activity.is_empty(), tag + " exit button exits cleanly")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or not "/s5_s8_arcade_top_toolbar_test_" in OS.get_user_data_dir().replace("\\", "/").to_lower():
		quit(2)
		return
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.model.state.settings.arcade_scale = 1.0
	win = root
	click(at(app.main_view.get_node("ArcadeMenuButton")))
	await frames()
	check(app.arcade_hub.is_visible_in_tree(), "lobby open")

	# 1. 花园弹珠台 (play_pinball)
	id = "play_pinball"
	if await launch():
		await verify_craft_help(host.get_node("PinballHelp"), host.craft_help, "pinball")
		await verify_pause_toggle(host.get_node("ArcadeToolbar/Pause"), "pinball")
		await verify_button_not_blocked(host.get_node("ArcadeToolbar/Minimize"), "pinball minimize")
		await verify_volume_toggle("pinball")
		await verify_drag_point(Vector2(120, 24), "pinball header")
		await verify_drag_point(Vector2(2, 24), "pinball left edge")
		await verify_drag_point(Vector2(478, 24), "pinball right edge")
		await verify_exit_click("pinball")

	# 2. 弹球消砖 (play_ball)
	id = "play_ball"
	if await launch():
		await verify_craft_help(host.get_node("BreakoutHelp"), host.craft_help, "breakout")
		await verify_pause_toggle(host.get_node("ArcadeToolbar/Pause"), "breakout")
		await verify_button_not_blocked(host.get_node("ArcadeToolbar/Minimize"), "breakout minimize")
		await verify_volume_toggle("breakout")
		await verify_drag_point(Vector2(120, 24), "breakout header")
		await verify_drag_point(Vector2(2, 24), "breakout left edge")
		await verify_drag_point(Vector2(478, 24), "breakout right edge")
		await verify_exit_click("breakout")

	# 3. 连珠小径 (play_marble)
	id = "play_marble"
	if await launch():
		await verify_button_not_blocked(host.get_node("MarbleHelp"), "marble help")
		await verify_pause_toggle(host.get_node("ArcadeToolbar/Pause"), "marble")
		await verify_button_not_blocked(host.get_node("ArcadeToolbar/Minimize"), "marble minimize")
		await verify_volume_toggle("marble")
		await verify_drag_point(Vector2(2, 24), "marble left edge")
		await verify_drag_point(Vector2(478, 24), "marble right edge")
		await verify_exit_click("marble")

	# 4. 田园泡泡龙 (play_bubble)
	id = "play_bubble"
	if await launch():
		await verify_pause_toggle(host.get_node("ArcadeToolbar/Pause"), "bubble")
		await verify_button_not_blocked(host.get_node("ArcadeToolbar/Settings"), "bubble settings")
		await verify_button_not_blocked(host.get_node("ArcadeToolbar/Minimize"), "bubble minimize")
		await verify_volume_toggle("bubble")
		var handle: Control = app.desktop_view.find_child("WindowDragHandle", true, false)
		var settings_btn: Control = host.get_node("ArcadeToolbar/Settings")
		check(handle != null and handle.get_global_rect().end.x <= settings_btn.get_global_rect().position.x,
			"bubble drag handle stops before window controls")
		await verify_drag_point(Vector2(120, 22), "bubble header")
		await verify_exit_click("bubble")

	# 5. 萝卜空战 (play_sky)
	id = "play_sky"
	if await launch():
		await verify_craft_help(host.get_node("SkyHelp"), host.craft_help, "sky")
		await verify_button_not_blocked(host.get_node("ArcadeToolbar/Minimize"), "sky minimize")
		await verify_volume_toggle("sky")
		await verify_drag_point(Vector2(120, 20), "sky header")
		await verify_exit_click("sky")

	var out := FileAccess.open(args[0], FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions": checks, "failures": failures}, "\t"))
	out.close()
	print("Top toolbar: ", checks, " / ", failures)
	quit(0 if failures.is_empty() else 1)
