extends RefCounted
## M13 candidate only. The old M67 checkpoints had no camp. Fresh and historical
## candidates retain the initialized camp; an explicitly malformed context fails closed.
const SCHEMA := "m13.carry/1"
const META := &"m13_migration_provenance"

static func restore_context(model, progress: Variant) -> bool:
	if progress == null or (progress is Dictionary and not progress.has("m13_context")):
		return true
	if not progress is Dictionary or not progress.m13_context is Dictionary:
		return false
	var ctx: Dictionary = progress.m13_context
	if ctx.get("schema") != SCHEMA or not ctx.get("camp") is Dictionary or not ctx.get("provenance") is Dictionary:
		return false
	if ctx.camp.is_empty() or not ctx.camp.get("pet_life") is Dictionary or not ctx.camp.get("friendship") is Dictionary:
		return false
	model.state.camp = ctx.camp.duplicate(true)
	model.set_meta(META, ctx.provenance.duplicate(true))
	return true

static func extend_snapshot(model, progress: Dictionary) -> Dictionary:
	var result := progress.duplicate(true)
	result["m13_context"] = {"schema": SCHEMA, "camp": model.state.camp.duplicate(true), "provenance": model.get_meta(META, {}).duplicate(true)}
	return result
