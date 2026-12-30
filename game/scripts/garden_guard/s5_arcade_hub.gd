extends Control
## S7 萝卜游乐园 · 田园嘉年华。
##
## 1 + 2 + 6 的非对称布局：左边一张主推荐海报，右边两张次推荐，下面六个紧凑项目。
## 精选位、顺序、主题色与封面裁切全部来自 data/s7_arcade_lobby.json；这里只负责
## 排版、悬停动效和入口状态。启动、结算、窗口与存档仍走既有接口。

signal back_requested
signal game_requested(id: String, stage: int)
signal easy_mode_requested

## 画布子类：Godot 只允许在节点自己的 _draw 里绘制，所以把静态场景、招牌、
## 彩旗和花瓣各自包成一个小节点，绘制内容仍写在下方的主脚本里。
class Board extends Control:
	var host: Node
	func _draw() -> void:
		host._paint_board(self)

class Sign extends Control:
	var host: Node
	func _draw() -> void:
		host._paint_sign(self)

class Bunting extends Control:
	var host: Node
	func _draw() -> void:
		host._paint_bunting(self)

class Petal extends Control:
	var tint := Color("f2c7c0")
	func _draw() -> void:
		draw_circle(Vector2(5, 5), 3.6, tint)
		draw_circle(Vector2(5, 3), 1.6, Color(1, 1, 1, .55))

const Registry = preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
const Cards = preload("res://scripts/garden_guard/s7_lobby_cards.gd")
const Lobby = preload("res://scripts/garden_guard/s7_arcade_lobby.gd")
const Milestones = preload("res://scripts/garden_guard/s5_arcade_milestones.gd")
const CollectionModal = preload("res://scripts/garden_guard/s7_collection_modal.gd")
const WindowAudio = preload("res://scripts/garden_guard/audio_service.gd")

const ALL := "全部游戏"
const TAB_ORDER := [ALL]

const STAGE := Vector2(1280, 720)
const MARGIN := 24
const FEATURE_TOP := 78
const FEATURE_H := 294
const HERO_W := 620
const SIDE_X := 640
const SIDE_W := 600
const SIDE_H := 141
const SIDE_GAP := 12
const DIVIDER_TOP := 372
const DIVIDER_H := 36
const GRID_TOP := 408
const GREETER_SIZE := Vector2(75, 92)
const GREETER_FEET := Vector2(MARGIN + HERO_W - 64, DIVIDER_TOP + 11)
const TILE_W := 400
const TILE_H := 142
const TILE_GAP_X := 12
const TILE_GAP_Y := 10

const PAGE := Color("f2f0dc")
const PAGE_FEATURE := Color("f2f0dc")
const PAGE_TILE := Color("f2f0dc")
const SKY := Color("d5eaee")
const GRASS := Color("b8d48e")
const WOOD := Color("a97a4c")
const WOOD_DARK := Color("6b4a2c")

var scroll: ScrollContainer
var cards: Control
var board: Control
var wallet: Label
var wallet_coin: Control
var back: Button
var stalls: Dictionary = {}
var model: Object
var art: Object
var filter := ALL
var recent: Array[String] = []
var large_text := false
var grid: GridContainer
var hero_row: Control
var tabs: HBoxContainer = null
var tab_buttons: Dictionary = {}
var easy: Button = null
var sign: Control
var sign_tween: Tween
var bunting: Control
var petals: Array[Control] = []
var ambient_tweens: Array[Tween] = []
var recent_chip: Panel
var recent_name: Label
var recent_chevron: Label
var recent_bar: Panel
var recent_bar_style: StyleBoxFlat
var recent_hit: Button
var collection_chip: Panel
var collection_text: Label
var collection_hit: Button
var collection_modal: Control
var peek: TextureRect
var hero_awning: Panel
var greeter: TextureRect
var greeter_speech: Panel
var garland_box: StyleBoxTexture
var cta: Button
var clock := 0.0
var built := false
var arrival := AudioStreamPlayer.new()
var last_arrival_ms := -10000
var return_focus: WeakRef

func _ready() -> void:
	add_child(arrival)
	arrival.bus = WindowAudio.WINDOW_BUS
	arrival.volume_db = -9.0
	arrival.stream = WindowAudio.Cadence.fair_arrival()
	hidden.connect(arrival.stop)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# 大厅是一整页，盖在资源浮动提示之上；通知层仍是 CanvasLayer，保持最上。
	z_index = 120
	_build_scroll()
	_build_header()
	_build_divider()
	_build_ambient()
	resized.connect(_fit)
	get_viewport().size_changed.connect(queue_redraw)
	_fit()
	set_process(false)

# ---------------------------------------------------------------- 结构

func _build_scroll() -> void:
	scroll = ScrollContainer.new()
	scroll.name = "ArcadeScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	add_child(scroll)
	board = Board.new()
	board.host = self
	board.name = "ArcadeStage"
	board.custom_minimum_size = STAGE
	board.size = STAGE
	board.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(board)
	cards = board

