extends RefCounted
## 田园复古实体机台的材质与部件绘制。
##
## 这里只画东西：不读钱包、不写存档、不掷骰、不认识奖项规则。
## 所有尺寸都由调用方给出，同一个部件在机台、图鉴、历史里复用同一套材质，
## 保证整台机器看起来是一次成型的，而不是几个不同风格的组件拼起来。
##
## 视觉基准是「暖红珐琅 + 黄铜包边 + 奶油亚克力 + 墨绿底板」的田园实体街机：
## 大面积的红橙烤漆做机身，奶油色做灯箱与按键，墨绿做中央盘面与控制台，
## 黄铜只在结构转折处出现，田园装饰（雏菊、叶片、麦田、风车）只做低对比点缀。

# ---------------------------------------------------------------- 调色板

## 机身：暖红珐琅烤漆。上亮下暗，边缘一圈更深的红。
const ENAMEL_RED := Color("d2502e")
const ENAMEL_RED_LIGHT := Color("ea6c3d")
const ENAMEL_RED_HOT := Color("fb9463")
const ENAMEL_RED_DEEP := Color("9c331b")
const ENAMEL_RED_EDGE := Color("5c170c")

## 奶油亚克力：灯箱面板、按键、铭牌。只做极轻微的冷暖差。
const CREAM := Color("ffefc8")
const CREAM_LIGHT := Color("fff9e8")
const CREAM_MID := Color("ffe3b4")
const CREAM_SHADE := Color("e8c795")
const CREAM_WARM := Color("ffe4a2")
const CREAM_DEEP := Color("bb9a68")

## 黄铜/浅金：所有结构的包边、铆钉、导轨。
const BRASS_DEEP := Color("8a5a1e")
const BRASS := Color("e8b862")
const BRASS_LIGHT := Color("ffe0a8")
const BRASS_GLOW := Color("fff6d8")

## 墨绿底板：中央奖盘、控制台、灯区底槽。
const ENAMEL := Color("3a5c38")
const ENAMEL_DEEP := Color("24401f")
const ENAMEL_LIGHT := Color("4c7040")
const ENAMEL_INK := Color("102418")

## 兼容旧命名的木色（图鉴/历史仍会引用）：统一改读深绿，不再出现木头。
const WOOD_DEEP := Color("102418")
const WOOD_MID := Color("18301f")
const WOOD_WARM := Color("2b4b37")
const WOOD_EDGE := Color("3d6549")
const WOOD_GRAIN := Color("0a1811")

## 红色 LED 数码管。
const GLASS_DARK := Color("1a0c06")
const GLASS_MID := Color("27120a")
const AMBER := Color("ff5a2a")
const AMBER_HOT := Color("ffc39a")
const AMBER_DEAD := Color("40180b")
const MINT := Color("b8dd9a")

## 派奖格与中央篮球鸡：深红珐琅。
const RED_ENAMEL := Color("7d2a1d")
const RED_ENAMEL_LIGHT := Color("a13a26")
const GOLD_FACE := Color("f8d79c")

const INK := Color("5a3a16")
const INK_SOFT := Color("8a6a3e")

static var _boxes: Dictionary = {}

# ---------------------------------------------------------------- 基础件

static func style_box(fill: Color, edge: Color, radius: int, width: int = 2) -> StyleBoxFlat:
	var key := [fill.to_rgba32(), edge.to_rgba32(), radius, width]
	if _boxes.has(key):
		return _boxes[key]
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	_boxes[key] = style
	return style

static func box(view, rect: Rect2, fill: Color, edge: Color, radius: int, width: int = 2) -> void:
	view.draw_style_box(style_box(fill, edge, radius, width), rect)

## 竖向渐变：一次四边形，两个颜色，用来做受光与压暗。
static func vgrad(view, rect: Rect2, top: Color, bottom: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	view.draw_polygon(PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))

