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

static func install(model: RefCounted, id: String) -> Dictionary:
	var plan: Dictionary = PROFILES[id]
	var profile: Dictionary = model.state.profile
	var opening: int = model.Economy.config().opening
	var prior := 0
	for level in profile.cleared:
		if model.campaign.positions.has(level):
			var quote: Dictionary = model.Economy.battle_quote(level, true, model.level(level).get("economy", {}))
			prior += quote.base + quote.chapter
	if prior > 0:
		model.add_coins(prior)
	if id in ["F", "G"]:
		model.grant_campaign_preview_recruits()
	var budget := floori((opening + prior) * int(plan.share) / 100.0)
	var rank_limit := 2 if id == "B" else 6
	var original_clears: Array = profile.cleared.duplicate()
	if id == "G":
		budget = 8000000
		model.add_coins(budget)
	var bought: Array = []
	var costs := 0
	var sequence: Array = PRIORITIES[plan.style].duplicate()
	if id in ["D", "E", "G"]:
		for key in model.Growth.items():
			if not key in sequence and (model.Growth.items()[key].kind == "talents" or id == "G"):
				sequence.append(key)
	# A style can buy a second tier before spending its budget outside that style.
	for tier in range(1, rank_limit + 1):
		for key in sequence:
			var level: Dictionary = model.Growth.level(key, tier)
			if level.is_empty() or int(level.cost) + costs > budget:
				continue
			if id == "G" and not level.gate.is_empty() and level.gate not in profile.cleared:
				profile.cleared.append(level.gate)
			if model.buy_growth(key, tier):
				costs += int(level.cost)
				bought.append({"id": key, "rank": tier, "cost": int(level.cost), "gate": level.gate})
	if id == "G":
		profile.cleared = original_clears
	return {"id": id, "label": plan.label, "opening": opening, "historical_income": prior,
		"budget": budget, "spent": costs, "remaining": profile.coins, "purchases": bought,
		"ranks": profile.growth_ranks.duplicate(), "style": plan.style, "uses_random_game_income": false}
