extends "res://scripts/garden_guard/m13/generated/core/rework_route_support.gd"
## Generated M13 runtime projection; source of truth: tests/rework_route_combat.gd
## Primary actions enter exactly once. Derived actions bypass this dispatcher.
const M16Strike=preload("res://scripts/garden_guard/m13/generated/core/m16r_corgi_strikes.gd")
const M8FireRain=preload("res://scripts/garden_guard/m13/generated/core/m8_fire_rain.gd")
const M12Benefit=preload("res://scripts/garden_guard/m13/generated/core/m12_benefit_evidence.gd")
var _m12_pool_frames:Array=[]
var redirected_hits:Array=[]

func fog_fields()->void:
	if m.m8_enabled and m.active():
		M8FireRain.step(self)
	else:super.fog_fields()

func paper(g:Dictionary)->void:
	if m.m8_enabled and m.active():return
	super.paper(g)

func settle_throws(chains:Dictionary)->void:
	if M8Ranged.M11Sniper.active(self) and m.active():M8Ranged.M11Sniper.settle(self,chains)
	super.settle_throws(chains)
	if m.m8_enabled and m.active():M8Ranged.mats(self,chains)

func settle_seed_projectiles(chains:Dictionary)->void:
	if not m.active():
		super.settle_seed_projectiles(chains)
		return
	redirected_hits.clear()
	var start=m.events.size()
	super.settle_seed_projectiles(chains)
	if redirected_hits.is_empty():return
	for ev in m.events.slice(start):
		if ev.kind!="enemy_skill_cue" or ev.get("phase")!="cast" or ev.get("effect")!="throw":continue
		for row in redirected_hits.duplicate():
			if row.source!=ev.from or row.intended not in ev.get("target_ids",[]):continue
			# The visual projectile still lands at the original marker, but its cue
			# never attributes the protector's health/shield loss to the back line.
			ev.intercepted_by=row.protector
			ev.redirected_hp_lost=row.lost
			ev.hp_lost=0
			ev.shield_lost=0
			ev.cast_label="代挡"
			redirected_hits.erase(row)
			break
	redirected_hits.clear()

func hit_throw(source:int,actor:String,raw:int,target:Dictionary,chains:Dictionary)->int:
	if M8Support.on(self):
		if actor==Balance.SHELL_THROWER:
			var protector:Dictionary=M8Support.cover_for(self,target,false)
			if not protector.is_empty():
				var actual:int=super.hit_throw(source,actor,raw,protector,chains)
				M8Support.cover_hit(self,protector,target,actual,source)
				redirected_hits.append({"source":source,"intended":target.id,"protector":protector.id,"lost":actual})
				return actual
		return super.hit_throw(source,actor,raw,target,chains)
	if not m.active() or actor!=Balance.SHELL_THROWER:return super.hit_throw(source,actor,raw,target,chains)
	var b=m.state.battle
	for g in b.guardians:
		if g.actor!="bigmouth" or not ready(g) or route(g)!="bigmouth_cover" or rt(g).get("covered",false):continue
		if not b.enemies.any(func(e):return e.target==g.id and held_by.get(e.id,-1)==g.id and m.targetable(e)):continue
		var friends=b.guardians.filter(func(o):return o.id!=g.id and o.hp>0 and o.actor!="bigmouth" and pad(g).distance_to(pad(o))<=176)
		friends.sort_custom(func(a,c):
			var ar=a.actor in ["longneck","deepseek","mushroom","claude","healer"]
			var cr=c.actor in ["longneck","deepseek","mushroom","claude","healer"]
			if ar!=cr:return ar
			var da=pad(g).distance_squared_to(pad(a))
			var dc=pad(g).distance_squared_to(pad(c))
			return da<dc if da!=dc else a.id<c.id)
		if friends.is_empty() or friends[0].id!=target.id:continue
		rt(g)["covered"]=true
		if paid(g):
			var duration=20 if mastered(g) else 12
			g.brace_until=maxi(g.brace_until,b.tick+duration)
			consume(g)
			cue(g,"brace",g,pad(g),duration,{"master_extra":8} if mastered(g) else {})
		var damage=super.hit_throw(source,actor,raw,g,chains)
		redirected_hits.append({"source":source,"intended":target.id,"protector":g.id,"lost":damage})
		cue(g,"cover",target,pad(g),damage)
		if t10_paint():m.route_events.back()["t10_src"]=pad(target)-Vector2(0,18)
		return damage
	return super.hit_throw(source,actor,raw,target,chains)

