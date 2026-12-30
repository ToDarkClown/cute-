extends RefCounted
const M13Id = preload("res://scripts/garden_guard/m13_identity.gd")

const Economy := preload("res://scripts/garden_guard/economy/rules.gd")
const Progress := preload("res://scripts/garden_guard/s5_progress.gd")
const PATH := "res://data/s7_1c_growth.json"

static var data: Dictionary = {}
static var registry: Dictionary = {}
static var player_registry: Dictionary = {}

# The formal campaign and every view that displays its offers share this table.
# A separate cache keeps historic candidate/qualification tables byte-for-byte
# comparable, even if a host returns to a different scene in the same process.
static func _active_registry() -> Dictionary:
	if not bool(Engine.get_meta("garden_guard_player", false)):
		return registry
	if player_registry.is_empty():
		player_registry = registry.duplicate(true)
		for id in player_registry:
			var node: Dictionary = player_registry[id]
			if node.kind not in ["talents", "partners"]:
				continue
			for step in node.levels:
				var gate := str(step.get("gate", ""))
				if gate.begins_with("G") and gate.trim_prefix("G").is_valid_int() and gate.trim_prefix("G").to_int() >= 100:
					# 80% of this tier's authored price, never of a previous offer.
					step.cost = roundi(int(step.cost) * 0.8)
	return player_registry

static func config() -> Dictionary:
	if data.is_empty():
		data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		assert(data.version == 1)
	return data

static func items() -> Dictionary:
	if not registry.is_empty():
		return _active_registry()
	var source := config()
	var compiled := {}
	for id in Progress.NODES:
		var legacy: Dictionary = Progress.NODES[id]
		var base := {"cost": Economy.talent_price(id), "gate": source.campaign_talent_gates.get(id, Economy.talent_gate(id, Progress.NODES)),
			"text": legacy.effect, "effects": {}}
		compiled[id] = legacy.merged({"kind": "talents", "legacy": true,
			"levels": [base] + source.talents.get(id, {}).get("levels", [])})
	for category in ["talents", "partners", "garden"]:
		for id in source[category]:
			if compiled.has(id):
				continue
			compiled[id] = source[category][id].merged({"kind": category, "parent": "", "legacy": false})
	registry = compiled
	return _active_registry()

# The previous release used shared star gates, except for the last recruit.
# Store only the exact old purchase rights, never pretend a level was cleared.
# An empty carry list is also the "already migrated" marker on a new profile.
const PRIOR_TALENT_GATES := {
	"tide_reach": ["G010"], "tide_damage": ["G025"], "tide_health": ["G040"],
	"paper_reach": ["G010"], "paper_guard": ["G025"], "paper_damage": ["G040"], "paper_health": ["G060"],
	"spore": ["G015"], "chime": ["G022", "G065"], "chime_stable": ["G047"], "claude_body": ["G040"]
}
const PRIOR_STARS := ["G100", "G150", "G250"]
const PRIOR_BELL := ["G190", "G230", "G270"]

static func previous_gate(profile: Dictionary, id: String, tier: int) -> String:
	var gates: Array = PRIOR_TALENT_GATES.get(id, [])
	if config().partners.has(id):
		gates = PRIOR_STARS
		if id == "spec_bell":
			# Even older saves recruited Bell before the cat and shared all dates.
			var roster: Array = profile.get("campaign_recruits", [])
			var early_bell: bool = "bell" in roster and ("G180" not in profile.cleared or
				("claude" in roster and roster.find("bell") < roster.find("claude")))
			if not early_bell:
				gates = PRIOR_BELL
	return gates[tier - 1] if tier >= 1 and tier <= gates.size() else ""

static func valid_carry(profile: Dictionary) -> bool:
	var carry: Variant = profile.get("guardian_gate_carry_v1", [])
	if not carry is Array or carry.size() > 40:
		return false
	var seen := {}
	for key in carry:
		if not key is String or key in seen or key.get_slice_count("/") != 2:
			return false
		var id: String = key.get_slice("/", 0)
		var tier: int = key.get_slice("/", 1).to_int()
		if key != id + "/" + str(tier) or previous_gate(profile, id, tier) not in profile.cleared:
			return false
		seen[key] = true
	return true

static func carried(profile: Dictionary, id: String, tier: int) -> bool:
	return (id + "/" + str(tier)) in profile.get("guardian_gate_carry_v1", [])

