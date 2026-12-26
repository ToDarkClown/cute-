extends SceneTree
## Supplemental signed observation. The unchanged primary qualification stops at last_spawn+190.
## This witness runs until both branches have actually committed or the battle has ended.
const M=preload("res://tests/m67_input.gd")
const W=preload("res://tests/m45_qualification.gd")
var report_path:String=""
func _initialize()->void:run.call_deferred()
func workspace_tmp()->String:return ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir()+"/tmp"
func run()->void:
	var c:=M.read(self,"m67_sluice_follow")
	if c.is_empty() or c.goal.kind!="sluice" or DisplayServer.get_name()!="headless":quit(2);return
	var rows:Array=[];var failures:Array=[];var seen_count:=0;var seen_distinct:=false
	var signed:Array=M.effective.native.wave_spawns
	for wi in signed.size():
		var m=M.model(c)
		if m==null:failures.append("model refused");break
		W.selected_wave_boundary(m,wi)
		var b:Dictionary=m.state.battle;var sch:Dictionary=m.Sluice.schedule(b)
		if not sch.has("switch_tick"):continue
		var queue:Array=m.wave_queue()
		if queue!=signed[wi]:failures.append("queue");break
		var origin:Vector2=m.enemy_position({"lane":0,"distance":0.0})
		var far:=-1.0;var best:=-1
		for pad in m.m1_layout().pad_to_cell.size():
			if m.placement_error("bigmouth",pad)!="":continue
			var d:float=m.pad_position(pad).distance_squared_to(origin)
			if d>far:far=d;best=pad
		if best<0 or not m.place("bigmouth",best) or not m.start_wave():failures.append("actual start refused");break
		var old:int=m.Sluice.destination(b);var wanted:int=sch.then;var sw:=int(sch.switch_tick)
		var first_switch:=-1;var warnings:=0;var committed:Dictionary={};var counts:Dictionary={};var changed:=0
		var horizon:int=maxi(int(queue[-1].at_tick)+190,sw+800)
		for z in horizon:
			if b.phase!="battle":break
			var old_tick:int=b.tick
			if m.Sluice.upcoming(b):warnings+=1
			m.tick()
			if m.Sluice.destination(b)!=old and first_switch<0:first_switch=int(b.tick)
			for e:Dictionary in b.enemies:
				if not bool(e.get("sluice_committed",false)):continue
				var id:int=e.id;var lane:int=e.lane
				if committed.has(id):
					if lane!=int(committed[id]):changed+=1
				else:
					committed[id]=lane
					var outlet:int=floori(float(lane)/2.0);counts[outlet]=int(counts.get(outlet,0))+1
			if old_tick>sw+100 and committed.size()>=queue.size():break
		var seen:bool=first_switch>=0
		var distinct:bool=int(counts.get(old,0))>0 and int(counts.get(wanted,0))>0
		if seen:seen_count+=1
		if distinct:seen_distinct=true
		if changed>0 or (seen and (warnings<=0 or absi(first_switch-sw)>1)):failures.append("bad warning/switch/committed lane")
		rows.append({"wave":wi+1,"switch_tick":sw,"actual_switch":first_switch,"warnings":warnings,"old":old,"new":wanted,"commits_by_outlet":counts,"distinct_actual_commits":distinct,"changed_after_commit":changed,"last_tick":b.tick,"last_spawn":queue[-1].at_tick})
	if seen_count==0:failures.append("no observed actual switch, even after extended observation")
	if not seen_distinct:failures.append("no switched wave with attackers committed to both actual outlets")
	var r:={"schema":"m67.sluice-extended/1","complete":true,"failures":failures,"level":c.id,"candidate_id":c.candidate_id,"effective_id":M.effective.effective_id,"growth_hash":M.effective.m67.growth_hash,"waves":rows,"scope":"controlled real selected wave; longer observation only, no schedule/health/queue change; not a victory"}
	var file:=FileAccess.open(report_path,FileAccess.WRITE);file.store_string(JSON.stringify(r,"\t"));file.close()
	print("SLUICE EXT ",c.id," ",rows," failures=",failures);quit(0)