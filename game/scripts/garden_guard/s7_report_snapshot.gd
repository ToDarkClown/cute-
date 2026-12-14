extends RefCounted
## Pure presentation of a report. Never consult the player's current level or mutate the archive.

const MechanismUI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")
const GOALS = {"survive": "守住仓库", "harvest": "收获作物", "escort": "护送运菜车", "dual": "守住双筐"}
const RESULTS = {
	"success": "已完成", "needs_harvest": "等待收获", "failed_harvest": "收获不足",
	"basket_lost": "粮筐失守", "cart_lost": "运菜车失守", "boss_escaped": "首领突破防线", "failed_orders": "订单未交齐"
}
const BOSS_EVENTS = {
	"boss_enter": "登场", "boss_phase": "进入第二阶段", "boss_interrupt": "技能被打断",
	"boss_intercepted": "遭拦截", "boss_breakthrough": "冲破防线", "boss_shell_burst": "发动反击", "boss_summon": "召来援军",
	"boss_frost_hit": "冻住守卫", "boss_cast": "施放技能", "boss_defeated": "已击败", "boss_escaped": "突破防线"
}

static func goal_title(goal: Dictionary, phase: String) -> String:
	var title: String = GOALS.get(goal.get("kind", ""), "")
	if title.is_empty():
		return "目标未记录"
	if goal.get("shipped") is Dictionary and goal.kind == "harvest":
		title = "完成收获订单"
	var status: String = RESULTS.get(goal.get("result", ""), "")
	if status.is_empty() and goal.get("result", "") == "pending":
		status = "未完成" if phase == "defeat" else "进行中" if phase in ["prep", "battle", "reward", "goal"] else ""
	return title if status.is_empty() else "%s · %s" % [title, status]

# The active battle supplies required quantities. Old snapshots may only have the delivered counts.
static func goal_lines(model: RefCounted, goal: Dictionary, battle: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	var config: Dictionary = battle.get("mechanics", {})
	match goal.get("kind", ""):
		"harvest":
			var cargo: Dictionary = goal.get("shipped", {})
			if config.has("orders"):
				lines.append("已交货　" + MechanismUI.cargo_counts(model, config.orders, cargo))
			elif battle.has("harvest_count") and not goal.has("shipped"):
				lines.append("已收获 %d / 2 株" % battle.harvest_count)
			elif not cargo.is_empty():
				var counts := PackedStringArray()
				for crop in cargo:
					counts.append("%s %d 株" % [model.crop_name(crop), cargo[crop]])
				lines.append("已交货　" + " · ".join(counts))
		"escort":
			var cart: Dictionary = goal.get("cart", {})
			if cart.has("hp"):
				var capacity := " / %d" % cart.max_hp if cart.has("max_hp") else ""
				lines.append("运菜车耐久 %d%s" % [cart.hp, capacity])
			if cart.get("arrived", false):
				lines.append("已抵达终点")
			elif cart.has("stop_index"):
				var stops: Array = config.get("escort", {}).get("stops", [])
				var total := " / %d" % stops.size() if not stops.is_empty() else ""
				lines.append("已完成 %d%s 站" % [cart.stop_index, total])
		"dual":
			if goal.get("hp", []).size() == 2:
				var names: Array = config.get("dual", {}).get("names", [])
				if names.size() != 2:
					names = ["上路粮筐", "下路粮筐"]
				lines.append("%s %d　·　%s %d" % [names[0], goal.hp[0], names[1], goal.hp[1]])
		"survive":
			if battle.has("hp"):
				lines.append("仓库剩余耐久 %d" % battle.hp)
	if goal.get("boss_defeated", false):
		lines.append("首领已击败")
	return lines

# Values are (number of leaks, actual loss). Never rank partial records, even if a row looks plausible.
static func _winner(totals: Dictionary) -> int:
	var best := -1
	var score := Vector2i.ZERO
	for id in totals:
		var current: Vector2i = totals[id]
		if current.y > score.y or (current.y == score.y and (current.x > score.x or (current.x == score.x and id < best))):
			best = id
			score = current
	return best

static func leaks(report: Dictionary) -> Dictionary:
	var result := {"best": {}, "rows": {}, "total": 0, "known": report.get("leaks") is Array}
	if not result.known:
		return result
	var lanes := {}
	var positioned := true
	for leak in report.leaks:
		if not leak is Dictionary or not valid_number(leak.get("amount")):
			result.known = false
			continue
		var amount := int(leak.amount)
		result.total += amount
		if not valid_number(leak.get("lane")) or not valid_number(leak.get("wave")):
			positioned = false
			continue
		var key := Vector2i(leak.wave, leak.lane)
		var value := Vector2i(1, amount)
		result.rows[key] = result.rows.get(key, Vector2i.ZERO) + value
		lanes[key.y] = lanes.get(key.y, Vector2i.ZERO) + value
	if not result.known or not positioned:
		result.rows.clear()
		return result
	if result.total == 0:
		return result
	var lane := _winner(lanes)
	var waves := {}
	for key in result.rows:
		if key.y == lane:
			waves[key.x] = result.rows[key]
	var wave := _winner(waves)
	result.best = {"lane": lane, "wave": wave, "amount": waves[wave].y, "count": waves[wave].x,
		"lane_amount": lanes[lane].y, "lane_count": lanes[lane].x, "total": result.total}
	return result

static func valid_number(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0 and value == int(value)

static func boss_events(report: Dictionary) -> PackedStringArray:
	var counts := {}
	for event in report.get("mechanics", []):
		if not event is Dictionary or not BOSS_EVENTS.has(event.get("kind", "")):
			continue
		var boss := MechanismUI.Mechanics.boss_definition(event.get("boss", ""))
		# Mechanics.record stores display waves, unlike zero-based leak rows.
		var wave := "第 %d 波　" % event.wave if event.has("wave") else ""
		var label := "%s%s%s" % [wave, boss.get("name", "区域首领"), BOSS_EVENTS[event.kind]]
		counts[label] = counts.get(label, 0) + 1
	var lines := PackedStringArray()
	for label in counts:
		lines.append(label if counts[label] == 1 else "%s × %d" % [label, counts[label]])
	return lines
