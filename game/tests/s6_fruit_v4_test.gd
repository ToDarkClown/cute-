extends SceneTree

const Fruit := preload("res://scripts/garden_guard/s6_fruit_rules.gd")
const Slots := preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Voice := preload("res://scripts/garden_guard/s5_slot_voice.gd")
const Model := preload("res://scripts/garden_guard/model.gd")
const Store := preload("res://scripts/garden_guard/save_store.gd")
const BETS := [100, 200, 0, 400, 500, 0, 700, 800]
const SEED := 123456789
const PARITY_ROUNDS := 50000

const ROOT_SEEDS := {
	"lucky_lamp": 719266940, "small_apple": 366947233, "double_cannon": 1005026419,
	"small_four": 2789982747, "lightning": 2219769469, "small_triple": 1392403797,
	"large_four": 3877171312, "flower_shower": 4121732779, "four_seas": 1072080278,
	"train": 3370962997, "large_triple": 18341452, "lucky_six": 192887716,
	"eight_dragons": 1679512351, "nine_lotus": 799369212, "small_slam": 1180461435,
	"all_win": 1881799461, "double_award": 4198413836, "chain_award": 1856429457,
	"extra_award": 1887441866, "grand_slam": 274813679, "chicken_super": 1505369368,
	"jackpot": 2583163377,
}

var assertions := 0
var failures := PackedStringArray()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)
		print("FAIL ", label)

func settled(preview: Dictionary, id_value: int = 1) -> Dictionary:
	var result := preview.duplicate(true)
	result.erase("preview")
	result.id = id_value
	result.balance = 50000 + int(result.net)
	return result

func check_rules() -> void:
	var names := {}
	var voices := {}
	var tiers := [0, 0, 0, 0, 0]
	var narrator := Voice.new()
	var empty := Fruit.history_default()
	check(Fruit.track.size() == 24 and Fruit.bonus == [9, 21] and Slots.TRACK == Fruit.track, "fixed 24-lamp board")
	check(Fruit.config.sides == [[0, 1, 2, 3, 4, 5], [6, 7, 8, 10, 11], [12, 13, 14, 15, 16, 17], [18, 19, 20, 22, 23]], "corners leave clockwise")
	check(Fruit.catalog(empty).size() == 22, "all 22 awards in catalog")
	for meta in Fruit.catalog(empty):
		var id: String = meta.id
		var snapshot := Fruit.preview(id, BETS, SEED)
		var result := settled(snapshot)
		var root_award: Dictionary = result.events[0]
		var paid := int(snapshot.base.get("paid", 0))
		var award_order := 0
		tiers[meta.level - 1] += 1
		for entry in result.events:
			check(entry.order == award_order and entry.event_id == award_order and entry.cells.size() == entry.path.size(), id + " event order")
			award_order += 1
			var event_paid := int(entry.direct_paid)
			for index in range(entry.cells.size()):
				var cell: Dictionary = entry.cells[index]
				var tile: Array = Fruit.track[cell.cell]
				var amount := 0 if tile[0] < 0 else int(BETS[tile[0]]) * int(tile[1]) * int(entry.factor)
				check(entry.path[index] == cell.cell and cell.multiplier == tile[1] and cell.paid == amount, id + " lamp payout")
				event_paid += amount
				check(cell.cumulative == event_paid, id + " cumulative lamp")
			paid += event_paid
			check(entry.paid == event_paid and entry.round_cumulative == paid, id + " cumulative award")
		check(root_award.name == meta.name and root_award.voice_path == meta.voice_path and root_award.level == meta.level
			and root_award.central == meta.central and root_award.source in meta.sources, id + " canonical metadata")
		check(not names.has(meta.name) and not voices.has(meta.voice_path) and narrator.line(id) == meta.name
			and narrator.path(id) == meta.voice_path and not meta.name.contains("随机"), id + " unique localized name and voice")
		names[meta.name] = true
		voices[meta.voice_path] = true
		check(result.paid == paid and result.net == paid - Fruit.total(BETS) and Fruit.valid_round(result, BETS), id + " exact total and validation")
		check(not Fruit.valid_round(snapshot, BETS), id + " preview rejected by save")
		var corrupted := result.duplicate(true)
		corrupted.events[0].paid += 1
		check(not Fruit.valid_round(corrupted, BETS), id + " reject payout corruption")
		match id:
			"chicken_super":
				check(result.stop == 3 and result.base.is_empty() and root_award.path.size() == 24 and root_award.path.back() == 3, "full circuit exactly once")
			"jackpot":
				check(root_award.path.is_empty() and root_award.direct_paid == empty.pool and result.pool_after == empty.pool, "jackpot direct credit")
			"double_award":
				check(result.events.size() == 2 and result.events[1].factor == 2 and result.events[1].parent == 0, "double wrapper")
			"chain_award":
				check(result.events[1].id != result.events[2].id and result.events[2].parent == 0, "different ordered chain leaves")
			"extra_award":
				check(result.events.size() == 3 and result.events[2].parent == 0, "independent extra wrapper")
	check(tiers == [5, 4, 7, 3, 3] and Fruit.config.central.size() == 8, "fixed tier and central counts")
	# V4.1：三条冗余播报永久静音，其余正式奖项录音全部到齐。
	check(narrator.stream("lucky_lamp") == null and narrator.stream("bonus_trigger") == null
		and narrator.stream("congratulations") == null and narrator.stream("no_such_award") == null
		and narrator.stream("train") != null, "muted voice silent; delivered voice load")
	for stop in Fruit.bonus + Fruit.config.side_chickens:
		for length in range(2, 25):
			var path := Fruit.crossing(stop, length)
			var train := Fruit.preview("train", BETS, 1, int(stop), path)
			check(train.events[0].path == path and path.size() == length and path[0] == (int(stop) + 1) % 24
				and Fruit.valid_round(settled(train), BETS), "valid train path %s/%s" % [stop, length])
	check(Fruit.preview("train", BETS, 1, 9, [10]).is_empty(), "one-lamp train invalid")
	check(Fruit.preview("chicken_super", BETS, 1, 9).is_empty(), "super unavailable on bonus")
	var maximum_bets := [10000, 10000, 10000, 10000, 10000, 10000, 10000, 10000]
	var maximum := Fruit.preview("double_award", maximum_bets, 1742)
	check(maximum.events[1].id == "train" and maximum.events[1].path.size() == 24
		and maximum.paid == Fruit.max_payout(maximum_bets, 5000), "all maximum wagers have a reachable exact payout bound")
	var both_branches := [false, false]
	for seed in range(1, 80):
		var draw := Fruit.preview("nine_lotus", BETS, seed * 123457)
		var low_only: bool = draw.events[0].path.all(func(cell): return cell in Fruit.config.low)
		both_branches[int(low_only)] = true
	check(both_branches == [true, true], "both random combination pools reachable")

