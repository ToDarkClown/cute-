extends Control
## 小游戏公共结算组件（S7-3）。
##
## 五款分数挑战小游戏（丰收果园 / 田园泡泡龙 / 连珠小径 / 田园弹球 / 花园弹珠台）
## 共用同一张纸面、同一套暗纹、同一组统计与金币排版，只用主题点缀色、标题图标和
## 统计字段区分。整页结算（page）与局内结算（popup）共用同一套绘制与动画。
##
## 只做表现：金币数字、余额、纪录、统计、补给、徽章全部由调用方传入，
## 组件不读存档、不算奖励、不写钱包，也不会因为重复打开而多发金币。
##
## 调用约定见 `s5_companion_view.gd::arcade_result()` 与 `s5_marble_view.gd::draw_overlay()`。
## data 字段：
##   kind        游戏 id（决定主题色与图标）
##   mode        "page" 整页 / "popup" 局内卡片
##   rect        popup 卡片区域（page 模式忽略）
##   title / status / chip   标题、结束原因、状态徽章 {label, tone}
##   coins / coins_paid      本局金币；coins_paid=false 时显示为预计金币
##   balance / coin_from     钱包余额、数字滚动起点
##   grade       {label, note, tier} 可空（仅丰收果园有既有评价规则）
##   stats       [{caption, value}] 2~4 项
##   record      {caption, value, note, ratio, fresh}
##   rewards     {supply, supply_full, token, tiers} 可空
##   reply       {actor, text, mood}
##   actions     [{label, callback, primary}]

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const CoinCount = preload("res://scripts/garden_guard/s5_coin_count.gd")
const Paint = preload("res://scripts/garden_guard/s5_seed_paint.gd")
const Catalog = preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const PAPER_CLIP := preload("res://scripts/garden_guard/shaders/result_paper_clip.gdshader")

# ------------------------------------------------------------------ 纸面
const PAPER_LIGHT := Color("fffbf2")
const PAPER := Color("f3e9d3")
const PAPER_EDGE := Color("e6d8ba")
const PAPER_LINE := Color("d5c4a3")
const INK := Color("493b2d")
const INK_SOFT := Color("8a7965")
const INK_FAINT := Color("a8997f")
const GOLD := Color("c9a24a")
const GOLD_LIGHT := Color("f0d59a")
const CLAY := Color("b4613f")
const WHITE_PAPER := Color("fffdf7")

## 主题：主点缀色、深色（文字/线）、浅底（按钮与徽章）。金币颜色全局统一，不随主题。
const THEMES := {
	"play_pea": {"accent": Color("86a35b"), "deep": Color("587337"), "soft": Color("edf3de"),
		"glyph": "seed", "title": "丰收果园"},
	"play_bubble": {"accent": Color("80a9bd"), "deep": Color("4d7488"), "soft": Color("e8f1f5"),
		"glyph": "bubble", "title": "田园泡泡龙"},
	"play_marble": {"accent": Color("718a58"), "deep": Color("4b6238"), "soft": Color("eaefe1"),
		"glyph": "bead", "title": "连珠小径"},
	"play_ball": {"accent": Color("c59a59"), "deep": Color("82602c"), "soft": Color("f6eddc"),
		"glyph": "brick", "title": "田园弹球"},
	"play_pinball": {"accent": Color("b99654"), "deep": Color("7d5f2c"), "soft": Color("f5eedf"),
		"glyph": "pinball", "title": "花园弹珠台"},
}
const FALLBACK_THEME := {"accent": Color("8a9a5b"), "deep": Color("586b38"),
	"soft": Color("eef1e2"), "glyph": "seed", "title": "小游戏"}

# ------------------------------------------------------------------ 几何
const PAGE := Rect2(12, 8, 456, 384)
const PAGE_RADIUS := 20
const PAGE_LEFT := 28.0
const PAGE_RIGHT := 452.0
const ACTION_PRIMARY := Rect2(24, 338, 130, 38)
const ACTION_SECONDARY := Rect2(166, 338, 130, 38)
const POPUP_RADIUS := 16
const POPUP_WIDTH := 368.0

# ------------------------------------------------------------------ 静态纹理
static var _light_tex: GradientTexture2D
static var _edge_tex: GradientTexture2D
static var _grain_tex: ImageTexture
static var _fiber_tex: ImageTexture
static var _mottle_tex: ImageTexture
static var _coin_tex: Texture2D
static var _soft_tex: Texture2D

var app: Node
var data: Dictionary
var palette: Dictionary
var mode := "page"
var sheet := PAGE
var font: Font
var bold: Font
var reduce := false
var large := false

var hero: Label
var unit_label: Label
var zero_label: Label
var hero_at := Vector2.ZERO
var wallet: Label
var status_label: Label
var reply_label: Label
var record_label: Label
var bar_rect := Rect2()
var separators: Array = []
var chips: Array = []
var action_buttons: Array[Button] = []

## 静态页不该持续重绘：这个计数只用于验证「动画停 = 重绘停」。
var draws := 0
var clock := 0.0
var span := 0.0
var animating := false
var count_total := 0
var count_shown := 0
var count_from := 0
var counted := false
var bar_t := 0.0
var spark_t := 0.0
var spark_on := false
var count_tween: Tween
var flies: Array = []
## 纸面阴影与局内压暗层放在面板后面，不参与圆角裁切（阴影本来就在形状之外）。
var paper_layer: Control
var content_layer: Control
var clip: ShaderMaterial
## 当前绘制层：纸面层被圆角裁切，内容层不裁。
var layer: CanvasItem

# ------------------------------------------------------------------ 入口

