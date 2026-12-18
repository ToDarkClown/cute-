extends PanelContainer

const Kit := preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Growth := preload("res://scripts/garden_guard/s7_growth.gd")
const Balance := preload("res://scripts/garden_guard/s5_balance.gd")
const INK_MUTED := Color("69665d")
const MET := Color("337244")
const BONUS_LABELS := {
	"bigmouth_damage_pct": "大嘴基础普通伤害 +%s%%", "bigmouth_damage": "大嘴普通伤害 +%s",
	"healer_heal": "医师每次治疗 +%s",
	"ranged_damage_pct": "长颈、蘑菇、鸡太美和萝卜猫基础普通伤害 +%s%%",
	"ranged_damage": "长颈、蘑菇、鸡太美和萝卜猫普通伤害 +%s",
	"whistle_damage": "豆车每次碰撞伤害 +%s", "bomb_damage": "开工鼓的普攻加速时长 +%s 秒",
	"deepseek_damage_pct": "鸡太美基础普通伤害 +%s%%", "deepseek_damage": "鸡太美普通伤害 +%s",
	"deepseek_hp": "鸡太美生命上限 +%s",
	"claude_damage_pct": "萝卜猫基础普通伤害 +%s%%", "claude_damage": "萝卜猫普通伤害 +%s",
	"claude_hp": "萝卜猫生命上限 +%s", "bigmouth_hp": "大嘴生命上限 +%s",
	"fog_hp": "雾团生命上限 +%s", "mushroom_damage": "蘑菇主目标普通伤害 +%s",
	"longneck_armor_damage": "长颈攻击物抗 ≥30%% 的来客时最终伤害 +%s", "bell_hp": "铃铛生命上限 +%s",
	"aid_heal": "萝卜汤即时治疗 +%s", "pod_damage": "豆荚陷阱伤害 +%s",
	"trap_ticks": "藤根陷阱减速时长 +%s 秒", "harvest_recovery": "收获后下次普通行动冷却 −%s 秒",
	"healer_hp": "医师生命上限 +%s", "brace_pct": "护田架势期间额外减伤 %s%%",
	"triage_heal": "生命低于 35%% 时急救治疗 +%s", "mist_ticks": "浓雾脉冲减速时长 +%s 秒",
	"splash_damage": "孢子溅射伤害 +%s", "power_bonus": "每第 4 次普攻定心叶刃额外伤害 +%s",
	"bell_ticks": "队友攻速增益时长 +%s 秒", "tidal_pixels": "同路后推距离 +%s（上限 80）",
	"seal_shield": "纸巾结界护盾 +%s（总盾上限 10）",
}
const SECONDS_BONUSES := ["trap_ticks", "harvest_recovery", "mist_ticks", "bell_ticks", "bomb_damage"]

var title: Label
var progress_title: Label
var current: VBoxContainer
var next_rank: Label
var gate: Label
var prerequisite: Label
var price: Label
var effect: Label
var change_row: HBoxContainer
var total: Label
var future: Label
var owned_box: PanelContainer
var future_box: PanelContainer
var no_gate: Label
var current_title: Label
var future_title: Label
var ladder: GridContainer
var ladder_caption: Label
var arrow: Label
var ranks: Array[Label] = []
var model: RefCounted
var large: bool


func note(parent: Container, value: String, points: int, color := INK_MUTED, stretch := false) -> Label:
	var line := Label.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.text = value
	line.add_theme_font_size_override("font_size", points + (2 if large else 0))
	line.add_theme_color_override("font_color", color)
	if stretch:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(line)
	return line


func _comparison_panel(parent: HBoxContainer, fill: Color, rim: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	var skin := Kit.paper(fill, rim, 8, 1)
	skin.set_content_margin_all(5)
	skin.content_margin_left = 8
	skin.content_margin_right = 8
	panel.add_theme_stylebox_override("panel", skin)
	parent.add_child(panel)
	return panel


func _column(panel: PanelContainer) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 1)
	panel.add_child(column)
	return column


