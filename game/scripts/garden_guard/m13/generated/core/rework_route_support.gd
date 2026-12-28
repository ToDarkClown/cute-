extends "res://scripts/garden_guard/m13/generated/core/rework_route_combat_base.gd"
## Generated M13 runtime projection; source of truth: tests/rework_route_support.gd
## Real support casts; work is keyed to the performing guardian, not its pad.
const RouteBook=preload("res://scripts/garden_guard/m13/generated/core/rework_route_catalog.gd")
const M8Support=preload("res://scripts/garden_guard/m13/generated/core/m8_support.gd")
var paper_caster:Dictionary={}
var capture_bells=false
var bell_shields:Dictionary={}

func group_mist_allowed(g:Dictionary)->bool:
	return route(g)!="fog_runner"

func runner(e:Dictionary)->bool:
	return m.targetable(e) and not e.elite and not e.has("boss") and e.target==-1 and (e.get("charged",false) or e.get("move_up_until",0)>m.state.battle.tick)

func fog_fields()->void:
	super.fog_fields()
	if not m.active():return
	var b=m.state.battle
	for g in b.guardians:
		if g.actor!="fog" or not ready(g):continue
		var key=route(g)
		if key=="fog_corridor":
			var strip=rt(g).get("strip",{})
			if strip.get("end",0)<=b.tick:continue
			for e in b.enemies:
				if m.targetable(e) and e.lane==strip.lane and e.distance>=strip.lo and e.distance<=strip.hi:
					marker_slow(e,g.id,values(g).slow,b.tick+1)
					var extended:bool=e.distance<float(strip.get("base_lo",strip.lo))
					var overtime:bool=b.tick>=int(strip.get("base_end",strip.end))
					if extended or overtime:m67_direct(g,"paid_corridor_contact",e.id,1,2 if overtime else 1,"target_ticks","marker_applied")
		elif key=="fog_runner":
			var state=rt(g)
			var leaders=valid_enemies(g).filter(runner)
			if state.get("end",0)>b.tick and available(g) and not leaders.is_empty():
				var prior=enemy(state.get("runner",-1))
				if (prior.is_empty() or not runner(prior)) and leaders[0].id!=state.get("runner",-1):
					if not prior.is_empty():
						prior.s5_slows=prior.s5_slows.filter(func(v):return v.get("evo_source",-1)!=g.id)
					if mastered(g):state.end=mini(state.end+12,b.tick+40+m.growth_bonus("mist_ticks"))
					marker_slow(leaders[0],g.id,.4,state.end)
					state.runner=leaders[0].id
					consume(g)
					cue(g,"slow",leaders[0],pos(leaders[0]),state.end-b.tick)
					if t10_paint() and not prior.is_empty():m.route_events.back()["t10_src"]=pos(prior)
			if g.skill_in>0 or leaders.is_empty():continue
			g.skill_in=160
			state.end=b.tick+40+m.growth_bonus("mist_ticks")
			state.runner=leaders[0].id
			marker_slow(leaders[0],g.id,.4,state.end)
			m.pose(g,"aura",12)
			cue(g,"mist",leaders[0],pos(leaders[0]),1)

func skill_event(g:Dictionary,skill:String)->void:
	super.skill_event(g,skill)
	if not m.active() or skill!="thick_mist" or route(g)!="fog_corridor":return
	var candidates=valid_enemies(g)
	if candidates.is_empty():return
	var e:Dictionary=candidates[0]
	var back=48.0
	var duration=40
	if available(g):
		if mastered(g):duration=60
		back+=80
		consume(g)
	rt(g)["strip"]={"lane":e.lane,"lo":e.distance-back,"hi":e.distance+48,"end":m.state.battle.tick+duration}
	if m67_recording():
		rt(g).strip.base_lo=e.distance-48;rt(g).strip.base_end=m.state.battle.tick+40
		if back>48:m67_direct(g,"paid_corridor_extension",e.id,back-48,1,"pixels","state_grant")
	cue(g,"mist",e,pos(e),48+back,{"value":96})
	if t10_paint():
		var ends:Array=[]
		for i in 9:
			var d:=clampf(lerpf(float(e.distance)-back,float(e.distance)+48,float(i)/8),0,m.path_length(e.lane))
			ends.append(m.enemy_position({"lane":e.lane,"distance":d}))
		m.route_events.back()["t10_points"]=ends

func wounded(source:Dictionary,from:Dictionary,skip:Array,allow_beyond:bool)->Dictionary:
	var targets=[]
	for o in m.state.battle.guardians:
		if o.id in skip or o.id==source.id or o.hp<=0 or o.hp>=m.stats(o.actor).hp:continue
		if pad(o).distance_to(pad(from))>RouteBook.RELAY_REACH:continue
		if not allow_beyond and pad(o).distance_to(pad(source))>values(source).radius:continue
		targets.append(o)
	targets.sort_custom(func(a,c):
		var ra=float(a.hp)/m.stats(a.actor).hp
		var rc=float(c.hp)/m.stats(c.actor).hp
		return ra<rc if ra!=rc else a.id<c.id)
	return {} if targets.is_empty() else targets[0]

