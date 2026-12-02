extends Control
## S6 Third-stage A: the garden management centre.
##
## A 900x640 workspace that lives in its own native window, independent from
## the small garden window. The garden keeps rendering, growing and caring
## while this surface is open. Navigation and the mode footer stay fixed; only
## the page body scrolls.

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Pages = preload("res://scripts/garden_guard/s6_manage_pages.gd")
const DESIGN := Vector2(900, 640)

const PAGES := [
	{"id": "overview", "label": "小院总览", "icon": "s5_mode_garden"},
	{"id": "planting", "label": "种植与托管", "icon": "sprout_icon"},
	{"id": "storage", "label": "仓库与料理", "icon": "s5_camp_inventory_full"},
	{"id": "companions", "label": "伙伴与访客", "icon": "s5_mode_pet"},
	{"id": "wishes", "label": "心愿与收藏", "icon": "s5_camp_wish_done"},
	{"id": "shop", "label": "萝卜小铺", "icon": "supply_satchel"},
	{"id": "codex", "label": "图鉴与成就", "icon": "s3_badge_c01"},
	{"id": "settings", "label": "系统设置", "icon": "settings_button"},
]

var app: Node
var window: Window
var pages: RefCounted
var page_id := "overview"
var page_title: Label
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
	var paper := Kit.paper(Color("fdf4e2"), Color("8a6440"), 16, 1, 8)
	backdrop.add_theme_stylebox_override("panel", paper)
	add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	column.add_child(build_header())
	column.add_child(separator())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	column.add_child(body)
	body.add_child(build_nav())
	body.add_child(build_content())
	column.add_child(separator())
	column.add_child(build_footer())

func separator() -> HSeparator:
	var line := HSeparator.new()
	var style := StyleBoxLine.new()
	style.color = Color("dcc4a0")
	style.thickness = 1
	line.add_theme_stylebox_override("separator", style)
	line.custom_minimum_size.y = 1
	return line

func build_header() -> Control:
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 40
	header.add_theme_constant_override("separation", 12)
	var crest := TextureRect.new()
	crest.texture = app.art.texture("sprout_icon")
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.custom_minimum_size = Vector2(26, 26)
	crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(crest)
	page_title = Label.new()
	page_title.name = "ManageTitle"
	page_title.text = "小院总览"
	page_title.theme_type_variation = "HeroTitle"
	page_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(page_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(spacer)
	var purse := PanelContainer.new()
	var purse_style := Kit.paper(Color("f7e6c2"), Color("d3b183"), 10, 1)
	purse_style.content_margin_left = 8
	purse_style.content_margin_right = 8
	purse_style.content_margin_top = 3
	purse_style.content_margin_bottom = 3
	purse.add_theme_stylebox_override("panel", purse_style)
	purse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var purse_row := HBoxContainer.new()
	purse_row.add_theme_constant_override("separation", 6)
	purse.add_child(purse_row)
	var coin := TextureRect.new()
	coin.texture = Kit.coin_icon(24)
	coin.custom_minimum_size = Vector2(20, 20)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	purse_row.add_child(coin)
	wallet = Label.new()
	wallet.name = "ManageWallet"
	wallet.text = "0"
	wallet.theme_type_variation = "BigNumber"
	wallet.add_theme_color_override("font_color", Kit.COIN_INK)
	purse_row.add_child(wallet)
	header.add_child(purse)
	var minimize := Button.new()
	minimize.name = "ManageMinimize"
	minimize.text = "−"
	minimize.theme_type_variation = "QuietIcon"
	minimize.custom_minimum_size = Vector2(34, 34)
	minimize.add_theme_font_size_override("font_size", 24)
	minimize.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	minimize.tooltip_text = "最小化到任务栏"
	minimize.pressed.connect(func() -> void: app.minimize_window(window))
	header.add_child(minimize)
	var close := Button.new()
	close.name = "ManageClose"
	close.text = "×"
	close.theme_type_variation = "QuietIcon"
	close.custom_minimum_size = Vector2(34, 34)
	close.add_theme_font_size_override("font_size", 24)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.tooltip_text = "关闭管理中心 · 回到小院（Esc）"
	close.pressed.connect(func() -> void: app.close_manage_center())
	header.add_child(close)
	return header

func build_nav() -> Control:
	var panel := PanelContainer.new()
	nav_panel = panel
	panel.custom_minimum_size.x = 186
	var nav_style := Kit.paper(Color("f6ead4"), Color("dcc4a0"), 13, 1)
	nav_style.set_content_margin_all(9)
	panel.add_theme_stylebox_override("panel", nav_style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	panel.add_child(column)
	for entry in PAGES:
		var button := Button.new()
		button.name = "Nav_" + String(entry.id)
		button.text = entry.label
		button.theme_type_variation = "ManageButton"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 40
		button.icon = app.art.texture(entry.icon)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 22)
		button.toggle_mode = true
		var selected_style := theme.get_stylebox("pressed", "ManageButton").duplicate() as StyleBoxFlat
		selected_style.bg_color = Color("526840")
		selected_style.border_color = Color("384d30")
		button.add_theme_stylebox_override("pressed", selected_style)
		button.add_theme_stylebox_override("hover_pressed", selected_style)
		button.add_theme_color_override("font_pressed_color", Color("fff7df"))
		button.add_theme_color_override("font_hover_pressed_color", Color("fff7df"))
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(func() -> void: open_page(String(entry.id)))
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 6)
		pad.add_theme_constant_override("margin_right", 4)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(pad)
		pad.add_child(button)
		nav_buttons[String(entry.id)] = button
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	var hint := Label.new()
	hint.text = "萝卜小院"
	hint.theme_type_variation = "Meta"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 160
	var hint_pad := MarginContainer.new()
	for side in ["left", "right"]:
		hint_pad.add_theme_constant_override("margin_" + side, 8)
	hint_pad.add_child(hint)
	column.add_child(hint_pad)
	return panel

