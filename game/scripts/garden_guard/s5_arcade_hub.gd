extends Control
## 萝卜游乐园：乡村集市式小游戏大厅。
## 一条木梁、一排布棚、九块手绘摊位招牌。布局、封面、分类与焦点都在这里；
## 启动、结算、窗口和存档仍走既有接口。

signal back_requested
signal game_requested(id: String, stage: int)
signal easy_mode_requested

const Registry = preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")

const ALL := "全部游戏"
const LEVELS := "闯关挑战"
const SCORES := "分数挑战"
const CABINET := "金币娱乐"
const CARDS := "卡片收藏"
const RECENT := "最近游玩"
const TAB_ORDER := [ALL, LEVELS, SCORES, CABINET, CARDS, RECENT]

const MARGIN := 30
const BEAM_H := 16
const CANOPY_H := 52
const HEADER_H := 96
const TAB_TOP := 100
const TAB_W := 104
const TAB_H := 34
const CONTENT_TOP := 148
const CONTENT_W := 1220
const CONTENT_H := 520
const GAP := 16
const ROW_GAP := 10
const CARD_W := 396
const CARD_H := 158
const INFO_H := 40

const WOOD_DARK := Color("5b4128")
const WOOD := Color("8a6444")
const WOOD_LIGHT := Color("b08b60")
const CANOPY_TONES := [Color("f2e3c4"), Color("e8d5b2"), Color("dfe3c5")]

var scroll: ScrollContainer
var cards: VBoxContainer
var wallet: Label
var wallet_coin: Control
var easy: Button
var back: Button
var tabs: HBoxContainer
var tab_buttons: Dictionary = {}
var grid: GridContainer
var hero_row: Control = null
var model: Object
var art: Object
var filter := ALL
var recent: Array[String] = []
var stalls: Dictionary = {}
var empty_state: Control
var large_text := false
var pending_covers: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	# 大厅是一整页，盖在资源浮动提示之上；通知层仍是 CanvasLayer，保持最上。
	z_index = 120
	build_header()
	scroll = ScrollContainer.new()
	scroll.name="ArcadeScroll"
	scroll.position=Vector2(MARGIN, CONTENT_TOP)
	scroll.size=Vector2(CONTENT_W, CONTENT_H)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus=true
	add_child(scroll)
	cards = VBoxContainer.new()
	cards.name="ArcadeSections"
	cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cards.custom_minimum_size=Vector2(CONTENT_W, CONTENT_H)
	cards.add_theme_constant_override("separation", 12)
	scroll.add_child(cards)
	_draw_bottom_bar()

func _draw_bottom_bar() -> void:
	var hint: Label = _text(self, "点摊位直接开局 · Esc 返回主线", Vector2(MARGIN + 2, 690), 10, Kit.INK_MUTED)
	hint.size = Vector2(420, 18)
	hint.modulate.a = .85
	easy = Button.new()
	easy.name="ArcadeEasy"
	easy.text="轻松模式 · 关"
	easy.position=Vector2(1096, 678)
	easy.size=Vector2(152, 34)
	easy.theme_type_variation="GhostButton"
	easy.focus_mode=Control.FOCUS_ALL
	easy.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	easy.tooltip_text="轻松模式：延长小游戏时限并放宽判定，保存后对本局生效。"
	easy.pressed.connect(func(): easy_mode_requested.emit())
	add_child(easy)
	if model != null:
		easy.text="轻松模式 · " + ("已开启" if model.state.settings.easy_play else "已关闭")

# ---------------------------------------------------------------- 画面底色

func _draw() -> void:
	var page := Rect2(Vector2.ZERO, size)
	draw_rect(page, Color("f4e8d0"))
	# 远景：一小片暖色天光和脚下的草地，让整页像集市入口而不是后台。
	draw_rect(Rect2(0, 0, size.x, 132), Color("f7eeda"))
	var glow := [Color("fbf4e2"), Color("f6e9cf"), Color("efdfc0")]
	for i in range(3):
		draw_rect(Rect2(0, 34 + i * 32, size.x, 32), Color(glow[i], .55))
	# 木梁
	draw_rect(Rect2(0, 0, size.x, BEAM_H), WOOD_DARK)
	draw_rect(Rect2(0, 3, size.x, 4), Color(WOOD_LIGHT, .55))
	draw_rect(Rect2(0, BEAM_H - 3, size.x, 3), Color(0, 0, 0, .18))
	_draw_canopy()
	# 棚下的暖影，正好压住内容区上沿。
	draw_rect(Rect2(0, BEAM_H + CANOPY_H - 6, size.x, 10), Color(.42, .31, .18, .05))
	draw_rect(Rect2(0, BEAM_H + CANOPY_H + 4, size.x, 8), Color(.42, .31, .18, .035))
	_draw_sign()
	_draw_bunting()
	_draw_floor()

