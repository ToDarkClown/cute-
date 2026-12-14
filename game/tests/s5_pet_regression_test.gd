extends SceneTree
# Windows-only integration. Never bind the global shortcut or typing worker.
# With a private non-input desktop there is no reliable absolute system cursor:
# supply that sample at the edge; keep the real Window -> input -> drag chain.
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false
class PrivateView extends "res://scripts/garden_guard/s5_companion_view.gd":
	var sample := Vector2i(580,420)
	var use_sample := false
	func move_character(mouse: Vector2i) -> void:
		super.move_character(sample if use_sample else mouse)

var app: Node
var private_run := false
var drop_evidence := {}

func install_sample(node: Node) -> void:
	if node == app.desktop_view:
		node.set_script(PrivateView)

func settled() -> Dictionary:
	for i in 250:
		app.poll_save()
		if app.save_thread == null and app.pending_save.is_empty():
			break
		await create_timer(.01).timeout
	check(not app.save_failure and app.save_thread == null and app.pending_save.is_empty(), "window save settled")
	var path: String = app.store.folder + "/save.json"
	if not FileAccess.file_exists(path):
		check(false, "missing isolated save")
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data.settings if data is Dictionary and data.has("settings") else {}

func recorded(settings: Dictionary, mode: String) -> Vector2i:
	return app.DeskSpace.read_point(settings.get(mode + "_window",{}).get("position"),Vector2i(-1000000,-1000000))

