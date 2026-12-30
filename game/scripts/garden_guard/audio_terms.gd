extends CanvasLayer

signal decision(accepted: bool)
const TERMS := "res://data/opentracks_terms.txt"
const RECEIPT := "user://audio_terms.sha256"
const FONT := preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
const Kit := preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Journal := preload("res://scripts/garden_guard/s8_journal_ui.gd")
const BUNNY_FRAMES := preload("res://assets/animations/garden_guard/bunny.tres")
const MEADOW_TEX := preload("res://assets/garden_guard_s5_scene/base_meadow.png")
const MUSIC_BOX_TEX := preload("res://assets/garden_guard_s5_pet_v21/music_box.png")

var _card: Panel
var _card_margin: MarginContainer
var _layout: VBoxContainer
var _hero_stage: Control
var _bunny: AnimatedSprite2D
var _bunny_rest_y: float = 34.0
var _bunny_tween: Tween
var _detail_well: PanelContainer
var _detail: RichTextLabel
var _expanded: bool = false
var _set_expanded: Callable

func confirm(host: Node) -> bool:
	var body := FileAccess.get_file_as_string(TERMS).strip_edges()
	if body.is_empty():
		queue_free()
		push_error("Audio terms missing")
		host.get_tree().quit(1)
		return false
	var digest := body.sha256_text()
	if FileAccess.file_exists(RECEIPT) and FileAccess.get_file_as_string(RECEIPT) == digest:
		queue_free()
		return true
	var mode := host.process_mode
	host.process_mode = Node.PROCESS_MODE_DISABLED
	process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(self)
	show_terms(body)
	var accepted: bool = await decision
	queue_free()
	if not accepted:
		host.get_tree().quit()
		return false
	var receipt := FileAccess.open(RECEIPT, FileAccess.WRITE)
	if receipt:
		receipt.store_string(digest)
		receipt.close()
	host.process_mode = mode
	return true

# Both translations stay in the signed source. Changing presentation never
# invalidates a player's existing receipt.
static func localized(body: String, english: bool) -> String:
	var split := body.find("OpenTracks music belongs")
	if split < 0:
		return body
	return body.substr(split) if english else body.left(split).strip_edges()

static func english_ui() -> bool:
	return TranslationServer.get_locale().get_slice("_", 0) == "en"

static func settings_link(parent: Container) -> void:
	var en := english_ui()
	var link := Button.new()
	link.name = "MusicTerms"
	link.text = "Music terms" if en else "音乐使用条款"
	link.toggle_mode = true
	link.flat = true
	link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	link.add_theme_font_size_override("font_size", 15)
	var book := Journal.texture("color/book")
	if book != null:
		link.icon = book
		link.expand_icon = true
		link.add_theme_constant_override("icon_max_width", 18)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		link.add_theme_color_override(key, Color("466541"))
	parent.add_child(link)
	var detail := Label.new()
	detail.visible = false
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_color_override("font_color", Color("63482e"))
	detail.add_theme_font_size_override("font_size", 14)
	detail.text = localized(FileAccess.get_file_as_string(TERMS).strip_edges(), en)
	parent.add_child(detail)
	link.toggled.connect(detail.set_visible)

func _unhandled_input(event: InputEvent) -> void:
	if _expanded and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _set_expanded.is_valid():
			_set_expanded.call(false)
			get_viewport().set_input_as_handled()

func _style_or_fallback(id: String, fill: Color, border: Color, radius: int, pad_h: int = 16, pad_v: int = 10) -> StyleBox:
	var skin := Journal.style(id)
	if skin != null:
		return skin.duplicate()
	var flat := Kit.paper(fill, border, radius, 2, 4)
	flat.content_margin_left = pad_h
	flat.content_margin_right = pad_h
	flat.content_margin_top = pad_v
	flat.content_margin_bottom = pad_v
	return flat

func _make_gradient_rect(parent: Control, colors: PackedColorArray, offsets: PackedFloat32Array, radial := false) -> TextureRect:
	var grad := Gradient.new()
	grad.offsets = offsets
	grad.colors = colors
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 256
	tex.height = 256
	if radial:
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.45)
		tex.fill_to = Vector2(0.98, 0.98)
	else:
		tex.fill = GradientTexture2D.FILL_LINEAR
		tex.fill_from = Vector2(0.5, 0.0)
		tex.fill_to = Vector2(0.5, 1.0)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rect

