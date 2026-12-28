extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m8_support.gd
## M8 support resolver. Only live battle instances on the opt-in branch reach this file.
## rt() is the session's per-guardian/per-wave store. Do not mutate formal progress.
const Balance=preload("res://scripts/garden_guard/s5_balance.gd")
const REACH=176.0

static func on(c)->bool:
	return "m8_enabled" in c.m and bool(c.m.m8_enabled) and c.m.active()

static func emit(c,g:Dictionary,kind:String,to:Dictionary,point:Vector2,amount:float,details:Dictionary={},origin:Variant=null)->void:
	c.cue(g,kind,to,point,amount,details)
	if not c.m.route_events.is_empty():
		var event:Dictionary=c.m.route_events.back()
		if origin is Vector2:event.t10_src=origin
		event["m8"]=true
		for key in ["effect","required_tier","proof","unit","source_enemy","leg"]:
			if details.has(key):event[key]=details[key]

static func on_heal(c,g:Dictionary,first:Dictionary,gain:int)->void:
	if gain<=0 or not c.ready(g) or first.is_empty() or first.hp<=0 or first.id==g.id:return
	if c.route(first)=="bigmouth_bump" and not c.rt(first).get("leaf",false):
		charge_bite(c,first,g)
	real_action(c,g)
	match c.route(g):
		"healer_leaf":
			if not c.paid(g) or not can_store_leaf(c,g):return
			var r:Dictionary=c.rt(g)
			r.heal_count=int(r.get("heal_count",0))+1
			if r.heal_count>=2:store_leaf(c,g)
		"healer_relay":
			var tier:int=c.m.tier(g.id)
			var second:Dictionary=c.wounded(g,first,[first.id],tier>=1)
			if second.is_empty():return
			var raw:int=maxi(1,roundi(gain*(.65 if tier>=1 else .4)))
			var actual:int=c.heal_once(g,second,raw)
			if actual<=0:return
			var bonus:int=maxi(0,actual-maxi(1,roundi(gain*.4)))
			var beyond:bool=c.pad(second).distance_to(c.pad(g))>c.values(g).radius
			var paid_leg:bool=tier>=1 and (bonus>0 or beyond)
			emit(c,g,"relay",second,c.pad(second),actual,{"effect":"paid_relay_second" if paid_leg else "second_target_heal","required_tier":1 if paid_leg else 0,"unit":"guard_hp","proof":"realized","leg":2},c.pad(first)-Vector2(0,14))
			if tier<2:return
			var r:Dictionary=c.rt(g)
			var b:Dictionary=c.m.state.battle
			if r.get("third_count",0)>=2 or b.tick<r.get("third_ready",0):return
			var third:Dictionary=c.wounded(g,second,[first.id,second.id],true)
			if third.is_empty():return
			actual=c.heal_once(g,third,maxi(1,roundi(gain*.4)))
			if actual<=0:return
			r.third_count=int(r.get("third_count",0))+1
			r.third_ready=b.tick+120
			emit(c,g,"relay",third,c.pad(third),actual,{"effect":"third_target_heal","required_tier":2,"unit":"guard_hp","proof":"realized","leg":3},c.pad(second)-Vector2(0,14))

static func can_store_leaf(c,g:Dictionary)->bool:
	var r:Dictionary=c.rt(g)
	return not r.get("leaf",false) and r.get("rescue_count",0)<(2 if c.mastered(g) else 1)

static func store_leaf(c,g:Dictionary)->void:
	var r:Dictionary=c.rt(g)
	r.leaf=true
	r.idle=0
	r.heal_count=0
	emit(c,g,"charge",g,c.pad(g),1,{"effect":"leaf_ready","required_tier":0,"unit":"leaf","proof":"state_grant"})

