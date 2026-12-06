extends SceneTree

const Model := preload("res://scripts/garden_guard/model.gd")
const Store := preload("res://scripts/garden_guard/save_store.gd")
const Balance := preload("res://scripts/garden_guard/s5_balance.gd")
const Clock := preload("res://scripts/garden_guard/battle_clock.gd")
const RouteUpgrades := preload("res://scripts/garden_guard/s5_route_upgrades.gd")
const Objectives := preload("res://scripts/garden_guard/s7_2_battle_ui.gd")

var assertions := 0
var failures := []
var evidence := {}

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		printerr(message)

func nearest(model: RefCounted, pad: int, lane: int) -> Vector2:
	var closest := Vector2(0, INF)
	for distance in range(8, int(model.path_length(lane)) - 24, 3):
		var gap: float = model.pad_position(pad).distance_to(model.enemy_position({"lane": lane, "distance": distance}))
		if gap < closest.y:
			closest = Vector2(distance, gap)
	return closest

func spawn(model: RefCounted, actor: String, lane: int, distance: float, elite := false, boss := false) -> Dictionary:
	model.combat.spawn({"enemy": actor, "lane": lane, "distance": distance, "elite": elite, "boss": boss})
	return model.state.battle.enemies.back()

func checkpoint(model: RefCounted, name: String) -> Dictionary:
	var store := Store.new()
	store.folder = "user://s7-3c-" + name
	check(store.save(model.state), name + " disk save: " + store.error)
	var loaded: Variant = store.load_state()
	check(loaded is Dictionary, name + " disk load: " + store.error)
	return loaded if loaded is Dictionary else {}

func charge_fixture(revision: String) -> void:
	var model := Model.new()
	check(model.start_campaign_preview("G250", false, false, "F", {"block_rules": revision}), revision + " preview")
	var b: Dictionary = model.state.battle
	var appearance := Objectives.boss_appearance(model.level())
	var lane: int = appearance.lane
	var pad := 0
	for i in range(1, b.route.pads.size()):
		if nearest(model, i, lane).y < nearest(model, pad, lane).y:
			pad = i
	var point := nearest(model, pad, lane)
	if revision == Balance.MULTI_BLOCK:
		b.upgrades = ["double_block"]
		b.form = "bigmouth_bastion"
	check(model.place("bigmouth", pad), revision + " legal deployment")
	var guard: Dictionary = b.guardians[0]
	b.wave = appearance.wave - 1
	check(model.start_wave(), revision + " start boss wave")
	b.spawn_cursor = model.wave_queue().size()
	var normal := spawn(model, "slime", lane, point.x)
	model.combat.block_enemies()
	var boss_spawn: Dictionary = model.wave_queue().filter(func(entry): return entry.get("boss", false))[0]
	var boss := spawn(model, boss_spawn.enemy, lane, point.x + 2.0, false, true)
	boss.boss.active_until = 80
	boss.boss.ready = 90
	guard.cooldown = 100
	var saved := checkpoint(model, revision)
	if saved.is_empty():
		return
	var states := []
	var expected_single := revision == Balance.SINGLE_BLOCK
	for rate in [1.0, 2.0, 3.0]:
		for input in [model.state.duplicate(true), saved]:
			var playback := Model.new()
			playback.state = input.duplicate(true)
			var battle: Dictionary = playback.state.battle
			var clock := Clock.new()
			clock.advance(.05 / rate, rate, func(): playback.tick(); return true)
			var continued := Objectives.lived_boss(battle)
			check(not continued.is_empty(), revision + " charge survives the fixture")
			if continued.is_empty():
				return
			var after_guard: Dictionary = battle.guardians[0]
			var impact: int = guard.hp - after_guard.hp
			if expected_single:
				check(continued.target == -1 and continued.distance > boss.distance and continued.boss.active_until == 80
					and impact == 0 and battle.enemies[0].target == guard.id, "Full slot preserves boss charge and occupant")
				var defeated: Dictionary = battle.enemies[0]
				var finisher: Dictionary = playback.combat.action(after_guard.id, defeated.id, defeated.hp + 10,
					"bigmouth", "normal")
				check(playback.combat.apply_attack(finisher, {}) > 0 and defeated.hp == 0,
					"Combat damage kills the occupant")
				clock.advance(.05 / rate, rate, func(): playback.tick(); return true)
				check(continued.target == guard.id and continued.boss.active_until == -1 and after_guard.hp < guard.hp,
					"Next tick picks up charging boss after the kill and settles one impact")
			else:
				check(continued.target == guard.id and continued.boss.active_until == -1 and impact > 0
					and battle.enemies[0].target == guard.id, "Legacy guard still intercepts both units")
			for unused in range(int(6 / rate)):
				clock.advance(.050001, rate, func(): playback.tick(); return true)
			states.append(Model.normalize(battle))
	check(states.all(func(state): return state == states[0]), revision + " live and disk combat agree at 1x, 2x and 3x")
	evidence[revision] = {"capacity": model.stats("bigmouth").block,
		"damage": guard.hp - states[0].guardians[0].hp, "occupant": normal.id, "boss": boss.id,
		"timeline": states[0].report.mechanics}
	model.state = saved
	var legacy_stats: Dictionary = model.stats("bigmouth")
	if not expected_single:
		model.state.profile.growth_ranks = {"front_guard": 2}
		model.state.profile.tree = ["nurture", "commands"]
	check(model.start_mission(false, "G250", "", false, true) and Balance.block_rules_revision(model) == revision
		and model.stats("bigmouth") == legacy_stats, revision + " retry keeps snapshot stats")
	if not expected_single:
		check(model.state.battle.form == "bigmouth_bastion" and model.state.battle.upgrades == ["double_block"],
			"Legacy retry preserves the previously selected upgrades")
		check(model.state.battle.tree == b.tree and model.state.battle.tool_capacity == b.tool_capacity
			and model.state.battle.food == b.balance_level.initial_food,
			"Legacy retry uses the original tree for opening food and command capacity")
		model.trial_block_rules = ""
		check(model.start_mission(false, "G250") and Balance.single_block(model)
			and model.state.battle.upgrades.is_empty() and model.state.battle.form.is_empty(),
			"Fresh expedition uses single block and clears past choices")

