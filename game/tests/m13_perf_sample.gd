extends RefCounted
## Short real-windows checks outside the G143 pressure suite. No injected grain or enemy stats.
const Factory=preload("res://scripts/garden_guard/m13/packet.gd")
const Boundary=preload("res://tests/m45_qualification.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const Grid=preload("res://tests/m1_g134_gallery.gd")
static func wave_index(m)->int:
	if m.m3_level_id()!="G200":return 0
	for wi in m.level().waves.size():
		for s:Dictionary in m.level().waves[wi].spawns:
			if s.get("boss",false):return wi
	return -1
static func deploy(m,wi:int)->Array:
	Boundary.selected_wave_boundary(m,wi)
	var b:Dictionary=m.state.battle;var tx:Array=[]
	var cells:Array=Shop.free_ids(m);var origin:Vector2=m.centerline({"lane":0,"distance":minf(180.,m.path_length(0)*.3)})
	cells.sort_custom(func(a,b_):
		var x:float=Grid.p(a).distance_squared_to(origin);var y:float=Grid.p(b_).distance_squared_to(origin)
		return x<y if x!=y else a<b_)
	for role in ["longneck","bigmouth","healer","mushroom","claude","fog","bigmouth"]:
		if not m.can_recruit(role) or cells.is_empty():continue
		var prior:int=b.food;var cell:int=cells[0]
		if m.place(role,m.m1_layout().cell_to_pad[cell]):
			cells.pop_front();tx.append([role,cell,prior,b.food])
	return tx
static func snapshot(m)->String:
	var b:Dictionary=m.state.battle
	var bytes:=var_to_bytes([b.tick,b.phase,b.enemies,b.guardians,b.goal,b.food,b.get("warehouse_hp",-1),b.spawn_cursor,b.pending,b.get("projectiles",[]),b.get("sluice_auto",{}),m.route_events,m.events])
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
static func metrics(a:Array)->Dictionary:
	if a.is_empty():return {}
	var q:=a.duplicate();q.sort()
	return {"n":q.size(),"p50":q[ceili((q.size()-1)*.5)],"p95":q[ceili((q.size()-1)*.95)],"p99":q[ceili((q.size()-1)*.99)]}
static func run(t)->void:
	if t.app.model.m3_level_id()=="G143" and OS.get_environment("M13_MESH_PROBE")=="1":
		await load("res://tests/m13_flower_compare.gd").run(t,24);return
	var actual=t.app.model;var gid:String=actual.m3_level_id();var wi:=wave_index(actual)
	if wi<0:t.verify(false,"real scheduled boss wave missing");return
	var packet:Dictionary=t.transport()
	var traces:Array=[];var purchases:Array=[];var bins:Array=[]
	for fast in [false,true]:
		var m=Factory.model(packet.c,packet.p)
		if m==null:t.verify(false,"candidate comparison could not load");return
		m.m13_perf_on=fast
		purchases.append(deploy(m,wi))
		if not m.start_wave():t.verify(false,"normal grain sampled wave could not start");return
		var hashes:Array=[];var us:Array=[]
		for k in 180:
			if m.state.battle.phase!="battle":break
			var before:=Time.get_ticks_usec();m.tick();us.append(Time.get_ticks_usec()-before)
			hashes.append(snapshot(m))
		traces.append(hashes);bins.append(metrics(us))
	var same:bool=traces[0]==traces[1] and traces[0].size()>=30 and purchases[0]==purchases[1]
	t.verify(same,"normal-grain fixed-input model original/optimized exact every tick "+gid)
	if not same:
		var idx:=-1
		for i in mini(traces[0].size(),traces[1].size()):
			if traces[0][i]!=traces[1][i]:idx=i;break
		t.opening.m13_trace_failure={"first_difference_tick_index":idx,"steps":[traces[0].size(),traces[1].size()]}
		return
	var app=t.app;var v=app.main_view;var tx:=deploy(actual,wi)
	t.verify(tx==purchases[1] and tx.size()>0,"same actual native legal purchases; no injected starting food")
	v.rebuild();v.sync_actors();await t.frames(8)
	app.paused=false;app.set_process(true);await t.click_control(v.start)
	var b:Dictionary=actual.state.battle;var rows:Array=[];var adv:Array=[];var max_enemies:=0;var lanes:Dictionary={}
	var seen_boss:=false;var start_cart:float=b.goal.get("cart",{}).get("distance",0.)
	var prior_time:=Time.get_ticks_usec();var prior_tick:int=b.tick;var begin:=Time.get_ticks_msec()
	while b.phase=="battle" and Time.get_ticks_msec()-begin<20000:
		await t.process_frame
		var at:=Time.get_ticks_usec();var elapsed:=float(at-prior_time)/1000;prior_time=at
		var active:bool=false
		for e:Dictionary in b.enemies:
			active=true;lanes[str(e.lane)]=true
			if e.has("boss"):seen_boss=true
		if active:
			rows.append(elapsed);max_enemies=maxi(max_enemies,b.enemies.size())
			if b.tick!=prior_tick:adv.append(elapsed)
		prior_tick=b.tick
		if rows.size()>=90 and b.tick>=(160 if gid=="G200" else 100):break
	await t.shot("m13-live-sample-"+gid)
	t.verify(rows.size()>=30 and (gid!="G200" or seen_boss),"live active native frames and real scheduled boss on boss scene")
	t.opening["m13_sample"]={"gid":gid,"wave":wi+1,"source_model":actual.get_script().resource_path,"fast":actual.m13_perf_on,"purchases":tx,"scope":"normal opening food, selected experimental boundary; not a victory / human QA","trace_each_tick":traces[1],"exact_model_ticks":traces[1].size(),"model_us_ab":bins,"native_frame_ms":metrics(rows),"advancing_ms":metrics(adv),"raw_wall_ms":rows,"peak_enemies":max_enemies,"lanes":lanes.keys(),"seen_boss":seen_boss,"cart_distance_delta":float(b.goal.get("cart",{}).get("distance",0.))-start_cart,"phase":b.phase,"last_tick":b.tick}
