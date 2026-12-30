extends Node2D
## 田园泡泡龙的静态机柜：整块浅原木玩具 + 嵌入的鼠尾草绿台面 + 底栏三区结构。
##
## 只画不随玩法变化的东西（木框、凹槽、镶嵌面板、发射器底座、储珠杯、雕刻纹样）。
## 文字、泡泡、瞄准线、仪表数值全部由 s5_bubble_view 在画布上按实际像素绘制，
## 所以这里不持有字体，也不画任何会变的内容。
##
## 布局常量同时被表现层与入口层引用：改动这里等于改动整个窗口结构。

const Art = preload("res://scripts/garden_guard/s5_bubble_art.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")

const CANVAS := Vector2(480, 400)
const BODY := Rect2(2, 2, 476, 396)
const BODY_RADIUS := 17
const HEADER := Rect2(2, 2, 476, 44)
const HEADER_BOTTOM := 46.0
const RECESS := Rect2(38, 52, 404, 262)
const RECESS_RADIUS := 12
const BASE_TOP := 314.0
const STILE_LEFT := Rect2(2, 46, 36, 268)
const STILE_RIGHT := Rect2(442, 46, 36, 268)
const POCKET := Rect2(204, 306, 72, 60)
const POCKET_RADIUS := 12
const PIVOT := Vector2(240, 329)
const PEDESTAL := Rect2(222, 341, 36, 25)
const GAUGE_PANEL := Rect2(12, 322, 178, 68)
const SLOT_PANEL := Rect2(292, 322, 146, 68)
const SLOT_CUP := Vector2(322, 356)
const SLOT_CUP_RADIUS := 19.0
const PLATE := Rect2(204, 372, 72, 16)
const GRIP_PAD := Rect2(444, 366, 26, 26)

var draw_ms := 0.0

func _draw() -> void:
	var started := Time.get_ticks_usec()
	paint(self)
	draw_ms = snappedf((Time.get_ticks_usec() - started) / 1000.0, .01)

func paint(c: CanvasItem) -> void:
	var cabinet := Journal.texture("scene/bubble/bub_cabinet")
	if cabinet != null:
		paint_v2(c, cabinet)
		return
	body(c)
	recess(c)
	pocket(c)
	base_panels(c)
	launcher_base(c)
	carvings(c)
	outline(c)

## 小院手账 V2 静态机柜分层：池塘底 → 顶部花藤 → 浅原木外壳 → 顶栏/底栏静板。
## 动态元素（泡泡、炮台、豆、能量、铭牌、文字、工具栏与缩放手柄）全部在视图层叠加。
func paint_v2(c: CanvasItem, cabinet: Texture2D) -> void:
	var pond := Journal.texture("scene/bubble/bub_pond")
	if pond != null:
		c.draw_texture_rect(pond, RECESS, false)
	var vine := Journal.texture("scene/bubble/bub_vine_beam")
	if vine != null:
		# @2x 256×36 平铺带：缩 0.5 使逻辑周期保持 128×18 且像素不糊。
		c.draw_set_transform(RECESS.position, 0.0, Vector2(0.5, 0.5))
		c.draw_texture_rect(vine, Rect2(Vector2.ZERO, Vector2(RECESS.size.x * 2.0, 36.0)), true)
		c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect(cabinet, Rect2(Vector2.ZERO, CANVAS), false)
	var title_tag := Journal.texture("scene/bubble/bub_title_tag")
	if title_tag != null:
		c.draw_texture_rect(title_tag, Rect2(4, 3, 112, 44), false)
	var score_tex := Journal.texture("scene/bubble/bub_score_board")
	if score_tex != null:
		# Mirror the clean upper half of bub_score_board symmetrically so the bottom
		# rounded edge stays crisp (avoiding the baked-in full-width ledge at src y=39..43).
		Art.plate(c, Rect2(124, 7.0, 176, 36.5), 11, Color(0.46, 0.34, 0.19, 0.22))
		var src_half := Rect2(0, 1, score_tex.get_width(), 21)
		c.draw_texture_rect_region(score_tex, Rect2(122, 4, 180, 20), src_half)
		c.draw_set_transform(Vector2(122, 44), 0.0, Vector2(1.0, -1.0))
		c.draw_texture_rect_region(score_tex, Rect2(0, 0, 180, 20), src_half)
		c.draw_set_transform(Vector2.ZERO)
	var gauge := Journal.texture("scene/bubble/bub_gauge_panel")
	if gauge != null:
		c.draw_texture_rect(gauge, Rect2(10, 320, 182, 74), false)
	var slot := Journal.texture("scene/bubble/bub_slot_panel")
	if slot != null:
		c.draw_texture_rect(slot, Rect2(290, 320, 150, 74), false)

