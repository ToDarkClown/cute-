extends RefCounted
const Limits := preload("res://scripts/garden_guard/s5_arcade_limits.gd")
const EconomyScore = preload("res://scripts/garden_guard/economy/arcade_registry.gd")
## Serializable table simulation. Only this script changes pinball gameplay state.
const Layout = preload("res://scripts/garden_guard/s5_pinball_layout.gd")
const STEP := 1.0 / 120.0
const SUBSTEPS := 3
const MAX_SPEED := 690.0
const MAX_MULTIPLIER := 5
const PRECISE_MIN := .55
const PRECISE_MAX := .71
const MISSION_NAMES := ["播种", "灌溉", "开花", "丰收", "风车挑战", "轨道挑战"]
const MISSION_TARGETS := [4, 1, 1, 3, 2, 2]
const HIT_EVENTS := ["bounce", "flipper", "bumper", "sling", "seed_lamp", "crop", "water", "wind",
	"turn", "splash", "bridge", "bridge_exit", "cave", "eject", "precision", "chain_bonus",
	"mission", "harvest", "multiball", "single_ball", "unstick",
	"jackpot", "wizard", "nudge", "tilt", "lane_shift", "mystery"]
const FLOWER_SLOT := 0
const SLING_SLOT := 3
const WIND_SLOT := 5
const WATER_SLOT := 6
const CAVE_SLOT := 7
const WALL_SLOT := 8
const FLIPPER_SLOT := 9

class Motion:
	var p: Vector2
	var v: Vector2

class Rail:
	var start: Vector2
	var end: Vector2
	var bounds: Rect2
	var sling: int

	func _init(from: Vector2, to: Vector2, side: int) -> void:
		start = from
		end = to
		bounds = Rect2(from, Vector2.ZERO).expand(to).grow(Layout.RADIUS + 3)
		sling = side

static var rails := build_rails()

static func build_rails() -> Array[Rail]:
	var result: Array[Rail] = []
	for path in Layout.WALLS:
		for i in range(1, path.size()):
			result.append(Rail.new(path[i - 1], path[i], -1))
	for side in range(Layout.SLINGS.size()):
		var path: Array = Layout.SLINGS[side]
		for i in range(1, path.size()):
			result.append(Rail.new(path[i - 1], path[i], side if i == 1 else -1))
	return result

static func prepare(a: Dictionary) -> void:
	if a.has("pinball"):
		return
	# A previous cabinet's coordinates don't map to the new board. Resume at the shooter.
	for key in ["serve_time", "targets", "bumper_cd", "flipper", "flipper_angles", "flipper_speeds", "save_for"]:
		a.erase(key)
	a.pinball = {
		"balls": [], "clock": 0.0, "charge": 0.0, "charging": false, "save_for": 0.0,
		"angles": [Layout.REST, Layout.REST], "omega": [0.0, 0.0], "cd": [],
		"seeds": 0, "crops": 0, "mission": 0, "progress": 0, "completed": 0,
		"flower_goal": posmod(int(a.rng), 3), "multiball": false, "combo_for": 0.0,
		"last_hit": "", "wind_angle": 0.0, "wind_speed": 0.0, "wind_turn": 0.0,
		"water_angle": 0.0, "water_speed": 0.0, "water_turn": 0.0, "water_pulses": 0,
		"nudge_cd": 0.0, "tilt_heat": 0.0, "tilted": false, "wizard_for": 0.0,
		"locks": 0, "super_jp": false, "cave_hits": 0, "nudge_x": 0.0, "nudge_y": 0.0
	}
	a.pinball.cd.resize(11)
	a.pinball.cd.fill(0.0)
	a.left_for = 0.0
	a.right_for = 0.0
	a.combo = 0
	a.multiplier = clampi(a.get("multiplier", 1), 1, MAX_MULTIPLIER)
	a.await_launch = not a.ended
	sync_primary(a)

static func ball(a: Dictionary, p: Vector2, v: Vector2, mode: String = "free") -> Dictionary:
	var id: int = a.next_id
	a.next_id += 1
	return {"id": id, "x": p.x, "y": p.y, "vx": v.x, "vy": v.y, "mode": mode,
		"t": 0.0, "power": 0.0, "origin_x": p.x, "origin_y": p.y,
		"inside": 0, "still": 0.0, "sample_x": p.x, "sample_y": p.y, "rescues": 0}

