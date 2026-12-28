extends RefCounted
const M13Id = preload("res://scripts/garden_guard/m13_identity.gd")
## 仅在选关、结算或档案切换时查询。返回新建的展示对象，不持有档案、关卡或成长配置的引用。
const Growth := preload("res://scripts/garden_guard/s7_growth.gd")
const Economy := preload("res://scripts/garden_guard/economy/rules.gd")
const Catalog := preload("res://scripts/garden_guard/s5_campaign_catalog.gd")

const PRIORITY := {
	"region": 0, "guard": 1, "partner": 2, "feature": 3, "tool": 3,
	"crop": 4, "chapter_reward": 5, "garden": 6, "talent": 7, "chapter": 8,
}

static func level_label(model: Object, gate: String) -> String:
	var index: int = model.campaign.positions.get(gate, -1)
	return "第 %d 关" % (index + 1) if index >= 0 else ""

static func _preview(model: Object, battle: Dictionary) -> bool:
	var gate: String = battle.get("level", "")
	return battle.get("editor_preview", false) or battle.get("growth_preview", false) \
		or Catalog.valid_sample_id(gate) or model.campaign.sample_entries.has(gate) \
		or not model.trial_level.is_empty()

static func _ready_for_query(model: Object) -> bool:
	return model != null and model.campaign != null and not model.terminal_payment_pending \
		and model.state.get("profile", {}).get("cleared") is Array \
		and not _preview(model, model.state.get("battle", {}))

static func _formal(catalog: Object, gate: String) -> bool:
	var i: int = catalog.positions.get(gate, -1)
	return i >= 0 and i < catalog.ordered_ids.size() and catalog.ordered_ids[i] == gate \
		and catalog.entries.has(gate) and not catalog.sample_entries.has(gate) and Catalog.valid_id(gate)

## 实际准入条件是单一 unlock_after。按拓扑顺序逐项验证；不用编号相减，也不递归追错链。
## 旧档若已越级通过、当前目录却缺前置，只把受影响的链标为距离不明。
static func _distances(model: Object) -> Dictionary:
	var c: Object = model.campaign
	var cleared := {}
	for key in model.state.profile.cleared:
		if key is String and c.positions.has(key):
			cleared[key] = true
	var result := {}
	for gate in c.ordered_ids:
		if not _formal(c, gate):
			continue
		var entry: Dictionary = c.cached_levels.get(gate, c.overrides.get(gate, c.entries[gate]))
		var prior: Variant = entry.get("unlock_after")
		var steps := -1
		if entry.has("unlock_after"):
			if prior == null:
				steps = 1
			elif prior is String and result.get(prior, -1) >= 0:
				steps = int(result[prior]) + 1
		if cleared.has(gate):
			steps = 0 if steps == 1 else -1
		result[gate] = steps
	return result

static func remaining_to(model: Object, gate: String) -> int:
	if not _ready_for_query(model) or not _formal(model.campaign, gate):
		return -1
	if gate in model.state.profile.cleared:
		return 0
	return _distances(model).get(gate, -1)

static func _item(id: String, kind: String, title: String, effect: String, timing: String,
		preview: String, target: String) -> Dictionary:
	return {"id": id, "kind": kind, "title": title, "effect": effect, "timing": timing,
		"preview_target": preview, "target_id": target, "levels": [], "notice_ids": []}