static func install(profile: Dictionary, migrating := false) -> void:
	if not profile.has("guardian_gate_carry_v1"):
		var carry := []
		if migrating and profile.has("growth_ranks"):
			for id in PRIOR_TALENT_GATES.keys() + config().partners.keys():
				var steps: Array = items()[id].levels
				for i in steps.size():
					if steps[i].gate not in profile.cleared and previous_gate(profile, id, i + 1) in profile.cleared:
						carry.append(id + "/" + str(i + 1))
		profile.guardian_gate_carry_v1 = carry
	var ranks: Dictionary = profile.get_or_add("growth_ranks", {})
	for id in profile.tree:
		if not ranks.has(id):
			ranks[id] = 1
	profile.get_or_add("growth_seen", [])
	profile.get_or_add("growth_notices", [])

static func rank(profile: Dictionary, id: String) -> int:
	return maxi(int(profile.get("growth_ranks", {}).get(id, 0)), int(id in profile.get("tree", [])))

static func level(id: String, target: int) -> Dictionary:
	var levels: Array = items().get(id, {}).get("levels", [])
	return levels[target - 1] if target > 0 and target <= levels.size() else {}

static func offer(profile: Dictionary, id: String, preview_after: int = 0) -> Dictionary:
	var item: Dictionary = items().get(id, {})
	if item.is_empty():
		return {}
	var owned := rank(profile, id)
	var next := level(id, owned + 1)
	var gate: String = next.get("gate", "")
	var parent: String = item.parent
	var inherited: bool = carried(profile, id, owned + 1) and gate not in profile.cleared
	var gate_open: bool = inherited or gate.is_empty() or gate in profile.cleared
	if not gate_open and preview_after > 0 and gate.begins_with("G"):
		var stage_number := gate.trim_prefix("G").to_int()
		gate_open = stage_number > 0 and stage_number <= preview_after and gate == "G%03d" % stage_number
	var has_parent := parent.is_empty() or rank(profile, parent) > 0
	var price: int = int(next.get("cost", 0))
	var can_afford: bool = profile.coins >= price
	var reason := ""
	if next.is_empty():
		reason = "已满级" if owned > 1 else "已解锁"
	elif not gate_open:
		reason = "需要先通关 " + gate
	elif not has_parent:
		reason = "需要先解锁「%s」" % items()[parent].name
	elif not can_afford:
		reason = "还差 %s 金币" % Economy.format(price - profile.coins)
	return {"rank": owned, "maximum": item.levels.size(), "next": next, "gate": gate,
		"has_parent": has_parent, "gate_open": gate_open, "inherited": inherited, "can_afford": can_afford, "price": price,
		"active": owned > 0, "maxed": next.is_empty(), "reason": reason, "ready": reason.is_empty()}

static func effects(ranks: Dictionary, kind: String = "") -> Dictionary:
	var result := {}
	for id in ranks:
		var item: Dictionary = items().get(id, {})
		if item.is_empty() or (not kind.is_empty() and item.kind != kind):
			continue
		for index in mini(int(ranks[id]), item.levels.size()):
			for key in item.levels[index].effects:
				result[key] = int(result.get(key, 0)) + int(item.levels[index].effects[key])
	return result

static func active_text(id: String, owned: int) -> String:
	if owned == 0:
		return "尚未获得"
	var lines: Array[String] = []
	for rank_index in range(1, owned + 1):
		var entry := level(id, rank_index)
		if not entry.is_empty():
			lines.append(entry.text)
	var summary: Array[String] = []
	for line in lines:
		var count := lines.count(line)
		var text := line if count == 1 else "%s（累计 %d 级）" % [line, count]
		if not text in summary:
			summary.append(text)
	return "\n".join(summary)

static func battle_ranks(profile: Dictionary) -> Dictionary:
	var ranks := {}
	for id in profile.get("growth_ranks", {}):
		var item: Dictionary = items()[id]
		if item.kind == "partners" or (item.kind == "talents" and (not item.legacy or rank(profile, id) > 1)):
			ranks[id] = rank(profile, id)
	return ranks

static func valid_ranks(value: Variant, tree: Array, battle: bool = false) -> bool:
	if not value is Dictionary:
		return false
	for id in value:
		var item: Dictionary = items().get(id, {})
		if item.is_empty() or (battle and item.kind == "garden") or not Economy.positive_integer(value[id]):
			return false
		if value[id] > item.levels.size() or (item.kind == "talents" and id not in tree):
			return false
	return true

static func gate_label(gate: String) -> String:
	return "已开放" if gate.is_empty() else "通关 " + gate

