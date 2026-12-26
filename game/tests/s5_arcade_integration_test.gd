extends SceneTree

const Model := preload("res://scripts/garden_guard/s5_model.gd")
const Store := preload("res://scripts/garden_guard/s5_save_store.gd")
const Arcade := Model.Companion.Arcade
const Deluxe := Arcade.Deluxe
const Bubble := Deluxe.Bubble
const Marble := Deluxe.Marble
const Breakout := Deluxe.Breakout
const SkyProgress := Model.Companion.SkyProgress
const Flight := preload("res://scripts/garden_guard/sky_battle.gd")
const LEVELS := [100, 1000, 10000, 1000000]

var assertions := 0
var failures: Array[String] = []
var evidence := {}

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)

func clock_checks() -> void:
	for kind in ["play_bubble", "play_marble", "play_ball", "play_pinball"]:
		var a := Arcade.new_game(kind, 71, false)
		check(a.duration == 0.0, kind + " has no round clock")
		a.ready_for = 0.0
		a.economy_legacy = true
		a.duration = 120.0
		if kind in ["play_ball", "play_pinball"]:
			if kind == "play_ball":
				a.breakout.serve_in = 0.0
			Arcade.Deluxe.launch(a)
		if kind == "play_marble":
			# Real chain and timer logic, with the first board entering the field.
			Marble.entry_step(a, .01)
		for target: float in [120.0, 300.0, 1800.0, 1e9]:
			a.elapsed = target - .003
			a.paused = true
			Arcade.tick(a, .01)
			check(is_equal_approx(a.elapsed, target - .003), kind + " paused clock")
			a.paused = false
			Arcade.tick(a, .025)
			check(not a.ended and float(a.elapsed) > target and Arcade.valid(a),
				"%s continues through %.0f seconds" % [kind, target])
	var idle := Arcade.new_game("play_bubble", 96, false)
	idle.ready_for = 0.0
	for i in range(1801 * 60):
		Arcade.tick(idle, 1.0 / 60.0)
	check(idle.elapsed > 1800 and not idle.ended and Arcade.valid(idle), "continuous bubble clock soak")
	evidence.bubble_simulated_seconds = idle.elapsed

func continuous_physics() -> void:
	var bricks := Arcade.new_game("play_ball", 271, true)
	var pinball := Arcade.new_game("play_pinball", 841, false)
	var marble := Arcade.new_game("play_marble", 99, false)
	var sky := Flight.new(1, 332)
	# Keep the boss on screen in this test fixture. The formal battle still
	# controls its movement, hits and the player's three-hit failure.
	sky.phase = "entry"
	while sky.phase == "entry":
		sky.advance(.05, Vector2.ZERO, Vector2(45, 480))
	sky.boss_delay = 1810.0
	sky.cannon = 1810.0
	sky.drop_index = sky.config.drops.size()
	var rescues := 0
	for frame in range(60 * 1810):
		if not bricks.ended and bricks.elapsed < 1801.0:
			Breakout.move(bricks, float(bricks.ball[0]))
			if bricks.await_launch:
				Breakout.launch(bricks)
			Arcade.tick(bricks, 1.0 / 60.0)
		if not pinball.ended and pinball.elapsed < 1801.0:
			if pinball.await_launch:
				Deluxe.launch(pinball)
			for ball in pinball.pinball.balls:
				if ball.mode == "free" and ball.y >= 325.0:
					ball.y = 250.0
					ball.vy = -230.0
					rescues += 1
			Arcade.tick(pinball, 1.0 / 60.0)
		if sky.economy_seconds < 1801.0:
			sky.advance(1.0 / 60.0, Vector2.ZERO, Vector2(45, 480))
			sky.sounds.clear()
	# Advance real chain movement, then inject final-wave completion on
	# each test board to keep moving through the production ladder.
	while marble.elapsed < 1801.0 and not marble.ended:
		for block in range(8):
			Arcade.tick(marble, 2.0)
		marble.stage = Marble.waves(marble).size()
		marble.wave = marble.stage
		Marble.clear_stage(marble)
		if not Marble.next_level(marble):
			break
	check(bricks.elapsed > 1800.0 and not bricks.ended and Arcade.valid(bricks), "continuous brick physics soak")
	check(pinball.elapsed > 1800.0 and not pinball.ended and Arcade.valid(pinball), "continuous pinball physics soak")
	check(marble.elapsed > 1800.0 and not marble.ended and Arcade.valid(marble), "continuous marble ladder soak")
	check(sky.economy_seconds > 1800.0 and sky.phase == "boss" and sky.hull > 0, "continuous sky boss soak")
	evidence.continuous_physics = {"breakout": bricks.elapsed, "breakout_level": bricks.stage,
		"pinball": pinball.elapsed, "pinball_test_rescues": rescues, "marble": marble.elapsed,
		"marble_test_clears": marble.get("cleared_count", 0), "sky": sky.economy_seconds}

