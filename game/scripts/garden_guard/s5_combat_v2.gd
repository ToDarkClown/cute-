extends "res://scripts/garden_guard/s5_combat_v1.gd"
## Fixed 20 Hz confirmed actions. Unversioned S5 saves use the exact v1 resolver.
const Balance=preload("res://scripts/garden_guard/s5_balance.gd")
const Mechanics=preload("res://scripts/garden_guard/s7_2_mechanics.gd")
const Ember=preload("res://scripts/garden_guard/s7_chestnut_slinger.gd")
const Outpost=preload("res://scripts/garden_guard/s7_frontline_outpost.gd")
const Clover=preload("res://scripts/garden_guard/s7_clover_triage.gd")
const RoadScope=preload("res://scripts/garden_guard/s7_sluice_road_scope.gd")
const HareFormation=preload("res://scripts/garden_guard/s7_hare_formation.gd")
const CART_REACH := 23.0
const MOLE_STAGE_TICKS := 20
const MOLE_BURROW_SPEED := 48.0
const MOLE_MAX_TUNNEL := 196.0
const MOLE_LANE_TOLERANCE := 2.0
# Player feedback labels only; cast timing, recipients and effects remain in the resolver.
const SUPPORT_FEEDBACK := {
	"brass_beetle": ["摇铃", "慢一拍"], "wind_hare": ["集合", "快跑"],
	"frost_moth": ["霜翼蓄力", "冻住"], "clover_medic": ["准备疗伤", "疗伤"]
}
var guardian_values: Dictionary={}
# Diagnostic counters exist only while a balance test subscribes. They are never saved.
var observation: Variant = null
# Opt-in presentation observer, installed only around an eligible App combat tick.
var spawn_observer: Callable

func observe(source: int, metric_name: String, amount: int) -> void:
	if observation == null or source < 0 or amount <= 0:
		return
	if not observation.has(source):
		observation[source] = {}
	var unit: Dictionary = observation[source]
	unit[metric_name] = unit.get(metric_name, 0) + amount

func init_guardian(g: Dictionary) -> void:
	g.attack_count=0;g.skill_in=0;g.triage_in=0;g.brace_until=0;g.shield_pools={};g.shield=0
	g.seal_point=[];g.counter_until=0;g.retreated=false
	g.harvest_recovery=0

func prepare_guardian(g: Dictionary) -> void:
	# Farming happens in preparation; its shield starts its six-second life
	# with the next wave, whose tick counter is reset by the parent model.
	var harvest=g.get("shield_pools",{}).get("harvest",{}).get("amount",0)
	Ember.clear_guard(g)
	g.skill_in=0;g.triage_in=0;g.brace_until=0;g.shield_pools={};g.shield=0
	g.counter_until=0;g.retreated=g.hp<=0
	g.seal_point=[]
	for key in ["attack_slow_until","freeze_until","freeze_ready"]:g.erase(key)
	if harvest>0:Balance.shield(g,harvest,m.state.battle.tick,"harvest")

func recovery_interval(g: Dictionary,ordinary_ticks: int) -> int:
	var reduction=g.get("harvest_recovery",0)
	g.harvest_recovery=0
	return maxi(1,ordinary_ticks-reduction)

func rebuild_values() -> void:
	guardian_values.clear()
	for g in m.state.battle.guardians:guardian_values[g.id]=m.guardian_stats(g)

func values(g: Dictionary) -> Dictionary:
	return guardian_values[g.id] if guardian_values.has(g.id) else m.guardian_stats(g)

func spawn(s: Dictionary) -> void:
	if not m.is_balance_v2():super.spawn(s);return
	super.spawn(s)
	var b=m.state.battle;var e=b.enemies[-1];var d=m.definition(s.enemy,false)
	if b.has("sluice_auto"):m.Sluice.spawn_auto(b,e,s)
	var factor=s.get("resolved_factor",b.hp_multiplier*(1.6 if s.get("elite",false) else 1.0))
	e.hp=ceili(d.hp*factor);e.max_hp=e.hp;e.resolved_factor=factor
	e.armor_bonus=0;e.cooldown=0;e.heal_in=60;e.heal_warning=0;e.heal_targets=[]
	e.last_blocker=-1;e.first_contact=false;e.charge_warning=0;e.charge_spent=false;e.impact_done=false;e.collision_pending=0
	e.control_history=[];e.hard_ready=0;e.push_ready=0;e.push_at=-1;e.push_distance=0.0
	e.cart_contact=s.get("cart_contact",false)
	if s.get("cart_hunter", false):
		e.cart_hunter = true
		e.cooldown = 16
		if s.has("ambush_progress"):
			e.distance = s.ambush_progress * m.path_length(e.lane)
			Mechanics.record(b, {"kind": "ambush_spawn", "enemy": e.actor, "lane": e.lane, "progress": s.ambush_progress})
	if s.get("boss", false):
		var config: Dictionary = b.mechanics.boss
		var mode := Balance.regional_boss_block_mode(b)
		var spec := Mechanics.boss_spec(config, mode, b.level)
		e.hp = spec.get("hp", config.hp)
		e.max_hp = e.hp
		e.charge_spent = true
		e.boss = {"id": config.id, "skill": spec.skill, "phase": 1, "ready": b.tick + spec.get("first_ready", 32),
			"warning_until": -1, "active_until": -1, "summoned": 0}
		if mode == "breakthrough":
			e.boss.break_ready = false
			e.boss.piercing = false
			e.boss.passed_pads = []
		Mechanics.record(b, {"kind": "boss_enter", "boss": config.id, "hp": e.hp})
		if m.has_method("m19_boss_event"):m.m19_boss_event(b,e,false)
	if e.actor in Balance.SUPPORT_ENEMIES:
		e.cast_ready=b.tick+12
		e.cast_at=-1
		e.cast_targets=[]
	if s.has("throw_damage"):
		e.throw_damage=s.throw_damage
		if s.has("throw_armor"):e.throw_armor=s.throw_armor
		e.throw_target=-1
		e.throw_at=-1
		if e.actor==Balance.SHELL_THROWER:e.throw_ready=0
	if spawn_observer.is_valid():spawn_observer.call(b,e)

func speed(e: Dictionary) -> float:
	var d=m.definition(e.actor,false)
	var haste:=1.22 if e.get("move_up_until",0)>m.state.battle.tick else 1.0
	var boss: Dictionary = e.get("boss", {})
	if boss.get("skill") == "charge" and boss.active_until > m.state.battle.tick:
		var spec := Mechanics.boss_spec(m.state.battle.mechanics.boss, Balance.regional_boss_block_mode(m.state.battle), m.state.battle.level)
		return d.speed * spec.speed * (1.0 - e.get("slow", 0.0)) * haste
	return (d.get("charge_speed",d.speed) if e.charged else d.speed)*(1.0-e.get("slow",0.0))*haste

func eta(e: Dictionary) -> float:
	return (m.path_length(e.lane)-e.distance)/maxf(1.0,speed(e)) if e.target==-1 else INF

func urgent(a: Dictionary,c: Dictionary) -> bool:
	var x=eta(a);var y=eta(c)
	return x<y if x!=y else a.id<c.id

func valid_enemies(g: Dictionary) -> Array:
	var d=values(g)
	var center := pad(g)
	var result=m.state.battle.enemies.filter(func(e):return m.targetable(e) and pos(e).distance_to(center)<=d.radius)
	var b=m.state.battle
	result.sort_custom(func(a,c):
		if (a.target==g.id)!=(c.target==g.id):return a.target==g.id
		if (a.id==b.focus_id)!=(c.id==b.focus_id):return a.id==b.focus_id
		return urgent(a,c))
	return result

func tick() -> void:
	if not m.is_balance_v2():super.tick();return
	var b=m.state.battle
	if b.phase!="battle":return
	m.events=[];rebuild_values()
	var key=b.id+"_"+b.level+"_"+str(b.wave)+"_v2"
	if queue_key!=key:queue_key=key;queue_cache=m.wave_queue()
	var mechanics: Dictionary = b.get("mechanics", {})
	if mechanics.has("escort"):
		warn_ambushes(b)
	while b.spawn_cursor<queue_cache.size() and queue_cache[b.spawn_cursor].at_tick<=b.tick:
		spawn(queue_cache[b.spawn_cursor]);b.spawn_cursor+=1
	for pending in b.pending.duplicate():
		if pending.at_tick<=b.tick:spawn(pending);b.pending.erase(pending)
	var attacks=[];var heals=[]
	if m.new_skill_kit():m.CampaignSkills.tick_effects(self)
	for g in b.guardians:
		if g.get("attack_slow_until",0)==b.tick and g.has("attack_slow_until"):
			g.cooldown=roundi(g.cooldown/Balance.attack_slow_multiplier(m))
			g.erase("attack_slow_until")
		if not Balance.frozen(g,b.tick):
			for key_name in ["skill_in","triage_in","cooldown"]:g[key_name]=maxi(0,g[key_name]-1)
			if g.pose_until<=b.tick:g.pose="idle"
		expire_shield(g)
	for e in b.enemies:
		if Balance.frozen(e,b.tick):continue
		e.cooldown=maxi(0,e.cooldown-1)
		if e.pose_until<=b.tick:e.pose="curled" if e.charged else "move"
	process_followups(attacks)
	b.zones=b.zones.filter(func(z):return z.until>b.tick)
	if b.focus_until<=b.tick:b.focus_id=-1
	block_enemies()
	if mechanics.has("boss"):
		tick_bosses(b, attacks)
	lock_throws()
	Ember.begin(self,b)
	support_casts(heals)
	fog_fields();move_enemies();block_enemies();objectives()
	if b.has("outpost"):Outpost.step(self,b,attacks)
	facilities(attacks);snails(heals);bells();guardians(attacks,heals)
	for e in b.enemies:
		if e.hp<=0 or e.target==-1 or Balance.frozen(e,b.tick) or e.pose in ["support_windup","support_cast"]:continue
		if e.actor in [Balance.SHELL_THROWER,Ember.ID] or e.get("throw_at",-1)>=0:continue
		if e.collision_pending > 0:
			var impact := action(e.id, e.target, e.collision_pending, e.actor, "enemy")
			impact.boss_impact = e.get("boss_impact_pending", false)
			if e.actor=="roller" and not e.has("boss"):impact.roller_origin=pos(e)
			if impact.boss_impact and e.boss.get("skill_phase", e.boss.phase) == 2:
				impact.freeze_ticks = Mechanics.boss_spec(mechanics.boss).get("frost_ticks", 0)
			attacks.append(impact)
			e.collision_pending = 0
			e.erase("boss_impact_pending")
			# One collision, not an additional melee strike on a later charge.
			if e.has("boss"):
				var mode := Balance.regional_boss_block_mode(b)
				if mode == "breakthrough":
					e.cooldown = m.definition(e.actor, false).interval_ticks
					if e.boss.piercing:
						e.target = -1
						e.last_blocker = -1
				if mode in ["charge", "breakthrough"]:
					continue
		if e.cooldown==0:
			var d=m.definition(e.actor,false)
			e.cooldown=d.interval_ticks
			var amount := ceili(d.damage * (1.2 if e.elite else 1.0))
			if e.has("boss"):
				amount += Mechanics.boss_spec(mechanics.boss, Balance.regional_boss_block_mode(b), b.level).get("attack_bonus", [0, 0])[e.boss.phase - 1]
			attacks.append(action(e.id, e.target, amount, e.actor, "enemy"))
			m.pose(e, "attack", 12)
	settle_heals(heals)
	attacks.sort_custom(func(a,c):return a.from<c.from if a.from!=c.from else a.to<c.to)
	var chain_sources={}
	for attack in attacks:apply_attack(attack,chain_sources)
	settle_throws(chain_sources)
	settle_seed_projectiles(chain_sources)
	Ember.settle(self,b,chain_sources)
	if b.has("outpost"):Outpost.receive(self,b)
	if mechanics.has("escort"):
		tick_cart(b, mechanics.escort)
	departures()
	var live={}
	for entity in b.enemies+b.guardians:
		if entity.hp>0:live[entity.id]=true
	for entity in b.enemies+b.guardians:
		if entity.has("collision_pending") and entity.target >= 0 and not live.has(entity.target) and Balance.single_block(m):
			entity.collision_pending = 0
			entity.erase("boss_impact_pending")
		if not live.has(entity.target):entity.target=-1
	if not live.has(b.focus_id):b.focus_id=-1
	b.tick+=1
	if b.hp<=0:
		Ember.clear_wave(b)
		b.phase="defeat";m.archive_report();m.events.append({"kind":"defeat"})
	elif b.spawn_cursor==queue_cache.size() and b.enemies.is_empty() and b.pending.is_empty() and b.get("seed_projectiles",[]).is_empty() and b.get("ember_shots",[]).is_empty() \
			and escort_wave_complete(b, mechanics):
		if mechanics.has("boss") and b.wave + 1 == m.level().waves.size() and not b.goal.boss_defeated:
			b.goal.result = "boss_escaped"
			b.phase = "defeat"
			m.archive_report()
			m.events.append({"kind": "defeat"})
		else:
			m.finish_wave()

