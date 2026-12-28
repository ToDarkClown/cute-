extends SceneTree
## Real M10 combat.move_enemies and native spawn/departure routines, with
## explicitly injected control/position contexts. NOT a normal-grain battle.
const SignedInput=preload("res://tests/m67_input.gd")
const Space=preload("res://tests/m10_spacing.gd")
var report_path:=""
var fail:Array=[]
func _initialize()->void:run.call_deferred()
func workspace_tmp()->String:return ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir()+"/tmp"
func check(v:bool,label:String)->void:
	if not v:fail.append(label)
func one(c:Dictionary,mode:String)->Dictionary:
	var m=SignedInput.model(c)
	if m==null:fail.append("M10 signed model could not load");return {}
	var b:Dictionary=m.state.battle
	b.phase="battle"
	b.tick=0
	var port:int=0
	var path_len:float=m.path_length(port)
	# Native definitions, native path. No substitute unit stats. Fixture positions
	# are synthetic so we can compare the same congestion even if a prior fight failed.
	var actors:Array=["slime","wind_hare","armadillo","shell_thrower","herb_snail","sprout_slime","burrow_mole","chestnut_slinger"]
	var start:float=minf(path_len-150.,100. if mode=="entry" else 190.)
	var ids:Array=[]
	for i:int in range(actors.size()):
		var s:Dictionary={"enemy":actors[i],"lane":port,"distance":maxf(0.,start-i*14.),"at_tick":0}
		if actors[i]=="shell_thrower":s.throw_damage=6;s.throw_armor=0
		m.combat.spawn(s)
		ids.append(b.enemies.back().id)
	var leader:Dictionary=b.enemies[0]
	var fast:Dictionary=b.enemies[2]
	var stopped:Dictionary=b.enemies[3]
	var push:Dictionary=b.enemies[4]
	var mole:Dictionary=b.enemies[6]
	var anchor_distance:float=stopped.distance
	var previous_path:float=mole.distance
	var push_expected:=0.
	var push_observed:=0.
	var has_step:=false
	var stop_changed:=0
	var thaw_moved:=false
	var max_x_step:=0.0
	var samples:=0
	for tick:int in range(220):
		b.tick=tick
		# Recreate contact/control and precise stop windows; in a natural
		# battle these are granted by real native attacks and state handlers.
		if mode=="entry" and tick==3:
			for _k in 3:m.combat.spawn({"enemy":"slime","lane":port,"at_tick":tick})
		if mode=="entry":
			for pending:Dictionary in b.pending.duplicate():
				if pending.at_tick<=tick:m.combat.spawn(pending);b.pending.erase(pending)
		leader.s5_slows=[{"slow":.50,"until":90}] if tick<90 else []
		fast.move_up_until=120 if tick<120 else 0
		if tick<55:
			stopped.pose="windup"
			stopped.pose_until=55
		else:stopped.pose="move"
		if tick<30:leader.target=991
		else:leader.target=-1
		if tick==25:
			push.push_at=tick;push.push_distance=28.0
			push_expected=minf(28.,float(push.distance))
		var old_push:float=push.distance
		if tick==46:
			mole.burrow_done=true;mole.burrow_state="underground";mole.mole_exit=minf(path_len-4.,float(mole.distance)+55.)
			mole.stage_ticks=0
		var before:Dictionary={}
		for e:Dictionary in b.enemies:before[e.id]=m.enemy_position(e)
		var old:float=leader.distance
		m.combat.move_enemies()
		if tick==25:push_observed=old_push-float(push.distance)
		if tick<55 and not is_equal_approx(anchor_distance,float(stopped.distance)):stop_changed+=1
		if tick>=30 and leader.distance>old:thaw_moved=true
		if int(mole.distance)>int(previous_path):has_step=true
		for e:Dictionary in b.enemies:
			max_x_step=maxf(max_x_step,m.enemy_position(e).distance_to(before.get(e.id,m.enemy_position(e))))
			check(float(e.distance)>=0. and float(e.distance)<=m.path_length(e.lane)+.001,"native route bounds")
		samples+=1
	check(stop_changed==0,"remote windup distance must stay fixed")
	check(is_equal_approx(push_expected,push_observed),"28px native push preserved")
	check(thaw_moved and has_step and b.pending.is_empty(),"released block, eventually exits mole tunnel, entry queue drains")
	return {"mode":mode,"level":c.id,"spacing":m.m10_spacing_enabled(),"frame_ticks":samples,"remote_stop_changed":stop_changed,
		"push_expected":push_expected,"push_observed":push_observed,"release_moves":thaw_moved,"mole_moves":has_step,
		"spawned":b.enemies.size(),"pending":b.pending.size(),"max_tick_position_displacement_px":max_x_step,"receipt":m.combat.m10_spacing_report()}
func run()->void:
	var c:=SignedInput.read(self,"m10_spacing_controlled")
	if c.is_empty() or DisplayServer.get_name()!="headless" or "--m10" not in OS.get_cmdline_user_args() or "--m10-spacing-probe" not in OS.get_cmdline_user_args():
		quit(2);return
	var rows:Array=[]
	for k:String in ["entry","mixed_stops"]:
		rows.append(one(c,k));await process_frame
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"scope":"controlled real movement, synthetic status and birth positions, not a win or actual full battle","failures":fail,"runs":rows},"\t"));f.close()
	quit(1 if not fail.is_empty() else 0)

