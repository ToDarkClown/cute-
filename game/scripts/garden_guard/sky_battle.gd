extends RefCounted

# 萝卜空战 V4（经典雷电系）战斗模拟：120 Hz 定步长、对象池、六系互斥武器、
# 非吸附物理掉落、补给运输艇、每 3 关首领 / 关底精英编队、擦弹与勋章连拾。

const Cards = preload("res://scripts/garden_guard/sky_cards.gd")
const Tuning = preload("res://scripts/garden_guard/sky_tuning.gd")
const Routes = preload("res://scripts/garden_guard/sky_routes.gd")
const Progress = preload("res://scripts/garden_guard/sky_progress.gd")
const FIELD := Rect2(14, 70, 372, 485)
const HOME := Vector2(200, 521)
const PRIMARY_WEAPONS := Progress.PRIMARY_WEAPONS
const WEAPONS := ["spread", "laser", "plasma", "missile", "blade", "prism", "wing"]
const SHOT_BLADE := 7
const SHOT_PRISM := 8
const SHOT_LANCE := 9
const ENEMY_CAP := 30
const HOSTILE_CAP := 360
const FRIENDLY_CAP := 180
const EFFECT_CAP := 140
const STEP := 1.0 / 120.0
const BOSS_HOME := Vector2(200, 182)

class Pool:
	var live: Array[Dictionary] = []
	var spare: Array[Dictionary] = []
	var peak := 0
	var missed := 0

	func _init(capacity: int) -> void:
		for index in range(capacity):
			spare.append({})

	func add() -> Dictionary:
		if spare.is_empty():
			return {}
		var slot: Dictionary = spare.pop_back()
		live.append(slot)
		peak = maxi(peak, live.size())
		return slot

	func remove(index: int) -> void:
		var slot := live[index]
		live[index] = live.back()
		live.pop_back()
		slot.clear()
		spare.append(slot)

	func clear() -> void:
		while not live.is_empty():
			remove(live.size() - 1)

var cards: Cards
var route_seed: int
var enemies := Pool.new(ENEMY_CAP)
var hostile := Pool.new(HOSTILE_CAP)
var friendly := Pool.new(FRIENDLY_CAP)
var effects := Pool.new(EFFECT_CAP)
var drops: Array[Dictionary] = []
var lasers: Array[Dictionary] = []
var laser_rails: Array[Dictionary] = []
var plasma_arcs: Array[Dictionary] = []
var config: Dictionary
var flights: Array
var next_flight := 0
var pending: Array = []
var spawn_serial := 0
var body_serial := 0
var drop_index := 0
var carrier_index := 0
var stage_time := 0.0
var clock := 0.0
var balance := 0.0
var player := HOME
var bank := 0.0
var lives := Tuning.LIVES_START
var hull := Tuning.LIVES_START
var invincible := 0.0
var respawn_state := ""
var respawn_timer := 0.0
var crash_pos := HOME
var crash_beats := 0
var boss_supply_cd := Tuning.BOSS_SUPPLY_INTERVAL
var boss_supply_serial := 0
var boss_turret_cd := 1.2
var boss_cleared := false
var weapon := "spread"
var power := 1
var wing_count := 0
var shield := 0
var overdrive := 0.0
var weapons: Array = ["spread"]
var energy := 0
var score := 0
var economy_credit := 0
var economy_seconds := 0.0
var combo := 0
var chain_left := 0.0
var cannon := .12
var wing_cd := .30
var secondary := [1.0, 1.8, 2.5, .4]
var shake := 0.0
var last_spark := -1.0
var hurt_flash := 0.0
var phase := "waves"
var phase_time := 0.0
var exit_origin := HOME
var exit_speed := 0.0
var finale_total_hp := 0.0
var boss_position := Vector2(200, -90)
var boss_hp := 0.0
var boss_max := 0.0
var boss_phase := 1
var boss_phase_age := 0.0
var boss_flash := 0.0
var boss_shield := 0.0
var boss_lock := 0.0
var boss_vulnerable := false
var boss_index := 0
var boss_delay := .9
var pending_skill := -1
var warning := 0.0
var aim := 0.0
var warning_x := 200.0
var burst := 0.0
var burst_count := 0
var burst_skill := -1
var notice := ""
var notice_left := 0.0
var banner := ""
var banner_left := 0.0
var banner_max := 1.0
var sounds: Array[String] = []
var pulse_age := -1.0
var pulse_radius := 0.0
var pulse_serial := 0
var pulse_boss_hit := -1
var death_flash := false
var beam_on := false
var clear_burst := 0.0
var clear_burst_pos := HOME
var blank_peak := 0.0
var empty_clock := 0.0
var alive_sum := 0.0
var alive_time := 0.0
var boss_seconds := 0.0
var damage_by := {}
var combo_peak := 0
var weapon_switches := 0
var overdrive_count := 0
var medals_collected := 0
var medal_chain := 0
var medal_peak := 0
var graze_count := 0
var hits: Array[String] = []
var boss_contact := false
var collision_serial := 0
var contact_hits := 0
var tier_kills := [0, 0, 0, 0]
var tier_age := [0.0, 0.0, 0.0, 0.0]

func _init(stage: int, seed_value: int, loadout_data: Dictionary = {}, animate_entry: bool = false) -> void:
	route_seed = seed_value
	config = Routes.stage(stage, seed_value)
	flights = config.flights
	weapon = Progress.primary_of(loadout_data)
	power = clampi(int(loadout_data.get("power", 1)), 1, Tuning.POWER_MAX)
	wing_count = Progress.wings_of(loadout_data)
	energy = clampi(int(loadout_data.get("energy", 0)), 0, 100)
	sync_weapons()
	boss_max = Tuning.boss_hp(stage, int(config.boss))
	lives = Progress.lives_of(loadout_data, Tuning.LIVES_START)
	hull = lives
	boss_supply_cd = Tuning.BOSS_SUPPLY_INTERVAL
	boss_turret_cd = Tuning.BOSS_TURRET_INTERVAL[0]
	boss_cleared = false
	respawn_state = ""
	respawn_timer = 0.0
	if animate_entry:
		phase = "enter_fly"
		phase_time = 0.0
		player = Vector2(HOME.x, FIELD.end.y + 52.0)
		invincible = Tuning.ENTER_FLY_TIME + 0.6
		announce("第 %d 关 · %s" % [stage, Routes.stage_title(stage, int(config.theme))], 1.5)
	else:
		phase = "waves"
		player = HOME

func sync_weapons() -> void:
	weapons = [weapon]
	if wing_count >= 2:
		weapons.append("wing2")
	elif wing_count == 1:
		weapons.append("wing")

func begin_cards(activity_id: int, attempt: int, intro := false, briefing := false) -> void:
	if cards == null:
		cards = Cards.new(activity_id, attempt, route_seed, flights.size(), int(config.number), intro)
		if briefing:
			cards.on_launch(self)

func choose_card(activity_id: int, attempt: int, turn: int, id: String) -> bool:
	return cards != null and cards.select(self, activity_id, attempt, turn, id)

func blocked() -> bool:
	return cards != null and cards.frozen()

func loadout() -> Dictionary:
	sync_weapons()
	return {"power": power, "weapons": weapons.duplicate(), "energy": energy, "lives": clampi(lives, 1, Tuning.LIVES_MAX)}

func advance(dt: float, direction: Vector2, pointer: Vector2) -> void:
	if dt <= 0.0 or dt > .25 or blocked():
		return
	balance += minf(dt, .1)
	while balance + .000001 >= STEP:
		balance -= STEP
		step(STEP, direction, pointer)
		if blocked():
			balance = 0
			break

func player_controllable() -> bool:
	return phase in ["waves", "finale", "entry", "boss"] and respawn_state.is_empty()

func player_vulnerable() -> bool:
	return player_controllable() and invincible <= 0.0

func use_super() -> bool:
	if blocked() or energy < 100 or pulse_age >= 0.0 or not player_controllable():
		return false
	energy = 0
	pulse_age = 0.0
	pulse_radius = 0.0
	pulse_serial += 1
	sounds.append("charge")
	return true

func tell(message: String) -> void:
	notice = message
	notice_left = 1.25

func announce(message: String, seconds: float = 1.6) -> void:
	banner = message
	banner_left = seconds
	banner_max = seconds

func effect(kind: String, position: Vector2, duration: float, size: float, tint: Color) -> void:
	if effects.spare.is_empty():
		effects.missed += 1
		return
	var slot := effects.add()
	slot.merge({"kind": kind, "p": position, "age": 0.0, "time": duration, "size": size, "tint": tint})

func finale_status() -> Dictionary:
	var hp_now := 0.0
	var remaining := 0
	for enemy in enemies.live:
		if enemy.get("finale_ace", false):
			hp_now += maxf(0.0, float(enemy.hp))
			remaining += 1
	for item in pending:
		if item.size() >= 6 and bool(item[5]):
			remaining += 1
	return {
		"remaining": remaining,
		"total_enemies": enemies.live.size() + pending.size(),
		"ratio": clampf(hp_now / maxf(1.0, finale_total_hp), 0.0, 1.0),
	}

func step(dt: float, direction: Vector2, pointer: Vector2) -> void:
	if blocked():
		return
	clock += dt
	phase_time += dt
	notice_left = maxf(0, notice_left - dt)
	banner_left = maxf(0, banner_left - dt)
	shake = maxf(0, shake - 16 * dt)
	hurt_flash = maxf(0, hurt_flash - dt)
	step_effects(dt)
	step_plasma_arcs(dt)
	if phase == "won" or phase == "lost":
		laser_rails.clear()
		beam_on = false
		return
	if phase == "enter_fly":
		step_enter_fly(dt)
		return
	if phase == "exit_fly":
		step_exit_fly(dt)
		return
	if phase == "death":
		laser_rails.clear()
		beam_on = false
		step_boss_death(dt)
		step_drops(dt)
		return
	if phase == "crash":
		laser_rails.clear()
		beam_on = false
		step_crash(dt)
		return
	economy_seconds += dt
	overdrive = maxf(0.0, overdrive - dt)
	var player_before := player
	var boss_before := boss_position
	var boss_present := phase == "boss" and boss_vulnerable
	if not respawn_state.is_empty():
		step_respawn(dt)
	else:
		step_player(dt, direction, pointer)
	step_pulse(dt)
	step_drops(dt)
	if phase == "waves":
		step_waves(dt)
	elif phase == "finale":
		step_finale(dt)
	step_enemies(dt)
	step_boss(dt)
	step_boss_turrets(dt)
	step_boss_supply(dt)
	if respawn_state.is_empty():
		step_guns(dt)
	else:
		laser_rails.clear()
		beam_on = false
	if phase in ["waves", "finale", "entry", "boss"]:
		step_shots(dt)
	step_lasers(dt)
	step_contact(player_before, boss_before, boss_present)
	if cards != null and phase == "waves":
		cards.after_step(self)

func step_enter_fly(dt: float) -> void:
	laser_rails.clear()
	beam_on = false
	var t := clampf(phase_time / Tuning.ENTER_FLY_TIME, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - t, 3.0)
	player = Vector2(HOME.x, lerpf(FIELD.end.y + 52.0, HOME.y, eased))
	bank = lerpf(bank, 0.0, minf(1.0, dt * 12.0))
	invincible = maxf(invincible - dt, 0.45)
	if phase_time >= Tuning.ENTER_FLY_TIME:
		player = HOME
		change_phase("waves")
		invincible = 0.8

