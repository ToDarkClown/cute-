extends "res://tests/m3_battle_matrix.gd"
## Directional boundary fixture. The marked probe hands one real enemy to the
## actual combat model at named distances. The separate untampered first waves
## below do not edit enemies, queues, guards, grain or objectives.
var direction_rows:Array=[]
var natural_rows:Array=[]

func allowed(args:PackedStringArray)->bool:
	if not ("--test-user" in args and "--rework" in args and "--preview" in args) or DisplayServer.get_name()!="headless":return false
	var base:=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=k:return false
		if not base.is_empty() and base!=p.get_base_dir():return false
		base=p.get_base_dir()
	target_file=args[0].replace("\\","/").simplify_path()
	return base.get_base_dir().nocasecmp_to(workspace_tmp())==0 and base.get_file().begins_with("s5_m3_direction_test_") and target_file.get_file()=="m3_direction_test.json" and target_file.to_lower().begins_with(workspace_tmp().to_lower().path_join("checks")+"/")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not allowed(args):push_error("Use guarded test-user headless runner");quit(2);return
	for sample in ["S1","S2","S3","S3i","TN","TS","TW"]:
		var n:int={"S1":1,"S2":2,"S3":4,"S3i":4,"TN":1,"TS":1,"TW":1}[sample]
		for lane in n:
			one_lane(sample,lane)
		if sample in ["S3","TN","TS","TW"]:natural_first_leak(sample)
		await process_frame
	var out:=FileAccess.open(target_file,FileAccess.WRITE)
	if out==null:quit(2);return
	out.store_string(JSON.stringify({"complete":true,"failures":failures,"checks":observations,
		"edge_fixtures":direction_rows,"unmodified_first_waves":natural_rows,
		"scope":"Edge fixtures use real deploy, contact, movement, visual position and final leak settlement. Test-only one-enemy queue, initial distance and scheduled push. Other rows use unmodified W1 with a single intentionally distant legal defender; not balance/performance or a visual assessment."},"\t"))
	out.close();print("M3 directions ",observations.size()," checks, ",failures.size()," failed");quit(0 if failures.is_empty() else 1)

func one_lane(sample:String,lane:int)->void:
	var tag:="%s/%d "%[sample,lane]
	var m=make(sample,true,"L","base","standard")
	verify(m!=null,tag+"create trial including actual battle gate")
	if m==null:return
	var b:Dictionary=m.state.battle;var ly:Dictionary=m.m1_layout()
	var meta:Dictionary=ly.lane_meta[lane]
	var length:float=m.path_length(lane)
	var pad:=-1;var encounter_d:=0.
	for i in maxi(1,meta.length-2):
		var point:Vector2=m.enemy_position({"lane":lane,"distance":i*56.})
		for q in m.map_data().pads.size():
			if m.pad_position(q).distance_to(point)<=72. and m.placement_error("bigmouth",q)=="":
				pad=q;encounter_d=i*56.;break
		if pad>=0:break
	if pad<0 or not m.place("bigmouth",pad) or not m.start_wave():verify(false,tag+"contact guard/wave startup");return
	var guard:Dictionary=b.guardians[0]
	# Omit all scheduled enemies so a second lane cannot account for damage.
	b.spawn_cursor=m.wave_queue().size()
	m.combat.spawn({"enemy":"slimelet","lane":lane,"distance":0.0})
	var e:Dictionary=b.enemies.back()
	var start:Vector2=m.enemy_position(e);e.distance=4.
	var step:Vector2=m.enemy_position(e)-start
	verify(step.is_equal_approx(Vector2(meta.first_dir)*4.),tag+"first movement direction")
	e.distance=encounter_d;m.combat.rebuild_values();m.combat.block_enemies()
	verify(e.target==guard.id,tag+"real bigmouth contact within the real 72px radius")
	e.target=-1;e.last_blocker=-1;e.distance=length-28.
	var at:Vector2=m.enemy_position(e);var before_push:float=b.report.push_distance
	e.push_at=b.tick;e.push_distance=12.
	m.combat.move_enemies()
	var pushed:Vector2=m.enemy_position(e)-at
	verify(pushed.is_equal_approx(-Vector2(meta.last_dir)*12.) and is_equal_approx(float(b.report.push_distance)-before_push,12.),tag+"real push travels against final segment")
	var hp:int=b.hp;var leaks:int=b.leaks;e.distance=length-.1
	m.combat.departures()
	verify(b.hp==hp and b.leaks==leaks and b.enemies.size()==1,tag+"0.1 before goal: no contact, no early debit")
	var target:Vector2=Vector2(60,88)+Vector2(meta.end_cell)*56.
	m.tick()
	var events:Array=m.events.filter(func(evt):return evt.get("kind","")=="leak")
	verify(events.size()==1 and b.leaks==leaks+1 and b.hp<hp and b.enemies.is_empty(),tag+"single real leak at endpoint")
	if not events.is_empty():
		var ev:Dictionary=events[0];var pt:=Vector2(ev.position[0],ev.position[1])
		verify(pt.is_equal_approx(target) and ev.lane==lane and hp-b.hp==ev.amount,tag+"leak receipt belongs here")
	var after:int=b.hp;m.tick()
	verify(b.hp==after and b.leaks==leaks+1 and b.phase!="battle",tag+"last enemy settles wave exactly once")
	direction_rows.append({"sample":sample,"lane":lane,"start_cell":str(meta.start_cell),"end_cell":str(meta.end_cell),
		"contacted_guard":guard.id,"contact_pad":pad,"start":str(start),"first_motion":str(step),"push":str(pushed),
		"leak":events,"hp":[hp,after],"post_wave":b.phase})
	
func natural_first_leak(sample:String)->void:
	var m=make(sample,true,"N" if sample=="S3" else "L","base","standard")
	if m==null:verify(false,sample+" natural session");return
	var b:Dictionary=m.state.battle;var lay:Dictionary=m.m1_layout()
	# Deliberately poor but legal opening. No unit crosses from another sample.
	var q:=best_pad(m,"bigmouth",119)
	if q<0 or not m.place("bigmouth",q) or not m.start_wave():verify(false,sample+" natural opening");return
	var evt:Dictionary={};var steps:=0;var hp:int=b.hp
	while steps<3200 and b.phase=="battle" and evt.is_empty():
		m.tick();steps+=1
		for a:Dictionary in m.events:
			if a.get("kind","")=="leak":evt=a.duplicate(true);break
	verify(not evt.is_empty() and b.hp<hp,sample+" real no-injection W1 reaches warehouse")
	if evt.is_empty():return
	var target:Vector2=Vector2(60,88)+Vector2(lay.goal_cell)*56.
	verify(Vector2(evt.position[0],evt.position[1]).is_equal_approx(target),sample+" actual damage exactly at authored goal")
	natural_rows.append({"sample":sample,"guard_cell":lay.pad_to_cell[q],"wave":b.wave+1,"ticks_to_first_leak":steps,"tick_seconds":m.STEP,"hp":[hp,b.hp],"receipt":evt})
