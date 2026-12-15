extends RefCounted
## Isolated campaign preview profiles. Every budgeted upgrade uses the public purchase operation.

const PROFILES := {
	"A": {"label": "自然零天赋", "share": 0, "style": "balanced"},
	"B": {"label": "自然低养成", "share": 18, "style": "balanced"},
	"C": {"label": "自然正常养成 · 均衡", "share": 52, "style": "balanced"},
	"C-guard": {"label": "自然正常养成 · 守卫", "share": 52, "style": "guard"},
	"C-field": {"label": "自然正常养成 · 种植", "share": 52, "style": "field"},
	"C-tools": {"label": "自然正常养成 · 技能设施", "share": 52, "style": "tools"},
	"D": {"label": "自然高养成", "share": 80, "style": "balanced"},
	"E": {"label": "当前进度预算上限", "share": 100, "style": "balanced"},
	"F": {"label": "全守卫零天赋", "share": 0, "style": "balanced"},
	"G": {"label": "全成长越级压力", "share": 100, "style": "balanced"},
}
const PRIORITIES := {
	"balanced": ["roots", "watch", "bark", "herbs", "reach", "strike", "commands", "aid", "spore", "nurture", "paper", "orbit", "pantry", "harvest_yield", "sentinel", "front_guard", "harvest_shield"],
	"guard": ["roots", "watch", "reach", "strike", "spore", "sentinel", "bark", "herbs", "front_guard", "orbit", "paper", "tide_damage", "paper_damage"],
	"field": ["roots", "reach", "strike", "nurture", "pantry", "harvest_yield", "front_guard", "harvest_shield", "care", "watch", "bark", "herbs"],
	"tools": ["roots", "commands", "aid", "bomb", "bomb_force", "pod", "hedge", "signal", "trap", "whistle_force", "bomb_reach", "bomb_finish", "whistle_duration"],
}
const PARTNER_PRIORITIES := {
	"balanced": ["spec_bigmouth", "spec_healer", "spec_mushroom", "spec_claude"],
	"guard": ["spec_claude", "spec_longneck", "spec_deepseek", "spec_bigmouth"],
	"field": ["spec_bigmouth", "spec_healer", "spec_longneck", "spec_mushroom"],
	"tools": ["spec_fog", "spec_bell", "spec_healer", "spec_mushroom"],
}
const FUTURE_COINS_PER_STAGE := 3500

static func install(model: RefCounted, id: String, future_after: int = 0, omit: Array = [], candidate_income: int = -1) -> Dictionary:
	var plan: Dictionary = PROFILES[id]
	var profile: Dictionary = model.state.profile
	var opening: int = model.Economy.config().opening
	var prior := 0
	for level in profile.cleared:
		if model.campaign.positions.has(level):
			var quote: Dictionary = model.Economy.battle_quote(level, true, model.level(level).get("economy", {}))
			prior += quote.base + quote.chapter
	var shipped_through: int = model.campaign.ids().size()
	var simulated_stages := maxi(0, future_after - shipped_through)
	var future_income := candidate_income if candidate_income >= 0 else simulated_stages * FUTURE_COINS_PER_STAGE
	if prior + future_income > 0:
		model.add_coins(prior + future_income)
	if id in ["F", "G"]:
		model.grant_campaign_preview_recruits()
	var budget := floori((opening + prior + future_income) * int(plan.share) / 100.0)
	var rank_limit := 2 if id == "B" else 6
	var previous_horizon: int = model.preview_growth_after
	model.preview_growth_after = future_after
	if id == "G":
		budget = 8000000
		model.add_coins(budget)
		for item in model.Growth.items().values():
			for level in item.levels:
				model.preview_growth_after = maxi(model.preview_growth_after, String(level.gate).trim_prefix("G").to_int())
	var bought: Array = []
	var costs := 0
	var sequence: Array = PRIORITIES[plan.style].duplicate()
	if id in ["D", "E", "G"]:
		for key in model.Growth.items():
			if not key in sequence and (model.Growth.items()[key].kind == "talents" or id == "G"):
				sequence.append(key)
	if id != "G" and not "partners" in omit and model.Growth.config().partners.keys().any(
			func(key): return model.growth_offer(key).get("gate_open", false)):
		var partner_cap := floori(budget * (.26 if future_after < 150 else .35))
		var partners: Array = PARTNER_PRIORITIES[plan.style].duplicate()
		if id in ["D", "E"]:
			for key in model.Growth.config().partners:
				if not key in partners:
					partners.append(key)
		# Reserve funds for a few complete ranks, so late samples can probe full specializations.
		for key in partners:
			for tier in range(1, (2 if id == "B" else 4)):
				var level: Dictionary = model.Growth.level(key, tier)
				if int(level.cost) + costs > partner_cap or not model.buy_growth(key, tier):
					break
				costs += int(level.cost)
				bought.append({"id": key, "rank": tier, "cost": int(level.cost), "gate": level.gate})
	# A style can buy a second tier before spending its budget outside that style.
	for tier in range(1, rank_limit + 1):
		for key in sequence:
			if model.Growth.items()[key].kind in omit:
				continue
			var level: Dictionary = model.Growth.level(key, tier)
			if level.is_empty() or int(level.cost) + costs > budget:
				continue
			if model.buy_growth(key, tier):
				costs += int(level.cost)
				bought.append({"id": key, "rank": tier, "cost": int(level.cost), "gate": level.gate})
	model.preview_growth_after = previous_horizon
	return {"id": id, "label": plan.label, "opening": opening, "historical_income": prior,
		"budget": budget, "spent": costs, "remaining": profile.coins, "purchases": bought,
		"ranks": profile.growth_ranks.duplicate(), "style": plan.style, "uses_random_game_income": false,
		"simulated_after": future_after, "future_stages": simulated_stages, "future_income": future_income,
		"income_source": "candidate_reward_budget" if candidate_income >= 0 else "historical_sample_estimate" if simulated_stages > 0 else "formal_first_clear"}
