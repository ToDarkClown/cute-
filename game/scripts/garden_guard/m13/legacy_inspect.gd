extends RefCounted
## Candidate preflight ONLY: no file IO, save(), or money grant. Never launch an old
## battle geometry as a new one. The original file and its battle remain untouched.
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")

static func inspect_copy(raw: Dictionary) -> Dictionary:
	var version: int = int(raw.get("schema_version", 0))
	if version < 1 or version >= 5:
		return {"ok":false,"reason":"not pre-S5"}
	var store = Store.new()
	if not store.valid(raw):
		return {"ok":false,"reason":store.error}
	var copy: Dictionary = Model.normalize(raw)
	var added: Array = []
	if not copy.profile.has("tree"):
		# S1–S4 lacked this S5 node list. S5.grant_s5 reads it before
		# Progress.install normally initializes it. Only fill the absent key.
		copy.profile.tree = []
		added.append("profile.tree")
	var normalized: Dictionary = Model.new().migrate(copy)
	if normalized.is_empty():return {"ok":false,"reason":"legacy normalization refused"}
	# Diagnostic snapshot is NOT an accepted playable save or a wallet.
	var game_ok: bool = store.valid(normalized)
	return {"ok":true,"source_version":version,"schema":normalized.schema_version,
		"prior_active": not raw.battle.is_empty(),"retained_active":not normalized.battle.is_empty(),
		"decision":"hold_active" if not raw.battle.is_empty() else "requires_review",
		"optional_defaults":added,"native_normalized_valid":game_ok,"native_error":store.error,
		"shadow_coins":normalized.profile.get("coins",0)}
