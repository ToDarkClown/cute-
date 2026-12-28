extends RefCounted
const Limits := preload("res://scripts/garden_guard/s5_arcade_limits.gd")

const Grid = preload("res://scripts/garden_guard/s5_bubble_grid.gd")
const Levels = preload("res://scripts/garden_guard/s5_bubble_levels.gd")
const Match = preload("res://scripts/garden_guard/s5_bubble_match.gd")
const SHOT_SPEED := 700.0
const WINDUP := 0.065
const MISSES_TO_PRESS := 5
const WARNING_TIME := 0.34
const PRESS_TIME := 0.28
const CLEAR_TIME := 0.96
const MATCH_POINTS := 10
const DROP_POINTS := 20
const EXTRA_POINTS := 15
const COMBO_STEP := 20
const ENERGY_TARGET := 8
const MAX_STAGE := Limits.STAGE
const GOLD_CREDIT := 40
const COIN_GOALS := [240, 480]
const BOMB := 6
const RAINBOW := 7
const GOLD := 8
const EVENTS := ["warn", "combo", "bomb", "rainbow", "gold", "power_ready", "reward", "breeze"]
## `world_seed` makes every generated level reproducible; `best_stage` is the
## record already on the save, so the first new record of a run can be told
## apart from the hundredth time the player re-enters level 3.
static func start(a: Dictionary, world_seed: int = 0, best_stage: int = 0) -> void:
	a.bubble = {"parity": 0, "revision": 0, "press": 0.0, "energy": 0, "power": 0,
		"credit": 0, "max_pop": 0, "max_fall": 0, "template": 0, "level": 1,
		"reached": 1, "cleared": 0, "best_stage": maxi(0, best_stage), "new_best": 0}
	a.world_seed = maxi(0, world_seed)
	prepare(a)

static func random(a: Dictionary, count: int) -> int:
	var n := int(a.rng) & 0xffffffff
	if n == 0:
		n = 173
	n = ((n ^ (n << 13)) ^ (n >> 17)) & 0xffffffff
	a.rng = (n ^ (n << 5)) & 0xffffffff
	return int(a.rng) % count

static func add(a: Dictionary, cell: Vector2i, color: int, gold: bool = false) -> Dictionary:
	var item := {"id": a.next_id, "row": cell.y, "col": cell.x, "color": color, "gold": gold}
	a.next_id += 1
	a.grid.append(item)
	return item

static func event(a: Dictionary, kind: String, at: Vector2, color: int = 0, value: int = 0, balls: Array = []) -> void:
	a.event_seq += 1
	a.events.append({"seq": a.event_seq, "kind": kind, "x": at.x, "y": at.y, "color": color, "value": value, "balls": balls})
	if a.events.size() > 24:
		a.events.pop_front()

## Builds the board for `a.stage`. Handcrafted for 1-5, generated from 6 on;
## the catalogue owns shape, colours and the opening shot, this function only
## copies cells into the activity and arms the launcher.
static func prepare(a: Dictionary) -> void:
	var armed := int(a.color)
	var queued := int(a.next)
	a.grid = []
	a.misses = 0
	a.bubble.parity = 0
	a.bubble.revision += 1
	var cfg := Levels.config_for(int(a.stage), int(a.world_seed))
	a.bubble.template = int(cfg.get("template", 0))
	a.bubble.level = int(cfg.get("level", a.stage))
	for item in cfg.cells:
		add(a, Vector2i(int(item.col), int(item.row)), int(item.color))
	# One gold bubble sits low in the field so the credit route stays reachable
	# without making the top of the board look special.
	if not a.grid.is_empty():
		var span := maxi(1, int(a.grid.size() * .2))
		var index := mini(a.grid.size() - 1, int(a.grid.size() * .62) + random(a, span))
		a.grid[index].gold = true
	var available := colors(a)
	var first := Levels.opening(cfg)
	if not first.is_empty() and available.has(int(first.color)):
		a.color = int(first.color)
	else:
		a.color = choose(a)
	a.next = choose(a)
	# Normal colours are seeded for the new board. Keep any unfired special
	# in its original slot so a player can still decide when to use it.
	if armed >= BOMB:
		a.color = armed
	if queued >= BOMB:
		a.next = queued
	sync_ammo(a)
	a.bubble.reached = maxi(int(a.bubble.reached), int(a.stage))
	a.bubble.new_best = int(a.stage) \
		if int(a.stage) > 1 and int(a.stage) > int(a.bubble.best_stage) else 0