func begin_exit_fly() -> void:
	if not respawn_state.is_empty():
		respawn_state = ""
		respawn_timer = 0.0
		player = HOME
	enemies.clear()
	pending.clear()
	hostile.clear()
	friendly.clear()
	lasers.clear()
	drops.clear()
	laser_rails.clear()
	plasma_arcs.clear()
	beam_on = false
	exit_origin = player
	exit_speed = 190.0
	invincible = 2.0
	change_phase("exit_fly")
	sounds.append("boost")
	sounds.append("win")
	announce("航线肃清", 1.2)

func step_exit_fly(dt: float) -> void:
	laser_rails.clear()
	beam_on = false
	exit_speed = minf(exit_speed + 1320.0 * dt, 1020.0)
	player.y -= exit_speed * dt
	bank = lerpf(bank, 0.0, minf(1.0, dt * 16.0))
	if fposmod(phase_time, .055) < STEP and player.y >= FIELD.position.y - 10.0:
		effect("spark", player + Vector2(0, 26), .16, 15, Color("b8f6ff"))
	if player.y <= FIELD.position.y - 54.0 or phase_time >= Tuning.EXIT_FLY_MAX:
		change_phase("won")

func step_effects(dt: float) -> void:
	for index in range(effects.live.size() - 1, -1, -1):
		var fx := effects.live[index]
		fx.age += dt
		if fx.age >= fx.time:
			var follow_up: bool = fx.kind == "fuse"
			var p: Vector2 = fx.p
			effects.remove(index)
			if follow_up:
				effect("blast", p, .34, 24, Color("ffcf82"))

func step_plasma_arcs(dt: float) -> void:
	for i in range(plasma_arcs.size() - 1, -1, -1):
		var arc := plasma_arcs[i]
		arc.age += dt
		if float(arc.age) >= float(arc.time):
			plasma_arcs.remove_at(i)

func step_player(dt: float, direction: Vector2, pointer: Vector2) -> void:
	var before := player
	if direction != Vector2.ZERO:
		player += direction.normalized() * Tuning.PLAYER_SPEED * dt
	elif pointer.is_finite():
		player = player.move_toward(pointer, Tuning.POINTER_SPEED * dt)
	player = player.clamp(FIELD.position + Vector2(24, 26), FIELD.end - Vector2(24, 33))
	if cards != null and player != before:
		cards.moved = true
	bank = lerpf(bank, clampf((player.x - before.x) * .1, -.42, .42), minf(1, dt * 16))
	invincible = maxf(0, invincible - dt)
	chain_left = maxf(0, chain_left - dt)
	if chain_left == 0.0:
		combo = 0
	if pulse_age >= 0.0:
		invincible = maxf(invincible, .05)

func step_waves(dt: float) -> void:
	stage_time += dt
	while next_flight < flights.size() and stage_time >= float(flights[next_flight][0]):
		push_flight(float(flights[next_flight][0]), 1.0)
		next_flight += 1
	var carriers: Array = config.get("carriers", [])
	while next_flight < flights.size() and carrier_index < carriers.size() and stage_time >= float(carriers[carrier_index].time):
		spawn_carrier(carriers[carrier_index])
		carrier_index += 1
	var alive := visible_count()
	if alive > 0:
		empty_clock = 0.0
	else:
		empty_clock += dt
		blank_peak = maxf(blank_peak, empty_clock)
	if alive == 0 and empty_clock > .55:
		if next_flight < flights.size():
			push_flight(stage_time - .10, .5)
			next_flight += 1
			empty_clock = 0.0
		elif stage_time < float(config.gate):
			config.gate = minf(float(config.gate), stage_time + .9)
			empty_clock = 0.0
	spawn_pending()
	alive_sum += float(alive) * dt
	alive_time += dt
	if stage_time >= float(config.gate) and next_flight >= flights.size() \
			and pending.is_empty() and enemies.live.is_empty():
		if cards != null and cards.due(self):
			return
		hostile.clear()
		lasers.clear()
		if bool(config.get("has_boss", true)):
			change_phase("entry")
			boss_position = Vector2(BOSS_HOME.x, FIELD.position.y - 130.0)
			sounds.append("warning")
			announce("前方巨型目标", 1.5)
		else:
			start_finale()

func start_finale() -> void:
	change_phase("finale")
	finale_total_hp = 0.0
	var squad: Array = config.get("finale_elites", [])
	if squad.is_empty():
		begin_exit_fly()
		return
	for member in squad:
		var t: int = int(member.type)
		var x: float = float(member.x)
		var delay: float = float(member.delay)
		var is_ace: bool = bool(member.get("ace", false))
		pending.append([stage_time + delay, t, x, (x - .5) * 1.4, -1, is_ace])
		if is_ace:
			finale_total_hp += Routes.enemy_hp(t, int(config.number)) * 0.65
	pending.sort_custom(func(a, b): return a[0] < b[0])
	sounds.append("warning")
	announce("决胜精英编队来袭", 1.6)

func step_finale(dt: float) -> void:
	stage_time += dt
	spawn_pending()
	if pending.is_empty() and enemies.live.is_empty():
		score += 650
		economy_credit += 95
		combo += 5
		begin_exit_fly()

func push_flight(start: float, compress: float) -> void:
	var flight_idx := mini(next_flight, flights.size() - 1)
	var members: Array = flights[flight_idx][2]
	if cards != null:
		cards.watch_batch(self, next_flight, members)
	var cargo_map: Dictionary = config.get("cargo_waves", {})
	var wave_cargo: String = str(cargo_map.get(flight_idx, ""))
	var first := start + .02
	for idx in range(members.size()):
		var member: Array = members[idx]
		var cargo := wave_cargo if idx == 0 else ""
		pending.append([first + float(member[2]) * compress, member[0], member[1], member[3], next_flight, false, cargo])
	pending.sort_custom(func(a, b): return a[0] < b[0])

func spawn_pending() -> void:
	while not pending.is_empty() and float(pending[0][0]) <= stage_time:
		var entry: Array = pending.pop_front()
		var ace: bool = entry.size() >= 6 and bool(entry[5])
		var cargo: String = str(entry[6]) if entry.size() >= 7 else ""
		spawn_enemy(int(entry[1]), float(entry[2]), float(entry[3]), spawn_serial, int(entry[4]), ace, cargo)
		spawn_serial += 1

func visible_count() -> int:
	var total := 0
	for enemy in enemies.live:
		if enemy.armed:
			total += 1
	return total

func spawn_carrier(spec: Dictionary) -> void:
	if enemies.spare.is_empty():
		enemies.missed += 1
		return
	var dir: float = float(spec.get("dir", 1.0))
	var start_x: float = FIELD.position.x + 14.0 if dir > 0.0 else FIELD.end.x - 14.0
	var y: float = float(spec.get("y", 148.0))
	var hp := 180.0 * Tuning.hp_scale(int(config.number), false)
	body_serial += 1
	var slot := enemies.add()
	slot.merge({
		"serial": body_serial, "type": 5, "p": Vector2(start_x, y), "x": start_x,
		"hp": hp, "max_hp": hp, "age": 0.0, "bias": dir, "seed": float(body_serial) * .7,
		"fire": 999.0, "flash": 0.0, "turn": 0.0, "radius": 18.0, "radius_sq": 400.0,
		"armed": true, "path": "carrier", "prev": Vector2(start_x, y), "touching": false,
		"speed": 64.0, "elite": false, "carrier": true, "finale_ace": false,
		"carrier_drop": str(spec.get("drop", "spread")),
		"carrier_bonus": str(spec.get("bonus", "medal")),
		"skill": 0, "pulse": -1, "trail": 0.0, "shooter": false,
	})
	tell("补给运输艇出现 · 击落夺取补给")

func spawn_enemy(type: int, fraction: float, bias: float, sequence: int, batch: int = -1, ace: bool = false, cargo: String = "") -> void:
	if enemies.spare.is_empty():
		enemies.missed += 1
		if cards != null and batch == cards.flight_id and batch >= 0:
			cards.cancel_event()
		return
	type = clampi(type, 0, Routes.SHIPS.size() - 1)
	var spec: Array = Routes.SHIPS[type]
	var radius := float(spec[1])
	var slot := enemies.add()
	body_serial += 1
	var base_hp := Routes.enemy_hp(type, int(config.number)) * (0.65 if ace else (1.45 if not cargo.is_empty() else 1.0))
	if cards != null:
		cards.spawned(batch, body_serial, type >= Routes.ELITE_FROM)
	slot.merge({
		"serial": body_serial, "type": type,
		"p": Vector2(clampf(28 + fraction * 344, 24, 376), FIELD.position.y - radius + 3.0),
		"x": clampf(28 + fraction * 344, 24, 376),
		"hp": base_hp, "max_hp": base_hp,
		"age": 0.0, "bias": bias, "seed": float(sequence) * .93, "fire": .8 + float(sequence % 5) * .29,
		"flash": 0.0, "turn": 0.0, "radius": radius, "radius_sq": pow(radius + 2.0, 2),
		"armed": false, "path": "finale_ace" if ace else spec[5], "prev": Vector2.ZERO, "touching": false,
		"speed": Routes.enemy_speed(type, int(config.number)) * (.62 if type >= Routes.ELITE_FROM else 1.0),
		"elite": type >= Routes.ELITE_FROM, "carrier": false, "finale_ace": ace, "cargo": cargo,
		"skill": int(spec[3]), "pulse": -1, "trail": 0.0,
		"shooter": ace or type >= Routes.ELITE_FROM or sequence % Tuning.SHOOTER_RATIO != 2,
	})

