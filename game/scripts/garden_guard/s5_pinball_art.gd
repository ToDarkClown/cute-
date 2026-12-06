extends RefCounted
## 花园弹珠台的材质与结构绘制工具（V2）。
##
## 只负责「画得像什么材质」与基础几何，不读存档、不碰物理。
## 统一约定：平面俯视视角；光来自左上；凸起物在右下留接触阴影（偏移 2,3）；
## 凹陷物内壁上沿压暗、下沿提亮；所有轮廓都有 1px 的受光或压暗边。

const INK := Color("22150c")
const INK_SOFT := Color("3b2617")
const CREAM := Color("f4e8cd")
const CREAM_DIM := Color("c9b294")
const CREAM_DEEP := Color("9d8462")

const WALNUT_DARK := Color("231408")
const WALNUT := Color("38210f")
const WALNUT_WARM := Color("4a2c18")
const MAPLE := Color("8a5c34")
const MAPLE_LIGHT := Color("a97646")

const BRASS_DARK := Color("5a4019")
const BRASS := Color("96722f")
const BRASS_LIGHT := Color("c9a866")
const BRASS_HI := Color("efdfb6")

const STEEL_DARK := Color("3f4a49")
const STEEL := Color("93a19f")
const STEEL_LIGHT := Color("dce7e2")

const RUBBER := Color("2a2422")
const RUBBER_LIGHT := Color("4c4340")
const RUBBER_RED := Color("7a3a33")

const FIELD := Color("2e4834")
const FIELD_LIGHT := Color("3b5940")
const FIELD_DARK := Color("1c2d22")
const SOIL := Color("463222")
const SOIL_LIGHT := Color("5a4230")
const PATH := Color("8a8368")
const PATH_LIGHT := Color("a49c7f")
const PATH_DARK := Color("615d49")
const WATER := Color("31544c")
const WATER_LIGHT := Color("4d7a6d")

const GLASS := Color("15231b")
const GLASS_LIGHT := Color("24382c")
const LAMP := Color("ffd98f")
const LAMP_DEEP := Color("d9a13f")

static var _boxes := {}
static var _glows := {}

# ---------------------------------------------------------------- 基础形状

static func plate(canvas: CanvasItem, rect: Rect2, radius: int, fill: Color,
		border: Color = Color(0, 0, 0, 0), width: int = 0) -> void:
	canvas.draw_style_box(box(radius, fill, border, width), rect)

## 只有描边、不填底的圆角框：用来做细铜线、玻璃分格。
static func bead(canvas: CanvasItem, rect: Rect2, radius: int, color: Color,
		width: float = 1.0) -> void:
	var style: StyleBoxFlat = _cache_box(radius, Color(0, 0, 0, 0), color, int(maxf(1.0, roundf(width))), false)
	canvas.draw_style_box(style, rect)

static func box(radius: int, fill: Color, border: Color = Color(0, 0, 0, 0),
		width: int = 0) -> StyleBoxFlat:
	return _cache_box(radius, fill, border, width, true)

static func _cache_box(radius: int, fill: Color, border: Color, width: int,
		centered: bool) -> StyleBoxFlat:
	var key := "%d|%s|%s|%d|%s" % [radius, fill.to_html(), border.to_html(), width, centered]
	var found: StyleBoxFlat = _boxes.get(key)
	if found != null:
		return found
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(radius)
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.draw_center = centered
	style.anti_aliasing = true
	style.corner_detail = 8
	_boxes[key] = style
	return style

## 一块面板：主体 + 左上受光边 + 右下压暗边。
static func bevel(canvas: CanvasItem, rect: Rect2, radius: int, face: Color,
		light: Color, dark: Color, thickness: float = 1.2) -> void:
	plate(canvas, rect, radius, face)
	var inset := float(radius) * .55
	canvas.draw_line(rect.position + Vector2(inset, .6),
		rect.position + Vector2(rect.size.x - inset, .6), light, thickness, true)
	canvas.draw_line(rect.position + Vector2(.6, inset),
		rect.position + Vector2(.6, rect.size.y - inset), light, thickness, true)
	canvas.draw_line(rect.position + Vector2(inset, rect.size.y - .8),
		rect.position + Vector2(rect.size.x - inset, rect.size.y - .8), dark, thickness, true)
	canvas.draw_line(rect.position + Vector2(rect.size.x - .8, inset),
		rect.position + Vector2(rect.size.x - .8, rect.size.y - inset), dark, thickness, true)