func escort_wave_complete(b: Dictionary, mechanics: Dictionary) -> bool:
	if b.goal.kind != "escort":
		return true
	if mechanics.has("escort"):
		return b.goal.cart.segment_done
	return b.wave + 1 < m.level().waves.size() or b.goal.cart.arrived

func notice(b: Dictionary, message: String, event: Dictionary) -> void:
	Mechanics.record(b, event)
	m.events.append({"kind": "s7_mechanic_notice", "mechanic": event.kind, "text": message})

func warn_ambushes(b: Dictionary) -> void:
	for index in range(b.spawn_cursor, queue_cache.size()):
		var spawn_row: Dictionary = queue_cache[index]
		if spawn_row.at_tick > b.tick + 60:
			break
		if spawn_row.at_tick == b.tick + 60 and spawn_row.has("ambush_progress"):
			notice(b, "伏击预警 · 留意运输路线上的标记", {"kind": "ambush_warning", "lane": spawn_row.lane,
				"progress": spawn_row.ambush_progress, "enemy": spawn_row.enemy})

func tick_cart(b: Dictionary, config: Dictionary) -> void:
	var cart: Dictionary = b.goal.cart
	if cart.arrived or cart.hp <= 0:
		return
	# Dead, controlled and blocked attackers cannot hit. Check damage before arrival on this tick.
	for enemy in b.enemies:
		if not cart_engaged(enemy, cart, b.tick) or enemy.cooldown > 0:
			continue
		var definition: Dictionary = m.definition(enemy.actor, false)
		enemy.cooldown = maxi(20, definition.interval_ticks)
		var damage := mini(cart.hp, 2 if enemy.actor in ["armadillo", "shell_slime"] else 1)
		cart.hp -= damage
		m.pose(enemy, "attack", 12)
		b.report.contacts.append({"enemy": enemy.id, "wave": b.wave, "tick": b.tick, "damage": damage})
		notice(b, "运菜车受到攻击", {"kind": "cart_hit", "enemy": enemy.actor, "damage": damage, "hp": cart.hp})
		if cart.hp == 0:
			b.goal.result = "cart_lost"
			b.hp = 0
			return
	if cart.segment_done:
		return
	var stop: Dictionary = config.stops[cart.stop_index]
	var destination: float = m.path_length(config.lane) * stop.progress
	if cart.wait_left < 0:
		cart.distance = minf(destination, cart.distance + config.speed * m.STEP)
		if cart.distance >= destination:
			cart.wait_left = stop.wait_ticks
			notice(b, "到站 · " + stop.name, {"kind": "cart_stop", "station": stop.name, "progress": stop.progress})
		return
	cart.wait_left -= 1
	if cart.wait_left == 0:
		cart.stop_index += 1
		cart.segment_done = true
		if cart.stop_index == config.stops.size():
			m.mark_escort_delivered(b.tick + 1)
		notice(b, ("运输完成 · 清理剩余来客" if cart.arrived else "装卸完成 · 继续守住路线"),
			{"kind": "cart_delivery" if cart.arrived else "cart_stage", "station": stop.name, "hp": cart.hp})

func cart_engaged(enemy: Dictionary, cart: Dictionary, tick_index: int) -> bool:
	return enemy.get("cart_hunter", false) and enemy.hp > 0 and enemy.target == -1 \
		and enemy.burrow_state == "ground" and not Balance.frozen(enemy, tick_index) \
		and enemy.control_until <= tick_index and not cart.arrived and absf(enemy.distance - cart.distance) <= CART_REACH

func tick_bosses(b: Dictionary, attacks: Array) -> void:
	var spec := Mechanics.boss_spec(b.mechanics.boss, Balance.regional_boss_block_mode(b), b.level)
	for enemy in b.enemies.duplicate():
		if not enemy.has("boss") or enemy.hp <= 0:
			continue
		var state: Dictionary = enemy.boss
		if state.phase == 1 and enemy.hp * 100 <= enemy.max_hp * spec.threshold:
			state.phase = 2
			notice(b, spec.name + " · 第二阶段", {"kind": "boss_phase", "boss": state.id, "phase": 2, "hp": enemy.hp})
		if state.skill == "charge" and charge_disabled(enemy, b.tick):
			if state.warning_until >= 0 or state.active_until > b.tick:
				state.warning_until = -1
				state.active_until = -1
				state.ready = b.tick + 85
				notice(b, "冲锋已被打断", {"kind": "boss_interrupt", "boss": state.id})
			continue
		var pressure := Mechanics.pressure_skill(state, spec)
		if not pressure.is_empty() and (enemy.target < 0 or charge_disabled(enemy, b.tick)):
			# This is a contact-only windup, not a new batch of reinforcements.
			if state.warning_until >= 0:
				state.warning_until = -1
				state.ready = b.tick + spec.interval - (spec.get("phase_interval_cut", 30) if state.get("skill_phase", state.phase) == 2 else 0)
				if charge_disabled(enemy, b.tick):
					notice(b, pressure + "已被打断", {"kind": "boss_interrupt", "boss": state.id})
			continue
		if state.warning_until >= 0:
			if state.warning_until <= b.tick:
				cast_boss(b, enemy, spec, attacks)
			continue
		if b.tick < state.ready or b.tick < state.active_until or (pressure.is_empty() and state.summoned >= spec.get("budget", 100)):
			continue
		state.warning_until = b.tick + spec.windup
		if b.mechanics.boss.has("tactics_revision"):
			state.skill_phase = state.phase
		var telegraph: String = {"shell": "即将张壳", "charge": "准备冲锋", "summon": "正在召集支援"}[state.skill]
		if not pressure.is_empty():
			telegraph = "准备" + pressure
		elif state.phase == 2 and spec.has("shell_burst"):
			telegraph = "蓄力术式反击"
		elif state.phase == 2 and spec.has("frost_ticks"):
			telegraph = "准备霜冻冲锋"
		notice(b, spec.name + " · " + telegraph, {"kind": "boss_warning", "boss": state.id, "skill": state.skill if pressure.is_empty() else "press"})

func cast_boss(b: Dictionary, enemy: Dictionary, spec: Dictionary, attacks: Array) -> void:
	var state: Dictionary = enemy.boss
	var phase: int = state.get("skill_phase", state.phase)
	state.warning_until = -1
	state.ready = b.tick + spec.interval - (spec.get("phase_interval_cut", 30) if phase == 2 and state.skill != "shell" else 0)
	var pressure := Mechanics.pressure_skill(state, spec)
	Mechanics.record(b, {"kind": "boss_cast", "boss": state.id, "skill": state.skill if pressure.is_empty() else "press", "phase": phase})
	match state.skill:
		"shell":
			state.active_until = b.tick + spec.exposure[phase - 1]
			if phase == 2 and spec.has("shell_burst") and enemy.target >= 0:
				if enemy.control_until > b.tick or Balance.frozen(enemy, b.tick) or enemy.push_at == b.tick:
					notice(b, "术式反击已打断", {"kind": "boss_interrupt", "boss": state.id})
				else:
					var burst := action(enemy.id, enemy.target, spec.shell_burst, enemy.actor, "enemy", "arcane")
					burst.boss_impact = true
					attacks.append(burst)
					Mechanics.record(b, {"kind": "boss_shell_burst", "boss": state.id, "guard": enemy.target})
		"charge":
			state.active_until = b.tick + spec.duration
			# A guard already in reach can intercept at the start point, before
			# the first step. The normal post-movement pass catches new entries.
			if Balance.regional_boss_block_mode(b) in ["charge", "breakthrough"]:
				block_enemies()
			return
		"summon":
			var batch: Array = spec.batches[phase - 1]
			var spaced: bool = m.level().get("formation_revision", 0) == 1
			for i in range(batch.size()):
				if state.summoned >= spec.budget:
					break
				state.summoned += 1
				var distance := Mechanics.reinforcement_distance(enemy.distance, i, batch.size(), spaced)
				spawn({"enemy": batch[i], "lane": enemy.lane, "distance": distance})
				if observation != null:
					b.enemies.back().summoned_by = enemy.id
				Mechanics.record(b, {"kind": "boss_summon", "boss": state.id, "enemy": batch[i], "count": state.summoned})
				if b.level in ["G150","G300"] or (b.level == "G266" and state.has("break_ready")):
					# Transient presentation only. The original position is sampled before movement.
					m.events.append({"kind":"s7_regional_reinforcement","boss":state.id,
						"enemy":batch[i],"origin":m.enemy_position(enemy),"at":m.enemy_position({"lane":enemy.lane,"distance":distance})})
	# Occupation was resolved before the release, not at warning time.
	# A counter and a summon batch are each one cast, not one hit per target.
	if not state.has("break_ready") or enemy.target < 0 or charge_disabled(enemy, b.tick):
		return
	var breaks: bool = state.break_ready
	state.break_ready = not breaks
	Mechanics.record(b, {"kind": "boss_breakthrough" if breaks else "boss_intercepted", "boss": state.id, "guard": enemy.target})
	if breaks:
		# No speed bonus and no invulnerability window. Walk out of this
		# contact only. A new, separate guard is eligible immediately.
		mark_contact_pads(enemy, b.guardians)
		enemy.target = -1
		enemy.last_blocker = -1

