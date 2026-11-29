extends RefCounted

# 萝卜空战 V2 战斗模拟：120 Hz 定步长、对象池、编队导演、Boss 阶段与丰收脉冲。
# 表现层只读本对象的状态，业务结算在 sky_progress.gd。

const Tuning = preload("res://scripts/garden_guard/sky_tuning.gd")
const Routes = preload("res://scripts/garden_guard/sky_routes.gd")
const FIELD := Rect2(14, 70, 372, 485)
const HOME := Vector2(200, 521)
const WEAPONS := ["missile", "laser", "chain", "wing"]
const ENEMY_CAP := 30
const HOSTILE_CAP := 260
const FRIENDLY_CAP := 180
const EFFECT_CAP := 140
const STEP := 1.0 / 120.0
const BOSS_HOME := Vector2(200, 182)

class Pool:
	var live: Array[Dictionary] = []
	var spare: Array[Dictionary] = []
	var peak := 0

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

var enemies := Pool.new(ENEMY_CAP)
var hostile := Pool.new(HOSTILE_CAP)
var friendly := Pool.new(FRIENDLY_CAP)
var effects := Pool.new(EFFECT_CAP)
var drops: Array[Dictionary] = []
var lasers: Array[Dictionary] = []
var config: Dictionary
var flights: Array
var next_flight := 0
var pending: Array = []
var spawn_serial := 0
var drop_index := 0
var stage_time := 0.0
var clock := 0.0
var balance := 0.0
var player := HOME
var bank := 0.0
var hull := Tuning.HULL_MAX
var invincible := 0.0
var power := 1
var weapons: Array = []
var energy := 0
var score := 0
var economy_credit := 0
var economy_seconds := 0.0
var combo := 0
var chain_left := 0.0
var cannon := .12
var secondary := [1.0, 1.8, 2.5, .4]
var shake := 0.0
var hurt_flash := 0.0
var phase := "waves"
var phase_time := 0.0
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
var blank_peak := 0.0
var empty_clock := 0.0
var alive_sum := 0.0
var alive_time := 0.0
var boss_seconds := 0.0
var damage_by := {}
var combo_peak := 0
var hits: Array[String] = []
var tier_kills := [0, 0, 0, 0]
var tier_age := [0.0, 0.0, 0.0, 0.0]

func _init(stage: int, seed_value: int, loadout: Dictionary = {}) -> void:
	config = Routes.stage(stage, seed_value)
	flights = config.flights
	power = clampi(int(loadout.get("power", 1)), 1, 6)
	weapons = loadout.get("weapons", []).duplicate()
	energy = clampi(int(loadout.get("energy", 0)), 0, 100)
	boss_max = Tuning.boss_hp(stage, int(config.boss))
	hull = Tuning.HULL_MAX

func loadout() -> Dictionary:
	return {"power": power, "weapons": weapons.duplicate(), "energy": energy}

func advance(dt: float, direction: Vector2, pointer: Vector2) -> void:
	if dt <= 0.0 or dt > .25:
		return
	balance += minf(dt, .1)
	while balance + .000001 >= STEP:
		balance -= STEP
		step(STEP, direction, pointer)

func use_super() -> bool:
	if energy < 100 or pulse_age >= 0.0 or phase not in ["waves", "entry", "boss"]:
		return false
	energy = 0
	pulse_age = 0.0
	pulse_radius = 0.0
	pulse_serial += 1
	sounds.append("charge")
	return true

func tell(message: String) -> void:
	notice = message
	notice_left = 1.1

func announce(message: String, seconds: float = 1.6) -> void:
	banner = message
	banner_left = seconds
	banner_max = seconds

func effect(kind: String, position: Vector2, duration: float, size: float, tint: Color) -> void:
	if effects.spare.is_empty():
		return
	var slot := effects.add()
	slot.merge({"kind": kind, "p": position, "age": 0.0, "time": duration, "size": size, "tint": tint})

