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
func press_windows(keys: Array) -> void:
	var command := "import ctypes,sys,time; u=ctypes.windll.user32; keys=list(map(int,sys.argv[1:])); [u.keybd_event(k,0,0,0) for k in keys]; time.sleep(.12); [u.keybd_event(k,0,2,0) for k in reversed(keys)]"
	var args := PackedStringArray(["-c", command])
	for key in keys:args.append(str(key))
	check(OS.execute("python",args)==0,"Windows sends the test key chord")
	await create_timer(.18).timeout

func check_boss_key() -> void:
	for i in range(80):
		if app.boss_key.ready:break
		await create_timer(.05).timeout
	check(app.boss_key.ready,"Windows boss-key bridge started")
	if not app.boss_key.ready:return
	check(app.boss_binding()==[KEY_ESCAPE,0],"default boss key is Esc")
	await press_windows([27])
	check(app.minimized_to_tray and not native(root).get("visible",true),"global Esc hides the main window into the tray")
	check_tray(true, "Global Esc")
	await press_windows([27])
	check(not app.minimized_to_tray and native(root).get("visible",false),"global Esc restores main while Godot is unfocused")
	app.switch_mode("pet")
	app.model.camp_goals.start_activity("play_pea")
	app.resize_companion()
	var round_id: int = app.model.state.camp.activity.id
	app.open_settings()
	await frames()
	var binding := app.modal.find_child("BossKey",true,false) as Button
	binding.pressed.emit()
	var event := InputEventKey.new()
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
	await press_windows([17,16,119])
	check(not app.minimized_to_tray and app.companion_window.visible,"custom chord restores pet")
	check(app.model.state.camp.activity.get("id")==round_id,"boss key preserves the arcade round")
	app.model.camp_goals.stop_activity()
	app.switch_mode("main")