func apply_attack(a:Dictionary,chains:Dictionary)->int:
	if not m.active():return super.apply_attack(a,chains)
	if m.m8_enabled and a.actor=="claude" and a.kind=="normal" and a.get("primary",false):
		return M8FireRain.launch(self,a)
	var guard=unit_at(a.to)
	if not guard.is_empty():
		if M8Support.on(self):
			var ticket:Dictionary=M8Support.before_hit(self,guard,a)
			var logging:bool=M12Benefit.enabled(self) and not guard.get("shield_pools",{}).is_empty()
			var pools:Dictionary=M12Benefit.shield_snapshot(self,guard) if logging else {}
			var revised_guard:bool=guard.actor=="bigmouth" and M16Strike.enabled()
			var before_life:Dictionary=m.route_runtime_view(guard.id) if revised_guard else {}
			var prior:int=guard.get("shield_pools",{}).get(M16Strike.Guard,{}).get("amount",0) if revised_guard else 0
			var received:int=super.apply_attack(a,chains)
			if revised_guard:M16Strike.defend(self,guard,prior,before_life)
			if not pools.is_empty():M12Benefit.shield_settled(self,guard,pools)
			M8Support.after_hit(self,guard,a,ticket,received)
			return received
		var before_shield:int=guard.get("shield_pools",{}).get("seal",{}).get("amount",0)
		var layers:Array=rt(guard).get("fold_layers",[]) if before_shield>0 else []
		var saver=rescue_candidate(guard,a)
		if not saver.is_empty() and paid(saver):
			var gain=grant_shield(guard,6 if mastered(saver) else 4,"evo_rescue")
			if gain>0:cue(saver,"shield",guard,pad(guard),gain)
		var result=super.apply_attack(a,chains)
		if not saver.is_empty() and (result>0 or paid(saver)):
			rt(saver)["leaf_used"]=true
			rt(saver)["leaf"]=false
			if paid(saver):consume(saver)
			if guard.hp>0 and guard.hp<m.stats(guard.actor).hp*.35:
				var gain=heal_once(saver,guard,maxi(1,roundi(values(saver).heal*.5)))
				if gain>0:cue(saver,"rescue",guard,pad(guard),gain)
		if before_shield>0 and not layers.is_empty():break_paper(guard,layers,before_shield-guard.shield_pools.get("seal",{}).get("amount",0))
		if result>0:watch_hurt(guard)
		return result
	var contact:Dictionary=M16Strike.NONE
	var strike:Dictionary=a
	if a.actor=="bigmouth" and a.kind=="normal":
		contact=M16Strike.prepare(self,a)
		if contact.has("invalid"):return 0
		if contact.has("attack"):strike=contact.attack
	var lost=super.apply_attack(m8_adjust_attack(strike) if m.m8_enabled else strike,chains)
	if m67_recording() and lost>0:_m67_log().native(m,unit_at(a.from),str(a.kind),"enemy_hp",lost)
	if lost<=0 or a.kind!="normal" or not a.get("primary",false):return lost
	if not contact.is_empty():
		# A lethal primary is still a successful contact. Do not resolve the
		# entities again after damage or require a surviving front to emit it.
		play_beat(contact.g)
		M16Strike.settled(self,contact,lost,chains)
		return lost
	var g=unit_at(a.from)
	var front=enemy(a.to)
	if g.is_empty() or front.is_empty():return lost
	play_beat(g)
	match route(g):
		"bigmouth_bump":
			if M8Support.on(self):M8Support.bite(self,g,front,chains)
			elif rt(g).get("leaf",false) and held_by.get(front.id,-1)==g.id:bump(g,front,chains)
		"mushroom_burst":
			if held_by.has(front.id):
				cue(g,"burst",front,pos(front),lost)
				if available(g):echo(g,front,chains)
		"mushroom_mat":mat(g,front,chains)
		"longneck_pierce":
			if a.get("visual","")=="power_shot":pierce(g,front,chains)
		"longneck_snipe":
			if m.m8_enabled:
				M8Ranged.snipe(self,g,front,lost,a.get("visual","")=="power_shot")
			elif a.get("visual","")=="power_shot" and (front.get("throw_at",-1)>=0 or front.get("ember_at",-1)>=0 or front.get("cast_at",-1)>=0):
				cue(g,"aim",front,pos(front),lost)
				var interrupted=int(rt(g).get("interrupts",0))
				if available(g) and front.hp>0 and front.actor==Balance.SHELL_THROWER and front.throw_at>=0:
					interrupt_throw(front)
					rt(g)["interrupts"]=interrupted+1
					if interrupted+1>=(2 if mastered(g) else 1):consume(g)
					cue(g,"interrupt",front,pos(front),1,{"required_tier":2} if interrupted>0 else {})
	return lost