func step(dt: float, direction: Vector2, pointer: Vector2) -> void:
	clock += dt
	phase_time += dt
	notice_left = maxf(0, notice_left - dt)
	banner_left = maxf(0, banner_left - dt)
	shake = maxf(0, shake - 16 * dt)
	hurt_flash = maxf(0, hurt_flash - dt)
	step_effects(dt)
	if phase == "won":
		return
	if phase == "death":
		step_boss_death(dt)
		step_drops(dt)
		return
	if phase == "lost":
		return
	if phase == "crash":
		step_crash(dt)
		return
	economy_seconds += dt
	step_player(dt, direction, pointer)
	step_pulse(dt)
	step_drops(dt)
	if phase == "waves":
		step_waves(dt)
	step_enemies(dt)
	step_boss(dt)
	step_guns(dt)
	if phase in ["waves", "entry", "boss"]:
		step_shots(dt)
	step_lasers(dt)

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

func step_player(dt: float, direction: Vector2, pointer: Vector2) -> void:
	var before := player
	if direction != Vector2.ZERO:
		player += direction.normalized() * Tuning.PLAYER_SPEED * dt
	elif pointer.is_finite():
		player = player.move_toward(pointer, Tuning.POINTER_SPEED * dt)
	player = player.clamp(FIELD.position + Vector2(24, 26), FIELD.end - Vector2(24, 33))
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
		change_phase("entry")
		hostile.clear()
		lasers.clear()
		boss_position = Vector2(BOSS_HOME.x, FIELD.position.y - 130.0)
		sounds.append("warning")
		announce("前方巨型目标", 1.5)

func push_flight(start: float, compress: float) -> void:
	var members: Array = flights[mini(next_flight, flights.size() - 1)][2]
	var first := start + .02
	for member in members:
		pending.append([first + float(member[2]) * compress, member[0], member[1], member[3]])
	pending.sort_custom(func(a, b): return a[0] < b[0])
func spawn_pending() -> void:
	while not pending.is_empty() and float(pending[0][0]) <= stage_time:
		var entry: Array = pending.pop_front()
		spawn_enemy(int(entry[1]), float(entry[2]), float(entry[3]), spawn_serial)
		spawn_serial += 1

func visible_count() -> int:
	var total := 0
	for enemy in enemies.live:
		if enemy.armed:
			total += 1
	return total

func spawn_enemy(type: int, fraction: float, bias: float, sequence: int) -> void:
	if enemies.spare.is_empty():
		return
	type = clampi(type, 0, Routes.SHIPS.size() - 1)
	var spec: Array = Routes.SHIPS[type]
	var radius := float(spec[1])
	var slot := enemies.add()
	slot.merge({"type": type, "p": Vector2(clampf(28 + fraction * 344, 24, 376),
			FIELD.position.y - radius + 3.0), "x": clampf(28 + fraction * 344, 24, 376),
		"hp": Routes.enemy_hp(type, int(config.number)), "max_hp": Routes.enemy_hp(type, int(config.number)),
		"age": 0.0, "bias": bias, "seed": float(sequence) * .93, "fire": .8 + float(sequence % 5) * .29,
		"flash": 0.0, "turn": 0.0, "radius": radius, "radius_sq": pow(radius + 2.0, 2),
		"armed": false, "path": spec[5],
		"speed": Routes.enemy_speed(type, int(config.number)) * (.62 if type >= Routes.ELITE_FROM else 1.0),
		"elite": type >= Routes.ELITE_FROM, "skill": int(spec[3]), "pulse": -1, "trail": 0.0,
		"shooter": type >= Routes.ELITE_FROM or sequence % Tuning.SHOOTER_RATIO != 2})