static func launch(a: Dictionary) -> void:
	var table: Dictionary = a.pinball
	var power := maxf(.22, table.charge)
	var serving := ball(a, Layout.SHOOTER, Vector2.ZERO, "launch")
	serving.power = power
	table.balls.append(serving)
	table.save_for = 9.0 if a.easy else 7.0
	table.charge = 0.0
	table.charging = false
	table.tilted = false
	table.tilt_heat = 0.0
	table.nudge_cd = 0.0
	a.await_launch = false
	a.shots += 1
	publish(a, "launch", Layout.SHOOTER)
	sync_primary(a)

## Classic pinball Lane Change: flipping rotates the 4 top seed lamps left/right.
static func lane_shift(a: Dictionary, right: bool) -> bool:
	if not a.has("pinball") or a.paused or a.ended or a.await_launch:
		return false
	var table: Dictionary = a.pinball
	if bool(table.get("tilted", false)):
		return false
	var mask: int = int(table.get("seeds", 0))
	if mask <= 0 or mask >= 15:
		return false
	table.seeds = (((mask << 1) | (mask >> 3)) & 15) if right else (((mask >> 1) | ((mask & 1) << 3)) & 15)
	publish(a, "lane_shift", Vector2(222, 102), 1 if right else 0, int(table.seeds))
	return true

## Physical table nudge (W / Up) with 3-pip tilt heat protection.
static func nudge(a: Dictionary, dir: Vector2 = Vector2.UP) -> bool:
	if not a.has("pinball") or a.paused or a.ended or a.await_launch:
		return false
	var table: Dictionary = a.pinball
	if bool(table.get("tilted", false)) or float(table.get("nudge_cd", 0.0)) > 0.0:
		return false
	var d := dir.normalized() if dir.length_squared() > 0.01 else Vector2.UP
	table.nudge_cd = 0.26
	table.nudge_x = clampf(d.x, -1.0, 1.0)
	table.nudge_y = clampf(d.y, -1.0, 1.0)
	var heat := minf(3.5, float(table.get("tilt_heat", 0.0)) + 1.0)
	table.tilt_heat = heat
	if heat >= 3.0:
		table.tilted = true
		a.left_for = 0.0
		a.right_for = 0.0
		publish(a, "tilt", Vector2(222, 200), 1, 3)
		notice(a, "机台倾斜 · 挡板锁定")
		return true
	for item in table.balls:
		if item.mode != "free":
			continue
		var v := Vector2(float(item.vx) + d.x * 86.0, float(item.vy) - 72.0 + d.y * 42.0).limit_length(MAX_SPEED)
		item.vx = v.x
		item.vy = v.y
	if heat >= 2.0:
		publish(a, "tilt", Vector2(222, 200), 0, 2)
		notice(a, "晃台警告 · 再晃将倾斜")
	else:
		publish(a, "nudge", Vector2(222, 200), 0, 1)
	return true

static func sync_primary(a: Dictionary) -> void:
	var balls: Array = a.pinball.balls
	if balls.is_empty():
		a.ball = [Layout.SHOOTER.x, Layout.SHOOTER.y]
		a.velocity = [0.0, 0.0]
		return
	var first: Dictionary = balls[0]
	a.ball = [first.x, first.y]
	a.velocity = [first.vx, first.vy]

static func tick(a: Dictionary, dt: float) -> void:
	var table: Dictionary = a.pinball
	if a.await_launch:
		if table.charging:
			table.charge = minf(1.0, table.charge + dt / .92)
		return
	table.clock += minf(dt, .1)
	while table.clock + .00000001 >= STEP and a.lives > 0 and not a.await_launch:
		table.clock = maxf(0.0, table.clock - STEP)
		Limits.advance(a, STEP)
		a.feedback_for = maxf(0.0, a.feedback_for - STEP)
		step_table(a)
	if a.await_launch:
		table.clock = 0.0
	sync_primary(a)