func _add_corner_prop(parent: Control, id: String, right_side: bool, inset_x: float, inset_y: float, scale_factor := 1.0, flip_h := false, alpha := 1.0) -> void:
	var tex := Journal.texture(id)
	if tex == null:
		return
	var vis := Journal.visible_size(id) * scale_factor
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.flip_h = flip_h
	rect.modulate = Color(1.0, 1.0, 1.0, alpha)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	if right_side:
		rect.anchor_left = 1.0
		rect.anchor_right = 1.0
		rect.anchor_top = 1.0
		rect.anchor_bottom = 1.0
		rect.offset_left = -(inset_x + vis.x)
		rect.offset_right = -inset_x
	else:
		rect.anchor_left = 0.0
		rect.anchor_right = 0.0
		rect.anchor_top = 1.0
		rect.anchor_bottom = 1.0
		rect.offset_left = inset_x
		rect.offset_right = inset_x + vis.x
	rect.offset_top = -(inset_y + vis.y)
	rect.offset_bottom = -inset_y

func _build_backdrop() -> Control:
	var backdrop := Control.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var base_fill := ColorRect.new()
	base_fill.color = Color("efe6d2")
	base_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(base_fill)
	base_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var meadow := TextureRect.new()
	meadow.name = "MeadowBackground"
	meadow.texture = MEADOW_TEX
	meadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	meadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	meadow.modulate = Color(1.06, 1.04, 0.96, 1.0)
	meadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(meadow)
	meadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Warm morning sunlit wash from top + gentle radial focus vignette.
	_make_gradient_rect(
		backdrop,
		PackedColorArray([Color(1.0, 0.97, 0.89, 0.62), Color(0.99, 0.96, 0.88, 0.28), Color(0.28, 0.20, 0.12, 0.18)]),
		PackedFloat32Array([0.0, 0.45, 1.0]),
		false
	)
	_make_gradient_rect(
		backdrop,
		PackedColorArray([Color(1.0, 0.98, 0.92, 0.20), Color(0.96, 0.90, 0.78, 0.08), Color(0.24, 0.15, 0.09, 0.34)]),
		PackedFloat32Array([0.0, 0.56, 1.0]),
		true
	)

	var decor := Control.new()
	decor.name = "MeadowDecor"
	decor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(decor)
	decor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Bottom-left pastoral vignette cluster.
	_add_corner_prop(decor, "scene/garden/prop_fence", false, 36, 46, 1.45, false, 0.78)
	_add_corner_prop(decor, "scene/garden/bush_round", false, -14, -8, 1.85, false, 0.92)
	_add_corner_prop(decor, "scene/garden/bush_flower", false, 58, -6, 1.75, false, 0.95)
	_add_corner_prop(decor, "scene/garden/flower_patch", false, 148, 8, 1.35, false, 0.90)
	_add_corner_prop(decor, "scene/garden/grass_tuft", false, 206, 14, 1.25, false, 0.80)
	# Bottom-right pastoral vignette cluster.
	_add_corner_prop(decor, "scene/garden/prop_fence", true, 36, 46, 1.45, true, 0.78)
	_add_corner_prop(decor, "scene/garden/bush_round", true, -14, -8, 1.85, true, 0.92)
	_add_corner_prop(decor, "scene/garden/bush_flower", true, 58, -6, 1.75, true, 0.95)
	_add_corner_prop(decor, "scene/garden/flower_patch", true, 148, 8, 1.35, true, 0.90)
	_add_corner_prop(decor, "scene/garden/grass_tuft", true, 206, 14, 1.25, true, 0.80)

	var scrim := ColorRect.new()
	scrim.name = "WarmScrim"
	scrim.color = Color(0.22, 0.14, 0.08, 0.12)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return backdrop

