extends RefCounted
## Authoritative 24-lamp rules. The caller commits the debit, result and credit together.

const FILE := "res://data/fruit_v4.json"
const Random := preload("res://scripts/garden_guard/s5_arcade_deluxe.gd")
const BET_STEP := 100
## 单项上限 9900：仍然是 100 的整数倍，所以加满时不会出现 9800 之后一次跳两档的观感。
const BET_MAX := 9900
const BET_SLOTS := 8
const SYSTEM := -1
const EMPTY_BETS := [0, 0, 0, 0, 0, 0, 0, 0]
const HISTORY_LIMIT := 24
const STAT_LIMIT := 1_000_000_000_000_000
const PAYOUT_LIMIT := 20_000_000
static var config: Dictionary = load_config()
static var track: Array = config.track.map(func(tile): return tile.map(func(value): return int(value)))
static var eligible: Array = range(track.size()).filter(func(i): return track[i][0] != SYSTEM)
static var bonus: Array = range(track.size()).filter(func(i): return track[i][0] == SYSTEM)
static var stop_weight: int = track.reduce(func(total, tile): return total + int(tile[2]), 0)

static func load_config() -> Dictionary:
	var result: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	var to_int := func(value): return int(value)
	for key in ["large", "small", "low", "side_chickens"]:
		result[key] = result[key].map(to_int)
	result.sides = result.sides.map(func(side): return side.map(to_int))
	# Voice files are optional until the recording is delivered.
	for group in [result.awards, result.notices]:
		for entry in group.values():
			entry.voice_path = str(result.voice_directory).path_join(entry.voice_file)
	return result

static func integer(value: Variant, lower: int, upper: int) -> bool:
	return Random.integer(value, lower, upper)

static func valid_bets(value: Variant) -> bool:
	return value is Array and value.size() == BET_SLOTS and value.all(func(bet):
		return integer(bet, 0, BET_MAX) and int(bet) % BET_STEP == 0)

static func total(values: Array) -> int:
	return values.reduce(func(sum, value): return int(sum) + int(value), 0)

static func draw(rng: Dictionary, count: int) -> int:
	# xorshift32 visits 1 through 2^32−1. Reject the incomplete bucket.
	var limit := 0xffffffff - 0xffffffff % count
	while true:
		var roll := int(rng.rng)
		roll = (roll ^ (roll << 13)) & 0xffffffff
		roll ^= roll >> 17
		roll = (roll ^ (roll << 5)) & 0xffffffff
		rng.rng = roll
		if roll <= limit:
			return roll % count
	return 0

static func pick(rng: Dictionary, keys: Array, weights: Array) -> Variant:
	var roll := draw(rng, total(weights))
	for index in range(keys.size()):
		roll -= int(weights[index])
		if roll < 0:
			return keys[index]
	return keys.back()

static func ids_at(level: int) -> Array:
	return config.awards.keys().filter(func(id): return int(config.awards[id].level) == level \
		and int(config.awards[id].weight) > 0)

static func select_award(rng: Dictionary, max_level: int = 5, exclude: String = "") -> String:
	var levels := range(1, max_level + 1)
	var allowed := levels.filter(func(level): return ids_at(level).any(func(id): return id != exclude))
	var level: int = pick(rng, allowed, allowed.map(func(i): return config.level_weights[i - 1]))
	var keys := ids_at(level).filter(func(id): return id != exclude)
	return pick(rng, keys, keys.map(func(id): return config.awards[id].weight))

static func crossing(start: int, length: int) -> Array:
	var path := []
	for step in range(1, length + 1):
		path.append((start + step) % track.size())
	return path

static func actor_cells(actor: int) -> Array:
	return eligible.filter(func(cell): return track[cell][0] == actor)

static func extreme(actor: int, maximum: bool) -> int:
	var cells := actor_cells(actor)
	var chosen: int = cells.front()
	for cell in cells:
		if (maximum and track[cell][1] > track[chosen][1]) or (not maximum and track[cell][1] < track[chosen][1]):
			chosen = cell
	return chosen

