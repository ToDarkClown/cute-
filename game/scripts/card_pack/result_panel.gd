extends Control
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const EconomyText = preload("res://scripts/garden_guard/s5_reward_text.gd")
const CoinFormat = preload("res://scripts/garden_guard/economy/rules.gd")
## 结果页：展示本次开出的卡与合计，不参与结算。
signal replay_requested
signal dex_requested
signal close_requested

const THUMB := Vector2(158, 244)
const FONT_PATH := "res://assets/fonts/noto_sans_cjk_sc_regular.otf"

var _font: Font
var _panel: Panel
var _title: Label
var _list: HBoxContainer
var _coins: Label
var _balance: Label
var _new_tag: Label
var _close: Button
var reduced_motion := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_font = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else null
	_build()

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.09, 0.10, 0.40)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	_panel = Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("18292a")
	style.set_corner_radius_all(20)
	style.set_border_width_all(1)
	style.border_color = Color("7f9278")
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 24
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	_title = _label("开包结果", 30, Color("ffe9a8"))
	_title.position = Vector2(0, 22)
	_title.size = Vector2(940, 44)
	_panel.add_child(_title)

	_list = HBoxContainer.new()
	_list.position = Vector2(38, 92)
	_list.size = Vector2(864, THUMB.y)
	_list.add_theme_constant_override("separation", 18)
	_list.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(_list)

	_coins = _label("", 19, Kit.COIN_LIGHT)
	_coins.position = Vector2(0, 352)
	_coins.size = Vector2(940, 32)
	_panel.add_child(_coins)

	_balance = _label("", 17, Kit.COIN_LIGHT)
	_balance.position = Vector2(0, 384)
	_balance.size = Vector2(940, 24)
	_panel.add_child(_balance)

	_new_tag = _label("", 17, Color("a6c9b0"))
	_new_tag.position = Vector2(0, 410)
	_new_tag.size = Vector2(940, 26)
	_panel.add_child(_new_tag)

	var row := HBoxContainer.new()
	row.position = Vector2(0, 442)
	row.size = Vector2(940, 52)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	_panel.add_child(row)
	row.add_child(_button("再来一包", func() -> void: replay_requested.emit(), Color("d6bc7b")))
	_close = _button("查看图鉴", func() -> void: dex_requested.emit(), Color("8aab9b"))
	row.add_child(_close)

func _label(text: String, font_size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = text
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font != null:
		node.add_theme_font_override("font", _font)
	return node

func _button(text: String, action: Callable, tint: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(220, 52)
	btn.add_theme_font_size_override("font_size", 22)
	if _font != null:
		btn.add_theme_font_override("font", _font)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("29433d")
	normal.set_corner_radius_all(12)
	normal.set_border_width_all(1)
	normal.border_color = tint
	btn.add_theme_stylebox_override("normal", normal)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color("395d50")
	hover.set_corner_radius_all(12)
	hover.set_border_width_all(1)
	hover.border_color = tint.lightened(0.2)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_color_override("font_color", Color("f4ead4"))
	btn.pressed.connect(action)
	return btn

func _layout() -> void:
	var s := size
	if s.x < 100.0:
		s = Vector2(1280, 720)
	_panel.size = Vector2(940, 520)
	# 最小窗口、大字号和高 DPI 下都要完整显示：整块按可用空间等比缩放，
	# 而不是把绝对坐标的排版挤出屏幕。
	var fit := clampf(minf((s.x - 28.0) / _panel.size.x, (s.y - 28.0) / _panel.size.y), .62, 1.12)
	_panel.scale = Vector2(fit, fit)
	_panel.pivot_offset = Vector2.ZERO
	_panel.position = (s - _panel.size * fit) * 0.5

func show_result(cards: Array, meta: Dictionary) -> void:
	_layout()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for card in cards:
		if card != null:
			_list.add_child(_thumb(card, meta))
	var total: int = int(meta.get("coin_total", 0))
	var price: int = int(meta.get("price", 0))
	if meta.has("balance"):
		_coins.text = "获得 %s 金币   ·   开包投入 %s 金币   ·   %s" % [
			CoinFormat.format(total), CoinFormat.format(price), EconomyText.net_title(total - price, "金币")]
		_balance.text = "当前金币 %s" % CoinFormat.format(int(meta.balance))
		_balance.show()
	else:
		_coins.text = "本次获得 %s 金币" % CoinFormat.format(total)
		_balance.hide()
	var new_ids: Array = meta.get("new_ids", [])
	_new_tag.text = "新收集 %d 张" % new_ids.size()
	_title.text = str(meta.get("title", "开包结果"))
	_close.text = str(meta.get("close_label","完成"))
	visible = true
	if reduced_motion:return
	modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color.WHITE, 0.18)

func _thumb(card: Resource, meta: Dictionary) -> Control:
	var root := Panel.new()
	root.custom_minimum_size = THUMB
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fbf4e4").lerp(card.star_color(), 0.2)
	style.set_corner_radius_all(14)
	style.set_border_width_all(3)
	style.border_color = card.star_color().darkened(0.1)
	root.add_theme_stylebox_override("panel", style)

	if card.front_texture != null:
		var art := TextureRect.new()
		art.texture = card.front_texture
		art.position = Vector2(10, 20)
		art.size = Vector2(THUMB.x - 20, 124)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(art)

	var name_label := _label(card.display_name, 14, Color("3d2b1d"))
	name_label.position = Vector2(5, 143)
	name_label.size = Vector2(THUMB.x - 8, 40)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(name_label)

	var stars := _label(card.star_marks(), 16, card.star_color().darkened(0.35))
	stars.position = Vector2(4, 183)
	stars.size = Vector2(THUMB.x - 8, 22)
	root.add_child(stars)

	var new_ids: Array = meta.get("new_ids", [])
	var is_new: bool = card.card_id in new_ids
	var captions := PackedStringArray()
	if is_new:
		captions.append("新卡")
	if card.coin_value > 0:
		captions.append("+%s 金币" % CoinFormat.format(card.coin_value))
	if not captions.is_empty():
		var tag := _label(" · ".join(captions), 14, Kit.COIN_INK if card.coin_value > 0 else Color("2f6b33") if is_new else Color("654c33"))
		tag.position = Vector2(0,208)
		tag.size = Vector2(THUMB.x,24)
		root.add_child(tag)
	return root
