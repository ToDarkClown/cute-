extends RefCounted
## Pure presentation of the finished run: never settles, archives, previews a level or marks a notice read.
const Goals = preload("res://scripts/garden_guard/s7_campaign_expectations.gd")
const MechanismUI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")

static func stats(model: Object, battle: Dictionary) -> String:
	var fields := PackedStringArray()
	var stage := Goals.level_label(model, battle.level)
	if not stage.is_empty():
		fields.append(stage)
	if battle.has("wave"):
		var size: int = model.level().waves.size()
		fields.append("第 %d 波" % mini(size, int(battle.wave) + 1))
	if battle.has("kills"):
		fields.append("击败 %d 位" % battle.kills)
	var leaks: Variant = battle.get("report", {}).get("leaks")
	if leaks is Array:
		fields.append("漏防 %d 次" % leaks.size())
	elif battle.has("leaks"):
		fields.append("漏防 %d 次" % battle.leaks)
	return "  ·  ".join(fields)

static func funds(model: Object, battle: Dictionary, actual: int) -> Dictionary:
	var parts := PackedStringArray()
	var quoted := 0
	if battle.phase == "victory":
		var quote: Dictionary = battle.get("economy_quote", {})
		for key in ["base", "chapter", "replay"]:
			var value := int(quote.get(key, 0))
			if value > 0:
				quoted += value
				parts.append({"base":"首通 ", "chapter":"章末 ", "replay":"重打 "}[key] + model.Economy.format(value))
	else:
		quoted = int(battle.get("defeat_reward", 0))
	var capped := actual < quoted
	var balance: String = "余额 %s" % model.Economy.format(model.state.profile.coins)
	var amount: String = model.Economy.format(actual)
	return {"amount":"到账 +" + amount if battle.phase == "victory" else "本次获得 %s 金币" % amount,
		"balance":balance + ("  ·  余额封顶" if capped else ""),
		"parts":("原定  " if capped and not parts.is_empty() else "") + "  ·  ".join(parts)}

static func opening(item: Dictionary) -> String:
	var title: String = item.title.trim_suffix("开放")
	if item.kind == "talent" and item.levels.size() == 1:
		title = item.levels[0].name
	return "%s  ·  %s" % [title, item.timing]

static func next_line(model: Object) -> String:
	var upcoming := Goals.next_nodes(model, 3)
	if upcoming.is_empty():
		return ""
	var first: Dictionary = upcoming[0]
	var item: Dictionary = first.items[0]
	var distance := "再通关 %d 关" % first.remaining if first.remaining >= 1 else "通关%s后" % Goals.level_label(model, first.gate)
	return "%s  ·  %s" % [distance, item.title]

static func failure(model: Object, b: Dictionary, loss: Dictionary = {}) -> Dictionary:
	var result := {"title":"本局目标未完成", "fact":"", "tip":""}
	if b.get("phase") != "defeat":
		return result
	var goal: Dictionary = b.get("goal", {})
	var mechanics: Dictionary = b.get("mechanics", {})
	match goal.get("result", ""):
		"failed_harvest", "failed_orders":
			var orders: Dictionary = mechanics.get("orders", {})
			if not orders.is_empty():
				if goal.get("shipped") is Dictionary:
					var missing := MechanismUI.order_missing(model, b)
					if not missing.is_empty():
						result.title = "订单未交齐 · 还缺 " + missing
						result.fact = "已交货  " + MechanismUI.cargo_counts(model, orders, goal.shipped)
						result.tip = "预留菜地种订单作物，末波清场后仍可补交成熟作物。"
			elif b.has("harvest_count") and int(b.harvest_count) < 2:
				result.title = "收获不足"
				result.fact = "已收获 %d / 2 株" % b.harvest_count
				result.tip = "收下第一株萝卜后及时补种，末波清场后作物不再生长。"
		"cart_lost":
			var cart: Dictionary = goal.get("cart", {})
			if cart.get("hp", -1) == 0:
				result.title = "运菜车被破坏"
				result.fact = "运菜车耐久 0" + (" / %d" % cart.max_hp if cart.has("max_hp") else "")
				var stops: Array = mechanics.get("escort", {}).get("stops", [])
				if not stops.is_empty() and cart.has("stop_index") and int(cart.stop_index) in range(stops.size() + 1):
					result.fact += "  ·  已完成 %d / %d 站" % [cart.stop_index, stops.size()]
				result.tip = "优先守住运菜车前方，别让来客靠近车身。"
		"basket_lost":
			var hp: Array = goal.get("hp", [])
			if hp.size() == 2:
				var names: Array = mechanics.get("dual", {}).get("names", [])
				if names.size() != 2:
					names = ["上路粮筐", "下路粮筐"]
				result.fact = "%s耐久 %d  ·  %s耐久 %d" % [names[0], hp[0], names[1], hp[1]]
				if 0 in hp:
					var target: String = "两只粮筐" if hp[0] == 0 and hp[1] == 0 else names[hp.find(0)]
					result.title = target + "失守"
					result.tip = "下次可优先补强通往%s的路线。" % target
		"boss_escaped":
			result.title = "首领突破防线"
			result.tip = "首领出现时，优先集中火力阻止它前进。"
		_:
			if b.get("hp", -1) == 0 and goal.get("kind") != "dual":
				result.title = "萝卜仓失守"
				result.fact = "仓库耐久归零"
				if not loss.is_empty() and loss.total > 0:
					result.fact = "第 %d 路损失 %d 点  ·  其中第 %d 波损失 %d 点" % [
						loss.lane + 1, loss.lane_amount, loss.wave + 1, loss.amount]
					result.tip = "下次可在第 %d 波前补强第 %d 路。" % [loss.wave + 1, loss.lane + 1]
	return result
