extends RefCounted
# Attach to live visual frames only. Synchronous PNG readback/save occurs
# entirely outside marked windows. Mouse intervals are kept raw, not an FPS claim.
var host
var arm:=""
var first_input_clock:=0
var first_partial:=0.0
var previous:=0
var prior_tick:=-1
var rows:Array=[]
func begin(t,label:String)->void:
	if DisplayServer.get_name()=="headless" or str(t.app.model.m3_sample) not in ["P05","P09","P12"]:return
	host=t;arm=label;rows=[];previous=0;first_input_clock=Time.get_ticks_usec();first_partial=0.0;prior_tick=t.app.model.state.battle.tick
	t.process_frame.connect(frame)
func frame()->void:
	var b:Dictionary=host.app.model.state.battle
	var now:=Time.get_ticks_usec()
	if not previous:first_partial=(now-first_input_clock)/1000.0
	if previous:
		var presentation=host.app.get_node_or_null("ReworkPresentation")
		var fx=0
		var shots:int=host.app.main_view.battle_fx.shots.size()
		if is_instance_valid(presentation) and is_instance_valid(presentation.guardian_fx):
			var entries:Array=presentation.guardian_fx.active
			fx=entries.size()
			for e:Dictionary in entries:
				if e.kind in ["shot","box"] and e.age>=0 and e.age<e.duration*.62:shots+=1
		rows.append([int(b.tick),b.enemies.size(),int(b.tick)>prior_tick,snappedf((now-previous)/1000.0,.001),fx,shots])
	previous=now;prior_tick=b.tick
func finish()->void:
	if host==null:return
	host.process_frame.disconnect(frame)
	host.observations.append({"performance_interval":arm,"input_or_window_start_to_first_frame_ms":snappedf(first_partial,.001),"engine_wall_delimiters":"native process_frame; screenshots excluded; first partial discarded","columns":["tick","live","advanced","frame_ms","rework_fx","legacy_shots_plus_rework_in_flight"],"frames":rows,"guards":host.app.model.state.battle.guardians.size(),"viewport":str(host.root.size),"gpu":RenderingServer.get_video_adapter_name()})
	host=null
