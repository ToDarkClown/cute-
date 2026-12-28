extends RefCounted
const M13Id = preload("res://scripts/garden_guard/m13_identity.gd")
## Pure presentation of the finished run: never settles, archives, previews a level or marks a notice read.
const Goals = preload("res://scripts/garden_guard/s7_campaign_expectations.gd")
const MechanismUI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")
const Mechanics = preload("res://scripts/garden_guard/s7_2_mechanics.gd")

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
	if battle.has("outpost"):
		fields.append("前哨守住" if battle.outpost.hp>0 else "前哨退场")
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
		if quote.get("outpost",0)>0:
			quoted+=int(quote.outpost)
			parts.append("前哨谢礼 " + model.Economy.format(quote.outpost))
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

# One line beneath the field's objective, not the heaviest lane from the whole
# run. Combat increments tick after departures. Leaks use zero-based waves;
# Mechanics.record stores one-based waves. Never infer a culprit from a roster.
static func field_evidence(b: Dictionary) -> String:
	if b.get("phase") != "defeat" or not b.get("goal") is Dictionary:
		return ""
	var goal: Dictionary = b.goal
	var config: Dictionary = b.get("mechanics", {})
	var report: Dictionary = b.get("report", {})
	var wave := int(b.get("wave", -1))
	var tick := int(b.get("tick", 0)) - 1
	var prefix := "第 %d 波  ·  " % (wave + 1) if wave >= 0 else ""
	var cause: String = goal.get("result", "")
	match cause:
		"failed_harvest", "failed_orders":
			# A final delivery decision occurs after the wave counter has advanced.
			var finish := "末波结束时" if b.get("goal_deferred", false) else "本局"
			if config.has("orders") and goal.get("shipped") is Dictionary:
				var required := 0
				var sent := 0
				for crop in config.orders:
					var count := int(config.orders[crop])
					required += count
					sent += clampi(int(goal.shipped.get(crop,0)),0,count)
				if required > sent:
					return "%s已交货 %d / %d 株" % [finish, sent, required]
			elif not config.has("orders") and b.get("harvest_count", -1) in [0,1]:
				return "%s收获了 %d 株，还差 %d 株" % [finish, b.harvest_count, 2 - b.harvest_count]
		"basket_lost":
			var hp: Array = goal.get("hp", [])
			if hp.size() != 2 or 0 not in hp:
				return ""
			if hp[0] == 0 and hp[1] == 0:
				return prefix + "两只粮筐的耐久都已归零"
			var other := 1 - hp.find(0)
			var names: Array = config.get("dual", {}).get("names", [])
			var intact: String = names[other] if names.size() == 2 else "另一只粮筐"
			if intact.length() > 10:
				intact = "另一只粮筐"
			return prefix + "耐久归零，%s还剩 %d 点" % [intact, hp[other]]
		"cart_lost":
			var cart: Dictionary = goal.get("cart", {})
			if cart.get("hp", -1) == 0:
				var stops: Array = config.get("escort", {}).get("stops", [])
				var completed := int(cart.get("stop_index",-1))
				if completed >= 0 and completed < stops.size():
					return prefix + "运菜车耐久归零，已完成 %d / %d 站" % [completed,stops.size()]
				return prefix + "运菜车耐久归零"
		"boss_escaped":
			var boss_id: String = config.get("boss", {}).get("id", "")
			var actor: String = Mechanics.boss_definition(boss_id).get("name", "")
			if wave >= 0 and tick >= 0 and not actor.is_empty():
				for event in report.get("mechanics", []):
					if event is Dictionary and event.get("kind") == "boss_escaped" and event.get("boss") == boss_id \
							and event.get("wave") == wave+1 and event.get("tick") == tick:
						return prefix + actor + "抵达了终点"
			return prefix + "未能拦住首领"
		_:
			if b.get("hp",-1) != 0 or goal.get("kind") == "dual":
				return ""
			var losses := 0
			var lanes := {}
			var paths: Array = b.get("route", {}).get("paths", [])
			if wave >= 0 and tick >= 0:
				for entry in report.get("leaks", []):
					if not entry is Dictionary or entry.get("wave") != wave or entry.get("tick") != tick or entry.get("amount",0) <= 0:
						continue
					var lane := int(entry.get("lane",-1))
					if lane < 0 or lane >= paths.size():
						return prefix + "仓库耐久归零"
					lanes[lane] = true
					losses += int(entry.amount)
			if lanes.size() == 1:
				var lane:int=int(lanes.keys()[0]);var labels:Array=b.get("campaign_snapshot",{}).get("level",{}).get("m3_lane_labels",[])
				var lane_name:String=str(labels[lane])+"入口" if lane>=0 and lane<labels.size() else "第 %d 路" % (lane+1)
				return prefix + "%s漏防，仓库失去最后 %d 点耐久" % [lane_name, losses]
			if lanes.size() > 1:
				return prefix + "多路同时漏防，仓库耐久归零"
			return prefix + "仓库耐久归零"
	return ""