## 布棚：一排交替色的扇贝下摆，褶线很淡，只在近处看得见。
func _draw_canopy() -> void:
	var w := 96.0
	var top := float(BEAM_H)
	var hem := top + float(CANOPY_H) - 18.0
	var count := int(ceil(size.x / w)) + 1
	for i in range(count):
		var x0 := -40.0 + float(i) * w
		var tone: Color = CANOPY_TONES[i % CANOPY_TONES.size()]
		draw_rect(Rect2(x0, top, w + 1.0, hem - top + 2.0), tone)
		var pts := PackedVector2Array()
		for s in range(15):
			var a := PI * float(s) / 14.0
			pts.append(Vector2(x0 + w * .5 - cos(a) * w * .5, hem + sin(a) * 18.0))
		pts.append(Vector2(x0 + w, hem))
		pts.append(Vector2(x0, hem))
		draw_colored_polygon(pts, tone)
		# 一条淡褶，避免整片色块
		draw_line(Vector2(x0 + w * .5, top + 4), Vector2(x0 + w * .5, hem + 6), Color(.45, .35, .22, .07), 1.3)
		draw_line(Vector2(x0, hem), Vector2(x0 + w, hem), Color(.45, .35, .22, .12), 1.0)
		draw_line(Vector2(x0 + 2, hem + 2), Vector2(x0 + 2, hem + 12), Color(.45, .35, .22, .05), 6.0)
		draw_line(Vector2(x0, top), Vector2(x0, hem + 12), Color(.45, .35, .22, .05), 1.0)

func _draw_sign() -> void:
	var sign := Rect2(148, 18, 356, 76)
	draw_style_box(Kit.paper(Color(.30, .20, .11, .18), Color(0, 0, 0, 0), 14, 0, 8), Rect2(sign.position + Vector2(3, 6), sign.size))
	draw_style_box(Kit.paper(WOOD, WOOD_DARK, 14, 3), sign)
	draw_style_box(Kit.paper(Color("9d764f"), Color("6d4e30"), 11, 1), sign.grow(-5))
	# 木纹：几道顺着板子的浅线，不追求每块都不同。
	for i in range(5):
		var y := sign.position.y + 12 + float(i) * 11.0
		draw_line(Vector2(sign.position.x + 10, y), Vector2(sign.end.x - 10, y + sin(float(i) * 2.1) * 2.0), Color(.35, .24, .14, .12), 1.2)
	for corner in [Vector2(6, 6), Vector2(sign.size.x - 6, 6), Vector2(6, sign.size.y - 6), Vector2(sign.size.x - 6, sign.size.y - 6)]:
		draw_circle(sign.position + corner, 3.2, Color("e2c99c"))
		draw_circle(sign.position + corner, 1.5, Color(.35, .24, .14, .5))

## 一串小三角旗从招牌右侧拉到金币牌，把顶部的空档填满而不抢戏。
func _draw_bunting() -> void:
	var from := Vector2(516, 70)
	var to := Vector2(1038, 70)
	var sag := 16.0
	var points: Array[Vector2] = []
	for i in range(15):
		var t := float(i) / 14.0
		points.append(from.lerp(to, t) + Vector2(0, sin(t * PI) * sag))
	for i in range(points.size() - 1):
		draw_line(points[i], points[i + 1], Color(.42, .31, .18, .40), 1.3, true)
	var tones := [Color("e8a06b"), Color("e2bd76"), Color("a9c08a"), Color("d99a96"), Color("f3e3c4"), Color("93b6bd")]
	for i in range(points.size() - 1):
		var top := points[i]
		var tip := top + Vector2(7.0, 18.0)
		var shape := PackedVector2Array([top + Vector2(-7, 0), top + Vector2(7, 0), tip])
		draw_colored_polygon(shape, Color(tones[i % tones.size()], .88))
		draw_line(top + Vector2(-7, 0), tip, Color(.42, .31, .18, .16), 1.0, true)

