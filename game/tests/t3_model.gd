extends "res://tests/treasure_model.gd"
## Private experiment. Never bind a route to the shared form or to a pad.
const LEVELS={"T3a":"G017","T3b":"G134","T3c":"G017"}
const PAIR="trial_pair"
var pair_enabled=true
var stage=""
var run_id=""
var owner=-1
var leaf=false
var restored_owner=-1
var choices=[]
var choice_index=0
var log_rows=[]
var cue={}
var count=0
var checkpoint_count=0
var event_boundary=0
var shot_boundary=0
var comparisons=[]

func enable_partner(id):
	var b=state.battle
	if "--test-user" not in OS.get_cmdline_user_args() or b.started or LEVELS.get(id)!=b.level:return
	stage=id
	run_id=b.id
	combat=PartnerCombat.new(self)

func active() -> bool:
	return stage!="" and state.battle.get("id")==run_id and state.battle.get("level")==LEVELS[stage]

func unit(id):
	for g in state.battle.guardians:
		if g.id==id and g.hp>0:return g
	return {}

func partners():
	var team=state.battle.guardians
	var helper="bigmouth" if stage=="T3b" else "healer"
	var lead="mushroom" if stage=="T3b" else "bigmouth"
	if not team.any(func(g):return g.actor==helper and g.hp>0):return []
	var ids=team.filter(func(g):return g.actor==lead and g.hp>0).map(func(g):return g.id)
	ids.sort()
	return ids

func present():
	var b=state.battle
	if not pair_enabled or not active() or b.phase!="reward":return
	var options=[]
	if stage=="T3a" and b.wave==3 and b.wave+1==level().waves.size() and b.reward_queue[0].source==b.id+"_ordinary_3":
		for card in ["bite","thick_hide","herbs"]:
			var spec=lookup(data.upgrades,card)
			if card not in b.upgrades and b.guardians.any(func(g):return g.hp>0 and g.actor==spec.target):
				options.append(card)
		if options.size()<3:options.append("food_bonus" if "food_bonus" not in b.upgrades else "field_rations")
	elif stage in ["T3b","T3c"] and b.wave==1 and b.reward_kind=="form" and b.form=="":
		choices=partners()
		choice_index=0
		options=[PAIR if not choices.is_empty() else "route_health","route_attack","route_speed"]
	else:return
	# Project only the live offer after the formal checkpoint has been captured.
	var entry=b.reward_queue[0]
	b.candidates=options.duplicate()
	entry.candidates=options
	entry.rarities=options.map(func(id):return RouteUpgrades.rarity(id) if b.reward_kind=="form" else s5.rarity_by_upgrade.get(id,"common"))

func choose_balance_upgrade(id:String,source:String)->bool:
	if id!=PAIR:return super.choose_balance_upgrade(id,source)
	var b=state.battle
	if not active() or b.phase!="reward" or b.reward_kind!="form" or not b.form.is_empty() or owner!=-1:return false
	if b.reward_queue.is_empty() or source!=b.reward_queue[0].source or not id in b.candidates:return false
	if choices.is_empty() or choices[choice_index] not in partners():return false
	owner=choices[choice_index]
	b.reward_queue.pop_front()
	continue_after_balance_reward()
	return true

func finish_wave()->void:
	super.finish_wave()
	if active():
		restored_owner=owner
		checkpoint_count=count
		event_boundary=log_rows.size()
		shot_boundary=comparisons.size()
		present()

func retry_wave()->bool:
	if not super.retry_wave():return false
	if active():
		owner=restored_owner
		count=checkpoint_count
		log_rows.resize(event_boundary)
		comparisons.resize(shot_boundary)
		leaf=false
		cue={}
		present()
	return true

func restart_campaign()->bool:
	var was_trial=active()
	if not super.restart_campaign():return false
	if was_trial:
		run_id=state.battle.id
		owner=-1
		restored_owner=-1
		count=0
		checkpoint_count=0
		event_boundary=0
		shot_boundary=0
		leaf=false
		choices=[]
		log_rows=[]
		comparisons=[]
		cue={}
	return true

func tick()->void:
	super.tick()
	if active() and (state.battle.phase!="battle" or unit(owner).is_empty()):leaf=false

func signal_hit(at,point,amount):
	count+=1
	cue={"from":at,"to":point,"amount":amount,"time":Time.get_ticks_msec()}

