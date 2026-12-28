extends RefCounted
const Limits := preload("res://scripts/garden_guard/s5_arcade_limits.gd")
const EconomyScore = preload("res://scripts/garden_guard/economy/arcade_registry.gd")

const Data = preload("res://scripts/garden_guard/breakout_catalog.gd")
const Levels = preload("res://scripts/garden_guard/breakout_levels.gd")
const STEP := 1.0 / 120.0
const FIELD := Rect2(22, 69, 436, 268)
const PADDLE_Y := 310.0
const NET_Y := 327.0
const RADIUS := 6.0
const MAX_SPEED := 522.0
const BRICK_SIZE := Vector2(46, 18)
const CELL := Vector2(52, 25)
const ORIGIN := Vector2(58, 91)
const EVENT_LIMIT := 64
const EVENTS := ["stage", "launch", "rail", "paddle", "hit", "break", "burst", "power", "split",
	"net", "lost", "clear", "finish", "shot", "magnet", "combo", "assist"]
const EVENT_VALUE_LIMITS := {"stage":Data.MAX_STAGE, "clear":Data.MAX_STAGE, "finish":Data.SCORE_CAP, "combo":Limits.COUNTER}
const EPS := .0001
## With a handful of crates left, this long without a hit summons the gentle aim.
const STALL_WAIT := 3.5
## Rail bounces without touching a crate also count as a stalled ball.
const RAIL_LIMIT := 14

static func prepare(a: Dictionary) -> void:
	a.breakout = {"v": 1, "tick": 0.0, "balls": [], "drops": [], "bolts": [], "bricks": [],
		"powers": {}, "net": 0, "shoot_in": 0.0, "last_break": 0.0, "last_x": 240.0,
		"paddle_v": 0.0, "serve_in": 0.0, "serve_angle": .32, "events": [], "seq": 0,
		"left": 0, "entry": 0.0, "assist": false, "next_drop": 0.0, "stall": 0.0,
		"rails": 0, "drop_kind": "triple"}
	# Endless survival: the run ends with the last life, never with a clock.
	a.duration = 0.0
	a.elapsed = 0.0
	a.ended = false
	a.won = false
	a.stage_wait = 0.0
	a.end_for = 0.0
	if not a.has("level_seed") or int(a.level_seed) <= 0:
		a.level_seed = 0x51ed270
	a.pet_x = 240.0
	a.ready_for = .44
	board(a)

static func uid(a: Dictionary) -> int:
	var value: int = a.next_id
	a.next_id += 1
	return value

static func center(b: Dictionary) -> Vector2:
	return ORIGIN + Vector2(b.col, b.row) * CELL

static func level(a: Dictionary) -> Dictionary:
	return Levels.config_for(int(a.stage), int(a.get("level_seed", 0)))

static func level_name(a: Dictionary) -> String:
	return str(level(a).get("name", "果畦"))

static func board(a: Dictionary) -> void:
	var s: Dictionary = a.breakout
	s.bricks.clear()
	s.balls.clear()
	s.bolts.clear()
	s.left = 0
	s.entry = 0.0
	s.last_break = a.elapsed
	s.assist = false
	s.stall = 0.0
	s.rails = 0
	s.next_drop = a.elapsed
	var spec := level(a)
	s.drop_kind = str(spec.get("drop", "triple"))
	var rows: Array = spec.get("rows", [])
	for row in range(rows.size()):
		for col in range(rows[row].length()):
			var type: String = rows[row][col]
			if type == ".":
				continue
			s.bricks.append({"id": uid(a), "row": row, "col": col, "type": type, "hp": Data.BRICKS[type][0]})
			s.left += int(type != "#")
	s.serve_in = .23
	s.serve_angle = .32
	a.await_launch = true
	a.combo = 0
	mirror(a)
	emit(a, "stage", Vector2(240, 172), "", a.stage)

static func emit(a: Dictionary, kind: String, p: Vector2, type: String = "", value: int = 0,
		direction: Vector2 = Vector2.ZERO, target: int = 0) -> void:
	var s: Dictionary = a.breakout
	s.seq += 1
	if s.events.size() >= EVENT_LIMIT:
		s.events.pop_front()
	s.events.append({"seq": s.seq, "kind": kind, "x": p.x, "y": p.y, "type": type,
		"value": value, "dx": direction.x, "dy": direction.y, "id": target, "combo": a.combo})