## 地面：一条木地板压条和几簇边角草，把内容区托住。
func _draw_floor() -> void:
	var y := size.y - 52.0
	draw_rect(Rect2(0, y, size.x, size.y - y), Color("efe1c6"))
	draw_rect(Rect2(0, y, size.x, 5), Color("d8c3a0"))
	draw_rect(Rect2(0, y + 5, size.x, 2), Color(1, 1, 1, .25))
	for i in range(7):
		var x := 60.0 + float(i) * 186.0
		var sway := sin(float(i) * 1.7) * 3.0
		draw_line(Vector2(x, size.y - 12), Vector2(x + sway, size.y - 30), Color(.36, .45, .23, .30), 1.4, true)
		draw_line(Vector2(x + 4, size.y - 12), Vector2(x + 4 + sway * 1.4, size.y - 25), Color(.36, .45, .23, .22), 1.2, true)

# ---------------------------------------------------------------- 顶部

func build_header() -> void:
	back = Button.new()
	back.name="ArcadeHubBack"
	back.text="‹ 返回主线"
	back.position=Vector2(MARGIN, 28)
	back.size=Vector2(96, 40)
	for state in ["normal","hover","pressed","disabled"]:
		var fill := Color("f6e7cc") if state != "pressed" else Color("e8d3ad")
		back.add_theme_stylebox_override(state, Kit.paper(fill, Color("c9a97c"), 10, 2, 2 if state == "normal" else 3))
	back.add_theme_stylebox_override("focus", Kit.outline(Color("f4e2ac"), 10, 2))
	back.add_theme_color_override("font_color", Kit.INK_SOFT)
	back.add_theme_color_override("font_hover_color", Kit.INK)
	_size_text(back, 13)
	back.focus_mode=Control.FOCUS_ALL
	back.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	back.tooltip_text="返回主线 · Esc"
	back.pressed.connect(func(): back_requested.emit())
	add_child(back)

	var title: Label = _text(self, "萝卜游乐园", Vector2(168, 26), 25, Color("fff4dc"))
	title.theme_type_variation="HeroTitle"
	title.size=Vector2(320, 32)
	title.name="HubTitle"
	title.add_theme_color_override("font_color", Color("fff4dc"))
	title.add_theme_color_override("font_shadow_color", Color(.24, .15, .07, .55))
	title.add_theme_constant_override("shadow_offset_x", 1)
	title.add_theme_constant_override("shadow_offset_y", 2)
	var subtitle: Label = _text(self, "守住萝卜田 · 小游戏集市", Vector2(169, 62), 10, Color("f2dcb6"))
	subtitle.size=Vector2(300, 16)
	subtitle.add_theme_color_override("font_color", Color("f0d9b2"))

	tabs = HBoxContainer.new()
	tabs.name="ArcadeTabs"
	tabs.position=Vector2(320, TAB_TOP)
	tabs.add_theme_constant_override("separation", 8)
	add_child(tabs)
	var group := ButtonGroup.new()
	for name in TAB_ORDER:
		var tab := Button.new()
		tab.text=name
		tab.toggle_mode=true
		tab.button_group=group
		_size_text(tab, 13)
		tab.custom_minimum_size=Vector2(TAB_W, TAB_H)
		tab.focus_mode=Control.FOCUS_ALL
		tab.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		tab.pressed.connect(select_filter.bind(name))
		tabs.add_child(tab)
		tab_buttons[name]=tab

	var wallet_panel := Panel.new()
	wallet_panel.name="ArcadeWallet"
	wallet_panel.position=Vector2(1050, 26)
	wallet_panel.size=Vector2(200, 48)
	wallet_panel.mouse_filter=Control.MOUSE_FILTER_STOP
	wallet_panel.tooltip_text="金币 · 通关、小院收获与小游戏结算获得"
	wallet_panel.add_theme_stylebox_override("panel", Kit.paper(Color("fdf3da"), Color("c8a97c"), 12, 2, 3))
	add_child(wallet_panel)
	var coin := TextureRect.new()
	coin.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.texture=Kit.coin_icon(48)
	coin.position=Vector2(9, 9)
	coin.size=Vector2(30, 30)
	coin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	wallet_panel.add_child(coin)
	wallet_coin = coin
	var caption: Label = _text(wallet_panel, "金币", Vector2(46, 5), 9, Kit.INK_MUTED)
	caption.size=Vector2(146, 13)
	wallet = _text(wallet_panel, "0", Vector2(46, 18), 17, Kit.COIN_INK)
	wallet.size=Vector2(146, 24)
	wallet.clip_text=true

