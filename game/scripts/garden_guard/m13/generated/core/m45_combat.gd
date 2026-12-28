extends "res://scripts/garden_guard/m13/generated/core/rework_route_combat.gd"
## Generated M13 runtime projection; source of truth: tests/m45_combat.gd
## Q-trial isolated combat adapter. Formal campaign levels never instantiate this class.
## Handles:
##  1. Trial v4 boss movement speed scaling (e.g. x0.55) without touching formal s5_combat_v2.gd
##  2. Trial v4 escort 7-wave 4-segment schedule (drive W1/3/5/7, hold W2/4/6, optional W7 depart delay)

func speed(e: Dictionary) -> float:
	var base: float = super.speed(e)
	if m.has_method("is_q_candidate") and m.is_q_candidate() and e.has("boss"):
		var mult: float = float(m.get("trial_boss_speed_scale"))
		if mult > 0.0 and not is_equal_approx(mult, 1.0):
			return base * mult
	return base

func tick_cart(b: Dictionary, config: Dictionary) -> void:
	if config.get("schedule_mode", "") != "seven_waves_four_segments" or not config.has("wave_plan"):
		super.tick_cart(b, config)
		return
	var cart: Dictionary = b.goal.cart
	if cart.arrived or cart.hp <= 0:
		return
	# Enemies can damage the cart on BOTH drive and hold waves (hold waves have real threats!).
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
	var plan_rows: Array = config.wave_plan
	if b.wave < 0 or b.wave >= plan_rows.size():
		cart.segment_done = true
		return
	var plan: Dictionary = plan_rows[b.wave]
	var station_idx: int = int(plan.station_index)
	var stop: Dictionary = config.stops[station_idx]
	var mode: String = str(plan.get("mode", "drive"))
	if mode == "hold":
		# Parked at station: perform loading/supply hold timer without advancing stop_index
		# or re-triggering arrival/delivery.
		if cart.wait_left < 0:
			cart.wait_left = int(plan.get("wait_ticks", 120))
			notice(b, "驻守补给 · " + str(stop.name), {"kind": "cart_hold_start", "station": stop.name, "station_index": station_idx, "progress": stop.progress})
		cart.wait_left -= 1
		if cart.wait_left <= 0:
			cart.wait_left = 0
			cart.segment_done = true
			notice(b, "补给完成 · 清理剩余来客准备启程", {"kind": "cart_hold_done", "station": stop.name, "station_index": station_idx, "hp": cart.hp})
		return
	# Drive wave (W1, W3, W5, W7)
	var depart_delay: int = int(plan.get("depart_delay_ticks", 0))
	if b.tick < depart_delay:
		# Brief hitching pause before final sprint; cart stays visibly docked at Station 3
		cart.wait_left = depart_delay - b.tick
		return
	var destination: float = m.path_length(config.lane) * float(stop.progress)
	if cart.distance < destination:
		cart.wait_left = -1
		cart.distance = minf(destination, cart.distance + float(config.speed) * m.STEP)
		if cart.distance >= destination:
			cart.wait_left = int(plan.get("wait_ticks", stop.wait_ticks))
			notice(b, "到站 · " + str(stop.name), {"kind": "cart_stop", "station": stop.name, "station_index": station_idx, "progress": stop.progress})
		return
	if cart.wait_left < 0:
		cart.wait_left = int(plan.get("wait_ticks", stop.wait_ticks))
	cart.wait_left -= 1
	if cart.wait_left <= 0:
		cart.wait_left = 0
		cart.stop_index = maxi(int(cart.stop_index), station_idx + 1)
		cart.segment_done = true
		if cart.stop_index >= config.stops.size() and not cart.arrived:
			m.mark_escort_delivered(b.tick + 1)
		notice(b, ("运输完成 · 清理剩余来客" if cart.arrived else "到站停靠完成 · 下波就地驻守补给"),
			{"kind": "cart_delivery" if cart.arrived else "cart_stage", "station": stop.name, "station_index": station_idx, "hp": cart.hp})

func spawn(s: Dictionary) -> void:
	if not m.v5_ordinary_hp_active() or s.get("boss",false) or int(m.state.battle.wave)==0:
		super.spawn(s)
		return
	# Publish only the final snapshot to observers; do not scale resolved_factor:
	# the native splitter passes that factor on to its children, which spawn independently.
	var observer: Callable=spawn_observer
	spawn_observer=Callable()
	var before: int=m.state.battle.enemies.size()
	super.spawn(s)
	spawn_observer=observer
	if m.state.battle.enemies.size()<=before: return
	var e: Dictionary=m.state.battle.enemies[-1]
	if not e.has("boss"):
		e.v5_native_hp=int(e.max_hp)
		e.max_hp=m.V5Growth.ordinary_hp(e.v5_native_hp,int(m.state.battle.wave))
		e.hp=e.max_hp
	if observer.is_valid(): observer.call(m.state.battle,e)

func block_enemies() -> void:
	# A paid bigmouth can bite four/eight pixels farther. Do not turn that reach
	# into a wider pull zone, change an entrance/lane, or re-anchor an enemy.
	if not m.v5_evolution_active() or m.trained.is_empty():
		super.block_enemies()
		return
	var touched: Array=[]
	for g: Dictionary in m.state.battle.guardians:
		if g.actor!="bigmouth" or not m.trained.has(g.id) or not guardian_values.has(g.id): continue
		var val: Dictionary=guardian_values[g.id]
		var stage:=clampi(int(m.trained[g.id].get("tier",1)),0,2)
		touched.append([val,val.radius])
		val.radius-=int(m.V5Growth.rules().melee_range_delta[stage])
	super.block_enemies()
	for row: Array in touched: row[0].radius=row[1]
