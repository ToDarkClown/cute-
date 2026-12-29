extends "res://scripts/garden_guard/model.gd"
## Generated M13 runtime projection; source of truth: tests/treasure_model.gd
## T1.1 / T2 only. Never part of state, save validation, formal rewards or the app bootstrap.
const FIELD = {"box":Vector2(676,178),"hay":Vector2(360,88),"vault":Vector2(592,408)}
const SLOPE = {"box":Vector2(614,478),"hay":Vector2(664,175),"vault":Vector2(366,324)}
const LIFE = {"box":12,"hay":24,"vault":40}
# Opt-in T10 R2: no change to production, T1/T5, or the signed T9/T10 baseline.
var t10_r2_hunt := false
const HUNT_ACTION := {"bigmouth":"bite","healer":"leaf","fog":"mist","bell":"resonate","longneck":"arrow","mushroom":"bomb","deepseek":"bounce","claude":"charm"}
const CONTACT_REACH := 72.0 # short lunge + box silhouette; never covers the full interception area
var points=FIELD
var mission=""
var splash=false
var last_blast={}
const GOLD = {"box":10,"hay":20,"vault":30}
var claimed := {}
var left := {}
var checkpoint := {}
var order := ""
var paid := 0
var history := []
var busy := {}
var session_id := ""

class HuntCombat extends "res://scripts/garden_guard/s5_combat_v2.gd":
	func bell_targets(bell: Dictionary, guards: Array, calm: bool) -> Array:
		var team := super.bell_targets(bell,guards,calm)
		# An explicitly ordered idle bell may strike the box rather than renew
		# an unneeded buff forever. The real pulse still wins when allies need it.
		if m.t10_r2_hunt and m.hunt_active() and m.order!="" and m.covers(bell,m.order) and not m.bell_needed(team,calm):
			return []
		return team

	func guardians(attacks: Array, heals: Array) -> void:
		super.guardians(attacks, heals)
		if not m.order.is_empty() and m.hunt_active():
			m.clean_step()

	# Only committed damage from the original primary hit carries a blast.
	func apply_attack(attack: Dictionary, chain_sources: Dictionary) -> int:
		var lost=super.apply_attack(attack,chain_sources)
		if lost>0 and m.splash and attack.actor=="mushroom" and attack.kind=="normal" and attack.get("primary",false) and m.hunt_active():
			for g in m.state.battle.guardians:
				if g.id==attack.from:
					m.blast(g,Vector2(attack.x,attack.y),values(g).splash_radius)
					break
		return lost

func treasure_life(key:String)->int:return int(LIFE.get(key,0))
func treasure_coin(key:String)->int:return int(GOLD.get(key,0))
func treasure_distance(key:String,from:Vector2)->float:return from.distance_to(points[key])

func blast(g,center,radius):
	var b=state.battle
	# One ordinary shot per source per simulation step.
	if last_blast.get(g.id,-1)==b.tick:return
	last_blast[g.id]=b.tick
	for key in points:
		if left[key]>0 and treasure_distance(key,center)<=radius:
			chip(key,g,"splash",center)

func chip(key,g,kind,origin):
	var b=state.battle
	left[key]-=1
	var receipt=[b.wave,b.tick,kind,g.id,key,left[key],g.cooldown,origin]
	if t10_r2_hunt and kind=="hit":receipt.append(HUNT_ACTION.get(g.actor,"tap"))
	history.append(receipt)
	if left[key]==0 and order==key:order=""

func enable(ledger := {}, with_splash=false) -> void:
	if "--test-user" not in OS.get_cmdline_user_args() or state.battle.level not in ["G017","G134"] or state.battle.started:
		return
	mission=state.battle.level
	points=SLOPE if mission=="G134" else FIELD
	splash=with_splash and mission=="G134"
	claimed=ledger
	var observer=combat.spawn_observer
	combat=HuntCombat.new(self)
	combat.spawn_observer=observer
	reset_run()

func active() -> bool:
	return hunt_active()

func hunt_active() -> bool:
	var b=state.battle
	return not session_id.is_empty() and b.get("level")==mission and b.id==session_id

func reset_run():
	session_id=state.battle.id
	left=LIFE.duplicate()
	for key in left:
		if claimed.has(mission+"/"+key):left[key]=0
	checkpoint=left.duplicate()
	order=""
	paid=0
	busy.clear()
	history.clear()

func restart_campaign() -> bool:
	var enabled=hunt_active()
	if not super.restart_campaign():return false
	if enabled:reset_run()
	return true

func start_wave() -> bool:
	if not super.start_wave():return false
	if hunt_active():
		last_blast.clear()
		checkpoint=left.duplicate()
	return true