func crossing_fixture() -> void:
	var model := Model.new()
	check(model.start_campaign_preview("G099", false, false, "F"), "G099 crossing preview")
	var b: Dictionary = model.state.battle
	var pad := -1
	for i in range(b.route.pads.size()):
		if nearest(model, i, 0).y < 88 and nearest(model, i, 1).y < 88:
			pad = i
			break
	check(pad >= 0, "Shared pad covers two actual lanes")
	if pad < 0:
		return
	var point := nearest(model, pad, 0)
	var other := nearest(model, pad, 1)
	var second_pad := -1
	for i in range(b.route.pads.size()):
		if i != pad and nearest(model, i, 1).y < 85:
			second_pad = i
			break
	var placed := second_pad >= 0 and model.place("bigmouth", pad)
	check(placed, "Place defender at shared reach")
	if not placed:
		return
	var first_guard: Dictionary = b.guardians[0]
	var base: Dictionary = model.stats("bigmouth")
	b.upgrades = ["double_block"]
	b.form = "bigmouth_bastion"
	check(model.stats("bigmouth") == base and base.block == 1, "Excluded options cannot exceed the cap or lower attack")
	b.upgrades.clear()
	b.form = ""
	b.form = "bigmouth_counter"
	check(model.stats("bigmouth").block == 1 and model.stats("bigmouth").hp == base.hp + 8,
		"Counter keeps its health benefit under the cap")
	b.form = ""
	var excluded := true
	for seed in range(1, 101):
		b.reward_rng = seed
		excluded = excluded and "double_block" not in model.reward_candidates() \
			and "bigmouth_bastion" not in RouteUpgrades.candidates(model, b.guardians, [seed])
	check(excluded, "100 reward draws exclude the two obsolete choices")
	check(model.start_wave(), "Start the shared lane fixture")
	b.spawn_cursor = model.wave_queue().size()
	var earlier := spawn(model, "slime", 0, point.x)
	var tied := spawn(model, "slime", 0, point.x)
	var cross := spawn(model, "slime", 1, other.x, true)
	model.combat.block_enemies()
	check(tied.target == -1 and b.enemies.filter(func(e): return e.target == first_guard.id).size() == 1,
		"Same-frame ties use stable ID and both lanes share one slot")
	var held: Dictionary = earlier if earlier.target >= 0 else cross
	var free: Dictionary = cross if earlier.target >= 0 else earlier
	var before: float = free.distance
	model.combat.move_enemies()
	check(free.distance > before, "Overflow advances on its own lane")
	held.burrow_state = "underground"
	model.combat.block_enemies()
	check(held.target == -1 and b.enemies.filter(func(e): return e.target == first_guard.id).size() == 1,
		"Loss of eligibility gives the slot to a waiting enemy")
	var moved: Dictionary = b.enemies.filter(func(e): return e.target == first_guard.id)[0]
	var outside := 0.0
	if model.pad_position(pad).distance_to(model.enemy_position({"lane": moved.lane, "distance": outside})) <= base.radius:
		outside = model.path_length(moved.lane)
	moved.distance = outside
	model.combat.block_enemies()
	check(moved.target == -1, "Leaving reach releases the old assignment")
	# Use the prep placement API, with the existing shared-reach enemies kept for this geometry fixture.
	b.phase = "prep"
	check(model.place("bigmouth", second_pad), "Second defender has its own legal pad")
	held.burrow_state = "ground"
	model.combat.rebuild_values()
	var lane_one := spawn(model, "slime", 1, nearest(model, second_pad, 1).x)
	model.combat.block_enemies()
	var assigned: Array = b.enemies.filter(func(e): return e.target >= 0).map(func(e): return e.target)
	check(assigned.size() == 2 and assigned[0] != assigned[1] and lane_one.lane == 1,
		"Crossing geometry allocates two separate targets to the two defenders")
	evidence.crossing = {"shared_pad": pad, "second_pad": second_pad, "lane_distances": [point.x, other.x], "assigned": assigned}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	charge_fixture(Balance.MULTI_BLOCK)
	charge_fixture(Balance.SINGLE_BLOCK)
	crossing_fixture()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "evidence": evidence}, "\t"))
	file.close()
	quit(0 if failures.is_empty() else 1)
