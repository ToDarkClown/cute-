extends VBoxContainer

signal spread_changed(index: int)
signal completed_pages_viewed(indices: Array[int])

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Collection = preload("res://scripts/garden_guard/s5_card_collection.gd")
const CardData = preload("res://scripts/card_pack/card_data.gd")
const CardView = preload("res://scripts/card_pack/card_view.gd")
const CardArt = preload("res://scripts/card_pack/card_art.gd")
const RarityReveal = preload("res://scripts/card_pack/rarity_reveal.gd")
const FontUI = preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
const PALETTES := {
	"arcade": {
		"cover": Color("2b2118"),
		"edge": Color("b58b42"),
		"paper": Color("302a22"),
		"ink": Color("f5e3bd"),
		"muted": Color("baa98b"),
		"binding": Color("30251b"),
	},
	"main": {
		"cover": Color("8c5d3c"),
		"edge": Color("c8a06d"),
		"paper": Color("fff8ea"),
		"ink": Color("4a3221"),
		"muted": Color("7d654d"),
		"binding": Color("6c4632"),
	},
	"companion": {
		"cover": Color("8c5d3c"),
		"edge": Color("c8a06d"),
		"paper": Color("fff8ea"),
		"ink": Color("4a3221"),
		"muted": Color("7d654d"),
		"binding": Color("6c4632"),
	},
}
const LEAVES_PER_SPREAD := 2
const TURN_HALF_TIME := 0.19

var spread := 0
var reduced_motion := false
var inspection_enabled := false
var large_text := false
var skin := "main"
var profile: Dictionary = {}
var guardian_order: Array = []
var portrait: Callable
var art_ref: RefCounted
var navigation: HBoxContainer

var _pages: Array
var _colors: Dictionary
var _book: Control
var _leaves: Array[Panel] = []
var _previous: Button
var _next: Button
var _summary: Label
var _turn: Tween
var _inspection: CanvasLayer
var _celebrated_here: Array[int] = []

func _ready() -> void:
	name = "CardDexBook"
	_colors = PALETTES[skin]
	_pages = Collection.dex_pages()
	spread = clampi(spread, 0, _spread_count() - 1)
	custom_minimum_size.y = 370 if skin == "companion" else 510
	add_theme_constant_override("separation", 8)

	_summary = _label("", 19, _colors.ink if skin == "arcade" else _colors.muted)
	_summary.name = "CardDexInfo"
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_summary)

	_book = _panel(_colors.cover, _colors.edge, 12, 3)
	_book.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_book)
	for side in LEAVES_PER_SPREAD:
		# Layered paper edges remain visible beneath the turning leaf.
		var edges := _panel(_colors.paper.darkened(0.16), _colors.edge, 6)
		_book.add_child(edges)
		_place_leaf(edges, side, 2.0)

	var seam := ColorRect.new()
	seam.color = _colors.binding
	seam.mouse_filter = MOUSE_FILTER_IGNORE
	_book.add_child(seam)
	seam.set_anchors_and_offsets_preset(PRESET_CENTER)
	seam.anchor_top = 0.0
	seam.anchor_bottom = 1.0
	seam.offset_left = -2.0
	seam.offset_right = 2.0
	seam.offset_top = 7.0
	seam.offset_bottom = -7.0
	seam.z_index = 3

	var nav := navigation
	if nav == null:
		nav = HBoxContainer.new()
		nav.alignment = BoxContainer.ALIGNMENT_CENTER
		nav.add_theme_constant_override("separation", 14)
		add_child(nav)
	_previous = _button("◀ 上一页", turn.bind(-1))
	_previous.name = "CardDexPrevious"
	nav.add_child(_previous)
	_next = _button("下一页 ▶", turn.bind(1))
	_next.name = "CardDexNext"
	nav.add_child(_next)
	if navigation != null:
		for button in [_previous, _next]:
			button.size_flags_horizontal = SIZE_EXPAND_FILL
			button.custom_minimum_size.y = 44
		nav.move_child(_previous, 0)
		nav.move_child(_next, 1)
	_show_spread(spread)
	get_window().visibility_changed.connect(_queue_completion_effect)

