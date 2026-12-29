extends "res://tests/m14_native_driver.gd"
## Test-only. The production campaign.gd parent owns the session, menu, visuals,
## and save transactions. The rich pressure board is not a natural victory.
const Legacy=preload("res://tests/m14_pressure_probe.gd")
const Arm=preload("res://tests/m8_pressure_probe.gd")
func _initialize()->void:
	task=option_("--qa=")
	var dir:=OS.get_environment("GG_M15_EVIDENCE")
	if not dir.is_absolute_path() or not DirAccess.dir_exists_absolute(dir) or "--test-user" not in OS.get_cmdline_user_args() or task not in ["pressure18","pressure24"]:quit(2);return
	report_path=dir.path_join("native.json")
	call_deferred("run")

func write_report(ok:bool)->void:
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"schema":"m15.native-pressure/1","scope":"formal campaign on real rich isolated load; not a natural or human win","complete":ok,"task":task,"ready":opening,"failures":failures,"checks":observations},"  "))

func run()->void:
	root.size=Vector2i(1280,720)
	host=preload("res://tests/campaign_level_host.tscn").instantiate();root.add_child(host);current_scene=host
	var until:=Time.get_ticks_msec()+40000
	while (host.loading or not is_instance_valid(host.app) or not is_instance_valid(host.app.main_view)) and not host.blocked and Time.get_ticks_msec()<until:
		await frames(2)
	if host.blocked or host.loading or not is_instance_valid(host.app) or not is_instance_valid(host.app.main_view):
		verify(false,"load genuine application and isolated C-load: "+host.last_error);write_report(false);quit(1);return
	app=host.app;await frames(8)
	var m=app.model;var v=app.main_view
	var B:=OS.get_environment("GG_M15_GEOMETRY")=="B"
	var n:=18 if task=="pressure18" else 24
	opening={"id":m.m3_level_id(),"actual_user_dir":ProjectSettings.globalize_path("user://"),"engine":Engine.get_version_info(),"host":host.get_script().resource_path,"parent":host.get_script().get_base_script().resource_path,"model":m.get_script().resource_path,"mode":"B" if B else "A"}
	verify(opening.parent=="res://scripts/garden_guard/campaign.gd" and host.uses_player_profile() and m.m3_level_id()=="G143" and m.m15_geometry_enabled==B and m.m15_geometry_receipt and not v.m14_enabled,"production host, level, geometry arm AND conservative M14 renderer for both arms")
	var detailed:=OS.get_environment("GG_M15_TRACE")=="1"
	if detailed:
		verify(begins_before_wave(m),"fine trace installed only on fresh prep")
		var old:Callable=m.combat.spawn_observer
		m.combat=preload("res://tests/m15_performance_tracer.gd").new(m)
		m.combat.spawn_observer=old
	var pre:=Legacy.monitors()
	var lean:=OS.get_environment("GG_M15_LEAN")=="1"
	var watch:=Legacy.Stages.new()
	if not lean:watch.model=m;watch.process_priority=100;root.add_child(watch)
	var ctx:Dictionary={"painter":Legacy.Core+"m12_perf_flowers.gd","evidence":load(Legacy.Core+"m67_evolution_evidence.gd"),"player_cue_annotations":true,"meter":load(Legacy.Core+"m32_perf_clock.gd"),"assets":Legacy.assets}
	if failures.is_empty():await Arm.run(self,n,ctx)
	var sig:=watch.signatures.duplicate();var phase:=watch.frame_rows.duplicate();watch.model=null
	if lean:watch.free()
	else:watch.queue_free()
	if not failures.is_empty():write_report(false);quit(1);return
	var geom:Dictionary={"hits":m.m15_center_hits,"misses":m.m15_center_misses,"pads":m.m15_pad_reads,"lengths":m.m15_length_reads}
	verify((geom.hits>0 and geom.misses>0 and geom.pads>0 and geom.lengths>0) if B else geom=={"hits":0,"misses":0,"pads":0,"lengths":0},"actual precise query reuse and arm not merely labelled")
	var b:Dictionary=m.state.battle;var state_before:=hash(b)
	var vs:=DisplayServer.window_get_vsync_mode();var mode=app.process_mode;app.process_mode=Node.PROCESS_MODE_DISABLED
	var physical:=DisplayServer.window_get_size();var logical:=root.get_visible_rect().size;var imgs:Array=[]
	for i in 4:
		m.m15_geometry_enabled=i==2
		# Reapply actual per-unit positions from the model; no changed physics,
		# animation clock, view material, background, actor count or settings.
		for e:Dictionary in b.enemies:
			var actor=v.nodes.get(e.id)
			if is_instance_valid(actor):actor.position=m.enemy_position(e)
		await frames(3);await RenderingServer.frame_post_draw
		var pic:Image=root.get_texture().get_image()
		if pic==null or pic.is_empty():verify(false,"full viewport pixel capture");break
		imgs.append(pic.get_data())
		if i in [1,2]:verify(pic.save_png(report_path.get_base_dir()+"/geometry-"+("A" if i==1 else "B")+".png")==OK,"native whole frame save")
	var same:bool=imgs.size()==4 and imgs[0]==imgs[1] and imgs[1]==imgs[2] and imgs[2]==imgs[3]
	verify(same,"same live tick A/A/B/A byte-identical viewport")
	# Query renderer time only for twelve separate frozen diagnostic frames.
	var rid:RID=root.get_viewport_rid();RenderingServer.viewport_set_measure_render_time(rid,true)
	var frozen:Array=[];await frames(4)
	for i in 12:
		var start:=Time.get_ticks_usec();await RenderingServer.frame_post_draw
		frozen.append([(Time.get_ticks_usec()-start)*.001,RenderingServer.viewport_get_measured_render_time_cpu(rid),RenderingServer.viewport_get_measured_render_time_gpu(rid),RenderingServer.get_frame_setup_time_cpu()])
	RenderingServer.viewport_set_measure_render_time(rid,false)
	var geometry_check:=geometry_sample(m)
	verify(geometry_check.engine_inputs>20 and geometry_check.unequal==0,"same-coordinate engine corners, tiny fractions, live positions, lateral offsets")
	var resolution:Dictionary=await resolution_probe()
	app.process_mode=mode;m.m15_geometry_enabled=B
	verify(hash(b)==state_before and vs==DisplayServer.window_get_vsync_mode(),"unchanged state and VSync")
	opening["measure"]={"geometry":geom,"geometry_check":geometry_check,"trace_rows":m.combat.rows if detailed else [],"lean":lean,"larger_window":resolution,"same_rgba":same,"runtime_state_signatures":sig,"live_phase_rows":phase,"live_phase_columns":["tick","advancing","pre_to_pre_us","last_post_to_pre_us","pre_to_post_us"],"frozen":frozen,"frozen_columns":["post_interval_ms","render_cpu_ms","render_gpu_ms","scene_setup_cpu_ms"],"size":str(physical),"logical":str(logical),"adapter":RenderingServer.get_video_adapter_name(),"vsync":vs,"before":pre,"after":Legacy.monitors()}
	write_report(failures.is_empty());quit(0 if failures.is_empty() else 1)