## 横向渐变。
static func hgrad(view, rect: Rect2, left: Color, right: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	view.draw_polygon(PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([left, right, right, left]))

static func line(view, from: Vector2, to: Vector2, color: Color, width: float = 1.0) -> void:
	view.draw_line(from, to, color, width, true)

## 软阴影：三层同心的圆角矩形，模拟接触阴影的扩散。
static func drop_shadow(view, rect: Rect2, radius: int, alpha: float = .30) -> void:
	for step in range(3):
		var grow := 5.0 - float(step) * 1.6
		var tone := Color(0, 0, 0, alpha * (.34 + .22 * float(step)))
		box(view, Rect2(rect.position + Vector2(0, 3.0 + float(step) * 1.4),
			rect.size + Vector2(grow * 2.0, grow)), tone, Color.TRANSPARENT, radius + int(grow), 0)

# ---------------------------------------------------------------- 圆角填充与金属

## 圆角矩形轮廓点（闭合，无重复首点）。所有渐变都沿这个轮廓走，
## 不再用一个方角四边形盖在圆角上——那正是「铭牌外面多出一块矩形底色」的来源。
static func rounded_points(rect: Rect2, radius: float, steps: int = 5) -> PackedVector2Array:
	var r := minf(radius, minf(rect.size.x, rect.size.y) * .5)
	var points := PackedVector2Array()
	var corners := [
		[rect.position + Vector2(r, r), PI, PI * 1.5],
		[Vector2(rect.end.x - r, rect.position.y + r), PI * 1.5, TAU],
		[Vector2(rect.end.x - r, rect.end.y - r), 0.0, PI * .5],
		[Vector2(rect.position.x + r, rect.end.y - r), PI * .5, PI],
	]
	for corner in corners:
		var center: Vector2 = corner[0]
		var from: float = corner[1]
		var to: float = corner[2]
		for step in range(steps + 1):
			var angle := lerpf(from, to, float(step) / float(steps))
			var point := center + Vector2(cos(angle), sin(angle)) * r
			# 半径等于半高时相邻圆角会落在同一点，重复点会让三角化成片失败。
			if points.size() > 0 and point.distance_to(points[points.size() - 1]) < .02:
				continue
			points.append(point)
	if points.size() > 1 and points[0].distance_to(points[points.size() - 1]) < .02:
		points.remove_at(points.size() - 1)
	return points

## 圆角竖向渐变：颜色按顶点的 y 插值，形状仍是圆角。
static func fill_round(view, rect: Rect2, radius: float, top: Color, bottom: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var points := rounded_points(rect, radius)
	var colors := PackedColorArray()
	var span := maxf(1.0, rect.size.y)
	for point in points:
		colors.append(top.lerp(bottom, clampf((point.y - rect.position.y) / span, 0.0, 1.0)))
	view.draw_polygon(points, colors)

## 圆角横向渐变。
static func fill_round_h(view, rect: Rect2, radius: float, left: Color, right: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var points := rounded_points(rect, radius)
	var colors := PackedColorArray()
	var span := maxf(1.0, rect.size.x)
	for point in points:
		colors.append(left.lerp(right, clampf((point.x - rect.position.x) / span, 0.0, 1.0)))
	view.draw_polygon(points, colors)

## 接触阴影：贴着组件底部叠三层，越远越淡。不用一块硬黑矩形。
static func contact_shadow(view, rect: Rect2, radius: float, depth: float = 4.0, alpha: float = .26) -> void:
	for step in range(3):
		var grow: float = float(step) * depth * .6
		var tone := Color(0.12, .07, .04, alpha * (.55 - .13 * float(step)))
		fill_round(view, Rect2(rect.position + Vector2(-grow * .3, depth * .55 + grow),
			rect.size + Vector2(grow * .6, grow)), radius + grow, tone, tone)

## 实体金属框：暗面 → 主体渐变 → 曲面反光带 → 上沿细高光 → 下沿暗面。
## 画成一块实心圆角板，调用方再把面板盖在中间，留下的就是一圈有厚度的金属。
static func metal_frame(view, rect: Rect2, radius: float, tone: Color = BRASS, lit: float = 1.0) -> void:
	fill_round(view, rect, radius, tone.darkened(.34), tone.lightened(.10))
	# 曲面反光：上半部一条宽而柔的亮带，不是整块变亮。
	var gloss := Rect2(rect.position + Vector2(1.5, 1.0), Vector2(rect.size.x - 3.0, rect.size.y * .42))
	fill_round(view, gloss, maxf(2.0, radius - 1.0), Color(tone.lightened(.42), .55 * lit),
		Color(tone.lightened(.18), 0.0))
	# 上沿一条细高光、下沿一条暗线：方向光从左上打过来。
	var r := minf(radius, minf(rect.size.x, rect.size.y) * .5)
	line(view, Vector2(rect.position.x + r, rect.position.y + .9),
		Vector2(rect.end.x - r, rect.position.y + .9), Color(BRASS_GLOW, .85 * lit), 1.4)
	line(view, Vector2(rect.position.x + .9, rect.position.y + r),
		Vector2(rect.position.x + .9, rect.end.y - r), Color(BRASS_GLOW, .45 * lit), 1.2)
	line(view, Vector2(rect.position.x + r, rect.end.y - 1.0),
		Vector2(rect.end.x - r, rect.end.y - 1.0), Color(tone.darkened(.55), .55), 1.6)
	line(view, Vector2(rect.end.x - 1.0, rect.position.y + r),
		Vector2(rect.end.x - 1.0, rect.end.y - r), Color(tone.darkened(.45), .45), 1.2)

## 面板内嵌：上沿内阴影 + 左右内阴影 + 底部一条细亮边，面板才像嵌进框里。
static func inset_face(view, rect: Rect2, radius: float, top: Color, bottom: Color,
		shadow: float = .18, bottom_light: float = .30) -> void:
	fill_round(view, rect, radius, top, bottom)
	var r := minf(radius, minf(rect.size.x, rect.size.y) * .5)
	var shade_top := Rect2(rect.position + Vector2(1, 1), Vector2(rect.size.x - 2, minf(5.0, rect.size.y * .22)))
	fill_round(view, shade_top, maxf(1.5, radius - 1.0), Color(0.16, .09, .04, shadow), Color(0.16, .09, .04, 0.0))
	fill_round_h(view, Rect2(rect.position + Vector2(1, 1), Vector2(minf(4.0, rect.size.x * .1), rect.size.y - 2)),
		maxf(1.0, radius - 1.0), Color(0.16, .09, .04, shadow * .55), Color(0.16, .09, .04, 0.0))
	line(view, Vector2(rect.position.x + r, rect.end.y - 1.1),
		Vector2(rect.end.x - r, rect.end.y - 1.1), Color(1, .97, .88, bottom_light), 1.1)

## 球面灯珠：有色玻璃罩 + 白色高光 + 底座。点亮时内部透光、外圈光晕。
static func bead(view, center: Vector2, radius: float, color: Color, power: float = 0.0) -> void:
	var lit := clampf(power, 0.0, 1.4)
	# 底座与接触阴影
	ellipse(view, center + Vector2(0, radius * .55), radius * 1.30, .40, Color(0.10, .05, .02, .35))
	disc(view, center + Vector2(0, radius * .18), radius * 1.26, Color("7a4c18"))
	disc(view, center + Vector2(0, radius * .10), radius * 1.12, Color("b9832f"))
	# 玻璃球：底色 → 亮面 → 暗部，形成球面
	disc(view, center, radius, Color(color, 1.0).darkened(.28))
	disc(view, center + Vector2(-radius * .10, -radius * .12), radius * .82, color)
	disc(view, center + Vector2(-radius * .22, -radius * .28), radius * .48, Color(color.lightened(.40), .92))
	# 局部白色反射高光 + 球面暗部
	disc(view, center + Vector2(-radius * .34, -radius * .40), radius * .26, Color(1, 1, 1, .88))
	view.draw_arc(center, radius * .92, .35, 1.5, 12, Color(0, 0, 0, .18), 1.2, true)
	if lit <= .01:
		return
	# 点亮：内部透光 + 光晕（半径收在本格以内）
	disc(view, center, radius * 1.9, Color(color, .16 * lit))
	disc(view, center, radius * 1.35, Color(color.lightened(.10), .30 * lit))
	disc(view, center, radius * .72, Color(color.lightened(.65), .75 * lit))
	disc(view, center, radius * .40, Color(1, .97, .90, .85 * lit))

# ---------------------------------------------------------------- 珐琅机身

## 暖红珐琅机壳：黄铜包边 → 珐琅漆面 → 曲面明暗 → 边缘细高光 → 底部收口。
## 统一光源在左上：左上受光、右下压暗，所有高光都朝左上偏。
static func enamel_shell(view, rect: Rect2, radius: int = 26) -> void:
	# 贴着机身内侧的接触阴影，不向外扩（机身几乎占满画布）。
	contact_shadow(view, rect.grow(-1.5), radius, 3.0, .34)
	# 金属包边：整块铜板，漆面会盖在它上面，只留一圈边。
	metal_frame(view, rect, radius, BRASS, 1.0)
	var face := rect.grow(-7.0)
	# 珐琅漆面：上亮下暗的三段色，像一个有弧度的曲面上色。
	fill_round(view, face, float(radius) - 6.0, ENAMEL_RED_LIGHT, ENAMEL_RED_DEEP)
	# 中段一块更暖的反光，避免整块漆面从头到尾一条直线渐变。
	fill_round(view, Rect2(face.position + Vector2(0, face.size.y * .30),
		Vector2(face.size.x, face.size.y * .34)), float(radius) - 6.0,
		Color(ENAMEL_RED_HOT, .55), Color(ENAMEL_RED_HOT, 0.0))
	# 左上大面积柔光：用一条贴边的圆角亮带，光不会溢出圆角画到机身外面。
	fill_round(view, Rect2(face.position + Vector2(3, 3), Vector2(face.size.x * .52, face.size.y * .30)),
		float(radius) - 8.0, Color(1.0, .90, .74, .13), Color(1.0, .90, .74, 0.0))
	fill_round(view, Rect2(face.position + Vector2(3, 3), Vector2(face.size.x * .30, face.size.y * .18)),
		float(radius) - 8.0, Color(1.0, .94, .82, .10), Color(1.0, .94, .82, 0.0))
	# 左缘一条竖向反射带 + 右缘压暗，曲面感来自这两条不对称的光。
	fill_round_h(view, Rect2(face.position + Vector2(1, 10), Vector2(face.size.x * .10, face.size.y - 20)),
		float(radius) - 6.0, Color(1, .95, .84, .10), Color(1, .95, .84, 0.0))
	fill_round_h(view, Rect2(Vector2(face.end.x - face.size.x * .12, face.position.y + 10),
		Vector2(face.size.x * .11, face.size.y - 20)), float(radius) - 6.0,
		Color(0.35, .06, .02, 0.0), Color(0.35, .06, .02, .16))
	# 漆面边缘：左上一条细窄高光，右下一圈暗边。
	var r := float(radius) - 6.0
	line(view, Vector2(face.position.x + r, face.position.y + 1.2),
		Vector2(face.end.x - r, face.position.y + 1.2), Color(1, .86, .66, .55), 1.2)
	line(view, Vector2(face.position.x + 1.2, face.position.y + r),
		Vector2(face.position.x + 1.2, face.end.y - r), Color(1, .86, .66, .35), 1.0)
	line(view, Vector2(face.position.x + r, face.end.y - 1.6),
		Vector2(face.end.x - r, face.end.y - 1.6), Color(.30, .05, .02, .45), 1.6)
	# 底部收口：机台有厚度，不是一块贴纸。
	var plinth := Rect2(face.position.x + 6, face.end.y - 9, face.size.x - 12, 7)
	fill_round(view, plinth, 3.5, Color(.42, .10, .05, .35), Color(.30, .06, .03, .55))
	line(view, Vector2(plinth.position.x + 3, plinth.position.y),
		Vector2(plinth.end.x - 3, plinth.position.y), Color(1, .82, .62, .18), 1.0)
	# 四角铆钉压在铜边上。
	for corner in [rect.position + Vector2(13, 13), Vector2(rect.end.x - 13, rect.position.y + 13),
			Vector2(rect.position.x + 13, rect.end.y - 13), Vector2(rect.end.x - 13, rect.end.y - 13)]:
		rivet(view, corner, 3.4)

## 兼容旧接口：木壳已经是历史，机台现在是一整块珐琅。
static func wood_shell(view, rect: Rect2, radius: int = 26) -> void:
	enamel_shell(view, rect, radius)

## 机台整体的环境光：顶部一盏暖灯，四周一圈压暗。
static func ambient(view, rect: Rect2) -> void:
	var inner := rect.grow(-12)
	vgrad(view, Rect2(inner.position, Vector2(inner.size.x, inner.size.y * .30)),
		Color(1.0, .86, .60, .05), Color(1.0, .86, .60, 0.0))
	vgrad(view, Rect2(Vector2(inner.position.x, inner.position.y + inner.size.y * .72),
		Vector2(inner.size.x, inner.size.y * .28)), Color(0, 0, 0, 0.0), Color(0, 0, 0, .14))

static func wood_grain(_view, _rect: Rect2, _rows: int) -> void:
	pass

# ---------------------------------------------------------------- 遮阳棚

## 田园遮阳棚：顶部一根黄铜横杆，下面一排奶油/珊瑚交替的半圆垂片。
## `rect` 是棚布主体；垂片会向下多出一个半径的高度。
static func awning(view, rect: Rect2, radius: float = 14.0) -> void:
	var count := maxi(6, int(round(rect.size.x / (radius * 3.4))))
	var width := rect.size.x / float(count)
	var tones := [Color("fff2d2"), Color("dd5c30"), Color("ffe9c0"), Color("c94e28")]
	var cloth_top := rect.position.y + 6.0
	for index in range(count):
		var tone: Color = tones[index % tones.size()]
		var left := rect.position.x + width * float(index)
		var points := PackedVector2Array()
		points.append(Vector2(left, cloth_top))
		points.append(Vector2(left + width, cloth_top))
		# 底边：半圆垂片，从右往左收。
		for step in range(11):
			var angle := PI * float(step) / 10.0
			points.append(Vector2(left + width * .5 + cos(angle) * width * .5,
				rect.end.y + sin(angle) * radius))
		view.draw_colored_polygon(points, tone)
		# 每片右缘一条暗缝，左缘一条亮线：棚布是缝起来的。
		line(view, Vector2(left + width - .7, cloth_top + 1),
			Vector2(left + width - .7, rect.end.y + radius * .35), Color(0, 0, 0, .18), 1.2)
		line(view, Vector2(left + .8, cloth_top + 1.5),
			Vector2(left + .8, rect.end.y + radius * .35), Color(1, .96, .86, .28), 1.0)
		# 垂片底缘的暗边与投影，让布有了厚度、也压在机身上。
		var arc := PackedVector2Array()
		for step in range(11):
			var angle := PI * float(step) / 10.0
			arc.append(Vector2(left + width * .5 + cos(angle) * width * .5,
				rect.end.y + sin(angle) * radius))
		view.draw_polyline(arc, Color(0, 0, 0, .18), 1.4, true)
		var shade := PackedVector2Array()
		for step in range(11):
			var angle := PI * float(step) / 10.0
			shade.append(Vector2(left + width * .5 + cos(angle) * width * .5,
				rect.end.y + sin(angle) * radius + 4.0))
		view.draw_polyline(shade, Color(0, 0, 0, .08), 5.0, true)
	# 顶部黄铜横杆：把棚布压在机身上。
	var bar := Rect2(rect.position.x - 3, rect.position.y, rect.size.x + 6, 9)
	metal_plate(view, bar, 4)
	line(view, Vector2(bar.position.x + 4, bar.end.y - 1.4), Vector2(bar.end.x - 4, bar.end.y - 1.4),
		Color(0, 0, 0, .30), 1.6)
	# 横杆两端的固定铆钉。
	rivet(view, Vector2(bar.position.x + 7, bar.get_center().y), 2.4)
	rivet(view, Vector2(bar.end.x - 7, bar.get_center().y), 2.4)

# ---------------------------------------------------------------- 奶油内壁

## 机身内部的上半部是一整块奶油珐琅墙：招牌与两个数码窗都挂在它上面。
## 参考机就是这个结构——红色只是外框，内部是暖白的珐琅壁。
static func cream_wall(view, rect: Rect2, radius: int = 14) -> void:
	contact_shadow(view, rect.grow(-1), radius, 2.5, .26)
	fill_round(view, rect, radius, Color("f9ebc8"), Color("ecd3a4"))
	# 墙面受光：左上更亮，右下压一档。
	fill_round(view, Rect2(rect.position + Vector2(2, 2), Vector2(rect.size.x * .55, rect.size.y * .22)),
		radius - 2.0, Color(1, 1, .97, .30), Color(1, 1, .97, 0.0))
	fill_round_h(view, Rect2(rect.position + Vector2(1, 6), Vector2(rect.size.x * .06, rect.size.y - 12)),
		radius, Color(1, 1, .97, .30), Color(1, 1, .97, 0.0))
	# 内沿：顶部一条细亮线，底部一条内阴影，墙板是嵌进去的。
	line(view, Vector2(rect.position.x + radius, rect.position.y + 1.2),
		Vector2(rect.end.x - radius, rect.position.y + 1.2), Color(1, 1, .97, .80), 1.3)
	fill_round(view, Rect2(Vector2(rect.position.x + 2, rect.end.y - 8),
		Vector2(rect.size.x - 4, 7)), radius - 2.0, Color(0.45, .30, .14, 0.0), Color(0.45, .30, .14, .16))
	# 一圈很窄的黄铜压边，把奶油墙从红漆里分出来。
	box(view, rect.grow(-.5), Color.TRANSPARENT, Color(BRASS, .55), radius, 1)

# ---------------------------------------------------------------- 奶油仪表带

## 顶部仪表带：一块奶油色亚克力面板，两个数码窗坐在上面。
static func cream_band(view, rect: Rect2, radius: int = 10) -> void:
	drop_shadow(view, rect, radius, .22)
	box(view, rect, CREAM_MID, Color("b7915a"), radius, 2)
	box(view, rect.grow(-2), CREAM, Color("ecd3a4"), radius - 2, 1)
	vgrad(view, Rect2(rect.position + Vector2(4, 2), Vector2(rect.size.x - 8, rect.size.y * .34)),
		Color(1, 1, .96, .55), Color(1, 1, .96, 0.0))
	vgrad(view, Rect2(Vector2(rect.position.x + 4, rect.end.y - 12), Vector2(rect.size.x - 8, 10)),
		Color(0, 0, 0, 0.0), Color(0, 0, 0, .10))
	# 亚克力边缘的一条亮线。
	line(view, Vector2(rect.position.x + radius, rect.position.y + 1.2),
		Vector2(rect.end.x - radius, rect.position.y + 1.2), Color(1, 1, .94, .70), 1.2)
	# 两端各一颗黄铜螺丝。
	for side in [rect.position.x + 7, rect.end.x - 7]:
		rivet(view, Vector2(side, rect.get_center().y), 2.8)

# ---------------------------------------------------------------- 黄铜结构

## 黄铜包边：外亮内暗，像一条压进漆面里的金属线。
static func brass_frame(view, rect: Rect2, radius: int = 18, alpha: float = .5, width: float = 2.0) -> void:
	box(view, rect, Color.TRANSPARENT, Color(BRASS_LIGHT, alpha * .55), radius, 1)
	box(view, rect.grow(-2.0), Color.TRANSPARENT, Color(BRASS_DEEP, alpha * .55), maxi(1, radius - 2), 1)
	# 顶边一条高光，底边一条暗影，金属才有厚度。
	line(view, Vector2(rect.position.x + radius, rect.position.y + .8),
		Vector2(rect.end.x - radius, rect.position.y + .8), Color(BRASS_GLOW, alpha * .9), width)
	line(view, Vector2(rect.position.x + radius, rect.position.y + 2.4),
		Vector2(rect.end.x - radius, rect.position.y + 2.4), Color(BRASS, alpha * .35), 1.0)
	line(view, Vector2(rect.position.x + radius, rect.end.y - .8),
		Vector2(rect.end.x - radius, rect.end.y - .8), Color(BRASS_DEEP, alpha * .9), width)

static func rivet(view, center: Vector2, radius: float = 3.2) -> void:
	disc(view, center + Vector2(0, radius * .45), radius * 1.02, Color(0, 0, 0, .34))
	disc(view, center, radius, BRASS_DEEP)
	disc(view, center, radius * .76, BRASS)
	disc(view, center - Vector2(radius * .28, radius * .34), radius * .34, BRASS_GLOW)

## 内腔：一块嵌进机身里的凹面，顶暗底亮。
static func recess(view, rect: Rect2, radius: int = 12, fill: Color = ENAMEL_DEEP) -> void:
	box(view, rect, fill, Color("091a11"), radius, 2)
	vgrad(view, Rect2(rect.position + Vector2(2, 2), Vector2(rect.size.x - 4, minf(18.0, rect.size.y * .22))),
		Color(0, 0, 0, .55), Color(0, 0, 0, 0.0))
	line(view, Vector2(rect.position.x + radius, rect.end.y - 1.4),
		Vector2(rect.end.x - radius, rect.end.y - 1.4), Color(1.0, .92, .74, .13), 1.2)

# ---------------------------------------------------------------- 玻璃

## 玻璃罩：斜向反光 + 顶部冷光 + 底部内阴影。alpha 很低，只加质感。
static func glass(view, rect: Rect2, radius: int, strength: float = 1.0) -> void:
	if rect.size.x <= 2.0 or rect.size.y <= 2.0:
		return
	var inner := rect.grow(-2)
	var sweep := minf(inner.size.x * .26, 46.0)
	view.draw_colored_polygon(PackedVector2Array([
		Vector2(inner.position.x + inner.size.x * .10, inner.position.y),
		Vector2(inner.position.x + inner.size.x * .10 + sweep, inner.position.y),
		Vector2(inner.position.x + inner.size.x * .10 + sweep * .10, inner.end.y),
		Vector2(inner.position.x + inner.size.x * .10 - sweep * .55, inner.end.y)]),
		Color(1, 1, 1, .065 * strength))
	# 顶部一层薄薄的反光，玻璃不是平的。
	vgrad(view, Rect2(inner.position, Vector2(inner.size.x, minf(6.0, inner.size.y * .2))),
		Color(1, 1, .96, .07 * strength), Color(1, 1, .96, 0.0))

# ---------------------------------------------------------------- 光点

## 光点纹理：一张 64×64 的白色圆盘，边缘 1px 羽化，按需拉伸并着色。
## `draw_circle()` 每次都要重建抗锯齿多边形，实测 24 个要 0.39 ms；
## 换成一整张纹理后同一批只要 0.03 ms，圆的大小与边缘观感不变。
const DISC_PIXELS := 64
static var _disc: Texture2D = null

static func disc_texture() -> Texture2D:
	if _disc != null:
		return _disc
	var image := Image.create(DISC_PIXELS, DISC_PIXELS, false, Image.FORMAT_RGBA8)
	var half := float(DISC_PIXELS) * .5
	var feather := 1.2 / half
	for y in range(DISC_PIXELS):
		for x in range(DISC_PIXELS):
			var distance := Vector2(float(x) + .5 - half, float(y) + .5 - half).length() / half
			image.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - distance) / feather, 0.0, 1.0)))
	_disc = ImageTexture.create_from_image(image)
	return _disc

