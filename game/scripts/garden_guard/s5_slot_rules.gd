extends RefCounted
## All wagers and payouts use permanent coins, including fractional multipliers.

const Economy = preload("res://scripts/garden_guard/economy/rules.gd")
const ArcadeRandom = preload("res://scripts/garden_guard/s5_arcade_deluxe.gd")
const REELS := "play_slots"
const FRUIT := "play_fruit"
const NAMES = {REELS: "摇杆老虎机", FRUIT: "跑灯水果机"}
const VERSION := 8
const REPLAY := -1
const REPLAY_ACTOR := "frost_moth"
const REPLAY_LABEL := "霜扇蛾"
const SPECIAL_NAMES = {"super": "大满贯", "train": "开火车", "large_triple": "大三元", "small_triple": "小三元"}
const SMALL_CHICKEN_LAMPS := [2, 4]
const BIG_CHICKEN_LAMP := 3
const CHICKEN_SUPER := "chicken_super"
const FRUIT_BET_STEP := 100
const FRUIT_BET_MAX := 10000
static var schedule: Dictionary = Economy.config().cabinets
static var STAKES: Array = schedule.stakes.map(func(value): return int(value))
static var TRACK: Array = schedule.fruit.track.map(func(tile): return tile.map(func(value): return int(value)))
static var FRUIT_ACTORS: Array = schedule.fruit.actors
static var FRUIT_LABELS: Array = schedule.fruit.labels
static var REEL_ACTORS: Array = schedule.reels.actors
static var LINES: Array = schedule.reels.lines.map(func(line): return line.map(func(cell): return int(cell)))
static var SPECIAL_LAMPS: Dictionary = schedule.fruit.special_lamps
static var SPECIAL_RULES: Dictionary = {
	"super": "八位角色各取一个最高倍率格，合计派彩再乘 %d。" % schedule.fruit.super_factor,
	"train": "从抽奖格下一格起等概率前进 %d–%d 格，经过抽奖格继续前进。" % [schedule.fruit.train_lengths[0], schedule.fruit.train_lengths[1]],
	"large_triple": "按指定的三个大图格分别派彩。",
	"small_triple": "按指定的三个大图格分别派彩。",
}
static var stop_weight: int = TRACK.reduce(func(total, tile): return total + int(tile[2]), 0)

static func draw_cells() -> Array:
	var cells := []
	for i in range(TRACK.size()):
		if TRACK[i][0] == REPLAY:
			cells.append(i)
	return cells

static func large_lamps() -> Array:
	var cells := []
	for i in range(TRACK.size()):
		if TRACK[i][1] >= schedule.fruit.large_lamp_min:
			cells.append(i)
	return cells

static func valid_stake(value: Variant, allow_zero: bool = false) -> bool:
	return (value is int or value is float) and value == int(value) \
		and (int(value) in STAKES or (allow_zero and value == 0))

static func is_slot(activity: Dictionary) -> bool:
	return activity.get("kind") in NAMES