func bump(g:Dictionary,front:Dictionary,chains:Dictionary)->void:
	var best={}
	var gap=INF
	for e in m.state.battle.enemies:
		if e.id==front.id or e.lane!=front.lane or e.elite or e.has("boss") or not m.targetable(e):continue
		var d=front.distance-e.distance
		if d>0 and d<=88 and (d<gap or (d==gap and e.id<best.id)):
			gap=d
			best=e
	if best.is_empty():return
	var impact=extra(g,best,maxi(1,roundi(values(g).damage*.5)),chains,"bump")
	if impact<=0:return
	rt(g)["leaf"]=false
	cue(g,"bump",best,pos(best),impact)
	if t10_paint():m.route_events.back()["t10_src"]=pos(front)
	if available(g) and best.distance>0 and best.push_at<0 and can_control(best,true):
		reserve_control(best,true)
		best.push_at=m.state.battle.tick+1
		best.push_distance=48.0 if mastered(g) else 32.0
		consume(g)
		cue(g,"push",best,pos(best),minf(best.push_distance,best.distance))
		if m67_recording():_m67_log().schedule_push(m,g,best)
		if t10_paint():m.route_events.back()["t10_src"]=pos(front)

func echo(g:Dictionary,front:Dictionary,chains:Dictionary)->void:
	var d=values(g)
	var radius:float=d.splash_radius
	var outer=m.state.battle.enemies.filter(func(e):
		if e.lane!=front.lane or e.distance>=front.distance or not m.targetable(e):return false
		var gap=pos(front).distance_to(pos(e))
		return gap>radius and gap<=2*radius)
	if outer.is_empty():return
	outer.sort_custom(func(a,c):return a.distance>c.distance if a.distance!=c.distance else a.id<c.id)
	var tail:Dictionary=outer.pop_front()
	var victims=[tail]
	outer=outer.filter(func(e):return pos(e).distance_to(pos(tail))<=radius)
	outer.sort_custom(func(a,c):
		var da=pos(a).distance_squared_to(pos(tail))
		var dc=pos(c).distance_squared_to(pos(tail))
		return da<dc if da!=dc else a.id<c.id)
	if not outer.is_empty():victims.append(outer[0])
	var total=0
	for e in victims:total+=extra(g,e,roundi(d.damage*(1.0 if mastered(g) else .7))+m.growth_bonus("splash_damage"),chains,"echo")
	if total>0:
		consume(g)
		cue(g,"echo",tail,pos(tail),total)