static func _guard(model: Object, actor: String, battle: Dictionary) -> Dictionary:
	var p: Dictionary = model.state.profile
	var c: Object = model.campaign
	var gate: String = c.progression.recruit_after.get(actor, "")
	if not _formal(c, gate) or actor in c.progression.initial:
		return {}
	var has_guard: bool = actor in p.get("campaign_recruits", p.get("unlocked", []))
	if battle.is_empty():
		if has_guard or gate in p.cleared:
			return {}
	elif not has_guard or not (battle.get("campaign_recruits") is Array) or actor in battle.campaign_recruits:
		return {}
	var spec: Dictionary = model.lookup(model.data.guardians, actor)
	if spec.is_empty():
		return {}
	var entry: Dictionary = model.lookup(model.Balance.config().guardians, actor)
	var role: String = entry.get("role", spec.get("role", "开放主线招募。"))
	if actor == "claude" and M13Id.enabled_for(model): role = "抛出火萝卜，铺出燃烧的火路。"
	var row := _item("guard/" + actor, "guard", M13Id.shown(model, actor, str(spec.name)), role,
		"下次出征可招募", "partners", actor)
	row.gate = gate
	return row

static func guard_item(model: Object, actor: String) -> Dictionary:
	if not _ready_for_query(model):
		return {}
	var row := _guard(model, actor, {})
	if not row.is_empty():
		row.remaining = remaining_to(model, row.gate)
	return row

static func next_guard(model: Object) -> Dictionary:
	if not _ready_for_query(model):
		return {}
	var positions: Dictionary = model.campaign.positions
	var best := {}
	for actor in model.campaign.progression.recruit_after:
		var row := _guard(model, actor, {})
		if row.is_empty():
			continue
		if best.is_empty() or positions[row.gate] < positions[best.gate] \
				or (row.gate == best.gate and row.id < best.id):
			best = row
	if not best.is_empty():
		best.remaining = remaining_to(model, best.gate)
	return best

## 按运行时合并后的实际等级汇总（包括旧树一级）。同一等级已经拥有时不再推荐。
static func _tiers(profile: Dictionary, gate_filter: String, account: Dictionary, candidate := false) -> Dictionary:
	var out := {}
	var catalog := Growth.items()
	var ids := catalog.keys()
	ids.sort()
	for id in ids:
		var item: Dictionary = catalog[id]
		var owned := Growth.rank(profile, id)
		for i in range(owned, item.levels.size()):
			var level: Dictionary = item.levels[i]
			var gate: String = level.get("gate", "")
			if gate.is_empty() or (not gate_filter.is_empty() and gate != gate_filter) or Growth.carried(account, id, i + 1):
				continue
			var key: String = item.kind + "/" + gate
			var row := {"id": id, "level": i + 1, "name": item.name,
				"effect": level.get("text", ""), "actor": item.get("actor", "")}
			if candidate and M13Id.PERK_NAMES.has(id): row.merge(M13Id.tier_copy(id,i+1,item.name,row.effect,true),true)
			out.get_or_add(key, []).append(row)
	return out

static func _growth_item(model: Object, milestone: Dictionary, tiers: Dictionary, battle: Dictionary) -> Dictionary:
	var id: String = milestone.id
	var target := id.get_slice("/", 1)
	var legacy: Dictionary = model.state.profile.get("campaign_legacy_systems", {})
	var systems: Dictionary = battle.get("campaign_systems", {})
	var row := {}
	match id.get_slice("/", 0):
		"guard":
			row = _guard(model, target, battle)
		"tool", "crop":
			var tool := id.begins_with("tool/")
			var family := "tools" if tool else "crops"
			if tool and battle.is_empty() and model.CampaignSkills.CARDS.get(target,{}).get("node","") in model.state.profile.get("tree",[]):
				return {}
			var locks: Array = battle.get("skill_locks", systems.get("locked_tools", [])) if tool else systems.get("locked_crops", [])
			if target in legacy.get(family, []) or (not battle.is_empty() and target not in locks):
				return {}
			var effect: String = milestone.details
			row = _item(id, "tool" if tool else "crop", milestone.name, effect,
				"下次出征可使用" if tool else "下次出征可播种", milestone.preview, target)
		"facilities", "battle_plot":
			var plot := id == "battle_plot"
			if (legacy.get("third_plot", false) if plot else not legacy.is_empty()) \
					or (not battle.is_empty() and systems.get("third_plot" if plot else "facilities", true)):
				return {}
			row = _item(id, "feature", milestone.name, milestone.details,
				"下次出征可使用" if plot else "下次出征可布置", milestone.preview, id)
		"garden", "talents", "specialization", "specialization_2", "specialization_3":
			var garden := id.begins_with("garden/")
			var partner := id.begins_with("specialization")
			var group := "garden" if garden else "partners" if partner else "talents"
			var levels: Array = tiers.get(group + "/" + milestone.gate, [])
			if garden:
				levels = levels.filter(func(t): return t.id == target and t.level == 1)
			if levels.is_empty():
				return {}
			var names := PackedStringArray()
			for level in levels:
				names.append("%s 第 %d 级" % [level.name, level.level])
			var timing := "开放更多等级培养"
			if levels.all(func(tier): return tier.level == levels[0].level):
				timing = ("开放 %d 星专精培养" if partner else "开放第 %d 级培养") % levels[0].level
			row = _item(id, "garden" if garden else "partner" if partner else "talent",
				milestone.name, milestone.details if garden else "、".join(names),
				"可前往建设" if garden else timing, milestone.preview, levels[0].id if levels.size() == 1 else "")
			row.levels = levels
		_:
			return {}
	if not row.is_empty():
		row.notice_ids = [id]
	return row

