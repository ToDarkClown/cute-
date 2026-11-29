extends SceneTree
## Batch acceptance for the endless 弹球消砖 ladder: 1000+ generated boards,
## determinism, specials, difficulty caps and the safety checks.

const Levels = preload("res://scripts/garden_guard/breakout_levels.gd")
const Data = preload("res://scripts/garden_guard/breakout_catalog.gd")
const Rules = preload("res://scripts/garden_guard/breakout_rules.gd")
const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Deluxe = Arcade.Deluxe
const Progress = preload("res://scripts/garden_guard/s5_progress.gd")

const WORLD := 987654321
var failures: Array[String] = []
var assertions := 0
var report := {}

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error(message)

func run() -> void:
	agreement()
	handmade()
	catalogue()
	specials()
	seed_range()
	rules_endless()
	endless_clock()
	ladder_lives()
	anti_stall()
	var args := OS.get_cmdline_user_args()
	var path: String = args[0] if not args.is_empty() else "user://breakout_levels.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	report.assertions = assertions
	report.failures = failures
	if file != null:
		file.store_string(JSON.stringify(report, "  "))
	print(JSON.stringify(report))
	quit(int(not failures.is_empty()))

func agreement() -> void:
	check(Rules.FIELD == Levels.FIELD, "Levels and rules agree on the felt rect")
	check(Rules.ORIGIN == Levels.ORIGIN, "Levels and rules agree on the grid origin")
	check(Rules.CELL == Levels.CELL, "Levels and rules agree on the cell pitch")
	check(Rules.BRICK_SIZE == Levels.BRICK, "Levels and rules agree on the crate size")
	check(Data.TIERS == Arcade.GOALS["play_ball"], "Coin tiers mirror the arcade economy")
	check(Data.TIER_COINS == Progress.ARCADE_COINS, "Coin payouts mirror the arcade economy")

func handmade() -> void:
	var expected := ["初次丰收", "水果小径", "木箱宝藏", "连锁丰收", "丰收挑战"]
	for stage in range(1, 6):
		var cfg := Levels.config_for(stage, WORLD)
		var verdict := Levels.validate(cfg)
		check(bool(verdict.ok), "Handcrafted stage %d is legal: %s" % [stage, verdict.reasons])
		check(str(cfg.name) == expected[stage - 1], "Handcrafted stage %d keeps its name" % stage)
		check(str(cfg.drop) in Data.POWERS, "Handcrafted stage %d grants a real drop" % stage)
		check(_lucky(cfg) >= 1, "Handcrafted stage %d guarantees a lucky crate" % stage)
	var rows1: Array = Levels.config_for(1, WORLD).rows
	check(rows1.size() == 3, "The first board stays a three-row welcome")