## 一块木料：底色 + 稀疏顺纹 + 上下切面。纹路故意画少，靠明暗关系说明材质。
static func wood(canvas: CanvasItem, rect: Rect2, tone: Color, horizontal: bool,
		seed_value: int, grain: float = 1.0, knots: bool = false) -> void:
	canvas.draw_rect(rect, tone)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var dark := tone.darkened(.40)
	var light := tone.lightened(.22)
	# span 是纹理排列的方向（横纹沿 y 排），run 是每条纹路的长度。
	var span := rect.size.y if horizontal else rect.size.x
	var run := rect.size.x if horizontal else rect.size.y
	var y := rng.randf_range(3.0, 7.0)
	var index := 0
	while y < span - 2.0:
		var wobble := rng.randf_range(.4, 1.1)
		var shade := dark if index % 4 else light
		var alpha := (rng.randf_range(.10, .20) if index % 4 else rng.randf_range(.07, .13)) * grain
		var points := PackedVector2Array()
		var x := -1.0
		while x <= run + 2.0:
			var offset := sin(x * .028 + index * 1.9) * wobble + sin(x * .007 + index * .4) * 1.2
			points.append(rect.position + (Vector2(x, y + offset) if horizontal else Vector2(y + offset, x)))
			x += 16.0
		canvas.draw_polyline(points, Color(shade, alpha), 1.0, true)
		y += rng.randf_range(11.0, 17.0)
		index += 1
	if knots:
		for knot in range(1):
			var center := rect.position + Vector2(rng.randf_range(.2, .8) * rect.size.x,
				rng.randf_range(.25, .75) * rect.size.y)
			var radius := rng.randf_range(3.0, 4.6) * grain
			for ring in range(2):
				canvas.draw_arc(center, radius + ring * 1.8, 0, TAU, 18, Color(dark, .14), 1.0, true)

## 圆润的转角路径：把折线在顶点处用二次贝塞尔倒角，用于轨道与铜管。
static func rounded_path(points: PackedVector2Array, radius: float,
		step: float = 3.0) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var out := PackedVector2Array([points[0]])
	for i in range(1, points.size() - 1):
		var a := points[i - 1]
		var b := points[i]
		var c := points[i + 1]
		var da := b - a
		var dc := c - b
		var la := da.length()
		var lc := dc.length()
		if la < .01 or lc < .01:
			continue
		var r := minf(radius, minf(la, lc) * .42)
		var p0 := b - da / la * r
		var p1 := b + dc / lc * r
		if out[out.size() - 1].distance_to(p0) > .4:
			out.append(p0)
		var count := maxi(2, int(r * 1.6 / step))
		for k in range(1, count + 1):
			var t := float(k) / count
			out.append(p0.lerp(b, t).lerp(b.lerp(p1, t), t))
	out.append(points[points.size() - 1])
	return out

## 沿路径法线平移，得到一条平行线（用于管状高光与阴影）。
static func offset_path(path: PackedVector2Array, distance: float,
		toward_light: bool = true) -> PackedVector2Array:
	var out := PackedVector2Array()
	if path.size() < 2:
		return path
	for i in range(path.size()):
		var prev := path[maxi(0, i - 1)]
		var next := path[mini(path.size() - 1, i + 1)]
		var dir := (next - prev).normalized()
		if dir.length_squared() < .5:
			dir = Vector2.RIGHT
		var normal := Vector2(-dir.y, dir.x)
		if toward_light and normal.dot(Vector2(-.7, -1.0)) < 0:
			normal = -normal
		out.append(path[i] + normal * distance)
	return out

