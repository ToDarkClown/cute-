extends RefCounted
## 田园复古实体机台的材质与部件绘制。
##
## 这里只画东西：不读钱包、不写存档、不掷骰、不认识奖项规则。
## 所有尺寸都由调用方给出，同一个部件在机台、图鉴、历史里复用同一套材质，
## 保证整台机器看起来是一次成型的，而不是几个不同风格的组件拼起来。
##
## 第三阶段的演出层可以直接复用 `lamp_rect()` / `lamp_center()` / `bulb_center()`
## 之外的视觉锚点，也可以继续调用这里的 `bulb()`、`glass()`、`brass_frame()`。

# ---------------------------------------------------------------- 调色板

const WOOD_DEEP := Color("241509")
const WOOD_MID := Color("3d2717")
const WOOD_WARM := Color("5a3820")
const WOOD_EDGE := Color("6f4726")
const WOOD_GRAIN := Color("1b0f07")

const BRASS_DEEP := Color("7a5620")
const BRASS := Color("c39a52")
const BRASS_LIGHT := Color("f0d08c")
const BRASS_GLOW := Color("ffe9b8")

const ENAMEL := Color("17352c")
const ENAMEL_DEEP := Color("0d2119")
const ENAMEL_LIGHT := Color("265243")

const CREAM := Color("f4e4c4")
const CREAM_WARM := Color("e8d3ab")
const CREAM_SHADE := Color("c9b189")
const INK := Color("3b2a1c")
const INK_SOFT := Color("6b533a")

const GLASS_DARK := Color("0a1410")
const GLASS_MID := Color("122019")
const AMBER := Color("ffb45a")
const AMBER_HOT := Color("ffe3a8")
const AMBER_DEAD := Color("432c17")
const MINT := Color("9fd8bd")

const RED_ENAMEL := Color("6d2a22")
const RED_ENAMEL_LIGHT := Color("8f3b30")
const GOLD_FACE := Color("f6d79a")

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
	view.draw_polygon(PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))

## 横向渐变。
static func hgrad(view, rect: Rect2, left: Color, right: Color) -> void:
	view.draw_polygon(PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([left, right, right, left]))

static func line(view, from: Vector2, to: Vector2, color: Color, width: float = 1.0) -> void:
	view.draw_line(from, to, color, width, true)

# ---------------------------------------------------------------- 木壳

## 深色木质机壳：内凹的板材、沿边高光、木纹与四角铆钉。
## 机台、图鉴、历史三处都用同一块木头，只是尺寸不同。
static func wood_shell(view, rect: Rect2, radius: int = 26) -> void:
	box(view, rect, WOOD_DEEP, Color("140c05"), radius, 2)
	var face := rect.grow(-3)
	box(view, face, WOOD_MID, WOOD_EDGE, maxi(2, radius - 3), 1)
	# 上亮下暗：一块被顶灯照着的旧木板。
	vgrad(view, Rect2(face.position + Vector2(4, 3), Vector2(face.size.x - 8, face.size.y * .34)),
		Color(1.0, .82, .55, .10), Color(1.0, .82, .55, 0.0))
	vgrad(view, Rect2(Vector2(face.position.x + 4, face.position.y + face.size.y * .62),
		Vector2(face.size.x - 8, face.size.y * .38 - 3)), Color(0, 0, 0, 0.0), Color(0, 0, 0, .30))
	wood_grain(view, face.grow(-6), 6)
	# 两块木板的拼接缝：竖向一条，让它不再像一块塑料。
	line(view, Vector2(face.position.x + face.size.x * .52, face.position.y + 12),
		Vector2(face.position.x + face.size.x * .52, face.end.y - 12), Color(0, 0, 0, .26), 1.4)
	line(view, Vector2(face.position.x + face.size.x * .52 + 1.4, face.position.y + 12),
		Vector2(face.position.x + face.size.x * .52 + 1.4, face.end.y - 12), Color(1.0, .86, .66, .07), 1.0)
	# 板缝：上下各一条，读作几块木头拼起来的机壳。
	line(view, Vector2(face.position.x + 14, face.position.y + 2.5),
		Vector2(face.end.x - 14, face.position.y + 2.5), Color(1.0, .88, .68, .16), 1.4)
	line(view, Vector2(face.position.x + 14, face.end.y - 3.0),
		Vector2(face.end.x - 14, face.end.y - 3.0), Color(0, 0, 0, .42), 1.8)