func build_content() -> Control:
	body_host = PanelContainer.new()
	body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body_style := Kit.paper(Color("fffaf0"), Color("e0cbaa"), 13, 1)
	body_style.content_margin_left = 16
	body_style.content_margin_right = 12
	body_style.content_margin_top = 14
	body_style.content_margin_bottom = 12
	body_host.add_theme_stylebox_override("panel", body_style)
	scroll = ScrollContainer.new()
	scroll.name = "ManageScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_host.add_child(scroll)
	shop_slot = PanelContainer.new()
	shop_slot.name = "ManageShopSlot"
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
	for entry in [["塔防主线", "s5_mode_main", func() -> void: app.switch_mode("main")],
			["游乐园", "s5_camp_ball", func() -> void: app.close_manage_center(); app.s4_menu.play_menu()],
			["桌宠模式", "s5_mode_pet", func() -> void: app.switch_mode("pet")],
			["打字模式", "", func() -> void: app.switch_mode("typing")]]:
		var button := Button.new()
		button.text = entry[0]
		button.theme_type_variation = "ManageButton"
		button.custom_minimum_size = Vector2(116, 42)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.tooltip_text = "切换到" + String(entry[0])
		if not String(entry[1]).is_empty():
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.icon = app.art.texture(entry[1])
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 18)
		button.pressed.connect(entry[2])
		footer.add_child(button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(spacer)
	var back := Button.new()
	back.name = "ManageBack"
	back.text = "返回小院"
	back.theme_type_variation = "PrimaryAction"
	back.custom_minimum_size = Vector2(150, 38)
	back.focus_mode = Control.FOCUS_NONE
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back.tooltip_text = "关闭管理中心，小院保持原位与大小"
	back.pressed.connect(func() -> void: app.close_manage_center())
	footer.add_child(back)
	return footer

func open_page(id: String, plot_index: int = -1) -> void:
	if not nav_buttons.has(id):
		id = "overview"
	page_id = id
	for key in nav_buttons:
		nav_buttons[key].set_pressed_no_signal(key == id)
	var label := "小院总览"
	for entry in PAGES:
		if String(entry.id) == id:
			label = String(entry.label)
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
	clear_page()

# ---------------------------------------------------------------- page kit

func text_step() -> int:
	return 2 if app.model.state.settings.large_text else 0

func section(parent: Container, title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	parent.add_child(column)
	var heading := Label.new()
	heading.text = title
	heading.theme_type_variation = "SectionTitle"
	column.add_child(heading)
	var line := separator()
	column.add_child(line)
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
		tint: Color = Color("fff9eb"), padding: int = 12) -> VBoxContainer:
	var surface := PanelContainer.new()
	surface.set_meta("menu_card", true)
	surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surface.add_theme_stylebox_override("panel", Kit.paper(tint, Color("ddc7a6"), 12, 1))
	var pad := MarginContainer.new()
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, padding + 2)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, padding)
	surface.add_child(pad)
	parent.add_child(surface)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	pad.add_child(column)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 6)
	column.add_child(heading)
	if icon != null:
		var image := TextureRect.new()
		image.texture = icon
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2(30, 30)
		image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heading.add_child(image)
	var label := Label.new()
	label.text = title
	label.theme_type_variation = "CardTitle"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	button.theme_type_variation = "PrimaryAction" if primary else "ManageButton"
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
	meter.custom_minimum_size.y = height
	var track := StyleBoxFlat.new()
	track.bg_color = Color("e6d5b8")
	track.set_corner_radius_all(int(height * .5))
	var inner := track.duplicate() as StyleBoxFlat
	inner.bg_color = fill
	meter.add_theme_stylebox_override("background", track)
	meter.add_theme_stylebox_override("fill", inner)
	parent.add_child(meter)
	return meter

func small_button(parent: Container, label: String, handler: Callable, disabled: bool = false) -> Button:
	var button := Button.new()
	button.text = label
	button.theme_type_variation = "ManageButton"
	button.custom_minimum_size = Vector2(0, 30)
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
	var style := Kit.pill(tint, Color("d3b78d"), 8)
	style.content_margin_left = 8
	style.content_margin_right = 8
	pill.add_theme_stylebox_override("normal", style)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(pill)
	return pill

