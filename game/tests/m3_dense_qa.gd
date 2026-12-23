extends RefCounted
## Separate from the normal launcher. The *only* fixture grant is local battle.food.
const G=preload("res://tests/m1_g134_gallery.gd")
const Perf=preload("res://tests/m2_g134_gallery.gd")
const Store=preload("res://tests/m3_play_gallery.gd")

static func clock_frames(t,count:int)->Dictionary:
	var delta:Array=[];var m=t.app.model;var b:Dictionary=m.state.battle
	var last:=Time.get_ticks_usec();var peak:=0
	for i in count:
		await t.process_frame
		var now:=Time.get_ticks_usec();delta.append(float(now-last)/1000.0);last=now
		peak=maxi(peak,b.enemies.size())
	delta.sort()
	return {"frames":count,"p50_ms":delta[floori((count-1)*.5)],"p95_ms":delta[ceili((count-1)*.95)],
		"max_ms":delta[-1],"gt25ms":delta.filter(func(x):return x>25).size(),"gt50ms":delta.filter(func(x):return x>50).size(),"max_live_enemies":peak,
		"guards":b.guardians.size(),"viewport":str(t.root.size),"renderer":RenderingServer.get_video_adapter_name()}

static func run(t,kind:String)->void:
	var m=t.app.model;var v=t.app.main_view;var b:Dictionary=m.state.battle
	var ids:Dictionary={};var seen:Dictionary={}
	var cells:=Store.free_ids(m)
	var out:Dictionary={"fixture":"prep food=1000 (QA only); every unit bought through live viewport; no forced spawn","initial_free":cells.size(),"formation":kind,"checkpoints":[],"inspections":[]}
	b.food=1000;v.refresh()
	# First fill a cluster together so the 10th / 13th / 17th / 24th units
	# are adjacent to previously bought units rather than spread around the edge.
	cells.sort_custom(func(a,b_):return G.p(a).distance_squared_to(Vector2(460,292))<G.p(b_).distance_squared_to(Vector2(460,292)))
	var kinds=["bigmouth","longneck","healer","mushroom","bell","fog","deepseek","claude"] if kind=="mixed" else ["longneck"]
	for i in cells.size():
		var c:int=cells[i];var k:String=kinds[i%kinds.size()]
		var id:int=await Store.buy(t,k,c)
		if id<0:return
		t.verify(not seen.has(id),"unique paid instance "+str(id));seen[id]=1;ids[c]=id
		if i+1 in [9,10,12,13,16,17,24,cells.size()]:
			await G.tap(t,c,MOUSE_BUTTON_RIGHT)
			var actual:int=v.guard_tip.get_meta("m2_guard_id",-1) if is_instance_valid(v.guard_tip) else -1
			t.verify(actual==id,"inspect checkpoint "+str(i+1))
			v.close_guard_tip()
			out.checkpoints.append({"n":i+1,"free":m.m3_free_cells(),"food":b.food,"id":actual,"timing":await clock_frames(t,45)})
			await t.shot("05-army-%02d"%(i+1))
	t.verify(m.m3_free_cells()==0 and b.guardians.size()==cells.size(),"all initially legitimate cells filled")
	var prior:int=b.food;var n:int=b.guardians.size()
	var z:int=lay_pad(m,cells[0])
	t.verify(not m.place("bigmouth",z) and b.food==prior and b.guardians.size()==n,"one extra buy refuses without spending")
	t.verify(m.m1_recommend("bigmouth").is_empty(),"full ground has no fake recommendations")
	for scale_size in [Vector2i(1280,720),Vector2i(960,540)]:
		t.root.size=scale_size;m.state.settings.large_text=scale_size.x==960;v.refresh();await t.frames(9)
		for c in cells:
			if is_instance_valid(v.guard_tip):v.close_guard_tip()
			await G.tap(t,c,MOUSE_BUTTON_RIGHT)
			var actual:int=v.guard_tip.get_meta("m2_guard_id",-1) if is_instance_valid(v.guard_tip) else -1
			out.inspections.append({"cell":c,"size":str(scale_size),"expect":ids[c],"actual":actual})
			t.verify(actual==ids[c],"full formation per-foot inspect "+str(c)+" "+str(scale_size))
		v.close_guard_tip()
		out.checkpoints.append({"full_idle_at_size":str(scale_size),"timing":await clock_frames(t,60)})
		await t.shot("06-full-"+str(scale_size.x))
	var a:int=ids[cells[0]];var other:int=ids[cells[1]]
	t.verify(not m.swap_guardian(a,lay_pad(m,cells[1])),"dense failed swap leaves IDs unchanged")
	m.chosen_routes["bigmouth" if kind=="mixed" else "longneck"]="bigmouth_bump" if kind=="mixed" else "longneck_pierce"
	prior=b.food
	var paid:bool=m.train(m.quote(a)) and m.train(m.quote(a))
	t.verify(paid and b.food==prior-8 and m.tier(a)==2 and m.tier(other)==0,"independent 4+4 at full roster")
	var ret:int=m.recall_refund(m.unit(a));prior=b.food
	t.verify(m.recall(a) and b.food==prior+ret and m.m3_free_cells()==1,"no evolution refund and one free foot")
	v.refresh();await t.frames(3)
	var fresh:int=await Store.buy(t,"bigmouth" if kind=="mixed" else "longneck",cells[0])
	t.verify(fresh>=0 and fresh!=a and m.tier(fresh)==0 and m.m3_free_cells()==0,"refilled last foot is new tier 0 instance")
	t.root.size=Vector2i(1280,720);m.state.settings.large_text=false;v.refresh();await t.frames(5)
	await t.click_control(v.start)
	t.verify(b.phase=="battle","full formation WAVES via actual Start")
	if b.phase=="battle":
		for i in 5:
			out.checkpoints.append({"combat_frame":i,"timing":await clock_frames(t,42),"tick":b.tick})
			await t.shot("07-full-combat-%02d"%i)
		# Warm live fight; this separate timed section measures model.tick only.
		t.app.paused=true
		var tick_us:Array=[];var max_enemies:=0
		for step in 180:
			if b.phase!="battle":break
			var before_us:=Time.get_ticks_usec()
			m.tick()
			tick_us.append(Time.get_ticks_usec()-before_us)
			max_enemies=maxi(max_enemies,b.enemies.size())
			m.events.clear()
		if not tick_us.is_empty():
			tick_us.sort()
			out.model_tick={"count":tick_us.size(),"p50_us":tick_us[floori((tick_us.size()-1)*.50)],"p95_us":tick_us[ceili((tick_us.size()-1)*.95)],"max_us":tick_us[-1],"peak_enemies":max_enemies,"guards":b.guardians.size()}
	var f:=FileAccess.open(t.report_path.get_base_dir().path_join("dense.json"),FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(out,"\t"));f.close()
	t.opening.dense_summary={"filled":cells.size(),"inspections":out.inspections.size(),"checkpoints":out.checkpoints}
static func lay_pad(m,c:int)->int:return int(m.m1_layout().cell_to_pad[c])
