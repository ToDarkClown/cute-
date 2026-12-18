extends VBoxContainer

# The original vine treatment was adapted from Skill Tree Kit.
# https://github.com/BennyTheHeal/godot-skill-tree-kit/blob/ad47763d73f6c4f0e71caa2c6bd40c5e33a8c3a2/addons/skill_tree_kit/ui/tree_view.gd
# MIT license in SKILL-TREE-KIT-LICENSE.txt.
const Kit := preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Growth := preload("res://scripts/garden_guard/s7_growth.gd")
const Tip := preload("res://scripts/garden_guard/s5_talent_tip.gd")
const MAP_SIZE := Vector2(1910, 1070)
const MAP_FILL := Color("f1ebd6")
const INACTIVE_FILL := Color("e0dfc8")
const ACTIVE_FILL := Color("fffaf0")
const INACTIVE_EDGE := Color("9c906d")
const READY_EDGE := Color("c48a24")
const ACTIVE_EDGE := Color("337244")
const MAXED_EDGE := Color("a96519")
const FOCUS_EDGE := Color("615248")
const CAPTION_INK := Color("574633")
const DRAG_THRESHOLD := 5.0

const POSITIONS := {
	"roots": Vector2(1000, 630),
	"watch": Vector2(720, 590), "reach": Vector2(1016, 383), "commands": Vector2(1290, 650),
	"paper": Vector2(554, 418), "paper_reach": Vector2(418, 320), "paper_guard": Vector2(299, 237),
	"paper_damage": Vector2(171, 195), "paper_health": Vector2(73, 104), "claude_body": Vector2(463, 181),
	"spec_claude": Vector2(191, 333),
	"orbit": Vector2(515, 602), "tide_reach": Vector2(377, 571), "tide_damage": Vector2(249, 520),
	"tide_health": Vector2(114, 447), "tide_speed": Vector2(74, 586), "spec_deepseek": Vector2(231, 674),
	"bark": Vector2(776, 409), "spec_bigmouth": Vector2(687, 288),
	"herbs": Vector2(882, 766), "healer_body": Vector2(1008, 883), "spec_healer": Vector2(860, 932),
	"fog_body": Vector2(595, 753), "fog_stable": Vector2(462, 820), "spec_fog": Vector2(318, 859),
	"chime": Vector2(746, 794), "chime_stable": Vector2(626, 903), "spec_bell": Vector2(741, 989),
	"spore": Vector2(927, 253), "spec_mushroom": Vector2(823, 142),
	"sentinel": Vector2(1083, 237), "spec_longneck": Vector2(1118, 104),
	"strike": Vector2(1171, 330), "nurture": Vector2(1331, 235), "pantry": Vector2(1322, 112),
	"harvest_yield": Vector2(1450, 70), "front_guard": Vector2(1580, 91), "harvest_shield": Vector2(1701, 164),
	"care": Vector2(1475, 266),
	"bomb": Vector2(1421, 525), "bomb_force": Vector2(1550, 417), "bomb_reach": Vector2(1690, 364),
	"bomb_finish": Vector2(1810, 263), "hedge": Vector2(1408, 786), "signal": Vector2(1501, 894),
	"whistle_force": Vector2(1635, 959), "whistle_duration": Vector2(1780, 927),
	"aid": Vector2(1261, 850), "pod": Vector2(1740, 590), "trap": Vector2(1661, 759),
}
const SPECIALTY_ANCHORS := {
	"spec_bigmouth": "bark", "spec_healer": "herbs", "spec_fog": "fog_stable", "spec_mushroom": "spore",
	"spec_longneck": "sentinel", "spec_bell": "chime_stable", "spec_deepseek": "tide_damage", "spec_claude": "paper_guard",
}
const GROUP_LABELS := {
	"守卫强化": Vector2(608, 353), "战前补给": Vector2(1372, 351),
	"主动技能": Vector2(1267, 555), "路线设施": Vector2(1710, 688),
}
const SUPPLY := ["nurture", "pantry", "harvest_yield", "care", "harvest_shield"]
const TOOLS := ["commands", "bomb", "bomb_force", "bomb_reach", "bomb_finish", "hedge", "signal",
	"whistle_force", "whistle_duration", "aid"]