func step_enemies(dt: float) -> void:
	var fire_scale: float = Tuning.fire_scale(int(config.number))
	for index in range(enemies.live.size() - 1, -1, -1):
		var enemy := enemies.live[index]
		enemy.age += dt
		enemy.flash = maxf(0, enemy.flash - dt)
		var age: float = enemy.age
		var old: Vector2 = enemy.p
		var was_armed: bool = enemy.armed
		var p := old
		var speed: float = enemy.speed
		var ramp := smoothstep(0.0, .42, age)
		match enemy.path:
			"carrier":
				p.x += float(enemy.bias) * speed * dt
				p.y += sin(age * 2.8) * 14.0 * dt
				enemy.p = p
				enemy.prev = old
				enemy.turn = clampf(float(enemy.bias) * .18, -.3, .3)
				if p.x < FIELD.position.x - 28.0 or p.x > FIELD.end.x + 28.0:
					enemies.remove(index)
				continue
			"finale_ace":
				var park := 138.0 + fposmod(enemy.seed * 17.0, 56.0)
				p.x = enemy.x + sin(age * 1.45 + enemy.seed) * 58.0
				p.y = move_toward(p.y, park + sin(age * 2.1 + enemy.seed) * 18.0, speed * dt * 1.65)
			"line":
				p.x = enemy.x + enemy.bias * age * 9.0
				p.y += dt * speed * ramp
			"snake":
				p.x = enemy.x + sin(age * 2.9 + enemy.seed) * 34.0 + enemy.bias * age * 7.0
				p.y += dt * speed * ramp
			"flank":
				var side := signf(enemy.bias) if enemy.bias != 0.0 else signf(200 - enemy.x)
				p.x = enemy.x + side * sin(age * .85) * 86.0
				p.y += dt * speed * ramp
			"cross":
				var side := signf(enemy.bias) if enemy.bias != 0.0 else signf(200 - enemy.x)
				p.x = enemy.x + side * sin(age * .7) * 118.0
				p.y += dt * speed * ramp
			"hunt":
				if age < 3.4:
					p.x = move_toward(p.x, player.x, 55.0 * dt)
				else:
					p.x += sin(enemy.seed) * 40.0 * dt
				p.y += dt * speed * ramp
			"orbit":
				var park := 108.0 + fposmod(enemy.seed * 11, 46)
				p.x = enemy.x + sin(age * 2.0) * 44.0
				if age < 5.2:
					p.y = move_toward(p.y, park, speed * dt * 1.35)
				else:
					p.y += 118.0 * dt
			"turret":
				var park := 112.0 + fposmod(enemy.seed * 13, 40)
				p.x = enemy.x + sin(age * 1.6) * 12.0
				if age < 5.4:
					p.y = move_toward(p.y, park, speed * dt * 1.5)
				else:
					p.y -= 132.0 * dt
			"armor":
				p.x = enemy.x + enemy.bias * age * 6.0
				p.y += dt * speed * ramp
			_:
				p.x = enemy.x + enemy.bias * age * 9.0
				p.y += dt * speed * ramp
		p.x = clampf(p.x, 24, 376)
		enemy.p = p
		enemy.prev = old if was_armed else p
		enemy.turn = lerpf(enemy.turn, clampf((p.x - old.x) * .12, -.42, .42), dt * 10)
		if not enemy.armed and p.y >= FIELD.position.y + enemy.radius * .45 + 4.0:
			enemy.armed = true
			if cards != null:
				cards.armed(self, enemy)
		var expired := p.y > FIELD.end.y + 44.0 or (age > 4.4 and p.y < 40.0)
		if not enemy.get("finale_ace", false):
			expired = expired or age > (11.0 if enemy.elite else 13.0)
		if expired:
			if cards != null:
				cards.removed(self, enemy, false)
			enemies.remove(index)
			continue
		if enemy.armed and enemy.shooter and age >= enemy.fire and p.y > FIELD.position.y + 22.0 and p.y < player.y - 132.0:
			if hostile.live.size() < (112 if enemy.elite else Tuning.HOSTILE_BUDGET):
				if int(enemy.skill) in [3, 13] and (not lasers.is_empty() or pending_skill in [3, 13]):
					enemy.fire = age + .26
				else:
					var base_cd := 2.45 if enemy.get("finale_ace", false) else (2.9 if enemy.elite else 3.8)
					enemy.fire = age + base_cd * fire_scale
					var bullets_before := hostile.live.size()
					var lasers_before := lasers.size()
					enemy_attack(enemy)
					if cards != null and (hostile.live.size() > bullets_before or lasers.size() > lasers_before):
						cards.enemy_fired(self, enemy)

static func swept_hull(relative_from: Vector2, relative_to: Vector2, reach: float, squash: float) -> bool:
	if absf(relative_to.x) > reach + absf(relative_to.x - relative_from.x) or \
			absf(relative_to.y) > reach / squash + absf(relative_to.y - relative_from.y):
		return false
	var a := relative_from * Vector2(1.0, squash)
	var p := relative_to * Vector2(1.0, squash)
	var segment := p - a
	var length_sq := segment.length_squared()
	var closest := p if length_sq <= .0001 else a + segment * clampf(-a.dot(segment) / length_sq, 0, 1)
	return closest.length_squared() < reach * reach

func step_contact(before: Vector2, boss_before: Vector2, boss_present: bool) -> void:
	if not player_controllable():
		return
	var was_hit := collision_serial
	for enemy in enemies.live:
		var p: Vector2 = enemy.p
		if not enemy.armed or enemy.hp <= 0 or not FIELD.has_point(p):
			enemy.touching = false
			continue
		var reach := float(enemy.radius) * .54 + 6.0
		var delta := player - p
		var overlaps := Vector2(delta.x, delta.y * 1.26).length_squared() < reach * reach
		var held_contact: bool = enemy.touching
		enemy.touching = overlaps
		if held_contact or invincible > 0.0 or collision_serial != was_hit:
			continue
		if swept_hull(before - Vector2(enemy.prev), delta, reach, 1.26):
			hit_contact(p, "contact")
	if phase == "boss" and boss_vulnerable and boss_hp > 0.0:
		var reach := boss_radius() * .72
		var offset := Vector2(0.0, 9.0)
		var delta := player - boss_position - offset
		var overlaps := Vector2(delta.x, delta.y * 1.46).length_squared() < reach * reach
		if not boss_contact and invincible <= 0.0 and collision_serial == was_hit and \
				swept_hull(before - (boss_before if boss_present else boss_position) - offset, delta, reach, 1.46):
			hit_contact(boss_position + offset, "boss")
		boss_contact = overlaps
	else:
		boss_contact = false

func hit_contact(point: Vector2, cause: String) -> void:
	var previous := collision_serial
	var lives_before := lives
	damage_player(cause)
	if collision_serial != previous:
		contact_hits += 1
		effect("contact", player.lerp(point, .40), .32, 37, Color("ffe2b0"))
		if lives < lives_before and phase != "crash":
			tell("机体相撞 · 残机 ×%d · 火力重置 Lv1" % lives)

func enemy_attack(enemy: Dictionary) -> void:
	var origin: Vector2 = enemy.p + Vector2(0, 12)
	var skill: int = enemy.skill
	var direction := origin.angle_to_point(player)
	match skill:
		0:
			fan(origin, direction, 3 if enemy.elite else 2, .15, 146, 0)
		1:
			shot(hostile, origin, Vector2.from_angle(direction) * 148, 0)
			shot(hostile, origin, Vector2.from_angle(direction - .34) * 132, 1)
			shot(hostile, origin, Vector2.from_angle(direction + .34) * 132, 1)
		2:
			fan(origin, direction, 2, .12, 162, 0)
		3:
			laser(clampf(player.x, 36, 364), 12.0 if not enemy.elite else 15.0, .92, origin.y)
		4:
			fan(origin, direction, 2, .07, 172, 0)
		5:
			fan(origin, direction, 4 if enemy.elite else 3, TAU / 5.0, 126, 1)
		6:
			fan(origin, direction, 4 if enemy.elite else 3, .17, 138, 0)
		7:
			for side in [-1.0, 1.0]:
				shot(hostile, origin, Vector2.from_angle(direction + side * .30) * 158, 1)
		8:
			for angle in [-.36, 0.0, .36]:
				shot(hostile, origin, Vector2.from_angle(direction + angle) * 150, 2, 0, 1.15)
		9:
			fan(origin, direction, 2, .10, 168, 1)
		10:
			fan(origin, origin.angle_to_point(player) + enemy.age, 8, TAU / 8.0, 118, 1)
		11:
			fan(origin, direction, 3, .21, 156, 0)
		12:
			fan(origin, enemy.age * 2.4, 3, TAU / 3.0, 132, 0)
		13:
			laser(clampf(player.x - 40, 36, 364), 13.0, .92, origin.y)
			laser(clampf(player.x + 40, 36, 364), 13.0, 1.04, origin.y)
		14:
			fan(origin, direction, 10 if enemy.elite else 6, TAU / 10.0, 120, 1)
		_:
			fan(origin, direction, 2, .3, 140, 0)

func change_phase(next: String) -> void:
	phase = next
	if cards != null and next != "waves":
		cards.cancel_event()
		cards.offer.clear()
		cards.requested = -1
	phase_time = 0.0

func boss_at(t: float) -> Vector2:
	var pace: float = [.55, .64, .74, .84, .68][int(config.boss)] * [1.0, 1.18, 1.4][boss_phase - 1]
	var amplitude: float = [86.0, 104.0, 118.0, 96.0, 128.0][int(config.boss)]
	var lift: float = [10.0, 10.0, 18.0][boss_phase - 1]
	return Vector2(clampf(200 + sin(t * pace) * amplitude, 66, 334), BOSS_HOME.y + sin(t * 1.33) * lift)

func telegraph_origin() -> Vector2:
	return boss_at(phase_time + maxf(warning, 0)) + Vector2(0, 20)

func warning_lanes(skill := -1, x := -1.0) -> Array:
	if skill == -1:
		skill = pending_skill
	if x < 0:
		x = warning_x
	var rows := []
	if skill == 3:
		rows.append({"x": x, "width": 26.0, "warmup": .12, "drift": 26.0 if boss_phase >= 2 else 0.0})
		if boss_phase >= 3:
			rows.append({"x": clampf(x + (86 if x < 200 else -86), 40, 360), "width": 22.0, "warmup": .2, "drift": -18.0})
	elif skill == 13:
		rows.append({"x": clampf(x - 50, 37, 363), "width": 19.0, "warmup": .02, "drift": 0.0})
		rows.append({"x": clampf(x + 50, 37, 363), "width": 19.0, "warmup": .16, "drift": 0.0})
	return rows

func fan_sources(skill: int, p: Vector2, direction: float) -> Array:
	if skill == 0:
		return [[p, direction, 9, .14]]
	return [[p + Vector2(-36, 0), direction - .16, 6, .11], [p + Vector2(36, 0), direction + .16, 6, .11]]

func step_boss(dt: float) -> void:
	if phase == "entry":
		boss_position.y = lerpf(FIELD.position.y - 130.0, BOSS_HOME.y, smoothstep(.32, 1.58, phase_time))
		boss_position.x = BOSS_HOME.x
		if phase_time >= Tuning.BOSS_ENTRY:
			boss_hp = boss_max
			boss_phase = 1
			boss_phase_age = 0.0
			boss_vulnerable = true
			boss_index = 0
			boss_delay = 1.0
			boss_supply_cd = Tuning.BOSS_SUPPLY_INTERVAL
			boss_turret_cd = Tuning.BOSS_TURRET_INTERVAL[0]
			change_phase("boss")
			sounds.append("boss_ready")
		return
	if phase != "boss":
		return
	boss_phase_age += dt
	boss_seconds += dt
	boss_lock = maxf(0, boss_lock - dt)
	boss_flash = maxf(0, boss_flash - dt)
	boss_shield = maxf(0, boss_shield - dt)
	boss_position = boss_at(phase_time)
	if boss_lock > 0:
		return
	if burst_count > 0:
		burst -= dt
		if burst <= 0:
			emit_burst()
		return
	if pending_skill >= 0:
		warning -= dt
		if warning <= 0:
			pattern(boss_position + Vector2(0, 20), pending_skill, aim, warning_x, true)
			if pending_skill in [3, 13]:
				boss_delay = maxf(boss_delay, 2.22)
			pending_skill = -1
		return
	boss_delay -= dt
	if boss_delay > 0:
		return
	var skills: Array = config.skills
	var first := mini(skills.size() - 1, (boss_phase - 1) * 2)
	var count := skills.size() - first
	if boss_phase <= Tuning.boss_thresholds(bool(config.major)).size():
		count = mini(count, 2)
	var next_skill := int(skills[first + boss_index % count])
	if (next_skill == 5 and not lasers.is_empty()) or (next_skill in [3, 13] and not enemies.live.is_empty()):
		return
	pending_skill = next_skill
	boss_index += 1
	warning = .86 if pending_skill in [3, 13] else .66
	warning_x = clampf(player.x, 44, 356)
	aim = (boss_position + Vector2(0, 20)).angle_to_point(player)
	boss_delay = maxf(.72, Tuning.BOSS_CADENCE[boss_phase - 1] - .03 * float(mini(20, int(config.number))))
	sounds.append("tell")

func laser(x: float, width: float, warmup: float, top: float, drift: float = 0.0) -> void:
	if lasers.size() < 8:
		lasers.append({"x": x, "width": width, "age": 0.0, "warmup": warmup, "top": top, "drift": drift})