static func active(a: Dictionary, type: String) -> bool:
	return a.breakout.powers.get(type, 0.0) > 0.0

static func half_width(a: Dictionary) -> float:
	return (46.0 if a.easy else 38.0) * (Data.POWERS.wide[2] if active(a, "wide") else 1.0)

static func move(a: Dictionary, x: float) -> void:
	var half := half_width(a)
	a.pet_x = clampf(x, FIELD.position.x + half, FIELD.end.x - half)
	if a.await_launch:
		mirror(a)

static func serve_point(a: Dictionary) -> Vector2:
	return Vector2(a.pet_x, PADDLE_Y - RADIUS - 1)

static func serve_direction(a: Dictionary) -> Vector2:
	var angle: float = a.breakout.serve_angle
	if a.pet_x < 100.0:
		angle = absf(angle)
	elif a.pet_x > 380.0:
		angle = -absf(angle)
	return Vector2(sin(angle), -cos(angle))

static func magnet_ball(a: Dictionary, ball: Dictionary) -> void:
	var s: Dictionary = a.breakout
	ball.hold = float(Data.POWERS.magnet[2])
	ball.vy = -absf(ball.vy)
	emit(a, "magnet", serve_point(a), "", 0, Vector2.ZERO, ball.id)
	s.serve_in = .10

static func launch(a: Dictionary) -> bool:
	if a.paused or a.ended or a.ready_for > 0.0 or a.stage_wait > 0.0 or a.breakout.serve_in > 0.0:
		return false
	if a.await_launch:
		a.await_launch = false
		a.shots += 1
		var ball := new_ball(a, serve_point(a), serve_direction(a) * base_speed(a))
		a.breakout.balls.append(ball)
		emit(a, "launch", serve_point(a), "", 0, serve_direction(a), ball.id)
		mirror(a)
		return true
	for ball in a.breakout.balls:
		if ball.hold > 0.0:
			release_ball(a, ball)
			return true
	return false

static func release_ball(a: Dictionary, ball: Dictionary) -> void:
	ball.hold = 0.0
	var v := serve_direction(a) * base_speed(a)
	ball.vx = v.x
	ball.vy = v.y
	emit(a, "launch", serve_point(a), "", 0, v.normalized(), ball.id)

static func new_ball(a: Dictionary, p: Vector2, v: Vector2) -> Dictionary:
	return {"id": uid(a), "x": p.x, "y": p.y, "vx": v.x, "vy": v.y, "hold": 0.0, "through": []}

static func base_speed(a: Dictionary) -> float:
	return minf(376.0, (285.0 if a.easy else 310.0) + (a.stage - 1) * 7.0)

static func tick(a: Dictionary, dt: float) -> void:
	if a.paused or dt <= 0.0:
		return
	if a.ended:
		a.end_for = maxf(0.0, a.end_for - dt)
		return
	var s: Dictionary = a.breakout
	# Intro and first serve have no pressure. After launching, losing a ball cannot stop the clock.
	s.tick += minf(dt, 121.0)
	while s.tick + .00000001 >= STEP and not a.ended:
		s.tick = maxf(0.0, s.tick - STEP)
		step(a, STEP)
	if a.ended:
		s.tick = 0.0
	mirror(a)

