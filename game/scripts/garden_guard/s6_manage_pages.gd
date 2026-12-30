extends RefCounted
const M13Id = preload("res://scripts/garden_guard/m13_identity.gd")
## Page bodies for the garden management centre. Everything is bound to the
## existing model: no page keeps its own copy of coins, stock or progress.

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const PartnerStars := preload("res://scripts/garden_guard/s7_partner_stars.gd")
const Journal = Kit.Journal
const Garden = preload("res://scripts/garden_guard/s5_garden.gd")
const DECOR_POSITIONS := {"A": "左边", "B": "中间", "C": "右边"}
const WISH_REWARDS := {"photo": "照片", "hanging": "挂饰", "theme": "小院配色"}

var center: Node
var app: Node

func _init(controller: Node) -> void:
	center = controller
	app = controller.app

func model() -> RefCounted:
	return app.model

func build(id: String) -> void:
	overview_refs.clear()
	companion_tab_host = null
	companion_tab_buttons.clear()
	companion_tab_map.clear()
	match id:
		"overview": overview()
		"planting": planting()
		"storage": storage()
		"companions": companions()
		"wishes": wishes()
		"shop": shop()
		"codex": codex()
		"settings": settings()

var overview_refs: Dictionary = {}
var companion_tab_host: Container
var companion_tab_buttons: Array = []
var companion_tab_map: Dictionary = {}
var last_visit_note: Dictionary = {}

func refresh_overview() -> void:
	if overview_refs.is_empty():
		return
	var m := model()
	var camp: Dictionary = m.state.camp
	var goals = m.camp_goals
	var plots: Array = goals.production_plots()
	var ready := 0
	if camp.crop and float(camp.remaining) <= 0.0:
		ready += 1
	for plot in plots:
		if not String(plot.crop_id).is_empty() and float(plot.remaining) <= 0.0:
			ready += 1
	if is_instance_valid(overview_refs.get("status")):
		var label: Label = overview_refs.status
		var text := String(camp.auto_status) if camp.auto_care else "可开启播种与浇水托管"
		if label.text != text:
			label.text = text
	if is_instance_valid(overview_refs.get("ready")):
		var label: Label = overview_refs.ready
		var text := "%d 块" % ready
		if label.text != text:
			label.text = text
	if is_instance_valid(overview_refs.get("harvest")):
		var button: Button = overview_refs.harvest
		var text := "去收获 · %d 块成熟" % ready if ready > 0 else "去田地看看"
		if button.text != text:
			button.text = text


func page_grid(parent: Container, columns: int) -> GridContainer:
	return center.grid(parent, columns)

func page_card(parent: Container, title: String, detail: String = "", icon: Texture2D = null,
		tint: Color = Color("fff9eb"), padding: int = 12, journal_id: String = "panel_card") -> VBoxContainer:
	return center.card(parent, title, detail, icon, tint, padding, journal_id)

func page_section(parent: Container, title: String, icon: String = "") -> VBoxContainer:
	return center.section(parent, title, icon)

func page_line(parent: Container, value: String, size: int = 14, ink: Color = Color("6b5038")) -> Label:
	return center.line(parent, value, size, ink)

func page_bar(parent: Container, value: float, maximum: float, fill: Color = Color("8fae6a"), height: float = 9.0) -> ProgressBar:
	return center.bar(parent, value, maximum, fill, height)

func page_action(parent: Container, label: String, handler: Callable, primary: bool = false,
		disabled: bool = false, minimum: float = 0.0) -> Button:
	return center.action(parent, label, handler, primary, disabled, minimum)

func page_small(parent: Container, label: String, handler: Callable, disabled: bool = false) -> Button:
	return center.small_button(parent, label, handler, disabled)

func page_chip(parent: Container, value: String, tint: Color = Color("f2e6ce")) -> Label:
	return center.chip(parent, value, tint)

func page_tab(parent: Container, label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.theme_type_variation = "JournalTab"
	button.toggle_mode = true
	button.custom_minimum_size = Vector2(96, 34)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(button)
	return button

func wish_status_text(goals, wish: Dictionary) -> String:
	var status := String(goals.status())
	var title := String(wish.title)
	if status.begins_with(title):
		status = status.substr(title.length()).strip_edges()
	return status

func decor_name(id: String) -> String:
	for wish in model().rules.wishes:
		if String(wish.reward_alias) == id:
			return String(wish.title)
	return "小院摆件 " + id.trim_prefix("camp_decor_")

# ------------------------------------------------------------------ overview

func overview() -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	var goals = m.camp_goals
	var plots: Array = goals.production_plots()
	var ready := 0
	if camp.crop and float(camp.remaining) <= 0.0:
		ready += 1
	for plot in plots:
		if not String(plot.crop_id).is_empty() and float(plot.remaining) <= 0.0:
			ready += 1
	var count := 1 + plots.size()
	var stats := page_grid(center.content, 3)
	stat_tile(stats, "已解锁田地", "%d / 4" % count, "扩建后新地块直接长在小院里", "fence", "wheat")
	overview_refs["ready"] = stat_tile(stats, "可收获", "%d 块" % ready, "成熟作物在小院闪光提醒" if ready > 0 else "让作物慢慢长大", "sickle", "leaf").value
	overview_refs["status"] = stat_tile(stats, "自动种植", "已开启" if camp.auto_care else "已关闭",
		String(camp.auto_status) if camp.auto_care else "开启后按方案播种、浇水与收获", "sprout", "sky").hint

	var row := page_grid(center.content, 3)
	var harvest_label := "去收获 · %d 块成熟" % ready if ready > 0 else "去田地看看"
	overview_refs["harvest"] = page_action(row, harvest_label, func() -> void: center.open_page("planting"), ready > 0)
	page_action(row, "打开仓库", func() -> void: center.open_page("storage"))
	page_action(row, "布置小院", func() -> void: center.open_page("wishes"))
	companion_overview()
	wish_overview()
	visitor_overview()

func stat_tile(parent: Container, caption: String, value: String, hint: String, icon: String = "sprout", tone: String = "leaf") -> Dictionary:
	var surface := PanelContainer.new()
	surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surface.add_theme_stylebox_override("panel", center.tone_box(tone))
	parent.add_child(surface)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	surface.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	column.add_child(head)
	head.add_child(center.icon_plate("color/" + icon, "tile_" + tone, Vector2(42, 42)))
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 0)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(copy)
	var label := Label.new()
	label.text = caption
	label.theme_type_variation = "Overline"
	copy.add_child(label)
	var big := Label.new()
	big.text = value
	big.theme_type_variation = "BigNumber"
	big.add_theme_font_size_override("font_size", 20 + center.text_step())
	copy.add_child(big)
	var hint_label := page_line(column, hint, 12, Kit.INK_SOFT)
	return {"value": big, "hint": hint_label}

