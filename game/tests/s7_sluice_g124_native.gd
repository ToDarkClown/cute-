extends SceneTree
const AppScene := preload("res://scenes/garden_guard/app.tscn")
const SceneTheme := preload("res://scripts/garden_guard/s5_scene_theme.gd")
var app:Node
var assertions:=0
var failures:Array=[]
var evidence:Dictionary={}
var path: String
func _initialize() -> void: run.call_deferred()
func ck(ok:bool,msg:String) -> void:
	assertions+=1
	if not ok:
		failures.append(msg)
		push_error(msg)
func frames(n:int) -> void:
	for _i in n: await process_frame

func enter(id: String) -> bool:
	app.close_modal()
	var level_plaque: Button = app.main_view.find_child("LevelPlaque",true,false)
	level_plaque.pressed.emit()
	await frames(3)
	if not preload("res://tests/s7_range_picker_driver.gd").select_for(app,id):
		return false
	await frames(3)
	var card := app.modal.find_child("CampaignLevel_"+id,true,false) as Button
	if card == null or card.disabled:
		return false
	card.pressed.emit()
	await frames(3)
	for i in 3:
		if app.model.state.battle.level == id:
			break
		var yes := app.modal.find_child("RestartConfirm",true,false) as Button
		if yes == null:
			for raw in app.modal_actions.find_children("*","Button",true,false):
				if raw.text in ["进入布阵","确认","继续出征"]:
					yes = raw
		if yes == null:
			break
		yes.pressed.emit()
		await frames(3)
	app.close_modal()
	await frames(4)
	return app.model.state.battle.level == id



func capture(label:String) -> void:
	var v=app.main_view
	v.refresh();v.sync_actors()
	await frames(4)
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(path.path_join(label+".png"))==OK,"native picture "+label)
	var b:Dictionary=app.model.state.battle
	evidence[label]={"viewport":root.size,"gate":app.model.Sluice.destination(b),"phase":b.phase,"tick":b.tick,
		"caption":v.sluice_status.text, "lanes":b.enemies.map(func(e):return [e.id,e.lane,e.sluice_committed])}

func live_to(b: Dictionary, target: int, limit_ms: int) -> void:
	var end := Time.get_ticks_msec()+limit_ms
	var taps:=0
	var beginning:int=b.tick
	while b.tick<target and b.phase=="battle" and Time.get_ticks_msec()<end:
		await process_frame
		var guide=app.field_guide
		if is_instance_valid(guide) and guide.owns_encounter_pause() and is_instance_valid(guide.encounter_ok) and guide.encounter_ok.is_visible_in_tree():
			guide.encounter_ok.pressed.emit()
			taps+=1
	evidence["live_"+str(target)]={"from":beginning,"to":b.tick,"speed":app.speed,"encounter_continue_pressed":taps}

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name()=="headless":quit(2);return
	path=args[0].get_base_dir()
	app=AppScene.instantiate();root.add_child(app)
	var end:=Time.get_ticks_msec()+18000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<end:await process_frame
	if app.main_view==null:ck(false,"main loaded");finish();return
	app.close_modal()
	var m=app.model
	for j in range(1,125):
		var id:="G%03d"%j
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	if not await enter("G124"):ck(false,"formal entrance");finish();return
	var view=app.main_view
	var b:Dictionary=m.state.battle
	if not b.has("sluice_auto"):ck(false,"no new gate in selected level");finish();return
	ck(view.sluice_status!=null and view.sluice_status.is_visible_in_tree() and not is_instance_valid(view.find_child("SluiceNorth",true,false)) and not is_instance_valid(view.find_child("SluiceSouth",true,false)),"read-only no choice, normal campaign entrance")
	var labels:Array=m.Sluice.titles(b)
	ck(view.sluice_status.text.contains(labels[0]) and m.Sluice.destination(b)==0,"first wave tells you fixed route")
	var region:=SceneTheme.region_for_level(m.campaign,"G124")
	ck(region=="region-01","G124 remains its canonical spring visit")
	app.audio.select_campaign_music(m)
	ck(app.audio.main_story_music.stream!=null and app.audio.main_story_music.stream.resource_path==app.audio.MAIN_STORY_MUSIC,"canonical spring track selected from gameplay scene")
	await capture("01-G124田畦双门北岸")
	# Fetch Wave 3 via its shipped prepare and combat steps; no synthetic cue
	# injection or manually setting the gate state. Headless tests also reach it from W1.
	b.wave=2;b.grown_waves=[0,1];m._remember_wave_start()
	for i in b.plots.size():
		if m.mature(i):m.farm(i)
		if b.plots[i]<0:m.farm(i)
	m.place("mushroom",4);m.place("longneck",6)
	view.refresh()
	ck(view.sluice_status.text.contains("波中换闸"),"wave 3 preshows both branches")
	await capture("02-波前展望")
	view.start.pressed.emit()
	ck(b.phase=="battle" and is_equal_approx(app.speed,1.0),"normal start button starts W3 at 1x")
	await live_to(b,10,5200)
	app.paused=true
	ck(b.tick>=10,"normal-speed live combat advances")
	while b.tick<283 and b.phase=="battle":m.tick()
	ck(m.Sluice.upcoming(b) and m.Sluice.destination(b)==0,"warning no midway warp")
	await capture("03-G124田畦战中换闸预告")
	for i in 4:
		if is_equal_approx(app.speed,3.0):break
		view.speed_button.pressed.emit()
	ck(is_equal_approx(app.speed,3.0),"normal speed button changed to 3x")
	app.paused=false
	await live_to(b,345,9500)
	app.paused=true
	ck(b.tick>=345 and b.phase=="battle","live 3x moved past exact authored switch")
	ck(m.Sluice.destination(b)==1 and b.enemies.any(func(e):return int(e.lane)<2 and e.sluice_committed),"current south but pre-committed still north")
	await capture("04-真切换后的双向怪群")
	for _i in 95:m.tick()
	var has_pool:=false
	for e in b.enemies:
		if int(e.lane)>=2 and e.sluice_committed:has_pool=true;break
	ck(has_pool,"later arrivals enter southern pool")
	var old_size:Vector2i=root.size;root.size=Vector2i(960,540)
	m.state.settings.reduced_motion=true;m.state.settings.large_text=true
	view.rebuild();view.refresh()
	await capture("05-G124田畦贴仓引渠")
	ck(root.size==Vector2i(960,540) and view.sluice_status.text.contains(labels[1]) and view.sluice_status.mouse_filter==Control.MOUSE_FILTER_IGNORE,"960×540 and passive readable UI")
	root.size=old_size;app.paused=false
	ck(await enter("G038"),"normal G038 via selector")
	ck(not m.state.battle.has("sluice_auto") and (not is_instance_valid(app.main_view.sluice_status) or not app.main_view.sluice_status.is_visible_in_tree()),"ordinary map unaffected")
	finish()
func finish() -> void:
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":assertions,"failures":failures,"evidence":evidence},"  "));f.close()
	print("G124 SLUICE NATIVE ",assertions," / ",failures);quit(0 if failures.is_empty() else 1)
