extends Control
## 小游戏公共结算组件（S7-3）。
##
## 五款分数挑战小游戏（丰收果园 / 田园泡泡龙 / 连珠小径 / 田园弹球 / 花园弹珠台）
## 共用同一只木托、同一套票据、同一组统计与金币排版，只用主题点缀色、标题图标和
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

# ------------------------------------------------------------------ 木托、票面与主题
const INK := Color("392f2b")
const INK_SOFT := Color("705f54")
const GOLD := Color("c59438")
const GOLD_LIGHT := Color("f0d59a")
const CLAY := Color("984b36")
const WHITE_PAPER := Color("fffefa")
const PAPER_LINE := Color("d7c9b9")

## 主题：主点缀色、深色（文字/线）、浅底（按钮与徽章）。金币颜色全局统一，不随主题。
const THEMES := {
	"play_pea": {"accent": Color("819f3e"), "deep": Color("4c6924"), "soft": Color("edf3de"),
		"glyph": "seed", "title": "接种子"},
	"play_bubble": {"accent": Color("4a9aba"), "deep": Color("215f78"), "soft": Color("dff2f5"),
		"glyph": "bubble", "title": "田园泡泡龙"},
	"play_marble": {"accent": Color("48967d"), "deep": Color("2a6550"), "soft": Color("def1e8"),
		"glyph": "bead", "title": "连珠小径"},
	"play_ball": {"accent": Color("c77151"), "deep": Color("984129"), "soft": Color("ffe8dc"),
		"glyph": "brick", "title": "弹球消砖"},
	"play_pinball": {"accent": Color("9278ae"), "deep": Color("674a83"), "soft": Color("efe7f8"),
		"glyph": "pinball", "title": "花园弹珠台"},
}
const FALLBACK_THEME := {"accent": Color("8a9a5b"), "deep": Color("586b38"),
	"soft": Color("eef1e2"), "glyph": "seed", "title": "小游戏"}

# ------------------------------------------------------------------ 几何
const PAGE := Rect2(12, 8, 456, 384)
const PAGE_RADIUS := 20
const ACTION_PRIMARY := Rect2(26, 338, 136, 38)
const ACTION_SECONDARY := Rect2(170, 338, 132, 38)
const POPUP_RADIUS := 16
static var _grain_tex: ImageTexture
var appear: Tween
var ticket: Rect2
var badge_origin := Vector2.ZERO
var fold_y := 0.0
var tear_y := 0.0
var coin_box := Rect2()
var record_box := Rect2()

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
	set_meta(&"journal_surface", true)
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
	spark_on = count_total > 0 and (bool(data.get("record", {}).get("fresh", false)) or not str(data.get("rewards", {}).get("token", "")).is_empty())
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
	flies.clear()
	if appear != null and appear.is_valid():
		appear.kill()
	modulate.a = 1.0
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
	ticket = Rect2(24, 18, 432, 305)
	fold_y = 68.0
	tear_y = 233.0
	_build_header()
	_build_hero(Vector2(42, 76), 35)
	_build_record()
	_build_stats(Rect2(36, 170, 408, 59))
	_build_rewards()
	var reply: Dictionary = data.get("reply", {})
	if not str(reply.get("text", "")).is_empty():
		reply_label = _line(str(reply.text), Rect2(78, 289, 355, 26), 12, INK)
		reply_label.name = "ResultReply"
	for action in data.get("actions", []):
		var rect := ACTION_PRIMARY if action_buttons.is_empty() else ACTION_SECONDARY
		if data.actions.size() == 1:
			rect.size.x = 167
		_action(str(action.label), rect, action.callback, bool(action.get("primary", action_buttons.is_empty())))