func setup(controller: Node, payload: Dictionary) -> void:
	app = controller
	data = payload
	mode = str(data.get("mode", "page"))
	palette = THEMES.get(str(data.get("kind", "")), FALLBACK_THEME)
	font = app.ui_theme.default_font
	bold = Kit.font(font, .55)
	large = bool(app.model.state.settings.large_text)
	reduce = bool(app.model.state.settings.reduced_motion)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	sheet = Rect2(data.get("rect", PAGE)) if mode == "popup" else PAGE
	size = Vector2(480, 400)
	_build_paper_layers()
	count_total = int(data.get("coins", 0))
	count_from = clampi(int(data.get("coin_from", 0)), 0, count_total)
	spark_on = bool(data.get("record", {}).get("fresh", false)) or not str(data.get("rewards", {}).get("token", "")).is_empty()
	if mode == "page":
		_build_page()
	else:
		_build_popup()
	_begin_animations()

## 跳过演出：金币直接落到终值，进度条与庆祝立即收尾。
func finish_animations() -> void:
	if not animating:
		return
	animating = false
	set_process(false)
	if count_tween != null and count_tween.is_valid():
		count_tween.kill()
	count_shown = count_total
	if hero != null:
		hero.text = _coin_text(count_total)
		_sync_hero()
	if wallet != null:
		wallet.text = _wallet_text(count_total)
	bar_t = 1.0
	spark_t = 1.0
	for fly in flies:
		fly.age = 99.0
	_refresh()

# ------------------------------------------------------------------ 纸面层

## 纸面分三层子节点绘制：
##   backdrop（压暗 + 阴影）→ paper（材质，带圆角裁切）→ content（暗纹/边框/徽章）。
## 面板本身不再直接画东西，这样圆角裁切只作用于材质层，阴影和内容都按原样绘制。
func _build_paper_layers() -> void:
	clip = ShaderMaterial.new()
	clip.shader = PAPER_CLIP
	clip.set_shader_parameter("sheet_center", sheet.get_center())
	clip.set_shader_parameter("sheet_half", sheet.size * .5)
	clip.set_shader_parameter("radius", float(PAGE_RADIUS if mode == "page" else POPUP_RADIUS))
	clip.set_shader_parameter("feather", 1.0)
	_build_backdrop()
	paper_layer = _layer_node("SheetPaper", Vector2.ZERO, Vector2(480, 400))
	paper_layer.material = clip
	paper_layer.draw.connect(_draw_paper)
	content_layer = _layer_node("SheetContent", Vector2.ZERO, Vector2(480, 400))
	content_layer.draw.connect(_draw_content)
	# 进树后再统一要一次首绘：弹窗面板是先入树、后 setup，_ready 时这几层还不存在。
	_refresh_static.call_deferred()

## 三层各要一次首绘。静态层不重绘的话只会画出随动画刷新过的内容层。
func _refresh_static() -> void:
	for node in [paper_layer, content_layer]:
		if is_instance_valid(node):
			node.queue_redraw()

func _layer_node(node_name: String, at: Vector2, extent: Vector2) -> Control:
	var node := Control.new()
	node.name = node_name
	node.position = at
	node.size = extent
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)
	return node

## 局内压暗与纸面阴影：用 Panel + 样式盒画，不依赖 draw 信号。
func _build_backdrop() -> void:
	if mode == "popup":
		var scrim := Panel.new()
		scrim.name = "ResultScrim"
		scrim.position = Vector2(3, 3)
		scrim.size = Vector2(474, 394)
		scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scrim.add_theme_stylebox_override("panel", Kit.borderless(Color(0.10, 0.08, 0.05, .34), 0))
		add_child(scrim)
	var shadow := Panel.new()
	shadow.name = "SheetShadow"
	shadow.position = sheet.position
	shadow.size = sheet.size
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	style.border_color = Color.TRANSPARENT
	style.set_border_width_all(0)
	style.set_corner_radius_all(PAGE_RADIUS if mode == "page" else POPUP_RADIUS)
	style.corner_detail = 12
	style.anti_aliasing = true
	style.shadow_color = Color(0.32, 0.24, 0.14, .13)
	style.shadow_size = 7
	style.shadow_offset = Vector2(0, 3)
	shadow.add_theme_stylebox_override("panel", style)
	add_child(shadow)

# ------------------------------------------------------------------ 构建

func _build_page() -> void:
	if data.get("grade", {}).is_empty():
		var chip: Dictionary = data.get("chip", {})
		if not chip.is_empty():
			_chip(chip, Vector2(PAGE_LEFT, 68), 24)
	_build_hero(Vector2(PAGE_LEFT, 106), 44)
	status_label = _text(_status_text(), Vector2(50, 37), 9.5, INK_SOFT)
	status_label.size = Vector2(300, 14)
	var title: Label = _text(str(data.get("title", palette.title)), Vector2(50, 12), 18, INK, true)
	title.name = "ResultTitle"
	# 状态行按标题字号的实际 ascent 定位，大字号时也不会压到标题上。
	var title_px: int = title.get_theme_font_size("font_size")
	status_label.position.y = title.position.y + font.get_ascent(title_px) + 5
	_build_grade()
	_build_body()
	_build_rewards()
	_build_reply()
	for action in data.get("actions", []):
		var rect := ACTION_PRIMARY if action_buttons.is_empty() else ACTION_SECONDARY
		_action(str(action.label), rect, action.callback, bool(action.get("primary", action_buttons.is_empty())))

func _build_popup() -> void:
	var inside := sheet.grow(-22)
	var title: Label = _text(str(data.get("title", palette.title)), Vector2(inside.position.x, inside.position.y + 2), 19, INK, true)
	title.name = "ResultTitle"
	var chip: Dictionary = data.get("chip", {})
	if not chip.is_empty():
		var width := 62.0
		_chip(chip, Vector2(inside.end.x - width, inside.position.y + 4), 20, width)
	status_label = _text(_status_text(), Vector2(inside.position.x, inside.position.y + 26), 9.5, INK_SOFT)
	status_label.size = Vector2(200, 14)
	_build_hero(Vector2(inside.position.x, inside.position.y + 52), 34)
	var note := str(data.get("coin_note", ""))
	if not note.is_empty():
		var hint: Label = _text(note, Vector2(inside.position.x, inside.position.y + 98), 9, INK_FAINT)
		hint.name = "ResultCoinNote"
	var stats: Array = data.get("stats", [])
	var columns := maxi(1, stats.size())
	var width := inside.size.x / float(columns)
	var top := inside.position.y + 120.0
	for i in range(stats.size()):
		var x := inside.position.x + width * float(i)
		_text(str(stats[i][0]), Vector2(x, top), 9, INK_SOFT)
		var value: Label = _text(str(stats[i][1]), Vector2(x, top + 14), 15, INK, true)
		_fit(value, width - 10.0)
		if i > 0:
			separators.append(Rect2(x - 1, top, 1, 34))

