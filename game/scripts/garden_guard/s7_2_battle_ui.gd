extends RefCounted
const FrostRam = preload("res://scripts/garden_guard/s7_5a_frost_ram.gd")

const Mechanics = preload("res://scripts/garden_guard/s7_2_mechanics.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
static var boss_plate := Kit.paper(Color("332c28"), Color("d4b77e"), 6, 1)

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
	if config.has("dual"):
		var names: Array = config.dual.names
		return "%s %d/6 · %s %d/6" % [names[0], goal.hp[0], names[1], goal.hp[1]]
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
		return "本站完成" if battle.phase != "battle" else "本站完成 · 清理来敌"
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
	var boss: Dictionary = enemy.boss
	var spec := Mechanics.boss_spec(battle.mechanics.boss)
	var remaining: int = boss.warning_until - battle.tick
	if FrostRam.matches(battle,enemy):
		if remaining >= 0:
			var label := "霜冻蓄力" if boss.get("skill_phase",boss.phase) == 2 else "冲锋蓄力"
			return "%s · %.1f 秒" % [label,remaining * .05]
		if boss.active_until > battle.tick:
			return "霜冻冲锋中" if boss.get("skill_phase",boss.phase) == 2 else "冲锋中"
		if recent_mechanic(battle,"boss_frost_hit",spec.get("frost_ticks",0)):
			return "受阻 · 冻结守卫"
		if recent_mechanic(battle,"boss_intercepted",20):
			return "冲锋受阻"
		if recent_mechanic(battle,"boss_phase",20):
			return "霜甲觉醒"
		if recent_mechanic(battle,"boss_enter",18):
			return "碾角入场"
	if remaining >= 0:
		var warning: String = {"shell": "即将张壳", "charge": "冲锋蓄力", "summon": "召集援兵"}[boss.skill]
		var phase: int = boss.get("skill_phase", boss.phase)
		if phase == 2 and spec.has("shell_burst"):
			warning = "术式反击"
		elif phase == 2 and spec.has("frost_ticks"):
			warning = "霜冻冲锋"
		return "%s · %.1f 秒" % [warning, remaining * .05]
	match boss.skill:
		"shell":
			return "张壳破绽 · %.1f 秒" % ((boss.active_until - battle.tick) * .05) if boss.active_until > battle.tick else "收壳防御"
		"charge":
			if boss.active_until > battle.tick:
				return "冲锋中"
			if battle.get("level") == "G100" and boss.id == "furrow_ram" and recent_mechanic(battle, "boss_intercepted", 14):
				return "冲锋已被拦下"
			if recent_mechanic(battle, "boss_interrupt", 24):
				return "冲锋已打断"
			return "冲锋准备"
		"summon":
			var budget: int = spec.budget
			if recent_mechanic(battle, "boss_summon", 24):
				return "援兵已入场 · 余 %d/%d" % [budget - boss.summoned, budget]
			return "援军余 %d/%d" % [budget - boss.summoned, budget] if boss.summoned < budget else "援军已用尽"
	return ""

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
		"survive": "赶走全部来敌，守住仓库。",
		"escort": "守住仓库，保护有 6 点生命的运菜车，直到最后一波清场。车毁或仓库失守立即战败。",
		"harvest": "守住仓库并收获至少 2 株成熟作物。",
		"dual": "两只粮筐各有 6 点生命。奇数号路线通往上筐，偶数号路线通往下筐。任一粮筐失守立即战败。",
	}.get(level.goal, "")
	if config.has("escort"):
		var stations: PackedStringArray = []
		for stop in config.escort.stops:
			stations.append("%s（%.1f 秒）" % [stop.name, stop.wait_ticks / 20.0])
		objective = "护送 %d 号道路的运菜车完成沿途站点与终点卸货，消灭余敌并守住仓库。车辆有 %d 点生命，归零立即战败。\n%s" % [
			config.escort.lane + 1, config.escort.hp, " → ".join(stations)]
	elif config.has("orders"):
		objective = "守住仓库并交齐订单。成熟时可选择收粮或交货，交货消耗作物且不增加筹备粮。末波后仍可交付成熟作物，凑不齐订单即战败。\n" + cargo_counts(model, config.orders, shipped)
	elif config.has("dual"):
		objective = "两筐各有 6 点生命，共用筹备粮。奇数号路线通往%s，偶数号路线通往%s。任一粮筐失守立即战败。" % config.dual.names
	elif config.has("boss"):
		objective = "击败首领、消灭余敌并守住仓库。首领突破防线或仓库生命归零时立即战败。"
	return objective