func action(from: int,to: int,raw: int,actor: String,kind: String = "normal",damage_type: String = "physical",penetration: int = 0) -> Dictionary:
	return {"from":from,"to":to,"amount":raw,"actor":actor,"kind":kind,"damage_type":damage_type,"penetration":penetration}

func cue_xy(p: Vector2) -> Array:
	return [p.x,p.y]

func cue_target(entity: Dictionary, is_guard: bool) -> Dictionary:
	return {"id":entity.id,"point":pad(entity) if is_guard else pos(entity)}

func cue_meta(event: Dictionary, actor: String, source: int, label: String, nodes: Array) -> void:
	var ids: Array=[]
	var points: Array=[]
	for node in nodes:
		ids.append(node.id)
		points.append(cue_xy(node.point))
	event.merge({"actor":actor,"source_id":source,"target_ids":ids,"targets":points,"cast_label":label},true)

func enemy_cue(actor: String, source: int, phase: String, effect: String, at: Vector2, label: String, targets: Array = [], duration: int = 0) -> Dictionary:
	var event={"kind":"enemy_skill_cue","phase":phase,"from":source,"effect":effect,"position":cue_xy(at),"duration":duration}
	cue_meta(event,actor,source,label,targets)
	m.events.append(event)
	return event

func cue_warning_targets(candidates: Array, ids: Array) -> Array:
	var nodes: Array=[]
	for candidate in candidates:
		if candidate.entity.id in ids:nodes.append({"id":candidate.entity.id,"point":candidate.point})
	return nodes

func cue_source_point(source: int, fallback: Array) -> Vector2:
	for enemy in m.state.battle.enemies:
		if enemy.hp>0 and enemy.id==source:return pos(enemy)
	return Vector2(fallback[0],fallback[1])

func lock_throws() -> void:
	var b=m.state.battle
	for e in b.enemies:
		if not e.has("throw_damage") or e.hp<=0 or e.get("outpost_held",false) or Balance.frozen(e,b.tick):continue
		var shell_thrower: bool=e.actor==Balance.SHELL_THROWER
		if shell_thrower and (e.control_until>b.tick or e.get("quiet_until",0)>b.tick):continue
		if shell_thrower and e.throw_at in [Balance.THROW_INTERRUPTED,-2] and e.get("throw_ready",e.pose_until)<=b.tick:
			e.throw_at=-1
			e.throw_target=-1
		if e.throw_at!=-1:continue
		if not shell_thrower and e.distance>Balance.THROW_SEGMENT:continue
		var radius:=Balance.SHELL_THROW_RANGE if shell_thrower else Balance.THROW_RANGE
		var origin:=pos(e)
		var nearest={}
		var best:=INF
		var best_priority:=2
		for g in b.guardians:
			if g.hp<=0:continue
			var priority:=1 if values(g).block>0 else 0
			if priority>best_priority or (priority==1 and not shell_thrower):continue
			var distance:=origin.distance_squared_to(pad(g))
			if distance>radius*radius:continue
			if priority<best_priority or distance<best or (distance==best and g.id<nearest.id):
				nearest=g
				best=distance
				best_priority=priority
		if nearest.is_empty():continue
		e.throw_target=nearest.id
		e.throw_at=b.tick+Balance.THROW_WINDUP
		if shell_thrower:
			m.pose(e,"windup",Balance.THROW_WINDUP+1)
			enemy_cue(e.actor,e.id,"warn","throw",origin,"瞄准",[cue_target(nearest,true)],Balance.THROW_WINDUP)

func settle_throws(chain_sources: Dictionary) -> void:
	var b=m.state.battle
	for e in b.enemies:
		var shell_thrower: bool=e.actor==Balance.SHELL_THROWER
		if e.get("throw_at",-1)<0:continue
		var target={}
		for g in b.guardians:
			if g.id==e.throw_target and g.hp>0:
				target=g
				break
		if e.hp<=0 or target.is_empty() or Balance.frozen(e,b.tick) or (shell_thrower and (e.control_until>b.tick or e.get("quiet_until",0)>b.tick)):
			interrupt_throw(e)
		elif e.throw_at<=b.tick:
			e.throw_at=-2
			m.pose(e,"attack",12)
			if shell_thrower:
				var origin:=pos(e)
				e.throw_ready=b.tick+Balance.THROW_RELOAD
				if not b.has("seed_projectiles"):b.seed_projectiles=[]
				b.seed_projectiles.append({"from":e.id,"to":target.id,"damage":e.throw_damage,"origin":[origin.x,origin.y],"land":b.tick+Balance.THROW_FLIGHT})
				enemy_cue(e.actor,e.id,"flight","throw",origin,"投掷",[cue_target(target,true)],Balance.THROW_FLIGHT)
			else:hit_throw(e.id,e.actor,e.throw_damage,target,chain_sources)

func interrupt_throw(enemy: Dictionary) -> void:
	if enemy.actor==Balance.SHELL_THROWER and enemy.get("throw_at",-1)>=0:
		enemy_cue(enemy.actor,enemy.id,"cancel","throw",pos(enemy),"打断")
	if enemy.hp>0 and enemy.actor==Balance.SHELL_THROWER:
		enemy.throw_at=Balance.THROW_INTERRUPTED
		enemy.throw_ready=m.state.battle.tick+Balance.THROW_INTERRUPT_RECOVERY
		m.pose(enemy,"interrupt",12)
	else:enemy.throw_at=-2

func settle_seed_projectiles(chain_sources: Dictionary) -> void:
	var b=m.state.battle
	if not b.has("seed_projectiles"):return
	for seed in b.seed_projectiles.duplicate():
		if seed.land>b.tick:continue
		b.seed_projectiles.erase(seed)
		var landed:=false
		var origin:=cue_source_point(seed.from,seed.origin)
		for guard in b.guardians:
			if guard.id==seed.to and guard.hp>0:
				var shield: int=guard.shield
				var damage:=hit_throw(seed.from,Balance.SHELL_THROWER,seed.damage,guard,chain_sources)
				var cue:=enemy_cue(Balance.SHELL_THROWER,seed.from,"cast","throw",origin,"砸中",[cue_target(guard,true)])
				cue.hp_lost=damage
				cue.shield_lost=shield-guard.shield
				landed=true
				break
		if not landed:enemy_cue(Balance.SHELL_THROWER,seed.from,"cancel","throw",origin,"落空")

func hit_throw(source: int, actor: String, raw: int, target: Dictionary, chains: Dictionary) -> int:
	var shield: int=target.shield
	var damage:=apply_attack(action(source,target.id,raw,actor,"throw"),chains)
	var point:=pad(target)
	m.events.append({"kind":"s5_throw_hit","from":source,"to":target.id,"position":[point.x,point.y],"hp_lost":damage,"shield_lost":shield-target.shield})
	return damage

func process_followups(attacks: Array) -> void:
	var b=m.state.battle
	for followup in b.followups.duplicate():
		if followup.at_tick>b.tick:continue
		b.followups.erase(followup)
		match followup.kind:
			"rally":
				for g in b.guardians:grant_shield(g,3,"basket")
			"counter":
				if b.guardians.any(func(g):return g.id==followup.source and Balance.frozen(g,b.tick)):continue
				for e in b.enemies:
					if e.id==followup.target and m.targetable(e):attacks.append(action(followup.source,e.id,5,"bigmouth","counter"))
			"chain":
				var point=Vector2(followup.x,followup.y)
				var targets=b.enemies.filter(func(e):return m.targetable(e) and pos(e).distance_to(point)<=54)
				targets.sort_custom(func(a,c):return pos(a).distance_to(point)<pos(c).distance_to(point) if pos(a).distance_to(point)!=pos(c).distance_to(point) else a.id<c.id)
				for e in targets.slice(0,3):attacks.append(action(followup.source,e.id,4,"mushroom","chain"))

# A breakthrough spends only the remaining charge time, never a teleport.
# Remember crossed positions, not unit IDs: swapping a guard in place must
# not recapture the boss while it is still crossing the same coverage disc.
func update_passed_pads(enemy: Dictionary, blockers: Array) -> void:
	var state: Dictionary = enemy.boss
	if state.passed_pads.is_empty() and not state.piercing:
		return
	var point: Vector2 = pos(enemy)
	if not state.passed_pads.is_empty():
		var radius: float = m.stats("bigmouth").radius
		for i in range(state.passed_pads.size()-1, -1, -1):
			var crossing: Array = state.passed_pads[i]
			# Pushback past the entrance is not a forward exit. A later
			# approach still has to cross this disc before it can re-lock.
			if enemy.distance > crossing[1] and point.distance_to(m.pad_position(crossing[0])) > radius:
				state.passed_pads.remove_at(i)
	if state.piercing and (m.state.battle.level == "G100" or enemy.collision_pending > 0):
		mark_contact_pads(enemy, blockers)

func mark_contact_pads(enemy: Dictionary, blockers: Array) -> void:
	var point := pos(enemy)
	for guard in blockers:
		if guard.hp > 0 and guard.actor == "bigmouth" and not crossed_pad(enemy.boss, guard.pad) and point.distance_to(pad(guard)) <= values(guard).radius:
			enemy.boss.passed_pads.append([guard.pad, enemy.distance])

func crossed_pad(state: Dictionary, index: int) -> bool:
	for crossing in state.passed_pads:
		if crossing[0] == index:
			return true
	return false