static func step_table(a: Dictionary) -> void:
	var table: Dictionary = a.pinball
	var has_free := false
	for b_item in table.balls:
		if b_item.mode == "free":
			has_free = true
			break
	# Ball Save only ticks down once a ball is actually in free play (never burned in the shooter lane).
	if has_free:
		table.save_for = maxf(0.0, float(table.save_for) - STEP)
	table.combo_for = maxf(0.0, float(table.combo_for) - STEP)
	if table.combo_for == 0.0:
		a.combo = 0
	table.nudge_cd = maxf(0.0, float(table.get("nudge_cd", 0.0)) - STEP)
	table.tilt_heat = maxf(0.0, float(table.get("tilt_heat", 0.0)) - STEP * 0.28)
	table.nudge_x = float(table.get("nudge_x", 0.0)) * 0.88
	table.nudge_y = float(table.get("nudge_y", 0.0)) * 0.88
	if float(table.get("wizard_for", 0.0)) > 0.0:
		table.wizard_for = maxf(0.0, float(table.wizard_for) - STEP)
	for i in range(table.cd.size()):
		table.cd[i] = maxf(0.0, table.cd[i] - STEP)
	a.left_for = maxf(0.0, a.left_for - STEP)
	a.right_for = maxf(0.0, a.right_for - STEP)
	spin(a)
	var active: Array = table.balls.duplicate()
	var slice := STEP / SUBSTEPS
	var motion := Motion.new()
	for substep in range(SUBSTEPS):
		if substep == 0:
			for current in active:
				if current.mode != "free":
					advance_path(a, current)
		move_flippers(a, slice)
		for current in active:
			if current.mode != "free" or current.y >= 351:
				continue
			motion.p = Vector2(current.x, current.y)
			motion.v = Vector2(current.vx, current.vy)
			move_ball(a, current, motion, slice)
			current.x = motion.p.x
			current.y = motion.p.y
			current.vx = motion.v.x
			current.vy = motion.v.y
		collide_balls(active)
	for current in active:
		if current.mode != "free":
			continue
		if current.y >= 351:
			table.balls.erase(current)
		else:
			recover(a, current)
	if table.multiball and table.balls.size() <= 1:
		table.multiball = false
		table.super_jp = false
		table.crops = 0
		publish(a, "single_ball", Layout.CAVE)
	if not table.balls.is_empty():
		return
	if table.save_for > 0 and not bool(table.get("tilted", false)):
		table.save_for = 0.0
		var saved := ball(a, Layout.SHOOTER, Vector2.ZERO, "launch")
		saved.power = .58
		table.balls.append(saved)
		publish(a, "shield", Layout.SHOOTER)
		notice(a, "护球护盾 · 钢珠已送回")
		return
	a.lives -= 1
	a.await_launch = a.lives > 0
	a.multiplier = 1
	a.combo = 0
	table.combo_for = 0.0
	table.tilted = false
	table.tilt_heat = 0.0
	table.super_jp = false
	publish(a, "hurt", Vector2(222, 344))

static func move_flippers(a: Dictionary, dt: float) -> void:
	var table: Dictionary = a.pinball
	var tilted: bool = bool(table.get("tilted", false))
	for side in range(2):
		var powered: bool = false if tilted else (a.left_for > 0 if side == 0 else a.right_for > 0)
		if a.easy and not powered and not tilted:
			for current in table.balls:
				powered = powered or (current.mode == "free" and current.vy > 28 and
					current.y > 276 and current.y < 313 and (current.x < 222) == (side == 0))
		var before: float = table.angles[side]
		var speed := 22.0 if powered else lerpf(4.5, 13.0, (Layout.REST - before) / (Layout.REST - Layout.RAISED))
		table.angles[side] = move_toward(before, Layout.RAISED if powered else Layout.REST, speed * dt)
		table.omega[side] = (table.angles[side] - before) / dt * (1 if side == 0 else -1)

