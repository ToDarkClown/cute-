extends "res://tests/s7_campaign_curve_escort_guard.gd"
## Pilot for other escort routes. The level's actual public ambush entries select legal, pre-existing stations;
## no assumption that the IDs of any specific witness map apply elsewhere.
func setup_guards(m:RefCounted,roster:Array,policy:String,history:Array,support:bool)->void:
	var mode:=responding
	responding=false;super.setup_guards(m,roster,policy,history,support);responding=mode
	if not responding:return
	var b:Dictionary=m.state.battle
	if b.wave==0 or b.goal.kind!="escort":return
	var threatened:Array=[]
	for sp in m.level().waves[b.wave].spawns:
		if sp.has("ambush_progress"):threatened.append(m.enemy_position({"lane":sp.lane,"distance":m.path_length(sp.lane)*sp.ambush_progress}))
	if threatened.is_empty():return
	var used:Dictionary={};var reserved:Dictionary={}
	for priority in ["bigmouth","mushroom","longneck"]:
		var guard:Dictionary={}
		for g in b.guardians:
			if g.hp>0 and g.actor==priority and not used.has(g.id):guard=g;break
		if guard.is_empty():continue
		var costs:Array=[]
		for pad in b.route.pads.size():
			if m.GrainPads.blocked(b,pad) or reserved.has(pad):continue
			var others:Array=b.guardians.filter(func(actor):return actor.pad==pad and actor.hp>0 and actor.id!=guard.id)
			if not others.is_empty():continue
			var pos:Vector2=m.pad_position(pad)
			var worst:=0.0
			for v in threatened:worst=maxf(worst,pos.distance_to(v))
			costs.append([worst,pad])
		costs.sort_custom(func(a,c):return a[0]<c[0])
		for item in costs:
			var pad:int=item[1]
			if float(item[0])>float(m.guardian_stats(guard).radius)+3.:break
			if guard.pad==pad:reserved[pad]=true;used[guard.id]=true;break
			var prev:int=guard.pad;var old:int=b.food
			if m.swap_guardian(guard.id,pad):
				log_action(b,history,"move",{"from":prev,"to":pad,"actor":priority},old)
				audit_log.append(["public_route_redeploy",b.wave+1,priority,prev,pad,old,b.food,snappedf(item[0],.1)])
				reserved[pad]=true;used[guard.id]=true;break
func cast_curve(m,acts:Array,lengths:Array)->void:
	var b:Dictionary=m.state.battle
	if responding and b.goal.kind=="escort":
		var next_tick:=-1
		for sp in m.level().waves[b.wave].spawns:
			if sp.has("ambush_progress"):next_tick=int(sp.at_tick);break
		if next_tick>=0 and b.tick<next_tick:return
	super.cast_curve(m,acts,lengths)