static func step(a: Dictionary, dt: float) -> void:
	var s: Dictionary = a.breakout
	s.entry = minf(1.0, s.entry + dt)
	s.serve_in = maxf(0.0, s.serve_in - dt)
	a.feedback_for = maxf(0.0, a.feedback_for - dt)
	a.ready_for = maxf(0.0, a.ready_for - dt)
	if not is_equal_approx(a.pet_x, s.last_x):
		s.paddle_v = lerpf(s.paddle_v, clampf((a.pet_x - s.last_x) / dt, -750.0, 750.0), .32)
	else:
		s.paddle_v *= 0.90
		if absf(s.paddle_v) < 0.5:
			s.paddle_v = 0.0
	s.last_x = a.pet_x
	# A run clock paces drops and the anti-stall help. It never ends the run.
	if a.shots > 0:
		Limits.advance(a, dt)
	if a.stage_wait > 0.0:
		a.stage_wait = maxf(0.0, a.stage_wait - dt)
		if a.stage_wait <= EPS:
			a.stage_wait = 0.0
			if int(a.stage) >= Data.MAX_STAGE:
				finish(a, true)
				return
			a.stage += 1
			board(a)
		return
	if a.ready_for > 0.0:
		return
	for kind in s.powers.keys():
		s.powers[kind] = maxf(0.0, s.powers[kind] - dt)
		if s.powers[kind] <= EPS:
			s.powers.erase(kind)
			if kind == "net":
				s.net = 0
			elif kind == "wide":
				move(a, a.pet_x)
	update_drops(a, dt)
	if a.await_launch:
		return
	update_bolts(a, dt)
	if s.left > 0 and not s.assist:
		# Two stalls: no crate touched for a while, or a ball that only sees rails.
		if s.left <= 4 and float(s.get("stall", 0.0)) >= STALL_WAIT:
			aid(a)
		elif int(s.get("rails", 0)) >= RAIL_LIMIT:
			aid(a)
	if s.left > 0:
		s.stall = minf(60.0, float(s.get("stall", 0.0)) + dt)
	for i in range(s.balls.size() - 1, -1, -1):
		var ball: Dictionary = s.balls[i]
		if s.left == 0:
			break
		if ball.hold > 0.0:
			ball.x = a.pet_x
			ball.y = serve_point(a).y
			ball.hold = maxf(0.0, ball.hold - dt)
			if ball.hold <= EPS or not active(a, "magnet"):
				release_ball(a, ball)
			continue
		move_ball(a, ball, dt)
		if ball.y > FIELD.end.y + RADIUS:
			emit(a, "lost", Vector2(ball.x, FIELD.end.y), "", s.balls.size())
			s.balls.remove_at(i)
	if s.left == 0:
		if a.has("cleared_count"):
			a.cleared_count += 1
		emit(a, "clear", Vector2(240, 175), "", a.stage)
		# Endless ladder: every cleared board opens the next one.
		a.stage_wait = .66
		a.await_launch = true
		s.balls.clear()
		s.bolts.clear()
		s.stall = 0.0
		s.rails = 0
		return
	if s.balls.is_empty():
		record_combo(a)
		a.lives -= 1
		s.bolts.clear()
		s.drops.clear()
		s.serve_in = .24
		s.serve_angle = -s.serve_angle
		a.await_launch = true
		if a.lives <= 0:
			finish(a, false)

## Gentle help for the last crates: the paddle steers returns towards what is
## left. The ball is never teleported and the physics are never rewritten.
static func aid(a: Dictionary) -> void:
	var s: Dictionary = a.breakout
	s.assist = true
	s.stall = 0.0
	s.rails = 0
	emit(a, "assist", Vector2(240, 265))

static func mirror(a: Dictionary) -> void:
	# Existing companion consumers read the primary ball in this format.
	var balls: Array = a.breakout.balls
	if balls.is_empty():
		a.ball = [a.pet_x, serve_point(a).y]
		a.velocity = [0.0, 0.0]
	else:
		a.ball = [balls[0].x, balls[0].y]
		a.velocity = [balls[0].vx, balls[0].vy]

static func finish(a: Dictionary, won: bool) -> void:
	if a.ended:
		return
	a.ended = true
	a.won = won
	a.end_for = .78
	emit(a, "finish", Vector2(240, 171), "", a.score)

static func record_combo(a: Dictionary) -> void:
	if a.combo >= 3:
		emit(a, "combo", Vector2(a.pet_x, PADDLE_Y - 23), "", a.combo)
	a.combo = 0

static func motion_direction(v: Vector2) -> Vector2:
	# Prevent long near-horizontal and perfectly vertical loops.
	var n := v.normalized()
	if absf(n.y) < .26:
		n.y = -.27 if n.y < 0.0 else .27
	if absf(n.x) < .10:
		n.x = -.11 if n.x < 0.0 else .11
	return n.normalized()