static func sample(rng: Dictionary, cells: Array, count: int) -> Array:
	var available := cells.duplicate()
	var result := []
	for i in range(count):
		result.append(int(available.pop_at(draw(rng, available.size()))))
	return result

static func path_for(rng: Dictionary, meta: Dictionary, stop: int) -> Array:
	match str(meta.kind):
		"sample":
			var cells: Array = eligible if meta.pool == "eligible" else config[meta.pool]
			if meta.pool != "small" and draw(rng, int(config.ratio_scale)) < int(config.low_weight):
				cells = config.low if meta.pool == "eligible" else config.low.filter(func(cell): return cell in config.large)
			return sample(rng, cells, int(meta.count))
		"fixed":
			return meta.cells.map(func(cell): return int(cell))
		"sides":
			return config.sides.map(func(side): return int(side[draw(rng, side.size())]))
		"train":
			var low := int(config.train_lengths[0])
			return crossing(stop, low + draw(rng, int(config.train_lengths[1]) - low + 1))
		"full":
			return crossing(stop, track.size())
		"actors":
			return range(BET_SLOTS).map(func(actor): return sample(rng, actor_cells(actor), 1)[0])
		"minimum", "maximum":
			return range(BET_SLOTS).map(func(actor): return extreme(actor, meta.kind == "maximum"))
	return []

static func lamp(bets: Array, index: int, factor: int = 1) -> Dictionary:
	var tile: Array = track[index]
	var actor: int = tile[0]
	return {"cell": index, "actor": actor, "multiplier": tile[1], "factor": factor,
		"paid": int(bets[actor]) * int(tile[1]) * factor if actor != SYSTEM else 0}

static func event(id: String, bets: Array, path: Array, pool: int, parent: int, source: String,
		order: int, factor: int = 1) -> Dictionary:
	var meta: Dictionary = config.awards[id]
	var cells := path.map(func(index): return lamp(bets, int(index), factor))
	var direct := pool if id == "jackpot" else 0
	var cumulative := direct
	for cell in cells:
		cumulative += int(cell.paid)
		cell.cumulative = cumulative
	return {"id": id, "name": meta.name, "level": int(meta.level), "event_type": meta.event_type,
		"audio_id": meta.audio_id, "voice_path": meta.voice_path, "central": meta.central,
		"compound": meta.compound, "super": id == "chicken_super", "jackpot": id == "jackpot",
		"source": source, "event_id": order, "order": order, "parent": parent, "path": path, "cells": cells, "factor": factor,
		"direct_paid": direct, "paid": cumulative}

static func roll(rng: Dictionary, bets: Array, pool: int) -> Dictionary:
	var stop: int = pick(rng, range(track.size()), track.map(func(tile): return tile[2]))
	var id := ""
	if stop == int(config.center_chicken):
		id = "chicken_super"
	elif stop in bonus:
		id = select_award(rng)
	elif stop in config.side_chickens and draw(rng, int(config.ratio_scale)) < int(config.side_extra_weight):
		id = select_award(rng, 3)
	return resolve(rng, bets, pool, stop, id)

