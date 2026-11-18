extends SceneTree
var app: Node
var assertions=0
var failures=[]
func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func frames() -> void:
	await process_frame;await process_frame;await process_frame
func native_visible() -> bool:
	if OS.get_name()!="Windows":return app.companion_window.visible
	var handle=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,app.companion_window.get_window_id())
	var result=[]
	var status=OS.execute("python",["-c","import ctypes,sys;u=ctypes.windll.user32;u.IsWindowVisible.argtypes=[ctypes.c_void_p];print(int(bool(u.IsWindowVisible(int(sys.argv[1])))))",str(handle)],result)
	return status==0 and not result.is_empty() and result[0].strip_edges()=="1"
func run() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate();app.store.folder="user://pet_regression";root.add_child(app)
	app.switch_mode("pet");app.companion_window.position=Vector2i(600,400);await frames()
	check(native_visible(),"Windows HWND visible at pet startup")
	var view=app.desktop_view;var win=app.companion_window
	var region=view.input_polygon()
	for clip in app.model.s5.life_clips:
		app.model.camp_goals.animate(clip.name);view.refresh()
		for i in range(view.sprite.sprite_frames.get_frame_count(clip.name)):
			view.sprite.frame=i
			check(view.input_polygon()==region,"stable native mouse region "+clip.name+"/"+str(i))
	app.model.camp_goals.animate("idle");view.refresh()
	var original=win.position
	var down=InputEventMouseButton.new();down.position=Vector2(80,110);down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;win.push_input(down,true)
	var motion=InputEventMouseMotion.new();motion.position=Vector2(105,130);motion.relative=Vector2(25,20);motion.screen_relative=Vector2(25,20);motion.button_mask=MOUSE_BUTTON_MASK_LEFT;win.push_input(motion,true)
	var up=InputEventMouseButton.new();up.position=motion.position;up.button_index=MOUSE_BUTTON_LEFT;up.pressed=false;win.push_input(up,true)
	check(win.position==original+Vector2i(25,20),"drag motion and release within one frame moves the native window")
	check(not view.pressed and not view.dragging,"release clears capture after fast drag")
	for i in range(5):
		var right=InputEventMouseButton.new();right.position=Vector2(80,110) if not app.companion_menu.visible else app.desktop_view.foot_position()-Vector2(0,48);right.button_index=MOUSE_BUTTON_RIGHT;right.pressed=true;win.push_input(right,true)
		await frames();check(app.companion_menu.visible==bool((i+1)%2),"right click toggles native context without resizing during input "+str(i))
		check(native_visible(),"Windows HWND still visible after context toggle "+str(i))
	app.close_modal()
	app.s4_menu.companions();await frames();check(native_visible(),"Windows HWND visible after enabling modal keyboard focus")
	app.close_modal();await frames();check(native_visible(),"Windows HWND visible after returning to no-focus mode")
	var seen={};var max_gap=0.0;var last=Time.get_ticks_msec()
	for i in range(100):
		await create_timer(.1).timeout
		var now=Time.get_ticks_msec();max_gap=maxf(max_gap,(now-last)/1000.0);last=now
		seen[str(view.sprite.animation)+str(view.sprite.frame)]=true
	check(seen.has("idle0") and seen.has("idle2") and seen.size()<=3,"quiet pet stays neutral and briefly blinks during sustained unfocused mode")
	check(max_gap<2,"native window updates do not stall the process loop")
	check(win.mouse_passthrough_polygon==view.input_polygon(),"OS input region remains aligned after resize and animation")
	app.audio.stop_all();var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"observed_animation_frames":seen.size(),"max_gap_seconds":max_gap},"\t"));f.close();print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
func _initialize() -> void:call_deferred("run")