## 金币主视觉：本局金额是大数字，余额是次要信息。
func _build_hero(at: Vector2, font_size: int) -> void:
	_text("预计金币" if not bool(data.get("coins_paid", true)) else "本局获得",
		at + Vector2(2, -8), 9, INK_SOFT)
	hero = _text(_coin_text(count_from), at + Vector2(0, 4), font_size, Kit.COIN_INK, true)
	hero.name = "ArcadeCoinResult"
	unit_label = _text("金币", at + Vector2(2, 4), 11, Color("8a5f24"))
	unit_label.name = "ArcadeCoinUnit"
	var number_width: float = bold.get_string_size(hero.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		font_size + (2 if large else 0)).x
	hero_at = at
	unit_label.position = at + Vector2(number_width + 8, font_size * .62)
	if count_total <= 0:
		# 零金币：不画灰金币，也不留空，用一行小字说明本局没有入账。
		var unit_width: float = font.get_string_size("金币", HORIZONTAL_ALIGNMENT_LEFT, -1,
			11 + (2 if large else 0)).x
		zero_label = _text(str(data.get("zero_hint", "")), Vector2.ZERO, 9, INK_FAINT)
		zero_label.name = "ResultZeroHint"
		zero_label.position = at + Vector2(number_width + 8 + unit_width + 14, font_size * .42)
	if int(data.get("balance", 0)) >= 0:
		wallet = _text(_wallet_text(count_from), Vector2.ZERO, 10, Color("8a6a3c"))
		wallet.name = "ArcadeCoinBalance"
		wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		wallet.size = Vector2(200, 14)
		wallet.position = Vector2(sheet.end.x - 24 - wallet.size.x, at.y - 13)
	# 数字太长时整体收窄，长度以「金币」单位之前为准。
	_fit_hero(number_width, font_size)

