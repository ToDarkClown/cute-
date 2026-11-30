extends HBoxContainer

# The Bézier links and selection/details interaction are adapted from Skill Tree Kit.
# https://github.com/BennyTheHeal/godot-skill-tree-kit/blob/ad47763d73f6c4f0e71caa2c6bd40c5e33a8c3a2/addons/skill_tree_kit/ui/tree_view.gd
# MIT license in SKILL-TREE-KIT-LICENSE.txt.
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Progress=preload("res://scripts/garden_guard/s5_progress.gd")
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

	func _draw() -> void:
		for id in Progress.NODES:
			var node: Dictionary=Progress.NODES[id]
			if node.parent.is_empty():continue
			var from: Vector2=Progress.NODES[node.parent].at+Vector2(0,-26)
			var to: Vector2=node.at+Vector2(0,26)
			var points := link_points(from,to)
			var open: bool=node.parent in model.state.profile.tree
			var active: bool=id in model.state.profile.tree
			var palette: Dictionary=BRANCHES[family[id]]
			var shoot: Color=palette.shoot
			var bark: Color=palette.bark
			draw_polyline(points,shoot if open else shoot.lerp(Color("cdc9ad"),.67),8.0 if active else 5.0,true)
			draw_polyline(points,bark if active else bark.lerp(Color("b0ab8b"),.56),2.0,true)
			for index in [8,16]:
				var at := points[index]
				var flank := Vector2(12 if index==8 else -12, -12)
				draw_colored_polygon(PackedVector2Array([at,at+flank*.78+Vector2(0,5),at+flank,at+flank*.3+Vector2(3,-5)]),shoot if open else shoot.lerp(Color("c9c9a4"),.6))

	func link_points(from: Vector2, to: Vector2) -> PackedVector2Array:
		var bend := maxf(absf(to.y - from.y) * 0.5, 24.0)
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
var selected := "roots"

func setup(controller: Node, initial: String) -> void:
	app=controller
	selected=initial
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation",16)
	var scroll := ScrollContainer.new()
	scroll.name="TalentBranches"
	scroll.custom_minimum_size=Vector2(710,390)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	add_child(scroll)
	garden=Branches.new()
	garden.model=app.model
	garden.custom_minimum_size=Vector2(688,814)
	garden.mouse_filter=Control.MOUSE_FILTER_IGNORE
	scroll.add_child(garden)
	var backdrop := Panel.new()
	backdrop.size=garden.custom_minimum_size
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	backdrop.show_behind_parent=true
	backdrop.add_theme_stylebox_override("panel",surface(Color("e9edd0"),Color("a7aa82"),22))
	garden.add_child(backdrop)
	for id in Progress.NODES:
		var node: Dictionary=Progress.NODES[id]
		if not node.parent.is_empty():
			garden.family[id]=garden.family.get(node.parent,id)
		var button := Button.new()
		button.name="Talent_"+id
		button.position=node.at-Vector2(29,28)
		button.size=Vector2(58,56)
		button.icon=app.art.portrait(node.actor) if node.has("actor") else app.art.texture(node.icon)
		button.expand_icon=true
		button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width",38)
		button.tooltip_text=node.name
		garden.add_child(button)
		buttons[id]=button
		var caption: Label=app.label(garden,node.name,button.position+Vector2(-30,56),14)
		caption.size.x=118
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		button.pressed.connect(func():select(id))
		button.focus_entered.connect(func():select(id))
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
	app.s4_menu.text(detail,"向上滚动查看后续天赋。",14)
	app.s4_menu.text(detail,"通关 +12 · 小院收获 +3\n小游戏结算 +2 / +4 / +7",14)
	detail.add_child(HSeparator.new())
	detail_title=app.s4_menu.text(detail,"",24)
	detail_effect=app.s4_menu.text(detail,"",17)
	detail_status=app.s4_menu.text(detail_layout,"",15)
	buy=app.s4_menu.choice(detail_layout,"",purchase)
	buy.name="BuyTalent"
	app.s4_menu.text(detail_layout,"战斗加成从下次出征生效。",14)
	select(selected)
	# The inner scroll range depends on the outer modal's deferred layout.
	await get_tree().process_frame
	await get_tree().process_frame
	if selected!=initial:return
	if selected=="roots":
		scroll.scroll_vertical=ceili(scroll.get_v_scroll_bar().max_value)
	else:
		scroll.ensure_control_visible(buttons[selected])

func surface(fill: Color, outline: Color, radius: int, padding: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=outline
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	return style

func select(id: String) -> void:
	selected=id
	var node: Dictionary=Progress.NODES[id]
	var status: String=app.model.talent_tree_status(id)
	var owned: bool=id in app.model.state.profile.tree
	for key in buttons:
		var button: Button=buttons[key]
		var active: bool=key in app.model.state.profile.tree
		var ready: bool=app.model.talent_tree_status(key).is_empty()
		var background := Color("c6d6a1") if active else PAPER if ready else Color("e0dfc8")
		button.add_theme_stylebox_override("normal",surface(background,GREEN if key==id or active else Color("9c906d"),24))
		button.add_theme_stylebox_override("hover",surface(Color("f5e4af"),GREEN,24))
		button.modulate=Color.WHITE if ready or active or key==id else Color(.82,.83,.76)
	var profile: Dictionary=app.model.state.profile
	balance.text="金币 %s\n已解锁 %d / %d" % [app.model.Economy.format(profile.coins),profile.tree.size(),Progress.NODES.size()]
	detail_title.text="%s · %s" % [BRANCHES[garden.family[id]].name,node.name] if garden.family.has(id) else node.name
	var gate: String = app.model.talent_gate(id)
	var conditions: Array[String] = []
	if not node.parent.is_empty():conditions.append("前置 "+Progress.NODES[node.parent].name)
	if not gate.is_empty():conditions.append("通关 "+gate)
	detail_effect.text = node.effect + ("\n"+" · ".join(conditions) if not conditions.is_empty() else "")
	detail_status.text="已解锁" if owned else status if not status.is_empty() else "条件已满足"
	buy.text="已解锁" if owned else "解锁 · %s 金币" % app.model.Economy.format(app.model.talent_price(id))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		if owned:
			buy.remove_theme_color_override(state)
		else:
			buy.add_theme_color_override(state, Kit.COIN_INK)
	buy.disabled=not status.is_empty()
	garden.queue_redraw()

func purchase() -> void:
	if not app.model.buy_tree_talent(selected):return
	app.main_view.rebuild()
	app.commit()
	select(selected)

