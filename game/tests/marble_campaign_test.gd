extends SceneTree
## Endless-ladder integration tests: save round trip, level progress, single
## payout, legacy migration and a bounded generation stress run.
## Run: godot --headless --path game -s tests/marble_campaign_test.gd -- <report.json>

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Marble = preload("res://scripts/garden_guard/s5_marble.gd")
const Levels = preload("res://scripts/garden_guard/s5_procedural_levels.gd")
const MarbleLevels = preload("res://scripts/garden_guard/s5_marble_levels.gd")
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")

var assertions := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error(message)

func pump(a: Dictionary, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		var step := minf(left, 1.0 / 60.0)
		Marble.tick(a, step)
		left -= step

## A real model, a real save store and the real cabinet rules.
func test_round_trip() -> void:
	var m := Model.new()
	m.start_mission()
	m.state.mode = "pet"
	check(m.camp_goals.start_activity("play_marble"), "the cabinet starts")
	var a: Dictionary = m.state.camp.activity
	var world := int(a.get("world_seed", 0))
	check(world > 0, "a fresh save receives a world seed")
	check(int(m.state.camp.get("arcade_seed", 0)) == world, "the world seed is written into the save")
	a.ready_for = 0.0
	pump(a, 0.5)
	var store := Store.new()
	store.folder = "user://marble_campaign"
	check(store.save(m.state), "a live level saves: " + store.error)
	var loaded: Variant = store.load_state()
	check(loaded != null, "the save loads back")
	if loaded != null:
		var restored: Dictionary = loaded.camp.activity
		check(int(restored.level) == int(a.level), "the level survives a save")
		check(int(restored.stage) == int(a.stage), "the wave survives a save")
		check((restored.marble_cfg.get("track") as Array).size() == (a.marble_cfg.get("track") as Array).size(),
			"the generated map survives a save")
		check(MarbleLevels.validate(restored.marble_cfg).ok, "the restored map still passes validation")
		check(restored.marble_cfg.get("gen") == MarbleLevels.GEN_VERSION, "the generator version survives a save")
		check(Arcade.valid(restored), "the restored round validates")
	# Progress: clearing level 3 queues level 4 and records the best.
	var camp: Dictionary = m.state.camp
	Levels.note(camp, "play_marble", 3, true)
	check(int(Levels.progress(camp, "play_marble").level) == 4, "clearing level 3 queues level 4")
	check(int(Levels.progress(camp, "play_marble").best) == 3, "the best cleared level is level 3")
	m.camp_goals.stop_activity()
	check(m.camp_goals.start_activity("play_marble"), "the cabinet restarts")
	var b: Dictionary = m.state.camp.activity
	check(int(b.level) == 4, "the restarted round resumes on the saved level")
	check(int(b.level) == int(Levels.progress(camp, "play_marble").level), "the round follows the save")
	# A failed level keeps the same number and never lowers the record.
	b.ready_for = 0.0
	b.marble.beads[0].s = float(b.marble.length) - 1.0
	pump(b, 0.4)
	check(b.ended and b.hold_result, "hitting the hollow holds the result")
	b.end_for = 0.0
	b.economy_credit = 120
	b.economy_ms = 60000.0
	var checkpoint_wallet: int = m.state.profile.coins
	m.camp_goals.activity_tick(0.02)
	var earned: int = m.camp_goals.Registry.quote(b.kind, 120, 60000)
	check(m.state.profile.coins == checkpoint_wallet + earned and b.economy_checkpoint.marker == "retry/1",
		"the failed attempt pays through its V3 checkpoint")
	check(not m.state.camp.activity.is_empty(), "a held result does not settle behind the player")
	check(int(Levels.progress(camp, "play_marble").level) == 4, "a failed level is still the next level")
	var wallet: int = m.state.profile.coins
	m.camp_goals.finish_activity()
	var paid: int = int(m.state.profile.coins) - wallet
	check(paid == 0, "exit preserves the paid checkpoint, paid " + str(paid))
	m.camp_goals.finish_activity()
	check(m.state.profile.coins == wallet + paid, "a second settle cannot pay again")

## A round written by the previous build has no level configuration; it must be
## adopted on the next tick instead of being rejected or crashing.
func test_legacy_round() -> void:
	var legacy := {
		"version": 4, "kind": "play_marble", "elapsed": 12.0, "duration": 120.0, "score": 240,
		"paused": false, "easy": false, "rng": 12345, "aim": [240.0, 90.0], "shot": {},
		"color": 0, "next": 1, "cooldown": 0.0, "feedback": "", "feedback_for": 0.0,
		"ended": false, "won": false, "shots": 3, "misses": 0, "stage": 2, "ready_for": 0.0,
		"stage_wait": 0.0, "end_for": 0.0, "event_seq": 0, "events": [], "next_id": 1,
		"combo": 0, "best_combo": 0, "lives": 3, "await_launch": false,
		"chain": [], "chain_ids": [], "progress": 0.0,
		"marble": {"track": "moss_loop", "beads": [], "speed": 18.0, "colors": 4, "pending": 0,
			"freeze": 0.0, "retro": 0.0, "retro_left": 0.0, "settle": 0.0, "queue": [],
			"danger": 0.0, "warned": false, "tint": 0, "special_cd": 0.0, "clock": 0.0,
			"absorb": 0.0, "impact": 0.0, "shots_since": 0, "retry": -1, "entry": 0.0, "length": 1096.0,
			"entry_speed": 0.0, "entry_target": 0.0, "entry_queue": [], "move_speed": 0.0}
	}
	check(Marble.valid(legacy), "an old round without a level config still validates")
	Marble.adopt(legacy)
	check(legacy.has("marble_cfg") and Marble.valid(legacy), "an old round is adopted into the ladder")
	check(int(legacy.level) == 2 and int(legacy.score) == 240, "adoption keeps the old stage and score")

## 1000 generated levels: every one must be legal and reproducible.
func test_stress() -> Dictionary:
	var world := 20261127
	var start := Time.get_ticks_msec()
	var reasons := {}
	var fallbacks := 0
	var attempts := 0
	var first_pass := 0
	var worst := {"time": 999.0, "level": 0}
	for level in range(11, 1011):
		var cfg := MarbleLevels.config_for(level, world)
		var verdict := MarbleLevels.validate(cfg)
		attempts += int(cfg.get("attempts", 1))
		if int(cfg.get("attempts", 1)) == 1:
			first_pass += 1
		if cfg.get("fallback", false):
			fallbacks += 1
		if not verdict.ok:
			for reason in verdict.reasons:
				reasons[reason] = int(reasons.get(reason, 0)) + 1
		var time := MarbleLevels.play_time(cfg)
		if time < float(worst.time):
			worst = {"time": time, "level": level}
	var elapsed := Time.get_ticks_msec() - start
	check(reasons.is_empty(), "every generated level is legal: " + str(reasons))
	check(fallbacks <= 5, "the fallback ladder is rarely used, used " + str(fallbacks))
	check(float(worst.time) >= 10.0, "every level leaves at least ten seconds of play")
	# Extremes and determinism.
	for level in [1, 5, 6, 7, 10000, 99999]:
		var cfg := MarbleLevels.config_for(level, world)
		check(MarbleLevels.valid(cfg), "level " + str(level) + " is structurally valid")
		check(not MarbleLevels.validate(cfg).reasons.any(func(r): return r in ["out_of_bounds", "self_overlap"]),
			"level " + str(level) + " has no broken geometry")
	for world_test in [0, 1, 2147483647]:
		var cfg := MarbleLevels.config_for(37, world_test)
		var again := MarbleLevels.config_for(37, world_test)
		check(cfg.track == again.track, "level 37 is stable for world " + str(world_test))
	return {"levels": 1000, "first_pass": first_pass, "attempts": attempts,
		"fallbacks": fallbacks, "ms": elapsed, "worst_time": worst.time, "worst_level": worst.level}

## A scripted player clears one whole level through the real input path.
func test_full_level() -> void:
	var a: Dictionary = Arcade.new_game("play_marble", 5, false, 1, 20261127)
	a.ready_for = 0.0
	var guard := 0
	while not a.get("level_done", false) and not a.ended and guard < 6000:
		guard += 1
		var beads: Array = a.marble.beads
		if beads.is_empty():
			pump(a, 0.05)
			continue
		var data := Marble.track_data(a)
		# Aim at the first bead that already has a partner behind it.
		var target := -1
		for i in range(beads.size()):
			if i + 1 < beads.size() and beads[i].color == beads[i + 1].color:
				target = i
				break
		if target < 0:
			pump(a, 0.1)
			continue
		a.color = int(beads[target].color)
		Marble.input(a, Marble.Track.point_at(data, float(beads[target].s)), true)
		var flying := 0
		while not a.shot.is_empty() and flying < 400:
			Marble.tick(a, 1.0 / 120.0)
			flying += 1
		pump(a, 0.22)
	check(guard < 6000, "the scripted level terminates")
	check(a.get("level_done", false) or a.ended, "the scripted level reaches a result")
	check(a.score > 0, "the scripted level scores something")

func run() -> void:
	test_round_trip()
	test_legacy_round()
	test_full_level()
	var stress := test_stress()
	var path := ""
	if OS.get_cmdline_user_args().size() > 0:
		path = OS.get_cmdline_user_args()[0]
	if not path.is_empty():
		var report := FileAccess.open(path, FileAccess.WRITE)
		report.store_string(JSON.stringify({"assertions": assertions, "failures": failures,
			"stress": stress}, "\t"))
		report.close()
	print("S5 marble campaign: ", assertions, " checks, ", failures.size(), " failures, stress=", stress)
	quit(0 if failures.is_empty() else 1)
