extends HBoxContainer

# The Bézier links and selection/details interaction are adapted from Skill Tree Kit.
# https://github.com/BennyTheHeal/godot-skill-tree-kit/blob/ad47763d73f6c4f0e71caa2c6bd40c5e33a8c3a2/addons/skill_tree_kit/ui/tree_view.gd
# MIT license in SKILL-TREE-KIT-LICENSE.txt.
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Progress=preload("res://scripts/garden_guard/s5_progress.gd")
const Growth=preload("res://scripts/garden_guard/s7_growth.gd")
const PAPER=Color("fcf4df")
const GREEN=Color("4b694c")
const BRANCHES := {
	"watch": {"name":"守卫伙伴", "shoot":Color("95aa73"), "bark":Color("57734f")},
	"reach": {"name":"阵地强化", "shoot":Color("beaa73"), "bark":Color("856638")},
	"commands": {"name":"战斗工具", "shoot":Color("90afa4"), "bark":Color("486f63")},
}

class Branches extends Control:
	var model: RefCounted
	var family := {}
	var positions := {}

	func _draw() -> void:
		for id in positions:
			var node: Dictionary=Growth.items()[id]
			if node.parent.is_empty():continue
			var center: Vector2 = positions[id]
			var parent_visible := positions.has(node.parent)
			var upward: bool = parent_visible and positions[node.parent].y > center.y
			var from: Vector2 = positions.get(node.parent, center - Vector2(0, 62)) + Vector2(0, -27 if upward else 27)
			var to := center + Vector2(0, 27 if upward else -27)
			var points := link_points(from,to)
			var open: bool=Growth.rank(model.state.profile, node.parent) > 0
			var active: bool=open and Growth.rank(model.state.profile, id) > 0
			var palette: Dictionary=BRANCHES[family[id]]
			var shoot: Color=palette.shoot
			var bark: Color=palette.bark
			draw_polyline(points,Color("8eb669") if active else shoot.lerp(Color("cdc9ad"),.67),8.0 if active else 5.0,true)
			draw_polyline(points,GREEN if active else bark.lerp(Color("b0ab8b"),.56),2.0,true)
			for index in [8,16]:
				var at := points[index]
				var flank := Vector2(12 if index==8 else -12, -12)
				draw_colored_polygon(PackedVector2Array([at,at+flank*.78+Vector2(0,5),at+flank,at+flank*.3+Vector2(3,-5)]),shoot if open else shoot.lerp(Color("c9c9a4"),.6))

	func link_points(from: Vector2, to: Vector2) -> PackedVector2Array:
		var bend := maxf(absf(to.y - from.y) * 0.5, 24.0)
		if to.y > from.y:
			bend = -bend
		var c1 := from - Vector2(0, bend)
		var c2 := to + Vector2(0, bend)
		var points := PackedVector2Array()
		for i in range(25):
			var t := i / 24.0
			var u := 1.0 - t
			points.append(from * u * u * u + c1 * 3.0 * u * u * t + c2 * 3.0 * u * t * t + to * t * t * t)
		return points

var app: Node
var garden: Branches
var balance: Label
var detail_title: Label
var detail_effect: Label
var detail_status: Label
var buy: Button
var buttons := {}
var captions := {}
var selected := "roots"
var scroll: ScrollContainer
var page_index := 0
var tab_buttons: Array[Button] = []

func setup(controller: Node, initial: String) -> void:
	app=controller
	selected=initial
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation",16)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 700
	add_child(left)
	var tabs := HBoxContainer.new()
	left.add_child(tabs)
	for index in 2:
		var tab: Button = app.s4_menu.menu_button(tabs, ["基础天赋", "扩展天赋"][index], show_branch.bind(index))
		tab.toggle_mode = true
		tab_buttons.append(tab)
	scroll = ScrollContainer.new()
	scroll.name="TalentBranches"
	scroll.custom_minimum_size=Vector2(700,340)
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	left.add_child(scroll)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",surface(PAPER,Color("c8ad85"),18,16))
	add_child(panel)
	var detail_layout := VBoxContainer.new()
	detail_layout.add_theme_constant_override("separation", 8)
	panel.add_child(detail_layout)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	detail_layout.add_child(detail_scroll)
	var detail := VBoxContainer.new()
	detail.add_theme_constant_override("separation",8)
	detail.size_flags_horizontal = SIZE_EXPAND_FILL
	detail_scroll.add_child(detail)
	balance=app.s4_menu.text(detail,"",24)
	balance.add_theme_color_override("font_color", Kit.COIN_INK)
	detail.add_child(HSeparator.new())
	detail_title=app.s4_menu.text(detail,"",24)
	detail_effect=app.s4_menu.text(detail,"",17)
	detail_status=app.s4_menu.text(detail_layout,"",15)
	buy=app.s4_menu.choice(detail_layout,"",purchase)
	buy.name="BuyTalent"
	app.s4_menu.text(detail_layout,"战斗加成从下次出征生效。",14)
	show_branch(0, initial)