func block_enemies() -> void:
	if not m.is_balance_v2():super.block_enemies();return
	var b=m.state.battle;var occupied={};var order=b.enemies.filter(func(e):return e.hp>0)
	var single := Balance.single_block(m)
	var mode := Balance.regional_boss_block_mode(b)
	var blockers: Array = b.guardians.filter(func(guard): return guard.hp > 0 and guard.actor == "bigmouth")
	if b.balance_snapshot.has("regional_boss_block_revision"):
		if mode in ["pass", "charge", "breakthrough"]:
			# Filter only the paired boss, before old-target reservations and
			# ETA ordering. Reinforcements and ordinary rollers remain eligible.
			for i in order.size():
				var enemy: Dictionary = order[i]
				if not enemy.has("boss") or enemy.boss.id != b.mechanics.boss.id:
					continue
				if mode == "breakthrough":
					if enemy.boss.active_until <= b.tick or charge_disabled(enemy, b.tick):
						enemy.boss.piercing = false
					update_passed_pads(enemy, blockers)
					if enemy.boss.piercing and (b.level == "G100" or enemy.collision_pending > 0):
						# Keep a pending victim solely for this tick's hit. The
						# ordinary movement pass skips its hold while piercing.
						order.remove_at(i)
					break
				# The pre-move pass can end an active charge. Reserve that guard
				# through this tick's damage settlement, never through the next.
				var settling: bool = enemy.target >= 0 and enemy.collision_pending > 0
				var charging: bool = enemy.boss.active_until > b.tick and not charge_disabled(enemy, b.tick)
				if mode == "pass" or not (charging or settling):
					enemy.target = -1
					enemy.last_blocker = -1
					enemy.collision_pending = 0
					enemy.erase("boss_impact_pending")
					order.remove_at(i)
				break
	if order.size() > 1:
		var arrival := {}
		for enemy in order:
			arrival[enemy.id] = (m.path_length(enemy.lane) - enemy.distance) / maxf(1.0, speed(enemy))
		order.sort_custom(func(a,c):
			var x: float = arrival[a.id]
			var y: float = arrival[c.id]
			return x<y if x!=y else a.id<c.id)
	var reservations := {}
	if single:
		for e in order:
			if e.target < 0 or e.burrow_state in ["underground", "emerging"]:
				continue
			for g in blockers:
				if g.id == e.target and not occupied.has(g.id) and pos(e).distance_to(pad(g)) <= values(g).radius:
					reservations[e.id] = g.id
					occupied[g.id] = 1
					break
	for e in order:
		var prior=e.target;e.target=reservations.get(e.id,-1)
		if single and e.target != prior:
			e.collision_pending = 0
			e.erase("boss_impact_pending")
		if e.burrow_state in ["underground","emerging"]:e.last_blocker=-1;continue
		if e.burrow_state == "warning" and e.has("mole_guard"):
			# The warning is on the surface and can be hit. A disabled cast
			# or vanished blocker consumes the one attempt without a tunnel.
			if not mole_dive_disabled(e) and blockers.any(func(g): return g.id == e.mole_guard):
				continue
			cancel_mole_dive(e)
		if e.target == -1 and not blockers.is_empty():
			var candidates=[]
			var point := pos(e)
			for g in blockers:
				if mode == "breakthrough" and e.has("boss") and crossed_pad(e.boss, g.pad):
					continue
				var d=values(g);var distance=point.distance_to(pad(g))
				if occupied.get(g.id,0)<d.block and distance<=d.radius:candidates.append({"g":g,"distance":distance})
			candidates.sort_custom(func(a,c):return a.distance<c.distance if a.distance!=c.distance else a.g.id<c.g.id)
			if not candidates.is_empty():
				var candidate: Dictionary = candidates[0].g
				if e.actor == "burrow_mole" and e.burrow_state == "ground" and not e.burrow_done and not mole_dive_disabled(e):
					if start_mole_dive(e, candidate):
						continue
				e.target=candidate.id;occupied[e.target]=occupied.get(e.target,0)+1
		if e.target != -1:
			# Finish pre-update warnings on a legacy mid-wave save normally,
			# unless the old scripted attempt meets a blocker before diving.
			if e.burrow_state == "warning" and e.actor == "burrow_mole":
				cancel_mole_dive(e)
			if not e.first_contact:e.cooldown=maxi(e.cooldown,m.definition(e.actor,false).interval_ticks);e.first_contact=true
			if e.charged and not e.impact_done:e.collision_pending=6;e.impact_done=true
			var boss: Dictionary = e.get("boss", {})
			if boss.get("piercing", false) and b.level != "G100":
				# The longer G156/G250 runs can reach another line. They may be
				# stopped there, but never deal a second hit on this cast.
				boss.piercing = false
				boss.active_until = -1
			elif boss.get("skill") == "charge" and boss.active_until > b.tick and (not single or not charge_disabled(e, b.tick)):
				var spec := Mechanics.boss_spec(b.mechanics.boss, mode, b.level)
				var phase: int = boss.get("skill_phase", boss.phase)
				e.collision_pending = spec.damage + (spec.get("phase_impact_bonus", 0) if phase == 2 else 0)
				if observation != null or spec.has("frost_ticks") or mode == "breakthrough":
					e.boss_impact_pending = true
				var breaks: bool = mode == "breakthrough" and boss.break_ready
				if mode == "breakthrough":
					boss.break_ready = not breaks
					boss.piercing = breaks
					update_passed_pads(e, blockers)
				if not breaks:
					boss.active_until = -1
				Mechanics.record(b, {"kind": "boss_breakthrough" if breaks else "boss_intercepted", "boss": boss.id, "guard": e.target})
			if e.actor=="roller" and not e.has("boss") and e.charge_warning>0:
				enemy_cue(e.actor,e.id,"cancel","charge",pos(e),"拦住")
			e.free_ticks=0;e.charged=false;e.charge_warning=0;e.charge_spent=true
			if prior!=e.target:
				m.events.append({"kind":"s5_block","from":e.target,"to":e.id})
				observe(e.target,"intercepts",1)
		e.last_blocker=e.target
	if observation != null:
		observe_blocks(blockers, order, occupied)

func charge_disabled(enemy: Dictionary, tick_index: int) -> bool:
	return enemy.control_until > tick_index or Balance.frozen(enemy, tick_index) or enemy.push_at == tick_index

func observe_blocks(blockers: Array, enemies: Array, occupied: Dictionary) -> void:
	if not observation.has("blocking"):
		observation.blocking = {}
	for guard in blockers:
		if not observation.blocking.has(guard.id):
			observation.blocking[guard.id] = {"max_blocked": 0, "overflow": {}, "pickups_after_release": 0,
				"held": [], "vacated": false}
		var trace: Dictionary = observation.blocking[guard.id]
		trace.max_blocked = maxi(trace.max_blocked, occupied.get(guard.id, 0))
		var held := []
		var point := pad(guard)
		var data := values(guard)
		for enemy in enemies:
			if enemy.target == guard.id:
				held.append(enemy.id)
			elif occupied.get(guard.id, 0) >= data.block and enemy.target == -1 \
					and enemy.burrow_state not in ["underground", "emerging"] and pos(enemy).distance_to(point) <= data.radius:
				trace.overflow[enemy.id] = {"actor": enemy.actor, "elite": enemy.elite,
					"boss": enemy.has("boss")}
		if trace.held.any(func(id): return not id in held):
			trace.vacated = true
		if trace.vacated and held.any(func(id): return not id in trace.held):
			trace.pickups_after_release += 1
			trace.vacated = false
		trace.held = held

# Overridable read-only decisions; normal games always use the authored form and pulse.
func guardian_form(_g: Dictionary) -> String:
	return m.state.battle.form

func group_mist_allowed(_g: Dictionary) -> bool:
	return true

# Optional transient metadata. Original/T9 models emit their original event schema.
func t10_paint() -> bool:
	return "t10_fx" in m and bool(m.t10_fx)

func fog_fields() -> void:
	var b=m.state.battle
	for e in b.enemies:e.s5_slows=e.s5_slows.filter(func(s):return s.until>b.tick)
	for g in b.guardians:
		if g.hp<=0 or g.actor!="fog" or Balance.frozen(g,b.tick):continue
		var candidates=valid_enemies(g);var d=values(g)
		for e in candidates.slice(0,6):e.s5_slows.append({"slow":d.slow,"until":b.tick+1})
		observe(g.id,"passive_slow_target_ticks",mini(6,candidates.size()))
		if candidates.size()>=3 and g.skill_in==0 and group_mist_allowed(g):
			g.skill_in=160
			for e in candidates.slice(0,4):e.s5_slows.append({"slow":.4,"until":b.tick+40+m.growth_bonus("mist_ticks")})
			observe(g.id,"pulse_slow_targets",mini(4,candidates.size()))
			m.pose(g,"aura",12);skill_event(g,"thick_mist")
			if t10_paint():
				m.events.back()["t10_points"]=candidates.slice(0,4).map(func(e):return pos(e))

func move_enemies() -> void:
	if not m.is_balance_v2():super.move_enemies();return
	var b=m.state.battle
	var mechanics: Dictionary = b.get("mechanics", {})
	var wetland_slow := 0.35 if "rain_channels" in mechanics.get("rules", []) else 0.15
	var convoy: bool = "quick_convoy" in mechanics.get("rules", [])
	for e in b.enemies:
		if e.hp<=0:continue
		e.slow=0.0
		if e.actor == "burrow_mole" and e.burrow_state == "underground":
			# Stale status timers, facilities, or a dying blocker must not
			# strand an untargetable enemy under the road.
			move_mole(e)
			continue
		if e.burrow_state!="underground":
			if e.trap_until>b.tick:e.slow=e.trap_slow
			for slow in e.s5_slows:e.slow=maxf(e.slow,slow.slow)
			for zone in b.zones:
				if pos(e).distance_to(Vector2(zone.x,zone.y))<=zone.radius:e.slow=maxf(e.slow,zone.slow)
			if "wetland" in m.level().enabled_terrain:
				for cell in b.route.wetland_cells:
					if pos(e).distance_to(Vector2(60+56*cell[0],88+56*cell[1]))<=29:e.slow=maxf(e.slow,wetland_slow)
			e.slow=minf(.35 if e.elite else .5,e.slow)
		if e.slow>0 and not e.id in b.report.slow_targets:b.report.slow_targets.append(e.id)
		if e.push_at==b.tick:
			var pushed=minf(e.distance,e.push_distance);e.distance-=pushed;b.report.push_distance+=pushed;e.push_distance=0;e.push_at=-1
			continue
		if e.get("outpost_held",false) and Outpost.held(e,b):continue
		if (e.target != -1 and not e.get("boss", {}).get("piercing", false)) or e.control_until > b.tick or Balance.frozen(e,b.tick):continue
		if e.pose in ["support_windup","support_cast","support_interrupt"]:continue
		if e.actor==Ember.ID and e.pose_until>b.tick and e.pose in ["windup","attack","interrupt"]:continue
		if e.actor==Balance.SHELL_THROWER and e.pose_until>b.tick and e.pose in ["windup","interrupt"]:continue
		if e.get("boss", {}).get("skill") == "charge" and e.boss.warning_until >= 0:
			continue
		if e.get("cart_hunter", false) and not b.goal.cart.arrived and not b.goal.cart.get("segment_done", false):
			var offset: float = b.goal.cart.distance - e.distance
			if absf(offset) > CART_REACH:
				e.distance = move_toward(e.distance, b.goal.cart.distance - signf(offset) * CART_REACH, speed(e) * m.STEP)
			continue
		if e.actor=="burrow_mole" and move_mole(e):continue
		if e.actor=="roller" and not e.charge_spent:
			if e.charge_warning>0:
				e.charge_warning-=1
				if e.charge_warning==0:
					e.charged=true;e.charge_spent=true
					if not e.has("boss"):enemy_cue(e.actor,e.id,"flight","charge",pos(e),"冲线")
			else:
				e.free_ticks+=1
				if e.free_ticks >= (28 if convoy else 60):
					e.charge_warning = 28 if convoy else 15
					m.pose(e, "curl", e.charge_warning)
					m.events.append({"kind": "s5_charge_warning", "id": e.id})
					if not e.has("boss"):enemy_cue(e.actor,e.id,"warn","charge",pos(e),"卷球蓄势",[],e.charge_warning)
		var proposed: float=e.distance+speed(e)*m.STEP
		if b.has("sluice_auto"):m.Sluice.advance_auto(b,e,proposed)
		e.distance=minf(m.path_length(e.lane),proposed)