func _spread_count() -> int:
	return ceili(float(_pages.size()) / LEAVES_PER_SPREAD)

func turn(direction: int) -> void:
	var target := spread + direction
	if _turn != null or target < 0 or target >= _spread_count():
		return
	if reduced_motion:
		_show_spread(target)
		return

	_previous.disabled = true
	_next.disabled = true
	var incoming := _make_spread(target)
	var front_side := 1 if direction > 0 else 0
	var back_side := 1 - front_side
	var front := _leaves[front_side]
	var back := incoming[back_side]
	# The next sheet is uncovered on the departure side. The reverse face
	# swings across the binding over the stationary sheet on the other side.
	_book.move_child(incoming[front_side], front.get_index())
	back.hide()
	front.z_index = 2
	back.z_index = 2
	front.pivot_offset = Vector2(front.size.x if front_side == 0 else 0.0, front.size.y * 0.5)
	back.resized.connect(func() -> void:
		back.pivot_offset = Vector2(back.size.x if back_side == 0 else 0.0, back.size.y * 0.5))
	back.pivot_offset = Vector2(back.size.x if back_side == 0 else 0.0, back.size.y * 0.5)
	_turn = create_tween()
	_turn.tween_method(_curl.bind(front), 1.0, 0.0, TURN_HALF_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_turn.tween_callback(func() -> void:
		front.hide()
		_curl(0.0, back)
		back.show())
	_turn.tween_method(_curl.bind(back), 0.0, 1.0, TURN_HALF_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_turn.tween_callback(func() -> void:
		_turn = null
		back.z_index = 0
		_replace_spread(target, incoming))

func _curl(width: float, leaf: Panel) -> void:
	leaf.scale = Vector2(maxf(0.001, width), 1.0 + sin(width * PI) * 0.045)
	var shade := lerpf(0.66, 1.0, width)
	leaf.modulate = Color(shade, shade, shade)

func _show_spread(index: int) -> void:
	_replace_spread(index, _make_spread(index))

func _replace_spread(index: int, incoming: Array[Panel]) -> void:
	for leaf in _leaves:
		_book.remove_child(leaf)
		leaf.queue_free()
	var changed := spread != index
	spread = index
	_leaves = incoming
	_previous.disabled = spread == 0
	_next.disabled = spread == _spread_count() - 1
	var dex: Dictionary = profile.get("card_dex", {})
	var total := 0
	var owned := 0
	for page in _pages:
		total += page.size()
		owned += _owned_on_page(page, dex)
	var star := int(_pages[spread * LEAVES_PER_SPREAD][0].star)
	_summary.text = "%d 星卡牌   ·   %d / %d 页   ·   总收集 %d / %d" % [star, spread + 1, _spread_count(), owned, total]
	if changed:
		spread_changed.emit(spread)
	_queue_completion_effect()

func _queue_completion_effect() -> void:
	if is_inside_tree() and get_window().visible:
		_celebrate_completed_pages.call_deferred(spread)

func _celebrate_completed_pages(index: int) -> void:
	if not is_inside_tree() or index != spread or _turn != null or not get_window().visible:
		return
	if _leaves.any(func(leaf: Panel) -> bool: return leaf.size.x < 64.0 or leaf.size.y < 64.0):
		return
	var dex: Dictionary = profile.get("card_dex", {})
	var seen: Array = profile.get("card_dex_completed_seen", [])
	var newly_visible: Array[int] = []
	for side in _leaves.size():
		var page_index := index * LEAVES_PER_SPREAD + side
		if page_index in seen or page_index in _celebrated_here or not Collection.page_complete(_pages[page_index], dex):
			continue
		newly_visible.append(page_index)
	if newly_visible.is_empty():
		return
	_celebrated_here.append_array(newly_visible)
	completed_pages_viewed.emit(newly_visible)
	for page_index in newly_visible:
		var leaf := _leaves[page_index % LEAVES_PER_SPREAD]
		var violet: Color = CardData.STAR_COLORS[3]
		if reduced_motion:
			leaf.add_theme_stylebox_override("panel", _style(_colors.paper, violet, 6, 3))
			continue
		var effect := RarityReveal.new()
		effect.name = "PageCompletionReveal"
		effect.z_index = 45
		leaf.add_child(effect)
		effect.finished.connect(effect.queue_free)
		effect.play(leaf.size * Vector2(0.5, 0.45), RarityReveal.TIER_SR, violet)

func _make_spread(index: int) -> Array[Panel]:
	var leaves: Array[Panel] = []
	for side in LEAVES_PER_SPREAD:
		var page_index := index * LEAVES_PER_SPREAD + side
		var leaf := _panel(_colors.paper, _colors.edge, 6)
		leaf.clip_contents = true
		_book.add_child(leaf)
		_place_leaf(leaf, side)
		leaf.resized.connect(_queue_completion_effect)
		_build_leaf(leaf, page_index)
		_add_binding_shadow(leaf, side)
		leaves.append(leaf)
	return leaves

func _add_binding_shadow(leaf: Panel, side: int) -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.12, 0.08, 0.04, 0.23))
	gradient.set_color(1, Color.TRANSPARENT)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 24
	texture.height = 1
	texture.fill_from = Vector2(1.0, 0.0) if side == 0 else Vector2.ZERO
	texture.fill_to = Vector2.ZERO if side == 0 else Vector2(1.0, 0.0)
	var shadow := TextureRect.new()
	shadow.texture = texture
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.mouse_filter = MOUSE_FILTER_IGNORE
	leaf.add_child(shadow)
	shadow.anchor_left = 1.0 - side
	shadow.anchor_right = shadow.anchor_left
	shadow.anchor_bottom = 1.0
	shadow.offset_left = -15.0 if side == 0 else 0.0
	shadow.offset_right = 0.0 if side == 0 else 15.0