func _make_sparkle(parent: Container, px: float, phase: float) -> TextureRect:
	var star := TextureRect.new()
	star.texture = Journal.texture("sparkle_s")
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	star.custom_minimum_size = Vector2(px, px)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(star)
	if DisplayServer.get_name() != "headless":
		star.modulate.a = 0.55
		var tw := create_tween().set_loops()
		if phase > 0.0:
			tw.tween_interval(phase)
		tw.tween_property(star, "modulate:a", 1.0, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(star, "modulate:a", 0.45, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return star

func _build_hero_stage(parent: VBoxContainer) -> Control:
	var stage := HBoxContainer.new()
	stage.name = "HeroStage"
	stage.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_theme_constant_override("separation", 18)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(stage)

	_make_sparkle(stage, 16.0, 0.0)

	# Plush cushion + animated mochi bunny sitting snugly on top.
	var bunny_slot := Control.new()
	bunny_slot.name = "BunnySlot"
	bunny_slot.custom_minimum_size = Vector2(114, 86)
	bunny_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(bunny_slot)

	var cushion := TextureRect.new()
	cushion.name = "BunnyCushion"
	cushion.texture = Journal.texture("scene/garden/pet_cushion")
	cushion.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cushion.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cushion.position = Vector2(5, 36)
	cushion.size = Vector2(104, 48)
	cushion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bunny_slot.add_child(cushion)

	var bunny := AnimatedSprite2D.new()
	bunny.name = "WelcomeBunny"
	bunny.sprite_frames = BUNNY_FRAMES
	bunny.scale = Vector2.ONE * 1.2
	_bunny_rest_y = 35.0
	bunny.position = Vector2(57, _bunny_rest_y)
	bunny_slot.add_child(bunny)
	bunny.play(&"idle")
	_bunny = bunny

	# Hand-painted carved wooden music box beside the bunny.
	var box_slot := Control.new()
	box_slot.name = "MusicBoxSlot"
	box_slot.custom_minimum_size = Vector2(76, 86)
	box_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(box_slot)

	var music_box := TextureRect.new()
	music_box.name = "MusicBox"
	music_box.texture = MUSIC_BOX_TEX
	music_box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	music_box.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	music_box.position = Vector2(2, 6)
	music_box.size = Vector2(72, 78)
	music_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box_slot.add_child(music_box)

	_make_sparkle(stage, 14.0, 0.75)
	return stage

func _build_point_card(parent: Container, tile_id: String, icon_id: String, heading: String, copy: String) -> PanelContainer:
	var surface := PanelContainer.new()
	surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var skin := _style_or_fallback("panel_card", Kit.CREAM, Kit.BORDER, 14, 14, 10)
	if skin is StyleBoxTexture:
		skin.content_margin_left = 14
		skin.content_margin_right = 14
		skin.content_margin_top = 10
		skin.content_margin_bottom = 10
	surface.add_theme_stylebox_override("panel", skin)
	parent.add_child(surface)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surface.add_child(row)

	var tile := Panel.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.custom_minimum_size = Vector2(38, 38)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_theme_stylebox_override("panel", _style_or_fallback(tile_id, Kit.PAPER_WARM, Kit.BORDER, 10, 0, 0))
	row.add_child(tile)

	var glyph := TextureRect.new()
	glyph.texture = Journal.texture(icon_id)
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(glyph)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glyph.offset_left = 7
	glyph.offset_right = -7
	glyph.offset_top = 7
	glyph.offset_bottom = -7

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)

	var title := Label.new()
	title.text = heading
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_override("font", Kit.font(FONT, 0.45))
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Kit.INK)
	col.add_child(title)

	var detail := Label.new()
	detail.text = copy
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 14)
	detail.add_theme_color_override("font_color", Kit.INK_SOFT)
	col.add_child(detail)
	return surface

func _make_rule(parent: Container, id: String) -> Control:
	var line := Panel.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var skin := Journal.style(id)
	if skin != null:
		line.custom_minimum_size = Vector2(1, Journal.visible_size(id).y)
		line.add_theme_stylebox_override("panel", skin)
	else:
		line.custom_minimum_size = Vector2(1, 2)
		line.add_theme_stylebox_override("panel", Kit.borderless(Color(Kit.BORDER, 0.7), 1))
	parent.add_child(line)
	return line

