extends Control
## 奖项图鉴：一本摆在机台旁边的收藏册。
##
## 只读 `camp_goals.fruit_catalog()`。翻页、滚动、预览都不写存档：
## 预览调用机台的只读演出接口，不扣款、不加金币、不动彩金与历史。

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const SlotPanel = preload("res://scripts/garden_guard/s5_slot_panel.gd")

const PANEL := Rect2(40, 32, 680, 506)
const PAGE := Rect2(52, 44, 656, 482)
const LIST := Rect2(64, 148, 588, 364)
const ROW_H := 64.0
const ROW_GAP := 4.0
const CLOSE_RECT := Rect2(660, 52, 34, 28)
const TAB_ORIGIN := Vector2(89, 106)
const TAB_SIZE := Vector2(92, 28)
const TAB_STEP := 98.0
const LEVEL_TONES := [Color("7fae6a"), Color("5f9fbf"), Color("b08bd0"), Color("d99a5b"), Color("d4a944")]

var cabinet: Control
var tab := 0
var scroll := 0.0
var hover_row := -1
var hover_tab := -1
var hover_close := false
var hover_preview := -1
var hover_scroll := false
var dragging := false
var drag_grab := 0.0
var rows: Array = []
var list_clip := Control.new()
var list_rows := Control.new()

const SCROLL_W := 12.0

func setup(view: Control) -> void:
	cabinet = view
	position = Vector2.ZERO
	size = Vector2(cabinet.FRUIT_BODY)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	list_clip.position = LIST.position
	list_clip.size = LIST.size
	list_clip.clip_contents = true
	list_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(list_clip)
	# 保持绘制与点击判定共用图鉴坐标。
	list_rows.position = -LIST.position
	list_rows.size = size
	list_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_clip.add_child(list_rows)
	list_rows.draw.connect(_draw_rows)

func open() -> void:
	scroll = 0.0
	hover_row = -1
	hover_preview = -1
	dragging = false
	visible = true
	_rebuild()
	queue_redraw()

func close() -> void:
	dragging = false
	visible = false

func _rebuild() -> void:
	rows.clear()
	for entry in cabinet.app.model.camp_goals.fruit_catalog():
		if tab > 0 and int(entry.level) != tab:
			continue
		rows.append(entry)

func max_scroll() -> float:
	return maxf(0.0, rows.size() * (ROW_H + ROW_GAP) - LIST.size.y)

# ---------------------------------------------------------------- 滚动条

func scroll_track() -> Rect2:
	return Rect2(LIST.end.x + 4, LIST.position.y, SCROLL_W, LIST.size.y)

func scroll_thumb() -> Rect2:
	var total := max_scroll()
	if total <= 0.0:
		return Rect2()
	var track := scroll_track()
	var ratio := LIST.size.y / (LIST.size.y + total)
	var height := maxf(28.0, track.size.y * ratio)
	var travel := track.size.y - height
	return Rect2(track.position.x + 3, track.position.y + travel * (scroll / total),
		track.size.x - 6, height)

func scroll_to(y: float, grab: float) -> void:
	var track := scroll_track()
	var thumb := scroll_thumb()
	var travel := maxf(1.0, track.size.y - thumb.size.y)
	scroll = clampf((y - grab - track.position.y) / travel * max_scroll(), 0.0, max_scroll())