func shot(pool: Pool, p: Vector2, v: Vector2, type: int, damage: float = 0, split: float = 0,
		source: String = "", target_id := -1) -> void:
	if pool.spare.is_empty():
		pool.missed += 1
		return
	var slot := pool.add()
	if pool == friendly:
		slot.source = source if not source.is_empty() else ("missile" if type == 1 else ("wing" if type == 2 else weapon))
	slot.merge({"p": p, "v": v, "type": type, "damage": damage, "age": 0.0, "split": split,
		"retarget": 0.0, "aim": v.angle(), "hist": [], "mark": 0.0, "target": target_id,
		"lock": Vector2.INF, "grazed": false, "splash": 0.0, "bounces_left": 0, "bounced": false})
	if pool == friendly:
		if type == Cards.SHOT_LEAF:
			slot.merge({"origin": p, "side": signf(v.x), "returning": false, "visited": []})
		elif type == Cards.SHOT_BANK:
			slot.bounced = false
		elif type == SHOT_BLADE:
			slot.merge({"origin": p, "side": signf(v.x) if absf(v.x) > 0.1 else 1.0,
				"arc_w": clampf(absf(v.x), 36.0, 128.0), "arc_h": clampf(absf(v.y), 340.0, 440.0),
				"returning": false, "visited": [], "spin": 0.0})
		elif type == SHOT_PRISM:
			slot.bounces_left = int(split)
		elif type == SHOT_LANCE:
			slot.visited = []

func fan(p: Vector2, direction: float, count: int, spacing: float, speed: float, type: int) -> void:
	for index in range(count):
		var angle := direction + (float(index) - float(count - 1) * .5) * spacing
		shot(hostile, p, Vector2.from_angle(angle) * speed, type)

func pattern(p: Vector2, skill: int, direction: float, target_x: float, boss: bool) -> void:
	match skill:
		0:
			if boss:
				burst_skill = 0
				burst_count = 4
				emit_burst()
			else:
				fan(p, direction, 3, .17, 168, 0)
		1, 14:
			var petals := 22 if skill == 1 else 26
			fan(p, direction, petals, TAU / petals, 156, 1)
			fan(p, direction + TAU / (petals * 2.0), petals, TAU / petals, 122, 0)
			if boss:
				var inner := 16 if skill == 1 else 20
				fan(p, direction + .14, inner, TAU / inner, 94, 1)
		2, 9, 10, 12:
			if boss:
				burst_skill = skill
				burst_count = 9 if skill in [2, 10] else (5 if skill == 9 else 6)
				emit_burst()
			else:
				fan(p, direction, 3, .13, 200, 0)
		3, 13:
			for lane in warning_lanes(skill, target_x):
				laser(lane.x, lane.width, lane.warmup, p.y, lane.drift)
		4:
			var angles := [-.52, -.20, .20, .52] if boss else [0.0]
			for angle in angles:
				shot(hostile, p, Vector2.from_angle(direction + angle) * 138, 3)
			if boss:
				fan(p, direction, 7, .16, 168, 0)
		5:
			spawn_enemy(1, .16, .6, boss_index)
			spawn_enemy(2, .84, -.6, boss_index + 1)
			if boss_phase >= 2:
				spawn_enemy(4, .34, .3, boss_index + 2)
				spawn_enemy(4, .66, -.3, boss_index + 3)
		6:
			var pod_angles := [-.58, -.29, 0.0, .29, .58] if boss else [-.25, .25]
			for angle in pod_angles:
				shot(hostile, p, Vector2.from_angle(direction + angle) * 158, 2, 0, 1.02)
			if boss:
				fan(p, direction, 7, .16, 174, 0)
		7:
			for fan_data in fan_sources(skill, p, direction):
				fan(fan_data[0], fan_data[1], fan_data[2] if boss else 2, fan_data[3], 188, 1)
				if boss:
					fan(fan_data[0], fan_data[1] + .06, 5, .13, 142, 0)
		8, 11:
			var lanes := 10 if boss else 4
			var step_x := 36.0 if boss else 46.0
			var origin_x := 38.0 if boss else 131.0
			var gap := int(clampf((target_x - origin_x) / step_x, 1, lanes - 2))
			for lane in range(lanes):
				if absi(lane - gap) <= 1:
					continue
				var split_seed: bool = boss and int(config.boss) == 2 and skill == 8 and lane in [0, lanes - 1]
				var vx := 24.0 * sin(lane * 1.7) if skill == 11 else 0.0
				shot(hostile, Vector2(origin_x + lane * step_x, p.y), Vector2(vx, 178),
					2 if split_seed else 1, 0, 1.04 if split_seed else 0)
				if boss:
					shot(hostile, Vector2(origin_x + lane * step_x + 12.0, p.y - 10.0), Vector2(-vx * .6, 138), 0)
		_:
			fan(p, direction, 7, .16, 166, 0)

func emit_burst() -> void:
	var origin := boss_position + Vector2(0, 18)
	var live_aim := origin.angle_to_point(player) if respawn_state.is_empty() else aim
	match burst_skill:
		0:
			var even := burst_count % 2 == 0
			# 经典错位菱形弹幕幕墙：波速递减（174→167→160→153）绝不互相追尾封死，高密度压迫且缝隙清晰可穿。
			var sway := (float(burst_count) - 2.5) * .045
			var spd := 146.0 + float(burst_count) * 7.0
			fan(origin, aim + sway, 11 if even else 10, .15, spd, 0 if even else 1)
			for side in [-1.0, 1.0]:
				var wing_p := origin + Vector2(side * 44.0, -4.0)
				fan(wing_p, aim + side * .54, 2, .20, spd - 14.0, 1)
			burst = .21
		9:
			# 经典雷电连续引弹扇：均匀弹速便于横移微操切返，同时两侧护航弹压迫走位。
			var wide := burst_count % 2 == 1
			fan(origin, live_aim, 5 if wide else 4, .165, 174, 0 if wide else 1)
			for side in [-1.0, 1.0]:
				shot(hostile, origin + Vector2(side * 38.0, -4.0),
					Vector2.from_angle(live_aim + side * .36) * 158, 1)
			burst = .22
		2, 10:
			var spin := float(burst_count) * .26 * (1.0 if burst_skill == 2 else -1.0)
			fan(origin, spin, 8, TAU / 8.0, 158, 1)
			if burst_count in [9, 5, 1]:
				fan(origin, spin + TAU / 16.0, 8, TAU / 8.0, 126, 0)
			burst = .15
		12:
			var sweep := aim + (.22 if burst_count % 2 == 1 else -.22)
			fan(origin, sweep, 7, .145, 168, 1 if burst_count % 2 == 1 else 0)
			burst = .18
		_:
			fan(origin, live_aim, 5, .16, 160, 1)
			burst = .18
	burst_count -= 1

# 首领双翼副炮持续压制火力：填补大招间隙，让首领战全程保持明显弹幕压迫感。
func step_boss_turrets(dt: float) -> void:
	if phase != "boss" or not boss_vulnerable or boss_hp <= 0.0 or boss_lock > 0.0:
		return
	boss_turret_cd -= dt
	if boss_turret_cd > 0.0:
		return
	if burst_count > 0 or not lasers.is_empty() or hostile.live.size() > HOSTILE_CAP - 48:
		boss_turret_cd = .38
		return
	boss_turret_cd = Tuning.BOSS_TURRET_INTERVAL[clampi(boss_phase - 1, 0, 2)]
	var count := 2 if boss_phase == 1 else 3
	var spread := .18 if boss_phase == 1 else .16
	var speed := 150.0 + float(boss_phase - 1) * 14.0
	for side in [-1.0, 1.0]:
		var mount := boss_position + Vector2(side * 42.0, 14.0)
		var dir := mount.angle_to_point(player) if respawn_state.is_empty() else PI * .5
		fan(mount, dir, count, spread, speed, 0 if boss_phase == 1 else 1)

# 首领战定时补给机：避免残机重置 Lv1 后陷入刮痧，每 26 秒派出 1 架金环补给艇。
func step_boss_supply(dt: float) -> void:
	if phase != "boss" or not boss_vulnerable or boss_hp <= 0.0:
		return
	boss_supply_cd -= dt
	if boss_supply_cd > 0.0:
		return
	if pending_skill in [3, 13] or not lasers.is_empty():
		boss_supply_cd = 2.0
		return
	for enemy in enemies.live:
		if bool(enemy.get("carrier", false)):
			boss_supply_cd = 6.0
			return
	boss_supply_cd = Tuning.BOSS_SUPPLY_INTERVAL
	boss_supply_serial += 1
	var dir := 1.0 if boss_supply_serial % 2 == 1 else -1.0
	var alt: String = PRIMARY_WEAPONS[posmod(PRIMARY_WEAPONS.find(weapon) + boss_supply_serial, PRIMARY_WEAPONS.size())]
	spawn_carrier({
		"dir": dir, "y": 244.0,
		"drop": weapon if power < Tuning.POWER_MAX else alt,
		"bonus": "shield" if shield == 0 else "medal",
	})

# 经典雷电物理掉落：取消空中自动发补给（全部来自击落敌机/运输艇/首领破甲），无自动吸附。
func step_drops(dt: float) -> void:
	var left_wall := FIELD.position.x + 18.0
	var right_wall := FIELD.end.x - 18.0
	var floor_wall := FIELD.end.y - 20.0
	for index in range(drops.size() - 1, -1, -1):
		var item := drops[index]
		item.age += dt
		var v: Vector2 = item.get("v", Vector2(0.0, Tuning.DROP_FALL))
		if item.kind == "medal":
			v.x = move_toward(v.x, 0.0, 42.0 * dt)
			v.y = move_toward(v.y, Tuning.MEDAL_FALL, 60.0 * dt)
			item.p += v * dt
			item.p.x = clampf(item.p.x, left_wall, right_wall)
			item.v = v
			if item.p.y > FIELD.end.y + 22.0:
				drops.remove_at(index)
				medal_chain = 0
				continue
		else:
			if v.y < Tuning.DROP_FALL:
				v.y = minf(v.y + Tuning.DROP_GRAVITY * dt, Tuning.DROP_FALL)
			item.p += v * dt
			if item.p.y < FIELD.position.y + 18.0:
				item.p.y = FIELD.position.y + 18.0
				v.y = maxf(v.y, 12.0)
			if item.p.x <= left_wall:
				item.p.x = left_wall
				v.x = absf(v.x)
			elif item.p.x >= right_wall:
				item.p.x = right_wall
				v.x = -absf(v.x)
			if item.p.y >= floor_wall and int(item.get("bounces", 0)) < 1:
				item.p.y = floor_wall
				v.y = Tuning.DROP_BOUNCE_VY
				item.bounces = int(item.get("bounces", 0)) + 1
			item.v = v
			if item.p.y > FIELD.end.y + 26.0:
				drops.remove_at(index)
				continue
		if not respawn_state.is_empty() or item.p.distance_squared_to(player) > Tuning.DROP_PICKUP_SQ:
			continue
		collect(item)
		drops.remove_at(index)
		effect("ring", player, .38, 72, Color("ffe79e") if item.kind == "medal" else Color("bff5ae"))
		if item.kind != "medal":
			sounds.append("pickup")

func spawn_drop(kind: String, at: Vector2, velocity: Vector2) -> void:
	if drops.size() >= 10:
		return
	var clamped := Vector2(clampf(at.x, FIELD.position.x + 20.0, FIELD.end.x - 20.0),
		clampf(at.y, FIELD.position.y + 18.0, FIELD.end.y - 30.0))
	drops.append({"p": clamped, "v": velocity, "age": 0.0, "kind": kind, "born": clock, "bounces": 0})