func pierce(g:Dictionary,front:Dictionary,chains:Dictionary)->void:
	var p=pos(front)
	var aim=(p-pad(g)).normalized()
	if aim.length_squared()<.9:return
	var end=180 if paid(g) else 120
	var line=[]
	for e in m.state.battle.enemies:
		if e.id==front.id or e.lane!=front.lane or not m.targetable(e):continue
		var offset=pos(e)-p
		var along=offset.dot(aim)
		if along>0 and along<=end and absf(aim.cross(offset))<=24 and absf(e.distance-front.distance)<=end+24:
			line.append({"e":e,"along":along})
	line.sort_custom(func(a,c):return a.along<c.along if a.along!=c.along else a.e.id<c.e.id)
	var n=0
	var ordinal:=0
	for hit in line.slice(0,2 if paid(g) else 1):
		ordinal+=1
		var lost=extra(g,hit.e,maxi(1,roundi(values(g).damage*(.7 if n==0 or mastered(g) else .45))),chains,"pierce")
		if lost>0:
			n+=1
			var extended:bool=hit.along>120 or absf(hit.e.distance-front.distance)>144
			var pay_leg:bool=ordinal>1 or extended
			cue(g,"pierce",hit.e,pos(hit.e),lost,{"effect":"paid_line_hit" if pay_leg else "base_line_hit","required_tier":1 if pay_leg else 0,"unit":"enemy_hp","proof":"realized"})

func zone_for(g:Dictionary,kind:String)->Dictionary:
	for z in m.state.battle.zones:
		if z.get("owner")==g.id and z.get("kind")==kind and z.until>m.state.battle.tick:return z
	return {}

func mat(g:Dictionary,front:Dictionary,chains:Dictionary)->void:
	if m.m8_enabled:
		M8Ranged.plant(self,g,front)
		return
	var b=m.state.battle
	var prev=zone_for(g,"mycelium")
	var p=pos(front)
	if not prev.is_empty() and available(g):
		var old=Vector2(prev.x,prev.y)
		if old.distance_squared_to(p)>16*16:
			var inside=b.enemies.filter(func(e):return m.targetable(e) and pos(e).distance_to(old)<=60)
			inside.sort_custom(urgent)
			var total=0
			for e in inside.slice(0,5 if mastered(g) else 3):total+=extra(g,e,maxi(1,roundi((values(g).damage*.7+m.growth_bonus("splash_damage"))*.5)),chains,"echo")
			if total>0:
				consume(g)
				cue(g,"echo",inside[0],old,total)
	b.zones=b.zones.filter(func(z):return z.owner!=g.id)
	b.zones.append({"owner":g.id,"x":p.x,"y":p.y,"radius":60,"slow":.2,"until":b.tick+40,"kind":"mycelium"})
	cue(g,"mat",front,p,60)

func tidal(g:Dictionary)->void:
	var key=route(g)
	if key not in ["deepseek_pool","deepseek_rebound"]:
		super.tidal(g)
		return
	var b=m.state.battle
	var origin={}
	var chosen:Dictionary={}
	for e in valid_enemies(g):
		if key=="deepseek_pool" or (e.target==-1 and can_control(e,true)):
			chosen=e
			break
	if chosen.is_empty():return
	for e in b.enemies:origin[e.id]=e.get("push_at",-1)
	super.tidal(g)
	if g.skill_in<=0:return
	if key=="deepseek_pool":
		var pool=zone_for(g,"tide")
		if pool.is_empty():return
		rt(g)["pool"]={"lane":chosen.lane,"at":chosen.distance,"inside":{},"end":pool.until}
		cue(g,"pool",chosen,Vector2(pool.x,pool.y),88,{"effect":"tidal_pool","required_tier":0,"unit":"pixels","proof":"state_grant"})
	else:
		var pushed=[]
		for e in b.enemies:
			if e.push_at==b.tick+1 and origin.get(e.id,-1)!=e.push_at:pushed.append(e.id)
		if not pushed.is_empty():
			rt(g)["pushes"]={"at":b.tick+1,"ids":pushed}
			cue(g,"push",chosen,pos(chosen),pushed.size())