static func resolve(rng: Dictionary, bets: Array, pool: int, stop: int, id: String,
		path_override: Array = []) -> Dictionary:
	var base := {} if stop in bonus or stop == int(config.center_chicken) else lamp(bets, stop)
	var source := "bonus_cell" if stop in bonus else "center_chicken" if base.is_empty() else "side_chicken"
	var events := []
	if not id.is_empty():
		var meta: Dictionary = config.awards[id]
		var factor := 2 if id == "grand_slam" else 1
		var path := path_for(rng, meta, stop) if path_override.is_empty() else path_override
		events.append(event(id, bets, path, pool, -1, source, 0, factor))
		if meta.compound:
			var first := select_award(rng, 3)
			var child_factor := 2 if id == "double_award" else 1
			events.append(event(first, bets, path_for(rng, config.awards[first], stop), pool, 0, "compound", 1, child_factor))
			if child_factor == 1:
				var second := select_award(rng, 3, first if id == "chain_award" else "")
				events.append(event(second, bets, path_for(rng, config.awards[second], stop), pool, 0, "compound", 2))
	var paid := int(base.get("paid", 0))
	for entry in events:
		paid += int(entry.paid)
		entry.round_cumulative = paid
	var stake := total(bets)
	var next_pool := int(config.jackpot.seed) if id == "jackpot" else mini(int(config.jackpot.max), pool + int(config.jackpot.increment))
	return {"stop": stop, "bets": bets.duplicate(), "base": base, "events": events, "stake": stake,
		"paid": paid, "net": paid - stake, "pool_before": pool, "pool_after": next_pool}

## 只读预览。`pool` 只影响预览快照里彩金的展示金额，
## 让「彩金演出预览」能显示当前真实池额；不写存档、不参与结算。
static func preview(id: String, bets: Array = EMPTY_BETS, seed_value: int = 1,
		stop: int = -1, path: Array = [], pool: int = -1) -> Dictionary:
	if not config.awards.has(id) and not id.is_empty():
		return {}
	if not valid_bets(bets) or not integer(seed_value, 1, 0xffffffff):
		return {}
	var anchor := stop if stop >= 0 else int(config.center_chicken) if id == "chicken_super" else int(bonus.front())
	if anchor >= track.size():
		return {}
	if not id.is_empty():
		var source := "bonus_cell" if anchor in bonus else "center_chicken" if anchor == int(config.center_chicken) else "side_chicken"
		if source not in config.awards[id].sources or (source == "side_chicken" and anchor not in config.side_chickens):
			return {}
		if not path.is_empty() and not valid_path(path, config.awards[id], anchor):
			return {}
	elif anchor in bonus or anchor == int(config.center_chicken):
		return {}
	var jackpot_pool := int(config.jackpot.seed) if pool < 0 else clampi(pool,
		int(config.jackpot.seed), int(config.jackpot.max))
	var snapshot := resolve({"rng": seed_value}, bets, jackpot_pool, anchor, id, path)
	snapshot.preview = true
	return snapshot

static func history_default() -> Dictionary:
	return {"version": 1, "pool": int(config.jackpot.seed), "bets": EMPTY_BETS.duplicate(),
		"stake": 0, "paid": 0, "net": 0, "rounds": 0, "peak_paid": 0, "peak_net": 0,
		"counts": {}, "recent": [], "jackpots": [], "last_hit_round": 0}

static func record(book: Dictionary, result: Dictionary) -> void:
	book.pool = result.pool_after
	book.bets = result.bets.duplicate()
	book.rounds = mini(STAT_LIMIT, int(book.rounds) + 1)
	book.stake = mini(STAT_LIMIT, int(book.stake) + int(result.stake))
	book.paid = mini(STAT_LIMIT, int(book.paid) + int(result.paid))
	book.net = int(book.paid) - int(book.stake)
	book.peak_paid = maxi(int(book.peak_paid), int(result.paid))
	book.peak_net = int(result.net) if int(book.rounds) == 1 else maxi(int(book.peak_net), int(result.net))
	var ids := []
	var major := false
	for item in result.events:
		var id: String = item.id
		book.counts[id] = mini(STAT_LIMIT, int(book.counts.get(id, 0)) + 1)
		ids.append(id)
		major = major or int(item.level) >= 3
	if major:
		var entry := {"id": result.id, "number": book.rounds, "awards": ids, "stake": result.stake, "paid": result.paid, "net": result.net}
		book.recent.append(entry)
		book.recent = book.recent.slice(-HISTORY_LIMIT)
		if "jackpot" in ids:
			book.last_hit_round = book.rounds
			book.jackpots.append(entry.duplicate(true))
			book.jackpots = book.jackpots.slice(-HISTORY_LIMIT)

