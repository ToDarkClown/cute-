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
	if not value.campaign is Dictionary or value.campaign.size() != 100 or not value.talents is Dictionary or value.talents.size() != 28:
		return false
	for index in range(1, 101):
		var row: Variant = value.campaign.get("G%03d" % index)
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

static func battle_quote(id: String, first: bool) -> Dictionary:
	var row: Dictionary = config().campaign.get(id, {})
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
