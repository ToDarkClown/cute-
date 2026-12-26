extends RefCounted
## Short diagnostic only, NEVER a pressure-score sample or a runtime feature.
## Use one paused genuine combat snapshot and temporarily remove one rendering
## layer to identify marginal render cost. Always restore every visible bit.
## Model, units, clocks, draw commands, gameplay and final screenshots stay intact.
static func summary(rows:Array)->Dictionary:
	if rows.is_empty():return {}
	var copy:=rows.duplicate();copy.sort()
	return {"p50":copy[floori((copy.size()-1)*0.5)],"p95":copy[ceili((copy.size()-1)*0.95)],"n":copy.size()}

static func arm(t,key:String,items:Array,measure:bool)->Dictionary:
	var hidden:Array=[]
	for node in items:
		if not is_instance_valid(node) or not node is CanvasItem or not node.visible:continue
		hidden.append(node);node.hide()
	# Warm briefly for the driver. No get_image, screenshots or shader recompiles.
	await t.frames(5)
	var viewport:RID=t.root.get_viewport_rid()
	var wall:Array=[];var gpu:Array=[];var cpu:Array=[];var calls:Array=[];var prim:Array=[]
	var prev:=Time.get_ticks_usec()
	for i in 18:
		await t.process_frame
		var now:=Time.get_ticks_usec()
		wall.append((now-prev)/1000.0);prev=now
		calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prim.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		if measure:
			gpu.append(float(RenderingServer.call("viewport_get_measured_render_time_gpu",viewport)))
			cpu.append(float(RenderingServer.call("viewport_get_measured_render_time_cpu",viewport)))
	for node in hidden:
		if is_instance_valid(node):node.show()
	return {"layer":key,"hidden_nodes":hidden.size(),"wall_ms":summary(wall),"measure_gpu_ms":summary(gpu),"measure_cpu_ms":summary(cpu),
		"draw_calls":summary(calls),"primitives":summary(prim),"measurement_api_nonzero":gpu.any(func(x):return x>0.0)}

static func run(t)->void:
	if DisplayServer.get_name()=="headless" or OS.get_environment("M67_LAYER_DIAG")!="1":return
	var app=t.app;var view=app.main_view;var model=app.model
	var battle:Dictionary=model.state.battle
	var saved:Node.ProcessMode=app.process_mode
	var fps:int=Engine.max_fps
	var viewport:RID=t.root.get_viewport_rid()
	var measure:bool=RenderingServer.has_method("viewport_set_measure_render_time") and RenderingServer.has_method("viewport_get_measured_render_time_gpu") and RenderingServer.has_method("viewport_get_measured_render_time_cpu")
	# Only this short opt-in fixture touches timestamp queries; never continuous monitoring.
	if measure:RenderingServer.call("viewport_set_measure_render_time",viewport,true)
	app.process_mode=Node.PROCESS_MODE_DISABLED
	Engine.max_fps=0
	var p=app.get_node_or_null("ReworkPresentation")
	var fx= p.guardian_fx if is_instance_valid(p) else null
	var groups:Dictionary={"baseline_all":[],
		"static_ground":[view.route_surface],
		"continuous_water":[view.sluice_river],
		"summer_light_and_life":[view.atmosphere_summer,view.atmosphere_summer_life,view.summer_light,view.summer_breeze],
		"scenery_and_static_ink":[view.scenery_under_clip,view.ground_markers],
		"road_and_enemy_warnings":[view.road_arrow_layer,view.entry_cues,view.chestnut_cues,view.mechanism_cues,view.cast_origins],
		"actor_layer":[view.actor_layer],
		"guardian_and_legacy_fx":[fx,view.battle_fx,view.active_skill_fx],
		"baseline_restored":[]}
	var initial:Dictionary={}
	for items in groups.values():
		for item in items:
			if is_instance_valid(item) and item is CanvasItem:initial[item]=item.visible
	var battle_hash:int=hash(battle)
	await t.frames(3)
	var before:Image=t.root.get_texture().get_image()
	var rows:Array=[]
	for key in groups:
		rows.append(await arm(t,key,groups[key],measure))
		# Parent and child visibility can affect inherited rendering, but local
		# visibility must be identical before the next independent arm begins.
		for node in initial:
			if is_instance_valid(node):node.visible=initial[node]
	var all_restored:=true
	for node in initial:
		if not is_instance_valid(node) or node.visible!=initial[node]:all_restored=false
	await t.frames(3)
	var after:Image=t.root.get_texture().get_image()
	var pixel_same:bool=before.get_size()==after.get_size() and before.get_format()==after.get_format() and before.get_data()==after.get_data()
	var model_same:bool=hash(model.state.battle)==battle_hash
	if measure:RenderingServer.call("viewport_set_measure_render_time",viewport,false)
	Engine.max_fps=fps
	app.process_mode=saved
	t.verify(all_restored and model_same,"diagnostic restores every local visibility and same original battle state")
	t.observations.append({"m67_layer_diagnostic":true,"scope":"paused same genuine combat snapshot, briefly one layer suppressed ONLY to measure render costs; NOT optimized play or a pressure pass",
		"tick":battle.tick,"guards":battle.guardians.size(),"enemies":battle.enemies.size(),"device":RenderingServer.get_video_adapter_name(),
		"timestamp_api":measure,"visible_restored":all_restored,"same_model":model_same,"same_full_native_pixels":pixel_same,"rows":rows})