static func paddle_vector(a: Dictionary, contact_x: float, speed: float) -> Vector2:
	var fraction := clampf((contact_x - a.pet_x) / half_width(a), -1.0, 1.0)
	var angle := clampf(fraction * 1.02 + a.breakout.paddle_v / 750.0 * .19, -1.17, 1.17)
	var direction := motion_direction(Vector2(sin(angle), -cos(angle)))
	if a.breakout.assist:
		var best := INF
		var aim := direction
		for brick in a.breakout.bricks:
			if brick.hp <= 0:
				continue
			var target := (center(brick) - Vector2(contact_x, PADDLE_Y)).normalized()
			var turn := aim.angle_to(target)
			var difference := absf(turn)
			if difference < best:
				best = difference
				direction = aim.rotated(clampf(turn, -.27, .27))
		direction = motion_direction(direction)
	return direction * clampf(speed * 1.034 + 1.0, base_speed(a), MAX_SPEED)

static func sweep_rect(p: Vector2, d: Vector2, rect: Rect2, radius: float) -> Vector3:
	# Sweep a disk against faces and rounded corners. Z is the first time of impact.
	var best := Vector3(0, 0, 2)
	var closest := p.clamp(rect.position, rect.end)
	var from_rect := p - closest
	if from_rect.length_squared() < radius * radius - EPS and from_rect.dot(d) < 0.0:
		var normal := from_rect.normalized()
		return Vector3(normal.x, normal.y, 0.0)
	if absf(d.x) > EPS:
		var sign_x := signf(d.x)
		var x := (rect.position.x if sign_x > 0 else rect.end.x) - sign_x * radius
		var t := (x - p.x) / d.x
		var y := p.y + d.y * t
		if t >= 0.0 and t <= 1.0 and y >= rect.position.y and y <= rect.end.y:
			best = Vector3(-sign_x, 0.0, t)
	if absf(d.y) > EPS:
		var sign_y := signf(d.y)
		var y := (rect.position.y if sign_y > 0 else rect.end.y) - sign_y * radius
		var t := (y - p.y) / d.y
		var x := p.x + d.x * t
		if t >= 0.0 and t <= 1.0 and t < best.z and x >= rect.position.x and x <= rect.end.x:
			best = Vector3(0.0, -sign_y, t)
	var dd := d.length_squared()
	if dd < EPS or radius <= 0.0:
		return best
	for i in range(4):
		var corner := Vector2(rect.end.x if i & 1 else rect.position.x, rect.end.y if i & 2 else rect.position.y)
		var rel := p - corner
		var dot := rel.dot(d)
		if dot >= 0.0:
			continue
		var discriminant := dot * dot - dd * (rel.length_squared() - radius * radius)
		if discriminant < 0.0:
			continue
		var t := (-dot - sqrt(discriminant)) / dd
		if t < 0.0 or t > 1.0 or t >= best.z:
			continue
		var normal := (rel + d * t).normalized()
		if normal.x * (1 if i & 1 else -1) >= 0 and normal.y * (1 if i & 2 else -1) >= 0:
			best = Vector3(normal.x, normal.y, t)
	return best