func select_filter(name: String) -> void:
	var changed := filter != name
	filter = name
	for key in tab_buttons:
		var tab: Button = tab_buttons[key]
		tab.set_pressed_no_signal(key == name)
		_style_tab(tab, key == name)
	if changed:
		scroll.scroll_vertical=0
	rebuild_body()

func _style_tab(tab: Button, active: bool) -> void:
	if tab.has_meta(&"active_style") and tab.get_meta(&"active_style") == active:
		return
	tab.set_meta(&"active_style", active)
	var normal := Kit.paper(Color("f6e7cc"), Color("c9a97c"), 9, 1, 1)
	var hover := Kit.paper(Color("fdf2dc"), Color("b08b60"), 9, 1, 2)
	if active:
		normal=Kit.paper(Color("8a6444"), Color("5b4128"), 9, 2, 3)
		hover=normal
	tab.add_theme_stylebox_override("normal",normal)
	tab.add_theme_stylebox_override("hover",hover)
	tab.add_theme_stylebox_override("pressed",normal)
	tab.add_theme_stylebox_override("hover_pressed",normal)
	tab.add_theme_stylebox_override("focus",Kit.outline(Color("f4e2ac"),9,2))
	tab.add_theme_color_override("font_color",Color("fff4dc") if active else Kit.INK_SOFT)
	tab.add_theme_color_override("font_hover_color",Color("fff9ec") if active else Kit.INK)
	tab.add_theme_color_override("font_pressed_color",Color("fff4dc") if active else Kit.INK)
	tab.add_theme_color_override("font_hover_pressed_color",Color("fff4dc") if active else Kit.INK)

func refresh_header(coins: String, easy_mode: bool) -> void:
	if wallet == null:
		return
	wallet.text=coins
	if is_instance_valid(easy):
		easy.text="轻松模式 · " + ("已开启" if easy_mode else "已关闭")

func cover_ready(id: String, texture: Texture2D) -> void:
	if stalls.has(id):
		var card: StallCard = stalls[id]
		card.cover = texture
		card.queue_redraw()

func enter(source: Object, art_source: Object, resume_scroll: bool = false) -> void:
	model=source
	art=art_source
	var inherited: Theme = theme
	if inherited == null and get_parent() != null:
		inherited = get_parent().theme
	if inherited != null:
		Kit.install(inherited, model.state.settings.large_text)
	var active: String = Registry.session_kind(model.state.camp)
	if not active.is_empty():
		_remember(active)
	refresh_header(model.Economy.format(model.state.profile.coins), model.state.settings.easy_play)
	_refresh_settings()
	if not resume_scroll:
		scroll.scroll_vertical = 0
	show()
	select_filter(filter if resume_scroll else ALL)
	back.grab_focus()

func leave() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	hide()
	if is_instance_valid(focus) and is_ancestor_of(focus):
		focus.release_focus()
	for stall in stalls.values():
		_set_hover(stall, true)

func _refresh_settings() -> void:
	var enabled: bool = model.state.settings.large_text
	if large_text == enabled:
		return
	large_text = enabled
	for control in find_children("*", "Control", true, false):
		if control.has_meta(&"arcade_font_size"):
			_size_text(control, control.get_meta(&"arcade_font_size"))

func _size_text(control: Control, point_size: int) -> void:
	control.set_meta(&"arcade_font_size", point_size)
	control.add_theme_font_size_override("font_size", point_size + (2 if large_text else 0))

func _remember(id: String) -> void:
	recent.erase(id)
	recent.push_front(id)
	while recent.size() > 6:
		recent.pop_back()