static func new_game(kind: String, seed_value: int) -> Dictionary:
	var empty_bets := []
	empty_bets.resize(FRUIT_ACTORS.size())
	empty_bets.fill(0)
	return {
		"version": VERSION, "kind": kind, "paused": false, "rng": maxi(1, seed_value),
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
	return values is Array and values.size() == FRUIT_ACTORS.size() \
		and values.all(func(value):
			if kind == FRUIT:
				return ArcadeRandom.integer(value, 0, FRUIT_BET_MAX) and int(value) % FRUIT_BET_STEP == 0
			return valid_stake(value, true))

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
	var roll := random_index(a, stop_weight)
	for i in range(TRACK.size()):
		roll -= int(TRACK[i][2])
		if roll < 0:
			return i
	return 0

static func prize_for_lamp(a: Dictionary, index: int) -> int:
	var tile: Array = TRACK[index]
	if tile[0] == REPLAY:
		return 0
	var factor := int(schedule.fruit.super_factor) if a.special == "super" else 1
	return int(a.staked[int(tile[0])]) * int(tile[1]) * factor

static func fruit_payout(a: Dictionary) -> int:
	var payout := chicken_base(a)
	for lamp in a.gifts if not a.gifts.is_empty() else [a.stop]:
		payout += prize_for_lamp(a, int(lamp))
	return payout

static func chicken_base(a: Dictionary) -> int:
	if int(a.stop) in SMALL_CHICKEN_LAMPS and not a.gifts.is_empty():
		var tile: Array = TRACK[int(a.stop)]
		return int(a.staked[int(tile[0])]) * int(tile[1])
	return 0

static func is_continuous_award(a: Dictionary) -> bool:
	return a.special in ["train", CHICKEN_SUPER]

static func draw_special(a: Dictionary, jackpots_only: bool = false) -> String:
	var branches: Dictionary = schedule.fruit.branches
	var modes: Array = SPECIAL_NAMES.keys() if jackpots_only else branches.keys()
	var total: int = modes.reduce(func(sum, mode): return sum + int(branches[mode]), 0)
	var roll := random_index(a, total)
	for mode in modes:
		roll -= int(branches[mode])
		if roll < 0:
			return mode
	return ""

static func train_lamps(stop: int, length: int) -> Array:
	var path := []
	for offset in range(1, length + 1):
		path.append((stop + offset) % TRACK.size())
	return path

static func next_stake(current: int, direction: int, allow_zero: bool) -> int:
	var choices: Array = STAKES.duplicate()
	if allow_zero:
		choices.push_front(0)
	return int(choices[clampi(choices.find(current) + direction, 0, choices.size() - 1)])

static func adjust_bet(a: Dictionary, balance: int, index: int, amount: int) -> bool:
	if a.kind != FRUIT or a.paused or index < 0 or index >= FRUIT_ACTORS.size() or amount not in [-1, 1]:
		return false
	var current := int(a.repeat_bets[index])
	var next := clampi(current + amount * FRUIT_BET_STEP, 0, FRUIT_BET_MAX)
	if next == current or (next > current and bet_total(a.repeat_bets) - current + next > balance):
		return false
	a.repeat_bets[index] = next
	return true

static func boosted_jackpot_stop(a: Dictionary, multiplier: int, cells: Array) -> int:
	var draw_weight: int = cells.reduce(func(total, cell): return total + int(TRACK[cell][2]), 0)
	var branches: Dictionary = schedule.fruit.branches
	var branch_weight: int = branches.values().reduce(func(total, weight): return total + int(weight), 0)
	var jackpot_branch_weight: int = SPECIAL_NAMES.keys().reduce(func(total, mode): return total + int(branches[mode]), 0)
	var jackpot_weight := draw_weight * jackpot_branch_weight
	var other_weight := stop_weight * branch_weight - jackpot_weight
	# Mix in a forced jackpot with probability (target - base) / (1 - base).
	var boost_weight := (multiplier - 1) * jackpot_weight
	if boost_weight < other_weight and random_index(a, other_weight) >= boost_weight:
		return -1
	var roll := random_index(a, draw_weight)
	for cell in cells:
		roll -= int(TRACK[cell][2])
		if roll < 0:
			return int(cell)
	return -1

static func fruit_outcome(a: Dictionary, special_multiplier: int = 1) -> int:
	a.staked = a.repeat_bets.duplicate()
	var cells := draw_cells()
	var jackpot_stop := boosted_jackpot_stop(a, special_multiplier, cells) if special_multiplier > 1 else -1
	a.stop = jackpot_stop if jackpot_stop >= 0 else next_light(a)
	a.special = ""
	a.gifts = []
	if int(a.stop) == BIG_CHICKEN_LAMP:
		a.special = CHICKEN_SUPER
		a.gifts = train_lamps(a.stop, TRACK.size())
	elif int(a.stop) in SMALL_CHICKEN_LAMPS:
		var mode := draw_special(a)
		if mode in SPECIAL_NAMES:
			set_special_gifts(a, mode)
	elif int(a.stop) in cells:
		var mode := draw_special(a, jackpot_stop >= 0)
		if mode == "large_lamp":
			var eligible := large_lamps()
			a.gifts = [eligible[random_index(a, eligible.size())]]
		else:
			set_special_gifts(a, mode)
	a.spun = true
	return fruit_payout(a)

static func set_special_gifts(a: Dictionary, mode: String) -> void:
	a.special = mode
	if mode == "train":
		var bounds: Array = schedule.fruit.train_lengths
		a.gifts = train_lamps(a.stop, int(bounds[0]) + random_index(a, int(bounds[1] - bounds[0] + 1)))
	else:
		a.gifts = SPECIAL_LAMPS[mode].map(func(lamp): return int(lamp))

static func valid(a: Dictionary) -> bool:
	if a.get("version") != VERSION or not is_slot(a):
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
	if not valid_stake(a.get("stake")) or not valid_stake(a.get("round_stake"), true):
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
			and a.special.is_empty() and bet_total(a.staked) == 0
	if a.kind == REELS:
		return a.stop == -1 and a.gifts.is_empty() and a.special.is_empty() and a.round_stake > 0 \
			and a.paid <= reel_payout(int(a.round_stake), winning_lines(a.grid).size())
	if a.stop < 0 or a.round_stake != 0 or bet_total(a.staked) == 0:
		return false
	if a.special == CHICKEN_SUPER:
		if int(a.stop) != BIG_CHICKEN_LAMP or a.gifts.map(func(lamp): return int(lamp)) != train_lamps(int(a.stop), TRACK.size()):
			return false
	elif int(a.stop) not in draw_cells() and (int(a.stop) not in SMALL_CHICKEN_LAMPS or a.special.is_empty()):
		if not a.special.is_empty() or not a.gifts.is_empty():
			return false
	elif a.special == "train":
		var bounds: Array = schedule.fruit.train_lengths
		if a.gifts.size() < bounds[0] or a.gifts.size() > bounds[1] or a.gifts.map(func(lamp): return int(lamp)) != train_lamps(int(a.stop), a.gifts.size()):
			return false
	elif a.special.is_empty():
		if a.gifts.size() != 1 or int(a.gifts[0]) not in large_lamps():
			return false
	elif not SPECIAL_LAMPS.has(a.special) or a.gifts.map(func(lamp): return int(lamp)) != SPECIAL_LAMPS[a.special].map(func(lamp): return int(lamp)):
		return false
	return a.paid <= fruit_payout(a)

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
