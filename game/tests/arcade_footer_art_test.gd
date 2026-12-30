extends "res://tests/s75_arcade_volume_test.gd"
## Print comparisons from the real player screens, not stand-alone UI mockups.
func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or not "/s5_arcade_footer_art_test_" in OS.get_user_data_dir().replace("\\", "/").to_lower():
		quit(2)
		return
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	win = root
	click(at(app.main_view.get_node("ArcadeMenuButton")))
	await frames()
	check(app.arcade_hub.is_visible_in_tree(), "main menu to arcade")
	for kind in ["play_pea", "play_marble", "play_ball", "play_pinball"]:
		id = kind
		app.model.state.settings.arcade_scale = 1.0
		app.model.state.settings.arcade_window_sizes = {}
		if not await launch(): break
		samples[id] = {"screens": []}
		for scale_tag in ["1x", "2x"]:
			if scale_tag == "2x":
				app.adjust_arcade_scale(1.0)
			await frames(8)
			if win.is_embedded(): win.position = Vector2i(16,16)
			var bar: HBoxContainer = host.get_node("ArcadeToolbar")
			var prev := -1.0
			for icon_name in ["Pause", "Minimize", "Volume", "Exit"]:
				var b := bar.get_node(icon_name) as Button
				var r := b.get_global_rect()
				check(b.visible and r.size.x >= 24 and r.size.y >= 22 and r.position.x > prev, icon_name+" visible, separate")
				if bar.position.y < 100.0:
					check(r.end.x <= 468 and r.end.y <= 54, icon_name+" fits cleanly inside top lintel")
				else:
					check(r.end.x <= 440 and r.end.y <= 395, icon_name+" clear of resize grip")
				prev = r.end.x
			var size_px := win.size
			samples[id].screens.append({"pixels":str(size_px),"row":str(bar.get_rect())})
			motion(Vector2(10,44))
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				var pic := win.get_texture().get_image()
				check(pic != null and pic.get_size() == size_px and pic.save_png(args[0].get_base_dir().path_join(id+"_"+scale_tag+".png")) == OK, "native capture")
			# The two tall launch windows used to hide blur in a small capture.
			check((size_px.x >= 800) == (scale_tag == "2x"),"large vs native window really resizes")
			var skin := button.get_theme_stylebox("normal")
			check(skin.get_script() != null, "widget uses high-density/vector skin")
			if id == "play_marble":
				check(bar.position.y < 50.0 and host.action.position.y == host.MarbleView.FOOTER_Y and host.marble_swap.position.y == host.MarbleView.FOOTER_Y,
					"Scheme A watch-crown toolbar in top lintel and dual dock on bottom rail")
			if id == "play_pinball" and skin.get_script() != null:
				check(skin.tex != null and skin.tex.get_width() == 352 and skin.source.size == Vector2(80,60), "HD original key artwork bound")
			open_popup()
			click(Vector2(4,4))
			check(not panel.visible, "outside click closes volume")
		action_check()
		await leave()
	var out := FileAccess.open(args[0], FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks":checks,"failures":failures,"samples":samples},"\t"))
	out.close()
	print("Footer: ",checks," / ",failures)
	quit(0 if failures.is_empty() else 1)