static func disc(view, center: Vector2, radius: float, color: Color) -> void:
	if radius <= .05 or color.a <= .002:
		return
	view.draw_texture_rect(disc_texture(),
		Rect2(center.x - radius, center.y - radius, radius * 2.0, radius * 2.0), false, color)

## 压扁的圆盘：灯格里的亮斑按格子的高宽比压成椭圆，不糊到相邻格上。
static func ellipse(view, center: Vector2, radius: float, squash: float, color: Color) -> void:
	if radius <= .05 or color.a <= .002:
		return
	view.draw_texture_rect(disc_texture(),
		Rect2(center.x - radius, center.y - radius * squash, radius * 2.0, radius * squash * 2.0), false, color)

# ---------------------------------------------------------------- 灯珠

## 真实灯泡：黄铜灯座 + 琥珀玻璃罩 + 灯丝 + 发光核心。
## `power` 0 是熄灭，1 是满亮；熄灭时也保留灯丝与玻璃反光。
static func bulb(view, center: Vector2, radius: float, power: float, tint: Color = AMBER) -> void:
	bead(view, center, radius, tint, power)

# ---------------------------------------------------------------- 七段数码管

const SEGMENTS := {
	"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc",
	"5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg",
	"-": "g",
}
const DIGITS := "0123456789"

