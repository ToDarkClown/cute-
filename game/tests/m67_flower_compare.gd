extends RefCounted
## Compare full native 1280x720 battle in the same process at the same model tick.
## A/A detects a moving source that would invalidate the A/B comparison.
const Draw=preload("res://tests/m67_flower_batch.gd")

static func install(v,active:bool)->void:
	var f:=Callable(Draw,"paint") if active else Callable()
	for layer in [v.summer_breeze,v.atmosphere_summer_life]:
		layer.flower_sequence_painter=f;layer.queue_redraw()

static func run(t)->void:
	var app=t.app;var view=app.main_view
	var a=view.summer_breeze;var b=view.atmosphere_summer_life
	var save_mode:Node.ProcessMode=app.process_mode
	var saved:Array=[a._time,b._phase,a._reduced,b._reduced,a._dense,b._dense]
	var saved_a:Callable=a.flower_sequence_painter
	var saved_b:Callable=b.flower_sequence_painter
	var state_hash:int=hash(app.model.state.battle)
	var dir:=str(t.report_path).get_base_dir()
	app.process_mode=Node.PROCESS_MODE_DISABLED
	var receipts:Array=[]
	var original_size:Vector2i=t.root.size
	var extra_size:bool=OS.get_environment("M67_FLOWER_EXTRA_SIZE")=="1"
	for seq:int in (6 if extra_size else 4):
		if seq==4:
			var usable:Rect2i=DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
			var candidate:=Vector2i(1440,810) if usable.size.x>=1450 and usable.size.y>=850 else Vector2i(1120,630)
			t.root.size=candidate;await t.frames(8)
		var phase:float=[0.0,.67,1.39,2.77,.33,1.11][seq]
		a._time=phase;b._phase=phase
		a._dense=(seq==1 or seq==3 or seq==5);b._dense=a._dense
		a._reduced=seq==3;b._reduced=a._reduced
		install(view,false);await t.frames(4)
		var ref:Image=t.root.get_texture().get_image()
		var calls:int=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		a.queue_redraw();b.queue_redraw();await t.frames(4)
		var repeat:Image=t.root.get_texture().get_image()
		install(view,true);await t.frames(4)
		var opt:Image=t.root.get_texture().get_image()
		var candidate_calls:int=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var stable:bool=repeat.get_data()==ref.get_data()
		var identical:bool=repeat.get_data()==opt.get_data()
		for pair in [["old",repeat],["new",opt]]:
			pair[1].save_png(dir+"/flower-%d-%s.png"%[seq,pair[0]])
		receipts.append({"native_size":[t.root.size.x,t.root.size.y],"larger_or_smaller_native_sample":seq>=4 and t.root.size!=original_size,"phase":phase,"dense":a._dense,"reduced":a._reduced,"stable_AA":stable,"identical_AB":identical,"calls_A":calls,"calls_B":candidate_calls})
		t.verify(stable and identical and candidate_calls<calls,"flower geometry full native comparison and draw calls %d"%seq)
	if t.root.size!=original_size:
		t.root.size=original_size;await t.frames(8)
	a._time=saved[0];b._phase=saved[1];a._reduced=saved[2];b._reduced=saved[3];a._dense=saved[4];b._dense=saved[5]
	a.flower_sequence_painter=saved_a;b.flower_sequence_painter=saved_b;a.queue_redraw();b.queue_redraw()
	t.verify(hash(app.model.state.battle)==state_hash,"same paused battle before and after four A/B arms")
	app.process_mode=save_mode
	t.observations.append({"m67_flower_comparison":receipts,"scope":"No content removed. Full native framebuffer at equal wind, speed, density and battle tick; not a frame-time threshold."})
