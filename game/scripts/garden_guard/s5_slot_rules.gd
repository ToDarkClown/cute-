extends RefCounted
## All wagers and payouts use permanent coins, including fractional multipliers.

const Economy = preload("res://scripts/garden_guard/economy/rules.gd")
const ArcadeRandom = preload("res://scripts/garden_guard/s5_arcade_deluxe.gd")
const REELS := "play_slots"
const FRUIT := "play_fruit"
const NAMES = {REELS: "摇杆老虎机", FRUIT: "跑灯水果机"}
const VERSION := 8
const FRUIT_VERSION := 9
const Fruit := preload("res://scripts/garden_guard/s6_fruit_rules.gd")
const REPLAY := Fruit.SYSTEM
const REPLAY_ACTOR := "frost_moth"
const REPLAY_LABEL := "霜扇蛾"
static var SPECIAL_NAMES: Dictionary = fruit_names()
const CHICKEN_SUPER := "chicken_super"
const FRUIT_BET_STEP := Fruit.BET_STEP
const FRUIT_BET_MAX := Fruit.BET_MAX
static var schedule: Dictionary = Economy.config().cabinets
static var STAKES: Array = schedule.stakes.map(func(value): return int(value))
static var TRACK: Array = Fruit.track
static var FRUIT_ACTORS: Array = Fruit.config.actors
static var FRUIT_LABELS: Array = Fruit.config.labels
static var REEL_ACTORS: Array = schedule.reels.actors
static var LINES: Array = schedule.reels.lines.map(func(line): return line.map(func(cell): return int(cell)))
## Compatibility for archived V3 capture fixtures. V4 uses Fruit.config.awards.
static var SPECIAL_LAMPS: Dictionary = schedule.fruit.special_lamps
static var stop_weight: int = Fruit.stop_weight

## Presentation only. Economy, symbol identity, closed jackpot schedules, voice and saved rounds never use this mapping.
static func fruit_label(index: int, art: Object) -> String:
	var legacy: String = FRUIT_LABELS[index]
	return art.arcade_partner_name(str(FRUIT_ACTORS[index]), legacy) if art != null and art.has_method("arcade_partner_name") else legacy

static func fruit_names() -> Dictionary:
	var result := {}
	for id in Fruit.config.awards:
		result[id] = Fruit.config.awards[id].name
	result["super"] = result.grand_slam
	return result

static func draw_cells() -> Array:
	return Fruit.bonus.duplicate()

static func large_lamps() -> Array:
	return Fruit.config.large.duplicate()

static func valid_stake(value: Variant, allow_zero: bool = false, kind: String = REELS) -> bool:
	if not (value is int or value is float) or value != int(value):
		return false
	if value == 0:
		return allow_zero
	if kind == REELS:
		var n := int(value)
		return n >= int(schedule.reels.stake_step) and n <= int(schedule.reels.stake_max) and n % int(schedule.reels.stake_step) == 0
	return int(value) in STAKES

static func is_slot(activity: Dictionary) -> bool:
	return activity.get("kind") in NAMES

static func new_game(kind: String, seed_value: int) -> Dictionary:
	var empty_bets := []
	empty_bets.resize(FRUIT_ACTORS.size())
	empty_bets.fill(0)
	return {
		"version": FRUIT_VERSION if kind == FRUIT else VERSION, "kind": kind, "paused": false, "rng": maxi(1, seed_value),
		"grid": [0, 1, 2, 2, 1, 0, 1, 2, 0], "stake": int(schedule.stakes[0]),
		"staked": empty_bets.duplicate(), "repeat_bets": empty_bets,
		"stop": -1, "gifts": [], "special": "", "paid": 0, "round_stake": 0,
		"spun": false, "round_revision": 0,
	}

static func random_index(a: Dictionary, count: int) -> int:
	# xorshift32 visits 1 through 2^32−1. Reject the incomplete bucket.
	var limit := 0xffffffff - 0xffffffff % count
	while true:
		ArcadeRandom.random(a, 1)
		var roll := int(a.rng)
		if roll <= limit:
			return roll % count
	return 0

static func winning_lines(grid: Array) -> Array:
	var hits := []
	for line in LINES:
		if grid[int(line[0])] == grid[int(line[1])] and grid[int(line[1])] == grid[int(line[2])]:
			hits.append(line)
	return hits

static func bet_total(bets: Array) -> int:
	return bets.reduce(func(total, bet): return total + int(bet), 0)

static func valid_bets(values: Variant, kind: String = FRUIT) -> bool:
	if kind == FRUIT:
		return Fruit.valid_bets(values)
	return values is Array and values.size() == FRUIT_ACTORS.size() \
		and values.all(func(value): return valid_stake(value, true, FRUIT))

static func reel_payout(stake: int, lines: int) -> int:
	@warning_ignore("integer_division")
	return stake * int(schedule.reels.payout_numerators[lines]) / int(schedule.reels.payout_denominator)

static func reel_outcome(a: Dictionary) -> int:
	for cell in range(a.grid.size()):
		a.grid[cell] = random_index(a, REEL_ACTORS.size())
	a.round_stake = a.stake
	a.spun = true
	return reel_payout(int(a.round_stake), winning_lines(a.grid).size())

static func next_light(a: Dictionary) -> int:
	return Fruit.pick(a, range(TRACK.size()), TRACK.map(func(tile): return tile[2]))

static func prize_for_lamp(a: Dictionary, index: int) -> int:
	return int(Fruit.lamp(a.staked, index, 2 if a.special in ["super", "grand_slam"] else 1).paid)

static func fruit_payout(a: Dictionary) -> int:
	return int(a.fruit_result.paid) if a.has("fruit_result") else 0