static func idle_leaf(c)->void:
	for g:Dictionary in c.m.state.battle.guardians:
		if g.actor!="healer" or c.route(g)!="healer_leaf" or not c.ready(g) or not can_store_leaf(c,g):continue
		var r:Dictionary=c.rt(g)
		var full=false
		for o:Dictionary in c.m.state.battle.guardians:
			if o.hp<=0 or o.id==g.id or c.pad(o).distance_to(c.pad(g))>c.values(g).radius:continue
			if o.hp<c.m.stats(o.actor).hp:
				full=false
				break
			full=true
		r.idle=(int(r.get("idle",0))+1) if full else 0
		if r.idle>=40:store_leaf(c,g)

static func charge_bite(c,g:Dictionary,source:Dictionary)->void:
	var r:Dictionary=c.rt(g)
	r.leaf=true
	r.bites=0
	emit(c,g,"charge",source,c.pad(g),1,{"effect":"bump_ready","required_tier":0,"proof":"state_grant","unit":"charge"})

static func bite(c,g:Dictionary,front:Dictionary,chains:Dictionary)->void:
	if c.held_by.get(front.id,-1)!=g.id:return
	var r:Dictionary=c.rt(g)
	var b:Dictionary=c.m.state.battle
	if not r.get("leaf",false):
		r.bites=int(r.get("bites",0))+1
		if r.bites<(3 if c.paid(g) else 4):return
		charge_bite(c,g,g)
	var tail:Dictionary={}
	var nearest=INF
	for e:Dictionary in b.enemies:
		if e.id==front.id or e.lane!=front.lane or e.elite or e.has("boss") or not c.m.targetable(e):continue
		var gap:float=front.distance-e.distance
		if gap>0 and gap<=88 and (gap<nearest or (gap==nearest and e.id<tail.id)):
			tail=e
			nearest=gap
	if tail.is_empty():return
	var impact:int=c.extra(g,tail,maxi(1,roundi(c.values(g).damage*.5)),chains,"bump")
	if impact<=0:return
	r.leaf=false
	emit(c,g,"bump",tail,c.pos(tail),impact,{"effect":"backline_impact","required_tier":0,"proof":"realized","unit":"enemy_hp"},c.pos(front))
	if not c.paid(g) or tail.hp<=0 or tail.distance<=0 or tail.push_at>=0 or not c.can_control(tail,true):return
	if r.get("bump_count",0)>=(2 if c.mastered(g) else 1) or b.tick<r.get("bump_ready",0):return
	c.reserve_control(tail,true)
	tail.push_at=b.tick+1
	tail.push_distance=48.0 if c.mastered(g) else 32.0
	r.bump_count=int(r.get("bump_count",0))+1
	r.bump_ready=b.tick+60
	emit(c,g,"push",tail,c.pos(tail),minf(tail.push_distance,tail.distance),{"effect":"bump_scheduled","required_tier":2 if r.bump_count>1 else 1,"proof":"state_grant","unit":"pixels"},c.pos(front))
	if c.m67_recording():c._m67_log().schedule_push(c.m,g,tail)

static func cover_for(c,who:Dictionary,hot:bool)->Dictionary:
	if who.is_empty() or who.hp<=0 or who.actor=="bigmouth":return {}
	var b:Dictionary=c.m.state.battle
	if b.tick<c.rt(who).get("protected_ready",0):return {}
	var best:Dictionary={}
	var nearest=INF
	for g:Dictionary in b.guardians:
		if g.actor!="bigmouth" or c.route(g)!="bigmouth_cover" or not c.ready(g) or (hot and not c.paid(g)):continue
		var r:Dictionary=c.rt(g)
		if r.get("cover_count",0)>=(2 if c.mastered(g) else 1) or b.tick<r.get("cover_ready",0):continue
		var d:float=c.pad(who).distance_squared_to(c.pad(g))
		if d>REACH*REACH or not b.enemies.any(func(e):return e.hp>0 and e.target==g.id and c.held_by.get(e.id,-1)==g.id and c.m.targetable(e)):continue
		if d<nearest or (d==nearest and g.id<best.id):
			best=g
			nearest=d
	if best.is_empty():return {}
	c.rt(who)["protected_ready"]=b.tick+80
	var chosen:Dictionary=c.rt(best)
	chosen.cover_count=int(chosen.get("cover_count",0))+1
	chosen.cover_ready=b.tick+80
	if c.paid(best):
		var duration:int=20 if c.mastered(best) else 12
		best.brace_until=maxi(best.brace_until,b.tick+duration)
		emit(c,best,"brace",best,c.pad(best),duration,{"effect":"intercept_brace","required_tier":1,"proof":"state_grant","unit":"ticks"})
	return best