func step_enemies(dt: float) -> void:
	var fire_scale: float = Tuning.fire_scale(int(config.number))
	for index in range(enemies.live.size() - 1, -1, -1):
		var enemy := enemies.live[index]
		enemy.age += dt
		enemy.flash = maxf(0, enemy.flash - dt)
		var age: float = enemy.age
		var old: Vector2 = enemy.p
		var p := old
		var speed: float = enemy.speed
		var ramp := smoothstep(0.0, .42, age)
		match enemy.path:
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
		enemy.turn = lerpf(enemy.turn, clampf((p.x - old.x) * .12, -.42, .42), dt * 10)
		if not enemy.armed and p.y >= FIELD.position.y + enemy.radius * .45 + 4.0:
			enemy.armed = true
		if p.y > FIELD.end.y + 44.0 or (age > 4.4 and p.y < 40.0) or age > (11.0 if enemy.elite else 13.0):
			enemies.remove(index)
			continue
		if enemy.armed and enemy.shooter and age >= enemy.fire and p.y > FIELD.position.y + 22.0 and p.y < player.y - 132.0:
			if hostile.live.size() < (112 if enemy.elite else Tuning.HOSTILE_BUDGET):
				enemy.fire = age + (2.9 if enemy.elite else 3.8) * fire_scale
				enemy_attack(enemy)
		if enemy.armed and int(enemy.type) >= 4 \
				and p.distance_squared_to(player) < pow(enemy.radius * .55 + Tuning.CONTACT_PAD, 2):
			damage_player("contact")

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
	phase_time = 0.0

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
	var pace: float = [.55, .64, .74, .84, .68][int(config.boss)] * [1.0, 1.18, 1.4][boss_phase - 1]
	var amplitude: float = [86.0, 104.0, 118.0, 96.0, 128.0][int(config.boss)]
	var lift: float = [10.0, 10.0, 18.0][boss_phase - 1]
	boss_position = Vector2(clampf(200 + sin(phase_time * pace) * amplitude, 66, 334),
			BOSS_HOME.y + sin(phase_time * 1.33) * lift)
	if Vector2(player.x - boss_position.x, (player.y - boss_position.y) * 1.32).length_squared() < pow(boss_radius() * .8, 2):
		damage_player("boss")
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
			pending_skill = -1
		return
	boss_delay -= dt
	if boss_delay > 0:
		return
	var skills: Array = config.skills
	var first := mini(skills.size() - 1, (boss_phase - 1) * 2)
	var count := mini(skills.size() - first, 2)
	pending_skill = int(skills[first + boss_index % count])
	boss_index += 1
	warning = .86 if pending_skill in [3, 13] else .66
	warning_x = clampf(player.x, 44, 356)
	aim = (boss_position + Vector2(0, 20)).angle_to_point(player)
	boss_delay = maxf(1.02, Tuning.BOSS_CADENCE[boss_phase - 1] - .03 * float(mini(20, int(config.number))))
	sounds.append("tell")

func laser(x: float, width: float, warmup: float, top: float, drift: float = 0.0) -> void:
	if lasers.size() < 8:
		lasers.append({"x": x, "width": width, "age": 0.0, "warmup": warmup, "top": top, "drift": drift})

func shot(pool: Pool, p: Vector2, v: Vector2, type: int, damage: float = 0, split: float = 0) -> void:
	if pool.spare.is_empty():
		return
	var slot := pool.add()
	slot.merge({"p": p, "v": v, "type": type, "damage": damage, "age": 0.0, "split": split,
		"retarget": 0.0, "aim": v.angle(), "hist": [], "mark": 0.0})

func fan(p: Vector2, direction: float, count: int, spacing: float, speed: float, type: int) -> void:
	for index in range(count):
		var angle := direction + (float(index) - float(count - 1) * .5) * spacing
		shot(hostile, p, Vector2.from_angle(angle) * speed, type)

func pattern(p: Vector2, skill: int, direction: float, target_x: float, boss: bool) -> void:
	match skill:
		0:
			fan(p, direction, 7 if boss else 3, .17, 168, 0)
		1, 14:
			var petals := 18 if skill == 1 else 22
			fan(p, direction, petals, TAU / petals, 132, 1)
			if skill == 14 and boss_phase >= 3:
				fan(p, direction + TAU / petals * .5, petals, TAU / petals, 96, 1)
		2, 9, 10, 12:
			if boss:
				burst_skill = skill
				burst_count = 6 if skill in [2, 10] else 3
				emit_burst()
			else:
				fan(p, direction, 3, .13, 200, 0)
		3:
			laser(target_x, 26.0, .12, p.y, 26.0 if boss_phase >= 2 else 0.0)
			if boss_phase >= 3:
				laser(clampf(target_x + (86 if target_x < 200 else -86), 40, 360), 22.0, .2, p.y, -18.0)
		4:
			for angle in [-.34, .34] if boss else [0.0]:
				shot(hostile, p, Vector2.from_angle(direction + angle) * 132, 3)
		5:
			spawn_enemy(1, .16, .6, boss_index)
			spawn_enemy(2, .84, -.6, boss_index + 1)
			if boss_phase >= 2:
				spawn_enemy(4, .34, .3, boss_index + 2)
				spawn_enemy(4, .66, -.3, boss_index + 3)
		6:
			for angle in [-.38, 0.0, .38] if boss else [-.25, .25]:
				shot(hostile, p, Vector2.from_angle(direction + angle) * 152, 2, 0, 1.12)
		7:
			fan(p + Vector2(-32, 0), direction - .16, 4 if boss else 2, .11, 184, 1)
			fan(p + Vector2(32, 0), direction + .16, 4 if boss else 2, .11, 184, 1)
		8, 11:
			var gap := int(clampf(target_x, 51, 349) / 46)
			for lane in range(8) if boss else range(2, 6):
				if absi(lane - gap) <= 1:
					continue
				shot(hostile, Vector2(39 + lane * 46, p.y), Vector2(20.0 * sin(lane * 1.7) if skill == 11 else 0, 168), 1)
		13:
			laser(clampf(target_x - 50, 37, 363), 19.0, .02, p.y)
			laser(clampf(target_x + 50, 37, 363), 19.0, .16, p.y)
		_:
			fan(p, direction, 5, .18, 160, 0)

