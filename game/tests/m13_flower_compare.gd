extends RefCounted
const Candidate=preload("res://tests/m13_flower_candidate.gd")
const Approved=preload("res://scripts/garden_guard/m13/generated/core/m12_perf_flowers.gd")
const Pressure=preload("res://tests/m8_pressure_probe.gd")
const Frame=preload("res://tests/m12_perf_compare.gd")
class Switch extends Node:
	var t
	var on:=false
	var done:=false
	func _process(_dt:float)->void:
		var v=t.app.main_view
		if done or t.app.model.state.battle.phase!="battle":return
		done=true;set_process(false)
		for layer in [v.summer_breeze,v.atmosphere_summer_life]:
			layer.flower_sequence_painter=Callable(Candidate if on else Approved,"paint");layer.queue_redraw()
static func run(t,n:int)->void:
	var b:Dictionary=t.app.model.state.battle;var v=t.app.main_view
	var on:bool=OS.get_environment("M13_RETAINED_FLOWER")=="1"
	Candidate.reset()
	var tracer=preload("res://tests/m13_pressure_extra.gd").Watch.new();tracer.m=t.app.model;tracer.process_priority=100;t.root.add_child(tracer)
	var install:=Switch.new();install.t=t;install.on=on;t.root.add_child(install)
	await Pressure.run(t,n)
	var signatures:Dictionary=tracer.samples.duplicate();tracer.set_process(false);tracer.queue_free()
	var installed:bool=install.done;install.queue_free()
	if not t.opening.has("pressure"):t.verify(false,"original M13 dense workload missing");return
	var native:={"on":on,"used":Candidate.applications,"built":Candidate.allocated,"cold":Candidate.cold,"rotations":Candidate.rotations}
	t.verify(installed and (not on or Candidate.applications>0),"selected renderer actually painted all flowers")
	var a=v.summer_breeze;var s=v.atmosphere_summer_life
	var saved:Node.ProcessMode=t.app.process_mode
	t.app.process_mode=Node.PROCESS_MODE_DISABLED
	var start_tick:int=int(b.tick);var battle_hash:=hash(b);var vs:=DisplayServer.window_get_vsync_mode()
	var origin:Array=[a._time,s._phase,a._dense,s._dense,a._reduced,s._reduced]
	var pixel_rows:Array=[];var vp:RID=t.root.get_viewport_rid();var monitor:bool=RenderingServer.has_method("viewport_set_measure_render_time")
	if monitor:RenderingServer.call("viewport_set_measure_render_time",vp,true)
	for i in 3:
		a._time=[.37,1.64,2.03][i];s._phase=[.42,.61,2.44][i];a._dense=i!=0;s._dense=i!=0;a._reduced=i==2;s._reduced=i==2
		var pics:Array=[];var measures:Dictionary={};var used:int=Candidate.applications
		for stage in ["A0","A","B","restore"]:
			for layer in [a,s]:
				layer.flower_sequence_painter=Callable(Candidate if stage=="B" else Approved,"paint")
				layer.queue_redraw()
			await t.frames(3)
			# Render a second time where the admission table is populated, so this is a real mesh image.
			a.queue_redraw();s.queue_redraw();await t.frames(3)
			if i==1 and stage in ["A","B"]:measures[stage]=await Frame.samples(t,vp,monitor)
			var im:Image=t.root.get_texture().get_image();pics.append(im.get_data())
			if stage in ["A","B"]:im.save_png(t.report_path.get_base_dir()+"/m13-mesh-%d-%s.png"%[i,stage])
		var ab:bool=pics[1]==pics[2];var aa:bool=pics[0]==pics[1];var aba:bool=pics[3]==pics[1]
		var different:=0;var max_delta:=0
		if not ab and pics[1].size()==pics[2].size():
			var x:PackedByteArray=pics[1];var y:PackedByteArray=pics[2]
			for j in x.size():
				if x[j]!=y[j]:different+=1;max_delta=maxi(max_delta,absi(x[j]-y[j]))
		pixel_rows.append({"phase":i,"AA":aa,"AB":ab,"ABA":aba,"different_channels":different,"max_delta":max_delta,"mesh_draws":Candidate.applications-used,"paused_only":measures})
		t.verify(aa and ab and aba and Candidate.applications>used,"real complete RGBA and retained meshes phase "+str(i))
	if monitor:RenderingServer.call("viewport_set_measure_render_time",vp,false)
	a._time=origin[0];s._phase=origin[1];a._dense=origin[2];s._dense=origin[3];a._reduced=origin[4];s._reduced=origin[5]
	for layer in [a,s]:layer.flower_sequence_painter=Callable(Approved,"paint");layer.queue_redraw()
	t.app.process_mode=saved
	t.verify(b.tick==start_tick and hash(b)==battle_hash and DisplayServer.window_get_vsync_mode()==vs,"no state, art or VSync change")
	t.opening["m13_retained_probe"]={"live":native,"state_signatures":signatures,"snapshots":pixel_rows,"score_interval_has_readbacks":false,"native_size":str(t.root.size)}