func _build_popup() -> void:
	# 局内卡仍由连珠自己的两个按钮收尾，不能拿预计金额当成钱包余额。
	ticket = Rect2(sheet.position + Vector2(10, 10), sheet.size - Vector2(20, 62))
	fold_y = ticket.position.y + 50
	tear_y = ticket.end.y - 61
	_build_header()
	_build_hero(Vector2(ticket.position.x + 16, fold_y + 7), 26)
	var note: String = data.get("coin_note", "")
	if not note.is_empty():
		_line(note, Rect2(ticket.position.x + 16, tear_y - 21, ticket.size.x - 32, 19), 11, INK_SOFT).name = "ResultCoinNote"
	_build_stats(Rect2(ticket.position.x + 6, tear_y + 2, ticket.size.x - 12, 55))

func _build_header() -> void:
	badge_origin = ticket.position + Vector2(13, 3)
	var grade: Dictionary = data.get("grade", {})
	var chip: Dictionary = data.get("chip", {})
	var detail := _status_text()
	if not grade.is_empty():
		chip = {"label": grade.label, "tone": "grade", "tier": grade.tier}
		detail = detail.trim_prefix("本局结束 · ") + "  ·  " + str(grade.get("note", ""))
	elif detail == str(chip.get("label", "")):
		detail = ""
	elif bool(data.get("record", {}).get("fresh", false)):
		detail = detail.trim_prefix("新纪录！")
	var at := ticket.position + Vector2(66, 10 if detail.is_empty() else 0)
	var title := _line(str(data.get("title", palette.title)), Rect2(at, Vector2(145, 30)), 18, INK, true)
	title.name = "ResultTitle"
	if not chip.is_empty():
		_chip(chip, Vector2(at.x + ceilf(_width(title)) + 11, at.y + 5), 21)
	if not detail.is_empty():
		var sub := Rect2(at + Vector2(0, 29), Vector2(ticket.end.x - 14 - at.x, 18))
		status_label = _line(detail, sub, 11, INK_SOFT)
		status_label.name = "ResultStatus"

## 固定币图与金额左端；先量终值，翻数过程不因进位改字号。
func _build_hero(at: Vector2, font_size: int) -> void:
	var popup := mode == "popup"
	var limit := 182.0 if popup else 137.0
	var paid := bool(data.get("coins_paid", true))
	_line("本局获得" if paid else "预计金币", Rect2(at.x, at.y - 4, 100, 18), 11, INK_SOFT)
	coin_box = Rect2(at + Vector2(1, 11), Vector2(43, 43)) if popup else Rect2(at + Vector2(-2, 16), Vector2(48, 48))
	hero_at = at + Vector2(54 if count_total > 0 else 0, 11 if popup else 13)
	if count_total <= 0:
		hero_at.y = at.y + 18
		font_size -= 5
	hero = _text(_coin_text(count_total), hero_at, font_size, Color("965510") if count_total > 0 else INK, true)
	hero.name = "ArcadeCoinResult"
	_fit(hero, limit)
	hero.text = _coin_text(count_from)
	hero.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	unit_label = _text("金币", Vector2.ZERO, 13, Color("82501c") if count_total > 0 else INK_SOFT)
	unit_label.name = "ArcadeCoinUnit"
	_sync_hero()
	if count_total <= 0 and not str(data.get("zero_hint", "")).is_empty():
		var x := unit_label.position.x + 40
		zero_label = _line(str(data.zero_hint), Rect2(x, at.y + 23, ticket.end.x - 16 - x if popup else 265 - x, 29), 11, INK_SOFT)
		zero_label.name = "ResultZeroHint"
	if paid and int(data.get("balance", -1)) >= 0:
		wallet = _line(_wallet_text(count_total), Rect2(at.x, at.y + 68, 218, 20), 12, INK_SOFT)
		wallet.name = "ArcadeCoinBalance"
		wallet.text = _wallet_text(count_from)

func _build_record() -> void:
	var record: Dictionary = data.get("record", {})
	if record.is_empty():
		return
	record_box = Rect2(276, 76, 165, 87)
	var fresh := bool(record.get("fresh", false))
	_line(str(record.get("caption", "最高纪录")), Rect2(305, 78, 72, 19), 11, palette.deep)
	record_label = _line(str(record.get("value", "0")), Rect2(288, 100, 141, 29), 18, palette.deep, true)
	record_label.name = "ResultRecord"
	if fresh:
		_chip({"label": "新纪录", "tone": "record"}, Vector2(379, 80), 19, 52)
	bar_rect = Rect2(288, 131, 141, 6)
	_line(str(record.get("note", "")), Rect2(288, 138, 142, 20), 11, palette.deep).name = "ResultRecordNote"