## 一位数字。`rect` 是斜体七段的外接框；熄灭的段仍然画出来，只是很暗。
static func digit(view, rect: Rect2, glyph: String, color: Color, lit: bool = true) -> void:
	var w := rect.size.x
	var h := rect.size.y
	var t := maxf(2.0, w * .17)
	var gap := t * .55
	var hot: Color = color if lit else AMBER_DEAD
	var segments := str(SEGMENTS.get(glyph, ""))
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var xm := x0 + w * .5
	var ym := y0 + h * .5
	seg(view, Vector2(x0 + t * .7 + gap, y0 + t * .5), Vector2(x1 - t * .7 - gap, y0 + t * .5), t, hot, lit, "a", segments)
	seg(view, Vector2(x1 - t * .5, y0 + t * .7 + gap), Vector2(x1 - t * .5, ym - gap), t, hot, lit, "b", segments)
	seg(view, Vector2(x1 - t * .5, ym + gap), Vector2(x1 - t * .5, y1 - t * .7 - gap), t, hot, lit, "c", segments)
	seg(view, Vector2(x0 + t * .7 + gap, y1 - t * .5), Vector2(x1 - t * .7 - gap, y1 - t * .5), t, hot, lit, "d", segments)
	seg(view, Vector2(x0 + t * .5, ym + gap), Vector2(x0 + t * .5, y1 - t * .7 - gap), t, hot, lit, "e", segments)
	seg(view, Vector2(x0 + t * .5, y0 + t * .7 + gap), Vector2(x0 + t * .5, ym - gap), t, hot, lit, "f", segments)
	seg(view, Vector2(x0 + t * .7 + gap, ym), Vector2(x1 - t * .7 - gap, ym), t, hot, lit, "g", segments)

