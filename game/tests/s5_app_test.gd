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
	app.model.add_coins(66)
	for talent_id in ["roots","watch","orbit","paper"]:
		check(app.model.buy_tree_talent(talent_id),"fixture unlocks "+talent_id)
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
	check(app.companion_window.visible and root.mode==Window.MODE_MINIMIZED and app.companion_window.size==Vector2i(480,300),"exclusive native garden")
	check(app.model.state.battle==snapshot,"switch keeps exact battle")
	await capture("garden",app.companion_window)
	app.switch_mode("pet");await frames();check(app.companion_window.size==Vector2i(160,192),"native pet size")
	var pet_bounds=Rect2i(app.companion_window.position,app.companion_window.size)
	app.s4_menu.pet_menu();await frames()
	check(Rect2i(app.companion_window.position,app.companion_window.size)==pet_bounds,"menu preserves physical pet position and size")
	check(app.companion_menu.visible and app.companion_menu.size.x>pet_bounds.size.x*2,"pet menu has its own wider window")
	await capture("pet_menu",app.companion_menu)
	app.close_modal()
	for actor in app.model.s5.companions:
		app.model.camp_goals.animate("idle");app.model.camp_goals.select_actor(actor);await frames()
		for clip in app.model.s5.life_clips:
			app.model.camp_goals.animate(clip.name);app.desktop_view.refresh();await frames();check(app.desktop_view.sprite.animation==clip.name,"life rendered "+actor+clip.name)
		app.model.camp_goals.animate("idle");await frames();await capture("pet_"+actor,app.companion_window)
	app.model.camp_goals.animate("idle");check(app.model.camp_goals.start_activity("play_pea",true),"start accessible activity");app.resize_companion();await frames();check(app.companion_window.content_scale_size==Vector2i(480,400),"activity arcade area");await capture("activity_pea",app.companion_window)
	app.model.camp_goals.stop_activity();app.resize_companion();app.switch_mode("main");await frames();check(root.visible and not app.companion_window.visible,"main exclusive restore");check(app.model.state.battle.phase==snapshot.phase,"reward survives modes")
	app.audio.stop_all();var report={"assertions":assertions,"failures":failures,"captures":captures,"verification":"automated native Window and view checks; no manual play or human acceptance claimed"};var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close();print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