func collect(item: Dictionary) -> void:
	if cards != null:
		cards.collected += 1
	var kind := str(item.kind)
	if kind == "power":
		kind = weapon
	elif kind == "chain":
		kind = "plasma"
	if kind in PRIMARY_WEAPONS:
		if kind == weapon:
			if power < Tuning.POWER_MAX:
				power += 1
				tell("%s 强化 · Lv%d" % [Progress.weapon_label(weapon), power])
				sounds.append("upgrade")
			else:
				overdrive = Tuning.OVERDRIVE_TIME
				overdrive_count += 1
				score += Tuning.OVERDRIVE_SCORE
				economy_credit += Tuning.OVERDRIVE_CREDIT
				energy = mini(100, energy + Tuning.OVERDRIVE_ENERGY)
				tell("%s 满级过载！" % Progress.weapon_label(weapon))
				sounds.append("ready")
		else:
			# 经典《雷电》：保留当前等级，仅切换武器系，原武器立即消失。
			weapon = kind
			weapon_switches += 1
			sync_weapons()
			tell("切换 %s · Lv%d" % [Progress.weapon_label(weapon), power])
			sounds.append("upgrade")
		return
	match kind:
		"wing":
			if wing_count < 2:
				wing_count += 1
				sync_weapons()
				tell("护航僚机 ×%d" % wing_count)
				sounds.append("upgrade")
			else:
				score += 250
				energy = mini(100, energy + 25)
				tell("僚机满编 · 脉冲充能")
		"shield":
			if shield < Tuning.SHIELD_MAX:
				shield += 1
				tell("能量护盾 ×%d" % shield)
				sounds.append("upgrade")
			else:
				score += 250
				energy = mini(100, energy + 25)
				tell("护盾已满 · 脉冲充能")
		"life", "repair":
			if lives < Tuning.LIVES_MAX:
				lives += 1
				hull = lives
				tell("获得 1UP · 残机 ×%d" % lives)
				sounds.append("one_up")
			else:
				score += 1000
				energy = 100
				tell("残机已满 · 奖励 +1000 分")
				sounds.append("ready")
		"super":
			energy = 100
			tell("丰收脉冲就绪")
			sounds.append("ready")
		"medal":
			medals_collected += 1
			medal_chain = mini(Tuning.MEDAL_SCORES.size(), medal_chain + 1)
			medal_peak = maxi(medal_peak, medal_chain)
			var bonus: int = Tuning.MEDAL_SCORES[medal_chain - 1]
			score += bonus
			economy_credit += 8
			energy = mini(100, energy + Tuning.MEDAL_ENERGY)
			chain_left = maxf(chain_left, Tuning.COMBO_HOLD * 0.7)
			tell("黄金勋章 ×%d · +%d" % [medal_chain, bonus])
			sounds.append("medal")

func step_guns(dt: float) -> void:
	var rate := Tuning.OVERDRIVE_RATE if overdrive > 0.0 else 1.0
	if cards != null and "cadence" in cards.picks:
		rate *= .94
	var tier := clampi(power, 1, Tuning.POWER_MAX) - 1
	beam_on = weapon == "laser" and phase in ["waves", "finale", "entry", "boss"]
	if not beam_on:
		laser_rails.clear()
	else:
		update_laser_rails(tier)
	cannon -= dt
	if cannon <= 0.0:
		match weapon:
			"spread":
				cannon += Tuning.SPREAD_INTERVAL[tier] * rate
				fire_spread(tier)
			"laser":
				cannon += Tuning.LASER_TICK * rate
				fire_laser_weapon(tier)
			"plasma":
				cannon += Tuning.PLASMA_TICK * rate
				fire_plasma_weapon(tier)
			"missile":
				cannon += Tuning.MISSILE_INTERVAL_TIER[tier] * rate
				fire_missile_weapon(tier)
			"blade":
				cannon += Tuning.BLADE_INTERVAL[tier] * rate
				fire_blade_weapon(tier)
			"prism":
				cannon += Tuning.PRISM_INTERVAL[tier] * rate
				fire_prism_weapon(tier)
		if phase in ["death", "exit_fly"]:
			return
	if cards != null:
		cards.fire(self, dt)
		if phase in ["death", "exit_fly"]:
			return
	if wing_count > 0:
		wing_cd -= dt
		if wing_cd <= 0.0:
			wing_cd += Tuning.WING_INTERVAL * rate
			var offsets: Array = [-30.0] if wing_count == 1 else [-34.0, 34.0]
			for ox in offsets:
				shot(friendly, player + Vector2(float(ox), 8.0), Vector2(0.0, -Tuning.WING_SPEED), 2,
					Tuning.WING_DAMAGE, 0.0, "wing")

func fire_spread(tier: int) -> void:
	var speed: float = Tuning.CANNON_SPEED * (1.12 if cards != null and "precision" in cards.picks else 1.0)
	for gun in Tuning.SPREAD_VOLLEYS[tier]:
		shot(friendly, player + Vector2(float(gun[0]), -16.0), Vector2.UP.rotated(float(gun[1])) * speed,
			0, Tuning.SPREAD_DAMAGE[tier], 0.0, "spread")
	if cards != null:
		cards.on_volley(self)
	effect("muzzle", player + Vector2(0, -21), .07, Tuning.MUZZLE_SIZE[tier],
		Color("ffc49a") if overdrive <= 0.0 else Color("fff0a8"))
	sounds.append("shot" if tier < 3 else "shot_heavy")

func update_laser_rails(tier: int) -> void:
	laser_rails.clear()
	for spec in Tuning.LASER_RAILS[tier]:
		var rx := clampf(player.x + float(spec[0]), FIELD.position.x + 4.0, FIELD.end.x - 4.0)
		laser_rails.append({
			"x": rx, "width": float(spec[1]), "damage": float(spec[2]),
			"core": is_zero_approx(float(spec[0])), "top": FIELD.position.y,
		})

func fire_laser_weapon(tier: int) -> void:
	update_laser_rails(tier)
	var any := false
	for rail in laser_rails:
		var rx: float = rail.x
		var half: float = float(rail.width) * .5
		var dmg: float = float(rail.damage)
		for index in range(enemies.live.size() - 1, -1, -1):
			var enemy := enemies.live[index]
			if not enemy.armed:
				continue
			if enemy.p.y > player.y or absf(enemy.p.x - rx) > half + float(enemy.radius) * .55:
				continue
			spark(Vector2(rx, enemy.p.y + float(enemy.radius) * .4))
			hit_enemy(index, dmg, "laser")
			any = true
			if phase in ["death", "exit_fly"]:
				return
		if phase == "boss" and boss_vulnerable and boss_position.y < player.y \
				and absf(boss_position.x - rx) < half + boss_radius() * .55:
			spark(Vector2(rx, boss_position.y + 18.0))
			hit_boss(dmg, "laser")
			any = true
			if phase in ["death", "exit_fly"]:
				return
	if any:
		sounds.append("laser")

func fire_plasma_weapon(tier: int) -> void:
	var count: int = Tuning.PLASMA_BEAMS[tier]
	var dmg: float = Tuning.PLASMA_DAMAGE[tier]
	var jumps: int = Tuning.PLASMA_JUMPS[tier]
	var candidates := []
	for i in range(enemies.live.size()):
		var enemy := enemies.live[i]
		if not valid_enemy(enemy):
			continue
		var d := player.distance_squared_to(enemy.p)
		if d <= Tuning.PLASMA_RANGE * Tuning.PLASMA_RANGE:
			candidates.append([d - (140000.0 if enemy.elite else 0.0), enemy.serial])
	candidates.sort_custom(func(a, b): return a[0] < b[0])
	var locked_serials: Array = []
	var fired := false
	var boss_locks := 0
	for slot_idx in range(count):
		var origin := player + Vector2((float(slot_idx) - float(count - 1) * .5) * 9.0, -14.0)
		var target_serial := -1
		if slot_idx < candidates.size():
			target_serial = int(candidates[slot_idx][1])
		elif not candidates.is_empty():
			target_serial = int(candidates[slot_idx % candidates.size()][1])
		if target_serial >= 0:
			var idx := find_enemy_serial(target_serial)
			if idx >= 0:
				var target := enemies.live[idx]
				var hit_pos: Vector2 = target.p
				var repeat_scale := 0.72 if target_serial in locked_serials else 1.0
				locked_serials.append(target_serial)
				add_plasma_arc(origin, hit_pos, 3.6 + float(tier) * 0.4)
				hit_enemy(idx, dmg * repeat_scale, "plasma")
				fired = true
				if phase in ["death", "exit_fly"]:
					return
				if jumps > 0 and repeat_scale == 1.0:
					var jump_from := hit_pos
					var visited := [target_serial]
					for _j in range(jumps):
						var next_idx := nearest_unvisited(jump_from, visited, Tuning.PLASMA_JUMP_RANGE)
						if next_idx < 0:
							break
						var next_e := enemies.live[next_idx]
						visited.append(next_e.serial)
						add_plasma_arc(jump_from, next_e.p, 2.4)
						jump_from = next_e.p
						hit_enemy(next_idx, dmg * 0.58, "plasma")
						if phase in ["death", "exit_fly"]:
							return
				continue
		if phase == "boss" and boss_vulnerable and player.distance_to(boss_position) <= Tuning.PLASMA_RANGE + 70.0:
			var factor: float = Tuning.PLASMA_BOSS_FACTORS[mini(boss_locks, Tuning.PLASMA_BOSS_FACTORS.size() - 1)]
			var boss_spot := boss_position + Vector2((float(boss_locks) - float(count - 1) * .5) * 18.0, 12.0)
			boss_locks += 1
			add_plasma_arc(origin, boss_spot, 3.8 + float(tier) * 0.4)
			hit_boss(dmg * factor, "plasma")
			fired = true
			if phase in ["death", "exit_fly"]:
				return
		else:
			# 无敌机时前方释放电浆探测弧，保持经典雷电紫电光鞭手感。
			var idle_tip := Vector2(clampf(origin.x + sin(clock * 8.0 + float(slot_idx)) * 28.0,
				FIELD.position.x + 12.0, FIELD.end.x - 12.0), maxf(FIELD.position.y + 10.0, player.y - 210.0))
			add_plasma_arc(origin, idle_tip, 2.2)
	if fired:
		sounds.append("chain")

func add_plasma_arc(from: Vector2, to: Vector2, width: float) -> void:
	if plasma_arcs.size() >= 24:
		plasma_arcs.pop_front()
	plasma_arcs.append({"from": from, "to": to, "age": 0.0, "time": .16, "width": width})

func find_enemy_serial(serial: int) -> int:
	for i in range(enemies.live.size()):
		if int(enemies.live[i].serial) == serial:
			return i
	return -1

func nearest_unvisited(from: Vector2, visited: Array, max_range: float) -> int:
	var best := -1
	var best_sq := max_range * max_range
	for i in range(enemies.live.size()):
		var enemy := enemies.live[i]
		if not valid_enemy(enemy) or int(enemy.serial) in visited:
			continue
		var d := from.distance_squared_to(enemy.p)
		if d < best_sq:
			best_sq = d
			best = i
	return best

func fire_missile_weapon(tier: int) -> void:
	var count: int = Tuning.MISSILE_COUNT[tier]
	var dmg: float = Tuning.MISSILE_DAMAGE_TIER[tier]
	var splash: float = Tuning.MISSILE_SPLASH[tier]
	for i in range(count):
		var spread_f := float(i) - float(count - 1) * .5
		var offset := Vector2(spread_f * 10.0, -4.0 + absf(spread_f) * 2.0)
		var launch_v := Vector2(spread_f * 84.0, -340.0)
		shot(friendly, player + offset, launch_v, 1, dmg, 0.0, "missile")
		if not friendly.live.is_empty():
			friendly.live.back().splash = splash
	sounds.append("missile")