func emit_burst() -> void:
	var offset := float(burst_count) * .29
	var angle := aim
	var count := 3
	if burst_skill in [2, 10]:
		angle = offset * (1.0 if burst_skill == 2 else -1.0)
		count = 5
	elif burst_skill == 12:
		angle += .29 if burst_count % 2 == 1 else -.29
	fan(boss_position + Vector2(0, 18), angle, count, TAU / count if count == 5 else .17, 154, 1)
	burst_count -= 1
	burst = .18

func step_drops(dt: float) -> void:
	while drop_index < config.drops.size() and clock >= float(config.drops[drop_index][0]):
		var entry: Array = config.drops[drop_index]
		var offset := 62.0 * sin(float(drop_index) * 2.1)
		drops.append({"p": Vector2(clampf(player.x + offset, 50, 350), maxf(112, player.y - 150)),
			"age": 0.0, "kind": entry[1], "born": clock})
		drop_index += 1
	for index in range(drops.size() - 1, -1, -1):
		var item := drops[index]
		item.age += dt
		if item.age > .7:
			item.p = item.p.move_toward(player, (230.0 + item.age * 90.0) * dt)
		else:
			item.p.y += dt * 74.0
		if item.p.distance_squared_to(player) > 26.0 * 26.0:
			continue
		collect(item)
		drops.remove_at(index)
		effect("ring", player, .42, 82, Color("bff5ae"))
		sounds.append("pickup")

func collect(item: Dictionary) -> void:
	match item.kind:
		"power":
			if power < 6:
				power += 1
				tell("主炮强化 · %d" % power)
				sounds.append("upgrade")
			else:
				energy = mini(100, energy + 14)
				tell("脉冲充能")
		"super":
			energy = 100
			tell("丰收脉冲就绪")
			sounds.append("ready")
		_:
			if item.kind in weapons:
				energy = mini(100, energy + 14)
				tell("脉冲充能")
			else:
				weapons.append(item.kind)
				tell(["追踪导弹", "贯穿激光", "闪电链", "护航僚机"][WEAPONS.find(item.kind)])
				sounds.append("upgrade")

func step_guns(dt: float) -> void:
	cannon -= dt
	if cannon <= 0:
		cannon += Tuning.CANNON_INTERVAL[power - 1]
		var speed: float = Tuning.CANNON_SPEED
		for gun in Tuning.GUNS[power - 1]:
			shot(friendly, player + Vector2(gun[0], -16), Vector2.UP.rotated(gun[1]) * speed, 0,
				Tuning.CANNON_DAMAGE[power - 1])
		effect("muzzle", player + Vector2(0, -21), .07, Tuning.MUZZLE_SIZE[power - 1],
			Color("d9f7a6") if power < 4 else Color("ffe6a4"))
		sounds.append("shot" if power < 4 else "shot_heavy")
	beam_on = "laser" in weapons and phase in ["waves", "entry", "boss"]
	if beam_on:
		secondary[1] -= dt
		if secondary[1] <= 0:
			secondary[1] += Tuning.LASER_TICK
			fire_laser()
	for index in range(WEAPONS.size()):
		if index == 1 or WEAPONS[index] not in weapons:
			continue
		secondary[index] -= dt
		if secondary[index] > 0:
			continue
		if index == 0:
			secondary[index] += Tuning.MISSILE_INTERVAL
			for side in [-1, 1]:
				shot(friendly, player + Vector2(side * 17, -2), Vector2(side * 118, -320), 1,
					Tuning.MISSILE_DAMAGE)
			sounds.append("missile")
		elif index == 2:
			secondary[index] += Tuning.CHAIN_INTERVAL
			fire_chain()
		else:
			secondary[index] += Tuning.WING_INTERVAL
			for side in [-1, 1]:
				shot(friendly, player + Vector2(side * 34, 8), Vector2(side * 30, -Tuning.WING_SPEED), 2,
					Tuning.WING_DAMAGE)