# ---------------------------------------------------------------- 输入

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if dragging:
			scroll_to(event.position.y, drag_grab)
			queue_redraw()
			accept_event()
			return
		var point: Vector2 = event.position
		var row := row_at(point)
		var preview := -1
		if row >= 0 and preview_rect(row).has_point(point):
			preview = row
		var hover_t := tab_at(point)
		var hover_s := scroll_thumb().has_point(point)
		var changed := row != hover_row or preview != hover_preview or hover_t != hover_tab \
			or CLOSE_RECT.has_point(point) != hover_close or hover_s != hover_scroll
		hover_row = row
		hover_preview = preview
		hover_tab = hover_t
		hover_close = CLOSE_RECT.has_point(point)
		hover_scroll = hover_s
		if changed:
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
		var point: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll = clampf(scroll - 48.0, 0.0, max_scroll())
			queue_redraw()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll = clampf(scroll + 48.0, 0.0, max_scroll())
			queue_redraw()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			# 可拖拽的滚动条：先判滑块，再判轨道，最后才是行与页签。
			var thumb := scroll_thumb()
			if thumb.has_point(point):
				dragging = true
				drag_grab = point.y - thumb.position.y
				queue_redraw()
			elif max_scroll() > 0.0 and scroll_track().grow_individual(0, 0, 6, 0).has_point(point):
				scroll_to(point.y, thumb.size.y * .5)
				dragging = true
				drag_grab = thumb.size.y * .5
				queue_redraw()
			elif CLOSE_RECT.has_point(point):
				close()
			else:
				var hovered_tab := tab_at(point)
				if hovered_tab >= 0:
					tab = hovered_tab
					scroll = 0.0
					_rebuild()
					queue_redraw()
				else:
					var row := row_at(point)
					if row >= 0 and preview_rect(row).has_point(point):
						_preview(row)
		accept_event()

func tab_at(point: Vector2) -> int:
	for index in range(6):
		var rect := Rect2(TAB_ORIGIN + Vector2(index * TAB_STEP, 0), TAB_SIZE)
		if rect.has_point(point):
			return index
	return -1

func row_at(point: Vector2) -> int:
	if not LIST.has_point(point):
		return -1
	var local := point.y - LIST.position.y + scroll
	var index := int(local / (ROW_H + ROW_GAP))
	if index < 0 or index >= rows.size():
		return -1
	var within := fposmod(local, ROW_H + ROW_GAP)
	if within > ROW_H:
		return -1
	return index

func row_rect(index: int) -> Rect2:
	return Rect2(LIST.position.x, LIST.position.y + index * (ROW_H + ROW_GAP) - scroll, LIST.size.x - 6, ROW_H)

func preview_rect(index: int) -> Rect2:
	var rect := row_rect(index)
	return Rect2(rect.end.x - 76, rect.position.y + 30, 66, 24)

func _preview(index: int) -> void:
	if index < 0 or index >= rows.size():
		return
	var id: String = str(rows[index].id)
	if cabinet.preview_award(id):
		close()
	else:
		cabinet.app.notify("本轮跑灯还没结束，请稍后再预览")

# ---------------------------------------------------------------- 绘制

func _draw() -> void:
	# 压暗整台机台：书是从机台上翻开的，不是另开一页网页。
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.02, 0.01, .78), true)
	Cabinet.wood_shell(self, PANEL, 16)
	Cabinet.brass_frame(self, PANEL.grow(-6), 12, .38, 1.6)
	_draw_page()
	_draw_header()
	_draw_tabs()
	list_rows.queue_redraw()
	_draw_scrollbar()

func _draw_page() -> void:
	Cabinet.box(self, PAGE, Color("f6ead0"), Color("c9ae82"), 8, 1)
	# 旧纸的斑驳：几块极淡的圆斑，不写死在任何玩法数据上。
	for i in range(9):
		var at := Vector2(PAGE.position.x + 40 + fposmod(i * 137.0, PAGE.size.x - 80),
			PAGE.position.y + 60 + fposmod(i * 211.0, PAGE.size.y - 120))
		draw_circle(at, 26 + (i % 3) * 14, Color(0.72, 0.58, 0.38, .045), true, -1, true)
	Cabinet.vgrad(self, Rect2(PAGE.position, Vector2(PAGE.size.x, 30)), Color(1, .96, .86, .5), Color(1, .96, .86, 0))
	Cabinet.vgrad(self, Rect2(Vector2(PAGE.position.x, PAGE.end.y - 42), Vector2(PAGE.size.x, 42)),
		Color(0, 0, 0, 0.0), Color(0.35, 0.24, 0.12, .10))
	# 装订线：一条虚线加三颗小铆钉，读作一本被装订过的册子。
	var spine := PAGE.position.x + 18
	for i in range(int(PAGE.size.y / 26.0)):
		var y := PAGE.position.y + 14 + i * 26.0
		Cabinet.line(self, Vector2(spine, y), Vector2(spine, y + 12), Color(0.55, 0.42, 0.26, .32), 1.0)
	for i in range(3):
		Cabinet.rivet(self, Vector2(spine, PAGE.position.y + PAGE.size.y * (i + 1) * .25), 2.6)