func fire_blade_weapon(tier: int) -> void:
	var count: int = Tuning.BLADE_COUNT[tier]
	var dmg: float = Tuning.BLADE_DAMAGE[tier]
	for i in range(count):
		var spread_f := float(i) - float(count - 1) * .5
		var side := -1.0 if spread_f < 0.0 else (1.0 if spread_f > 0.0 else (1.0 if int(clock * 10) % 2 == 0 else -1.0))
		var arc_w := 36.0 + absf(spread_f) * 30.0
		var arc_h := 385.0 + (32.0 if absf(spread_f) < 0.6 else 0.0)
		shot(friendly, player + Vector2(spread_f * 8.0, -14.0), Vector2(side * arc_w, -arc_h),
			SHOT_BLADE, dmg, 0.0, "blade")
	sounds.append("blade")

func fire_prism_weapon(tier: int) -> void:
	var angles: Array = Tuning.PRISM_ANGLES[tier]
	var dmg: float = Tuning.PRISM_DAMAGE[tier]
	var bounces: int = Tuning.PRISM_BOUNCES[tier]
	for a in angles:
		var angle := float(a)
		shot(friendly, player + Vector2(sin(angle) * 14.0, -16.0),
			Vector2.UP.rotated(angle) * Tuning.PRISM_SPEED, SHOT_PRISM, dmg, float(bounces), "prism")
	if tier >= 4:
		shot(friendly, player + Vector2(0.0, -18.0), Vector2(0.0, -960.0), SHOT_LANCE,
			Tuning.PRISM_LANCE_DAMAGE, 0.0, "prism")
	effect("muzzle", player + Vector2(0, -21), .06, 15.0 + float(tier) * 2.0, Color("c4f4ff"))
	sounds.append("prism")

func electric(from: Vector2, to: Vector2, tint := Color("c8beff")) -> void:
	var count := effects.live.size()
	effect("chain", from, .2, 15, tint)
	if effects.live.size() > count:
		effects.live.back()["end"] = to

func valid_enemy(enemy: Dictionary) -> bool:
	return enemy.armed and float(enemy.hp) > 0 and FIELD.has_point(enemy.p)

func rocket_target(p: Vector2, exclude := -1, prefer := -1) -> int:
	var target := -1
	var best := INF
	for i in enemies.live.size():
		var enemy := enemies.live[i]
		if not valid_enemy(enemy) or enemy.serial == exclude:
			continue
		if prefer >= 0 and enemy.serial == prefer:
			return i
		var score_val := p.distance_squared_to(enemy.p) - (1000000.0 if enemy.elite else 0.0)
		if score_val < best:
			target = i
			best = score_val
	return target

func nearest(p: Vector2, excluded: Array = []) -> int:
	var target := -1
	var distance := INF
	for index in range(enemies.live.size()):
		var enemy := enemies.live[index]
		if not enemy.armed or enemy in excluded:
			continue
		var candidate := p.distance_squared_to(enemy.p)
		if candidate < distance:
			distance = candidate
			target = index
	return target

func boss_radius() -> float:
	return [48.0, 60.0, 66.0, 56.0, 76.0][int(config.boss)]

func step_blade(bullet: Dictionary, dt: float) -> bool:
	var t := minf(1.0, float(bullet.age) / Tuning.BLADE_TURN_TIME)
	if t >= 1.0:
		return true
	var arc_height := sin(PI * t)
	var origin: Vector2 = bullet.origin
	var p := Vector2(
		clampf(origin.x + float(bullet.side) * float(bullet.arc_w) * arc_height * arc_height,
			FIELD.position.x + 6.0, FIELD.end.x - 6.0),
		origin.y - float(bullet.arc_h) * arc_height)
	bullet.v = (p - Vector2(bullet.p)) / dt
	bullet.p = p
	bullet.spin = float(bullet.spin) + dt * 18.0
	if t >= .5 and not bullet.returning:
		bullet.returning = true
		bullet.visited.clear()
	if not FIELD.has_point(p) or bullet.visited.size() >= 5:
		return false
	if phase == "boss" and boss_vulnerable and -1 not in bullet.visited and \
			Vector2(p.x - boss_position.x, (p.y - boss_position.y) * 1.5).length_squared() < boss_radius() * boss_radius():
		bullet.visited.append(-1)
		spark(p)
		hit_boss(float(bullet.damage), "blade")
		return false
	for i in range(enemies.live.size() - 1, -1, -1):
		var e := enemies.live[i]
		if not valid_enemy(e) or e.serial in bullet.visited:
			continue
		if p.distance_squared_to(e.p) >= float(e.radius_sq) + 220.0:
			continue
		bullet.visited.append(e.serial)
		spark(p)
		hit_enemy(i, float(bullet.damage), "blade")
		if phase in ["death", "exit_fly"] or bullet.visited.size() >= 5:
			break
	return false

func step_leaf(bullet: Dictionary, dt: float) -> bool:
	var t := minf(1.0, float(bullet.age) / Cards.LEAF_TURN_TIME)
	if t >= 1.0:
		return true
	var arc_height := sin(PI * t)
	var origin: Vector2 = bullet.origin
	var p := Vector2(clampf(origin.x + float(bullet.side) * 103.0 * arc_height * arc_height, FIELD.position.x + 4.0, FIELD.end.x - 4.0),
		origin.y - 211.0 * arc_height)
	bullet.v = (p - Vector2(bullet.p)) / dt
	bullet.p = p
	if t >= .5 and not bullet.returning:
		bullet.returning = true
		bullet.visited.clear()
	if not FIELD.has_point(p) or bullet.visited.size() >= 4:
		return false
	if phase == "boss" and boss_vulnerable and -1 not in bullet.visited and \
			Vector2(p.x - boss_position.x, (p.y - boss_position.y) * 1.5).length_squared() < boss_radius() * boss_radius():
		bullet.visited.append(-1)
		spark(p)
		hit_boss(float(bullet.damage), "leaf")
		return false
	for i in range(enemies.live.size() - 1, -1, -1):
		var e := enemies.live[i]
		if not valid_enemy(e) or e.serial in bullet.visited:
			continue
		if p.distance_squared_to(e.p) >= float(e.radius_sq):
			continue
		bullet.visited.append(e.serial)
		spark(p)
		hit_enemy(i, float(bullet.damage), "leaf")
		if bullet.visited.size() >= 4:
			break
	return false

func missile_splash(at: Vector2, radius: float, splash_damage: float, exclude_serial := -1) -> void:
	effect("pod_burst", at, .26, radius, Color("ffb56e"))
	for i in range(enemies.live.size() - 1, -1, -1):
		var e := enemies.live[i]
		if not valid_enemy(e) or int(e.serial) == exclude_serial:
			continue
		if at.distance_squared_to(e.p) <= radius * radius:
			hit_enemy(i, splash_damage, "missile")
			if phase in ["death", "exit_fly"]:
				return

func pod_burst(p: Vector2, power_hit: float) -> void:
	var radius := 52.0 if power_hit > 20.0 else 39.0
	effect("pod_burst", p, .31, radius, Color("f7b46e"))
	sounds.append("hit_heavy")
	var targets := []
	for e in enemies.live:
		if not valid_enemy(e):
			continue
		var d := p.distance_squared_to(e.p)
		if d <= radius * radius:
			targets.append([d, e.serial])
	targets.sort_custom(func(a, b): return a[0] < b[0])
	for row in targets.slice(0, 5):
		for i in enemies.live.size():
			if enemies.live[i].serial != row[1]:
				continue
			hit_enemy(i, power_hit * (1.0 - .43 * sqrt(float(row[0])) / radius), "pod")
			break
	if phase == "boss" and boss_vulnerable and p.distance_to(boss_position) <= radius + boss_radius() * .5:
		hit_boss(power_hit * .72, "pod")

func pod_struck(p: Vector2) -> bool:
	if phase == "boss" and boss_vulnerable and \
			Vector2(p.x - boss_position.x, (p.y - boss_position.y) * 1.5).length_squared() < boss_radius() * boss_radius():
		return true
	for e in enemies.live:
		if valid_enemy(e) and p.distance_squared_to(e.p) < float(e.radius_sq):
			return true
	return false

