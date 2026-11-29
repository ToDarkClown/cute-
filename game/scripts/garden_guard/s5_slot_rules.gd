extends RefCounted
## Outcome generation is independent of both permanent coins and practice chips.

const Wallet = preload("res://scripts/garden_guard/economy/wallet.gd")
const CHIP_UNIT := 100
const ArcadeRandom = preload("res://scripts/garden_guard/s5_arcade_deluxe.gd")
const REELS = "play_slots"
const FRUIT = "play_fruit"
const NAMES = {REELS: "摇杆老虎机", FRUIT: "跑灯水果机"}
const MAX_COINS = 1000000000
const MAX_BET = 50
const REEL_ACTORS = ["bigmouth", "shell_thrower", "mushroom"]
const FRUIT_ACTORS = ["deepseek", "claude", "bell", "wind_hare", "healer", "clover_medic", "longneck", "shell_thrower"]
const FRUIT_LABELS = ["篮球鸡", "萝卜猫", "铃铛", "顺风哨兔", "叶帽", "三叶药果", "哨兵", "果壳投筐怪"]
const REPLAY_ACTOR = "frost_moth"
const REPLAY_LABEL = "霜扇蛾"
const REPLAY = -1
const DRAW_CELLS = [9, 21]
const SMALL_MULTIPLIER = 2
const LINES = [[0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6],
	[0, 1, 2], [3, 4, 5], [6, 7, 8]]
const REEL_MULTIPLIERS = [0, 2, 8, 16, 32, 64, 128, 256, 512]
# Fruit Mary rules: https://gcis.nat.gov.tw/graphics/game_pic/320/game320a_002.pdf
# Clockwise from the top left. Each entry holds the bet index, payout, and local stop weight.
const TRACK = [
	[6, 10, 35], [4, 20, 35], [0, 50, 6], [0, 100, 3], [0, 25, 12], [7, 5, 44], [5, 15, 24],
	[3, 20, 34], [3, 2, 100], [REPLAY, 0, 20], [7, 5, 44], [6, 2, 90],
	[6, 10, 35], [4, 2, 45], [1, 2, 100], [1, 40, 17], [7, 5, 44], [5, 2, 80], [5, 15, 24],
	[2, 30, 23], [2, 2, 95], [REPLAY, 0, 20], [7, 5, 44], [4, 2, 45],
]
const ODDS_TEXT = ["25/50/100", "2/40", "2/30", "2/20", "2/20", "2/15", "2/10", "5"]
const SPECIAL_NAMES = {"super": "超级大奖", "train": "开火车", "large_triple": "大三元", "small_triple": "小三元"}
const SPECIAL_LAMPS = {"super": [3, 15, 19, 7, 1, 6, 0, 5], "large_triple": [7, 19, 15], "small_triple": [0, 1, 6]}
const SPECIAL_RULES = {
	"super": "全盘亮灯。八位角色各取最高倍率，合计派彩再翻倍。",
	"train": "从抽奖格向前连续占 1–24 格，每格按倍率派奖。经过抽奖格时继续前进。",
	"large_triple": "依次点亮顺风哨兔 20 倍、铃铛 30 倍、萝卜猫 40 倍。",
	"small_triple": "依次点亮哨兵 10 倍、叶帽 20 倍、三叶药果 15 倍。",
}
# Percent chances after the main lamp stops at an eligible draw cell.
const TEST_SPECIAL_ODDS = {"super": 2, "train": 8, "large_triple": 4, "small_triple": 4}
const SINGLE_DRAW_ODDS = 100 - TEST_SPECIAL_ODDS.super - TEST_SPECIAL_ODDS.train - TEST_SPECIAL_ODDS.large_triple - TEST_SPECIAL_ODDS.small_triple
const TEST_TOP_LAMP_WEIGHT = 3
const TEST_DRAW_LAMP_WEIGHT = 3

static func is_slot(activity: Dictionary) -> bool:
	return activity.get("version") in [5, 6, 7] or activity.get("kind") in NAMES

static func new_game(kind: String, seed_value: int) -> Dictionary:
	return {
		"version": 7, "kind": kind, "paused": false, "rng": maxi(1, seed_value),
		"grid": [0, 1, 2, 2, 1, 0, 1, 2, 0], "stake": 1,
		"bets": [0, 0, 0, 0, 0, 0, 0, 0], "staked": [0, 0, 0, 0, 0, 0, 0, 0],
		"repeat_bets": [0, 0, 0, 0, 0, 0, 0, 0],
		"stop": -1, "gifts": [], "special": "", "paid": 0, "round_stake": 0, "spun": false,
	}

static func random_index(a: Dictionary, count: int) -> int:
	# A nonzero xorshift32 state visits 1 through 2^32−1. Reject the
	# incomplete bucket so that the configured weights do not acquire modulo bias.
	var limit := 0xffffffff - 0xffffffff % count
	while true:
		ArcadeRandom.random(a, 1)
		var roll := int(a.rng)
		if roll <= limit:
			return roll % count
	return 0