func show_branch(index: int, initial: String = "") -> void:
	page_index = index
	for tab in tab_buttons.size():
		tab_buttons[tab].set_pressed_no_signal(tab == page_index)
	if is_instance_valid(garden):
		scroll.remove_child(garden)
		garden.queue_free()
	buttons.clear()
	captions.clear()
	garden = Branches.new()
	garden.model = app.model
	garden.custom_minimum_size = Vector2(680, 842)
	garden.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(garden)
	var backdrop := Panel.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.show_behind_parent = true
	backdrop.add_theme_stylebox_override("panel", surface(Color("e9edd0"), Color("a7aa82"), 22))
	garden.add_child(backdrop)
	if index == 0:
		for id in Progress.NODES:
			garden.positions[id] = Progress.NODES[id].at
	else:
		var columns := [0, 0, 0]
		for id in Growth.items():
			var item: Dictionary = Growth.items()[id]
			if item.kind != "talents" or item.legacy:
				continue
			var family := branch_of(id)
			var column := maxi(0, BRANCHES.keys().find(family))
			garden.positions[id] = Vector2(115 + 225 * column, 56 + 100 * columns[column])
			columns[column] += 1
		garden.custom_minimum_size.y = 100 * columns.max() + 54
	backdrop.size = garden.custom_minimum_size
	for id in garden.positions:
		var node: Dictionary = Growth.items()[id]
		var branch := branch_of(id)
		if branch in BRANCHES:
			garden.family[id] = branch
		var button := Button.new()
		button.name = "Talent_" + id
		button.position = garden.positions[id] - Vector2(29, 28)
		button.size = Vector2(58,56)
		button.icon = app.art.portrait(node.actor) if node.has("actor") else app.art.texture(node.icon)
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width", 38)
		garden.add_child(button)
		buttons[id] = button
		var caption: Label = app.label(garden, node.name, button.position + Vector2(-31, 55), 13)
		caption.size.x = 120
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		captions[id] = caption
		button.pressed.connect(select.bind(id))
		button.focus_entered.connect(select.bind(id))
	var start: String = initial if buttons.has(initial) else garden.positions.keys()[0]
	select(start)
	# The inner scroll range depends on the outer modal's deferred layout.
	await get_tree().process_frame
	await get_tree().process_frame
	if page_index != index or selected != start:return
	if selected=="roots":
		scroll.scroll_vertical=ceili(scroll.get_v_scroll_bar().max_value)
	else:
		scroll.ensure_control_visible(buttons[selected])

func branch_of(id: String) -> String:
	while not id in BRANCHES and not Growth.items()[id].parent.is_empty():
		id = Growth.items()[id].parent
	return id

func surface(fill: Color, outline: Color, radius: int, padding: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=outline
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	return style

func select(id: String) -> void:
	selected = id
	var node: Dictionary = Growth.items()[id]
	var profile: Dictionary = app.model.state.profile
	var offer := Growth.offer(profile, id)
	for key in buttons:
		var button: Button = buttons[key]
		var state := Growth.offer(profile, key)
		var caption: Label = captions[key]
		var background := Color("d9e6b8") if state.active else PAPER if state.ready else Color("e0dfc8")
		var edge := Color("967026") if state.maxed else GREEN if state.active else Color("9c906d")
		var normal := surface(background, edge, 20)
		var hover := surface(background.lightened(.07), edge, 20)
		var selected_frame := surface(Color.TRANSPARENT, Color("615248"), 23)
		selected_frame.set_expand_margin_all(4)
		if key == id:
			normal = outline_selection(normal, selected_frame)
			hover = outline_selection(hover, selected_frame)
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", hover)
		button.add_theme_stylebox_override("focus", selected_frame)
		button.set_meta("growth_active", state.active)
		button.set_meta("growth_selected", key == id)
		var status := "满级" if state.maxed else "可升级" if state.ready and state.active else "可解锁" if state.ready else "锁定" if not state.active else "已激活"
		caption.text = "%s\n%d/%d · %s" % [Growth.items()[key].name, state.rank, state.maximum, status]
		button.tooltip_text = caption.text + ("\n" + state.reason if not state.reason.is_empty() else "")
		button.accessibility_name = caption.text
	var total: int = Growth.items().values().filter(func(item): return item.kind == "talents").size()
	balance.text = "金币 %s\n已激活 %d / %d" % [app.model.Economy.format(profile.coins), profile.tree.size(), total]
	detail_title.text = "%s · %s" % [BRANCHES[garden.family[id]].name, node.name] if garden.family.has(id) else node.name
	var lines: Array[String] = ["等级 %d / %d" % [offer.rank, offer.maximum], "当前效果\n" + Growth.active_text(id, offer.rank)]
	if not node.parent.is_empty():
		lines.append("前置 · " + Growth.items()[node.parent].name)
	if not offer.maxed:
		lines.append("下一级 · %s\n%s" % [Growth.gate_label(offer.gate), offer.next.text])
		for rank_index in range(offer.rank + 2, offer.maximum + 1):
			var level := Growth.level(id, rank_index)
			lines.append("Lv.%d · %s · %s 金币\n%s" % [rank_index, Growth.gate_label(level.gate), app.model.Economy.format(int(level.cost)), level.text])
	detail_effect.text = "\n".join(lines)
	detail_status.text = offer.reason if not offer.ready else "条件已满足"
	buy.text = offer.reason if offer.maxed else "%s · %s 金币" % ["升级" if offer.active else "解锁", app.model.Economy.format(offer.price)]
	buy.add_theme_color_override("font_color", Kit.COIN_INK)
	buy.disabled = not offer.ready
	garden.queue_redraw()

func outline_selection(fill: StyleBoxFlat, frame: StyleBoxFlat) -> StyleBoxFlat:
	fill.shadow_color = frame.border_color
	fill.shadow_size = 4
	return fill

func purchase() -> void:
	if not app.model.buy_tree_talent(selected):
		app.notify(app.model.last_error)
		select(selected)
		return
	app.main_view.rebuild()
	app.commit()
	select(selected)

