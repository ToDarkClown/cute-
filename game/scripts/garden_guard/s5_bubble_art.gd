extends RefCounted
## 田园泡泡龙的材质与结构绘制工具（V3.0）。
##
## 只负责「画得像什么材质」与基础几何，不读存档、不碰规则。
## 统一约定：正视平面视角；光来自左上；凸起物在右下留接触阴影；
## 凹陷物内壁上沿压暗、下沿提亮；所有轮廓都有 1px 的受光或压暗边。
## 配色刻意与花园弹珠台相反：浅原木 + 低饱和鼠尾草绿，不使用深胡桃与黄铜。

const INK := Color("4a3826")
const INK_SOFT := Color("6d573d")

const WOOD := Color("e5c99c")
const WOOD_LIGHT := Color("f1dfbc")
const WOOD_SHADE := Color("d3b381")
const WOOD_DARK := Color("b18d5d")
const WOOD_DEEP := Color("8c6c46")
const GROOVE := Color("755a3a")

const IVORY := Color("f6ecd6")
const IVORY_SHADE := Color("e6d8b9")
const IVORY_DARK := Color("cbb891")

const FELT := Color("cdd6c0")
const FELT_LIGHT := Color("dbe3cf")
const FELT_DARK := Color("b2bca4")
const FELT_EDGE := Color("97a288")

const LEAF := Color("9db07a")
const LEAF_DARK := Color("7d9160")

static var _boxes := {}
static var _glows := {}

# ---------------------------------------------------------------- 基础形状

static func plate(canvas: CanvasItem, rect: Rect2, radius: int, fill: Color,
		border: Color = Color(0, 0, 0, 0), width: int = 0) -> void:
	canvas.draw_style_box(box(radius, fill, border, width), rect)

## 只有描边、不填底的圆角框：用来做细线、凹槽内沿与受光边。
static func bead(canvas: CanvasItem, rect: Rect2, radius: int, color: Color,
		width: float = 1.0) -> void:
	var style: StyleBoxFlat = _cache_box(radius, Color(0, 0, 0, 0), color,
		int(maxf(1.0, roundf(width))), false)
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
		light: Color, dark: Color, thickness: float = 1.0) -> void:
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

## 凹槽：内壁上沿压暗、下沿提亮，四角用圆角框保证不漏直角。
static func sink(canvas: CanvasItem, rect: Rect2, radius: int, depth: int = 5) -> void:
	for i in range(depth):
		var width := depth - i
		bead(canvas, rect.grow(-float(i) * .8), radius, Color(INK, .035 + .012 * float(depth - i)),
			float(width))
	canvas.draw_line(rect.position + Vector2(radius, 1.0),
		rect.position + Vector2(rect.size.x - radius, 1.0), Color(INK, .16), 1.0, true)
	canvas.draw_line(rect.position + Vector2(1.0, radius),
		rect.position + Vector2(1.0, rect.size.y - radius), Color(INK, .12), 1.0, true)
	canvas.draw_line(Vector2(rect.position.x + radius, rect.end.y - 1.0),
		Vector2(rect.end.x - radius, rect.end.y - 1.0), Color(1, 1, 1, .30), 1.0, true)
	canvas.draw_line(Vector2(rect.end.x - 1.0, rect.position.y + radius),
		Vector2(rect.end.x - 1.0, rect.end.y - radius), Color(1, 1, 1, .22), 1.0, true)

static func inside(rect: Rect2, radius: float, p: Vector2) -> bool:
	if not rect.has_point(p):
		return false
	var r := minf(radius, minf(rect.size.x, rect.size.y) * .5)
	var cx := clampf(p.x, rect.position.x + r, rect.end.x - r)
	var cy := clampf(p.y, rect.position.y + r, rect.end.y - r)
	return p.distance_squared_to(Vector2(cx, cy)) <= r * r + .01

## 一块木料：底色 + 顺纹 + 上下切面。纹路是长而缓的曲线，按圆角轮廓裁剪，
## 不使用重复短线；`horizontal` 决定纹理走向，四个边框各走各的方向。
static func wood(canvas: CanvasItem, rect: Rect2, radius: int, tone: Color, horizontal: bool,
		seed_value: int, grain: float = 1.0, knots: int = 0) -> void:
	plate(canvas, rect, radius, tone)
	grain_lines(canvas, rect, rect, float(radius), tone, horizontal, seed_value, grain, knots)