func companion_card(parent: Container, actor: String, current: bool) -> VBoxContainer:
	var m := model()
	var goals = m.camp_goals
	var spec: Dictionary = m.lookup(m.data.guardians, actor)
	var surface := PanelContainer.new()
	surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Journal.apply_surface(surface, "panel_card_selected" if current else "panel_card")
	parent.add_child(surface)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14 if current else 8)
	surface.add_child(row)
	# 当前伙伴站在小院舞台上；名单里的伙伴仍用小圆框。
	var ring: Control = null
	if current:
		var stage := TextureRect.new()
		stage.name = "PartnerStage"
		stage.texture = preload("res://scripts/garden_guard/s6_yard_art.gd").texture("partner_stage")
		stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stage.custom_minimum_size = Vector2(174, 140)
		stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring = stage
	else:
		ring = Journal.fixed_art("res_icon_ring", Vector2(74, 78))
	ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ring)
	var portrait := TextureRect.new()
	portrait.texture = app.art.portrait(actor)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_child(portrait)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.offset_left = 38 if current else 7
	portrait.offset_right = -38 if current else -7
	portrait.offset_top = 20 if current else 6
	portrait.offset_bottom = -28 if current else -8
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 3)
	row.add_child(column)
	var title := Label.new()
	title.text = M13Id.shown(m, actor, String(spec.get("name", actor))) + (" · 当前伙伴" if current else "")
	title.theme_type_variation = "CardTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title)
	var status_row: HBoxContainer = center.row(column, 6)
	page_line(status_row, "正在休息" if m.state.camp.sleep and current else "正在院里陪你" if current else "在伙伴名单里", 13, Kit.INK_MUTED)
	page_chip(status_row, "当前伙伴" if current else ("已解锁" if actor in m.state.profile.unlocked else "未解锁"),
		Color("e6efd6") if current or actor in m.state.profile.unlocked else Color("f2e6ce"))
	PartnerStars.new().add_detail(column, m, actor, false, 12 + center.text_step(), true)
	var value: int = goals.affection(actor)
	var meter := page_bar(column, value, goals.AFFECTION_MAX, Kit.ROSE)
	# Only the active companion keeps the historical node name; the roster has
	# one meter per card and tests/automation address the current partner.
	meter.name = "AffectionProgress" if current else "AffectionProgress_" + actor
	page_line(column, "好感度 %d / %d · %s" % [value, goals.AFFECTION_MAX,
		"初见" if value < goals.AFFECTION_GREETING else "熟悉" if value < goals.AFFECTION_MAX else "亲近"], 12, Kit.INK_MUTED)
	var actions: HBoxContainer = center.row(column, 6)
	actions.name = "CompanionActions"
	if current:
		page_small(actions, "摸摸", interact_pet)
		page_small(actions, "喂食", open_food)
		page_small(actions, "休息" if not m.state.camp.sleep else "唤醒", interact_sleep)
		if goals.affection(actor) >= goals.AFFECTION_MAX:
			var extras: HBoxContainer = center.row(column, 6)
			extras.name = "CompanionExtras"
			page_small(extras, "亲昵互动", func() -> void: play_affection(actor))
			page_small(extras, "拍合照" if actor not in m.state.camp.companion_affection.photos else "查看合照",
				func() -> void: take_photo(actor))
	else:
		var locked: bool = actor not in m.state.profile.unlocked
		var select := func() -> void:
			if goals.select_actor(actor):
				app.commit("已更换伙伴")
				center.open_page(center.page_id)
		page_small(actions, "未解锁" if locked else "选为伙伴", select, locked)
	return column

func play_affection(actor: String) -> void:
	var goals = model().camp_goals
	app.close_manage_center()
	if goals.show_affection("close"):
		app.desktop_view.refresh()
		if actor == "bell":
			app.audio.sound("bell_chime", false)

func take_photo(actor: String) -> void:
	var goals = model().camp_goals
	if actor in model().state.camp.companion_affection.photos:
		app.close_manage_center()
		app.s4_menu.companion_photo(actor)
		return
	app.close_manage_center()
	if not app.save_failure and not app.store.blocked and goals.take_photo(actor) and app.commit("合照已收入相册", ""):
		app.s4_menu.companion_photo(actor)

func visitor_portrait(visitor: Dictionary) -> Texture2D:
	var actor := String(visitor.get("actor", ""))
	var icon: Texture2D = app.art.portrait(actor) if not actor.is_empty() else null
	return icon if icon != null else app.art.texture("speech_bubble")

func visitor_summary(visitor: Dictionary) -> String:
	var goals = model().camp_goals
	var mat: String = goals.visitor_material_name(String(visitor.get("gift_material", "")))
	var stock: int = goals.visitor_gift_stock(visitor)
	var lines: Array[String] = []
	var story := String(visitor.get("story", ""))
	if not story.is_empty():
		lines.append(story)
	var hint := "喜欢 %s（库存 %d 份）· 赠礼可收到额外回信" % [mat, stock]
	if goals.wish_needs_visitor():
		hint += " · 可完成当前心愿互动"
	lines.append(hint)
	return "\n".join(lines)

func visit_receipt_card(parent: Container) -> void:
	if last_visit_note.is_empty():
		return
	var visitor: Dictionary = last_visit_note.get("visitor", {})
	var kind := String(last_visit_note.get("kind", "hello"))
	var title := "收到 %s 的回信" % visitor.name if kind == "gift" else "已向 %s 打招呼" % visitor.name
	var lines: Array[String] = []
	if kind == "gift":
		var reply := String(visitor.get("reply", ""))
		if not reply.is_empty():
			lines.append(reply)
		lines.append("已送出 1 份%s，回信已收录进访客册。" % String(last_visit_note.get("material", "")))
	else:
		var story := String(visitor.get("story", ""))
		if not story.is_empty():
			lines.append(story)
		lines.append("已收录进访客册。" if bool(last_visit_note.get("first_seen", false)) else "老朋友又来小院串门了。")
		if String(visitor.get("id", "")) in model().state.camp.visitor_gifted:
			lines.append(String(visitor.get("reply", "")))
		else:
			lines.append("下次准备 1 份%s送给它，可以收到它的额外回信。" % String(last_visit_note.get("material", "")))
	if bool(last_visit_note.get("wish_done", false)):
		var wish_title := String(last_visit_note.get("wish_title", ""))
		lines.append("当前心愿「%s」的招呼访客互动已完成！" % wish_title if not wish_title.is_empty() else "当前心愿的招呼访客互动已完成！")
	page_card(parent, title, "\n".join(lines), visitor_portrait(visitor), Color("edf1dd"))

func open_visitor_book() -> void:
	center.open_page("companions")
	select_companion_tab("visitor")

