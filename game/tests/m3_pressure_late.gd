extends RefCounted
## Model-seeded formation comparison, not a player economy run. Same stage, seed,
## H queue and cells for both rosters. Walks through all previous waves untouched.
const G=preload("res://tests/m1_g134_gallery.gd")
const Store=preload("res://tests/m3_play_gallery.gd")
const M32Perf=preload("res://tests/m32_perf_clock.gd")
const Clock=preload("res://tests/m3_dense_qa.gd")
static func run(t,kind:String)->void:
	var m=t.app.model;var app=t.app;var v=app.main_view;var b:Dictionary=m.state.battle
	app.paused=true
	var cells:=Store.free_ids(m)
	cells.sort_custom(func(a,b_):return G.p(a).distance_squared_to(G.p(67))<G.p(b_).distance_squared_to(G.p(67)))
	var roster:=["bigmouth","longneck","healer","mushroom","bell","fog","deepseek","claude"] if kind=="mixed" else ["longneck"]
	var out:={"fixture":"rich 1000 grain; legal placement, model time accelerated only on completed approach waves. Native renderer/combat clock timed at W5","style":kind,"prep":[],"approach":[],"combat":[]}
	var natural:bool=kind=="natural"
	var count:int=0 if natural else mini(cells.size(),int(t.option("--pressure-size=","24")))
	var low:="--m32-low" in OS.get_cmdline_user_args()
	var wi:int=0 if low else (5 if natural else 4)
	var budget:int=b.food
	if not natural and not low:b.food=1000
	elif low:roster=["bigmouth","healer","bigmouth","healer"]
	else:out.fixture="natural C grain only; model hands and normal harvest before each wave; no edited food or instance state"
	for i in count:
		var c:int=cells[i];var a:String=roster[i%roster.size()];var p:int=m.m1_layout().cell_to_pad[c]
		if i+1 in [10,13,17,24,count]:
			v.refresh();await t.frames(2)
			if await Store.buy(t,a,c)<0:return
		else:
			var n:int=b.guardians.size();var cash:int=b.food
			t.verify(m.place(a,p) and b.guardians.size()==n+1 and b.food==cash-int(m.definition(a).cost),"model pays real placement "+str(c))
		if i+1 in [9,17,24,count]:
			v.refresh();v.sync_actors();await t.frames(5)
			out.prep.append(await Clock.clock_frames(t,36))
	if not natural:t.verify(m.m3_free_cells()==cells.size()-count,"initial pressure roster uses exactly "+str(count)+" legal cells")
	await t.shot("pressure-natural-start" if natural else "pressure-rich-prepare")
	for wave in wi:
		if natural:natural_prep(t)
		var planned:Array=m.wave_queue()
		if b.phase!="prep" or not m.start_wave():t.verify(false,"H staging failed at "+str(wave));return
		var peak:=0
		for step in 3600:
			if b.phase!="battle":break
			m.tick();peak=maxi(peak,b.enemies.size());m.events.clear()
		for n in 8:
			if b.phase!="reward":break
			var choices:Array=m.current_route_options()
			if choices.is_empty():choices=b.candidates
			if choices.is_empty() or not m.choose_upgrade(choices[0],b.reward_queue[0].source):break
		if b.phase=="goal":m.complete_goal()
		out.approach.append({"wave":wave+1,"phase":b.phase,"hp":b.hp,"peak":peak,"roster":b.guardians.size(),"food":b.food,"direct_count":planned.size(),"queue_sha256":JSON.stringify(planned).sha256_text()})
	if b.phase!="prep" or b.wave!=wi:t.verify(false,"earlier waves not survived without assistance");t.opening.late_pressure=out;return
	if natural:natural_prep(t)
	var actual_queue:Array=m.wave_queue()
	out.active_queue_digest=JSON.stringify(actual_queue).sha256_text();out.active_queue_count=actual_queue.size();out.measurement_version=3
	out.wave_floor_active=bool(m.campaign.wave_floor);out.actual_switches=OS.get_cmdline_user_args();out.scenario_revision=m.m1_layout().revision;out.scenario_sample=m.m3_sample;out.scenario_band=m.m3_band
	out.authored_wave_counts=m.state.battle.balance_level.waves.map(func(w):return w.spawns.size())
	if out.wave_floor_active:t.verify(actual_queue.size()>=15 and out.approach.all(func(row):return row.direct_count>=15),"current floor on all measured/approach queues")
	out.open_formation=b.guardians.map(func(g):return [int(g.id),str(g.actor),int(g.pad),int(g.hp),int(m.tier(g.id))]);out.starting_grain=budget;out.measured_roster=b.guardians.size();out.measured_open_food=b.food
	v.rebuild();await t.frames(4);app.paused=false
	await t.click_control(v.start)
	var expected:int=actual_queue.size()
	t.verify(b.phase=="battle" and b.wave==wi and m.wave_queue().size()==expected and JSON.stringify(m.wave_queue()).sha256_text()==out.active_queue_digest,"actual preview queue unchanged on real battle start")
	if low:out.fixture="ordinary W1 low-density: four real paid guards, no added grain, not a full-stage clear"
	var before_hp:int=b.hp
	var presenter=t.app.get_node_or_null("ReworkPresentation")
	var peak:=0;var frames_at:=0;var last:=Time.get_ticks_usec();var deltas:Array=[];var screen_counts:=[]
	var benchmark:="--m32-counter" in OS.get_cmdline_user_args()
	var m32_rows:Array=[];M32Perf.measured=benchmark;M32Perf.reset()
	var begin:=Time.get_ticks_msec();var snap:=0
	var start_tick:int=b.tick;var prev_tick:int=b.tick;var stepped:Array=[]
	while b.phase=="battle" and Time.get_ticks_msec()-begin<11000:
		await t.process_frame
		var now:=Time.get_ticks_usec();var dt:=(now-last)/1000.0;last=now
		peak=maxi(peak,b.enemies.size())
		if b.enemies.size()>=1:
			deltas.append(dt);screen_counts.append(b.enemies.size())
			if b.tick>prev_tick:stepped.append(dt)
		if benchmark:
			if b.enemies.size()>=1:
				m32_rows.append([int(b.tick),int(b.enemies.size()),snappedf(dt,.001),int(b.tick)>prev_tick,M32Perf.bins.duplicate(),
					int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
					int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),int(Performance.get_monitor(Performance.MEMORY_STATIC)),int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),presenter.guardian_fx.active.size() if is_instance_valid(presenter) and is_instance_valid(presenter.guardian_fx) else 0,b.get("projectiles",[]).size()])
			M32Perf.reset()
		if b.phase=="battle":prev_tick=b.tick
		if not benchmark and b.enemies.size()>=1 and frames_at%23==0 and snap<5:
			await t.shot("pressure-w%02d-%02d"%[wi+1,snap]);snap+=1;last=Time.get_ticks_usec()
		frames_at+=1
	M32Perf.measured=false;M32Perf.reset()
	if benchmark:
		var pf:=FileAccess.open(t.report_path.get_base_dir().path_join("native-frames.json"),FileAccess.WRITE)
		if pf:pf.store_string(JSON.stringify(m32_rows));pf.close()
		out["conditions"]={"timing":"--m32-timing" in OS.get_cmdline_user_args(),"optimized":M32Perf.enabled,"viewport":str(t.root.size),"gpu":RenderingServer.get_video_adapter_name(),"captures_in_timed_window":0,"frame_fields":["tick","live_enemies","wall_ms","advanced","named_cpu_us","drawcalls","primitives","nodes","static_bytes","vram_bytes","rework_fx","model_projectiles"]}
	out.combat={"native_rendered_frames":frames_at,"frames_with_enemies":deltas.size(),"peak_enemies":peak,"frame_counts":screen_counts,"wave":wi+1,"start_hp":before_hp,"final_hp":b.hp}
	out.combat["native_tick_range"]=[start_tick,prev_tick];out.combat["tick_advancing_live_frames"]=stepped.size()
	if not stepped.is_empty():
		stepped.sort();out.combat["advance_frame_p50_ms"]=stepped[floori((stepped.size()-1)*.5)];out.combat["advance_frame_p95_ms"]=stepped[ceili((stepped.size()-1)*.95)]
	t.verify(not deltas.is_empty() and not stepped.is_empty() and peak>0,"actual H mobs present while rendering")
	if not deltas.is_empty():
		deltas.sort();var k:=deltas.size()
		out.combat["p50_ms"]=deltas[floori((k-1)*.5)];out.combat["p95_ms"]=deltas[ceili((k-1)*.95)]
		out.combat["gt25ms"]=deltas.filter(func(x):return x>25).size()
		out.combat["gt50ms"]=deltas.filter(func(x):return x>50).size()
	# If the natural fight finished during timing, start the equally real last
	# wave rather than measuring empty preparation ticks.
	app.paused=true
	if b.phase!="battle":
		for n in 8:
			if b.phase!="reward":break
			var opts:Array=m.current_route_options()
			if opts.is_empty():opts=b.candidates
			if opts.is_empty() or not m.choose_upgrade(opts[0],b.reward_queue[0].source):break
		if b.phase=="prep":m.start_wave()
	var micros:Array=[];var model_peak:=0
	for step in 480:
		if b.phase!="battle":break
		var has_units:bool=not b.enemies.is_empty()
		var start_us:=Time.get_ticks_usec()
		m.tick()
		var diff:=Time.get_ticks_usec()-start_us
		if has_units or not b.enemies.is_empty():micros.append(diff)
		model_peak=maxi(model_peak,b.enemies.size());m.events.clear()
		if micros.size()>=160:break
	t.verify(not micros.is_empty(),"model timing samples include living enemies")
	if not micros.is_empty():
		micros.sort();var k:=micros.size()
		out.model_tick={"n":k,"p50_us":micros[floori((k-1)*.5)],"p95_us":micros[ceili((k-1)*.95)],"max_us":micros[-1],"peak_enemies":model_peak}
	t.opening.late_pressure=out
	var f:=FileAccess.open(t.report_path.get_base_dir().path_join("late-pressure.json"),FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(out,"\t"));f.close()

static func natural_prep(t)->void:
	var m=t.app.model;var b:Dictionary=m.state.battle
	for i in b.plots.size():
		if m.mature(i):m.farm(i)
		if b.plots[i]<0:m.farm(i,false,"leafy" if m.battle_crop_open("leafy") else "daikon")
	var spots:=[68,82,81,53,54,51]
	var active:int=b.guardians.filter(func(g):return g.hp>0).size()
	for idx in range(active,m.m1_layout().pad_to_cell.size()):
		if b.food<2:break
		var a:String=["bigmouth","healer","bigmouth","bigmouth"][idx%4];var pad:=-1;var d:=INF
		for j in m.map_data().pads.size():
			if not m.placement_error(a,j).is_empty():continue
			var score:float=G.p(spots[idx%spots.size()]).distance_squared_to(m.pad_position(j))
			if score<d:d=score;pad=j
		if pad>=0:m.place(a,pad)
