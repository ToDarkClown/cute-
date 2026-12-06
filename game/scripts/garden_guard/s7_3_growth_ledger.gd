extends RefCounted
## Replays a fixed purchase policy over successive clear rewards in an isolated profile.
const Profiles := preload("res://scripts/garden_guard/s7_growth_profiles.gd")

static func apply(model: RefCounted, id: String, payouts: Array, after: int, omit: Array = [], clear_order: Array = []) -> Dictionary:
	var growth: GDScript = model.Growth
	var profile: Dictionary = model.state.profile
	var plan: Dictionary = Profiles.PROFILES[id]
	var opening: int = model.Economy.config().opening
	var purchases := []
	var income := 0
	var spent := 0
	var budget := 0
	var old_horizon: int = model.preview_growth_after
	var registry: Dictionary = growth.items()
	var sequence: Array = Profiles.PRIORITIES[plan.style].duplicate()
	if id in ["D", "E", "G"]:
		for key in registry:
			if registry[key].kind == "talents" and key not in sequence:
				sequence.append(key)
	var partners: Array = Profiles.PARTNER_PRIORITIES[plan.style].duplicate()
	if id in ["D", "E"]:
		for key in growth.config().partners:
			if key not in partners:
				partners.append(key)
	if id == "G":
		return Profiles.install(model, id, after, omit, 0)
	if "partners" in omit:
		partners.clear()
	if "talents" in omit:
		sequence.clear()
	if id == "F":
		model.grant_campaign_preview_recruits()
	var rank_limit := 2 if id == "B" else 6
	var partner_spent := 0
	for cleared_count in range(after + 1):
		if cleared_count > 0:
			if not clear_order.is_empty():
				var previous: String = clear_order[cleared_count - 1]
				profile.cleared.append(previous)
				model.unlock_clear(previous)
			var reward: int = payouts[cleared_count - 1]
			income += reward
			model.add_coins(reward)
		budget = floori((opening + income) * int(plan.share) / 100.0)
		if budget <= spent:
			continue
		model.preview_growth_after = 0 if not clear_order.is_empty() else cleared_count
		var partner_budget := floori(budget * 0.32)
		for tier in range(1, 2 if id == "B" else 4):
			for key in partners:
				var price := purchase(model, key, tier, mini(budget - spent, partner_budget - partner_spent), cleared_count, purchases)
				spent += price
				partner_spent += price
		for tier in range(1, rank_limit + 1):
			for key in sequence:
				spent += purchase(model, key, tier, budget - spent, cleared_count, purchases)
	model.preview_growth_after = old_horizon
	return {"id": id, "label": plan.label, "style": plan.style, "opening": opening, "spent": spent,
		"budget": budget, "remaining": profile.coins, "purchases": purchases,
		"ranks": profile.growth_ranks.duplicate(true), "income": income, "simulated_after": after,
		"income_source": "sequential_candidate_reward_budget", "uses_random_game_income": false,
		"includes_garden_income": false, "includes_defeat_income": false, "includes_replays": false,
		"includes_garden_purchases": false}

static func purchase(model: RefCounted, key: String, tier: int, available: int, after: int, purchases: Array) -> int:
	var level: Dictionary = model.Growth.level(key, tier)
	if level.is_empty() or model.Growth.rank(model.state.profile, key) != tier - 1:
		return 0
	var gate: String = level.gate
	var price: int = level.cost
	# The preview already has the target stage's cleared IDs. Check the
	# historical checkpoint before invoking the normal purchase operation.
	if price > available or (gate.begins_with("G") and gate.trim_prefix("G").to_int() > after):
		return 0
	if not model.buy_growth(key, tier):
		return 0
	purchases.append({"id": key, "rank": tier, "cost": price, "gate": gate, "after": after})
	return price
