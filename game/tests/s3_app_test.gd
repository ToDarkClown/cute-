extends SceneTree
var assertions=0
var failures: Array=[]
func check(value: bool, text: String) -> void:
	assertions+=1
	if not value:failures.append(text);push_error(text)
func stable(value: Variant) -> String:return JSON.stringify(value,"",true,true)
func _initialize() -> void:call_deferred("run")
func capture(name: String) -> void:
	var args=OS.get_cmdline_user_args()
	if not "--screenshots" in args:return
	var folder=args[args.find("--screenshots")+1];DirAccess.make_dir_recursive_absolute(folder)
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(folder+"/"+name+".png")
func run() -> void:
	var app=load("res://scenes/garden_guard/app.tscn").instantiate();root.add_child(app);app.set_process(false)
	await process_frame;root.visible=true
	app.model.state=app.model.fresh()
	for l in app.model.data.levels:app.model.state.profile.cleared.append(l.id);app.model.unlock_clear(l.id)
	for size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(1280,800)]:
		for large in [false,true]:
			app.main_size=size;app.model.state.settings.large_text=large;app.new_mission(false,"L07")
			await process_frame
			check(root.size==size,"native viewport "+str(size))
			check(app.main_view.cards.size()==6,"six cards at "+str(size)+" large="+str(large))
			for i in range(6):
				var card=app.main_view.cards[i]
				for j in range(i):check(not card.get_rect().intersects(app.main_view.cards[j].get_rect()),"card hit regions independent")
			check(app.main_view.facility_nodes.size()==2 and app.main_view.plot_buttons.size()==3,"facilities and three plots retained")
			await capture("layout_%dx%d_%s" % [size.x,size.y,"large" if large else "normal"])
			check(app.main_view.repair_button.position.y>=480,"repair remains below cards")
			for pad in range(10):
				app.main_view.select_actor("longneck");app.model.state.battle.food=100
				app.main_view.drop_pad(pad)
				check(app.model.state.battle.guardians.size()==1 and app.model.state.battle.guardians[0].pad==pad,"new and old pad dispatch "+str(pad))
				app.model.recall(app.model.state.battle.guardians[0].id)
	for actor in ["mushroom","bell"]:
		var frames=app.art.actor_frames(actor)
		for clip in ["attack","hurt","celebrate"]:
			var entity={"actor":actor};app.model.pose(entity,clip,0)
			check(entity.pose_until-app.model.state.battle.tick==int(ceil(frames.get_frame_count(clip)/frames.get_animation_speed(clip)/app.model.STEP)),"pose duration matches actual frames and FPS "+actor+"/"+clip)
	# Input mode exclusivity and cancellation: choosing a crop cannot leak through drag.
	app.main_view.select_actor("mushroom");var plots=app.model.state.battle.plots.duplicate()
	app.main_view.plot_action(0);check(app.model.state.battle.plots==plots,"actor placement suppresses farm interaction")
	app.main_view.select_trap("root_trap");check(app.main_view.selected=="" and app.main_view.moving_id==-1,"facility mode cancels actor move")
	app.main_view.plot_action(0);check(app.model.state.battle.plots==plots,"facility placement suppresses farm interaction")
	app.main_view.cancel_drag();check(app.main_view.selected_facility=="","cancel restores neutral input")
	# All content views and badges build using actual textures.
	app.show_levels();check(app.modal_open,"12-level modal")
	var level_buttons: Array=[]
	for child in app.modal.get_child(1).get_children():
		if child is Button:level_buttons.append(child)
	check(level_buttons.size()==13,"12 levels plus close button")
	for i in range(13):
		for j in range(i):check(not level_buttons[i].get_rect().intersects(level_buttons[j].get_rect()),"level hit regions independent")
	await capture("levels")
	app.close_modal();app.show_codex();check(app.modal_open,"six-entry codex");await capture("codex")
	app.close_modal();app.model.state.battle.phase="reward";app.model.state.battle.wave=1;app.model.state.battle.candidates=["s3_spore_area","s3_bell_range","s3_bell_group"]
	app.show_reward();check(app.modal_open,"S3 reward cards")
	app.close_modal();app.new_mission(false,"C03");check(app.model.team_cap()==4,"C03 four-seat cap visible")
	app.model.state.battle.phase="victory";app.show_result();check(app.modal_open,"challenge result and badge")
	app.close_modal();app.new_mission(false,"L07");app.model.farm(0);app.model.place("longneck",2);app.model.place("bell",3);app.model.equip_facility(0,"root_trap");app.model.start_wave()
	for i in range(300):app.model.tick()
	app.main_view.sync_actors();app.present_events()
	var snapshot=stable(app.model.state.battle)
	app.switch_mode("desktop");check(app.paused and app.model.state.mode=="desktop","switch pauses fixed simulation")
	check(snapshot==stable(app.model.state.battle),"switch retains facilities targets buffs and timers")
	app.model.camp_farm();app.focused=false;app._process(1.0)
	check(snapshot==stable(app.model.state.battle),"desktop tick cannot advance battle")
	var remaining=app.model.state.camp.remaining
	root.mode=Window.MODE_MINIMIZED;app._process(.2);check(remaining==app.model.state.camp.remaining,"hidden crop timer pauses")
	root.mode=Window.MODE_WINDOWED;app._process(3.0);check(remaining==app.model.state.camp.remaining,"suspend frame does not catch up")
	app._process(.2);check(app.model.state.camp.remaining<remaining,"visible unfocused desktop advances")
	for actor in ["bigmouth","healer","longneck","fog","mushroom","bell"]:
		app.model.state.camp.guardian=actor;app.desktop_view.refresh();app.model.state.camp.raid_id+=1;app.model.state.camp.raid_elapsed=3.2;app.desktop_view._process(.05)
		check(app.desktop_view.guard.actor==actor,"duty uses actual actor "+actor)
		check(app.desktop_view.guard.current_pose==("heal" if actor=="healer" else "aura" if actor=="fog" else "attack"),"duty action "+actor)
	for i in range(1,9):
		for slot in ["A","B","C"]:
			app.model.set_decor(slot,"camp_decor_%02d" % i);app.desktop_view.refresh()
			check(app.desktop_view.decor_nodes[slot].visible and app.desktop_view.decor_nodes[slot].texture==app.art.texture("camp_decor_%02d" % i),"all eight decor render at each slot")
	app.model.set_decor("A","camp_decor_01");app.model.set_decor("B","camp_decor_02");app.model.set_decor("C","camp_decor_03");app.desktop_view.refresh()
	for slot in ["A","B","C"]:check(app.desktop_view.decor_nodes[slot].visible,"simultaneous slot "+slot)
	await capture("desktop_three_decor")
	app.camp_customization();check(app.modal_open,"six duty and three-slot customization")
	await capture("desktop_customization")
	app.close_modal();app.model.state.settings.reduced_motion=true;app.model.state.settings.volume=0;app.model.state.settings.camp_mute=true
	app.play_s3_fx("fx_spore_burst",Vector2(355,168),"spore_pop",true);app.play_s3_fx("fx_bell_wave",Vector2(355,168),"bell_chime",true)
	check(snapshot==stable(app.model.state.battle),"reduced motion mute and effect replay cannot mutate combat")
	app.switch_mode("main");check(app.paused and snapshot==stable(app.model.state.battle),"return exact state requires explicit resume")
	app.audio.stop_all();await create_timer(.5).timeout
	var args=OS.get_cmdline_user_args();var report={"assertions":assertions,"failures":failures,"scope":"actual S3 controller, views and native Window; programmatic input dispatch, not claimed as mouse acceptance"}
	if "--report" in args:
		var f=FileAccess.open(args[args.find("--report")+1],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print(JSON.stringify(report));app.free();quit(0 if failures.is_empty() else 1)
