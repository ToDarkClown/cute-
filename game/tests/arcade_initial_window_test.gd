extends "res://tests/s75_arcade_volume_test.gd"
## Isolated real hub -> cabinet routes and saved-size precedence. No real mouse or wallet operations.
const COMPACT = Registry.ACTIVITY_CANVAS
const ROOM = Vector2i(1920, 1040)

func fixture_cases() -> void:
	var prefs: Dictionary = app.model.state.settings
	var old := prefs.duplicate(true)
	for item in [[Vector2i(1920,1040), Vector2i(960,800)], [Vector2i(1366,728),Vector2i(835,696)],
			[Vector2i(1280,688),Vector2i(787,656)], [Vector2i(1024,600),Vector2i(720,600)],
			[Vector2i(900,500),Vector2i(600,500)], [Vector2i(560,720),Vector2i(560,467)]]:
		var size_px: Vector2i = app.arcade_target_extent(COMPACT,item[0])
		check((size_px - Vector2i(item[1])).abs().length_squared() <= 1, "work area %s => %s" % [item[0],size_px])
		check(size_px.x <= item[0].x and size_px.y <= item[0].y and absf(size_px.x - 1.2 * size_px.y) < 1, "fits with no stretching")
	prefs.arcade_window_sizes = {str(COMPACT): [756,630]}
	check(app.arcade_target_extent(COMPACT,ROOM) == Vector2i(756,630), "saved custom drag wins")
	prefs.arcade_window_sizes = {str(COMPACT): [720,600]}
	check(app.arcade_target_extent(COMPACT,ROOM) == Vector2i(720,600), "honor exact old default saved by player")
	prefs.arcade_window_sizes = {str(COMPACT): [0,0]}
	check(app.arcade_target_extent(COMPACT,ROOM) == Vector2i(960,800), "ignore minimized extent")
	prefs.arcade_window_sizes = {}
	prefs.arcade_scale = 1.25
	check(app.arcade_target_extent(COMPACT,ROOM) == Vector2i(600,500), "legacy nondefault global preference")
	prefs.arcade_scale = 1.5
	prefs.arcade_scale_manual = true
	check(app.arcade_target_extent(COMPACT,ROOM) == Vector2i(720,600), "explicit 1.5 now stays 1.5")
	prefs.clear()
	prefs.merge(old, true)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or not "/s5_arcade_initial_window_test_" in OS.get_user_data_dir().replace("\\","/").to_lower():
		quit(2)
		return
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	fixture_cases()
	win = root
	click(at(app.main_view.get_node("ArcadeMenuButton")))
	await frames()
	check(app.arcade_hub.is_visible_in_tree() and app.arcade_hub.stalls.size() == 9, "player menu has nine games")
	var compact_count := 0
	var seen := 0
	for game in Registry.entries():
		id = game.id
		if not await launch(): break
		seen += 1
		await frames(6)
		var logical: Vector2i = win.content_scale_size
		var actual: Vector2i = win.size
		var area: Rect2i = DisplayServer.screen_get_usable_rect(win.current_screen)
		var default_extent: Vector2i
		if id == "play_pack":
			check(win == root and logical == Vector2i(1280,720), "card cabinet stays in main window")
			default_extent = actual
		elif logical == COMPACT:
			compact_count += 1
			var factor := clampf(minf((area.size.x-32)/480.0,(area.size.y-32)/400.0),1.5,2.0) if area.has_area() else 2.0
			default_extent = app.arcade_extent(COMPACT,factor,area.size)
		else:
			default_extent = app.arcade_extent(logical,1.5,area.size)
		check(actual == default_extent, "native target: wanted %s got %s" % [default_extent, actual])
		if area.has_area():
			check(actual.x <= area.size.x + 1 and actual.y <= area.size.y + 1, "fits actual monitor")
		check(absf(actual.x - actual.y * float(logical.x) / logical.y) <= 2.0, "cabinet aspect")
		var icon_px := win.get_final_transform() * at(button)
		check(Rect2(Vector2.ZERO,Vector2(actual)).has_point(icon_px), "volume center in physical window")
		samples[id] = {"logical":str(logical),"initial":str(actual),"screen_work_area":str(area),"volume_center_px":str(icon_px)}
		open_popup()
		click(Vector2(4,4))
		check(not panel.visible, "clear point closes popup after rescale")
		if id == "play_bubble" and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var img := win.get_texture().get_image()
			check(img != null and img.get_size() == actual and img.save_png(args[0].get_base_dir().path_join("compact-default.png")) == OK, "actual compact cabinet capture")
			var min_key: Button = host.get_node("ArcadeToolbar/Minimize")
			click(at(min_key))
			await frames(4)
			check(win.mode == Window.MODE_MINIMIZED, "minimize via real toolbar")
			win.mode = Window.MODE_WINDOWED
			await frames(5)
			check(win.size == actual, "restore exact size after native minimize")
		await leave()
	check(seen == 9 and compact_count == 5, "all nine entrances, five enlarged")
	id = "play_bubble"
	app.model.state.settings.large_text=true
	if await launch():
		open_popup()
		click(Vector2(4,4))
		var before: Vector2i = win.size
		var before_factor: float = app.arcade_scale_for(before,COMPACT)
		app.adjust_arcade_scale(1.5 - before_factor)
		await frames(4)
		var user_size: Vector2i = win.size
		check(is_equal_approx(float(app.model.state.settings.arcade_scale),1.5) and bool(app.model.state.settings.get("arcade_scale_manual",false)), "manual return to 1.5 marked explicitly")
		check(user_size == app.arcade_extent(COMPACT,1.5,DisplayServer.screen_get_usable_rect(win.current_screen).size), "manual size applied")
		await leave()
		if await launch():
			check(win.size == user_size, "manual 1.5 remembered on actual re-entry")
			open_popup()
			await leave()
	var out := FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks":checks,"failures":failures,"samples":samples},"\t"))
	out.close()
	print("Arcade initial window: ",checks," checks ",failures)
	quit(0 if failures.is_empty() else 1)