static func _add(groups: Dictionary, gate: String, row: Dictionary) -> void:
	if not row.is_empty():
		row.gate = gate
		groups.get_or_add(gate, {}).get_or_add(row.id, row)

static func _events(model: Object, battle: Dictionary = {}) -> Dictionary:
	var c: Object = model.campaign
	var p: Dictionary = model.state.profile
	var only: String = battle.get("level", "")
	var groups := {}
	var advanced := {}
	var tiers := _tiers(p if only.is_empty() else battle, only, p, M13Id.enabled_for(model))
	for milestone in Growth.milestones(model as RefCounted):
		var gate: String = milestone.get("gate", "")
		if not _formal(c, gate) or milestone.get("planned", false) or milestone.id == "new_boss":
			continue
		if only.is_empty():
			if Growth.milestone_open(milestone, p):
				continue
		elif gate != only:
			continue
		if milestone.id == "advanced":
			advanced[gate] = milestone
		else:
			_add(groups, gate, _growth_item(model, milestone, tiers, battle))
	# 进阶提示与同关天赋仅占一项，同时保留源通知 ID。
	for gate in advanced:
		var talent: Dictionary = groups.get(gate, {}).get("talents/" + gate, {})
		if not talent.is_empty():
			talent.title = advanced[gate].name
			talent.notice_ids.push_front(advanced[gate].id)
	for chapter in c.chapter_rows:
		if chapter.levels.is_empty():
			continue
		var last: String = chapter.levels.back().id
		if only.is_empty() and _formal(c, last) and last not in p.cleared:
			# 只为最终展示的节点取章末报价，绝不遍历加载 30 个章末场景。
			var marker := _item("chapter/" + chapter.id, "chapter", "完成第 %d 章" % int(chapter.number),
				chapter.name, "首次通关", "chapter", chapter.id)
			if not Catalog.Journey.override_for(last).is_empty():
				marker.title = "走到第 %d 关" % last.substr(1).to_int()
				marker.effect = "完成这段旅程。"
			marker.chapter_number = int(chapter.number)
			_add(groups, last, marker)
	var seen_regions := {}
	for chapter in c.journey_pages:
		var first: String = chapter.levels.front().id
		if seen_regions.has(chapter.region):
			continue
		seen_regions[chapter.region] = true
		if not _formal(c, first) or first in p.cleared:
			continue
		var entry: Dictionary = c.cached_levels.get(first, c.overrides.get(first, c.entries[first]))
		var gate: Variant = entry.get("unlock_after")
		if not gate is String or not _formal(c, gate) or c.positions[gate] >= c.positions[first]:
			continue
		if (only.is_empty() and gate in p.cleared) or (not only.is_empty() and gate != only):
			continue
		var region := _item("region/" + chapter.region, "region", chapter.region_name,
			"新区域从%s开始。" % level_label(model, first), "可前往新区域", "region", chapter.region)
		region.first_level = first
		_add(groups, gate, region)
	return groups