func mole_dive_disabled(e: Dictionary) -> bool:
	var tick_index: int = m.state.battle.tick
	return Balance.frozen(e,tick_index) or e.control_until > tick_index or e.push_at == tick_index

func start_mole_dive(e: Dictionary, g: Dictionary) -> bool:
	var center := pad(g)
	var assigned: Dictionary = m.CampaignSkills.lane_at(m,center,e.lane)
	var closest: Dictionary = m.CampaignSkills.lane_at(m,center)
	# Shared treads qualify in both lanes. Parallel treads do not qualify
	# merely because one is within the perimeter of a bigmouth on another.
	if assigned.is_empty() or assigned.gap > closest.gap + MOLE_LANE_TOLERANCE or assigned.distance < e.distance:
		return false
	var exit := mole_tunnel_exit(e,center,values(g).radius)
	if exit <= e.distance + 2.0:
		return false
	e.burrow_done = true
	e.burrow_state = "warning"
	e.stage_ticks = MOLE_STAGE_TICKS
	e.mole_guard = g.id
	e.mole_exit = exit
	e.last_blocker = -1
	m.pose(e,"dive",MOLE_STAGE_TICKS+1)
	m.events.append({"kind":"burrow","id":e.id,"guard":g.id,"exit":exit})
	describe_mole(e,"warn","准备钻地",exit,MOLE_STAGE_TICKS)
	return true

func mole_tunnel_exit(e: Dictionary, center: Vector2, radius: float) -> float:
	# Walk only the contiguous part of the current logical path inside this
	# blocker circle; never jump across a hairpin or to the other lane.
	var path: Array = m.map_data().paths[e.lane]
	var length: float = m.path_length(e.lane)
	var traveled := 0.0
	var limit := minf(e.distance + MOLE_MAX_TUNNEL,length - 2.0)
	for i in range(1,path.size()):
		var a := Vector2(path[i-1][0],path[i-1][1])
		var z := Vector2(path[i][0],path[i][1])
		var span := a.distance_to(z)
		var end := traveled + span
		if end > e.distance and span > 0.0:
			var direction := (z-a)/span
			var delta := center-a
			var projection := delta.dot(direction)
			var lateral_squared := maxf(0.0,delta.length_squared()-projection*projection)
			var far := projection + sqrt(maxf(0.0,radius*radius-lateral_squared))
			if far <= span:
				return minf(limit,traveled+far+2.0)
		traveled = end
		if traveled >= limit:
			break
	return limit

func describe_mole(e: Dictionary, phase: String, label: String, exit: float, duration: int = 0) -> void:
	var cue:=enemy_cue(e.actor,e.id,phase,"burrow",pos(e),label,[],duration)
	var end: Vector2=m.enemy_position({"lane":e.lane,"distance":exit})
	cue.target_points=[cue_xy(end)]
	if phase=="cast":return
	var knots: Array=[cue_xy(pos(e))]
	var path: Array=m.map_data().paths[e.lane]
	var traveled:=0.0
	for i in range(1,path.size()):
		traveled+=Vector2(path[i-1][0],path[i-1][1]).distance_to(Vector2(path[i][0],path[i][1]))
		if traveled>=exit:break
		if traveled>e.distance:knots.append(path[i].duplicate())
	knots.append(cue_xy(end))
	cue.cue_path=knots

func cancel_mole_dive(e: Dictionary) -> void:
	e.burrow_done = true
	e.burrow_state = "ground"
	e.stage_ticks = 0
	e.erase("mole_guard")
	e.erase("mole_exit")
	m.pose(e,"interrupt",7)
	m.events.append({"kind":"burrow_interrupt","id":e.id})
	enemy_cue(e.actor,e.id,"cancel","burrow",pos(e),"未钻成")

func move_mole(e: Dictionary) -> bool:
	match e.burrow_state:
		"warning":
			e.stage_ticks-=1
			if e.stage_ticks<=0:
				e.burrow_state="underground"
				e.burrow_done = true
				e.erase("mole_guard")
				var exit: float=maxf(e.distance,e.get("mole_exit",m.path_length(e.lane)*.6))
				describe_mole(e,"flight","钻地",exit)
			return true
		"underground":
			# Finishing an in-progress old save without an explicit exit
			# preserves its original emergence point, never moving backward.
			var exit: float = maxf(e.distance,e.get("mole_exit",m.path_length(e.lane)*.6))
			e.distance = minf(exit,e.distance+MOLE_BURROW_SPEED*m.STEP)
			e.pose = "burrow"
			if e.distance >= exit:
				e.burrow_state="emerging"
				e.stage_ticks=MOLE_STAGE_TICKS
				e.burrow_done=true
				e.erase("mole_exit")
				m.pose(e,"emerge",MOLE_STAGE_TICKS)
				describe_mole(e,"cast","钻出",e.distance,MOLE_STAGE_TICKS)
			return true
		"emerging":
			e.stage_ticks-=1
			if e.stage_ticks<=0:e.burrow_state="ground"
			return true
	return false

func objectives() -> void:
	var b=m.state.battle
	for e in b.enemies:
		if b.objective.active and not b.objective.done and not e.crossed and e.lane==0 and e.distance>=m.path_length(0)*.55:
			e.crossed=true
			if e.burrow_state!="underground":b.objective.hp=maxi(0,b.objective.hp-1);m.events.append({"kind":"objective","from":e.id,"amount":1})
	var cart=b.goal.cart
	if b.goal.kind=="escort" and cart.spawned and not cart.arrived and not b.get("mechanics", {}).has("escort"):
		var lane: int=m.escort_lane()
		cart.distance=minf(m.path_length(lane),cart.distance+24*m.STEP)
		for e in b.enemies:
			if e.hp>0 and e.lane==lane and e.target==-1 and e.burrow_state!="underground" and not e.cart_contact and absf(e.distance-cart.distance)<=28:
				e.cart_contact=true
				cart.hp=maxi(0,cart.hp-1);b.report.contacts.append({"enemy":e.id,"wave":b.wave,"tick":b.tick})
				if cart.hp == 0:
					b.goal.result = "cart_lost"
					b.hp = 0
					return
		if cart.distance >= m.path_length(lane):
			m.mark_escort_delivered(b.tick + 1)

func snails(heals: Array) -> void:
	var b=m.state.battle
	for e in b.enemies:
		if e.hp<=0 or e.actor!="herb_snail" or Balance.frozen(e,b.tick) or e.get("quiet_until",0)>b.tick:continue
		if e.heal_warning>0:
			e.heal_warning-=1
			if e.heal_warning==0:
				var origin:=pos(e)
				var gathered:=false
				for target in b.enemies:
					if target.id in e.heal_targets and snail_target(e,target):
						heals.append({"from":e.id,"to":target.id,"amount":5,"snail":true,"cue_actor":e.actor,"cue_origin":origin})
						gathered=true
				if not gathered:enemy_cue(e.actor,e.id,"cancel","heal",origin,"未疗伤")
				e.heal_in=60;e.heal_targets=[]
			continue
		e.heal_in=maxi(0,e.heal_in-1)
		if e.heal_in>0:continue
		var nearby=b.enemies.filter(func(target):return snail_target(e,target) and target.hp<target.max_hp)
		nearby.sort_custom(func(a,c):return float(a.hp)/a.max_hp<float(c.hp)/c.max_hp if float(a.hp)/a.max_hp!=float(c.hp)/c.max_hp else a.id<c.id)
		if not nearby.is_empty():
			var chosen: Array=nearby.slice(0,2)
			e.heal_targets=chosen.map(func(t):return t.id);e.heal_warning=20
			m.pose(e,"heal",20);m.events.append({"kind":"s5_heal_warning","id":e.id})
			enemy_cue(e.actor,e.id,"warn","heal",pos(e),"药篓蓄力",chosen.map(func(t):return cue_target(t,false)),20)

func snail_target(source: Dictionary,target: Dictionary) -> bool:
	if target.actor=="herb_snail":return false
	if target.lane==source.lane:return absf(target.distance-source.distance)<=100 and m.targetable(target)
	return m.state.battle.has("sluice_auto") and m.targetable(target) and absf(RoadScope.delta(m.state.battle,source.lane,source.distance,target.lane,target.distance))<=100

func interrupt_snail(enemy: Dictionary) -> void:
	if enemy.heal_warning>0:enemy_cue(enemy.actor,enemy.id,"cancel","heal",pos(enemy),"打断")
	enemy.heal_warning=0
	enemy.heal_targets=[]

