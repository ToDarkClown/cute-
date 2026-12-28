extends "res://tests/m32_timing_recorder.gd"
## Native before/after logic and old first-84px invariant inherited, not weakened.
## M10 delayed ordinary arrivals keep signed ordinal instead of being mistaken
## for a split/summon; the observer runs inside native spawn with explicit context.
func on_spawn(b:Dictionary,e:Dictionary,m)->void:
	var w:Dictionary=waves_log[b.wave]
	var context:Dictionary=m.combat.m10_birth_context()
	var ordinal:int=context.get("ordinal",-1)
	var row:Dictionary=context.get("row",{})
	var authored:bool=ordinal>=0 and not row.is_empty()
	var gate:Variant=Cad.physical(m.campaign.layout.paths,e.lane)
	if authored and row.has("ambush_progress"):
		gate="ambush:"+str(m.enemy_position(e).snapped(Vector2.ONE))
	var matches:bool=not authored or (row.get("enemy","")==e.actor and int(row.get("lane",-1))==int(e.lane)
		and bool(row.get("boss",false))==e.has("boss") and bool(row.get("cart_hunter",false))==bool(e.get("cart_hunter",false)))
	if authored and row.has("ambush_progress"):
		matches=matches and is_equal_approx(float(e.distance),float(row.ambush_progress)*m.path_length(e.lane))
	if authored and row.has("throw_damage"):matches=matches and int(e.get("throw_damage",-1))==int(row.throw_damage)
	if authored and row.has("throw_armor"):matches=matches and int(e.get("throw_armor",-1))==int(row.throw_armor)
	var due:int=row.get("at_tick",b.tick)
	var data:Dictionary={"id":e.id,"actor":e.actor,"lane":e.lane,"tick":b.tick,"gate":gate,"ordinal":ordinal,"path_distance":e.distance,
		"xy":str(m.enemy_position(e)),"speed":m.combat.speed(e)*m.STEP,"pose":e.pose,"source":"queue" if authored else "pending",
		"row":row.duplicate(true) if authored else {},"scheduled_tick":due,"delay_ticks":int(b.tick)-due,"actual_payload_match":matches}
	if not authored or row.has("ambush_progress"):_touched[e.id]=true
	for prev:Dictionary in w.spawn:
		if prev.tick!=b.tick or prev.source!="queue" or not authored:continue
		if prev.gate==gate:w.same_mouth+=1
		else:w.cross_mouth+=1
	w.spawn.append(data)

