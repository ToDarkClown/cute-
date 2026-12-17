extends Control
## 机台记录：一块挂在机台侧面的账牌。
##
## 只读 `camp_goals.fruit_history()`。数字来自已提交的回合，
## 结算过程不经过这里，所以这里的任何数字都不可能反过来影响下一局。

const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const SlotPanel = preload("res://scripts/garden_guard/s5_slot_panel.gd")

const PANEL := Rect2(40, 32, 680, 656)
const PAGE := Rect2(52, 44, 656, 632)
const VIEW := Rect2(64, 100, 632, 500)
const CLOSE_RECT := Rect2(660, 52, 34, 28)
const LEVEL_TONES := [Color("7fae6a"), Color("5f9fbf"), Color("b08bd0"), Color("d99a5b"), Color("d4a944")]
const SCROLL_W := 12.0

var cabinet: Control
var scroll := 0.0
var hover_close := false
var hover_scroll := false
var dragging := false
var drag_grab := 0.0
var book: Dictionary = {}

func setup(view: Control) -> void:
	cabinet = view
	position = Vector2.ZERO
	size = Vector2(cabinet.CANVAS)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func open() -> void:
	book = cabinet.app.model.camp_goals.fruit_history()
	scroll = 0.0
	dragging = false
	visible = true
	queue_redraw()

func close() -> void:
	dragging = false
	visible = false

func max_scroll() -> float:
	return maxf(0.0, content_height() - VIEW.size.y)

func content_height() -> float:
	return 20.0 + 134.0 + 26.0 + 216.0 + 26.0 + 10.0 * 28.0 + 26.0 + 10.0 * 28.0 + 16.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if dragging:
			scroll_to(event.position.y, drag_grab)
			queue_redraw()
			accept_event()
			return
		var hovered := CLOSE_RECT.has_point(event.position)
		var hovering := scroll_thumb().has_point(event.position)
		if hovered != hover_close or hovering != hover_scroll:
			hover_close = hovered
			hover_scroll = hovering
			queue_redraw()
		accept_event()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if dragging:
				dragging = false
				accept_event()
			return
		if not event.pressed:
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll = clampf(scroll - 52.0, 0.0, max_scroll())
			queue_redraw()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll = clampf(scroll + 52.0, 0.0, max_scroll())
			queue_redraw()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var thumb := scroll_thumb()
			if thumb.has_point(event.position):
				dragging = true
				drag_grab = event.position.y - thumb.position.y
				queue_redraw()
			elif max_scroll() > 0.0 and scroll_track().grow_individual(0, 0, 6, 0).has_point(event.position):
				scroll_to(event.position.y, thumb.size.y * .5)
				dragging = true
				drag_grab = thumb.size.y * .5
				queue_redraw()
			elif CLOSE_RECT.has_point(event.position):
				close()
		accept_event()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.02, 0.01, .78), true)
	Cabinet.wood_shell(self, PANEL, 16)
	Cabinet.brass_frame(self, PANEL.grow(-6), 12, .38, 1.6)
	Cabinet.box(self, PAGE, Color("f2e5c8"), Color("c9ae82"), 8, 1)
	for i in range(8):
		var at := Vector2(PAGE.position.x + 50 + fposmod(i * 151.0, PAGE.size.x - 100),
			PAGE.position.y + 80 + fposmod(i * 233.0, PAGE.size.y - 160))
		draw_circle(at, 30 + (i % 3) * 12, Color(0.68, 0.54, 0.34, .05), true, -1, true)
	_draw_header()
	# 内容区裁切：把绘制原点移进视口，超出的部分靠 scissor 之外的坐标跳过。
	_draw_content()
	_draw_scrollbar()

func _draw_header() -> void:
	var center := PAGE.position.x + PAGE.size.x * .5
	draw_string(cabinet.app.ui_theme.default_font, Vector2(PAGE.position.x, 84),
		"机台记录", HORIZONTAL_ALIGNMENT_CENTER, PAGE.size.x, 24 + cabinet.font_size_bonus, Color("3b2a1c"))
	Cabinet.line(self, Vector2(center - 92, 92), Vector2(center + 92, 92), Color(0.62, 0.47, 0.28, .45), 1.2)
	draw_string(cabinet.app.ui_theme.default_font, Vector2(PAGE.end.x - 228, 84),
		"累计 %d 局" % int(book.get("rounds", 0)), HORIZONTAL_ALIGNMENT_RIGHT, 150, 11, Color("6b533a"))
	Cabinet.box(self, CLOSE_RECT, Color("e9d8b6") if hover_close else Color("f3e6c9"),
		Color("a8875a"), 6, 1)
	var inset := CLOSE_RECT.grow(-10)
	draw_line(inset.position, inset.end, Color("4a3626"), 2.0, true)
	draw_line(Vector2(inset.end.x, inset.position.y), Vector2(inset.position.x, inset.end.y),
		Color("4a3626"), 2.0, true)