func move_enemies()->void:
	if not m.active():
		super.move_enemies()
		return
	var b=m.state.battle
	var before={}
	for e in b.enemies:
		if e.push_at==b.tick:before[e.id]=e.distance
	var record_moves:bool=m67_recording()
	var pending:Dictionary=_m67_log().before_pushes(m) if record_moves else {}
	if record_moves and b.get("m12_trial",false) and not b.zones.is_empty():_m12_pool_frames=M12Benefit.pool_before(self)
	super.move_enemies()
	if record_moves:_m67_log().resolve_pushes(m,pending)
	for g in b.guardians:
		if g.actor!="deepseek" or not ready(g) or not available(g):continue
		var key=route(g)
		if key=="deepseek_rebound":
			var job=rt(g).get("pushes",{})
			if job.get("at",-1)!=b.tick:continue
			var moved=[]
			for id in job.ids:
				var e=enemy(id)
				if not e.is_empty() and before.has(id) and before[id]-e.distance>.01 and m.targetable(e):moved.append(e)
			if moved.size()<2:continue
			moved.sort_custom(urgent)
			var landed:Dictionary=moved[0]
			var p=pos(landed)
			var struck=b.enemies.filter(func(e):return m.targetable(e) and pos(e).distance_to(p)<=60)
			struck.sort_custom(urgent)
			var total=0
			for e in struck.slice(0,3):total+=extra(g,e,maxi(1,roundi(values(g).damage*(.85 if mastered(g) else .6))),{},"rebound")
			if total>0:
				consume(g)
				cue(g,"rebound",landed,p,total)
				if t10_paint():m.route_events.back()["t10_src"]=m.enemy_position({"lane":landed.lane,"distance":before[landed.id]})
		elif key=="deepseek_pool":
			var pool=zone_for(g,"tide")
			var follow=rt(g).get("pool",{})
			if pool.is_empty() or follow.get("end",0)<=b.tick:continue
			var p=Vector2(pool.x,pool.y)
			for e in b.enemies:
				if e.lane!=follow.lane or e.elite or e.has("boss") or not m.targetable(e):continue
				var inside=pos(e).distance_to(p)<=pool.radius
				if not inside and follow.inside.has(e.id) and e.distance>follow.at:
					var to=m.enemy_position({"lane":e.lane,"distance":minf(m.path_length(e.lane),follow.at+(88 if mastered(g) else 64))})
					if record_moves and b.get("m12_trial",false):pool.m12_old_pool={"point":p,"until":int(pool.until)}
					pool.x=to.x
					pool.y=to.y
					if m.m8_enabled:
						pool.until=maxi(int(pool.until),int(b.tick)+(24 if mastered(g) else 16))
						follow.end=pool.until
					consume(g)
					var granted:float=minf(88.0 if mastered(g) else 64.0,maxf(0.0,m.path_length(e.lane)-follow.at))
					var meta:Dictionary={"effect":"tidal_relocation","required_tier":1,"unit":"pixels","proof":"state_grant"}
					if mastered(g):meta.master_extra=maxf(0.0,granted-64.0)
					cue(g,"pool",e,to,granted,meta)
					if m.m8_enabled:
						m.route_events.back()["m8_leg"]="roll"
						m.route_events.back()["m8_end_tick"]=pool.until
					if t10_paint():
						m.route_events.back()["t10_src"]=p
						m.route_events.back()["t10_points"]=[p,to]
					break
				if inside:follow.inside[e.id]=true
				else:follow.inside.erase(e.id)