func _build_stats(area: Rect2) -> void:
	var stats: Array = data.get("stats", [])
	var width := area.size.x / maxi(1, stats.size())
	for i in range(stats.size()):
		var at := area.position + Vector2(i * width + 4, 3)
		_line(str(stats[i][0]), Rect2(at, Vector2(width - 8, 19)), 11, INK_SOFT, false, true)
		_line(str(stats[i][1]), Rect2(at + Vector2(0, 22), Vector2(width - 8, 27)), 17, INK, true, true)
		if i > 0:
			separators.append(Rect2(at.x - 5, at.y + 6, 1, 33))

func _build_rewards() -> void:
	var rewards: Dictionary = data.get("rewards", {})
	var supply := str(rewards.get("supply", ""))
	var tiers := str(rewards.get("tiers", ""))
	var token := str(rewards.get("token", ""))
	var width := 242 if not token.is_empty() else 362
	if not supply.is_empty():
		var ink: Color = CLAY if bool(rewards.get("supply_full", false)) else palette.deep
		_line(supply, Rect2(71, 245 if tiers.is_empty() else 237, width, 25), 12, ink, true).name = "ResultSupply"
	if not token.is_empty():
		var label := _line(token, Rect2(311, 247, 126, 21), 12, palette.deep, true)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.name = "ResultToken"
	if not tiers.is_empty():
		_line(tiers, Rect2(71, 259, 365, 18), 10, INK_SOFT).name = "ResultTiers"

func _width(label: Label) -> float:
	return label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x

func _line(value: String, rect: Rect2, px: int, ink: Color, weight := false, center := false) -> Label:
	var label := _text(value, rect.position, px, ink, weight)
	_fit(label, rect.size.x)
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if center:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label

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

func _sync_hero() -> void:
	var width := ceilf(_width(hero))
	var height := 42.0 if mode == "popup" else 54.0
	if count_total <= 0:
		height -= 8.0
	hero.size = Vector2(width, height)
	var baseline := height * .5 + hero.get_theme_font_size("font_size") * .30
	unit_label.position = hero_at + Vector2(width + 6, roundf(baseline - unit_label.get_theme_font_size("font_size")))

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
	var width := maxf(min_width, bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x + 14.0)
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
		fill = Color("ae4c39")
		ink = Color("fffaf2")
	elif tone == "grade" and int(chip.get("tier", 1)) >= 3:
		fill = Color("fbf0d5")
		ink = Color("8a5312")
	elif tone == "grade":
		fill = palette.soft
		ink = palette.deep
	chips.append({"rect": rect, "fill": fill, "ink": ink, "solid": tone == "record"})
	var text: Label = _text(label, Vector2.ZERO, 11, ink, true)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Label 进树时的最小尺寸可能大于徽章。用实际排版框对齐纸面中心，
	# 不假定写入 size 后仍是请求值；保留原字号、可读文字和徽章边界。
	text.size = rect.size
	text.position = rect.get_center() - text.size * 0.5
	text.name = "ResultChip"
	return rect

func _draw_chips() -> void:
	for chip in chips:
		_box(chip.rect, chip.fill, 6, Color(chip.ink, .21))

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
	appear = create_tween()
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
	var origin := Vector2(48, 159)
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
		spark_t = clampf((clock - .46) / .76, 0.0, 1.0)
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

func _refresh() -> void:
	if is_instance_valid(content_layer):
		content_layer.queue_redraw()

## 木托有独立受光边、底边和木纹；票据有落影、撕线和只占页眉的主题色。
## 桌面静止时不重复建材质或请求重绘。
func _box(rect: Rect2, fill: Color, radius: int, edge := Color.TRANSPARENT) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.corner_detail = 10
	if edge.a > 0.0:
		style.border_color = edge
		style.set_border_width_all(1)
	layer.draw_style_box(style, rect)

