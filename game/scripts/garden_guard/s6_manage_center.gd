extends Control
## S6 Third-stage A: the garden management centre.
##
## A 900x640 workspace that lives in its own native window, independent from
## the small garden window. The garden keeps rendering, growing and caring
## while this surface is open. Navigation and the mode footer stay fixed; only
## the page body scrolls.

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Journal = Kit.Journal
const Pages = preload("res://scripts/garden_guard/s6_manage_pages.gd")
const CrispBox = preload("res://scripts/garden_guard/s6_crisp_box.gd")
const YardArt = preload("res://scripts/garden_guard/s6_yard_art.gd")
const DESIGN := Vector2(900, 640)
## 卡片与小标题的四种底色：叶绿、麦黄、玫红、天蓝。
const TONES := {
	"leaf": [Color("eef6dc"), Color("a9c886")],
	"wheat": [Color("fdf0cf"), Color("e3bd78")],
	"rose": [Color("fde8e3"), Color("e6aaa0")],
	"sky": [Color("e4f2f3"), Color("9cc5cd")],
}
const SECTION_TONES := {"paw": "wheat", "heart": "rose", "bell": "sky", "sickle": "leaf", "bowl": "wheat",
	"trophy": "wheat", "book": "sky", "camera": "sky", "shop": "rose"}

const PAGES := [
	{"id": "overview", "label": "小院总览", "icon": "house"},
	{"id": "planting", "label": "种植与托管", "icon": "sprout"},
	{"id": "storage", "label": "仓库与料理", "icon": "bowl"},
	{"id": "companions", "label": "伙伴与访客", "icon": "paw"},
	{"id": "wishes", "label": "心愿与收藏", "icon": "heart"},
	{"id": "shop", "label": "装扮商城", "icon": "shop"},
	{"id": "codex", "label": "图鉴与成就", "icon": "trophy"},
	{"id": "settings", "label": "设置", "icon": "settings"},
]

var app: Node
var window: Window
var pages: RefCounted
var page_id := "overview"
var page_title: Label
var title_icon: TextureRect
var nav_fonts: Array[Font] = []
var wallet: Label
var nav_buttons: Dictionary = {}
var content: VBoxContainer
var scroll: ScrollContainer
var body_host: PanelContainer
var nav_panel: PanelContainer
var footer: HBoxContainer
var tick_hooks: Array = []
var built := false
var shop_host: Control
var shop_slot: PanelContainer
var shown_wallet := -1

func setup(controller: Node, host_window: Window) -> void:
	app = controller
	window = host_window
	pages = Pages.new(self)
	name = "ManageCenter"
	theme = app.ui_theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	build()
	open_page("overview")

func build() -> void:
	if built:
		return
	built = true
	var backdrop := Panel.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	Journal.apply_surface(backdrop, "panel_paper")
	add_child(backdrop)
	# 顶栏是一幅小院远景，标题牌、钱袋和窗口按钮都摆在这幅画上。
	var banner := TextureRect.new()
	banner.name = "Banner"
	banner.texture = YardArt.texture("centre_banner")
	banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner.offset_left = 8
	banner.offset_right = -8
	banner.offset_top = 7
	banner.offset_bottom = 83

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)

	column.add_child(build_header())
	var turf := Control.new()
	turf.custom_minimum_size.y = 8
	turf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(turf)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	column.add_child(body)
	body.add_child(build_nav())
	body.add_child(build_content())
	column.add_child(separator())
	column.add_child(build_footer())

func separator() -> Control:
	var line := Panel.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size.y = 4
	line.add_theme_stylebox_override("panel", Journal.style("rule_dotted"))
	return line

func icon_plate(id: String, tile: String, extent: Vector2, glyph_inset: int = 7) -> Panel:
	var plate := Journal.fixed_art(tile, extent)
	var glyph := TextureRect.new()
	glyph.texture = Journal.texture(id)
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if id.begins_with("mono/"):
		glyph.modulate = Kit.INK
	plate.add_child(glyph)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glyph.offset_left = glyph_inset
	glyph.offset_right = -glyph_inset
	glyph.offset_top = glyph_inset
	glyph.offset_bottom = -glyph_inset
	return plate

