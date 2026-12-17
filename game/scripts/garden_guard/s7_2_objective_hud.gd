extends Control

const MechanicsUI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const PAPER := Color("fcf2db")
const INK := Color("4c3629")
const MUTED := Color("765c48")
const DANGER := Color("9d4234")
const GREEN := Color("4a7750")

var model: RefCounted
var font: Font
var paper := Kit.paper(PAPER, Color("aa8866"), 10, 1, 3)
var signature: Array = []
var title := ""
var status := ""
var detail := ""
var warning := ""
var badge := ""
var current := 0
var maximum := 1
var tone := GREEN
var urgent := false

func setup(owner_model: RefCounted, ui_font: Font) -> void:
	model = owner_model
	font = ui_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	refresh()

func refresh() -> void:
	var battle: Dictionary = model.state.battle
	var config: Dictionary = battle.get("mechanics", {})
	var goal: Dictionary = battle.get("goal", {})
	visible = goal.get("kind", "") == "escort"
	if not visible:
		return
	name = "EscortObjectiveHUD"
	var large: bool = model.state.settings.large_text
	var pad := 8 if large else 0
	var cart: Dictionary = goal.cart
	title = "保护运菜车"
	current = cart.hp
	maximum = cart.get("max_hp", 6)
	var safe: bool = cart.arrived and current > 0
	badge = "已送达" if safe else "耐久 %d / %d" % [current, maximum]
	status = MechanicsUI.escort_status(battle)
	detail = MechanicsUI.escort_destination(battle) if config.has("escort") else "目标 · 保护运菜车直至清场"
	if safe and not config.has("escort"):
		detail = "目标 · 清理剩余来客" if battle.phase == "battle" else "已抵达 · 仓库"
	var ambush: Dictionary = {} if safe else MechanicsUI.escort_ambushes(model, battle)
	urgent = ambush.get("urgent", false)
	warning = str(ambush.get("text", ""))
	if not safe and current > 0 and current * 3 <= maximum:
		warning = "耐久危急" if warning.is_empty() else "耐久危急 · " + warning
	tone = GREEN
	if not safe and current * 2 <= maximum:
		tone = DANGER if current * 3 <= maximum else Color("985719")
	var next := [title, status, detail, warning, badge, current, maximum, tone, urgent, large]
	if signature == next:
		return
	signature = next
	size = Vector2(314 + pad * 3, 83 + pad)
	accessibility_name = "%s，%s，%s，耐久 %d/%d" % [title, status, detail, current, maximum]
	if not warning.is_empty():
		accessibility_name += "，" + warning
	queue_redraw()

func _draw() -> void:
	if font == null or not visible:
		return
	var large: bool = model.state.settings.large_text
	var text_size := 14 if large else 12
	draw_style_box(paper, Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(10, 10, 4, 14), tone)
	draw_string(font, Vector2(20, 23), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18 if large else 16, INK)
	draw_string(font, Vector2(150, 22), badge, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 163, text_size, tone)
	var bar := Rect2(12, 30, size.x - 24, 8)
	draw_rect(bar, Color("d2b994"))
	var fill := bar.grow(-1)
	fill.size.x *= clampf(float(current) / float(maximum), 0.0, 1.0)
	if fill.size.x > 0.0:
		draw_rect(fill, tone)
	draw_string(font, Vector2(12, 56), status, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, tone)
	draw_string(font, Vector2(12, 73 if not large else 76), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, INK)
	draw_string(font, Vector2(158, 56), warning, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 170, text_size, DANGER if urgent or current * 3 <= maximum else MUTED)