static func complete_palette(a: Dictionary, size_of_palette: int, fixed: Array) -> void:
	var counts := [0, 0, 0, 0, 0, 0]
	for item in a.grid:
		counts[item.color] += 1
	for color in range(size_of_palette):
		if counts[color] > 0:
			continue
		for item in a.grid:
			var previous: int = item.color
			if counts[previous] > 1 and item.id not in fixed:
				item.color = color
				counts[previous] -= 1
				counts[color] += 1
				break

static func colors(a: Dictionary) -> Array[int]:
	var available: Array[int] = []
	for item in a.grid:
		if item.color not in available:
			available.append(item.color)
	return available

static func choose(a: Dictionary) -> int:
	var available := colors(a)
	return available[random(a, available.size())] if not available.is_empty() else 0

static func can_play(a: Dictionary) -> bool:
	return not a.paused and not a.ended and a.ready_for <= 0.0 and a.stage_wait <= 0.0 and a.bubble.press <= 0.0 and a.shot.is_empty()

static func preview(a: Dictionary) -> Dictionary:
	return Grid.trace(Grid.indexed(a.grid), a.bubble.parity, Vector2(a.aim[0], a.aim[1]))

## Side-effect-free prediction for the armed special. Returns the exact cells a
## real shot would remove, so the guide and the blast share one calculation.
static func preview_outcome(a: Dictionary) -> Dictionary:
	var color: int = a.color
	if color != BOMB and color != RAINBOW:
		return {}
	if not can_play(a):
		return {}
	var route := preview(a)
	if route.cell == Grid.INVALID:
		return {}
	var outcome := plan(Grid.indexed(a.grid), a.bubble.parity, route.cell, route.contact, color)
	var direct: Array = outcome.direct.keys()
	var loose: Array = outcome.loose.keys()
	return {"kind": "bomb" if color == BOMB else "rainbow", "cell": route.cell,
		"contact": route.contact, "color": outcome.placed, "direct": direct, "loose": loose,
		"total": direct.size() + loose.size()}

static func input(a: Dictionary, aim: Vector2, fire: bool, swap: bool) -> bool:
	if a.paused or a.ended:
		return false
	if swap:
		if not can_play(a):
			return false
		var held: int = a.color
		a.color = a.next
		a.next = held
		event(a, "swap", Grid.ORIGIN, a.color, held)
		return true
	a.aim = [clampf(aim.x, 20, 460), clampf(aim.y, 56, Grid.ORIGIN.y)]
	if not fire:
		return true
	if not can_play(a):
		return false
	var route := preview(a)
	if route.cell == Grid.INVALID:
		return false
	var points: Array = []
	for point in route.points:
		points.append([point.x, point.y])
	a.shot = {"x": Grid.ORIGIN.x, "y": Grid.ORIGIN.y, "color": a.color, "windup": WINDUP,
		"points": points, "launch_aim": a.aim.duplicate(), "segment": 1, "cell": [route.cell.x, route.cell.y],
		"contact": [route.contact.x, route.contact.y]}
	a.shots += 1
	return true

static func flight(a: Dictionary, dt: float) -> void:
	var shot: Dictionary = a.shot
	if shot.windup > 0.0:
		var waiting := minf(dt, shot.windup)
		dt -= waiting
		shot.windup -= waiting
		if shot.windup > 0.0:
			return
		event(a, "shoot", Grid.ORIGIN, shot.color)
	var remaining := dt * SHOT_SPEED
	var point := Vector2(shot.x, shot.y)
	while shot.segment < shot.points.size():
		var pair: Array = shot.points[shot.segment]
		var target := Vector2(pair[0], pair[1])
		var distance := point.distance_to(target)
		if remaining < distance:
			point = point.move_toward(target, remaining)
			shot.x = point.x
			shot.y = point.y
			return
		point = target
		remaining -= distance
		shot.segment += 1
		if shot.segment < shot.points.size():
			event(a, "bounce", point, shot.color)
	a.shot = {}
	a.color = a.next
	a.next = choose(a)
	resolve(a, Vector2i(shot.cell[0], shot.cell[1]), Vector2i(shot.contact[0], shot.contact[1]), shot.color, point)

static func snapshot(board: Dictionary, cells: Dictionary, parity: int) -> Array:
	var images := []
	for cell: Vector2i in cells:
		var p := Grid.position(cell, parity)
		images.append({"x": p.x, "y": p.y, "color": board[cell].color, "gold": board[cell].get("gold", false)})
	return images