static func migrate(a: Dictionary, profile: Dictionary) -> void:
	if a.get("version") not in [5, 6] or a.get("kind") not in NAMES:
		return
	if a.version == 5:
		if a.kind == FRUIT:
			Wallet.legacy_balance(profile, int(profile.coins) + int(a.win))
		else:
			# The old round was settled under a different set of lines.
			a.spun = false
			a.paid = 0
		a.bets.fill(0)
		for key in ["win", "number", "guess_high"]:
			a.erase(key)
		a.round_stake = 0
	a.repeat_bets = a.staked.duplicate()
	if a.kind == REELS or bet_total(a.bets) > 0:
		a.repeat_bets.fill(0)
	a.version = 7

static func winning_lines(grid: Array) -> Array:
	var hits := []
	for line in LINES:
		if grid[line[0]] == grid[line[1]] and grid[line[1]] == grid[line[2]]:
			hits.append(line)
	return hits

static func bet_total(bets: Array) -> int:
	return int(bets.reduce(func(total, bet): return total + bet, 0))

static func next_bets(a: Dictionary) -> Array:
	var result := a.bets.duplicate() as Array
	for i in range(result.size()):
		result[i] += a.repeat_bets[i]
	return result

static func valid_bets(values: Variant) -> bool:
	if not values is Array or values.size() != FRUIT_ACTORS.size():
		return false
	return values.all(func(value): return ArcadeRandom.integer(value, 0, MAX_BET))

static func spin_reels(a: Dictionary, session: Dictionary) -> bool:
	if a.kind != REELS or a.paused or not session.has("chips") or session.chips < a.stake:
		return false
	var previous_balance: int = session.chips
	var payout := reel_outcome(a)
	session.chips = mini(MAX_COINS, previous_balance - int(a.stake) + payout)
	a.paid = session.chips - previous_balance + int(a.stake)
	return true

static func reel_outcome(a: Dictionary) -> int:
	for cell in range(a.grid.size()):
		a.grid[cell] = random_index(a, REEL_ACTORS.size())
	a.round_stake = a.stake
	a.spun = true
	return int(a.round_stake) * REEL_MULTIPLIERS[winning_lines(a.grid).size()]

static func stop_weight(tile: Array, boosted: bool) -> int:
	if boosted:
		if tile[0] == REPLAY:
			return tile[2] * TEST_DRAW_LAMP_WEIGHT
		if tile[0] == 0:
			return tile[2] * TEST_TOP_LAMP_WEIGHT
	return tile[2]

static func next_light(a: Dictionary, excluded: Array, boosted: bool = false) -> int:
	var total := 0
	for i in range(TRACK.size()):
		if i not in excluded:
			total += stop_weight(TRACK[i], boosted)
	var roll := random_index(a, total)
	for i in range(TRACK.size()):
		var tile: Array = TRACK[i]
		if i in excluded:
			continue
		roll -= stop_weight(tile, boosted)
		if roll < 0:
			return i
	return 0

static func lamp_payout(bets: Array, index: int) -> int:
	var tile: Array = TRACK[index]
	return 0 if tile[0] == REPLAY else int(bets[tile[0]]) * int(tile[1])

static func prize_for_lamp(a: Dictionary, index: int) -> int:
	return lamp_payout(a.staked, index) * (2 if a.get("special", "") == "super" else 1)

static func draw_special(a: Dictionary) -> String:
	var roll := random_index(a, 100)
	for mode in TEST_SPECIAL_ODDS:
		roll -= TEST_SPECIAL_ODDS[mode]
		if roll < 0:
			return mode
	return ""

static func draw_large_lamp(a: Dictionary) -> int:
	var eligible := []
	for i in range(TRACK.size()):
		if TRACK[i][1] > SMALL_MULTIPLIER:
			eligible.append(i)
	return eligible[random_index(a, eligible.size())]

static func train_lamps(a: Dictionary) -> Array:
	var length := 1 + random_index(a, TRACK.size())
	var path := []
	for offset in range(1, length + 1):
		path.append((int(a.stop) + offset) % TRACK.size())
	return path

static func next_stake(current: int, direction: int, allow_zero: bool) -> int:
	var choices: Array = Wallet.Rules.config().session.stakes.map(func(chips):return int(chips) / CHIP_UNIT)
	if allow_zero:
		choices.push_front(0)
	if current not in choices:
		return int(choices[0])
	return int(choices[clampi(choices.find(current) + direction, 0, choices.size() - 1)])

static func adjust_bet(a: Dictionary, session: Dictionary, index: int, amount: int) -> bool:
	if a.kind != FRUIT or a.paused or index < 0 or index >= FRUIT_ACTORS.size():
		return false
	if not session.has("chips") or amount not in [-1, 1]:
		return false
	var current := int(a.repeat_bets[index])
	var next := next_stake(current, amount, true)
	if next == current or bet_total(a.repeat_bets) - current + next > session.chips:
		return false
	a.repeat_bets[index] = next
	return true