func visitors_banner(host: Container) -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	if String(camp.visitor).is_empty():
		return
	var visitor: Dictionary = m.lookup(m.rules.visitors, camp.visitor)
	var card := page_card(host, String(visitor.name) + " 来访中", visitor_summary(visitor),
		visitor_portrait(visitor), Color("f9ead0"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	page_small(row, "接待这位访客", func() -> void:
		app.close_manage_center()
		app.desktop_view.visitor_menu())
	page_small(row, "稍后再说", func() -> void: finish_visit("later"))

func interact_pet() -> void:
	app.close_manage_center()
	app.desktop_view.interact("pet")

func interact_sleep() -> void:
	app.close_manage_center()
	app.desktop_view.interact("sleep")

func open_food() -> void:
	app.close_manage_center()
	app.s4_menu.food()

func companion_overview() -> void:
	companion_card(page_section(center.content, "当前伙伴", "paw"), String(model().state.camp.selected_companion_id), true)

func wish_overview() -> void:
	var m := model()
	var goals = m.camp_goals
	var section := page_section(center.content, "当前心愿", "heart")
	var wish: Dictionary = goals.wish()
	if wish.is_empty():
		page_card(section, "还没有接心愿", "选一条伙伴心愿，种菜、互动，收下照片、挂饰或小院配色。", app.art.texture("s5_camp_goal_slot"), Color("faf2e5"))
		page_action(section, "挑一条心愿", func() -> void: center.open_page("wishes"))
		return
	var status_text := wish_status_text(goals, wish)
	var card := page_card(section, String(wish.title), status_text, app.art.texture("s5_camp_goal_slot"), Color("edf1dd"))
	var needs := HBoxContainer.new()
	needs.add_theme_constant_override("separation", 6)
	card.add_child(needs)
	for material in wish.materials:
		var need: int = int(wish.materials[material])
		var have: int = int(goals.progress(wish.id).delivered.get(material, 0))
		page_chip(needs, "%s %d/%d" % [{"leaf": "叶菜", "root": "萝卜", "bean": "毛豆"}[material], mini(have, need), need],
			Color("e6efd6") if have >= need else Color("f2e6ce"))
	page_line(card, "奖励 · " + String(WISH_REWARDS.get(wish.reward_kind, "")), 13, Kit.INK_SOFT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	var claim := func() -> void:
		var copy: Dictionary = goals.wish().duplicate(true)
		if goals.claim() and app.commit("心愿收藏已收下", "wish_complete"):
			center.open_page("wishes")
			app.s4_menu.story(copy)
	var deliver := func() -> void:
		if goals.deliver():
			app.commit("蔬菜已交付")
			center.open_page(center.page_id)
		else:
			app.notify("仓库里没有心愿所需的蔬菜")
	if goals.ready():
		page_action(row, "领取心愿奖励", claim, false, false, 0.0)
	elif wish.materials.keys().any(func(id: String) -> bool: return goals.need(id) > 0):
		page_small(row, "从仓库交付", deliver)
	page_small(row, "打开心愿与收藏", func() -> void: center.open_page("wishes"))

func visitor_overview() -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	var section := page_section(center.content, "访客", "bell")
	if String(camp.visitor).is_empty():
		visit_receipt_card(section)
		page_line(section, "现在没有访客。安心挂机，稍后会有伙伴来串门。", 13, Kit.INK_MUTED)
		var book_row := HBoxContainer.new()
		book_row.add_theme_constant_override("separation", 8)
		section.add_child(book_row)
		page_chip(book_row, "访客册 %d / %d" % [camp.visitor_seen.size(), m.rules.visitors.size()], Color("f2e6ce"))
		page_chip(book_row, "已收回信 %d / %d" % [camp.visitor_gifted.size(), m.rules.visitors.size()], Color("e6efd6"))
		page_small(book_row, "查看访客册", open_visitor_book)
		return
	var visitor: Dictionary = m.lookup(m.rules.visitors, camp.visitor)
	var mat: String = m.camp_goals.visitor_material_name(String(visitor.get("gift_material", "")))
	var card := page_card(section, String(visitor.name) + " 来访中", visitor_summary(visitor), visitor_portrait(visitor), Color("f9ead0"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	page_small(row, "打招呼", func() -> void: finish_visit("hello"))
	page_small(row, "赠送 1 份" + mat, func() -> void: finish_visit("gift"))
	page_small(row, "下次再来", func() -> void: finish_visit("later"))

func finish_visit(kind: String, stay_tab: String = "") -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	var goals = m.camp_goals
	var visitor: Dictionary = m.lookup(m.rules.visitors, camp.visitor).duplicate(true)
	if visitor.is_empty():
		app.notify("现在没有来访的小客人")
		center.open_page(center.page_id)
		return
	var mat: String = goals.visitor_material_name(String(visitor.get("gift_material", "")))
	var first_seen: bool = String(visitor.id) not in camp.visitor_seen
	var wish_before: bool = goals.wish_needs_visitor()
	var wish_title := String(goals.wish().get("title", ""))
	if goals.visitor_interact(kind):
		var wish_done: bool = wish_before and not goals.wish_needs_visitor()
		if kind == "later":
			last_visit_note.clear()
		else:
			last_visit_note = {
				"visitor": visitor,
				"kind": kind,
				"material": mat,
				"first_seen": first_seen,
				"wish_done": wish_done,
				"wish_title": wish_title,
			}
		var notice: String = goals.visitor_feedback(visitor, kind, wish_done, first_seen)
		app.commit(notice, "visitor_note")
		center.open_page(center.page_id)
		if not stay_tab.is_empty() and center.page_id == "companions":
			select_companion_tab(stay_tab)
	else:
		app.notify("库存里没有%s，可以先打招呼" % mat)

# ------------------------------------------------------------------ planting

var plot_widgets: Array = []

func locate_plot(index: int) -> void:
	if index >= plot_widgets.size():
		return
	var target: Control = plot_widgets[index].surface
	Journal.apply_surface(target, "panel_card_selected")
	target.set_meta("selected_plot", index)
	await center.get_tree().process_frame
	if is_instance_valid(target) and target.is_inside_tree():
		center.scroll.ensure_control_visible(target)

func planting() -> void:
	var m := model()
	var goals = m.camp_goals
	auto_planting(center.content)
	var head := page_section(center.content, "小院菜地", "sickle")
	var grid := page_grid(head, 2)
	plot_widgets = []
	var plots: Array = goals.production_plots()
	for index in range(1 + plots.size()):
		plot_widgets.append(plot_card(grid, index))
	center.tick_hooks.append(func() -> void:
		for entry in plot_widgets:
			refresh_plot_card(entry))
	expansion(center.content)
	construction(center.content)

func plot_card(parent: Container, index: int) -> Dictionary:
	var title := "第一块田" if index == 0 else "第 %d 块田" % (index + 1)
	var surface := PanelContainer.new()
	surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Journal.apply_surface(surface, "panel_card")
	parent.add_child(surface)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	surface.add_child(column)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 7)
	column.add_child(heading)
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(36, 36)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(icon)
	var name_label := Label.new()
	name_label.theme_type_variation = "CardTitle"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_child(name_label)
	var status := Label.new()
	status.add_theme_font_size_override("font_size", 13 + center.text_step())
	status.add_theme_color_override("font_color", Kit.INK_SOFT)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	var meter := page_bar(column, 0, 1)
	var actions: HBoxContainer = center.row(column, 6)
	actions.name = "PlotActions"
	var seed := OptionButton.new()
	seed.name = "PlotSeed%d" % index
	seed.custom_minimum_size = Vector2(90, 38)
	seed.fit_to_longest_item = false
	seed.tooltip_text = "选择这块田要播种的作物"
	for crop in model().state.profile.crops:
		seed.add_item(model().crop_name(crop))
		seed.set_item_metadata(seed.item_count - 1, crop)
		if crop == (model().state.camp.crop_id if index == 0 else model().camp_goals.auto_seed()):
			seed.select(seed.item_count - 1)
	actions.add_child(seed)
	var primary := Button.new()
	primary.theme_type_variation = "JournalPrimaryAction"
	primary.custom_minimum_size = Vector2(76, 38)
	primary.add_theme_font_size_override("font_size", 13 + center.text_step())
	primary.focus_mode = Control.FOCUS_NONE
	primary.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	actions.add_child(primary)
	var auto_button: Button = null
	if index > 0:
		auto_button = Button.new()
		auto_button.theme_type_variation = "JournalSecondary"
		auto_button.toggle_mode = true
		auto_button.custom_minimum_size = Vector2(76, 38)
		auto_button.add_theme_font_size_override("font_size", 12 + center.text_step())
		auto_button.focus_mode = Control.FOCUS_NONE
		auto_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		auto_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		actions.add_child(auto_button)
	var entry := {"index": index, "surface": surface, "icon": icon, "name": name_label, "status": status, "meter": meter,
		"button": primary, "seed": seed, "auto": auto_button, "title": title}
	var bed := index
	primary.pressed.connect(func() -> void: bed_action(bed, String(seed.get_selected_metadata())))
	if auto_button != null:
		auto_button.pressed.connect(func() -> void: toggle_auto(bed))
	refresh_plot_card(entry)
	return entry

func plot_data(index: int) -> Dictionary:
	var m := model()
	var camp: Dictionary = m.state.camp
	if index == 0:
		return {"crop": String(camp.crop_id) if camp.crop else "", "remaining": float(camp.remaining),
			"watered": bool(camp.watered), "auto": bool(camp.auto_care), "units": m.camp_goals.harvest_units(camp),
			"credit": floori(camp.get("auto_credit", 0.0)), "rate": m.camp_goals.automation_rate(camp)}
	var plots: Array = m.camp_goals.production_plots()
	if index - 1 >= plots.size():
		return {}
	var plot: Dictionary = plots[index - 1]
	return {"crop": String(plot.crop_id), "remaining": float(plot.remaining),
		"watered": bool(plot.watered), "auto": bool(plot.auto), "units": m.camp_goals.harvest_units(plot),
		"credit": floori(plot.get("auto_credit", 0.0)), "rate": m.camp_goals.automation_rate(plot)}

func refresh_plot_card(entry: Dictionary) -> void:
	var m := model()
	var data := plot_data(int(entry.index))
	if data.is_empty():
		return
	var crop := String(data.crop)
	var remaining := float(data.remaining)
	var name_label: Label = entry.name
	var status: Label = entry.status
	var meter: ProgressBar = entry.meter
	var look := [crop, ceili(remaining), data.watered, data.auto, data.units, data.credit, data.rate]
	if entry.get("shown") == look:
		return
	entry.shown = look
	var button: Button = entry.button
	entry.seed.visible = crop.is_empty()
	if crop.is_empty():
		name_label.text = String(entry.title) + " · 空田"
		status.text = "可以播种 · 小院运行时生长"
		meter.value = 0
		entry.icon.texture = Journal.texture("color/pot")
		button.text = "播种"
		button.theme_type_variation = "JournalPrimaryAction"
		button.disabled = false
		button.tooltip_text = "选择种子并播在这块田"
	else:
		var total: float = m.camp_goals.production_seconds(crop)
		name_label.text = String(entry.title) + " · " + m.crop_name(crop)
		meter.value = 1.0 if remaining <= 0.0 else clampf(1.0 - remaining / total, 0.0, 1.0)
		entry.icon.texture = app.art.texture("crop_" + crop) if remaining <= 0.0 else app.art.texture("s5_growth_" + crop) if meter.value >= 1.0 / 3.0 else Journal.texture("color/sprout")
		if remaining <= 0.0:
			status.text = "可收获 %d 株 · %s 金币" % [data.units, m.Economy.format(data.units * m.camp_goals.production_coins(crop))]
			button.text = "收获"
			button.theme_type_variation = "JournalAccent"
			button.disabled = false
		elif bool(data.watered):
			status.text = "生长中 %s · 已浇水" % clock(remaining)
			button.text = "生长中"
			button.theme_type_variation = "JournalSecondary"
			button.disabled = true
		else:
			status.text = "生长中 %s · 可浇水缩短 15 秒" % clock(remaining)
			button.text = "浇水"
			button.theme_type_variation = "JournalPrimaryAction"
			button.disabled = false
		button.tooltip_text = status.text
	if data.auto and data.rate > 0:
		status.text += " · 自动收获余量 %d 株" % data.credit
	if entry.auto != null:
		var auto_button: Button = entry.auto
		auto_button.text = "托管中" if bool(data.auto) else "托管"
		auto_button.tooltip_text = "关闭本地块托管" if bool(data.auto) else "开启托管。自动播种、浇水，收获需要自动收种额度。"
		auto_button.set_pressed_no_signal(bool(data.auto))

func toggle_auto(index: int) -> void:
	if index == 0:
		return
	var m := model()
	var plot: Dictionary = m.camp_goals.production_plots()[index - 1]
	plot.auto = not bool(plot.auto)
	app.commit("已开启本地块托管" if bool(plot.auto) else "已关闭本地块托管")

func bed_action(index: int, seed: String) -> void:
	var data := plot_data(index)
	if data.is_empty():
		return
	if String(data.crop).is_empty():
		app.desktop_view.sow_bed(index, seed)
	else:
		app.desktop_view.request_bed_action(index)
	center.refresh()

func auto_planting(parent: Container) -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	var section := page_section(parent, "自动种植", "sprout")
	var row: HBoxContainer = center.row(section, 10)
	var toggle := page_action(row, "", toggle_auto_planting, false, false, 128)
	var plan := OptionButton.new()
	plan.custom_minimum_size = Vector2(140, 38)
	plan.accessibility_name = "自动种植方案"
	for id in [""] + m.state.profile.crops:
		var crop := String(id)
		plan.add_item("跟随心愿" if crop.is_empty() else "固定种植 · " + m.crop_name(crop))
		plan.set_item_metadata(plan.item_count - 1, crop)
		if (camp.auto_mode == "wish" and crop.is_empty()) or (camp.auto_mode == "fixed" and crop == camp.auto_seed):
			plan.select(plan.item_count - 1)
	row.add_child(plan)
	plan.item_selected.connect(func(index: int) -> void:
		var crop := String(plan.get_item_metadata(index))
		choose_plan(crop.is_empty(), crop))
	var status := page_line(row, "", 13, Kit.INK_SOFT)
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	center.tick_hooks.append(func() -> void:
		var current: Dictionary = m.state.camp
		var label := "关闭自动种植" if current.auto_care else "开启自动种植"
		if toggle.text != label:
			toggle.text = label
		var detail := String(current.auto_status) if current.auto_care else "第一块田由你照料"
		if status.text != detail:
			status.text = detail)

func toggle_auto_planting() -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	camp.auto_care = not camp.auto_care
	camp.auto_status = "等待下一次照料" if camp.auto_care else "自动种植已关闭"
	app.commit()

func choose_plan(follows: bool, crop_id: String) -> void:
	var camp: Dictionary = model().state.camp
	camp.auto_mode = "wish" if follows else "fixed"
	if not follows:
		camp.auto_seed = crop_id
	app.commit()

func expansion(parent: Container) -> void:
	var m := model()
	var price: int = m.camp_goals.plot_price()
	var count: int = 1 + m.camp_goals.production_plots().size()
	var section := page_section(parent, "小院建设 · 已开垦 %d / 4 块田" % count, "fence")
	if price <= 0:
		page_line(section, "四块小院菜地都已扩建完成。", 13, Kit.INK_MUTED)
		return
	var card := page_card(section, "第 %d 块菜地" % (count + 1),
		"可直接开垦 · 多种一块地，同种作物的理论总产量提高 %.0f%%。" % (100.0 / count), Journal.texture("color/pot"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var blocked: bool = m.state.profile.coins < price or app.store.blocked or app.save_failure
	var button := page_action(row, "扩建 · %s 金币" % m.Economy.format(price), buy_plot, true, blocked, 0.0)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, Kit.COIN_LIGHT)
	button.add_theme_color_override("font_disabled_color", Kit.COIN_INK)

func construction(parent: Container) -> void:
	var m := model()
	var goals = m.camp_goals
	var section := page_section(parent, "田间设施", "tools")
	var crops: Array[String] = []
	var count: int = 1 + goals.production_plots().size()
	for id in m.state.profile.crops:
		var seconds: int = goals.production_seconds(id)
		var coins: int = goals.production_coins(id)
		crops.append("%s · %d 秒 / 株 · %d 金币 / 株 · %.0f 金币 / 小时" % [m.crop_name(id), seconds, coins, 3600.0 / seconds * coins * count])
	page_card(section, "参考产量 · %d 块田" % count,
		"\n".join(crops) + "\n按同种作物连续种收估算，未计入浇水加速与空田间隔。", Journal.texture("color/sprout"))
	var grid := page_grid(section, 2)
	for id in m.Growth.config().garden:
		var item: Dictionary = m.Growth.items()[id]
		var offer: Dictionary = m.growth_offer(id)
		var card := page_card(grid, item.name + " · %d/%d" % [offer.rank, offer.maximum], m.Growth.active_text(id, offer.rank))
		if not offer.maxed:
			page_line(card, "每级提升 · " + offer.next.text)
		for rank_index in range(offer.rank + 1, offer.maximum + 1):
			var next: Dictionary = m.Growth.level(id, rank_index)
			page_line(card, "Lv.%d · %s · %s 金币" % [rank_index, m.Growth.gate_label(next.gate), m.Economy.format(int(next.cost))])
		var text := "升至 Lv.%d" % (offer.rank + 1) if offer.ready else String(offer.reason)
		var action := page_action(card, text, buy_construction.bind(id, offer.rank + 1), offer.ready, not offer.ready or app.store.blocked or app.save_failure)
		action.name = "GardenBuild_" + id
	page_line(section, "自动收种额度按小院在线时间补充，退出游戏会暂停；单块田上限为每小时补充量 +4 株。", 13, Kit.INK_MUTED)

func buy_construction(id: String, target: int) -> void:
	var m := model()
	if m.buy_growth(id, target):
		app.commit("小院建设升级")
		var position: int = center.scroll.scroll_vertical
		center.open_page("planting")
		center.scroll.set_deferred("scroll_vertical", position)
	else:
		app.notify(m.last_error)

func buy_plot() -> void:
	var m := model()
	if m.camp_goals.buy_plot():
		app.commit("小院已扩建")
		app.desktop_view.play_plot_expand()
		center.open_page("planting")
	else:
		app.notify("扩建未完成")

# ------------------------------------------------------------------- storage

func storage() -> void:
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	center.content.add_child(tabs)
	var host := VBoxContainer.new()
	host.add_theme_constant_override("separation", 8)
	center.content.add_child(host)
	var buttons: Array = []
	for entry in [["仓库", "stock"], ["料理", "cook"], ["出征补给", "supply"]]:
		var page := String(entry[1])
		var button := page_tab(tabs, String(entry[0]))
		button.pressed.connect(func() -> void: swap_tab(host, buttons, button, page))
		buttons.append(button)
	buttons[0].set_pressed_no_signal(true)
	stock_page(host)

func swap_tab(host: Container, buttons: Array, active: Button, page: String) -> void:
	for child in host.get_children():
		host.remove_child(child)
		child.queue_free()
	for item in buttons:
		item.set_pressed_no_signal(item == active)
	match page:
		"stock": stock_page(host)
		"cook": cook_page(host)
		"supply": supply_page(host)
		"roster":
			visitors_banner(host)
			roster_page(host)
		"taste": taste_page(host)
		"toys": toy_page(host)
		"visitor": visitor_page(host)
		"photo": photo_collection(host)
		"hanging": decor_collection(host)
		"theme": theme_collection(host)

func select_companion_tab(tab: String) -> void:
	if not is_instance_valid(companion_tab_host) or not companion_tab_map.has(tab):
		return
	swap_tab(companion_tab_host, companion_tab_buttons, companion_tab_map[tab], tab)

func stock_page(host: Container) -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	var grid := page_grid(host, 3)
	var counters: Array = []
	for spec in m.data.crops:
		var id := String(spec.id)
		var surface := PanelContainer.new()
		surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Journal.apply_surface(surface, "panel_card")
		grid.add_child(surface)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 3)
		surface.add_child(column)
		var ring := Journal.fixed_art("res_icon_ring", Vector2(58, 62))
		ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(ring)
		var icon := TextureRect.new()
		icon.texture = app.art.texture("crop_" + id)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 6
		icon.offset_right = -6
		icon.offset_top = 5
		icon.offset_bottom = -7
		var name_label := Label.new()
		name_label.text = m.crop_name(id)
		name_label.theme_type_variation = "CardTitle"
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(name_label)
		var count := Label.new()
		count.theme_type_variation = "BigNumber"
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(count)
		var material := Garden.material(id)
		counters.append({"label": count, "material": material})
		if Garden.EXCHANGES.values().any(func(entry: Dictionary) -> bool: return String(entry.crop) == id):
			var exchange_note := page_line(column, "可在小铺换场景装扮", 11, Kit.INK_MUTED)
			exchange_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for entry in counters:
		entry.label.text = "%d 份" % int(camp.materials.get(String(entry.material), 0))
	var timer := Timer.new()
	timer.wait_time = .25
	timer.autostart = true
	timer.timeout.connect(func() -> void:
		for entry in counters:
			entry.label.text = "%d 份" % int(camp.materials.get(String(entry.material), 0)))
	host.add_child(timer)
	page_line(host, "收获的作物会存入仓库；仓库满时，成熟作物会先留在田里等你处理。", 12, Kit.INK_MUTED)

func cook_page(host: Container) -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	page_card(host, "料理台", "成品 %d / 6 · 料理可喂给伙伴，也会记进口味。" % m.camp_goals.meal_total(), app.art.texture("s5_cook_pot"), Color("faf2e5"))
	var grid := page_grid(host, 2)
	for recipe in m.s5.recipes:
		var recipe_id := String(recipe.id)
		var needs: Array = []
		for key in recipe.materials:
			needs.append({"leaf": "叶菜", "root": "萝卜", "bean": "毛豆"}[key] + str(recipe.materials[key]))
		var card := page_card(grid, String(recipe.name), "材料 %s · 库存 %d 份" % [" + ".join(needs), int(camp.meals.get(recipe_id, 0))],
			app.art.texture("s5_meal_" + recipe_id))
		var can_cook := true
		for key in recipe.materials:
			if int(camp.materials.get(key, 0)) < int(recipe.materials[key]):
				can_cook = false
		var cook := func() -> void:
			if m.camp_goals.cook_once(recipe_id):
				app.commit(String(recipe.name) + "制作完成", "s5_cook_done")
				center.open_page("storage")
			else:
				app.notify("材料不足或成品已满 6 份")
		page_small(card, "制作 1 份", cook, not can_cook or int(camp.meals.get(recipe_id, 0)) >= 6)
	page_line(host, "料理不会自动消耗，想喂给伙伴请前往「伙伴与访客」页。", 12, Kit.INK_MUTED)

func supply_page(host: Container) -> void:
	var m := model()
	var supply: int = int(m.state.profile.supply)
	var card := page_card(host, "出征补给 · %d / 3" % supply,
		"每份补给可在出征时换 1 点基地护盾；成熟作物收获时会补 1 份。", app.art.texture("supply_satchel"), Color("f2e7e0"))
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 8)
	card.add_child(pips)
	for i in range(3):
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(54, 16)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.add_theme_stylebox_override("panel", Journal.style("bar_fill_gold" if i < supply else "bar_track"))
		pips.add_child(pip)
	page_line(card, "补给只能通过收获作物获得，无法购买。", 12, Kit.INK_MUTED)
	page_action(host, "去主线出征", func() -> void: app.switch_mode("main"), true, false, 170.0)

# ---------------------------------------------------------------- companions

func companions() -> void:
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	center.content.add_child(tabs)
	var host := VBoxContainer.new()
	host.add_theme_constant_override("separation", 8)
	center.content.add_child(host)
	visitors_banner(host)
	var buttons: Array = []
	companion_tab_host = host
	companion_tab_buttons = buttons
	companion_tab_map.clear()
	for entry in [["伙伴", "roster"], ["口味记录", "taste"], ["玩具", "toys"], ["访客", "visitor"]]:
		var page := String(entry[1])
		var button := page_tab(tabs, String(entry[0]))
		button.pressed.connect(func() -> void: swap_tab(host, buttons, button, page))
		buttons.append(button)
		companion_tab_map[page] = button
	buttons[0].set_pressed_no_signal(true)
	roster_page(host)

func roster_page(host: Container) -> void:
	var m := model()
	# 当前伙伴带舞台，独占一整行；其余伙伴两列排开。
	var selected := String(m.state.camp.selected_companion_id)
	if selected in m.s5.companions:
		companion_card(host, selected, true)
	var grid := page_grid(host, 2)
	for actor in m.guardian_ids_by_food():
		if actor in m.s5.companions and actor != selected:
			companion_card(grid, actor, false)

func taste_page(host: Container) -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	for actor in m.guardian_ids_by_food():
		if actor not in m.s5.companions:
			continue
		var tastes: Array = []
		for recipe in m.s5.recipes:
			if actor + "|" + String(recipe.id) in camp.tastes:
				tastes.append(String(recipe.name))
		var detail := "、".join(tastes) if not tastes.is_empty() else "还没尝过料理"
		if m.camp_goals.knows_favorite(actor):
			detail += " · 最喜欢 " + String(m.lookup(m.s5.recipes, m.s5.favorite_meals[actor]).name)
		page_card(host, M13Id.shown(m, actor, String(m.lookup(m.data.guardians, actor).name)), detail, app.art.portrait(actor))
	page_line(host, "喂过的料理会留下口味记录；知道最喜欢的菜后，喂它会有额外回应。", 12, Kit.INK_MUTED)

func toy_page(host: Container) -> void:
	var m := model()
	var owned: Array = m.state.camp.companion_affection.toys
	var grid := page_grid(host, 2)
	for id in m.camp_goals.TOYS:
		var toy_id := String(id)
		var spec: Dictionary = m.camp_goals.TOYS[id]
		var card := page_card(grid, String(spec.name), String(spec.description),
			app.art.texture("s5_camp_ball") if toy_id == "bell_ball" else app.art.texture("s5_camp_pea"))
		if toy_id in owned:
			var play := func() -> void:
				app.close_manage_center()
				app.desktop_view.start_leaf_play(toy_id)
			page_small(card, "在小院陪玩", play)
		else:
			page_line(card, "在装扮商城购买 · %d 金币" % int(spec.price), 12, Kit.COIN_INK)
	page_action(host, "去商城看看", func() -> void: center.open_page("shop"))

func visitor_page(host: Container) -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	var goals = m.camp_goals
	if String(camp.visitor).is_empty():
		visit_receipt_card(host)
		page_card(host, "现在没有来访的小客人",
			"访客每隔约 2 分钟会自己来串门，不会偷菜。打招呼可记入访客册并完成心愿互动，赠礼还能收到额外回信。",
			app.art.texture("speech_bubble"), Color("faf2e5"))
	else:
		var visitor: Dictionary = m.lookup(m.rules.visitors, camp.visitor)
		var mat: String = goals.visitor_material_name(String(visitor.get("gift_material", "")))
		var card := page_card(host, String(visitor.name) + " · 正在小院里等你", visitor_summary(visitor),
			visitor_portrait(visitor), Color("f9ead0"))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)
		page_small(row, "打招呼", func() -> void: finish_visit("hello", "visitor"))
		page_small(row, "赠送 1 份" + mat, func() -> void: finish_visit("gift", "visitor"))
		page_small(row, "下次再来", func() -> void: finish_visit("later", "visitor"))
	var book := page_section(host, "访客册 · %d / %d" % [camp.visitor_seen.size(), m.rules.visitors.size()], "book")
	var grid := page_grid(book, 2)
	for entry in m.rules.visitors:
		var v: Dictionary = entry
		var vid := String(v.id)
		var seen: bool = vid in camp.visitor_seen
		var gifted: bool = vid in camp.visitor_gifted
		var mat_name: String = goals.visitor_material_name(String(v.get("gift_material", "")))
		if seen:
			var detail := String(v.story)
			if gifted:
				detail += "\n" + String(v.reply)
			else:
				detail += "\n喜欢 %s · 赠礼可收到额外回信" % mat_name
			var card := page_card(grid, String(v.name), detail, visitor_portrait(v), Color("edf1dd") if gifted else Color("fff9eb"))
			var chips := HBoxContainer.new()
			chips.add_theme_constant_override("separation", 6)
			card.add_child(chips)
			page_chip(chips, "已收回信" if gifted else "已打招呼", Color("e6efd6") if gifted else Color("f2e6ce"))
			page_chip(chips, "喜欢 " + mat_name, Color("f9ead0"))
		else:
			var card := page_card(grid, "尚未拜访的朋友", "安心挂机，稍后会在小院偶遇它。", app.art.texture("speech_bubble"), Color("faf2e5"))
			page_chip(card, "未遇见", Color("f2e6ce"))

# --------------------------------------------------------------------- wishes

func wishes() -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	var goals = m.camp_goals
	var wish: Dictionary = goals.wish()
	if wish.is_empty():
		page_card(center.content, "还没有接心愿", "可接心愿在下面，选一条开始。", app.art.texture("s5_camp_goal_slot"), Color("faf2e5"))
	else:
		var card := page_card(center.content, String(wish.title),
			wish_status_text(goals, wish),
			app.art.texture("s5_camp_goal_slot"), Color("edf1dd"))
		var needs := HBoxContainer.new()
		needs.add_theme_constant_override("separation", 6)
		card.add_child(needs)
		for material in wish.materials:
			var need: int = int(wish.materials[material])
			var have: int = int(goals.progress(wish.id).delivered.get(material, 0))
			page_chip(needs, "%s %d/%d" % [{"leaf": "叶菜", "root": "萝卜", "bean": "毛豆"}[material], mini(have, need), need],
				Color("e6efd6") if have >= need else Color("f2e6ce"))
		var reward_row := HBoxContainer.new()
		reward_row.add_theme_constant_override("separation", 8)
		card.add_child(reward_row)
		var preview := TextureRect.new()
		preview.texture = app.art.texture(wish.reward_alias)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.custom_minimum_size = Vector2(90, 62)
		reward_row.add_child(preview)
		page_line(reward_row, "奖励 · %s\n%s" % [WISH_REWARDS.get(wish.reward_kind, ""),
			"完成后即可收入收藏" if not goals.ready() else "已完成，可以领取"], 13, Kit.INK_SOFT)
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 6)
		card.add_child(actions)
		if goals.ready():
			var claim := func() -> void:
				var copy: Dictionary = goals.wish().duplicate(true)
				if goals.claim() and app.commit("心愿收藏已收下", "wish_complete"):
					center.open_page("wishes")
					app.s4_menu.story(copy)
			page_action(actions, "领取", claim, true, false, 120.0)
		elif wish.materials.keys().any(func(id: String) -> bool: return goals.need(id) > 0):
			var deliver := func() -> void:
				if goals.deliver():
					app.commit("蔬菜已交付")
					center.open_page("wishes")
				else:
					app.notify("仓库里没有需要的蔬菜")
			page_small(actions, "交付所需蔬菜", deliver)
		page_small(actions, "去种植", func() -> void: center.open_page("planting"))

	var available: Array = m.rules.wishes.filter(func(w: Dictionary) -> bool:
		return w.id not in camp.claimed and w.id != camp.active_wish and goals.available(w))
	if not available.is_empty():
		var section := page_section(center.content, "可接心愿", "heart")
		var grid := page_grid(section, 2)
		for w in available:
			var wish_id := String(w.id)
			var card := page_card(grid, String(w.title), String(w.request) + "\n奖励 · " + String(WISH_REWARDS.get(w.reward_kind, "")), app.art.texture(w.reward_alias))
			var accept := func() -> void:
				if goals.select_wish(wish_id) and app.commit("已接受心愿"):
					center.open_page("wishes")
			page_small(card, "接受心愿" if wish.is_empty() else "切换到这个心愿", accept)

	collections_page()

func collections_page() -> void:
	var section := page_section(center.content, "收藏", "star")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	section.add_child(tabs)
	var host := VBoxContainer.new()
	host.add_theme_constant_override("separation", 8)
	section.add_child(host)
	var buttons: Array = []
	for entry in [["照片", "photo"], ["挂饰", "hanging"], ["小院配色", "theme"]]:
		var page := String(entry[1])
		var button := page_tab(tabs, String(entry[0]))
		button.pressed.connect(func() -> void: swap_tab(host, buttons, button, page))
		buttons.append(button)
	buttons[0].set_pressed_no_signal(true)
	photo_collection(host)

func photo_collection(host: Container) -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	var rewards: Array = m.rules.wishes.filter(func(w: Dictionary) -> bool: return w.id in camp.claimed and String(w.reward_kind) == "photo")
	var grid := page_grid(host, 3)
	var any := false
	for w in rewards:
		any = true
		var wish: Dictionary = w
		var card := page_card(grid, String(w.title), "心愿照片", app.art.texture(w.reward_alias))
		page_small(card, "查看", func() -> void: app.s4_menu.story(wish))
	for actor in m.guardian_ids_by_food():
		if actor not in camp.companion_affection.photos:
			continue
		any = true
		var who := String(actor)
		var card := page_card(grid, M13Id.shown(m, who, String(m.lookup(m.data.guardians, who).name)) + "与团子兔", "伙伴合照", app.art.portrait(who))
		page_small(card, "查看", func() -> void: app.s4_menu.companion_photo(who))
	if not any:
		page_line(host, "相册还是空的。完成有照片奖励的心愿，或和亲近的伙伴拍合照。", 13, Kit.INK_MUTED)

func decor_collection(host: Container) -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	if m.state.profile.decor.is_empty():
		page_line(host, "还没有挂饰。完成有挂饰奖励的心愿，或在主战场获得摆件。", 13, Kit.INK_MUTED)
		return
	for slot in ["A", "B", "C"]:
		var current := String(camp.decor_slots.get(slot, ""))
		var card := page_card(host, DECOR_POSITIONS[slot] + "挂饰",
			"空位" if current.is_empty() else decor_name(current),
			app.art.texture(current) if not current.is_empty() else null)
		var grid := page_grid(card, 4)
		for id in m.state.profile.decor:
			var decor_id := String(id)
			var selected := decor_id == current
			var item := Button.new()
			item.text = "已挂" if selected else "挂这里"
			item.theme_type_variation = "GhostButton"
			item.custom_minimum_size = Vector2(0, 30)
			item.add_theme_font_size_override("font_size", 12 + center.text_step())
			item.focus_mode = Control.FOCUS_NONE
			item.disabled = selected
			item.tooltip_text = decor_name(decor_id)
			item.pressed.connect(func() -> void: place_decor(slot, decor_id))
			grid.add_child(item)
		if not current.is_empty():
			var clear := func() -> void:
				if m.set_decor(slot, "") and app.commit("已取下挂饰"):
					center.open_page("wishes")
			page_small(card, "取下", clear)
	page_line(host, "挂饰会挂在小院木牌下方，最多可挂 3 件。", 12, Kit.INK_MUTED)

func place_decor(slot: String, id: String) -> void:
	var m := model()
	if m.set_decor(slot, id) and app.commit("已挂在" + DECOR_POSITIONS[slot]):
		center.open_page("wishes")

func theme_collection(host: Container) -> void:
	var m := model()
	var camp: Dictionary = m.state.camp
	var rewards: Array = m.rules.wishes.filter(func(w: Dictionary) -> bool: return w.id in camp.claimed and String(w.reward_kind) == "theme")
	var grid := page_grid(host, 2)
	var use_default := func() -> void:
		if String(camp.theme).is_empty():
			return
		camp.theme = ""
		if app.commit("已恢复默认配色"):
			center.open_page("wishes")
	var default_card := page_card(grid, "默认小院", "当前配色" if String(camp.theme).is_empty() else "使用默认配色", app.art.texture("desktop_island"))
	page_small(default_card, "当前" if String(camp.theme).is_empty() else "使用", use_default, String(camp.theme).is_empty())
	for w in rewards:
		var alias := String(w.reward_alias)
		var active := String(camp.theme) == alias
		var card := page_card(grid, String(w.title), "当前配色" if active else "换上这套配色", app.art.texture(alias))
		var use := func() -> void:
			camp.theme = alias
			if app.commit("已更换小院配色"):
				center.open_page("wishes")
		page_small(card, "当前" if active else "使用", use, active)
	if rewards.is_empty():
		page_line(host, "完成奖励为小院配色的伙伴心愿，就能换一套色调。", 13, Kit.INK_MUTED)

# ----------------------------------------------------------------------- shop

func shop() -> void:
	if not app.cosmetic_visuals.ready():
		page_line(center.shop_slot, "商城正在筹备中，暂未开放购买。", 14, Kit.INK_MUTED)
		return
	var host := PanelContainer.new()
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	center.shop_slot.add_child(host)
	var script: Script = await app.request_interface(app.SHOP_VIEW)
	var ready: bool = script != null and await app.wait_for_feature_art(app.initial_shop_paths())
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	if not ready:
		page_line(host, "商城暂时打不开，请稍后再试。", 14, Kit.INK_MUTED)
		return
	var view: Control = script.new()
	view.embedded = true
	host.add_child(view)
	view.setup(app)
	center.shop_host = view

# ---------------------------------------------------------------------- codex

func codex() -> void:
	var m := model()
	var profile: Dictionary = m.state.profile
	var entries: Array = m.Progress.ACHIEVEMENTS
	var progress: Dictionary = m.achievement_progress()
	var head := page_card(center.content, "成就 · %d/%d" % [profile.achievements.size(), entries.size()],
		"战斗、小院与收藏的进度都会记在这里，达成时会在界面弹出提示。", Journal.texture("color/trophy"), Color("faf2e5"))
	var grid := page_grid(center.content, 2)
	for item in entries:
		var done: bool = item[0] in profile.achievements
		var card := page_card(grid, String(item[1]) + ("  · 已完成" if done else ""),
			String(item[2]) if done else "%s\n%d / %d" % [item[2], mini(int(progress[item[3]]), int(item[4])), int(item[4])],
			Journal.texture("badge_check") if done else null,
			Color("edf1dd") if done else Color("fff9eb"))
		if not done:
			page_bar(card, float(progress[item[3]]), float(item[4]), Color("8fae6a"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	head.add_child(row)
	var title:String=app.s4_menu.album_label(profile) if Engine.has_meta("garden_guard_player") else "卡牌图鉴 · %d/15" % profile.card_dex.size()
	page_small(row, title, app.s4_menu.card_dex.bind(app.open_manage_center.bind("codex")))
	page_small(row, "伙伴与来客图鉴", app.show_codex)
	page_small(row, "撕卡包", func() -> void: app.show_card_pack_shop(""))
	if Engine.has_meta("garden_guard_player"):
		page_small(head,"收藏与荣誉",func():load("res://scripts/garden_guard/m19/collection_navigation.gd").open_honors(app,app.open_manage_center.bind("codex")))

# ------------------------------------------------------------------- settings

func settings() -> void:
	var m := model()
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.content.add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	columns.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	columns.add_child(right)

	var window := page_section(left, "窗口与显示", "window")
	var window_card := Journal.card_panel(window, 14, 10)
	var size_row: Container = Journal.settings_row(window_card, "小院大小", "只改变小院挂机窗口，管理中心按屏幕适配。", "color/window", "tile_sky", true)
	var holder := VBoxContainer.new()
	holder.add_theme_constant_override("separation", 0)
	size_row.add_child(holder)
	app.build_window_size_control(holder, "garden")
	var value_label: Label = holder.get_child(0)
	var size_slider: HSlider = holder.get_child(1)
	holder.remove_child(value_label)
	holder.remove_child(size_slider)
	var inline := HBoxContainer.new()
	inline.add_theme_constant_override("separation", 10)
	holder.add_child(inline)
	size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inline.add_child(size_slider)
	value_label.add_theme_font_size_override("font_size", 15 + center.text_step())
	value_label.add_theme_color_override("font_color", Kit.INK_SOFT)
	value_label.custom_minimum_size.x = 48
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inline.add_child(value_label)
	size_slider.value_changed.connect(func(value: float) -> void:
		value_label.text = "%d%%" % roundi(value * 100))
	value_label.text = "%d%%" % roundi(size_slider.value * 100)
	Journal.dress_slider(size_slider)
	size_slider.name = "garden_scale_slider"
	var reset := page_small(size_row, "恢复默认大小", func() -> void:
		app.reset_window_size("garden")
		center.open_page("settings"))
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	settings_toggle(window_card, "大字号", "large_text", "放大文字，长内容可滚动。", "color/textsize", "tile_wheat", true)
	settings_toggle(window_card, "小窗置顶", "topmost", "小院与桌宠窗口保持最前。", "color/pin", "tile_rose", true)
	settings_toggle(window_card, "窗口防闪烁底板", "compatibility", "透明窗口闪烁时再开启。", "color/eye", "tile_leaf", true)

	var cadence := Journal.settings_row(window_card, "挂机帧率", "挂机时的刷新率，兼顾电量与流畅度。", "color/speed", "tile_sky", true, false)
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var seg_style := Journal.style("seg_track").duplicate() as StyleBoxTexture
	seg_style.content_margin_left = 4
	seg_style.content_margin_right = 4
	seg_style.content_margin_top = 3
	seg_style.content_margin_bottom = 3
	seg.add_theme_stylebox_override("panel", seg_style)
	cadence.add_child(seg)
	var rates := HBoxContainer.new()
	rates.add_theme_constant_override("separation", 4)
	rates.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_child(rates)
	var cadence_buttons: Array = []
	for fps in [30, 60]:
		var option := Button.new()
		option.text = "节能挂机 · 30 FPS" if fps == 30 else "流畅挂机 · 60 FPS"
		option.custom_minimum_size = Vector2(0, 30)
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.add_theme_font_size_override("font_size", 12 + center.text_step())
		option.toggle_mode = true
		option.focus_mode = Control.FOCUS_NONE
		option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		option.set_pressed_no_signal(app.garden_fps() == fps)
		option.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		option.add_theme_stylebox_override("hover", Kit.borderless(Color("f4e8d2"), 9))
		var on_style := Journal.style("seg_on")
		option.add_theme_stylebox_override("pressed", on_style)
		option.add_theme_stylebox_override("hover_pressed", on_style)
		option.add_theme_color_override("font_color", Kit.INK_SOFT)
		option.add_theme_color_override("font_hover_color", Kit.INK)
		option.add_theme_color_override("font_pressed_color", Kit.LEAF_DARK)
		option.add_theme_color_override("font_hover_pressed_color", Kit.LEAF_DARK)
		option.set_meta("fps", fps)
		option.pressed.connect(func() -> void:
			app.set_garden_fps(fps)
			for other in cadence_buttons:
				other.set_pressed_no_signal(int(other.get_meta("fps")) == fps))
		rates.add_child(option)
		cadence_buttons.append(option)

	var audio := page_section(left, "声音", "sound")
	var audio_card := Journal.card_panel(audio, 14, 10)
	var volume_row: Container = Journal.settings_row(audio_card, "小院音量", "只调整小院与桌宠的声音。", "color/sound", "tile_wheat", true)
	var vol_inline := HBoxContainer.new()
	vol_inline.add_theme_constant_override("separation", 8)
	volume_row.add_child(vol_inline)
	var slider := HSlider.new()
	slider.name = "ManageVolume"
	slider.custom_minimum_size = Vector2(160, 28)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_inline.add_child(slider)
	var caption := Label.new()
	caption.theme_type_variation = "Meta"
	caption.custom_minimum_size.x = 64
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vol_inline.add_child(caption)
	app.bind_volume_slider(slider, caption, "garden", "")
	Journal.dress_slider(slider)
	settings_toggle(audio_card, "小院静音", "camp_mute", "关闭小院的声音。", "color/mute", "tile_rose", false)

	var assist := page_section(right, "辅助与引导", "heart")
	var assist_card := Journal.card_panel(assist, 14, 10)
	settings_toggle(assist_card, "减少动作", "reduced_motion", "减少装饰动画与小院环境动效。", "color/motion", "tile_sky", true)
	settings_toggle(assist_card, "轻松模式", "easy_play", "新开小游戏时放宽规则。", "color/heart", "tile_rose", true)
	settings_toggle(assist_card, "新规则引导", "tutorial", "遇到新机制时弹出操作提示。", "color/book", "tile_wheat", true)
	settings_toggle(assist_card, "打字键位反馈", "typing_key_feedback", "打字模式显示按键反馈。", "color/keyboard", "tile_leaf", false)

	var system := page_section(right, "系统", "settings")
	var system_card := Journal.card_panel(system, 14, 10)
	var boss_row: Container = Journal.settings_row(system_card, "老板键 · " + app.BossKey.label(app.boss_binding()),
		"一键隐藏或恢复窗口，可在下方修改。", "color/keyboard", "tile_leaf", true)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 4)
	boss_row.add_child(keys)
	var key_parts: PackedStringArray = app.BossKey.label(app.boss_binding()).split("+")
	for idx in range(key_parts.size()):
		if idx > 0:
			var plus := Label.new()
			plus.text = "+"
			plus.theme_type_variation = "Meta"
			plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			keys.add_child(plus)
		var cap := Label.new()
		cap.text = String(key_parts[idx]).strip_edges()
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cap.custom_minimum_size = Vector2(36, 30)
		cap.add_theme_font_size_override("font_size", 12 + center.text_step())
		var cap_style := Journal.style("keycap").duplicate() as StyleBoxTexture
		cap_style.content_margin_left = 6
		cap_style.content_margin_right = 6
		cap_style.content_margin_top = 2
		cap_style.content_margin_bottom = 4
		cap.add_theme_stylebox_override("normal", cap_style)
		keys.add_child(cap)
	var boss_actions := HBoxContainer.new()
	boss_actions.add_theme_constant_override("separation", 6)
	boss_row.add_child(boss_actions)
	var hotkey := Button.new()
	hotkey.name = "ManageBossKey"
	hotkey.text = "修改快捷键"
	hotkey.theme_type_variation = "JournalSecondary"
	hotkey.custom_minimum_size = Vector2(116, 34)
	hotkey.focus_mode = Control.FOCUS_NONE
	hotkey.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hotkey.pressed.connect(func() -> void:
		app.boss_key_capture = hotkey
		app.boss_key.command("0 0")
		hotkey.text = "按下新快捷键 · Esc 取消"
		hotkey.grab_focus())
	boss_actions.add_child(hotkey)
	page_small(boss_actions, "恢复默认", func() -> void:
		m.state.settings.boss_key = app.BossKey.DEFAULT.duplicate()
		app.boss_key.configure(app.boss_binding())
		app.commit()
		center.open_page("settings"))

	var window_row := HBoxContainer.new()
	window_row.add_theme_constant_override("separation", 6)
	system_card.add_child(window_row)
	var min_btn := page_small(window_row, "最小化小院到任务栏", func() -> void:
		app.close_manage_center()
		app.hide_desktop())
	min_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var guide_btn := page_small(window_row, "重看新手引导", func() -> void:
		app.close_manage_center()
		app.s4_menu.guide())
	guide_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var quit_btn := page_action(system_card, "退出并保存", quit_game, false, false, 140.0)
	quit_btn.theme_type_variation = "JournalDanger"
	page_line(system_card, "最小化后从任务栏恢复。用老板键隐藏后，可按同一快捷键或点击托盘图标恢复。", 12, Kit.INK_MUTED)

func quit_game() -> void:
	app.close_manage_center()
	app.quit_game()

func settings_toggle(parent: Container, title: String, key: String, description: String,
		icon: String = "settings", tile: String = "tile_leaf", show_rule: bool = true) -> void:
	var m := model()
	var row: Container = Journal.settings_row(parent, title, description, icon, tile, false, show_rule)
	var check := CheckBox.new()
	check.name = "Setting_" + key
	check.button_pressed = bool(m.state.settings.get(key, false))
	check.text = ""
	check.custom_minimum_size = Vector2(54, 36)
	check.focus_mode = Control.FOCUS_NONE
	check.accessibility_name = title
	check.accessibility_description = description
	Journal.dress_toggle(check)
	row.add_child(check)
	check.toggled.connect(func(on: bool) -> void:
		if key == "camp_mute":
			app.set_audio_mute(key, on)
			app.notify("设置已更新")
			return
		m.state.settings[key] = on
		app.commit("设置已更新")
		if key == "large_text":
			app.refresh_text_size()
			center.open_page(center.page_id)
		elif key in ["topmost", "compatibility"]:
			center.window.always_on_top = m.state.settings.topmost
			app.apply_mode())

func clock(seconds: float) -> String:
	var value := ceili(seconds)
	return "%d:%02d" % [value / 60, value % 60]
