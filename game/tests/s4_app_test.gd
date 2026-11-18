extends SceneTree
var assertions=0
var failures=[]
var app: Node
var screenshot_dir=""
func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func _initialize() -> void:call_deferred("run")
func capture(name: String) -> void:
	await process_frame;await process_frame
	if not screenshot_dir.is_empty():root.get_texture().get_image().save_png(screenshot_dir+"/"+name+".png")
func run() -> void:
	var args=OS.get_cmdline_user_args();screenshot_dir=args[0].get_base_dir().get_base_dir().get_base_dir()+"/design/garden-guard/validation/s4_screenshots"
	DirAccess.make_dir_recursive_absolute(screenshot_dir)
	app=load("res://scenes/garden_guard/app.tscn").instantiate();root.add_child(app);app.set_process(false);app.preview=true
	await process_frame;root.visible=true
	app.model.state=app.model.fresh()
	for l in app.model.data.levels:app.model.state.profile.cleared.append(l.id);app.model.unlock_clear(l.id)
	for size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(1280,800)]:
		for large in [false,true]:
			app.main_size=size;app.model.state.settings.large_text=large;app.new_mission(false,"L07");await process_frame
			check(root.size==size,"native viewport "+str(size));check(app.main_view.cards.size()==6,"all guardian cards")
			await capture("main_%dx%d_%s" % [size.x,size.y,str(large)])
			for menu in [app.s4_menu.talents,app.s4_menu.presets,app.s4_menu.reports,app.s4_menu.encounter]:
				menu.call();await process_frame;check(app.modal_open,"S4 menu opens");app.close_modal()
	for i in range(4):app.cycle_speed();check(app.model.state.settings.main_speed_index==(i+1)%4,"single speed cycle "+str(i))
	app.model.farm(0);app.model.place("longneck",2);app.model.place("bell",3);app.model.start_wave()
	for i in range(180):app.model.tick()
	app.paused=true;app.main_view.sync_actors();await capture("battle_new_hud")
	var before=JSON.stringify(app.model.state.battle,"",true,true)
	app.switch_mode("desktop");app.close_modal();check(app.paused,"desktop pauses main");app.model.camp_farm("leafy");app._process(.2)
	check(before==JSON.stringify(app.model.state.battle,"",true,true),"camp walltime cannot advance main")
	var remaining=app.model.state.camp.remaining;root.mode=Window.MODE_MINIMIZED;app._process(.5);check(app.model.state.camp.remaining==remaining,"minimize pauses camp")
	root.mode=Window.MODE_WINDOWED;app._process(3);check(app.model.state.camp.remaining==remaining,"suspend no catch up")
	for scale in [1.0,1.5]:
		for large in [false,true]:
			app.model.state.settings.desktop_scale=scale;app.model.state.settings.large_text=large;app.refresh_text_size();app.apply_mode();await process_frame
			check(root.size==Vector2i(480*scale,300*scale),"desktop native scale")
			await capture("camp_%s_%s" % [str(scale),str(large)])
			for tab in ["心愿","材料","相册","布置","访客","照料"]:
				app.s4_menu.camp_tab=tab;app.s4_menu.camp_menu();await process_frame
				check(app.modal_open,"camp tab "+tab);await capture("camp_tab_%s_%s_%s" % [tab,str(scale),str(large)]);app.close_modal()
	app.switch_mode("main");check(app.paused,"return requires explicit resume");check(before==JSON.stringify(app.model.state.battle,"",true,true),"exact frame retained across windows")
	app.close_modal();app.new_mission(false,"L03");app.model.farm(0);app.model.place("longneck",0);app.model.start_wave();app.model.state.battle.spawn_cursor=app.model.wave_queue().size();app.model.state.battle.enemies=[];app.model.finish_wave();app.show_reward();await capture("form_selection");check(app.modal_open,"form reward real menu")
	app.close_modal();app.s4_menu.talents();await capture("talents")
	app.close_modal();app.main_view.refresh();check(not app.main_view.start.disabled and app.main_view.start.text=="领取改良","dismissed reward remains accessible")
	app.start_or_resume();check(app.modal_open,"reward can reopen without reroll")
	app.audio.stop_all();await create_timer(.3).timeout
	var report={"assertions":assertions,"failures":failures,"scope":"Real native Godot Window and controller; programmatic dispatch, separate mouse QA required"}
	var file=FileAccess.open(args[0],FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close();print(JSON.stringify(report));app.free();quit(0 if failures.is_empty() else 1)