func support_casts(heals: Array) -> void:
	var b=m.state.battle
	for e in b.enemies:
		if e.hp<=0 or not e.actor in Balance.SUPPORT_ENEMIES:continue
		if e.actor==Clover.ID and Clover.active(b):
			Clover.step(self,b,e,heals)
			continue
		var cast: Dictionary=m.definition(e.actor,false).cast
		if e.control_until>b.tick or Balance.frozen(e,b.tick) or e.get("quiet_until",0)>b.tick:
			interrupt_support(e)
			continue
		if e.cast_at>=0 and e.cast_at>b.tick:continue
		if e.cast_at<0 and e.cast_ready>b.tick:continue
		var labels: Array=SUPPORT_FEEDBACK[e.actor]
		var origin:=pos(e)
		var allies: bool=cast.effect in ["heal","move_up"]
		var candidates=[]
		for target in b.enemies if allies else b.guardians:
			if target.hp<=0:continue
			if allies and target.lane!=e.lane and (not b.has("sluice_auto") or not is_finite(RoadScope.delta(b,e.lane,e.distance,target.lane,target.distance))):continue
			if allies and not m.targetable(target):continue
			# Triage can include its caster, but two medics cannot sustain each other.
			if allies and target.actor==e.actor and not (cast.effect=="heal" and target.id==e.id):continue
			if cast.effect=="heal" and target.hp>=target.max_hp:continue
			if cast.effect=="move_up" and target.get("move_up_until",0)>b.tick:continue
			if cast.effect=="frozen" and target.get("freeze_ready",0)>b.tick:continue
			var point:=pos(target) if allies else pad(target)
			var distance:=point.distance_squared_to(origin)
			if distance>cast.range*cast.range:continue
			candidates.append({"entity":target,"point":point,"distance":distance})
		if e.cast_at<0:
			if candidates.is_empty():continue
			candidates.sort_custom(func(a,c):
				if cast.effect=="heal":
					var left: int=a.entity.hp*c.entity.max_hp
					var right: int=c.entity.hp*a.entity.max_hp
					if left!=right:return left<right
				return a.distance<c.distance if a.distance!=c.distance else a.entity.id<c.entity.id)
			e.cast_targets=candidates.slice(0,cast.limit).map(func(candidate):return candidate.entity.id)
			e.cast_at=b.tick+cast.windup
			m.pose(e,"support_windup",cast.windup+1)
			m.events.append({"kind":"s5_support_warning","from":e.id,"effect":cast.effect,"duration":cast.windup,"position":[origin.x,origin.y]})
			cue_meta(m.events.back(),e.actor,e.id,labels[0],cue_warning_targets(candidates,e.cast_targets))
			continue
		var impacts=[]
		var applied=[]
		for candidate in candidates:
			var target: Dictionary=candidate.entity
			if not target.id in e.cast_targets:continue
			match cast.effect:
				"heal":heals.append({"from":e.id,"to":target.id,"amount":cast.amount,"snail":true,"cue_actor":e.actor,"cue_origin":origin})
				"move_up":target.move_up_until=b.tick+cast.duration
				"attack_down":
					if target.get("attack_slow_until",0)<=b.tick:target.cooldown=roundi(target.cooldown*Balance.attack_slow_multiplier(m))
					target.attack_slow_until=b.tick+cast.duration
				"frozen":
					target.freeze_until=b.tick+cast.duration
					target.freeze_ready=target.freeze_until+40
			impacts.append([candidate.point.x,candidate.point.y])
			applied.append({"id":target.id,"point":candidate.point})
		e.cast_at=-1
		e.cast_targets=[]
		e.cast_ready=b.tick+cast.reload
		m.pose(e,"support_cast",10)
		m.events.append({"kind":"s5_support_cast","from":e.id,"effect":cast.effect,"targets":impacts,"position":[origin.x,origin.y]})
		if cast.effect=="heal":
			# Old raw event stays compatible; only actual settled healing gets a cue.
			m.events.back().cue_deferred=true
			if applied.is_empty():enemy_cue(e.actor,e.id,"cancel","heal",origin,"未疗伤")
		elif applied.is_empty():
			cue_meta(m.events.back(),e.actor,e.id,"落空",[])
			m.events.back().cue_phase="cancel"
		else:
			cue_meta(m.events.back(),e.actor,e.id,labels[1],applied)
			m.events.back().duration=cast.duration

func interrupt_support(enemy: Dictionary) -> void:
	if enemy.get("cast_at",-1)<0:return
	enemy.cast_at=-1
	enemy.cast_targets=[]
	enemy.cast_ready=m.state.battle.tick+32
	m.pose(enemy,"support_interrupt",10)
	m.events.append({"kind":"s5_support_interrupt","from":enemy.id})
	if enemy.actor in SUPPORT_FEEDBACK:
		m.events.back().merge({"effect":m.definition(enemy.actor,false).cast.effect,"position":cue_xy(pos(enemy))},true)
		cue_meta(m.events.back(),enemy.actor,enemy.id,"打断",[])

func bell_targets(bell: Dictionary, guards: Array, calm: bool) -> Array:
	var radius: float = values(bell).radius
	var center := pad(bell)
	return guards.filter(func(other):
		return other.hp>0 and other.actor!="bell" and (calm or m.stats(other.actor).damage>0 or other.actor=="healer") and pad(other).distance_to(center)<=radius)

func bells() -> void:
	if not m.is_balance_v2():super.bells();return
	var b=m.state.battle
	for g in b.guardians:
		if g.hp<=0 or g.actor!="bell" or g.cooldown>0 or Balance.frozen(g,b.tick):continue
		var d=values(g);var calm=guardian_form(g)=="bell_calm"
		var nearby = bell_targets(g, b.guardians, calm)
		if nearby.size()<(1 if calm else 2):continue
		nearby.sort_custom(func(a,c):
			if calm:return a.shield<c.shield if a.shield!=c.shield else a.id<c.id
			var da=values(a);var dc=values(c)
			var va=float(da.get("heal",da.damage))/da.interval_ticks;var vc=float(dc.get("heal",dc.damage))/dc.interval_ticks
			return va>vc if va!=vc else a.id<c.id)
		var targets=[]
		var shield_ids:Array=[]
		var shield_receipt:bool=calm and t10_paint() and "t10_r2_fx" in m and m.t10_r2_fx
		for other in nearby.slice(0,3 if calm else d.max_targets):
			if calm:
				var granted=grant_shield(other,4,"calm")
				if shield_receipt and granted>0:shield_ids.append(other.id)
			else:
				other.buff_multiplier=minf(other.buff_multiplier if other.buff_until>b.tick else 1.0,d.interval_multiplier)
				other.buff_until=maxi(other.buff_until,b.tick+d.buff_ticks+m.growth_bonus("bell_ticks"))
			targets.append(other.id)
			if not other.id in b.report.buff_coverage:b.report.buff_coverage.append(other.id)
		observe(g.id,"buff_applications",targets.size())
		g.cooldown=recovery_interval(g,roundi((80 if calm else 60)*Balance.attack_slow(m,g,b.tick)));m.pose(g,"attack",8);m.events.append({"kind":"bell_pulse","from":g.id,"targets":targets,"effect":"shield" if calm else "attack_up","position":[pad(g).x,pad(g).y]})

		if shield_receipt:m.events.back().t10_shield_ids=shield_ids

func guardians(attacks: Array,heals: Array) -> void:
	if not m.is_balance_v2():super.guardians(attacks,heals);return
	var b=m.state.battle
	for g in b.guardians:
		if g.hp<=0:continue
		g.target=-1
		if Balance.frozen(g,b.tick):continue
		var d=values(g)
		if g.actor=="bigmouth" and g.skill_in==0 and g.hp<d.hp*.6 and b.enemies.any(func(e):return e.target==g.id):
			g.brace_until=b.tick+40;g.skill_in=160;skill_event(g,"brace")
		if g.actor=="deepseek" and g.skill_in==0:tidal(g)
		if g.actor=="claude":paper(g)
		if g.actor=="bell":continue
		var candidates=[]
		if g.actor=="healer":
			candidates=b.guardians.filter(func(f):return f.id!=g.id and f.hp>0 and f.hp<m.stats(f.actor).hp and pad(f).distance_to(pad(g))<=d.radius)
			candidates.sort_custom(func(a,c):return float(a.hp)/m.stats(a.actor).hp<float(c.hp)/m.stats(c.actor).hp if float(a.hp)/m.stats(a.actor).hp!=float(c.hp)/m.stats(c.actor).hp else a.id<c.id)
		else:candidates=valid_enemies(g)
		if candidates.is_empty():continue
		var target=candidates[0];g.target=target.id
		if g.cooldown>0:continue
		g.cooldown=recovery_interval(g,m.effective_interval(g))
		if g.actor=="healer":
			var amount=d.heal
			if g.triage_in==0 and target.hp<m.stats(target.actor).hp*.35:amount+=3+m.growth_bonus("triage_heal");g.triage_in=100;skill_event(g,"triage")
			heals.append({"from":g.id,"to":target.id,"amount":amount,"snail":false});m.pose(g,"heal",13)
		else:
			g.attack_count+=1
			var power_shot: bool = g.actor == "longneck" and g.attack_count % int(d.skill.every_attacks) == 0
			var raw: int = d.damage + (int(d.skill.bonus_damage) + m.growth_bonus("power_bonus") if power_shot else 0)
			m.pose(g,"attack",7)
			if g.buff_until>b.tick:m.metric("buffed_attacks",1)
			var targets=[target]
			if g.actor=="mushroom":
				var others=b.enemies.filter(func(e):return e.id!=target.id and m.targetable(e) and pos(e).distance_to(pos(target))<=d.splash_radius)
				others.sort_custom(func(a,c):return pos(a).distance_to(pos(target))<pos(c).distance_to(pos(target)) if pos(a).distance_to(pos(target))!=pos(c).distance_to(pos(target)) else a.id<c.id)
				targets+=others.slice(0,d.max_targets-1)
				if observation != null:
					observe(g.id,"mushroom_attacks",1)
					observe(g.id,"splash_targets",targets.size()-1)
				m.events.append({"kind":"mushroom_attack","from":g.id,"position":[pos(target).x,pos(target).y],
					"splash_tick":b.tick,"splash_radius":float(d.splash_radius)})
				if guardian_form(g)=="mushroom_mycelium":b.zones=b.zones.filter(func(z):return z.owner!=g.id);b.zones.append({"owner":g.id,"x":pos(target).x,"y":pos(target).y,"radius":60,"slow":.2,"until":b.tick+40,"kind":"mycelium"})
			for e in targets:
				var amount=raw if e.id==target.id else roundi(d.damage * .7) + m.growth_bonus("splash_damage")
				var attack=action(g.id,e.id,amount,g.actor,"normal",d.damage_type)
				if power_shot:attack.visual="power_shot"
				attack.primary=e.id==target.id;attack.x=pos(target).x;attack.y=pos(target).y;attacks.append(attack)