func _facet_entries(name: String) -> Array:
	var all: Array = Registry.entries()
	match name:
		LEVELS:
			return all.filter(func(entry): return bool(entry.get("levels", false)))
		SCORES:
			return all.filter(func(entry): return bool(entry.get("high_score", false)))
		CABINET:
			return all.filter(func(entry): return entry.economy == "coin_wager")
		CARDS:
			return all.filter(func(entry): return entry.economy == "purchase" or entry.handler == "open_card_cabinet")
		RECENT:
			var picked: Array = []
			for id in recent:
				var entry := Registry.game(id)
				if not entry.is_empty():
					picked.append(entry)
			return picked
	return all

# ---------------------------------------------------------------- 摊位墙

func rebuild_body() -> void:
	if grid == null:
		grid = GridContainer.new()
		grid.name = "ArcadeGrid"
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", GAP)
		grid.add_theme_constant_override("v_separation", ROW_GAP)
		cards.add_child(grid)
		for entry in Registry.entries():
			var card := _build_card(entry)
			stalls[entry.id] = card
			grid.add_child(card)
	var entries := _facet_entries(filter)
	var shown: Dictionary = {}
	for index in entries.size():
		var entry: Dictionary = entries[index]
		var card: StallCard = stalls[entry.id]
		shown[entry.id] = true
		card.show()
		if card.get_index() != index:
			grid.move_child(card, index)
	_refresh_cards()
	for id in stalls:
		var card: StallCard = stalls[id]
		if card.visible and not shown.has(id):
			card.hide()
			_set_hover(card, true)
	if entries.is_empty() and empty_state == null:
		empty_state = _empty_state()
		cards.add_child(empty_state)
	if empty_state != null:
		empty_state.visible = entries.is_empty()
	grid.visible = not entries.is_empty()

func _build_card(entry: Dictionary) -> StallCard:
	var card := StallCard.new()
	card.name = "ArcadeCard_" + str(entry.id)
	card.custom_minimum_size = Vector2(CARD_W, CARD_H)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.info_h = INFO_H
	card.title_text = _title_of(entry)
	card.meta_text = " · ".join(_type_tags(entry))
	if not pending_covers.has(entry.id):
		card.cover = Registry.cover(entry, art)
	card.kind = _kind_tone(entry)
	card.resized.connect(func(): card.pivot_offset = card.size * .5; card.queue_redraw())
	var glow := Panel.new()
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.offset_left = -2; glow.offset_top = -2; glow.offset_right = 2; glow.offset_bottom = 2
	glow.add_theme_stylebox_override("panel", Kit.outline(Color("f6d79a"), 13, 2))
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.hide()
	card.add_child(glow)
	card.glow = glow
	card.action = _overlay(card, "Arcade_" + str(entry.id))
	card.action.pressed.connect(_launch.bind(str(entry.id), 1))
	_bind_hover(card, card.action)
	if entry.resume == "checkpoint":
		var resume_button := Button.new()
		resume_button.theme_type_variation = "GhostButton"
		resume_button.add_theme_stylebox_override("normal", Kit.paper(Color("f9e7bd"), Color("d5b06a"), 8, 1))
		resume_button.add_theme_stylebox_override("hover", Kit.paper(Color("fdf2d4"), Color("b98f42"), 8, 1))
		resume_button.add_theme_stylebox_override("pressed", Kit.paper(Color("eed6a4"), Color("b98f42"), 8, 1))
		resume_button.add_theme_stylebox_override("focus", Kit.outline(Kit.LEAF, 8, 1))
		resume_button.add_theme_color_override("font_color", Color("6b4a22"))
		_size_text(resume_button, 10)
		resume_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		resume_button.offset_left = -92
		resume_button.offset_top = 8
		resume_button.offset_right = -10
		resume_button.offset_bottom = 34
		resume_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		resume_button.hide()
		card.add_child(resume_button)
		card.resume_button = resume_button
		resume_button.pressed.connect(func(): _launch(str(entry.id), card.checkpoint))
		_bind_hover(card, resume_button)
	return card