func high_rounds() -> void:
	for kind in ["play_bubble", "play_marble", "play_ball"]:
		for level in LEVELS:
			var model := Model.new()
			if kind == "play_ball":
				model.state.camp.breakout_checkpoint = level
			check(model.camp_goals.start_activity(kind, false, level), "%s starts %d" % [kind, level])
			var a: Dictionary = model.state.camp.activity
			a.elapsed = 1800.0
			a.shots = 20_001
			a.event_seq = 2_000_000_000
			a.next_id = 2_000_000_000
			a.score = 12_345_678
			a.combo = 1001
			a.best_combo = 1001
			a.paused = true
			var disk := Store.new()
			disk.folder = "user://arcade_integration/%s_%d" % [kind, level]
			check(disk.save(model.state), "save %s/%d %s" % [kind, level, disk.error])
			var loaded: Variant = disk.load_state()
			check(loaded is Dictionary, "reload %s/%d %s" % [kind, level, disk.error])
			if not loaded is Dictionary:
				continue
			model.state = loaded
			a = loaded.camp.activity
			check(not a.paused and a.shots == 20_001 and a.elapsed == 1800 and a.score == 12_345_678,
				"reload resumes and preserves long counters")
			a.ready_for = 0.0
			a.economy_ms = 60000.0
			a.economy_credit = 160
			match kind:
				"play_bubble":
					a.bubble.credit = 160
					a.color = Bubble.BOMB
					a.next = Bubble.RAINBOW
					a.grid.clear()
					Bubble.mark_cleared(a)
					Bubble.mark_cleared(a)
					a.stage_wait = Bubble.CLEAR_TIME
				"play_marble":
					a.stage = Marble.waves(a).size()
					a.wave = a.stage
					Marble.clear_stage(a)
					Marble.clear_stage(a)
				"play_ball":
					a.await_launch = false
					a.breakout.left = 0
					for brick in a.breakout.bricks:
						brick.hp = 0
					Breakout.step(a, .01)
			check(a.get("cleared_count") == 1, "finish count records one actual clear")
			var wallet: int = model.state.profile.coins
			check(model.camp_goals.checkpoint_activity(), "clean board checkpoints")
			var delta: int = model.state.profile.coins - wallet
			check(delta > 0 and model.camp_goals.checkpoint_activity() and model.state.profile.coins == wallet + delta,
				"a repeated checkpoint never credits twice")
			if kind == "play_marble":
				check(Marble.next_level(a) and a.level == level + 1 and a.stage == 1 and a.wave == 1,
					"marble level and wave advance independently")
			else:
				Arcade.tick(a, 1.2)
				check(a.stage == level + 1, "ladder advances past %d" % level)
				if kind == "play_bubble":
					check(a.color == Bubble.BOMB and a.next == Bubble.RAINBOW and a.combo == 1001,
						"unfired specials and the high combo survive the seam")
			check(disk.save(model.state), "save after high transition: " + disk.error)
			model.camp_goals.finish_activity()
			var result: Dictionary = model.state.camp.activity_result
			check(result.get("cleared_count") == 1 and result.get("score") == 12_345_678,
				"result keeps actual clears and large score intact")
			model.camp_goals.finish_activity()
			check(model.state.profile.coins == wallet + delta and disk.save(model.state),
				"result remains writable and protects prior payout: " + disk.error)