## 整块木料：顶栏横纹、底栏横纹、左右立梃竖纹，接缝处压一条暗线。
func body(c: CanvasItem) -> void:
	Art.plate(c, BODY, BODY_RADIUS, Art.WOOD)
	Art.grain_lines(c, HEADER, BODY, float(BODY_RADIUS), Art.WOOD, true, 11, 1.0, 0)
	Art.grain_lines(c, Rect2(2, BASE_TOP, 476, 398.0 - BASE_TOP), BODY, float(BODY_RADIUS),
		Art.WOOD, true, 23, 1.0, 1)
	Art.grain_lines(c, STILE_LEFT, BODY, float(BODY_RADIUS), Art.WOOD, false, 37, .85, 0)
	Art.grain_lines(c, STILE_RIGHT, BODY, float(BODY_RADIUS), Art.WOOD, false, 41, .85, 0)
	# 顶栏与底栏各有一道通长受光/压暗带，立梃靠内的一侧收暗。
	Art.band(c, HEADER, BODY_RADIUS, true, Color(1, 1, 1, .30), 5, 10.0)
	Art.band(c, HEADER, BODY_RADIUS, false, Color(Art.INK, .10), 4, 8.0)
	var base := Rect2(2, BASE_TOP, 476, 398.0 - BASE_TOP)
	Art.band(c, base, BODY_RADIUS, true, Color(1, 1, 1, .22), 4, 8.0)
	Art.band(c, base, BODY_RADIUS, false, Color(Art.INK, .12), 5, 12.0)
	for x: float in [STILE_LEFT.position.x, STILE_RIGHT.position.x]:
		for i in range(4):
			var edge: float = x + (STILE_LEFT.size.x - 1.0 - i) if x < 100.0 else x + 1.0 + i
			c.draw_line(Vector2(edge, HEADER_BOTTOM + 2), Vector2(edge, BASE_TOP - 2),
				Color(Art.INK, .05 * (4 - i)), 1.0, true)
	# 三条横缝：顶栏/立梃、底栏/立梃各一条，接缝处上亮下暗。
	for y in [HEADER_BOTTOM, BASE_TOP]:
		c.draw_line(Vector2(3, y - .5), Vector2(477, y - .5), Color(1, 1, 1, .35), 1.0, true)
		c.draw_line(Vector2(3, y + .5), Vector2(477, y + .5), Color(Art.GROOVE, .55), 1.0, true)

## 台面：木框内沿倒角 + 鼠尾草绿绒面 + 中心受光 + 四周压暗 + 内壁阴影。
func recess(c: CanvasItem) -> void:
	Art.bead(c, RECESS.grow(3.0), RECESS_RADIUS + 3, Art.WOOD_LIGHT, 3.0)
	Art.bead(c, RECESS.grow(4.5), RECESS_RADIUS + 4, Color(Art.WOOD_DEEP, .45), 1.0)
	Art.plate(c, RECESS, RECESS_RADIUS, Art.FELT)
	var clip := RECESS.grow(-3.0)
	var center := RECESS.get_center()
	Art.glow_in(c, center - Vector2(30, 46), 260.0, Color(1, 1, 1, .20), Color(1, 1, 1, 0), 1.0, clip)
	Art.glow_in(c, center, 330.0, Color(Art.INK, 0), Color(Art.INK, .13), 1.0, clip)
	Art.sink(c, RECESS, RECESS_RADIUS, 6)
	Art.bead(c, RECESS, RECESS_RADIUS, Color(Art.GROOVE, .55), 1.0)
	# 每两行一条极淡的分行线：给空白区一点结构，不干扰泡泡与瞄准线。
	for i in range(1, 4):
		var y := 74.0 + 62.35 * i - 18.0
		c.draw_line(Vector2(RECESS.position.x + 10, y), Vector2(RECESS.end.x - 10, y),
			Color(Art.FELT_EDGE, .22), 1.0, true)

## 发射槽：台面底部向下延伸的口袋，发射器转盘坐在里面。
## 口袋的侧壁从台面下沿开始画，避免在台面内部留下突兀的竖边。
func pocket(c: CanvasItem) -> void:
	Art.plate(c, POCKET, POCKET_RADIUS, Art.FELT)
	var clip := POCKET.grow(-3.0)
	Art.glow_in(c, POCKET.get_center(), 70.0, Color(Art.INK, 0), Color(Art.INK, .13), 1.0, clip)
	var edge := pocket_path(0.0)
	c.draw_polyline(pocket_path(3.0), Art.WOOD_LIGHT, 3.0, true)
	c.draw_polyline(pocket_path(4.5), Color(Art.WOOD_DEEP, .45), 1.0, true)
	c.draw_polyline(edge, Color(Art.GROOVE, .55), 1.0, true)
	# 口袋内壁：左侧压暗、右侧提亮，与台面同一套光。
	c.draw_polyline(pocket_path(-1.5), Color(Art.INK, .09), 2.0, true)