## Kept as a thin forwarder so every caller (preview, resolution, the level
## checker) goes through exactly one implementation in `s5_bubble_match.gd`.
static func plan(board: Dictionary, parity: int, cell: Vector2i, contact: Vector2i, color: int,
		roll: int = -1) -> Dictionary:
	return Match.plan(board, parity, cell, contact, color, roll)

static func loose_of(board: Dictionary, direct: Dictionary, parity: int) -> Dictionary:
	return Match.loose_of(board, direct, parity)

static func resolve(a: Dictionary, cell: Vector2i, contact: Vector2i, color: int, impact: Vector2) -> void:
	if cell == Grid.INVALID:
		finish(a, "没有空位可停靠", "blocked")
		return
	var parity: int = a.bubble.parity
	var board := Grid.indexed(a.grid)
	if not Grid.legal(cell, parity) or board.has(cell):
		finish(a, "没有空位可停靠", "blocked")
		return
	var origin := Grid.position(cell, parity)
	var roll := -1
	if color == BOMB or color == RAINBOW:
		roll = choose(a)
	var outcome := Match.plan(board, parity, cell, contact, color, roll)
	var placed: int = outcome.placed
	board[cell] = add(a, cell, placed)
	event(a, "attach", origin, placed, 0, [{"x": impact.x, "y": impact.y, "color": placed}])
	a.bubble.revision += 1
	if not outcome.direct.is_empty():
		collect(a, board, outcome.direct, outcome.loose, color, origin)
		# Endgame morning-breeze harvest: after a real multi-shot round, sweep 1-4 tedious top-row stragglers cleanly.
		if int(a.shots) >= 6 and not a.grid.is_empty() and a.grid.size() <= 4:
			var max_row := 0
			for item in a.grid:
				max_row = maxi(max_row, int(item.row))
			if max_row <= 1:
				var sweep_board := Grid.indexed(a.grid)
				var swept := snapshot(sweep_board, sweep_board, parity)
				a.grid = []
				var sweep_pts := swept.size() * DROP_POINTS
				a.score = mini(Limits.SCORE, a.score + sweep_pts)
				var prizes := 0
				for img in swept:
					prizes += int(img.gold)
				a.bubble.credit = mini(999999999, a.bubble.credit + sweep_pts + prizes * GOLD_CREDIT)
				a.bubble.max_fall = maxi(a.bubble.max_fall, swept.size())
				event(a, "fall", Vector2(240, 110), color, sweep_pts, swept)
				event(a, "breeze", Vector2(240, 130), color, swept.size())
	else:
		a.combo = 0
		a.misses += 1
		if a.misses >= MISSES_TO_PRESS:
			a.bubble.press = WARNING_TIME + PRESS_TIME
			event(a, "warn", impact)
	if a.grid.is_empty():
		a.stage_wait = CLEAR_TIME + (0.24 if not outcome.loose.is_empty() else 0.0)
		mark_cleared(a)
		event(a, "clear", Vector2(240, 172), 0, a.stage)
	elif a.bubble.press <= 0.0:
		check_line(a)
	sync_ammo(a)

static func collect(a: Dictionary, board: Dictionary, direct: Dictionary, loose: Dictionary, color: int, at: Vector2) -> void:
	var parity: int = a.bubble.parity
	var popped := snapshot(board, direct, parity)
	for cell in direct:
		board.erase(cell)
	var falling := snapshot(board, loose, parity)
	for cell in loose:
		board.erase(cell)
	a.grid = board.values()
	a.combo += 1
	a.best_combo = maxi(a.best_combo, a.combo)
	# Reward big clears (>=7) or sustained 3+ combos by relieving 1 press miss.
	if popped.size() + falling.size() >= 7 or a.combo >= 3:
		a.misses = maxi(0, int(a.misses) - 1)
	a.bubble.max_pop = maxi(a.bubble.max_pop, popped.size())
	a.bubble.max_fall = maxi(a.bubble.max_fall, falling.size())
	var matched := popped.size() * MATCH_POINTS
	var dropped := falling.size() * DROP_POINTS
	var base := matched + dropped
	var bonus := maxi(0, popped.size() - 3) * EXTRA_POINTS
	var points := roundi((base + bonus) * (100 + mini(100, (a.combo - 1) * COMBO_STEP)) / 100.0)
	a.score = mini(Limits.SCORE, a.score + points)
	var before := rank(a.bubble.credit)
	var prizes := 0
	for images in [popped, falling]:
		for image in images:
			prizes += int(image.gold)
	a.bubble.credit = mini(999999999, a.bubble.credit + base + prizes * GOLD_CREDIT)
	var energy_before: int = a.bubble.energy
	a.bubble.energy = mini(ENERGY_TARGET, energy_before + 1 + mini(3, int(a.combo) - 1) + int(popped.size() + falling.size() >= 8))
	event(a, "pop", at, color, popped.size() + falling.size(), popped)
	if not falling.is_empty():
		event(a, "fall", at, color, dropped, falling)
	event(a, "score", at, color, maxi(0, points - dropped))
	if color == BOMB or color == RAINBOW:
		event(a, "bomb" if color == BOMB else "rainbow", at, color)
	if prizes > 0:
		event(a, "gold", at, GOLD, prizes)
	if a.combo > 1:
		event(a, "combo", at, color, a.combo)
	if rank(a.bubble.credit) > before:
		event(a, "reward", at, GOLD, rank(a.bubble.credit))