func _fit_hero(number_width: float, font_size: int) -> void:
	var limit := 188.0 if mode == "page" else 150.0
	if number_width <= limit:
		return
	var size_px := font_size
	while size_px > 18:
		size_px -= 1
		if bold.get_string_size(hero.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x <= limit:
			break
	hero.add_theme_font_size_override("font_size", size_px + (2 if large else 0))
	_sync_hero()

## 评价徽章：丰收果园沿用既有评价规则；其余游戏只给状态徽章。
func _build_grade() -> void:
	var grade: Dictionary = data.get("grade", {})
	if grade.is_empty():
		return
	var chip := {"label": str(grade.get("label", "")), "tone": "grade", "tier": int(grade.get("tier", 1))}
	var rect := _chip(chip, Vector2(PAGE_LEFT, 66), 26, 96)
	var note: Label = _text(str(grade.get("note", "")), Vector2(PAGE_LEFT + rect.size.x + 10, 74), 9, INK_SOFT)
	note.size = Vector2(PAGE_RIGHT - note.position.x - 4, 14)

func _build_body() -> void:
	var stats: Array = data.get("stats", [])
	var columns := 2 if stats.size() > 3 else maxi(1, stats.size())
	var rows := int(ceil(float(stats.size()) / float(columns)))
	var cell_w := 248.0 / float(columns)
	var top := 190.0
	for i in range(stats.size()):
		var row := i / columns
		var column := i % columns
		var x := PAGE_LEFT + float(column) * cell_w
		var y := top + float(row) * 34.0
		_text(str(stats[i][0]), Vector2(x, y), 9, INK_SOFT)
		var value: Label = _text(str(stats[i][1]), Vector2(x, y + 13), 15, INK, true)
		_fit(value, cell_w - 12.0)
		if column > 0:
			separators.append(Rect2(x - 12, y + 1, 1, 28))
	var record: Dictionary = data.get("record", {})
	if record.is_empty():
		return
	var rx := 300.0
	_text(str(record.get("caption", "最高纪录")), Vector2(rx, 190), 9, INK_SOFT)
	record_label = _text(str(record.get("value", "0")), Vector2(rx, 202), 20, INK, true)
	record_label.name = "ResultRecord"
	_fit(record_label, 148.0)
	var note: Label = _text(str(record.get("note", "")), Vector2(rx, 243), 9.5,
		Color("b2721c") if bool(record.get("fresh", false)) else INK_SOFT)
	note.name = "ResultRecordNote"
	_fit(note, 152.0)
	bar_rect = Rect2(rx, 232, 140, 5)
	if bool(record.get("fresh", false)):
		var badge := {"label": "新纪录", "tone": "record"}
		_chip(badge, Vector2(PAGE_RIGHT - 50, 194), 20, 50)

func _build_rewards() -> void:
	var rewards: Dictionary = data.get("rewards", {})
	if rewards.is_empty():
		return
	var supply := str(rewards.get("supply", ""))
	if not supply.is_empty():
		var tone: Color = CLAY if bool(rewards.get("supply_full", false)) else palette.deep
		var label: Label = _text(supply, Vector2(PAGE_LEFT, 268), 9.5, tone)
		label.name = "ResultSupply"
		_fit(label, 300.0)
	var token := str(rewards.get("token", ""))
	if not token.is_empty():
		var width := 92.0
		var rect := Rect2(PAGE_RIGHT - width, 265, width, 20)
		chips.append({"rect": rect, "fill": palette.soft, "ink": palette.deep})
		var text: Label = _text(token, Vector2.ZERO, 9, palette.deep)
		text.size = Vector2(width - 6, 14)
		text.position = Vector2(rect.position.x + 3, rect.position.y + 3)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.name = "ResultToken"
	var tiers := str(rewards.get("tiers", ""))
	if not tiers.is_empty():
		var line: Label = _text(tiers, Vector2(PAGE_LEFT, 283), 8.5, INK_FAINT)
		line.name = "ResultTiers"
		_fit(line, PAGE_RIGHT - PAGE_LEFT)

func _build_reply() -> void:
	var reply: Dictionary = data.get("reply", {})
	if reply.is_empty() or str(reply.get("text", "")).is_empty():
		return
	reply_label = _text("伙伴 · " + str(reply.text), Vector2(PAGE_LEFT + 38, 300), 10, INK_SOFT)
	reply_label.name = "ResultReply"
	_fit(reply_label, PAGE_RIGHT - PAGE_LEFT - 52)

# ------------------------------------------------------------------ 文字与按钮

func _text(value: String, at: Vector2, font_size: int, ink: Color = INK, weight: bool = false) -> Label:
	var label: Label = app.label(self, value, at, font_size)
	label.add_theme_color_override("font_color", ink)
	if weight and bold != null:
		label.add_theme_font_override("font", bold)
	label.position = at
	return label

func _fit(label: Label, width: float) -> void:
	var typeface := label.get_theme_font("font")
	var size_px := label.get_theme_font_size("font_size")
	while size_px > 8 and typeface.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > width:
		size_px -= 1
	label.add_theme_font_size_override("font_size", size_px)

## 数字长度变了就把「金币」单位跟着挪，避免压在数字上。
func _sync_hero() -> void:
	if hero == null or unit_label == null:
		return
	var size_px := hero.get_theme_font_size("font_size")
	var width: float = bold.get_string_size(hero.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	unit_label.position = hero_at + Vector2(width + 8, size_px * .62)

## 本局金币：正数带「+」，0 就写 0，不伪造进账。
## 状态行和左侧徽章不重复：「本局结束 · 到达第 3 关」在徽章已经写了「本局结束」时只留后半句。
func _status_text() -> String:
	var text := str(data.get("status", ""))
	var chip_label := str(data.get("chip", {}).get("label", ""))
	if not chip_label.is_empty() and text.begins_with(chip_label + " · "):
		var rest := text.substr(chip_label.length() + 3)
		return rest if not rest.is_empty() else text
	return text

func _coin_text(shown: int) -> String:
	if shown <= 0:
		return "0"
	return "+" + app.model.Economy.format(shown)

func _wallet_text(shown: int) -> String:
	var total := int(data.get("balance", 0))
	return "余额 %s" % app.model.Economy.format(total - count_total + shown)

func _action(label: String, rect: Rect2, callback: Callable, primary: bool) -> Button:
	var button: Button = app.button(self, label, rect, callback)
	button.focus_mode = Control.FOCUS_NONE
	button.z_index = 20
	button.add_theme_font_size_override("font_size", 13 + (2 if large else 0))
	style_action(button, palette, primary)
	var register: Variant = data.get("register_button")
	if register is Callable and (register as Callable).is_valid():
		(register as Callable).call(button)
	# 任何一次点击都先收掉演出，按钮本身不等动画。
	button.pressed.connect(finish_animations)
	action_buttons.append(button)
	return button

## 按钮材质：V2 小院手账主按钮（草叶绿果冻按钮）与次按钮（奶油纸面按钮）。
static func style_action(button: Button, palette: Dictionary, primary: bool) -> void:
	var family := "btn_primary_" if primary else "btn_secondary_"
	var styled := false
	for state in Kit.Journal.STATES:
		var base := Kit.Journal.style(family + state)
		if base != null:
			styled = true
			var copy := base.duplicate() as StyleBoxTexture
			copy.content_margin_left = 10
			copy.content_margin_right = 10
			copy.content_margin_top = 4
			copy.content_margin_bottom = 6
			button.add_theme_stylebox_override(state, copy)
	if styled:
		if button.has_theme_stylebox_override("pressed"):
			button.add_theme_stylebox_override("hover_pressed", button.get_theme_stylebox("pressed"))
		button.add_theme_stylebox_override("focus", Kit.Journal.focus_ring(12))
		var ink := Color("fffdf6") if primary else Kit.Journal.INK
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(state, ink)
		button.add_theme_color_override("font_disabled_color", Color("9a8b75"))
		return
	var deep: Color = palette.get("deep", Color("586b38"))
	var soft: Color = palette.get("soft", Color("eef1e2"))
	var base_fill := soft if primary else WHITE_PAPER
	var edge := deep.darkened(.05)
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var fill: Color = base_fill
		if state == "hover":
			fill = base_fill.lightened(.06)
		elif state == "pressed" or state == "hover_pressed":
			fill = base_fill.darkened(.07)
		elif state == "disabled":
			fill = Color("efe9dc")
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = edge if state != "disabled" else Color("d8cdb8")
		style.set_border_width_all(1)
		style.set_corner_radius_all(12)
		style.anti_aliasing = true
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.shadow_color = Color(0.30, 0.22, 0.12, 0.10 if primary else 0.07)
		style.shadow_size = 2 if state == "normal" else 1
		style.shadow_offset = Vector2(0, 1)
		button.add_theme_stylebox_override(state, style)
	var fallback_ink: Color = deep.darkened(.12)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, fallback_ink)
	button.add_theme_color_override("font_disabled_color", Color("9a8b75"))

# ------------------------------------------------------------------ 徽章

func _chip(chip: Dictionary, at: Vector2, height: float, min_width: float = 0.0) -> Rect2:
	var label := str(chip.get("label", ""))
	var size_px := 11 + (2 if large else 0)
	var width := maxf(min_width, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x + 22.0)
	var rect := Rect2(at, Vector2(width, height))
	var fill: Color = palette.soft
	var ink: Color = palette.deep
	var tone: String = str(chip.get("tone", ""))
	if tone == "failed":
		fill = Color("f7e6df")
		ink = CLAY
	elif tone == "ended":
		fill = Color("f3ead2")
		ink = Color("5e4c33")
	elif tone == "record":
		fill = Color("cf5c4c")
		ink = Color("fffaf2")
	elif tone == "grade" and int(chip.get("tier", 1)) >= 3:
		fill = Color("fbf0d5")
		ink = Color("8a5312")
	elif tone == "grade":
		fill = palette.soft
		ink = palette.deep
	chips.append({"rect": rect, "fill": fill, "ink": ink, "solid": tone == "record"})
	var text: Label = _text(label, Vector2.ZERO, 11, ink, true)
	text.size = Vector2(width - 8.0, height - 2.0)
	text.position = Vector2(at.x + 4.0, at.y + 1.0)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.name = "ResultChip"
	return rect

## 徽章底：圆角胶囊 + 同色细边，和纸面用同一套描边语言。
func _draw_chips() -> void:
	for chip in chips:
		var rect: Rect2 = chip.rect
		var style := StyleBoxFlat.new()
		style.bg_color = chip.fill
		style.border_color = Color(chip.fill.darkened(.16), .75) if bool(chip.get("solid", false)) else Color(chip.ink, .38)
		style.set_border_width_all(1)
		style.set_corner_radius_all(int(rect.size.y * .5))
		style.anti_aliasing = true
		layer.draw_style_box(style, rect)

# ------------------------------------------------------------------ 动画

## 进树时引擎会因为脚本里有 _process 重新开启处理，静态页在这里再关一次。
func _ready() -> void:
	if not animating:
		set_process(false)
	# 静态层进树后各要一次首绘，否则只会画出随动画重绘的内容层。
	_refresh_static()

func _begin_animations() -> void:
	clock = 0.0
	span = 1.25
	if reduce:
		# 低动态：直接给终值，不进补间也不开 _process（进树时会自动开启处理）。
		animating = false
		set_process(false)
		count_shown = count_total
		if hero != null:
			hero.text = _coin_text(count_total)
			_sync_hero()
		if wallet != null:
			wallet.text = _wallet_text(count_total)
		bar_t = 1.0
		spark_t = 1.0
		modulate.a = 1.0
		_refresh()
		return
	animating = true
	set_process(true)
	modulate.a = 0.0
	var appear := create_tween()
	appear.tween_property(self, "modulate:a", 1.0, .20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if count_total > count_from:
		counted = true
		var update := func(shown: int, _previous: int) -> void:
			count_shown = count_from + shown
			if hero != null:
				hero.text = _coin_text(count_shown)
				_sync_hero()
			if wallet != null:
				wallet.text = _wallet_text(count_shown)
			_refresh()
		var tick := func(pitch: float) -> void:
			var view: Node = app.get("desktop_view")
			if view != null and view.has_method("play_arcade_coin_tick"):
				view.play_arcade_coin_tick(pitch)
		count_tween = CoinCount.animate(self, count_total - count_from, false, update, tick)
	else:
		count_shown = count_total
		if hero != null:
			hero.text = _coin_text(count_total)
			_sync_hero()
		if wallet != null:
			wallet.text = _wallet_text(count_total)
	if str(data.get("kind", "")) == "play_pea" and count_total > 0:
		_build_flies()
	_refresh()

func _build_flies() -> void:
	# 种子从金币区左下角飞进金额：起手点比数字低一点，飞行才有「收进篮子」的方向感。
	var origin := Vector2(sheet.position.x + 40, sheet.position.y + 196)
	for i in range(9):
		flies.append({"age": -0.05 * float(i), "life": .62,
			"from": origin + Vector2(float(i % 5) * 11.0, -float(i % 3) * 9.0),
			"kind": [0, 1, 0, 1, 3, 0, 1, 0, 1][i]})

func _process(dt: float) -> void:
	clock += dt
	var dirty := false
	if bar_t < 1.0 and clock > .22:
		bar_t = clampf((clock - .22) / .46, 0.0, 1.0)
		dirty = true
	if spark_on:
		spark_t = clampf((clock - .46) / .84, 0.0, 1.0)
		dirty = true
	if not flies.is_empty():
		for fly in flies:
			fly.age = float(fly.age) + dt
		dirty = true
	if dirty:
		_refresh()
	if clock >= span:
		animating = false
		set_process(false)
		flies.clear()
		_refresh()

# ------------------------------------------------------------------ 绘制

## 纸面层（会被圆角裁切）：底色、受光、边缘、云斑、纤维、颗粒。
## 只有内容层会随动画变化；纸面层建好一次就不用再重画。
func _refresh() -> void:
	if is_instance_valid(content_layer):
		content_layer.queue_redraw()

func _draw_paper() -> void:
	var rect := sheet
	var radius := PAGE_RADIUS if mode == "page" else POPUP_RADIUS
	var base := StyleBoxFlat.new()
	base.bg_color = PAPER
	base.border_color = PAPER_LINE
	base.set_border_width_all(1)
	base.set_corner_radius_all(radius)
	base.anti_aliasing = true
	base.corner_detail = 12
	paper_layer.draw_style_box(base, rect)
	# 受光：中心偏上的柔和椭圆，奶油纸的亮面；不做线性渐变。
	paper_layer.draw_texture_rect(_light(), rect.grow(-2), false, Color(1.0, 0.995, 0.975, .96))
	# 边缘过渡：四周一圈极淡的纸边暖色，没有暗角。
	paper_layer.draw_texture_rect(_edge(), rect.grow(-1), false, Color(1, 1, 1, .80))
	# 云斑：低频噪声拉伸，打散平涂感。
	paper_layer.draw_texture_rect(_mottle(), rect.grow(-radius + 2), false, Color(1, 1, 1, .70))
	# 纤维与颗粒：两层静态纹理平铺，全部结算页共用一份。
	paper_layer.draw_texture_rect(_fiber(), rect.grow(-radius + 2), true, Color(1, 1, 1, .85))
	paper_layer.draw_texture_rect(_grain(), rect.grow(-radius + 2), true, Color(1, 1, 1, .90))
	if mode == "page":
		# 标题区的淡色装饰带：只有顶部两角圆，跟随纸面外轮廓。
		var band := StyleBoxFlat.new()
		band.bg_color = Color(palette.accent, .055)
		band.border_color = Color.TRANSPARENT
		band.set_border_width_all(0)
		band.corner_radius_top_left = radius
		band.corner_radius_top_right = radius
		band.anti_aliasing = true
		paper_layer.draw_style_box(band, Rect2(rect.position + Vector2(1, 1), Vector2(rect.size.x - 2, 54)))

## 内容层（纸面之上、文字之下）：暗纹、边缘结构、金币图标、纪录条、徽章、碎光。
func _draw_content() -> void:
	draws += 1
	layer = content_layer
	var rect := sheet
	var radius := PAGE_RADIUS if mode == "page" else POPUP_RADIUS
	_motifs(rect, radius)
	# 内侧受光线，纸才有厚度。
	var inner := StyleBoxFlat.new()
	inner.bg_color = Color.TRANSPARENT
	inner.border_color = Color(WHITE_PAPER, .55)
	inner.set_border_width_all(1)
	inner.set_corner_radius_all(radius - 4)
	inner.anti_aliasing = true
	content_layer.draw_style_box(inner, rect.grow(-4))
	if mode == "page":
		# 浅浮雕：上沿受光、下沿压暗各一条细线。
		var left := rect.position.x + float(radius)
		var right := rect.end.x - float(radius)
		content_layer.draw_line(Vector2(left, rect.position.y + 3.5), Vector2(right, rect.position.y + 3.5),
			Color(WHITE_PAPER, .65), 1.0, true)
		content_layer.draw_line(Vector2(left, rect.end.y - 3.5), Vector2(right, rect.end.y - 3.5),
			Color(0.42, 0.33, 0.20, .07), 1.0, true)
		_rule()
		_coin_icon()
		_separators()
		_record_bar()
		_reply_avatar()
	else:
		_separators()
	_dividers()
	_draw_chips()
	_sparkles()
	_flies()

## 田园暗纹：细藤、麦穗、叶片轮廓，2%~4% 透明度，只落在留白与边缘。
func _motifs(rect: Rect2, radius: int) -> void:
	var tint := Color(INK, .045)
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	# 左侧竖向细藤
	_vine(PackedVector2Array([Vector2(x0 + 9, y0 + 70), Vector2(x0 + 13, y0 + 150),
		Vector2(x0 + 8, y0 + 232), Vector2(x0 + 12, y0 + 300)]), tint)
	for i in range(4):
		_leaf(Vector2(x0 + 12, y0 + 96 + float(i) * 52), -1.1 + .3 * float(i), 13.0, tint)
	# 右侧留白处的叶簇
	_leaf(Vector2(x1 - 46, y0 + 116), -0.55, 26.0, tint)
	_leaf(Vector2(x1 - 30, y0 + 134), 0.35, 20.0, tint)
	_leaf(Vector2(x1 - 62, y0 + 138), -1.35, 16.0, tint)
	# 右侧留白的麦穗，和叶簇一起把大片留白撑住
	_wheat(Vector2(x1 - 52, y0 + 168), 24.0, tint)

func _vine(points: PackedVector2Array, tint: Color) -> void:
	layer.draw_polyline(points, tint, 1.0, true)

## 叶片 = 两段对称弧 + 一条叶脉。
func _leaf(at: Vector2, angle: float, length: float, tint: Color) -> void:
	var tip := at + Vector2(cos(angle), sin(angle)) * length
	var normal := Vector2(-sin(angle), cos(angle)) * length * .34
	var outline := PackedVector2Array()
	for i in range(7):
		var t := float(i) / 6.0
		outline.append(at.lerp(tip, t) + normal * sin(PI * t))
	for i in range(5, 0, -1):
		var t := float(i) / 6.0
		outline.append(at.lerp(tip, t) - normal * sin(PI * t))
	layer.draw_colored_polygon(outline, tint)
	layer.draw_line(at, tip, Color(tint, minf(1.0, tint.a * 1.5)), .8, true)

func _wheat(base: Vector2, height: float, tint: Color) -> void:
	layer.draw_line(base, base - Vector2(0, height), tint, 1.0, true)
	for i in range(3):
		var y := base.y - height * (.42 + .19 * float(i))
		layer.draw_line(Vector2(base.x, y), Vector2(base.x - 5, y - 5), tint, 1.0, true)
		layer.draw_line(Vector2(base.x, y), Vector2(base.x + 5, y - 5), tint, 1.0, true)

## 标题分隔线：主题色淡线 + 左侧一个小叶节点。
func _rule() -> void:
	var y := 58.0
	layer.draw_line(Vector2(PAGE_LEFT, y), Vector2(PAGE_RIGHT, y), Color(palette.accent, .38), 1.0, true)
	# 分隔线左端一个小叶节点，呼应纸面的田园暗纹。
	_leaf(Vector2(PAGE_LEFT - 2, y), -.35, 9.0, Color(palette.accent, .55))
	layer.draw_circle(Vector2(PAGE_RIGHT - 4, y), 1.6, Color(palette.accent, .55), true, -1.0, true)
	_glyph(Vector2(36, 24), 15.0, palette.accent)

## 游戏专属小图标：同一套线条语言，只换形状与主题色。
func _glyph(at: Vector2, size: float, tint: Color) -> void:
	var s := size
	match str(palette.get("glyph", "seed")):
		"bubble":
			layer.draw_circle(at, s * .46, Color(tint, .92), true, -1.0, true)
			layer.draw_circle(at + Vector2(-s * .15, -s * .16), s * .16, Color(WHITE_PAPER, .85), true, -1.0, true)
		"bead":
			for i in range(3):
				layer.draw_circle(at + Vector2(-s * .34 + s * .34 * float(i), s * .18 - s * .18 * float(i)),
					s * .17, tint if i % 2 == 0 else tint.lightened(.25), true, -1.0, true)
		"brick":
			# 两层砖：上面两块错缝，下面一块居中，读成砖墙而不是等号。
			for i in range(2):
				layer.draw_rect(Rect2(at + Vector2(-s * .46 + s * .5 * float(i), -s * .38), Vector2(s * .42, s * .24)), tint)
			layer.draw_rect(Rect2(at + Vector2(-s * .22, s * .02), Vector2(s * .42, s * .24)), tint.darkened(.12))
		"pinball":
			# 花灯：五片花瓣围一盏灯，和机台上的四盏花灯同一意象。
			for i in range(5):
				var angle := TAU * float(i) / 5.0 - PI * .5
				layer.draw_circle(at + Vector2(cos(angle), sin(angle)) * s * .30, s * .17,
					Color(tint, .85), true, -1.0, true)
			layer.draw_circle(at, s * .18, Color(WHITE_PAPER, .95), true, -1.0, true)
			layer.draw_circle(at, s * .11, tint, true, -1.0, true)
		_:
			# 种子：一颗斜放的水滴 + 一片小叶。
			var seed := PackedVector2Array()
			for i in range(10):
				var a := TAU * float(i) / 10.0
				seed.append(at + Vector2(cos(a) * s * .30, sin(a) * s * .42).rotated(-.5))
			layer.draw_colored_polygon(seed, tint)
			_leaf(at + Vector2(s * .18, -s * .2), -.8, s * .55, Color(tint, .8))

## 正文分隔线：右侧纪录栏的竖线、统计单元格之间的细线。
func _separators() -> void:
	if mode == "page":
		layer.draw_line(Vector2(288, 190), Vector2(288, 256), Color(PAPER_LINE, .8), 1.0, true)
	for rect in separators:
		layer.draw_rect(rect, Color(PAPER_LINE, .8))

func _dividers() -> void:
	if mode == "popup":
		layer.draw_line(Vector2(sheet.position.x + 22, sheet.position.y + 136),
			Vector2(sheet.end.x - 22, sheet.position.y + 136), Color(PAPER_LINE, .8), 1.0, true)
		return
	layer.draw_line(Vector2(PAGE_LEFT - 4, 184), Vector2(PAGE_RIGHT + 4, 184), Color(PAPER_LINE, .85), 1.0, true)
	layer.draw_line(Vector2(20, 330), Vector2(460, 330), Color(PAPER_LINE, .45), 1.0, true)

## 金币图标：全局统一的一枚，主题色不参与；右上角余额旁配同套小金币图标。
func _coin_icon() -> void:
	if wallet != null:
		var small_coin := Kit.Journal.texture("color/coin")
		if small_coin != null:
			var w_size := wallet.get_theme_font_size("font_size")
			var w_width: float = font.get_string_size(wallet.text, HORIZONTAL_ALIGNMENT_LEFT, -1, w_size).x
			var icon_x := wallet.position.x + wallet.size.x - w_width - 18.0
			layer.draw_texture_rect(small_coin, Rect2(icon_x, wallet.position.y + 1.0, 14.0, 14.0), false)
	var tex := _coin()
	if hero == null or unit_label == null:
		return
	var size_px := hero.get_theme_font_size("font_size")
	var unit_width: float = font.get_string_size(unit_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		unit_label.get_theme_font_size("font_size")).x
	var at := Vector2(unit_label.position.x + unit_width + 20, hero.position.y + size_px * .62)
	var box := Rect2(at - Vector2(21, 21), Vector2(42, 42))
	if count_total <= 0:
		return
	# 落地时轻微跳动：只在大数字收尾阶段发生。
	var pop := 1.0
	if animating and counted and count_shown >= count_total:
		pop = 1.0 + .06 * sin(minf(1.0, (clock - span + .5) * 6.0) * PI)
	layer.draw_texture_rect(tex, Rect2(box.position + box.size * (1.0 - pop) * .5, box.size * pop), false)

func _record_bar() -> void:
	var record: Dictionary = data.get("record", {})
	if record.is_empty():
		return
	var track_style := Kit.Journal.style("bar_track")
	if track_style != null:
		layer.draw_style_box(track_style, Rect2(bar_rect.position.x, bar_rect.position.y - 1.0, bar_rect.size.x, bar_rect.size.y + 2.0))
	else:
		layer.draw_rect(bar_rect, Color(PAPER_LINE, .55))
	var ratio := clampf(float(record.get("ratio", 0.0)), 0.0, 1.0) * bar_t
	if ratio <= 0.0:
		return
	var fresh: bool = bool(record.get("fresh", false))
	var fill_w := bar_rect.size.x * ratio
	var fill_style := Kit.Journal.style("bar_fill_gold" if fresh else "bar_fill_leaf")
	if fill_style != null and fill_w >= 8.0:
		layer.draw_style_box(fill_style, Rect2(bar_rect.position.x, bar_rect.position.y - 1.0, fill_w, bar_rect.size.y + 2.0))
	else:
		var fill: Color = GOLD if fresh else palette.accent
		layer.draw_rect(Rect2(bar_rect.position, Vector2(fill_w, bar_rect.size.y)), fill)
		layer.draw_rect(Rect2(bar_rect.position, Vector2(fill_w, 1.5)), Color(WHITE_PAPER, .55))

## 伙伴反馈：一枚小头像 + 暖纸对话气泡 + 一句台词，读者一眼知道这是谁在说话。
func _reply_avatar() -> void:
	if reply_label == null:
		return
	var r_size := reply_label.get_theme_font_size("font_size")
	var r_width: float = font.get_string_size(reply_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, r_size).x
	var bubble_w := minf(PAGE_RIGHT - (PAGE_LEFT + 30.0), r_width + 20.0)
	var bubble := StyleBoxFlat.new()
	bubble.bg_color = Color("fffaf0", .94)
	bubble.border_color = Color(PAPER_LINE, .95)
	bubble.set_border_width_all(1)
	bubble.set_corner_radius_all(11)
	bubble.anti_aliasing = true
	layer.draw_style_box(bubble, Rect2(PAGE_LEFT + 30.0, 295.0, bubble_w, 24.0))
	var actor := str(data.get("reply", {}).get("actor", ""))
	var center := Vector2(PAGE_LEFT + 13, 307)
	layer.draw_circle(center, 13.0, Color(palette.soft, .98), true, -1.0, true)
	layer.draw_arc(center, 13.0, 0, TAU, 24, Color(palette.accent, .5), 1.0, true)
	var tex: Texture2D = null
	if actor != "" and app.get("art") != null and app.art.has_method("card_portrait"):
		tex = app.art.card_portrait(actor)
	if tex != null:
		# 角色帧自带透明边，28px 直接画在圈里就是一枚小头像。
		layer.draw_texture_rect(tex, Rect2(center - Vector2(12, 12), Vector2(24, 24)), false)

## 新纪录 / 徽章的金色碎光：只有新纪录或特殊奖励才出现。
func _sparkles() -> void:
	if not spark_on or spark_t <= 0.0 or spark_t >= 1.0:
		return
	var center := Vector2(PAGE_RIGHT - 40, 204) if mode == "page" else sheet.get_center()
	var alpha := sin(PI * spark_t)
	for i in range(6):
		var angle := TAU * float(i) / 6.0 + spark_t * .6
		var radius := 14.0 + 18.0 * spark_t
		var at := center + Vector2(cos(angle), sin(angle)) * radius
		var size := 2.6 * (1.0 - spark_t * .5)
		layer.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -size), at + Vector2(size * .6, 0),
			at + Vector2(0, size), at + Vector2(-size * .6, 0)]), Color(GOLD_LIGHT, alpha * .9))

