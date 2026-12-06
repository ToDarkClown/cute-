extends RefCounted

const Economy := preload("res://scripts/garden_guard/economy/rules.gd")
const Progress := preload("res://scripts/garden_guard/s5_progress.gd")
const PATH := "res://data/s7_1c_growth.json"

static var data: Dictionary = {}
static var registry: Dictionary = {}

static func config() -> Dictionary:
	if data.is_empty():
		data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		assert(data.version == 1)
	return data

static func items() -> Dictionary:
	if not registry.is_empty():
		return registry
	var source := config()
	var compiled := {}
	for id in Progress.NODES:
		var legacy: Dictionary = Progress.NODES[id]
		var base := {"cost": Economy.talent_price(id), "gate": Economy.talent_gate(id, Progress.NODES),
			"text": legacy.effect, "effects": {}}
		compiled[id] = legacy.merged({"kind": "talents", "legacy": true,
			"levels": [base] + source.talents.get(id, {}).get("levels", [])})
	for category in ["talents", "partners", "garden"]:
		for id in source[category]:
			if compiled.has(id):
				continue
			compiled[id] = source[category][id].merged({"kind": category, "parent": "", "legacy": false})
	registry = compiled
	return registry

static func install(profile: Dictionary) -> void:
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
	var gate_open: bool = gate.is_empty() or gate in profile.cleared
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
		"has_parent": has_parent, "gate_open": gate_open, "can_afford": can_afford, "price": price,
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
		var text := line if count == 1 else "%s，已累加 %d 级" % [line, count]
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
	for index in list.size():
		if list[index].id == "new_boss":
			list[index] = milestone("new_boss", "S7-2 隔离样板", "",
				"可单独试玩分段护送、作物交货、双筐、特殊规则和三种首领。正式主线的区域首领排期仍在规划。", "")
			break
	var progression: Dictionary = model.campaign.progression
	for actor in progression.recruit_after:
		list.append(milestone("guard/" + actor, model.lookup(model.data.guardians, actor).name, progression.recruit_after[actor],
			"开放主线招募。", "partners"))
	for id in progression.crops_after:
		list.append(milestone("crop/" + id, model.crop_name(id), progression.crops_after[id], "开放主线播种。", ""))
	for id in progression.tools_after:
		list.append(milestone("tool/" + id, model.lookup(model.s5.tools, id).name, progression.tools_after[id], "开放主线技能。", "talents"))
	list.append(milestone("facilities", "路线设施", progression.facilities_after, "可在道路上布置设施。", "talents"))
	list.append(milestone("battle_plot", "主线第三块田", progression.third_plot_after, "出征时可用第三块粮田。", ""))
	list.append(milestone("garden_plots", "小院开垦", "", "小院管理中心可扩建到四块生产田。", "garden"))
	for id in config().garden:
		var item: Dictionary = items()[id]
		list.append(milestone("garden/" + id, item.name, level(id, 1).gate, level(id, 1).text, "garden"))
	var by_gate := {}
	for id in items():
		var item: Dictionary = items()[id]
		if item.kind != "talents":
			continue
		for index in item.levels.size():
			var gate: String = item.levels[index].gate
			if not gate.is_empty():
				by_gate.get_or_add(gate, []).append("%s Lv.%d" % [item.name, index + 1])
	for gate in by_gate:
		list.append(milestone("talents/" + gate, "战斗天赋开放", gate, "、".join(by_gate[gate]), "talents"))
	list.sort_custom(func(a, b): return not a.get("planned", false) if a.get("planned", false) != b.get("planned", false) else a.gate < b.gate)
	return list

static func milestone(id: String, title: String, gate: String, details: String, preview: String) -> Dictionary:
	return {"id": id, "name": title, "gate": gate, "details": details, "preview": preview}

static func milestone_open(item: Dictionary, profile: Dictionary) -> bool:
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