func retry_wave() -> bool:
	var enabled=hunt_active()
	if not super.retry_wave():return false
	if enabled:
		left=checkpoint.duplicate()
		order=""
		busy.clear()
		history.append(["retry",state.battle.wave,left.duplicate()])
	return true

func pending() -> int:
	var amount=0
	for key in GOLD:
		if left[key]==0 and not claimed.has(mission+"/"+key):amount+=treasure_coin(key)
	return amount

func settle_trial():
	if not hunt_active() or state.battle.phase!="victory":return
	for key in GOLD:
		if left[key]==0 and not claimed.has(mission+"/"+key):
			var value:=treasure_coin(key)
			claimed[mission+"/"+key]=value if value!=GOLD[key] else true
			paid+=value

func tick() -> void:
	var running=hunt_active() and state.battle.phase=="battle"
	super.tick()
	if running and state.battle.phase!="battle":
		if order!="":history.append(["wave_end",order])
		order=""
		busy.clear()
		settle_trial()

func can_hunt(actor):
	return data.guardians.any(func(spec):return spec.id==actor) if t10_r2_hunt else actor in RouteUpgrades.RANGED

func covers(g,key):
	if g.hp<=0 or not points.has(key) or not can_hunt(g.actor):return false
	var d=guardian_stats(g)
	var radius:float=d.radius
	if t10_r2_hunt and g.actor=="bigmouth":radius=minf(radius,CONTACT_REACH)
	return (t10_r2_hunt or d.damage>0) and treasure_distance(key,pad_position(g.pad))<=radius

func wants_heal(g:Dictionary)->bool:
	var radius:float=combat.values(g).radius
	var at:Vector2=pad_position(g.pad)
	return state.battle.guardians.any(func(other):return other.id!=g.id and other.hp>0 and other.hp<stats(other.actor).hp and at.distance_to(pad_position(other.pad))<=radius)

func bell_needed(team:Array,calm:bool)->bool:
	if team.size()<(1 if calm else 2):return false
	for friend in team:
		if state.battle.enemies.any(func(e):return e.hp>0 and e.target==friend.id):return true
		if friend.actor=="healer":
			if wants_heal(friend):return true
		elif not combat.valid_enemies(friend).is_empty():return true
	return false

func reach_hint()->String:
	if not t10_r2_hunt:return "需要射程内的远程守卫"
	return "把守卫放近一点 · %s要贴近宝物"%str(definition("bigmouth").name)

func occupied(g):
	var b=state.battle
	if t10_r2_hunt:
		# A medic cannot fight healthy allies' enemies; only a patient, a direct
		# attack or a freeze interrupts their work. No heal or self-heal is invented.
		if g.actor=="healer":return Balance.frozen(g,b.tick) or wants_heal(g) or b.enemies.any(func(e):return e.hp>0 and e.target==g.id)
		if g.actor=="bell":
			var calm:bool=combat.guardian_form(g)=="bell_calm"
			if bell_needed(combat.bell_targets(g,b.guardians,calm),calm):return true
	return Balance.frozen(g,b.tick) or b.enemies.any(func(e):return e.hp>0 and e.target==g.id) or not combat.valid_enemies(g).is_empty()

func command_box(run_id,wave,key):
	var b=state.battle
	if not hunt_active() or run_id!=b.id or wave!=b.wave or b.phase!="battle" or left.get(key,0)<=0:return false
	if key!=order and not b.guardians.any(func(g):return covers(g,key)):return false
	history.append([b.wave,b.tick,"cancel" if order==key else ("select" if order=="" else "switch"),key])
	order="" if order==key else key
	busy.clear()
	return true

func clean_step():
	var b=state.battle
	var team=b.guardians.duplicate()
	team.sort_custom(func(a,c):return a.id<c.id)
	for g in team:
		if order=="":break
		if not covers(g,order):continue
		var blocked=g.target>=0 or occupied(g)
		if blocked!=busy.get(g.id,false):
			history.append([b.wave,b.tick,"defend" if blocked else "resume",g.id,g.cooldown,order])
		busy[g.id]=blocked
		if blocked or g.cooldown>0:continue
		var spend:int=effective_interval(g)
		if t10_r2_hunt and g.actor=="bell":
			spend=roundi((80 if combat.guardian_form(g)=="bell_calm" else 60)*Balance.attack_slow(self,g,b.tick))
		g.cooldown=combat.recovery_interval(g,spend)
		chip(order,g,"hit",pad_position(g.pad))
		pose(g,{"healer":"heal","fog":"aura"}.get(g.actor,"attack") if t10_r2_hunt else "attack",7)