static func refund_bets(a: Dictionary, profile: Dictionary) -> int:
	var total := bet_total(a.bets)
	Wallet.legacy_balance(profile, int(profile.coins) + total)
	a.bets.fill(0)
	return total

static func spin_fruit(a: Dictionary, session: Dictionary) -> bool:
	if a.kind != FRUIT or a.paused:
		return false
	var due := bet_total(a.repeat_bets)
	if not session.has("chips") or due > session.chips or due <= 0:
		return false
	session.chips -= due
	var payout := fruit_outcome(a)
	a.paid = mini(payout, MAX_COINS - int(session.chips))
	session.chips += a.paid
	return true

static func fruit_outcome(a: Dictionary) -> int:
	# Modern wagers are drafts. Only the draft charged for this round pays.
	a.staked = a.repeat_bets.duplicate()
	a.bets.fill(0)
	a.stop = next_light(a, [], true)
	a.special = ""
	a.gifts = []
	if a.stop in DRAW_CELLS:
		a.special = draw_special(a)
		if a.special == "train":
			a.gifts = train_lamps(a)
		elif not a.special.is_empty():
			a.gifts = SPECIAL_LAMPS[a.special].duplicate()
		else:
			a.gifts = [draw_large_lamp(a)]
	var payout := 0
	for lamp in a.gifts if not a.gifts.is_empty() else [a.stop]:
		payout += prize_for_lamp(a, lamp)
	a.spun = true
	return payout

static func valid(a: Dictionary) -> bool:
	if a.get("version") not in [5, 6, 7] or a.get("kind") not in NAMES:
		return false
	var legacy: bool = a.version == 5
	for key in ["paused", "spun"]:
		if not a.get(key) is bool:
			return false
	var ranges := {"rng": [1, 4294967295], "paid": [0, MAX_BET * REEL_MULTIPLIERS[-1]],
		"stake": [1, MAX_BET], "stop": [-1, TRACK.size() - 1]}
	if legacy:
		if not a.get("guess_high") is bool:
			return false
		ranges.merge({"win": [0, MAX_COINS], "number": [0, 13]})
	else:
		ranges["round_stake"] = [0, MAX_BET]
	for key in ranges:
		if not ArcadeRandom.integer(a.get(key), ranges[key][0], ranges[key][1]):
			return false
	if not a.get("grid") is Array or a.grid.size() != 9:
		return false
	if not a.grid.all(func(value): return ArcadeRandom.integer(value, 0, REEL_ACTORS.size() - 1)):
		return false
	if not valid_bets(a.get("bets")) or not valid_bets(a.get("staked")):
		return false
	if a.version == 7 and (not valid_bets(a.get("repeat_bets")) or not valid_bets(next_bets(a))):
		return false
	var special: Variant = a.get("special", "")
	if not special is String or (not special.is_empty() and (a.version != 7 or a.kind != FRUIT or special not in SPECIAL_NAMES)):
		return false
	if not a.get("gifts") is Array or a.gifts.size() > TRACK.size():
		return false
	if a.kind == REELS:
		if a.stop != -1 or not a.gifts.is_empty():
			return false
		if legacy:
			return a.win == 0 and a.number == 0 and a.paid <= MAX_BET * 2
		if not a.spun:
			return a.round_stake == 0 and a.paid == 0
		return a.round_stake > 0 and a.paid <= a.round_stake * REEL_MULTIPLIERS[winning_lines(a.grid).size()]
	if a.spun != (a.stop >= 0):
		return false
	if special.is_empty():
		var needs_gifts: bool = a.spun and TRACK[a.stop][0] == REPLAY
		if a.gifts.size() > 3 or needs_gifts == a.gifts.is_empty():
			return false
	elif not a.spun or a.gifts.is_empty() or (a.stop not in DRAW_CELLS and a.stop != a.gifts[0]):
		return false
	var seen := []
	for index in a.gifts:
		if not ArcadeRandom.integer(index, 0, TRACK.size() - 1) or (TRACK[index][0] == REPLAY and special != "train") or index in seen:
			return false
		seen.append(index)
	if special == "train":
		# Previously saved trains started on the first paying lamp and had at most six cars.
		var from_draw: bool = a.stop in DRAW_CELLS
		if not from_draw and a.gifts.size() not in [4, 5, 6]:
			return false
		var first := (int(a.stop) + 1) % TRACK.size() if from_draw else int(a.stop)
		for offset in range(a.gifts.size()):
			if a.gifts[offset] != (first + offset) % TRACK.size():
				return false
	elif not special.is_empty() and a.gifts != SPECIAL_LAMPS[special]:
		return false
	if not a.spun:
		return a.paid == 0 and bet_total(a.staked) == 0
	var payout := 0
	for index in a.gifts if not a.gifts.is_empty() else [a.stop]:
		payout += prize_for_lamp(a, index)
	return bet_total(a.staked) > 0 and a.paid <= payout
