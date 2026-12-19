extends RefCounted
## A map-side ally, never a collectible or player guardian. Clock spans waves.
const LEVEL := "G028"
const CLAIM := "frontline_scout_g028"
const BONUS := 900
const HP := 110
const REST_HP := 9
const CAP := 2
const PERIOD := 26
const HIT_FRAME := 6
const SWING_TICKS := 13
const POWER := 8
const NPC_ID := -728
const LANE := 1

const MAX_AUTHORED_BONUS := 240
const FIRST_ENCOUNTER := "G010"
const PARAMETERS := ["lane","position_ratio","hp","block","power","period_ticks","bonus"]
const REVISIT := {"lane":LANE,"position_ratio":0.18,"hp":HP,"block":CAP,"power":POWER,"period_ticks":PERIOD,"bonus":BONUS}

static func authored_valid(level: Dictionary) -> bool:
	if not level.has("frontline_outpost"):return true
	var spec=level.frontline_outpost
	if not spec is Dictionary or spec.size()!=PARAMETERS.size() or level.get("goal")!="survive":
		return false
	var recipe=level.get("recipe")
	if not recipe is Dictionary:return false
	var variants=recipe.get("variants")
	if not variants is Array or variants.is_empty():return false
	for k in PARAMETERS:
		var value=spec.get(k)
		if not (value is int or value is float) or not is_finite(float(value)):return false
		if k!="position_ratio" and float(value)!=floorf(value):return false
	for variant in variants:
		if not variant is Dictionary:return false
		var paths=variant.get("paths")
		if not paths is Array or spec.lane<0 or spec.lane>=paths.size():return false
	return spec.position_ratio>=0.12 and spec.position_ratio<=0.33 and spec.hp>=20 and spec.hp<=220 \
		and spec.block>=1 and spec.block<=3 and spec.power>=1 and spec.power<=14 \
		and spec.period_ticks>=19 and spec.period_ticks<=60 and spec.bonus>=0 and spec.bonus<=MAX_AUTHORED_BONUS

static func source(level: Dictionary) -> Dictionary:
	if level.has("frontline_outpost"):
		return level.frontline_outpost if authored_valid(level) else {}
	return REVISIT if level.get("id")==LEVEL else {}

static func hp_limit(s: Dictionary) -> int:
	return int(s.get("spec",REVISIT).hp)

static func reward(s: Dictionary) -> int:
	return int(s.get("spec",REVISIT).bonus)

static func claim_key(b: Dictionary) -> String:
	return "frontline_scout_"+str(b.get("level","")).to_lower()

static func install(m, previous: Dictionary, retry: bool) -> void:
	var b: Dictionary = m.state.battle
	if not m.campaign.entries.has(b.level) or m.campaign.overrides.has(b.level) or (retry and not previous.has("outpost")):
		return
	var spec := source(b.balance_level)
	if spec.is_empty():return
	var lane := int(spec.lane)
	b.outpost = {"rev":2,"spec":spec.duplicate(true),"lane":lane,"at":roundi(m.path_length(lane)*float(spec.position_ratio)),"hp":int(spec.hp),
		"clock":0,"start":-100,"fell":-100,"swings":0,"landed":0,"face":-1,
		"recovery_wave":0,"recovery_amount":0}

## Entry guide may anchor to the actor in board coordinates, or omit the beat for old missions.
static func teaching_target(m) -> Dictionary:
	var b: Dictionary=m.state.battle
	if b.get("level")!=FIRST_ENCOUNTER or not b.has("outpost") or b.get("growth_preview",false) or b.get("editor_preview",false):
		return {}
	return {"kind":"frontline_outpost","position":point(m),"lane":int(b.outpost.lane),"optional":true}

## Runs after a successful wave transition, before checkpoint or settlement.
static func recover_after_wave(b: Dictionary) -> void:
	if not b.has("outpost") or b.phase not in ["prep","reward","victory"] or b.hp<=0 or b.wave<=0 or b.wave-1 not in b.grown_waves:
		return
	var s: Dictionary=b.outpost
	if int(s.get("recovery_wave",0))>=b.wave:
		return
	s.recovery_wave=b.wave
	s.recovery_amount=mini(REST_HP,hp_limit(s)-int(s.hp)) if s.hp>0 else 0
	s.hp+=s.recovery_amount

static func point(m) -> Vector2:
	var s: Dictionary=m.state.battle.outpost
	return m.enemy_position({"lane":s.lane,"distance":s.at})