func step_shots(dt: float) -> void:
	var min_enemy_y := -INF
	var max_enemy_y := INF
	if friendly.live.size() >= 12 and enemies.live.size() >= 4:
		min_enemy_y = INF
		max_enemy_y = -INF
		for unit in enemies.live:
			if not unit.armed:
				continue
			var center_y: float = unit.p.y
			var reach: float = unit.radius + 8.0
			min_enemy_y = minf(min_enemy_y, center_y - reach)
			max_enemy_y = maxf(max_enemy_y, center_y + reach)
	for index in range(friendly.live.size() - 1, -1, -1):
		var bullet := friendly.live[index]
		bullet.age += dt
		if bullet.type == SHOT_BLADE:
			var ended_blade := step_blade(bullet, dt)
			if phase in ["death", "exit_fly"]:
				return
			if ended_blade:
				friendly.remove(index)
			continue
		if bullet.type == Cards.SHOT_LEAF:
			var ended := step_leaf(bullet, dt)
			if phase in ["death", "exit_fly"]:
				return
			if ended:
				friendly.remove(index)
			continue
		if bullet.type == 1:
			bullet.retarget -= dt
			if bullet.retarget <= 0:
				var target := rocket_target(bullet.p, -1, bullet.target) if bullet.source == "rocket" else nearest(bullet.p)
				if bullet.source == "rocket" and target >= 0:
					bullet.target = enemies.live[target].serial
				var destination: Vector2 = enemies.live[target].p if target >= 0 else (
					boss_position if phase == "boss" and boss_vulnerable else bullet.p + Vector2.UP * 160)
				bullet.aim = bullet.p.angle_to_point(destination)
				bullet.retarget = .07
			bullet.v = Vector2.from_angle(rotate_toward(bullet.v.angle(), bullet.aim, 6.2 * dt)) * Tuning.MISSILE_SPEED
			bullet.mark -= dt
			if bullet.mark <= 0:
				bullet.mark = .035
				(bullet.hist as Array).push_front(bullet.p)
				if bullet.hist.size() > 5:
					bullet.hist.pop_back()
		bullet.p += bullet.v * dt
		if bullet.type == SHOT_PRISM and int(bullet.bounces_left) > 0:
			var limit_l := FIELD.position.x + 6.0
			var limit_r := FIELD.end.x - 6.0
			if bullet.v.x < 0.0 and bullet.p.x <= limit_l:
				bullet.p.x = limit_l * 2.0 - bullet.p.x
				bullet.v.x = -bullet.v.x
				bullet.bounces_left = int(bullet.bounces_left) - 1
				bullet.bounced = true
				bullet.damage *= 1.25
				if FIELD.has_point(Vector2(limit_l, bullet.p.y)):
					spark(Vector2(limit_l, bullet.p.y))
			elif bullet.v.x > 0.0 and bullet.p.x >= limit_r:
				bullet.p.x = limit_r * 2.0 - bullet.p.x
				bullet.v.x = -bullet.v.x
				bullet.bounces_left = int(bullet.bounces_left) - 1
				bullet.bounced = true
				bullet.damage *= 1.25
				if FIELD.has_point(Vector2(limit_r, bullet.p.y)):
					spark(Vector2(limit_r, bullet.p.y))
		elif bullet.type == Cards.SHOT_BANK and not bullet.bounced:
			var limit := FIELD.position.x + 6.0 if bullet.v.x < 0 else FIELD.end.x - 6.0
			if (bullet.v.x < 0 and bullet.p.x <= limit) or (bullet.v.x > 0 and bullet.p.x >= limit):
				bullet.p.x = limit * 2.0 - bullet.p.x
				bullet.v.x = -bullet.v.x
				bullet.bounced = true
				bullet.damage *= 1.25
				if FIELD.has_point(Vector2(limit, bullet.p.y)):
					spark(Vector2(limit, bullet.p.y))
		if not FIELD.grow(30).has_point(bullet.p) or bullet.age > 4.5:
			friendly.remove(index)
			continue
		if bullet.type == Cards.SHOT_POD:
			var p: Vector2 = bullet.p
			if pod_struck(p) or float(bullet.age) >= float(bullet.split):
				var strength: float = bullet.damage
				friendly.remove(index)
				if FIELD.has_point(p):
					pod_burst(p, strength)
				if phase in ["death", "exit_fly"]:
					return
			continue
		if bullet.type == SHOT_LANCE:
			var lance_p: Vector2 = bullet.p
			if phase == "boss" and boss_vulnerable and -1 not in bullet.visited \
					and Vector2(lance_p.x - boss_position.x, (lance_p.y - boss_position.y) * 1.5).length_squared() < pow(boss_radius(), 2):
				bullet.visited.append(-1)
				spark(lance_p)
				hit_boss(float(bullet.damage), "prism")
				if phase in ["death", "exit_fly"]:
					return
			for target in range(enemies.live.size() - 1, -1, -1):
				var enemy := enemies.live[target]
				if not enemy.armed or enemy.serial in bullet.visited:
					continue
				if lance_p.distance_squared_to(enemy.p) < enemy.radius_sq:
					bullet.visited.append(enemy.serial)
					spark(lance_p)
					hit_enemy(target, float(bullet.damage), "prism")
					if phase in ["death", "exit_fly"]:
						return
			continue
		if phase == "boss" and boss_vulnerable \
				and Vector2(bullet.p.x - boss_position.x, (bullet.p.y - boss_position.y) * 1.5).length_squared() < pow(boss_radius(), 2):
			var impact: Vector2 = bullet.p
			var damage: float = bullet.damage
			var missile: bool = int(bullet.type) == 1
			var splash: float = float(bullet.splash)
			var source: String = bullet.source
			friendly.remove(index)
			if source == "cannon" and cards != null and "focus" in cards.picks:
				cards.damage += maxf(0.0, minf(boss_hp - damage, damage * .08))
				damage *= 1.08
			hit_boss(damage, source)
			if missile and splash > 0.0:
				effect("pod_burst", impact, .24, splash * .7, Color("ffb56e"))
			spark(impact, missile)
			sounds.append("hit_heavy" if missile else "hit")
			if phase in ["death", "exit_fly"]:
				return
			continue
		var shot_position: Vector2 = bullet.p
		if shot_position.y < min_enemy_y or shot_position.y > max_enemy_y:
			continue
		var hit := false
		for target in range(enemies.live.size()):
			var enemy := enemies.live[target]
			if not enemy.armed:
				continue
			if absf(shot_position.y - enemy.p.y) > enemy.radius + 8.0:
				continue
			if shot_position.distance_squared_to(enemy.p) < enemy.radius_sq:
				var impact_p: Vector2 = bullet.p
				var splash_r: float = float(bullet.splash)
				var dmg_val: float = float(bullet.damage)
				var is_missile: bool = int(bullet.type) == 1
				var src_name: String = bullet.source
				var target_serial: int = int(enemy.serial)
				spark(impact_p, is_missile)
				sounds.append("hit_heavy" if is_missile else "hit")
				friendly.remove(index)
				hit_enemy(target, dmg_val, src_name)
				if phase in ["death", "exit_fly"]:
					return
				if is_missile and splash_r > 0.0:
					missile_splash(impact_p, splash_r, dmg_val * 0.45, target_serial)
					if phase in ["death", "exit_fly"]:
						return
				hit = true
				break
		if hit:
			continue
	for index in range(hostile.live.size() - 1, -1, -1):
		if index >= hostile.live.size():
			continue
		var bullet := hostile.live[index]
		bullet.age += dt
		if bullet.type == 3:
			if bullet.age < 1.5:
				bullet.v = Vector2.from_angle(rotate_toward(bullet.v.angle(), bullet.p.angle_to_point(player), dt * 1.15)) * 128
			elif bullet.age - dt < 1.5 and absf(bullet.v.y) > 20.0:
				var lead := clampf((player.y - float(bullet.p.y)) / float(bullet.v.y), 0.0, 1.1)
				var endpoint: Vector2 = bullet.p + bullet.v * lead
				if lead > .08 and FIELD.has_point(endpoint):
					bullet.lock = endpoint
		bullet.p += bullet.v * dt
		if bullet.split > 0.0 and bullet.age >= bullet.split:
			var p: Vector2 = bullet.p
			var angle: float = bullet.v.angle()
			hostile.remove(index)
			fan(p, angle, 5 if phase == "boss" else 3, .28, 174, 0)
			continue
		if not FIELD.grow(30).has_point(bullet.p) or bullet.age > 6.5:
			hostile.remove(index)
			continue
		if not player_controllable():
			continue
		var dist_sq: float = Vector2(bullet.p).distance_squared_to(player)
		var hit_sq: float = pow(Tuning.HIT_RADIUS + (3.6 if bullet.type >= 2 else 3.0), 2)
		if dist_sq < hit_sq:
			if invincible <= 0:
				hostile.remove(index)
				damage_player("bullet")
		elif not bullet.grazed and invincible <= 0.0 and dist_sq < Tuning.GRAZE_RADIUS_SQ:
			bullet.grazed = true
			graze_count += 1
			score += Tuning.GRAZE_SCORE
			energy = mini(100, energy + Tuning.GRAZE_ENERGY)
			effect("graze", player.lerp(bullet.p, 0.5), .18, 12, Color("b8fff4"))
			sounds.append("graze")

func step_lasers(dt: float) -> void:
	if clear_burst > 0.0:
		clear_bullets_at(clear_burst_pos, clear_burst)
		clear_burst = 0.0
	for index in range(lasers.size() - 1, -1, -1):
		var beam := lasers[index]
		beam.age += dt
		beam.x = clampf(float(beam.x) + float(beam.drift) * dt, 30, 370)
		if beam.age >= beam.warmup + .34:
			lasers.remove_at(index)
		elif beam.age >= beam.warmup and player_vulnerable() and player.y > beam.top \
				and absf(player.x - beam.x) < beam.width * .5 + Tuning.HIT_RADIUS:
			damage_player("laser")
	if clear_burst > 0.0:
		clear_bullets_at(clear_burst_pos, clear_burst)
		clear_burst = 0.0

func step_pulse(dt: float) -> void:
	if pulse_age < 0.0:
		return
	var before := pulse_age
	pulse_age += dt
	var burst_at: float = Tuning.PULSE_CHARGE
	var sweep_at: float = Tuning.PULSE_CHARGE + Tuning.PULSE_BURST
	if before < burst_at and pulse_age >= burst_at:
		effect("pulse_core", player, .18, 46, Color("f4ffd0"))
		effect("ring", player, .34, 120, Color("e8ffae"))
		shake = maxf(shake, 2.2)
		sounds.append("super")
		clear_bullets(Tuning.PULSE_CORE_CLEAR, true)
	var sweep_end: float = sweep_at + Tuning.PULSE_SWEEP
	if pulse_age >= sweep_at:
		var t := clampf((pulse_age - sweep_at) / Tuning.PULSE_SWEEP, 0.0, 1.0)
		var growth := 1.10 if cards != null and "reach" in cards.picks else 1.0
		pulse_radius = Tuning.PULSE_RADIUS * growth * (1.0 - pow(1.0 - t, 2.0))
		apply_pulse()
	if pulse_age >= sweep_end + Tuning.PULSE_FADE:
		pulse_age = -1.0
		pulse_radius = 0.0
		if cards != null:
			cards.end_pulse(self)

func clear_bullets(radius: float, award_score: bool = false) -> void:
	clear_bullets_at(player, radius, award_score)

func clear_bullets_at(center: Vector2, radius: float, award_score: bool = false) -> void:
	for index in range(hostile.live.size() - 1, -1, -1):
		if index >= hostile.live.size():
			continue
		var bullet := hostile.live[index]
		if Vector2(bullet.p).distance_squared_to(center) <= radius * radius:
			effect("fade", bullet.p, .3, 12, Color("d8f2b0"))
			hostile.remove(index)
			if award_score:
				score += Tuning.PULSE_BULLET_SCORE

func apply_pulse() -> void:
	for index in range(hostile.live.size() - 1, -1, -1):
		if index >= hostile.live.size():
			continue
		var bullet := hostile.live[index]
		if bullet.p.distance_squared_to(player) > pulse_radius * pulse_radius:
			continue
		effect("fade", bullet.p, .28, 11, Color("e6ffc0"))
		hostile.remove(index)
		score += Tuning.PULSE_BULLET_SCORE
	for index in range(enemies.live.size() - 1, -1, -1):
		var enemy := enemies.live[index]
		if not enemy.armed or enemy.pulse == pulse_serial:
			continue
		if enemy.p.distance_squared_to(player) > pulse_radius * pulse_radius:
			continue
		enemy.pulse = pulse_serial
		hit_enemy(index, Tuning.PULSE_ELITE_DAMAGE if enemy.elite else Tuning.PULSE_DAMAGE, "pulse")
		if phase in ["death", "exit_fly"]:
			return
	if phase == "boss" and boss_vulnerable and pulse_boss_hit != pulse_serial:
		if boss_position.distance_to(player) <= pulse_radius:
			pulse_boss_hit = pulse_serial
			hit_boss(Tuning.PULSE_BOSS_DAMAGE, "pulse")

func spark(p: Vector2, heavy: bool = false) -> void:
	if clock - last_spark >= .032 or clock < last_spark:
		last_spark = clock
		effect("spark", p, .15, 16 if heavy else 12, Color("b8f8ff") if not heavy else Color("8ce8ff"))

func explode(p: Vector2, size: int) -> void:
	var tint: Color = [Color("ffc467"), Color("ffd177"), Color("ffbd78"), Color("fff1b9")][clampi(size, 0, 3)]
	effect("blast", p, .34 + float(size) * .14, 28 + float(size) * 18, tint)
	if size > 0:
		shake = maxf(shake, 1.4 + float(size) * .7)
		effect("shock", p, .36 + float(size) * .14, 42 + float(size) * 22, tint)
		effect("debris", p, .38 + float(size) * .08, 28.0 + float(size) * 14.0, tint)
		if size >= 2:
			effect("fuse", p + Vector2(16, -10), .14, 0, tint)
			effect("fuse", p + Vector2(-12, 16), .24, 0, tint)
			effect("fuse", p + Vector2(6, 20), .34, 0, tint)