## 丰收果园的种子汇聚：种子飞进金币数字，落地前变成一枚小金币。
func _flies() -> void:
	if flies.is_empty() or hero == null:
		return
	var size_px := hero.get_theme_font_size("font_size")
	var target := hero.position + Vector2(18, size_px * .55)
	for fly in flies:
		if float(fly.age) < 0.0:
			continue
		var t := clampf(float(fly.age) / float(fly.life), 0.0, 1.0)
		if t >= 1.0:
			continue
		var at: Vector2 = (fly.from as Vector2).lerp(target, ease(t, .42)) + Vector2(0, -20.0 * sin(PI * t))
		if t < .55:
			Paint.seed_at(layer, at, [Catalog.Kind.RED, Catalog.Kind.GREEN, Catalog.Kind.GOLD][int(fly.kind) % 3],
				t * 2.6, .46 * (1.0 - t * .18), 1.0 - t * .2)
		else:
			var k := (t - .55) / .45
			layer.draw_circle(at, 4.0 * (1.0 - k * .5), Color(GOLD, 1.0 - k * .35), true, -1.0, true)
			layer.draw_circle(at, 2.0 * (1.0 - k * .5), Color(GOLD_LIGHT, 1.0 - k * .35), true, -1.0, true)

# ------------------------------------------------------------------ 静态纹理