static func catalog(book: Dictionary) -> Array:
	var entries := []
	for item in config.awards.values():
		var entry: Dictionary = item.duplicate(true)
		entry.fixed_cells = entry.get("cells", []).map(func(index): return int(index))
		for key in ["weight", "pool", "kind", "count", "cells"]:
			entry.erase(key)
		entry.trigger_count = int(book.get("counts", {}).get(entry.id, 0))
		entry.seen = entry.trigger_count > 0
		entries.append(entry)
	return entries

static func history_view(book: Dictionary) -> Dictionary:
	var result := book.duplicate(true)
	for key in ["recent", "jackpots"]:
		for entry in result[key]:
			entry.award_names = entry.awards.map(func(id): return config.awards[id].history_name)
	return result

static func valid_history(value: Variant) -> bool:
	if not value is Dictionary or value.get("version") != 1 or not valid_bets(value.get("bets")) \
			or not integer(value.get("pool"), int(config.jackpot.seed), int(config.jackpot.max)):
		return false
	for key in ["stake", "paid", "rounds"]:
		if not integer(value.get(key), 0, STAT_LIMIT):
			return false
	if not integer(value.get("peak_paid"), 0, PAYOUT_LIMIT) \
			or not integer(value.get("peak_net"), -BET_SLOTS * BET_MAX, PAYOUT_LIMIT) \
			or value.get("net") != int(value.paid) - int(value.stake) or not value.get("counts") is Dictionary:
		return false
	if not integer(value.get("last_hit_round"), 0, int(value.rounds)):
		return false
	var since_hit := int(value.rounds) - int(value.last_hit_round)
	var expected_pool := mini(int(config.jackpot.max), int(config.jackpot.seed) + since_hit * int(config.jackpot.increment))
	if value.pool != expected_pool:
		return false
	for id in value.counts:
		if not config.awards.has(id) or not integer(value.counts[id], 1, mini(STAT_LIMIT, 2 * int(value.rounds))):
			return false
	for key in ["recent", "jackpots"]:
		var entries: Variant = value.get(key)
		if not entries is Array or entries.size() > HISTORY_LIMIT:
			return false
		var previous := 0
		var previous_number := 0
		for entry in entries:
			if not entry is Dictionary or not integer(entry.get("id"), previous + 1, STAT_LIMIT) \
					or not integer(entry.get("number"), previous_number + 1, int(value.rounds)) \
					or not integer(entry.get("stake"), BET_STEP, BET_SLOTS * BET_MAX) \
					or not integer(entry.get("paid"), 0, PAYOUT_LIMIT) or entry.get("net") != int(entry.paid) - int(entry.stake) \
					or not entry.get("awards") is Array or entry.awards.is_empty() or entry.awards.size() > 3 \
					or not entry.awards.all(func(id): return config.awards.has(id)) \
					or (key == "jackpots" and "jackpot" not in entry.awards):
				return false
			previous = int(entry.id)
			previous_number = int(entry.number)
	if value.jackpots.is_empty():
		return value.last_hit_round == 0 and not value.counts.has("jackpot")
	return value.jackpots.back().number == value.last_hit_round and int(value.counts.get("jackpot", 0)) >= value.jackpots.size()

static func max_payout(bets: Array, pool: int) -> int:
	# Double award + a 24-lamp train attains this bound. Side chickens
	# can add one primary lamp to one base path, which stays below it.
	var all := 0
	for index in eligible:
		all += int(lamp(bets, index).paid)
	return maxi(pool, 2 * all)

static func unique_cells(cells: Array) -> Dictionary:
	var seen := {}
	for cell in cells:
		seen[cell] = true
	return seen