func fire_laser() -> void:
	var half: float = Tuning.LASER_WIDTH * .5
	var any := false
	for index in range(enemies.live.size() - 1, -1, -1):
		var enemy := enemies.live[index]
		if not enemy.armed:
			continue
		if enemy.p.y > player.y or absf(enemy.p.x - player.x) > half + enemy.radius * .55:
			continue
		hit_enemy(index, Tuning.LASER_DAMAGE, "laser")
		any = true
		if phase == "death":
			return
	if phase == "boss" and boss_vulnerable and boss_position.y < player.y \
			and absf(boss_position.x - player.x) < half + boss_radius() * .55:
		hit_boss(Tuning.LASER_BOSS, "laser")
		any = true
	if any:
		sounds.append("laser")

func fire_chain() -> void:
	var origin := player
	var previous: Array = []
	var fired := false
	for link in range(Tuning.CHAIN_LINKS):
		var target_index := nearest(origin, previous)
		if target_index < 0:
			if phase == "boss" and boss_vulnerable and origin.distance_to(boss_position) < 340.0:
				electric(origin, boss_position)
				hit_boss(Tuning.CHAIN_DAMAGE[link] * .7, "chain")
				fired = true
			break
		var target := enemies.live[target_index]
		if origin.distance_squared_to(target.p) > Tuning.CHAIN_RANGE * Tuning.CHAIN_RANGE:
			break
		electric(origin, target.p)
		origin = target.p
		hit_enemy(target_index, Tuning.CHAIN_DAMAGE[link], "chain")
		previous.append(target)
		fired = true
		if phase == "death":
			return
	if fired:
		sounds.append("chain")

func electric(from: Vector2, to: Vector2) -> void:
	effect("chain", from, .2, 15, Color("c8beff"))
	if not effects.live.is_empty():
		effects.live.back()["end"] = to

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

func step_shots(dt: float) -> void:
	for index in range(friendly.live.size() - 1, -1, -1):
		var bullet := friendly.live[index]
		bullet.age += dt
		if bullet.type == 1:
			bullet.retarget -= dt
			if bullet.retarget <= 0:
				var target := nearest(bullet.p)
				var destination: Vector2 = enemies.live[target].p if target >= 0 else (
					boss_position if phase == "boss" and boss_vulnerable else bullet.p + Vector2.UP * 160)
				bullet.aim = bullet.p.angle_to_point(destination)
				bullet.retarget = .07
			bullet.v = Vector2.from_angle(rotate_toward(bullet.v.angle(), bullet.aim, 5.6 * dt)) * Tuning.MISSILE_SPEED
			bullet.mark -= dt
			if bullet.mark <= 0:
				bullet.mark = .035
				(bullet.hist as Array).push_front(bullet.p)
				if bullet.hist.size() > 5:
					bullet.hist.pop_back()
		bullet.p += bullet.v * dt
		if not FIELD.grow(30).has_point(bullet.p) or bullet.age > 4.5:
			friendly.remove(index)
			continue
		if phase == "boss" and boss_vulnerable \
				and Vector2(bullet.p.x - boss_position.x, (bullet.p.y - boss_position.y) * 1.5).length_squared() < pow(boss_radius(), 2):
			var impact: Vector2 = bullet.p
			var damage: float = bullet.damage
			var missile: bool = int(bullet.type) == 1
			friendly.remove(index)
			hit_boss(damage, "missile" if missile else "cannon")
			spark(impact, missile)
			sounds.append("hit_heavy" if missile else "hit")
			if phase == "death":
				return
			continue
		var hit := false
		for target in range(enemies.live.size()):
			var enemy := enemies.live[target]
			if not enemy.armed:
				continue
			if absf(bullet.p.y - enemy.p.y) > enemy.radius + 8.0:
				continue
			if bullet.p.distance_squared_to(enemy.p) < enemy.radius_sq:
				spark(bullet.p, bullet.type == 1)
				hit_enemy(target, bullet.damage, "missile" if bullet.type == 1 else (
					"wing" if bullet.type == 2 else "cannon"))
				friendly.remove(index)
				hit = true
				break
		if hit:
			continue
	for index in range(hostile.live.size() - 1, -1, -1):
		var bullet := hostile.live[index]
		bullet.age += dt
		if bullet.type == 3 and bullet.age < 1.5:
			bullet.v = Vector2.from_angle(rotate_toward(bullet.v.angle(), bullet.p.angle_to_point(player), dt * 1.15)) * 128
		bullet.p += bullet.v * dt
		if bullet.split > 0.0 and bullet.age >= bullet.split:
			var p: Vector2 = bullet.p
			var angle: float = bullet.v.angle()
			hostile.remove(index)
			fan(p, angle, 3, .36, 168, 0)
			continue
		if not FIELD.grow(30).has_point(bullet.p) or bullet.age > 6.5:
			hostile.remove(index)
		elif bullet.p.distance_squared_to(player) < pow(Tuning.HIT_RADIUS + (3.6 if bullet.type >= 2 else 3.0), 2):
			if invincible <= 0:
				hostile.remove(index)
				damage_player("bullet")

