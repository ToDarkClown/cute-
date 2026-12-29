extends SceneTree
const Store=preload("res://scripts/garden_guard/save_store.gd")
var app: Node
var assertions=0
var failures=[]
var native_samples=[]
func check(ok: bool,message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func frames() -> void:
	await process_frame;await process_frame;await process_frame
func right_click_at(position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.position = position
	event.pressed = true
	app.companion_window.push_input(event, true)
func native(window: Window) -> Dictionary:
	if window.get_window_id()==DisplayServer.INVALID_WINDOW_ID:return {"visible":false,"iconic":false}
	var handle=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,window.get_window_id());var output=[]
	OS.execute("python",["-c","import ctypes,json,sys;u=ctypes.windll.user32;u.IsWindowVisible.argtypes=[ctypes.c_void_p];u.IsIconic.argtypes=[ctypes.c_void_p];u.GetWindowLongW.argtypes=[ctypes.c_void_p,ctypes.c_int];u.GetWindow.argtypes=[ctypes.c_void_p,ctypes.c_uint];u.GetWindow.restype=ctypes.c_void_p;h=int(sys.argv[1]);s=u.GetWindowLongW(h,-20);print(json.dumps(dict(visible=bool(u.IsWindowVisible(h)),iconic=bool(u.IsIconic(h)),taskbar=bool(s & 0x40000 or not (s & 0x08000080 or u.GetWindow(h,4))))))",str(handle)],output)
	return JSON.parse_string(output[0]) if not output.is_empty() else {}

func native_system_command(window: Window, command: int) -> void:
	var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, window.get_window_id())
	check(OS.execute("python", ["-c", "import ctypes,sys;u=ctypes.windll.user32;u.PostMessageW.argtypes=[ctypes.c_void_p,ctypes.c_uint,ctypes.c_size_t,ctypes.c_ssize_t];assert u.PostMessageW(int(sys.argv[1]),0x112,int(sys.argv[2]),0)", str(handle), str(command)]) == 0,
		"posts native window system command")
	await frames()

func check_taskbar_minimize(window: Window, label: String) -> void:
	for attempt in range(12):
		if window.mode == Window.MODE_MINIMIZED:
			break
		await create_timer(.05).timeout
	var state := native(window)
	check(window.mode == Window.MODE_MINIMIZED and state.get("visible", false) and state.get("iconic", false) and state.get("taskbar", false),
		label + " keeps an iconic HWND eligible for the taskbar: " + str(state))
	check(not app.minimized_to_tray, label + " leaves tray state off")
	check_tray(false, label)
	await native_system_command(window, 0xF120) # SC_RESTORE
	var restored := native(window)
	native_samples.append({"label": label, "minimized": state, "restored": restored})
	check(window.mode != Window.MODE_MINIMIZED and restored.get("visible", false) and not restored.get("iconic", true),
		label + " restores the same native window")

func button_with_text(root_node: Node, value: String) -> Button:
	for node in root_node.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.text == value and button.is_visible_in_tree():
			return button
	return null
func check_tray(expected: bool, label: String) -> void:
	check(app.tray != null and app.tray.visible == expected and app.tray.get_rect().has_area() == expected,
		label + (" shows the Windows tray icon" if expected else " hides the Windows tray icon"))
func sample(label: String) -> void:
	var main=native(root);var companion=native(app.companion_window);native_samples.append({"label":label,"main":main,"companion":companion,"tray_rect":str(app.tray.get_rect())})
	check(not main.get("visible",true),label+" main HWND is actually hidden from Windows")
	check(not app.root.visible,label+" main scene stays hidden")
func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var window=app.companion_menu if app.companion_menu.visible else app.current_window()
	window.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/s5_window_"+label+".png")
func settle_main_aspect() -> void:
	await frames()
	for _i in range(12):
		if not app.main_aspect_dirty:
			break
		await create_timer(.02).timeout
	await frames()

