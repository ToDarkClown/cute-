extends SceneTree
const AppScene := preload("res://scenes/garden_guard/app.tscn")
const SceneTheme := preload("res://scripts/garden_guard/s5_scene_theme.gd")
const Scout := preload("res://scripts/garden_guard/s7_frontline_outpost.gd")
var app: Node
var checks:=0
var failures:Array=[]
func _initialize() -> void: run.call_deferred()
func ck(yes:bool,label:String) -> void:
	checks+=1
	if not yes:failures.append(label);push_error(label)
func frames(n:int) -> void:
	for _i in n:await process_frame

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





func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name()=="headless":quit(2);return
	app=AppScene.instantiate()
	root.add_child(app)
	var deadline:=Time.get_ticks_msec()+15000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<deadline:
		await process_frame
	if app.main_view==null:ck(false,"app ready");finish();return
	var m=app.model
	app.close_modal()
	for i in range(1,10):
		var id:="G%03d"%i
		if id not in m.state.profile.cleared:
			m.state.profile.cleared.append(id)
			m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	ck(await enter("G010"),"player selects G010 in campaign menu")
	var b:Dictionary=m.state.battle
	var view=app.main_view
	var actor=view.actor_layer.get_node_or_null("FrontlineScout")
	if actor==null:ck(false,"new scout appears");finish();return
	ck(actor.is_visible_in_tree() and actor.attack.resource_path.ends_with("dusk_attack.png"),"authored scout uses the same C art")
	ck(b.team_cap==4 and b.outpost.hp==42 and Scout.reward(b.outpost)==180 and b.outpost.lane==1,"G010 specific values and unmodified cap")
	await frames(3);await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	ck(img.save_png(args[0].get_base_dir().path_join("G010-frontline-player-entry.png"))==OK,"native player entry screenshot")
	ck(m.place("bigmouth",4),"real guard placement")
	view.refresh();view.start.pressed.emit();app.paused=true
	ck(b.phase=="battle","starts through actual guard button")
	for _i in range(320):
		if b.phase!="battle" or b.outpost.landed>0:break
		m.tick()
	ck(b.outpost.landed>0,"authored wave reaches front and real melee resolves")
	finish()
func finish() -> void:
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures},"  "));f.close()
	quit(0 if failures.is_empty() else 1)