class Branches extends Control:
	var model: RefCounted
	var inspected := ""
	var links := {}
	var associations := {}

	func _draw() -> void:
		for id in links:
			var parent: String = Growth.items()[id].parent
			var active := Growth.rank(model.state.profile, id) > 0 and Growth.rank(model.state.profile, parent) > 0
			var emphasized: bool = id == inspected
			var ink := ACTIVE_EDGE if active else FOCUS_EDGE if emphasized else Color("ada88a")
			var points: PackedVector2Array = links[id]
			draw_polyline(points, ink, 6.0 if active or emphasized else 4.5, true)
			draw_polyline(points, MAP_FILL, 1.5, true)
			for index in [8, 17]:
				var direction := points[index].direction_to(points[index + 1])
				var tip := -direction * 15.0 + direction.orthogonal() * (11.0 if index == 8 else -11.0)
				var at: Vector2 = points[index]
				draw_colored_polygon(PackedVector2Array([at, at + tip, at + tip * 0.77 + direction * 7.0]), ink)
		for id in associations:
			var emphasized: bool = id == inspected or SPECIALTY_ANCHORS[id] == inspected
			var points: PackedVector2Array = associations[id]
			var ink := ACTIVE_EDGE if emphasized else Color("a8a487")
			for index in range(0, points.size() - 2, 4):
				draw_polyline(points.slice(index, index + 3), ink, 4.0 if emphasized else 3.0, true)

static func link_points(from: Vector2, to: Vector2) -> PackedVector2Array:
	var delta := to - from
	var bend := minf(38.0, delta.length() * 0.16) * (1.0 if delta.y < 0.0 else -1.0)
	var middle := from.lerp(to, 0.5) + delta.normalized().orthogonal() * bend
	var points := PackedVector2Array()
	for index in range(25):
		var t := index / 24.0
		points.append(from.lerp(middle, t).lerp(middle.lerp(to, t), t))
	return points

var app: Node
var map: Control
var garden: Branches
var tip: Tip
var balance: Label
var debit: Label
var debit_timer: Timer
var zoom_label: Label
var buttons := {}
var ready_badges := {}
var lock_badges := {}
var captions := {}
var rank_labels := {}
var group_labels: Array[Label] = []
var normal_styles := {}
var inspected := ""
var selected := ""
var hovered := ""
var zoom := 0.0
var press_position := Vector2.ZERO
var original_pan := Vector2.ZERO
var pressed_node := ""
var previous_click := ""
var pressing := false
var dragging := false
var double_press := false
var tip_layout_queued := false
var first_inspection := ""
var overview := true
var read_only := false

