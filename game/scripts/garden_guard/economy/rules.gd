extends RefCounted

const PATH := "res://data/economy_v3.json"
const VERSION := 3
static var configuration: Dictionary = {}

static func config() -> Dictionary:
	if configuration.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		assert(valid_configuration(parsed), "Economy V3 configuration is invalid")
		configuration = parsed
	return configuration

static func valid_configuration(value: Variant) -> bool:
	if not value is Dictionary or value.get("version") != VERSION:
		return false
	if value.get("opening", -1) < 0 or value.get("legacy_multiplier", 0) <= 0:
		return false
	if not value.campaign is Dictionary or value.campaign.is_empty() or not value.talents is Dictionary or value.talents.is_empty():
		return false
	for row in value.campaign.values():
		if not row is Dictionary or not positive_integer(row.get("first")) or not positive_integer(row.get("replay")):
			return false
		if not positive_integer(row.get("chapter_end"), true) or not positive_integer(row.get("schedule_ticks"), true):
			return false
	for price in value.talents.values():
		if not positive_integer(price):
			return false
	if not value.arcade is Dictionary or value.arcade.size() != 6 or not value.plots is Array or value.plots.size() != 3:
		return false
	for id in ["play_pea", "play_ball", "play_bubble", "play_marble", "play_pinball", "play_sky"]:
		var policy: Variant = value.arcade.get(id)
		if not policy is Dictionary or not policy.get("coefficient") is Array or policy.coefficient.size() != 2:
			return false
		if not positive_integer(policy.coefficient[0]) or not positive_integer(policy.coefficient[1]) or not positive_integer(policy.get("clear"), true):
			return false
	return valid_random_games(value)