func settle_heals(heals:Array)->void:
	var start=m.events.size()
	super.settle_heals(heals)
	if not m.active():return
	var committed=m.events.slice(start)
	for event in committed:
		if event.kind!="heal" or event.snail or event.amount<=0:continue
		var g=unit_at(event.from)
		var target=unit_at(event.to)
		if g.get("actor")!="healer" or target.is_empty() or target.id==g.id:continue
		if m67_recording():_m67_log().native(m,g,"primary","guard_hp",int(event.amount))
		if M8Support.on(self):
			M8Support.on_heal(self,g,target,int(event.amount))
			continue
		if route(target)=="bigmouth_bump" and not rt(target).get("leaf",false):
			rt(target)["leaf"]=true
			cue(target,"charge",g,pad(target),1)
		play_beat(g)
		if route(g)!="healer_relay":continue
		var second=wounded(g,target,[target.id],false)
		var gain=heal_once(g,second,maxi(1,roundi(event.amount*.4)))
		if gain<=0:continue
		cue(g,"relay",second,pad(second),gain,{"effect":"second_target_heal","required_tier":0,"unit":"guard_hp","proof":"realized"})
		if not available(g):continue
		var third=wounded(g,second,[target.id,second.id],true)
		gain=heal_once(g,third,maxi(1,roundi(event.amount*(.4 if mastered(g) else .25))))
		if gain>0:
			consume(g)
			cue(g,"relay",third,pad(third),gain,{"effect":"third_target_heal","required_tier":1,"unit":"guard_hp","proof":"realized"})

func guardians(attacks:Array,heals:Array)->void:
	super.guardians(attacks,heals)
	if not m.active():return
	if M8Support.on(self):
		M8Support.idle_leaf(self)
		return
	var b=m.state.battle
	for g in b.guardians:
		if g.actor!="healer" or route(g)!="healer_leaf" or not ready(g):continue
		var r=rt(g)
		if r.get("leaf_used",false) or r.get("leaf",false):continue
		var within=b.guardians.filter(func(o):return o.hp>0 and o.id!=g.id and pad(o).distance_to(pad(g))<=values(g).radius)
		if within.is_empty() or within.any(func(o):return o.hp<m.stats(o.actor).hp):
			r.idle=0
			continue
		r.idle=r.get("idle",0)+1
		if r.idle>=40:
			r.leaf=true
			cue(g,"charge",g,pad(g),1)

func settle_seed_projectiles(chains:Dictionary)->void:
	super.settle_seed_projectiles(chains)
	if M8Support.on(self):M8Support.redirect_chestnuts(self)

func rescue_candidate(target:Dictionary,attack:Dictionary)->Dictionary:
	if target.is_empty() or target.hp<=0:return {}
	var b=m.state.battle
	var cap:int=m.stats(target.actor).hp
	var amount=Balance.damage(attack.amount,m.stats(target.actor).get(attack.damage_type+"_resist_pct",0),attack.get("penetration",0))
	if target.actor=="bigmouth" and target.brace_until>b.tick:
		amount=maxi(1,roundi(amount*(70-m.growth_bonus("brace_pct"))/100.0))
	if target.hp<cap*.35 or target.hp-maxi(0,amount-target.shield)>=cap*.35:return {}
	for g in b.guardians:
		if g.actor!="healer" or not ready(g) or route(g)!="healer_leaf" or not rt(g).get("leaf",false) or g.id==target.id:continue
		if pad(g).distance_to(pad(target))<=values(g).radius:return g
	return {}

func paper(g:Dictionary)->void:
	var key=route(g)
	if key not in ["claude_fold","claude_trap"]:
		super.paper(g)
		return
	var start=m.events.size()
	paper_caster=g if key=="claude_fold" else {}
	super.paper(g)
	paper_caster={}
	for ev in m.events.slice(start):
		if ev.kind!="s5_seal":continue
		var b=m.state.battle
		var p=Vector2(ev.position[0],ev.position[1])
		if key=="claude_fold":return # only actual shield gains are emitted in grant_shield
		cue(g,"snare",{},p,ev.radius)
		if not available(g):return
		var groups={}
		for e in b.enemies:
			if m.targetable(e) and pos(e).distance_to(p)<=ev.radius:
				groups.get_or_add(e.lane,[]).append(e)
		var best:Array=[]
		for lane in groups:
			var line:Array=groups[lane]
			line.sort_custom(func(a,c):return a.distance>c.distance if a.distance!=c.distance else a.id<c.id)
			if line.size()>=2 and (best.is_empty() or urgent(line[0],best[0])):best=line
		if best.is_empty():return
		var n=0
		for e in best.slice(1,3):
			if e.distance>=best[0].distance:continue
			marker_slow(e,g.id,.4,b.tick+(90 if mastered(g) else 80))
			n+=1
		if n>0:
			consume(g)
			cue(g,"slow",best[1],pos(best[1]),n)
		return