func _fit() -> void:
	if scroll == null:
		return
	var width := minf(size.x, STAGE.x)
	scroll.position = Vector2(maxf(0.0, (size.x - STAGE.x) * .5), maxf(0.0, (size.y - STAGE.y) * .5))
	scroll.size = Vector2(maxf(width, 320.0), minf(size.y, STAGE.y))
	queue_redraw()

func _draw() -> void:
	var extent := get_viewport_rect()
	extent.position -= get_global_position()
	draw_rect(extent, PAGE)
	var top := scroll.position.y
	var bottom := top + scroll.size.y
	if extent.position.y < top:
		draw_rect(Rect2(extent.position, Vector2(extent.size.x, top - extent.position.y)), SKY)
	if extent.end.y > bottom:
		draw_polygon(PackedVector2Array([Vector2(extent.position.x, bottom), Vector2(extent.end.x, bottom),
			extent.end, Vector2(extent.position.x, extent.end.y)]),
			PackedColorArray([GRASS, GRASS, PAGE, PAGE]))

## 静态场景：V2 田园游园会背景图 + 迎宾小鸡脚底投影。
func _paint_board(node: Control) -> void:
	var w := node.size.x
	var h := node.size.y
	var bg := Journal.texture("scene/lobby/lobby_bg")
	if bg != null:
		node.draw_texture_rect(bg, Rect2(0, 0, w, h), false)
	else:
		node.draw_rect(Rect2(0, 0, w, h), PAGE)
	if greeter != null:
		node.draw_set_transform(GREETER_FEET + Vector2(1, -5), 0, Vector2(1, .14))
		node.draw_circle(Vector2.ZERO, 26, Color(.23, .31, .18, .19), true)
		node.draw_set_transform(Vector2.ZERO)

func _tex(alias: String) -> Texture2D:
	if art == null:
		return null
	return art.texture(alias)

# ---------------------------------------------------------------- 顶部

