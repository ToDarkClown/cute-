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
func check_quit_button(mode_name: String) -> void:
	var button := app.companion_menu.find_child("QuitGameButton", true, false) as Button
	check(app.companion_menu.visible and button != null and button.is_visible_in_tree() and button.text == "退出游戏" and button.pressed.is_connected(app.quit_game), mode_name+" right-click menu exposes save and quit")
func native(window: Window) -> Dictionary:
	if window.get_window_id()==DisplayServer.INVALID_WINDOW_ID:return {"visible":false,"iconic":false}
	var handle=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,window.get_window_id());var output=[]
	OS.execute("python",["-c","import ctypes,json,sys;u=ctypes.windll.user32;u.IsWindowVisible.argtypes=[ctypes.c_void_p];u.IsIconic.argtypes=[ctypes.c_void_p];h=int(sys.argv[1]);print(json.dumps(dict(visible=bool(u.IsWindowVisible(h)),iconic=bool(u.IsIconic(h)))))",str(handle)],output)
	return JSON.parse_string(output[0]) if not output.is_empty() else {}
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
func check_main_scaling() -> void:
	app.notify("窗口缩放")
	for extent in [Vector2i(960,540),Vector2i(1440,720),Vector2i(960,720)]:
		root.size=extent
		await frames()
		var layout: Control=app.root
		var viewport_size := root.get_visible_rect().size
		var scale := root.get_stretch_transform().get_scale()
		var expected_scale := minf(extent.x/1280.0,extent.y/720.0)
		check(root.size==extent,"%s main window accepts resize" % str(extent))
		check(scale.distance_to(Vector2.ONE*expected_scale)<.002,"%s main canvas scales equally on both axes" % str(extent))
		check(layout.size==Vector2(1280,720) and layout.get_rect().get_center().distance_to(viewport_size*.5)<1,
			"%s main layout remains centered" % str(extent))
		check(app.notice_layer.offset==layout.position,"%s notice follows the main layout" % str(extent))
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.get_size()==extent and image.get_pixel(1,1).r>.5 and image.get_pixel(image.get_width()-2,image.get_height()-2).r>.5,
			"%s rendered canvas covers the window edges" % str(extent))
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
	check(app.tray_menu.is_valid() and NativeMenu.get_item_count(app.tray_menu)==8,"tray offers restore, four modes, size, hide and quit")
	check(app.tray.icon==app.art.texture("crop_daikon"),"tray reuses approved radish icon")
	check(app.companion_scale("garden")==2 and app.companion_scale("pet")==2,"fresh startup uses the revised readable window defaults")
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
	check_quit_button("pet")
	check(app.modal.find_child("pet_scale_slider",true,false)!=null,"pet menu directly shows its size slider")
	var footer_labels: Array[String] = []
	for action in app.modal_actions.get_children():
		if action is Button and action.is_visible_in_tree():
			footer_labels.append(action.text)
	check(footer_labels == ["回主线", "回小院", "退出游戏"], "pet menu footer ends with quit and omits close")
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
	var return_button := app.modal_actions.get_child(0) as Button
	return_button.pressed.emit();await frames()
	check(app.model.state.mode == "main" and not menu.visible, "footer button returns to main and closes the pet menu")
	app.switch_mode("pet");await frames()
	right_click_at(Vector2(80,110));await frames()
	var garden_button := app.modal_actions.get_child(1) as Button
	garden_button.pressed.emit();await frames()
	check(app.model.state.mode == "garden" and not menu.visible, "footer button returns to the garden and closes the pet menu")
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
	var manage_back := app.manage_window.find_child("ManageBack",true,false) as Button
	check(manage_back != null and manage_back.text == "返回小院", "centre footer ends with return to the garden")
	manage_back.pressed.emit();await frames()
	check(not app.manage_open() and app.model.state.mode == "garden", "returning from the centre keeps the garden mode")
	app.s4_menu.garden_menu();await frames()
	var main_mode_button := button_with_text(app.manage_window, "塔防主线") as Button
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
	var remaining=app.model.state.camp.remaining;app.hide_desktop();await frames();sample("tray_garden")
	check(app.minimized_to_tray and not app.companion_window.visible,"minimize hides both windows and retains tray")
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
	app.switch_mode("pet");await frames();app.companion_window.mode=Window.MODE_MINIMIZED;await frames()
	check(app.minimized_to_tray and not app.companion_window.visible,"native companion minimize reaches tray")
	check_tray(true, "Minimized pet")
	app.tray_action("main");await frames();check(app.root.visible and root.mode==Window.MODE_WINDOWED and not app.companion_window.visible,"tray main action restores only main battle")
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "Restoring through the tray menu unmutes audio")
	check_tray(false, "Main window restored by tray menu")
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
	root.mode=Window.MODE_MINIMIZED;await frames();check(app.minimized_to_tray and not app.root.visible,"main title-bar minimize reaches tray")
	check_tray(true, "Minimized main window")
	app.restore_from_tray();await frames();check(root.size==Vector2i(1440,810) and root.position==Vector2i(100,120),"main restoration preserves custom size and position")
	check_tray(false, "Restored main window")
	app.open_settings();await frames()
	var main_slider := app.modal.find_child("main_scale_slider",true,false) as HSlider
	check(main_slider!=null and app.modal.find_children("*_scale_slider","HSlider",true,false).size()==1,"main settings show only the main size")
	main_slider.value=1.0
	await frames()
	check(root.size==Vector2i(1280,720),"main slider resizes the main window")
	app.close_modal()
	app.switch_mode("pet");await frames();sample("main_to_pet")
	check(app.companion_window.size==Vector2i(Vector2(app.desktop_view.PetLife.CANVAS) * 1.9),"mode switch restores saved pet scale")
	app.set_companion_scale("pet",999);check(app.companion_scale("pet")==3,"pet maximum bounded")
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
	var bad=app.model.state.duplicate(true);bad.settings.pet_scale=4;check(not store.valid(bad),"oversized saved scale rejected")
	var old=app.model.state.duplicate(true);old.settings.erase("pet_scale");old.settings.erase("garden_scale");old.settings.erase("typing_scale");check(store.valid(old),"old S5 saves remain accepted")
	app.model.state=old;app.model.state.settings.pet_large=true;app.model.state.settings.desktop_scale=1.5
	check(app.companion_scale("pet")==1.5 and app.companion_scale("garden")==1.5,"legacy large settings are honored")
	app.audio.stop_all();var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"native_samples":native_samples},"\t"));f.close();print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
func _initialize() -> void:call_deferred("run")