static func move_ball(a: Dictionary, ball: Dictionary, time: float) -> void:
	var p := Vector2(ball.x, ball.y)
	var v := Vector2(ball.vx, ball.vy)
	var rate: float = Data.POWERS.slow[2] if active(a, "slow") else 1.0
	var half := half_width(a)
	for _impact in range(7):
		var d := v * time * rate
		if d.length_squared() < EPS * EPS:
			break
		var hit := Vector3(0, 0, 2)
		var surface := "rail"
		var brick: Dictionary = {}
		if absf(d.x) > EPS:
			var wall_x := FIELD.end.x - RADIUS if d.x > 0 else FIELD.position.x + RADIUS
			var t := (wall_x - p.x) / d.x
			if t <= 1.0:
				hit = Vector3(-signf(d.x), 0, maxf(0.0, t))
		if d.y < -EPS:
			var t := (FIELD.position.y + RADIUS - p.y) / d.y
			if t < hit.z and t <= 1.0:
				hit = Vector3(0, 1, maxf(0.0, t))
		elif d.y > EPS:
			var paddle := Rect2(a.pet_x - half, PADDLE_Y, half * 2, 10)
			var contact := sweep_rect(p, d, paddle, RADIUS) if p.y <= PADDLE_Y + 5.0 else Vector3(0, 0, 2)
			if contact.z < hit.z and contact.y < -.04:
				hit = contact
				surface = "paddle"
			var t := (NET_Y - RADIUS - p.y) / d.y
			if a.breakout.net > 0 and t >= 0.0 and t <= 1.0 and t < hit.z:
				hit = Vector3(0, -1, t)
				surface = "net"
		if minf(p.y, p.y + d.y) < 235.0:
			var end := p + d
			var span := Rect2(p.min(end), p.max(end) - p.min(end)).grow(RADIUS + EPS)
			for b in a.breakout.bricks:
				if (b.hp == 0 and b.type != "#") or b.id in ball.through:
					continue
				var rect := Rect2(center(b) - BRICK_SIZE * .5, BRICK_SIZE)
				if not span.intersects(rect):
					continue
				var contact := sweep_rect(p, d, rect, RADIUS)
				if contact.z < hit.z:
					hit = contact
					surface = "brick"
					brick = b
		if hit.z > 1.0:
			p += d
			break
		p += d * hit.z
		time *= 1.0 - hit.z
		var normal := Vector2(hit.x, hit.y)
		if surface == "brick":
			damage_impact(a, brick, v.normalized(), ball.id)
			if active(a, "fire") and brick.type != "#":
				if brick.hp > 0:
					ball.through.append(brick.id)
				p += v.normalized() * .035
				continue
		elif surface == "paddle":
			record_combo(a)
			emit(a, "paddle", p, "", 0, normal, ball.id)
			v = paddle_vector(a, p.x, v.length())
			a.breakout.serve_angle = clampf(atan2(v.x, -v.y), -.55, .55)
			if active(a, "magnet") and not a.breakout.balls.any(func(other): return other.hold > 0.0):
				magnet_ball(a, ball)
				p = serve_point(a)
				break
			p.y = minf(p.y, PADDLE_Y - RADIUS - .035)
			continue
		elif surface == "net":
			a.breakout.net -= 1
			if a.breakout.net == 0:
				a.breakout.powers.erase("net")
			emit(a, "net", p, "", 0, normal, ball.id)
		else:
			a.breakout["rails"] = int(a.breakout.get("rails", 0)) + 1
			emit(a, "rail", p, "", 0, normal, ball.id)
		p += normal * .035
		var reflected := motion_direction(v.bounce(normal))
		if reflected.dot(normal) <= .015:
			reflected = (reflected + normal * .28).normalized()
		v = reflected * v.length()
	p.x = clampf(p.x, FIELD.position.x + RADIUS, FIELD.end.x - RADIUS)
	p.y = maxf(p.y, FIELD.position.y + RADIUS)
	ball.x = p.x
	ball.y = p.y
	ball.vx = v.x
	ball.vy = v.y
	if not ball.through.is_empty():
		for b in a.breakout.bricks:
			if b.id in ball.through and (b.hp <= 0 or not Rect2(center(b) - BRICK_SIZE * .5,
					BRICK_SIZE).grow(RADIUS + .1).has_point(p)):
				ball.through.erase(b.id)

static func damage_impact(a: Dictionary, brick: Dictionary, direction: Vector2, ball_id: int) -> void:
	var force: int = Data.POWERS.fire[2] if ball_id > 0 and active(a, "fire") else 1
	var chain: Array[Vector4] = []
	if ball_id > 0 and active(a, "blast"):
		chain.append(Vector4(brick.col, brick.row, Data.POWERS.blast[2], 0.0))
	damage(a, brick, force, direction, ball_id, chain, 0)
	var cursor := 0
	while cursor < chain.size():
		var blast := chain[cursor]
		cursor += 1
		var origin := ORIGIN + Vector2(blast.x, blast.y) * CELL
		var wave_dx: float = clampf(blast.w * 0.1, 0.0, 1.0)
		emit(a, "burst", origin, "X", int(blast.z), Vector2(wave_dx, 0.0), 0)
		for next in a.breakout.bricks:
			if next.col == int(blast.x) and next.row == int(blast.y):
				continue
			var offset := center(next) - origin
			if offset.length_squared() <= blast.z * blast.z and next.hp > 0:
				damage(a, next, 1, offset.normalized(), 0, chain, int(blast.w) + 1)