func step_lasers(dt: float) -> void:
	if clear_burst > 0.0:
		clear_bullets(clear_burst)
		clear_burst = 0.0
	for index in range(lasers.size() - 1, -1, -1):
		var beam := lasers[index]
		beam.age += dt
		beam.x = clampf(float(beam.x) + float(beam.drift) * dt, 30, 370)
		if beam.age >= beam.warmup + .34:
			lasers.remove_at(index)
		elif beam.age >= beam.warmup and player.y > beam.top \
				and absf(player.x - beam.x) < beam.width * .5 + Tuning.HIT_RADIUS:
			damage_player("laser")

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
		clear_bullets(Tuning.PULSE_CORE_CLEAR)
	var sweep_end: float = sweep_at + Tuning.PULSE_SWEEP
	if pulse_age >= sweep_at:
		var t := clampf((pulse_age - sweep_at) / Tuning.PULSE_SWEEP, 0.0, 1.0)
		pulse_radius = Tuning.PULSE_RADIUS * (1.0 - pow(1.0 - t, 2.0))
		apply_pulse()
	if pulse_age >= sweep_end + Tuning.PULSE_FADE:
		pulse_age = -1.0
		pulse_radius = 0.0

func clear_bullets(radius: float) -> void:
	for index in range(hostile.live.size() - 1, -1, -1):
		var bullet := hostile.live[index]
		if bullet.p.distance_squared_to(player) <= radius * radius:
			effect("fade", bullet.p, .3, 12, Color("d8f2b0"))
			hostile.remove(index)

func apply_pulse() -> void:
	for index in range(hostile.live.size() - 1, -1, -1):
		var bullet := hostile.live[index]
		if bullet.p.distance_squared_to(player) > pulse_radius * pulse_radius:
			continue
		effect("fade", bullet.p, .28, 11, Color("e6ffc0"))
		hostile.remove(index)
	for index in range(enemies.live.size() - 1, -1, -1):
		var enemy := enemies.live[index]
		if not enemy.armed or enemy.pulse == pulse_serial:
			continue
		if enemy.p.distance_squared_to(player) > pulse_radius * pulse_radius:
			continue
		enemy.pulse = pulse_serial
		hit_enemy(index, Tuning.PULSE_ELITE_DAMAGE if enemy.elite else Tuning.PULSE_DAMAGE, "pulse")
		if phase == "death":
			return
	if phase == "boss" and boss_vulnerable and pulse_boss_hit != pulse_serial:
		if boss_position.distance_to(player) <= pulse_radius:
			pulse_boss_hit = pulse_serial
			hit_boss(Tuning.PULSE_BOSS_DAMAGE, "pulse")