static func seg(view, from: Vector2, to: Vector2, t: float, color: Color, lit: bool, flag: String, active: String) -> void:
	if not flag in active:
		# 熄灭的段：一条很暗的斜角，数码窗在关机状态下仍然是有结构的。
		line(view, from, to, Color(AMBER_DEAD, .55), t * .58)
		return
	if lit:
		line(view, from, to, Color(color, .18), t * 2.05)
		line(view, from, to, Color(color, .40), t * 1.35)
	line(view, from, to, color, t)

const CHAR_WIDTH := .74

## 数字墨迹在整行行盒里的位置（都以字号为单位）：
## 中心 .72 em、高度 .80 em。中央金额用它们把数字对准视觉中心。
const INK_CENTER := .72
const INK_HEIGHT := .80

## 每个字符在数码管里真正占的宽度（以数字高度为单位）。
static func glyph_width(glyph: String, height: float) -> float:
	match glyph:
		",": return height * .26
		".": return height * .20
		" ": return height * .34
		"-": return height * .52
		"+": return height * .52
	if glyph in DIGITS:
		return height * CHAR_WIDTH
	return 0.0

## 千位逗号：一段斜向的短楔，落在基线上。和数字同色，自带一点发光。
static func comma(view, rect: Rect2, color: Color) -> void:
	if rect.size.x <= 0.0:
		return
	var w := rect.size.x
	var h := rect.size.y
	var top := Vector2(rect.position.x + w * .74, rect.end.y - h * .30)
	var bottom := Vector2(rect.position.x + w * .30, rect.end.y - h * .01)
	view.draw_line(top, bottom, Color(color, .20), maxf(3.0, w * .80), true)
	view.draw_line(top, bottom, color, maxf(2.0, w * .46), true)

## 小数点：一个方点，压在基线上。
static func dot(view, rect: Rect2, color: Color) -> void:
	var size := rect.size.x * .62
	view.draw_rect(Rect2(Vector2(rect.position.x + rect.size.x * .18, rect.end.y - size * 1.05),
		Vector2(size, size)), color, true)

## 一个字符：数字走七段，标点走各自的小图形。
static func glyph(view, rect: Rect2, text: String, color: Color) -> void:
	match text:
		",": comma(view, rect, color)
		".": dot(view, rect, color)
		_:
			if text in DIGITS or text == "-":
				digit(view, rect, text, color, true)

## 一串数字。`area` 是数字区；位数不足时右对齐，位数过多时整体缩窄。
static func digits(view, area: Rect2, text: String, color: Color, spacing: float = .18) -> void:
	var count := text.length()
	if count <= 0 or area.size.x <= 0.0:
		return
	var height := area.size.y
	var widths := PackedFloat32Array()
	widths.resize(count)
	var total := 0.0
	for i in range(count):
		var width := glyph_width(text.substr(i, 1), height)
		widths[i] = width
		total += width
	var gap := height * spacing
	total += gap * float(count - 1)
	if total <= 0.0:
		return
	if total > area.size.x:
		var scale := area.size.x / total
		height *= scale
		total *= scale
		gap *= scale
		for i in range(count):
			widths[i] *= scale
	var cursor := area.end.x - total
	for i in range(count):
		var width := widths[i]
		if width > 0.0:
			glyph(view, Rect2(Vector2(cursor, area.position.y + (area.size.y - height) * .5),
				Vector2(width, height)), text.substr(i, 1), color)
		cursor += width + gap

