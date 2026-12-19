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



func picture(tag:String) -> void:
	var view=app.main_view
	view.refresh();view.sync_actors()
	await frames(4)
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	ck(im.save_png(path.path_join(tag+".png"))==OK,"native snapshot "+tag)
	var b:Dictionary = app.model.state.battle
	evidence[tag]={"window":root.size,"tick":b.tick,"speed":app.speed,"region":SceneTheme.region_for_level(app.model.campaign,b.level),
		"banner":view.sluice_status.text,"red":app.model.state.settings.reduced_motion}
func sample(id:String) -> void:
	if not await enter(id):ck(false,id+" normal level selection");return
	var m=app.model;var view=app.main_view;var b:Dictionary=m.state.battle
	if not b.has("sluice_auto"):ck(false,id+" absent from native campaign");return
	var expected: String = {"G138":"region-04","G143":"region-05","G148":"region-06"}[id]
	var season:=SceneTheme.region_for_level(m.campaign,id)
	ck(season==expected,id+" retains its chosen biome visit")
	app.audio.select_campaign_music(m)
	var song: String={"G138":app.audio.FOREST_MUSIC,"G143":app.audio.SNOW_MUSIC,"G148":app.audio.ANCIENT_MUSIC}[id]
	ck(app.audio.main_story_music.stream!=null and app.audio.main_story_music.stream.resource_path==song,id+" correct native BGM resource")
	ck(view.sluice_status.is_visible_in_tree() and view.sluice_status.mouse_filter==Control.MOUSE_FILTER_IGNORE,id+" passive operation, no control input")
	await picture(id+"-正常窗原生态")
	var wi:=0
	for i in b.balance_level.sluice_waves.size():
		if b.balance_level.sluice_waves[i].has("switch_tick"):wi=i
	b.wave=wi;b.grown_waves=[]
	for i in wi:b.grown_waves.append(i)
	var back:=0
	for i in b.route.pads.size():
		if m.pad_position(i).x>m.pad_position(back).x:back=i
	ck(m.place("bigmouth",back),id+" genuine far defensive placement")
	view.refresh();view.start.pressed.emit();app.paused=true
	ck(b.phase=="battle",id+" real guard control starts authored wave")
	var schedule:Dictionary=m.Sluice.schedule(b);var exact:int=schedule.switch_tick
	while b.phase=="battle" and b.tick<exact+92:m.tick()
	ck(m.Sluice.destination(b)==int(schedule.then),id+" actual change")
	ck(b.enemies.any(func(e):return e.sluice_committed and floori(int(e.lane)/2.0)==int(schedule.open)),id+" incoming tail still on earlier branch")
	ck(b.enemies.any(func(e):return e.sluice_committed and floori(int(e.lane)/2.0)==int(schedule.then)),id+" later enemies on new branch")
	var size_before:Vector2i=root.size
	root.size=Vector2i(960,540)
	m.state.settings.large_text=true;m.state.settings.reduced_motion=true
	view.rebuild();view.refresh()
	await picture(id+"-小窗新旧两路")
	ck(root.size==Vector2i(960,540) and view.sluice_status.get_parent().is_visible_in_tree(),id+" small passive marker")
	root.size=size_before
	m.state.settings.large_text=false;m.state.settings.reduced_motion=false
	app.paused=false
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
	for j in range(1,149):
		var id:="G%03d"%j
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	var ids:PackedStringArray=PackedStringArray(["G143","G148"])
	if args.size()>2:ids=String(args[1]).split(",")
	for id in ids:
		if id in ["G138","G143","G148"]:await sample(id)
	finish()
func finish() -> void:
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":assertions,"failures":failures,"evidence":evidence},"  "));f.close()
	print("SLUICE BIOME NATIVE ",assertions," / ",failures);quit(0 if failures.is_empty() else 1)
