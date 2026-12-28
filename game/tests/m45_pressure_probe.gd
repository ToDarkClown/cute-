extends RefCounted
## An independent rich-grain viewport fixture. Original frozen spawn rows and real combat remain untouched.
const Shop=preload("res://tests/m3_play_gallery.gd")
const G=preload("res://tests/m1_g134_gallery.gd")
const P=preload("res://tests/m32_test_policy.gd")
const Perf=preload("res://tests/m32_perf_clock.gd")
static func percentile(rows:Array)->float:
	if rows.is_empty():return -1
	var a:Array=rows.duplicate();a.sort()
	return a[ceili((a.size()-1)*.95)]
static func run(t,n:int)->void:
	if OS.get_environment("M8_REAL_PRESSURE")=="1":
		await load("res://tests/m8_pressure_probe.gd").run(t,n)
		return
	var m=t.app.model;var b:Dictionary=m.state.battle;var v=t.app.main_view
	var opening:int=b.food;var rows:Array=Shop.free_ids(m)
	rows.sort_custom(func(a,b_):return G.p(a).distance_squared_to(Vector2(460,292))<G.p(b_).distance_squared_to(Vector2(460,292)))
	t.verify(rows.size()>=n,"required legal feet in this rich-only case")
	if rows.size()<n:return
	var roster:Array=["bigmouth","longneck","healer","mushroom","bell","fog","deepseek","claude"].filter(func(actor):return m.can_recruit(actor))
	# Select the controlled prior-wave boundary before any actual purchase/checkpoint.
	var kind:String=m.held_candidate.goal.kind
	var wi:int=2 if kind=="sluice" else (int(m.held_candidate.goal.special.boss_wave)-1 if kind=="boss" else 3)
	var generated_gate:bool=kind=="sluice" and m.has_method("m67_active") and m.m67_active()
	if generated_gate:
		# G slots and historic Q13 have different signed wave schedules. Do not
		# synthesize a late switch in a wave that has no switch.
		wi=-1
		for ix:int in b.balance_level.sluice_waves.size():
			var schedule_row:Dictionary=b.balance_level.sluice_waves[ix]
			if int(schedule_row.get("switch_tick",0))>0 and int(schedule_row.get("open",-1))!=int(schedule_row.get("then",-1)):
				wi=ix;break
		t.verify(wi>=0,"generated watergate pressure uses a genuine switching wave")
		if wi<0:return
	preload("res://tests/m45_qualification.gd").selected_wave_boundary(m,mini(wi,m.level().waves.size()-1))
	b.food=1000
	var transactions:Array=[]
	for i in n:
		var actor:String=roster[i%roster.size()];var foot:int=rows[i];var pad:int=m.m1_layout().cell_to_pad[foot]
		var food:int=b.food
		if not m.place(actor,pad):t.verify(false,"legal paid pressure deployment "+str(i));return
		t.verify(food-int(b.food)==int(m.definition(actor).cost),"paid guard, no fake unit")
		transactions.append([actor,foot,food-int(b.food)])
	t.verify(b.guardians.size()==n,"exact requested legal pressure formation")
	# This fixture intentionally activates a source wave at its normal boundary, not a natural full campaign.
	var expected:Array=m.wave_queue().duplicate(true);var wave_hash:String=JSON.stringify(expected).sha256_text()
	v.rebuild();v.sync_actors();await t.frames(5)
	if OS.get_environment("M67_FLOWER_BATCH")=="1" and kind=="sluice":
		load("res://tests/m67_flower_compare.gd").install(v,true);await t.frames(4)
	await t.shot("pressure-%d-prep"%n)
	t.app.paused=false;t.app.set_process(true)
	await t.click_control(v.start)
	b=m.state.battle
	t.verify(b.phase=="battle" and JSON.stringify(m.wave_queue()).sha256_text()==wave_hash,"real start, same immutable source wave")
	if b.phase!="battle":return
	var last:=Time.get_ticks_usec();var prev_tick:int=b.tick
	var began:=Time.get_ticks_msec();var total:Array=[];var advancing:Array=[];var peak:=0;var alive_min:=n;var frames:Array=[]
	var outlets:Dictionary={};var boss_frames:=0;var cart_frames:=0
	# Don't measure diagnostic bookkeeping in a combat-render performance fixture.
	# This is a temporary process-local switch, never a gameplay/actor feature.
	var evidence_script=preload("res://tests/m67_evolution_evidence.gd")
	var old_sampling:bool=evidence_script.asked
	evidence_script.asked=false
	var profiling:bool=OS.get_environment("M45_PRESSURE_PROFILE")=="1"
	var profile:Array=[];Perf.measured=profiling;Perf.reset()
	var budget_ms:=11000
	if kind=="sluice":budget_ms=clampi(int(m.Sluice.schedule(b).get("switch_tick",0))*50+3500,11000,22000)
	var signed_switch:int=int(m.Sluice.schedule(b).get("switch_tick",-1)) if kind=="sluice" else -1
	if generated_gate:
		# Allow slow real devices time to reach the signed switch. Never advance
		# the clock, change the queue, respawn actors or keep a settled wave open.
		budget_ms=clampi(signed_switch*100+5000,22000,55000)
	if kind=="boss":budget_ms=16000
	while b.phase=="battle" and Time.get_ticks_msec()-began<budget_ms:
		await t.process_frame
		var now:=Time.get_ticks_usec();var dt:=float(now-last)/1000.;last=now
		var current:int=b.tick;var enemies:int=b.enemies.size()
		if enemies>0:
			total.append(dt);peak=maxi(peak,enemies)
			if b.has("sluice_auto"):outlets[m.Sluice.destination(b)]=int(outlets.get(m.Sluice.destination(b),0))+1
			if b.enemies.any(func(e):return e.has("boss")):boss_frames+=1
			if b.goal.kind=="escort" and b.goal.cart.spawned:cart_frames+=1
			alive_min=mini(alive_min,b.guardians.filter(func(g):return g.hp>0).size())
			if current>prev_tick:advancing.append(dt)
			frames.append([current,enemies,dt,current>prev_tick])
			if profiling:profile.append([current,enemies,dt,current>prev_tick,Perf.bins.duplicate(),Performance.get_monitor(Performance.TIME_PROCESS)*1000.,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		if profiling:Perf.reset()
		prev_tick=current
		if generated_gate and outlets.size()==2 and current>=signed_switch+45 and advancing.size()>=40:break
	Perf.measured=false;Perf.reset()
	evidence_script.asked=old_sampling
	var p95:=percentile(total);var tick95:=percentile(advancing);var threshold:=33.3 if n==18 else 41.7
	t.verify(total.size()>=30 and advancing.size()>=12 and peak>0,"live advancing native combat frame sample")
	var report:={"fixture":"rich 1000 grain; actual paid legal positions, no spawns/HP/cosmetic cuts; selected normal frozen wave for a short pressure window; not a natural victory","qid":m.m3_sample,"candidate_id":m.held_candidate.candidate_id,"guards":n,"alive_min":alive_min,"transactions":transactions,"actual_opening_food":opening,"wave":wi+1,"spawns":expected.size(),"queue":wave_hash,"viewport":str(t.root.size),"renderer":RenderingServer.get_video_adapter_name(),"peak_enemies":peak,"live_frames":total.size(),"advancing_frames":advancing.size(),"p95_ms":p95,"advancing_p95_ms":tick95,"threshold_ms":threshold,"within_threshold":p95>=0 and tick95>=0 and p95<=threshold and tick95<=threshold,"total_within_threshold":p95>=0 and p95<=threshold,"advancing_within_threshold":tick95>=0 and tick95<=threshold,"measure_evolution_telemetry":false,"flower_batch_requested":OS.get_environment("M67_FLOWER_BATCH")=="1","flower_batch_active":v.summer_breeze.flower_sequence_painter.is_valid() and v.atmosphere_summer_life.flower_sequence_painter.is_valid(),"outlet_live_frames":outlets,"boss_live_frames":boss_frames,"cart_live_frames":cart_frames,"captures_during_measurement":0,"frames":frames,"profile_live_frames":profile,"profile_fields":["tick","enemies","wall_ms","advancing","cpu_bins_us","main_process_ms","draw_calls","primitives"] if profiling else []}
	if kind=="sluice":
		report["signed_switch_tick"]=signed_switch
		report["last_sample_tick"]=prev_tick
		report["both_gate_states_with_live_enemies"]=outlets.size()==2
		report["gate_pressure_accepted"]=report.within_threshold and outlets.size()==2 and alive_min==n
		report["gate_coverage_scope"]="current outlet in frames with a live enemy; not proof each enemy traversed both routes"
	t.opening["pressure"]=report
	await t.shot("pressure-%d-combat"%n)
	if OS.get_environment("M67_LAYER_DIAG")=="1" and kind=="sluice":
		await load("res://tests/m67_sluice_layer_diagnostic.gd").run(t)
	if OS.get_environment("M67_FLOWER_COMPARE")=="1" and kind=="sluice":
		await load("res://tests/m67_flower_compare.gd").run(t)
	t.app.set_process(false)