static func cover_hit(c,g:Dictionary,intended:Dictionary,lost:int,source:int)->void:
	emit(c,g,"cover",intended,c.pad(g),lost,{"effect":"redirected_shell_hit","required_tier":0,"unit":"protector_hp_lost","proof":"realized","source_enemy":source},c.pad(intended)-Vector2(0,15))

static func redirect_chestnuts(c)->void:
	var b:Dictionary=c.m.state.battle
	# Native Chestnut.settle applies its *own* 3-tick burn; no extra direct damage.
	# Retarget only the impact about to land, never an already active burn.
	var shots:Array=b.get("ember_shots",[])
	for i in range(shots.size()-1,-1,-1):
		var shot:Dictionary=shots[i]
		if shot.land>b.tick:continue
		var intended:Dictionary=c.unit_at(shot.to)
		var protector:=cover_for(c,intended,true)
		if protector.is_empty():continue
		shot.to=protector.id
		emit(c,protector,"cover",intended,c.pad(protector),1,{"effect":"redirected_ember_impact","required_tier":1,"unit":"projectile","proof":"realized","source_enemy":shot.from},c.pad(intended)-Vector2(0,15))

static func before_hit(c,who:Dictionary,a:Dictionary)->Dictionary:
	if who.hp<=0:return {}
	var b:Dictionary=c.m.state.battle
	var snap:Dictionary={}
	for key in who.get("shield_pools",{}):
		if str(key).begins_with("m8watch_") and who.shield_pools[key].amount>0:
			snap[key]=who.shield_pools[key].amount
	var ticket={"watch":snap}
	var stats:Dictionary=c.m.stats(who.actor)
	var raw:int=Balance.damage(int(a.amount),int(stats.get(a.damage_type+"_resist_pct",0)),int(a.get("penetration",0)))
	if who.actor=="bigmouth" and who.brace_until>b.tick:
		raw=maxi(1,roundi(raw*(70-c.m.growth_bonus("brace_pct"))/100.0))
	var net:int=maxi(0,raw-who.shield)
	if net<=0 or who.hp-net>=stats.hp*.35:return ticket
	var best:Dictionary={}
	var dmin=INF
	for medic:Dictionary in b.guardians:
		if medic.id==who.id or medic.actor!="healer" or not c.ready(medic) or c.route(medic)!="healer_leaf":continue
		var r:Dictionary=c.rt(medic)
		if not r.get("leaf",false) or r.get("rescue_count",0)>=(2 if c.mastered(medic) else 1) or b.tick<r.get("rescue_ready",0):continue
		if not c.paid(medic) and who.hp<stats.hp*.35:continue
		var dist:float=c.pad(who).distance_squared_to(c.pad(medic))
		if dist<=pow(c.values(medic).radius,2) and (dist<dmin or (dist==dmin and medic.id<best.id)):
			best=medic
			dmin=dist
	if best.is_empty():return ticket
	var r:Dictionary=c.rt(best)
	r.leaf=false
	r.idle=0
	r.heal_count=0
	r.rescue_count=int(r.get("rescue_count",0))+1
	r.rescue_ready=b.tick+120
	ticket.medic=best.id
	ticket.would_fall=who.hp<=net
	if b.get("m12_trial",false):
		# No below-threshold ally rescue at E0; no second rescue from this
		# same instance in one wave at E0/E1. Do not treat every heal as paid.
		ticket.m12_rescue_req=2 if int(r.rescue_count)>1 else (1 if c.paid(best) and (who.hp<stats.hp*.35 or ticket.would_fall) else 0)
	if c.paid(best):
		var amount:=6 if c.mastered(best) else 4
		var grant:int=c.grant_shield(who,amount,"m8leaf_"+str(best.id))
		if grant>0:
			emit(c,best,"shield",who,c.pad(who),grant,{"effect":"leaf_guard","required_tier":1,"proof":"state_grant","unit":"shield_hp"})
	return ticket