func setup(controller: Node, initial: String = "", preview_only := false) -> void:
	app = controller
	read_only = preview_only
	name = "TalentTree"
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 7)
	map = Control.new()
	map.name = "TalentBranches"
	map.custom_minimum_size.y = 330 if app.small_mode() else 360
	map.size_flags_vertical = SIZE_EXPAND_FILL
	map.clip_contents = true
	map.mouse_force_pass_scroll_events = false
	add_child(map)
	map.gui_input.connect(map_input)
	map.mouse_exited.connect(set_hovered.bind(""))
	map.resized.connect(map_resized)
	var background := Panel.new()
	background.mouse_filter = MOUSE_FILTER_IGNORE
	background.add_theme_stylebox_override("panel", Kit.paper(MAP_FILL, Color("c6ae87"), 15, 2))
	map.add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	garden = Branches.new()
	garden.model = app.model
	garden.mouse_filter = MOUSE_FILTER_IGNORE
	map.add_child(garden)
	garden.size = MAP_SIZE
	build_map()

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 6)
	add_child(controls)
	var full: Button = app.s4_menu.menu_button(controls, "全图", reset_view)
	var minus: Button = app.s4_menu.menu_button(controls, "−", zoom_center.bind(1.0 / 1.18))
	var plus: Button = app.s4_menu.menu_button(controls, "+", zoom_center.bind(1.18))
	for control in [full, minus, plus]:
		control.autowrap_mode = TextServer.AUTOWRAP_OFF
		control.size_flags_horizontal = SIZE_SHRINK_BEGIN
		control.size_flags_vertical = SIZE_SHRINK_CENTER
		control.custom_minimum_size = Vector2(68 if control == full else 36, 34)
		control.alignment = HORIZONTAL_ALIGNMENT_CENTER
		var pad_x := 10.0 if control == full else 6.0
		for state in ["normal", "hover", "pressed", "disabled"]:
			var skin := Kit.Journal.style("btn_secondary_" + state)
			if skin != null:
				var copy := skin.duplicate() as StyleBoxTexture
				copy.content_margin_left = pad_x
				copy.content_margin_right = pad_x
				copy.content_margin_top = 4.0
				copy.content_margin_bottom = 5.0
				control.add_theme_stylebox_override(state, copy)
		if control.has_theme_stylebox_override("pressed"):
			control.add_theme_stylebox_override("hover_pressed", control.get_theme_stylebox("pressed"))
	minus.accessibility_name = "缩小地图"
	plus.accessibility_name = "放大地图"
	zoom_label = app.label(controls, "", Vector2.ZERO, 14)
	zoom_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	zoom_label.size_flags_horizontal = SIZE_EXPAND_FILL
	# 留在工具行，不在树上飘字。连续购买只显示最近一次实际扣款。
	debit = app.label(controls, "", Vector2.ZERO, 14)
	debit.name = "TalentDebit"
	debit.size_flags_vertical = SIZE_SHRINK_CENTER
	debit.add_theme_color_override("font_color", Kit.CLAY_DARK)
	debit.add_theme_stylebox_override("normal", Kit.pill(Color("ffeddb"), Color("e7c6a7")))
	debit.hide()
	debit_timer = Timer.new()
	debit_timer.one_shot = true
	debit_timer.timeout.connect(debit.hide)
	add_child(debit_timer)
	var purse := PanelContainer.new()
	purse.size_flags_vertical = SIZE_SHRINK_CENTER
	var purse_skin := Kit.Journal.style("res_slot")
	if purse_skin != null:
		var pcopy := purse_skin.duplicate() as StyleBoxTexture
		pcopy.content_margin_left = 10
		pcopy.content_margin_right = 14
		pcopy.content_margin_top = 3
		pcopy.content_margin_bottom = 3
		purse.add_theme_stylebox_override("panel", pcopy)
	controls.add_child(purse)
	var purse_row := HBoxContainer.new()
	purse_row.add_theme_constant_override("separation", 6)
	purse.add_child(purse_row)
	var coin_tex := Kit.Journal.texture("color/coin")
	if coin_tex != null:
		var coin_icon := TextureRect.new()
		coin_icon.texture = coin_tex
		coin_icon.custom_minimum_size = Vector2(20, 20)
		coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin_icon.size_flags_vertical = SIZE_SHRINK_CENTER
		coin_icon.mouse_filter = MOUSE_FILTER_IGNORE
		purse_row.add_child(coin_icon)
	balance = app.label(purse_row, "", Vector2.ZERO, 15)
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	balance.add_theme_font_override("font", Kit.font(app.ui_theme.default_font, .45))
	balance.add_theme_color_override("font_color", Kit.COIN_INK)
	var guide := "单击查看各级 · 双击或 Shift+回车激活 · 拖动平移 · 滚轮缩放"
	if read_only:
		guide = "仅作预览 · 单击查看各级 · 想升级请从主界面进入天赋树"
	var legend := "实线表示前置，虚线表示专精关联"
	var hint: Label = app.s4_menu.text(self, guide + ("\n" if app.small_mode() else "     ") + legend, 14)
	hint.add_theme_color_override("font_color", CAPTION_INK)
	hint.mouse_filter = MOUSE_FILTER_IGNORE

	tip = Tip.new()
	tip.name = "TalentTip"
	tip.hide()
	map.add_child(tip)
	tip.setup(app)
	tip.minimum_size_changed.connect(queue_tip_layout)
	refresh_nodes()
	fit_map()
	if not initial.is_empty():
		var target := initial
		if not buttons.has(target):
			for key in SPECIALTY_ANCHORS:
				if Growth.items()[key].actor == initial:
					target = key
					break
		focus_node.call_deferred(target)
	elif not read_only and app.has_method("guide_enabled") and app.guide_enabled("growth") and not app.guide_seen("growth"):
		explain_open_talent.call_deferred()

