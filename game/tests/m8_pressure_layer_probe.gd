extends RefCounted
## Paused diagnostic only. Never a score or a shipping feature. Every local
## visibility bit is restored; no actor/FX/game changes can persist.
const Native=preload("res://tests/m67_sluice_layer_diagnostic.gd")

static func run(t)->void:
	if DisplayServer.get_name()=="headless" or OS.get_environment("M8_LAYER_DIAG")!="1":return
	var app=t.app;var view=app.main_view
	var p=app.get_node_or_null("ReworkPresentation")
	if not is_instance_valid(p):return
	var living=view.board.get_node_or_null("M8LivingTerrain")
	var groups:Dictionary={
		"complete_snapshot":[],
		"m8_living_fields_only":[living],
		"guardian_projectile_and_contact_ink":[p.guardian_fx],
		"all_actor_layer":[view.actor_layer],
		"summer_light_life_and_breeze":[view.atmosphere_summer,view.atmosphere_summer_life,view.summer_light,view.summer_breeze],
		"water_surface":[view.sluice_river],
		"static_scenery_and_route_surface":[view.scenery_under_clip,view.route_surface,view.ground_markers],
		"complete_restored":[]
	}
	var originals:Dictionary={}
	for items:Array in groups.values():
		for item in items:
			if is_instance_valid(item) and item is CanvasItem:originals[item]=item.visible
	var saved:Node.ProcessMode=app.process_mode
	var fps:int=Engine.max_fps
	var viewport:RID=t.root.get_viewport_rid()
	var measure:bool=RenderingServer.has_method("viewport_set_measure_render_time") and RenderingServer.has_method("viewport_get_measured_render_time_gpu") and RenderingServer.has_method("viewport_get_measured_render_time_cpu")
	app.process_mode=Node.PROCESS_MODE_DISABLED
	if measure:RenderingServer.call("viewport_set_measure_render_time",viewport,true)
	Engine.max_fps=0
	await t.frames(4)
	var model_hash:=hash(app.model.state.battle)
	var before:Image=t.root.get_texture().get_image()
	var tags:Array=[]
	if is_instance_valid(living):
		for fx:Dictionary in living.effects:
			if fx.tag not in tags:tags.append(fx.tag)
	var rows:Array=[]
	for key:String in groups.keys():
		rows.append(await Native.arm(t,key,groups[key],measure))
		for item in originals:
			if is_instance_valid(item):item.visible=originals[item]
	# Optional isolated snapshot-only present test. This is never applied to
	# the normal score or the saved user setting. Restore immediately even
	# if the driver does not honor the requested temporary mode.
	var vsync:Dictionary={"available":DisplayServer.has_method("window_get_vsync_mode") and DisplayServer.has_method("window_set_vsync_mode"),"rows":[]}
	if vsync.available:
		var prior:int=int(DisplayServer.call("window_get_vsync_mode"))
		vsync.prior=prior
		vsync.rows.append(await Native.arm(t,"present_original",[],measure))
		DisplayServer.call("window_set_vsync_mode",DisplayServer.VSYNC_DISABLED)
		await t.frames(4)
		vsync.actual_temporary=int(DisplayServer.call("window_get_vsync_mode"))
		vsync.rows.append(await Native.arm(t,"present_temporary_disabled",[],measure))
		DisplayServer.call("window_set_vsync_mode",prior)
		await t.frames(4)
		vsync.actual_restored=int(DisplayServer.call("window_get_vsync_mode"))
		vsync.rows.append(await Native.arm(t,"present_original_restored",[],measure))
		t.verify(int(vsync.actual_restored)==prior,"temporary snapshot VSync restored")
	await t.frames(4)
	var after:Image=t.root.get_texture().get_image()
	var pixel_same:bool=before.get_size()==after.get_size() and before.get_format()==after.get_format() and before.get_data()==after.get_data()
	var state_same:bool=model_hash==hash(app.model.state.battle)
	var vis_same:=true
	for item in originals:
		if not is_instance_valid(item) or item.visible!=originals[item]:vis_same=false
	if measure:RenderingServer.call("viewport_set_measure_render_time",viewport,false)
	Engine.max_fps=fps;app.process_mode=saved
	t.verify(state_same and vis_same,"M8 layer diagnostic restores state and visibility")
	t.observations.append({"m8_layer_diag":{"scope":"paused original battle snapshot; brief independent marginal rendering arms. Not part of budget score; all content restored.",
		"frame_api":measure,"rows":rows,"snapshot_true_field_tags":tags,"vsync_snapshot_only":vsync,"pixel_identical_restored":pixel_same,"state_identical":state_same,"visibility_restored":vis_same}})
