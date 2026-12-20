extends "res://tests/s7_campaign_curve_audit.gd"
## Additional boss-only trace. The observed dictionary survives removal from enemies
## during the real terminal tick. There is no change to HP, attacks, map or AI.
class ObservedModel extends "res://scripts/garden_guard/s5_model.gd":
	var traces:Dictionary={}
	var lens:Dictionary={}
	var min_alive_guard_fraction:=1.0
	var below_quarter:Dictionary={}
	var aid_casts:=0
	func use_tool(id:String,p:Vector2,target_id:int=-1)->bool:
		var ok:bool=super.use_tool(id,p,target_id)
		if ok and id=="radish_aid":aid_casts+=1
		return ok
	func note(e:Dictionary,b:Dictionary,tick_no:int)->void:
		if not e.has("boss"):return
		if not lens.has(e.lane):lens[e.lane]=path_length(e.lane)
		var p:float=clampf(float(e.distance)/maxf(1.0,lens[e.lane]),0,1)
		var key:String=str(e.id)
		if not traces.has(key):traces[key]={"actor":e.actor,"boss":e.boss.id,"id":e.id,"lane":e.lane,"wave":int(b.wave)+1,"enter_tick":tick_no,"hp_first_observed":e.hp,"phase2_tick":-1,"phase2_progress":null,"max_progress":p,"progress":p,"last_tick":tick_no,"end_hp":e.hp,"time_past_75_ticks":0,"time_past_90_ticks":0,"blocked_ticks":0,"outcome":"active"}
		var z:Dictionary=traces[key]
		z.max_progress=maxf(float(z.max_progress),p);z.progress=p;z.last_tick=tick_no;z.end_hp=e.hp
		if e.boss.phase>=2 and z.phase2_tick<0:
			z.phase2_tick=tick_no;z.phase2_progress=p
		z.passed_pad_ids=e.boss.get("passed_pads",[]).duplicate()
		z.last_target=e.get("target",-1)
	func tick()->void:
		var b:Dictionary=state.battle
		var now:int=b.tick
		var hold:Array=[]
		for e in b.enemies:
			if e.has("boss"):hold.append(e);note(e,b,now)
		super.tick()
		b=state.battle
		for g in b.guardians:
			var ratio:float=float(g.hp)/maxf(1.0,guardian_stats(g).hp)
			if ratio>0:min_alive_guard_fraction=minf(min_alive_guard_fraction,ratio)
			if ratio>0 and ratio<=.25:below_quarter[g.id]=true
		for e in b.enemies:
			if not e.has("boss"):continue
			note(e,b,now)
			if not hold.has(e):hold.append(e)
		for e in hold:
			note(e,b,now)
			var z:Dictionary=traces[str(e.id)]
			z.time_past_75_ticks+=int(z.progress>=.75);z.time_past_90_ticks+=int(z.progress>=.90)
			z.blocked_ticks+=int(int(e.get("target",-1))>=0)
			if e.hp<=0 or not e in b.enemies or b.phase=="defeat":
				z.outcome="defeated" if e.hp<=0 or b.goal.get("boss_defeated",false) else "escaped" if b.goal.result=="boss_escaped" else "battle_lost_while_present"
				z.end_record=b.goal.result
				z.remaining_reachable_live_blockers=[]
				# A conservative count: live blocking guardians whose actual radius
				# intersects at least one future sample of that physical lane,
				# excluding guards that this boss has already pierced. Upper bound, not proof of a second intercept.
				for g in b.guardians:
					if g.hp<=0 or g.actor!="bigmouth" or g.pad in z.passed_pad_ids:continue
					var r:float=guardian_stats(g).radius
					var center:Vector2=pad_position(g.pad)
					for d in range(int(e.distance),int(lens[e.lane])+1,8):
						if center.distance_squared_to(enemy_position({"lane":e.lane,"distance":d}))<=r*r:
							z.remaining_reachable_live_blockers.append(g.pad);break

var observed:ObservedModel
func build_model(id:String,profile:String):
	var m=ObservedModel.new()
	var pred:Array=m.campaign.predecessors(id)
	if not prepared.has(id+profile):
		m.state.profile=history_profile(m,id)
		var receipt:Dictionary=Profiles.install(m,profile,pred.size(),["talents","partners"] if pred.size()<2 else [])
		prepared[id+profile]={"profile":m.state.profile.duplicate(true),"receipt":receipt}
	else:m.state.profile=prepared[id+profile].profile.duplicate(true)
	growth_receipt=prepared[id+profile].receipt
	source_sha=FileAccess.get_sha256(m.campaign.entries[id].path)
	m.state.mission_counter=pred.size()
	if not m.start_mission(false,id):return null
	observed=m
	return m

func audit(id:String,profile:String,variant:int)->Dictionary:
	observed=null
	var row:=super.audit(id,profile,variant)
	row["boss_trace"]=observed.traces.values() if observed!=null else []
	row["survival_detail"]={"min_alive_guard_fraction":observed.min_alive_guard_fraction,"guard_ids_below_quarter":observed.below_quarter.keys(),"aid_casts":observed.aid_casts} if observed!=null else {}
	row["boss_trace_note"]="Actual boss instance; last-stand reach is a geometry upper bound; missing means run ended before a boss spawned."
	return row
