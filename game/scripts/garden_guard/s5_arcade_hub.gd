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
const Cards = preload("res://scripts/garden_guard/s7_lobby_cards.gd")
const Lobby = preload("res://scripts/garden_guard/s7_arcade_lobby.gd")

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

const PAGE := Color("eef2e2")
const PAGE_FEATURE := Color("eef2e2")
const PAGE_TILE := Color("e9efdb")
const SKY := Color("e3f0e9")
const GRASS := Color("dfe9ca")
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
var peek: TextureRect
var greeter: TextureRect
var cta: Button
var clock := 0.0
var built := false

func _ready() -> void:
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

## 静态场景：渐变背景、分段色带与底部草色。
func _paint_board(node: Control) -> void:
	var w := node.size.x
	var h := node.size.y
	node.draw_rect(Rect2(0, 0, w, h), PAGE)
	# 远天：很淡的一层薄荷色，让页面顶部不像一张纸。
	node.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, 190), Vector2(0, 190)]),
		PackedColorArray([SKY, SKY, Color(PAGE, 0), Color(PAGE, 0)]))
	# 篮球鸡站在分隔带上缘，脚下阴影与下方旗绳分开。
	node.draw_rect(Rect2(0, DIVIDER_TOP, w, DIVIDER_H), Color("e8eddc"))
	if greeter != null:
		node.draw_set_transform(GREETER_FEET + Vector2(1, -5), 0, Vector2(1, .14))
		node.draw_circle(Vector2.ZERO, 26, Color(.23, .31, .18, .19), true)
		node.draw_set_transform(Vector2.ZERO)
	# 底部草色延伸到舞台边界。
	node.draw_rect(Rect2(0, 694, w, h - 694), GRASS)
	node.draw_rect(Rect2(0, 694, w, 2), Color("ceded0"))

func _tex(alias: String) -> Texture2D:
	if art == null:
		return null
	return art.texture(alias)

# ---------------------------------------------------------------- 顶部

func _build_header() -> void:
	back = Button.new()
	back.name = "ArcadeHubBack"
	back.text = "‹ 返回主线"
	back.position = Vector2(MARGIN, 12)
	back.size = Vector2(98, 36)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var fill := Color("fff8e9") if state != "pressed" else Color("efdfc2")
		back.add_theme_stylebox_override(state, Kit.paper(fill, Color("d6bd97"), 10, 1, 2 if state == "normal" else 1))
	back.add_theme_stylebox_override("focus", Kit.outline(Color("8fae6a"), 10, 2))
	back.add_theme_color_override("font_color", Kit.INK_SOFT)
	back.add_theme_color_override("font_hover_color", Kit.INK)
	_size_text(back, 13)
	back.focus_mode = Control.FOCUS_ALL
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back.tooltip_text = "返回主线 · Esc"
	back.pressed.connect(func(): back_requested.emit())
	board.add_child(back)

	# 游乐园招牌：两块木板挂在两根绳子上，轻晃。
	sign = Sign.new()
	sign.host = self
	sign.name = "HubSign"
	sign.position = Vector2(132, 0)
	sign.size = Vector2(248, 60)
	sign.pivot_offset = Vector2(124, 2)
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(sign)
	var title: Label = Label.new()
	title.name = "HubTitle"
	title.text = "萝卜游乐园"
	title.position = Vector2(22, 8)
	title.size = Vector2(210, 30)
	title.theme_type_variation = "HeroTitle"
	_size_text(title, 23)
	title.add_theme_color_override("font_color", Color("4a3221"))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.add_child(title)
	var subtitle: Label = Label.new()
	subtitle.text = "守住萝卜田 · 田园集市"
	subtitle.position = Vector2(23, 36)
	subtitle.size = Vector2(210, 14)
	_size_text(subtitle, 9)
	subtitle.add_theme_color_override("font_color", Color("8b7457"))
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.add_child(subtitle)

	_build_wallet()
	_build_recent()

func _paint_sign(node: Control) -> void:
	# 两根麻绳
	for x in [66.0, 182.0]:
		node.draw_line(Vector2(x, 0), Vector2(x, 13), Color("7a5b3a"), 2.0, true)
		node.draw_circle(Vector2(x, 13), 2.6, Color("d9b271"))
	# 外板
	node.draw_style_box(Kit.paper(Color("6d4a2c", .20), Color(0, 0, 0, 0), 10, 0, 7), Rect2(2, 12, 248, 50))
	node.draw_style_box(Kit.paper(WOOD, WOOD_DARK, 10, 2), Rect2(0, 10, 248, 50))
	node.draw_style_box(Kit.paper(Color("9a6d43", .9), Color("7d5634"), 8, 1), Rect2(4, 14, 240, 42))
	# 木纹
	for i in range(4):
		var y := 20.0 + float(i) * 10.0
		node.draw_line(Vector2(14, y), Vector2(234, y + sin(float(i) * 2.3) * 1.6), Color(.32, .21, .12, .18), 1.0)
	# 内嵌奶白面板
	node.draw_style_box(Kit.paper(Color("f9ecc9"), Color("e2cfa4"), 7, 1), Rect2(14, 14, 220, 42))
	# 四角铜钉
	for p in [Vector2(9, 19), Vector2(239, 19), Vector2(9, 51), Vector2(239, 51)]:
		node.draw_circle(p, 2.6, Color("e2c99c"))
		node.draw_circle(p, 1.2, Color(.35, .24, .14, .55))
	# 左上角的小叶芽，接上主线的萝卜田标识
	node.draw_line(Vector2(20, 22), Vector2(26, 15), Color("6f8f4f"), 1.6, true)
	node.draw_circle(Vector2(27, 14), 3.0, Color("8fae6a"))

