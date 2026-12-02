extends SceneTree
var assertions=0
var failures=[]
var captures=[]
var app: Node
var folder=""
func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func _initialize() -> void:call_deferred("run")
func frames() -> void:
	await process_frame;await process_frame;await process_frame
func mouse_at(point: Vector2, pressed: bool) -> void:
	var event:=InputEventMouseButton.new()
	event.position=point;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
	app.companion_window.push_input(event,true)
func click_board(point: Vector2) -> void:
	click_main(app.main_view.board.get_global_transform_with_canvas() * point)
func click_main(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position=point
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	root.push_input(event,true)
	event.pressed=false
	root.push_input(event,true)
func native_style(window: Window) -> Dictionary:
	if OS.get_name()!="Windows":return {}
	var handle:=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,window.get_window_id())
	var output:=[]
	OS.execute("python",["-c","import ctypes,json,sys;u=ctypes.windll.user32;u.GetWindowLongW.argtypes=[ctypes.c_void_p,ctypes.c_int];u.IsWindowVisible.argtypes=[ctypes.c_void_p];h=int(sys.argv[1]);s=u.GetWindowLongW(h,-16);print(json.dumps(dict(visible=bool(u.IsWindowVisible(h)),resize_border=bool(s&0x40000),caption=bool(s&0xC00000))))",str(handle)],output)
	return JSON.parse_string(output[0]) if not output.is_empty() else {}
func capture(name: String, viewport: Viewport) -> void:
	await RenderingServer.frame_post_draw
	var path=folder+"/"+name+".png";var image=viewport.get_texture().get_image()
	if image!=null:image.save_png(path);captures.append(path)
