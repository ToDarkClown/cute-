extends "res://tests/s7_sluice_phase2_biome_native.gd"
# Same live controls and blocker computation as the player HUD, without opening a window.
# Native cropped renders for three representative layouts are retained separately.
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args or args.size()<2:quit(2);return
	path=args[0].get_base_dir();app=AppScene.instantiate();root.add_child(app)
	var deadline:=Time.get_ticks_msec()+25000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<deadline:await process_frame
	if app.main_view==null:ck(false,"app opens");finish();return
	var m=app.model
	app.close_modal()
	m.state.profile.cleared.assign(m.campaign.predecessors("G300"));m.install_campaign_recruits(m.state.profile)
	var ids:=[]
	for id in m.campaign.ids():
		if not m.level(id).get("sluice_waves",[]).is_empty():ids.append(id)
	ck(ids.size()==20,"all 20 actual automatic gate catalogs")
	for id in ids+["G293"]:
		var live:bool=m.start_mission(false,id)
		ck(live,"fresh selected "+id)
		if not live:continue
		var v=app.main_view
		v.rebuild();v.refresh();var b:Dictionary=m.state.battle
		var phase:Control=v.get_node("SceneStatusTag")
		var ph:=Rect2(phase.position-v.board.position,phase.size)
		var pv:Rect2=v.throw_preview.get_rect()
		if id=="G293":
			ck(phase.position==v.SCENE_TAG_RECT.position,"ordinary stage restores default phase card")
			continue
		var blocked:Array=[]
		for i in b.route.pads.size():
			var p:Vector2=m.pad_position(i)
			var guard_box:=Rect2(p-Vector2(37,82),Vector2(74,102))
			if guard_box.intersects(ph) or guard_box.intersects(pv):blocked.append(i)
		ck(blocked.is_empty(),id+" actual cards outside every guardian envelope")
		ck(not ph.intersects(pv),id+" actual forecast and phase cards do not collide")
		evidence[id]={"phase":str(ph),"forecast":str(pv),"overlaps":blocked}
	finish()