func _draw_header() -> void:
	var center := PAGE.position.x + PAGE.size.x * .5
	draw_string(cabinet.app.ui_theme.default_font, Vector2(PAGE.position.x, 88),
		"奖项图鉴", HORIZONTAL_ALIGNMENT_CENTER, PAGE.size.x, 24 + cabinet.font_size_bonus,
		Color("3b2a1c"))
	Cabinet.line(self, Vector2(center - 96, 96), Vector2(center + 96, 96), Color(0.62, 0.47, 0.28, .45), 1.2)
	draw_string(cabinet.app.ui_theme.default_font, Vector2(PAGE.position.x, 90 + 0),
		"", HORIZONTAL_ALIGNMENT_CENTER, PAGE.size.x, 10, Color("6b533a"))
	var discovered := 0
	for entry in cabinet.app.model.camp_goals.fruit_catalog():
		if int(entry.trigger_count) > 0:
			discovered += 1
	draw_string(cabinet.app.ui_theme.default_font, Vector2(PAGE.position.x + 26, 88),
		"已收录 %d / 22  ·  ★–★★★★★" % discovered, HORIZONTAL_ALIGNMENT_LEFT, 250, 11 + cabinet.font_size_bonus, Color("6b533a"))
	# 关闭：复用手账圆角木纹关闭键（保持原 CLOSE_RECT 命中区）。
	var close_skin := Kit.Journal.style("btn_close_hover" if hover_close else "btn_close_normal")
	if close_skin != null:
		draw_style_box(close_skin, Rect2(CLOSE_RECT.get_center() - Vector2(15, 15), Vector2(30, 30)))
	else:
		Cabinet.box(self, CLOSE_RECT, Color("e9d8b6") if hover_close else Color("f3e6c9"),
			Color("a8875a"), 6, 1)
		var inset := CLOSE_RECT.grow(-10)
		draw_line(inset.position, inset.end, Color("4a3626"), 2.0, true)
		draw_line(Vector2(inset.end.x, inset.position.y), Vector2(inset.position.x, inset.end.y),
			Color("4a3626"), 2.0, true)

func _draw_tabs() -> void:
	var labels := ["全部", "★", "★★", "★★★", "★★★★", "★★★★★"]
	for index in range(labels.size()):
		var rect := Rect2(TAB_ORIGIN + Vector2(index * TAB_STEP, 0), TAB_SIZE)
		var active := tab == index
		var hovered := hover_tab == index
		var fill: Color = Color("fdf6e6") if not active else Color("3b2a1c")
		if hovered and not active:
			fill = Color("fffdf6")
		Cabinet.box(self, rect, fill, Color("b99a6a") if not active else Color("2a1c10"), 7, 1)
		if active and index > 0:
			Cabinet.box(self, Rect2(rect.position.x + 6, rect.end.y - 3, rect.size.x - 12, 2),
				LEVEL_TONES[index - 1], Color.TRANSPARENT, 1, 0)
		draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x, rect.position.y + 18),
			labels[index], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12 + cabinet.font_size_bonus,
			Color("f7ead0") if active else Color("4a3626"))

func _draw_rows() -> void:
	if rows.is_empty():
		list_rows.draw_string(cabinet.app.ui_theme.default_font, Vector2(LIST.position.x, LIST.position.y + 60),
			"这个档位暂时没有奖项", HORIZONTAL_ALIGNMENT_CENTER, LIST.size.x, 14, Color("6b533a"))
		return
	# 列表裁切：超出窗口的条目直接跳过，不创建节点。
	for index in range(rows.size()):
		var rect := row_rect(index)
		if not LIST.intersects(rect):
			continue
		_draw_row(index, rect)