func explain_open_talent() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or not inspected.is_empty() or pressing or app.save_failure or app.store.blocked: return
	for id in buttons:
		var offer: Dictionary = app.model.growth_offer(id)
		if offer.maxed or not offer.gate_open or not offer.has_parent: continue
		if first_inspection.is_empty(): first_inspection=id
		if offer.can_afford:
			first_inspection=id
			break
	if first_inspection.is_empty(): return
	# Reuse the talent's own cost, effects and prerequisites. Never click,
	# select, move the keyboard focus, purchase or acknowledge growth notices.
	update_selection()

func build_map() -> void:
	var items := Growth.items()
	for id in POSITIONS:
		var item: Dictionary = items[id]
		var center: Vector2 = POSITIONS[id]
		if not item.parent.is_empty():
			garden.links[id] = link_points(POSITIONS[item.parent], center)
		if id in SPECIALTY_ANCHORS:
			garden.associations[id] = link_points(POSITIONS[SPECIALTY_ANCHORS[id]], center)

		var button := Button.new()
		button.name = "Talent_" + id
		button.mouse_filter = MOUSE_FILTER_IGNORE
		button.icon = app.art.portrait(item.actor) if item.has("actor") else app.art.texture(item.icon)
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width", 38)
		garden.add_child(button)
		button.size = Vector2(62, 58) if id == "roots" else Vector2(52, 52)
		button.position = center - button.size * 0.5
		button.pressed.connect(focus_node.bind(id))
		button.focus_entered.connect(focus_node.bind(id))
		button.gui_input.connect(node_key_input.bind(id))
		buttons[id] = button

		var sparkle := TextureRect.new()
		sparkle.name = "ReadySparkle"
		sparkle.texture = Kit.Journal.texture("sparkle_s")
		sparkle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sparkle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sparkle.position = Vector2(button.size.x - 14.0, -5.0)
		sparkle.size = Vector2(18, 18)
		sparkle.mouse_filter = MOUSE_FILTER_IGNORE
		sparkle.visible = false
		button.add_child(sparkle)
		ready_badges[id] = sparkle

		var lock_badge := TextureRect.new()
		lock_badge.name = "LockCue"
		lock_badge.texture = Kit.Journal.texture("mono/lock")
		lock_badge.modulate = Color("6b5a46", 0.85)
		lock_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock_badge.position = Vector2(button.size.x - 15.0, button.size.y - 15.0)
		lock_badge.size = Vector2(14, 14)
		lock_badge.mouse_filter = MOUSE_FILTER_IGNORE
		lock_badge.visible = false
		button.add_child(lock_badge)
		lock_badges[id] = lock_badge

		captions[id] = map_label(item.name, center + Vector2(0, button.size.y * 0.5 + 3.0), 16, 118)
		rank_labels[id] = map_label("", center + Vector2(0, button.size.y * 0.5 + 26.0), 13, 120)
	for title in GROUP_LABELS:
		group_labels.append(map_label(title, GROUP_LABELS[title], 22, 168))

func map_label(value: String, center: Vector2, size_px: int, width: float) -> Label:
	var label: Label = app.label(garden, value, center - Vector2(width * 0.5, 0), size_px)
	label.size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", CAPTION_INK)
	label.add_theme_color_override("font_outline_color", MAP_FILL)
	label.add_theme_constant_override("outline_size", 5)
	return label

