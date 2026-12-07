extends RefCounted
## Textures and opt-in controls for 小院手账. The caller owns values and actions.

const MAP := "res://data/s8_cute_ui.json"
const SIDES := [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]
const STATES := ["normal", "hover", "pressed", "disabled"]
const INK := Color("4a3221")
const FOCUS := Color("355c38")

static var _entries: Dictionary
static var _textures: Dictionary
static var _styles: Dictionary
static var _blank: ImageTexture

class JournalCloseButton extends Button:
	var tooltip_skin: Callable

	func _make_custom_tooltip(for_text: String) -> Object:
		var caption := Label.new()
		caption.text = for_text
		caption.theme_type_variation = "Meta"
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return tooltip_skin.call(caption)

static func entry(id: String) -> Dictionary:
	if _entries.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAP))
		if data is Dictionary:
			_entries = data
	return _entries.get(id, {})

static func texture(id: String) -> Texture2D:
	if not _textures.has(id):
		var spec := entry(id)
		if spec.is_empty():
			return null
		_textures[id] = ResourceLoader.load(spec.texture, "Texture2D")
	return _textures[id]

static func visible_size(id: String) -> Vector2:
	var spec := entry(id)
	var extent: Array = spec.get("visible", [24, 24])
	return Vector2(extent[0], extent[1])

## Cached style boxes are shared. Duplicate a box before changing its margins.
static func style(id: String) -> StyleBoxTexture:
	if _styles.has(id):
		return _styles[id]
	var source := texture(id)
	if source == null:
		return null
	var spec := entry(id)
	var box := StyleBoxTexture.new()
	box.texture = source
	for side in SIDES:
		box.set_texture_margin(side, spec.get("slice", [0, 0, 0, 0])[side])
		box.set_expand_margin(side, spec.get("pad", [0, 0, 0, 0])[side])
		box.set_content_margin(side, spec.get("content", [0, 0, 0, 0])[side])
	if spec.get("tile", false):
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	_styles[id] = box
	return box

static func apply_surface(panel: Control, id: String, theme_slot: StringName = &"panel") -> void:
	var skin := style(id)
	if skin != null:
		panel.add_theme_stylebox_override(theme_slot, skin)

static func focus_ring(radius: int = 8) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = FOCUS
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(0)
	return box

static func install(theme: Theme) -> void:
	if theme.has_meta(&"journal_ui"):
		return
	theme.set_meta(&"journal_ui", true)
	for row in [
		["JournalPrimaryAction", "PrimaryAction", "btn_primary", Color("fff9e9")],
		["JournalArcadeCTA", "ArcadeCTA", "btn_cta", Color("fff9e9")],
		["JournalSecondary", "ManageButton", "btn_secondary", INK],
		["JournalClose", "Button", "btn_close", INK],
		["JournalRound", "Button", "btn_round_secondary", INK],
	]:
		var name: String = row[0]
		theme.set_type_variation(name, row[1])
		for state in STATES:
			var id: String = row[2] + "_" + state
			if row[2] == "btn_close" and state == "disabled":
				id = "btn_close_normal"
			var box := style(id)
			if row[2] == "btn_close" and state == "disabled":
				box = box.duplicate() as StyleBoxTexture
				box.modulate_color = Color(.69, .65, .58, .66)
			theme.set_stylebox(state, name, box)
		theme.set_stylebox("hover_pressed", name, theme.get_stylebox("pressed", name))
		theme.set_stylebox("focus", name, focus_ring(12))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			theme.set_color(state, name, row[3])
		theme.set_color("font_disabled_color", name, Color("5d5042"))
	for row in [
		["JournalAccent", "ManageButton", "btn_accent", Color("fff9e9")],
		["JournalDanger", "ManageButton", "btn_danger", Color("7d3427")],
		["JournalRoundPrimary", "Button", "btn_round_primary", INK],
	]:
		var accent_name: String = row[0]
		theme.set_type_variation(accent_name, row[1])
		for state in STATES:
			theme.set_stylebox(state, accent_name, style(row[2] + "_" + state))
		theme.set_stylebox("hover_pressed", accent_name, theme.get_stylebox("pressed", accent_name))
		theme.set_stylebox("focus", accent_name, focus_ring(14))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			theme.set_color(state, accent_name, row[3])
		theme.set_color("font_disabled_color", accent_name, Color("9a8b75"))
	theme.set_type_variation("JournalTab", "Button")
	for state in ["normal", "disabled"]:
		theme.set_stylebox(state, "JournalTab", style("tab_inactive"))
	theme.set_stylebox("hover", "JournalTab", style("tab_hover"))
	for state in ["pressed", "hover_pressed"]:
		theme.set_stylebox(state, "JournalTab", style("tab_active"))
	theme.set_stylebox("focus", "JournalTab", focus_ring())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, "JournalTab", INK)
	theme.set_type_variation("JournalKeycap", "ManageButton")
	theme.set_stylebox("normal", "JournalKeycap", style("keycap"))
	for state in ["pressed", "hover_pressed"]:
		theme.set_stylebox(state, "JournalKeycap", style("keycap_recording"))
	theme.set_stylebox("focus", "JournalKeycap", focus_ring())