func build_header() -> Control:
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 54
	header.add_theme_constant_override("separation", 10)
	var plaque := PanelContainer.new()
	plaque.name = "TitlePlaque"
	plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plaque.add_theme_stylebox_override("panel", CrispBox.make(YardArt.texture("title_plaque"),
		Vector4(44, 42, 44, 50), Vector4(2, 2, 2, 5), Vector4(13, 4, 20, 6)))
	header.add_child(plaque)
	var plaque_row := HBoxContainer.new()
	plaque_row.add_theme_constant_override("separation", 7)
	plaque.add_child(plaque_row)
	title_icon = glyph("color/sprout", Vector2(26, 26))
	plaque_row.add_child(title_icon)
	page_title = Label.new()
	page_title.name = "ManageTitle"
	page_title.text = "小院总览"
	page_title.theme_type_variation = "HeroTitle"
	page_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	page_title.add_theme_font_size_override("font_size", 22 + text_step())
	plaque_row.add_child(page_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(spacer)
	var purse := PanelContainer.new()
	var purse_style := Journal.style("res_slot").duplicate() as StyleBoxTexture
	purse_style.content_margin_left = 10
	purse_style.content_margin_right = 16
	purse_style.content_margin_top = 4
	purse_style.content_margin_bottom = 4
	purse.add_theme_stylebox_override("panel", purse_style)
	purse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var purse_row := HBoxContainer.new()
	purse_row.add_theme_constant_override("separation", 6)
	purse.add_child(purse_row)
	var coin := TextureRect.new()
	coin.texture = Journal.texture("color/coin")
	coin.custom_minimum_size = Vector2(22, 22)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	purse_row.add_child(coin)
	wallet = Label.new()
	wallet.name = "ManageWallet"
	wallet.text = "0"
	wallet.theme_type_variation = "BigNumber"
	wallet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wallet.add_theme_color_override("font_color", Kit.COIN_INK)
	purse_row.add_child(wallet)
	header.add_child(purse)
	var minimize := Button.new()
	minimize.name = "ManageMinimize"
	Journal.round_button(minimize, "color/minus", 18)
	minimize.custom_minimum_size = Journal.visible_size("btn_round_secondary_normal")
	minimize.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	minimize.tooltip_text = "最小化到任务栏"
	minimize.accessibility_name = minimize.tooltip_text
	minimize.pressed.connect(func() -> void: app.minimize_window(window))
	header.add_child(minimize)
	var close := Journal.close_button(func() -> void: app.close_manage_center())
	close.name = "ManageClose"
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(close)
	return header

func build_nav() -> Control:
	var panel := PanelContainer.new()
	nav_panel = panel
	panel.custom_minimum_size.x = 186
	var nav_style := Journal.style("panel_well").duplicate() as StyleBoxTexture
	nav_style.content_margin_left = 8
	nav_style.content_margin_right = 8
	nav_style.content_margin_top = 9
	nav_style.content_margin_bottom = 9
	panel.add_theme_stylebox_override("panel", nav_style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	panel.add_child(column)
	nav_fonts = [Kit.font(app.ui_theme.default_font, .25), Kit.font(app.ui_theme.default_font, .8)]
	var quiet := StyleBoxEmpty.new()
	quiet.set_content_margin(SIDE_LEFT, 12)
	quiet.set_content_margin(SIDE_RIGHT, 12)
	quiet.set_content_margin(SIDE_TOP, 6)
	quiet.set_content_margin(SIDE_BOTTOM, 6)
	var selected_style := Journal.style("btn_primary_normal").duplicate() as StyleBoxTexture
	selected_style.content_margin_left = 12
	selected_style.content_margin_right = 12
	selected_style.content_margin_top = 6
	selected_style.content_margin_bottom = 6
	for entry in PAGES:
		var button := Button.new()
		button.name = "Nav_" + String(entry.id)
		button.text = String(entry.label)
		button.theme_type_variation = "ManageButton"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 38
		button.add_theme_stylebox_override("normal", quiet)
		button.add_theme_stylebox_override("disabled", quiet)
		button.add_theme_stylebox_override("hover", Journal.style("tab_hover"))
		button.icon = Journal.texture("color/" + String(entry.icon))
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 22)
		button.toggle_mode = true
		button.add_theme_stylebox_override("pressed", selected_style)
		button.add_theme_stylebox_override("hover_pressed", selected_style)
		button.add_theme_color_override("font_pressed_color", Color("fff7df"))
		button.add_theme_color_override("font_hover_pressed_color", Color("fff7df"))
		button.add_theme_color_override("icon_pressed_color", Color.WHITE)
		button.add_theme_color_override("icon_hover_pressed_color", Color.WHITE)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(func() -> void: open_page(String(entry.id)))
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 2)
		pad.add_theme_constant_override("margin_right", 2)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(pad)
		pad.add_child(button)
		nav_buttons[String(entry.id)] = button
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 6)
	var rabbit := TextureRect.new()
	rabbit.texture = app.art.portrait(app.model.state.camp.selected_companion_id)
	rabbit.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rabbit.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rabbit.custom_minimum_size = Vector2(32, 32)
	rabbit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rabbit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_row.add_child(rabbit)
	var hint := Label.new()
	hint.text = "萝卜小院 · 管理中心"
	hint.theme_type_variation = "Meta"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 130
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_row.add_child(hint)
	var hint_pad := MarginContainer.new()
	for side in ["left", "right"]:
		hint_pad.add_theme_constant_override("margin_" + side, 4)
	hint_pad.add_child(hint_row)
	column.add_child(hint_pad)
	return panel