func pocket_path(grow: float) -> PackedVector2Array:
	var left := POCKET.position.x - grow
	var right := POCKET.end.x + grow
	var top := BASE_TOP
	var bottom := POCKET.end.y + grow
	var r := POCKET_RADIUS + grow
	var out := PackedVector2Array([Vector2(left, top), Vector2(left, bottom - r)])
	for i in range(1, 9):
		var a := PI - PI * .5 * float(i) / 8.0
		out.append(Vector2(left + r + cos(a) * r, bottom - r + sin(a) * r))
	for i in range(0, 9):
		var a := PI * .5 * (1.0 - float(i) / 8.0)
		out.append(Vector2(right - r + cos(a) * r, bottom - r + sin(a) * r))
	out.append(Vector2(right, top))
	return out

## 底栏三区：左侧仪表托盘、右侧储珠托盘与储珠杯、状态铭牌、缩放角垫。
func base_panels(c: CanvasItem) -> void:
	tray(c, GAUGE_PANEL, 10)
	c.draw_line(Vector2(GAUGE_PANEL.position.x + 8, GAUGE_PANEL.position.y + 35),
		Vector2(GAUGE_PANEL.end.x - 8, GAUGE_PANEL.position.y + 35), Color(Art.IVORY_DARK, .55), 1.0, true)
	tray(c, SLOT_PANEL, 10)
	# 储珠杯：一圈木沿 + 内凹的深色杯底，泡泡落进去有明确的承托关系。
	var cup := SLOT_CUP
	c.draw_circle(cup + Vector2(1.0, 1.8), SLOT_CUP_RADIUS + 2.4, Color(Art.INK, .18), true, -1, true)
	c.draw_circle(cup, SLOT_CUP_RADIUS + 2.0, Art.WOOD_DEEP, true, -1, true)
	c.draw_circle(cup - Vector2(.4, .6), SLOT_CUP_RADIUS + .6, Art.WOOD_LIGHT, true, -1, true)
	c.draw_circle(cup, SLOT_CUP_RADIUS - 1.4, Art.WOOD_DARK, true, -1, true)
	c.draw_circle(cup + Vector2(.6, 1.0), SLOT_CUP_RADIUS - 3.0, Art.WOOD_DEEP, true, -1, true)
	c.draw_arc(cup, SLOT_CUP_RADIUS - 1.6, PI * .12, PI * .62, 18, Color(1, 1, 1, .30), 1.2, true)
	c.draw_arc(cup, SLOT_CUP_RADIUS - 1.6, PI * 1.12, PI * 1.62, 18, Color(Art.INK, .18), 1.4, true)
	# 状态铭牌：一小块象牙牌，两端各一颗木钉。
	Art.plate(c, PLATE, 5, Art.IVORY)
	Art.bead(c, PLATE, 5, Color(Art.WOOD_DEEP, .70), 1.0)
	c.draw_line(PLATE.position + Vector2(5, 1.4), Vector2(PLATE.end.x - 5, PLATE.position.y + 1.4),
		Color(1, 1, 1, .55), 1.0, true)
	for x in [PLATE.position.x + 5.0, PLATE.end.x - 5.0]:
		c.draw_circle(Vector2(x, PLATE.get_center().y), 1.5, Art.WOOD_DARK, true, -1, true)
	# 缩放角垫：右下角一块内凹木垫，手柄画在里面。
	Art.plate(c, GRIP_PAD, 6, Art.WOOD_SHADE)
	Art.sink(c, GRIP_PAD, 6, 3)
	Art.bead(c, GRIP_PAD, 6, Color(Art.GROOVE, .50), 1.0)

func tray(c: CanvasItem, rect: Rect2, radius: int) -> void:
	Art.bead(c, rect.grow(2.0), radius + 2, Color(Art.WOOD_DEEP, .40), 1.0)
	Art.plate(c, rect, radius, Art.IVORY)
	Art.sink(c, rect, radius, 4)
	Art.bead(c, rect, radius, Color(Art.IVORY_DARK, .85), 1.0)