# Keep this readable during the five-second cue. Advice never changes the
# battle snapshot; a purchased rank only applies to a new expedition.
static func field_tips(model: Object, b: Dictionary) -> PackedStringArray:
	if b.get("phase") != "defeat":
		return PackedStringArray()
	var goal: Dictionary = b.get("goal", {})
	var config: Dictionary = b.get("mechanics", {})
	var tips := PackedStringArray()
	match goal.get("result", ""):
		"failed_harvest", "failed_orders":
			if config.has("orders") or goal.get("result") == "failed_orders":
				return PackedStringArray(["留一块菜地，专种订单里缺的菜。", "菜熟了先点「交货」，别全收成粮。"])
			return PackedStringArray(["第一株一熟就收，腾出地来接着种。", "别等打完最后一波，收尾时菜就不长了。"])
		"basket_lost":
			var hp: Array = goal.get("hp", [])
			var names: Array = config.get("dual", {}).get("names", [])
			if hp.size() == 2 and hp.count(0) == 1 and names.size() == 2 and str(names[hp.find(0)]).length() <= 8:
				tips.append("先给%s这一路补个守卫。" % names[hp.find(0)])
				tips.append("另一筐也要留人。" if model.has_method("m11_active") and model.m11_active() else "另一边也留个人，别全挪过来。")
			else:
				tips.append("两只粮筐前都留个守卫。")
				tips.append("开波前看看哪边来得多，再往那边补人。")
		"cart_lost":
			tips.append("提前在下一站附近招募守卫。" if model.has_method("m11_active") and model.m11_active() else "先把守卫挪到车子停靠的下一站。")
			tips.append("车一停，先打贴着车身的那几只。")
		"boss_escaped":
			var spec := Mechanics.boss_definition(config.get("boss", {}).get("id", ""))
			var whistle: bool = "whistle_focus" in b.get("tools", []) and model.tool_open("whistle_focus")
			tips.append("让几名守卫的射程叠在首领那条路上。")
			match spec.get("skill", ""):
				"summon":
					if model.can_recruit("mushroom"):
						tips.append("蘑菇投手守路口，专打成群的援军。")
					else:
						tips.append("前排盯住首领，后面留人清援军。")
				"charge":
					tips.append("别把守卫全摆在前头，冲锋过后还得有人接。")
				"shell":
					tips.append(("它张壳时物抗低，把豆车瞄到首领那条路。" if model.new_skill_kit() else "等它张壳，再用「哨声集火」集中输出。") if whistle else "把火力留到它张壳的时候。")
				_:
					tips.append(("首领那条路压力大，可以用豆车补一记。" if model.new_skill_kit() else "等首领走进射程，再用「哨声集火」。") if whistle else "终点前再留个守卫，接住漏过去的。")
		_:
			tips.append("沿路补防，让来客在射程内多走几步。" if model.has_method("m11_active") and model.m11_active() else "把守卫挪近路边，让来客在圈里多走几步。")
			tips.append("仓库前也留个守卫，拦住漏过去的。")
	if not b.get("editor_preview", false) and not b.get("growth_preview", false) and model.campaign != null and model.campaign.is_campaign(b.get("level", "")):
		var growth := _growth_tip(model, b)
		if not growth.is_empty():
			tips.append(growth)
	return tips

static func _growth_tip(model: Object, b: Dictionary) -> String:
	var actors := {}
	for guard in b.get("guardians", []):
		var actor: String = guard.get("actor", "")
		if actor.is_empty() or actors.has(actor):
			continue
		actors[actor] = true
		var id := "spec_" + actor
		var offer: Dictionary = model.growth_offer(id)
		if offer.get("ready", false):
			var name := M13Id.shown(model, actor, str(model.lookup(model.data.guardians, actor).get("name", "")))
			var perk_name: String = M13Id.PERK_NAMES.get(id,model.Growth.items()[id].name) if M13Id.enabled_for(model) else model.Growth.items()[id].name
			if not name.is_empty():
				return "下次出征前，把%s的专精「%s」升到 %d 星。" % [name, perk_name, offer.rank + 1]
	if model.growth_offer("roots").get("ready", false):
		return "下次出征前，点天赋「扎根」，守卫能打得更远。"
	if actors.has("bigmouth") and model.growth_offer("bark").get("ready", false):
		return "下次出征前，点天赋「硬皮」，菜叶柯基能多扛一会儿。" if M13Id.enabled_for(model) else "下次出征前，点天赋「硬皮」，大嘴能多扛一会儿。"
	if (actors.has("bigmouth") or actors.has("healer")) and model.growth_offer("watch").get("ready", false):
		return "下次出征前，看看天赋树里的「守望」。"
	return ""