static func after_hit(c,who:Dictionary,_a:Dictionary,ticket:Dictionary,lost:int)->void:
	if ticket.is_empty():return
	var actual_shields:Dictionary={}
	for key in ticket.watch:
		var consumed:int=int(ticket.watch[key])-int(who.shield_pools.get(key,{}).get("amount",0))
		if consumed<=0:continue
		var owner_id:=int(str(key).split("_")[1])
		actual_shields[owner_id]=int(actual_shields.get(owner_id,0))+consumed
	for owner_id in actual_shields:
		var ring:Dictionary=c.unit_at(owner_id)
		if not ring.is_empty() and c.route(ring)=="bell_watch":
			emit(c,ring,"m8_watch_absorb",who,c.pad(who),int(actual_shields[owner_id]),{"effect":"own_watch_shield_absorbed","required_tier":0,"proof":"realized","unit":"shield_hp"})
	var medic:Dictionary=c.unit_at(int(ticket.get("medic",-1)))
	if not medic.is_empty() and who.hp>0:
		if c.paid(medic) and ticket.would_fall:
			emit(c,medic,"m8_leaf_saved",who,c.pad(who),1,{"effect":"lethal_hit_prevented","required_tier":1,"unit":"guard_down","proof":"realized"})
		if c.paid(medic) or who.hp<c.m.stats(who.actor).hp*.35:
			var heal:int=c.heal_once(medic,who,maxi(1,roundi(c.values(medic).heal*.5)))
			if heal>0:emit(c,medic,"rescue",who,c.pad(who),heal,{"effect":"leaf_rescue_heal","required_tier":int(ticket.get("m12_rescue_req",0)),"proof":"realized","unit":"guard_hp"})
	if lost>0 or not actual_shields.is_empty():watch_alarm(c,who,lost,actual_shields)

static func watch_alarm(c,who:Dictionary,lost:int,shield_owners:Dictionary)->void:
	var b:Dictionary=c.m.state.battle
	for ring:Dictionary in b.guardians:
		if ring.actor!="bell" or ring.id==who.id or not c.ready(ring) or not c.paid(ring) or c.route(ring)!="bell_watch":continue
		if c.pad(ring).distance_to(c.pad(who))>c.values(ring).radius or (lost<=0 and not shield_owners.has(ring.id)):continue
		var r:Dictionary=c.rt(ring)
		if r.get("watch_done",false):continue
		var times:Dictionary=r.get_or_add("watch_hits",{})
		times[who.id]=b.tick
		var recent:Array=times.keys().filter(func(id):return int(times[id])>=b.tick-30)
		if recent.size()<2 or ring.cooldown<=1:continue
		var before:int=ring.cooldown
		ring.cooldown=maxi(1,before-(30 if c.mastered(ring) else 20))
		r.watch_done=true
		r.watch_bonus=c.mastered(ring)
		r.watch_risk=recent.duplicate()
		emit(c,ring,"watch",who,c.pad(ring),before-ring.cooldown,{"effect":"watch_advance","required_tier":1,"proof":"realized","unit":"ticks"})

static func risk(c,g:Dictionary)->float:
	var health:float=float(g.hp+g.shield)/maxf(1,c.m.stats(g.actor).hp)
	var targeted=false
	for e:Dictionary in c.m.state.battle.enemies:
		if e.hp>0 and (e.target==g.id or e.get("throw_target",-1)==g.id or e.get("ember_mark",-1)==g.id):
			targeted=true
			break
	return health-(.25 if targeted else 0.0)