static func milestones(model: RefCounted) -> Array:
	var list: Array = config().milestones.duplicate(true)
	var candidate := M13Id.enabled_for(model)
	for index in list.size():
		if list[index].id == "new_boss":
			list[index] = milestone("new_boss", "S7-2 隔离样板", "",
				"可单独试玩分段护送、作物交货、双筐、特殊规则和三种首领。正式主线的区域首领排期仍在规划。", "")
			break
	var progression: Dictionary = model.campaign.progression
	for actor in progression.recruit_after:
		list.append(milestone("guard/" + actor, M13Id.name_for(actor, str(model.lookup(model.data.guardians, actor).name), candidate), progression.recruit_after[actor],
			"开放主线招募。", "partners"))
	for id in progression.crops_after:
		list.append(milestone("crop/" + id, model.crop_name(id), progression.crops_after[id], "开放主线播种。", ""))
	for id in model.CampaignSkills.ORDER:
		var skill: Dictionary=model.CampaignSkills.CARDS[id]
		list.append(milestone("tool/" + id, skill.name, skill.gate, model.tool_effect(id) if candidate and id=="radish_decoy" else skill.hint, "talents"))
	list.append(milestone("facilities", "路线设施", progression.facilities_after, "可在道路上布置设施。", "talents"))
	list.append(milestone("battle_plot", "主线第三块田", progression.third_plot_after, "出征时可用第三块粮田。", ""))
	list.append(milestone("garden_plots", "小院开垦", "", "小院管理中心可扩建到四块菜地。", "garden"))
	for id in config().garden:
		var item: Dictionary = items()[id]
		list.append(milestone("garden/" + id, item.name, level(id, 1).gate, level(id, 1).text, "garden"))
	# Actor/tier IDs cannot collide with old (shared or Bell-only) notices.
	for id in config().partners:
		var partner: Dictionary = items()[id]
		var name := M13Id.name_for(partner.actor,str(model.lookup(model.data.guardians, partner.actor).name),candidate)
		for i in partner.levels.size():
			var step: Dictionary = partner.levels[i]
			list.append(milestone("specialization/%s/%d" % [id, i + 1], "%s专精 %s" % [name, "★".repeat(i + 1)],
				step.gate, M13Id.perk_benefit(id,i+1) if candidate and id in ["spec_fog","spec_claude"] else str(step.text), "partners"))
	var by_gate := {}
	for id in items():
		var item: Dictionary = items()[id]
		if item.kind != "talents":
			continue
		for index in item.levels.size():
			var gate: String = item.levels[index].gate
			if not gate.is_empty():
				by_gate.get_or_add(gate, []).append("%s Lv.%d" % [M13Id.PERK_NAMES.get(id,item.name) if candidate else item.name, index + 1])
	for gate in by_gate:
		list.append(milestone("talents/" + gate, "战斗天赋开放", gate, "、".join(by_gate[gate]), "talents"))
	list.sort_custom(func(a, b): return not a.get("planned", false) if a.get("planned", false) != b.get("planned", false) else a.gate < b.gate)
	return list

static func milestone(id: String, title: String, gate: String, details: String, preview: String) -> Dictionary:
	return {"id": id, "name": title, "gate": gate, "details": details, "preview": preview}

# Read-only aliases for pending notices written by the previous release.
static func notification_list(model: RefCounted, profile: Dictionary) -> Array:
	var list := milestones(model)
	for gate in ["G022", "G047"]:
		var talent_id: String = "talents/" + gate
		if talent_id in profile.growth_notices and not list.any(func(it): return it.id == talent_id):
			list.append(milestone(talent_id, "战斗天赋开放", gate, "", "talents"))
	for i in 3:
		var old_id: String = ["specialization", "specialization_2", "specialization_3"][i]
		if old_id in profile.growth_notices:
			list.append(milestone(old_id, "伙伴专精 %s" % "★".repeat(i + 1), PRIOR_STARS[i], "", "partners"))
		var bell_id: String = "specialization/" + PRIOR_BELL[i]
		if bell_id in profile.growth_notices:
			list.append(milestone(bell_id, "铃铛团子专精 %s" % "★".repeat(i + 1), PRIOR_BELL[i], "", "partners"))
	return list

static func milestone_open(item: Dictionary, profile: Dictionary) -> bool:
	# An unread recruit notice from a pre-retiming save remains consumable.
	if str(item.id).begins_with("guard/") and item.id.get_slice("/", 1) in profile.get("campaign_recruits", []):
		return true
	return not item.get("planned", false) and (item.gate.is_empty() or item.gate in profile.cleared)

static func progress_label(item: Dictionary, profile: Dictionary) -> String:
	if item.gate.is_empty():
		return "规划中" if item.get("planned", false) else "已开放"
	var goal: int = int(item.gate.trim_prefix("G"))
	var progress := 0
	for id in profile.cleared:
		if not id.begins_with("G"):
			continue
		var number: int = int(id.trim_prefix("G"))
		if number > 0 and number <= goal:
			progress += 1
	return "%s · 进度 %d/%d" % [gate_label(item.gate), progress, goal]
