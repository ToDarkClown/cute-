extends "res://tests/s7_2_mechanics_test.gd"
## Controlled first-wave runs, separate from the playable-strategy evidence.

const Clock := preload("res://scripts/garden_guard/battle_clock.gd")

func observe_tick(model: RefCounted, births: Array) -> bool:
	var battle: Dictionary = model.state.battle
	if battle.phase != "battle":
		return false
	var first_id: int = battle.next_id
	var tick: int = battle.tick
	model.tick()
	for enemy in battle.enemies:
		if enemy.id < first_id:
			continue
		var gap := INF
		var position: Vector2 = model.enemy_position(enemy)
		for earlier in battle.enemies:
			if earlier.id < enemy.id:
				gap = minf(gap, position.distance_to(model.enemy_position(earlier)))
		births.append({"tick": tick, "actor": enemy.actor, "lane": enemy.lane,
			"nearest_px": snappedf(gap, .01) if is_finite(gap) else null})
	return true

func formation_run(level: Dictionary, multiplier: int, reload: bool = false) -> Dictionary:
	var model := Model.new()
	if not level.is_empty():
		model.campaign.cached_levels.G099 = level.duplicate(true)
	check(model.start_campaign_preview("G099", false, false, "C"), "start G099")
	check(model.place("bigmouth", 5) and model.start_wave(), "start first wave")
	var expected: int = model.wave_queue().size()
	var clock := Clock.new()
	var births := []
	var battle: Dictionary = model.state.battle
	var restored := false
	for frame in range(2400):
		if battle.phase != "battle" or battle.spawn_cursor == expected:
			break
		clock.advance(.05, multiplier, observe_tick.bind(model, births))
		if reload and not restored and battle.spawn_cursor >= 3:
			restored = true
			var frozen := battle.duplicate(true)
			model = roundtrip(model, "formation")
			battle = model.state.battle
			check(battle.balance_level == frozen.balance_level and battle.tick == frozen.tick
				and battle.spawn_cursor == frozen.spawn_cursor, "authored timing and spawn cursor survive reload")
	check(battle.spawn_cursor == expected and births.size() == expected, "exactly one spawn per queue entry")
	return {"speed": multiplier, "reloaded": restored, "births": births,
		"closer_than_32_px": births.filter(func(row): return row.nearest_px != null and row.nearest_px < 32.0).size()}

func test_split(candidate: Dictionary) -> void:
	var model := Model.new()
	model.campaign.cached_levels.G099 = candidate
	check(model.start_campaign_preview("G099"), "split fixture start")
	model.place("bigmouth", 5)
	model.start_wave()
	var battle: Dictionary = model.state.battle
	model.combat.spawn({"enemy": "sprout_slime", "lane": 0, "distance": 0.0})
	battle.enemies.back().hp = 0
	model.combat.departures()
	check(battle.pending.size() == 2 and battle.pending[1].distance - battle.pending[0].distance == 16.0,
		"split children have distinct locations even at distance zero")
	var resumed := roundtrip(model, "split")
	check(Model.Campaign.norm(resumed.state.battle.pending) == Model.Campaign.norm(battle.pending),
		"pending split timing and spacing survive reload")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		quit(2)
		return
	args.remove_at(args.find("--test-user"))
	if args.size() < 1 or args.size() > 2:
		quit(2)
		return
	var catalog := Model.Campaign.new()
	var candidate := Model.Campaign.read_json(args[1]) if args.size() == 2 else catalog.level("G099")
	if candidate.get("id", "") != "G099":
		quit(2)
		return
	var baseline := formation_run({}, 1)
	var normal := formation_run(candidate, 1)
	var double_speed := formation_run(candidate, 2)
	var triple_speed := formation_run(candidate, 3, true)
	check(normal.births == double_speed.births and normal.births == triple_speed.births,
		"1×, 2×, 3× and resume have identical birth ticks and positions")
	test_split(candidate)
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures,
		"baseline": baseline, "normal": normal, "double": double_speed, "triple": triple_speed}, "\t"))
	output.close()
	quit(0 if failures.is_empty() else 1)
