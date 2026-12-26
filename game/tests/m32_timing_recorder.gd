extends RefCounted
## QA-only observer. All movement, targeting, damage and spawns remain in real battle.
const Cad=preload("res://tests/m32_spawn_cadence.gd")
var waves_log:Dictionary={}
var _streak:Dictionary={}
var _previous:Dictionary={}
var _touched:Dictionary={}
var _seen_wave:=-1

func on_spawn(b:Dictionary,e:Dictionary,m)->void:
	var w:Dictionary=waves_log[b.wave]
	var rows:Array=m.combat.queue_cache
	var cursor:int=b.spawn_cursor
	var row:Dictionary=rows[cursor] if cursor<rows.size() else {}
	var authored:bool=row.get("enemy","")==e.actor and row.get("at_tick",-1)==b.tick and row.get("lane",-1)==e.lane
	var gate:Variant=Cad.physical(m.campaign.layout.paths,e.lane)
	if (str(m.m3_sample).begins_with("Q") or ("--m67" in OS.get_cmdline_user_args() and str(m.m3_sample).begins_with("G"))) and b.goal.kind=="escort" and authored and row.has("ambush_progress"):
		gate="ambush:"+str(m.enemy_position(e).snapped(Vector2.ONE))
	var data:Dictionary={"id":e.id,"actor":e.actor,"lane":e.lane,"tick":b.tick,"gate":gate,"ordinal":cursor if authored else -1,"path_distance":e.distance,"xy":str(m.enemy_position(e)),"speed":m.combat.speed(e)*m.STEP,"pose":e.pose,"source":"queue" if authored else "pending","row":row.duplicate(true) if authored else {}}
	if not authored or row.has("ambush_progress"):_touched[e.id]=true
	for prev:Dictionary in w.spawn:
		if prev.tick!=b.tick or prev.source!="queue" or not authored:continue
		if prev.gate==gate:w.same_mouth+=1
		else:w.cross_mouth+=1
	w.spawn.append(data)

func before(m)->void:
	var b:Dictionary=m.state.battle
	var wi:int=b.wave
	if wi!=_seen_wave or not waves_log.has(wi):
		var real:Array=m.wave_queue();var base:Array=b.balance_level.waves[wi].spawns.duplicate(true)
		waves_log[wi]={"resolved_queue":real,"mapped_wave":base,"scheduled":m.m3_cadence_report.duplicate(true),"spawn":[],"events":[],"same_mouth":0,"cross_mouth":0,"distances":[],"overlap_frames":0,"severe_pairs":{},"external_frames":0,"peak":0,"first_contact":-1,"last_spawn":-1}
		_streak.clear();_touched.clear();_previous.clear();_seen_wave=wi
	m.combat.spawn_observer=on_spawn.bind(m)

func after(m,b:Dictionary,wi:int,stamp:int)->void:
	m.combat.spawn_observer=Callable()
	var w:Dictionary=waves_log[wi];var alive:Dictionary={}
	w.peak=maxi(w.peak,b.enemies.size())
	for event:Dictionary in m.events:
		if event.kind in ["hit","s5_block","s5_throw_hit","ember_impact"] and w.first_contact<0:w.first_contact=stamp
		if event.kind in ["enemy_skill_cue","s5_throw_hit","ember_impact","ember_burn","ambush_spawn"]:
			w.events.append([stamp,event.kind,event.get("actor",""),event.get("source_id",-1),event.get("phase",""),event.get("target_ids",[])])
	for e:Dictionary in b.enemies:
		var delta:float=e.distance-float(_previous.get(e.id,0.0));_previous[e.id]=e.distance
		if e.distance>Cad.WINDOW or e.hp<=0:continue
		var expected:float=float(m.definition(e.actor,false).speed)*m.STEP
		if absf(delta-expected)>.025:_touched[e.id]=true
		var gate:=Cad.physical(m.campaign.layout.paths,e.lane)
		if not alive.has(gate):alive[gate]=[]
		alive[gate].append(e)
	var current:Dictionary={}
	for gate in alive:
		var members:Array=alive[gate]
		members.sort_custom(func(a,c):return a.distance>c.distance)
		for i in range(1,members.size()):
			var a:Dictionary=members[i-1];var c:Dictionary=members[i]
			var dist:float=m.enemy_position(a).distance_to(m.enemy_position(c))
			var target:=Cad.target_distance(a.actor,c.actor)
			if _touched.has(a.id) or _touched.has(c.id):
				if dist<.6*target:w.external_frames+=1
				continue
			w.distances.append(snappedf(dist,.01))
			if dist>=.6*target:continue
			var key:="%d/%d"%[mini(a.id,c.id),maxi(a.id,c.id)]
			current[key]=int(_streak.get(key,0))+1
			if int(current[key])>=4:
				w.severe_pairs[key]={"tick":stamp,"actors":[a.actor,c.actor],"gate":gate,"distance":dist}
				w.overlap_frames+=1 if int(current[key])>4 else 4
	_streak=current

func collected()->Dictionary:
	for w:Dictionary in waves_log.values():
		var ds:Array=w.distances;ds.sort()
		w["gap_min"]=ds[0] if ds.size()>0 else null
		w["gap_p10"]=ds[floori((ds.size()-1)*.1)] if ds.size()>0 else null
		w["gap_samples"]=ds.size();w.erase("distances")
		if w.spawn.size()>0:w.last_spawn=w.spawn[-1].tick
	return waves_log