static func move_ball(a: Dictionary, current: Dictionary, m: Motion, dt: float) -> void:
	var table: Dictionary = a.pinball
	m.v.y += (330.0 if a.easy else 390.0) * dt
	m.v = (m.v * (1.0 - .04 * dt)).limit_length(MAX_SPEED)
	var before := m.p
	m.p += m.v * dt
	for rail in rails:
		if not rail.bounds.has_point(m.p):
			continue
		var hit := capsule(m, rail.start, rail.end, 2.6, .74)
		if hit < 36:
			continue
		if rail.sling >= 0 and ready(table, SLING_SLOT + rail.sling, .20):
			m.v = m.v * .82 + Vector2(106 if rail.sling == 0 else -106, -142)
			scoring(a, "sling", rail.sling, m.p, 2)
		elif hit > 108 and ready(table, WALL_SLOT, .12):
			publish(a, "bounce", m.p)
	for i in range(Layout.FLOWERS.size()):
		var p: Vector2 = Layout.FLOWERS[i]
		if capsule(m, p, p, 15.0, .91) > 24 and ready(table, FLOWER_SLOT + i, .21):
			m.v += (m.p - p).normalized() * 172
			scoring(a, "bumper", i, p, 5)
			if table.multiball and bool(table.get("super_jp", false)):
				table.super_jp = false
				var sjp := 60 * int(a.multiplier) * (2 if float(table.get("wizard_for", 0.0)) > 0.0 else 1)
				score(a, sjp, p)
				publish(a, "jackpot", p, 2, sjp)
				notice(a, "花芯超级大奖 +%d" % sjp)
			if table.mission == 2 and table.flower_goal == i:
				progress(a, 2, 1, p)
	if capsule(m, Layout.WATER, Layout.WATER, 12.0, .74) > 22 and ready(table, WATER_SLOT, .65):
		m.v += (m.p - Layout.WATER).normalized() * 112
		table.water_speed = minf(22.0, table.water_speed + 13)
		table.water_pulses = 3
		scoring(a, "water", 0, Layout.WATER, 5)
		progress(a, 1, 1, Layout.WATER)
	for i in range(Layout.CROPS.size()):
		var p: Vector2 = Layout.CROPS[i]
		if int(table.crops) & (1 << i):
			continue
		if capsule(m, p - Vector2(8, 0), p + Vector2(8, 0), 4.0, .72) > 32.0:
			table.crops = int(table.crops) | (1 << i)
			scoring(a, "crop", i, p, 4)
			progress(a, 3, 1, p)
			if table.crops == 7:
				harvest(a)
	var tilted: bool = bool(table.get("tilted", false))
	for side in range(2):
		var pivot: Vector2 = Layout.PIVOTS[side]
		if m.p.distance_squared_to(pivot) > 73.0 * 73.0:
			continue
		var tip := Layout.tip(side, table.angles[side])
		var powered: bool = not tilted and (a.left_for > 0 if side == 0 else a.right_for > 0)
		var holding := powered and absf(float(table.omega[side])) < 0.35 and absf(float(table.angles[side]) - Layout.RAISED) < 0.08
		var contact_pt := Geometry2D.get_closest_point_to_segment(m.p, pivot, tip)
		var lever_frac := clampf(pivot.distance_to(contact_pt) / Layout.FLIPPER_LENGTH, 0.0, 1.0)
		var omega_mul := 0.76 if (not holding and absf(float(table.omega[side])) > 2.0 and lever_frac > 0.72) else 0.62
		var flip_bounce := 0.08 if holding else 0.60
		if capsule(m, pivot, tip, 6.0, flip_bounce, float(table.omega[side]) * omega_mul, holding) > 65 and ready(table, FLIPPER_SLOT + side, .12):
			publish(a, "flipper", m.p)
	m.v = m.v.limit_length(MAX_SPEED)
	check_sensors(a, current, m, before)

