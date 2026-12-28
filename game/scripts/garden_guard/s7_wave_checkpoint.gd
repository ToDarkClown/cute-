extends RefCounted

## At most one boundary per live mission. A detached native copy preserves
## runtime types and candidate order; only the corruption check is canonicalized.
## This checksum detects damage; it is not an anti-cheat/security boundary.
const VERSION := 1
const MAX_BYTES := 2 * 1024 * 1024
const GrainPads := preload("res://scripts/garden_guard/s7_grain_pads.gd")
const SHARED := ["route", "balance_level", "balance_snapshot", "campaign_snapshot", "mechanics"]
const IDENTICAL := ["id", "level", "map", "seed", "ruleset", "balance_revision", "tactics_revision",
		"skill_revision", "skill_locks", "clover_triage_revision", "modifier", "elite", "assist_used", "tree", "growth_ranks", "campaign_recruits", "campaign_systems"]


static func revision(b: Dictionary) -> int:
	return int(b.get("campaign_snapshot", {}).get("level", {}).get("content_revision", 1))


static func signature(model: RefCounted, snapshot: Dictionary) -> String:
	# The save reader converts integral floats to integers. Hash a normalized
	# copy only; do not change e.g. an in-game buff_multiplier of 1.0 to 1.
	var text := JSON.stringify(model.normalize(snapshot), "", true)
	return text.sha256_text() if text.length() <= MAX_BYTES else ""


static func capture(model: RefCounted, b: Dictionary) -> void:
	# No previous boundary, permanent profile, camp, settings, or repeated
	# immutable level/schedule/geometry. Only combat state can be rewound.
	var snapshot := b.duplicate()
	snapshot.erase("wave_checkpoint")
	for field in SHARED:
		snapshot.erase(field)
	b.wave_checkpoint = {"version": VERSION, "level_revision": revision(b), "wave": b.wave,
			"payload": snapshot.duplicate(true), "checksum": signature(model, snapshot)}


static func decode(model: RefCounted, b: Dictionary) -> Dictionary:
	var checkpoint: Variant = b.get("wave_checkpoint")
	if not checkpoint is Dictionary or checkpoint.get("version") != VERSION \
			or checkpoint.get("level_revision") != revision(b) or not checkpoint.get("payload") is Dictionary:
		return {}
	var restored: Dictionary = checkpoint.payload.duplicate(true)
	var digest := signature(model, restored)
	if digest.is_empty() or digest != checkpoint.get("checksum"):
		return {}
	for key in IDENTICAL:
		if restored.get(key) != b.get(key):
			return {}
	for field in SHARED:
		if restored.has(field):
			return {}
		if b.has(field):
			restored[field] = b[field]
	# A private experiment may validate its own authored footprint; the default remains the campaign validator.
	if model.has_method("validate_trial_wave_seals") and ("--test-user" in OS.get_cmdline_user_args() or model.has_method("m14_active") and model.m14_active()):
		if not model.call("validate_trial_wave_seals", restored):return {}
	elif not GrainPads.valid(restored):return {}
	if restored.has("wave_checkpoint") or restored.has("defeat_reward") or restored.has("coins_earned") \
			or restored.has("report_saved") or restored.has("editor_preview") or restored.has("growth_preview"):
		return {}
	if restored.get("phase") not in ["reward", "prep"] or restored.get("after_rewards") != "prep" \
			or not restored.get("report") is Dictionary or restored.report.get("mission") != b.get("id") \
			or not restored.get("wave") is int or restored.wave != checkpoint.get("wave") \
			or not restored.get("grown_waves") is Array or restored.grown_waves.size() != restored.wave:
		return {}
	var count: int = b.get("balance_level", b.get("campaign_snapshot", {}).get("level", {})).get("waves", []).size()
	if count == 0:
		count = model.level(b.level).waves.size()
	# In the final harvest grace period the counter has already advanced once.
	# Still return to the beginning of the last wave, never a fictitious N + 1.
	if restored.wave < 0 or restored.wave >= count or (restored.wave != b.wave and not (
			b.wave == count and restored.wave == count - 1 and b.get("goal_deferred", false))):
		return {}
	for i in restored.wave:
		if restored.grown_waves[i] != i:
			return {}
	return restored