static func boss_block_note(mode: String) -> String:
	match mode:
		"hold": return "大嘴有空位时可拦住首领。"
		"charge": return "平时不会被大嘴拦停。大嘴有空位时可拦下冲锋，但首领会继续前进。"
		"pass": return "首领不会被大嘴拦停，援军仍可按各自规则阻挡。"
	return ""

static func boss_briefing(level: Dictionary, block_mode: String = "") -> Dictionary:
	var boss: Dictionary = Mechanics.boss_spec(level.mechanics.boss)
	var appearance := boss_appearance(level)
	var entry := "第 %d 波从 %d 号道路进场。\n" % [appearance.wave, appearance.lane + 1] if not appearance.is_empty() else ""
	var description: String = boss.description
	if block_mode == "pass" and level.mechanics.boss.id == "root_caller":
		description = description.replace("，近身攻击也会增强。", "。")
	var note := boss_block_note(block_mode)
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
		menu.text(facts, "守卫上限  %d 位" % level.team_cap, 16)

	if config.has("boss"):
		var block_mode := ""
		if model.campaign.positions.has(level.id) and not model.campaign.cached_levels.has(level.id) and not model.campaign.overrides.has(level.id) and model.trial_block_rules != model.Balance.MULTI_BLOCK:
			block_mode = model.Balance.regional_boss_block_mode_for_level(level.id, config.boss.get("id", ""))
		var boss := boss_briefing(level, block_mode)
		menu.info_card(body, "首领 · " + boss.name, boss.detail, null, Color("f8e6ce"))
	var briefing: String = config.get("briefing", "")
	if not briefing.is_empty():
		menu.info_card(body, "本关提示", briefing, null, Color("fbf0d8"), 9)
	var rules: Array = config.get("rules", [])
	var scouting := HBoxContainer.new()
	scouting.add_theme_constant_override("separation", 12)
	body.add_child(scouting)
	menu.info_card(scouting, "来敌威胁", describe_threats(model, level), null, Color("fff9eb"), 9)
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
	var briefing: String = config.get("briefing", "")
	menu.info_card(body, "主要目标", objective + ("\n" + briefing if not briefing.is_empty() else ""), null, Color("edf2d8"))
	menu.info_card(body, "来敌威胁", describe_threats(model, level))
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
		result += "\n追车敌人 ×%d，沿路阻挡可切断追击。" % hunters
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
	var extent := Vector2(152, 54) if large else Vector2(142, 48)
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
	canvas.draw_style_box(boss_plate, plate)
	var name_y := 17.0 if large else 15.0
	canvas.draw_string(font, plate.position + Vector2(7, name_y), spec.name,
		HORIZONTAL_ALIGNMENT_LEFT, plate.size.x - 42, 16 if large else 14, Color("fff1d3"))
	canvas.draw_string(font, plate.position + Vector2(plate.size.x - 39, name_y), "阶段%d" % boss.phase,
		HORIZONTAL_ALIGNMENT_RIGHT, 32, 12 if large else 10, base)
	var track := Rect2(plate.position + Vector2(7, name_y + 5), Vector2(plate.size.x - 14, 6))
	canvas.draw_rect(track, Color("736253"))
	var ratio := clampf(float(enemy.hp) / float(enemy.max_hp), 0.0, 1.0)
	canvas.draw_rect(Rect2(track.position, Vector2(track.size.x * ratio, track.size.y)),
		Color("e6906d") if second else Color("d8b163"))
	var cut := track.position + Vector2(track.size.x * float(spec.threshold) / 100.0, 0)
	canvas.draw_line(cut, cut + Vector2(0, track.size.y), Color("fff3cd"), 1)
	var caption := boss_status(battle,enemy)
	if FrostRam.matches(battle,enemy) and FrostRam.passing_full_guard(model,battle,enemy):
		caption = "大嘴满员 · 冲锋中"
	elif battle.get("level") == "G100" and boss.id == "furrow_ram" and FrostRam.passing_full_guard(model,battle,enemy):
		caption = "守卫满员 · 仍在冲锋"
	canvas.draw_string(font, plate.position + Vector2(7, plate.size.y - 6), caption,
		HORIZONTAL_ALIGNMENT_CENTER, track.size.x, 13 if large else 11, Color("ffd286") if warning else Color("f2e4cc"))