static func grant_watch(c,ring:Dictionary,target:Dictionary,bonus:bool)->int:
	var used=0
	for key in target.shield_pools:
		if str(key).begins_with("m8watch_") and target.shield_pools[key].until>c.m.state.battle.tick:
			used+=int(target.shield_pools[key].amount)
	var total=0
	# Separate source and bonus pools: a four-point pulse cannot refresh an
	# earlier six-point bonus or another bell's unspent shield.
	for leg in (2 if bonus else 1):
		var key:String="m8watch_%d_%d"%[ring.id,leg]
		var prior:int=target.shield_pools.get(key,{}).get("amount",0)
		var budget:int=mini(4 if leg==0 else 2,maxi(0,(4 if leg==0 else 6)-used+prior))
		if budget<=0 or budget<prior:continue
		var grant:int=c.grant_shield(target,budget,key)
		total+=grant
		used+=grant
	return total

static func busy(c,o:Dictionary)->bool:
	if not c.ready(o):return false
	if o.actor!="healer":return not c.valid_enemies(o).is_empty()
	for friend:Dictionary in c.m.state.battle.guardians:
		if friend.id!=o.id and friend.hp>0 and friend.hp<c.m.stats(friend.actor).hp and c.pad(o).distance_to(c.pad(friend))<=c.values(o).radius:return true
	return false

static func refresh_speed(g:Dictionary,sources:Dictionary,tick:int)->void:
	var best=1.0
	var end=0
	for id in sources.keys():
		var s:Dictionary=sources[id]
		if s.end<=tick:
			sources.erase(id)
			continue
		if s.factor<best or (is_equal_approx(s.factor,best) and s.end>end):
			best=s.factor
			end=s.end
	g.buff_until=end
	g.buff_multiplier=best

static func bells(c)->void:
	var b:Dictionary=c.m.state.battle
	for o:Dictionary in b.guardians:
		if o.get("buff_until",0)>0 and o.buff_until<=b.tick:
			var r:Dictionary=c.rt(o)
			if r.has("m8_tempo"):refresh_speed(o,r.m8_tempo,b.tick)
	for g:Dictionary in b.guardians:
		if g.actor!="bell" or g.cooldown>0 or not c.ready(g):continue
		var key:String=c.route(g)
		var d:Dictionary=c.values(g)
		var calm:bool=c.guardian_form(g)=="bell_calm"
		var duet:bool=key=="bell_duet"
		var allies:Array=c.bell_targets(g,b.guardians,calm)
		if allies.size()<(1 if calm else 2):continue
		var r:Dictionary=c.rt(g)
		var ranks:Dictionary={}
		var bonus:bool=calm and key=="bell_watch" and bool(r.get("watch_bonus",false))
		var danger_id=-1
		var best_risk=INF
		for o:Dictionary in allies:
			var v:Dictionary=c.values(o)
			var productive:=1 if (duet and c.paid(g) and busy(c,o)) else 0
			ranks[o.id]=[productive,float(v.get("heal",v.damage))/maxf(1,v.interval_ticks)]
			if bonus and o.id in r.get("watch_risk",[]):
				var score:=risk(c,o)
				if score<best_risk or (score==best_risk and o.id<danger_id):
					best_risk=score
					danger_id=o.id
		allies.sort_custom(func(a,h):
			if calm:
				if a.id==danger_id or h.id==danger_id:return a.id==danger_id and h.id!=danger_id
				return a.shield<h.shield if a.shield!=h.shield else a.id<h.id
			if ranks[a.id][0]!=ranks[h.id][0]:return ranks[a.id][0]>ranks[h.id][0]
			return ranks[a.id][1]>ranks[h.id][1] if ranks[a.id][1]!=ranks[h.id][1] else a.id<h.id)
		var targets:Array=[]
		var gains:Array=[]
		var n:int=3 if calm else (2 if duet else int(d.max_targets))
		var end:int=b.tick+(50 if duet and c.paid(g) else int(d.get("buff_ticks",40)))+c.m.growth_bonus("bell_ticks")
		for o:Dictionary in allies.slice(0,n):
			if calm:
				var grant:=grant_watch(c,g,o,bonus and o.id==danger_id)
				if grant>0:
					gains.append(o.id)
					if key=="bell_watch":
						emit(c,g,"shield",o,c.pad(o),grant,{"effect":"watch_shield_gain","required_tier":2 if bonus and o.id==danger_id and grant>4 else 0,"proof":"state_grant","unit":"shield_hp"})
			else:
				var sources:Dictionary=c.rt(o).get_or_add("m8_tempo",{})
				sources[g.id]={"end":end,"factor":d.interval_multiplier}
				refresh_speed(o,sources,b.tick)
			targets.append(o.id)
			if o.id not in b.report.buff_coverage:b.report.buff_coverage.append(o.id)
		if bonus:r.watch_bonus=false
		if duet:
			r.concert={"targets":targets.duplicate(),"heard":{},"end":end}
			emit(c,g,"beat",g,c.pad(g),targets.size(),{"effect":"concert_started","required_tier":0,"proof":"state_grant","unit":"targets"})
		c.observe(g.id,"buff_applications",targets.size())
		g.cooldown=c.recovery_interval(g,roundi((80 if calm else 60)*Balance.attack_slow(c.m,g,b.tick)))
		c.m.pose(g,"attack",8)
		c.m.events.append({"kind":"bell_pulse","from":g.id,"targets":targets,"effect":"shield" if calm else "attack_up","position":[c.pad(g).x,c.pad(g).y],"t10_shield_ids":gains})