func _build_wallet() -> void:
	var panel := Panel.new()
	panel.name = "ArcadeWallet"
	panel.position = Vector2(1088, 12)
	panel.size = Vector2(168, 46)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.tooltip_text = "金币 · 通关、小院收获与小游戏结算获得"
	panel.add_theme_stylebox_override("panel", Kit.paper(Color("fff8e9"), Color("d6bd97"), 12, 1, 3))
	board.add_child(panel)
	var coin := TextureRect.new()
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.texture = Kit.coin_icon(48)
	coin.position = Vector2(10, 10)
	coin.size = Vector2(26, 26)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(coin)
	wallet_coin = coin
	var caption: Label = Label.new()
	caption.text = "金币"
	caption.position = Vector2(44, 5)
	caption.size = Vector2(110, 13)
	_size_text(caption, 9)
	caption.add_theme_color_override("font_color", Kit.INK_MUTED)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(caption)
	wallet = Label.new()
	wallet.text = "0"
	wallet.position = Vector2(44, 19)
	wallet.size = Vector2(114, 24)
	_size_text(wallet, 17)
	wallet.add_theme_color_override("font_color", Kit.COIN_INK)
	wallet.clip_text = true
	wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(wallet)

func _build_recent() -> void:
	recent_chip = Panel.new()
	recent_chip.name = "ArcadeRecent"
	recent_chip.position = Vector2(884, 12)
	recent_chip.size = Vector2(186, 46)
	recent_chip.add_theme_stylebox_override("panel", Kit.paper(Color("fdf6e6"), Color("dccbaa"), 12, 1, 2))
	recent_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(recent_chip)
	recent_bar = Panel.new()
	recent_bar.position = Vector2(9, 11)
	recent_bar.size = Vector2(3, 24)
	recent_bar_style = Kit.borderless(Color("c2704a"), 2)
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
	recent_name.size = Vector2(136, 20)
	_size_text(recent_name, 12)
	recent_name.add_theme_color_override("font_color", Kit.INK)
	recent_name.clip_text = true
	recent_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	recent_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recent_chip.add_child(recent_name)
	recent_chevron = Label.new()
	recent_chevron.text = "›"
	recent_chevron.position = Vector2(164, 12)
	recent_chevron.size = Vector2(16, 22)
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
	recent_hit.add_theme_stylebox_override("focus", Kit.outline(Color("8fae6a"), 12, 2))
	recent_hit.pressed.connect(_open_recent)
	recent_chip.add_child(recent_hit)
	_update_recent()

func _open_recent() -> void:
	if recent_hit.disabled or recent.is_empty():
		return
	var id := recent[0]
	var entry := Registry.game(id)
	if entry.is_empty():
		return
	var stage := 1
	if entry.get("resume", "") == "checkpoint":
		stage = maxi(1, int(model.camp_goals.breakout_checkpoint()))
	_launch(id, stage)