func old_rounds() -> void:
	for kind in ["play_bubble", "play_marble", "play_ball"]:
		var model := Model.new()
		model.camp_goals.start_activity(kind)
		var a: Dictionary = model.state.camp.activity
		a.ready_for = 0.0
		a.duration = 120.0
		a.elapsed = 120.0
		a.paused = true
		a.economy_legacy = true
		if kind == "play_bubble":
			Bubble.finish(a, "时间到", "time")
		elif kind == "play_marble":
			Marble.fail(a)
		var disk := Store.new()
		disk.folder = "user://arcade_integration/legacy_" + kind
		check(disk.save(model.state), "historical clock state is accepted: " + disk.error)
		var loaded: Variant = disk.load_state()
		check(loaded is Dictionary, "migrate old clock from disk: " + disk.error)
		if not loaded is Dictionary:
			continue
		a = loaded.camp.activity
		check(a.elapsed == 120.0 and a.duration == 0 and not a.ended and a.economy_legacy,
			"old unfinished %s preserves score eligibility and resumes" % kind)
		check(Model.normalize(model.migrate(loaded)) == Model.normalize(loaded), "migration is idempotent")
	var seeds := Model.new()
	seeds.camp_goals.start_activity_legacy("play_pea")
	seeds.state.camp.activity.elapsed = 25.0
	seeds.state.camp.activity.score = 9
	var disk := Store.new()
	disk.folder = "user://arcade_integration/legacy_seed"
	check(disk.save(seeds.state), "old seed save is readable")
	var saved: Variant = disk.load_state()
	check(saved is Dictionary and saved.camp.activity.duration == 120.0
		and saved.camp.activity.score == 9 and saved.camp.activity.elapsed == 25.0,
		"old seed score and time continue in the orchard")

func sky_checks() -> void:
	for level: int in LEVELS:
		var flight := Flight.new(level, 332)
		check(flight.config == Flight.Routes.stage(level, 332), "high route generation is deterministic")
		check(flight.config.flights.size() <= 24 and flight.config.skills.size() >= 4, "high route budgets stay bounded")
		var model := Model.new()
		model.state.camp.sky_progress = {"cleared": level - 1, "best_score": 0}
		model.camp_goals.start_activity(SkyProgress.KIND)
		var a: Dictionary = model.state.camp.activity
		check(SkyProgress.select_stage(a, level, SkyProgress.next_stage(model.state.camp)), "select high flight")
		for target: float in [120.0, 300.0, 1800.0, 1e9]:
			flight.clock = target
			flight.economy_seconds = target
			flight.advance(.025, Vector2.RIGHT, Vector2.INF)
			check(flight.phase == "waves" and flight.economy_seconds > target, "flight clock is observational")
		var disk := Store.new()
		disk.folder = "user://arcade_integration/sky_%d" % level
		check(disk.save(model.state) and disk.load_state().camp.activity.stage == level, "save and resume high route")
		flight.weapon = "laser"
		flight.power = 5
		flight.wing_count = 2
		flight.lives = 2
		check(SkyProgress.settle(model, true, 12345, flight.loadout(), 300, 60000, false), "credit one high-route clear")
		check(not SkyProgress.settle(model, true, 12345, flight.loadout(), 300, 60000, false), "repeat flight settlement rejected")
		var next := SkyProgress.launch_gear(a, level + 1, a.next_loadout)
		check(next == {"power": 5, "weapons": ["laser", "wing2"], "energy": 0, "lives": 2}
			and SkyProgress.select_stage(a, level + 1, SkyProgress.next_stage(model.state.camp), next),
			"next route preserves weapon power and carries remaining lives")

func run() -> void:
	var started := Time.get_ticks_usec()
	clock_checks()
	continuous_physics()
	high_rounds()
	old_rounds()
	sky_checks()
	var report := {"assertions": assertions, "failures": failures, "evidence": evidence,
		"seconds": (Time.get_ticks_usec() - started) / 1000000.0}
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report))
	quit(int(not failures.is_empty()))
