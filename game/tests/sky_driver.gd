extends RefCounted

# 脚本试飞：用于自动化验收与平衡测量的共同驾驶逻辑。
# 只读战斗状态，不修改模拟。策略接近街机玩家：小幅点移、贴着弹幕缝隙、尽量保持射界。

const Battle = preload("res://scripts/garden_guard/sky_battle.gd")

# 每次重试给一个固定的微小扰动，用来模拟玩家手感的差异；同一局内保持确定。
static var salt := 0.0

static func choose(run, current: Vector2) -> Vector2:
	if run.phase in ["death", "won", "lost", "crash"]:
		return current
	var aim := 200.0 + sin(run.clock * 1.1) * 95.0
	if run.phase == "boss":
		aim = float(run.boss_position.x)
	else:
		var target: int = run.nearest(run.player)
		if target >= 0:
			aim = clampf(run.enemies.live[target].p.x, 40.0, 360.0)
	var bullets: Array = run.hostile.live
	var lanes := [aim, current.x, current.x - 26.0, current.x + 26.0, current.x - 52.0, current.x + 52.0,
		aim - 22.0, aim + 22.0, 60.0, 130.0, 200.0, 270.0, 340.0]
	var best := current
	var best_score := INF
	for lane in lanes:
		var x := clampf(lane, 46.0, 354.0)
		for y in [498.0, 520.0]:
			var destination := Vector2(x, y)
			var score := absf(x - aim) * .12 + destination.distance_to(current) * .42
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
