extends RefCounted
## Isolated QA observer only, never packaged. Use the real M14 host/session/guard renderer.
const Core="res://scripts/garden_guard/m14/generated/core/"
const Art="res://data/m14/runtime/"
const Base=preload("res://tests/m8_pressure_probe.gd")

class Stages extends Node:
	var model
	var root_window:Window
	var signatures:Dictionary={}
	var frame_rows:Array=[]
	var last_tick:=-1
	var step_frame:=-1
	var pre:=0
	var last_pre:=0
	var last_post:=0
	var report_frames:=false
	func _enter_tree()->void:
		RenderingServer.frame_pre_draw.connect(on_pre)
		RenderingServer.frame_post_draw.connect(on_post)
	func _exit_tree()->void:
		RenderingServer.frame_pre_draw.disconnect(on_pre)
		RenderingServer.frame_post_draw.disconnect(on_post)
	func _process(_dt:float)->void:
		if model==null:return
		var b:Dictionary=model.state.battle
		if b.phase!="battle":return
		var now_tick:=int(b.tick)
		if now_tick==last_tick or now_tick<0 or now_tick%16!=0:return
		last_tick=now_tick
		var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256)
		ctx.update(var_to_bytes([b.guardians,b.enemies,b.goal,b.food,b.get("hp",-1),b.spawn_cursor,b.pending,b.get("projectiles",[]),b.get("sluice_auto",{}),model.route_events]))
		signatures[str(now_tick)]=ctx.finish().hex_encode()
	func on_pre()->void:
		pre=Time.get_ticks_usec()
	func on_post()->void:
		var now:=Time.get_ticks_usec()
		if pre>0 and last_pre>0 and last_post>0 and model!=null and model.state.battle.phase=="battle" and not model.state.battle.enemies.is_empty():
			var tick:=int(model.state.battle.tick)
			frame_rows.append([tick,tick!=step_frame,pre-last_pre,pre-last_post,now-pre])
			step_frame=tick
		last_pre=pre;last_post=now

static func assets(t)->bool:
	var ok:=true
	var inventory:Dictionary={}
	var all_forms:Dictionary={}
	for spec:Array in [["m8_forms",16,["idle","attack","death"]],["m12_forms",4,["idle","attack","hurt","death"]],["m12_forms_v2",12,["idle","attack","hurt","death"]]]:
		var path:String=Art+str(spec[0])+"/manifest.json"
		var manifest=JSON.parse_string(FileAccess.get_file_as_string(path))
		if not manifest is Dictionary or manifest.get("forms",{}).size()!=int(spec[1]):
			t.verify(false,"Actual M14 art manifest "+path);return false
		var visited:Dictionary={}
		for k in manifest.forms:
			if all_forms.has(k):t.verify(false,"duplicate active shape "+str(k));ok=false
			all_forms[k]=true
			var clips:Dictionary=manifest.forms[k].clips
			for pose in spec[2]:
				var row:Dictionary=clips.get(pose,{})
				var file:=str(row.get("path",""))
				if not file.begins_with(Art+str(spec[0])+"/") or visited.has(file) or not FileAccess.file_exists(file) or FileAccess.get_sha256(file)!=row.get("sha256",""):
					t.verify(false,"M14 actual body resource "+str(k)+"/"+str(pose)+": "+file);ok=false
				visited[file]=true
		inventory[spec[0]]={"forms":manifest.forms.size(),"sheets":visited.size(),"sha256":FileAccess.get_sha256(path)}
	ok=ok and all_forms.size()==32
	t.verify(ok,"Actual packaged-path M14 body hashes, including approved 12 replacement forms")
	t.opening["m14_pressure_form_hashes"]=inventory
	return ok

static func monitors()->Dictionary:
	return {"static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"objects":Performance.get_monitor(Performance.OBJECT_COUNT),"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),"orphan_nodes":Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),"render_video_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),"render_buffers_bytes":Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED),"texture_bytes":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)}