func _place_leaf(leaf: Control, side: int, paper_edge := 0.0) -> void:
	leaf.anchor_left = side * 0.5
	leaf.anchor_right = (side + 1) * 0.5
	leaf.anchor_bottom = 1.0
	leaf.offset_left = 9.0 - paper_edge if side == 0 else 3.0
	leaf.offset_right = -3.0 if side == 0 else -9.0 + paper_edge
	leaf.offset_top = 8.0
	leaf.offset_bottom = -12.0 + paper_edge * 2.0

func _build_leaf(leaf: Panel, page_index: int) -> void:
	var dex: Dictionary = profile.get("card_dex", {})
	var page: Array = _pages[page_index]
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation", 6)
	leaf.add_child(content)
	_fill(content, 8.0)
	var marks := "★".repeat(int(page[0].star))
	content.add_child(_label("%s   %d / %d" % [marks, _owned_on_page(page, dex), page.size()], 15, _colors.ink))
	var grid := GridContainer.new()
	grid.name = "CardDexGrid"
	grid.columns = 3
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	content.add_child(grid)
	var cards := Collection.sort_page(page, dex, guardian_order)
	for i in Collection.PAGE_SIZE:
		var tile := _tile(cards[i], dex) if i < cards.size() else Control.new()
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		tile.size_flags_vertical = SIZE_EXPAND_FILL
		grid.add_child(tile)

# Compact albums may pass only the bound current-art portrait callback.
func _current_art() -> Object:
	if art_ref != null: return art_ref
	return portrait.get_object() if portrait.is_valid() else null