func _refresh_cards() -> void:
	var active := Registry.session_kind(model.state.camp)
	var pending_pack: bool = not model.state.profile.get("card_pack_pending", {}).is_empty()
	var checkpoint: int = model.camp_goals.breakout_checkpoint() if active.is_empty() else 0
	for id in stalls:
		var entry := Registry.game(id)
		var card: StallCard = stalls[id]
		var locked := not Registry.enabled(entry, model)
		var resuming: bool = active == id and not entry.resume.is_empty()
		var pending: bool = id == "play_pack" and pending_pack
		var state := "未解锁" if locked else "本局进行中" if resuming else "待开卡包" if pending else ""
		var title := _title_of(entry)
		card.action.disabled = locked
		card.action.tooltip_text = "通关后解锁" if locked else title + " · " + Registry.action_label(entry, model, resuming)
		card.update_text(title, state, locked, large_text)
		if card.resume_button != null:
			card.checkpoint = checkpoint
			card.resume_button.visible = not locked and checkpoint > 1
			if card.resume_button.visible:
				card.resume_button.text = "续玩 %d 关" % checkpoint
				card.resume_button.tooltip_text = "从第 %d 关继续，保留已通过的关卡" % checkpoint
		if card.visible and model.state.settings.reduced_motion and (card.hover_tween != null or card.scale != Vector2.ONE):
			_set_hover(card, true)

func _overlay(parent: Control, node_name: String) -> Button:
	var button := Button.new()
	button.name=node_name
	button.text=""
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.focus_mode=Control.FOCUS_ALL
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(button)
	return button

func _bind_hover(card: StallCard, button: Button) -> void:
	var update := func(): _set_hover(card)
	button.mouse_entered.connect(update)
	button.mouse_exited.connect(update)
	button.focus_entered.connect(update)
	button.focus_exited.connect(update)

func _set_hover(card: StallCard, immediate: bool = false) -> void:
	var on := card.is_visible_in_tree() and (
		(not card.action.disabled and (card.action.is_hovered() or card.action.has_focus())) or
		(card.resume_button != null and card.resume_button.visible and
		(card.resume_button.is_hovered() or card.resume_button.has_focus())))
	var reduced: bool = model.state.settings.reduced_motion
	var target := Vector2.ONE * 1.018 if on and not reduced else Vector2.ONE
	if card.hovered_now == on and (not immediate or (card.hover_tween == null and card.scale == target)):
		return
	card.hovered_now = on
	card.glow.visible = on
	var weight := 1.0 if on else 0.0
	if card.hover_tween != null:
		card.hover_tween.kill()
		card.hover_tween = null
	if immediate or reduced:
		card.scale = target
		card.hover = weight
		card.queue_redraw()
		return
	var tween := card.create_tween().set_parallel()
	card.hover_tween = tween
	tween.tween_property(card, "scale", target, .15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(value: float): card.hover = value; card.queue_redraw(), card.hover, weight, .15)
	tween.chain().tween_callback(func(): card.hover_tween = null)

func _empty_state() -> Control:
	var panel := Panel.new()
	panel.custom_minimum_size=Vector2(CONTENT_W, 260)
	panel.add_theme_stylebox_override("panel", Kit.paper(Color("fbf2e0"), Color("d9c3a0"), 14, 1, 2))
	var title := _text(panel, "还没有游玩记录", Vector2(34, 56), 21, Kit.INK)
	title.theme_type_variation="SectionTitle"
	var note := _text(panel, "在「全部游戏」里挑一个摊位，回来就会挂在这里。", Vector2(35, 96), 11, Kit.INK_MUTED)
	var browse := Button.new()
	browse.text="去看看九个摊位"
	browse.position=Vector2(34, 132)
	browse.size=Vector2(160, 40)
	browse.theme_type_variation="NavChip"
	browse.focus_mode=Control.FOCUS_ALL
	browse.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	browse.pressed.connect(func(): select_filter(ALL))
	panel.add_child(browse)
	return panel

func _title_of(entry: Dictionary) -> String:
	return str(tr(entry.title))

func _type_tags(entry: Dictionary) -> Array[String]:
	# 分类角标交给卡面，信息条只留玩家实际能获得的东西。
	var tags: Array[String] = []
	if bool(entry.get("levels", false)):
		tags.append("关卡进度")
	if bool(entry.get("high_score", false)):
		tags.append("最高分")
	if entry.economy == "coin_wager":
		tags.append("金币投入")
	if entry.economy == "purchase":
		tags.append("金币开包")
	if entry.get("resume", "") in ["checkpoint", "saved_route", "saved_round", "pending_purchase"]:
		tags.append("可续玩")
	if tags.is_empty():
		tags.append("轻松一局")
	return tags