## 同一串字的实际宽度。给需要预留位置的调用方（数字滚动、右对齐）使用。
static func measure(text: String, height: float, spacing: float = .18) -> float:
	var total := 0.0
	for i in range(text.length()):
		total += glyph_width(text.substr(i, 1), height)
	return total + height * spacing * maxf(0.0, float(text.length() - 1))

## 金额/读数在给定区域里的最大字号：位数少就撑满整块，位数多就按宽度收紧。
static func fit_points(font: Font, text: String, area: Rect2, max_points: int,
		min_points: int = 10, padding: float = 8.0, ink: float = INK_HEIGHT) -> int:
	if font == null or text.is_empty() or area.size.x <= 0.0 or area.size.y <= 0.0:
		return max_points
	var top := maxi(min_points, max_points)
	var width_limit: float = maxf(1.0, area.size.x - padding)
	var height_limit: float = area.size.y / maxf(ink, .1)
	top = mini(top, maxi(min_points, floori(height_limit)))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, top).x
	var scale := minf(1.0, width_limit / maxf(width, 1.0))
	var points := clampi(floori(float(top) * scale), min_points, top)
	for attempt in range(8):
		if points <= min_points:
			break
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x <= width_limit:
			break
		points -= 1
	return points

## 放大（脉冲、弹跳）之后仍然不越出数字区的最大倍率。
static func scale_room(area: Rect2, text_size: Vector2, padding: float = 6.0) -> float:
	if text_size.x <= 0.0 or text_size.y <= 0.0:
		return 1.0
	return clampf(minf((area.size.x - padding) / text_size.x, (area.size.y - padding * .5) / text_size.y),
		1.0, 1.35)

# ---------------------------------------------------------------- 铭牌 / 按键

## 实体铭牌：黄铜框 + 深暖色底面 + 顶部受光，文字是压出来的金字。
## `lit` 从 0（暗铜）到 1（点亮）。
static func plate(view, rect: Rect2, radius: int, lit: float, tone: Color = BRASS) -> void:
	contact_shadow(view, rect.grow(-1), radius, 2.0, .26)
	metal_frame(view, rect, radius, tone, .7 + .3 * lit)
	var face := rect.grow(-2.2)
	fill_round(view, face, maxf(2.0, radius - 2.0),
		Color("5a3a22").lerp(Color("7d4a22"), lit * .55),
		Color("33200f").lerp(Color("54301a"), lit * .45))
	# 铭牌内部：顶部一条受光、底部一条暗边，像一块压铸出来的铜牌。
	line(view, Vector2(face.position.x + radius * .7, face.position.y + .8),
		Vector2(face.end.x - radius * .7, face.position.y + .8), Color(BRASS_GLOW, .18 + .40 * lit), 1.1)
	line(view, Vector2(face.position.x + radius * .7, face.end.y - .9),
		Vector2(face.end.x - radius * .7, face.end.y - .9), Color(0, 0, 0, .30), 1.1)
	if lit > 0.02:
		fill_round(view, face.grow(-1), maxf(2.0, radius - 3.0), Color(1, .78, .38, .16 * lit), Color(1, .55, .20, .04 * lit))

## 实体按键：金属底座 → 亚克力面板 → 曲面高光 → 按压下沉。
## 返回按键当前的面盖矩形，调用方在同一位置画角色与文字。
static func keycap(view, rect: Rect2, radius: int, face: Color, edge: Color, lift: float = 0.0,
		enabled: bool = true, hover: float = 0.0) -> Rect2:
	var travel := 3.2 * lift
	# 底座：一圈金属承托 + 贴着面板的接触阴影。
	contact_shadow(view, rect.grow(-.5), radius, 5.0 - travel * .3, .30)
	var base := Rect2(rect.position + Vector2(-2, 2.2 - travel * .3), rect.size + Vector2(4, 4))
	metal_frame(view, base, radius + 1.0, edge, .55 if enabled else .30)
	var top := Rect2(rect.position + Vector2(0, travel), rect.size)
	var tone: Color = face
	if not enabled:
		tone = face.lerp(Color("6b5f4c"), .30).darkened(.10)
	elif hover > 0.0:
		tone = face.lightened(.06 + .05 * hover)
	# 面盖：上亮下暗的亚克力，圆角渐变（不再是盖住圆角的方块）。
	fill_round(view, top, radius, tone.lightened(.14), tone.darkened(.10))
	# 曲面高光：左上一条宽柔的亮带 + 一道窄的镜面反光。
	ellipse(view, Vector2(top.position.x + top.size.x * .30, top.position.y + top.size.y * .22),
		top.size.x * .34, .40, Color(1, 1, .97, .30 if enabled else .10))
	line(view, Vector2(top.position.x + radius * .6, top.position.y + 1.2),
		Vector2(top.end.x - radius * .6, top.position.y + 1.2),
		Color(1, 1, .95, .75 if enabled else .25), 1.4)
	# 底缘：暗边 + 一条很淡的反弹光，按键有厚度。
	line(view, Vector2(top.position.x + radius * .6, top.end.y - 1.4),
		Vector2(top.end.x - radius * .6, top.end.y - 1.4), Color(tone.darkened(.55), .55), 1.6)
	line(view, Vector2(top.position.x + radius * .6, top.end.y - 3.0),
		Vector2(top.end.x - radius * .6, top.end.y - 3.0), Color(1, 1, .94, .16), 1.0)
	return top