static func capsule(m: Motion, from: Vector2, to: Vector2, thickness: float, bounce: float, omega: float = 0.0, cradle: bool = false) -> float:
	var reach := Layout.RADIUS + thickness
	if absf(m.p.x - from.x) > absf(to.x - from.x) + reach or absf(m.p.y - from.y) > absf(to.y - from.y) + reach:
		return 0.0
	var contact := from if from == to else Geometry2D.get_closest_point_to_segment(m.p, from, to)
	var separation := m.p - contact
	var distance_squared := separation.length_squared()
	if distance_squared >= reach * reach:
		return 0.0
	var normal := separation / sqrt(distance_squared) if distance_squared > .000001 else Vector2.UP
	m.p = contact + normal * (reach + .015)
	var lever := contact - from
	var surface_velocity := Vector2(-lever.y, lever.x) * omega
	var relative := m.v - surface_velocity
	var closing := -relative.dot(normal)
	if closing > 0:
		var tangent := relative + normal * closing
		var drag_t := 0.38 if cradle else (.035 if closing > 30 else .0003)
		m.v -= tangent * drag_t
		m.v += normal * closing * (1 + bounce if closing > 28 else 1.0)
	return closing

static func check_sensors(a: Dictionary, current: Dictionary, m: Motion, before: Vector2) -> void:
	var table: Dictionary = a.pinball
	var mask := 0
	for i in range(Layout.SEEDS.size()):
		var p: Vector2 = Layout.SEEDS[i]
		var flag := 1 << i
		if m.p.distance_squared_to(p) > 12 * 12:
			continue
		mask |= flag
		if int(current.inside) & flag:
			continue
		if int(table.seeds) == 15 and int(table.mission) != 0:
			table.seeds = 0
		if int(table.seeds) & flag:
			continue
		table.seeds = int(table.seeds) | flag
		scoring(a, "seed_lamp", i, p, 3)
		if int(table.mission) == 0:
			progress(a, 0, 1, p)
		elif int(table.seeds) == 15:
			a.multiplier = mini(MAX_MULTIPLIER, int(a.multiplier) + 1)
			var bonus := 14 * int(a.multiplier)
			score(a, bonus, p)
			notice(a, "种灯齐亮 · ×%d · +%d" % [a.multiplier, bonus])
			table.seeds = 0
	if m.p.distance_squared_to(Layout.WIND) < 14 * 14:
		mask |= 16
		if not (int(current.inside) & 16) and m.v.length_squared() > 58 * 58 and ready(table, WIND_SLOT, .24):
			table.wind_speed = minf(35.0, table.wind_speed + 7 + m.v.length() * .044)
			m.v *= .91
			scoring(a, "wind", 0, Layout.WIND, 3)
	current.inside = mask
	var ramp := Layout.BRIDGE_MOUTH
	if before.y >= ramp.y and m.p.y < ramp.y and absf(m.p.x - ramp.x) < 12 and m.v.y < -115:
		enter_path(current, m, "bridge")
		publish(a, "bridge", ramp)
	elif m.p.distance_squared_to(Layout.CAVE) < 10 * 10 and ready(table, CAVE_SLOT, 2.8):
		enter_path(current, m, "cave")
		scoring(a, "cave", 0, Layout.CAVE, 6)

static func enter_path(current: Dictionary, m: Motion, mode: String) -> void:
	current.mode = mode
	current.t = 0.0
	current.origin_x = m.p.x
	current.origin_y = m.p.y
	m.v = Vector2.ZERO

