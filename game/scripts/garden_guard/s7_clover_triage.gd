extends RefCounted
## G041 W2 pilot. The rest of the campaign still uses the existing ally heal.
const ID := "clover_medic"
const LEVEL := "G041"
const WAVE := 1
const REVISION := 1
const WINDUP := 20
const TRIGGER_PERCENT := 45
const HEAL := 10
const RADIUS := 112.0

static func active(b: Dictionary) -> bool:
	var revision: Variant=b.get("clover_triage_revision",0)
	return revision is int and revision==REVISION and b.level==LEVEL and b.wave==WAVE

static func can_help(c, e: Dictionary, candidate: Dictionary) -> bool:
	return candidate.id!=e.id and candidate.actor not in [ID,"slimelet"] and candidate.lane==e.lane \
		and c.m.targetable(candidate) and c.pos(candidate).distance_squared_to(c.pos(e))<=RADIUS*RADIUS

static func priority(a: Dictionary, z: Dictionary) -> bool:
	if (a.target>=0)!=(z.target>=0):
		return a.target>=0
	var left: int=a.hp*z.max_hp
	var right: int=z.hp*a.max_hp
	if left!=right:
		return left<right
	return a.distance>z.distance if a.distance!=z.distance else a.id<z.id

static func step(c, b: Dictionary, e: Dictionary, heals: Array) -> void:
	if e.target>=0 or c.Balance.frozen(e,b.tick) or e.control_until>b.tick \
			or e.get("quiet_until",0)>b.tick or e.push_at==b.tick:
		c.interrupt_support(e)
		return
	var p: Vector2=c.pos(e)
	if e.cast_at>=0:
		if b.tick<e.cast_at:
			return
		for candidate in b.enemies:
			if candidate.id!=e.cast_targets[0] or not can_help(c,e,candidate) or candidate.hp>=candidate.max_hp:
				continue
			heals.append({"from":e.id,"to":candidate.id,"amount":HEAL,"snail":true,"clover_triage":true,
				"origin":[p.x,p.y]})
			e.cast_at=-1
			e.cast_targets=[]
			return
		c.interrupt_support(e)
		return
	if e.get("clover_spent",false) or b.tick<e.cast_ready:
		return
	var wounded: Array=[]
	for candidate in b.enemies:
		if can_help(c,e,candidate) and candidate.hp*100<=candidate.max_hp*TRIGGER_PERCENT:
			wounded.append(candidate)
	if wounded.is_empty():
		return
	wounded.sort_custom(priority)
	var candidate: Dictionary=wounded[0]
	var q: Vector2=c.pos(candidate)
	e.clover_spent=true # Even an interrupted emergency cannot turn into recurring sustain.
	e.cast_targets=[candidate.id]
	e.cast_at=b.tick+WINDUP
	c.m.pose(e,"support_windup",WINDUP+1)
	c.m.events.append({"kind":"s5_support_warning","from":e.id,"effect":"heal","position":[p.x,p.y],
		"targets":[[q.x,q.y]],"target_ids":[candidate.id],"duration":WINDUP,"cast_label":text_for("warning"),"actor":ID,"source_id":e.id})

static func source(c, id: int) -> Dictionary:
	for e in c.m.state.battle.enemies:
		if e.id==id and e.hp>0 and e.actor==ID:
			return e
	return {}

static func may_land(c, h: Dictionary, target: Dictionary) -> bool:
	var e:=source(c,h.from)
	return not e.is_empty() and can_help(c,e,target)

static func feedback(c, h: Dictionary, landed: Dictionary, amount: int) -> void:
	var e:=source(c,h.from)
	if amount<=0:
		if not e.is_empty():c.m.pose(e,"support_interrupt",10)
		# No receiver marker or heal sound when another heal filled this
		# target earlier in settlement, or the locked target went away.
		c.m.events.append({"kind":"s5_support_interrupt","from":h.from,"source_id":h.from,"actor":ID})
		return
	if not e.is_empty():c.m.pose(e,"support_cast",10)
	var q: Vector2=c.pos(landed)
	c.m.events.append({"kind":"s5_support_cast","from":h.from,"effect":"heal","position":h.origin,
		"targets":[[q.x,q.y]],"target_ids":[landed.id],"cast_label":text_for("cast"),"actor":ID,"source_id":h.from})
	c.m.events.append({"kind":"clover_triage_applied","from":h.from,"to":landed.id,
		"amount":amount,"hp_before":landed.hp-amount,"hp_after":landed.hp})

static func text_for(what: String) -> String:
	match what:
		"skilled":return "第 41 关第 2 波：会对一名快倒下的同路来客急救，最多恢复 10 点生命，每只只试一次。其他关卡仍是两名受伤同伴各回 4 点。"
		"wave":return "只会急救一个快倒下的同路来客，前摇 1 秒，最多回 10 点血。"
		"counter":return "看到三叶连向受伤来客时，可打断药果，也可先击退它想救的目标。"
		"cast":return "急救"
		_:return "急救准备"

static func validate(b: Dictionary) -> bool:
	if b.has("clover_triage_revision"):
		var revision: Variant=b.clover_triage_revision
		if not revision is int or revision!=REVISION or b.level!=LEVEL:
			return false
	for e in b.enemies:
		if active(b) and e.actor==ID and e.get("cast_at",-1)>=0 and not e.has("clover_spent"):
			return false
		if not e.has("clover_spent"):
			continue
		if not active(b) or e.actor!=ID or not e.clover_spent is bool or not e.clover_spent:
			return false
		if e.cast_at>=0 and e.cast_targets.size()!=1:
			return false
	return true