static func damage(a: Dictionary, b: Dictionary, force: int, direction: Vector2, ball_id: int,
		chain: Array[Vector4], wave: int = 0) -> void:
	var p := center(b)
	if b.type == "#":
		a.breakout["rails"] = mini(400, int(a.breakout.get("rails", 0)) + 1)
		emit(a, "hit", p, b.type, 0, direction, b.id)
		return
	if b.hp == 0:
		return
	var s: Dictionary = a.breakout
	s.stall = 0.0
	s.rails = 0
	b.hp = maxi(0, b.hp - force)
	if b.hp > 0:
		EconomyScore.note_credit(a, 2)
		a.score = mini(Data.SCORE_CAP, a.score + 2)
		emit(a, "hit", p, b.type, 2, direction, b.id)
		return
	s.left -= 1
	s.last_break = a.elapsed
	if s.left > 2:
		s.assist = false
	a.combo += 1
	a.best_combo = maxi(a.best_combo, a.combo)
	@warning_ignore("integer_division")
	var combo_bonus: int = mini(15, int(a.combo / 4) * 3)
	var points: int = Data.BRICKS[b.type][1] + combo_bonus
	if active(a, "gold"):
		points *= int(Data.POWERS.gold[2])
	EconomyScore.note_credit(a, points)
	a.score = mini(Data.SCORE_CAP, a.score + points)
	emit(a, "break", p, b.type, points, direction, b.id)
	if b.type == "X":
		chain.append(Vector4(b.col, b.row, Data.CHAIN_RADIUS, float(wave)))
	if b.type == "L" or (s.drops.size() < Data.MAX_DROPS and a.elapsed >= s.next_drop
			and rng(a, 1000) < Data.DROP_CHANCE * 1000):
		drop(a, p, b.type == "L")

static func rng(a: Dictionary, upper: int) -> int:
	var x := int(a.rng)
	if x == 0:
		x = 0x7626ab
	x = ((x ^ (x << 13)) ^ (x >> 17)) & 0xffffffff
	a.rng = (x ^ (x << 5)) & 0xffffffff
	return int(a.rng) % upper

static func drop(a: Dictionary, p: Vector2, lucky: bool) -> void:
	var s: Dictionary = a.breakout
	var kind: String = str(s.get("drop_kind", "triple"))
	if not kind in Data.POWERS:
		kind = "triple"
	if not lucky:
		var roll := rng(a, 100)
		for key in Data.POWERS:
			roll -= int(Data.POWERS[key][4])
			if roll < 0:
				kind = key
				break
	if s.drops.size() >= Data.MAX_DROPS:
		s.drops.pop_front()
	s.drops.append({"id": uid(a), "x": p.x, "y": p.y,
		"vx": (rng(a, 37) - 18) * 1.0, "type": kind})
	s.next_drop = a.elapsed + Data.DROP_INTERVAL

static func update_drops(a: Dictionary, dt: float) -> void:
	var drops: Array = a.breakout.drops
	for i in range(drops.size() - 1, -1, -1):
		var item: Dictionary = drops[i]
		item.x = clampf(item.x + item.vx * dt, FIELD.position.x + 11, FIELD.end.x - 11)
		item.y += Data.DROP_SPEED * dt
		if item.y >= PADDLE_Y - 11 and item.y <= PADDLE_Y + 13 and absf(item.x - a.pet_x) < half_width(a) + 8.0:
			apply_power(a, item.type, Vector2(item.x, item.y))
			drops.remove_at(i)
		elif item.y > FIELD.end.y + 9:
			drops.remove_at(i)