static func advance_path(a: Dictionary, current: Dictionary) -> void:
	var p: Vector2
	var v := Vector2.ZERO
	var time: float = current.t + STEP
	match current.mode:
		"launch":
			var power: float = current.power
			var t := minf(1.0, time / lerpf(.83, .43, power))
			p = Layout.launch_point(t, power)
			if t >= 1.0:
				v = Vector2(lerpf(-213, -366, power), lerpf(110, -84, power))
				if power >= PRECISE_MIN and power <= PRECISE_MAX:
					scoring(a, "precision", 0, p, 8)
					notice(a, "精准发球")
		"bridge":
			var t := minf(1.0, time / .82)
			p = Layout.bridge_point(t)
			if t >= 1.0:
				v = Vector2(-53, 255)
				var table: Dictionary = a.pinball
				scoring(a, "bridge_exit", 0, p, 7)
				if table.multiball:
					var jp := 40 * int(a.multiplier) * (2 if float(table.get("wizard_for", 0.0)) > 0.0 else 1)
					table.super_jp = true
					score(a, jp, p)
					publish(a, "jackpot", p, 0, jp)
					notice(a, "桥梁大奖 JACKPOT! +%d" % jp)
				progress(a, 5, 1, p)
		"cave":
			p = Vector2(current.origin_x, current.origin_y).lerp(Layout.CAVE, smoothstep(0.0, .18, time))
			if time >= .76:
				var table: Dictionary = a.pinball
				var approach := clampf((float(current.origin_x) - Layout.CAVE.x) / 10.0, -1.0, 1.0)
				p = Layout.CAVE + Vector2(-13, -11)
				v = Vector2(-166 + 60 * approach, -247)
				publish(a, "eject", p)
				table.cave_hits = int(table.get("cave_hits", 0)) + 1
				if table.multiball:
					var cjp := 50 * int(a.multiplier) * (2 if float(table.get("wizard_for", 0.0)) > 0.0 else 1)
					score(a, cjp, p)
					publish(a, "jackpot", p, 1, cjp)
					notice(a, "鼠洞大奖 +%d" % cjp)
				else:
					var locks := int(table.get("locks", 0)) + 1
					if locks >= 2:
						table.locks = 0
						publish(a, "mystery", p, 2, 2)
						start_multiball(a)
						notice(a, "锁球满格 · 三球齐发！")
					else:
						table.locks = locks
						var prize_kind := int(table.cave_hits) % 3
						if prize_kind == 1:
							table.save_for = minf(10.0, float(table.save_for) + 5.0)
							notice(a, "鼠洞锁球 1/2 · 护球 +5秒")
						elif prize_kind == 2:
							a.multiplier = mini(MAX_MULTIPLIER, int(a.multiplier) + 1)
							var m_pts := 20 * int(a.multiplier)
							score(a, m_pts, p)
							notice(a, "鼠洞锁球 1/2 · 倍率 ×%d" % a.multiplier)
						else:
							var m_pts := 25 * int(a.multiplier)
							score(a, m_pts, p)
							notice(a, "鼠洞盲盒 · 锁球 1/2 · +%d" % m_pts)
						publish(a, "mystery", p, prize_kind, locks)
	current.x = p.x
	current.y = p.y
	if v == Vector2.ZERO:
		current.t = time
		return
	current.mode = "free"
	current.vx = v.x
	current.vy = v.y
	current.t = 0.0
	reset_sample(current)

static func collide_balls(balls: Array) -> void:
	for i in range(balls.size()):
		var first: Dictionary = balls[i]
		if first.mode != "free":
			continue
		for j in range(i + 1, balls.size()):
			var second: Dictionary = balls[j]
			if second.mode != "free":
				continue
			var offset := Vector2(second.x - first.x, second.y - first.y)
			var distance := offset.length()
			if distance >= Layout.RADIUS * 2:
				continue
			var n := offset / distance if distance > .001 else Vector2.RIGHT
			var fix := n * (Layout.RADIUS - distance * .5)
			first.x -= fix.x
			first.y -= fix.y
			second.x += fix.x
			second.y += fix.y
			var impulse := n * maxf(0, Vector2(first.vx - second.vx, first.vy - second.vy).dot(n) * .89)
			first.vx -= impulse.x
			first.vy -= impulse.y
			second.vx += impulse.x
			second.vy += impulse.y
			for current in [first, second]:
				var v := Vector2(current.vx, current.vy).limit_length(MAX_SPEED)
				current.vx = v.x
				current.vy = v.y

static func reset_sample(current: Dictionary) -> void:
	current.sample_x = current.x
	current.sample_y = current.y
	current.still = 0.0

static func recover(a: Dictionary, current: Dictionary) -> void:
	var p := Vector2(current.x, current.y)
	if p.x < 94 or p.x > 376 or p.y < 49:
		current.y = 351.0
		return
	if p.distance_squared_to(Vector2(current.sample_x, current.sample_y)) > 13 * 13:
		reset_sample(current)
		return
	current.still += STEP
	if current.still < 1.4:
		return
	current.rescues += 1
	if current.rescues % 3 == 0:
		current.x = 198.0 if p.x < 222 else 246.0
		current.y = 241.0
	current.vx = 125.0 if p.x < 222 else -125.0
	current.vy = -205.0
	reset_sample(current)
	publish(a, "unstick", Vector2(current.x, current.y))