func _draw_row(index: int, rect: Rect2) -> void:
	var entry: Dictionary = rows[index]
	var level := int(entry.level)
	var tone: Color = LEVEL_TONES[clampi(level - 1, 0, 4)]
	var seen: bool = int(entry.trigger_count) > 0
	var hovered := hover_row == index
	var fill: Color = Color("fdf6e4") if index % 2 == 0 else Color("f8efd9")
	if hovered:
		fill = Color("fffdf2")
	Cabinet.box(list_rows, rect, fill, Color("d3bb92"), 5, 1)
	# 等级色条 + 序号
	Cabinet.box(list_rows, Rect2(rect.position.x, rect.position.y + 1, 4, rect.size.y - 2), tone, Color.TRANSPARENT, 2, 0)
	list_rows.draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 12, rect.position.y + 19),
		"%02d" % int(entry.number), HORIZONTAL_ALIGNMENT_LEFT, 34, 11, Color("8a7358"))
	# 名称：未发现时压暗，但仍然显示正式名称（图鉴不是抽卡迷雾）。
	var name_color: Color = Color("3b2a1c") if seen else Color("7a6448")
	list_rows.draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 40, rect.position.y + 21),
		str(entry.name), HORIZONTAL_ALIGNMENT_LEFT, 250, 15 + cabinet.font_size_bonus, name_color)
	# 等级徽章：跟着名称的长度走，短名字不会拖出一大段空白。
	var name_width: float = cabinet.app.ui_theme.default_font.get_string_size(str(entry.name),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15 + cabinet.font_size_bonus).x
	var star_text := "★".repeat(clampi(level, 1, 5))
	var badge_w := maxf(28.0, cabinet.app.ui_theme.default_font.get_string_size(star_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 10.0)
	var badge := Rect2(rect.position.x + 44 + minf(name_width, 150.0), rect.position.y + 8, badge_w, 16)
	Cabinet.box(list_rows, badge, Color(tone, .18), Color(tone, .55), 4, 1)
	list_rows.draw_string(cabinet.app.ui_theme.default_font, Vector2(badge.position.x, badge.position.y + 12),
		star_text, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 9, tone.darkened(.35))
	# 规则：两行，宽度固定，不让长句子把行高撑开。
	list_rows.draw_multiline_string(cabinet.app.ui_theme.default_font,
		Vector2(rect.position.x + 40, rect.position.y + 39), str(entry.rule),
		HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 190, 11 + cabinet.font_size_bonus, 2, Color("5c4632"))
	# 触发次数
	var count := int(entry.trigger_count)
	var count_text := "×%d" % count if count > 0 else "未触发"
	list_rows.draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.end.x - 92, rect.position.y + 24),
		count_text, HORIZONTAL_ALIGNMENT_RIGHT, 62, 11, Color("8a5b23") if count > 0 else Color("9c8b74"))
	# 预览键
	var preview := preview_rect(index)
	var hover_preview_row := hover_preview == index
	Cabinet.plate(list_rows, preview, 5, .58 if hover_preview_row else .26)
	list_rows.draw_string(cabinet.app.ui_theme.default_font, Vector2(preview.position.x, preview.position.y + 16),
		"预览", HORIZONTAL_ALIGNMENT_CENTER, preview.size.x, 11,
		Color("fff4d8") if hover_preview_row else Color("e5d5b5"))
	if entry.get("central", false):
		list_rows.draw_string(cabinet.app.ui_theme.default_font, Vector2(rect.position.x + 150, rect.position.y + 21),
			"中央", HORIZONTAL_ALIGNMENT_LEFT, 40, 9, Color("a8792c"))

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
	# 三条抓握纹：让滑块看起来可以被拖动，而不只是一根指示条。
	var middle := thumb.get_center()
	for row in [-1, 0, 1]:
		Cabinet.line(self, Vector2(thumb.position.x + 2, middle.y + row * 3.0),
			Vector2(thumb.end.x - 2, middle.y + row * 3.0), Color(0.86, 0.76, 0.56, .55), 1.0)