func _kind_tag(entry: Dictionary) -> String:
	if entry.economy == "purchase":
		return "卡包"
	if entry.economy == "coin_wager":
		return "机台"
	if bool(entry.get("levels", false)):
		return "闯关"
	if bool(entry.get("high_score", false)):
		return "分数"
	return "休闲"

func _kind_tone(entry: Dictionary) -> Color:
	if entry.economy == "purchase":
		return Kit.ROSE
	if entry.economy == "coin_wager":
		return Kit.GOLD
	if entry.id == "play_sky":
		return Kit.SKY
	return Kit.LEAF

func _launch(id: String, stage: int) -> void:
	if not Registry.enabled(Registry.game(id), model):
		return
	_remember(id)
	game_requested.emit(id, stage)

func _text(parent: Node, value: String, position: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text=value
	label.position=position
	_size_text(label, font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

# ---------------------------------------------------------------- 摊位招牌

## 一块手绘摊位招牌：木框、封面插画、底部米色信息板。
## 所有内容都在 _draw 里，缩放时不会错位；只有文字用 Label。
class StallCard extends Control:
	const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
	var cover: Texture2D
	var title_text := ""
	var meta_text := ""
	var state_text := ""
	var state_tone := Kit.INK_MUTED
	var kind := Kit.LEAF
	var hover := 0.0
	var hovered_now := false
	var hover_tween: Tween = null
	var dim := Color(1, 1, 1)
	var info_h := 40.0
	var title_label: Label
	var meta_label: Label
	var state_label: Label
	var glow: Panel
	var action: Button
	var resume_button: Button
	var checkpoint := 0
	var large := false
	static var shadow_style := Kit.paper(Color(.34, .23, .13, .16), Color.TRANSPARENT, 13, 0, 9)
	static var body_style := Kit.paper(Color("f8eed9"), Color("5b4128"), 13, 1)
	var frame_style := Kit.paper(Color.TRANSPARENT, Color("8a6444"), 11, 3)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_label = _label(15, Kit.INK, Control.PRESET_BOTTOM_WIDE)
		title_label.name = "CardTitle"
		title_label.offset_left = 15
		title_label.offset_right = -86
		title_label.offset_top = -info_h + 3.0
		title_label.offset_bottom = -info_h + 23.0
		meta_label = _label(9, Kit.INK_MUTED, Control.PRESET_BOTTOM_WIDE)
		meta_label.name = "CardMeta"
		meta_label.offset_left = 15
		meta_label.offset_right = -14
		meta_label.offset_top = -info_h + 22.0
		meta_label.offset_bottom = -info_h + 35.0
		state_label = _label(9, state_tone, Control.PRESET_BOTTOM_RIGHT)
		state_label.offset_left = -84
		state_label.offset_right = -14
		state_label.offset_top = -info_h + 5.0
		state_label.offset_bottom = -info_h + 21.0
		state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		refresh_text()

	func _label(size_px: int, ink: Color, preset: int) -> Label:
		var node := Label.new()
		node.add_theme_font_size_override("font_size", size_px)
		node.add_theme_color_override("font_color", ink)
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.clip_text = true
		node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(node)
		node.set_anchors_preset(preset)
		return node

	func update_text(title: String, state: String, locked: bool, large_size: bool) -> void:
		var shade := Color(.80, .78, .74) if locked else Color.WHITE
		if title_text == title and state_text == state and dim == shade and large == large_size:
			return
		title_text = title
		state_text = state
		state_tone = Kit.INK_MUTED if locked else Color("a9812f")
		dim = shade
		large = large_size
		refresh_text()

	func refresh_text() -> void:
		if title_label == null:
			return
		var step := 2 if large else 0
		title_label.add_theme_font_size_override("font_size", 15 + step)
		meta_label.add_theme_font_size_override("font_size", 9 + step)
		state_label.add_theme_font_size_override("font_size", 9 + step)
		title_label.text = title_text
		meta_label.text = meta_text
		state_label.text = state_text
		state_label.add_theme_color_override("font_color", state_tone)
		state_label.visible = not state_text.is_empty()
		queue_redraw()

	func _draw() -> void:
		var full := Rect2(Vector2.ZERO, size)
		var body := Color("f8eed9")
		# 落影：只在下方，不给卡片加一圈均匀描边。
		draw_style_box(shadow_style, Rect2(3, 7, size.x - 6, size.y - 6))
		var frame := Color("8a6444").lerp(Color("b5895a"), clampf(hover, 0.0, 1.0))
		draw_style_box(body_style, full)
		frame_style.border_color = frame
		draw_style_box(frame_style, full.grow(-1))
		var inner := Rect2(5, 5, size.x - 10, size.y - 10)
		if cover != null:
			# Keep the illustration's aspect: stretching a painted cover is what
			# makes a hand-painted stall look like a stretched web banner.
			var source := cover.get_size()
			var ratio := inner.size.x / inner.size.y
			var region := Rect2(Vector2.ZERO, source)
			if source.x / source.y > ratio:
				var crop_w := source.y * ratio
				region = Rect2((source.x - crop_w) * .5, 0, crop_w, source.y)
			else:
				var crop_h := source.x / ratio
				region = Rect2(0, (source.y - crop_h) * .5, source.x, crop_h)
			draw_texture_rect_region(cover, inner, region, dim)
			draw_rect(Rect2(inner.position, Vector2(inner.size.x, 1.5)), Color(1, 1, 1, .20))
		else:
			draw_rect(inner, Color(kind, .55))
			draw_circle(inner.get_center(), minf(inner.size.x, inner.size.y) * .26, Color(1, 1, 1, .28))
		var plate_h := info_h
		var plate := Rect2(5, size.y - 5 - plate_h, size.x - 10, plate_h)
		draw_rect(plate, Color("f2e0bd"))
		draw_line(Vector2(plate.position.x, plate.position.y), Vector2(plate.end.x, plate.position.y), Color("b08b60"), 2.0)
		draw_line(Vector2(plate.position.x, plate.position.y + 2), Vector2(plate.end.x, plate.position.y + 2), Color(1, 1, 1, .55), 1.0)
		# 品类色只留一个小方点，代替重复的“机台/闯关”标签。
		draw_rect(Rect2(plate.position.x + 7, plate.position.y + 4, 4, 4), Color(kind, .9))
		if hover > 0.0:
			draw_rect(inner, Color(1, .93, .74, .07 * hover))
		# 封面与信息条都是矩形，圆角只存在于外框。把四个圆角外侧补回卡片底色，
		# 内容看起来就像被圆角裁过：不需要 SubViewport，也不需要每张卡一个 Shader。
		_round_corners(inner, 8.0, body)
		# 木框受光的一侧：左上一条浅高光，右下一条暗边。
		draw_line(Vector2(9, 4), Vector2(size.x - 9, 4), Color(1, .94, .82, .55), 1.4)
		draw_line(Vector2(4, 9), Vector2(4, size.y - 9), Color(1, .94, .82, .30), 1.2)
		draw_line(Vector2(size.x - 4, 12), Vector2(size.x - 4, size.y - 9), Color(.32, .22, .13, .22), 1.2)

	## Fill the four spandrels of a rounded rectangle: the exact area a square
	## child leaves uncovered inside a rounded parent.
	func _round_corners(rect: Rect2, radius: float, fill: Color) -> void:
		var r := minf(radius, minf(rect.size.x, rect.size.y) * .5)
		if r <= .5:
			return
		_corner(Vector2(rect.position.x, rect.position.y), Vector2(1, 1), -PI * .5, r, fill)
		_corner(Vector2(rect.end.x, rect.position.y), Vector2(-1, 1), 0.0, r, fill)
		_corner(Vector2(rect.end.x, rect.end.y), Vector2(-1, -1), PI * .5, r, fill)
		_corner(Vector2(rect.position.x, rect.end.y), Vector2(1, -1), PI, r, fill)

	func _corner(corner: Vector2, inward: Vector2, start: float, r: float, fill: Color) -> void:
		var pivot := corner + inward * r
		var points := PackedVector2Array([corner])
		for step in range(7):
			var angle := start - PI * .5 * float(step) / 6.0
			points.append(pivot + Vector2(cos(angle), sin(angle)) * r)
		draw_colored_polygon(points, fill)