func check_main_scaling() -> void:
	app.notify("窗口缩放")
	for extent in [Vector2i(960,540),Vector2i(1440,720),Vector2i(960,720)]:
		root.size=extent
		await settle_main_aspect()
		var actual: Vector2i = root.size
		var layout: Control=app.root
		var viewport_size := root.get_visible_rect().size
		var scale := root.get_stretch_transform().get_scale()
		var expected_scale := minf(actual.x/1280.0,actual.y/720.0)
		var aspect_error := absf(float(actual.x) - float(actual.y) * 16.0 / 9.0)
		if extent == Vector2i(960,540):
			check(actual==extent,"%s proportional main window keeps exact size" % str(extent))
		else:
			check(aspect_error <= 1.5, "%s main window snaps to locked 16:9 ratio (got %s)" % [str(extent), str(actual)])
		check(scale.distance_to(Vector2.ONE*expected_scale)<.002,"%s main canvas scales equally on both axes" % str(extent))
		check(layout.size==Vector2(1280,720) and layout.get_rect().get_center().distance_to(viewport_size*.5)<1,
			"%s main layout remains centered" % str(extent))
		check(app.notice_layer.offset==layout.position,"%s notice follows the main layout" % str(extent))
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.get_size()==actual and image.get_pixel(1,1).r>.5 and image.get_pixel(image.get_width()-2,image.get_height()-2).r>.5,
			"%s rendered canvas covers the window edges" % str(extent))
	# Pure horizontal stretch (1280x720 -> 1600x720) must defer outside WM_SIZE, then scale height proportionally.
	root.size = Vector2i(1280, 720)
	await settle_main_aspect()
	root.size = Vector2i(1600, 720)
	check(root.size == Vector2i(1600, 720) and app.main_aspect_dirty,
		"main aspect lock defers resize outside WM_SIZE/size_changed")
	await settle_main_aspect()
	check(absi(root.size.x - 1600) <= 1 and absi(root.size.y - 900) <= 1,
		"horizontal main stretch scales height proportionally (got %s)" % str(root.size))
	# Pure vertical shrink (1600x900 -> 1600x720) must scale width proportionally.
	root.size = Vector2i(1600, 720)
	await settle_main_aspect()
	check(absi(root.size.x - 1280) <= 1 and absi(root.size.y - 720) <= 1,
		"vertical main resize scales width proportionally (got %s)" % str(root.size))
	# Native OS horizontal widening past usable height limit must snap cleanly inside usable work area.
	var wid := root.get_window_id()
	var hwnd := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, wid)
	var area := DisplayServer.screen_get_usable_rect(root.current_screen)
	var outer_pos := DisplayServer.window_get_position_with_decorations(wid)
	var outer_size := DisplayServer.window_get_size_with_decorations(wid)
	if hwnd != 0 and area.has_area():
		OS.create_process("python", ["-c",
			"import ctypes,sys; u=ctypes.windll.user32; u.SetProcessDpiAwarenessContext(ctypes.c_void_p(-4)); u.SetWindowPos(int(sys.argv[1]),0,int(sys.argv[2]),int(sys.argv[3]),int(sys.argv[4]),int(sys.argv[5]),0x4004)",
			str(hwnd), str(outer_pos.x), str(outer_pos.y), str(area.size.x), str(outer_size.y)])
		await create_timer(.45).timeout
		await settle_main_aspect()
		var after_size := root.size
		var after_outer := Rect2i(DisplayServer.window_get_position_with_decorations(wid), DisplayServer.window_get_size_with_decorations(wid))
		check(absf(float(after_size.x) - float(after_size.y) * 16.0 / 9.0) <= 1.5,
			"native over-wide resize snaps back to 16:9 (got %s)" % str(after_size))
		check(after_outer.position.y >= area.position.y - 2 and after_outer.end.y <= area.end.y + 2,
			"snapped main window stays vertically within screen work area (%s in %s)" % [str(after_outer), str(area)])
	app.clear_notice()
