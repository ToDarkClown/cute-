extends RefCounted
const FrostRam = preload("res://scripts/garden_guard/s7_5a_frost_ram.gd")

const Mechanics = preload("res://scripts/garden_guard/s7_2_mechanics.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const BossPlate = preload("res://scripts/garden_guard/s7_boss_plate.gd")

static func active(config: Dictionary) -> bool:
	return config.get("version", 0) == 1

static func cargo_counts(model: RefCounted, orders: Dictionary, shipped: Dictionary) -> String:
	var counts: PackedStringArray = []
	for crop in orders:
		counts.append("%s %d/%d" % [model.crop_name(crop), shipped.get(crop, 0), orders[crop]])
	return " · ".join(counts)

static func order_missing(model: RefCounted, battle: Dictionary) -> String:
	var entries: PackedStringArray = []
	for crop in battle.mechanics.orders:
		var remaining: int = int(battle.mechanics.orders[crop]) - int(battle.goal.shipped.get(crop, 0))
		if remaining > 0:
			entries.append("%s %d 株" % [model.crop_name(crop), remaining])
	return "、".join(entries)

# The forecast describes the actual wave, not the optional authored briefing.
# A lane in range is not a prediction that this formation will win.
static func basket_forecast(model: RefCounted, battle: Dictionary, queue: Array) -> String:
	var names: Array = battle.get("mechanics", {}).get("dual", {}).get("names", ["上筐", "下筐"])
	var counts := [0, 0]
	var lanes := {}
	for spawn in queue:
		var lane: int = spawn.lane
		counts[lane % 2] += 1
		lanes[lane] = false
	var paths: Array = model.map_data().paths
	for guard in battle.guardians:
		if guard.hp <= 0 or guard.actor in ["healer", "bell"]:
			continue
		var stats: Dictionary = model.guardian_stats(guard)
		if stats.damage <= 0:
			continue
		var center: Vector2 = model.pad_position(guard.pad)
		for lane in lanes:
			if lanes[lane]:
				continue
			var path: Array = paths[lane]
			for i in range(1, path.size()):
				var a := Vector2(path[i-1][0], path[i-1][1])
				var z := Vector2(path[i][0], path[i][1])
				if center.distance_to(Geometry2D.get_closest_point_to_segment(center, a, z)) <= stats.radius:
					lanes[lane] = true
					break
	var missing := [[], []]
	for lane in range(paths.size()):
		if lanes.has(lane) and not lanes[lane]:
			missing[lane % 2].append(str(lane + 1))
	var lines := PackedStringArray()
	for i in 2:
		var note := "各路都有火力" if missing[i].is_empty() else "第" + "、".join(missing[i]) + "路缺火力"
		lines.append("%s %d只 · %s" % [names[i], counts[i], note] if counts[i] else names[i] + " · 本波没有来客")
	return "\n".join(lines)

static func bell_hint(model: RefCounted, battle: Dictionary, placing: bool) -> String:
	var calm: bool = battle.form == "bell_calm"
	if not placing:
		var counts := PackedInt32Array()
		var ready := 0
		for guard in battle.guardians:
			if guard.actor == "bell" and guard.hp > 0:
				var count: int = model.combat.bell_targets(guard, battle.guardians, calm).size()
				counts.append(count)
				if count >= (1 if calm else 2):
					ready += 1
		if counts.size() > 1:
			return "%d/%d 只铃铛身边有伙伴能加盾" % [ready, counts.size()] if calm else "%d/%d 只铃铛身边够两位伙伴" % [ready, counts.size()]
		if counts.size() == 1:
			if calm:
				return "铃铛能给身边的伙伴加盾" if ready else "铃铛身边还没有伙伴能加盾"
			return "铃铛身边有 %d 位伙伴，能加速" % counts[0] if ready else "铃铛身边还差 %d 位伙伴才加速" % (2 - counts[0])
	return "铃铛靠近伙伴，能给伙伴加盾" if calm else "铃铛身边要有两位伙伴才加速"

static func boss_focus_hint(model: RefCounted, battle: Dictionary) -> String:
	var boss := lived_boss(battle)
	if boss.is_empty():
		return ""
	var target: String = "%d 路 · %s" % [boss.lane + 1, Mechanics.boss_spec(battle.mechanics.boss).name]
	if battle.get("focus_id", -1) == boss.id and battle.focus_until > battle.tick:
		return "%s\n正在集火 · 还剩 %.1f 秒" % [target, (battle.focus_until - battle.tick) * .05]
	var warning := BossPlate.telegraph(battle, boss)
	if warning.is_empty():
		return ""
	# Only suggest control if this slot can actually reach this boss now.
	var point: Vector2 = model.enemy_position(boss)
	if model.new_skill_kit():
		var whistle: int = battle.tools.find("quiet_whistle")
		if whistle>=0 and boss in model.tool_preview("quiet_whistle",point):
			return "%s\n%s 瞄准首领，左键打断冲锋" % [target,"Q" if whistle==0 else "W"]
		return target + "\n" + warning
	if boss.boss.skill == "charge":
		for i in battle.tools.size():
			var id: String = battle.tools[i]
			if id in ["radish_decoy", "grass_hedge"] and boss in model.tool_preview(id, point):
				return "%s\n%s 瞄准首领，左键打断" % [target, "Q" if i == 0 else "W"]
	var slot: int = battle.tools.find("whistle_focus")
	if slot >= 0 and not model.tool_preview("whistle_focus", point, boss.id).is_empty():
		return "%s\n%s 瞄准首领，左键集火" % [target, "Q" if slot == 0 else "W"]
	return target + "\n" + warning

static func progress_text(model: RefCounted, battle: Dictionary, compact: bool = true) -> String:
	var config: Dictionary = battle.get("mechanics", {})
	var goal: Dictionary = battle.get("goal", {})
	if goal.get("kind", "") == "escort":
		var cart: Dictionary = goal.cart
		var text := "运菜车 %d/%d" % [cart.hp, cart.get("max_hp", 6)]
		if not config.has("escort"):
			return text + " · " + escort_status(battle)
		var escort: Dictionary = config.escort
		var reached := mini(int(cart.get("stop_index", 0)), escort.stops.size())
		if compact:
			return text + " · 站点 %d/%d" % [reached, escort.stops.size()]
		return "%s · 完成 %d/%d 站 · %s · %s" % [text, reached, escort.stops.size(), escort_status(battle), escort_destination(battle)]
	if goal.get("kind", "") == "dual":
		var names: Array = config.get("dual", {}).get("names", ["上筐", "下筐"])
		return "%s %d/6 · %s %d/6" % [names[0], goal.hp[0], names[1], goal.hp[1]]
	if not active(config):
		return ""
	if config.has("orders"):
		var shipped: Dictionary = goal.get("shipped", {})
		if not compact:
			return cargo_counts(model, config.orders, shipped)
		var total := 0
		var delivered := 0
		for crop in config.orders:
			total += int(config.orders[crop])
			delivered += int(shipped.get(crop, 0))
		return "订单 %d/%d 件" % [delivered, total]
	if config.has("boss"):
		if goal.get("boss_defeated", false):
			return "首领已击败 · 清理余敌" if battle.phase == "battle" else "首领已击败"
		if goal.get("result", "") == "boss_escaped":
			return "首领突破防线"
		if not lived_boss(battle).is_empty():
			return "目标 · 击败首领"
		var entry := boss_appearance(model.level())
		return "首领 · 第 %d 波 / %d 号道路" % [entry.wave, entry.lane + 1] if not entry.is_empty() else "等待首领进场"
	if not config.get("rules", []).is_empty() and compact:
		var names: Array = config.rules.map(func(id): return Mechanics.rule_name(id))
		return " · ".join(names)
	return ""

static func escort_status(battle: Dictionary) -> String:
	var cart: Dictionary = battle.goal.cart
	if cart.hp <= 0:
		return "车辆损毁"
	if cart.arrived:
		return "运输完成"
	if battle.phase == "defeat":
		return "运输中断"
	if not cart.spawned:
		return "等待出发"
	if cart.get("segment_done", false):
		return "本站完成" if battle.phase != "battle" else "本站完成 · 清理来客"
	if int(cart.get("wait_left", -1)) >= 0 and battle.phase == "battle":
		var stops: Array = battle.mechanics.escort.stops
		var last := int(cart.stop_index) == stops.size() - 1
		return "%s中 %.1f 秒" % ["卸货" if last else "装载" if cart.stop_index == 0 else "转运", cart.wait_left * .05]
	return "运输中" if battle.phase == "battle" else "等待启程"

static func escort_destination(battle: Dictionary) -> String:
	var cart: Dictionary = battle.goal.cart
	var stops: Array = battle.get("mechanics", {}).get("escort", {}).get("stops", [])
	if stops.is_empty():
		return "终点 · 仓库"
	if cart.arrived:
		return "已抵达 · " + str(stops[-1].name)
	var index := clampi(int(cart.stop_index), 0, stops.size() - 1)
	var docked: bool = int(cart.wait_left) >= 0 and not cart.segment_done
	return "%s %d/%d · %s" % ["当前站" if docked else "下一站", index + 1, stops.size(), stops[index].name]

static func escort_ambushes(model: RefCounted, battle: Dictionary) -> Dictionary:
	var waves: Array = model.level().waves
	if battle.wave >= waves.size() or not battle.phase in ["prep", "battle", "reward"]:
		return {"text": "", "urgent": false}
	var pending := 0
	var imminent := -1
	for spawn in waves[battle.wave].spawns:
		if not spawn.has("ambush_progress"):
			continue
		if battle.phase == "battle":
			var remaining: int = spawn.at_tick - battle.tick
			if remaining <= 0:
				continue
			if remaining <= 60 and (imminent < 0 or remaining < imminent):
				imminent = remaining
		pending += 1
	if imminent >= 0:
		return {"text": "伏击预警 · %.1f 秒" % (imminent * .05), "urgent": true}
	return {"text": "本段有 %d 处伏击标记" % pending if pending > 0 else "", "urgent": false}

static func lived_boss(battle: Dictionary) -> Dictionary:
	for enemy in battle.enemies:
		if enemy.has("boss") and enemy.hp > 0:
			return enemy
	return {}

static func boss_status(battle: Dictionary, enemy: Dictionary) -> String:
	if enemy.is_empty():
		if battle.goal.get("boss_defeated", false):
			return "首领已击败" if battle.phase in ["victory", "defeat"] else "首领已击败 · 清理余敌"
		return "首领突破防线" if battle.goal.get("result", "") == "boss_escaped" else "等待首领进场"
	# Older readers expect the real countdown here. The renderer uses
	# both channels, so a warning never erases a current interception.
	var alert := BossPlate.telegraph(battle, enemy)
	return alert if not alert.is_empty() else BossPlate.state(battle, enemy)

static func recent_mechanic(battle: Dictionary, kind: String, ticks: int) -> bool:
	var rows: Array = battle.report.get("mechanics", [])
	for index in range(rows.size() - 1, -1, -1):
		var row: Dictionary = rows[index]
		if row.wave != battle.wave + 1 or battle.tick - row.tick >= ticks:
			break
		if row.kind == kind:
			return true
	return false

static func objective_text(model: RefCounted, level: Dictionary, shipped: Dictionary = {}) -> String:
	var config: Dictionary = level.get("mechanics", {})
	var objective: String = {
		"survive": "赶走全部来客，守住仓库。",
		"escort": "守住仓库，保护有 6 点耐久的运菜车，直到最后一波清场。车毁或仓库失守立即战败。",
		"harvest": "守住仓库并收获至少 2 株成熟作物。",
		"dual": "两只粮筐各有 6 点耐久。奇数号路线通往上筐，偶数号路线通往下筐。任一粮筐失守立即战败。",
	}.get(level.goal, "")
	if config.has("escort"):
		var stations: PackedStringArray = []
		for stop in config.escort.stops:
			stations.append("%s（%.1f 秒）" % [stop.name, stop.wait_ticks / 20.0])
		objective = "护送 %d 号道路的运菜车完成沿途站点与终点卸货，清空剩余来客并守住仓库。车辆有 %d 点耐久，归零立即战败。\n%s" % [
			config.escort.lane + 1, config.escort.hp, " → ".join(stations)]
	elif config.has("orders"):
		objective = "守住仓库并交齐订单。作物成熟后可收粮或交货（交货消耗作物，不加筹备粮）；末波清场后仍可补交成熟作物，交不齐即战败。\n" + cargo_counts(model, config.orders, shipped)
	elif config.has("dual"):
		objective = "两筐各有 6 点耐久，共用筹备粮。奇数号路线通往%s，偶数号路线通往%s。任一粮筐失守立即战败。" % config.dual.names
	elif config.has("boss"):
		objective = "赶跑首领、清空剩余来客并守住仓库。首领突破防线或仓库耐久归零时立即战败。"
	return objective

static func boss_block_note(mode: String, skill: String = "") -> String:
	match mode:
		"hold": return "大嘴有空位时可拦住首领。"
		"breakthrough":
			match skill:
				"summon": return "被大嘴挡住时，第一次召集会停下，第二次破阵。援军耗尽后改为蓄力突围。"
				"shell": return "被大嘴挡住时，第一次张壳会停下，第二次破阵。被打断不计次。"
				_: return "冲锋撞上大嘴才计次。第一次停下，第二次破阵，后段可补防。"
		"charge": return "平时不会被大嘴拦停。大嘴有空位时可拦下冲锋，但首领会继续前进。"
		"pass": return "首领不会被大嘴拦停，援军仍可按各自规则阻挡。"
	return ""

static func boss_briefing(level: Dictionary, block_mode: String = "") -> Dictionary:
	var boss: Dictionary = Mechanics.boss_spec(level.mechanics.boss, block_mode, level.id)
	var appearance := boss_appearance(level)
	var entry := "第 %d 波从 %d 号道路进场。\n" % [appearance.wave, appearance.lane + 1] if not appearance.is_empty() else ""
	var description: String = boss.description
	if block_mode == "pass" and level.mechanics.boss.id == "root_caller":
		description = description.replace("，近身攻击也会增强。", "。")
	var note := boss_block_note(block_mode, boss.get("skill",""))
	if block_mode == "breakthrough" and level.id == "G100":
		note = "只有撞到仍有阻挡空位的大嘴才会计次；每次冲锋只撞一名，后段可及时补防。"
	return {"name": boss.get("name", "区域首领"), "detail": entry + "生命降至 %d%% 进入第二阶段。\n" % boss.threshold + description + ("\n" + note if not note.is_empty() else "")}

static func dual_pressure(config: Dictionary) -> String:
	var pressure: PackedStringArray = []
	for index in config.dual.pressure.size():
		pressure.append("第 %d 波 · %s" % [index + 1, config.dual.pressure[index]])
	return "\n".join(pressure)

static func add_deployment_briefing(menu: RefCounted, body: VBoxContainer, model: RefCounted, level: Dictionary) -> void:
	var config: Dictionary = level.get("mechanics", {})
	var overview := HBoxContainer.new()
	overview.add_theme_constant_override("separation", 12)
	body.add_child(overview)
	var hero := PanelContainer.new()
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hero_style := Kit.paper(Color("e8efd8"), Color("a0ad7c"), 12)
	hero_style.set_content_margin_all(16)
	hero_style.border_width_left = 4
	hero.add_theme_stylebox_override("panel", hero_style)
	overview.add_child(hero)
	var objective := VBoxContainer.new()
	objective.add_theme_constant_override("separation", 6)
	hero.add_child(objective)
	var title: Label = menu.text(objective, level.name, 30)
	title.add_theme_color_override("font_color", Color("283e2a"))
	if model.campaign.sample_entries.has(level.id):
		menu.text(objective, "隔离样板 · 战斗结果不计入正式进度", 14)
	var goal_title: String = {
		"survive": "守住仓库", "harvest": "收获成熟作物", "escort": "护送运菜车", "dual": "守住两只粮筐",
	}.get(level.goal, "通关目标")
	if config.has("orders"):
		goal_title = "交齐作物订单"
	elif config.has("boss"):
		goal_title = "击败首领"
	var goal: Label = menu.text(objective, goal_title, 21)
	goal.add_theme_color_override("font_color", Color("3b5532"))
	menu.text(objective, objective_text(model, level), 16)

	var facts: VBoxContainer = menu.info_card(overview, "开局一览", "", null, Color("fff8e9"))
	var facts_panel := facts.get_parent() as Control
	facts_panel.custom_minimum_size.x = 170
	facts_panel.size_flags_horizontal = Control.SIZE_FILL
	var waves := "%d 波" % level.waves.size()
	var variants: Array = level.get("recipe", {}).get("variants", [])
	if not variants.is_empty():
		waves = "%d 条路线 · %s" % [variants[0].paths.size(), waves]
	menu.text(facts, waves, 16)
	if level.has("initial_food"):
		menu.text(facts, "基础筹备粮  %d" % level.initial_food, 16)
	if level.has("team_cap"):
		menu.text(facts, "有空地和粮即可招募" if level.get("m3_free_army",false) else "守卫上限  %d 位" % level.team_cap, 16)

	if config.has("boss"):
		var block_mode := ""
		if model.campaign.positions.has(level.id) and not model.campaign.cached_levels.has(level.id) and not model.campaign.overrides.has(level.id) and model.trial_block_rules != model.Balance.MULTI_BLOCK:
			block_mode = model.Balance.regional_boss_block_mode_for_level(level.id, config.boss.get("id", ""))
		var boss := boss_briefing(level, block_mode)
		menu.info_card(body, "首领 · " + boss.name, boss.detail, null, Color("f8e6ce"))
	var briefing := Mechanics.player_briefing(config.get("briefing", ""))
	if not briefing.is_empty():
		menu.info_card(body, "本关提示", briefing, null, Color("fbf0d8"), 9)
	var rules: Array = config.get("rules", [])
	var scouting := HBoxContainer.new()
	scouting.add_theme_constant_override("separation", 12)
	body.add_child(scouting)
	menu.info_card(scouting, "来客威胁", describe_threats(model, level), null, Color("fff9eb"), 9)
	if not rules.is_empty():
		var rule_text: PackedStringArray = []
		for rule in rules:
			rule_text.append("%s · %s" % [Mechanics.rule_name(rule), Mechanics.rule_description(rule)])
		menu.info_card(scouting, "战场规则", "\n".join(rule_text), null, Color("fff9eb"), 9)
	if config.has("dual"):
		var fold: FoldableContainer = menu.foldable_section(body, "查看双筐逐波压力")
		var detail := VBoxContainer.new()
		fold.add_child(detail)
		menu.text(detail, dual_pressure(config), 15)
		fold.folded = true

static func add_briefing(menu: RefCounted, body: VBoxContainer, model: RefCounted, level: Dictionary, shipped: Dictionary = {}) -> void:
	var config: Dictionary = level.get("mechanics", {})
	var objective := objective_text(model, level, shipped)
	var briefing := Mechanics.player_briefing(config.get("briefing", ""))
	menu.info_card(body, "主要目标", objective + ("\n" + briefing if not briefing.is_empty() else ""), null, Color("edf2d8"))
	menu.info_card(body, "来客威胁", describe_threats(model, level))
	if config.has("dual"):
		menu.info_card(body, "双筐逐波压力", dual_pressure(config))
	for rule in config.get("rules", []):
		menu.info_card(body, Mechanics.rule_name(rule), Mechanics.rule_description(rule))
	if config.has("boss"):
		var block_mode: String = model.Balance.regional_boss_block_mode(model.state.battle) if model.state.battle.get("level", "") == level.id else ""
		var boss := boss_briefing(level, block_mode)
		menu.info_card(body, boss.name, boss.detail, null, Color("f8e6ce"))

static func boss_appearance(level: Dictionary) -> Dictionary:
	for wave in level.waves:
		for spawn in wave.spawns:
			if spawn.get("boss", false):
				return {"wave": wave.wave, "lane": spawn.lane}
	return {}

static func describe_threats(model: RefCounted, level: Dictionary) -> String:
	var enemy_types := {}
	var ambushes: PackedStringArray = []
	var hunters := 0
	for index in level.waves.size():
		for spawn in level.waves[index].spawns:
			if not spawn.get("boss", false):
				enemy_types[spawn.enemy] = enemy_types.get(spawn.enemy, 0) + 1
			if spawn.get("cart_hunter", false):
				hunters += 1
			if spawn.has("ambush_progress"):
				var label := "第 %d 波 · %d 路 %d%%" % [index + 1, spawn.lane + 1, roundi(100 * spawn.ambush_progress)]
				if not label in ambushes:
					ambushes.append(label)
	var names: PackedStringArray = []
	for id in enemy_types:
		var definition: Dictionary = model.definition(id, false)
		names.append("%s ×%d" % [definition.get("name", id), enemy_types[id]])
	var result := "、".join(names) if not names.is_empty() else "首领及其支援"
	if hunters > 0:
		result += "\n追车来客 ×%d，沿路阻挡即可阻止追击。" % hunters
	if not ambushes.is_empty():
		result += "\n伏击 · " + "；".join(ambushes)
	return result

static func route_fraction(path: PackedVector2Array, fraction: float) -> Vector2:
	var length := 0.0
	for index in range(1, path.size()):
		length += path[index - 1].distance_to(path[index])
	var remaining := length * clampf(fraction, 0.0, 1.0)
	for index in range(1, path.size()):
		var segment := path[index - 1].distance_to(path[index])
		if remaining <= segment and segment > 0.0:
			return path[index - 1].lerp(path[index], remaining / segment)
		remaining -= segment
	return path[-1] if not path.is_empty() else Vector2.ZERO

static func escort_station_label(index: int, total: int) -> String:
	if index == total - 1:
		return "卸货"
	return "装货" if index == 0 else "中转"


static func road_mark_rect(at: Vector2) -> Rect2:
	return Rect2(at - Vector2(26, 9), Vector2(52, 18))


# A small, fixed dry-ink grain lets the underlying dirt/stone show through the
# letters. The shader is confined to their canvas node and doesn't read the screen.
const ROAD_PAINT_SHADER := """
shader_type canvas_item;
render_mode unshaded;
varying vec2 board_xy;
void vertex() {
	board_xy = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	vec2 p = floor(board_xy * 1.45);
	float speck = fract(sin(dot(p, vec2(12.9898,78.233))) * 43758.5453);
	COLOR.a *= mix(0.35, mix(0.74, 1.0, speck), smoothstep(0.035, 0.20, speck));
}
"""
static var _road_paint: ShaderMaterial


static func road_paint_material() -> ShaderMaterial:
	if _road_paint == null:
		var shader := Shader.new()
		shader.code = ROAD_PAINT_SHADER
		_road_paint = ShaderMaterial.new()
		_road_paint.shader = shader
	return _road_paint


static func draw_road_mark(canvas: CanvasItem, at: Vector2, font: Font, tag: String,
		tone: String, theme_id: String, large: bool = false) -> void:
	# Only the glyphs are painted. No plate, rim, icon, outer stroke or drop
	# shadow. A shallow vertical squash matches the oblique road view.
	var ink := Color("584933")
	if "snow" in theme_id:
		ink = Color("504958")
	elif "ancient" in theme_id:
		ink = Color("3d4b3c")
	elif "forest" in theme_id:
		ink = Color("584732")
	var alpha := .91 if tone == "current" else .80
	match tone:
		"done":
			ink = ink.lerp(Color("445337"),0.56)
			alpha = .70
		"ambush":
			ink = ink.lerp(Color("81452f"),0.85)
			alpha = .95
	var size := 17 if large else 15
	var width := font.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var baseline := (font.get_ascent(size) - font.get_descent(size)) * .5
	canvas.draw_set_transform(at, 0.0, Vector2(1.04,0.80))
	canvas.draw_string(font,Vector2(-width*.5,baseline),tag,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(ink,alpha))
	canvas.draw_set_transform(Vector2.ZERO)


# Map editor has its own overlays and retains the interactive numbered gizmos.
static func draw_station(canvas: CanvasItem, at: Vector2, font: Font, tag: String, visited: bool, current: bool) -> void:
	var ink := Color("43724b") if visited else Color("976034") if current else Color("2e5550")
	var face := Color("dfefbc") if visited else Color("ffdea0") if current else Color("f7f2d5")
	canvas.draw_circle(at, 11.0, face, true, -1, true)
	canvas.draw_arc(at, 11.0, 0.0, TAU, 24, ink, 2.0, true)
	canvas.draw_string(font, at + Vector2(-8, 4), tag, HORIZONTAL_ALIGNMENT_CENTER, 16, 12, ink)


const CombatMarks = preload("res://scripts/garden_guard/s7_4_combat_marks.gd")

static func draw_warning(canvas: CanvasItem, at: Vector2, font: Font, tag: String, radius: float, direction: Vector2 = Vector2.RIGHT) -> void:
	draw_warning_ground(canvas,at,radius,direction)
	draw_warning_label(canvas,at,font,tag,radius)


static func draw_warning_ground(canvas: CanvasItem, at: Vector2, radius: float, direction: Vector2) -> void:
	CombatMarks.break_mark(canvas,at,direction,radius,Color("a34732"))


static func draw_warning_label(canvas: CanvasItem, at: Vector2, font: Font, tag: String, radius: float) -> void:
	var ink := Color("a34732")
	canvas.draw_string_outline(font, at + Vector2(-44, -radius - 6), tag, HORIZONTAL_ALIGNMENT_CENTER, 88, 14, 4, Color("fff1cf"))
	canvas.draw_string(font, at + Vector2(-44, -radius - 6), tag, HORIZONTAL_ALIGNMENT_CENTER, 88, 14, ink)

static func boss_bar_rect(head: Vector2, bounds: Vector2, large: bool) -> Rect2:
	var extent := BossPlate.size_for(large)
	var x := head.x - extent.x * .5
	var y := head.y - extent.y - 8.0
	if y < 5.0:
		# Use the clear side if there is no room above the sprite at the top edge.
		x = head.x + 65.0 if head.x < bounds.x * .5 else head.x - extent.x - 65.0
		y = head.y + 7.0
	return Rect2(Vector2(x, y).clamp(Vector2(5, 5), bounds - extent - Vector2(5, 5)).round(), extent)

static func draw_boss(canvas: CanvasItem, font: Font, point: Vector2, head: Vector2, bounds: Vector2, model: RefCounted, battle: Dictionary, enemy: Dictionary) -> void:
	var boss: Dictionary = enemy.boss
	var spec := Mechanics.boss_spec(battle.mechanics.boss)
	var state: String = boss.skill
	var accent: Color = {"shell": Color("386b75"), "charge": Color("a45035"), "summon": Color("686397")}[state]
	var active_skill: bool = boss.active_until > battle.tick
	var warning: bool = boss.warning_until >= battle.tick
	var second: bool = boss.phase == 2
	var base := Color("eea565") if second else Color("f5d88d")
	CombatMarks.wash(canvas,point,Vector2(50,17),accent,.68 if warning or active_skill else .40)
	CombatMarks.dabs(canvas,point,Vector2(50,17),base,.92 if warning or active_skill else .55,4,.0)
	if recent_mechanic(battle, "boss_phase", 28):
		CombatMarks.dabs(canvas,point,Vector2(58,20),Color("fff0b4"),.95,6,.32)
	match state:
		"shell":
			var protected := not active_skill
			for side in [-1, 1]:
				var shield := point + Vector2(side * (43 if protected else 55), -35 if protected else -18)
				var plate := PackedVector2Array([shield + Vector2(-7, -10), shield + Vector2(7, -10),
					shield + Vector2(6, 4), shield + Vector2(0, 11), shield + Vector2(-6, 4)])
				canvas.draw_colored_polygon(plate, Color(accent, .90) if protected else Color("f6d68c"))
				plate.append(plate[0])
				canvas.draw_polyline(plate, base if protected else accent, 1.8, true)
		"charge":
			if (warning or active_skill) and not FrostRam.matches(battle,enemy):
				for distance in [32.0, 62.0, 92.0]:
					var ahead: Vector2 = model.enemy_position({"lane": enemy.lane, "distance": enemy.distance + distance})
					var behind: Vector2 = model.enemy_position({"lane": enemy.lane, "distance": enemy.distance + distance - 12.0})
					var axis := behind.direction_to(ahead)
					if not axis.is_zero_approx():
						var side := axis.orthogonal()
						canvas.draw_polyline(PackedVector2Array([ahead - axis * 10 + side * 10, ahead, ahead - axis * 10 - side * 10]),
							base if active_skill else accent, 4.0, true)
		"summon":
			if warning:
				var squad: Array = spec.batches[int(boss.get("skill_phase", boss.phase)) - 1]
				var slots := mini(squad.size(), spec.budget - int(boss.summoned))
				var spaced: bool = model.level().get("formation_revision", 0) == 1
				for i in slots:
					var distance := Mechanics.reinforcement_distance(enemy.distance, i, squad.size(), spaced)
					var spawn: Vector2 = model.enemy_position({"lane": enemy.lane, "distance": distance})
					var footprint := spawn + Vector2(0,6)
					CombatMarks.wash(canvas,footprint,Vector2(11,8),accent,.75)
					for side in [-1.0,1.0]:
						var step := footprint + Vector2(side*4.0,side*1.5)
						canvas.draw_line(step-Vector2(1.5,3),step+Vector2(1.5,3),base,2.4,true)
	var large: bool = model.state.settings.large_text
	var plate := boss_bar_rect(head, bounds, large)
	BossPlate.draw(canvas, font, plate, spec, enemy, BossPlate.state(battle,enemy), BossPlate.telegraph(battle,enemy), large)