func run() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate();root.add_child(app);await frames()
	check_tray(false, "Windowed startup")
	await check_boss_key()
	check(app.tray_menu.is_valid() and NativeMenu.get_item_count(app.tray_menu)==7,"tray offers restore, modes, size, hide and quit")
	check(app.tray.icon==app.art.texture("crop_daikon"),"tray reuses approved radish icon")
	check(app.companion_scale("garden")==2 and app.companion_scale("pet")==2,"fresh startup uses the revised readable window defaults")
	var battle=app.model.state.battle.duplicate(true)
	for mode in ["garden","pet","garden","pet"]:
		app.switch_mode(mode);await frames();sample(mode)
		check_tray(false, mode)
		check(app.companion_window.visible and not app.minimized_to_tray,"only current companion mode restored "+mode)
		check(app.model.state.battle==battle,"mode switching preserves battle "+mode)
	app.set_companion_scale("pet",1.75);await frames()
	check(app.companion_window.size==Vector2i(280,336),"pet accepts intermediate size 175 percent")
	var foot=Vector2(app.companion_window.position)+app.desktop_view.foot_position()*app.desktop_view.window_factor()
	app.set_companion_scale("pet",2);await frames();var next_foot=Vector2(app.companion_window.position)+app.desktop_view.foot_position()*app.desktop_view.window_factor()
	check(foot.distance_to(next_foot)<=2,"size change keeps pet foot anchored")
	right_click_at(Vector2(80,110));await frames()
	check_quit_button("pet")
	var return_button := app.modal_actions.get_child(0) as Button
	check(app.modal_actions.get_child_count() == 3 and return_button != null and return_button.text == "回主线"
		and return_button.is_visible_in_tree(), "return to main is in the fixed pet menu footer alongside quit and close")
	var menu: Window=app.companion_menu
	check(app.companion_window.size==Vector2i(320,384),"pet stays at the chosen size while menu is open")
	check(menu.borderless and menu.always_on_top and not menu.is_embedded() and native(menu).get("visible",false),"independent borderless menu is visible above the companion in Windows")
	check(app.companion_window.unfocusable and native(app.companion_window).get("visible",false),"native pet stays visible and unfocusable")
	var handle=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,menu.get_window_id())
	var posted=OS.execute("python",["-c","import ctypes,sys;u=ctypes.windll.user32;u.PostMessageW.argtypes=[ctypes.c_void_p,ctypes.c_uint,ctypes.c_size_t,ctypes.c_ssize_t];h=int(sys.argv[1]);assert u.PostMessageW(h,0x100,0x1b,0x10001);assert u.PostMessageW(h,0x101,0x1b,0xc0010001)",str(handle)])
	await frames()
	check(posted==0 and not menu.visible,"Windows Escape closes the floating menu")
	app.open_settings();await frames();check(app.modal.find_child("garden_scale_slider",true,false)!=null and app.modal.find_child("pet_scale_slider",true,false)!=null,"settings offer independent size sliders")
	await shot("pet_size_settings");app.close_modal()
	var wheel=InputEventMouseButton.new();wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN;wheel.ctrl_pressed=true;wheel.pressed=true;wheel.position=Vector2(80,110);app.companion_window.push_input(wheel,true);await frames()
	check(is_equal_approx(app.companion_scale("pet"),1.9),"Ctrl wheel adjusts pet by ten percent")
	right_click_at(Vector2(80,110));await frames()
	return_button = app.modal_actions.get_child(0) as Button
	return_button.pressed.emit();await frames()
	check(app.model.state.mode == "main" and not menu.visible, "footer button returns to main and closes the pet menu")
	app.switch_mode("garden");app.set_companion_scale("garden",1.25);await frames()
	check(app.companion_window.size==Vector2i(600,375) and is_equal_approx(app.companion_scale("pet"),1.9),"garden and pet size preferences stay independent")
	right_click_at(Vector2(28,66));await frames()
	check_quit_button("garden")
	app.close_modal()
	await shot("garden_125")
	var area=DisplayServer.screen_get_usable_rect(app.companion_window.current_screen)
	for corner in [area.position,area.end-app.companion_window.size]:
		app.companion_window.position=corner
		app.s4_menu.garden_menu();await frames()
		var menu_bounds=Rect2i(menu.position,menu.size)
		check(area.encloses(menu_bounds),"garden popup stays within usable desktop at "+str(corner))
		check(not Rect2i(app.companion_window.position,app.companion_window.size).encloses(menu_bounds),"popup can extend beyond garden")
		check(app.companion_window.position==corner,"menu opening never moves the garden")
		app.close_modal()
	app.s4_menu.garden_menu();await frames()
	var remaining=app.model.state.camp.remaining;app.hide_desktop();await frames();sample("tray_garden")
	check(app.minimized_to_tray and not app.companion_window.visible,"minimize hides both windows and retains tray")
	check_tray(true, "Hide garden to tray")
	check(not menu.visible and not native(menu).get("visible",true),"minimize dismisses the floating menu")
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
	check_tray(false, "Main window restored by tray menu")
	root.mode = Window.MODE_MAXIMIZED
	await frames()
	check(root.mode == Window.MODE_MAXIMIZED, "main window is maximized")
	check_tray(false, "Maximized main window")
	root.mode = Window.MODE_WINDOWED
	await frames()
	root.size=Vector2i(1440,810);root.position=Vector2i(100,120);await frames()
	app.apply_mode();await frames()
	check(root.size==Vector2i(1440,810) and root.position==Vector2i(100,120),"refreshing the active main window preserves its size and position")
	root.mode=Window.MODE_MINIMIZED;await frames();check(app.minimized_to_tray and not app.root.visible,"main title-bar minimize reaches tray")
	check_tray(true, "Minimized main window")
	app.restore_from_tray();await frames();check(root.size==Vector2i(1440,810) and root.position==Vector2i(100,120),"main restoration preserves custom size and position")
	check_tray(false, "Restored main window")
	app.switch_mode("pet");await frames();sample("main_to_pet")
	check(app.companion_window.size==Vector2i(304,364),"mode switch restores saved pet scale")
	app.set_companion_scale("pet",999);check(app.companion_scale("pet")==3,"pet maximum bounded")
	app.set_companion_scale("garden",0);check(app.companion_scale("garden")==.75,"garden minimum bounded")
	app.set_companion_scale("pet",1.75);app.set_companion_scale("garden",1.25)
	var store=Store.new();store.folder="user://window_sizes";check(store.save(app.model.state),"new sizes save without relaxing legacy validation: "+store.error)
	var loaded=store.load_state();check(loaded!=null and loaded.settings.pet_scale==1.75 and loaded.settings.garden_scale==1.25,"independent sizes survive disk reload")
	check(loaded!=null and loaded.settings.get("boss_key")==[KEY_F8,5],"custom boss key survives disk reload")
	var bad=app.model.state.duplicate(true);bad.settings.pet_scale=4;check(not store.valid(bad),"oversized saved scale rejected")
	var old=app.model.state.duplicate(true);old.settings.erase("pet_scale");old.settings.erase("garden_scale");check(store.valid(old),"old S5 saves remain accepted")
	app.model.state=old;app.model.state.settings.pet_large=true;app.model.state.settings.desktop_scale=1.5
	check(app.companion_scale("pet")==1.5 and app.companion_scale("garden")==1.5,"legacy large settings are honored")
	app.audio.stop_all();var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"native_samples":native_samples},"\t"));f.close();print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
func _initialize() -> void:call_deferred("run")
