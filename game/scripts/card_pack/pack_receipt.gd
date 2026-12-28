extends Control
## Final presentation only. The opening controller still owns the fan, its
## inspection gestures, the live value counter, wallet animation and actions.
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
const FontUI = preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
const PAPER := Vector2(724, 96)
const OLIVE := Color("34654c")
const INK := Color("533d2f")

var _title: Label
var _number: Label
var _earned: Label
var _cost: Label
var _value: Label
var _balance: Label

static func _surface(parent: Control, skin: String, rect: Rect2) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.position = rect.position
	panel.size = rect.size
	Journal.apply_surface(panel, skin)
	parent.add_child(panel)
	return panel

static func _label(parent: Control, id: String, pixels: int, ink: Color) -> Label:
	var label := Label.new()
	label.name = id
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FontUI)
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", ink)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

static func _place(label: Label, rect: Rect2, text_size: int) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = rect.position
	label.size = rect.size
	label.add_theme_font_size_override("font_size", text_size)
	label.add_theme_color_override("font_color", INK)

# Keep the exact target nodes alive: the ongoing particle trails are bound to them.
func mount(title: Label, line: HBoxContainer, number: Label, details: Label, large: bool) -> void:
	name = "CardPackValue"
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 64
	set_anchors_preset(PRESET_CENTER_TOP)
	position = Vector2((get_parent_control().size.x - PAPER.x) * .5, 15)
	size = PAPER
	# Shallow enough to keep the enlarged center card's top edge clear.
	var paper := _surface(self, "panel_paper_stitch", Rect2(Vector2.ZERO, PAPER))
	paper.z_index = -2
	_surface(paper, "rule_dashed", Rect2(242, 12, 72, 3)).rotation = PI * .5
	_surface(paper, "rule_dotted", Rect2(266, 46, 430, 4))
	_title = title
	_number = number
	_earned = details
	details.text = ""
	for child in [title, line, details]:
		child.reparent(self, false)
	_place(title, Rect2(18, 7, 212, 27), 18 if large else 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.position = Vector2(13, 38)
	line.size = Vector2(222, 51)
	line.add_theme_constant_override("separation", 13)
	number.add_theme_constant_override("outline_size", 0)
	var pixels := 18 if large else 17
	_cost = _label(self, "ValueCost", pixels, INK)
	_value = _label(self, "ValueTotal", pixels, INK)
	_balance = _label(self, "ValueWallet", pixels, INK)
	_place(details, Rect2(266, 12, 198, 33), pixels)
	_place(_cost, Rect2(266, 50, 198, 33), pixels)
	_place(_value, Rect2(480, 12, 224, 33), pixels)
	_place(_balance, Rect2(480, 50, 224, 33), pixels)

func present(net: int, headline: String, amount: String, earned: String, total: String, cost: String, balance: String, new_count: int = 0, best_star: int = 1) -> void:
	# The signed number already gives the amount. Print the verb only once.
	var gentle_loss := net < 0 and (new_count > 0 or best_star >= 4)
	var ink := OLIVE if net > 0 else Color("7d5932") if gentle_loss else Color("91452e") if net < 0 else INK
	if net < 0:
		_title.text = "新卡入册" if new_count > 0 else ("珍藏收获" if best_star >= 4 else "集卡回执")
	else:
		_title.text = "本包" + headline.get_slice(" ", 0)
	_title.accessibility_name = headline
	_title.add_theme_color_override("font_color", ink)
	_number.text = amount
	_number.add_theme_font_size_override("font_size", 37 if amount.length() <= 8 else 26 if amount.length() <= 11 else 19)
	_number.add_theme_color_override("font_color", ink)
	_earned.text = "获得 %s 金币" % earned
	_earned.add_theme_color_override("font_color", OLIVE)
	_cost.text = "开包投入 %s 金币" % cost
	_value.text = "卡片总价值 %s" % total
	_balance.visible = not balance.is_empty()
	_balance.text = "当前金币 %s" % balance

# Static inlay behind the existing CardViews. No overlay intercepts their input.
static func place_mat(world: Control) -> void:
	if world == null or world.get_node_or_null("CardAlbumMat") != null:
		return
	var mat := Panel.new()
	mat.name = "CardAlbumMat"
	mat.z_index = 1
	mat.mouse_filter = MOUSE_FILTER_IGNORE
	world.add_child(mat)
	world.move_child(mat, 0)
	mat.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mat.offset_left = 45
	mat.offset_right = -45
	mat.offset_top = 128
	mat.offset_bottom = -20
	var felt := StyleBoxFlat.new()
	# 桌布从冷墨绿换成苔绿，和小院、商城的草木色接上；仍够深，稀有卡的光效照样亮。
	felt.bg_color = Color("3d5a3c")
	felt.set_corner_radius_all(18)
	felt.shadow_color = Color("2a1c12aa")
	felt.shadow_size = 10
	felt.shadow_offset = Vector2(0, 4)
	mat.add_theme_stylebox_override("panel", felt)
	# A soft pool of light on the felt, not a tint over the card art.
	var light := GradientTexture2D.new()
	light.gradient = Gradient.new()
	light.gradient.set_color(0, Color("a9c08366"))
	light.gradient.set_color(1, Color("a9c08300"))
	light.width = 384
	light.height = 192
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(.5, .43)
	light.fill_to = Vector2(.98, .70)
	var wash := TextureRect.new()
	wash.mouse_filter = MOUSE_FILTER_IGNORE
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.texture = light
	mat.add_child(wash)
	wash.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var rim := _surface(mat, "scene/lobby/lobby_frame_wood", Rect2())
	rim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	rim.self_modulate = Color("d9bc9a")
	var seam := Panel.new()
	seam.mouse_filter = MOUSE_FILTER_IGNORE
	mat.add_child(seam)
	seam.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	seam.offset_left = 16
	seam.offset_top = 16
	seam.offset_right = -16
	seam.offset_bottom = -16
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.set_corner_radius_all(10)
	edge.set_border_width_all(1)
	edge.border_color = Color("eee5bc58")
	seam.add_theme_stylebox_override("panel", edge)

# The caption belongs to the finish controls, so inspection hides it and the
# buttons together. Only the existing pack snapshot determines first copies.
static func place_caption(footer: Control, payload: Resource, large: bool) -> void:
	var best: Resource = payload.cards.front()
	for card in payload.cards:
		if card.star > best.star:
			best = card
	var row := HBoxContainer.new()
	row.name = "CardAlbumCaption"
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	footer.add_child(row)
	row.set_anchors_preset(PRESET_CENTER_TOP)
	row.position = Vector2((footer.size.x - 800) * .5, -465)
	row.size = Vector2(800, 33)
	var pixels := 18 if large else 17
	var pack := _label(row, "PackEdition", pixels, Color("fff3d9"))
	pack.text = str(payload.meta.get("title", "萝卜卡包")) + "  ·  %d 张" % payload.cards.size()
	if payload.meta.has("new_ids"):
		var fresh := _label(row, "PackNewCount", pixels, Color("254e32"))
		Journal.apply_surface(fresh, "pill_leaf", "normal")
		fresh.text = "新收集 %d 张" % payload.meta.new_ids.size()
	var rarity := _label(row, "PackTopStar", pixels, Color("ffe1a0"))
	rarity.text = "最高 %d 星" % best.star
	if not best.display_name.is_empty():
		var hero := _label(row, "PackTopName", pixels, Color("fff3d9"))
		hero.custom_minimum_size.x = minf(152, FontUI.get_string_size(best.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 2)
		hero.clip_text = true
		hero.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hero.text = best.display_name