func _draw_content() -> void:
	var y := VIEW.position.y - scroll
	y = _draw_stats(y)
	y = _draw_counts(y)
	y = _draw_recent(y)
	y = _draw_jackpots(y)

func _visible(y: float, height: float) -> bool:
	return y + height > VIEW.position.y - 2 and y < VIEW.end.y + 2

## 六块统计：累计投入 / 实际派彩 / 累计净收益 / 最高单局派彩 / 最高单局净收益 / 当前彩金。
func _draw_stats(y: float) -> float:
	if not _visible(y, 134.0):
		return y + 134.0
	var cards := [
		["累计投入", Cabinet.CREAM, Cabinet.INK, cab_money(int(book.get("stake", 0)), false)],
		["实际派彩", Cabinet.CREAM, Cabinet.INK, cab_money(int(book.get("paid", 0)), false)],
		["累计净收益", Cabinet.CREAM, Cabinet.INK, cab_money(int(book.get("net", 0)), true)],
		["最高单局派彩", Cabinet.CREAM_WARM, Cabinet.INK_SOFT, cab_money(int(book.get("peak_paid", 0)), false)],
		["最高单局净收益", Cabinet.CREAM_WARM, Cabinet.INK_SOFT, cab_money(int(book.get("peak_net", 0)), true)],
		["当前彩金", Cabinet.CREAM_WARM, Cabinet.INK_SOFT, cab_money(int(book.get("pool", 100)), false)],
	]
	for index in range(cards.size()):
		var col := index % 3
		var row := int(index / 3.0)
		var rect := Rect2(VIEW.position.x + col * 208.0, y + row * 68.0, 200, 60)
		var spec: Array = cards[index]
		Cabinet.box(self, rect, spec[1], Color("cfb691"), 5, 1)
		Cabinet.box(self, Rect2(rect.position.x, rect.position.y + 1, 3, rect.size.y - 2), Color("a98b5c"),
			Color.TRANSPARENT, 1, 0)
		draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 10, rect.position.y + 17),
			spec[0], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 20, 10, Color("6b533a"))
		var negative: bool = spec[0].contains("净收益") and int(book.get("net", 0)) < 0
		draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 10, rect.position.y + 44),
			spec[3], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 20, 18 + cabinet.font_size_bonus,
			Color("9c4a35") if negative else Color("3b2a1c"))
	return y + 134.0

## 22 种奖项的触发次数：四列网格，未触发的压暗但不隐藏。
func _draw_counts(y: float) -> float:
	if not _visible(y, 242.0):
		return y + 242.0
	_section("奖项触发次数", y)
	var grid_y := y + 20.0
	var entries: Array = cabinet.app.model.camp_goals.fruit_catalog()
	entries.sort_custom(func(a, b): return int(a.number) < int(b.number))
	for index in range(entries.size()):
		var entry: Dictionary = entries[index]
		var col := index % 4
		var row := int(index / 4.0)
		var rect := Rect2(VIEW.position.x + col * 158.0, grid_y + row * 36.0, 150, 32)
		var count := int(entry.trigger_count)
		var tone: Color = LEVEL_TONES[clampi(int(entry.level) - 1, 0, 4)]
		Cabinet.box(self, rect, Color("fbf3df") if count > 0 else Color("f4ead3"), Color("d8c3a0"), 4, 1)
		Cabinet.box(self, Rect2(rect.position.x, rect.position.y + 1, 3, rect.size.y - 2),
			Color(tone, .85 if count > 0 else .30), Color.TRANSPARENT, 1, 0)
		draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 8, rect.position.y + 14),
			str(entry.name), HORIZONTAL_ALIGNMENT_LEFT, 96, 10,
			Color("3b2a1c") if count > 0 else Color("8a7a62"))
		draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 8, rect.position.y + 27),
			"S%d" % int(entry.level), HORIZONTAL_ALIGNMENT_LEFT, 30, 8, Color(tone.darkened(.25)))
		draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 40, rect.position.y + 27),
			("×%d" % count) if count > 0 else "—", HORIZONTAL_ALIGNMENT_RIGHT, 100, 10,
			Color("8a5b23") if count > 0 else Color("b3a58c"))
	return y + 242.0