## 圆管：暗底 + 主体 + 受光侧高光。高光沿路径偏移，拐弯处不断线。
static func tube(canvas: CanvasItem, path: PackedVector2Array, width: float,
		base: Color = BRASS, light: Color = BRASS_LIGHT) -> void:
	if path.size() < 2:
		return
	canvas.draw_polyline(path, base.darkened(.46), width, true)
	canvas.draw_polyline(path, base, width * .78, true)
	canvas.draw_polyline(offset_path(path, -width * .22), base.darkened(.12), width * .40, true)
	# 受光只留一条窄高光：黄铜是反光的金属，不是发光的塑料。
	canvas.draw_polyline(offset_path(path, -width * .30), light, maxf(.55, width * .16), true)
	canvas.draw_polyline(offset_path(path, width * .32), base.darkened(.34), maxf(.5, width * .14), true)

## 一段护栏：接触阴影 + 木枕底座 + 铜管 + 固定支架（螺丝只打在支架上）。
static func rail(canvas: CanvasItem, points: Array, width: float = 4.8,
		brackets: bool = true) -> void:
	var path := rounded_path(PackedVector2Array(points), 9.0, 3.0)
	if path.size() < 2:
		return
	# 枕木托底：一条压暗的接触阴影 + 一条木枕 + 顶上一根黄铜管。
	var shadow := offset_path(path, width + 4.0, false)
	for i in range(shadow.size()):
		shadow[i] += Vector2(1.8, 3.2)
	canvas.draw_polyline(shadow, Color(INK, .26), width + 2.0, true)
	# 木枕：外沿压暗、内侧受光，最后才是压在顶上的铜管。
	canvas.draw_polyline(path, Color(INK, .55), width + 4.4, true)
	canvas.draw_polyline(path, WALNUT, width + 3.4, true)
	canvas.draw_polyline(offset_path(path, -1.0), MAPLE.darkened(.10), width + 2.2, true)
	canvas.draw_polyline(offset_path(path, 1.2), WALNUT_DARK, width + 2.8, true)
	tube(canvas, path, width + .6, BRASS, BRASS_LIGHT)
	if not brackets:
		return
	# 支架只装在真正需要受力的地方：转角，以及长直段的中段。
	var raw := PackedVector2Array(points)
	for i in range(raw.size()):
		var prev: Vector2 = raw[maxi(0, i - 1)]
		var next: Vector2 = raw[mini(raw.size() - 1, i + 1)]
		if prev.distance_to(next) < 1.0:
			continue
		var turn := 0.0
		if i > 0 and i < raw.size() - 1:
			turn = absf((raw[i] - prev).angle_to(next - raw[i]))
		if turn > .25:
			bracket(canvas, raw[i], (next - prev).angle(), width)
		if i < raw.size() - 1 and raw[i].distance_to(raw[i + 1]) > 108.0:
			bracket(canvas, raw[i].lerp(raw[i + 1], .5), (next - prev).angle(), width)

## 轨道支架：一段圆头铜箍横跨铜管，中间一颗螺丝。
static func bracket(canvas: CanvasItem, p: Vector2, angle: float, width: float) -> void:
	var length := width + 4.2
	canvas.draw_set_transform(p + Vector2(.8, 1.8), angle, Vector2.ONE)
	plate(canvas, Rect2(-2.6, -length * .5, 5.2, length), 2, Color(INK, .28))
	plate(canvas, Rect2(-2.4, -length * .5 + .4, 4.8, length - .8), 2, BRASS_DARK)
	plate(canvas, Rect2(-2.0, -length * .5 + .9, 4.0, length - 1.8), 2, BRASS)
	canvas.draw_line(Vector2(-1.5, -length * .5 + 1.4), Vector2(-1.5, length * .5 - 1.0),
		Color(BRASS_HI, .55), .8, true)
	canvas.draw_set_transform(Vector2.ZERO)
	screw(canvas, p, 1.4)

static func screw(canvas: CanvasItem, p: Vector2, radius: float = 2.4,
		tone: Color = BRASS) -> void:
	canvas.draw_circle(p + Vector2(.6, .9), radius, Color(INK, .35), true, -1, true)
	canvas.draw_circle(p, radius, tone.darkened(.30), true, -1, true)
	canvas.draw_circle(p - Vector2(.35, .45), radius * .76, tone, true, -1, true)
	canvas.draw_circle(p - Vector2(.35, .45), radius * .40, tone.lightened(.18), true, -1, true)
	canvas.draw_line(p + Vector2(-radius * .52, radius * .26),
		p + Vector2(radius * .52, -radius * .26), INK_SOFT, .8, true)