static func valid_random_games(value: Dictionary) -> bool:
	var cabinets: Variant = value.get("cabinets")
	var packs: Variant = value.get("packs")
	var cards: Variant = value.get("card_rules")
	if not cabinets is Dictionary or not packs is Dictionary or not cards is Dictionary:
		return false
	var stakes: Variant = cabinets.get("stakes")
	if not stakes is Array or stakes.is_empty():
		return false
	var prior := 0
	for stake in stakes:
		if not positive_integer(stake) or stake <= prior:
			return false
		prior = int(stake)
	var reels: Variant = cabinets.get("reels")
	if not reels is Dictionary or not reels.get("actors") is Array or reels.actors.size() != 3:
		return false
	if not reels.get("lines") is Array or reels.lines.size() != 8:
		return false
	var allowed := [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]
	for line in reels.lines:
		if not line is Array or line.size() != 3 or not line.all(func(v): return positive_integer(v, true)):
			return false
		var indices: Array = line.map(func(v): return int(v))
		if indices not in allowed:
			return false
		allowed.erase(indices)
	var step: Variant = reels.get("stake_step")
	var ceiling: Variant = reels.get("stake_max")
	if not positive_integer(step) or not positive_integer(ceiling):
		return false
	if int(ceiling) % int(step) != 0 or not stakes.all(func(s): return int(s) % int(step) == 0 and int(s) <= int(ceiling)):
		return false
	var denominator: Variant = reels.get("payout_denominator")
	var numerators: Variant = reels.get("payout_numerators")
	if not positive_integer(denominator) or not numerators is Array or numerators.size() != 9:
		return false
	for numerator in numerators:
		if not positive_integer(numerator, true) or int(numerator) * int(ceiling) > 1_000_000_000 * int(denominator) \
				or int(numerator) * int(step) % int(denominator) != 0:
			return false
		for stake in stakes:
			if int(numerator) * int(stake) % int(denominator) != 0:
				return false
	var fruit: Variant = cabinets.get("fruit")
	if not fruit is Dictionary or not fruit.get("actors") is Array or fruit.actors.size() != 8 \
		or not fruit.get("labels") is Array or fruit.labels.size() != fruit.actors.size():
		return false
	if not fruit.get("track") is Array or fruit.track.size() != 24 \
		or not positive_integer(fruit.get("large_lamp_min")) or not positive_integer(fruit.get("super_factor")):
		return false
	var draw_cells := 0
	var large_lamps := 0
	var max_payout := 0
	var total_weight := 0
	for tile in fruit.track:
		if not tile is Array or tile.size() != 3 or not (tile[0] is int or tile[0] is float) or not positive_integer(tile[0] + 1, true) \
			or tile[0] >= fruit.actors.size() or not positive_integer(tile[1], tile[0] == -1) or not positive_integer(tile[2]):
			return false
		if tile[0] == -1:
			if tile[1] != 0:
				return false
			draw_cells += 1
		large_lamps += int(tile[1] >= fruit.large_lamp_min)
		total_weight += int(tile[2])
		max_payout += int(tile[1]) * prior
	if draw_cells != 2 or large_lamps == 0 or total_weight > 0xffffffff or max_payout > 1_000_000_000:
		return false
	var bounds: Variant = fruit.get("train_lengths")
	if not bounds is Array or bounds.size() != 2 or not bounds.all(func(v): return positive_integer(v)) \
		or bounds[0] > bounds[1] or bounds[1] > fruit.track.size():
		return false
	var branches: Variant = fruit.get("branches")
	var specials: Variant = fruit.get("special_lamps")
	if not branches is Dictionary or branches.size() != 5 or not specials is Dictionary or specials.size() != 3:
		return false
	for branch in ["large_lamp", "train", "super", "large_triple", "small_triple"]:
		if not positive_integer(branches.get(branch)):
			return false
		if branch in ["large_lamp", "train"]:
			continue
		var seen := {}
		var lamps: Variant = specials.get(branch)
		if not lamps is Array or lamps.size() != (fruit.actors.size() if branch == "super" else 3):
			return false
		for lamp in lamps:
			if not positive_integer(lamp, true) or lamp >= fruit.track.size() or seen.has(lamp) or fruit.track[int(lamp)][0] < 0:
				return false
			seen[lamp] = true
	if branches.values().reduce(func(sum, weight): return sum + int(weight), 0) > 0xffffffff:
		return false
	if not positive_integer(cards.get("cards_per_pack")) or cards.cards_per_pack > 15 \
		or not positive_integer(cards.get("floor_star")) or cards.floor_star < 2 or cards.floor_star >= 5 \
		or not positive_integer(cards.get("page_size")) or not positive_integer(value.get("card_page_per_star")):
		return false
	var ratio: Variant = cards.get("first_copy")
	if not ratio is Array or ratio.size() != 2 or not ratio.all(func(v): return positive_integer(v)) or ratio[0] < ratio[1]:
		return false
	if packs.size() != 3:
		return false
	for style in ["normal", "premium", "deluxe"]:
		var pack: Variant = packs.get(style)
		if not pack is Dictionary or not pack.get("name") is String or not positive_integer(pack.get("price")) or not positive_integer(pack.get("pity")):
			return false
		for key in ["weights", "pay"]:
			if not pack.get(key) is Array or pack[key].size() != 5 or not pack[key].all(func(v): return positive_integer(v)):
				return false
		if pack.weights.reduce(func(sum, weight): return sum + int(weight), 0) > 0xffffffff:
			return false
		var max_card := ceili(float(pack.pay.max()) * float(ratio[0]) / float(ratio[1]))
		if max_card * int(cards.cards_per_pack) > 1_000_000_000:
			return false
	return true

static func positive_integer(value: Variant, allow_zero: bool = false) -> bool:
	return (value is int or value is float) and is_finite(value) and value == int(value) \
		and value >= (0 if allow_zero else 1) and value <= 1_000_000_000

static func talent_price(id: String) -> int:
	return int(config().talents[id])

static func talent_gate(id: String, nodes: Dictionary) -> String:
	var depth := 0
	while not nodes[id].parent.is_empty():
		id = nodes[id].parent
		depth += 1
	return config().talent_gates.get(str(depth), "")

static func shop_price(base: int, category: String = "") -> int:
	return base * int(config().shop.get(category, config().shop.standard))

static func harvest(seconds: int) -> int:
	return int(config().harvest.get(str(seconds), 0))

static func battle_quote(id: String, first: bool, authored: Dictionary = {}) -> Dictionary:
	var row: Dictionary = config().campaign.get(id, authored)
	return {
		"base": int(row.get("first", 0)) if first else 0,
		"chapter": int(row.get("chapter_end", 0)) if first else 0,
		"replay": int(row.get("replay", 0)) if not first else 0,
	}

static func presented_amount(record: Dictionary, key: String) -> int:
	var amount := int(record.get(key, 0))
	if record.get("economy_version", 0) != VERSION:
		amount *= int(config().legacy_multiplier)
	return amount

static func format(amount: int) -> String:
	var digits := str(absi(amount))
	var result := PackedStringArray()
	while digits.length() > 3:
		result.insert(0, digits.right(3))
		digits = digits.left(-3)
	result.insert(0, digits)
	return ("-" if amount < 0 else "") + ",".join(result)
