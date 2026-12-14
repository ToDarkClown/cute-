extends SceneTree
# Observe the genuine AppScene drop before touching the obsolete regression.
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--test-user") or DisplayServer.get_name()=="headless" or not "S6-X03-" in ProjectSettings.globalize_path("user://") or not OS.get_environment("S6_PRIVATE_DESKTOP").begins_with("S6_X03_"):
		quit(2)
		return
	var app:Node = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	root.add_child(app)
	while app.startup_restoring:
		await process_frame
	app.switch_mode("pet",Vector2i(380,240))
	var win:Window=app.companion_window
	var v=app.desktop_view
	for i in 5:
		await process_frame
	var probe:Dictionary={"before":win.position,"before_legacy":app.model.state.settings.companion_window.duplicate(true)}
	var down:=InputEventMouseButton.new()
	down.position=v.foot_position()-Vector2(0,32)
	down.button_index=MOUSE_BUTTON_LEFT
	down.pressed=true
	win.push_input(down,true)
	probe.pressed=v.pressed
	probe.size=win.size
	probe.region=app.desk_furniture.area
	v.down=Vector2i(430,320)
	v.last_pointer=v.down
	v.move_character(v.down+Vector2i(25,20))
	var motion:=InputEventMouseMotion.new()
	motion.position=Vector2(105,130)
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	probe.held=win.position
	probe.dragging=v.dragging
	down.pressed=false
	v.release_character()
	probe.release=win.position
	for i in 55:
		await process_frame
		app.poll_save()
		if app.save_thread==null and app.pending_save.is_empty():break
	var saved=JSON.parse_string(FileAccess.get_file_as_string(app.store.folder+"/save.json"))
	probe.after=win.position
	probe.home=app.pet_home()
	probe.runtime=app.model.state.settings.pet_window.position
	probe.saved=saved.settings.pet_window.position
	probe.after_legacy=saved.settings.companion_window
	probe.frame_cap=Engine.max_fps
	probe.active_hooks=not app.boss_key.runner.is_empty() or app.typing_input.worker!=null
	var valid:bool=probe.dragging and probe.before+Vector2i(25,20)==win.position and probe.runtime==[win.position.x,win.position.y] and app.DeskSpace.read_point(probe.saved,Vector2i(-1,-1))==win.position and not probe.active_hooks and probe.before_legacy==probe.after_legacy
	probe.failures=[] if valid else ["inspect probe"]
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify(probe,"\t"))
	f.close()
	print(probe)
	app.poll_arcade_covers(true)
	app.audio.stop_all()
	app.queue_free()
	for i in 4:await process_frame
	quit(0 if valid else 1)