## 与实际结算一致：百关内经济表优先，后期取关卡的 authored economy。
## 读内存中的覆盖或单关原始表，避免预览淘汰正在使用的地图缓存。
static func _quote(model: Object, marker: Dictionary) -> void:
	var c: Object = model.campaign
	var gate: String = marker.gate
	var authored := {}
	if not Economy.config().campaign.has(gate):
		var fields: Dictionary = c.cached_levels.get(gate, c.overrides.get(gate, {}))
		if fields.is_empty():
			var path: String = c.entries[gate].get("path", "")
			if FileAccess.file_exists(path):
				fields = Catalog.read_json(path)
		if fields.get("id", "") == gate:
			authored = fields.get("economy", {})
	var quote := Economy.battle_quote(gate, true, authored)
	marker.quote = quote
	if quote.chapter > 0:
		marker.kind = "chapter_reward"
		var early := not Catalog.Journey.override_for(gate).is_empty()
		marker.title = "第 %d 关 · 里程碑奖励" % gate.substr(1).to_int() if early else "第 %d 章 · 章末奖励" % marker.chapter_number
		marker.effect = ("首通奖励 %s 金币，里程碑再加 %s 金币。" if early else "首通奖励 %s 金币，章末再加 %s 金币。") % [
			Economy.format(quote.base), Economy.format(quote.chapter)]

static func _sorted(rows: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	result.assign(rows.values())
	result.sort_custom(func(a, b):
		var left: int = PRIORITY[a.kind]
		var right: int = PRIORITY[b.kind]
		return a.id < b.id if left == right else left < right)
	return result

static func _only_talents(group: Dictionary) -> bool:
	for row in group.values():
		if row.kind != "talent":
			return false
	return true

static func next_nodes(model: Object, limit: int = 3) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if limit <= 0 or not _ready_for_query(model):
		return result
	var groups := _events(model)
	var distances := _distances(model)
	var gates: Array[String] = []
	for gate in model.campaign.ordered_ids:
		if not groups.has(gate):
			continue
		if gates.size() < limit:
			gates.append(gate)
			if gates.size() == limit and (limit != 3 or not gates.all(func(g): return _only_talents(groups[g]))):
				break
		elif distances.get(gate, -1) > 0 and groups[gate].values().any(func(row):
				return row.kind in ["region", "chapter"]):
			gates[2] = gate
			break
	for gate in gates:
		var growth := false
		var directory := false
		for row in groups[gate].values():
			if row.kind == "chapter":
				_quote(model, row)
			if row.notice_ids.is_empty():
				directory = true
			else:
				growth = true
		var items := _sorted(groups[gate])
		result.append({"gate": gate, "remaining": distances.get(gate, -1), "primary_id": items[0].id,
			"items": items, "source": "mixed" if growth and directory else "growth" if growth else "catalog"})
	return result

## 只重建已提交、本次正式首通解锁。使用战前资格/等级快照，之后消费通知、读档、购买或
## 重建面板都不影响这份摘要。章末金币属于到账明细，不重复称为解锁。
static func opened_items(model: Object, battle: Dictionary) -> Array[Dictionary]:
	if not _ready_for_query(model) or not battle.get("first_clear", false) or _preview(model, battle) \
			or battle.get("phase", "") != "victory" or battle.get("goal_deferred", false):
		return []
	var gate: String = battle.get("level", "")
	var mission: String = battle.get("id", "")
	if not _formal(model.campaign, gate) or gate not in model.state.profile.cleared \
			or mission.is_empty() or mission not in model.state.profile.settled \
			or mission != model.state.battle.get("id", ""):
		return []
	return _sorted(_events(model, battle).get(gate, {}))
