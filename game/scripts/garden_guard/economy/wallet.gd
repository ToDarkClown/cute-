extends RefCounted

const Rules := preload("res://scripts/garden_guard/economy/rules.gd")
const MAX_BALANCE := 1_000_000_000
const MAX_STAT := 1_000_000_000_000_000
const HISTORY := 256
static var dev_rejected: Callable
const SOURCES := ["opening", "legacy", "campaign", "garden", "garden_plot", "talent",
	"specialization", "garden_building", "campaign_defeat", "shop", "toy", "furniture", "arcade",
	"card_buy", "card_return", "card_page", "cabinet_stake", "cabinet_return", "online_gift"]

static func initialize(profile: Dictionary, new_profile: bool) -> void:
	profile.economy_version = Rules.VERSION
	profile.economy = {"recent": [], "totals": {}, "watermarks": {}}
	if new_profile:
		credit(profile, int(Rules.config().opening), "opening", "opening")
	else:
		profile.coins = int(profile.coins) * int(Rules.config().legacy_multiplier)

static func legacy_balance(profile: Dictionary, amount: int) -> void:
	profile.coins = clampi(amount, 0, MAX_BALANCE)

static func credit(profile: Dictionary, amount: Variant, source: String, tx_id: String,
		channel: String = "", sequence: int = 0, active_ms: int = 0) -> Dictionary:
	var valid: bool = amount is int and amount >= 0 and amount <= MAX_BALANCE
	return balance_change(profile, amount if valid else MAX_BALANCE + 1, source, tx_id, channel, sequence, active_ms)

static func spend(profile: Dictionary, amount: Variant, source: String, tx_id: String,
		channel: String = "", sequence: int = 0) -> Dictionary:
	var valid: bool = amount is int and amount >= 0 and amount <= MAX_BALANCE
	return balance_change(profile, -amount if valid else MAX_BALANCE + 1, source, tx_id, channel, sequence)

static func balance_change(profile: Dictionary, delta: int, source: String, tx_id: String,
		channel: String = "", sequence: int = 0, active_ms: int = 0) -> Dictionary:
	var before: int = profile.coins
	var result := {"ok": false, "reason": "", "requested": delta, "applied": 0,
		"balance_before": before, "balance_after": before, "tx_id": tx_id, "rules_version": Rules.VERSION}
	if source not in SOURCES or tx_id.is_empty() or delta < -MAX_BALANCE or delta > MAX_BALANCE or active_ms < 0 or active_ms > 1_000_000_000_000:
		return reject(profile, result, "invalid")
	var book: Dictionary = profile.economy
	if not channel.is_empty() and (sequence > MAX_STAT or sequence <= int(book.watermarks.get(channel, 0))):
		return reject(profile, result, "duplicate")
	if channel.is_empty() and book.recent.any(func(entry):
		return entry.get("source") == source and entry.get("tx_id") == tx_id):
		return reject(profile, result, "duplicate")
	if delta < 0 and before < -delta:
		return reject(profile, result, "funds")
	var after := mini(MAX_BALANCE, before + delta)
	var applied := after - before
	profile.coins = after
	result.ok = true
	result.applied = applied
	result.balance_after = after
	if not channel.is_empty():
		book.watermarks[channel] = sequence
	var stats: Dictionary = book.totals.get_or_add(source,
		{"income": 0, "spend": 0, "refund": 0, "net": 0, "count": 0, "active_ms": 0})
	var key := "refund" if source == "card_return" else "income" if delta >= 0 else "spend"
	stats[key] = mini(MAX_STAT, int(stats[key]) + absi(applied))
	stats.net = clampi(int(stats.net) + applied, -MAX_STAT, MAX_STAT)
	stats.count = mini(MAX_STAT, int(stats.count) + 1)
	stats.active_ms = mini(MAX_STAT, int(stats.active_ms) + active_ms)
	book.recent.append(result.merged({"source":source,"active_ms":active_ms},true))
	if book.recent.size() > HISTORY:
		book.recent.pop_front()
	return result

static func reject(profile: Dictionary, result: Dictionary, reason: String) -> Dictionary:
	result.reason = reason
	if dev_rejected.is_valid():
		dev_rejected.call(profile, reason)
	return result