func tone_box(tone: String, radius: int = 14, padding: Vector4 = Vector4(12, 10, 12, 12)) -> StyleBoxFlat:
	var pair: Array = TONES.get(tone, TONES.leaf)
	var box := StyleBoxFlat.new()
	box.bg_color = pair[0]
	box.border_color = pair[1]
	box.set_border_width_all(2)
	box.border_width_bottom = 4
	box.set_corner_radius_all(radius)
	box.corner_detail = 10
	box.content_margin_left = padding.x
	box.content_margin_top = padding.y
	box.content_margin_right = padding.z
	box.content_margin_bottom = padding.w
	return box

func build_content() -> Control:
	body_host = PanelContainer.new()
	body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body_style := Journal.style("panel_paper").duplicate() as StyleBoxTexture
	body_style.content_margin_left = 16
	body_style.content_margin_right = 10
	body_style.content_margin_top = 14
	body_style.content_margin_bottom = 12
	body_host.add_theme_stylebox_override("panel", body_style)
	scroll = ScrollContainer.new()
	scroll.name = "ManageScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_host.add_child(scroll)
	Journal.dress_scroll(scroll)
	shop_slot = PanelContainer.new()
	shop_slot.name = "ManageShopSlot"
	shop_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_slot.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	shop_slot.hide()
	body_host.add_child(shop_slot)
	content = VBoxContainer.new()
	content.name = "ManageBody"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	var content_margin := MarginContainer.new()
	content_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_margin.add_theme_constant_override("margin_right", 8)
	scroll.add_child(content_margin)
	content_margin.add_child(content)
	return body_host