func category(id: String) -> String:
	if id in SPECIALTY_ANCHORS:
		var item: Dictionary = Growth.items()[id]
		var actor: Dictionary = app.model.lookup(app.model.data.guardians, item.actor)
		return "伙伴专精 · " + actor.get("name", item.actor)
	if id in ["orbit", "paper"]:
		return "伙伴解锁"
	if id in SUPPLY:
		return "战前补给"
	if id in TOOLS:
		return "主动技能"
	if id in ["trap", "pod"]:
		return "路线设施"
	return "守卫强化"

func refresh_nodes() -> void:
	var related := peer_of(inspected)
	for id in buttons:
		var offer: Dictionary = app.model.growth_offer(id)
		var button: Button = buttons[id]
		var fill := ACTIVE_FILL if offer.active else INACTIVE_FILL
		var ready_unopened: bool = not offer.active and offer.ready
		var locked_node: bool = not offer.active and (not offer.gate_open or not offer.has_parent)
		var edge := MAXED_EDGE if offer.maxed else ACTIVE_EDGE if offer.active else READY_EDGE if ready_unopened else INACTIVE_EDGE
		var radius := 26 if id in SPECIALTY_ANCHORS else 18
		var normal := Kit.paper(fill, edge, radius, 3 if ready_unopened else 2)
		normal.set_content_margin_all(0)
		if ready_unopened:
			normal.shadow_color = Color("d8a035", 0.55)
			normal.shadow_size = 4
			normal.shadow_offset = Vector2(0, 1)
		normal_styles[id] = normal
		var icon_tint := Color.WHITE if (offer.active or offer.ready) else Color(0.80, 0.78, 0.72, 0.68) if locked_node else Color(0.92, 0.90, 0.86, 0.88)
		for icon_slot in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			button.add_theme_color_override(icon_slot, icon_tint)
		if ready_badges.has(id):
			ready_badges[id].visible = offer.ready and not offer.maxed and not read_only
		if lock_badges.has(id):
			lock_badges[id].visible = locked_node
		var focus := Kit.paper(Color.TRANSPARENT, FOCUS_EDGE, radius + 4, 2)
		focus.set_expand_margin_all(4)
		button.add_theme_stylebox_override("focus", focus)
		button.set_meta("growth_active", offer.active)
		var unit := "星" if id in SPECIALTY_ANCHORS else "级"
		var status := "满级" if offer.maxed else "可激活" if offer.ready else "已激活" if offer.active else "锁定"
		if read_only:
			status = "预览，" + status
		var level := "%d/%d" % [offer.rank, offer.maximum]
		rank_labels[id].text = level
		button.accessibility_name = "%s，%s %s，%s" % [Growth.items()[id].name, level, unit, status]
		update_node_style(id, related)
	balance.text = "金币 %s" % app.model.Economy.format(app.model.state.profile.coins)
	garden.queue_redraw()
	update_selection()

func peer_of(id: String) -> String:
	var peer: Variant = SPECIALTY_ANCHORS.get(id, SPECIALTY_ANCHORS.find_key(id))
	return "" if peer == null else peer

func update_node_style(id: String, related: String) -> void:
	var button: Button = buttons[id]
	var style: StyleBoxFlat = normal_styles[id]
	if id == inspected or id == related:
		style = style.duplicate()
		style.shadow_color = FOCUS_EDGE if id == inspected else ACTIVE_EDGE
		style.shadow_size = 4 if id == inspected else 2
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, style)
	button.set_meta("growth_selected", id == inspected)

func update_selection() -> void:
	var id := "" if dragging else (hovered if not hovered.is_empty() else selected)
	if not first_inspection.is_empty():
		if not id.is_empty() or dragging or pressing:
			first_inspection = ""
			if not id.is_empty(): app.guide_mark("growth")
		else: id = first_inspection
	if id != inspected:
		var previous := inspected
		inspected = id
		garden.inspected = id
		var related := peer_of(id)
		for key in [previous, peer_of(previous), id, related]:
			if not key.is_empty():
				update_node_style(key, related)
		garden.queue_redraw()
	if id.is_empty():
		tip.hide()
		return
	var offer: Dictionary = app.model.growth_offer(id)
	tip.show_talent(id, category(id) + " · " + Growth.items()[id].name, offer, app.model.state.profile.coins, selected == id)
	if not first_inspection.is_empty():
		tip.ladder_caption.visible=true
		tip.ladder_caption.text="已开放，单击看看详情，不会扣金币。" if offer.can_afford else "金币不够？先去小院收菜，或去游乐园玩一局。"
	queue_tip_layout()