func setup(controller: Node) -> void:
	model = controller.model
	large = model.state.settings.large_text
	mouse_filter = MOUSE_FILTER_IGNORE
	var surface := Kit.paper(Color("fff9ecf5"), Color("b9905c"), 13, 2, 6)
	surface.set_content_margin_all(11)
	add_theme_stylebox_override("panel", surface)
	var body := VBoxContainer.new()
	body.mouse_filter = MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 5)
	add_child(body)
	var heading := HBoxContainer.new()
	heading.mouse_filter = MOUSE_FILTER_IGNORE
	body.add_child(heading)
	title = note(heading, "", 17, Kit.INK, true)
	title.add_theme_font_override("font", Kit.font(controller.ui_theme.default_font, .5))
	progress_title = note(heading, "", 14, MET)
	progress_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	progress_title.size_flags_vertical = SIZE_SHRINK_CENTER
	progress_title.add_theme_stylebox_override("normal", Kit.pill(Kit.LEAF_SOFT))

	var compare := HBoxContainer.new()
	compare.mouse_filter = MOUSE_FILTER_IGNORE
	compare.add_theme_constant_override("separation", 4)
	body.add_child(compare)
	owned_box = _comparison_panel(compare, Color("f8efde"), Color("e4d3b8"))
	var owned := _column(owned_box)
	current_title = note(owned, "", 13, Kit.INK_SOFT)
	total = note(owned, "", 15, Color("5d4936"), true)
	arrow = note(compare, "→", 20, Color("98733f"))
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	future_box = _comparison_panel(compare, Color("edf4dc"), Color("c2d7a5"))
	var next_column := _column(future_box)
	future_title = note(next_column, "", 13, MET)
	future = note(next_column, "", 15, Color("2b623a"), true)
	future.name = "GrowthNextTotal"

	current = VBoxContainer.new()
	current.mouse_filter = MOUSE_FILTER_IGNORE
	current.add_theme_constant_override("separation", 4)
	body.add_child(current)
	change_row = HBoxContainer.new()
	change_row.mouse_filter = MOUSE_FILTER_IGNORE
	current.add_child(change_row)
	note(change_row, "本级新增  ", 14, Color("885d30"))
	effect = note(change_row, "", 17, Color("513c2a"), true)

	# 条件只在左区换行，右端固定显示花费与缺口，不再和效果对比共用一行。
	var rule := Kit.Journal.fixed_art("rule_dashed", Vector2(1, Kit.Journal.visible_size("rule_dashed").y))
	rule.size_flags_horizontal = SIZE_EXPAND_FILL
	current.add_child(rule)
	var footer := HBoxContainer.new()
	footer.mouse_filter = MOUSE_FILTER_IGNORE
	footer.add_theme_constant_override("separation", 8)
	current.add_child(footer)
	var conditions := HFlowContainer.new()
	conditions.mouse_filter = MOUSE_FILTER_IGNORE
	conditions.size_flags_horizontal = SIZE_EXPAND_FILL
	conditions.size_flags_vertical = SIZE_SHRINK_CENTER
	conditions.add_theme_constant_override("h_separation", 10)
	conditions.add_theme_constant_override("v_separation", 1)
	footer.add_child(conditions)
	gate = note(conditions, "", 13)
	prerequisite = note(conditions, "", 13)
	next_rank = note(conditions, "", 13)
	no_gate = note(conditions, "无前置要求", 13)
	var price_row := HBoxContainer.new()
	price_row.mouse_filter = MOUSE_FILTER_IGNORE
	price_row.size_flags_vertical = SIZE_SHRINK_CENTER
	price_row.add_theme_constant_override("separation", 4)
	footer.add_child(price_row)
	var coin_tex := Kit.Journal.texture("color/coin")
	if coin_tex != null:
		var coin_glyph := TextureRect.new()
		coin_glyph.texture = coin_tex
		coin_glyph.custom_minimum_size = Vector2(16, 16)
		coin_glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin_glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin_glyph.size_flags_vertical = SIZE_SHRINK_CENTER
		coin_glyph.mouse_filter = MOUSE_FILTER_IGNORE
		price_row.add_child(coin_glyph)
	price = note(price_row, "", 14, Kit.COIN_INK)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.size_flags_vertical = SIZE_SHRINK_CENTER
	price.add_theme_stylebox_override("normal", Kit.pill(Color("ffedbf"), Color("ebcd8b")))

	ladder_caption = note(body, "", 13, Color("885d30"), true)
	ladder = GridContainer.new()
	ladder.name = "TalentLevels"
	ladder.columns = 4
	ladder.mouse_filter = MOUSE_FILTER_IGNORE
	ladder.add_theme_constant_override("h_separation", 10)
	ladder.add_theme_constant_override("v_separation", 2)
	body.add_child(ladder)


func gate_label(id: String) -> String:
	if id.is_empty():
		return "无关卡要求"
	var index: int = model.campaign.positions.get(id, -1)
	return "第 %d 关" % (index + 1) if index >= 0 else "指定关卡"


