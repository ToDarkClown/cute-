extends "res://tests/t3_model.gd"
## Isolated second batch. Runtime-only state follows the formal pre-choice retry boundary.
const PRICE=4
var variant="A"
var inherit_once=false
var trained={} # Guard instance -> whether it inherited this purchase
var spent={}
var leaves={}
var transfers=[]
var effects=[]
var saved_training={}
var revision=0
var flash={}

func configure(route,mode,carry):
	if mode not in ["B","C","D","E"] or route not in ["T3b","T3c"]:return
	if mode=="E":enable({},route=="T3b")
	enable_partner(route)
	if not active():return
	variant=mode
	pair_enabled=mode!="B"
	inherit_once=carry
	combat=TrainingCombat.new(self)

func lead_actor():
	return "mushroom" if stage=="T3b" else "bigmouth"

func route_member(id):
	return pair_enabled and owner>=0 and unit(id).get("actor")==lead_actor()

func has_leaf(id):
	return leaves.has(id)

func mark_leaf(id,value):
	if value:leaves[id]=true
	else:leaves.erase(id)

func eligible(g):
	var b=state.battle
	return active() and variant in ["B","D","E"] and b.phase=="prep" and b.wave>=1 and g.get("hp",0)>0 and not trained.has(g.id) and g.actor==lead_actor() and (variant=="B" or route_member(g.id))

func quote(id):
	if not eligible(unit(id)):return []
	var b=state.battle
	return [b.id,b.wave,id,b.food,revision]

func train(ticket):
	if ticket.size()!=5 or ticket!=quote(ticket[2]) or state.battle.food<PRICE:return false
	state.battle.food-=PRICE
	trained[ticket[2]]=false
	revision+=1
	return true

func place(actor:String,pad:int,moving_id:int=-1)->bool:
	var previous_ids=state.battle.get("guardians",[]).map(func(g):return g.id)
	if not super.place(actor,pad,moving_id):return false
	if not active() or not inherit_once or actor!=lead_actor():return true
	for id in trained.keys():
		if trained[id] or not unit(id).is_empty():continue
		for g in state.battle.guardians:
			if g.id not in previous_ids and g.actor==actor and g.hp>0:
				trained.erase(id)
				trained[g.id]=true
				transfers.append([id,g.id])
				revision+=1
				return true
	return true

func start_wave()->bool:
	if not super.start_wave():return false
	spent.clear()
	leaves.clear()
	flash={}
	revision+=1
	return true

func finish_wave()->void:
	super.finish_wave()
	if active() and state.battle.phase!="battle":leaves.clear()
	if active() and state.battle.phase in ["reward","prep"]:
		saved_training={"trained":trained.duplicate(),"transfers":transfers.size(),"events":effects.size()}

func retry_wave()->bool:
	if not super.retry_wave():return false
	trained=saved_training.get("trained",{}).duplicate()
	transfers.resize(saved_training.get("transfers",0))
	effects.resize(saved_training.get("events",0))
	spent.clear()
	leaves.clear()
	flash={}
	revision+=1
	return true

func restart_campaign()->bool:
	if not super.restart_campaign():return false
	trained.clear()
	transfers.clear()
	saved_training={}
	effects=[]
	spent.clear()
	leaves.clear()
	flash={}
	revision+=1
	return true

func trigger(id,kind,target,p,amount):
	spent[id]=true
	effects.append([state.battle.wave+1,state.battle.tick,kind,id,target,amount])
	flash={"id":id,"point":p,"time":Time.get_ticks_msec(),"amount":amount}

class TrainingCombat extends PartnerCombat:
	func after_bump(id,tail):
		if not m.trained.has(id) or m.spent.has(id) or tail.distance<=0 or tail.push_at>=0 or not can_control(tail,true):return
		reserve_control(tail,true)
		tail.push_at=m.state.battle.tick+1
		tail.push_distance=32.0
		m.trigger(id,"push",tail.id,pos(tail),minf(tail.distance,32.0))

	func apply_attack(a:Dictionary,chains:Dictionary)->int:
		var lost=super.apply_attack(a,chains)
		if lost<=0 or not m.active() or not m.trained.has(a.from) or m.spent.has(a.from) or a.kind!="normal" or not a.get("primary",false):return lost
		var g=m.unit(a.from)
		if g.is_empty():return lost
		for front in m.state.battle.enemies:
			if front.id!=a.to:continue
			if m.stage=="T3b" and (not m.pair_enabled or held.has(front.id)):
				echo_blast(front,g,chains)
			elif not m.pair_enabled and m.stage=="T3c":
				var tail=behind(front)
				if not tail.is_empty():after_bump(g.id,tail)
			break
		return lost

	func echo_blast(front,g,chains):
		var d=values(g)
		var r=d.splash_radius
		var outer=[]
		var tail={}
		for e in m.state.battle.enemies:
			if not m.targetable(e) or e.lane!=front.lane or e.distance>=front.distance:continue
			var gap=pos(front).distance_to(pos(e))
			if gap<=r or gap>2*r:continue
			outer.append(e)
			if tail.is_empty() or e.distance>tail.distance or (e.distance==tail.distance and e.id<tail.id):tail=e
		if tail.is_empty():return
		var near={}
		var best=r
		for e in outer:
			if e.id==tail.id:continue
			var gap=pos(e).distance_to(pos(tail))
			if gap<best or (gap==best and (near.is_empty() or e.id<near.id)):
				near=e
				best=gap
		var raw=roundi(d.damage*.7)+m.growth_bonus("splash_damage")
		var total=0
		for victim in [tail,near]:
			if victim.is_empty():continue
			total+=super.apply_attack(action(g.id,victim.id,raw,g.actor,"trial_echo",d.damage_type),chains)
		if total>0:m.trigger(g.id,"echo",tail.id,pos(tail),total)

func deploy_trial(route):
	var team=[["bigmouth",10],["bigmouth",3],["healer",7]]
	if route=="T3b":
		farm(0)
		farm(state.battle.route.fertile_plot)
		team=[["bigmouth",4],["bigmouth",5],["mushroom",7],["healer",3]]
	for p in team:
		if not place(p[0],p[1]):return false
	return true