func _draw_paper() -> void:
	layer = paper_layer
	var radius := PAGE_RADIUS if mode == "page" else POPUP_RADIUS
	_box(sheet, Color("ad754c"), radius, Color("84553c"))
	var face := sheet.grow(-2)
	face.size.y -= 3
	_box(face, Color("e7be94"), radius - 2, Color("ffedcc"))
	_woodgrain(face)
	_box(ticket.grow(2), Color("bf8b61"), 12, Color("ce9e70"))
	_box(Rect2(ticket.position + Vector2(0, 3), ticket.size), Color("855436", .48), 10)
	_box(ticket, WHITE_PAPER, 10)
	var header := Rect2(ticket.position, Vector2(ticket.size.x, fold_y - ticket.position.y))
	_box(header, palette.soft, 10)
	layer.draw_rect(Rect2(header.position.x, fold_y - 12, header.size.x, 12), palette.soft)
	layer.draw_line(Vector2(ticket.position.x, fold_y), Vector2(ticket.end.x, fold_y), Color(palette.accent, .42))
	if mode == "page":
		_box(Rect2(36, 170, 408, 57), Color("f5f2ec"), 8)
		if record_box.has_area():
			_box(record_box, Color(palette.soft, .76), 9, Color(palette.accent, .37))
			_icon("color/trophy", Rect2(286, 81, 17, 17))
		if not str(data.get("rewards", {}).get("supply", "")).is_empty():
			_icon("color/satchel", Rect2(41, 246, 24, 24))
		if reply_label != null:
			_box(Rect2(36, 282, 408, 36), Color("f4efe9"), 8)
			_reply_avatar()
	for divider in separators:
		layer.draw_rect(divider, PAPER_LINE)
	for x in range(int(ticket.position.x) + 14, int(ticket.end.x) - 14, 8):
		layer.draw_rect(Rect2(x, tear_y, 4, 1), Color("cabaa7"))
	for x in [ticket.position.x, ticket.end.x]:
		layer.draw_circle(Vector2(x, tear_y), 5, Color("b28059"), true, -1, true)
		layer.draw_circle(Vector2(x, tear_y + 1), 4, Color("e7be94"), true, -1, true)
	layer.draw_texture_rect(_grain(), ticket.grow(-4), true, Color(1, 1, 1, .34))
	_draw_chips()
	_game_mark()
	if count_total > 0:
		layer.draw_texture_rect(Kit.coin_icon(96), coin_box, false)

func _woodgrain(face: Rect2) -> void:
	var grain := PackedVector2Array()
	for i in range(1, int(face.size.y / 6.0)):
		grain.clear()
		var y := face.position.y + i * 6.0
		var pad := 11 if i < 3 or y > face.end.y - 16 else 3
		for x in range(int(face.position.x + pad), int(face.end.x) - pad, 6):
			var dy := sin(.048 * x + 1.8 * i) + sin(.024 * x + .71 * i) * 1.5
			grain.append(Vector2(x, y + dy))
		layer.draw_polyline(grain, Color("9e592c", .12) if i % 3 else Color("fff0cd", .34), 1.1, true)

func _icon(key: String, rect: Rect2) -> void:
	var tex := Kit.Journal.texture(key)
	if tex != null:
		layer.draw_texture_rect(tex, rect, false)