func _make_button(parent: Container, id: String, caption: String, primary: bool, icon_id: String = "") -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(126 if not primary else 220, 50 if primary else 46)
	if primary:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.theme_type_variation = "JournalArcadeCTA"
		button.add_theme_font_override("font", Kit.font(FONT, 0.5))
		button.add_theme_font_size_override("font_size", 18)
		button.add_theme_color_override("font_outline_color", Color("45622c"))
		button.add_theme_constant_override("outline_size", 2)
		button.add_theme_stylebox_override("focus", Journal.focus_ring(18))
		var cta_norm := Journal.style("btn_cta_normal")
		if cta_norm == null:
			for state in ["normal", "hover", "pressed"]:
				var fill := Color("7ca554") if state == "normal" else Color("8cb564") if state == "hover" else Color("688f44")
				button.add_theme_stylebox_override(state, Kit.paper(fill, Color("4c6c33"), 16, 2, 3))
	else:
		button.theme_type_variation = "JournalSecondary"
		button.add_theme_font_override("font", Kit.font(FONT, 0.3))
		button.add_theme_font_size_override("font_size", 16)
		button.add_theme_stylebox_override("focus", Journal.focus_ring(14))
		var sec_norm := Journal.style("btn_secondary_normal")
		if sec_norm == null:
			for state in ["normal", "hover", "pressed"]:
				var fill := Kit.CREAM if state == "hover" else Kit.PAPER_WARM
				button.add_theme_stylebox_override(state, Kit.paper(fill, Kit.BORDER_STRONG, 14, 2, 2))
	parent.add_child(button)
	if not icon_id.is_empty() and Journal.texture(icon_id) != null:
		var icon_tint := Color("fff9e9") if (primary and icon_id.begins_with("mono/")) else (Kit.INK if icon_id.begins_with("mono/") else Color.WHITE)
		var family := "btn_cta" if primary else "btn_secondary"
		if Journal.style(family + "_normal") != null:
			Journal.attach_centered_icon(button, icon_id, 18 if primary else 17, 7, icon_tint, family)
		else:
			Journal.attach_centered_icon(button, icon_id, 18 if primary else 17, 7, icon_tint)
	return button

func _make_details_pill(parent: Container, caption: String) -> Button:
	var holder := CenterContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(holder)

	var pill := Button.new()
	pill.name = "Details"
	pill.text = caption
	pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pill.custom_minimum_size = Vector2(0, 32)
	pill.add_theme_font_override("font", Kit.font(FONT, 0.35))
	pill.add_theme_font_size_override("font_size", 14)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		pill.add_theme_color_override(key, Color("4b6b3a"))
	var normal := Kit.paper(Color("f5ebd6"), Color("d5ba92"), 999, 1)
	normal.content_margin_left = 34 if Journal.texture("color/book") != null else 14
	normal.content_margin_right = 14
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("eaf3de")
	hover.border_color = Color("87aa63")
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("deebc9")
	pressed.border_color = Color("6f8f4f")
	pill.add_theme_stylebox_override("normal", normal)
	pill.add_theme_stylebox_override("hover", hover)
	pill.add_theme_stylebox_override("pressed", pressed)
	pill.add_theme_stylebox_override("focus", Journal.focus_ring(999))
	holder.add_child(pill)
	if Journal.texture("color/book") != null:
		Journal.attach_centered_icon(pill, "color/book", 15, 6, Color.WHITE)
	return pill

func _dress_richtext_scroll(rt: RichTextLabel) -> void:
	var bar := rt.get_v_scroll_bar()
	var track := Journal.style("scroll_track")
	if track == null:
		return
	var copy := track.duplicate() as StyleBoxTexture
	copy.content_margin_left = 4
	copy.content_margin_right = 4
	bar.add_theme_stylebox_override("scroll", copy)
	bar.add_theme_stylebox_override("scroll_focus", copy)
	bar.add_theme_stylebox_override("grabber", Journal.style("scroll_grabber"))
	bar.add_theme_stylebox_override("grabber_highlight", Journal.style("scroll_grabber_hover"))
	bar.add_theme_stylebox_override("grabber_pressed", Journal.style("scroll_grabber_hover"))

