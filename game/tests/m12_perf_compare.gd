extends RefCounted
## Run only AFTER the native live scoring window. Same paused battle and full
## screen; no feature/layer is hidden, no setting changes (including VSync).
const OldFlowers=preload("res://tests/m67_flower_batch.gd")
const NewFlowers=preload("res://tests/m12_perf_flowers.gd")
const OldHUD=preload("res://tests/m10_enemy_hud.gd")
const NewHUD=preload("res://tests/m12_perf_hud.gd")
const Stats=preload("res://tests/m8_pressure_probe.gd")

static func check_layout(t)->void:
	var old=OldHUD.new();var opt=NewHUD.new()
	var random:=RandomNumberGenerator.new();random.seed=12741038
	var mismatch:=0
	for i in 384:
		var size:=Vector2(48,6) if i%2==0 else Vector2(21*(1+i%5),20)
		var options:Array[Vector2]=OldHUD.GAPS if i%2==0 else OldHUD.HEAD_GAPS
		var origin:=Vector2(random.randf_range(-15,975),random.randf_range(-20,555))
		var occupied:Array[Rect2]=[]
		for j in i%40:
			var near:=origin+Vector2(random.randf_range(-85,85),random.randf_range(-75,75))
			occupied.append(Rect2(near,Vector2(random.randf_range(1,85),random.randf_range(1,30))))
		var prev:Vector2=options[i%options.size()]
		if old._placement(origin,size,options,occupied,prev)!=opt._placement(origin,size,options,occupied,prev):mismatch+=1
	old.free();opt.free()
	t.verify(mismatch==0,"384 HUD overlaps including borders, ties, dense zones retain exact native placement")
	t.observations.append({"m12_layout_cases":384,"differing":mismatch})

static func prep(t,hud,v,ref:bool,left:Dictionary,right:Dictionary)->void:
	var draw_fn:=Callable(OldFlowers,"paint") if ref else Callable(NewFlowers,"paint")
	for layer in [v.summer_breeze,v.atmosphere_summer_life]:
		layer.flower_sequence_painter=draw_fn;layer.queue_redraw()
	hud.perf_reference=ref;hud.bar_offsets=left.duplicate();hud.status_offsets=right.duplicate();hud.previous_input=[]
	hud.sync(t.app.model.state.battle,v.nodes,v.board.size)
	hud.queue_redraw()