func _tile(cell: Dictionary, dex: Dictionary) -> Control:
	var star_color: Color = CardData.STAR_COLORS[int(cell.star) - 1]
	var owned := Collection.has_cell(dex, str(cell.id), int(cell.star))
	var paper: Color = _colors.paper
	var tint := paper.lerp(star_color, 0.24) if owned else paper.darkened(0.045)
	var border: Color = star_color.lerp(_colors.edge, 0.5) if owned else _colors.edge.lerp(paper, 0.55)
	var tile := _panel(tint, border, 6)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 1)
	tile.add_child(content)
	content.mouse_filter = MOUSE_FILTER_IGNORE
	_fill(content, 3.0)
	var artwork := Control.new()
	artwork.clip_contents = true
	artwork.size_flags_vertical = SIZE_EXPAND_FILL
	artwork.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_child(artwork)
	if owned and portrait.is_valid():
		var image := TextureRect.new()
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_SCALE
		image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		image.mouse_filter = MOUSE_FILTER_IGNORE
		image.texture = portrait.call(str(cell.entry.actor))
		artwork.add_child(image)
		if inspection_enabled:
			tile.mouse_filter = MOUSE_FILTER_STOP
			tile.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			tile.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					tile.accept_event()
					_inspect_card(cell, tile, image.texture))
		var adjustment: Dictionary = CardData.ART_ADJUSTMENTS.get(str(cell.id), {})
		artwork.resized.connect(func() -> void:
			var area := Rect2(Vector2.ZERO, artwork.size).grow(-2.0)
			var scale_to_tile := minf(area.size.x / CardArt.FACE_AREA.size.x, area.size.y / CardArt.FACE_AREA.size.y)
			var offset: Vector2 = adjustment.get("offset", Vector2.ZERO)
			CardArt.place(image, area, int(cell.star), adjustment.get("scale", 1.0),
				offset * scale_to_tile, deg_to_rad(adjustment.get("rotation", 0.0))))
	var compact := skin == "companion"
	if not owned:
		var slot_bg := Panel.new()
		slot_bg.mouse_filter = MOUSE_FILTER_IGNORE
		slot_bg.add_theme_stylebox_override("panel", _style(_colors.paper.darkened(0.08), _colors.edge.lerp(_colors.paper, 0.45), 6, 1))
		artwork.add_child(slot_bg)
		_fill(slot_bg, 3.0 if compact else 6.0)
		var stack := VBoxContainer.new()
		stack.mouse_filter = MOUSE_FILTER_IGNORE
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.add_theme_constant_override("separation", 0 if compact else 2)
		slot_bg.add_child(stack)
		stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var lock_tex := Kit.Journal.texture("mono/lock")
		if lock_tex != null:
			var lock_icon := TextureRect.new()
			lock_icon.texture = lock_tex
			lock_icon.modulate = Color(_colors.muted, 0.72)
			lock_icon.custom_minimum_size = Vector2(13, 13) if compact else Vector2(18, 18)
			lock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			lock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			lock_icon.size_flags_horizontal = SIZE_SHRINK_CENTER
			lock_icon.mouse_filter = MOUSE_FILTER_IGNORE
			stack.add_child(lock_icon)
		var mark := _label("?", 12 if compact else 18, Color(_colors.muted, 0.8))
		stack.add_child(mark)
	var title := _label(Collection.shown_name(cell.entry, _current_art()) if owned else "未收集", 12 if compact else 14, _colors.ink if owned else _colors.muted)
	if compact:
		title.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		title.max_lines_visible = 2
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(title)
	return tile

