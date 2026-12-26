extends RefCounted
## Ordinary native interaction: current candidate reads its frozen scene and actual model.
const Grid = preload("res://tests/m1_g134_gallery.gd")
const Shop = preload("res://tests/m3_play_gallery.gd")
const Policy = preload("res://tests/m32_test_policy.gd")
static func run(t)->void:
	var app=t.app;var m=app.model;var v=app.main_view;var b:Dictionary=m.state.battle
	var lay:Dictionary=m.m1_layout();var data:Dictionary=m.held_candidate
	var kind:String=str(data.goal.get("special",{}).get("kind",data.brief.goal_kind))
	var proof={"qid":data.qid,"id":data.id,"kind":kind,"start_food":b.food,"scope":"native window / normal food / actual UI, not manual acceptance","roles":[]}
	t.verify(DisplayServer.get_name()!="headless" and not v.m1_grid_visible(),"real native scene; default hidden deployment grid")
	t.verify(b.phase=="prep" and m.m3_free_army() and m.m2_fixed_formation(),"actual preparation, free roster and fixed formation")
	if v.has_method("q_roof_badge_receipt") and str(data.brief.goal_kind)!="dual":
		var fit:Dictionary=v.q_roof_badge_receipt()
		var hits:Array=[]
		for item:Dictionary in fit.get("overlaps",[]):hits.append([item.type,item.cell])
		proof["roof_badge"]={"center":str(fit.get("center")),"base":str(fit.get("base")),"box":str(fit.get("box")),"overlaps":hits}
		if data.id=="Q15-A":
			var seal_ok:=false
			for obst:Dictionary in fit.get("obstacles",[]):
				if obst.type=="seal" and int(obst.cell)==88:seal_ok=not Rect2(fit.box).intersects(obst.rect)
			t.verify(seal_ok and hits.is_empty(),"warehouse head plate no longer covers seal 88 or another critical label")
	await t.shot("batch3-01-scenery")
	# Trial v4 targeted UI receipts (Q09-A new seals, Q25/outpost reward banner)
	if data.id=="Q09-A" and m.range_mode=="trial_60":
		t.verify(m.m1_cell_state(39)=="sealed" and m.m1_cell_state(78)=="sealed" and m.m1_cell_state(69)=="free" and m.m1_cell_state(86)=="free","Q09-A Trial v4 seals moved to 39/78 and released 69/86")
		proof["q09a_seals"]={"39":m.m1_cell_state(39),"78":m.m1_cell_state(78),"69":m.m1_cell_state(69),"86":m.m1_cell_state(86),"high79":m.m1_cell_state(79)}
	if kind=="sluice" and v.q05_cue_cache!=null:
		var g_cue:Dictionary=v.q05_cue_cache.geometry(m,b,m.Sluice.destination(b))
		var t_rects:Array=v.q05_cue_cache._treasure_rects(m)
		var plate_hits:Array=[]
		for ei in g_cue.approaches.size():
			var bg:Rect2=g_cue.approaches[ei].bg
			for tr:Rect2 in t_rects:
				if bg.intersects(tr):plate_hits.append([ei,str(bg),str(tr)])
		t.verify(plate_hits.is_empty(),"sluice North/South gate plate does not overlap any treasure footprint")
		proof["sluice_gate_plates"]={"approaches":g_cue.approaches.map(func(x):return {"bg":str(x.bg),"shifted":x.shifted}),"overlaps":plate_hits}
	if kind=="outpost" and is_instance_valid(v.outpost_banner):
		await t.frames(4)
		var ob_prep:Dictionary=v.outpost_banner.state_receipt()
		t.verify(bool(ob_prep.visible) and bool(ob_prep.expanded) and int(ob_prep.status.reward)>0,"outpost reward banner visible & expanded in first prep with dynamic reward")
		proof["outpost_banner_prep"]=ob_prep
		await t.shot("batch3-01b-outpost-banner-prep")
	var switch=v.find_child("M3PreviewSwitch",true,false)
	if not is_instance_valid(switch):t.verify(false,"preview control missing");return
	for mode:String in ["paths","occupancy","range","scene"]:
		await t.click_control(switch)
		t.verify(v.preview_mode==mode,"real preview button "+mode)
		if mode in ["paths","occupancy"]:await t.shot("batch3-02-"+mode)
	for i:int in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var last_cell:=-1;var last_id:=-1
	for actor:String in ["longneck","bigmouth","mushroom","healer"]:
		if not m.can_recruit(actor) or int(b.food)<int(m.definition(actor).cost):continue
		var pad:int=Policy.score_pad(m,actor,"spread",0)
		if pad<0:continue
		var cell:int=lay.pad_to_cell[pad];var prior:int=b.food
		var new_id:int=await Shop.buy(t,actor,cell)
		if new_id<0:return
		last_cell=cell;last_id=new_id
		var g:Dictionary=m.unit(new_id);var r:float=float(m.guardian_stats(g).radius)
		proof.roles.append({"id":new_id,"actor":actor,"foot":cell,"paid":prior-b.food,"actual_radius":r})
		if proof.roles.size()>=2:break
	if last_cell<0:t.verify(false,"no normal-grain purchase");return
	await Grid.tap(t,last_cell)
	t.verify(v.m3_inspect_id==last_id and not is_instance_valid(v.guard_tip),"left selects actual foot range only")
	await t.shot("batch3-03-range")
	await Grid.tap(t,last_cell,MOUSE_BUTTON_RIGHT)
	t.verify(is_instance_valid(v.guard_tip),"right opens actual compact attributes")
	v.close_guard_tip()
	await t.click_control(v.start)
	t.verify(b.phase=="battle","native start first wave")
	if b.phase!="battle":return
	var expected:Array=m.wave_queue().duplicate(true)
	t.verify(expected.size()>=15,"effective direct spawn queue floor")
	var seen:Dictionary={};var peak:=0;var frames:Array=[];var until:=Time.get_ticks_msec()+8500;var last:int=0
	while b.phase=="battle" and Time.get_ticks_msec()<until:
		await t.frames(2)
		for e:Dictionary in b.enemies:seen[int(e.lane)]=true
		peak=maxi(peak,b.enemies.size())
		if b.enemies.size()>=2 and (frames.is_empty() or (b.tick-last>=26 and frames.size()<3)):
			last=b.tick
			frames.append({"tick":b.tick,"live":b.enemies.size(),"lane_ids":seen.keys()})
			await t.shot("batch3-04-live-%d"%frames.size())
		if frames.size()>=3:break
	t.verify(peak>0 and not frames.is_empty(),"actual enemies and consecutive native battle frames")
	proof["expected_count"]=expected.size();proof["peak_observed"]=peak;proof["frames"]=frames;proof["seen_lanes"]=seen.keys();proof["actual_food"]=b.food
	if kind=="outpost" and b.has("outpost"):
		if is_instance_valid(v.outpost_banner):
			await t.frames(4)
			var ob_bat:Dictionary=v.outpost_banner.state_receipt()
			t.verify(bool(ob_bat.pill_visible) and not bool(ob_bat.expanded),"outpost reward banner folds to compact pill in battle")
			proof["outpost_banner_battle"]=ob_bat
			v.outpost_banner.open_pinned();await t.frames(3)
			t.verify(bool(v.outpost_banner.state_receipt().expanded),"clicking outpost pill/scout re-opens reward explanation")
			await t.shot("batch3-04b-outpost-banner-reopened")
			v.outpost_banner.toggle_pinned();await t.frames(2)
		# A real paid W1, then step the real model to the resolved strike so the exact frame is visible.
		t.app.set_process(false)
		var post:Dictionary=b.outpost;var strike:Dictionary={}
		for draw_step in 2100:
			if b.phase!="battle":break
			var before:int=post.landed;var stamp:int=b.tick
			m.events.clear();m.tick()
			if post.landed<=before:continue
			v.refresh();v.sync_actors();t.app.dispatch_battle_events(b.wave,stamp);await t.frames(2)
			strike={"tick":b.tick,"lane":post.lane,"hp":post.hp,"face":post.face,"landed":post.landed,"position":str(m.enemy_position({"lane":post.lane,"distance":post.at}))}
			await t.shot("batch3-05-outpost-impact");break
		proof["controlled_frame_ordinary_w1_strike"]=strike
		t.verify(not strike.is_empty(),"real outpost landed a strike on the ordinary paid first wave")
	t.opening["batch3_window"]=proof