## 顶灯铭牌（招牌）：奶油珐琅牌，深绿刻字，两端各一丛雏菊，四角黄铜铆钉。
static func signboard(view, rect: Rect2, text: String, font: Font, title_size: int) -> void:
	drop_shadow(view, rect, 20, .34)
	# 黄铜外框：一整圈压铸金属，顶边受光、底边压暗。
	metal_plate(view, rect.grow(3), 20)
	# 奶油牌面：两层，外面一层略深，读作一块有厚度的搪瓷板。
	box(view, rect, CREAM_MID, Color("8f6532"), 17, 1)
	box(view, rect.grow(-2), Color("fdf2d8"), Color("f2ddb4"), 15, 1)
	vgrad(view, Rect2(rect.position + Vector2(6, 3), Vector2(rect.size.x - 12, rect.size.y * .48)),
		Color(1, 1, .98, .55), Color(1, 1, .98, 0.0))
	vgrad(view, Rect2(Vector2(rect.position.x + 6, rect.end.y - 10), Vector2(rect.size.x - 12, 8)),
		Color(0, 0, 0, 0.0), Color(0, 0, 0, .12))
	# 内嵌的一道细金线，像压进珐琅里的边。
	box(view, rect.grow(-5.5), Color.TRANSPARENT, Color("c79a55", .85), 12, 1)
	line(view, Vector2(rect.position.x + 16, rect.position.y + 6.5),
		Vector2(rect.end.x - 16, rect.position.y + 6.5), Color(1, 1, .96, .70), 1.2)
	# 标题：深绿粗体 + 一条奶油高光，读起来是凸起的珐琅字。
	var width: float = rect.size.x
	var baseline := rect.position.y + rect.size.y * .5 + float(title_size) * .35
	view.draw_string(font, Vector2(rect.position.x + 1.2, baseline + 2.2), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, title_size, Color("ffffff", .35))
	view.draw_string(font, Vector2(rect.position.x, baseline), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, title_size, Color("3f6329"))
	# 四角铆钉。
	for corner in [Vector2(rect.position.x + 9, rect.position.y + 9),
			Vector2(rect.end.x - 9, rect.position.y + 9),
			Vector2(rect.position.x + 9, rect.end.y - 9),
			Vector2(rect.end.x - 9, rect.end.y - 9)]:
		rivet(view, corner, 2.6)
	# 两端雏菊与叶片。
	for side in [-1.0, 1.0]:
		var anchor := Vector2(rect.get_center().x + side * (rect.size.x * .5 + 3), rect.get_center().y + 4)
		sprig(view, anchor, side, 17.0)

## 金属板：黄铜渐变 + 上下亮暗边，招牌外框与底座共用。
static func metal_plate(view, rect: Rect2, radius: int) -> void:
	box(view, rect, BRASS_DEEP, Color("4f2f0b"), radius, 1)
	vgrad(view, Rect2(rect.position + Vector2(1.5, 1.5), Vector2(rect.size.x - 3, rect.size.y - 3)),
		BRASS_LIGHT, BRASS_DEEP)
	line(view, Vector2(rect.position.x + radius, rect.position.y + 1.6),
		Vector2(rect.end.x - radius, rect.position.y + 1.6), BRASS_GLOW, 1.4)
	line(view, Vector2(rect.position.x + radius, rect.end.y - 1.6),
		Vector2(rect.end.x - radius, rect.end.y - 1.6), Color("4f2f0b"), 1.6)

## 一段缠在边框上的藤：一条主茎 + 三片叶子。纯装饰。
static func vine(view, anchor: Vector2, side: float, size: float, tone: Color = MINT) -> void:
	var dir := Vector2(side, 0)
	var tip := anchor + dir * size * 1.5 + Vector2(0, -size * .55)
	line(view, anchor, tip, Color("3f6b3c", .65), 1.6)
	for i in range(3):
		var at := anchor.lerp(tip, .35 + .24 * float(i))
		var flip := 1.0 if i % 2 == 0 else -1.0
		leaf(view, at, Vector2(dir.x, .55 * flip), size * (.62 - .08 * float(i)), tone)

static func leaf(view, at: Vector2, direction: Vector2, size: float, tone: Color = MINT) -> void:
	var normal := Vector2(-direction.y, direction.x)
	var mid := at + direction * size * .55
	view.draw_colored_polygon(PackedVector2Array([
		at, mid + normal * size * .38, at + direction * size * 1.15, mid - normal * size * .38]),
		Color("3f7a42"))
	view.draw_colored_polygon(PackedVector2Array([
		at + direction * size * .12, mid + normal * size * .22,
		at + direction * size * .98, mid - normal * size * .20]), Color("63a05a"))
	line(view, at, at + direction * size * 1.05, Color(1, 1, .88, .45), 1.0)

## 一丛叶片 + 两朵雏菊：招牌两端、机台底角的田园点缀。
static func sprig(view, anchor: Vector2, side: float, size: float) -> void:
	for index in range(3):
		var angle := -0.5 + float(index) * .55
		var dir := Vector2(side * cos(angle), sin(angle) - .25)
		leaf(view, anchor + Vector2(0, 2), dir.normalized(), size * (.85 + .12 * float(index)))
	daisy(view, anchor + Vector2(side * size * .55, -size * .42), size * .40, side)
	daisy(view, anchor + Vector2(-side * size * .16, -size * .62), size * .30, side)

## 雏菊：八片白花瓣 + 金色花心 + 一圈暗环。
static func daisy(view, center: Vector2, radius: float, _side: float = 1.0) -> void:
	disc(view, center + Vector2(0, radius * .18), radius * 1.12, Color(0, 0, 0, .16))
	for index in range(8):
		var angle := TAU * float(index) / 8.0 + .2
		var petal := center + Vector2(cos(angle), sin(angle)) * radius * .62
		ellipse(view, petal, radius * .46, .70, Color("fffdf2"))
		ellipse(view, petal + Vector2(0, radius * .06), radius * .30, .70, Color("f2e6cf"))
	disc(view, center, radius * .44, Color("e8a52e"))
	disc(view, center - Vector2(0, radius * .08), radius * .34, Color("ffd05a"))
	disc(view, center - Vector2(radius * .10, radius * .16), radius * .14, Color("fff0b4"))

## 草丛：五六片弯叶，用在机台底角与奖盘边缘。
static func grass(view, anchor: Vector2, size: float, flip: float = 1.0) -> void:
	for index in range(5):
		var lean := (float(index) - 2.0) * .34
		var tip := anchor + Vector2(lean * size * flip, -size * (.55 + .22 * absf(float(index) - 2.0)))
		var bow := anchor + Vector2(lean * size * .35 * flip, -size * .30)
		var color := Color("4f8a46") if index % 2 == 0 else Color("6aa855")
		view.draw_polyline(PackedVector2Array([anchor, bow, tip]), color, 2.0, true)

# ---------------------------------------------------------------- 田园纹样（中央盘面）