func spark(p: Vector2, heavy: bool = false) -> void:
	if fposmod(clock, .045) < STEP:
		effect("spark", p, .15, 16 if heavy else 12, Color("ffe3a6") if not heavy else Color("ffd07a"))

func explode(p: Vector2, size: int) -> void:
	var tint: Color = [Color("ffc467"), Color("ffd177"), Color("ffbd78"), Color("fff1b9")][clampi(size, 0, 3)]
	effect("blast", p, .34 + float(size) * .14, 28 + float(size) * 18, tint)
	if size > 0:
		shake = maxf(shake, 1.4 + float(size) * .7)
		effect("shock", p, .36 + float(size) * .14, 42 + float(size) * 22, tint)
		if size >= 2:
			effect("fuse", p + Vector2(16, -10), .14, 0, tint)
			effect("fuse", p + Vector2(-12, 16), .24, 0, tint)
			effect("fuse", p + Vector2(6, 20), .34, 0, tint)

func hit_enemy(index: int, damage: float, source: String = "other") -> void:
	var enemy := enemies.live[index]
	enemy.hp -= damage
	enemy.flash = .08
	damage_by[source] = float(damage_by.get(source, 0.0)) + damage
	if enemy.hp > 0:
		return
	if not enemy.armed:
		enemies.remove(index)
		return
	combo += 1
	combo_peak = maxi(combo_peak, combo)
	chain_left = Tuning.COMBO_HOLD
	var spec: Array = Routes.SHIPS[enemy.type]
	var had_energy := energy
	economy_credit += int(spec[4])
	score += int(spec[4]) * (1 + mini(4, int(combo / 3)))
	energy = mini(100, energy + (12 if enemy.elite else 6 if enemy.type >= 4 else 3))
	explode(enemy.p, 2 if enemy.elite else 1 if enemy.type >= 4 else 0)
	sounds.append("elite" if enemy.elite else "pop" if enemy.type < 4 else "pop_mid")
	var tier := tier_of(int(enemy.type))
	tier_kills[tier] += 1
	tier_age[tier] += float(enemy.age)
	if enemy.elite:
		drop_from(elite_drop(enemy.type), enemy.p)
	if had_energy < 100 and energy >= 100:
		sounds.append("ready")
		tell("丰收脉冲就绪")
	elif combo in Tuning.COMBO_TIERS:
		sounds.append("combo")
	enemies.remove(index)

static func tier_of(type: int) -> int:
	if type >= Routes.ELITE_FROM:
		return 3
	if type == 3:
		return 2
	if type >= 4:
		return 1
	return 0

func elite_drop(type: int) -> String:
	if power < 6:
		return "power"
	var missing := ""
	for index in range(WEAPONS.size()):
		if WEAPONS[index] not in weapons:
			missing = WEAPONS[index]
			break
	if not missing.is_empty():
		return missing
	return "super" if type % 2 == 0 else "power"

func drop_from(kind: String, at: Vector2) -> void:
	if drops.size() >= 6:
		return
	drops.append({"p": at, "age": .0, "kind": kind, "born": clock})

func hit_boss(damage: float, source: String = "other") -> void:
	if phase != "boss" or not boss_vulnerable:
		return
	damage_by[source] = float(damage_by.get(source, 0.0)) + damage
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
		change_phase("won")
		sounds.append("win")

func damage_player(cause: String = "shot") -> void:
	if invincible > 0 or phase not in ["waves", "entry", "boss"]:
		return
	hits.append("%s@%.1f" % [cause, clock])
	hull -= 1
	invincible = Tuning.INVULN
	combo = 0
	chain_left = 0
	hurt_flash = .45
	shake = maxf(shake, 3.2)
	effect("hurt", player, .5, 92, Color("ffb27a"))
	effect("blast", player, .3, 22, Color("ffd0a0"))
	sounds.append("hurt")
	clear_burst = 58.0
	if hull <= 0:
		hull = 0
		change_phase("crash")
		explode(player, 2)
		shake = maxf(shake, 5.6)
		sounds.append("lose")

func step_crash(dt: float) -> void:
	invincible = 0
	for index in range(enemies.live.size() - 1, -1, -1):
		var enemy := enemies.live[index]
		enemy.age += dt
		enemy.p.y += enemy.speed * dt * .6
	if phase_time >= 1.15:
		change_phase("lost")