func catalogue() -> void:
	var names := {}
	var shapes := {}
	var fallbacks := 0
	var total := 0
	var hp_by_band := {1: [], 2: [], 3: [], 4: []}
	var worst_bricks := 0
	var worst_hp := 0
	var t0 := Time.get_ticks_usec()
	# 1000 consecutive generated boards plus isolated far-future ones.
	for i in range(1000):
		var stage := 6 + i
		var cfg := Levels.config_for(stage, WORLD)
		total += 1
		if bool(cfg.fallback):
			fallbacks += 1
		var verdict := Levels.validate(cfg)
		check(bool(verdict.ok), "Stage %d is legal: %s" % [stage, verdict.reasons])
		var info: Dictionary = cfg.stats
		worst_bricks = maxi(worst_bricks, int(info.total))
		worst_hp = maxi(worst_hp, int(info.hp))
		check(int(info.bricks) >= Levels.MIN_BRICKS, "Stage %d is not empty" % stage)
		check(int(info.total) <= Levels.MAX_BRICKS, "Stage %d respects the crate cap" % stage)
		check(int(info.hp) <= Levels.MAX_HP, "Stage %d respects the durability cap" % stage)
		check(int(info.granite) <= Levels.MAX_GRANITE, "Stage %d respects the stone cap" % stage)
		check(_lucky(cfg) <= 2, "Stage %d never floods lucky crates" % stage)
		var band := 1 if stage <= 15 else 2 if stage <= 30 else 3 if stage <= 100 else 4
		hp_by_band[band].append(int(info.hp))
		var key := "\n".join(PackedStringArray(cfg.rows))
		shapes[key] = int(shapes.get(key, 0)) + 1
		names[str(cfg.name)] = int(names.get(str(cfg.name), 0)) + 1
	for stage in [1500, 3000, 6000, 9999]:
		var cfg := Levels.config_for(stage, WORLD)
		total += 1
		check(bool(Levels.validate(cfg).ok), "Far stage %d is legal" % stage)
		check(int(cfg.stats.hp) <= Levels.MAX_HP, "Far stage %d stays capped" % stage)
	var us := Time.get_ticks_usec() - t0
	check(total >= 1000, "At least a thousand boards were generated this run")
	check(fallbacks <= 4, "Only a handful of boards needed the safe fallback (%d)" % fallbacks)
	# Difficulty must plateau, not run away.
	var low := _mean(hp_by_band[1])
	var high := _mean(hp_by_band[4])
	check(high <= low * 1.9 + 6.0, "Late boards plateau instead of scaling forever")
	check(names.size() >= 20, "The name pool keeps boards from looking identical")
	# Neighbouring boards differ in shape.
	var repeats := 0
	for i in range(1000):
		var a := Levels.config_for(6 + i, WORLD)
		var b := Levels.config_for(7 + i, WORLD)
		if a.rows == b.rows:
			repeats += 1
	check(repeats <= 6, "Consecutive boards rarely repeat a layout (%d)" % repeats)
	report.boards = total
	report.fallbacks = fallbacks
	report.generate_us = us
	report.worst_bricks = worst_bricks
	report.worst_hp = worst_hp
	report.unique_shapes = shapes.size()
	report.names = names.size()

func specials() -> void:
	var gold := 0
	var blast := 0
	var multiball := 0
	for stage in range(10, 205, 5):
		var cfg := Levels.config_for(stage, WORLD)
		match str(cfg.special):
			"gold":
				gold += 1
				var plain := Levels.config_for(stage, WORLD + 1)
				check(int(cfg.stats.special) >= 4 or str(cfg.template) != str(plain.template),
					"Gold stage %d is visibly richer" % stage)
			"blast":
				blast += 1
				check(_count(cfg, "X") >= 2, "Blast stage %d carries explosives" % stage)
			"multiball":
				multiball += 1
				check(_lucky(cfg) >= 2, "Multiball stage %d offers two lucky crates" % stage)
			_:
				check(false, "Stage %d should be special" % stage)
		check(bool(Levels.validate(cfg).ok), "Special stage %d is legal" % stage)
	check(gold >= 5 and blast >= 5 and multiball >= 4,
		"The three special boards rotate (%d/%d/%d)" % [gold, blast, multiball])
	for stage in [6, 7, 8, 9, 11, 12, 13, 14]:
		check(str(Levels.config_for(stage, WORLD).special).is_empty(),
			"Stage %d is a normal board" % stage)

## Seeds come from a 32-bit stream: half of them are above the signed range.
func seed_range() -> void:
	for seed_value in [1, 93, 0x7fffffff, 0x80000000, 0xffffffff, 4220400047]:
		for stage in [1, 6, 30, 1000]:
			var a := Deluxe.new_game("play_ball", seed_value, false, stage)
			Deluxe.tick(a, .3)
			check(Deluxe.valid(a), "Seed %d on stage %d stays valid" % [seed_value, stage])
			check(int(a.level_seed) == seed_value, "Seed %d is kept for reproduction" % seed_value)
			check(a.breakout.bricks.size() == _bricks(Levels.config_for(stage, seed_value)),
				"Seed %d reproduces its board on stage %d" % [seed_value, stage])

