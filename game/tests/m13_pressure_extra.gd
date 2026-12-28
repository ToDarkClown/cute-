extends RefCounted
## QA only. The candidate uses its player host/factory/model. Extra observers are not part of a player session.
const Base=preload("res://tests/m8_pressure_probe.gd")
class Watch extends Node:
	var m
	var samples:Dictionary={}
	var last:=-1
	func _process(_dt:float)->void:
		var b:Dictionary=m.state.battle
		if b.phase!="battle" or b.tick<0 or b.tick%16!=0 or b.tick==last:return
		last=b.tick
		# Sparse cheap signatures after the actual synchronous model tick; no image readback.
		# Ordinary dictionary.hash is not a cryptographic comparison: serialize the whole
		# assigned section once per fixed tick, SHA-256 over bytes via PackedByteArray.
		var bytes:=var_to_bytes([b.guardians,b.enemies,b.goal,b.food,b.get("warehouse_hp",-1),b.spawn_cursor,b.pending,b.get("projectiles",[]),b.get("sluice_auto",{}),m.route_events])
		var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(bytes)
		samples[str(last)]=ctx.finish().hex_encode()
static func position_checks(t,v)->Dictionary:
	var m=t.app.model;var b:Dictionary=m.state.battle;var diff:=0;var checks:=0;var probes:Array=[]
	var old:bool=m.m13_perf_on
	for l in b.route.lanes.size():
		var length:float=m.path_length(l)
		var ds:Array=[-.25,0.,length,length+.75]
		var limit:int=ceili(length)
		for d in range(1,limit):ds.append(d-.03125);ds.append(float(d));ds.append(d+.0000001)
		for d:float in ds:
			var e:Dictionary={"id":-1,"lane":l,"distance":d,"m67_side":Vector2(4,-3)}
			m.m13_perf_on=false;var a:Vector2=m.enemy_position(e)
			m.m13_perf_on=true;var s:Vector2=m.enemy_position(e)
			if a!=s:diff+=1
			checks+=1
	m.m13_perf_on=old
	for e:Dictionary in b.enemies:
		m.m13_perf_on=false;var a:Vector2=m.enemy_position(e);m.m13_perf_on=true;var f:Vector2=m.enemy_position(e)
		probes.append([int(e.id),a==f])
	m.m13_perf_on=old
	t.verify(diff==0 and probes.all(func(x):return x[1]) and checks>0,"M13 live lanes: entire exact/subpixel/corner/tail sweep plus actual displaced enemies")
	return {"checked":checks,"different":diff,"live":probes}
static func run(t,n:int)->void:
	var m=t.app.model
	t.verify(m.get_script().resource_path=="res://scripts/garden_guard/m13/generated/session.gd","actual M13 candidate, not historical or QA observer model")
	t.verify(n in [18,24] and m.m3_level_id()=="G143","G143 isolated pressure only")
	var watch:=Watch.new();watch.m=m;watch.process_priority=100;t.root.add_child(watch)
	var selected:bool=m.m13_perf_on
	await Base.run(t,n)
	watch.set_process(false)
	var checks:Dictionary=watch.samples.duplicate();watch.queue_free()
	var v=t.app.main_view;var b:Dictionary=m.state.battle
	var saved:Node.ProcessMode=t.app.process_mode;t.app.process_mode=Node.PROCESS_MODE_DISABLED
	var before:int=hash(b);var vs:int=DisplayServer.window_get_vsync_mode()
	var geometry:=position_checks(t,v)
	var frames:Array=[]
	for i in 4:
		m.m13_perf_on=i==2
		for e:Dictionary in b.enemies:
			var node=v.nodes.get(e.id)
			if is_instance_valid(node):node.position=m.enemy_position(e)
		await t.frames(3)
		var im:Image=t.root.get_texture().get_image()
		if im==null or im.is_empty():t.verify(false,"missing post-live framebuffer");break
		frames.append(im.get_data())
		if i in [1,2]:t.verify(im.save_png(t.report_path.get_base_dir()+"/m13-same-tick-"+("A" if i==1 else "B")+".png")==OK,"save full native A/B image")
	var eq:bool=frames.size()==4 and frames[0]==frames[1] and frames[1]==frames[2] and frames[2]==frames[3]
	t.verify(eq,"post-live same-frame A/A/B/A exact RGBA")
	m.m13_perf_on=selected;t.app.process_mode=saved
	t.verify(hash(b)==before and vs==DisplayServer.window_get_vsync_mode(),"no simulation or VSync change in frozen comparison")
	t.opening["m13_measure"]={"optimized":selected,"model_path":m.get_script().resource_path,"same_rgba":eq,"tick":b.tick,"state_signatures":checks,"geometry":geometry,"vsync":vs,"viewport":str(t.root.size),"memory_static_after_sample":Performance.get_monitor(Performance.MEMORY_STATIC),"texture_bytes_after_sample":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)}