func tidal(g: Dictionary) -> void:
	if not m.is_balance_v2():super.tidal(g);return
	var b=m.state.battle;var d=values(g);var pool=guardian_form(g)=="deepseek_pool"
	var nearby=valid_enemies(g).filter(func(e):return pool or (e.target==-1 and can_control(e,true)))
	if nearby.is_empty():return
	var target=nearby[0];var point=pos(target)
	if pool:
		b.zones=b.zones.filter(func(z):return z.owner!=g.id);b.zones.append({"owner":g.id,"x":point.x,"y":point.y,"radius":88,"slow":.3,"until":b.tick+60,"kind":"tide"})
	else:
		var targets=b.enemies.filter(func(e):
			if e.target!=-1 or not m.targetable(e):return false
			if e.lane==target.lane:return absf(e.distance-target.distance)<=88 and can_control(e,true)
			return b.has("sluice_auto") and absf(RoadScope.delta(b,target.lane,target.distance,e.lane,e.distance))<=88 and can_control(e,true))
		targets.sort_custom(urgent)
		for e in targets.slice(0,5 if guardian_form(g)=="deepseek_fan" else 3):
			reserve_control(e,true)
			var distance=values(g).push
			e.push_at=b.tick+1;e.push_distance=distance*.5 if e.elite else float(distance)
			observe(g.id,"push_targets",1)
	g.skill_in=140;m.pose(g,"skill",15)
	var tide_event={"kind":"s5_tide","position":[point.x,point.y]}
	if t10_paint():tide_event["t10_source"]=g.id
	m.events.append(tide_event);skill_event(g,"tidal")

func paper(g: Dictionary) -> void:
	var b=m.state.battle
	# Finish any seal already placed in a saved battle.
	var seal_index: int = b.seals.find_custom(func(s):return s.owner==g.id)
	var point: Vector2
	if seal_index>=0:
		var seal: Dictionary=b.seals[seal_index]
		if seal.until<=b.tick:
			b.seals.remove_at(seal_index)
			g.skill_in=120
			return
		point=Vector2(seal.x,seal.y)
	else:
		if g.skill_in>0:return
		var origin: Vector2=pad(g)
		var cast_range: float=m.stats(g.actor).radius
		var target: Dictionary={}
		for e in b.enemies:
			if m.targetable(e) and origin.distance_to(pos(e))<=cast_range and (target.is_empty() or urgent(e,target)):
				target=e
		if target.is_empty():return
		point=pos(target)
	var form=guardian_form(g);var trap=form=="claude_trap";var fold=form=="claude_fold"
	var radius=80 if trap else 48 if fold else 64
	var enemies=b.enemies.filter(func(e):return m.targetable(e) and pos(e).distance_to(point)<=radius)
	if enemies.is_empty():return
	enemies.sort_custom(func(a,c):return pos(a).distance_to(point)<pos(c).distance_to(point) if pos(a).distance_to(point)!=pos(c).distance_to(point) else a.id<c.id)
	for e in enemies.slice(0,4 if trap else 3):e.s5_slows.append({"slow":.4 if trap else .3,"until":b.tick+(60 if trap else 40)})
	observe(g.id,"seal_slow_targets",mini(4 if trap else 3,enemies.size()))
	if not trap:
		var friends=b.guardians.filter(func(f):return f.hp>0 and pad(f).distance_to(point)<=(128 if fold else 112))
		friends.sort_custom(func(a,c):return pad(a).distance_to(point)<pad(c).distance_to(point) if pad(a).distance_to(point)!=pad(c).distance_to(point) else a.id<c.id)
		for friend in friends.slice(0,1 if fold else 2):
			var granted=grant_shield(friend,values(g).seal_shield,"seal");b.report.seal_shield+=granted
			observe(g.id,"shield_granted",granted)
	if seal_index>=0:b.seals.remove_at(seal_index)
	g.skill_in=120;m.pose(g,"skill",15)
	var seal_event={"kind":"s5_seal","radius":radius,"position":[point.x,point.y]}
	if t10_paint():
		seal_event["t10_source"]=g.id
		seal_event["t10_points"]=enemies.slice(0,4 if trap else 3).map(func(e):return pos(e))
	m.events.append(seal_event);skill_event(g,"seal")

func skill_event(g: Dictionary,skill: String) -> void:
	var b=m.state.battle
	if not b.report.has("skills"):b.report.skills={}
	b.report.skills[skill]=b.report.skills.get(skill,0)+1
	var point:=pad(g)
	m.events.append({"kind":"s5_skill","from":g.id,"skill":skill,"position":[point.x,point.y]})

func expire_shield(g: Dictionary) -> void:
	var b=m.state.battle;var pools=g.shield_pools
	for key in pools.keys():
		if pools[key].until<=b.tick:pools.erase(key)
	g.shield=0
	for pool in pools.values():g.shield+=pool.amount
	g.shield=mini(10,g.shield)

func grant_shield(g: Dictionary,amount: int,source: String) -> int:
	var granted=Balance.shield(g,amount,m.state.battle.tick,source)
	m.metric("shield_granted",granted,g.actor)
	if granted>0 and source in ["seal","calm"]:
		var point:=pad(g)
		m.events.append({"kind":"s5_shield_gain","position":[point.x,point.y]})
	return granted

func settle_heals(heals: Array) -> void:
	var b=m.state.battle
	var support_feedback: Dictionary={}
	for h in heals:
		var actor: String=h.get("cue_actor","")
		if not actor.is_empty() and not support_feedback.has(h.from):
			support_feedback[h.from]={"actor":actor,"origin":h.cue_origin,"targets":[],"gains":[]}
		var triage: bool=h.get("clover_triage",false)
		var landed := {}
		var gained := 0
		for target in b.enemies if h.snail else b.guardians:
			if target.id!=h.to:continue
			if triage and not Clover.may_land(self,h,target):break
			var amount=mini(h.amount,(target.max_hp if h.snail else m.stats(target.actor).hp)-target.hp)
			if amount<=0:break
			target.hp+=amount;m.metric("snail_heal" if h.snail else "heal",amount,"" if h.snail else "healer")
			if not h.snail:observe(h.from,"healing",amount)
			m.events.append({"kind":"heal","from":h.from,"to":h.to,"amount":amount,"snail":h.snail})
			if not actor.is_empty():
				support_feedback[h.from].targets.append(cue_target(target,false))
				support_feedback[h.from].gains.append(amount)
			if triage:
				landed=target
				gained=amount
			break
		if triage:
			Clover.feedback(self,h,landed,gained)
	for source in support_feedback:
		var cast: Dictionary=support_feedback[source]
		if cast.targets.is_empty():
			enemy_cue(cast.actor,source,"cancel","heal",cast.origin,"未疗伤")
		else:
			var cue:=enemy_cue(cast.actor,source,"cast","heal",cast.origin,"疗伤",cast.targets)
			cue.healed_amounts=cast.gains

func apply_attack(attack: Dictionary,chain_sources: Dictionary) -> int:
	var b=m.state.battle
	for entity in b.guardians+b.enemies:
		if entity.id!=attack.to:continue
		var d=m.stats(entity.actor) if entity.has("pad") else m.definition(entity.actor,false)
		var resistance: int=d.get(attack.damage_type+"_resist_pct",0)
		var raw: int = attack.amount
		if attack.damage_type=="physical" and not entity.has("pad"):
			resistance=m.enemy_armor(entity)
			var boss: Dictionary = entity.get("boss", {})
			if boss.get("skill") == "shell":
				resistance = maxi(0, resistance - 30) if boss.active_until > b.tick else mini(75, resistance + Mechanics.boss_spec(b.mechanics.boss).armor)
			if "low_fog" in b.get("mechanics", {}).get("rules", []):
				for guard in b.guardians:
					if guard.id == attack.from and pad(guard).distance_squared_to(pos(entity)) > 128.0 * 128.0:
						raw = maxi(1, roundi(raw * 0.7))
						break
		var amount=Balance.damage(raw,resistance,attack.get("penetration",0))
		if not entity.has("pad") and attack.actor == "longneck" and attack.kind == "normal" and resistance >= 30:
			amount += m.growth_bonus("longneck_armor_damage")
		var before=maxi(0,entity.hp)
		var absorb := 0
		if entity.has("pad"):
			if entity.actor=="bigmouth" and entity.brace_until>b.tick:
				amount=maxi(1, roundi(amount * (70 - m.growth_bonus("brace_pct")) / 100.0))
			absorb=mini(entity.shield,amount);var remaining=absorb
			var keys=entity.shield_pools.keys();keys.sort()
			for key in keys:
				var consumed=mini(entity.shield_pools[key].amount,remaining);entity.shield_pools[key].amount-=consumed;remaining-=consumed
				if key=="seal":b.report.seal_absorbed=b.report.get("seal_absorbed",0)+consumed
			entity.shield-=absorb;amount-=absorb;m.metric("shield_absorbed",absorb,entity.actor)
			entity.hp=maxi(0,entity.hp-amount)
			if entity.hp > 0 and attack.get("freeze_ticks", 0) > 0 and entity.get("freeze_ready", 0) <= b.tick:
				entity.freeze_until = b.tick + attack.freeze_ticks
				entity.freeze_ready = entity.freeze_until + 40
				Mechanics.record(b, {"kind": "boss_frost_hit", "boss": b.mechanics.boss.id, "guard": entity.id, "duration": attack.freeze_ticks})
			if observation != null:
				observe(entity.id,"hp_damage_taken",before-entity.hp)
				observe(entity.id,"shield_absorbed",absorb)
			if before>entity.hp and entity.actor=="bigmouth" and b.form=="bigmouth_counter" and attack.kind=="enemy" and entity.counter_until<=b.tick:entity.counter_until=b.tick+20;b.followups.append({"kind":"counter","at_tick":b.tick+1,"source":entity.id,"target":attack.from})
		else:
			entity.hp=maxi(0,entity.hp-amount)
			var effective: int=before-entity.hp
			m.metric("damage",effective,attack.actor)
			if observation != null:
				observe(attack.from,"damage",effective)
				observe(attack.from,"overkill",amount-effective)
				observe(attack.from, str(attack.damage_type) + "_damage", effective)
				if attack.actor == "mushroom" and attack.kind == "normal":
					var target_type: String = entity.actor
					if entity.has("boss"):
						target_type = entity.boss.id + "_phase_" + str(entity.boss.phase)
					observe(attack.from,"hits_" + target_type,1)
					observe(attack.from,"effective_" + target_type,effective)
					if not attack.get("primary", false):
						observe(attack.from,"splash_damage",effective)
			if before>0 and entity.hp==0 and attack.actor=="mushroom" and attack.kind=="normal" and attack.get("primary",false) and b.form=="mushroom_chain" and not chain_sources.has(attack.from):chain_sources[attack.from]=true;b.followups.append({"kind":"chain","at_tick":b.tick+1,"source":attack.from,"x":attack.x,"y":attack.y})
		if observation != null and entity.has("pad") and b.get("mechanics", {}).has("boss"):
			for source in b.enemies:
				if source.id != attack.from:
					continue
				if source.has("boss"):
					var category := "boss_impact" if attack.get("boss_impact", false) else "boss_normal"
					observe(source.id, category + "_hp", before - entity.hp)
					observe(source.id, category + "_hits", 1)
				elif source.has("summoned_by"):
					var pressure: Dictionary = observation.get_or_add("reinforcements", {})
					pressure.hp_damage = pressure.get("hp_damage", 0) + before - entity.hp
					pressure.hits = pressure.get("hits", 0) + 1
				break
		var hit := {"kind":"hit","from":attack.from,"to":attack.to,"amount":amount}
		# Transient presentation data only: arm the matching lob on actual HP loss.
		if attack.actor=="mushroom" and attack.kind=="normal":
			hit.splash_tick=b.tick
			hit.splash_landed=before>entity.hp
		if t10_paint() and "t10_r2_fx" in m and m.t10_r2_fx:
			# Receipt, not input: never replace raw damage used by old consumers or combat.
			hit.t10_receipt={"hp":before-entity.hp,"shield":absorb if before>0 else 0,"actor":attack.actor,
				"point":pad(entity) if entity.has("pad") else pos(entity),"action":attack.kind,
				"leg":attack.get("t10_leg",""),"guardian_target":entity.has("pad"),"lethal":before>0 and entity.hp==0}
		if absorb > 0: hit.shield_lost = absorb
		m.events.append(hit)
		if attack.has("roller_origin") and before>0 and (before>entity.hp or absorb>0):
			var cue:=enemy_cue(attack.actor,attack.from,"cast","charge",attack.roller_origin,"撞上",[cue_target(entity,true)])
			cue.hp_lost=before-entity.hp
			cue.shield_lost=absorb
		var effect: String=attack.get("visual","")
		if effect.is_empty() and attack.kind in ["chain","counter"]:effect=attack.kind
		if not effect.is_empty() and before>0 and not entity.has("pad"):
			var point:=pos(entity)
			m.events.append({"kind":"s5_guard_impact","effect":effect,"position":[point.x,point.y]})
			if hit.has("t10_receipt"):m.events.back().t10_impact_actor=attack.actor
		if entity.hp>0 and amount>0:
			if entity.actor==Ember.ID and entity.get("ember_at",-1)>=0 and attack.kind=="tool":
				Ember.interrupt(self,entity)
			elif entity.actor==Balance.SHELL_THROWER and entity.throw_at>=0 and attack.kind=="tool":
				interrupt_throw(entity)
			elif entity.get("cast_at",-1)>=0 and attack.kind=="tool":
				interrupt_support(entity)
			elif not entity.pose in ["attack","heal","burrow","dive","emerge","windup","interrupt","support_windup","support_cast","support_interrupt"]:
				m.pose(entity,"hurt",5)
		return before-entity.hp
	return 0