static func rivet(canvas: CanvasItem, p: Vector2, tone: Color = BRASS) -> void:
	canvas.draw_circle(p + Vector2(.5, .8), 1.9, Color(INK, .32), true, -1, true)
	canvas.draw_circle(p, 1.55, tone.darkened(.22), true, -1, true)
	canvas.draw_circle(p - Vector2(.3, .4), .85, tone.lightened(.26), true, -1, true)

## 刻字：亮边压在上沿、暗字在下，像压进材料里。
static func engraved(canvas: CanvasItem, font: Font, pos: Vector2, text: String,
		size: int, ink: Color, light: Color) -> void:
	canvas.draw_string(font, pos + Vector2(0, .9), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		size, Color(light, .45))
	canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)

static func centered(canvas: CanvasItem, font: Font, center_x: float, baseline: float,
		text: String, size: int, ink: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	canvas.draw_string(font, Vector2(center_x - width * .5, baseline), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)

static func text_width(font: Font, text: String, size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

# ---------------------------------------------------------------- 渐变与形状

## 缓存一张径向渐变：光源、暗角、水面反光共用，避免每次重建。
static func glow_texture(inner: Color, outer: Color, softness: float = 1.0) -> GradientTexture2D:
	var key := "%s|%s|%.2f" % [inner.to_html(), outer.to_html(), softness]
	var found: GradientTexture2D = _glows.get(key)
	if found != null:
		return found
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, clampf(.25 * softness, .05, .8), 1.0])
	gradient.colors = PackedColorArray([inner, Color(inner, inner.a * .45), outer])
	var tex := GradientTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(.5, .5)
	tex.fill_to = Vector2(1.0, 1.0)
	tex.gradient = gradient
	_glows[key] = tex
	return tex

static func glow(canvas: CanvasItem, center: Vector2, radius: float, inner: Color,
		outer: Color, softness: float = 1.0) -> void:
	var tex := glow_texture(inner, outer, softness)
	canvas.draw_texture_rect(tex, Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false)

## 同上，但裁进指定矩形：用于台面上的光影，避免溢到机柜和窗口外的透明角。
static func glow_in(canvas: CanvasItem, center: Vector2, radius: float, inner: Color,
		outer: Color, softness: float, clip: Rect2) -> void:
	var tex := glow_texture(inner, outer, softness)
	var full := Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	var area := full.intersection(clip)
	if area.size.x <= .5 or area.size.y <= .5:
		return
	var texture_size := Vector2(tex.width, tex.height)
	var src := Rect2((area.position - full.position) / full.size * texture_size,
		area.size / full.size * texture_size)
	canvas.draw_texture_rect_region(tex, area, src)