static func apply_power(a: Dictionary, kind: String, location: Vector2) -> void:
	var s: Dictionary = a.breakout
	var spec: Array = Data.POWERS[kind]
	emit(a, "power", location, kind)
	if kind in ["triple", "storm"]:
		var count := mini(int(spec[2]) - int(not s.balls.is_empty()), Data.MAX_BALLS - s.balls.size())
		if count > 0:
			var origin := serve_point(a)
			var base_angle := 0.0
			var speed := base_speed(a)
			var best_y := INF
			var has_air := false
			for existing in s.balls:
				if float(existing.hold) > 0.0:
					continue
				if float(existing.y) < best_y:
					best_y = float(existing.y)
					origin = Vector2(clampf(float(existing.x), FIELD.position.x + RADIUS + 2.0, FIELD.end.x - RADIUS - 2.0),
						clampf(float(existing.y), FIELD.position.y + RADIUS + 2.0, PADDLE_Y - RADIUS - 2.0))
					var ev := Vector2(float(existing.vx), float(existing.vy))
					speed = clampf(ev.length(), base_speed(a), MAX_SPEED)
					if ev.length_squared() > 1.0:
						base_angle = atan2(ev.x, -absf(ev.y))
					has_air = true
			for i in range(count):
				var spread := lerpf(-0.78, 0.78, (i + .5) / count) if has_air else lerpf(-1.02, 1.02, (i + .5) / count)
				var angle := clampf(base_angle + spread, -1.18, 1.18) if has_air else spread
				s.balls.append(new_ball(a, origin, motion_direction(Vector2(sin(angle), -cos(angle))) * speed))
			emit(a, "split", origin, kind, count)
			a.await_launch = false
		else:
			EconomyScore.note_credit(a, 80)
			a.score = mini(Data.SCORE_CAP, a.score + 80)
			for active_k in s.powers.keys():
				var cap_t: float = float(Data.POWERS[active_k][1])
				if cap_t > 0.0:
					s.powers[active_k] = minf(cap_t, float(s.powers[active_k]) + 2.5)
			emit(a, "split", location, kind, 80)
		return
	s.powers[kind] = float(spec[1])
	match kind:
		"wide": move(a, a.pet_x)
		"net": s.net = int(spec[2])
		"rapid": s.shoot_in = 0.0

static func update_bolts(a: Dictionary, dt: float) -> void:
	var s: Dictionary = a.breakout
	if active(a, "rapid"):
		s.shoot_in -= dt
		if s.shoot_in <= EPS:
			s.shoot_in = float(Data.POWERS.rapid[2])
			emit(a, "shot", Vector2(a.pet_x, PADDLE_Y))
			for side in [-1, 1]:
				if s.bolts.size() < Data.MAX_SHOTS:
					s.bolts.append({"id": uid(a), "x": a.pet_x + side * (half_width(a) - 8), "y": PADDLE_Y - 3})
	for i in range(s.bolts.size() - 1, -1, -1):
		var bolt: Dictionary = s.bolts[i]
		var p := Vector2(bolt.x, bolt.y)
		var d := Vector2.UP * (Data.BOLT_SPEED * dt)
		var target: Dictionary = {}
		var best := 2.0
		for b in s.bricks:
			if b.hp == 0 and b.type != "#":
				continue
			var q := center(b)
			if absf(q.x - p.x) > BRICK_SIZE.x * .5 + 2 or absf(q.y - p.y) > 16:
				continue
			var hit := sweep_rect(p, d, Rect2(q - BRICK_SIZE * .5, BRICK_SIZE), 2.0)
			if hit.z < best:
				target = b
				best = hit.z
		bolt.y += d.y
		if not target.is_empty():
			damage_impact(a, target, Vector2.UP, 0)
			s.bolts.remove_at(i)
		elif bolt.y < FIELD.position.y:
			s.bolts.remove_at(i)

static func number(value: Variant, minimum: float, maximum: float, integral := false) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= minimum and value <= maximum \
		and (not integral or value == int(value))