static func _light() -> Texture2D:
	if _light_tex != null:
		return _light_tex
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	gradient.add_point(.42, Color(1, 1, 1, .90))
	gradient.add_point(.72, Color(1, 1, 1, .52))
	gradient.add_point(.90, Color(1, 1, 1, .16))
	_light_tex = GradientTexture2D.new()
	_light_tex.gradient = gradient
	_light_tex.fill = GradientTexture2D.FILL_RADIAL
	_light_tex.fill_from = Vector2(.5, .34)
	_light_tex.fill_to = Vector2(.96, .34)
	_light_tex.width = 256
	_light_tex.height = 256
	return _light_tex

static func _edge() -> Texture2D:
	if _edge_tex != null:
		return _edge_tex
	var gradient := Gradient.new()
	gradient.set_color(0, Color(PAPER_EDGE, 0))
	gradient.set_color(1, Color(PAPER_EDGE, .85))
	gradient.add_point(.58, Color(PAPER_EDGE, .10))
	_edge_tex = GradientTexture2D.new()
	_edge_tex.gradient = gradient
	_edge_tex.fill = GradientTexture2D.FILL_RADIAL
	_edge_tex.fill_from = Vector2(.5, .5)
	_edge_tex.fill_to = Vector2(1.0, .5)
	_edge_tex.width = 256
	_edge_tex.height = 256
	return _edge_tex