static func spin(a: Dictionary) -> void:
	var table: Dictionary = a.pinball
	var wind: float = table.wind_speed * STEP
	table.wind_angle = fposmod(table.wind_angle + wind, TAU)
	table.wind_speed = maxf(0.0, table.wind_speed - STEP * 8.0)
	table.wind_turn += wind
	if table.wind_turn >= TAU:
		table.wind_turn -= TAU
		score(a, 2, Layout.WIND)
		publish(a, "turn", Layout.WIND)
		progress(a, 4, 1, Layout.WIND)
	var water: float = table.water_speed * STEP
	table.water_angle = fposmod(table.water_angle + water, TAU)
	table.water_speed = maxf(0.0, table.water_speed - STEP * 12.0)
	table.water_turn += water
	if table.water_turn >= PI * .5:
		table.water_turn -= PI * .5
		if table.water_pulses > 0:
			table.water_pulses -= 1
			score(a, 1, Layout.WATER)
			publish(a, "splash", Layout.WATER)

static func progress(a: Dictionary, mission: int, amount: int, p: Vector2) -> void:
	var table: Dictionary = a.pinball
	if table.mission != mission:
		return
	table.progress += amount
	if table.progress < MISSION_TARGETS[mission]:
		return
	table.completed += 1
	table.mission = (mission + 1) % MISSION_NAMES.size()
	table.progress = 0
	if table.mission == 0:
		table.seeds = 0
		table.flower_goal = (table.flower_goal + 1) % 3
	if table.mission == 3:
		table.crops = 0
	if table.mission == 4:
		table.wind_turn = 0.0
	a.multiplier = mini(MAX_MULTIPLIER, a.multiplier + 1)
	score(a, 10 * int(a.multiplier), p)
	notice(a, MISSION_NAMES[mission] + "完成 · ×%d" % a.multiplier)
	publish(a, "mission", p, 0, mission)
	if int(table.completed) > 0 and int(table.completed) % MISSION_NAMES.size() == 0:
		table.wizard_for = 20.0
		table.save_for = maxf(float(table.save_for), 8.0)
		var grand := 60 * int(a.multiplier)
		score(a, grand, p)
		publish(a, "wizard", p, 0, int(table.completed))
		notice(a, "满园大丰收！20秒双倍狂欢")

static func harvest(a: Dictionary) -> void:
	publish(a, "harvest", Layout.CAVE)
	score(a, 15 * int(a.multiplier), Layout.CAVE)
	start_multiball(a)

static func start_multiball(a: Dictionary) -> void:
	var table: Dictionary = a.pinball
	if table.multiball:
		return
	table.multiball = true
	table.super_jp = false
	table.save_for = maxf(float(table.save_for), 6.0)
	table.balls.append(ball(a, Vector2(304, 227), Vector2(-104, 185)))
	table.balls.append(ball(a, Vector2(318, 186), Vector2(-233, -95)))
	publish(a, "multiball", Layout.CAVE)
	notice(a, "丰收三球 · 上桥赢大奖！")

static func ready(table: Dictionary, slot: int, duration: float) -> bool:
	if table.cd[slot] > 0:
		return false
	table.cd[slot] = duration
	return true

static func scoring(a: Dictionary, kind: String, index: int, p: Vector2, points: int) -> void:
	var table: Dictionary = a.pinball
	var key := "%s%d" % [kind, index]
	if table.last_hit != key or a.combo == 0:
		a.combo += 1
		table.combo_for = 1.65
		table.last_hit = key
		a.best_combo = maxi(a.best_combo, a.combo)
		if a.combo >= 4 and a.combo % 4 == 0:
			score(a, 4, p)
			publish(a, "chain_bonus", p, 0, a.combo)
	var base_pts := points * int(a.multiplier) + (3 * int(a.multiplier) if table.multiball else 0)
	if float(table.get("wizard_for", 0.0)) > 0.0:
		base_pts *= 2
	score(a, base_pts, p)
	publish(a, kind, p, index, a.combo)