## 中央墨绿底板上的一组低对比田园刻纹：远山、田垄、风车、小屋、太阳、灌木。
## 用两种接近底色的绿填形状，像压进珐琅里的暗花，不抢中央金额的视线。
static func pastoral_scene(view, rect: Rect2, strength: float = 1.0) -> void:
	var ink := Color(0.03, .12, .07, .55 * strength)
	var soft := Color(0.62, .88, .66, .26 * strength)
	var glow := Color(1, .93, .70, .12 * strength)
	var horizon := rect.position.y + rect.size.y * .50
	# 天空：顶部一层很淡的亮色。
	vgrad(view, Rect2(rect.position, Vector2(rect.size.x, rect.size.y * .55)),
		Color(soft, soft.a * .28), Color(soft, 0.0))
	# 太阳：右上角，圆盘 + 放射光。
	var sun := Vector2(rect.end.x - rect.size.x * .14, rect.position.y + rect.size.y * .22)
	disc(view, sun, 13.0, Color(glow, glow.a * 1.3))
	disc(view, sun, 8.0, Color(1, .95, .74, .16 * strength))
	for index in range(12):
		var angle := float(index) * TAU / 12.0
		line(view, sun + Vector2(cos(angle), sin(angle)) * 17,
			sun + Vector2(cos(angle), sin(angle)) * 26, Color(glow, glow.a * .9), 1.2)
	# 远山：只留刻线，不填色——填色会在中央屏后面糊成一条暗带。
	for layer in range(2):
		var ridge := PackedVector2Array()
		var base := horizon - 6.0 + float(layer) * 10.0
		for step in range(9):
			var t := float(step) / 8.0
			var x := rect.position.x + rect.size.x * t
			var y := base - sin(t * PI * 2.0 + float(layer) * .6) * (7.0 + float(layer) * 4.0)
			ridge.append(Vector2(x, y))
		view.draw_polyline(ridge, Color(soft, soft.a * (.85 - .25 * float(layer))), 1.3, true)
		view.draw_polyline(ridge, Color(ink, ink.a * .45), 1.0, true)
	# 田垄：下半部几条向远处收拢的弧线。
	for row in range(4):
		var y := rect.end.y - 8.0 - float(row) * 9.0
		var inset := 10.0 + float(row) * 12.0
		var arc := PackedVector2Array()
		for step in range(11):
			var t := float(step) / 10.0
			arc.append(Vector2(rect.position.x + inset + (rect.size.x - inset * 2.0) * t,
				y + sin(t * PI) * (3.0 + float(row) * 1.2)))
		view.draw_polyline(arc, Color(soft, soft.a * 1.6), 1.2, true)
	# 风车：左下角，塔身 + 四片叶 + 一轮小光。
	var mill := Vector2(rect.position.x + rect.size.x * .10, rect.end.y - 24)
	var hub := mill + Vector2(0, -27)
	view.draw_colored_polygon(PackedVector2Array([
		mill + Vector2(-7, 0), mill + Vector2(-3, -24), mill + Vector2(3, -24), mill + Vector2(7, 0)]),
		Color(ink, ink.a * .85))
	view.draw_polyline(PackedVector2Array([mill + Vector2(-10, 0), mill + Vector2(-5, -26),
		mill + Vector2(5, -26), mill + Vector2(10, 0)]), Color(soft, soft.a * 1.9), 1.4, true)
	for index in range(4):
		var angle := float(index) * TAU / 4.0 + .35
		var tip := hub + Vector2(cos(angle) * 19, sin(angle) * 19)
		line(view, hub, tip, Color(soft, soft.a * 2.0), 1.4)
		var normal := Vector2(-sin(angle), cos(angle))
		view.draw_colored_polygon(PackedVector2Array([
			hub + normal * 2.2, tip + normal * 1.2, tip - normal * 7.0, hub - normal * 2.2]),
			Color(soft, soft.a * 1.4))
	disc(view, hub, 2.8, Color(soft, soft.a * 2.6))
	# 小屋：右下角，斜屋顶 + 亮窗 + 烟囱 + 一圈篱笆。
	var hut := Vector2(rect.end.x - rect.size.x * .13, rect.end.y - 22)
	view.draw_colored_polygon(PackedVector2Array([
		hut + Vector2(-14, 0), hut + Vector2(-14, -13), hut + Vector2(0, -24),
		hut + Vector2(14, -13), hut + Vector2(14, 0)]), Color(ink, ink.a * .80))
	view.draw_polyline(PackedVector2Array([hut + Vector2(-16, 0), hut + Vector2(-16, -14),
		hut + Vector2(0, -26), hut + Vector2(16, -14), hut + Vector2(16, 0)]),
		Color(soft, soft.a * 2.2), 1.5, true)
	view.draw_rect(Rect2(hut + Vector2(4, -18), Vector2(5, 8)), Color(1, .88, .55, .32 * strength), true)
	line(view, hut + Vector2(6.5, -18), hut + Vector2(6.5, -10), Color(1, .95, .8, .22), 1.0)
	line(view, hut + Vector2(-3, -10), hut + Vector2(8, -10), Color(soft, soft.a * 1.6), 1.0)
	for step in range(5):
		var x := hut.x - 34 + float(step) * 7.0
		line(view, Vector2(x, hut.y), Vector2(x, hut.y - 7), Color(soft, soft.a * 1.2), 1.0)
	line(view, Vector2(hut.x - 35, hut.y - 4), Vector2(hut.x - 3, hut.y - 4), Color(soft, soft.a * 1.2), 1.0)
	# 灌木与小树：靠地平线的一串圆。
	for index in range(5):
		var bush := Vector2(rect.position.x + rect.size.x * (.26 + .11 * float(index)),
			horizon + 4.0 - float(index % 2) * 4.0)
		disc(view, bush, 6.0 - float(index % 2), Color(ink, ink.a * .9))
		disc(view, bush + Vector2(-1, -1.5), 3.8, Color(soft, soft.a * 1.8))
	# 盘面暗角：四周压一圈，让中央的读数更集中。
	vgrad(view, Rect2(rect.position, Vector2(rect.size.x, 16)),
		Color(0, 0, 0, .18 * strength), Color(0, 0, 0, 0.0))
	vgrad(view, Rect2(Vector2(rect.position.x, rect.end.y - 20), Vector2(rect.size.x, 18)),
		Color(0, 0, 0, 0.0), Color(0, 0, 0, .24 * strength))

# ---------------------------------------------------------------- 铜牌文字

static func engrave(view, font: Font, text: String, rect: Rect2, points: int, color: Color,
		shadow: Color = Color("2a1408")) -> void:
	var width := rect.size.x
	var baseline := rect.position.y + rect.size.y * .5 + points * .35
	view.draw_string(font, Vector2(rect.position.x + 1, baseline + 1.8), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, points, Color(shadow, .80))
	view.draw_string(font, Vector2(rect.position.x, baseline), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, points, color)

## 奶油底上的深色刻字：先一层奶油高光，再压深色，像印在亚克力背面。
static func print_text(view, font: Font, text: String, rect: Rect2, points: int, color: Color) -> void:
	var width := rect.size.x
	var baseline := rect.position.y + rect.size.y * .5 + points * .34
	view.draw_string(font, Vector2(rect.position.x, baseline + 1.2), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, points, Color(1, 1, .95, .55))
	view.draw_string(font, Vector2(rect.position.x, baseline), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, points, color)