func press_windows(keys: Array) -> void:
	var command := "import ctypes,sys,time; u=ctypes.windll.user32; keys=list(map(int,sys.argv[1:])); [u.keybd_event(k,0,0,0) for k in keys]; time.sleep(.12); [u.keybd_event(k,0,2,0) for k in reversed(keys)]"
	var args := PackedStringArray(["-c", command])
	for key in keys:args.append(str(key))
	check(OS.execute("python",args)==0,"Windows sends the test key chord")
	await create_timer(.18).timeout

func check_arcade_boss_key() -> void:
	for source in ["main_menu", "hub"]:
		if source == "hub":app.open_arcade_hub()
		app.start_arcade_game("play_pea")
		await frames()
		var win: Window = app.companion_window
		check(app.arcade_source == source and native(win).get("visible",false), source + " opens the native arcade window")
		var minimize := win.find_child("Minimize", true, false) as Button
		check(minimize != null, source + " exposes its arcade minimize button")
		if minimize != null:
			minimize.pressed.emit()
			await check_taskbar_minimize(win, source + " arcade")
		var area := DisplayServer.screen_get_usable_rect(win.current_screen)
		for offset in [Vector2i(32, 48), Vector2i(84, 96)]:
			win.position = area.position + offset
			await frames()
			var before := win.position
			await press_windows([18,81])
			check(app.minimized_to_tray and not win.visible, source + " Alt+Q hides the arcade window")
			await press_windows([18,81])
			native_samples.append({"label":source + " Alt+Q", "before":str(before), "after":str(win.position)})
			check(not app.minimized_to_tray and native(win).get("visible",false) and win.position == before,
				"%s Alt+Q restores arcade position %s (actual %s)" % [source, before, win.position])
		app.desktop_view.exit_activity()
		if source == "hub":app.close_arcade_hub()
		await frames()

func check_boss_key() -> void:
	for i in range(80):
		if app.boss_key.ready:break
		await create_timer(.05).timeout
	check(app.boss_key.ready,"Windows boss-key bridge started")
	if not app.boss_key.ready:return
	check(app.boss_binding()==[KEY_Q,2],"default boss key is Alt+Q")
	app.open_settings()
	await frames()
	var main_binding := app.modal.find_child("BossKey",true,false) as Button
	check(main_binding!=null and main_binding.text.contains("Alt+Q")
		and app.content_body.get_child(0).is_ancestor_of(main_binding),"main settings show Alt+Q in the first card")
	var escape := InputEventKey.new()
	escape.keycode=KEY_ESCAPE
	escape.pressed=true
	root.push_input(escape)
	await frames()
	check(not app.minimized_to_tray and not app.modal_open,"Esc closes settings without hiding the game")
	var master := AudioServer.get_bus_index("Master")
	check(not AudioServer.is_bus_mute(master), "Master audio starts unmuted")
	await press_windows([18,81])
	check(app.minimized_to_tray and not native(root).get("visible",true),"global Alt+Q hides the main window into the tray")
	check(AudioServer.is_bus_mute(master), "Alt+Q mutes the entire game's audio output")
	check_tray(true, "Global Alt+Q")
	await press_windows([18,81])
	check(not app.minimized_to_tray and native(root).get("visible",false),"global Alt+Q restores main while Godot is unfocused")
	check(not AudioServer.is_bus_mute(master), "Alt+Q restores the original audio output")
	await check_arcade_boss_key()
	app.switch_mode("pet")
	app.model.camp_goals.start_activity("play_pea")
	app.resize_companion()
	var round_id: int = app.model.state.camp.activity.id
	app.open_settings()
	await frames()
	var binding := app.modal.find_child("BossKey",true,false) as Button
	check(binding!=null and app.companion_menu_body.get_child(0).is_ancestor_of(binding),"pet settings show the boss key in the first card")
	binding.pressed.emit()
	var event := InputEventKey.new()
	event.keycode=KEY_ESCAPE
	event.pressed=true
	app.on_menu_input(event)
	check(app.boss_key_capture==null and binding.text.contains("Alt+Q") and app.modal_open,"Esc cancels shortcut capture")
	binding.pressed.emit()
	event.keycode=KEY_F8
	event.ctrl_pressed=true
	event.shift_pressed=true
	event.pressed=true
	app.on_menu_input(event)
	await frames()
	check(app.boss_binding()==[KEY_F8,5] and binding.text.contains("Ctrl+Shift+F8"),"settings capture multiple modifiers")
	app.close_modal()
	await press_windows([119])
	check(not app.minimized_to_tray,"main key alone does not trigger the chord")
	await press_windows([17,16,119])
	check(app.minimized_to_tray and not app.companion_window.visible,"custom chord hides pet")
	check(AudioServer.is_bus_mute(master), "Custom shortcut mutes independent companion and arcade sounds")
	await press_windows([17,16,119])
	check(not app.minimized_to_tray and app.companion_window.visible,"custom chord restores pet")
	check(not AudioServer.is_bus_mute(master), "Custom shortcut restores audio along with the companion")
	check(app.model.state.camp.activity.get("id")==round_id,"boss key preserves the arcade round")
	app.model.camp_goals.stop_activity()
	AudioServer.set_bus_mute(master, true)
	app.minimize_to_tray()
	app.tray_action("main")
	check(AudioServer.is_bus_mute(master), "Restoring into another mode preserves an existing Master mute")
	AudioServer.set_bus_mute(master, false)