static func close_button(action: Callable) -> Button:
	var control := JournalCloseButton.new()
	control.tooltip_skin = anchored_tooltip
	control.set_meta(&"journal_tooltip", true)
	control.name = "JournalClose"
	control.theme_type_variation = "JournalClose"
	control.custom_minimum_size = visible_size("btn_close_normal")
	control.tooltip_text = "关闭"
	control.accessibility_name = control.tooltip_text
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.pressed.connect(action)
	return control

static func fixed_art(id: String, extent: Vector2 = Vector2.ZERO) -> Panel:
	var part := Panel.new()
	part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	part.custom_minimum_size = visible_size(id) if extent == Vector2.ZERO else extent
	apply_surface(part, id)
	return part

static func settings_row(parent: Container, title: String, description: String, icon: String, tile: String, stacked: bool = false) -> Container:
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 5)
	block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(block)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	block.add_child(row)
	var plate := fixed_art(tile)
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(plate)
	var glyph := TextureRect.new()
	glyph.texture = texture(icon)
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon.begins_with("mono/"):
		glyph.modulate = INK
	plate.add_child(glyph)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glyph.offset_left = 6
	glyph.offset_right = -6
	glyph.offset_top = 6
	glyph.offset_bottom = -6
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(copy)
	var heading := Label.new()
	heading.text = title
	heading.theme_type_variation = "SectionTitle"
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(heading)
	if not description.is_empty():
		var detail := Label.new()
		detail.text = description
		detail.theme_type_variation = "Meta"
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		copy.add_child(detail)
	var rail := fixed_art("rule_dashed", Vector2(1, visible_size("rule_dashed").y))
	rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	block.add_child(rail)
	if not stacked:
		return row
	var inline := VBoxContainer.new()
	inline.add_theme_constant_override("separation", 6)
	block.add_child(inline)
	block.move_child(inline, 1)
	return inline

static func dress_toggle(control: CheckBox) -> void:
	if _blank == null:
		_blank = ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	for icon in ["checked", "unchecked", "checked_disabled", "unchecked_disabled"]:
		control.add_theme_icon_override(icon, _blank)
	var blank_style := StyleBoxEmpty.new()
	blank_style.content_margin_left = 8
	blank_style.content_margin_right = 58
	for state in STATES + ["hover_pressed"]:
		control.add_theme_stylebox_override(state, blank_style)
	control.add_theme_stylebox_override("focus", focus_ring())
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	control.custom_minimum_size.y = 42
	control.draw.connect(func():
		var id := "toggle_on" if control.button_pressed else "toggle_off"
		if control.disabled:
			id += "_disabled"
		elif control.is_hovered():
			id += "_hover"
		var extent := visible_size(id)
		control.draw_style_box(style(id), Rect2(Vector2(control.size.x - extent.x - 4, (control.size.y - extent.y) * .5), extent)))

static func dress_slider(control: HSlider) -> void:
	var track := style("slider_track").duplicate() as StyleBoxTexture
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	control.add_theme_stylebox_override("slider", track)
	control.add_theme_stylebox_override("grabber_area", style("slider_fill"))
	control.add_theme_stylebox_override("grabber_area_highlight", style("slider_fill"))
	var normal := texture("slider_knob")
	var hover := texture("slider_knob_hover")
	var pressed := texture("slider_knob_pressed")
	control.add_theme_icon_override("grabber", normal)
	control.add_theme_icon_override("grabber_highlight", hover)
	control.add_theme_icon_override("grabber_disabled", normal)
	control.drag_started.connect(func():
		control.add_theme_icon_override("grabber", pressed)
		control.add_theme_icon_override("grabber_highlight", pressed))
	control.drag_ended.connect(func(_changed: bool):
		control.add_theme_icon_override("grabber", normal)
		control.add_theme_icon_override("grabber_highlight", hover))
	var outline := focus_ring()
	control.draw.connect(func():
		if control.has_focus():
			control.draw_style_box(outline, Rect2(Vector2.ZERO, control.size)))

static func dress_scroll(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	var track := style("scroll_track").duplicate() as StyleBoxTexture
	track.content_margin_left = 4
	track.content_margin_right = 4
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	bar.add_theme_stylebox_override("grabber", style("scroll_grabber"))
	bar.add_theme_stylebox_override("grabber_highlight", style("scroll_grabber_hover"))
	bar.add_theme_stylebox_override("grabber_pressed", style("scroll_grabber_hover"))

## Place above an anchor within the caller's own surface. Native tooltips keep
## their separate window and placement rules.
static func anchored_tooltip(content: Control) -> VBoxContainer:
	var group := VBoxContainer.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_theme_constant_override("separation", 0)
	var paper := PanelContainer.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skin := style("panel_tooltip").duplicate() as StyleBoxTexture
	for side in SIDES:
		skin.set_expand_margin(side, 0)
	paper.add_theme_stylebox_override("panel", skin)
	group.add_child(paper)
	paper.add_child(content)
	var tail := fixed_art("tooltip_tail_down")
	tail.name = "JournalTooltipTail"
	tail.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	group.add_child(tail)
	return group
