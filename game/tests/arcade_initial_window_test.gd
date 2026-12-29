extends "res://tests/s75_arcade_volume_test.gd"
## Isolated real hub -> cabinet routes and saved-size precedence. No real mouse or wallet operations.
const COMPACT = Registry.ACTIVITY_CANVAS
const ROOM = Vector2i(1920, 1040)
const Space = preload("res://scripts/garden_guard/s6_desktop_space.gd")

func fixture_cases() -> void:
	var prefs: Dictionary = app.model.state.settings
	var old := prefs.duplicate(true)
	for item in [[Vector2i(3072,1840),Vector2i(1722,1435)], [Vector2i(1920,1040), Vector2i(973,811)], [Vector2i(1366,728),Vector2i(835,696)],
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
	check(app.arcade_target_extent(COMPACT,ROOM) == Vector2i(973,811), "ignore minimized extent")
	prefs.arcade_window_sizes = {}
	prefs.arcade_scale = 1.25
	check(app.arcade_target_extent(COMPACT,ROOM) == Vector2i(600,500), "legacy nondefault global preference")
	prefs.arcade_scale = 1.5
	prefs.arcade_scale_manual = true
	check(app.arcade_target_extent(COMPACT,ROOM) == Vector2i(720,600), "explicit 1.5 now stays 1.5")
	# Projecting the same physical work area at 200% DPI must not multiply it twice.
	var high := Vector2i(3072,1840)
	for row in [["main",Vector2i(1280,720),Vector2i(2689,1513)],["garden",Vector2i(480,300),Vector2i(1678,1049)],["pet",Vector2i(236,200),Vector2i(825,699)],["typing",Vector2i(268,282),Vector2i(752,791)],["arcade",Vector2i(760,590),Vector2i(1849,1435)],["arcade",Vector2i(760,720),Vector2i(1515,1435)],["arcade",Vector2i(400,610),Vector2i(941,1435)]]:
		var area:Vector2i = Vector2i(3056,1800) if row[0]=="main" else high
		var logical:Vector2i=row[1]
		var pixels:=Vector2i((Vector2(logical)*Space.initial_window_scale(row[0],logical,area)).round())
		check((pixels-Vector2i(row[2])).abs().length_squared()<=1,"%s 3K safe initial extent %s" % [row[0],pixels])
	check(Space.menu_owner_scale(4.0,high,320)==2.56 and Space.menu_owner_scale(2.0,high,320)==1.28,"doubling the pet doubles a free-standing native menu")
	var keep_at:Vector2i=app.main_position
	var keep_size:Vector2i=app.main_size
	var keep_auto:Vector2i=app.automatic_main_extent
	prefs.window_size_revision=1
	prefs.companion_window={"screen":[0,0,1920,1040]}
	prefs.main_window={"size":[1600,900],"position":[12,16]}
	prefs.garden_scale=2.0; prefs.pet_scale=1.75; prefs.typing_scale=2.0
	prefs.arcade_scale=1.5; prefs.arcade_scale_manual=false
	prefs.arcade_window_sizes={str(COMPACT):[960,800],str(Vector2i(760,720)):[684,648]}
	app.initialize_window_preferences()
	check(not prefs.has("garden_scale") and not prefs.has("typing_scale") and prefs.pet_scale==1.75,"old auto settings migrate without touching custom pet")
	check(app.automatic_main_extent==app.main_size and prefs.window_size_revision==2,"old 1600 main follows current monitor")
	check(not prefs.arcade_window_sizes.has(str(COMPACT)) and prefs.arcade_window_sizes[str(Vector2i(760,720))]==[684,648],"only old automatic cabinet values removed")
	prefs.main_window={"size":[1408,792],"position":[12,16],"auto_size":false}
	app.initialize_window_preferences()
	check(app.main_size==Vector2i(1408,792),"custom saved main size retained")
	app.main_position=keep_at; app.main_size=keep_size; app.automatic_main_extent=keep_auto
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
		else:
			if logical==COMPACT:compact_count+=1
			default_extent=app.arcade_extent(logical,Space.initial_window_scale("arcade",logical,area.size),area.size)
		check(actual == default_extent, "native target: wanted %s got %s" % [default_extent, actual])
		if area.has_area():
			check(actual.x <= area.size.x + 1 and actual.y <= area.size.y + 1, "fits actual monitor")
		check(absf(actual.x - actual.y * float(logical.x) / logical.y) <= 2.0, "cabinet aspect")
		# Headless Godot cannot create a native HWND. Its embedded cabinet
		# receives input through the SceneTree root; a physical footer below
		# that root's 720-high virtual viewport is not a routable point.
		# Enlarge ONLY the test's embedding canvas, never the cabinet, then
		# exercise unchanged mouse motion, press and release through the root.
		if DisplayServer.get_name() == "headless" and win.is_embedded():
			var embedding := Vector2i(1280,720).max(actual + Vector2i(64,64))
			root.content_scale_size=embedding
			root.size=embedding
			win.position=Vector2i(16,16)
			await frames(4)
			check(win.size==actual,"embedding fixture preserves tested cabinet extent")
			check(root.get_visible_rect().encloses(Rect2(Vector2(win.position),Vector2(actual))),"embedding canvas contains entire interactive cabinet")
		var icon_px := win.get_final_transform() * at(button)
		check(Rect2(Vector2.ZERO,Vector2(actual)).has_point(icon_px), "volume center in physical window")
		samples[id] = {"logical":str(logical),"initial":str(actual),"screen_work_area":str(area),"volume_center_px":str(icon_px),"embedded":win.is_embedded(),"embedding_canvas":str(root.get_visible_rect())}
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