## 最近大奖：S3 及以上，最多 8 条。只列已经写进历史的回合。
func _draw_recent(y: float) -> float:
	if not _visible(y, 10.0 * 28.0 + 26.0):
		return y + 10.0 * 28.0 + 26.0
	_section("最近大奖", y)
	var list: Array = book.get("recent", [])
	var row_y := y + 22.0
	if list.is_empty():
		draw_string(cabinet.app.ui_theme.default_font, Vector2(VIEW.position.x, row_y + 12),
			"还没有 ★★★ 及以上的记录", HORIZONTAL_ALIGNMENT_LEFT, VIEW.size.x, 11, Color("7a6448"))
		return y + 10.0 * 28.0 + 26.0
	var entries := list.slice(-10)
	for index in range(entries.size()):
		var entry: Dictionary = entries[index]
		var rect := Rect2(VIEW.position.x, row_y + index * 28.0, VIEW.size.x, 26)
		if index % 2 == 0:
			Cabinet.box(self, rect, Color(0.86, 0.79, 0.65, .22), Color.TRANSPARENT, 3, 0)
		draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 6, rect.position.y + 16),
			"第 %d 局" % int(entry.number), HORIZONTAL_ALIGNMENT_LEFT, 62, 10, Color("6b533a"))
		var names := " · ".join(PackedStringArray(entry.get("award_names", [])))
		draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 72, rect.position.y + 16),
			names, HORIZONTAL_ALIGNMENT_LEFT, 300, 10, Color("3b2a1c"))
		draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 380, rect.position.y + 16),
			"投入 %s" % cab_money(int(entry.stake), false), HORIZONTAL_ALIGNMENT_LEFT, 120, 9, Color("6b533a"))
		draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 500, rect.position.y + 16),
			"派彩 %s" % cab_money(int(entry.paid), false), HORIZONTAL_ALIGNMENT_RIGHT, 120, 9,
			Color("8a5b23"))
	return y + 10.0 * 28.0 + 26.0

func _draw_jackpots(y: float) -> float:
	if not _visible(y, 10.0 * 28.0 + 26.0):
		return y + 10.0 * 28.0 + 26.0
	_section("幸运彩金", y)
	var list: Array = book.get("jackpots", [])
	var row_y := y + 22.0
	if list.is_empty():
		draw_string(cabinet.app.ui_theme.default_font, Vector2(VIEW.position.x, row_y + 12),
			"彩金还在池子里", HORIZONTAL_ALIGNMENT_LEFT, VIEW.size.x, 11, Color("7a6448"))
		return y + 10.0 * 28.0 + 26.0
	var entries := list.slice(-10)
	for index in range(entries.size()):
		var entry: Dictionary = entries[index]
		var rect := Rect2(VIEW.position.x, row_y + index * 28.0, VIEW.size.x, 26)
		if index % 2 == 0:
			Cabinet.box(self, rect, Color(0.86, 0.79, 0.65, .22), Color.TRANSPARENT, 3, 0)
		draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 6, rect.position.y + 16),
			"第 %d 局" % int(entry.number), HORIZONTAL_ALIGNMENT_LEFT, 62, 10, Color("6b533a"))
		draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 72, rect.position.y + 16),
			"幸运彩金 · %s" % cab_money(int(entry.paid), false), HORIZONTAL_ALIGNMENT_LEFT, 300, 10,
			Color("8a5b23"))
	return y + 10.0 * 28.0 + 26.0

func _section(title: String, y: float) -> void:
	draw_string(cabinet.app.ui_theme.default_font, Vector2(VIEW.position.x, y + 10), title,
		HORIZONTAL_ALIGNMENT_LEFT, 200, 12 + cabinet.font_size_bonus, Color("4a3626"))
	Cabinet.line(self, Vector2(VIEW.position.x + 88, y + 6), Vector2(VIEW.end.x, y + 6),
		Color(0.55, 0.42, 0.26, .28), 1.0)

func _draw_scrollbar() -> void:
	var total := max_scroll()
	if total <= 0.0:
		return
	var track := scroll_track()
	Cabinet.box(self, Rect2(track.position.x + 4, track.position.y, 4, track.size.y),
		Color(0.35, 0.24, 0.12, .10), Color.TRANSPARENT, 2, 0)
	var thumb := scroll_thumb()
	Cabinet.box(self, thumb, Color(0.48, 0.34, 0.18, .62 if dragging or hover_scroll else .45),
		Color(0.36, 0.25, 0.12, .45), 4, 1)
	var middle := thumb.get_center()
	for row in [-1, 0, 1]:
		Cabinet.line(self, Vector2(thumb.position.x + 2, middle.y + row * 3.0),
			Vector2(thumb.end.x - 2, middle.y + row * 3.0), Color(0.86, 0.76, 0.56, .55), 1.0)

func scroll_track() -> Rect2:
	return Rect2(VIEW.end.x + 4, VIEW.position.y, SCROLL_W, VIEW.size.y)

func scroll_thumb() -> Rect2:
	var total := max_scroll()
	if total <= 0.0:
		return Rect2()
	var track := scroll_track()
	var ratio := VIEW.size.y / (VIEW.size.y + total)
	var height := maxf(28.0, track.size.y * ratio)
	var travel := track.size.y - height
	return Rect2(track.position.x + 3, track.position.y + travel * (scroll / total),
		track.size.x - 6, height)

func scroll_to(y: float, grab: float) -> void:
	var track := scroll_track()
	var thumb := scroll_thumb()
	var travel := maxf(1.0, track.size.y - thumb.size.y)
	scroll = clampf((y - grab - track.position.y) / travel * max_scroll(), 0.0, max_scroll())

func cab_money(amount: int, show_sign: bool) -> String:
	return SlotPanel.money(amount, show_sign)