static func chicken_base(a: Dictionary) -> int:
	if a.has("fruit_result") and not a.fruit_result.events.is_empty():
		return int(a.fruit_result.base.get("paid", 0))
	return 0

static func is_continuous_award(a: Dictionary) -> bool:
	return a.special in ["train", CHICKEN_SUPER]

static func train_lamps(stop: int, length: int) -> Array:
	return Fruit.crossing(stop, length)

static func next_stake(current: int, direction: int, allow_zero: bool) -> int:
	var step := int(schedule.reels.stake_step)
	return clampi(current + signi(direction) * step, 0 if allow_zero else step, int(schedule.reels.stake_max))

static func adjust_bet(a: Dictionary, balance: int, index: int, amount: int) -> bool:
	if a.kind != FRUIT or a.paused or index < 0 or index >= FRUIT_ACTORS.size() or amount not in [-1, 1]:
		return false
	var current := int(a.repeat_bets[index])
	var next := clampi(current + amount * FRUIT_BET_STEP, 0, FRUIT_BET_MAX)
	if next == current or (next > current and bet_total(a.repeat_bets) - current + next > balance):
		return false
	a.repeat_bets[index] = next
	return true

static func fruit_outcome(a: Dictionary, pool: int = -1) -> int:
	var result := Fruit.roll(a, a.repeat_bets, pool if pool >= 0 else int(Fruit.config.jackpot.seed))
	apply_fruit_result(a, result)
	return int(result.paid)

static func apply_fruit_result(a: Dictionary, result: Dictionary) -> void:
	a.fruit_result = result
	a.staked = result.bets.duplicate()
	a.stop = result.stop
	a.special = "" if result.events.is_empty() else result.events[0].id
	a.gifts = []
	a.gift_amounts = []
	for entry in result.events:
		for cell in entry.cells:
			a.gifts.append(cell.cell)
			a.gift_amounts.append(cell.paid)
	a.paid = result.paid
	a.spun = true

static func migrate_fruit(camp: Dictionary) -> void:
	var a: Dictionary = camp.activity
	if a.get("kind") != FRUIT or a.get("version") != VERSION:
		return
	var replacement := new_game(FRUIT, int(a.rng))
	for key in ["id", "actor", "repeat_bets"]:
		replacement[key] = a[key]
	camp.activity = replacement
	if not camp.has("fruit_v4"):
		camp.fruit_v4 = Fruit.history_default()
	camp.fruit_v4.bets = replacement.repeat_bets.duplicate()

static func valid(a: Dictionary) -> bool:
	if not is_slot(a) or (a.get("version") != VERSION and not (a.kind == FRUIT and a.get("version") == FRUIT_VERSION)):
		return false
	for key in ["paused", "spun"]:
		if not a.get(key) is bool:
			return false
	var ranges := {"rng": [1, 0xffffffff], "paid": [0, 1_000_000_000],
		"round_revision": [0, 1_000_000_000], "stop": [-1, TRACK.size() - 1]}
	for key in ranges:
		if not ArcadeRandom.integer(a.get(key), ranges[key][0], ranges[key][1]):
			return false
	if not valid_bets(a.get("repeat_bets"), a.kind) or not valid_bets(a.get("staked"), a.kind):
		return false
	if not valid_stake(a.get("stake"), false, a.kind) or not valid_stake(a.get("round_stake"), true, a.kind):
		return false
	if not a.get("grid") is Array or a.grid.size() != 9 \
		or not a.grid.all(func(value): return ArcadeRandom.integer(value, 0, REEL_ACTORS.size() - 1)):
		return false
	if not a.get("gifts") is Array or not a.get("special") is String \
		or not a.gifts.all(func(lamp): return ArcadeRandom.integer(lamp, 0, TRACK.size() - 1)):
		return false
	if a.spun != (a.round_revision > 0):
		return false
	if not a.spun:
		return a.paid == 0 and a.round_stake == 0 and a.stop == -1 and a.gifts.is_empty() \
			and a.special.is_empty() and bet_total(a.staked) == 0 and not a.has("fruit_result")
	if a.kind == REELS:
		return a.stop == -1 and a.gifts.is_empty() and a.special.is_empty() and a.round_stake > 0 \
			and a.paid <= reel_payout(int(a.round_stake), winning_lines(a.grid).size())
	if a.stop < 0 or a.round_stake != 0 or bet_total(a.staked) == 0:
		return false
	if a.version == VERSION:
		# V3 results were already paid. Retain their validated settings and RNG,
		# then reopen the V4 cabinet at idle without reinterpreting old payouts.
		return a.gifts.size() <= TRACK.size() and a.special in ["", "super", "train",
			"small_triple", "large_triple", CHICKEN_SUPER]
	var result: Variant = a.get("fruit_result")
	if not Fruit.valid_round(result, a.staked) or result.stop != a.stop or result.paid != a.paid:
		return false
	var rebuilt := {}
	apply_fruit_result(rebuilt, result)
	return Fruit.matches(a.gifts, rebuilt.gifts) and rebuilt.special == a.special \
		and Fruit.matches(a.get("gift_amounts"), rebuilt.gift_amounts)

static func reel_distribution() -> Array:
	var counts := []
	counts.resize(LINES.size() + 1)
	counts.fill(0)
	var grid := []
	grid.resize(9)
	var symbols := REEL_ACTORS.size()
	@warning_ignore("integer_division")
	for board in range(int(pow(symbols, grid.size()))):
		var digits: int = board
		for cell in range(grid.size()):
			grid[cell] = digits % symbols
			digits /= symbols
		counts[winning_lines(grid).size()] += 1
	return counts