static func samples(t,viewport:RID,monitor:bool)->Dictionary:
	var calls:=[];var prim:=[];var cpu:=[];var gpu:=[];var wall:=[];var objects:=[];var prev:=Time.get_ticks_usec()
	for i in 16:
		await t.process_frame
		var now:=Time.get_ticks_usec();wall.append((now-prev)/1000.0);prev=now
		calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		prim.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		objects.append(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		if monitor:
			cpu.append(float(RenderingServer.call("viewport_get_measured_render_time_cpu",viewport)))
			gpu.append(float(RenderingServer.call("viewport_get_measured_render_time_gpu",viewport)))
	return {"wall_ms":Stats.stats(wall),"draw_calls":Stats.stats(calls),"objects":Stats.stats(objects),"primitives":Stats.stats(prim),"render_cpu_ms":Stats.stats(cpu),"render_gpu_ms":Stats.stats(gpu),"query_api_nonzero":gpu.any(func(x):return x>0.0)}

static func inventory(root:Node)->Dictionary:
	var count:=0;var visible_count:=0;var sprites:=0;var textures:Dictionary={};var stack:Array=[root]
	while not stack.is_empty():
		var node:Node=stack.pop_back()
		if node is CanvasItem:
			count+=1;if_visible(node, textures)
			if node.is_visible_in_tree():visible_count+=1
		if node is Sprite2D or node is AnimatedSprite2D:sprites+=1
		stack.append_array(node.get_children())
	return {"canvas_items":count,"visible_items":visible_count,"sprite_nodes":sprites,"distinct_visible_sprite_source_textures":textures.size()}

static func if_visible(node:CanvasItem,textures:Dictionary)->void:
	if not node.is_visible_in_tree():return
	var tex:Texture2D
	if node is Sprite2D:tex=node.texture
	elif node is AnimatedSprite2D and node.sprite_frames!=null and node.sprite_frames.has_animation(node.animation):
		var count:int=node.sprite_frames.get_frame_count(node.animation)
		if node.frame>=0 and node.frame<count:tex=node.sprite_frames.get_frame_texture(node.animation,node.frame)
	if tex is AtlasTexture:tex=tex.atlas
	if tex!=null:textures[tex.get_rid()]=true

static func run(t)->void:
	if not t.app.model.m12_perf_enabled() or DisplayServer.get_name()=="headless":return
	check_layout(t)
	var app=t.app;var v=app.main_view;var h=v.m10_enemy_hud
	if not (h is NewHUD):
		t.verify(false,"M12 native HUD actually installed");return
	var a=v.summer_breeze;var b=v.atmosphere_summer_life
	if a.flower_sequence_painter!=Callable(NewFlowers,"paint") or b.flower_sequence_painter!=Callable(NewFlowers,"paint"):
		t.verify(false,"M12 actual G143 flower batch selected");return
	var before_hits:int=NewFlowers.hits;var before_misses:int=NewFlowers.misses
	var initial:Array=[a._time,b._phase,a._reduced,b._reduced,a._dense,b._dense,a.flower_sequence_painter,b.flower_sequence_painter]
	var left:Dictionary=h.bar_offsets.duplicate();var right:Dictionary=h.status_offsets.duplicate()
	var saved:Node.ProcessMode=app.process_mode
	app.process_mode=Node.PROCESS_MODE_DISABLED
	var before_hash:int=hash(app.model.state.battle)
	var vsync:int=DisplayServer.window_get_vsync_mode()
	var vp:RID=t.root.get_viewport_rid()
	var monitoring:bool=RenderingServer.has_method("viewport_set_measure_render_time") and RenderingServer.has_method("viewport_get_measured_render_time_cpu") and RenderingServer.has_method("viewport_get_measured_render_time_gpu")
	if monitoring:RenderingServer.call("viewport_set_measure_render_time",vp,true)
	var dir:=str(t.report_path).get_base_dir()
	var results:=[]
	for i in 3:
		var refs:Array[Image]=[];var stats_rows:={}
		a._time=[0.37,1.64,2.03][i];b._phase=[0.42,0.61,2.44][i]
		a._reduced=i==2;b._reduced=i==2
		a._dense=i!=0;b._dense=i!=0
		for which:String in ["A0","A","B","restore_A"]:
			prep(t,h,v,which!="B",left,right);await t.frames(4)
			if which in ["A","B"] and i==1:stats_rows[which]=await samples(t,vp,monitoring)
			var im:Image=t.root.get_texture().get_image()
			refs.append(im)
			if which in ["A","B"]:t.verify(im.save_png(dir+"/m12-perf-%d-%s.png"%[i,which])==OK,"native full frame saved "+which)
		var first:PackedByteArray=refs[1].get_data()
		var exact_aa:bool=refs[0].get_data()==first
		var exact_ab:bool=refs[2].get_data()==first
		var restored:bool=refs[3].get_data()==first
		results.append({"phase":i,"AA":exact_aa,"AB":exact_ab,"ABA":restored,"native_size":str(t.root.size),"render":stats_rows})
		t.verify(exact_aa and exact_ab and restored,"exact full RGBA at same battle tick, no hidden items, variant "+str(i))
	if monitoring:RenderingServer.call("viewport_set_measure_render_time",vp,false)
	a._time=initial[0];b._phase=initial[1];a._reduced=initial[2];b._reduced=initial[3];a._dense=initial[4];b._dense=initial[5]
	prep(t,h,v,false,left,right)
	a.flower_sequence_painter=initial[6];b.flower_sequence_painter=initial[7];a.queue_redraw();b.queue_redraw()
	t.verify(hash(app.model.state.battle)==before_hash and DisplayServer.window_get_vsync_mode()==vsync,"battle and original VSync preserved")
	var groups:={}
	for item:Array in [["actors",v.actor_layer],["props",v.scenery_under_clip],["road",v.route_surface],["water",v.sluice_river],["enemy_hud",h]]:
		if is_instance_valid(item[1]):groups[item[0]]=inventory(item[1])
	t.observations.append({"m12_perf_framebuffer":results,"snapshot_groups":groups,"pre_snapshot_hits_since_open":before_hits,"pre_snapshot_misses_since_open":before_misses,"screen_hz":DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen()),"engine_max_fps":Engine.max_fps,"adapter_driver":RenderingServer.get_current_rendering_driver_name(),"flower_hits_including_snapshot":NewFlowers.hits,"flower_misses_including_snapshot":NewFlowers.misses,"vsync_unchanged":vsync,"tick":app.model.state.battle.tick,"scope":"separate paused diagnosis, full unchanged visual; not live performance or measured GPU wait"})
	app.process_mode=saved
