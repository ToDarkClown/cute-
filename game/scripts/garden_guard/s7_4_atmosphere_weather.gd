extends RefCounted
## Session-only presentation RNG. No battle/saved dictionary is ever modified.
const MEDIUM := 1
var _rng := RandomNumberGenerator.new()
var _last_by_level: Dictionary = {}
var _active_battle: Dictionary = {}
var _active_tier := -1

func _init() -> void:
	_rng.randomize()

static func _winter(level_id: String) -> bool:
	if level_id.length() != 4 or not level_id.begins_with("G") or not level_id.substr(1).is_valid_int():
		return false
	return int(level_id.substr(1)) in range(201, 251)

func restore(battle: Dictionary) -> void:
	# Saves from earlier versions contain no weather. Loading a battle keeps a
	# neutral fallback, instead of pretending a resumed battle is a new entry.
	var level_id := str(battle.get("level", ""))
	if not _winter(level_id):
		return
	_active_battle = battle
	_active_tier = MEDIUM
	_last_by_level[level_id] = MEDIUM

func tier_for(battle: Dictionary) -> int:
	var level_id := str(battle.get("level", ""))
	if not _winter(level_id):
		return -1
	if is_same(_active_battle, battle):
		return _active_tier
	var last := int(_last_by_level.get(level_id, -1))
	var next := _rng.randi_range(0, 2) if last < 0 else _rng.randi_range(0, 1)
	if last >= 0 and next >= last:
		next += 1
	_active_battle = battle
	_active_tier = next
	_last_by_level[level_id] = next
	return next