## 只画纹路、不铺底：用于已经在整块底板上的分区（边框各走各的纹理方向）。
## 两层：先铺几条宽而淡的深浅色带（生长纹），再压细长纹路。
## 全部是长曲线并按圆角轮廓裁剪，不使用重复短线。
static func grain_lines(canvas: CanvasItem, rect: Rect2, clip: Rect2, clip_radius: float,
		tone: Color, horizontal: bool, seed_value: int, amount: float = 1.0, knots: int = 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var dark := tone.darkened(.32)
	var light := tone.lightened(.24)
	var span := rect.size.y if horizontal else rect.size.x
	var run := rect.size.x if horizontal else rect.size.y
	# 宽色带：让木料有深浅起伏，而不是一张平涂的纸。
	var band_y := rng.randf_range(2.0, 6.0)
	while band_y < span - 3.0:
		var thickness := rng.randf_range(3.0, 7.0)
		var band_shade := dark if rng.randf() < .62 else light
		var band_alpha := rng.randf_range(.06, .11) * amount
		var phase := rng.randf_range(0.0, TAU)
		var inner := clip.grow(-thickness * .5)
		var points := PackedVector2Array()
		var x := -1.0
		while x <= run + 2.0:
			var offset := sin(x * .012 + phase) * 2.2 + sin(x * .004 + phase * 1.7) * 1.6
			var p := rect.position + (Vector2(x, band_y + offset) if horizontal else Vector2(band_y + offset, x))
			if inside(rect, 0.0, p) and inside(inner, maxf(0.0, clip_radius - thickness * .5), p):
				points.append(p)
			else:
				if points.size() > 1:
					canvas.draw_polyline(points, Color(band_shade, band_alpha), thickness, true)
				points = PackedVector2Array()
			x += 12.0
		if points.size() > 1:
			canvas.draw_polyline(points, Color(band_shade, band_alpha), thickness, true)
		band_y += rng.randf_range(9.0, 17.0)
	# 细纹：长而缓的曲线，间隔与粗细都不均匀。
	var margin := 2.0
	var y := rng.randf_range(3.0, 6.0)
	var index := 0
	while y < span - margin:
		var wobble := rng.randf_range(.35, 1.1)
		var line_phase := rng.randf_range(0.0, TAU)
		var shade := dark if index % 3 else light
		var alpha := (rng.randf_range(.16, .30) if index % 3 else rng.randf_range(.14, .24)) * amount
		var width := 1.0 if index % 5 else 1.5
		var run_points := PackedVector2Array()
		var x := -1.0
		while x <= run + 2.0:
			var offset := sin(x * .021 + line_phase) * wobble + sin(x * .006 + index * .7) * 1.4
			var p := rect.position + (Vector2(x, y + offset) if horizontal else Vector2(y + offset, x))
			if inside(rect, 0.0, p) and inside(clip, clip_radius, p):
				run_points.append(p)
			else:
				if run_points.size() > 1:
					canvas.draw_polyline(run_points, Color(shade, alpha), width, true)
				run_points = PackedVector2Array()
			x += 12.0
		if run_points.size() > 1:
			canvas.draw_polyline(run_points, Color(shade, alpha), width, true)
		y += rng.randf_range(5.0, 10.0)
		index += 1
	for knot in range(knots):
		var center := rect.position + Vector2(rng.randf_range(.25, .75) * rect.size.x,
			rng.randf_range(.3, .7) * rect.size.y)
		if not inside(clip, clip_radius + 4.0, center):
			continue
		var radius_knot := rng.randf_range(2.6, 3.8) * amount
		for ring in range(2):
			canvas.draw_arc(center, radius_knot + ring * 1.7, 0, TAU, 18, Color(dark, .16 - ring * .05), 1.0, true)
		canvas.draw_circle(center, radius_knot * .45, Color(dark, .14), true, -1, true)

## 木料上的一条通长受光/压暗带：只用直线，不碰圆角。
static func band(canvas: CanvasItem, rect: Rect2, radius: int, from_top: bool, color: Color,
		steps: int = 5, reach: float = 9.0) -> void:
	var inset := float(radius) + 1.0
	for i in range(steps):
		var t := float(i) / float(steps)
		var y := (rect.position.y + 1.0 + t * reach) if from_top else (rect.end.y - 1.0 - t * reach)
		canvas.draw_line(Vector2(rect.position.x + inset, y), Vector2(rect.end.x - inset, y),
			Color(color, color.a * (1.0 - t)), 1.0, true)

static func ellipse(center: Vector2, rx: float, ry: float, count: int = 40,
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

static func shape(canvas: CanvasItem, points: PackedVector2Array, fill: Color, edge: bool = true) -> void:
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

## 叶片：从 base 指向 tip 的水滴形，带一根主脉。
static func leaf(canvas: CanvasItem, base: Vector2, tip: Vector2, half_width: float,
		fill: Color, vein: Color, count: int = 9) -> void:
	var axis := tip - base
	var length := axis.length()
	if length < .01:
		return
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
	shape(canvas, out, fill)
	canvas.draw_line(base + dir * (length * .12), base + dir * (length * .82), vein, .9, true)

static func screw(canvas: CanvasItem, p: Vector2, radius: float = 2.2, tone: Color = WOOD_DARK) -> void:
	canvas.draw_circle(p + Vector2(.5, .8), radius, Color(INK, .28), true, -1, true)
	canvas.draw_circle(p, radius, tone.darkened(.28), true, -1, true)
	canvas.draw_circle(p - Vector2(.3, .4), radius * .74, tone.lightened(.22), true, -1, true)
	canvas.draw_line(p + Vector2(-radius * .5, radius * .22), p + Vector2(radius * .5, -radius * .22),
		INK_SOFT, .8, true)

# ---------------------------------------------------------------- 渐变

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

## 径向光斑，裁进指定矩形：台面受光用，避免溢到木框或窗口圆角外。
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