func facilities(attacks: Array) -> void:
	if not m.is_balance_v2():super.facilities(attacks);return
	var b=m.state.battle
	var persistent: bool = m.persistent_facilities()
	for f in b.facilities:
		if f.state!="armed":continue
		var d=m.lookup(m.data.facilities,f.facility_id);var point=m.facility_position(f.slot_id)
		var is_root: bool = f.facility_id == "root_trap"
		var nearby: Array = b.enemies.filter(func(e):
			return m.targetable(e) and pos(e).distance_to(point) <= d.radius and (
				not persistent or ((e.lane == f.slot_id or b.has("sluice_auto")) and (not is_root or e.trap_until <= b.tick))))
		nearby.sort_custom(func(a,c):return pos(a).distance_to(point)<pos(c).distance_to(point) if pos(a).distance_to(point)!=pos(c).distance_to(point) else a.id<c.id)
		if nearby.is_empty():continue
		f.state="used";f.trigger_event=b.id+"_w%d_f%d" % [b.wave,f.slot_id]
		var targets := nearby.slice(0, m.facility_targets(f.facility_id))
		for e in targets:
			if is_root:e.trap_slow=d.slow;e.trap_until=b.tick+d.duration_ticks+m.growth_bonus("trap_ticks")
			else:attacks.append(action(-2-f.slot_id,e.id,18+m.growth_bonus("pod_damage"),"pod_trap","facility"))
		var ids := targets.map(func(e): return e.id)
		m.events.append({"kind":"facility","facility":f.facility_id,"slot":f.slot_id,"event_id":f.trigger_event,"targets":ids,"position":[point.x,point.y]})
		if persistent:
			b.report.facility_events.append({"wave": b.wave + 1, "facility": f.facility_id, "slot": f.slot_id, "targets": ids})

func departures() -> void:
	if not m.is_balance_v2():super.departures();return
	var b=m.state.battle
	b.seals=b.seals.filter(func(s):return b.guardians.any(func(g):return g.id==s.owner and g.hp>0))
	for g in b.guardians:
		if g.hp<=0 and not g.retreated:g.hp=0;g.retreated=true;var point=pad(g);m.events.append({"kind":"retreat","id":g.id,"actor":g.actor,"position":[point.x,point.y]})
	for i in range(b.enemies.size()-1,-1,-1):
		var e=b.enemies[i];var point=pos(e)
		if e.hp<=0:
			b.kills+=1
			if e.has("boss"):
				b.goal.boss_defeated = true
				if m.has_method("m19_boss_event"):m.m19_boss_event(b,e,true)
				notice(b, "首领已击败", {"kind": "boss_defeated", "boss": e.boss.id})
			if e.elite:b.elite_killed=true
			var split_points: Array=[]
			if e.actor=="sprout_slime":
				var start := maxf(0.0, e.distance - 8.0)
				var spread: float = 16.0 if m.level().get("formation_revision", 0) == 1 else 0.0
				start = clampf(start - spread * 0.5, 0.0, m.path_length(e.lane) - spread)
				for child in range(2):
					var distance: float=start+child*spread
					b.pending.append({"enemy":"slimelet","lane":e.lane,"distance":distance,"crossed":e.crossed,"at_tick":b.tick+1,"resolved_factor":e.resolved_factor,"cart_contact":e.cart_contact})
					if b.has("sluice_auto"):b.pending[-1].sluice_committed=e.sluice_committed
					split_points.append(cue_xy(m.enemy_position({"lane":e.lane,"distance":distance})))
				m.events.append({"kind":"split","position":[point.x,point.y]})
			m.events.append({"kind":"retreat","id":e.id,"actor":e.actor,"elite":e.elite,"position":[point.x,point.y]});b.enemies.remove_at(i)
			if not split_points.is_empty():
				enemy_cue(e.actor,e.id,"cast","split",point,"分成两只").target_points=split_points
		elif e.distance>=m.path_length(e.lane):
			if e.has("boss"):
				b.goal.result = "boss_escaped"
				b.hp = 0
				notice(b, "首领突破防线", {"kind": "boss_escaped", "boss": e.boss.id})
				b.enemies.remove_at(i)
				continue
			var amount=m.definition(e.actor,false).leak+(1 if e.elite else 0)
			var absorbed: int = mini(amount,b.shield)
			b.shield-=absorbed
			var lost: int = amount-absorbed
			if b.goal.kind=="dual":
				var basket=int(e.lane)%2;lost=mini(b.goal.hp[basket],lost);b.goal.hp[basket]-=lost
				b.report.basket_damage.append({"basket":basket,"amount":lost,"enemy":e.id,"wave":b.wave})
				if b.goal.hp[basket]==0:b.goal.result="basket_lost";b.hp=0
			else:
				lost=mini(b.hp,lost);b.hp-=lost
				if lost>0 and "last_basket" in b.upgrades and not b.last_basket_used:b.last_basket_used=true;b.followups.append({"kind":"rally","at_tick":b.tick+1})
			b.leaks+=1;b.report.leaks.append({"actor":e.actor,"lane":e.lane,"wave":b.wave,"tick":b.tick,"amount":lost})
			m.events.append({"kind":"leak","enemy_id":e.id,"lane":e.lane,"amount":lost,"absorbed":absorbed,
				"position":[point.x,point.y]});b.enemies.remove_at(i)

func can_control(e: Dictionary,push: bool = false) -> bool:
	var b=m.state.battle
	if not m.targetable(e) or e.target!=-1:return false
	var history=e.control_history.filter(func(t):return t>b.tick-120)
	return history.size()<2 and (e.push_ready if push else e.hard_ready)<=b.tick

func reserve_control(e: Dictionary,push: bool) -> void:
	var b=m.state.battle
	e.control_history=e.control_history.filter(func(t):return t>b.tick-120);e.control_history.append(b.tick)
	if push:e.push_ready=b.tick+60
	else:e.hard_ready=b.tick+40

func tool_preview(id: String,point: Vector2,target_id: int) -> Array:
	var b=m.state.battle
	if m.new_skill_kit():return m.CampaignSkills.preview(self,id,point,target_id)
	if b.phase!="battle" or not id in b.tools or not m.tool_open(id) or not m.active_skill_ready_to_pay():return []
	if id=="whistle_focus":return b.enemies.filter(func(e):return e.id==target_id and m.targetable(e))
	if id=="radish_aid":return b.guardians.filter(func(g):return g.id==target_id and g.hp>0 and g.hp<m.stats(g.actor).hp)
	if not point.is_finite() or point.x<0 or point.y<0 or point.x>960 or point.y>540:return []
	if id in ["radish_decoy","grass_hedge"] and point.distance_to(m.road_nearest(point))>28:return []
	var radius: float=m.tool_radius(id)
	var nearby=b.enemies.filter(func(e):return m.targetable(e) and pos(e).distance_to(point)<=radius and (id=="bean_bomb" or (e.control_until<=b.tick and can_control(e))))
	nearby.sort_custom(func(a,c):return pos(a).distance_to(point)<pos(c).distance_to(point) if pos(a).distance_to(point)!=pos(c).distance_to(point) else a.id<c.id)
	return nearby.slice(0,m.ACTIVE_SKILLS[id].max_targets)

func use_tool(id: String,point: Vector2,target_id: int) -> bool:
	if m.new_skill_kit():return m.CampaignSkills.cast(self,id,point,target_id)
	var targets=tool_preview(id,point,target_id)
	if targets.is_empty():return false
	var b=m.state.battle
	var before: Array = targets.map(func(target): return target.hp)
	m.record_tool_cast(id,targets)
	for target in targets:
		if id=="radish_aid":
			m.apply_tool_aid(target)
		elif id in ["whistle_focus","bean_bomb"]:
			apply_attack(action(-99,target.id,m.whistle_damage() if id=="whistle_focus" else m.bomb_damage(),"tool","tool","physical",m.ACTIVE_SKILLS.whistle_focus.penetration if id=="whistle_focus" else 0),{})
			if id=="whistle_focus":b.focus_id=target.id;b.focus_until=b.tick+m.whistle_seconds()*20
		else:
			reserve_control(target,false)
			target.control_until=b.tick+m.tool_control_ticks(id,target)
	var impact=point
	if id=="whistle_focus":impact=pos(targets[0])
	if id=="radish_aid":impact=pad(targets[0])
	m.publish_skill_feedback(id, impact, targets, before)
	return true