func build_footer() -> Control:
	footer = HBoxContainer.new()
	footer.name = "ManageFooter"
	footer.custom_minimum_size.y = 42
	footer.add_theme_constant_override("separation", 8)
	for entry in [["主战场", "color/sword", func() -> void: app.switch_mode("main")],
			["游乐园", "color/gamepad", func() -> void: app.close_manage_center(); app.s4_menu.play_menu()],
			["桌宠模式", "color/paw", func() -> void: app.switch_mode("pet")],
			["打字模式", "color/keyboard", func() -> void: app.switch_mode("typing")]]:
		var button := Button.new()
		button.text = entry[0]
		button.theme_type_variation = "JournalSecondary"
		button.custom_minimum_size = Vector2(116, 40)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.tooltip_text = "切换到" + String(entry[0])
		button.accessibility_name = button.tooltip_text
		Journal.attach_centered_icon(button, String(entry[1]), 17, 6, Color.WHITE, "btn_secondary")
		button.pressed.connect(entry[2])
		footer.add_child(button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(spacer)
	var quit := Button.new()
	quit.name = "ManageQuit"
	quit.text = "退出游戏"
	quit.theme_type_variation = "JournalDanger"
	Journal.attach_centered_icon(quit, "color/exit", 17, 6, Color("7d3427"), "btn_danger")
	quit.custom_minimum_size = Vector2(118, 40)
	quit.focus_mode = Control.FOCUS_NONE
	quit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	quit.tooltip_text = "保存进度并退出游戏"
	quit.accessibility_name = quit.tooltip_text
	quit.pressed.connect(func() -> void: app.quit_game())
	footer.add_child(quit)
	var back := Button.new()
	back.name = "ManageBack"
	back.text = "返回小院"
	back.theme_type_variation = "JournalPrimaryAction"
	Journal.attach_centered_icon(back, "mono/house", 18, 7, Color("fff9e9"), "btn_primary")
	back.custom_minimum_size = Vector2(138, 40)
	back.focus_mode = Control.FOCUS_NONE
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back.tooltip_text = "关闭管理中心，小院保持原位与大小"
	back.accessibility_name = back.tooltip_text
	back.pressed.connect(func() -> void: app.close_manage_center())
	footer.add_child(back)
	return footer

func open_page(id: String, plot_index: int = -1) -> void:
	if not nav_buttons.has(id):
		id = "overview"
	page_id = id
	for key in nav_buttons:
		nav_buttons[key].set_pressed_no_signal(key == id)
		nav_buttons[key].add_theme_font_override("font", nav_fonts[1 if key == id else 0])
		nav_buttons[key].add_theme_font_size_override("font_size", 15 + text_step())
	page_title.add_theme_font_size_override("font_size", 22 + text_step())
	var label := "小院总览"
	for entry in PAGES:
		if String(entry.id) == id:
			label = String(entry.label)
			title_icon.texture = Journal.texture("color/" + String(entry.icon))
	page_title.text = label
	scroll.visible = id != "shop"
	shop_slot.visible = id == "shop"
	clear_page()
	scroll.scroll_vertical = 0
	pages.build(id)
	if id == "planting" and plot_index >= 0:
		pages.locate_plot(plot_index)
	refresh()

func clear_page() -> void:
	tick_hooks.clear()
	shop_host = null
	for child in shop_slot.get_children():
		shop_slot.remove_child(child)
		child.queue_free()
	pages.plot_widgets.clear()
	pages.overview_refs.clear()
	if content == null:
		return
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()

func refresh() -> void:
	if not built:
		return
	var coins: int = app.model.state.profile.coins
	if shown_wallet != coins:
		shown_wallet = coins
		wallet.text = app.model.Economy.format(coins)
	for hook in tick_hooks:
		if hook.is_valid():
			hook.call()
	if page_id == "overview":
		pages.refresh_overview()

func tick() -> void:
	refresh()

func close_center() -> void:
	pages.last_visit_note.clear()
	clear_page()

# ---------------------------------------------------------------- page kit

func text_step() -> int:
	return 2 if app.model.state.settings.large_text else 0

func glyph(id: String, extent: Vector2, ink: bool = false) -> TextureRect:
	var image := TextureRect.new()
	image.texture = Journal.texture(id)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = extent
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ink or id.begins_with("mono/"):
		image.modulate = Kit.INK
	return image

func section(parent: Container, title: String, icon: String = "") -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	parent.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 7)
	column.add_child(head)
	var ribbon := PanelContainer.new()
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_theme_stylebox_override("panel", tone_box(SECTION_TONES.get(icon, "leaf"), 12, Vector4(9, 2, 13, 4)))
	head.add_child(ribbon)
	var ribbon_row := HBoxContainer.new()
	ribbon_row.add_theme_constant_override("separation", 6)
	ribbon.add_child(ribbon_row)
	if not icon.is_empty():
		ribbon_row.add_child(glyph("color/" + icon, Vector2(20, 20)))
	var heading := Label.new()
	heading.text = title
	heading.theme_type_variation = "SectionTitle"
	ribbon_row.add_child(heading)
	var rail := Panel.new()
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.custom_minimum_size = Vector2(1, 4)
	rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rail.add_theme_stylebox_override("panel", Journal.style("rule_dotted"))
	head.add_child(rail)
	return column

func grid(parent: Container, columns: int) -> GridContainer:
	var node := GridContainer.new()
	node.columns = maxi(1, columns)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_theme_constant_override("h_separation", 10)
	node.add_theme_constant_override("v_separation", 10)
	parent.add_child(node)
	return node

