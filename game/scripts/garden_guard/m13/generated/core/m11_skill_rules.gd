extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m11_skill_rules.gd
## M11 only. Pure decisions on a live battle snapshot; no state/resource writes.
## tool_events is the serialized log of committed use_tool transactions. It is
## reset on new missions, restored with food on a verified wave checkpoint, and
## never amended by target selection or closing the aim UI.
const STANDARD_PRICE := 2
const FIRST_PRICE := 1
const COMMANDS_TEXT := "每关首次成功施放主动技能只花1粮，之后每次2粮。"

static func cost(battle: Dictionary) -> int:
	return FIRST_PRICE if "commands" in battle.get("tree", []) and battle.get("tool_events", []).is_empty() else STANDARD_PRICE

static func ready(battle: Dictionary) -> bool:
	return battle.get("phase", "") == "battle" and int(battle.get("food", 0)) >= cost(battle)

static func editable(battle: Dictionary) -> bool:
	return battle.get("phase", "") == "prep"

static func price_note(battle: Dictionary) -> String:
	return "本关首放1粮，之后每次2粮" if cost(battle)==FIRST_PRICE else "成功施放消耗2粮，不限次数"

static func talent_recommendation(model: RefCounted) -> Dictionary:
	# Do not spend, grant a rank, mutate the static growth registry or use a
	# hardcoded price. Existing pupils who already own the first talent skip it.
	var first: Dictionary = model.growth_offer("roots")
	if int(first.get("rank", 0)) > 0:return {}
	var ids: Array = ["roots"]
	for id in model.Growth.items():
		if id!="roots" and model.Growth.items()[id].kind=="talents":ids.append(id)
	var unaffordable: Dictionary = {}
	for id in ids:
		var offer: Dictionary = model.growth_offer(id)
		if offer.is_empty() or offer.rank>0 or offer.maxed or not offer.has_parent or not offer.gate_open:continue
		var entry := {"id":id, "label":str(model.Growth.items()[id].name),"cost":int(offer.price),"coins":int(model.state.profile.coins),"gain":str(offer.next.text),"affordable":bool(offer.ready)}
		if offer.ready:return entry
		if unaffordable.is_empty():unaffordable=entry
	return unaffordable