func finish(report: Dictionary) -> void:
	app.audio.stop_all()
	app.poll_arcade_covers(true)
	app.queue_free()
	for i in 5:
		await process_frame
	check(not is_instance_valid(app), "AppScene disposed")
	report.assertions = assertions
	report.failures = failures
	report.drop = drop_evidence
	report.pointer_source = "private_absolute_sample" if private_run else "display"
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "\t"))
	f.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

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
	var args := OS.get_cmdline_user_args()
	if not args.has("--test-user") or DisplayServer.get_name()=="headless":
		printerr("s5_pet_regression_test needs --test-user and a native HWND. Use the isolated X03 launcher.")
		quit(2)
		return
	private_run = OS.get_environment("S6_PRIVATE_DESKTOP").begins_with("S6_X03_") and "S6-X03-" in ProjectSettings.globalize_path("user://")
	app=load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	if private_run:node_added.connect(install_sample)
	root.add_child(app)
	if private_run:node_added.disconnect(install_sample)
	while app.startup_restoring: await process_frame
	check(app.store.folder=="user://test_garden_guard_s5" and not app.store.blocked and app.boss_key.runner.is_empty() and app.typing_input.worker==null, "isolated profile and no global listeners")
	if private_run and args[1]=="reboot":
		await frames()
		var xy := OS.get_environment("S6_DROP").split(",")
		var at := Vector2i(int(xy[0]),int(xy[1]))
		var live: Window = app.companion_window
		check(app.model.state.mode=="pet" and native_visible() and live.position==at, "cross-process restart restores the actual dropped HWND position")
		check(recorded(app.model.state.settings,"pet")==at and app.pet_home().is_equal_approx(app.desktop_foot()), "restored home and position agree")
		check(recorded(app.model.state.settings,"typing")==Vector2i(240,210), "independent typing record after restart")
		drop_evidence={"restored":live.position,"typing":recorded(app.model.state.settings,"typing")}
		await finish({"stage":"reboot"})
		return
	if private_run:
		app.switch_mode("typing",Vector2i(240,210))
		await frames()
		check(app.typing_mode() and app.companion_window.position==Vector2i(240,210) and app.typing_input.worker==null, "independent typing placement with input disabled")
	app.switch_mode("pet")
	var legacy: Dictionary = app.model.state.settings.companion_window.duplicate(true)
	var win: Window = app.companion_window
	var area := DisplayServer.screen_get_usable_rect(win.current_screen)
	win.position = area.position + (area.size - win.size) / 2
	await frames()
	check(native_visible(),"Windows HWND visible at pet startup")
	var view=app.desktop_view
	if private_run:
		check(view is PrivateView,"private pointer adapter bound to actual companion")
		if not view is PrivateView:
			await finish({})
			return
	var region=view.input_polygon()
	for clip in app.model.s5.life_clips:
		app.model.camp_goals.animate(clip.name);view.refresh()
		for i in range(view.sprite.sprite_frames.get_frame_count(clip.name)):
			view.sprite.frame=i
			check(view.input_polygon()==region,"stable native mouse region "+clip.name+"/"+str(i))
	app.model.camp_goals.animate("idle");view.refresh()
	var original=win.position
	var down=InputEventMouseButton.new();down.position=view.foot_position() - Vector2(0,32);down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;win.push_input(down,true)
	if private_run:
		view.down=view.sample
		view.last_pointer=view.sample
		view.use_sample=true
	# The window itself can generate relative motion events. Only screen cursor displacement counts.
	var motion=InputEventMouseMotion.new();motion.position=Vector2(105,130);motion.relative=Vector2(90,-80);motion.screen_relative=motion.relative;motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	win.push_input(motion,true)
	check(win.position==original and not view.dragging,"relative mouse event alone cannot move the window")
	var offset := Vector2i(25,20)
	if private_run:view.sample=view.down+offset
	else:view.down=DisplayServer.mouse_get_position()-offset
	win.push_input(motion,true)
	await frames()
	var latest_target: Vector2i = original + view.last_pointer - view.down
	check((win.position - latest_target).length() <= 2 and view.dragging,"window tracks the latest screen pointer sample across frames")
	check(native_visible() and win.mouse_passthrough_polygon==region,"moving keeps the HWND visible and its input region intact")
	if private_run:view.sample+=Vector2i(12,-6)
	else:view.down=DisplayServer.mouse_get_position()-offset
	win.push_input(motion,true)
	var up=InputEventMouseButton.new();up.position=motion.position;up.button_index=MOUSE_BUTTON_LEFT;up.pressed=false;win.push_input(up,true)
	var release_target: Vector2i = original + view.last_pointer - view.down
	check((win.position - release_target).length() <= 2,"release preserves the position sampled at drop")
	check(not view.pressed and not view.dragging,"release clears capture after fast drag")
	if private_run:
		view.use_sample=false
		check(win.position==original+offset+Vector2i(12,-6), "last screen sample wins over held-frame sample")
	var dropped:=win.position
	check(app.model.state.settings.get("pet_window",{}).get("position")==[dropped.x,dropped.y],"drop records the final window position")
	check(app.pet_home().is_equal_approx(app.desktop_foot()) and app.model.state.settings.companion_window==legacy,"home changed but not the legacy garden record")
	var disk:=await settled()
	check(recorded(disk,"pet")==dropped,"drop persisted to isolated disk")
	if private_run:check(recorded(disk,"typing")==Vector2i(240,210),"drop does not move typing desk")
	drop_evidence={"start":original,"held":latest_target,"release":win.position,"disk":recorded(disk,"pet")}
	app.model.camp_goals.animate("idle")
	view.refresh()
	var pet: Node2D = view.pet_life
	var start: Vector2 = view.foot_position()
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.position = start - Vector2(0, 35)
	tap.pressed = true
	win.push_input(tap, true)
	if private_run:
		view.down=view.sample
		view.last_pointer=view.sample
		view.use_sample=true
	tap.pressed = false
	win.push_input(tap, true)
	check(pet.state == "surprise" and not view.pet_started and not view.dragging, "a body tap uses only the poke response")
	var original_bond: int = pet.record.bond
	tap.position = start + Vector2(0, pet.config.head)
	tap.pressed = true
	win.push_input(tap, true)
	if private_run:
		view.down=view.sample
		view.last_pointer=view.sample
		view.use_sample=false
	view.held_for = .21
	var base: Vector2i = view.down
	var stroke_step := roundi(9 * view.window_factor())
	view.move_character(base + Vector2i(stroke_step, 0))
	view.move_character(base)
	check(view.pet_started and not view.dragging and pet.record.bond == original_bond + 2, "small reversing head movement registers a single stroke")
	view.move_character(base + Vector2i(100, 40))
	check(not view.dragging, "an accepted stroke cannot turn into a drag")
	tap.pressed = false
	if private_run:view.use_sample=true
	win.push_input(tap, true)
	if private_run:
		view.use_sample=false
		check(win.position==dropped and app.pet_home().is_equal_approx(app.desktop_foot()),"tap and stroke cannot move home")
	check(not view.pressed and not app.model.state.camp.pet_held, "stroke clears its held state on release")
	for i in range(5):
		var right=InputEventMouseButton.new();right.position=Vector2(80,110) if not app.companion_menu.visible else app.desktop_view.foot_position()-Vector2(0,48);right.button_index=MOUSE_BUTTON_RIGHT;right.pressed=true;win.push_input(right,true)
		await frames();check(app.companion_menu.visible==bool((i+1)%2),"right click toggles native context without resizing during input "+str(i))
		check(native_visible(),"Windows HWND still visible after context toggle "+str(i))
	app.close_modal()
	app.s4_menu.companions();await frames();check(native_visible(),"Windows HWND visible after enabling modal keyboard focus")
	app.close_modal();await frames();check(native_visible(),"Windows HWND visible after returning to no-focus mode")
	view.pet_life.set_mode("quiet")
	# User-initiated touch feedback can finish after switching activity preferences.
	await create_timer(1.4).timeout
	var quiet_origin: Vector2 = view.foot_position()
	var seen={};var max_gap=0.0;var last=Time.get_ticks_msec()
	for i in range(100):
		await create_timer(.1).timeout
		var now=Time.get_ticks_msec();max_gap=maxf(max_gap,(now-last)/1000.0);last=now
		seen[str(view.sprite.animation)+str(view.sprite.frame)]=true
	check(seen.has("idle0") and seen.keys().all(func(clip):return clip in ["idle0", "idle2"]) and view.foot_position() == quiet_origin,"quiet pet stays on audited idle frames without roaming")
	check(max_gap<2,"native window updates do not stall the process loop")
	check(win.mouse_passthrough_polygon==view.input_polygon(),"OS input region remains aligned after resize and animation")
	for actor in ["bigmouth", "bell"]:
		if actor not in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(actor)
		check(app.model.camp_goals.select_actor(actor), "select directional pet " + actor)
		win.position.x = area.position.x
		await create_timer(0.25).timeout
		check(view.sprite.flip_h and is_equal_approx(view.sprite.scale.x, view.sprite.scale.y),"left-side pet turns right " + actor)
		win.position.x = area.end.x - win.size.x
		await create_timer(0.25).timeout
		check(not view.sprite.flip_h and is_equal_approx(view.sprite.scale.x, view.sprite.scale.y),"right-side pet turns left " + actor)
	app.model.state.settings.reduced_motion = true
	win.position.x = area.position.x
	view.update_pet_facing(0.0)
	check(view.sprite.flip_h and is_equal_approx(view.sprite.scale.x, view.sprite.scale.y),"reduced motion changes facing immediately")
	var timings: Array[float] = []
	var start_us := Time.get_ticks_usec()
	var last_us := start_us
	while Time.get_ticks_usec() - start_us < 2_000_000:
		await process_frame
		var now_us := Time.get_ticks_usec()
		timings.append(float(now_us - last_us) / 1000.0)
		last_us = now_us
	timings.sort()
	var sample_fps := timings.size() * 1_000_000.0 / (last_us - start_us)
	check(sample_fps >= 30.0, "native pet has at least 30 process frames per second on this machine")
	drop_evidence.fps_cap=Engine.max_fps
	if private_run:
		app.model.state.settings.reduced_motion=false
		app.model.state.settings.pet_range="nearby"
		win.position=dropped
		app.model.camp_goals.select_actor("claude")
		view.refresh()
		pet=view.pet_life
		pet.set_mode("free")
		pet.interrupt()
		var goal:Vector2=app.desktop_foot()+Vector2(92,0)
		drop_evidence.pre_walk_home=app.pet_position_for(app.pet_home())
		drop_evidence.walk_reachable=app.pet_can_reach(goal)
		pet.start_desk_walk(goal)
		check(pet.state=="desk_travel","actual temporary outing begins")
		for i in 160:
			pet.advance(.025,false,false)
			if abs(win.position.x-dropped.x)>=42:break
		check(abs(win.position.x-dropped.x)>=40 and pet.state=="desk_travel","actual HWND away from home during outing")
		drop_evidence.walk=win.position
		app.commit("","",false)
		var walked:=await settled()
		check(recorded(walked,"pet")==dropped and recorded(walked,"typing")==Vector2i(240,210), "temporary stop does not overwrite either saved position")
		check(app.DeskSpace.read_point(walked.pet_window.margins,Vector2i(-1,-1))==area.end-dropped-win.size, "margins refer to home, not temporary stop")
		check(app.pet_position_for(app.pet_home())==dropped and walked.companion_window==legacy,"home anchor and legacy geometry unchanged")
		drop_evidence.after_walk=recorded(walked,"pet")
		drop_evidence.typing=recorded(walked,"typing")
	var report := {"assertions":assertions, "failures":failures, "observed_animation_frames":seen.size(), "observed_poses":seen.keys(), "max_gap_seconds":max_gap, "sample_fps":sample_fps, "p95_frame_ms":timings[int(timings.size() * .95)]}
	await finish(report)
func _initialize() -> void:call_deferred("run")
