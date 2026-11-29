extends SceneTree

const Deluxe := preload("res://scripts/garden_guard/s5_arcade_deluxe.gd")
const Bubble := Deluxe.Bubble
const Grid := Bubble.Grid
const Levels := Bubble.Levels
const MODES := ["fixed_rainbow", "earned_only", "ordinary"]
const SAMPLES := 1000
const HIGH_LEVELS := [100, 1000, 10000, 100000, 1000000]

func _initialize() -> void:
	call_deferred("run")

func choose_shot(activity: Dictionary, aims: Array) -> Dictionary:
	var board := Grid.indexed(activity.grid)
	var parity: int = activity.bubble.parity
	var merit := -INF
	var best := {}
	var visited := {}
	for aim: Vector2 in aims:
		var route := Grid.trace(board, parity, aim)
		if route.cell == Grid.INVALID:
			continue
		var key := [route.cell, route.contact]
		if visited.has(key):
			continue
		visited[key] = true
		for swap in [false, true]:
			var color: int = activity.next if swap else activity.color
			var result := Bubble.plan(board, parity, route.cell, route.contact, color)
			var value: float = 10.0 * result.direct.size() + 12.0 * result.loose.size()
			if result.direct.is_empty():
				# Build a pair when neither available colour can clear immediately.
				for neighbor in Grid.neighbors(route.cell, parity):
					if board.has(neighbor) and int(board[neighbor].color) == color:
						value += 3.0
			value -= float(route.cell.y) * .24 + float(route.points.size() - 2) * .10
			if value > merit:
				merit = value
				best = {"aim": aim, "swap": swap, "bank": route.points.size() > 2}
	return best

func round_sample(mode: String, level: int, world: int, seed_value: int, aims: Array) -> Dictionary:
	var a := Deluxe.new_game("play_bubble", seed_value, false, level, true, world)
	var cfg := Levels.config_for(level, world)
	if mode == "fixed_rainbow" and level > 1:
		# Reproduce V2.3's opening queue and RNG consumption on the same board.
		a.rng = seed_value
		if not a.grid.is_empty():
			Bubble.random(a, maxi(1, int(a.grid.size() * .2)))
		if Levels.opening(cfg).is_empty():
			a.color = Bubble.choose(a)
		a.next = Bubble.RAINBOW
	var result := {"runs": 1, "clears": 0, "shots": 0, "specials": 0, "misses": 0, "presses": 0,
		"removed": 0, "fallen": 0, "bank_shots": 0, "max_fall": 0, "reasons": {}}
	Deluxe.tick(a, a.ready_for)
	var reason := "shot_budget"
	while not a.ended and a.stage_wait == 0.0 and int(a.shots) < 60:
		var decision := choose_shot(a, aims)
		if decision.is_empty():
			reason = "no_aim_in_sample"
			break
		if decision.swap:
			Deluxe.input(a, decision.aim, false, true)
		if mode == "ordinary":
			a.bubble.energy = 0
		var seq: int = a.event_seq
		if not Deluxe.input(a, decision.aim, true):
			reason = "input_rejected"
			break
		result.shots += 1
		result.specials += int(a.color >= Bubble.BOMB)
		result.bank_shots += int(decision.bank)
		while not a.shot.is_empty() and not a.ended:
			Deluxe.tick(a, .1)
		while float(a.bubble.press) > 0.0 and not a.ended:
			Deluxe.tick(a, .1)
		var popped := false
		for event in a.events:
			if int(event.seq) <= seq:
				continue
			match event.kind:
				"pop":
					popped = true
					result.removed += event.balls.size()
				"fall":
					result.fallen += event.balls.size()
					result.max_fall = maxi(result.max_fall, event.balls.size())
				"descend": result.presses += 1
		result.misses += int(not popped)
	if a.stage_wait > 0.0:
		result.clears = 1
	elif a.ended:
		result.reasons[a.get("end_cause", "unknown")] = 1
	else:
		result.reasons[reason] = 1
	return result

func accumulate(table: Dictionary, key: String, sample: Dictionary) -> void:
	var row: Dictionary = table.get_or_add(key, {})
	for metric in sample:
		if metric == "reasons":
			var reasons: Dictionary = row.get_or_add(metric, {})
			for reason in sample.reasons:
				reasons[reason] = int(reasons.get(reason, 0)) + int(sample.reasons[reason])
		elif metric == "max_fall":
			row[metric] = maxi(int(row.get(metric, 0)), int(sample[metric]))
		else:
			row[metric] = int(row.get(metric, 0)) + int(sample[metric])

func run() -> void:
	var started := Time.get_ticks_usec()
	var aims := Levels.aim_points(23)
	var trials := {}
	var failures := []
	var assertions := 0
	for i in range(SAMPLES):
		var band := i % 5
		var step := int(i / 5.0)
		var level: int = [1 + step % 5, 6 + step % 5, 11 + step % 10, 21 + step % 30,
			HIGH_LEVELS[step % HIGH_LEVELS.size()]][band]
		var world := 8173 + int(step / 2.0) * 691
		var seed_value := 24013 + i * 11887
		var cfg := Levels.config_for(level, world)
		var template := Levels.shape_of(cfg)
		for mode in MODES:
			var sample := round_sample(mode, level, world, seed_value, aims)
			var rows: Dictionary = trials.get_or_add(mode, {})
			accumulate(rows, "total", sample)
			accumulate(rows, "band/%s" % ["1-5", "6-10", "11-20", "21-50", "100+"][band], sample)
			accumulate(rows, "template/" + template, sample)
			if level <= 5:
				accumulate(rows, "level/%d" % level, sample)
			assertions += 1
			if sample.shots <= 0 or sample.reasons.has("input_rejected"):
				failures.append("invalid shot sequence %s/%d/%d" % [mode, level, i])
			if mode == "ordinary":
				assertions += 1
				if sample.specials != 0:
					failures.append("special leaked into ordinary control %d" % i)
	for rows in trials.values():
		for row in rows.values():
			row.clear_rate = float(row.clears) / row.runs
			row.special_rate = float(row.specials) / maxi(1, row.shots)
			for metric in ["shots", "misses", "presses", "removed", "fallen"]:
				row["mean_" + metric] = float(row[metric]) / row.runs
	var report := {"assertions": assertions, "failures": failures, "results": trials,
		"seconds": (Time.get_ticks_usec() - started) / 1000000.0}
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	for mode in MODES:
		print(mode, ": ", trials[mode].total)
	quit(int(not failures.is_empty()))
