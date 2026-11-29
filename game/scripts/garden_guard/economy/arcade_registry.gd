extends RefCounted

const Wallet := preload("res://scripts/garden_guard/economy/wallet.gd")
const MAX_CREDIT := 999_999_999
const MAX_ACTIVE_MS := 1_000_000_000_000
static var extensions: Dictionary = {}
static var dev_settled: Callable

static func register(id: String, policy: Dictionary, validate: Callable) -> bool:
	if id.is_empty() or Wallet.Rules.config().arcade.has(id) or extensions.has(id) or not validate.is_valid():
		return false
	if not policy.get("coefficient") is Array or policy.coefficient.size() != 2:
		return false
	for value in policy.coefficient:
		if not value is int or value < 1 or value > 10000:
			return false
	if not policy.get("clear") is int or policy.clear < 0 or policy.clear > Wallet.MAX_BALANCE:
		return false
	extensions[id] = {"policy": policy.duplicate(true), "validate": validate}
	return true

static func quote(kind: String, credit: int, active_ms: int, stage: int = 0, previous_clear: int = 0, detail: Variant = null) -> int:
	var policy: Dictionary = Wallet.Rules.config().arcade.get(kind, extensions.get(kind, {}).get("policy", {}))
	if policy.is_empty() or credit < 0 or credit > MAX_CREDIT or active_ms < 0 or active_ms > MAX_ACTIVE_MS or stage < 0:
		return -1
	if previous_clear < 0 or (stage > 0 and int(policy.clear) < 1):
		return -1
	if extensions.has(kind) and not extensions[kind].validate.call(credit, active_ms, stage):
		return -1
	var ratio: Array = policy.coefficient
	@warning_ignore("integer_division")
	var raw := credit * int(ratio[0]) / int(ratio[1])
	if stage > 0:
		raw += int(policy.clear)
		if stage % 5 == 0:
			raw += int(policy.get("boss", 0))
	@warning_ignore("integer_division")
	var capped := mini(raw, int(Wallet.Rules.config().arcade_rate) * active_ms / 60000)
	var first := stage > previous_clear and (stage <= 5 or stage % 5 == 0)
	var milestone := int(Wallet.Rules.config().arcade_milestone) if first else 0
	if detail != null:
		detail.merge({"regular":capped, "first":milestone, "withheld":raw-capped})
	return mini(Wallet.MAX_BALANCE, capped + milestone)

static func credit(activity: Dictionary) -> int:
	if activity.has("bubble"):
		return int(activity.bubble.credit)
	return maxi(0, int(activity.get("economy_credit", activity.get("score", 0))))

static func note_credit(activity: Dictionary, points: int) -> void:
	activity.economy_credit = mini(MAX_CREDIT, credit(activity) + points)

static func cleared_stage(activity: Dictionary) -> int:
	if activity.has("breakout") and activity.breakout.left == 0:
		return int(activity.stage)
	if activity.has("bubble") and activity.bubble.cleared == activity.stage:
		return int(activity.stage)
	if activity.has("marble") and activity.get("level_done", false):
		return int(activity.level)
	return 0

static func past_clear(camp: Dictionary, kind: String) -> int:
	match kind:
		"play_ball": return maxi(0, int(camp.get("breakout_checkpoint", 1)) - 1)
		"play_bubble": return int(camp.get("bubble_stage", {}).get("cleared", 0))
		"play_marble": return int(camp.get("arcade_progress", {}).get("levels", {}).get(kind, {}).get("cleared", 0))
		"play_sky": return int(camp.get("sky_progress", {}).get("cleared", 0))
	return 0

static func settle(state: Dictionary, activity: Dictionary, total_credit: int, elapsed_ms: int,
		stage: int = 0, marker: String = "end", legacy_amount: int = 0) -> Dictionary:
	var kind: String = activity.kind
	var progress: Dictionary = activity.get_or_add("economy_checkpoint",
		{"sequence": 0, "credit": 0, "elapsed_ms": 0, "marker": "", "paid": 0})
	if progress.marker == marker:
		return Wallet.reject(state.profile, {"ok":false}, "duplicate")
	var records: Dictionary = state.camp.get_or_add("economy_arcade_clears", {})
	var previous := maxi(int(records.get(kind, 0)), past_clear(state.camp, kind))
	var detail: Variant = {} if dev_settled.is_valid() else null
	var amount := quote(kind, total_credit - int(progress.credit), elapsed_ms - int(progress.elapsed_ms), stage, previous, detail)
	if activity.get("economy_legacy", false):
		amount = legacy_amount * int(Wallet.Rules.config().legacy_multiplier)
		if detail != null:
			detail = {"regular":amount, "first":0, "withheld":0}
	if amount < 0:
		return Wallet.reject(state.profile, {"ok":false}, "invalid")
	var sequence := int(progress.sequence) + 1
	var watermark := int(state.profile.economy.watermarks.get("arcade", 0)) + 1
	var result := Wallet.credit(state.profile, amount, "arcade",
		"%s/%d/%d/%d" % [kind, activity.id, int(activity.get("economy_attempt", 1)), sequence], "arcade", watermark,
		maxi(0, elapsed_ms - int(progress.elapsed_ms)))
	if result.ok:
		if detail != null:
			detail.merge({"tx_id":result.tx_id, "stage":stage, "marker":marker})
			dev_settled.call(state.profile, detail)
		progress.sequence = sequence
		progress.credit = total_credit
		progress.elapsed_ms = elapsed_ms
		progress.marker = marker
		progress.paid = int(progress.paid) + int(result.applied)
		if stage > previous:
			records[kind] = stage
	return result

static func preview(activity: Dictionary) -> int:
	var checkpoint: Dictionary = activity.get("economy_checkpoint", {})
	var pending := quote(activity.kind, credit(activity) - int(checkpoint.get("credit", 0)),
		int(activity.get("economy_ms", 0.0)) - int(checkpoint.get("elapsed_ms", 0)))
	return mini(Wallet.MAX_BALANCE, int(checkpoint.get("paid", 0)) + maxi(0, pending))

static func retry(activity: Dictionary) -> void:
	if activity.has("economy_checkpoint"):
		activity.economy_checkpoint.credit = credit(activity)
		activity.economy_checkpoint.elapsed_ms = int(activity.get("economy_ms", 0.0))