## The clear ledger, kept separate so the transition and the tests use one rule.
static func mark_cleared(a: Dictionary) -> void:
	if int(a.bubble.cleared) < int(a.stage):
		a.bubble.cleared = int(a.stage)
		if a.has("cleared_count"):
			a.cleared_count += 1

static func rank(credit: int) -> int:
	return int(credit >= COIN_GOALS[0]) + int(credit >= COIN_GOALS[1])

static func legacy_equivalent(credit: int) -> int:
	# Keep historic supply IDs and achievement thresholds on their original scale.
	if credit < COIN_GOALS[0]:
		return floori(90 * float(credit) / COIN_GOALS[0])
	if credit < COIN_GOALS[1]:
		return 90 + floori(90 * float(credit - COIN_GOALS[0]) / (COIN_GOALS[1] - COIN_GOALS[0]))
	return mini(10000, 180 + credit - COIN_GOALS[1])

static func sync_ammo(a: Dictionary) -> void:
	var available := colors(a)
	if available.is_empty():
		return
	if a.bubble.energy == ENERGY_TARGET and a.next < BOMB and a.color < BOMB:
		a.next = BOMB if a.bubble.power % 2 == 0 else RAINBOW
		a.bubble.power += 1
		a.bubble.energy = 0
		event(a, "power_ready", Grid.ORIGIN, a.next)
	if a.color < BOMB and a.color not in available:
		a.color = available[random(a, available.size())]
	if a.next < BOMB and a.next not in available:
		a.next = available[random(a, available.size())]

static func descend(a: Dictionary) -> void:
	a.bubble.parity = 1 - a.bubble.parity
	a.bubble.revision += 1
	for item in a.grid:
		item.row += 1
	var available := colors(a)
	for col in range(Grid.columns(0, a.bubble.parity)):
		add(a, Vector2i(col, 0), available[random(a, available.size())])
	a.misses = 0
	event(a, "descend", Vector2(240, Grid.CEILING))

static func check_line(a: Dictionary) -> void:
	if a.grid.any(func(item): return item.row >= Grid.DANGER_ROW):
		finish(a, "泡泡触及警戒线", "line")

static func finish(a: Dictionary, reason: String, cause: String = "") -> void:
	if a.ended:
		return
	a.shot = {}
	a.ended = true
	a.won = a.stage > 1
	a.feedback = reason
	a.end_cause = cause if not cause.is_empty() else ("line" if reason.contains("警戒线") \
		else "blocked")
	a.end_for = 1.1
	event(a, "finish", Vector2(240, 170), 0, a.score)

static func tick(a: Dictionary, dt: float) -> void:
	if a.paused:
		return
	if a.ended:
		a.end_for = maxf(0.0, a.end_for - dt)
		return
	if a.ready_for > 0.0:
		a.ready_for = maxf(0.0, a.ready_for - dt)
		return
	if a.stage_wait > 0.0:
		a.stage_wait = maxf(0.0, a.stage_wait - dt)
		if a.stage_wait <= 0.0:
			if int(a.stage) >= MAX_STAGE:
				finish(a, "已达到关卡上限", "blocked")
				return
			a.stage += 1
			prepare(a)
			event(a, "stage", Vector2(240, 170), 0, a.stage)
		return
	Limits.advance(a, dt)
	if a.bubble.press > 0.0:
		var previous: float = a.bubble.press
		a.bubble.press = maxf(0.0, previous - dt)
		if previous > PRESS_TIME and a.bubble.press <= PRESS_TIME:
			descend(a)
		if a.bubble.press <= 0.0:
			check_line(a)
	elif not a.shot.is_empty():
		flight(a, dt)