func refresh_header(coins: String, _easy_mode: bool = false) -> void:
	if wallet == null:
		return
	wallet.text = coins
	_update_recent()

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
		recent_name.text = "还没有记录"
		recent_name.add_theme_color_override("font_color", Kit.INK_MUTED)
		recent_bar_style.bg_color = Color("cbbda4")
		recent_hit.tooltip_text = "游玩后可从这里返回最近打开的项目"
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
	tag.add_theme_stylebox_override("panel", Kit.paper(Color("fdf7e7"), Color("d9c5a2"), 9, 1, 2))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(tag)
	var stripe := Panel.new()
	stripe.position = Vector2(0, 6)
	stripe.size = Vector2(4, 18)
	stripe.add_theme_stylebox_override("panel", Kit.borderless(Color("8fae6a"), 2))
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(stripe)
	var label := Label.new()
	label.text = "更多游乐项目"
	label.position = Vector2(14, 4)
	label.size = Vector2(120, 22)
	_size_text(label, 13)
	label.add_theme_color_override("font_color", Kit.INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(label)
	var count := Label.new()
	count.text = "6 项"
	count.position = Vector2(132, 6)
	count.size = Vector2(38, 18)
	_size_text(count, 9)
	count.add_theme_color_override("font_color", Kit.INK_MUTED)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(count)

func _paint_bunting(node: Control) -> void:
	var from := Vector2(212, 15)
	var to := Vector2(STAGE.x - 26, 15)
	var sag := 9.0
	var points: Array[Vector2] = []
	for i in range(41):
		var t := float(i) / 40.0
		points.append(from.lerp(to, t) + Vector2(0, sin(t * PI) * sag))
	for i in range(points.size() - 1):
		node.draw_line(points[i], points[i + 1], Color(.42, .31, .18, .34), 1.2, true)
	var tones := [Color("e8a06b"), Color("e2bd76"), Color("a9c08a"), Color("d99a96"), Color("f3e3c4"), Color("93b6bd")]
	for i in range(0, points.size() - 1, 2):
		var top := points[i]
		var sway := sin(clock * 1.6 + float(i) * .55) * 1.6
		var tip := top + Vector2(sway, 16.0)
		var shape := PackedVector2Array([top + Vector2(-6, 0), top + Vector2(6, 0), tip])
		node.draw_colored_polygon(shape, Color(tones[(i / 2) % tones.size()], .9))
		node.draw_line(top + Vector2(-6, 0), tip, Color(.42, .31, .18, .14), 1.0, true)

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
	_build_peek()
	_build_greeter()
	for id in stalls:
		cover_ready(id, Lobby.cover(id, art))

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
	peek.position = Vector2(MARGIN + HERO_W - 118, FEATURE_TOP - 61)
	peek.size = Vector2(88, 72)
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
			card.position = Vector2(SIDE_X, side_slot * (SIDE_H + SIDE_GAP))
			card.size = Vector2(SIDE_W, SIDE_H)
			card.configure(look, PAGE_FEATURE, 17.0)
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

func _build_hero_cta(card, id: String) -> void:
	cta = Button.new()
	cta.name = "ArcadeHeroStart"
	cta.text = "开始"
	cta.theme_type_variation = "ArcadeCTA"
	cta.position = Vector2(24, card.size.y - 66)
	cta.size = Vector2(168, 42)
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
	resume.add_theme_stylebox_override("normal", Kit.paper(Color(accent_of(id), .92), Color("4a2f14", .55), 8, 1))
	resume.add_theme_stylebox_override("hover", Kit.paper(Color(accent_of(id), 1), Color("4a2f14", .75), 8, 1))
	resume.add_theme_stylebox_override("pressed", Kit.paper(Color(accent_of(id), .8), Color("4a2f14", .8), 8, 1))
	resume.add_theme_stylebox_override("focus", Kit.outline(Color("fff3d2"), 8, 2))
	resume.add_theme_color_override("font_color", Color("31200f"))
	resume.add_theme_color_override("font_hover_color", Color("241708"))
	_size_text(resume, 9)
	resume.position = Vector2(card.size.x - 98, 10)
	resume.size = Vector2(88, 24)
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
	back.grab_focus()

func leave() -> void:
	var focus := get_viewport().gui_get_focus_owner()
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
	var checkpoint: int = model.camp_goals.breakout_checkpoint() if active.is_empty() else 0
	for id in stalls:
		var entry := Registry.game(id)
		var card = stalls[id]
		var locked := not Registry.enabled(entry, model)
		var resuming: bool = active == id and not str(entry.get("resume", "")).is_empty()
		var pending: bool = id == "play_pack" and pending_pack
		var state := "未解锁" if locked else "进行中" if resuming else "待开卡包" if pending else ""
		var title := _title_of(entry)
		var stats := _stat_line(entry)
		card.action.disabled = locked
		card.action.tooltip_text = "通关后解锁" if locked else ""
		if card.kind == "feature":
			var look := Lobby.look(str(id))
			var blurb := str(look.get("blurb", entry.description))
			card.set_texts(str(look.get("kicker", "")), title, blurb, stats)
			if card.cta != null:
				card.cta.disabled = locked
				card.cta.text = Registry.action_label(entry, model, resuming) if resuming else "进入" + title
			card.action_label.text = Registry.action_label(entry, model, resuming) + "  ›"
		else:
			var meta := stats if not stats.is_empty() else str(Lobby.look(str(id)).get("note", ""))
			if card.meta_text != meta:
				card.meta_text = meta
				card.refresh_text()
			card.update_text(title, state, locked, large_text)
			if card.get("resume_button") != null:
				card.checkpoint = checkpoint
				card.resume_button.visible = not locked and checkpoint > 1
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
	if not Registry.enabled(Registry.game(id), model):
		return
	_remember(id)
	_update_recent()
	game_requested.emit(id, stage)