func _build_header() -> void:
	back = Button.new()
	back.name = "ArcadeHubBack"
	back.text = "返回战场"
	back.position = Vector2(MARGIN, 12)
	back.size = Vector2(98, 36)
	var back_normal := Journal.style("scene/lobby/lobby_back_normal")
	var back_hover := Journal.style("scene/lobby/lobby_back_hover")
	var back_pressed := Journal.style("scene/lobby/lobby_back_pressed")
	if back_normal != null:
		back.add_theme_stylebox_override("normal", back_normal)
		back.add_theme_stylebox_override("disabled", back_normal)
	if back_hover != null:
		back.add_theme_stylebox_override("hover", back_hover)
	if back_pressed != null:
		back.add_theme_stylebox_override("pressed", back_pressed)
		back.add_theme_stylebox_override("hover_pressed", back_pressed)
	back.add_theme_stylebox_override("focus", Journal.focus_ring(10))
	for slot in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		back.add_theme_color_override(slot, Journal.INK)
	_size_text(back, 13)
	back.focus_mode = Control.FOCUS_ALL
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back.tooltip_text = "返回战场 · Esc"
	back.pressed.connect(func(): back_requested.emit())
	board.add_child(back)

	# 游乐园招牌：V2 暖木挂牌，轻晃。
	sign = Sign.new()
	sign.host = self
	sign.name = "HubSign"
	sign.position = Vector2(132, 0)
	sign.size = Vector2(248, 64)
	sign.pivot_offset = Vector2(124, 2)
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(sign)
	var title: Label = Label.new()
	title.name = "HubTitle"
	title.text = "萝卜游乐园"
	title.position = Vector2(13, 12)
	title.size = Vector2(222, 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = "HeroTitle"
	_size_text(title, 21)
	title.add_theme_color_override("font_color", Journal.INK)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.add_child(title)
	var subtitle: Label = Label.new()
	subtitle.text = "守住萝卜田 · 田园游园会"
	subtitle.position = Vector2(13, 39)
	subtitle.size = Vector2(222, 15)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_size_text(subtitle, 9)
	subtitle.add_theme_color_override("font_color", Color("8b7457"))
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.add_child(subtitle)

	_build_wallet()
	_build_recent()
	_build_collection_entry()

func _paint_sign(node: Control) -> void:
	var tex := Journal.texture("scene/lobby/lobby_sign")
	if tex != null:
		node.draw_texture_rect(tex, Rect2(0, 0, 248, 64), false)

func _build_wallet() -> void:
	var panel := Panel.new()
	panel.name = "ArcadeWallet"
	panel.position = Vector2(1088, 12)
	panel.size = Vector2(168, 46)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.tooltip_text = "金币 · 通关、小院收获与小游戏结算获得"
	var wallet_skin := Journal.style("scene/lobby/lobby_chip_wallet")
	panel.add_theme_stylebox_override("panel", wallet_skin if wallet_skin != null else Kit.paper(Color("fff8e9"), Color("d6bd97"), 12, 1, 3))
	board.add_child(panel)
	var coin := TextureRect.new()
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var kit_coin := Journal.texture("color/coin")
	coin.texture = kit_coin if kit_coin != null else Kit.coin_icon(48)
	coin.position = Vector2(10, 8)
	coin.size = Vector2(26, 26)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(coin)
	wallet_coin = coin
	var caption: Label = Label.new()
	caption.text = "金币"
	caption.position = Vector2(44, 4)
	caption.size = Vector2(110, 13)
	_size_text(caption, 9)
	caption.add_theme_color_override("font_color", Kit.INK_MUTED)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(caption)
	wallet = Label.new()
	wallet.text = "0"
	wallet.position = Vector2(44, 15)
	wallet.size = Vector2(114, 26)
	wallet.theme_type_variation = "BigNumber"
	_size_text(wallet, 18)
	wallet.add_theme_color_override("font_color", Kit.COIN_INK)
	wallet.clip_text = true
	wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(wallet)

func _build_recent() -> void:
	recent_chip = Panel.new()
	recent_chip.name = "ArcadeRecent"
	recent_chip.position = Vector2(884, 12)
	recent_chip.size = Vector2(186, 46)
	var recent_skin := Journal.style("scene/lobby/lobby_chip_recent")
	recent_chip.add_theme_stylebox_override("panel", recent_skin if recent_skin != null else Kit.paper(Color("fdf6e6"), Color("dccbaa"), 12, 1, 2))
	recent_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(recent_chip)
	recent_bar = Panel.new()
	recent_bar.position = Vector2(9, 11)
	recent_bar.size = Vector2(3, 24)
	recent_bar_style = Kit.borderless(Color("93b46a"), 2)
	recent_bar.add_theme_stylebox_override("panel", recent_bar_style)
	recent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recent_chip.add_child(recent_bar)
	var caption: Label = Label.new()
	caption.text = "最近游玩"
	caption.position = Vector2(19, 5)
	caption.size = Vector2(130, 13)
	_size_text(caption, 9)
	caption.add_theme_color_override("font_color", Kit.INK_MUTED)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recent_chip.add_child(caption)
	recent_name = Label.new()
	recent_name.name = "ArcadeRecentName"
	recent_name.text = "—"
	recent_name.position = Vector2(19, 20)
	recent_name.size = Vector2(130, 20)
	_size_text(recent_name, 12)
	recent_name.add_theme_color_override("font_color", Journal.INK)
	recent_name.clip_text = true
	recent_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	recent_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recent_chip.add_child(recent_name)
	recent_chevron = Label.new()
	recent_chevron.text = "›"
	recent_chevron.position = Vector2(161, 11)
	recent_chevron.size = Vector2(16, 24)
	recent_chevron.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_size_text(recent_chevron, 16)
	recent_chevron.add_theme_color_override("font_color", Kit.INK_MUTED)
	recent_chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recent_chip.add_child(recent_chevron)
	recent_hit = Button.new()
	recent_hit.name = "ArcadeRecentHit"
	recent_hit.text = ""
	recent_hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		recent_hit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	recent_hit.add_theme_stylebox_override("focus", Journal.focus_ring(12))
	recent_hit.mouse_entered.connect(_set_recent_hover.bind(true))
	recent_hit.mouse_exited.connect(_set_recent_hover.bind(false))
	recent_hit.focus_entered.connect(_set_recent_hover.bind(true))
	recent_hit.focus_exited.connect(_set_recent_hover.bind(false))
	recent_hit.pressed.connect(_open_recent)
	recent_chip.add_child(recent_hit)
	_update_recent()

func _set_recent_hover(on: bool) -> void:
	if recent_chip == null:
		return
	var active := on and recent_hit != null and not recent_hit.disabled
	var skin := Journal.style("scene/lobby/lobby_chip_recent_hover" if active else "scene/lobby/lobby_chip_recent")
	if skin != null:
		recent_chip.add_theme_stylebox_override("panel", skin)

func _open_recent() -> void:
	if recent_hit.disabled or recent.is_empty():
		return
	var id := recent[0]
	var entry := Registry.game(id)
	if entry.is_empty():
		return
	var stage := 1
	# A suspended session always resumes its exact board, even when a higher
	# checkpoint exists. A stage > 1 means starting a new round instead.
	if entry.get("resume", "") == "checkpoint" and Registry.session_kind(model.state.camp).is_empty():
		stage = maxi(1, int(model.camp_goals.checkpoint_for(id)))
	_launch(id, stage)

func refresh_header(coins: String, _easy_mode: bool = false) -> void:
	if wallet == null:
		return
	wallet.text = coins
	_update_recent()
	_update_collection_chip()

func _build_collection_entry() -> void:
	collection_chip = Panel.new()
	collection_chip.name = "ArcadeCollection"
	collection_chip.position = Vector2(640, 12)
	collection_chip.size = Vector2(228, 46)
	var chip_skin := Journal.style("scene/lobby/lobby_chip_recent")
	collection_chip.add_theme_stylebox_override("panel", chip_skin if chip_skin != null else Kit.paper(Color("fdf6e6"), Color("dccbaa"), 12, 1, 2))
	collection_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(collection_chip)
	var star := Label.new()
	star.text = "★"
	star.position = Vector2(10, 9)
	star.size = Vector2(24, 28)
	star.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	star.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_size_text(star, 17)
	star.add_theme_color_override("font_color", Color("d28e1e"))
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	collection_chip.add_child(star)
	var caption := Label.new()
	caption.text = "挑战与收藏"
	caption.position = Vector2(36, 5)
	caption.size = Vector2(160, 13)
	_size_text(caption, 9)
	caption.add_theme_color_override("font_color", Kit.INK_MUTED)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	collection_chip.add_child(caption)
	collection_text = Label.new()
	collection_text.name = "ArcadeCollectionProgress"
	collection_text.text = "0/27 星 · 0/9 藏品"
	collection_text.position = Vector2(36, 20)
	collection_text.size = Vector2(166, 20)
	_size_text(collection_text, 12)
	collection_text.add_theme_color_override("font_color", Journal.INK)
	collection_text.clip_text = true
	collection_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	collection_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	collection_chip.add_child(collection_text)
	var chevron := Label.new()
	chevron.text = "›"
	chevron.position = Vector2(204, 11)
	chevron.size = Vector2(16, 24)
	chevron.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_size_text(chevron, 16)
	chevron.add_theme_color_override("font_color", Kit.INK_MUTED)
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	collection_chip.add_child(chevron)
	collection_hit = Button.new()
	collection_hit.name = "ArcadeCollectionHit"
	collection_hit.text = ""
	collection_hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	collection_hit.focus_mode = Control.FOCUS_ALL
	collection_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	collection_hit.tooltip_text = "查看 9 款小游戏的专属挑战、藏品与游乐园成就"
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		collection_hit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	collection_hit.add_theme_stylebox_override("focus", Journal.focus_ring(12))
	collection_hit.mouse_entered.connect(_set_collection_hover.bind(true))
	collection_hit.mouse_exited.connect(_set_collection_hover.bind(false))
	collection_hit.focus_entered.connect(_set_collection_hover.bind(true))
	collection_hit.focus_exited.connect(_set_collection_hover.bind(false))
	collection_hit.pressed.connect(open_collection)
	collection_chip.add_child(collection_hit)

	collection_modal = CollectionModal.new()
	collection_modal.close_requested.connect(close_collection)
	collection_modal.play_requested.connect(_launch)
	add_child(collection_modal)

func _set_collection_hover(on: bool) -> void:
	if collection_chip == null:
		return
	var skin := Journal.style("scene/lobby/lobby_chip_recent_hover" if on else "scene/lobby/lobby_chip_recent")
	if skin != null:
		collection_chip.add_theme_stylebox_override("panel", skin)

func _update_collection_chip() -> void:
	if collection_text == null or model == null:
		return
	var data := Milestones.summary(model.state)
	collection_text.text = "%d/%d 星 · %d/%d 藏品" % [int(data.earned), int(data.total), int(data.crests), int(data.games)]
	if collection_modal != null and collection_modal.visible:
		collection_modal.refresh()

func open_collection() -> void:
	if model == null or collection_modal == null:
		return
	collection_modal.open_for(model, large_text)

func close_collection() -> void:
	if collection_modal != null and collection_modal.visible:
		collection_modal.hide()
		if is_instance_valid(collection_hit):
			collection_hit.grab_focus()

func consume_escape() -> bool:
	if collection_modal != null and collection_modal.visible:
		close_collection()
		return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if visible and consume_escape():
		get_viewport().set_input_as_handled()

func _update_recent() -> void:
	if recent_chip == null:
		return
	var entry := {} if recent.is_empty() else Registry.game(recent[0])
	var has_entry := not entry.is_empty()
	recent_hit.disabled = not has_entry
	recent_hit.focus_mode = Control.FOCUS_ALL if has_entry else Control.FOCUS_NONE
	recent_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if has_entry else Control.CURSOR_ARROW
	recent_chevron.visible = has_entry
	if not has_entry:
		_set_recent_hover(false)
		recent_name.text = "还没有记录"
		recent_name.add_theme_color_override("font_color", Kit.INK_MUTED)
		recent_bar_style.bg_color = Color("cbbda4")
		recent_hit.tooltip_text = "玩过之后，可以从这里快速回到最近玩的项目"
		return
	recent_name.add_theme_color_override("font_color", Kit.INK)
	recent_name.text = _title_of(entry)
	var look := Lobby.look(str(entry.id))
	recent_bar_style.bg_color = Color(str(look.get("accent", "#c2704a")))
	recent_hit.tooltip_text = "回到「%s」" % recent_name.text

# ---------------------------------------------------------------- 分隔与氛围

func _build_divider() -> void:
	bunting = Bunting.new()
	bunting.host = self
	bunting.name = "ArcadeBunting"
	bunting.position = Vector2(0, DIVIDER_TOP)
	bunting.size = Vector2(STAGE.x, DIVIDER_H)
	bunting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bunting.set_process(false)
	board.add_child(bunting)

	var tag := Panel.new()
	tag.name = "ArcadeMoreTag"
	tag.position = Vector2(MARGIN, DIVIDER_TOP + 4)
	tag.size = Vector2(176, 30)
	var sign_skin := Journal.style("scene/lobby/lobby_section_sign")
	tag.add_theme_stylebox_override("panel", sign_skin if sign_skin != null else Kit.paper(Color("fdf7e7"), Color("d9c5a2"), 9, 1, 2))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(tag)
	var label := Label.new()
	label.text = "更多游乐项目"
	label.position = Vector2(29, 3)
	label.size = Vector2(104, 23)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.theme_type_variation = "SectionTitle"
	_size_text(label, 13)
	label.add_theme_color_override("font_color", Journal.INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(label)
	var count_pill := Panel.new()
	count_pill.position = Vector2(135, 5)
	count_pill.size = Vector2(35, 19)
	count_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Journal.apply_surface(count_pill, "pill_muted")
	tag.add_child(count_pill)
	var count := Label.new()
	count.text = "6 项"
	count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_size_text(count, 9)
	count.add_theme_color_override("font_color", Kit.INK_SOFT)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count_pill.add_child(count)

func _paint_bunting(node: Control) -> void:
	if garland_box == null:
		var base := Journal.style("scene/lobby/lobby_garland")
		if base != null:
			garland_box = base.duplicate() as StyleBoxTexture
			# 原图宽 131px（左缘 1px 透明），裁出 130px 周期无缝平铺 8 段。
			garland_box.region_rect = Rect2(1, 0, 130, 34)
	if garland_box != null:
		node.draw_style_box(garland_box, Rect2(212, 2, 1040, 34))
	var pin := Journal.texture("scene/lobby/lobby_garland_pin")
	if pin != null:
		node.draw_texture_rect(pin, Rect2(205, -0.5, 14, 14), false)
		node.draw_texture_rect(pin, Rect2(1245, -0.5, 14, 14), false)

func _build_ambient() -> void:
	for i in range(2):
		var petal := Petal.new()
		petal.name = "ArcadePetal%d" % i
		petal.tint = Color("f2c7c0") if i == 0 else Color("f0dfae")
		petal.size = Vector2(10, 10)
		petal.position = Vector2(-20, DIVIDER_TOP + 6 + i * 12)
		petal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		board.add_child(petal)
		petals.append(petal)

func _start_ambient() -> void:
	if model != null and model.state.settings.reduced_motion:
		_stop_ambient()
		return
	set_process(true)
	bunting.set_process(true)
	if sign_tween == null:
		sign_tween = create_tween().set_loops()
		sign_tween.tween_property(sign, "rotation", 0.008, 3.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		sign_tween.tween_property(sign, "rotation", -0.008, 3.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		sign_tween.play()
	for tween in ambient_tweens:
		tween.play()
	if ambient_tweens.is_empty():
		for i in range(petals.size()):
			var petal := petals[i]
			var tween := create_tween().set_loops()
			tween.tween_interval(2.4 + i * 3.1)
			tween.tween_property(petal, "position", Vector2(STAGE.x + 24, DIVIDER_TOP + 14 + i * 10), 15.0 + i * 4.0)
			tween.tween_callback(func(): petal.position = Vector2(-24, DIVIDER_TOP + 6 + i * 12))
			ambient_tweens.append(tween)
		for tween in ambient_tweens:
			tween.play()

func _stop_ambient() -> void:
	set_process(false)
	bunting.set_process(false)
	if sign_tween != null:
		sign_tween.pause()
	for tween in ambient_tweens:
		tween.pause()

func _process(delta: float) -> void:
	clock += delta
	if clock >= .07:
		clock = 0.0
		bunting.queue_redraw()

# ---------------------------------------------------------------- 内容

func rebuild_body() -> void:
	if built:
		return
	built = true
	_build_featured()
	_build_grid()
	_build_awning()
	_build_peek()
	_build_greeter()
	for id in stalls:
		cover_ready(id, Lobby.cover(id, art))

func _build_awning() -> void:
	hero_awning = Panel.new()
	hero_awning.name = "HeroAwning"
	hero_awning.position = Vector2(12, 56)
	hero_awning.size = Vector2(644, 34)
	hero_awning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Journal.apply_surface(hero_awning, "scene/lobby/lobby_awning_rose")
	board.add_child(hero_awning)

func _build_peek() -> void:
	var spec: Dictionary = Lobby.companions().get("peek", {})
	if spec.is_empty() or art == null:
		return
	var texture := _tex(str(spec.get("texture", "")))
	if texture == null:
		return
	peek = TextureRect.new()
	peek.name = "ArcadePeek"
	peek.texture = texture
	peek.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	peek.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	peek.position = Vector2(550, 8)
	peek.size = Vector2(62, 68)
	peek.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(peek)

func _build_featured() -> void:
	hero_row = Control.new()
	hero_row.name = "ArcadeHero"
	hero_row.position = Vector2(MARGIN, FEATURE_TOP)
	hero_row.size = Vector2(STAGE.x - MARGIN * 2, FEATURE_H)
	hero_row.mouse_filter = Control.MOUSE_FILTER_PASS
	board.add_child(hero_row)
	var hero_done := false
	var side_slot := 0
	for spec in Lobby.featured():
		var id := str(spec.get("id", ""))
		if stalls.has(id):
			continue
		var look := Lobby.look(id)
		var entry := Registry.game(id)
		if entry.is_empty():
			continue
		var is_hero: bool = str(spec.get("slot", "side")) == "hero" and not hero_done
		if not is_hero and side_slot >= 2:
			continue
		var card := Cards.Feature.new()
		card.slot = "hero" if is_hero else "side"
		card.name = "ArcadeCard_" + id
		if is_hero:
			hero_done = true
			card.position = Vector2.ZERO
			card.size = Vector2(HERO_W, FEATURE_H)
			card.configure(look, PAGE_FEATURE, 20.0)
		else:
			card.side_index = side_slot
			card.position = Vector2(SIDE_X, side_slot * (SIDE_H + SIDE_GAP))
			card.size = Vector2(SIDE_W, SIDE_H)
			card.configure(look, PAGE_FEATURE, 12.0)
			side_slot += 1
		hero_row.add_child(card)
		stalls[id] = card
		card.set_panel_light(str(look.get("panel", "")) == "light")
		var hit := _overlay(card, "Arcade_" + id)
		card.action = hit
		hit.pressed.connect(_launch.bind(id, 1))
		_bind_hover(card, hit)
		if is_hero:
			_build_hero_cta(card, id)
		if entry.get("resume", "") == "checkpoint":
			_build_resume(card, id)

func _build_hero_cta(card, id: String) -> void:
	cta = Button.new()
	cta.name = "ArcadeHeroStart"
	cta.text = "开始"
	cta.theme_type_variation = "JournalPrimaryAction"
	cta.position = Vector2(32, card.size.y - 82)
	cta.size = Vector2(176, 44)
	_size_text(cta, 15)
	cta.focus_mode = Control.FOCUS_ALL
	cta.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cta.pressed.connect(_launch.bind(id, 1))
	card.add_child(cta)
	card.cta = cta
	_bind_hover(card, cta)

func _build_greeter() -> void:
	var spec: Dictionary = Lobby.companions().get("greeter", {})
	if spec.is_empty() or art == null:
		return
	var texture := _tex(str(spec.get("texture", "")))
	if texture == null:
		return
	greeter = TextureRect.new()
	greeter.name = "ArcadeGreeter"
	greeter.texture = texture
	greeter.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	greeter.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	greeter.position = GREETER_FEET - Vector2(GREETER_SIZE.x * .5, GREETER_SIZE.y)
	greeter.size = GREETER_SIZE
	greeter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(greeter)
	greeter_speech = Panel.new()
	greeter_speech.name = "GreeterSpeech"
	greeter_speech.position = Vector2(404, 296)
	greeter_speech.size = Vector2(132, 40)
	greeter_speech.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Journal.apply_surface(greeter_speech, "scene/lobby/lobby_speech")
	board.add_child(greeter_speech)
	var line := Label.new()
	line.text = "今天玩点什么呀？"
	line.position = Vector2(10, 6)
	line.size = Vector2(110, 24)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_size_text(line, 11)
	line.add_theme_color_override("font_color", Journal.INK)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	greeter_speech.add_child(line)

func _build_grid() -> void:
	grid = GridContainer.new()
	grid.name = "ArcadeGrid"
	grid.columns = 3
	grid.position = Vector2(MARGIN, GRID_TOP)
	grid.add_theme_constant_override("h_separation", TILE_GAP_X)
	grid.add_theme_constant_override("v_separation", TILE_GAP_Y)
	board.add_child(grid)
	for id in Lobby.tile_order():
		var entry := Registry.game(str(id))
		if entry.is_empty():
			continue
		var look := Lobby.look(str(id))
		var card := Cards.Tile.new()
		card.name = "ArcadeCard_" + str(id)
		card.custom_minimum_size = Vector2(TILE_W, TILE_H)
		card.size = Vector2(TILE_W, TILE_H)
		card.configure(look, PAGE_TILE, 15.0)
		grid.add_child(card)
		stalls[str(id)] = card
		var hit := _overlay(card, "Arcade_" + str(id))
		card.action = hit
		hit.pressed.connect(_launch.bind(str(id), 1))
		_bind_hover(card, hit)
		if entry.get("resume", "") == "checkpoint":
			_build_resume(card, str(id))

func _build_resume(card, id: String) -> void:
	var resume := Button.new()
	resume.name = "ArcadeResume"
	resume.theme_type_variation = "GhostButton"
	var base := Journal.style("scene/lobby/lobby_tag_wheat")
	if base != null:
		var normal := base.duplicate() as StyleBoxTexture
		var hover := base.duplicate() as StyleBoxTexture
		hover.modulate_color = Color(1.04, 1.02, 0.96, 1.0)
		var pressed := base.duplicate() as StyleBoxTexture
		pressed.modulate_color = Color(0.92, 0.89, 0.84, 1.0)
		resume.add_theme_stylebox_override("normal", normal)
		resume.add_theme_stylebox_override("hover", hover)
		resume.add_theme_stylebox_override("pressed", pressed)
		resume.add_theme_stylebox_override("hover_pressed", pressed)
	else:
		resume.add_theme_stylebox_override("normal", Kit.paper(Color(accent_of(id), .92), Color("4a2f14", .55), 8, 1))
	resume.add_theme_stylebox_override("focus", Journal.focus_ring(8))
	for slot in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		resume.add_theme_color_override(slot, Color("8a6414"))
	_size_text(resume, 11 if card.kind == "feature" else 10)
	if card.kind == "feature":
		resume.position = Vector2(card.size.x - 114, 14)
		resume.size = Vector2(98, 26)
	else:
		resume.position = Vector2(card.size.x - 100, 10)
		resume.size = Vector2(88, 22)
	resume.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resume.hide()
	card.add_child(resume)
	card.resume_button = resume
	resume.pressed.connect(func(): _launch(id, card.checkpoint))
	_bind_hover(card, resume)

func accent_of(id: String) -> Color:
	return Color(str(Lobby.look(id).get("accent", "#c08a52")))

func _overlay(parent: Control, node_name: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = ""
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(button)
	return button

func _bind_hover(card: Control, button: Button) -> void:
	# 进入用信号直接点亮（测试与无障碍焦点都走这条路），离开时再按真实
	# 鼠标/焦点状态重算，避免两个热区（整卡 / 续玩）互相抢状态。
	button.mouse_entered.connect(func(): _hover_start(card))
	button.mouse_exited.connect(func(): _set_hover(card))
	button.focus_entered.connect(func(): _hover_start(card))
	button.focus_exited.connect(func(): _set_hover(card))

func _hover_start(card) -> void:
	if card.action != null and card.action.disabled:
		return
	card.reduced = model.state.settings.reduced_motion
	card.set_hover(true, card.reduced)

func _set_hover(card, immediate: bool = false) -> void:
	var on := false
	if card.is_visible_in_tree() and card.action != null and not card.action.disabled:
		on = card.action.is_hovered() or card.action.has_focus()
	var resume: Variant = card.get("resume_button")
	if not on and resume != null and resume.visible:
		on = resume.is_hovered() or resume.has_focus()
	var reduced: bool = model.state.settings.reduced_motion
	card.reduced = reduced
	card.set_hover(on, immediate or reduced)

# ---------------------------------------------------------------- 数据刷新

func select_filter(_name: String) -> void:
	# 分类页签已经合并进一页：保留方法给旧调用与脚本，但不再改变布局。
	filter = ALL

func _title_of(entry: Dictionary) -> String:
	return str(tr(entry.title))

## 只保留真实有值的统计；0 分、0 关这类占位数字不进大厅。
func _stat_line(entry: Dictionary) -> String:
	var raw := Registry.statistics(entry, model)
	if raw.is_empty():
		return ""
	var parts: Array[String] = []
	for part in raw.split(" · "):
		if part.contains("最高 0 分") or part == "通关 0" or part.contains("暂无"):
			continue
		parts.append(part)
	return " · ".join(parts)

func _remember(id: String) -> void:
	recent.erase(id)
	recent.push_front(id)
	while recent.size() > 6:
		recent.pop_back()

func enter(source: Object, art_source: Object, resume_scroll: bool = false) -> void:
	model = source
	art = art_source
	var inherited: Theme = theme
	if inherited == null and get_parent() != null:
		inherited = get_parent().theme
	if inherited != null:
		Kit.install(inherited, model.state.settings.large_text)
	var active: String = Registry.session_kind(model.state.camp)
	if not active.is_empty():
		_remember(active)
	var first_open := not built
	rebuild_body()
	if model != null:
		model.update_achievements()
	if first_open:
		# 静态场景只画一次；之后重进不再整页重绘。
		board.queue_redraw()
	refresh_header(model.Economy.format(model.state.profile.coins), model.state.settings.easy_play)
	_refresh_settings()
	filter = ALL
	if not resume_scroll:
		scroll.scroll_vertical = 0
	show()
	_refresh_cards()
	_start_ambient()
	# Return focus to the actual launch control, not Back (which would turn the
	# next keyboard activation into an unintended exit from the entire park).
	var target := return_focus.get_ref() as BaseButton if return_focus != null and resume_scroll else null
	return_focus = null
	if is_instance_valid(target) and is_ancestor_of(target) and target.is_visible_in_tree() and not target.disabled:
		target.grab_focus()
	else:
		back.grab_focus()
	# A cabinet return restores the same visit. Never replay the greeting there.
	var now := Time.get_ticks_msec()
	var bus := AudioServer.get_bus_index(WindowAudio.WINDOW_BUS)
	var output := AudioServer.get_bus_index(WindowAudio.OUTPUT_BUS)
	if not resume_scroll and now - last_arrival_ms >= 10000 and bus >= 0 and output >= 0 \
			and not AudioServer.is_bus_mute(bus) and not AudioServer.is_bus_mute(output):
		last_arrival_ms = now
		arrival.play()

func leave(opened_id: String = "") -> void:
	close_collection()
	# Only the app can confirm the transition (e.g. pack assets load asynchronously).
	if not opened_id.is_empty():
		_remember(opened_id)
	var focus := get_viewport().gui_get_focus_owner()
	return_focus = null
	if not opened_id.is_empty() and stalls.has(opened_id):
		var tile: Control = stalls[opened_id]
		var fallback := tile.get("action") as BaseButton
		if focus is BaseButton and (tile.is_ancestor_of(focus) or focus == recent_hit):
			return_focus = weakref(focus)
		elif is_instance_valid(fallback):
			return_focus = weakref(fallback)
	hide()
	if is_instance_valid(focus) and is_ancestor_of(focus):
		focus.release_focus()
	for card in stalls.values():
		card.reset_hover()
	_stop_ambient()

func _refresh_settings() -> void:
	var enabled: bool = model.state.settings.large_text
	if large_text == enabled:
		return
	large_text = enabled
	for control in find_children("*", "Control", true, false):
		if control.has_meta(&"arcade_font_size"):
			_size_text(control, control.get_meta(&"arcade_font_size"))
	for card in stalls.values():
		card.apply_large(enabled)

func _size_text(control: Control, point_size: int) -> void:
	control.set_meta(&"arcade_font_size", point_size)
	control.add_theme_font_size_override("font_size", point_size + (2 if large_text else 0))

func _refresh_cards() -> void:
	var active := Registry.session_kind(model.state.camp)
	var pending_pack: bool = not model.state.profile.get("card_pack_pending", {}).is_empty()
	for id in stalls:
		var entry := Registry.game(id)
		var card = stalls[id]
		var checkpoint: int = model.camp_goals.checkpoint_for(str(id)) if active.is_empty() and entry.get("resume", "") == "checkpoint" else 0
		var locked := not Registry.enabled(entry, model)
		var resuming: bool = active == id and not str(entry.get("resume", "")).is_empty()
		var pending: bool = id == "play_pack" and pending_pack
		var busy := not active.is_empty() and not resuming
		var state := "未解锁" if locked else "进行中" if resuming else "待开卡包" if pending else "暂不可用" if busy else ""
		var title := _title_of(entry)
		var stats := _stat_line(entry)
		var unavailable := locked or busy
		var hint := "通关后解锁" if locked else "请先回到最近游玩，结束正在进行的那一局" if busy else ""
		card.action.disabled = unavailable
		card.action.tooltip_text = hint
		card.action.mouse_default_cursor_shape = Control.CURSOR_ARROW if unavailable else Control.CURSOR_POINTING_HAND
		if card.kind == "feature":
			var look := Lobby.look(str(id))
			var blurb := str(look.get("blurb", entry.description))
			card.set_texts(str(look.get("kicker", "")), title, blurb, stats)
			if card.cta != null:
				card.cta.disabled = unavailable
				card.cta.tooltip_text = hint
				card.cta.mouse_default_cursor_shape = card.action.mouse_default_cursor_shape
				var action_str := Registry.action_label(entry, model, resuming) if resuming else "进入" + title
				card.cta.text = "本局结束后可玩" if busy else action_str + "  ›"
			card.action_label.text = "本局结束后可玩" if busy else Registry.action_label(entry, model, resuming) + "  ›"
		else:
			var meta := stats if not stats.is_empty() else str(Lobby.look(str(id)).get("note", ""))
			if card.meta_text != meta:
				card.meta_text = meta
				card.refresh_text()
			card.update_text(title, state, locked, large_text)
		if card.get("resume_button") != null:
			card.checkpoint = checkpoint
			card.resume_button.visible = not locked and not busy and checkpoint > 1
			if card.resume_button.visible:
				card.resume_button.text = "续玩 %d 关" % checkpoint
				card.resume_button.tooltip_text = "从第 %d 关继续，保留已通过的关卡" % checkpoint
		if card.hovered_now and model.state.settings.reduced_motion:
			card.set_hover(false, true)

func cover_ready(id: String, texture: Texture2D) -> void:
	if stalls.has(id):
		var card = stalls[id]
		if card.cover != texture:
			card.cover = texture
			card.queue_redraw()

func _launch(id: String, stage: int) -> void:
	var entry := Registry.game(id)
	if entry.is_empty() or not Registry.enabled(entry, model):
		return
	var active := Registry.session_kind(model.state.camp)
	if not active.is_empty() and (id != active or entry.resume.is_empty() or stage != 1):
		return
	game_requested.emit(id, stage)