func run() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate();root.add_child(app);await frames()
	check_tray(false, "Windowed startup")
	await check_boss_key()
	check(app.tray_menu.is_valid() and NativeMenu.get_item_count(app.tray_menu)==7,"tray offers restore, four modes, size and quit")
	check(app.tray.icon==app.art.texture("crop_daikon"),"tray reuses approved radish icon")
	var fresh_work:Vector2i=DisplayServer.screen_get_usable_rect(root.current_screen).size
	check(is_equal_approx(app.companion_scale("garden"),app.DeskSpace.initial_window_scale("garden",Vector2i(480,300),fresh_work)) and is_equal_approx(app.companion_scale("pet"),app.DeskSpace.initial_window_scale("pet",app.desktop_view.PetLife.CANVAS,fresh_work)),"fresh startup fits both companion canvases to actual monitor")
	var battle=app.model.state.battle.duplicate(true)
	for mode in ["garden","pet","garden","pet"]:
		app.switch_mode(mode);await frames();sample(mode)
		check_tray(false, mode)
		check(app.companion_window.visible and not app.minimized_to_tray,"only current companion mode restored "+mode)
		check(app.model.state.battle==battle,"mode switching preserves battle "+mode)
	app.set_companion_scale("pet",1.75);await frames()
	check(app.companion_window.size==Vector2i(Vector2(app.desktop_view.PetLife.CANVAS) * 1.75),"pet accepts intermediate size 175 percent")
	var foot=Vector2(app.companion_window.position)+app.desktop_view.foot_position()*app.desktop_view.window_factor()
	app.set_companion_scale("pet",2);await frames();var next_foot=Vector2(app.companion_window.position)+app.desktop_view.foot_position()*app.desktop_view.window_factor()
	check(foot.distance_to(next_foot)<=2,"size change keeps pet foot anchored")
	right_click_at(Vector2(80,110));await frames()
	check(button_with_text(app.companion_menu,"隐藏桌宠")!=null,"pet menu offers hide")
	check(app.modal_actions.get_child_count()==0,"compact pet menu has no separate footer")
	button_with_text(app.companion_menu,"桌宠设置").pressed.emit();await frames()
	check(app.modal.find_child("pet_scale_slider",true,false)!=null,"pet settings own the size slider")
	check(app.modal.find_children("*_scale_slider","HSlider",true,false).size()==1,"pet settings show only the pet size")
	app.s4_menu.pet_menu();await frames()
	var menu: Window=app.companion_menu
	check(app.companion_window.size==app.desktop_view.PetLife.CANVAS * 2,"pet stays at the chosen size while menu is open")
	check(menu.borderless and menu.always_on_top and not menu.is_embedded() and native(menu).get("visible",false),"independent borderless menu is visible above the companion in Windows")
	check(app.companion_window.unfocusable and native(app.companion_window).get("visible",false),"native pet stays visible and unfocusable")
	var handle=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,menu.get_window_id())
	var posted=OS.execute("python",["-c","import ctypes,sys;u=ctypes.windll.user32;u.PostMessageW.argtypes=[ctypes.c_void_p,ctypes.c_uint,ctypes.c_size_t,ctypes.c_ssize_t];h=int(sys.argv[1]);assert u.PostMessageW(h,0x100,0x1b,0x10001);assert u.PostMessageW(h,0x101,0x1b,0xc0010001)",str(handle)])
	await frames()
	check(posted==0 and not menu.visible,"Windows Escape closes the floating menu")
	app.open_settings();await frames()
	check(app.modal.find_child("pet_scale_slider",true,false)!=null and app.modal.find_children("*_scale_slider","HSlider",true,false).size()==1,
		"pet settings show only the pet size")
	await shot("pet_size_settings");app.close_modal()
	var wheel=InputEventMouseButton.new();wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN;wheel.ctrl_pressed=true;wheel.pressed=true;wheel.position=Vector2(80,110);app.companion_window.push_input(wheel,true);await frames()
	check(is_equal_approx(app.companion_scale("pet"),1.9),"Ctrl wheel adjusts pet by ten percent")
	right_click_at(Vector2(80,110));await frames()
	var return_button := button_with_text(app.companion_menu,"返回游戏")
	return_button.pressed.emit();await frames()
	check(app.model.state.mode == "main" and not menu.visible, "return entry goes back to the main game and closes the pet menu")
	app.switch_mode("pet");await frames()
	right_click_at(Vector2(80,110));await frames()
	check(button_with_text(app.companion_menu,"回小院")==null and button_with_text(app.companion_menu,"退出游戏")!=null,
		"pet menu drops the extra garden entry and exposes direct quit")
	app.close_modal()
	app.switch_mode("garden");await frames()
	app.set_companion_scale("garden",1.25);await frames()
	check(app.companion_window.size==Vector2i(600,375) and is_equal_approx(app.companion_scale("pet"),1.9),"garden and pet size preferences stay independent")
	var garden_position: Vector2i = app.companion_window.position
	var garden_size: Vector2i = app.companion_window.size
	right_click_at(Vector2(28,66));await frames()
	# S6 third-stage A: the six-tab sheet became the independent management centre.
	check(app.manage_open() and app.manage_center.page_id == "overview", "garden right-click opens the management centre")
	check(app.companion_window.position == garden_position and app.companion_window.size == garden_size,
		"opening the management centre never moves or resizes the garden")
	app.manage_center.open_page("settings");await frames()
	check(app.manage_window.find_child("garden_scale_slider",true,false)!=null
		and app.manage_window.find_children("*_scale_slider","HSlider",true,false).size()==1,
		"settings page owns the only garden size slider")
	var quit_button := button_with_text(app.manage_window, "退出并保存") as Button
	check(quit_button != null, "settings page exposes save and quit")
	app.manage_center.open_page("overview");await frames()
	var manage_minimize := app.manage_window.find_child("ManageMinimize", true, false) as Button
	check(manage_minimize != null, "management centre offers taskbar minimize")
	if manage_minimize != null:
		manage_minimize.pressed.emit()
		await check_taskbar_minimize(app.manage_window, "management centre")
		check(app.manage_center.page_id == "overview" and app.garden_surface_visible(), "centre minimizes independently and restores its page")
	var manage_quit := app.manage_window.find_child("ManageQuit",true,false) as Button
	check(manage_quit != null and manage_quit.text == "退出游戏", "centre footer exposes direct quit")
	var manage_back := app.manage_window.find_child("ManageBack",true,false) as Button
	check(manage_back != null and manage_back.text == "返回小院", "centre footer ends with return to the garden")
	manage_back.pressed.emit();await frames()
	check(not app.manage_open() and app.model.state.mode == "garden", "returning from the centre keeps the garden mode")
	app.s4_menu.garden_menu();await frames()
	var main_mode_button := button_with_text(app.manage_window, "主战场") as Button
	check(app.manage_open() and main_mode_button != null, "centre footer offers the other modes")
	main_mode_button.pressed.emit();await frames()
	check(app.model.state.mode == "main" and not app.manage_open(), "footer mode switch closes the centre")
	app.switch_mode("garden");await frames()
	await shot("garden_125")
	var area=DisplayServer.screen_get_usable_rect(app.companion_window.current_screen)
	for corner in [area.position,area.end-app.companion_window.size]:
		app.companion_window.position=corner
		app.s4_menu.garden_menu();await frames()
		var manage_bounds=Rect2i(app.manage_window.position,app.manage_window.size)
		check(area.encloses(manage_bounds),"management centre stays within usable desktop at "+str(corner))
		check(not Rect2i(app.companion_window.position,app.companion_window.size).encloses(manage_bounds),"centre can extend beyond the garden")
		check(app.companion_window.position==corner,"opening the centre never moves the garden")
		app.close_manage_center()
	app.s4_menu.garden_menu();await frames()
	var remaining=app.model.state.camp.remaining;app.toggle_boss_key();await frames();sample("tray_garden")
	check(app.minimized_to_tray and not app.companion_window.visible,"boss key hides both windows and retains tray")
	check_tray(true, "Hide garden to tray")
	check(not menu.visible and not native(menu).get("visible",true),"minimize dismisses the floating menu")
	check(not app.manage_open(),"minimize also hides the management centre")
	app.apply_mode();await frames();check(not app.companion_window.visible,"settings refresh cannot unhide tray-resident game")
	await create_timer(1.15).timeout;check(app.model.state.camp.remaining==remaining,"hidden garden does not advance crop across periodic window checks")
	app.tray.pressed.emit(MOUSE_BUTTON_LEFT,Vector2i.ZERO);await frames()
	check(not app.minimized_to_tray and app.companion_window.size==Vector2i(600,375),"left tray click restores current mode and size")
	check_tray(false, "Garden restored by tray click")
	sample("tray_restore")
	# Windows restoration attempts must never reveal the hidden main scene.
	root.mode=Window.MODE_WINDOWED;await frames();sample("unexpected_main_restore")
	app.open_manage_center("settings");await frames()
	var garden_minimize := button_with_text(app.manage_window, "最小化小院到任务栏")
	check(garden_minimize != null, "garden settings offers taskbar minimize")
	if garden_minimize != null:
		garden_minimize.pressed.emit()
		await check_taskbar_minimize(app.companion_window, "garden")
		check(not app.manage_open(), "garden minimize closes its management centre")
	app.switch_mode("pet");await frames()
	right_click_at(Vector2(80,110));await frames()
	var pet_minimize := button_with_text(app.companion_menu, "隐藏桌宠")
	check(pet_minimize != null, "pet menu offers taskbar minimize")
	if pet_minimize != null:
		pet_minimize.pressed.emit()
		await check_taskbar_minimize(app.companion_window, "pet menu")
		check(not menu.visible, "ordinary pet minimize dismisses the menu")
	await native_system_command(app.companion_window, 0xF020) # SC_MINIMIZE
	await check_taskbar_minimize(app.companion_window, "native pet")
	app.switch_mode("typing");await create_timer(.8).timeout
	app.s4_menu.typing_menu();await frames()
	var typing_quit := button_with_text(app.companion_menu, "退出游戏")
	check(typing_quit != null, "typing menu exposes direct quit")
	var typing_minimize := button_with_text(app.companion_menu, "隐藏桌宠")
	check(typing_minimize != null, "typing menu offers taskbar minimize")
	if typing_minimize != null:
		typing_minimize.pressed.emit()
		await check_taskbar_minimize(app.companion_window, "typing")
	app.switch_mode("main");await frames()
	root.mode = Window.MODE_MAXIMIZED
	await frames()
	check(root.mode == Window.MODE_MAXIMIZED, "main window is maximized")
	check_tray(false, "Maximized main window")
	root.mode = Window.MODE_WINDOWED
	await frames()
	await check_main_scaling()
	root.size=Vector2i(1440,810);root.position=Vector2i(100,120);await frames()
	app.apply_mode();await frames()
	check(root.size==Vector2i(1440,810) and root.position==Vector2i(100,120),"refreshing the active main window preserves its size and position")
	await native_system_command(root, 0xF020) # SC_MINIMIZE
	await check_taskbar_minimize(root, "main title bar")
	check(root.size==Vector2i(1440,810) and root.position==Vector2i(100,120),"main restoration preserves custom size and position")
	app.open_settings();await frames()
	var main_slider := app.modal.find_child("main_scale_slider",true,false) as HSlider
	check(main_slider!=null and app.modal.find_children("*_scale_slider","HSlider",true,false).size()==1,"main settings show only the main size")
	main_slider.value=1.0
	await frames()
	check(root.size==Vector2i(1280,720),"main slider resizes the main window")
	app.close_modal()
	app.switch_mode("pet");await frames();sample("main_to_pet")
	check(app.companion_window.size==Vector2i(Vector2(app.desktop_view.PetLife.CANVAS) * 1.9),"mode switch restores saved pet scale")
	app.set_companion_scale("pet",999);check(app.companion_scale("pet")==16 and app.companion_window.size.y<=DisplayServer.screen_get_usable_rect(app.companion_window.current_screen).size.y,"saved preference bounded and rendered viewport fits usable monitor")
	app.set_companion_scale("garden",0);check(app.companion_scale("garden")==.75,"garden minimum bounded")
	app.set_companion_scale("pet",1.75);app.set_companion_scale("garden",1.25);app.set_companion_scale("typing",.85)
	var store=Store.new();store.folder="user://window_sizes";check(store.save(app.model.state),"new sizes save without relaxing legacy validation: "+store.error)
	var loaded=store.load_state()
	check(loaded!=null and loaded.settings.pet_scale==1.75 and loaded.settings.garden_scale==1.25
		and is_equal_approx(loaded.settings.typing_scale,.85)
		and Vector2i(loaded.settings.main_window.size[0],loaded.settings.main_window.size[1])==Vector2i(1280,720),
		"four independent sizes survive disk reload")
	check(loaded!=null and loaded.settings.get("boss_key")==[KEY_F8,5],"custom boss key survives disk reload")
	var legacy_shortcut: Dictionary=app.model.state.duplicate(true)
	legacy_shortcut.settings.boss_key=[KEY_ESCAPE,0]
	check(store.save(legacy_shortcut),"legacy Esc setting remains readable")
	var migrated=store.load_state()
	check(migrated!=null and migrated.settings.get("boss_key")==[KEY_Q,2],"saved Esc boss key migrates to Alt+Q")
	var bad=app.model.state.duplicate(true);bad.settings.pet_scale=17;check(not store.valid(bad),"oversized saved scale rejected")
	var old=app.model.state.duplicate(true);old.settings.erase("pet_scale");old.settings.erase("garden_scale");old.settings.erase("typing_scale");check(store.valid(old),"old S5 saves remain accepted")
	app.model.state=old;app.model.state.settings.pet_large=true;app.model.state.settings.desktop_scale=1.5;app.model.state.settings.window_size_revision=0;app.initialize_window_preferences()
	check(app.companion_scale("pet")==1.5 and app.companion_scale("garden")==1.5,"legacy large settings are honored")
	app.audio.stop_all();var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"native_samples":native_samples},"\t"));f.close();print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
func _initialize() -> void:call_deferred("run")