## 发射器底座：口袋里的木托 + 转盘轴环。转盘中心就是逻辑发射点。
func launcher_base(c: CanvasItem) -> void:
	var shadow := PackedVector2Array([
		PEDESTAL.position + Vector2(3, 4), Vector2(PEDESTAL.end.x + 2, PEDESTAL.position.y + 4),
		PEDESTAL.end + Vector2(2, 3), Vector2(PEDESTAL.position.x + 1, PEDESTAL.end.y + 3)])
	c.draw_colored_polygon(shadow, Color(Art.INK, .20))
	var block := PackedVector2Array([
		PEDESTAL.position + Vector2(4, 0), Vector2(PEDESTAL.end.x - 4, PEDESTAL.position.y),
		PEDESTAL.end, Vector2(PEDESTAL.position.x, PEDESTAL.end.y)])
	Art.solid(c, block, Art.WOOD_SHADE, Art.WOOD_LIGHT, Art.WOOD_DEEP, 1.2)
	c.draw_line(PEDESTAL.position + Vector2(4, 2.0), Vector2(PEDESTAL.end.x - 4, PEDESTAL.position.y + 2.0),
		Color(1, 1, 1, .40), 1.0, true)
	for x in [PEDESTAL.position.x + 6.0, PEDESTAL.end.x - 6.0]:
		Art.screw(c, Vector2(x, PEDESTAL.end.y - 6.0), 1.9, Art.WOOD_DARK)
	# 轴环：外圈压暗、内圈受光，中心留给当前泡泡。
	c.draw_circle(PIVOT + Vector2(1.0, 2.0), 21.0, Color(Art.INK, .22), true, -1, true)
	c.draw_circle(PIVOT, 20.5, Art.WOOD_DEEP, true, -1, true)
	c.draw_circle(PIVOT - Vector2(.4, .6), 19.0, Art.WOOD_DARK, true, -1, true)
	c.draw_circle(PIVOT - Vector2(.8, 1.0), 17.6, Art.WOOD_LIGHT, true, -1, true)
	c.draw_arc(PIVOT, 18.8, PI * 1.05, PI * 1.65, 18, Color(1, 1, 1, .50), 1.3, true)
	c.draw_arc(PIVOT, 18.8, PI * .05, PI * .55, 18, Color(Art.INK, .16), 1.6, true)
	c.draw_circle(PIVOT, 15.2, Color(Art.FELT_EDGE, .95), true, -1, true)
	c.draw_circle(PIVOT + Vector2(.8, 1.2), 14.0, Color(Art.INK, .30), true, -1, true)

## 左右立梃上的浅浮雕叶枝：同色系压暗 + 一条受光边，像刻进木头里。
## 叶片互生、茎微弯，避免变成一串整齐的短线纹样。
func carvings(c: CanvasItem) -> void:
	for side: float in [-1.0, 1.0]:
		var x := 20.0 if side < 0.0 else 460.0
		var base := Vector2(x, 300.0)
		var height := 84.0
		var stem := PackedVector2Array()
		var lit := PackedVector2Array()
		for i in range(13):
			var t := float(i) / 12.0
			var p := base + Vector2(sin(t * 2.4) * 2.6 * side, -height * t)
			stem.append(p)
			lit.append(p + Vector2(.6, .8))
		c.draw_polyline(lit, Color(1, 1, 1, .26), 1.0, true)
		c.draw_polyline(stem, Color(Art.WOOD_DEEP, .42), 1.1, true)
		for i in range(6):
			var t := .14 + i * .13
			var node := base + Vector2(sin(t * 2.4) * 2.6 * side, -height * t)
			var leaf_side := -1.0 if i % 2 == 0 else 1.0
			var reach := 13.0 - i * 1.5
			var tip := node + Vector2(leaf_side * reach * .80, -reach * .58)
			Art.leaf(c, node + Vector2(.5, .7), tip + Vector2(.5, .7), 3.4 - i * .22,
				Color(1, 1, 1, .20), Color(1, 1, 1, 0))
			Art.leaf(c, node, tip, 3.4 - i * .22, Color(Art.WOOD_DEEP, .28), Color(Art.WOOD_DEEP, .38))
		var top := stem[-1]
		Art.leaf(c, top + Vector2(.5, .7), top + Vector2(.5, -10.3), 3.0, Color(1, 1, 1, .20), Color(1, 1, 1, 0))
		Art.leaf(c, top, top + Vector2(0, -11), 3.0, Color(Art.WOOD_DEEP, .28), Color(Art.WOOD_DEEP, .38))

## 窗口最外沿：一条压暗线 + 一条内缩受光线，圆角处不漏底。
func outline(c: CanvasItem) -> void:
	Art.bead(c, BODY.grow(-.5), BODY_RADIUS, Color(Art.GROOVE, .55), 1.0)
	Art.bead(c, BODY.grow(-2.0), BODY_RADIUS - 2, Color(1, 1, 1, .26), 1.0)
