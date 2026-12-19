extends RefCounted

## The unchanged amount for one optional unlock. Only the level's frozen
## initial list and this mission's remaining seals are persisted, not pricing.
const LEGACY_LEVEL := "G017"
const LEGACY_PADS := [2, 4, 9]
const COST := 2
const FIELD := "grain_pad_ids"

static func valid_level(level: Dictionary) -> bool:
	if not level.has(FIELD):return true
	var configured: Variant = level[FIELD]
	var recipe: Variant = level.get("recipe")
	if (not configured is Array or configured.is_empty() or configured.size() > 3
			or not recipe is Dictionary or not recipe.get("pad_cells") is Array
			or level.get("campaign_rules", 1) != 2):
		return false
	var id: String = str(level.get("id",""))
	if id.length() != 4 or not id.begins_with("G") or not id.substr(1).is_valid_int() or int(id.substr(1)) < 17:
		return false
	var count: int = recipe.pad_cells.size()
	var team: Variant = level.get("team_cap", 0)
	if not team is int or team < 4 or count - configured.size() < team:return false
	var seen := {}
	for pad in configured:
		if not pad is int or pad < 0 or pad >= count or pad in seen:return false
		seen[pad] = true
	return true

static func install(b: Dictionary, level: Dictionary, previous: Dictionary, retry: bool, official: bool) -> void:
	if not official:return
	if level.has(FIELD) and valid_level(level):
		# level is the retry snapshot when the player deliberately restarts an
		# existing historically authored sortie. A new sortie sees today's data.
		b.grain_sealed_pads = level[FIELD].duplicate()
	elif b.level == LEGACY_LEVEL and (not retry or previous.has("grain_sealed_pads")):
		# Pilot saves, including a partially unlocked old run, still mean the
		# original three pads on a deliberate full replay of that snapshot.
		b.grain_sealed_pads = LEGACY_PADS.duplicate()

static func sealed(b: Dictionary) -> Array:
	return b.get("grain_sealed_pads", [])

static func blocked(b: Dictionary, pad: int) -> bool:
	return pad in sealed(b)

static func purchase_error(b: Dictionary, pad: int) -> String:
	if not blocked(b,pad):return "这个守位已经开放"
	if b.phase != "prep":return "备战时才能解锁守位"
	if int(b.food) < COST:return "还差 %d 筹备粮" % (COST - int(b.food))
	return ""

static func buy(m: RefCounted, pad: int) -> String:
	var b: Dictionary = m.state.battle
	var error := purchase_error(b,pad)
	if not error.is_empty():return error
	var before: Dictionary = m.state.duplicate(true)
	b.food -= COST
	b.grain_sealed_pads.erase(pad)
	# Commit grain and seal removal as one write. This does not touch the wallet.
	return "" if m.commit_economy(before) else m.last_error

static func valid(b: Dictionary) -> bool:
	if not b.has("grain_sealed_pads"):return true
	var pads: Variant = b.grain_sealed_pads
	var snapshot: Variant = b.get("campaign_snapshot", {})
	if not snapshot is Dictionary or not snapshot.get("level", {}) is Dictionary:return false
	var level: Dictionary = snapshot.get("level", {})
	var allowed: Array = []
	if level.has(FIELD):
		if level.get("id") != b.get("level") or not valid_level(level):return false
		allowed = level[FIELD]
	elif b.get("level") == LEGACY_LEVEL:
		allowed = LEGACY_PADS
	if allowed.is_empty() or not pads is Array or pads.size() > allowed.size():return false
	var seen := {}
	for pad in pads:
		if not pad is int or not pad in allowed or pad in seen:return false
		seen[pad] = true
	var guardians: Variant = b.get("guardians", [])
	if not guardians is Array:return false
	for guard in guardians:
		if guard is Dictionary and guard.get("pad") in seen:return false
	return true
