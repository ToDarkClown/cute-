extends SceneTree
const Origin=preload("res://scripts/garden_guard/s7_cast_origins.gd")
const App=preload("res://scenes/garden_guard/app.tscn")
const AppView=preload("res://scripts/garden_guard/s5_main_view.gd")
var checks:=0
var failures: Array=[]
func _initialize() -> void: call_deferred("run")
func ck(ok: bool,message: String) -> void:
	checks+=1
	if not ok:failures.append(message)
func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	var layer:=Origin.new()
	var b: Dictionary={"level":"G299","wave":3,"tick":18}
	var caster:=Node2D.new()
	caster.position=Vector2(50,66)
	layer.actor_nodes[11]=caster
	for actor in Origin.PROFILES:
		ck(layer.ingest({"kind":"enemy_skill_cue","actor":actor,"phase":"warn","source_id":11,"target_ids":[31],"duration":10,"position":[50,66]},b),"all actual skill origins accepted outside old sample: "+actor)
		ck(layer.cues[11].ids==[31] and layer.cues[11].phase=="warn","only real lock for "+actor)
		layer.advance(.05,true,29)
		ck(layer.cues.has(11),"own windup is still present "+actor)
		layer.advance(.05,true,30)
		ck(not layer.cues.has(11),"windup expires cleanly "+actor)
		layer.ingest({"kind":"enemy_skill_cue","actor":actor,"phase":"cast","source_id":11,"target_ids":[],"position":[56,68]},b)
		ck(layer.cues.is_empty(),"cast with no real hit draws nothing "+actor)
		layer.ingest({"kind":"enemy_skill_cue","actor":actor,"phase":"cancel","source_id":11,"target_ids":[31],"target_points":[[40,64]],"position":[56,68]},b)
		ck(layer.cues[11].ids.is_empty() and layer.cues[11].points.is_empty(),"cancel clears touched marks "+actor)
		layer.advance(.34,true,19)
		ck(layer.cues.is_empty(),"cancel expires "+actor)
	ck(not layer.ingest({"kind":"enemy_skill_cue","actor":"slime","phase":"cast","source_id":1,"target_points":[[51,71]],"position":[50,66]},b),"no invented ordinary slime ability")
	ck(not layer.ingest({"kind":"enemy_skill_cue","actor":"frost_ram","phase":"cast","source_id":1,"target_points":[[51,71]],"position":[50,66]},b),"bosses remain independent")
	ck(layer.ingest({"kind":"enemy_skill_cue","actor":"sprout_slime","phase":"cast","source_id":12,"target_points":[[65,80],[66,83]],"position":[55,80]},b),"split source can have already left")
	ck(layer.cues[12].points.size()==2,"two genuine spawn points")
	ck(layer.ingest({"kind":"enemy_skill_cue","actor":"burrow_mole","phase":"flight","source_id":11,"target_points":[[100,92]],"cue_path":[[70,80],[82,80],[82,92],[100,92]],"position":[55,80]},b),"burrow preview knows real route")
	ck(layer.cues[11].points.size()==1 and layer.cues[11].path.size()==4,"corner path is retained rather than straight line")
	var reserved: Array[Rect2]=[Origin.CORNER, Origin.PHASE_HUD, Rect2(Vector2(31,35),Vector2(54,68)),Rect2(Vector2(91,96),Vector2(38,18))]
	# A blocked corner may hide a badge, never teleport it to another actor.
	ck(not layer._safe_tag(Vector2(38,28),46.,reserved).has_area(),"do not relocate corner label")
	for head: Vector2 in [Vector2(183,99),Vector2(918,106),Vector2(89,509),Vector2(438,442),Vector2(440,442),Vector2(442,443)]:
		var r:=layer._safe_tag(head,46.,reserved)
		ck(r.has_area() and Origin.FRAME.encloses(r),"within battlefield "+str(head))
		ck(absf(r.get_center().x-head.x)<=8 and head.y-r.end.y>=0 and head.y-r.end.y<=42,"each label belongs visibly to same head")
		for avoid in reserved:ck(not r.intersects(avoid),"clear of actual other badges and HUD")
		reserved.append(r)
	for actor in Origin.ROLES:
		layer.sync_role({"id":31,"actor":actor,"hp":10},11)
		ck(layer.roles.get(31,{}).get("actor")==actor,"role only for special "+actor)
	layer.sync_role({"id":31,"actor":"slime","hp":10},11);ck(not layer.roles.has(31),"plain slime has no badge")
	layer.sync_role({"id":31,"actor":"slime","throw_damage":7,"throw_at":20,"throw_target":1,"hp":1},11)
	ck(layer.roles[31].state=="瞄准","legacy ranged affix with a real target")
	layer.sync_role({"id":31,"actor":"roller","hp":14,"boss":true},11);ck(not layer.roles.has(31),"boss has no ordinary badge")
	var rows: Array=[{"index":6,"tick":180,"lane":1}]
	var battle: Dictionary={"spawn_cursor":5,"tick":80,"phase":"battle"}
	ck(AppView.boss_entry_countdown(battle,rows)=={"lane":1,"seconds":5},"real unspawned boss only")
	battle.tick=179;ck(AppView.boss_entry_countdown(battle,rows).seconds==1,"ceil positive game-time")
	battle.spawn_cursor=7;ck(AppView.boss_entry_countdown(battle,rows).is_empty(),"already spawned")
	battle.spawn_cursor=5;battle.phase="prep";ck(AppView.boss_entry_countdown(battle,rows).is_empty(),"no prep timer")
	battle.phase="battle";ck(AppView.boss_entry_countdown(battle,[]).is_empty(),"ordinary waves not warned")
	for i in 40:
		layer.ingest({"kind":"enemy_skill_cue","actor":"brass_beetle","phase":"cast","source_id":100+i,"target_ids":[31],"position":[55,80]},b)
	ck(layer.cues.size()==Origin.MAX_CUES,"bounded effects under a crowd")
	layer.reset();ck(layer.cues.is_empty(),"scene/change clear")
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"));f.close()
	caster.free();layer.free();quit(0 if failures.is_empty() else 1)
