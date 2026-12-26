extends RefCounted

# 脚本试飞：用于自动化验收与平衡测量的共同驾驶逻辑。
# 只读战斗状态，不修改模拟。在躲避弹幕的同时，会主动抢吃同系升级/辅助/勋章掉落。

const Battle = preload("res://scripts/garden_guard/sky_battle.gd")

static var salt := 0.0

static func desired_drop(run, current: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_score := INF
	for item in run.drops:
		var p: Vector2 = item.p
		if p.y < 380.0 or p.y > 535.0:
			continue
		var kind := str(item.kind)
		var wanted: bool = kind == str(run.weapon) or kind in ["wing", "shield", "life", "repair", "super", "medal"]
		if not wanted and run.power <= 1 and kind in ["laser", "plasma", "missile"]:
			wanted = true
		if not wanted:
			continue
		var d := p.distance_to(current)
		if d < 200.0 and d < best_score:
			best_score = d
			best = p
	return best

static func choose(run, current: Vector2) -> Vector2:
	if run.phase in ["death", "exit_fly", "enter_fly", "won", "lost", "crash"]:
		return current
	var aim := 200.0 + sin(run.clock * 1.1) * 95.0
	if run.phase == "boss":
		aim = float(run.boss_position.x)
		for enemy in run.enemies.live:
			if bool(enemy.get("carrier", false)) and enemy.armed:
				aim = clampf(float(enemy.p.x), 40.0, 360.0)
				break
	else:
		var priority_x := -1.0
		for enemy in run.enemies.live:
			if enemy.armed and (bool(enemy.get("carrier", false)) or not str(enemy.get("cargo", "")).is_empty()):
				priority_x = clampf(float(enemy.p.x), 40.0, 360.0)
				break
		if priority_x >= 0.0:
			aim = priority_x
		else:
			var target: int = run.nearest(run.player)
			if target >= 0:
				aim = clampf(run.enemies.live[target].p.x, 40.0, 360.0)
	var drop_goal := desired_drop(run, current)
	var bullets: Array = run.hostile.live
	var lanes := [aim, current.x, current.x - 26.0, current.x + 26.0, current.x - 52.0, current.x + 52.0,
		aim - 22.0, aim + 22.0, 60.0, 130.0, 200.0, 270.0, 340.0]
	var ys := [498.0, 520.0]
	if drop_goal.is_finite():
		lanes.append(drop_goal.x)
		ys.append(clampf(drop_goal.y, 445.0, 520.0))
	var best := current
	var best_score := INF
	for lane in lanes:
		var x := clampf(lane, 46.0, 354.0)
		for y in ys:
			var destination := Vector2(x, y)
			var score := absf(x - aim) * .12 + destination.distance_to(current) * .42
			if drop_goal.is_finite():
				score += destination.distance_to(drop_goal) * .22
			if run.pending_skill in [3, 13]:
				if absf(x - run.warning_x) < 30.0:
					score += 300.0
				elif run.pending_skill == 13 and absf(absf(x - run.warning_x) - 50.0) < 28.0:
					score += 300.0
			for laser in run.lasers:
				if absf(x - float(laser.x)) < float(laser.width) * .5 + 20.0:
					score += 360.0
			for bullet in bullets:
				if bullet.p.y > y + 34.0 or bullet.p.y < y - 210.0:
					continue
				var path := Geometry2D.get_closest_point_to_segment(bullet.p, current, destination)
				var clearance := path.distance_to(bullet.p)
				if clearance < 30.0:
					score += (30.0 - clearance) * 6.0
				for horizon in [.14, .3, .5]:
					var future: Vector2 = bullet.p + bullet.v * horizon
					var gap := future.distance_to(destination)
					if gap < 32.0:
						score += (32.0 - gap) * (10.0 - horizon * 10.0)
			for enemy in run.enemies.live:
				if not enemy.armed:
					continue
				var reach: float = enemy.radius + 34.0
				var future_enemy: Vector2 = enemy.p + Vector2(0, enemy.speed * .45)
				if destination.distance_squared_to(future_enemy) < reach * reach:
					score += 620.0
				elif destination.distance_squared_to(enemy.p) < reach * reach:
					score += 240.0
			if run.phase == "boss" and destination.distance_squared_to(run.boss_position) < pow(run.boss_radius() + 38.0, 2):
				score += 260.0
			score += sin((x * 3.7 + y) * .91 + salt) * 2.4
			if score < best_score:
				best = destination
				best_score = score
	return best

static func careful(run, current: Vector2) -> Vector2:
	var wanted := choose(run, current)
	if run.phase not in ["waves", "finale", "boss", "entry"]:
		return wanted
	var p: Vector2 = run.player
	var y := wanted.y
	var samples := [wanted, Vector2(p.x, y), Vector2(p.x, 466), Vector2(wanted.x, 463),
		Vector2(p.x, y - 26), Vector2(wanted.x, y - 32)]
	for dx in [-112.0, -70.0, -38.0, -18.0, 18.0, 38.0, 70.0, 112.0]:
		samples.append(Vector2(clampf(p.x + dx, 39, 361), y))
	var hazards: Array = run.hostile.live.filter(func(b): return b.p.y > 345 and b.p.y < 570)
	var best := wanted
	var score := INF
	for requested in samples:
		var goal := Vector2(clampf(requested.x, 39, 361), clampf(requested.y, 414, 522))
		var price := goal.distance_to(wanted) * .30 + goal.distance_to(p) * .14
		for horizon in [.035, .080, .14, .26, .41]:
			var at := p.move_toward(goal, horizon * Battle.Tuning.POINTER_SPEED)
			for shot in hazards:
				var dist := at.distance_squared_to(shot.p + shot.v * horizon)
				if dist < 22.0 * 22.0:
					price += (484.0 - dist) * (.31 if horizon < .15 else .14)
			for laser in run.lasers:
				if laser.age + horizon < laser.warmup or laser.age + horizon > laser.warmup + .34 or at.y < laser.top:
					continue
				var lx := clampf(float(laser.x) + float(laser.drift) * horizon, 30.0, 370.0)
				if absf(at.x - lx) < float(laser.width) * .5 + 11.0:
					price += 320
			for enemy in run.enemies.live:
				if not enemy.armed or enemy.p.y < 354:
					continue
				var reach := float(enemy.radius) * .65 + 20
				if at.distance_squared_to(enemy.p + Vector2(0, enemy.speed * horizon)) < reach * reach:
					price += 48
		if price < score:
			score = price
			best = goal
	return best