static func valid(a: Dictionary) -> bool:
	if not a.get("breakout") is Dictionary or not number(a.stage, 1, Data.MAX_STAGE, true) \
			or not number(a.get("pet_x"), FIELD.position.x + 38, FIELD.end.x - 38) or a.lives > 3:
		return false
	var s: Dictionary = a.breakout
	if s.get("v") != 1 or not s.get("assist") is bool or not s.get("powers") is Dictionary:
		return false
	# Seeds come from the shared 32-bit stream and may exceed the signed range.
	if a.has("level_seed") and not number(a.level_seed, 1, 4294967295, true):
		return false
	for bounds in [["tick", 0, STEP + EPS], ["net", 0, Data.POWERS.net[2]],
		["shoot_in", -.01, Data.POWERS.rapid[2]], ["last_break", 0, a.elapsed],
		["last_x", 60, 420], ["paddle_v", -750, 750], ["serve_in", 0, .24],
		["serve_angle", -.55, .55], ["seq", 0, Limits.COUNTER], ["left", 0, 48],
		["entry", 0, 1], ["next_drop", 0, Limits.ELAPSED + Data.DROP_INTERVAL], ["stall", 0, 60],
		["rails", 0, 400]]:
		if not number(s.get(bounds[0], 0), bounds[1], bounds[2], bounds[0] in ["seq", "left", "net"]):
			return false
	if s.has("drop_kind") and not s.drop_kind in Data.POWERS:
		return false
	for kind in s.powers:
		if not kind in Data.POWERS or not number(s.powers[kind], EPS, Data.POWERS[kind][1]):
			return false
	if (s.net > 0) != s.powers.has("net"):
		return false
	var ids := {}
	for spec in [["bricks", 48], ["balls", Data.MAX_BALLS], ["drops", Data.MAX_DROPS], ["bolts", Data.MAX_SHOTS]]:
		var key: String = spec[0]
		if not s.get(key) is Array or s[key].size() > spec[1]:
			return false
		for item in s[key]:
			if not item is Dictionary or not number(item.get("id"), 1, a.next_id - 1, true) or item.id in ids:
				return false
			ids[item.id] = true
			if key != "bricks" and (not number(item.get("x"), 20, 460) or not number(item.get("y"), 60, 350)):
				return false
	# The board is rebuilt from the run seed, never stored in the save. Older
	# saves predate the seed, so they keep their bricks without a layout check.
	var rows: Array = []
	var seeded: bool = a.has("level_seed") and int(a.level_seed) > 0
	if seeded:
		rows = Levels.config_for(int(a.stage), int(a.level_seed)).get("rows", [])
	for row in rows:
		if not row is String:
			return false
	var cells := {}
	var left := 0
	var layout_size := 0
	for row in rows:
		layout_size += row.length() - row.count(".")
	if seeded and s.bricks.size() != layout_size:
		return false
	for b in s.bricks:
		if not number(b.get("row"), 0, Levels.MAX_ROWS - 1, true) or not number(b.get("col"), 0, 7, true):
			return false
		var cell := int(b.row) * 8 + int(b.col)
		if cell in cells or not b.get("type") in Data.BRICKS:
			return false
		if seeded and rows[int(b.row)][int(b.col)] != b.type:
			return false
		if not number(b.get("hp"), 0, Data.BRICKS[b.type][0], true):
			return false
		cells[cell] = true
		left += int(b.hp > 0)
	if left != s.left or (not a.ended and (s.balls.is_empty() != a.await_launch)) or (not a.ended and a.lives == 0):
		return false
	for ball in s.balls:
		if not number(ball.get("vx"), -MAX_SPEED - .01, MAX_SPEED + .01) \
				or not number(ball.get("vy"), -MAX_SPEED - .01, MAX_SPEED + .01) \
				or not number(ball.get("hold"), 0, Data.POWERS.magnet[2]) \
				or not ball.get("through") is Array or ball.through.size() > 8:
			return false
		for uid_value in ball.through:
			if not uid_value in ids:
				return false
	for item in s.drops:
		if not item.get("type") in Data.POWERS or not number(item.get("vx"), -18, 18):
			return false
	if not s.get("events") is Array or s.events.size() > EVENT_LIMIT:
		return false
	var previous := 0
	for e in s.events:
		if not e is Dictionary or not e.get("kind") in EVENTS or not number(e.get("seq"), previous + 1, s.seq, true) \
				or not number(e.get("x"), 0, 480) or not number(e.get("y"), 0, 400) \
				or not number(e.get("value"), 0, EVENT_VALUE_LIMITS.get(e.kind, 10000), true) or not number(e.get("combo"), 0, Limits.COUNTER, true) \
				or not number(e.get("id"), 0, a.next_id - 1, true) \
				or not number(e.get("dx"), -1.001, 1.001) or not number(e.get("dy"), -1.001, 1.001) \
				or not (e.get("type") in Data.BRICKS or e.get("type") in Data.POWERS or e.get("type") == ""):
			return false
		previous = int(e.seq)
	return true
