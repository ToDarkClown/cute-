extends "res://tests/s7_sluice_g124_native.gd"
const Threat=preload("res://scripts/garden_guard/s7_sluice_threat_preview.gd")
const Raid=preload("res://scripts/garden_guard/s7_counterraid.gd")

func labels()->String:
	var words:PackedStringArray=[]
	for n in app.modal.find_children("*","Label",true,false):words.append(n.text)
	return " / ".join(words)

func route_distance(pt:Vector2,raw:Array)->float:
	var d:=INF
	for i in range(1,raw.size()):
		var a:=Vector2(raw[i-1][0],raw[i-1][1]);var z:=Vector2(raw[i][0],raw[i][1])
		d=minf(d,Geometry2D.get_closest_point_to_segment(pt,a,z).distance_to(pt))
	return d

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name()!="headless":quit(2);return
	app=AppScene.instantiate();root.add_child(app)
	var end:=Time.get_ticks_msec()+20000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<end:await process_frame
	if app.main_view==null:ck(false,"formal application boot");finish();return
	app.close_modal()
	var m=app.model
	for j in range(1,301):
		var id:="G%03d"%j
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	var count:=0;var waves:=0;var short_waves:=0
	for id in m.campaign.ordered_ids:
		if not m.campaign.base_level(id).has("sluice_waves"):continue
		ck(m.start_mission(false,id),"official entry "+id)
		var b:Dictionary=m.state.battle
		if not m.Sluice.automatic(b):continue
		count+=1
		for index in b.balance_level.waves.size():
			b.wave=index
			var s:Dictionary=m.Sluice.schedule(b)
			var q:Array=m.wave_queue()
			if s.has("switch_tick"):continue
			var shells:Array=q.filter(func(e):return e.enemy=="shell_thrower")
			if shells.is_empty():continue
			waves+=1
			if int(s.open)==1:short_waves+=1
			var f:=Threat.build(b,q,b.route.pads)
			ck(f.next.is_empty(),id+" fixed branch only")
			for row in f.now:ck(int(row.lane)/2==int(s.open),id+" uses actual active outlet")
			for slot in b.route.pads.size():
				var target:Vector2=m.pad_position(slot)
				var in_reach:bool=shells.any(func(e):return route_distance(target,b.route.lanes[int(e.lane)%2+2*int(s.open)])<=m.Balance.SHELL_THROW_RANGE)
				if in_reach:ck(slot in f.now_pads,id+" every reachable shell pad "+str(slot))
			if id=="G152" and index==3:
				var changes:Array=[]
				for slot in b.route.pads.size():
					var t:Vector2=m.pad_position(slot);var wrong:=route_distance(t,b.route.lanes[0]);var correct:=route_distance(t,b.route.lanes[2])
					if correct<=196 and wrong>196:
						changes.append([slot,wrong,correct]);ck(slot in f.now_pads,"G152 real previously missing pad")
					if wrong<=196 and correct>196:ck(slot not in f.now_pads,"G152 remove false warning")
				ck(not changes.is_empty(),"G152 demonstrated old false negative")
				evidence["G152 W4 formerly missed pads [id,old distance,new distance]"]=changes
	ck(count==20 and short_waves>=11,"official rollout covers fixed short waves")
	evidence["catalog"]={"sluices":count,"fixed ranged waves":waves,"fixed short ranged waves":short_waves}
	for id in ["G222","G152","G006"]:
		ck(await enter(id),id+" through picker")
		var b:Dictionary=m.state.battle
		if id=="G222" or id=="G152":b.wave=3
		app.s4_menu.wave_details()
		var words:=labels()
		if id!="G006":
			ck(words.contains("北门入口") and words.contains("南门入口") and not words.contains("入口 3") and not words.contains("入口 4"),id+" two real entrances")
			var gate_labels:Array=m.Sluice.titles(b)
			ck(words.contains("当前通往「"+str(gate_labels[m.Sluice.destination(b)])+"」"),id+" current route")
			if id=="G222":ck(words.contains("13.6 秒后") and words.contains("「"+str(gate_labels[0])+"」"),"G222 W4 correct upcoming route")
		app.close_modal();app.s4_menu.facilities(0)
		words=labels()
		ck(words.contains("不分来路")==(id!="G006"),id+" correct facility scope")
		app.close_modal()
	ck(await enter("G124"),"switch wave through picker")
	var b:Dictionary=m.state.battle;b.wave=2
	var queue:Array=m.wave_queue()
	var f:=Threat.build(b,queue,b.route.pads)
	ck(not f.now.is_empty() and not f.next.is_empty(),"real switch wave offers both potential routes")
	# Synthetic before/after fork boundary atop official route, without running/saving a live wave.
	var live:Dictionary=b.duplicate(true)
	live.phase="battle";live.tick=int(m.Sluice.schedule(b).switch_tick)-1;live.spawn_cursor=queue.size()
	var d:float=m.Sluice.fork_distance(b,0)+5
	var passed:Dictionary={"id":1,"actor":"shell_thrower","lane":0,"hp":8,"distance":0.0}
	var approaching:Dictionary={"id":2,"actor":"shell_thrower","lane":0,"hp":8,"distance":30.0}
	m.Sluice.spawn_auto(live,passed,{})
	m.Sluice.spawn_auto(live,approaching,{})
	m.Sluice.advance_auto(live,passed,d);passed.distance=d
	live.tick+=2
	m.Sluice.advance_auto(live,passed,d+5);passed.distance=d+5
	live.enemies=[passed,approaching]
	ck(passed.sluice_committed and passed.lane==0 and not approaching.sluice_committed,"production fork handler preserves committed enemy")
	f=Threat.build(live,queue,b.route.pads)
	var lanes:Array=f.now.map(func(v):return v.lane)
	ck(lanes.has(0) and lanes.has(2) and f.next.is_empty(),"old committed route and new outlet coexist, no phantom future")
	evidence["post-switch mixed fixture lanes"]=lanes
	for side in ["north","south"]:
		if not await enter("G270"):ck(false,"G270 formal picker");finish();return
		b=m.state.battle;b.wave=Raid.wave_index(b);b.grown_waves=range(int(b.wave))
		app.main_view.refresh()
		var ui=app.main_view.raid_overlay
		if not is_instance_valid(ui):ck(false,"raid overlay exists");finish();return
		ck(ui.north.visible and ui.south.visible,"both choices visible")
		var north:String=ui.north.get_node("ChoiceEffect").text
		var south:String=ui.south.get_node("ChoiceEffect").text
		ck(north.contains("果壳投手×1") and north.contains("烤栗鼠×1"),"G270 mixed button exact counts")
		ck(south.contains("掘地小鼹鼠×2"),"G270 south button exact counts")
		for card in [ui.north,ui.south]:
			var caption:Label=card.get_node("ChoiceEffect")
			var font:Font=caption.get_theme_font("font")
			var width:float=font.get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.get_theme_font_size("font_size")).x
			ck(caption.position.x+width<=card.size.x-2,"full per-species count fits in actual button")
		evidence["G270 visible cards"]=[north,south]
		var before:Array=m.wave_queue().duplicate(true)
		var btn:Button=ui.north if side=="north" else ui.south
		btn.pressed.emit()
		ck(m.state.battle.get("counterraid_order","")==side and m.wave_queue()==before,"normal dispatch press holds queue")
		ui._process(3.0)
		ck(m.state.battle.counterraid_choice==side and m.wave_queue().size()==before.size()-2 and m.wave_queue()==before.filter(func(r):return r.get("counterraid_group","")!=side),"actual dispatch removes exactly advertised group, not regulars")
		if side=="north":ck(await enter("G269"),"fresh departure for alternate choice")
	finish()