static func number(value: Variant, low: float, high: float, whole: bool = false) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= low and value <= high and (not whole or int(value) == value)

static func point(value: Variant, x_min: float, x_max: float, y_min: float, y_max: float) -> bool:
	return value is Array and value.size() == 2 and number(value[0], x_min, x_max) and number(value[1], y_min, y_max)

static func valid_shot(a: Dictionary, board: Dictionary) -> bool:
	var shot: Dictionary = a.shot
	if shot.is_empty():
		return true
	if a.ended or a.bubble.press > 0.0 or a.stage_wait > 0.0 or shot.get("color") != a.color:
		return false
	if not number(shot.get("windup"), 0, WINDUP) or not point([shot.get("x"), shot.get("y")], Grid.LEFT - .001, Grid.RIGHT + .001, Grid.CEILING - .001, Grid.ORIGIN.y):
		return false
	var points: Variant = shot.get("points")
	if not points is Array or points.size() < 2 or points.size() > 6 or not number(shot.get("segment"), 1, points.size() - 1, true):
		return false
	for p in points:
		if not point(p, Grid.LEFT - .001, Grid.RIGHT + .001, Grid.CEILING - .001, Grid.ORIGIN.y):
			return false
	if Vector2(points[0][0], points[0][1]) != Grid.ORIGIN:
		return false
	for key in ["cell", "contact"]:
		var pair: Variant = shot.get(key)
		if not point(pair, -1, 10, -1, Grid.DANGER_ROW) or pair[0] != int(pair[0]) or pair[1] != int(pair[1]):
			return false
	var dest := Vector2i(shot.cell[0], shot.cell[1])
	var contact := Vector2i(shot.contact[0], shot.contact[1])
	if contact != Grid.INVALID and not board.has(contact):
		return false
	if not point(shot.get("launch_aim"), 20, 460, 56, Grid.ORIGIN.y):
		return false
	var expected := Grid.trace(board, a.bubble.parity, Vector2(shot.launch_aim[0], shot.launch_aim[1]))
	if dest != expected.cell or contact != expected.contact or points.size() != expected.points.size():
		return false
	for i in range(points.size()):
		if Vector2(points[i][0], points[i][1]).distance_to(expected.points[i]) > .002:
			return false
	var from: Vector2 = expected.points[shot.segment - 1]
	var to: Vector2 = expected.points[shot.segment]
	var moving := Vector2(shot.x, shot.y)
	return moving.distance_to(Geometry2D.get_closest_point_to_segment(moving, from, to)) < .02

static func valid(a: Dictionary) -> bool:
	if not a.bubble is Dictionary or not a.get("grid") is Array or a.grid.size() > 100:
		return false
	var b: Dictionary = a.bubble
	for spec in [["parity", 0, 1], ["revision", 1, Limits.COUNTER], ["energy", 0, ENERGY_TARGET], ["power", 0, Limits.COUNTER],
			["credit", 0, 999999999], ["max_pop", 0, 100], ["max_fall", 0, 100],
			["template", 0, Levels.SHAPES.size() - 1], ["level", 1, MAX_STAGE],
			["reached", 1, MAX_STAGE], ["cleared", 0, MAX_STAGE],
			["best_stage", 0, MAX_STAGE], ["new_best", 0, MAX_STAGE]]:
		if not number(b.get(spec[0]), spec[1], spec[2], true):
			return false
	if not number(b.get("press"), 0, WARNING_TIME + PRESS_TIME):
		return false
	if a.has("end_cause") and not a.end_cause in ["line", "time", "blocked", ""]:
		return false
	if a.misses == MISSES_TO_PRESS and b.press <= PRESS_TIME:
		return false
	var board := {}
	var ids := {}
	for item in a.grid:
		if not item is Dictionary or not number(item.get("id"), 1, a.next_id - 1, true) or ids.has(item.id):
			return false
		if not number(item.get("row"), 0, Grid.DANGER_ROW + 1, true) or not number(item.get("col"), 0, Grid.columns(item.row, b.parity) - 1, true):
			return false
		if not number(item.get("color"), 0, 5, true) or not item.get("gold") is bool or board.has(Vector2i(item.col, item.row)):
			return false
		board[Vector2i(item.col, item.row)] = item
		ids[item.id] = true
	if board.is_empty() and a.stage_wait <= 0.0 and not a.ended:
		return false
	return valid_shot(a, board)
