extends "res://tests/campaign_level_host.gd"
## Developer-only adapter for the formal host; no entry from the player build.
var options:Dictionary={}
var run_path:=""
var command_id:=""
var ready_report:=false

func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	var roots:Dictionary=store.Paths.roots(true)
	if not "--test-user" in args or roots.has("error") or args.size()!=2:
		get_tree().quit(2);return
	var p:String=store.Paths.norm(args[1])
	run_path=p.get_base_dir()
	if p.get_file()!="options.json" or store.Paths.redirected(p) or store.Paths.norm(OS.get_environment("APPDATA")).get_base_dir().get_base_dir().nocasecmp_to(run_path)!=0:
		get_tree().quit(2);return
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(p))
	if not parsed is Dictionary or parsed.get("action")!="formal_preview" or not store._gid(parsed.get("level")):
		get_tree().quit(2);return
	options=parsed
	if options.get("wave",1)!=1 or options.get("phase","prep")!="prep" or os_has_bad_options():
		get_tree().quit(2);return
	OS.set_environment("GG_M15_DEV_LEVEL",str(options.level))
	campaign_ready.connect(_present)
	super._ready()

func os_has_bad_options()->bool:
	var amount:Variant=options.get("starting_coins")
	return (amount!=null and (not (amount is int or amount is float) or int(amount)!=amount or amount<0 or amount>1000000000)) or not options.get("mode","main") in ["main","garden","pet","typing"]

func _restore_or_seed(model,snapshot:Dictionary,gid:String)->bool:
	if ready_report or not snapshot.is_empty():return super._restore_or_seed(model,snapshot,gid)
	if options.get("unlock")=="fresh":
		if gid!="G001":return false
	elif not super._restore_or_seed(model,snapshot,gid):return false
	if options.get("unlock")=="all":
		model.grant_campaign_preview_recruits()
		model.state.profile.crops=["daikon","leafy","edamame"]
		model.state.profile.third_plot=true
	elif options.get("unlock")=="selected":
		for actor in options.get("unlocked_actors",[]):
			if not actor in model.s5.companions:return false
			if not actor in model.state.profile.unlocked:model.state.profile.unlocked.append(actor)
			if not actor in model.state.profile.campaign_recruits:model.state.profile.campaign_recruits.append(actor)
	if options.get("starting_coins")!=null:model.state.profile.coins=int(options.starting_coins)
	model.state.settings.large_text=bool(options.get("large",false))
	if options.get("unlock")=="all":model.state.settings.tutorial=false
	if options.has("extent") and options.get("mode","main")=="main":
		var size_pair:Array=options.extent
		if size_pair.size()!=2 or int(size_pair[0])<1280 or int(size_pair[1])<720:return false
		model.state.settings.window_size_revision=2
		model.state.settings.main_window={"size":[int(size_pair[0]),int(size_pair[1])],"position":[0,0]}
	return true

func _present(gid:String)->void:
	if ready_report:return
	var mode:String=options.get("mode","main")
	var actor:String=options.get("actor","")
	if not actor.is_empty():
		if not app.model.camp_goals.select_actor(actor):
			fail_closed("无法选择指定伙伴");return
	var clip:String=options.get("clip","")
	if not clip.is_empty():
		if not app.art.life_frames(app.model.state.camp.selected_companion_id).has_animation(clip):
			fail_closed("伙伴没有指定动作");return
		app.model.camp_goals.animate(clip)
	if mode!="main":app.switch_mode(mode)
	var activity:String=options.get("activity","")
	if not activity.is_empty():app.start_arcade_game(activity)
	if options.has("extent") and mode!="main":
		var size_pair:Array=options.extent
		var win:Window=app.current_window()
		if app.desktop_view.activity_open():
			app.model.state.settings.arcade_window_sizes[str(win.content_scale_size)]=[int(size_pair[0]),int(size_pair[1])]
			app.apply_mode()
		else:app.set_companion_scale(mode,float(size_pair[0])/win.content_scale_size.x)
	if not str(options.get("notice","")).is_empty():app.notify(str(options.notice))
	ready_report=true
	_report()
	if options.get("capture",false):_capture()
	set_process(true)

func _report()->void:
	if not is_instance_valid(app):return
	var b:Dictionary=app.model.state.battle
	var win:Window=app.current_window()
	var file:=FileAccess.open(run_path.path_join("report.json"),FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"ready":true,"revision":"signed-player","conditions":options,
			"actual":{"level":current,"title":str(app.model.level().name),"wave":b.wave,"phase":b.phase,
			"food":b.food,"hp":b.hp,"coins":app.model.state.profile.coins,"waves":app.model.level().waves.size(),
			"candidate_id":app.model.held_candidate.candidate_id,"free_grid":app.model.m1_active(),
			"evolution":app.model.m9_active(),"new_combat":app.model.m12_active(),
			"mode":app.model.state.mode,"large":app.model.state.settings.large_text},
			"window":{"size":[win.size.x,win.size.y],"mode":app.model.state.mode}},"  "))

func _capture()->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	if is_instance_valid(app):app.current_window().get_texture().get_image().save_png(run_path.path_join("scene_%d.png"%Time.get_ticks_msec()))

func _process(_dt:float)->void:
	if not ready_report or not is_instance_valid(app):return
	var path:=run_path.path_join("command.json")
	if not FileAccess.file_exists(path):return
	var c:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not c is Dictionary or c.get("id")==command_id:return
	command_id=str(c.get("id",""))
	match c.get("action"):
		"pause":app.paused=not app.paused
		"step":
			app.paused=true
			if app.model.state.battle.phase=="battle":app.combat_step()
		"speed":app.speed=clampi(int(c.get("value",1)),1,3)
		"capture":_capture()
		"close":_report();app.quit_game()