func show_talent(id: String, heading: String, offer: Dictionary, wallet: int, pinned := false) -> void:
	var item: Dictionary = Growth.items()[id]
	var unit := "星" if item.kind == "partners" else "级"
	title.text = heading
	progress_title.text = "%d/%d %s%s" % [offer.rank, offer.maximum, unit, " · 已满级" if offer.maxed else ""]
	current_title.text = "当前累计" if offer.active else "当前"
	total.text = unlocked_text(id, offer.rank)
	# 未解锁时只占左侧一小栏，把说明空间留给右侧的效果。
	owned_box.size_flags_stretch_ratio = 1.0 if offer.active else .65
	current.visible = not offer.maxed
	future_box.visible = not offer.maxed
	arrow.visible = not offer.maxed
	if current.visible:
		future_title.text = "升至 %d %s后" % [offer.rank + 1, unit]
		future.text = unlocked_text(id, offer.rank + 1)
		# A single-rank talent is already shown in full in the comparison.
		effect.text = offer.next.text
		change_row.visible = offer.maximum > 1 and (offer.active or (not item.legacy and effect.text != future.text))
		set_requirement(gate, "原有资格" if offer.inherited else "通关" + gate_label(offer.gate) if not offer.gate.is_empty() else "", offer.gate_open)
		var parent_text := ""
		if not item.parent.is_empty() and (pinned or not offer.active or not offer.has_parent):
			parent_text = "前置「%s」" % Growth.items()[item.parent].name
		set_requirement(prerequisite, parent_text, offer.has_parent)
		set_requirement(next_rank, "上一级 %d %s" % [offer.rank, unit] if offer.active else "", offer.active)
		no_gate.visible = not (gate.visible or prerequisite.visible or next_rank.visible)
		price.text = "%s 金币" % Growth.Economy.format(offer.price)
		if not offer.can_afford:
			price.text += "\n还差 %s" % Growth.Economy.format(offer.price - wallet)
		price.add_theme_color_override("font_color", Kit.COIN_INK if offer.can_afford else Color("9c4a32"))
	ladder.visible = pinned and (item.kind == "partners" or offer.rank + 1 < offer.maximum)
	ladder_caption.visible = ladder.visible
	if ladder.visible:
		show_levels(id, unit, offer)


func show_levels(id: String, unit: String, offer: Dictionary) -> void:
	# Reuse the same cells as selection changes. A preview never buys, creates a
	# simulated profile or calls offer() with invented progress.
	ladder_caption.text = ("三星专精" if unit == "星" else "后续等级") + "  ·  依次培养，战斗效果从下次出征生效"
	var aggregate := not bool(Growth.items()[id].legacy)
	var count: int = (offer.maximum + 1) * ladder.columns
	while ranks.size() < count:
		ranks.append(note(ladder, "", 13, INK_MUTED, ranks.size() % ladder.columns == 3))
	for i in ranks.size():
		var row := floori(float(i) / ladder.columns)
		ranks[i].visible = i < count and (row == 0 or unit == "星" or row > offer.rank + 1)
	for rank in range(0, offer.maximum + 1):
		var cells := ["星级" if unit == "星" else "等级", "通关要求", "所需金币", "累计效果" if aggregate else "本级新增"]
		var color := Color("83674b")
		if rank > 0:
			var step := Growth.level(id, rank)
			cells = ["%d %s" % [rank, unit], gate_label(step.gate) if not step.gate.is_empty() else "不限",
					Growth.Economy.format(step.cost), unlocked_text(id, rank).replace("\n", "，") if aggregate else step.text]
			if Growth.carried(model.state.profile, id, rank) and step.gate not in model.state.profile.cleared:
				cells[1] = "原有资格"
			color = MET if rank <= offer.rank else Color("513c2a") if rank == offer.rank + 1 else INK_MUTED
		for column in cells.size():
			var cell := ranks[rank * ladder.columns + column]
			cell.text = cells[column]
			cell.add_theme_color_override("font_color", color)


func set_requirement(label: Label, text: String, met: bool) -> void:
	label.visible = not text.is_empty()
	label.text = text + (" · 已达成" if met else " · 未达成")
	label.add_theme_color_override("font_color", MET if met else INK_MUTED)

static func unlocked_text(id: String, rank: int) -> String:
	if rank == 0:
		return "尚未解锁"
	var item: Dictionary = Growth.items()[id]
	if item.levels.size() == 1:
		return item.levels[0].text
	var totals := Growth.effects({id: rank})
	var lines: Array[String] = []
	if item.legacy:
		var base: Dictionary = Balance.tuned_config().talent_mapping.get(id, {})
		if base.is_empty() or base.keys().any(func(key): return key not in BONUS_LABELS):
			lines.append(item.levels[0].text)
		else:
			for key in base:
				totals[key] = int(totals.get(key, 0)) + int(base[key])
	for key in totals:
		if key in BONUS_LABELS:
			var value: String = str(totals[key] / 20.0) if key in SECONDS_BONUSES else str(totals[key])
			lines.append(BONUS_LABELS[key] % value)
	# Keep new effects visible if the registry expands before a summary label is added.
	for index in rank:
		var level: Dictionary = item.levels[index]
		if level.effects.keys().any(func(key): return key not in BONUS_LABELS):
			lines.append(level.text)
	return "\n".join(lines)