func set_hovered(id: String) -> void:
	if hovered == id:
		return
	hovered = id
	map.mouse_default_cursor_shape = CURSOR_ARROW if id.is_empty() else CURSOR_POINTING_HAND
	update_selection()

func focus_node(id: String) -> void:
	if not id in buttons:
		return
	overview = false
	var center: Vector2 = POSITIONS[id]
	var related := peer_of(id)
	if not related.is_empty():
		center = center.lerp(POSITIONS[related], 0.42)
	var factor := maxf(zoom, 0.82)
	set_view(factor, map.size * 0.5 - center * factor)
	selected = id
	hovered = ""
	update_selection()

func fit_factor() -> float:
	return maxf(0.1, minf((map.size.x - 24) / MAP_SIZE.x, (map.size.y - 20) / MAP_SIZE.y))

func map_resized() -> void:
	if not is_instance_valid(zoom_label):
		return
	if overview:
		fit_map()
	else:
		queue_tip_layout()

func fit_map() -> void:
	var factor := fit_factor()
	set_view(factor, (map.size - MAP_SIZE * factor) * 0.5)

func reset_view() -> void:
	overview = true
	hovered = ""
	selected = ""
	previous_click = ""
	fit_map()
	update_selection()

func set_view(factor: float, pan: Vector2) -> void:
	if zoom != factor:
		zoom = factor
		garden.scale = Vector2.ONE * zoom
		var text_step := 2 if app.model.state.settings.large_text else 0
		for id in captions:
			captions[id].add_theme_font_size_override("font_size", maxi(16, ceili(10.5 / zoom)) + text_step)
			captions[id].visible = zoom >= 0.34
			rank_labels[id].visible = zoom >= 0.61
		for label in group_labels:
			label.add_theme_font_size_override("font_size", maxi(21, ceili(11.5 / zoom)) + text_step)
		zoom_label.text = "%d%%" % roundi(zoom * 100)
	var margin := Vector2(80, 65)
	garden.position = pan.clamp(margin - MAP_SIZE * zoom, map.size - margin)
	queue_tip_layout()

func zoom_center(factor: float) -> void:
	zoom_at(factor, map.size * 0.5)

func zoom_at(factor: float, at: Vector2) -> void:
	var next := clampf(zoom * factor, fit_factor() * 0.85, 1.65)
	overview = false
	previous_click = ""
	set_view(next, at - (at - garden.position) * (next / zoom))

func node_at(point: Vector2) -> String:
	if not Rect2(Vector2.ZERO, map.size).has_point(point):
		return ""
	var in_world := (point - garden.position) / zoom
	var closest := INF
	var hit := ""
	for id in buttons:
		var button: Button = buttons[id]
		var caption: Label = captions[id]
		var hits_tile := button.get_rect().grow(4.0).has_point(in_world)
		var hits_caption := caption.visible and caption.get_rect().has_point(in_world)
		if hits_tile or hits_caption:
			var distance := in_world.distance_squared_to(POSITIONS[id])
			if distance < closest:
				hit = id
				closest = distance
	return hit

func map_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if pressing and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			cancel_press()
		if pressing and (dragging or press_position.distance_to(event.position) >= DRAG_THRESHOLD):
			if not dragging:
				dragging = true
				overview = false
				previous_click = ""
				hovered = ""
				map.mouse_default_cursor_shape = CURSOR_DRAG
				update_selection()
			set_view(zoom, original_pan + event.position - press_position)
			map.accept_event()
		elif not pressing:
			set_hovered(node_at(event.position))
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			zoom_at(1.14 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.14, event.position)
			set_hovered(node_at(event.position))
			map.accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			handle_left_button(event)
			map.accept_event()