func begins_before_wave(m)->bool:
	return m.state.battle.phase=="prep" and m.state.battle.enemies.is_empty() and m.state.battle.spawn_cursor==0

func geometry_sample(m)->Dictionary:
	# AFTER the scored run: compare actual engine Vector2 arithmetic, not a
	# Python approximation, at every corner and a moving enemy's current state.
	var queries:Array[Dictionary]=[]
	m.map_data()
	for lane in m.logical_lanes.size():
		var d:=0.0
		for span:float in m.logical_lengths[lane]:
			for x:float in [d-.000000001,d,d+.000000001,d+span*.37]:
				queries.append({"lane":lane,"distance":x,"m67_side":Vector2(3.25,-4.5)})
			d+=span
		queries.append({"lane":lane,"distance":d+3.75,"m67_side":Vector2.ZERO})
	for e:Dictionary in m.state.battle.enemies:queries.append(e)
	var keep:bool=m.m15_geometry_receipt;m.m15_geometry_receipt=false
	var expected:=PackedVector2Array();var times:Array=[];var mismatches:=0
	for pass_ in 4:
		var use:bool=pass_ in [1,2]
		m._m15_scoped=use;m._m15_route=m.state.battle.route;m._m13_lane.bind(m);m._m15_points.clear()
		for lane in m.logical_lanes.size():m._m15_points.append({})
		var start:=Time.get_ticks_usec()
		for q in queries:
			var p:Vector2=m.enemy_position(q)
			if pass_==0:expected.append(p)
		var duration:=Time.get_ticks_usec()-start
		if pass_>0:
			for i in queries.size():
				if m.enemy_position(queries[i])!=expected[i]:mismatches+=1
		times.append([use,duration])
	m._m15_scoped=false;m._m15_route={};m._m15_points.clear();m.m15_geometry_receipt=keep
	return {"engine_inputs":queries.size(),"unequal":mismatches,"cold_or_unique_us":times,"scope":"unordered timing illustration only; actual cumulative tick profiler is the performance gate"}

func resolution_probe()->Dictionary:
	# Change the QA window only AFTER timing; never a player/system setting.
	# Test a larger window where it fits. For scored frames the real app restores its own window size.
	var before:Vector2i=root.size;var before_pos:Vector2i=root.position
	var area:=DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var target:=before+Vector2i(160,90)
	if area.size.x<target.x+18 or area.size.y<target.y+46:return {"tested":false,"work_area":str(area),"reason":"native client would not fit; no downsample"}
	root.size=target
	await frames(6);await RenderingServer.frame_post_draw
	var actual:Vector2i=root.size
	var samples:Array=[]
	for k in 12:
		var start:=Time.get_ticks_usec();await RenderingServer.frame_post_draw
		samples.append((Time.get_ticks_usec()-start)*.001)
	root.size=before;root.position=before_pos;await frames(4)
	return {"tested":actual==target,"size":str(actual),"frozen_intervals_ms":samples,"restored":before==root.size,"scope":"larger diagnostic window only; not compared as a combat budget"}