## 只复用机台的球、砖、挡板和小院果树素材。
func _game_mark() -> void:
	var at := badge_origin
	match palette.glyph:
		"brick":
			_icon("scene/breakout/brk_brick_f_0", Rect2(at + Vector2(0, 4), Vector2(22, 12)))
			_icon("scene/breakout/brk_brick_f_1", Rect2(at + Vector2(23, 4), Vector2(22, 12)))
			_icon("scene/breakout/brk_ball", Rect2(at + Vector2(21, 17), Vector2(15, 15)))
			_icon("scene/breakout/brk_paddle", Rect2(at + Vector2(4, 32), Vector2(38, 9)))
		"bubble":
			_icon("scene/bubble/bub_ball_2_blue", Rect2(at + Vector2(10, 1), Vector2(25, 25)))
			_icon("scene/bubble/bub_ball_1_green", Rect2(at + Vector2(0, 17), Vector2(25, 25)))
			_icon("scene/bubble/bub_ball_0_red", Rect2(at + Vector2(20, 17), Vector2(25, 25)))
		"bead":
			_icon("scene/marble/marble_red", Rect2(at + Vector2(0, 20), Vector2(18, 18)))
			_icon("scene/marble/marble_blue", Rect2(at + Vector2(10, 7), Vector2(18, 18)))
			_icon("scene/marble/marble_green", Rect2(at + Vector2(26, 11), Vector2(18, 18)))
			_icon("scene/marble/marble_orange", Rect2(at + Vector2(24, 27), Vector2(16, 16)))
		"pinball":
			_icon("scene/pinball/pin_bumper_wisteria_0", Rect2(at + Vector2(0, 2), Vector2(39, 39)))
			_icon("scene/pinball/pin_ball", Rect2(at + Vector2(26, 23), Vector2(19, 19)))
		_:
			_icon("scene/garden/tree_fruit", Rect2(at + Vector2(2, 1), Vector2(41, 41)))

func _draw_content() -> void:
	draws += 1
	layer = content_layer
	_record_bar()
	_sparkles()
	_flies()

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

func _reply_avatar() -> void:
	var center := Vector2(55, 300)
	var actor := str(data.get("reply", {}).get("actor", ""))
	var tex: Texture2D = null
	if actor != "" and app.get("art") != null and app.art.has_method("card_portrait"):
		tex = app.art.card_portrait(actor)
	if tex != null:
		layer.draw_texture_rect(tex, Rect2(center - Vector2(16, 16), Vector2(32, 32)), false)

## 新纪录 / 徽章的金色碎光与顶沿扫光：高光局更有仪式感，普通局保持克制。
func _sparkles() -> void:
	if not spark_on or spark_t <= 0.0 or spark_t >= 1.0:
		return
	var center := Vector2(405, 92) if mode == "page" else sheet.get_center()
	var alpha := sin(PI * spark_t)
	var gleam_x := lerpf(ticket.position.x + 12.0, ticket.end.x - 12.0, spark_t)
	if mode == "page":
		var header_h := fold_y - ticket.position.y
		layer.draw_colored_polygon(PackedVector2Array([
			Vector2(gleam_x - 18.0, ticket.position.y + 2.0),
			Vector2(gleam_x + 8.0, ticket.position.y + 2.0),
			Vector2(gleam_x - 6.0, ticket.position.y + header_h - 2.0),
			Vector2(gleam_x - 32.0, ticket.position.y + header_h - 2.0),
		]), Color(GOLD_LIGHT, alpha * .28))
	layer.draw_arc(center, 12.0 + 26.0 * spark_t, 0.0, TAU, 24, Color(GOLD, alpha * .42), 1.6, true)
	for i in range(10):
		var angle := TAU * float(i) / 10.0 + spark_t * .85
		var radius := (14.0 if i % 2 == 0 else 8.0) + (24.0 if i % 2 == 0 else 15.0) * spark_t
		var at := center + Vector2(cos(angle), sin(angle)) * radius
		var sz := (3.4 if i % 2 == 0 else 2.2) * (1.0 - spark_t * .42)
		var tint := GOLD_LIGHT if i % 2 == 0 else GOLD
		layer.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -sz), at + Vector2(sz * .62, 0),
			at + Vector2(0, sz), at + Vector2(-sz * .62, 0)]), Color(tint, alpha * .95))

## 丰收果园的种子汇聚：种子飞进金币数字，落地前变成一枚小金币。
func _flies() -> void:
	if flies.is_empty() or hero == null:
		return
	var target := coin_box.get_center()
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