func hit_enemy(index: int, damage: float, source: String = "other") -> void:
	var enemy := enemies.live[index]
	if cards != null and source in Cards.EXTRA_DAMAGE:
		cards.damage += minf(damage, float(enemy.hp))
	enemy.hp -= damage
	enemy.flash = .08
	damage_by[source] = float(damage_by.get(source, 0.0)) + damage
	if enemy.hp > 0:
		return
	if not enemy.armed:
		enemies.remove(index)
		return
	if cards != null:
		cards.removed(self, enemy, true)
	combo += 1
	combo_peak = maxi(combo_peak, combo)
	chain_left = Tuning.COMBO_HOLD
	var spec: Array = Routes.SHIPS[enemy.type]
	var had_energy := energy
	var is_carrier: bool = bool(enemy.get("carrier", false))
	var credit_val := 40 if is_carrier else int(spec[4])
	economy_credit += credit_val
	score += credit_val * (1 + mini(4, int(combo / 3)))
	energy = mini(100, energy + (14 if enemy.elite or is_carrier else 6 if enemy.type >= 4 else 3))
	explode(enemy.p, 2 if enemy.elite or is_carrier else 1 if enemy.type >= 4 else 0)
	sounds.append("elite" if enemy.elite or is_carrier else "pop" if enemy.type < 4 else "pop_mid")
	var tier := tier_of(int(enemy.type))
	tier_kills[tier] += 1
	tier_age[tier] += float(enemy.age)
	var drop_pos: Vector2 = enemy.p
	var e_type: int = int(enemy.type)
	var e_serial: int = int(enemy.serial)
	var is_elite: bool = bool(enemy.elite)
	var cargo: String = str(enemy.get("cargo", ""))
	var c_drop: String = str(enemy.get("carrier_drop", ""))
	var c_bonus: String = str(enemy.get("carrier_bonus", "medal"))
	enemies.remove(index)
	if is_carrier:
		drop_from(weapon, drop_pos + Vector2(-22.0, 0.0), -1.0)
		drop_from(c_drop if c_drop != weapon else c_bonus, drop_pos + Vector2(22.0, 0.0), 1.0)
		drop_from("medal", drop_pos + Vector2(0.0, -10.0), 0.0)
	elif not cargo.is_empty():
		var resolved_cargo := weapon if cargo == "same" else cargo
		drop_from(resolved_cargo, drop_pos, 1.0 if drop_pos.x < 200.0 else -1.0)
	elif is_elite:
		drop_from(elite_drop(e_type, e_serial), drop_pos + Vector2(-14.0, 0.0), -1.0)
		drop_from("medal", drop_pos + Vector2(16.0, -6.0), 1.0)
	elif e_type == 3:
		drop_from("medal", drop_pos, 0.0)
	if had_energy < 100 and energy >= 100:
		sounds.append("ready")
		tell("丰收脉冲就绪")
	elif combo in Tuning.COMBO_TIERS:
		sounds.append("combo")

static func tier_of(type: int) -> int:
	if type >= Routes.ELITE_FROM:
		return 3
	if type == 3:
		return 2
	if type >= 4:
		return 1
	return 0

func elite_drop(type: int, serial: int) -> String:
	var roll := posmod(type * 3 + serial + int(config.number), 10)
	if roll < 6:
		return weapon
	if roll < 8:
		return PRIMARY_WEAPONS[posmod(PRIMARY_WEAPONS.find(weapon) + 1 + (serial % 5), PRIMARY_WEAPONS.size())]
	return "wing" if wing_count < 2 else ("shield" if shield < Tuning.SHIELD_MAX else "super")

func drop_from(kind: String, at: Vector2, drift_sign: float = 0.0) -> void:
	if kind.is_empty():
		return
	var dir := drift_sign if drift_sign != 0.0 else (1.0 if drops.size() % 2 == 0 else -1.0)
	var vx := 0.0 if kind == "medal" else dir * (Tuning.DROP_DRIFT * 0.85)
	var vy := Tuning.MEDAL_FALL if kind == "medal" else Tuning.DROP_FALL
	spawn_drop(kind, at, Vector2(vx, vy))

func hit_boss(damage: float, source: String = "other") -> void:
	if phase != "boss" or not boss_vulnerable:
		return
	damage_by[source] = float(damage_by.get(source, 0.0)) + damage
	if cards != null and source in Cards.EXTRA_DAMAGE:
		cards.damage += minf(damage, boss_hp)
	boss_hp -= damage
	boss_flash = .06
	if boss_hp > 0:
		var ratios: Array = Tuning.boss_thresholds(bool(config.major))
		var next := 1
		for ratio in ratios:
			if boss_hp <= boss_max * float(ratio):
				next += 1
		if next > boss_phase:
			begin_phase(next)
		return
	boss_hp = 0
	boss_cleared = true
	score += 900 + (400 if config.major else 0)
	economy_credit += 120 + (40 if config.major else 0)
	combo += 5
	boss_vulnerable = false
	boss_lock = 0.0
	boss_index = 0
	death_flash = false
	burst_count = 0
	pending_skill = -1
	hostile.clear()
	friendly.clear()
	lasers.clear()
	enemies.clear()
	change_phase("death")
	sounds.append("boss_boom")
	if lives < Tuning.LIVES_MAX:
		sounds.append("one_up")
		tell("击破首领 · 奖励 +1 残机")
	shake = maxf(shake, 5.0)

func begin_phase(next: int) -> void:
	boss_phase = clampi(next, 1, 3)
	boss_phase_age = 0.0
	boss_lock = Tuning.BOSS_PHASE_LOCK
	boss_index = 0
	pending_skill = -1
	burst_count = 0
	boss_shield = Tuning.BOSS_PHASE_LOCK
	effect("phase_ring", boss_position, .7, 168, Color("ffd77b"))
	effect("blast", boss_position + Vector2(0, 8), .5, 52, Color("ffe3b0"))
	shake = maxf(shake, 2.6)
	announce("装甲破裂 · 阶段 %d" % boss_phase, 1.3)
	sounds.append("phase")
	# 经典雷电阶段破甲：爆出 1 枚武器强化胶囊 + 2 枚黄金勋章。
	var phase_weapon: String = weapon if power < Tuning.POWER_MAX else str(PRIMARY_WEAPONS[posmod(PRIMARY_WEAPONS.find(weapon) + boss_phase, PRIMARY_WEAPONS.size())])
	drop_from(phase_weapon, boss_position + Vector2(0.0, 26.0), 1.0 if boss_position.x < 200.0 else -1.0)
	drop_from("medal", boss_position + Vector2(-24.0, 22.0), -1.0)
	drop_from("medal", boss_position + Vector2(24.0, 22.0), 1.0)

func step_boss_death(dt: float) -> void:
	var beat := int(phase_time * 7.0)
	if beat > boss_index:
		boss_index = beat
		var offset := Vector2.from_angle(float(beat) * 2.399) * (16.0 + float(beat % 4) * 14.0)
		explode(boss_position + offset, 2)
		shake = maxf(shake, 2.0)
		sounds.append("pop_mid" if beat % 3 else "elite")
	if phase_time >= 1.5 and not death_flash:
		death_flash = true
		effect("shock", boss_position, .9, 420, Color("fff0bd"))
		effect("pulse_core", boss_position, .5, 92, Color("fffbe0"))
		shake = maxf(shake, 5.4)
		sounds.append("final")
	if phase_time >= Tuning.BOSS_DEATH:
		begin_exit_fly()

func spawn_crash_fx(at: Vector2) -> void:
	explode(at, 3)
	effect("pulse_core", at, .36, 78, Color("fff6cf"))
	effect("shock", at, .58, 142, Color("ff6a38"))
	effect("debris", at, .68, 84, Color("ff9e4a"))
	shake = maxf(shake, 6.0)

func step_respawn(dt: float) -> void:
	respawn_timer += dt
	if respawn_state == "explode":
		if crash_beats < 1 and respawn_timer >= .18:
			crash_beats = 1
			explode(crash_pos + Vector2(18.0, -14.0), 2)
			sounds.append("pop_mid")
		elif crash_beats < 2 and respawn_timer >= .38:
			crash_beats = 2
			explode(crash_pos + Vector2(-16.0, 12.0), 2)
			effect("debris", crash_pos, .50, 56, Color("ffd17a"))
			sounds.append("pop_mid")
		if respawn_timer >= Tuning.RESPAWN_EXPLODE_TIME:
			respawn_state = "fly_in"
			respawn_timer = 0.0
			player = Vector2(HOME.x, FIELD.end.y + 48.0)
			bank = 0.0
			sounds.append("boost")
	elif respawn_state == "fly_in":
		var t := clampf(respawn_timer / Tuning.RESPAWN_FLY_TIME, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - t, 3.0)
		player = Vector2(HOME.x, lerpf(FIELD.end.y + 48.0, HOME.y, eased))
		bank = 0.0
		if respawn_timer >= Tuning.RESPAWN_FLY_TIME:
			player = HOME
			respawn_state = ""
			respawn_timer = 0.0
			invincible = Tuning.RESPAWN_INVULN + (.25 if cards != null and "buffer" in cards.picks else 0.0)
			clear_bullets_at(HOME, 72.0)
			sounds.append("ready")
			tell("新战机就位 · 3 秒无敌 · 脉冲就绪")

func damage_player(cause: String = "shot") -> void:
	if not player_vulnerable():
		return
	collision_serial += 1
	if shield > 0:
		shield -= 1
		invincible = Tuning.SHIELD_INVULN
		hurt_flash = .25
		shake = maxf(shake, 2.0)
		effect("shock", player, .36, Tuning.SHIELD_SHOCK_RADIUS, Color("9ef5df"))
		sounds.append("shield_break")
		clear_burst_pos = player
		clear_burst = Tuning.SHIELD_SHOCK_RADIUS
		tell("能量护盾抵挡冲击")
		return
	if cards != null and cards.absorb(self):
		return
	hits.append("%s@%.1f" % [cause, clock])
	lives -= 1
	hull = lives
	combo = 0
	chain_left = 0
	medal_chain = 0
	crash_pos = player
	crash_beats = 0
	spawn_crash_fx(crash_pos)
	if lives <= 0:
		lives = 0
		hull = 0
		hurt_flash = .60
		change_phase("crash")
		sounds.append("boss_boom")
		sounds.append("lose")
		return
	# 经典《雷电》爆机坠毁复活：先原地连续爆破解体 → 残骸高抛 1 枚可追回的强化胶囊 →
	# 0.68s 后新战机从屏幕最下方飞入就位，同时开启 3 秒闪烁无敌并补满脉冲！
	var drop_dir := 1.0 if crash_pos.x < 200.0 else -1.0
	var eject_p := Vector2(clampf(crash_pos.x + drop_dir * 34.0, FIELD.position.x + 26.0, FIELD.end.x - 26.0),
		clampf(crash_pos.y - 54.0, FIELD.position.y + 42.0, FIELD.end.y - 52.0))
	spawn_drop(weapon, eject_p, Vector2(drop_dir * 38.0, -64.0))
	power = 1
	wing_count = 0
	overdrive = 0.0
	sync_weapons()
	energy = 100
	laser_rails.clear()
	beam_on = false
	plasma_arcs.clear()
	clear_burst_pos = crash_pos
	clear_burst = Tuning.RESPAWN_CLEAR_RADIUS
	respawn_state = "explode"
	respawn_timer = 0.0
	hurt_flash = .65
	sounds.append("boss_boom")
	sounds.append("hurt")
	tell("战机坠毁 · 残机 ×%d · 新机出击" % lives)

func step_crash(dt: float) -> void:
	invincible = 0
	if crash_beats < 1 and phase_time >= .22:
		crash_beats = 1
		explode(crash_pos + Vector2(20.0, -16.0), 2)
		sounds.append("pop_mid")
	elif crash_beats < 2 and phase_time >= .48:
		crash_beats = 2
		explode(crash_pos + Vector2(-18.0, 14.0), 2)
		effect("debris", crash_pos, .55, 68, Color("ffd17a"))
		sounds.append("elite")
	for index in range(enemies.live.size() - 1, -1, -1):
		var enemy := enemies.live[index]
		enemy.age += dt
		enemy.p.y += enemy.speed * dt * .6
	if phase_time >= 1.15:
		change_phase("lost")