func card(parent: Container, title: String, detail: String = "", icon: Texture2D = null,
		tint: Color = Color("fff9eb"), padding: int = 12, journal_id: String = "panel_card") -> VBoxContainer:
	var surface := PanelContainer.new()
	surface.set_meta("menu_card", true)
	surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var resolved_id := journal_id
	if resolved_id == "panel_card":
		if tint == Color("edf1dd") or tint == Color("e7edce") or tint == Kit.LEAF_SOFT:
			resolved_id = "panel_card_selected"
		elif tint == Color("faf2e5") or tint == Color("f7e7cc"):
			resolved_id = "panel_card_hover"
	Journal.apply_surface(surface, resolved_id)
	var pad := MarginContainer.new()
	# 卡片贴图自带一圈内容边距，这里只补差值，避免双层留白把标题挤到换行。
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, maxi(0, padding - 8))
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, maxi(0, padding - 9))
	surface.add_child(pad)
	parent.add_child(surface)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	pad.add_child(column)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	column.add_child(heading)
	if icon != null:
		var plate := Journal.fixed_art("tile_wheat", Vector2(46, 46))
		var image := TextureRect.new()
		image.texture = icon
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(image)
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		image.offset_left = 6
		image.offset_right = -6
		image.offset_top = 6
		image.offset_bottom = -6
		heading.add_child(plate)
	var label := Label.new()
	label.text = title
	label.theme_type_variation = "CardTitle"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(label)
	if not detail.is_empty():
		line(column, detail, 14, Kit.INK_SOFT)
	return column

func line(parent: Container, value: String, size: int = 14, ink: Color = Kit.INK_SOFT) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size + text_step())
	label.add_theme_color_override("font_color", ink)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func action(parent: Container, label: String, handler: Callable, primary: bool = false,
		disabled: bool = false, minimum: float = 0.0) -> Button:
	var button := Button.new()
	button.text = label
	button.theme_type_variation = "JournalPrimaryAction" if primary else "JournalSecondary"
	button.custom_minimum_size = Vector2(minimum, 42 if primary else 38)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.disabled = disabled
	button.tooltip_text = label
	button.pressed.connect(handler)
	parent.add_child(button)
	return button

func row(parent: Container, separation: int = 8) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation", separation)
	parent.add_child(node)
	return node

func bar(parent: Container, value: float, maximum: float, fill: Color = Color("8fae6a"), height: float = 9.0) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.max_value = maxf(1.0, maximum)
	meter.value = clampf(value, 0.0, meter.max_value)
	meter.show_percentage = false
	meter.custom_minimum_size.y = maxf(10.0, height + 1.0)
	var track := Journal.style("bar_track").duplicate() as StyleBoxTexture
	track.set_content_margin_all(0)
	var fill_id := "bar_fill_leaf"
	if fill == Kit.WHEAT or fill == Kit.GOLD or fill == Color("d9a35a"):
		fill_id = "bar_fill_gold"
	elif fill == Kit.ROSE or fill == Kit.CLAY:
		fill_id = "bar_fill_rose"
	var inner := Journal.style(fill_id).duplicate() as StyleBoxTexture
	inner.set_content_margin_all(0)
	meter.add_theme_stylebox_override("background", track)
	meter.add_theme_stylebox_override("fill", inner)
	parent.add_child(meter)
	return meter

func small_button(parent: Container, label: String, handler: Callable, disabled: bool = false) -> Button:
	var button := Button.new()
	button.text = label
	button.theme_type_variation = "JournalSecondary"
	button.custom_minimum_size = Vector2(0, 32)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.add_theme_font_size_override("font_size", 13 + text_step())
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.disabled = disabled
	button.pressed.connect(handler)
	parent.add_child(button)
	return button

func chip(parent: Container, value: String, tint: Color = Color("f2e6ce")) -> Label:
	var pill := Label.new()
	pill.text = value
	pill.add_theme_font_size_override("font_size", 12 + text_step())
	pill.add_theme_color_override("font_color", Kit.INK_SOFT)
	var pill_id := "pill_muted"
	if tint == Color("e6efd6") or tint == Kit.LEAF_SOFT:
		pill_id = "pill_leaf"
	elif tint == Color("f2e6ce"):
		pill_id = "pill_wheat"
	elif tint == Color("f9ead0"):
		pill_id = "pill_sky"
	pill.add_theme_stylebox_override("normal", Journal.style(pill_id))
	pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill.custom_minimum_size.y = 24
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(pill)
	return pill

