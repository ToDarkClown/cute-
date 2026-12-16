extends SceneTree
class LocalKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
var app: Node
var assertions=0
var failures=[]
func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func frames() -> void:
	await process_frame;await process_frame;await process_frame
func click(win: Window, p: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var move=InputEventMouseMotion.new();move.position=p;win.push_input(move,true)
	var down=InputEventMouseButton.new();down.position=p;down.button_index=button;down.pressed=true;win.push_input(down,true)
	var up=InputEventMouseButton.new();up.position=p;up.button_index=button;up.pressed=false;win.push_input(up,true)
	await frames()
func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var window=app.companion_menu if app.companion_menu.visible else app.current_window()
	window.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/s5_feedback_"+name+".png")
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var args=OS.get_cmdline_user_args();app=load("res://scenes/garden_guard/app.tscn").instantiate()
	if "--test-user" not in args:
		quit(2)
		return
	app.boss_key=LocalKeys.new()
	var fixture=args[0].get_base_dir()+"/s5_feedback_fixture.json"
	if FileAccess.file_exists(fixture):app.model.state=app.model.migrate(JSON.parse_string(FileAccess.get_file_as_string(fixture)))
	app.store.folder="user://feedback_isolated";root.add_child(app);await frames()
	if app.model.state.mode=="pet":
		check(app.desktop_view.buttons.is_empty(),"saved pet mode starts without garden layout")
		check(Rect2(Vector2.ZERO,Vector2(app.desktop_view.PetLife.CANVAS)).has_point(app.desktop_view.sprite.global_position),"saved selected NPC remains inside pet viewport")
		await shot("startup")
	app.switch_mode("garden");await frames()
	for clip in ["pet_start","pet_end","eat","land","sleep_start","wake","celebrate"]:
		app.model.camp_goals.animate(clip,"sleep_loop" if clip=="sleep_start" else "idle")
		var spec: Dictionary=app.model.s5.life_clips.filter(func(entry):return entry.name==clip)[0]
		for i in range(ceili(float(spec.frames)/spec.fps/.7/.05)+1):app.model.camp_tick(.05,true)
		check(app.model.state.camp.life_clip==("sleep_loop" if clip=="sleep_start" else "idle"),"real-time transition completes "+clip)
	app.model.camp_goals.animate("idle")
	app.switch_mode("garden");await frames()
	await click(app.companion_window,app.desktop_view.garden_menu_button.get_global_rect().get_center())
	check(app.manage_open() and app.manage_center.page_id=="overview","garden category menu opens through input pipeline")
	app.close_manage_center();app.switch_mode("pet");await frames()
	check(app.desktop_view.sprite.is_visible_in_tree(),"selected NPC visible in pet viewport")
	check(app.desktop_view.sprite.sprite_frames==app.art.life_frames(app.model.state.camp.selected_companion_id),"pet uses actual selected companion")
	check(app.desktop_view.buttons.is_empty(),"closed pet has no garden controls or persistent toolbar")
	await shot("pet")
	await click(app.companion_window,Vector2(80,110),MOUSE_BUTTON_RIGHT)
	check(app.companion_menu.visible,"right click opens context actions")
	await shot("context")
	for actor in app.model.state.profile.unlocked:
		app.model.camp_goals.animate("idle");app.model.camp_goals.select_actor(actor);app.desktop_view.layout_key="";app.desktop_view.refresh()
		check(app.desktop_view.sprite.sprite_frames==app.art.life_frames(actor),"right actor resource "+actor)
	app.close_modal()
	var pet: Node2D = app.desktop_view.pet_life
	var chosen := {}
	pet.set_mode("free")
	pet.set_activity("lively")
	pet.rng.seed=531
	for index in range(12):
		pet.idle(0)
		pet.cooldowns.clear()
		for kind in pet.scheduled: pet.scheduled[kind]=0
		pet.choose()
		chosen[pet.state] = true
	check(chosen.size() > 1, "weighted autonomy yields more than one activity")
	for mode in ["garden","pet","main","garden","main"]:
		app.switch_mode(mode);await frames();check(app.current_window().size.x>0,"mode remains responsive "+mode)
	app.switch_mode("garden");app.s4_menu.camp_menu();await frames();check(app.manage_open() and app.manage_center.page_id=="wishes","management opens with actual saves")
	app.close_manage_center();app.s4_menu.cooking();await frames();check(app.modal_open,"cooking opens with actual saves");app.close_modal()
	app.switch_mode("main");app.open_settings();await frames();check(app.modal_open,"main settings responsive");app.close_modal();app.show_codex();await frames();check(app.modal_open,"main codex responsive");app.close_modal()
	app.model.state.settings.tutorial=false;app.new_mission(false,"L01");app.model.farm(0);app.model.place("bigmouth",0);app.model.place("bigmouth",1);app.model.place("healer",2);app.commit();await frames()
	await click(root,Vector2(1120,665));check(app.model.state.battle.phase=="battle","main start button starts actual combat")
	await click(root,Vector2(1120,665));check(app.paused,"main pause button works")
	var speed=app.speed;await click(root,app.main_view.speed_button.get_global_rect().get_center());check(app.speed!=speed,"main speed button works")
	var ticks=0
	while app.model.state.battle.phase=="battle" and ticks<5000:app.model.tick();ticks+=1
	check(ticks<5000 and app.model.state.battle.phase=="reward","actual wave reaches reward")
	app.show_reward()
	# The reward anti-double-click guard uses wall time. A long synchronous
	# model trajectory can inflate the next frame's game-time delta.
	while Time.get_ticks_msec()<app.reward_ready_at+10:await process_frame
	var source=app.model.state.battle.reward_queue[0].source;var key=InputEventKey.new();key.keycode=KEY_1;key.pressed=true;root.push_input(key,true);await frames()
	check(app.model.state.battle.reward_queue.is_empty() or app.model.state.battle.reward_queue[0].source!=source,"main keyboard chooses saved reward exactly once")
	check(app.flush_save() and app.store.save(app.model.state),"real schema5 save after interactions "+app.store.error)
	var loaded: Variant=app.store.load_state()
	check(loaded is Dictionary and loaded.battle.id==app.model.state.battle.id and loaded.profile.coins==app.model.state.profile.coins,"saved battle and funds round trip")
	app.audio.stop_all();var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify({"assertions":assertions,"failures":failures},"\t"));f.close();print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