static func real_action(c,who:Dictionary)->void:
	var b:Dictionary=c.m.state.battle
	var wr:Dictionary=c.rt(who)
	var pending:Dictionary=wr.get("m8_return",{})
	if not pending.is_empty() and b.tick>pending.at:
		var owner:Dictionary=c.unit_at(pending.bell)
		if not owner.is_empty():emit(c,owner,"m8_duet_return",who,c.pad(who),1,{"effect":"actual_action_after_advance","required_tier":1,"proof":"realized","unit":"actions"})
		wr.erase("m8_return")
	wr.m8_last_normal=b.tick
	var eligible:Array=[]
	for g:Dictionary in b.guardians:
		if g.actor!="bell" or not c.ready(g) or c.route(g)!="bell_duet" or not c.paid(g):continue
		var r:Dictionary=c.rt(g)
		var concert:Dictionary=r.get("concert",{})
		if concert.get("end",0)<=b.tick or who.id not in concert.get("targets",[]) or b.tick<r.get("duet_ready",0) or r.get("duet_count",0)>=(2 if c.mastered(g) else 1):continue
		if wr.get("beat_claim",-1)==b.tick:continue
		concert.heard[who.id]=b.tick
		if concert.heard.size()>=2:eligible.append(g)
	eligible.sort_custom(func(a,h):return a.id<h.id if c.m.tier(a.id)==c.m.tier(h.id) else c.m.tier(a.id)>c.m.tier(h.id))
	for g:Dictionary in eligible:
		var r:Dictionary=c.rt(g)
		var concert:Dictionary=r.concert
		var duo:Array=[]
		for id in concert.heard:
			var o:Dictionary=c.unit_at(id)
			if o.is_empty() or not c.ready(o) or c.rt(o).get("beat_claim",-1)>=concert.heard[id]:continue
			duo.append(o)
		if duo.size()!=2:continue
		var saved=0
		for o:Dictionary in duo:
			var before:int=o.cooldown
			var reduction:int=int(c.values(o).interval_ticks*(.70 if c.mastered(g) else .5))
			o.cooldown=maxi(1,before-reduction) if before>0 else 0
			var actual:int=before-o.cooldown
			saved+=actual
			if actual>0:c.rt(o)["m8_return"]={"bell":g.id,"at":b.tick}
		if saved==0:continue
		for o:Dictionary in duo:c.rt(o)["beat_claim"]=concert.heard[o.id]
		concert.heard.clear()
		r.duet_ready=b.tick+120
		r.duet_count=int(r.get("duet_count",0))+1
		emit(c,g,"duet",who,c.pad(who),saved,{"effect":"duet_advance","required_tier":2 if r.duet_count>1 else 1,"proof":"realized","unit":"ticks"})
		c.m.route_events.back()["t10_points"]=duo.map(func(o):return c.pad(o)-Vector2(0,18))
		break