func _hop_bunny() -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(_bunny) or not is_instance_valid(_hero_stage) or not _hero_stage.visible:
		return
	if _bunny_tween != null and _bunny_tween.is_valid():
		_bunny_tween.kill()
	_bunny_tween = create_tween()
	_bunny_tween.tween_property(_bunny, "position:y", _bunny_rest_y - 5.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bunny_tween.tween_property(_bunny, "position:y", _bunny_rest_y, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _layout_card() -> void:
	if not is_instance_valid(_card) or not is_instance_valid(_layout) or not is_instance_valid(_card_margin):
		return
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var compact := vp.y < 430.0
	if is_instance_valid(_hero_stage):
		_hero_stage.visible = (not _expanded) and (not compact)
	if is_instance_valid(_detail):
		_detail.custom_minimum_size.y = clampf(vp.y - 220.0, 96.0, 262.0)
	var card_w := clampf(vp.x - 48.0, 420.0, 608.0)
	var top_pad := 28 if compact else 34
	var side_pad := 20 if card_w < 500.0 else 28
	_card_margin.add_theme_constant_override("margin_left", side_pad)
	_card_margin.add_theme_constant_override("margin_right", side_pad)
	_card_margin.add_theme_constant_override("margin_top", top_pad)
	_card_margin.add_theme_constant_override("margin_bottom", 18 if compact else 22)
	_card.size.x = card_w
	var content_h := _card_margin.get_combined_minimum_size().y
	var max_h := maxf(240.0, vp.y - 44.0)
	var card_h := minf(max_h, maxf(content_h, 310.0 if not compact else 240.0))
	_card.size = Vector2(card_w, card_h)
	var y_bias := 10.0 if not compact else 8.0
	var pos := ((vp - _card.size) * 0.5 + Vector2(0.0, y_bias)).round()
	pos.y = maxf(28.0, pos.y)
	_card.position = pos
	_card.pivot_offset = _card.size * 0.5

func show_terms(body: String) -> void:
	var en := english_ui()
	var backdrop := _build_backdrop()

	var ui_theme := Theme.new()
	ui_theme.default_font = FONT
	ui_theme.default_font_size = 16
	Kit.install(ui_theme, false)

	var card := Panel.new()
	card.name = "WelcomeCard"
	card.theme = ui_theme
	card.clip_contents = false
	card.add_theme_stylebox_override("panel", _style_or_fallback("panel_paper_stitch", Kit.PAPER, Kit.BORDER_STRONG, 22, 24, 22))
	backdrop.add_child(card)
	_card = card

	# Straddling wooden plaque on top edge of the journal card.
	var plaque := PanelContainer.new()
	plaque.name = "TitlePlaque"
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.custom_minimum_size = Vector2(268, 46)
	plaque.anchor_left = 0.5
	plaque.anchor_right = 0.5
	plaque.anchor_top = 0.0
	plaque.anchor_bottom = 0.0
	plaque.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plaque.offset_top = -24
	plaque.offset_bottom = 22
	plaque.add_theme_stylebox_override("panel", _style_or_fallback("plaque_wood", Color("c98e53"), Color("6e4527"), 13, 30, 4))
	card.add_child(plaque)

	var plaque_row := HBoxContainer.new()
	plaque_row.alignment = BoxContainer.ALIGNMENT_CENTER
	plaque_row.add_theme_constant_override("separation", 8)
	plaque_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.add_child(plaque_row)

	var plaque_icon := TextureRect.new()
	plaque_icon.name = "PlaqueIcon"
	plaque_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plaque_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plaque_icon.custom_minimum_size = Vector2(22, 22)
	plaque_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plaque_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque_row.add_child(plaque_icon)

	var title := Label.new()
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", Kit.font(FONT, 0.45))
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color("fff8e6"))
	title.add_theme_color_override("font_outline_color", Color("6b4120"))
	title.add_theme_constant_override("outline_size", 2)
	plaque_row.add_child(title)

	# Main inner layout stack.
	var margin := MarginContainer.new()
	margin.name = "CardBody"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 34)
	margin.add_theme_constant_override("margin_bottom", 22)
	card.add_child(margin)
	_card_margin = margin

	var layout := VBoxContainer.new()
	layout.name = "CardLayout"
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 12)
	margin.add_child(layout)
	_layout = layout

	_hero_stage = _build_hero_stage(layout)
	var hero_rule := _make_rule(layout, "rule_dotted")

	# Summary state container (two scannable journal cards + full terms pill).
	var summary := VBoxContainer.new()
	summary.name = "Summary"
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.add_theme_constant_override("separation", 10)
	layout.add_child(summary)

	_build_point_card(
		summary,
		"tile_wheat",
		"color/sound",
		"In-game soundtrack only" if en else "音乐仅限游戏内配乐",
		"Please keep the music in the game and do not extract it for other uses." if en else "请勿提取游戏音乐用于其他用途。"
	)
	_build_point_card(
		summary,
		"tile_leaf",
		"color/heart",
		"Gameplay videos welcome" if en else "欢迎录制与分享实况",
		"Sharing normal gameplay videos and streams is fine." if en else "正常录制和分享游戏视频不受这条限制。"
	)
	var more := _make_details_pill(summary, "Read full music terms ›" if en else "查看完整使用条款 ›")

	# Expanded full terms reading section (recessed journal well + wooden scroll).
	var terms_section := VBoxContainer.new()
	terms_section.name = "TermsSection"
	terms_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	terms_section.add_theme_constant_override("separation", 8)
	layout.add_child(terms_section)

	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 8)
	terms_section.add_child(meta_row)

	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", _style_or_fallback("pill_wheat", Color("faeac8"), Color("d7b272"), 999, 10, 2))
	meta_row.add_child(badge)
	var badge_lbl := Label.new()
	badge_lbl.text = "OpenTracks Music Notice" if en else "OpenTracks 授权配乐说明"
	badge_lbl.add_theme_font_override("font", Kit.font(FONT, 0.35))
	badge_lbl.add_theme_font_size_override("font_size", 12)
	badge_lbl.add_theme_color_override("font_color", Color("6e4b22"))
	badge.add_child(badge_lbl)

	var meta_spacer := Control.new()
	meta_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(meta_spacer)

	var hint_lbl := Label.new()
	hint_lbl.text = "Selectable · Esc to return" if en else "支持选中复制 · Esc 返回"
	hint_lbl.add_theme_font_size_override("font_size", 12)
	hint_lbl.add_theme_color_override("font_color", Kit.INK_MUTED)
	hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	meta_row.add_child(hint_lbl)

	var well := PanelContainer.new()
	well.name = "TermsWell"
	well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	well.add_theme_stylebox_override("panel", _style_or_fallback("panel_well", Kit.PAPER_DEEP, Kit.BORDER_STRONG, 14, 14, 12))
	terms_section.add_child(well)
	_detail_well = well

	var detail := RichTextLabel.new()
	detail.name = "FullTerms"
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.custom_minimum_size = Vector2(0, 262)
	detail.add_theme_font_size_override("normal_font_size", 15)
	detail.add_theme_color_override("default_color", Kit.INK)
	detail.add_theme_constant_override("line_separation", 4)
	detail.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	detail.focus_mode = Control.FOCUS_ALL
	detail.selection_enabled = true
	detail.scroll_active = true
	detail.text = localized(body, en)
	well.add_child(detail)
	_dress_richtext_scroll(detail)
	_detail = detail

	_make_rule(layout, "rule_dashed")

	# Footer action bar (one primary jelly green CTA + secondary Exit or Back).
	var footer := HBoxContainer.new()
	footer.name = "ActionRow"
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_theme_constant_override("separation", 12)
	layout.add_child(footer)

	var leave := _make_button(footer, "Exit", "Exit" if en else "退出", false, "color/exit")
	var back := _make_button(footer, "Back", "Back" if en else "返回摘要", false)
	var agree := _make_button(footer, "Agree", "Agree and play" if en else "同意并开始游戏", true, "mono/play")
	leave.pressed.connect(decision.emit.bind(false), CONNECT_ONE_SHOT)
	agree.pressed.connect(decision.emit.bind(true), CONNECT_ONE_SHOT)
	agree.mouse_entered.connect(_hop_bunny)

	var footnote := Label.new()
	footnote.name = "Footnote"
	footnote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footnote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footnote.add_theme_font_size_override("font_size", 12)
	footnote.add_theme_color_override("font_color", Kit.INK_MUTED)
	footnote.text = "Shown once on first launch. You can review these terms anytime in Settings." if en else "仅首次启动确认一次，之后可在游戏「设置」中随时查看。"
	layout.add_child(footnote)

	var display := func(expanded: bool) -> void:
		_expanded = expanded
		title.text = ("Music Terms" if en else "音乐使用条款") if expanded else ("Welcome to Carrot Field" if en else "欢迎来到萝卜田")
		plaque_icon.texture = Journal.texture("color/book" if expanded else "color/sprout")
		hero_rule.visible = not expanded
		summary.visible = not expanded
		terms_section.visible = expanded
		detail.visible = expanded
		leave.visible = not expanded
		back.visible = expanded
		agree.visible = true
		_layout_card()
		if expanded:
			detail.scroll_to_line(0)
			detail.grab_focus()
		else:
			more.grab_focus()

	_set_expanded = display
	more.pressed.connect(display.bind(true))
	back.pressed.connect(display.bind(false))

	display.call(false)
	agree.grab_focus()
	layout.minimum_size_changed.connect(_layout_card)
	get_viewport().size_changed.connect(_layout_card)
	_layout_card.call_deferred()

	if DisplayServer.get_name() != "headless":
		card.modulate.a = 0.0
		card.scale = Vector2(0.96, 0.96)
		var intro := create_tween().set_parallel(true)
		intro.tween_property(card, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		intro.tween_property(card, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