static func valid_path(path: Variant, meta: Dictionary, stop: int) -> bool:
	if not path is Array or path.size() > track.size() \
			or not path.all(func(cell): return integer(cell, 0, track.size() - 1)):
		return false
	var cells: Array = path.map(func(cell): return int(cell))
	match str(meta.kind):
		"sample":
			var pool: Array = eligible if meta.pool == "eligible" else config[meta.pool]
			return cells.size() == int(meta.count) and cells.size() == unique_cells(cells).size() \
				and cells.all(func(cell): return cell in pool)
		"sides":
			if cells.size() != config.sides.size():
				return false
			for i in range(cells.size()):
				if cells[i] not in config.sides[i]:
					return false
			return true
		"train":
			return cells.size() >= int(config.train_lengths[0]) and cells.size() <= int(config.train_lengths[1]) 				and cells == crossing(stop, cells.size())
		"actors":
			if cells.size() != BET_SLOTS:
				return false
			for i in range(cells.size()):
				if track[cells[i]][0] != i:
					return false
			return true
	return cells == path_for({"rng": 1}, meta, stop)

static func valid_round(value: Variant, bets: Array) -> bool:
	if not value is Dictionary or value.has("preview") or not valid_bets(value.get("bets")) or not matches(value.bets, bets) \
			or not integer(value.get("id"), 1, STAT_LIMIT) or not integer(value.get("stop"), 0, track.size() - 1) \
			or not integer(value.get("balance"), 0, 1_000_000_000) \
			or not integer(value.get("pool_before"), int(config.jackpot.seed), int(config.jackpot.max)) \
			or not value.get("events") is Array or value.events.size() > 3:
		return false
	var stop := int(value.stop)
	var pool := int(value.pool_before)
	var source := "bonus_cell" if stop in bonus else "center_chicken" if stop == int(config.center_chicken) else "side_chicken"
	var base := {} if source != "side_chicken" else lamp(bets, stop)
	if not matches(value.get("base"), base) or (source != "side_chicken" and value.events.is_empty()) \
			or (not value.events.is_empty() and source == "side_chicken" and stop not in config.side_chickens):
		return false
	var paid := int(base.get("paid", 0))
	var root := ""
	var root_kind := ""
	var first := ""
	for index in range(value.events.size()):
		var entry: Variant = value.events[index]
		if not entry is Dictionary or not config.awards.has(entry.get("id")):
			return false
		var id: String = entry.id
		var meta: Dictionary = config.awards[id]
		var entry_source := source if index == 0 else "compound"
		if entry_source not in meta.sources or not valid_path(entry.get("path"), meta, stop):
			return false
		if index == 0:
			root = id
			root_kind = meta.kind
			var child_count := 1 if root_kind == "double" else 2 if root_kind in ["chain", "extra"] else 0
			if value.events.size() != 1 + child_count:
				return false
		elif index == 1:
			first = id
		elif root_kind == "chain" and first == id:
			return false
		var factor := 2 if id == "grand_slam" or (index == 1 and root_kind == "double") else 1
		var rebuilt := event(id, bets, entry.path, pool, -1 if index == 0 else 0, entry_source, index, factor)
		paid += int(rebuilt.paid)
		rebuilt.round_cumulative = paid
		if not matches(entry, rebuilt):
			return false
	var stake := total(bets)
	var next_pool := int(config.jackpot.seed) if root == "jackpot" else mini(int(config.jackpot.max), pool + int(config.jackpot.increment))
	return value.get("stake") == stake and value.get("paid") == paid and value.get("net") == paid - stake \
		and value.get("pool_after") == next_pool

# JSON restores numeric values as floats, including nested lamp records.
static func matches(saved: Variant, expected: Variant) -> bool:
	if expected is Dictionary:
		if not saved is Dictionary or saved.size() != expected.size():
			return false
		for key in expected:
			if not saved.has(key) or not matches(saved[key], expected[key]):
				return false
		return true
	if expected is Array:
		if not saved is Array or saved.size() != expected.size():
			return false
		for i in range(expected.size()):
			if not matches(saved[i], expected[i]):
				return false
		return true
	return saved == expected