func route_member(id):
	return id==owner

func has_leaf(_id):
	return leaf

func mark_leaf(_id,value):
	leaf=value

class PartnerCombat extends HuntCombat:
	var held={}
	var decision={}
	var resolving=false

	func block_enemies()->void:
		super.block_enemies()
		held.clear()
		if not m.pair_enabled or m.owner<0 or not m.active():return
		for e in m.state.battle.enemies:
			if e.target<0 or e.target!=e.last_blocker or not e.first_contact or e.burrow_state in ["underground","emerging"]:continue
			var g=m.unit(e.target)
			if not g.is_empty() and g.actor=="bigmouth" and values(g).block>0 and m.targetable(e) and pos(e).distance_to(pad(g))<=values(g).radius:
				held[e.id]=g.id

	func guardians(attacks:Array,heals:Array)->void:
		resolving=true
		decision={}
		super.guardians(attacks,heals)
		resolving=false

	func valid_enemies(g:Dictionary)->Array:
		var candidates=super.valid_enemies(g)
		if not m.pair_enabled or not resolving or m.owner<0 or not m.active() or m.stage!="T3b" or not m.route_member(g.id) or candidates.is_empty():return candidates
		var b=m.state.battle
		var old=candidates[0]
		var preferred={}
		# Preserve the original sorted order within the blocked subset.
		if old.id!=b.focus_id:
			for e in candidates:
				if held.has(e.id):
					preferred=e
					break
		if not preferred.is_empty() and preferred.id!=old.id:
			candidates.erase(preferred)
			candidates.push_front(preferred)
		if g.cooldown==0:
			decision[g.id]={"wave":b.wave+1,"tick":b.tick,"pad":g.pad,"old":old.id,"old_actor":old.actor,"target":candidates[0].id,"actor":candidates[0].actor,"blocker":held.get(candidates[0].id,-1)}
		return candidates

	func settle_heals(heals:Array)->void:
		var start=m.events.size()
		super.settle_heals(heals)
		if not m.pair_enabled or m.owner<0 or not m.active() or m.stage!="T3c" :return
		for i in range(start,m.events.size()):
			var event=m.events[i]
			if event.kind=="heal" and not event.snail and m.route_member(event.to) and not m.has_leaf(event.to) and event.amount>0 and m.unit(event.from).get("actor")=="healer":
				m.mark_leaf(event.to,true)
				m.log_rows.append(["heal",m.state.battle.wave+1,m.state.battle.tick,event.from,event.amount])

	func behind(front):
		var best={}
		var gap=INF
		for e in m.state.battle.enemies:
			if e.id==front.id or e.lane!=front.lane or e.elite or e.has("boss") or not m.targetable(e):continue
			var delta=front.distance-e.distance
			if delta<=0 or delta>88:continue
			if delta<gap or (delta==gap and e.id<best.id):
				gap=delta
				best=e
		return best

	func apply_attack(a:Dictionary,chains:Dictionary)->int:
		var lost=super.apply_attack(a,chains)
		if not m.pair_enabled or m.owner<0 or not m.active() or not m.route_member(a.from) or a.kind!="normal" or not a.get("primary",false):return lost
		var b=m.state.battle
		if m.stage=="T3b" and decision.has(a.from):
			var shot=decision[a.from]
			shot.damage=lost
			m.comparisons.append(shot)
			if lost>0 and shot.blocker>=0:
				m.signal_hit(m.pad_position(shot.pad),Vector2(a.x,a.y),lost)
			decision.erase(a.from)
		elif m.stage=="T3c" and lost>0 and m.has_leaf(a.from) and held.get(a.to,-1)==a.from:
			var g=m.unit(a.from)
			if g.is_empty():return lost
			for front in b.enemies:
				if front.id!=a.to:continue
				var tail=behind(front)
				if tail.is_empty():break
				var raw=maxi(1,roundi(values(g).damage*0.5))
				var extra=super.apply_attack(action(g.id,tail.id,raw,g.actor,"trial_bump","physical"),chains)
				if extra>0:
					m.mark_leaf(g.id,false)
					m.log_rows.append(["bump",b.wave+1,b.tick,g.id,front.id,tail.id,front.distance-tail.distance,raw,extra])
					m.signal_hit(pos(front),pos(tail),extra)
					after_bump(g.id,tail)
				break
		return lost


	func after_bump(_id,_tail):pass