func grant_shield(g:Dictionary,amount:int,source:String)->int:
	var b=m.state.battle
	var old=g.get("shield_pools",{}).get(source,{})
	var before:int=old.get("amount",0) if old.get("until",0)>b.tick else 0
	var got=super.grant_shield(g,amount,source)
	if capture_bells and source=="calm":bell_shields.get_or_add(g.id,[]).append(got)
	if source=="seal" and m.active():
		if got>0 and not paper_caster.is_empty():cue(paper_caster,"fold",g,pad(g),got)
		var state=rt(g)
		var layers:Array=state.get_or_add("fold_layers",[])
		if before==0:layers.clear()
		var after:int=g.shield_pools.get("seal",{}).get("amount",0)
		var tracked=0
		for layer in layers:tracked+=layer.hp
		if before>tracked:layers.append({"owner":-1,"hp":before-tracked})
		if after>before:
			var who=paper_caster.get("id",-1)
			var same=layers.filter(func(layer):return layer.owner==who)
			if same.is_empty():layers.append({"owner":who,"hp":after-before})
			else:same[0].hp+=after-before
	return got

func break_paper(target:Dictionary,layers:Array,loss:int)->void:
	# Formal shield pools keep their native cap/refresh rule. Track only new HP
	# contributed by each caster; pure refresh/expiry cannot manufacture a break.
	for layer in layers.duplicate():
		if loss<=0:return
		var used=mini(loss,layer.hp)
		layer.hp-=used
		loss-=used
		if layer.hp>0:continue
		layers.erase(layer)
		pass_shield(target,layer.owner)

func pass_shield(target:Dictionary,source_id:int)->void:
	var owner=unit_at(source_id)
	if owner.is_empty() or not ready(owner) or route(owner)!="claude_fold" or not available(owner):return
	var candidates=m.state.battle.guardians.filter(func(o):return o.id!=target.id and o.hp>0 and o.shield<10 and pad(target).distance_to(pad(o))<=112)
	candidates.sort_custom(func(a,c):return a.shield<c.shield if a.shield!=c.shield else a.id<c.id)
	for o in candidates:
		var gain=grant_shield(o,5 if mastered(owner) else 3,"evo_paper")
		if gain>0:
			consume(owner)
			cue(owner,"shield",o,pad(o),gain)
			if t10_paint():m.route_events.back()["t10_src"]=pad(target)-Vector2(0,16)
			return

func bells()->void:
	if M8Support.on(self):
		M8Support.bells(self)
		return
	var n=m.events.size()
	capture_bells=m.active()
	bell_shields.clear()
	super.bells()
	capture_bells=false
	if not m.active():return
	for ev in m.events.slice(n):
		if ev.kind!="bell_pulse":continue
		var g=unit_at(ev.from)
		var key=route(g)
		if key=="bell_duet":
			rt(g)["concert"]={"targets":ev.targets.duplicate(),"heard":[],"end":m.state.battle.tick+values(g).buff_ticks+m.growth_bonus("bell_ticks")}
			cue(g,"beat",g,pad(g),ev.targets.size())
		if ev.get("effect")=="shield":
			for id in ev.targets:
				var gains=bell_shields.get(id,[])
				var got=0 if gains.is_empty() else int(gains.pop_front())
				var target=unit_at(id)
				if key=="bell_watch" and got>0 and not target.is_empty():cue(g,"shield",target,pad(target),got)

func play_beat(who:Dictionary)->void:
	if M8Support.on(self):
		M8Support.real_action(self,who)
		return
	var b=m.state.battle
	for g in b.guardians:
		if g.actor!="bell" or not ready(g) or route(g)!="bell_duet" or not available(g):continue
		var concert=rt(g).get("concert",{})
		if concert.get("end",0)<=b.tick or who.id not in concert.targets or who.id in concert.heard:continue
		concert.heard.append(who.id)
		if concert.heard.size()<2:continue
		var duo=[]
		for id in concert.heard:
			var o=unit_at(id)
			if o.is_empty():return
			duo.append(o)
		var saved=0
		for o in duo:
			var before:int=o.cooldown
			o.cooldown=maxi(1,o.cooldown-maxi(1,int(values(o).interval_ticks*.7) if mastered(g) else int(values(o).interval_ticks/2))) if o.cooldown>0 else 0
			saved+=before-o.cooldown
		if saved>0:
			consume(g)
			cue(g,"duet",who,pad(who),saved)
			if t10_paint():m.route_events.back()["t10_points"]=duo.map(func(o):return pad(o)-Vector2(0,18))

func watch_hurt(who:Dictionary)->void:
	var b=m.state.battle
	for g in b.guardians:
		if g.actor!="bell" or not ready(g) or route(g)!="bell_watch" or not available(g) or g.id==who.id or pad(g).distance_to(pad(who))>values(g).radius:continue
		var times=rt(g).get_or_add("hurt_times",{})
		times[who.id]=b.tick
		var recent=times.keys().filter(func(id):return times[id]>=b.tick-20)
		if recent.size()<2 or g.cooldown<=1:continue
		var before:int=g.cooldown
		g.cooldown=maxi(1,before-(30 if mastered(g) else 20))
		consume(g)
		cue(g,"watch",who,pad(g),before-g.cooldown,{"master_extra":maxi(0,before-g.cooldown-20)} if mastered(g) else {})