func check_save() -> void:
	var model := Model.new()
	model.state = model.fresh()
	var store := Store.new()
	store.folder = "user://fruit_v4_test"
	model.economy_persist = func(): return store.save(model.state)
	model.state.profile.coins = 50000
	var goals = model.camp_goals
	check(goals.start_activity(Slots.FRUIT), "normal cabinet entry")
	var active: Dictionary = model.state.camp.activity
	var before_history: Dictionary = goals.fruit_history()
	Fruit.preview("jackpot", BETS, SEED)
	check(goals.fruit_history() == before_history and model.state.profile.coins == 50000, "preview zero wallet and history writes")
	active.repeat_bets = BETS.duplicate()
	var seed_value := 1
	while true:
		var candidate := Fruit.roll({"rng": seed_value}, BETS, 4000)
		if not candidate.events.is_empty() and candidate.events[0].id == "jackpot":
			break
		seed_value += 1
	active.rng = seed_value
	var book := Fruit.history_default()
	book.pool = 4000
	book.rounds = 3900
	model.state.camp.fruit_v4 = book
	var before: Dictionary = model.state.duplicate(true)
	model.economy_persist = func(): return false
	check(not goals.play_cabinet_round(active.id, 0) and model.state == before, "failed persist rolls back jackpot, RNG, wallet and history")
	active = model.state.camp.activity
	model.economy_persist = func(): return store.save(model.state)
	check(goals.play_cabinet_round(active.id, 0), "real jackpot committed through wallet")
	var credited := 50000 - Fruit.total(BETS) + 4000
	check(model.state.profile.coins == credited and goals.fruit_jackpot() == int(Fruit.config.jackpot.seed), "jackpot wallet and reset")
	check(not goals.play_cabinet_round(active.id, 0), "repeated revision rejected")
	var reloaded: Variant = store.load_state()
	check(reloaded is Dictionary and reloaded.profile.coins == credited and reloaded.camp.fruit_v4.counts.jackpot == 1, "real JSON save roundtrip")
	if reloaded is Dictionary:
		model.state = reloaded
	check(goals.fruit_history().jackpots[0].award_names == ["幸运彩金"], "localized jackpot history")
	check(goals.fruit_catalog().back().seen and goals.fruit_catalog().back().trigger_count == 1, "catalog follows persisted counters")
	check(not goals.play_cabinet_round(active.id, 0), "reload keeps paid revision")
	goals.stop_activity()
	check(goals.start_activity(Slots.FRUIT) and model.state.camp.activity.repeat_bets == BETS
		and goals.fruit_jackpot() == int(Fruit.config.jackpot.seed) and model.state.profile.coins == credited, "exit preserves bets and does not recredit")
	var legacy: Dictionary = model.state.duplicate(true)
	legacy.camp.erase("fruit_v4")
	legacy.camp.activity.version = 8
	legacy.camp.activity.spun = true
	legacy.camp.activity.round_revision = 7
	legacy.camp.activity.staked = BETS.duplicate()
	legacy.camp.activity.stop = 2
	legacy.camp.activity.paid = 5000
	var migration_store := Store.new()
	migration_store.folder = "user://fruit_v4_migration"
	check(migration_store.save(legacy), "previously paid V8 fixture is accepted")
	var migrated: Dictionary = migration_store.load_state()
	check(migrated.camp.activity.version == Slots.FRUIT_VERSION and Fruit.matches(migrated.camp.activity.repeat_bets, BETS)
		and migrated.camp.activity.rng == legacy.camp.activity.rng and not migrated.camp.activity.spun
		and migrated.profile.coins == credited and migrated.camp.fruit_v4.pool == int(Fruit.config.jackpot.seed), "legacy bets and whole-wallet migration")
	var damaged := migrated.duplicate(true)
	damaged.camp.fruit_v4.pool = -1
	check(not store.valid(damaged), "reject corrupt jackpot")
	model.state.profile.coins = 1_000_000_000
	var current: Dictionary = model.state.camp.activity
	check(not goals.play_cabinet_round(current.id, 0) and current.round_revision == 0
		and goals.fruit_jackpot() == int(Fruit.config.jackpot.seed), "cap preflight before RNG and no short pay")
	model.economy_persist = Callable()