## 椭圆轮廓点集。
static func ellipse(center: Vector2, rx: float, ry: float, count: int = 48,
		rotation: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(count):
		var a := TAU * i / count
		out.append(center + Vector2(cos(a) * rx, sin(a) * ry).rotated(rotation))
	return out

static func open(path: PackedVector2Array) -> PackedVector2Array:
	var out := path.duplicate()
	if not out.is_empty():
		out.append(out[0])
	return out

## 填充 + 同色描边：给多边形边缘补一点抗锯齿，避免硬台阶。
static func shape(canvas: CanvasItem, points: PackedVector2Array, fill: Color,
		edge: bool = true) -> void:
	if points.size() < 3:
		return
	canvas.draw_colored_polygon(points, fill)
	if edge:
		canvas.draw_polyline(open(points), fill, .9, true)

## 带受光边和暗边的多边形：凸起零件的统一画法。
static func solid(canvas: CanvasItem, points: PackedVector2Array, fill: Color,
		light: Color, dark: Color, thickness: float = 1.0) -> void:
	shape(canvas, points, fill, false)
	canvas.draw_polyline(open(points), dark, thickness, true)
	var shift := PackedVector2Array()
	for p in points:
		shift.append(p + Vector2(-.5, -.9))
	canvas.draw_polyline(open(shift), light, thickness * .9, true)

## 一段细铜线圈（圆角框描边）。
static func pinstripe(canvas: CanvasItem, rect: Rect2, radius: int, color: Color) -> void:
	bead(canvas, rect, radius, color, 1.0)

## 叶片：从 base 指向 tip 的水滴形。
static func leaf_shape(base: Vector2, tip: Vector2, half_width: float,
		count: int = 9) -> PackedVector2Array:
	var axis := tip - base
	var length := axis.length()
	if length < .01:
		return PackedVector2Array()
	var dir := axis / length
	var normal := Vector2(-dir.y, dir.x)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in range(count + 1):
		var t := float(i) / count
		var w := half_width * pow(sin(PI * t), .62)
		var p := base + dir * (length * t)
		left.append(p + normal * w)
		right.append(p - normal * w)
	var out := left
	for i in range(right.size() - 1, -1, -1):
		out.append(right[i])
	return out

## 花瓣：内端窄、外端圆的饱满水滴，用于花朵碰撞器的瓣裙。
static func petal_shape(center: Vector2, angle: float, inner: float, outer: float,
		half_width: float, count: int = 10) -> PackedVector2Array:
	var dir := Vector2.from_angle(angle)
	var normal := Vector2(-dir.y, dir.x)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in range(count + 1):
		var t := float(i) / count
		var d := lerpf(inner, outer, t)
		var w := half_width * pow(sin(PI * clampf(t * .92 + .04, 0.0, 1.0)), .55)
		left.append(center + dir * d + normal * w)
		right.append(center + dir * d - normal * w)
	var out := left
	for i in range(right.size() - 1, -1, -1):
		out.append(right[i])
	return out

## 钢珠：冷色球体，光点在左上。
static func steel_ball(canvas: CanvasItem, p: Vector2, r: float, tint: Color = Color("c6d4cf")) -> void:
	canvas.draw_circle(p, r + .7, Color("1b2422"), true, -1, true)
	canvas.draw_circle(p, r, tint.darkened(.30), true, -1, true)
	canvas.draw_circle(p - Vector2(r * .10, r * .12), r * .86, tint, true, -1, true)
	canvas.draw_circle(p - Vector2(r * .30, r * .34), r * .46, Color(CREAM, .92), true, -1, true)
	canvas.draw_circle(p - Vector2(r * .18, r * .22), r * .18, Color("ffffff"), true, -1, true)
	canvas.draw_arc(p, r * .74, 1.9, 2.9, 10, Color(STEEL_LIGHT, .45), maxf(.6, r * .10), true)

## 台面上的浅浮雕花纹（印刷/压印，不是凸起物）。
static func sprig(canvas: CanvasItem, p: Vector2, scale: float, tint: Color,
		flip: float = 1.0) -> void:
	canvas.draw_line(p, p + Vector2(0, -12) * scale, Color(tint, .70), 1.0, true)
	for i in range(4):
		var t := .22 + i * .2
		var node := p + Vector2(0, -12 * scale * t)
		for side in [-1.0, 1.0]:
			var dir := Vector2(side * flip, -.62).normalized()
			canvas.draw_line(node, node + dir * (5.0 * scale), Color(tint, .55), 1.0, true)
			canvas.draw_line(node + dir * (5.0 * scale), node + dir * (7.4 * scale),
				Color(tint, .40), 1.0, true)

## 蕨叶：一根主脉 + 两排渐小的羽叶，用于台面四角。
static func fern(canvas: CanvasItem, p: Vector2, scale: float, tint: Color,
		angle: float) -> void:
	var dir := Vector2.from_angle(angle)
	var normal := Vector2(-dir.y, dir.x)
	canvas.draw_line(p, p + dir * (26.0 * scale), Color(tint, .75), 1.1, true)
	for i in range(6):
		var t := .14 + i * .14
		var node := p + dir * (26.0 * scale * t)
		var reach := (9.0 - i * 1.1) * scale
		for side: float in [-1.0, 1.0]:
			var tip: Vector2 = node + normal * side * reach + dir * reach * .5
			canvas.draw_line(node, tip, Color(tint, .62), 1.0, true)
			canvas.draw_line(node, node + normal * side * reach * .55, Color(tint, .45), .9, true)