static func run(t,n:int)->void:
	var app=t.app
	var m=app.model
	var v=app.main_view
	var expected:bool=OS.get_environment("M14_PERF_RENDER")=="1"
	t.verify(str(m.get_script().resource_path).begins_with("res://scripts/garden_guard/m14/") and v.get_script().resource_path=="res://scripts/garden_guard/m14/render_view.gd","Actual isolated M14 session and map presenter, not legacy M13")
	t.verify(v.m14_enabled==expected and n in [18,24] and m.m3_level_id()=="G143","Requested M14 presenter arm and G143 population")
	if v.get_script().resource_path!="res://scripts/garden_guard/m14/render_view.gd" or v.m14_enabled!=expected:return
	var pre:=monitors()
	var watch:=Stages.new();watch.model=m;watch.process_priority=100
	t.root.add_child(watch)
	var context:Dictionary={"painter":Core+"m12_perf_flowers.gd","evidence":load(Core+"m67_evolution_evidence.gd"),"player_cue_annotations":true,"meter":load(Core+"m32_perf_clock.gd"),"assets":assets}
	await Base.run(t,n,context)
	var trajectories:=watch.signatures.duplicate()
	var phases:=watch.frame_rows.duplicate()
	watch.model=null;watch.queue_free()
	var money_after:=monitors()
	var b:Dictionary=m.state.battle
	var tick_state:=hash(b);var original_mode=app.process_mode
	var vs=DisplayServer.window_get_vsync_mode()
	var counts:Dictionary={"head_cached":v.m14_head_hits,"head_readbacks":v.m14_head_reads,"hint_final_states":v.m14_hint_hits,"cue_repaints":v.m14_cue_scheduled,"retained":v.m14_cue_retained}
	app.process_mode=Node.PROCESS_MODE_DISABLED
	var frames:Array=[]
	for i in 4:
		v.m14_set_render(i==2)
		v._sync_hints(v.get_global_mouse_position())
		for layer in [v.mechanism_cues,v.chestnut_cues,v.entry_cues,v.road_arrow_layer]:layer.queue_redraw()
		v.queue_redraw()
		await t.frames(3)
		await RenderingServer.frame_post_draw
		var pic:Image=t.root.get_texture().get_image()
		if pic==null or pic.is_empty():t.verify(false,"M14 same-state pixel readback unavailable");break
		frames.append(pic.get_data())
		if i==1 or i==2:t.verify(pic.save_png(t.report_path.get_base_dir()+"/M14-native-freeze-"+("A" if i==1 else "B")+".png")==OK,"Save native whole-window framebuffer")
	var same:bool=frames.size()==4 and frames[0]==frames[1] and frames[1]==frames[2] and frames[2]==frames[3]
	t.verify(same,"Same tick whole native viewport A/A/B/A RGBA byte identity")
	# Optional viewport counters only for the separate frozen diagnostic after the live timed run.
	var rid:RID=t.root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var diag:Array=[]
	await t.frames(4)
	for i in 12:
		var start:=Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		diag.append([(Time.get_ticks_usec()-start)*.001,RenderingServer.viewport_get_measured_render_time_cpu(rid),RenderingServer.viewport_get_measured_render_time_gpu(rid),RenderingServer.get_frame_setup_time_cpu()])
	RenderingServer.viewport_set_measure_render_time(rid,false)
	v.m14_set_render(expected);app.process_mode=original_mode
	t.verify(hash(b)==tick_state and vs==DisplayServer.window_get_vsync_mode(),"No model, VSync or display-setting modification during image comparison")
	t.opening["m14_measure"]={"arm":"B" if expected else "A","same_rgba":same,"model":m.get_script().resource_path,"view":v.get_script().resource_path,"vsync":vs,"native_size":str(t.root.size),"tick":b.tick,"runtime_state_signatures":trajectories,"render_counters":counts,"live_phase_columns":["tick","advanced_since_previous_draw","pre_to_pre_us","previous_post_to_pre_us","pre_to_post_us"],"live_phase_rows":phases,"frozen_columns":["postdraw_interval_ms","renderer_cpu_ms","renderer_gpu_ms","render_setup_cpu_ms"],"frozen_twelve":diag,"memory_pre_fixture":pre,"memory_post_fixture":money_after,"memory_after_frozen":monitors()}
