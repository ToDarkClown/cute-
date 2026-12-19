extends SceneTree
const AppScene := preload("res://scenes/garden_guard/app.tscn")
const SceneTheme := preload("res://scripts/garden_guard/s5_scene_theme.gd")
const Scout := preload("res://scripts/garden_guard/s7_frontline_outpost.gd")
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



func picture(label:String) -> void:
	var view=app.main_view
	view.refresh()
	view.sync_actors()
	await frames(3)
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var actor=view.actor_layer.get_node_or_null("FrontlineScout")
	if actor:
		var logical: Rect2=actor.get_global_transform_with_canvas()*Rect2(-47,-83,94,111)
		var pixel_scale:=Vector2(img.get_size())/Vector2(view.get_viewport_rect().size)
		var bb:=Rect2(logical.position*pixel_scale,logical.size*pixel_scale)
		evidence[label]={"pixels":[bb.position.x,bb.position.y,bb.size.x,bb.size.y],"clock":app.model.state.battle.outpost.clock,"frame":actor.frame(app.model.state.battle.outpost),"health":app.model.state.battle.outpost.hp}
		var crop:=img.get_region(Rect2i(bb).intersection(Rect2i(Vector2i.ZERO,img.get_size())))
		ck(crop.save_png(path.path_join(label+"_detail.png"))==OK,"native detail "+label)
	ck(img.save_png(path.path_join(label+".png"))==OK,"native scene "+label)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args or DisplayServer.get_name()=="headless":
		quit(1);return
	path=args[0].get_base_dir()
	app=AppScene.instantiate()
	root.add_child(app)
	var deadline:=Time.get_ticks_msec()+18000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<deadline:
		await process_frame
	if app.main_view==null:
		ck(false,"main view initialized");finish();return
	app.close_modal()
	for i in range(1,28):
		var id:="G%03d"%i
		if id not in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(id)
			app.model.unlock_clear(id)
	app.model.install_campaign_recruits(app.model.state.profile)
	if not await enter("G028"):
		ck(false,"open G028 from chapter/visit selector");finish();return
	ck(true,"normal campaign entry")
	var view=app.main_view
	var m=app.model
	var b:Dictionary=m.state.battle
	var s:Dictionary=b.outpost
	var actor=view.actor_layer.get_node_or_null("FrontlineScout")
	if actor==null:
		ck(false,"outpost actor visible");finish();return
	ck(actor.is_visible_in_tree() and actor.position.distance_to(Scout.point(m)+actor.FOOT_OFFSET)<0.1 and view.actor_layer.y_sort_enabled,"projected route point and y sorting")
	ck(actor.attack!=null and actor.attack.get_size()==Vector2(960,160) and actor.attack.resource_path.ends_with("dusk_attack.png"),"real attack atlas loaded")
	ck(actor.death!=null and actor.death.get_size()==Vector2(960,160) and actor.death.resource_path.ends_with("dusk_death.png"),"real death atlas loaded")
	m.equip_tools(["radish_decoy",""])
	await picture("01-ready")
	var battle_info: Button=view.find_child("BattleInfo",true,false)
	battle_info.pressed.emit()
	await frames(5)
	var rule_visible:=false
	for item in app.modal.find_children("*","Label",true,false):
		if "自己回 9 点血" in item.text and "医师和萝卜汤都治不了它" in item.text:
			rule_visible=item.is_visible_in_tree()
	ck(rule_visible,"between-wave self-recovery rule appears through the real Battle Info button")
	await picture("01-healing-rules")
	app.close_modal()
	var formation:Array=[["longneck",7],["bigmouth",3],["healer",2],["longneck",9],["bigmouth",6],["longneck",10]]
	var shown_hit:=false;var shown_fall:=false;var shown_rest:=false;var shown_heal:=false;var ticks:=0;var loops:=0
	while b.phase not in ["victory","defeat"] and loops<50000:
		loops+=1
		match b.phase:
			"prep":
				for i in b.plots.size():
					if m.mature(i):m.farm(i)
					if b.plots[i]<0:m.farm(i)
				for pair in formation:m.place(pair[0],pair[1])
				if ticks==0:
					app.close_modal()
					view.refresh()
					view.start.pressed.emit()
					app.paused=true
					ck(b.phase=="battle","start via normal HUD button")
					if b.phase!="battle":break
				elif not m.start_wave():break
			"battle":
				m.tick();ticks+=1
				if not shown_heal and b.phase!="battle" and s.get("recovery_amount",0)>0:
					await picture("02b-after-wave-recovery")
					shown_heal=actor.recovery_ping>0 and actor.recovery_gain==Scout.REST_HP
				if not shown_hit and s.hp>0 and s.landed>0 and actor.frame(s)==3:
					await picture("02-contact");shown_hit=true
				if not shown_fall and s.hp<=0 and actor.frame(s) in [2,3]:
					await picture("03-fall");shown_fall=true
				if not shown_rest and s.hp<=0 and actor.frame(s)==5:
					await picture("04-straw");shown_rest=true
					var saved_size:Vector2i=root.size
					root.size=Vector2i(960,540)
					await frames(5)
					await picture("05-small-straw")
					ck(root.size==Vector2i(960,540),"small 960x540 native client")
					root.size=saved_size
					await frames(4)
			"reward":
				if not m.choose_upgrade(b.candidates[0],b.reward_queue[0].source):break
			_:break
		if loops%160==0:await process_frame
	ck(shown_hit and shown_fall and shown_rest,"native contact, fall and final sprite on authored wave timeline")
	ck(shown_heal,"successful wave gives localized self-recovery feedback")
	ck(b.phase=="victory" and b.hp>0 and s.hp==0,"main victory remains available without outpost")
	evidence.simulation={"ticks":ticks,"phase":b.phase,"granary":b.hp,"outpost":s.hp}
	app.paused=false
	ck(await enter("G027"),"G027 via chapter/visit selector")
	ck(not app.model.state.battle.has("outpost") and app.main_view.actor_layer.get_node_or_null("FrontlineScout")==null,"adjacent stage has no actor")
	if m.equip_tools(["radish_decoy",""]):
		app.main_view.refresh()
		app.close_modal()
		if m.state.battle.plots.size()>0 and m.mature(0):m.farm(0)
		m.place("bigmouth",0)
		app.main_view.refresh()
		app.main_view.start.pressed.emit()
		app.paused=true
		app.use_tool_slot(0)
		var anchor:=Vector2.ZERO
		for x in range(200,740,12):
			for y in range(75,440,12):
				var p:=Vector2(x,y)
				if not app.main_view.skill_aim_pick(p).is_empty():
					anchor=p
					break
			if anchor!=Vector2.ZERO:break
		if anchor!=Vector2.ZERO and app.skill_aim_active():
			app.aim_click(anchor)
			var record:Dictionary=m.state.battle.get("skill_straw",{})
			if not record.is_empty():
				await picture("06-active-decoy")
				evidence["active_skill"]={"actor":"radish_decoy","x":record.x,"y":record.y,"level":"G027"}
	finish()
func finish() -> void:
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":assertions,"failures":failures,"evidence":evidence},"  "));f.close()
	print("OUTPOST NATIVE ",assertions," / ",failures)
	quit(0 if failures.is_empty() else 1)