func cancel_press() -> void:
	pressing = false
	dragging = false
	previous_click = ""
	map.mouse_default_cursor_shape = CURSOR_ARROW
	update_selection()

func handle_left_button(event: InputEventMouseButton) -> void:
	var id := node_at(event.position)
	if event.pressed:
		pressing = true
		dragging = false
		pressed_node = id
		press_position = event.position
		original_pan = garden.position
		double_press = event.double_click and not id.is_empty() and id == previous_click
		return
	if not pressing:
		return
	var stationary := not dragging and event.position.distance_to(press_position) < DRAG_THRESHOLD
	pressing = false
	dragging = false
	hovered = ""
	map.mouse_default_cursor_shape = CURSOR_POINTING_HAND if not id.is_empty() else CURSOR_ARROW
	if stationary and id == pressed_node:
		selected = id
		if double_press and not read_only:
			previous_click = ""
			purchase(id)
			return
		previous_click = id
	else:
		previous_click = ""
	update_selection()

func node_key_input(event: InputEvent, id: String) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.shift_pressed and event.keycode == KEY_ENTER:
		focus_node(id)
		purchase(id)
		buttons[id].accept_event()

func purchase(id: String) -> void:
	if read_only:
		return
	var offer: Dictionary = app.model.growth_offer(id)
	if not offer.ready:
		update_selection()
		return
	var before: int = app.model.state.profile.coins
	if not app.model.buy_growth(id, offer.rank + 1):
		app.notify(app.model.last_error)
		update_selection()
		return
	app.main_view.rebuild()
	app.commit()
	refresh_nodes()
	var spent: int = before - app.model.state.profile.coins
	if spent > 0:
		debit.text = "−%s 金币" % app.model.Economy.format(spent)
		debit.show()
		debit_timer.start(2.0)

func queue_tip_layout() -> void:
	if not tip_layout_queued and is_instance_valid(tip):
		tip_layout_queued = true
		layout_tip.call_deferred()

func layout_tip() -> void:
	tip_layout_queued = false
	if inspected.is_empty():
		tip.hide()
		return
	var anchor: Vector2 = garden.position + Vector2(POSITIONS[inspected]) * zoom
	var bounds := Rect2(Vector2.ZERO, map.size).grow(-8)
	if not bounds.has_point(anchor):
		tip.hide()
		return
	var width := 504.0 if tip.large else 460.0
	if not tip.ladder.visible and not tip.large:
		width = 388.0
	# Even at maximum zoom, leave the selected tile unobstructed on the main map.
	var room := maxf(anchor.x - bounds.position.x, bounds.end.x - anchor.x) - 33.0 * zoom - 11.0
	width = minf(width, bounds.size.x)
	if room >= 380.0:
		width = minf(width, floorf(room))
	var box_size := Vector2(width, 0)
	if tip.custom_minimum_size.x != width:
		tip.custom_minimum_size.x = width
	tip.size = box_size
	var right := anchor.x + 33.0 * zoom + 10.0
	var left := anchor.x - 33.0 * zoom - 10.0 - tip.size.x
	var y := clampf(anchor.y - 38.0, bounds.position.y, maxf(bounds.position.y, bounds.end.y - tip.size.y))
	if right + tip.size.x <= bounds.end.x:
		tip.position = Vector2(right, y)
	elif left >= bounds.position.x:
		tip.position = Vector2(left, y)
	else:
		var above := anchor.y - 35.0 * zoom - tip.size.y - 9.0
		var below := anchor.y + 55.0 * zoom + 10.0
		tip.position = Vector2(clampf(anchor.x - tip.size.x * 0.5, bounds.position.x, bounds.end.x - tip.size.x),
			clampf(above if above >= bounds.position.y else below, bounds.position.y, maxf(bounds.position.y, bounds.end.y - tip.size.y)))
	tip.show()
