extends PanelContainer

const Kit := preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Growth := preload("res://scripts/garden_guard/s7_growth.gd")
const Balance := preload("res://scripts/garden_guard/s5_balance.gd")
const INK_MUTED := Color("69665d")
const MET := Color("337244")
const BONUS_LABELS := {
	"bigmouth_damage_pct": "大嘴基础普通伤害 +%s%%", "bigmouth_damage": "大嘴普通伤害 +%s",
	"healer_heal": "医师每次治疗 +%s",
	"ranged_damage_pct": "长颈、菇灵、鸡太美和萝卜猫基础普通伤害 +%s%%",
	"ranged_damage": "长颈、菇灵、鸡太美和萝卜猫普通伤害 +%s",
	"whistle_damage": "哨声直接伤害 +%s", "bomb_damage": "爆豆荚物理伤害 +%s",
	"deepseek_damage_pct": "鸡太美基础普通伤害 +%s%%", "deepseek_damage": "鸡太美普通伤害 +%s",
	"deepseek_hp": "鸡太美生命上限 +%s",
	"claude_damage_pct": "萝卜猫基础普通伤害 +%s%%", "claude_damage": "萝卜猫普通伤害 +%s",
	"claude_hp": "萝卜猫生命上限 +%s", "bigmouth_hp": "大嘴生命上限 +%s",
	"fog_hp": "雾团生命上限 +%s", "mushroom_damage": "菇灵首个目标普通伤害 +%s",
	"longneck_armor_damage": "长颈攻击物抗至少 30%% 的敌人时附伤 +%s", "bell_hp": "铃铛生命上限 +%s",
	"aid_heal": "萝卜急救治疗 +%s", "pod_damage": "路线爆荚伤害 +%s",
	"trap_ticks": "藤根陷阱减速时长 +%s 秒", "harvest_recovery": "收获后下次普通行动冷却 −%s 秒",
	"healer_hp": "医师生命上限 +%s", "brace_pct": "低生命架势额外减伤 %s 个百分点",
	"triage_heal": "对低于 35%% 生命的目标急救治疗 +%s", "mist_ticks": "浓雾脉冲减速时长 +%s 秒",
	"splash_damage": "孢子对每个次级目标的伤害 +%s", "power_bonus": "每第四次普攻定心叶刃附伤 +%s",
	"bell_ticks": "团队攻速增益时长 +%s 秒", "tidal_pixels": "同路推退距离 +%s（上限 80）",
	"seal_shield": "保护结界同名护盾 +%s（总盾上限 10）",
}
const SECONDS_BONUSES := ["trap_ticks", "harvest_recovery", "mist_ticks", "bell_ticks"]

var title: Label
var progress_title: Label
var current: VBoxContainer
var next_rank: Label
var gate: Label
var prerequisite: Label
var price: Label
var effect: Label
var total: Label

func setup(controller: Node) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var surface := Kit.paper(Color("fff9ebe2"), Color("bda888"), 12, 1)
	surface.set_content_margin_all(12)
	add_theme_stylebox_override("panel", surface)
	var body := VBoxContainer.new()
	body.mouse_filter = MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 5)
	add_child(body)
	title = controller.s4_menu.text(body, "", 17)
	progress_title = controller.s4_menu.text(body, "", 13)
	progress_title.add_theme_color_override("font_color", INK_MUTED)
	current = VBoxContainer.new()
	current.mouse_filter = MOUSE_FILTER_IGNORE
	current.add_theme_constant_override("separation", 3)
	body.add_child(current)
	next_rank = controller.s4_menu.text(current, "", 13)
	next_rank.add_theme_color_override("font_color", INK_MUTED)
	gate = controller.s4_menu.text(current, "", 13)
	prerequisite = controller.s4_menu.text(current, "", 13)
	price = controller.s4_menu.text(current, "", 13)
	effect = controller.s4_menu.text(current, "", 17)
	var separator := HSeparator.new()
	separator.mouse_filter = MOUSE_FILTER_IGNORE
	body.add_child(separator)
	var total_label: Label = controller.s4_menu.text(body, "已解锁总属性", 13)
	total_label.add_theme_color_override("font_color", INK_MUTED)
	total = controller.s4_menu.text(body, "", 15)
	for label in [title, progress_title, next_rank, gate, prerequisite, price, effect, total_label, total]:
		label.mouse_filter = MOUSE_FILTER_IGNORE

func show_talent(id: String, heading: String, offer: Dictionary, wallet: int) -> void:
	var item: Dictionary = Growth.items()[id]
	var unit := "星" if item.kind == "partners" else "级"
	title.text = heading
	progress_title.text = "%d/%d %s%s" % [offer.rank, offer.maximum, unit, " · 已满" if offer.maxed else ""]
	current.visible = not offer.maxed
	if current.visible:
		next_rank.text = "第 %d %s效果" % [offer.rank + 1, unit]
		effect.text = offer.next.text
		set_requirement(gate, "通关 %s" % offer.gate if not offer.gate.is_empty() else "", offer.gate_open)
		var parent_text := ""
		if not item.parent.is_empty() and (not offer.active or not offer.has_parent):
			parent_text = "前置「%s」" % Growth.items()[item.parent].name
		set_requirement(prerequisite, parent_text, offer.has_parent)
		price.text = "%s 金币" % Growth.Economy.format(offer.price)
		if not offer.can_afford:
			price.text += " · 还差 %s" % Growth.Economy.format(offer.price - wallet)
		price.add_theme_color_override("font_color", MET if offer.can_afford else INK_MUTED)
	total.text = unlocked_text(id, offer.rank)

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