static func score(a: Dictionary, points: int, p: Vector2) -> void:
	EconomyScore.note_credit(a, points)
	a.score = mini(Limits.SCORE, a.score + points)
	publish(a, "score", p, 0, points)

static func notice(a: Dictionary, message: String) -> void:
	a.feedback = message
	a.feedback_for = 1.25

static func publish(a: Dictionary, kind: String, p: Vector2, color: int = 0, value: int = 0) -> void:
	a.event_seq += 1
	a.events.append({"seq": a.event_seq, "kind": kind, "x": p.x, "y": p.y, "color": color, "value": value, "balls": []})
	if a.events.size() > 24:
		a.events.pop_front()

static func in_range(value: Variant, lo: float, hi: float, whole: bool = false) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= lo and value <= hi and (not whole or value == int(value))

static func valid(a: Dictionary) -> bool:
	var table: Variant = a.get("pinball")
	if not table is Dictionary or not table.get("balls") is Array or table.balls.size() > 3:
		return false
	for key in ["charging", "multiball"]:
		if not table.get(key) is bool:
			return false
	if table.multiball != (table.balls.size() > 1) or (a.await_launch and not table.balls.is_empty()):
		return false
	if not table.get("last_hit") is String or table.last_hit.length() > 32:
		return false
	for fields in [["clock", .1], ["charge", 1], ["save_for", 10.0], ["combo_for", 1.65],
			["wind_angle", TAU], ["wind_speed", 35], ["wind_turn", TAU],
			["water_angle", TAU], ["water_speed", 22], ["water_turn", PI * .5]]:
		if not in_range(table.get(fields[0]), 0, fields[1]):
			return false
	for opt_f in [["nudge_cd", 0.0, 0.5], ["tilt_heat", 0.0, 3.6], ["wizard_for", 0.0, 20.5],
			["nudge_x", -1.1, 1.1], ["nudge_y", -1.1, 1.1]]:
		if table.has(opt_f[0]) and not in_range(table.get(opt_f[0]), opt_f[1], opt_f[2]):
			return false
	for opt_i in [["locks", 0, 2], ["cave_hits", 0, Limits.COUNTER]]:
		if table.has(opt_i[0]) and not in_range(table.get(opt_i[0]), opt_i[1], opt_i[2], true):
			return false
	for opt_b in ["tilted", "super_jp"]:
		if table.has(opt_b) and not table.get(opt_b) is bool:
			return false
	for fields in [["seeds", 15], ["crops", 7], ["mission", 5], ["progress", 3],
			["completed", Limits.COUNTER], ["flower_goal", 2], ["water_pulses", 3]]:
		if not in_range(table.get(fields[0]), 0, fields[1], true):
			return false
	if table.progress >= MISSION_TARGETS[int(table.mission)]:
		return false
	for fields in [["cd", 11, 0.0, 2.8], ["angles", 2, Layout.RAISED, Layout.REST], ["omega", 2, -22.01, 22.01]]:
		var values: Variant = table.get(fields[0])
		if not values is Array or values.size() != fields[1]:
			return false
		for value in values:
			if not in_range(value, fields[2], fields[3]):
				return false
	var ids: Array = []
	for item in table.balls:
		if not item is Dictionary or not item.get("mode") in ["free", "launch", "bridge", "cave"]:
			return false
		if not in_range(item.get("id"), 1, a.next_id - 1, true) or item.id in ids:
			return false
		ids.append(item.id)
		for fields in [["x", 85, 390], ["y", 43, 355], ["vx", -MAX_SPEED - 1, MAX_SPEED + 1],
				["vy", -MAX_SPEED - 1, MAX_SPEED + 1], ["t", 0, 1], ["power", 0, 1],
				["origin_x", 85, 390], ["origin_y", 43, 355], ["sample_x", 85, 390],
				["sample_y", 43, 355], ["still", 0, 1.4]]:
			if not in_range(item.get(fields[0]), fields[1], fields[2]):
				return false
		if not in_range(item.get("inside"), 0, 31, true) or not in_range(item.get("rescues"), 0, 100, true):
			return false
	return a.multiplier in [1, 2, 3, 4, 5] and in_range(a.get("left_for"), 0, .2) and in_range(a.get("right_for"), 0, .2)