static func held(e: Dictionary, b: Dictionary) -> bool:
	return e.get("outpost_held", false) and b.get("outpost",{}).get("hp",0)>0

static func can_meet(c, e: Dictionary, s: Dictionary) -> bool:
	return c.m.targetable(e) and e.lane == s.lane and e.target < 0 and not e.has("boss") \
		and e.burrow_state not in ["warning","underground","emerging"] and not e.get("cart_hunter",false) \
		and e.distance >= s.at-27 and e.distance <= s.at+7

static func step(c, b: Dictionary, attacks: Array) -> void:
	var s: Dictionary = b.outpost
	s.clock += 1
	if s.hp <= 0: return
	var spec: Dictionary=s.get("spec",REVISIT)
	var contacts: Array = []
	for e in b.enemies:
		if e.get("outpost_held",false):
			if can_meet(c,e,s): contacts.append(e)
			else: e.erase("outpost_held")
	for e in b.enemies:
		if contacts.size() >= int(spec.block): break
		if e.get("outpost_held",false) or not can_meet(c,e,s): continue
		e.outpost_held = true
		if e.get("throw_at",-1)>=0:c.interrupt_throw(e)
		e.outpost_swing = s.clock + 10
		contacts.append(e)
	if contacts.is_empty(): return
	var age: int = s.clock-s.start
	if age >= int(spec.period_ticks):
		s.start = s.clock
		s.swings += 1
		s.face = -1 if c.pos(contacts[0]).x < point(c.m).x else 1
		age = 0
	if age == HIT_FRAME:
		for e in contacts:
			attacks.append(c.action(NPC_ID,e.id,int(spec.power),"","outpost_slash"))
			s.landed += 1

static func receive(c, b: Dictionary) -> void:
	var s: Dictionary = b.outpost
	if s.hp<=0:return
	for e in b.enemies:
		if not e.get("outpost_held",false) or e.hp<=0 or e.control_until>b.tick or c.Balance.frozen(e,b.tick) \
			or e.pose in ["support_windup","support_cast"] or e.get("outpost_swing",0)>s.clock:continue
		var d: Dictionary = c.m.definition(e.actor,false)
		e.outpost_swing = s.clock + maxi(13,d.interval_ticks)
		s.hp = maxi(0,s.hp-maxi(1,roundi(float(d.damage)*(1.2 if e.elite else 1.0))))
		c.m.pose(e,"attack",10)
		if s.hp==0:
			s.fell=s.clock
			for enemy in b.enemies: enemy.erase("outpost_held")
			c.m.events.append({"kind":"s7_mechanic_notice","mechanic":"outpost_fell","text":"前哨已退场，守住仓库仍可通关"})
			return

static func valid(b: Dictionary, p: Dictionary) -> bool:
	for k in p:
		if k is String and k.begins_with("frontline_scout_") and not p[k] is bool:return false
	if not b.has("outpost"):return true
	var s=b.outpost
	if not s is Dictionary:return false
	var snapshot=b.get("campaign_snapshot",{})
	if not snapshot is Dictionary:return false
	var level=b.get("balance_level",snapshot.get("level",{}))
	if not level is Dictionary or level.get("id")!=b.get("level"):return false
	var spec:=source(level)
	if spec.is_empty() or s.get("lane")!=spec.lane:return false
	if s.get("rev")==1:
		if b.get("level")!=LEVEL or s.has("spec"):return false
	elif s.get("rev")!=2 or s.get("spec")!=spec:
		return false
	for k in ["at","hp","clock","start","fell","swings","landed","face"]:
		var v=s.get(k)
		if not (v is int or (v is float and v==floorf(v))) or absf(v)>100000000:return false
	# The superseded medic budget/animation fields are accepted but ignored.
	for k in ["recovery_wave","recovery_amount"]:
		if not s.has(k):continue
		var value=s[k]
		var upper: int=b.get("wave",0) if k=="recovery_wave" else REST_HP
		if not (value is int or (value is float and value==floorf(value))) or value<0 or value>upper:return false
	return s.at>30 and s.at<1800 and s.hp>=0 and s.hp<=hp_limit(s) and s.clock>=0 and s.start<=s.clock \
		and s.fell<=s.clock and s.face in [-1,1] and (s.hp>0 or s.fell>=0)

static func award(b: Dictionary,p: Dictionary) -> int:
	if b.get("outpost",{}).get("hp",0)<=0 or p.get(claim_key(b),false) or b.get("growth_preview",false) or b.get("editor_preview",false):
		return 0
	return reward(b.outpost)
