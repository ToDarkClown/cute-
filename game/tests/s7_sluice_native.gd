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



func capture_manual_revision(m) -> void:
	var b:Dictionary=m.state.battle
	var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign_s7/history/special-native-20261219/g038-r4.json"))
	b.campaign_snapshot.level=old
	b.balance_level=old
	b.route=m.Routes.resolve(old.recipe,"A")
	b.erase("wave_checkpoint");b.erase("sluice_auto")
	b.sluice_lane=0
	m._remember_wave_start()

func picture(label:String) -> void:
	var v=app.main_view
	v.refresh();v.sync_actors()
	await frames(4)
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	ck(img.save_png(path.path_join(label+".png"))==OK,"native picture "+label)
	evidence[label]={"viewport":root.size,"lane":app.model.state.battle.get("sluice_lane",-1),"phase":app.model.state.battle.phase}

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
	for j in range(1,39):
		var id:="G%03d"%j
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	if not await enter("G038"):ck(false,"level selector entrance");finish();return
	capture_manual_revision(m)
	var view=app.main_view
	view.rebuild();view.refresh();await frames(5)
	var north:=view.find_child("SluiceNorth",true,false) as Button
	var south:=view.find_child("SluiceSouth",true,false) as Button
	if north==null or south==null:ck(false,"opened gate plan");finish();return
	ck(north.is_visible_in_tree() and south.is_visible_in_tree() and north.text.begins_with("已开"),"real north and south prep controls")
	await picture("01-north-long")
	south.pressed.emit();await frames(4)
	ck(m.state.battle.sluice_lane==1 and south.text.begins_with("已开") and view.entry_lanes==PackedInt32Array([1]),"south changes gate + forecast")
	await picture("02-south-short")
	var saved:Vector2i=root.size;root.size=Vector2i(960,540)
	m.state.settings.reduced_motion=true;m.state.settings.large_text=true
	view.rebuild();view.refresh();await frames(5)
	north=view.find_child("SluiceNorth",true,false) as Button;south=view.find_child("SluiceSouth",true,false) as Button
	await picture("03-small-south")
	evidence["small_buttons"]={"north":str(north.get_global_rect()),"south":str(south.get_global_rect()),"goal_overlay":view.controls.draw.is_connected(view.draw_sluice_plaque)}
	ck(view.controls.draw.is_connected(view.draw_sluice_plaque),"goal HP drawn above meadow plants")
	ck(root.size==Vector2i(960,540) and not north.get_global_rect().intersects(south.get_global_rect()),"960x540 distinct buttons")
	root.size=saved;await frames(3)
	for i in m.state.battle.plots.size():
		if m.mature(i):m.farm(i)
		if m.state.battle.plots[i]<0:m.farm(i)
	ck(m.place("mushroom",9),"mushroom uses canonical unlocked roster")
	view.refresh();view.start.pressed.emit();app.paused=true
	ck(m.state.battle.phase=="battle","start via HUD")
	for i in range(115):m.tick()
	ck(not north.visible and not south.visible and m.state.battle.enemies.any(func(e):return e.lane==1 and e.distance>30),"south wave is visibly routed and locks both gates")
	await picture("04-short-battle")
	app.paused=false
	ck(await enter("G037"),"neighbor via selector")
	ck(not m.state.battle.has("sluice_lane") and not app.main_view.find_child("SluiceNorth",true,false).is_visible_in_tree() if app.main_view.find_child("SluiceNorth",true,false)!=null else not m.state.battle.has("sluice_lane"),"neighbor does not show sluice")
	finish()
func finish() -> void:
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":assertions,"failures":failures,"evidence":evidence},"  "));f.close()
	print("SLUICE NATIVE ",assertions," / ",failures);quit(0 if failures.is_empty() else 1)