func run() -> void:
	var args=OS.get_cmdline_user_args();folder=args[0].get_base_dir()+"/s5_screenshots";DirAccess.make_dir_recursive_absolute(folder)
	app=load("res://scenes/garden_guard/app.tscn").instantiate();root.add_child(app);await frames()
	check(app.model.state.schema_version==5 and app.model.is_s5(),"S5 scene loaded")
	for l in app.model.data.levels:
		if not l.id in app.model.state.profile.cleared:app.model.state.profile.cleared.append(l.id)
		app.model.unlock_clear(l.id)
	app.model.add_coins(13500)
	for talent_id in ["roots","watch","orbit","paper"]:
		check(app.model.buy_tree_talent(talent_id),"fixture unlocks "+talent_id)
	app.model.start_mission(false,"G098")
	app.main_view.rebuild()
	app.main_view.refresh()
	await frames()
	check(app.main_view.entry_lanes.size()==4,"all four active entrances highlight during preparation")
	var cue_start: float=app.main_view.entry_light_time
	app.main_view.update_entry_light(app.main_view.ENTRY_CUE_PERIOD+.3)
	check(is_equal_approx(app.main_view.entry_light_time,fposmod(cue_start+.3,app.main_view.ENTRY_CUE_PERIOD)),"entry chevrons advance and loop during preparation")
	app.model.state.settings.reduced_motion=true
	var cue_still: float=app.main_view.entry_light_time
	var facility_still: float=app.main_view.facility_light_time
	app.main_view.update_entry_light(.3)
	await frames()
	check(app.main_view.entry_light_time==cue_still and app.main_view.entry_lanes.size()==4,"reduced motion keeps the entrances visible and stops their cycle")
	check(app.main_view.facility_light_time==facility_still,"reduced motion freezes the facility breathing and motes")
	app.model.state.settings.reduced_motion=false
	await capture("campaign098_preparation",root)
	var socket: Vector2=app.model.facility_position(1)
	var motion := InputEventMouseMotion.new()
	motion.position=app.main_view.board.get_global_transform_with_canvas()*socket
	root.push_input(motion,true)
	check(app.main_view.hovered_facility==1 and app.main_view.board.mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND,"road socket shows hover highlight and hand cursor")
	await create_timer(app.main_view.FACILITY_HOVER_SECONDS+.05).timeout
	check(is_equal_approx(app.main_view.facility_hover_strength,1.0),"facility highlight reaches full brightness while hovered")
	await capture("campaign098_facility_hover",root)
	click_board(socket)
	await frames()
	var facility_labels: Array=app.modal.find_children("*","Label",true,false) if app.modal_open else []
	check(app.modal_open and facility_labels.any(func(label):return label.text=="路线设施"),"clicking a road socket opens facilities")
	var route_labels: Array=facility_labels.filter(func(label):return label.text.begins_with("路线 "))
	check(route_labels.size()==1 and route_labels[0].text.begins_with("路线 2 ·"),"facility panel shows only the clicked route")
	var campaign_battle: Dictionary=app.model.state.battle
	var choices: Array=app.modal.find_children("*","Button",true,false).filter(func(button):return button.text=="布设")
	check(choices.size()==2,"route facility choices are available")
	if choices.size()==2:
		var deploy: Button=choices[0]
		var point := deploy.get_global_rect().get_center()
		var food: int=campaign_battle.food
		campaign_battle.food=0
		click_main(point)
		check(app.modal_open and campaign_battle.facilities.is_empty() and app.toast.text=="粮不足，设施未改变","unaffordable facility keeps the same panel open and explains the failure")
		campaign_battle.food=food
		click_main(point)
		var facilities: Array=campaign_battle.facilities
		check(not app.modal_open and facilities.size()==1 and facilities[0].slot_id==1 and campaign_battle.food==food-facilities[0].paid,"deploying installs one facility, charges once and closes the panel")
		check(app.toast.text.begins_with("已布设"),"successful deployment replaces the previous error notice")
		await capture("campaign098_facility_placed",root)
		if not facilities.is_empty():app.model.equip_facility(1,"")
	if app.modal_open:app.close_modal()
	# New balance missions read their installed level snapshot; legacy campaign
	# snapshots are retained for migration, but no longer drive these missions.
	var tested_level: Dictionary=campaign_battle.balance_level if app.model.is_balance_v2() else campaign_battle.campaign_snapshot.level
	tested_level.waves[1].spawns=[
		{"enemy":"slime","lane":0,"at_tick":0},{"enemy":"slime","lane":2,"at_tick":35},
		{"enemy":"slime","lane":0,"at_tick":70},{"enemy":"slime","lane":2,"at_tick":94}
	]
	campaign_battle.wave=1
	app.main_view.refresh()
	await frames()
	check(app.main_view.entry_lanes==PackedInt32Array([0,2]),"only entrances used by the next wave highlight, including delayed arrivals")
	check(not app.main_view.route_directions[0].is_empty() and not app.main_view.route_directions[2].is_empty(),"the fixture includes arrows beyond both active entrances")
	await capture("campaign098_selective_entrances",root)
	check(app.model.place("bigmouth",0) and app.model.start_wave(),"start from highlighted preparation")
	app.paused=true
	app.main_view.update_entry_light(0.0)
	check(app.main_view.entry_lanes.is_empty(),"battle entrances stay hidden before an enemy actually spawns")
	app.model.tick()
	app.main_view.update_entry_light(0.0)
	check(app.main_view.entry_lanes==PackedInt32Array([0]),"only the entrance releasing the first enemy shows a cue")
	for tick in range(1,35):app.model.tick()
	var battle_cue_start: float=app.main_view.entry_light_time
	app.paused=false
	app.main_view.update_entry_light(.3)
	app.paused=true
	check(app.main_view.entry_lanes==PackedInt32Array([0]) and is_equal_approx(app.main_view.entry_light_time,fposmod(battle_cue_start+.3,app.main_view.ENTRY_CUE_PERIOD)),"lane zero keeps animating through the gap between enemies")
	await capture("campaign098_battle",root)
	app.model.tick()
	app.main_view.update_entry_light(0.0)
	check(app.main_view.entry_lanes==PackedInt32Array([0,2]),"the delayed route joins while the first route remains active")
	for tick in range(36,71):app.model.tick()
	app.main_view.update_entry_light(0.0)
	check(app.main_view.entry_lanes==PackedInt32Array([2]),"the first route hides immediately after its last spawn while the other route stays active")
	await capture("campaign098_delayed_entrance",root)
	for tick in range(71,95):app.model.tick()
	app.main_view.update_entry_light(0.0)
	check(app.main_view.entry_lanes.is_empty() and not campaign_battle.enemies.is_empty(),"the remaining route hides on its last spawn while enemies are still on the map")
	await capture("campaign098_spawn_complete",root)
	app.paused=false
	app.model.start_mission(false,"L09");app.main_view.rebuild();app.model.farm(0);app.model.place("deepseek",0);app.model.place("claude",1)
	app.main_view.refresh();await frames();await capture("main_dual",root)
	for size_value in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(1280,800)]:
		root.size=size_value;app.main_size=size_value;app.model.state.battle.phase="battle";app.model.finish_wave();app.model.state.battle.phase="reward"
		if app.model.state.battle.reward_queue.is_empty():app.model.offer("qa_reward_"+str(size_value));app.model.next_reward()
		app.show_reward();await frames()
		check(app.reward_buttons.size()==3,"all three full cards")
		for card in app.reward_buttons:check(card.get_global_rect().end.x<=1280 and card.get_global_rect().end.y<=720,"card inside logical viewport "+str(size_value))
		await capture("cards_"+str(size_value.x)+"x"+str(size_value.y),root);app.close_modal()
	app.model.state.settings.large_text=true;app.refresh_text_size();app.show_reward();await frames();await capture("cards_large_text",root);check(app.reward_buttons.size()==3,"large text three cards");app.close_modal()
	var b=app.model.state.battle;var snapshot=b.duplicate(true);app.switch_mode("garden");await frames()
	check(app.companion_window.visible and root.mode==Window.MODE_MINIMIZED and app.companion_window.size==Vector2i(960,600),"exclusive native garden uses readable fixed pixel size")
	check(app.model.state.battle==snapshot,"switch keeps exact battle")
	# Third stage A moved the drag affordance onto the wooden sign. The open
	# desktop gaps are cut out of the native region, so they must pass through
	# instead of grabbing the window. Push coordinates are canvas units.
	var sign_point: Vector2 = app.desktop_view.garden_scene.SIGN_BOARD.get_center()
	mouse_at(sign_point,true)
	check(is_instance_valid(app.window_drag_handle),"garden wooden sign starts a window drag")
	mouse_at(sign_point,false)
	check(app.window_drag_handle==null,"garden wooden sign drag releases")
	for gap in [Vector2(1,1),Vector2(478,296),Vector2(240,3)]:
		mouse_at(gap,true)
		check(not is_instance_valid(app.window_drag_handle),"garden desktop gap passes through at "+str(gap))
		mouse_at(gap,false)
	await capture("garden",app.companion_window)
	app.switch_mode("pet");await frames();check(app.companion_window.size==app.desktop_view.PetLife.CANVAS * 2,"native pet size")
	check(app.companion_window.unresizable and app.companion_window.borderless,"pet has no native resize border")
	if OS.get_name()=="Windows":
		var style:=native_style(app.companion_window)
		check(style.get("visible",false) and not style.get("resize_border",true) and not style.get("caption",true),"actual pet HWND is visible without border or caption")
	var pet_bounds=Rect2i(app.companion_window.position,app.companion_window.size)
	app.s4_menu.pet_menu();await frames()
	check(Rect2i(app.companion_window.position,app.companion_window.size)==pet_bounds,"menu preserves physical pet position and size")
	check(app.companion_menu.visible and app.companion_menu.size.x>=380 and app.companion_menu.size.x<=560,
		"pet menu keeps its own compact pixel width")
	await capture("pet_menu",app.companion_menu)
	app.close_modal()
	for actor in app.model.s5.companions:
		app.model.camp_goals.animate("idle")
		app.model.camp_goals.select_actor(actor)
		app.commit("", "")
		await frames()
		if actor in ["deepseek","claude"]:
			check(app.desktop_view.sprite.sprite_frames.get_frame_texture("idle",0).get_size()==Vector2(512,512),"HD life frame "+actor)
			check(is_equal_approx(app.desktop_view.sprite.scale.x,.25),"HD art preserves logical actor size "+actor)
		for clip in app.model.s5.life_clips:
			app.model.camp_goals.animate(clip.name);app.desktop_view.refresh();await frames();check(app.desktop_view.sprite.animation==clip.name,"life rendered "+actor+clip.name)
			if actor in ["deepseek","claude"]:
				check(app.desktop_view.sprite.sprite_frames.get_frame_texture(clip.name,0).get_size()==Vector2(512,512),"HD all clips "+actor+clip.name)
		app.model.camp_goals.animate("idle");await frames();await capture("pet_"+actor,app.companion_window)
	app.model.camp_goals.animate("idle");check(app.model.camp_goals.start_activity("play_pea",true),"start accessible activity");app.resize_companion();await frames();check(app.companion_window.content_scale_size==Vector2i(480,400),"activity arcade area");await capture("activity_pea",app.companion_window)
	if OS.get_name()=="Windows":
		var style:=native_style(app.companion_window)
		check(style.get("visible",false) and style.get("resize_border",false) and style.get("caption",false),"actual arcade HWND has visible native resizable frame")
	app.model.camp_goals.stop_activity();app.resize_companion();app.switch_mode("main");await frames();check(root.visible and not app.companion_window.visible,"main exclusive restore");check(app.model.state.battle.phase==snapshot.phase,"reward survives modes")
	app.audio.stop_all();var report={"assertions":assertions,"failures":failures,"captures":captures,"verification":"automated native Window and view checks; no manual play or human acceptance claimed"};var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close();print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
