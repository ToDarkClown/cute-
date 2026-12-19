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
	for j in range(1,102):
		var id:="G%03d"%j
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	if not await enter("G101"):ck(false,"formal entrance");finish();return
	var view=app.main_view
	var b:Dictionary=m.state.battle
	if not b.has("sluice_auto"):ck(false,"no new gate in selected level");finish();return
	ck(view.sluice_status!=null and view.sluice_status.is_visible_in_tree() and not is_instance_valid(view.find_child("SluiceNorth",true,false)) and not is_instance_valid(view.find_child("SluiceSouth",true,false)),"read-only no choice, normal campaign entrance")
	ck(view.sluice_status.text=="自动开闸 · 北岸长弯","first wave tells you fixed route")
	ck(SceneTheme.region_for_level(m.campaign,"G101")=="region-03","autumn theme maintained")
	app.audio.select_campaign_music(m)
	ck(app.audio.main_story_music.stream!=null and app.audio.main_story_music.stream.resource_path==app.audio.AUTUMN_MUSIC,"autumn track selected from gameplay scene")
	await capture("01-G101秋畦双门北岸")
	# Fetch Wave 3 via its shipped prepare and combat steps; no synthetic cue
	# injection or manually setting the gate state. Headless tests also reach it from W1.
	b.wave=2;b.grown_waves=[0,1];m._remember_wave_start()
	for i in b.plots.size():
		if m.mature(i):m.farm(i)
		if b.plots[i]<0:m.farm(i)
	m.place("mushroom",7);m.place("longneck",3)
	view.refresh()
	ck(view.sluice_status.text.contains("波中换闸"),"wave 3 preshows both branches")
	await capture("02-波前展望")
	view.start.pressed.emit();app.paused=true
	ck(b.phase=="battle","normal start button starts W3")
	for _i in 245:m.tick()
	ck(m.Sluice.upcoming(b) and m.Sluice.destination(b)==0,"warning no midway warp")
	await capture("03-G101秋畦战中换闸预告")
	for _i in 53:m.tick()
	ck(m.Sluice.destination(b)==1 and b.enemies.any(func(e):return int(e.lane)<2 and e.sluice_committed),"current south but pre-committed still north")
	await capture("04-真切换后的双向怪群")
	for _i in 106:m.tick()
	var has_pool:=false
	for e in b.enemies:
		if int(e.lane)>=2 and e.sluice_committed:has_pool=true;break
	ck(has_pool,"later arrivals enter southern pool")
	var old_size:Vector2i=root.size;root.size=Vector2i(960,540)
	m.state.settings.reduced_motion=true;m.state.settings.large_text=true
	view.rebuild();view.refresh()
	await capture("05-G101秋畦近仓灌渠")
	ck(root.size==Vector2i(960,540) and view.sluice_status.text.contains("灌渠") and view.sluice_status.mouse_filter==Control.MOUSE_FILTER_IGNORE,"960×540 and passive readable UI")
	root.size=old_size;app.paused=false
	ck(await enter("G038"),"normal G038 via selector")
	ck(not m.state.battle.has("sluice_auto") and (not is_instance_valid(app.main_view.sluice_status) or not app.main_view.sluice_status.is_visible_in_tree()),"ordinary map unaffected")
	finish()
func finish() -> void:
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":assertions,"failures":failures,"evidence":evidence},"  "));f.close()
	print("G101 SLUICE NATIVE ",assertions," / ",failures);quit(0 if failures.is_empty() else 1)