func check_paid_awards() -> void:
	var model := Model.new()
	model.state.profile.coins = 50_000_000
	var goals = model.camp_goals
	check(goals.start_activity(Slots.FRUIT), "open cabinet for 22 real transactions")
	var active: Dictionary = model.state.camp.activity
	active.repeat_bets = [10000, 10000, 10000, 10000, 10000, 10000, 10000, 10000]
	for id in ROOT_SEEDS:
		active.rng = ROOT_SEEDS[id]
		var opening := int(model.state.profile.coins)
		var revision := int(active.round_revision)
		var ok: bool = goals.play_cabinet_round(active.id, revision)
		check(ok and active.special == id and Slots.valid(active), id + " legal production entry")
		if not ok:
			continue
		var snapshot: Dictionary = goals.fruit_snapshot()
		check(snapshot.paid == active.paid and snapshot.balance == opening - snapshot.stake + snapshot.paid
			and snapshot.balance == model.state.profile.coins, id + " one debit and one exact credit")
		check(not goals.play_cabinet_round(active.id, revision), id + " revision cannot double-pay")
	check(Fruit.valid_history(goals.fruit_book()) and int(goals.fruit_history().rounds) == 22,
		"all transactions retained by one bounded record")

func check_train_distribution() -> void:
	var rng := {"rng": SEED}
	var counts := []
	counts.resize(23)
	counts.fill(0)
	for _draw in range(23000):
		var path := Fruit.path_for(rng, Fruit.config.awards.train, 9)
		counts[path.size() - 2] += 1
	check(counts.all(func(value): return value >= 880 and value <= 1120),
		"all 23 train-length buckets match the uniform sampler in 23000 draws")

func parity() -> Dictionary:
	var rng := {"rng": SEED}
	var pool := int(Fruit.config.jackpot.seed)
	var paid := 0
	var counts := {}
	var stops := []
	stops.resize(24)
	stops.fill(0)
	var signature := 0
	for _iteration in range(PARITY_ROUNDS):
		var draw := Fruit.roll(rng, BETS, pool)
		pool = int(draw.pool_after)
		stops[draw.stop] += 1
		paid += int(draw.paid)
		signature = (signature * 131 + int(draw.stop) + int(draw.paid) + pool) % 2147483647
		for event in draw.events:
			counts[event.id] = int(counts.get(event.id, 0)) + 1
			signature = (signature * 131 + int(Fruit.config.awards[event.id].number) + int(event.paid)) % 2147483647
			for cell in event.path:
				signature = (signature * 131 + int(cell)) % 2147483647
	return {"rounds": PARITY_ROUNDS, "seed": SEED, "paid": paid, "rng": rng.rng, "pool": pool,
		"counts": counts, "stops": stops, "signature": signature}

func run() -> void:
	check_rules()
	check_save()
	check_paid_awards()
	check_train_distribution()
	var report := {"assertions": assertions, "failures": failures, "parity": parity()}
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	output.store_string(JSON.stringify(report))
	print("fruit V4 assertions ", assertions, " failures ", failures.size())
	quit(0 if failures.is_empty() else 1)
