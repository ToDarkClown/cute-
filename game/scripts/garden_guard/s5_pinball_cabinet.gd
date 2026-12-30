extends Node2D
## 花园弹珠台的静态机台：木制机柜、彩绘台面、黄铜轨道、机械底座、控制台。
##
## 只在进入时绘制一次（由 view 烘进设备分辨率的纹理）。
## 这里不画任何文字：文字全部由 view 的覆盖层按实际像素重画，保证清晰且跟随字号设置。

const Layout = preload("res://scripts/garden_guard/s5_pinball_layout.gd")
const Art = preload("res://scripts/garden_guard/s5_pinball_art.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
const Craft = preload("res://scripts/garden_guard/s8_craft_frame.gd")

const FIELD := Rect2(94, 55, 284, 289)
const BED := Rect2(82, 44, 302, 308)
const DECK := Rect2(4, 352, 472, 44)
const LEFT_PANEL := Rect2(10, 55, 76, 290)
const RIGHT_PANEL := Rect2(386, 55, 84, 290)
const SCORE_WINDOW := Rect2(146, 8, 86, 36)
const COIN_WINDOW := Rect2(238, 8, 88, 36)
const NAME_PLATE := Rect2(12, 8, 130, 36)
const BALLS_WINDOW := Rect2(386, 152, 84, 68)
const MULT_WINDOW := Rect2(386, 55, 84, 92)
const BACKGLASS := Rect2(9, 4, 462, 44)
const CROP_SHELF := Rect2(169, 59, 104, 29)
const DECK_TRAY := Rect2(8, 355, 464, 33)
## 右下角的缩放手柄位：与 s5_app.gd 的 place_arcade_resize_grip() 保持一致。
const GRIP_PAD := Rect2(442, 358, 26, 26)
const KEY_TRAY := Rect2(306, 356, 132, 31)
const LANE := Rect2(345, 98, 27, 250)

var font: Font
var draw_ms := 0.0

func _ready() -> void:
	show_behind_parent = true

const CLASSIC_VELVET := false

func _draw() -> void:
	var started := Time.get_ticks_usec()
	var shell := Journal.texture("scene/pinball/pin_cabinet_shell")
	if not CLASSIC_VELVET and shell != null:
		paint_v2(shell)
	else:
		# Deep Forest-Emerald Velvet + Walnut & Brass heirloom cabinet (high contrast for steel ball & lit inserts).
		cabinet()
		backglass()
		side_panels()
		bed()
		paint_field()
		path_art()
		creek_art()
		printed_motifs()
		floor_inserts()
		planters()
		crop_shelf()
		rails()
		slings()
		bridge()
		cave_base()
		device_mounts()
		shooter_lane()
		drain_mouth()
		apron()
	draw_ms = snappedf((Time.get_ticks_usec() - started) / 1000.0, .01)

## Recessed brass sockets on the velvet floor for Multiplier Fan, Ball Save shield, and directional arrows.
func floor_inserts() -> void:
	# 2X-5X Multiplier Fan sockets
	var fan_center := Vector2(222, 260)
	for i in range(4):
		var ang := lerpf(-2.22, -0.92, float(i) / 3.0)
		var p := fan_center + Vector2.from_angle(ang) * 26.0
		draw_circle(p, 7.2, Art.BRASS_DARK, true, -1, true)
		draw_circle(p, 6.2, Color("17281e"), true, -1, true)
	# Center Ball Save emerald sprout shield socket
	var shield_p := Vector2(222, 294)
	draw_circle(shield_p, 9.5, Art.BRASS_DARK, true, -1, true)
	draw_circle(shield_p, 8.2, Color("15241b"), true, -1, true)
	draw_arc(shield_p, 8.8, 0.0, TAU, 20, Color(Art.BRASS, .75), 1.0, true)
	# Backlit directional arrow wells pointing to major shots
	for arrow in [[Vector2(130, 224), -1.78], [Vector2(148, 174), -2.25], [Vector2(222, 102), -1.57], [Vector2(274, 214), -0.42]]:
		var ap: Vector2 = arrow[0]
		var rot: float = arrow[1]
		var dir := Vector2.from_angle(rot)
		var perp := Vector2(-dir.y, dir.x)
		var tri := PackedVector2Array([ap + dir * 7.5, ap - dir * 5.0 + perp * 5.5, ap - dir * 5.0 - perp * 5.5])
		draw_colored_polygon(tri, Color("17271d"))
		draw_polyline(Art.open(tri), Color(Art.BRASS_DARK, .85), 1.0, true)

## 方案 B 重构版静态机台：暖蜂蜜柚木三层工艺外壳 → 中心花圃球道 → 顶栏双奶纸凹槽表 → 左右暖羊皮纸机关侧板 → 巴洛克香槟金包角。
func paint_v2(_shell: Texture2D) -> void:
	var outer := Rect2(0, 0, 480, 400)
	Craft.draw_teak_shell(self, outer, 14.0, 4.5, true)
	# 中心玩法区保持原彩绘花圃球道不变，外周做嵌入式舞台木唇景深槽
	var field := Journal.texture("scene/pinball/pin_field")
	if field != null:
		draw_texture_rect(field, FIELD, false)
	var bridge_under := Journal.texture("scene/pinball/pin_bridge_under")
	if bridge_under != null:
		draw_texture_rect(bridge_under, Rect2(109, 87, 206, 132), false)
	Craft.draw_stage_well(self, FIELD, 8.0)
	# 顶栏：左侧工艺徽章金托 + 居中暖羊皮纸得分窗 + 预计金币/档位窗（右端留给 ? 与 4 枚系统铜钮）
	Craft.draw_medallion(self, Rect2(14, 12, 28, 28), 7.0)
	var badge := Journal.texture("scene/pinball/pin_badge_sprout")
	if badge != null:
		draw_texture_rect(badge, Rect2(17, 15, 22, 22), false)
	Craft.draw_enamel_well(self, SCORE_WINDOW, 8.0, "parchment")
	Craft.draw_enamel_well(self, COIN_WINDOW, 8.0, "parchment")
	# 左右侧板：与弹珠台温暖草地协调的嵌入式奶油羊皮纸工艺面板 + 细金分隔线
	Craft.draw_enamel_well(self, LEFT_PANEL, 9.0, "parchment")
	draw_line(Vector2(LEFT_PANEL.position.x + 8.0, 162.0), Vector2(LEFT_PANEL.end.x - 8.0, 162.0), Color("c9a46d", 0.72), 1.0, true)
	draw_line(Vector2(LEFT_PANEL.position.x + 8.0, 163.0), Vector2(LEFT_PANEL.end.x - 8.0, 163.0), Color(1.0, 0.99, 0.94, 0.65), 1.0, true)
	Craft.draw_enamel_well(self, RIGHT_PANEL, 9.0, "parchment")
	for div_y in [150.0, 224.0]:
		draw_line(Vector2(RIGHT_PANEL.position.x + 8.0, div_y), Vector2(RIGHT_PANEL.end.x - 8.0, div_y), Color("c9a46d", 0.72), 1.0, true)
		draw_line(Vector2(RIGHT_PANEL.position.x + 8.0, div_y + 1.0), Vector2(RIGHT_PANEL.end.x - 8.0, div_y + 1.0), Color(1.0, 0.99, 0.94, 0.65), 1.0, true)
	# 底部触控台微凹托盘 + 右下角缩放手柄位细框
	Craft.draw_round_stroke(self, Rect2(9, 350, 429, 41), 11.0, Color(Craft.OAK_DARK, 0.24), 1.1)
	Craft.draw_corners(self, outer, "baroque", 16.5, 2.0)

# ---------------------------------------------------------------- 机柜

func cabinet() -> void:
	# 柜体：一整块深胡桃，外沿一圈压暗、内沿一圈受光，四角铜包。
	Art.plate(self, Rect2(3.2, 3.2, 473.6, 393.6), 16, Art.WALNUT_DARK)
	Art.plate(self, Rect2(5.0, 5.0, 470.0, 390.0), 14, Art.WALNUT)
	Art.wood(self, Rect2(7.0, 7.0, 466.0, 386.0), Art.WALNUT_WARM, true, 3311, .85)
	# 台面一圈很淡的受光，说明这是从左上照下来的一块平面。
	Art.plate(self, Rect2(7.0, 7.0, 466.0, 386.0), 13, Color(0, 0, 0, 0), Color(Art.CREAM, .10), 1)
	for i in range(3):
		draw_line(Vector2(12, 9.2 + i * 1.2), Vector2(468, 9.2 + i * 1.2),
			Color(Art.CREAM, .05 - i * .014), 1.0, true)
	# 内台面：稍亮一层，和柜体分开。
	Art.plate(self, Rect2(9, 9, 462, 382), 11, Color(Art.WALNUT_WARM, .55))
	# 四角铜包：顺着圆角走一段包边，不是贴在角上的三角片。
	for corner in [[Vector2(19, 19), PI, PI * 1.5], [Vector2(461, 19), PI * 1.5, TAU],
			[Vector2(19, 379), PI * .5, PI], [Vector2(461, 379), 0.0, PI * .5]]:
		var c: Vector2 = corner[0]
		draw_arc(c, 13.0, corner[1], corner[2], 14, Color(Art.INK, .55), 8.4, true)
		draw_arc(c, 13.0, corner[1], corner[2], 14, Art.BRASS_DARK, 7.2, true)
		draw_arc(c, 12.6, corner[1] + .12, corner[2] - .06, 14, Art.BRASS, 5.6, true)
		draw_arc(c, 9.6, corner[1] + .3, corner[2] - .2, 12, Color(Art.BRASS_LIGHT, .75), 1.1, true)
		var mid := c + Vector2.from_angle((corner[1] + corner[2]) * .5) * 13.0
		Art.screw(self, mid, 1.9)
	# 柜体与台面之间的分缝。
	Art.bead(self, Rect2(9, 9, 462, 382), 11, Color(Art.INK, .45), 1.0)

func backglass() -> void:
	# 顶部仪表：一整块深绿玻璃，三道细铜线分格，没有厚金框。
	Art.plate(self, Rect2(BACKGLASS.position + Vector2(0, 3), BACKGLASS.size), 9, Color(Art.INK, .40))
	Art.bevel(self, BACKGLASS, 8, Color("1d3125"), Color(Art.CREAM, .12), Color(Art.INK, .70), 1.2)
	draw_rect(BACKGLASS.grow(-1.2), Color("1a2c21"))
	# 玻璃反光：左上角一条很淡的斜光，横跨整块仪表。
	for i in range(7):
		var alpha := .030 - i * .0035
		draw_line(Vector2(16 + i, 8), Vector2(120 + i * 2, 44), Color(Art.CREAM, alpha), 3.4, true)
	# 分格线：极细，只在玻璃上刻一道。
	for x in [180.0, 328.0, 400.0]:
		draw_line(Vector2(x, 10), Vector2(x, 42), Color(Art.BRASS_DARK, .85), 1.0, true)
		draw_line(Vector2(x + 1, 10), Vector2(x + 1, 42), Color(Art.CREAM, .07), 1.0, true)
	Art.bead(self, BACKGLASS.grow(-3), 6, Color(Art.BRASS_DARK, .75), 1.0)
	# 铭牌底：一块奶油珐琅，压得比玻璃低一点。
	var plate := NAME_PLATE.grow(-1)
	Art.plate(self, plate, 5, Color("d9c7a1"))
	Art.wood(self, plate.grow(-1.5), Color("d9c7a1"), true, 41, .12)
	draw_rect(Rect2(plate.position + Vector2(1.5, 1.2), Vector2(plate.size.x - 3, 1.4)),
		Color("fff8e4", .65))
	draw_rect(Rect2(plate.position + Vector2(1.5, plate.size.y - 2.6), Vector2(plate.size.x - 3, 1.6)),
		Color("a98d5c", .45))
	Art.bead(self, plate.grow(-1), 4, Color("8d6f42", .55), 1.0)
	# 得分窗 / 球位 / 倍率：只有细铜线，没有再套一层粗框。
	for rect in [SCORE_WINDOW, BALLS_WINDOW, MULT_WINDOW]:
		Art.bead(self, rect.grow(-1.5), 4, Color(Art.BRASS_DARK, .80), 1.0)
		Art.bead(self, rect.grow(-2.6), 3, Color(Art.CREAM, .05), 1.0)
	# 得分窗里的横线只做很淡的玻璃刻度，不做成电线杆。
	for i in range(6):
		draw_line(Vector2(SCORE_WINDOW.position.x + 6 + i * 26, SCORE_WINDOW.position.y + 4),
			Vector2(SCORE_WINDOW.position.x + 6 + i * 26, SCORE_WINDOW.position.y + SCORE_WINDOW.size.y - 4),
			Color(Art.CREAM, .035), 1.0, true)
	# 球位凹槽：一条浅槽，钢珠落在里面。
	var track := Rect2(BALLS_WINDOW.position + Vector2(6, 20), Vector2(BALLS_WINDOW.size.x - 12, 12))
	Art.plate(self, track, 6, Color("14231a"))
	draw_line(track.position + Vector2(3, 1.2), track.position + Vector2(track.size.x - 3, 1.2),
		Color(Art.INK, .55), 1.2, true)
	draw_line(track.position + Vector2(3, track.size.y - 1), track.position + Vector2(track.size.x - 3, track.size.y - 1),
		Color(Art.CREAM, .10), 1.0, true)
	# 倍率窗内的凹面。
	Art.plate(self, MULT_WINDOW.grow(-5), 4, Color("182a1f"))

# ---------------------------------------------------------------- 侧面板

func side_panels() -> void:
	for rect in [LEFT_PANEL, RIGHT_PANEL]:
		# 印在木板上的深绿说明牌：细铜线收边，不是贴上去的卡片。
		Art.plate(self, Rect2(rect.position + Vector2(0, 2.4), rect.size), 8, Color(Art.INK, .32))
		Art.bevel(self, rect, 7, Color("22392b"), Color(Art.CREAM, .09), Color(Art.INK, .55), 1.1)
		draw_rect(rect.grow(-1.4), Color("1e3327"))
		Art.bead(self, rect.grow(-3.2), 5, Color(Art.BRASS_DARK, .80), 1.0)
		# 板面受光：左上淡、右下暗。
		draw_line(rect.position + Vector2(4, 3.2), rect.position + Vector2(rect.size.x - 4, 3.2),
			Color(Art.CREAM, .06), 1.2, true)
	# 左板：标题下的分隔。
	draw_line(Vector2(LEFT_PANEL.position.x + 6, 82), Vector2(LEFT_PANEL.position.x + LEFT_PANEL.size.x - 6, 82),
		Color(Art.BRASS_DARK, .75), 1.0, true)
	# 右板：三段之间的细铜线。
	for y in [83.0, 196.0]:
		draw_line(Vector2(RIGHT_PANEL.position.x + 8, y),
			Vector2(RIGHT_PANEL.position.x + RIGHT_PANEL.size.x - 8, y),
			Color(Art.BRASS_DARK, .70), 1.0, true)
		draw_line(Vector2(RIGHT_PANEL.position.x + 8, y + 1),
			Vector2(RIGHT_PANEL.position.x + RIGHT_PANEL.size.x - 8, y + 1),
			Color(Art.CREAM, .06), 1.0, true)
	# 右板：完成计数窗与操作提示牌。
	Art.plate(self, Rect2(391, 88, 76, 32), 5, Color("16261c"))
	Art.bead(self, Rect2(391, 88, 76, 32), 5, Color(Art.BRASS_DARK, .85), 1.0)
	Art.plate(self, Rect2(390, 232, 78, 62), 6, Color(Art.INK, .34))
	Art.bead(self, Rect2(390, 232, 78, 62), 6, Color(Art.BRASS_DARK, .80), 1.0)

# ---------------------------------------------------------------- 台面

func bed() -> void:
	# 床板：一块枫木，四边铣出斜面，中间才是彩绘盘面。
	draw_rect(Rect2(BED.position + Vector2(4, 6), BED.size), Color(Art.INK, .34))
	Art.bevel(self, BED, 10, Art.MAPLE, Color(Art.MAPLE_LIGHT, .70), Color(Art.WALNUT_DARK, .95), 1.6)
	Art.wood(self, BED.grow(-4), Art.MAPLE, true, 77, .55)
	Art.bead(self, BED.grow(-5.6), 7, Color(Art.WALNUT_DARK, .45), 1.0)
	# 铜沿：两道细线，不压厚重的金边。
	Art.bead(self, FIELD.grow(3.4), 7, Color(Art.BRASS_DARK, .95), 1.7)
	Art.bead(self, FIELD.grow(1.9), 7, Color(Art.BRASS_LIGHT, .80), .9)
	# 盘面是凹进去的：上沿与左沿压暗，下沿与右沿提亮。
	for i in range(3):
		draw_line(Vector2(FIELD.position.x + 2, FIELD.position.y + 1 + i * 1.2),
			Vector2(FIELD.position.x + FIELD.size.x - 2, FIELD.position.y + 1 + i * 1.2),
			Color(Art.INK, .22 - i * .06), 1.2, true)
		draw_line(Vector2(FIELD.position.x + 1 + i * 1.2, FIELD.position.y + 2),
			Vector2(FIELD.position.x + 1 + i * 1.2, FIELD.position.y + FIELD.size.y - 2),
			Color(Art.INK, .20 - i * .05), 1.2, true)
	draw_line(Vector2(FIELD.position.x + 2, FIELD.position.y + FIELD.size.y - 1.4),
		Vector2(FIELD.position.x + FIELD.size.x - 2, FIELD.position.y + FIELD.size.y - 1.4),
		Color(Art.CREAM, .10), 1.2, true)

func paint_field() -> void:
	Art.plate(self, FIELD, 6, Color("37543c"))
	# 中央受光、四周压暗：两张缓变纹理，替代一圈圈叠色。
	Art.glow_in(self, Vector2(206, 136), 208, Color("7f9f72", .34), Color("7f9f72", 0), 1.05, FIELD)
	# 大面积的冷暖起伏：几块很淡的色斑，让草地像刷出来的，不是填色。
	Art.glow_in(self, Vector2(146, 296), 84, Color("4f7a58", .26), Color("4f7a58", 0), 1.1, FIELD)
	Art.glow_in(self, Vector2(318, 286), 92, Color("22382a", .30), Color("22382a", 0), 1.1, FIELD)
	Art.glow_in(self, Vector2(318, 120), 74, Color("6f9068", .20), Color("6f9068", 0), 1.1, FIELD)
	Art.glow_in(self, Vector2(128, 122), 66, Color("22382a", .22), Color("22382a", 0), 1.1, FIELD)
	Art.glow_in(self, Vector2(222, 176), 128, Color("c8b98a", .10), Color("c8b98a", 0), 1.2, FIELD)
	Art.glow_in(self, FIELD.get_center() + Vector2(10, 8), 224, Color(Art.FIELD_DARK, 0),
		Color(Art.FIELD_DARK, .52), 1.0, FIELD)
	# 盘面本身的布面质感：极淡的斜向刷痕，只提供方向，不制造噪点。
	var rng := RandomNumberGenerator.new()
	rng.seed = 6104
	for i in range(64):
		var p := Vector2(rng.randf_range(FIELD.position.x + 6, FIELD.position.x + FIELD.size.x - 6),
			rng.randf_range(FIELD.position.y + 6, FIELD.position.y + FIELD.size.y - 6))
		var length := rng.randf_range(7.0, 18.0)
		draw_line(p, p + Vector2(length, rng.randf_range(-1.0, 1.0)),
			Color("7d9a6c" if i % 3 else Art.FIELD_DARK, rng.randf_range(.035, .065)), 1.0, true)
	# 割草纹：横向明暗带，很淡，只给台面一个方向感。
	for i in range(4):
		var y := FIELD.position.y + 14 + i * 70.0
		draw_rect(Rect2(FIELD.position.x + 6, y, FIELD.size.x - 12, 34), Color("7fa06c", .028))
		draw_line(Vector2(FIELD.position.x + 8, y + 34), Vector2(FIELD.position.x + FIELD.size.x - 8, y + 34),
			Color(Art.FIELD_DARK, .05), 1.0, true)
	# 地形等高线：两道很淡的弧线，让空场读成一片坡地，而不是一块色。
	for i in range(2):
		var y0 := FIELD.position.y + 176.0 + i * 44.0
		var band := PackedVector2Array()
		for k in range(17):
			var t := k / 16.0
			var x := lerpf(FIELD.position.x + 4, FIELD.position.x + FIELD.size.x - 4, t)
			band.append(Vector2(x, y0 + sin(t * PI) * (13.0 + i * 6.0)))
		draw_polyline(band, Color(Art.FIELD_DARK, .10 - i * .03), 1.4, true)
		var band2 := PackedVector2Array()
		for vertex in band:
			band2.append(vertex + Vector2(0, -1.4))
		draw_polyline(band2, Color("86a271", .07), 1.0, true)
	# 印刷边框：两道细线，像丝网印上去的。
	Art.bead(self, FIELD.grow(-5), 5, Color(Art.CREAM, .18), 1.0)
	Art.bead(self, FIELD.grow(-8.5), 4, Color(Art.CREAM, .08), 1.0)

## 石板小径：从回收口通到花圃下沿。画成一条铺装带，而不是散落的石子。
func path_art() -> void:
	var curve := PackedVector2Array([Vector2(226, 332), Vector2(230, 304), Vector2(214, 276),
		Vector2(204, 256), Vector2(204, 240)])
	var rng := RandomNumberGenerator.new()
	rng.seed = 4412
	# 铺装带：比石子宽一点、浅一点，先铺底再放石板。
	draw_colored_polygon(_ribbon(curve, 11.4), Color(Art.PATH_DARK, .20))
	draw_colored_polygon(_ribbon(curve, 9.2), Color(Art.PATH, .22))
	for i in range(10):
		var t := (i + .5) / 10.0
		var p := _curve_point(curve, t)
		var style := rng.randf()
		var radius := rng.randf_range(3.8, 5.0)
		var stone := PackedVector2Array()
		var spin := rng.randf() * TAU
		for k in range(6):
			var angle := spin + k * TAU / 6.0
			var reach := radius * (1.0 + rng.randf_range(-.14, .14))
			stone.append(p + Vector2.from_angle(angle) * reach + Vector2(rng.randf_range(-3.0, 3.0), 0) * .8)
		# 接触阴影：贴在下沿，不浮。
		var shade := PackedVector2Array()
		for vertex in stone:
			shade.append(vertex + Vector2(.8, 1.5))
		draw_colored_polygon(shade, Color(Art.INK, .18))
		draw_colored_polygon(stone, Color("837f68", .88) if style > .4 else Color("75725c", .88))
		var lit := PackedVector2Array()
		for vertex in stone:
			lit.append(vertex + Vector2(-.4, -.7))
		draw_polyline(Art.open(lit), Color(Art.PATH_LIGHT, .45), .8, true)
	# 回收口前的铺装场：半圆形的石板地，兜住下半场的构图。
	var court_center := Vector2(222, 334)
	for i in range(9):
		var angle := PI + PI * (i + .5) / 9.0
		var p := court_center + Vector2(cos(angle) * 34.0, sin(angle) * 15.0)
		var stone := PackedVector2Array()
		for k in range(6):
			var a := k * TAU / 6.0 + i * .3
			stone.append(p + Vector2(cos(a) * 6.6, sin(a) * 4.6))
		draw_colored_polygon(stone, Color("7c7961", .55))
		draw_polyline(Art.open(stone), Color(Art.CREAM, .10), .8, true)
	# 外道：底部两侧导轨之间的通道压暗，让下半场有明暗层次。
	for path in [Layout.WALLS[5], Layout.WALLS[6]]:
		var lane := PackedVector2Array()
		for i in range(path.size()):
			lane.append(path[i])
		draw_polyline(lane, Color(Art.FIELD_DARK, .16), 16.0, true)
	# 台面下缘的大叶：两片，长在角落里，不进入操作区。
	for spec in [[Vector2(112, 340), -1.34, 34.0], [Vector2(360, 338), -1.80, 34.0],
			[Vector2(104, 246), -1.45, 22.0], [Vector2(366, 250), -1.70, 22.0]]:
		var origin: Vector2 = spec[0]
		var angle: float = spec[1]
		var reach: float = spec[2]
		var leaf := Art.leaf_shape(origin, origin + Vector2.from_angle(angle) * reach, 7.6, 12)
		draw_colored_polygon(leaf, Color("4f7440", .34))
		draw_polyline(Art.open(leaf), Color("cfe0b0", .10), 1.0, true)
		draw_line(origin, origin + Vector2.from_angle(angle) * (reach * .82), Color("cfe0b0", .09), 1.0, true)
	# 下半场保持安静：只留石径与两侧大叶，不再加小图案。
	# 石缝里的小草：只补三处。
	for i in range(3):
		var p := _curve_point(curve, .2 + i * .3) + Vector2(-9.0, 0)
		for n in range(2):
			draw_line(p + Vector2(n * 2.4, 0), p + Vector2(n * 2.4 - 1.2, -3.6), Color("6f8b48", .28), 1.0, true)

func _curve_point(points: PackedVector2Array, t: float) -> Vector2:
	if points.size() < 2:
		return Vector2.ZERO
	var along := clampf(t, 0.0, 1.0) * (points.size() - 1)
	var index := mini(int(floor(along)), points.size() - 2)
	return points[index].lerp(points[index + 1], along - index)

func _ribbon(path: PackedVector2Array, half: float) -> PackedVector2Array:
	var left := Art.offset_path(path, half, true)
	var right := Art.offset_path(path, -half, true)
	var out := left
	for i in range(right.size() - 1, -1, -1):
		out.append(right[i])
	return out

## 小溪与水塘：从左上流下，在水车下面汇成一个小塘。
func creek_art() -> void:
	var creek := PackedVector2Array([Vector2(107, 60), Vector2(108, 88), Vector2(113, 116),
		Vector2(120, 140), Vector2(128, 156)])
	var rng := RandomNumberGenerator.new()
	rng.seed = 771
	# 岸：一层压暗的湿土，把水面和草地分开。
	draw_colored_polygon(_ribbon(creek, 11.4), Color(Art.INK, .25))
	draw_colored_polygon(_ribbon(creek, 9.8), Color("4a5335"))
	draw_colored_polygon(_ribbon(creek, 8.4), Color("3f6b60"))
	draw_colored_polygon(_ribbon(creek, 5.4), Color("55887b"))
	# 水塘。
	var pond := Vector2(133, 167)
	draw_circle(pond + Vector2(1.4, 2.6), 20.4, Color(Art.INK, .22), true, -1, true)
	draw_circle(pond, 19.4, Color("4a5335"), true, -1, true)
	draw_circle(pond, 17.6, Color("3f6b60"), true, -1, true)
	draw_circle(pond - Vector2(1.6, 2.2), 12.4, Color("55887b", .75), true, -1, true)
	# 水面反光：三两道横向短线。
	for i in range(8):
		var t := i / 7.0
		var p := creek[0].lerp(creek[creek.size() - 1], t) + Vector2(rng.randf_range(-2.0, 2.0), 0)
		draw_line(p, p + Vector2(rng.randf_range(2.4, 5.0), rng.randf_range(-.4, .4)),
			Color("c4e4d6", .40), 1.0, true)
	for i in range(5):
		var p := pond + Vector2(rng.randf_range(-9, 9), rng.randf_range(-7, 7))
		draw_line(p, p + Vector2(rng.randf_range(3, 7), 0), Color("c9e6da", .32), 1.0, true)
	# 岸边石块：大小分明，只放 6 块。
	for i in range(6):
		var t := (i + .5) / 6.0
		var base := _curve_point(creek, t)
		var side := -1.0 if i % 2 else 1.0
		var p := base + Vector2(side * 11.0, rng.randf_range(-2, 2))
		var radius := rng.randf_range(2.0, 2.9)
		draw_circle(p + Vector2(.8, 1.4), radius, Color(Art.INK, .25), true, -1, true)
		draw_circle(p, radius, Color("7a7a64"), true, -1, true)
		draw_circle(p - Vector2(.5, .7), radius * .62, Color("999a80"), true, -1, true)
	# 香蒲：水边三丛，细长，不抢戏。
	for p: Vector2 in [Vector2(100, 96), Vector2(110, 126), Vector2(148, 164)]:
		for n in range(3):
			var base: Vector2 = p + Vector2((n - 1) * 2.6, 0)
			draw_line(base, base + Vector2(-1.6 + n * 1.6, -9.0), Color("5f7f46", .62), 1.2, true)
		draw_line(p + Vector2(0, -2), p + Vector2(.6, -11), Color("7d9a58", .75), 1.4, true)
		draw_circle(p + Vector2(.6, -11.6), 1.5, Color("8a6b3c"), true, -1, true)

func printed_motifs() -> void:
	# 压印在漆面下的叶片：只在上方两角各留一组，下半场交给大叶丛。
	for spec in [[Vector2(104, 76), -1.95], [Vector2(360, 80), -1.20]]:
		var origin: Vector2 = spec[0]
		var base_angle: float = spec[1]
		for k in range(3):
			var angle := base_angle + (k - 1) * .40
			var reach := 15.0 - k * 2.0
			var leaf := Art.leaf_shape(origin, origin + Vector2.from_angle(angle) * reach, 4.8, 9)
			draw_colored_polygon(leaf, Color("7aa364", .30))
			draw_polyline(Art.open(leaf), Color("cfe0b0", .10), .8, true)
			draw_line(origin, origin + Vector2.from_angle(angle) * (reach * .84), Color("cfe0b0", .09), .9, true)

## 花圃：画在台面上的椭圆花床，三台花朵碰撞器就装在里面。
func planters() -> void:
	var center := Vector2(222, 167)
	var rx := 62.0
	var ry := 47.0
	# 花床的接触阴影：只在右下，说明它是画在台面上的浅浮雕。
	var shade := PackedVector2Array()
	for vertex in Art.ellipse(center, rx + 2.0, ry + 2.0, 64):
		shade.append(vertex + Vector2(2.2, 3.4))
	draw_colored_polygon(shade, Color(Art.INK, .18))
	# 圃沿：一圈砌起来的石块，一块一块画，不是一条描边。
	for i in range(15):
		var a0 := TAU * i / 15.0
		var a1 := TAU * (i + 1) / 15.0 - .022
		var block := PackedVector2Array()
		for k in range(4):
			var a := lerpf(a0, a1, k / 3.0)
			block.append(center + Vector2(cos(a) * (rx + 1.4), sin(a) * (ry + 1.2)))
		for k in range(3, -1, -1):
			var a := lerpf(a0, a1, k / 3.0)
			block.append(center + Vector2(cos(a) * (rx - 2.6), sin(a) * (ry - 2.4)))
		var tone := Color("8b7458") if i % 2 else Color("7b6449")
		draw_colored_polygon(block, tone)
		var lit := PackedVector2Array()
		for k in range(4):
			var a := lerpf(a0, a1, k / 3.0)
			lit.append(center + Vector2(cos(a) * (rx + .6), sin(a) * (ry + .4)))
		draw_polyline(lit, Color(Art.CREAM, .30), .9, true)
		draw_line(block[3], block[block.size() - 1], Color(Art.INK, .28), 1.0, true)
	# 土壤：暖褐，中间受光，边上收暗。
	var soil := Art.ellipse(center, rx - 3.4, ry - 3.2, 56)
	draw_colored_polygon(soil, Color("6b4c34"))
	Art.glow_in(self, center - Vector2(12, 14), 54, Color("8a6748", .55), Color("8a6748", 0), 1.1,
		Rect2(center - Vector2(58, 42), Vector2(116, 84)))
	draw_polyline(Art.open(soil), Color(Art.INK, .28), 1.2, true)
	# 圃内手绘的小花：低对比，只做花圃的底纹，不跟碰撞器抢。
	# 土垄：三道同心的浅垄，说明这是一块翻过的土，不是一块褐色。
	for ring in range(3):
		var rr := rx - 12.0 - ring * 9.0
		var points := PackedVector2Array()
		for i in range(41):
			var a := PI * .12 + PI * .76 * i / 40.0
			var wobble := sin(a * 6.0 + ring) * 1.4
			points.append(center + Vector2(cos(a) * (rr + wobble), sin(a) * (rr * .72 + wobble)))
		draw_polyline(points, Color(Art.INK, .10), 1.0, true)
		var shifted := PackedVector2Array()
		for vertex in points:
			shifted.append(vertex + Vector2(0, -1.1))
		draw_polyline(shifted, Color("8f6f4e", .28), 1.0, true)
	# 幼苗：五撮，避开碰撞器。
	for spot: Vector2 in [Vector2(-46, -14), Vector2(44, -10), Vector2(-20, 34), Vector2(24, 34), Vector2(2, -32)]:
		var p: Vector2 = center + spot
		var blocked := false
		for bumper in Layout.FLOWERS:
			if p.distance_to(bumper) < 22.0:
				blocked = true
		if blocked:
			continue
		for k in range(3):
			var angle := -1.5 + k * .8
			var leaf := Art.leaf_shape(p, p + Vector2.from_angle(angle) * 5.6, 1.5, 5)
			draw_colored_polygon(leaf, Color("6f9350", .85) if k % 2 else Color("5c803f", .85))
		draw_circle(p, 1.2, Color("8a6b3c", .40), true, -1, true)
	# 叶丛：填补花朵之间的空隙。
	var leaves := [Vector2(-28, 8), Vector2(26, -6), Vector2(-2, 24), Vector2(30, 6),
		Vector2(-30, -6), Vector2(6, -16), Vector2(20, 18)]
	for n in range(leaves.size()):
		var p: Vector2 = center + leaves[n]
		var blocked := false
		for bumper in Layout.FLOWERS:
			if p.distance_to(bumper) < 24.0:
				blocked = true
		if blocked:
			continue
		for k in range(3):
			var angle := -1.2 + k * .8 + n * .4
			var leaf := Art.leaf_shape(p, p + Vector2.from_angle(angle) * 6.4, 1.7, 5)
			draw_colored_polygon(leaf, Color("5d7f42", .70) if k % 2 else Color("6f9350", .70))
	# 圃沿外一圈短短的草色，收住边界。
	for i in range(34):
		var a := TAU * i / 34.0
		var p := center + Vector2(cos(a) * (rx + 4.4), sin(a) * (ry + 3.8))
		draw_line(p, p - Vector2(0, 3.6), Color("567641", .34), 1.2, true)

func crop_shelf() -> void:
	# 菜靶架：台面上沿铣出来的暗格，三个铜挂钩，靶子挂在里面。
	draw_rect(Rect2(CROP_SHELF.position + Vector2(2.2, 3.6), CROP_SHELF.size), Color(Art.INK, .30))
	# 暗格本身是台面上的凹陷：深绿漆底，不是一块木板。
	Art.plate(self, CROP_SHELF, 5, Color("2c4534"))
	draw_rect(Rect2(CROP_SHELF.position + Vector2(2, 1.6), Vector2(CROP_SHELF.size.x - 4, 6.0)),
		Color(Art.INK, .42))
	draw_rect(Rect2(CROP_SHELF.position + Vector2(2, 1.6), Vector2(CROP_SHELF.size.x - 4, 1.6)),
		Color(Art.INK, .55))
	draw_line(Vector2(CROP_SHELF.position.x + 5, CROP_SHELF.position.y + CROP_SHELF.size.y - 3),
		Vector2(CROP_SHELF.position.x + CROP_SHELF.size.x - 5, CROP_SHELF.position.y + CROP_SHELF.size.y - 3),
		Color(Art.CREAM, .10), 1.0, true)
	# 背板：只有一道压印的横线，空架时也不至于是一块死黑。
	draw_line(Vector2(CROP_SHELF.position.x + 8, CROP_SHELF.position.y + 16),
		Vector2(CROP_SHELF.position.x + CROP_SHELF.size.x - 8, CROP_SHELF.position.y + 16),
		Color(Art.CREAM, .06), 1.0, true)
	# 底部木唇：托住靶子，也把暗格收口。
	var lip := Rect2(CROP_SHELF.position.x + 1, CROP_SHELF.position.y + CROP_SHELF.size.y - 4.6,
		CROP_SHELF.size.x - 2, 5.0)
	Art.bevel(self, lip, 2, Art.MAPLE, Color(Art.MAPLE_LIGHT, .60), Color(Art.INK, .70), 1.0)
	# 挂钩与托板。
	for i in range(3):
		var p: Vector2 = Layout.CROPS[i]
		draw_rect(Rect2(p.x - 13, CROP_SHELF.position.y + 7.4, 26, 1.6), Color(Art.INK, .35))
		draw_line(Vector2(p.x, CROP_SHELF.position.y + 6),
			Vector2(p.x, CROP_SHELF.position.y + 13), Color(Art.BRASS, .85), 1.4, true)
		draw_circle(Vector2(p.x, CROP_SHELF.position.y + 13.4), 1.7, Art.BRASS, true, -1, true)
		Art.rivet(self, Vector2(p.x - 11, CROP_SHELF.position.y + 5.6), Art.BRASS)
		Art.rivet(self, Vector2(p.x + 11, CROP_SHELF.position.y + 5.6), Art.BRASS)

# ---------------------------------------------------------------- 轨道与装置

func rails() -> void:
	for path in Layout.WALLS:
		Art.rail(self, path, 4.2)

func slings() -> void:
	for side in range(2):
		var path: Array = Layout.SLINGS[side]
		var a: Vector2 = path[0]
		var b: Vector2 = path[1]
		var c: Vector2 = path[2]
		var n := (b - a).normalized().orthogonal()
		if n.dot(c - a) > 0:
			n = -n
		# 楔形木体：顶面浅、内侧深。
		draw_colored_polygon(PackedVector2Array([a + n * 2.6 + Vector2(1.4, 2.6),
			b + n * 2.6 + Vector2(1.4, 2.6), c + Vector2(1.4, 2.6)]), Color(Art.INK, .28))
		# 楔形木体：外沿压暗一圈做出厚度，顶面受光。
		draw_colored_polygon(PackedVector2Array([a, b, c]), Color("5c4025"))
		draw_colored_polygon(PackedVector2Array([a.lerp(b, .04) + (c - a.lerp(b, .04)) * .10,
			b.lerp(a, .04) + (c - b.lerp(a, .04)) * .10,
			c.lerp(a.lerp(b, .5), .16)]), Color("936f47"))
		var inner := PackedVector2Array([a.lerp(c, .30), b.lerp(c, .30), c.lerp(b.lerp(a, .5), .42)])
		draw_colored_polygon(inner, Color("ab8560"))
		draw_line(inner[0], inner[1], Color(Art.CREAM, .22), 1.0, true)
		# 两条斜边包铜。
		draw_line(a, c, Color(Art.INK, .45), 2.6, true)
		draw_line(b, c, Color(Art.INK, .45), 2.6, true)
		draw_line(a.lerp(c, .04), a.lerp(c, .88), Color(Art.BRASS, .80), 1.5, true)
		draw_line(b.lerp(c, .04), b.lerp(c, .88), Color(Art.BRASS, .80), 1.5, true)
		# 击球面：一条黑色橡胶带包在木楔外沿，带圆头和高光。
		var ra := a + n * 1.0
		var rb := b + n * 1.0
		draw_line(ra + Vector2(1.2, 2.0), rb + Vector2(1.2, 2.0), Color(Art.INK, .30), 5.4, true)
		draw_line(ra, rb, Art.RUBBER, 4.8, true)
		draw_circle(ra, 2.4, Art.RUBBER, true, -1, true)
		draw_circle(rb, 2.4, Art.RUBBER, true, -1, true)
		draw_line(ra + n * 1.1, rb + n * 1.1, Color(Art.RUBBER_LIGHT, .80), 1.4, true)
		# 两端小铜压板。
		for end in [ra, rb]:
			draw_circle(end, 2.2, Color(Art.INK, .40), true, -1, true)
			draw_circle(end, 1.7, Art.BRASS, true, -1, true)
		Art.screw(self, c.lerp(a.lerp(b, .5), .40), 2.0)

func bridge() -> void:
	# 架空铜管轨道（habitrail）：两根铜管夹着钢枕，弹珠在中间滚。
	var raw := PackedVector2Array(Layout.BRIDGE)
	var path := Art.rounded_path(raw, 6.0, 2.5)
	var shadow := PackedVector2Array()
	for p in path:
		shadow.append(p + Vector2(3.0, 7.6))
	draw_polyline(shadow, Color(Art.INK, .24), 10.0, true)
	draw_polyline(shadow, Color(Art.INK, .12), 16.0, true)
	# 支撑柱：从台面立起来，先画柱子再画轨道。
	for i in [1, 3, 5, 8, 9]:
		var p: Vector2 = raw[i]
		draw_line(p + Vector2(2.0, 2.6), p + Vector2(4.2, 9.0), Color(Art.INK, .22), 5.0, true)
		draw_line(p, p + Vector2(2.0, 7.0), Color("5a4322"), 3.4, true)
		draw_line(p + Vector2(-.7, 0), p + Vector2(1.2, 6.6), Color(Art.BRASS_LIGHT, .60), 1.1, true)
		draw_circle(p + Vector2(2.0, 7.4), 2.0, Color(Art.BRASS, .92), true, -1, true)
		draw_circle(p + Vector2(2.0, 7.4), 1.0, Color(Art.BRASS_LIGHT, .6), true, -1, true)
	# 两道扁铜管之间让台面透出来：只留中间一道很淡的缝隙影。
	draw_polyline(path, Color(Art.INK, .16), 2.6, true)
	# 两根铜管。
	for side in [-1.0, 1.0]:
		var line := PackedVector2Array()
		for i in range(path.size()):
			var normal := _bridge_normal(raw, float(i) / (path.size() - 1))
			line.append(path[i] + normal * 4.0 * side)
		Art.tube(self, line, 3.0, Art.BRASS.lightened(.12), Art.BRASS_HI)
	# 枕木：细钢条，稀一点，别做成梯子。
	for i in range(1, 14):
		var t := i / 14.0
		var p := Layout.bridge_point(t)
		var normal := (Layout.bridge_point(minf(1.0, t + .012)) - p).normalized().orthogonal()
		draw_line(p - normal * 4.0, p + normal * 4.0, Color(Art.STEEL_DARK, .42), .8, true)
	# 两端喇叭口。
	for end_index in [0, raw.size() - 1]:
		var p: Vector2 = raw[end_index]
		var outward := (p - raw[1 if end_index == 0 else raw.size() - 2]).normalized()
		var across := outward.orthogonal()
		var mouth := PackedVector2Array([p + outward * 6.4, p + across * 7.6 + outward * .6,
			p - across * 7.6 + outward * .6])
		draw_colored_polygon(mouth, Color("5a4322"))
		draw_polyline(PackedVector2Array([mouth[0], mouth[1]]), Color(Art.BRASS_LIGHT, .75), 1.3, true)
		draw_polyline(PackedVector2Array([mouth[0], mouth[2]]), Color(Art.BRASS_LIGHT, .75), 1.3, true)
		draw_circle(p + outward * 6.2, 2.0, Color(Art.BRASS, .9), true, -1, true)
	# 灯座：桥面两侧的小铜扣（静态，只画一次）。
	for i in range(15):
		var t := i / 14.0
		var p := Layout.bridge_point(t)
		draw_circle(p + Vector2(.4, .7), 1.9, Color(Art.INK, .34), true, -1, true)
		draw_circle(p, 1.7, Color("5e4420"), true, -1, true)
		draw_circle(p - Vector2(.3, .4), .9, Color(Art.BRASS, .70), true, -1, true)

func _bridge_normal(raw: PackedVector2Array, t: float) -> Vector2:
	var a := Layout.bridge_point(maxf(0.0, t - .02))
	var b := Layout.bridge_point(minf(1.0, t + .02))
	return (b - a).normalized().orthogonal()

func device_mounts() -> void:
	# 装置的固定件是静态的：铜环、螺口、灯座、轮箍都烘进机台。
	for i in range(Layout.FLOWERS.size()):
		var p: Vector2 = Layout.FLOWERS[i]
		draw_circle(p + Vector2(2.2, 3.8), 16.2, Color(Art.INK, .32), true, -1, true)
		draw_circle(p, 15.4, Art.BRASS_DARK, true, -1, true)
		draw_circle(p, 14.7, Art.BRASS, true, -1, true)
		draw_arc(p, 14.7, 3.5, 5.4, 20, Color(Art.BRASS_LIGHT, .75), .9, true)
		draw_circle(p, 13.3, Color("43322b"), true, -1, true)
		draw_circle(p, 12.8, Art.RUBBER, true, -1, true)
		draw_arc(p, 12.8, 3.5, 5.2, 18, Color(Art.RUBBER_LIGHT, .75), .9, true)
		draw_circle(p, 11.6, Color("2a1f1b"), true, -1, true)
		for n in range(4):
			var axis := Vector2.from_angle(n * PI / 2.0 + PI / 4.0)
			Art.rivet(self, p + axis * 14.1, Art.BRASS)
	for i in range(Layout.SEEDS.size()):
		var p: Vector2 = Layout.SEEDS[i]
		draw_circle(p + Vector2(.8, 1.6), 8.8, Color(Art.INK, .42), true, -1, true)
		draw_circle(p, 8.4, Art.BRASS_DARK, true, -1, true)
		draw_circle(p, 7.6, Art.BRASS, true, -1, true)
		draw_arc(p, 7.6, 3.5, 5.6, 14, Color(Art.BRASS_LIGHT, .85), .9, true)
		draw_circle(p, 6.6, Color("22331f"), true, -1, true)
	# 风车 / 水车：木底座 + 铜箍。
	for spec in [[Layout.WIND, 10.4, false], [Layout.WATER, 12.8, true]]:
		var p: Vector2 = spec[0]
		var radius: float = spec[1]
		draw_circle(p + Vector2(2.2, 4.0), radius + 2.4, Color(Art.INK, .32), true, -1, true)
		draw_circle(p, radius + .8, Art.WALNUT_DARK, true, -1, true)
		draw_circle(p, radius, Color("6f4a2c") if spec[2] else Color("7d5334"), true, -1, true)
		draw_arc(p, radius - .5, 0, TAU, 30, Color(Art.BRASS, .70), 1.0, true)
		draw_arc(p, radius - 1.6, 3.5, 5.4, 20, Color(Art.CREAM, .10), 1.0, true)

func cave_base() -> void:
	var p := Layout.CAVE
	draw_circle(p + Vector2(2, 4), 19.0, Color(Art.INK, .30), true, -1, true)
	# 鼠洞的石头围沿：十二块大小不一的石头，压着洞口。
	var rng := RandomNumberGenerator.new()
	rng.seed = 5521
	for i in range(12):
		var axis := Vector2.from_angle(i * TAU / 12.0 + .18)
		var q := p + axis * 13.4
		var radius := 4.2 + rng.randf_range(-.5, 1.0)
		var stone := PackedVector2Array()
		for k in range(6):
			var a := k * TAU / 6.0 + rng.randf() * .2
			stone.append(q + Vector2(cos(a) * radius, sin(a) * radius * .86))
		draw_colored_polygon(stone, Color("6d6452"))
		var lit := PackedVector2Array()
		for vertex in stone:
			lit.append(vertex + Vector2(-.5, -.9))
		draw_polyline(Art.open(lit), Color("9a917a", .45), .8, true)
	# 洞口：三层递进的暗，最里面是真正的黑。
	draw_circle(p, 11.4, Color("3a2a1f"), true, -1, true)
	draw_circle(p, 9.8, Color("241a13"), true, -1, true)
	draw_circle(p - Vector2(.6, 1.2), 7.4, Color("120e0b"), true, -1, true)
	# 洞口上沿的受光。
	draw_arc(p, 11.6, 3.5, 6.1, 16, Color(Art.CREAM, .16), 1.2, true)

func shooter_lane() -> void:
	# 发射滑槽：柜体上铣出来的一条槽，内衬冷钢，两侧是铜导轨（在 rails 里画）。
	draw_rect(Rect2(LANE.position + Vector2(1.4, 2.2), LANE.size), Color(Art.INK, .34))
	Art.plate(self, LANE, 4, Color("232b27"))
	# 钢衬：比槽窄一圈，左壁受光、右壁压暗。
	draw_rect(Rect2(LANE.position.x + 2.2, LANE.position.y + 1.4, LANE.size.x - 4.4, LANE.size.y - 3),
		Color("313b37"))
	draw_rect(Rect2(LANE.position.x + 2.2, LANE.position.y + 1.4, 3.0, LANE.size.y - 3),
		Color("3d4945"))
	draw_rect(Rect2(LANE.position.x + LANE.size.x - 4.4, LANE.position.y + 1.4, 2.2, LANE.size.y - 3),
		Color(Art.INK, .30))
	# 拉丝：竖向细线。
	for i in range(6):
		var x := LANE.position.x + 6.0 + i * 2.6
		draw_line(Vector2(x, LANE.position.y + 6), Vector2(x, LANE.position.y + LANE.size.y - 8),
			Color(Art.STEEL_LIGHT, .035 if i % 2 else .060), 1.0, true)
	# 槽底：越往下越暗，让球看起来在槽里。
	for i in range(5):
		draw_rect(Rect2(LANE.position.x + 2.2, LANE.position.y + 6 + i * 46, LANE.size.x - 4.4, 20),
			Color(Art.INK, .035 + i * .012))
	# 上口：铜唇把槽和顶部轨道接起来。
	var lip := Rect2(LANE.position.x - 1.2, LANE.position.y - 2.0, LANE.size.x + 2.4, 7.0)
	Art.bevel(self, lip, 3, Color("63461d"), Color(Art.BRASS_LIGHT, .60), Color(Art.INK, .70), 1.0)
	# 下口铜压条。
	draw_rect(Rect2(LANE.position.x, LANE.position.y + LANE.size.y - 5, LANE.size.x, 5), Color("63461d"))
	draw_rect(Rect2(LANE.position.x, LANE.position.y + LANE.size.y - 5, LANE.size.x, 1.4),
		Color(Art.BRASS, .90))
	# 蓄力刻度：槽壁右侧的窄窗，指针由 view 画。
	var scale := Rect2(364.2, 248, 6.0, 64)
	Art.plate(self, scale, 2, Color("1e2723"))
	Art.bead(self, scale, 2, Color(Art.BRASS_DARK, .90), 1.0)
	for i in range(7):
		var y := scale.position.y + 2.2 + i * 9.6
		draw_line(Vector2(scale.position.x + 1.0, y), Vector2(scale.position.x + (2.8 if i % 3 else 4.2), y),
			Color(Art.CREAM_DIM, .30 if i % 3 else .62), .8, true)
	# 精准发射区间：0.55~0.71，刻在槽壁上的绿色夹标。
	var band_top := 308.0 - 56.0 * .71
	var band_bottom := 308.0 - 56.0 * .55
	draw_rect(Rect2(scale.position.x + 3.3, band_top, 1.6, band_bottom - band_top), Color("8fb46c", .95))
	draw_line(Vector2(scale.position.x + 3.0, band_top - 1.1), Vector2(scale.position.x + 5.0, band_top - 1.1),
		Color("b9d492", .85), .9, true)
	draw_line(Vector2(scale.position.x + 3.0, band_bottom + 1.1), Vector2(scale.position.x + 5.0, band_bottom + 1.1),
		Color("b9d492", .85), .9, true)
	# 弹簧座：铜底板 + 两颗螺丝。
	var seat := Rect2(345.5, 344.5, 26, 6)
	Art.bevel(self, seat, 2, Color("6b4d1f"), Color(Art.BRASS_LIGHT, .45), Color(Art.INK, .70), 1.0)
	for x in [4.0, 22.0]:
		Art.screw(self, Vector2(seat.position.x + x, seat.position.y + 3.0), 1.8)

func drain_mouth() -> void:
	var mouth := Rect2(198, 328, 48, 22)
	var center := mouth.get_center()
	# 回收口：内凹的漏斗，铜口外沿压一层暗，里面三步到底。
	draw_rect(Rect2(mouth.position + Vector2(2, 3), mouth.size), Color(Art.INK, .24))
	# 外唇：一圈圆润的黄铜。
	Art.plate(self, mouth.grow(3.2), 11, Art.INK)
	Art.plate(self, mouth.grow(2.8), 10, Art.BRASS_DARK)
	Art.plate(self, mouth.grow(2.2), 9, Art.BRASS)
	draw_line(Vector2(mouth.position.x + 6, mouth.position.y - 2.4),
		Vector2(mouth.position.x + mouth.size.x - 6, mouth.position.y - 2.4),
		Color(Art.BRASS_LIGHT, .70), 1.2, true)
	draw_line(Vector2(mouth.position.x - 2.4, mouth.position.y + 6),
		Vector2(mouth.position.x - 2.4, mouth.position.y + mouth.size.y - 6),
		Color(Art.BRASS_LIGHT, .45), 1.1, true)
	Art.plate(self, mouth.grow(1.0), 8, Color("241a10"))
	Art.plate(self, mouth, 7, Color("0b0806"))
	# 内壁：上沿被照亮一点，下沿更深，读作一个洞。
	draw_rect(Rect2(mouth.position + Vector2(4, 1.4), Vector2(mouth.size.x - 8, 3.4)), Color("050404"))
	draw_line(Vector2(mouth.position.x + 6, mouth.position.y + 4.4),
		Vector2(mouth.position.x + mouth.size.x - 6, mouth.position.y + 4.4), Color(Art.CREAM, .07), 1.0, true)
	for n in range(4):
		var t := n / 3.0
		draw_line(Vector2(mouth.position.x + 4 + t * (mouth.size.x - 8), mouth.position.y + 5),
			Vector2(mouth.position.x + 8 + t * (mouth.size.x - 16), mouth.position.y + mouth.size.y - 2.6),
			Color("221a12", .50), 1.0, true)
	# 两侧导流颊：从下方轨道顺势弯进来，不是贴上的金片。
	for side in [-1.0, 1.0]:
		var x: float = center.x + side * (mouth.size.x * .5 + 2.4)
		var cheek := PackedVector2Array([Vector2(x, 320), Vector2(x + side * 6.6, 327),
			Vector2(x + side * 6.6, 349), Vector2(x, 352)])
		draw_colored_polygon(cheek, Color("5f451c"))
		draw_polyline(PackedVector2Array([Vector2(x, 320), Vector2(x + side * 6.6, 327)]),
			Color(Art.BRASS_LIGHT, .70), 1.1, true)
		draw_line(Vector2(x + side * 2.6, 331), Vector2(x + side * 2.6, 348), Color(Art.BRASS, .30), 1.0, true)

# ---------------------------------------------------------------- 控制台

func apron() -> void:
	# 底部控制台：一块深胡桃，整条收口，中间一个整体凹槽放所有按键。
	draw_rect(Rect2(DECK.position + Vector2(0, -2), Vector2(DECK.size.x, 3)), Color(Art.INK, .40))
	Art.bevel(self, DECK, 8, Art.WALNUT, Color(Art.MAPLE_LIGHT, .35), Color(Art.INK, .85), 1.4)
	Art.wood(self, DECK.grow(-4), Art.WALNUT, true, 313, .65)
	draw_line(Vector2(9, DECK.position.y + 2.2), Vector2(471, DECK.position.y + 2.2),
		Color(Art.BRASS, .50), 1.0, true)
	# 按键凹槽：一个整条，不是三段独立底板。
	Art.plate(self, DECK_TRAY, 9, Color(Art.INK, .34))
	draw_line(DECK_TRAY.position + Vector2(6, 1.6), DECK_TRAY.position + Vector2(DECK_TRAY.size.x - 6, 1.6),
		Color(Art.INK, .45), 1.6, true)
	draw_line(DECK_TRAY.position + Vector2(6, DECK_TRAY.size.y - 1.4),
		DECK_TRAY.position + Vector2(DECK_TRAY.size.x - 6, DECK_TRAY.size.y - 1.4),
		Color(Art.CREAM, .08), 1.2, true)
	Art.bead(self, DECK_TRAY, 9, Color(Art.WALNUT_DARK, .55), 1.0)
	# 功能键组：一块象牙衬板，六枚键共用；左移给右下角的手柄位腾出空间。
	var tray := KEY_TRAY
	Art.plate(self, tray, 7, Color("d9c8a6"))
	Art.wood(self, tray.grow(-1.5), Color("d9c8a6"), true, 65, .18)
	draw_rect(Rect2(tray.position + Vector2(3, 1.2), Vector2(tray.size.x - 6, 1.2)), Color(Art.CREAM, .55))
	draw_rect(Rect2(tray.position + Vector2(3, tray.size.y - 2), Vector2(tray.size.x - 6, 1.6)),
		Color("a98d5c", .45))
	Art.bead(self, tray, 7, Color(Art.BRASS_DARK, .70), 1.0)
	# 右下角缩放手柄位：凹槽里的独立小区，四周留白，和键组隔开。
	Art.plate(self, GRIP_PAD, 6, Color("2c1d13"))
	draw_line(GRIP_PAD.position + Vector2(4, 1.4), GRIP_PAD.position + Vector2(GRIP_PAD.size.x - 4, 1.4),
		Color(Art.INK, .70), 1.4, true)
	draw_line(GRIP_PAD.position + Vector2(4, GRIP_PAD.size.y - 1.4),
		GRIP_PAD.position + Vector2(GRIP_PAD.size.x - 4, GRIP_PAD.size.y - 1.4),
		Color(Art.CREAM, .14), 1.0, true)
	Art.bead(self, GRIP_PAD, 6, Color("8f6b2e", .95), 1.0)
	Art.bead(self, GRIP_PAD.grow(-1.6), 5, Color(Art.INK, .55), 1.0)