## 机台整体的环境光：顶部一盏暖灯，四周一圈压暗。
static func ambient(view, rect: Rect2) -> void:
	# 内缩 12px：整块木壳是圆角，渐变不能画到四个角上，否则角落就不透明了。
	var inner := rect.grow(-12)
	vgrad(view, Rect2(inner.position, Vector2(inner.size.x, inner.size.y * .34)),
		Color(1.0, .84, .56, .055), Color(1.0, .84, .56, 0.0))
	vgrad(view, Rect2(Vector2(inner.position.x, inner.position.y + inner.size.y * .70),
		Vector2(inner.size.x, inner.size.y * .30)), Color(0, 0, 0, 0.0), Color(0, 0, 0, .16))
	var halo := Color(1.0, .88, .62, .05)
	view.draw_polygon(PackedVector2Array([
		inner.position, Vector2(inner.position.x + inner.size.x * .22, inner.position.y),
		Vector2(inner.position.x, inner.position.y + inner.size.y * .30)]), PackedColorArray([halo, Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))
	view.draw_polygon(PackedVector2Array([
		Vector2(inner.end.x, inner.position.y), inner.end,
		Vector2(inner.end.x, inner.position.y + inner.size.y * .30)]), PackedColorArray([halo, Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))

static func wood_grain(view, rect: Rect2, rows: int) -> void:
	for row in range(rows):
		var y := rect.position.y + rect.size.y * (float(row) + .5) / float(rows)
		var points := PackedVector2Array()
		var steps := 4
		for step in range(steps + 1):
			var x := rect.position.x + rect.size.x * float(step) / float(steps)
			var bend := sin(float(step) * 1.7 + float(row) * 2.3) * 2.6
			points.append(Vector2(x, y + bend))
		var tone := Color(WOOD_GRAIN, .20 + .05 * float(row % 3))
		line(view, points[0], points[1], tone, 1.2)
		for i in range(1, points.size() - 1):
			line(view, points[i], points[i + 1], tone, 1.3 if i % 2 == 0 else .8)

## 黄铜包边：外亮内暗，像一条压进木头里的金属线。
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
	view.draw_circle(center + Vector2(0, radius * .45), radius * 1.02, Color(0, 0, 0, .34), true, -1, true)
	view.draw_circle(center, radius, BRASS_DEEP, true, -1, true)
	view.draw_circle(center, radius * .76, BRASS, true, -1, true)
	view.draw_circle(center - Vector2(radius * .28, radius * .34), radius * .34, BRASS_GLOW, true, -1, true)

## 内腔：一块嵌进木板里的凹面，顶暗底亮。
static func recess(view, rect: Rect2, radius: int = 12, fill: Color = ENAMEL_DEEP) -> void:
	box(view, rect, fill, Color("07110c"), radius, 2)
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
		Color(1, 1, 1, .055 * strength))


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
## 每帧要画 24 次，所以圆的数量保持克制，并且全部走纹理圆盘。
static func bulb(view, center: Vector2, radius: float, power: float, tint: Color = AMBER) -> void:
	var p := clampf(power, 0.0, 1.4)
	# 底座：一圈黄铜环，底部带一条投影。
	disc(view, center + Vector2(0, radius * .34), radius * 1.28, Color(0, 0, 0, .40))
	disc(view, center, radius * 1.24, Color("5a3d18"))
	disc(view, center, radius * 1.02, Color("a67a34"))
	# 玻璃罩 + 灯丝 + 高光。
	var glass := Color("a5731f").lerp(tint, .22 + .44 * p)
	disc(view, center, radius * .90, glass)
	view.draw_line(center + Vector2(-radius * .26, radius * .26),
		center + Vector2(0, -radius * .24), Color(1.0, .96, .86, .40 + .46 * p), 1.0, true)
	view.draw_line(center + Vector2(radius * .26, radius * .26),
		center + Vector2(0, -radius * .24), Color(1.0, .96, .86, .40 + .46 * p), 1.0, true)
	disc(view, center + Vector2(-radius * .30, -radius * .34), radius * .20, Color(1, 1, 1, .30 + .34 * p))
	if p <= 0.01:
		return
	# 光晕两圈 + 白热核心。
	disc(view, center, radius * (2.05 + .70 * p), Color(tint, .17 * p))
	disc(view, center, radius * 1.20, Color(tint, .34 * p))
	disc(view, center, radius * .62, Color(AMBER_HOT, .74 + .26 * p))
	disc(view, center, radius * .34, Color(1.0, .99, .94, .90 + .10 * p))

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
	var hot: Color = color if lit else Color("241608")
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
		line(view, from, to, Color(color.darkened(.55), .34 if lit else .22), t * .52)
		return
	if lit:
		line(view, from, to, Color(color, .20), t * 1.85)
		line(view, from, to, Color(color, .40), t * 1.30)
	line(view, from, to, color, t)

const CHAR_WIDTH := .74

## 数字墨迹在整行行盒里的位置（都以字号为单位）：
## 中心 .72 em、高度 .80 em。中央金额用它们把数字对准视觉中心，
## 不然 Label 的整行高度会把数字整体往下推，放大时尤其明显。
const INK_CENTER := .72
const INK_HEIGHT := .80

## 每个字符在数码管里真正占的宽度（以数字高度为单位）。
## 千位逗号与小数点是实体机上的窄字符，必须自己占一个窄位并真的画出来，
## 否则 "999,999" 会在中间空出一整位数字的宽度——这正是 V4 第二阶段的实际缺陷。
static func glyph_width(glyph: String, height: float) -> float:
	match glyph:
		",": return height * .26
		".": return height * .20
		" ": return height * .34
		"-": return height * .52
		"+": return height * .52
	if glyph in DIGITS:
		return height * CHAR_WIDTH
	# 七段管画不出来的字符不占位：宁可少一个字，也不留一个空数字。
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
## 版面不随金额位数跳动，因为外框和右边界都固定；间距按真实字宽累加。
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
## 宽度与高度同时约束，所以 11 位累计金额不会被裁掉半位，3 位小额也不会缩在角落。
## 高度按数字实际占的墨迹（大写高度 ≈ .80 em）算，不用包含行距的整行高度，
## 否则 38 pt 的整行高度就有 56 px，永远撑不满数字窗。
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
	# 字体度量不是严格线性：按实测再收几档，保证一定落进数字区。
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

## 金属铭牌：亮面时暖金，暗面时旧铜。上下两条高光给厚度。
static func plate(view, rect: Rect2, radius: int, lit: float, tone: Color = BRASS) -> void:
	var top: Color = Color("3a2a18").lerp(Color("8a6a34"), lit)
	var bottom: Color = Color("241a0f").lerp(Color("5d4420"), lit)
	box(view, rect, bottom, Color("140d06"), radius, 2)
	vgrad(view, Rect2(rect.position + Vector2(2, 1), Vector2(rect.size.x - 4, rect.size.y - 2)),
		top.lerp(tone, lit * .35), bottom)
	line(view, Vector2(rect.position.x + radius * .7, rect.position.y + 1.2),
		Vector2(rect.end.x - radius * .7, rect.position.y + 1.2),
		Color(BRASS_GLOW, .10 + .45 * lit), 1.2)
	line(view, Vector2(rect.position.x + radius * .7, rect.end.y - 1.4),
		Vector2(rect.end.x - radius * .7, rect.end.y - 1.4), Color(0, 0, 0, .40), 1.2)
	box(view, rect.grow(-1), Color.TRANSPARENT, Color(BRASS, .16 + .42 * lit), radius - 1, 1)

## 机械按键：底板 + 面盖 + 高光 + 按压位移。`lift` 为 1 时按到底。
static func keycap(view, rect: Rect2, radius: int, face: Color, edge: Color, lift: float = 0.0,
		enabled: bool = true, hover: float = 0.0) -> Rect2:
	var travel := 3.0 * lift
	var base := Rect2(rect.position + Vector2(0, 4.0 - travel * .5), rect.size)
	box(view, base, Color(0, 0, 0, .42), Color(0, 0, 0, .18), radius, 1)
	var top := Rect2(rect.position + Vector2(0, travel), rect.size)
	var tone: Color = face
	if not enabled:
		tone = face.lerp(Color("4a453c"), .55).darkened(.18)
	elif hover > 0.0:
		tone = face.lightened(.10 + .06 * hover)
	box(view, top, tone, edge if enabled else Color("5a5148"), radius, 2)
	# 面盖受光：上沿一条亮线，下沿一条暗线，中间一块更亮的斜面。
	vgrad(view, Rect2(top.position + Vector2(2, 1), Vector2(top.size.x - 4, top.size.y * .48)),
		Color(1, .95, .82, .16 if enabled else .05), Color(1, .95, .82, 0.0))
	line(view, Vector2(top.position.x + radius * .6, top.position.y + 1.4),
		Vector2(top.end.x - radius * .6, top.position.y + 1.4),
		Color(1, .96, .84, .24 if enabled else .08), 1.4)
	line(view, Vector2(top.position.x + radius * .6, top.end.y - 1.4),
		Vector2(top.end.x - radius * .6, top.end.y - 1.4), Color(0, 0, 0, .34), 1.4)
	return top

## 顶灯铭牌（招牌）：黄铜底、内凹刻字区、两侧藤蔓。
static func signboard(view, rect: Rect2, text: String, font: Font, title_size: int) -> void:
	box(view, rect, Color("2b1c0f"), Color("120a04"), 16, 2)
	plate(view, rect.grow(-2), 14, 1.0)
	vgrad(view, Rect2(rect.position + Vector2(6, 4), Vector2(rect.size.x - 12, rect.size.y * .42)),
		Color(1.0, .93, .74, .26), Color(1.0, .93, .74, 0.0))
	# 刻字底槽：文字落在一块更暗的凹面里，读起来像压铸出来的。
	var face := Rect2(rect.position + Vector2(34, 8), rect.size - Vector2(68, 16))
	box(view, face, Color(Color("3a2812"), .72), Color(BRASS_GLOW, .22), 10, 1)
	var width: float = face.size.x
	view.draw_string(font, Vector2(face.position.x, face.position.y + face.size.y * .5 + title_size * .36),
		text, HORIZONTAL_ALIGNMENT_CENTER, width, title_size, Color("2a1a0a"))
	view.draw_string(font, Vector2(face.position.x, face.position.y + face.size.y * .5 + title_size * .34),
		text, HORIZONTAL_ALIGNMENT_CENTER, width, title_size, Color("ffeec4"))
	for side in [-1.0, 1.0]:
		var anchor := Vector2(rect.get_center().x + side * (rect.size.x * .5 - 18), rect.get_center().y)
		vine(view, anchor, side, 15.0)

## 一段缠在边框上的藤：一条主茎 + 三片叶子。纯装饰。
static func vine(view, anchor: Vector2, side: float, size: float, tone: Color = MINT) -> void:
	var dir := Vector2(side, 0)
	var tip := anchor + dir * size * 1.5 + Vector2(0, -size * .55)
	line(view, anchor, tip, Color(tone.darkened(.35), .55), 1.4)
	for i in range(3):
		var at := anchor.lerp(tip, .35 + .24 * float(i))
		var flip := 1.0 if i % 2 == 0 else -1.0
		leaf(view, at, Vector2(dir.x, .55 * flip), size * (.62 - .08 * float(i)), tone)

static func leaf(view, at: Vector2, direction: Vector2, size: float, tone: Color) -> void:
	var normal := Vector2(-direction.y, direction.x)
	var mid := at + direction * size * .55
	view.draw_colored_polygon(PackedVector2Array([
		at, mid + normal * size * .38, at + direction * size * 1.15, mid - normal * size * .38]),
		Color(tone.darkened(.42), .72))
	view.draw_colored_polygon(PackedVector2Array([
		at + direction * size * .12, mid + normal * size * .22,
		at + direction * size * .98, mid - normal * size * .20]), Color(tone, .62))
	line(view, at, at + direction * size * 1.05, Color(tone.lightened(.35), .45), 1.0)

# ---------------------------------------------------------------- 铜牌文字

static func engrave(view, font: Font, text: String, rect: Rect2, points: int, color: Color,
		shadow: Color = Color("1a0f06")) -> void:
	var width := rect.size.x
	var baseline := rect.position.y + rect.size.y * .5 + points * .35
	view.draw_string(font, Vector2(rect.position.x + 1, baseline + 1.6), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, points, Color(shadow, .72))
	view.draw_string(font, Vector2(rect.position.x, baseline), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, points, color)