func rules_endless() -> void:
	for stage in [6, 15, 30, 100, 1000]:
		var a := Deluxe.new_game("play_ball", 77, false, stage)
		Deluxe.tick(a, .5)
		check(Deluxe.valid(a), "Stage %d state passes the arcade validator" % stage)
		check(a.duration == 0.0, "Stage %d has no round clock" % stage)
		check(a.breakout.bricks.size() == _bricks(Levels.config_for(stage, 77)),
			"Stage %d builds its generated board" % stage)
		check(a.stage == stage, "A run can start on stage %d" % stage)
		# Clearing every crate opens the next board instead of ending the run.
		Deluxe.launch(a)
		check(Deluxe.valid(a), "Stage %d accepts a serve" % stage)
		for b in a.breakout.bricks:
			while b.hp > 0:
				Rules.damage_impact(a, b, Vector2.UP, 1)
		check(a.breakout.left == 0 and not a.ended, "Stage %d clears without ending" % stage)
		Deluxe.tick(a, .7)
		check(a.stage == stage + 1 and not a.ended, "Stage %d rolls into %d" % [stage, stage + 1])
		check(Deluxe.valid(a), "Stage %d transition stays valid" % stage)
		check(a.lives == 3, "Clearing a board never refunds lives")

func endless_clock() -> void:
	var a := Deluxe.new_game("play_ball", 5, false, 8)
	Deluxe.tick(a, .5)
	Deluxe.launch(a)
	for i in range(40):
		Deluxe.tick(a, 1.0)
	check(not a.ended, "Ten minutes of play never runs out a clock")
	check(a.elapsed > 30.0, "The run clock keeps counting for drops")
	check(Deluxe.valid(a), "Long runs stay valid")
	a.score = 12000
	check(Deluxe.valid(a), "Scores may pass the old four-digit cap")

func ladder_lives() -> void:
	var a := Deluxe.new_game("play_ball", 11, false, 6)
	Deluxe.tick(a, .5)
	Deluxe.launch(a)
	var ball: Dictionary = a.breakout.balls[0]
	Rules.apply_power(a, "triple", Rules.serve_point(a))
	check(a.breakout.balls.size() >= 2, "Triple really adds balls")
	# Drop one of several balls: the life counter must not move.
	ball = a.breakout.balls[0]
	ball.x = 240.0
	ball.y = Rules.FIELD.end.y + 9
	Deluxe.tick(a, .05)
	check(a.lives == 3, "Losing one of several balls costs no life")
	for remaining in a.breakout.balls.duplicate():
		remaining.x = 240.0
		remaining.y = Rules.FIELD.end.y + 9
	Deluxe.tick(a, .05)
	check(a.lives == 2 and a.await_launch, "The last ball costs exactly one life")
	check(Deluxe.valid(a), "Multi-ball life loss stays valid")

func anti_stall() -> void:
	var a := Deluxe.new_game("play_ball", 3, false, 9)
	Deluxe.tick(a, .5)
	Deluxe.launch(a)
	var keep: Dictionary = a.breakout.bricks[0]
	for b in a.breakout.bricks:
		if b.id != keep.id:
			while b.hp > 0:
				Rules.damage_impact(a, b, Vector2.UP, 1)
	check(a.breakout.left == 1 and not a.breakout.assist, "One crate left, no help yet")
	# Keep the ball alive but away from the crate.
	for i in range(420):
		for ball in a.breakout.balls:
			ball.x = 60.0
			ball.y = 200.0
			ball.vx = 12.0
			ball.vy = 4.0
		Deluxe.tick(a, .05)
	check(a.breakout.assist, "A long stall with one crate left turns the helper on")
	check(a.breakout.left == 1, "The helper never removes the last crate")
	check(Deluxe.valid(a), "Assisted play stays valid")

func _mean(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for v in values:
		total += float(v)
	return total / values.size()

func _lucky(cfg: Dictionary) -> int:
	var count := 0
	for row in cfg.rows:
		count += String(row).count("L")
	return count

func _count(cfg: Dictionary, type: String) -> int:
	var count := 0
	for row in cfg.rows:
		count += String(row).count(type)
	return count

func _bricks(cfg: Dictionary) -> int:
	var count := 0
	for row in cfg.rows:
		count += String(row).length() - String(row).count(".")
	return count