func _inspect_card(cell: Dictionary, tile: Control, texture: Texture2D) -> void:
	if is_instance_valid(_inspection) or (_turn != null and _turn.is_running()):
		return
	_inspection = CanvasLayer.new()
	_inspection.name = "DexInspection"
	_inspection.layer = 20
	add_child(_inspection)
	var overlay := ColorRect.new()
	overlay.color = Color(0.04, 0.055, 0.045, 0.78)
	_inspection.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	overlay.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			overlay.accept_event()
			dismiss_inspection())
	var card := CardView.new()
	card.motion_enabled = not reduced_motion
	var card_res: Resource = Collection.make_card(cell.entry, int(cell.star), art_ref) if art_ref != null else Collection.make_card_with_portrait(cell.entry, int(cell.star), texture)
	if art_ref == null:
		card_res.display_name = Collection.shown_name(cell.entry, _current_art())
	card.configure(card_res)
	overlay.add_child(card)
	card.reveal(false)
	if int(cell.star) >= 5:
		card.set_gold_frame(true)
	card.set_live(not reduced_motion)
	# Allow dragging the inspected card to admire its holographic foil tilt; quick tap dismisses.
	card.mouse_filter = MOUSE_FILTER_STOP
	card.clicked.connect(func(_v) -> void: dismiss_inspection())
	var tile_bounds := tile.get_global_rect()
	card.position = tile_bounds.get_center() - CardView.CARD_SIZE * .5
	card.scale = Vector2.ONE * minf(tile_bounds.size.x / CardView.CARD_SIZE.x, tile_bounds.size.y / CardView.CARD_SIZE.y)
	var available := get_viewport_rect().size - Vector2(40, 40)
	var zoom := minf(CardView.FOCUS_SCALE, minf(available.x / CardView.CARD_SIZE.x, available.y / CardView.CARD_SIZE.y))
	var target := (get_viewport_rect().size - CardView.CARD_SIZE) * .5 - Vector2(0, 5)
	card.animate_inspection(card.create_tween(), target, zoom, reduced_motion)

func dismiss_inspection() -> bool:
	if not is_instance_valid(_inspection):
		return false
	remove_child(_inspection)
	_inspection.queue_free()
	_inspection = null
	return true

func _owned_on_page(page: Array, dex: Dictionary) -> int:
	var count := 0
	for cell in page:
		if Collection.has_cell(dex, str(cell.id), int(cell.star)):
			count += 1
	return count

func _fill(control: Control, inset: float) -> void:
	control.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	control.offset_left = inset
	control.offset_top = inset
	control.offset_right = -inset
	control.offset_bottom = -inset

func _label(value: String, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FontUI)
	label.add_theme_font_size_override("font_size", font_size + (2 if large_text else 0))
	label.add_theme_color_override("font_color", ink)
	return label

func _button(value: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 38
	button.add_theme_font_override("font", FontUI)
	button.add_theme_font_size_override("font_size", 15 + (2 if large_text else 0))
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var styled := false
	for state in Kit.Journal.STATES:
		var skin := Kit.Journal.style("btn_secondary_" + state)
		if skin != null:
			styled = true
			var copy := skin.duplicate() as StyleBoxTexture
			copy.content_margin_left = 12
			copy.content_margin_right = 12
			copy.content_margin_top = 4
			copy.content_margin_bottom = 6
			button.add_theme_stylebox_override(state, copy)
	if styled:
		if button.has_theme_stylebox_override("pressed"):
			button.add_theme_stylebox_override("hover_pressed", button.get_theme_stylebox("pressed"))
		button.add_theme_stylebox_override("focus", Kit.Journal.focus_ring(10))
		for slot in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(slot, Kit.Journal.INK)
		button.add_theme_color_override("font_disabled_color", Color("8a7c6c"))
	else:
		var surface: Color = _colors.binding
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			var style := _style(surface, _colors.edge, 6)
			style.content_margin_left = 10
			style.content_margin_right = 10
			match state:
				"hover": style.bg_color = surface.lightened(0.15)
				"pressed": style.bg_color = surface.darkened(0.12)
				"disabled": style.bg_color = surface.lerp(_colors.paper, 0.25)
				"focus": style.bg_color = Color.TRANSPARENT
			button.add_theme_color_override("font_%s_color" % state if state != "normal" else "font_color", Color("fff4d9"))
			button.add_theme_stylebox_override(state, style)
	button.pressed.connect(handler)
	return button

func _panel(fill: Color, border: Color, radius: int, line := 1) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(fill, border, radius, line))
	return panel

func _style(fill: Color, border: Color, radius: int, line := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_corner_radius_all(radius)
	style.set_border_width_all(line)
	return style