## 纤维颗粒：静态 64×64 平铺，浅色与深色两种细点，全部结算页共用。
static func _grain() -> Texture2D:
	if _grain_tex != null:
		return _grain_tex
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261204
	for y in range(64):
		for x in range(64):
			var n := rng.randf()
			if n > .88:
				image.set_pixel(x, y, Color(1, 1, 1, (n - .88) / .12 * .22))
			elif n < .13:
				image.set_pixel(x, y, Color(.44, .36, .24, (.13 - n) / .13 * .11))
	_grain_tex = ImageTexture.create_from_image(image)
	return _grain_tex

## 纤维：64×64 里的横向短线，铺开像纸浆纤维的走向。
static func _fiber() -> Texture2D:
	if _fiber_tex != null:
		return _fiber_tex
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 51477
	for i in range(150):
		var y := rng.randi_range(0, 63)
		var length := rng.randi_range(3, 11)
		var x0 := rng.randi_range(0, 63)
		var alpha := rng.randf_range(.03, .10)
		var dark := rng.randf() < .45
		var tint := Color(.46, .38, .26, alpha) if dark else Color(1, 1, 1, alpha * .8)
		for k in range(length):
			image.set_pixel((x0 + k) % 64, y, tint)
	_fiber_tex = ImageTexture.create_from_image(image)
	return _fiber_tex

## 云斑：8×8 低分辨率噪声拉伸成柔和的大块明暗。
static func _mottle() -> Texture2D:
	if _mottle_tex != null:
		return _mottle_tex
	var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 76231
	for y in range(8):
		for x in range(8):
			var v := rng.randf()
			var tint := Color(PAPER_EDGE, v * .10) if v > .5 else Color(1, 1, 1, (1.0 - v) * .12)
			image.set_pixel(x, y, tint)
	_mottle_tex = ImageTexture.create_from_image(image)
	return _mottle_tex

static func _coin() -> Texture2D:
	if _coin_tex == null:
		_coin_tex = Kit.coin_icon(64)
	return _coin_tex
