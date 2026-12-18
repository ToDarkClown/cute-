extends RefCounted
## Separate confirmed-action state. Shell thrower keeps its own selection and attack cycle.
const ID := "chestnut_slinger"
const RADIUS := 156.0
const WINDUP := 20
const FLIGHT := 9
const RELOAD := 64
const INTERRUPT_RECOVERY := 32
const DURATION := 60
const PERIOD := 20
const BURN_DAMAGE := 2

static func guard(b: Dictionary, id: int) -> Dictionary:
	for g in b.guardians:
		if g.id == id and g.hp > 0:
			return g
	return {}

static func nearest(c, e: Dictionary) -> Dictionary:
	var p: Vector2 = c.pos(e)
	var best := {}
	var best_d := RADIUS*RADIUS
	for g in c.m.state.battle.guardians:
		if g.hp <= 0:
			continue
		var dist := p.distance_squared_to(c.pad(g))
		if dist <= RADIUS*RADIUS and (dist < best_d or (dist == best_d and (best.is_empty() or g.id < best.id))):
			best_d = dist
			best = g
	return best

static func disabled(c, b: Dictionary, e: Dictionary) -> bool:
	return e.target >= 0 or c.Balance.frozen(e,b.tick) or e.get("control_until",0)>b.tick \
		or e.get("quiet_until",0)>b.tick or e.get("push_at",-1)==b.tick

static func interrupt(c, e: Dictionary) -> void:
	if e.get("ember_at",-1) < 0:
		return
	e.ember_at = -1
	e.ember_mark = -1
	e.ember_ready = c.m.state.battle.tick + INTERRUPT_RECOVERY
	c.m.pose(e,"interrupt",10)
	c.enemy_cue(ID,e.id,"cancel","burn",c.pos(e),"打断")

static func begin(c, b: Dictionary) -> void:
	for e in b.enemies:
		if e.actor != ID or e.hp <= 0:
			continue
		if disabled(c,b,e):
			interrupt(c,e)
			continue
		if e.get("ember_at",-1)>=0 or b.tick<e.get("ember_ready",0):
			continue
		var mark := nearest(c,e)
		if mark.is_empty():
			continue
		e.ember_at = b.tick + WINDUP
		e.ember_mark = mark.id
		c.m.pose(e,"windup",WINDUP+1)
		c.enemy_cue(ID,e.id,"warn","burn",c.pos(e),"瞄准热栗",[c.cue_target(mark,true)],WINDUP)

static func settle(c, b: Dictionary, chains: Dictionary) -> void:
	for e in b.enemies:
		if e.actor != ID or e.get("ember_at",-1)<0:
			continue
		var g := guard(b,e.ember_mark)
		if e.hp<=0 or g.is_empty() or disabled(c,b,e) or c.pos(e).distance_squared_to(c.pad(g))>RADIUS*RADIUS:
			interrupt(c,e)
		elif b.tick>=e.ember_at:
			e.ember_at=-1
			e.ember_mark=-1
			e.ember_ready=b.tick+RELOAD
			c.m.pose(e,"attack",FLIGHT)
			var p: Vector2=c.pos(e)
			b.get_or_add("ember_shots",[]).append({"from":e.id,"to":g.id,"land":b.tick+FLIGHT,"xy":[p.x,p.y]})
			c.m.events.append({"kind":"ember_launch","from":e.id,"to":g.id,"position":[p.x,p.y]})
			c.enemy_cue(ID,e.id,"flight","burn",p,"抛出热栗",[c.cue_target(g,true)],FLIGHT)
	var shots: Array=b.get("ember_shots",[])
	for i in range(shots.size()-1,-1,-1):
		var shot: Dictionary=shots[i]
		if shot.land>b.tick:
			continue
		shots.remove_at(i)
		var g := guard(b,shot.to)
		var origin: Vector2=c.cue_source_point(shot.from,shot.xy)
		if g.is_empty():
			c.enemy_cue(ID,shot.from,"cancel","burn",origin,"落空")
			continue
		# A new hit refreshes the period, not the next tick or the damage.
		if g.get("ember_until",-1)<b.tick:
			g.ember_next=b.tick+PERIOD
		g.ember_until=b.tick+DURATION
		g.ember_source=shot.from
		var p: Vector2=c.pad(g)
		# Preserve the existing local burn VFX event/contact position.
		c.m.events.append({"kind":"ember_impact","from":shot.from,"to":g.id,"position":[p.x,p.y]})
		c.enemy_cue(ID,shot.from,"cast","burn",origin,"灼烧",[c.cue_target(g,true)],DURATION)
	if shots.is_empty():
		b.erase("ember_shots")
	for g in b.guardians:
		if not g.has("ember_until"):
			continue
		if g.hp>0 and b.tick>=g.ember_next and b.tick<=g.ember_until:
			g.ember_next+=PERIOD
			c.apply_attack(c.action(g.ember_source,g.id,BURN_DAMAGE,ID,"ember","arcane"),chains)
		if g.hp<=0 or b.tick>=g.ember_until:
			clear_guard(g)

static func clear_guard(g: Dictionary) -> void:
	for key in ["ember_until","ember_next","ember_source"]:
		g.erase(key)

static func clear_wave(b: Dictionary) -> void:
	b.erase("ember_shots")
	for g in b.guardians:
		clear_guard(g)

static func _number(value: Variant, low: float, high: float, whole := true) -> bool:
	return (value is int or value is float) and is_finite(value) and value>=low and value<=high and (not whole or value==floor(value))

static func valid_state(b: Dictionary, authored: bool) -> bool:
	var tick: int=b.tick
	var next_id: int=b.next_id
	var live_battle: bool=b.phase=="battle"
	var shots: Variant=b.get("ember_shots",[])
	if not shots is Array or shots.size()>80 or (not shots.is_empty() and (not live_battle or not authored)):
		return false
	var pads := {}
	for g in b.guardians:
		pads[g.id]=true
		if not g.has("ember_until") and not g.has("ember_next") and not g.has("ember_source"):
			continue
		if not live_battle or not authored or not _number(g.get("ember_until"),tick,tick+DURATION) \
				or not _number(g.get("ember_next"),tick,tick+PERIOD) \
				or not _number(g.get("ember_source"),1,next_id-1):
			return false
	for e in b.enemies:
		if e.actor==ID and not authored:
			return false
		if not e.has("ember_at") and not e.has("ember_mark") and not e.has("ember_ready"):
			continue
		if e.actor!=ID or not _number(e.get("ember_at"),-1,tick+WINDUP) \
				or not _number(e.get("ember_mark"),-1,next_id-1) \
				or not _number(e.get("ember_ready",0),0,tick+RELOAD):
			return false
		if (e.ember_at<0 and e.ember_mark!=-1) or (e.ember_at>=0 and (not _number(e.ember_at,tick,tick+WINDUP) \
				or not pads.has(e.ember_mark))):
			return false
	var sources := {}
	for shot in shots:
		if not shot is Dictionary or not _number(shot.get("from"),1,next_id-1) or sources.has(shot.from) \
				or not _number(shot.get("to"),1,next_id-1) or not pads.has(shot.to) \
				or not _number(shot.get("land"),tick,tick+FLIGHT) or not shot.get("xy") is Array or shot.xy.size()!=2 \
				or not _number(shot.xy[0],-256,1216,false) or not _number(shot.xy[1],-256,796,false):
			return false
		sources[shot.from]=true
	return true
