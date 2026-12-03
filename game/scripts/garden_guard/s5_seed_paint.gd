extends RefCounted
## 接种子专用美术库：篮子、种子、木料、黄铜、布料的统一画法。
##
## 这一层只做「怎么画」，不读规则、不存状态。所有形状都按同一套约定：
## 左上受光、暖褐色描边、先铺大色块再压受光边和暗部、阴影用多层低透明度椭圆。
## 尺寸按 480x400 逻辑画布设计，换分辨率只改 scale，不改这里的比例。

const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")

# ---------------------------------------------------------------- 色板
# 天空偏冷、地面偏暖，靠这一组关系把前景从背景里推出来。
const INK := Color("4a3221")
const INK_SOFT := Color("75563a")
const INK_MUTED := Color("94795a")
const CREAM := Color("fff8e8")

const WOOD_LIGHT := Color("dcb37c")
const WOOD := Color("c79a63")
const WOOD_MID := Color("b0814b")
const WOOD_DARK := Color("8d6337")
const WOOD_DEEP := Color("6a4726")

const RATTAN_LIT := Color("f2cf94")
const RATTAN := Color("d3a05c")
const RATTAN_MID := Color("b8843f")
const RATTAN_DARK := Color("8f6128")
const RATTAN_DEEP := Color("5a3a18")

const BRASS_LIT := Color("ffeec2")
const BRASS := Color("e6bf74")
const BRASS_MID := Color("c69a4a")
const BRASS_DARK := Color("96692a")
const BRASS_DEEP := Color("6d4a1a")

const CLOTH_RED := Color("cf5a4e")
const CLOTH_RED_DARK := Color("a43c36")
const CLOTH_RED_LIT := Color("e88372")
const CLOTH_GREEN := Color("6aa562")
const CLOTH_GREEN_DARK := Color("457a45")
const CLOTH_GREEN_LIT := Color("96c784")
const CLOTH_GOLD := Color("e7b453")
const CLOTH_GOLD_DARK := Color("b8842c")
const CLOTH_GOLD_LIT := Color("f7d88c")

const SEED_RED := Color("d8564a")
const SEED_RED_DARK := Color("a5392f")
const SEED_RED_DEEP := Color("7b2822")
const SEED_GREEN := Color("7cb75f")
const SEED_GREEN_DARK := Color("4f8347")
const SEED_GREEN_DEEP := Color("356033")
const SEED_GOLD := Color("f2c65a")
const SEED_GOLD_DARK := Color("b98420")
const SEED_GOLD_DEEP := Color("7d5614")
const SEED_EDGE := Color("6b4a2e")
const THORN_BODY := Color("54465e")
const THORN_DARK := Color("31263c")
const THORN_TIP := Color("7d6a8a")

## 篮子几何（原点在篮口椭圆中心）。
const RIM_RX := 46.0
const RIM_RY := 14.0
const RIM_THICK := 7.2
const BODY_H := 41.0
const BODY_TOP_HALF := 45.5
const BODY_BOT_HALF := 31.0
const BOT_RY := 6.4
const OPEN_RX := 38.4
const OPEN_RY := 9.6

static var _geo := {}
static var _cache := {}

# ---------------------------------------------------------------- 基础工具

static func hash01(value: float) -> float:
	var x := sin(value * 127.1 + 311.7) * 43758.5453
	return x - floor(x)

static func ellipse(rx: float, ry: float, count: int = 30, phase: float = 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(count):
		var a := TAU * float(i) / float(count) + phase
		points.append(Vector2(cos(a) * rx, sin(a) * ry))
	return points

static func shift(poly: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(Vector2(p) + by)
	return out

static func scaled(poly: PackedVector2Array, factor: float, about: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(about + (Vector2(p) - about) * factor)
	return out

static func closed(poly: PackedVector2Array) -> PackedVector2Array:
	var out := poly.duplicate()
	if not out.is_empty():
		out.append(poly[0])
	return out

## 单平面裁剪：保留 normal·p >= offset 的一侧。用来把圆角矩形切成横向色带。
static func clip_half(poly: PackedVector2Array, normal: Vector2, offset: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := poly.size()
	for i in range(count):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % count]
		var da := normal.dot(a) - offset
		var db := normal.dot(b) - offset
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			var t := da / (da - db)
			out.append(a + (b - a) * t)
	return out

## 取 y0..y1 之间的一条水平切片（保留 normal·p >= offset 的一侧）。
static func slice_between(poly: PackedVector2Array, y0: float, y1: float) -> PackedVector2Array:
	return clip_half(clip_half(poly, Vector2(0, 1), y0), Vector2(0, -1), -y1)

static func round_rect(rect: Rect2, radius: float, steps: int = 5) -> PackedVector2Array:
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var points := PackedVector2Array()
	var corners := [
		[Vector2(rect.end.x - r, rect.position.y + r), -PI * 0.5],
		[Vector2(rect.end.x - r, rect.end.y - r), 0.0],
		[Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5],
		[Vector2(rect.position.x + r, rect.position.y + r), PI],
	]
	for corner in corners:
		var center: Vector2 = corner[0]
		var start: float = corner[1]
		for i in range(steps + 1):
			var a := start + PI * 0.5 * float(i) / float(steps)
			var p := center + Vector2(cos(a), sin(a)) * r
			# 半径接近半高时相邻角会重合，去掉重复点，否则三角化会失败
			if points.is_empty() or points[points.size() - 1].distance_to(p) > 0.06:
				points.append(p)
	if points.size() > 2 and points[0].distance_to(points[points.size() - 1]) <= 0.06:
		points.remove_at(points.size() - 1)
	return points

## 多层低透明度椭圆阴影：越靠近中心越实，边缘自然散开。
static func soft_shadow(v: CanvasItem, at: Vector2, rx: float, ry: float, tint: Color, layers: int = 4) -> void:
	for i in range(layers):
		var k := 1.0 - float(i) / float(layers) * 0.55
		var a := tint.a * (0.34 + 0.66 * float(i) / float(maxi(1, layers - 1)))
		v.draw_colored_polygon(shift(ellipse(rx * k, ry * k, 22), at), Color(tint, a))

## 圆角矩形切好的横向色带。UI 的形状每帧都一样，切一次缓存起来，
## 之后每帧只按色带换颜色，不再重复裁剪和三角化。
static func _slices(rect: Rect2, radius: float, bands: int, steps: int) -> Array:
	var key := "s%.1f_%.1f_%.1f_%.1f_%.1f_%d_%d" % [rect.position.x, rect.position.y,
		rect.size.x, rect.size.y, radius, bands, steps]
	if _cache.has(key):
		return _cache[key]
	var outline := round_rect(rect, radius, steps)
	var h := rect.size.y
	var result: Array = []
	for i in range(bands):
		var y0 := rect.position.y + h * float(i) / float(bands)
		var y1 := rect.position.y + h * float(i + 1) / float(bands)
		result.append(slice_between(outline, y0, y1))
	_cache[key] = result
	return result

## 圆角矩形的竖向渐变：按色带切，保留圆角。
static func fill_round(v: CanvasItem, rect: Rect2, radius: float, top: Color, bottom: Color,
		bands: int = 12, steps: int = 4) -> void:
	var slices := _slices(rect, radius, bands, steps)
	for i in range(slices.size()):
		var slice: PackedVector2Array = slices[i]
		if slice.size() < 3:
			continue
		var tint := top.lerp(bottom, (float(i) + 0.5) / float(bands))
		v.draw_colored_polygon(slice, tint)

static func outline_round(v: CanvasItem, rect: Rect2, radius: float, tint: Color,
		width: float = 1.4, steps: int = 5) -> void:
	var key := "o%.1f_%.1f_%.1f_%.1f_%.1f_%d" % [rect.position.x, rect.position.y,
		rect.size.x, rect.size.y, radius, steps]
	if not _cache.has(key):
		_cache[key] = closed(round_rect(rect, radius, steps))
	v.draw_polyline(_cache[key], tint, width, true)

## 木料：底色渐变 + 受光上边 + 暗部下边 + 木纹弧线 + 两处节疤。
static func wood(v: CanvasItem, rect: Rect2, radius: float, light: Color = WOOD_LIGHT,
		deep: Color = WOOD_DARK, grain: bool = true) -> void:
	fill_round(v, rect, radius, light, deep, 14, 5)
	# 上边受光：一条贴着实体的窄高光，比整块变亮更像"有一束光打在上面"。
	var top := slice_between(round_rect(rect, radius, 5), rect.position.y, rect.position.y + 2.6)
	if top.size() >= 3:
		v.draw_colored_polygon(top, Color(1.0, 0.96, 0.86, 0.34))
	var bottom := slice_between(round_rect(rect, radius, 5), rect.end.y - 4.0, rect.end.y)
	if bottom.size() >= 3:
		v.draw_colored_polygon(bottom, Color(0.30, 0.18, 0.08, 0.18))
	if grain:
		var rows := 3
		for i in range(rows):
			var y := rect.position.y + rect.size.y * (0.28 + 0.24 * float(i))
			var pts := PackedVector2Array()
			for k in range(9):
				var t := float(k) / 8.0
				var x := rect.position.x + 6.0 + (rect.size.x - 12.0) * t
				pts.append(Vector2(x, y + sin(t * 6.4 + float(i) * 2.1) * 1.5))
			v.draw_polyline(pts, Color(0.36, 0.22, 0.10, 0.13), 1.0, true)
		# 节疤：同心小椭圆，位置固定，不做随机抖动。
		var knot := Vector2(rect.position.x + rect.size.x * 0.72, rect.position.y + rect.size.y * 0.42)
		v.draw_colored_polygon(shift(ellipse(4.6, 2.4, 14), knot), Color(0.34, 0.20, 0.09, 0.16))
		v.draw_colored_polygon(shift(ellipse(2.4, 1.2, 12), knot), Color(0.28, 0.16, 0.07, 0.18))
	outline_round(v, rect, radius, Color(0.30, 0.18, 0.09, 0.55), 1.5, 5)

## 黄铜：外深内亮的三层，加一道高光边。
static func brass(v: CanvasItem, rect: Rect2, radius: float) -> void:
	fill_round(v, rect, radius, BRASS_LIT, BRASS_MID, 10, 4)
	var inner := rect.grow(-1.6)
	fill_round(v, inner, maxf(1.0, radius - 1.4), BRASS, BRASS_DARK, 8, 4)
	outline_round(v, rect, radius, Color(0.36, 0.24, 0.09, 0.62), 1.2, 4)
	var shine := slice_between(round_rect(inner, radius, 4), inner.position.y, inner.position.y + 2.0)
	if shine.size() >= 3:
		v.draw_colored_polygon(shine, Color(1.0, 0.98, 0.86, 0.45))

static func rivet(v: CanvasItem, at: Vector2, radius: float = 2.6) -> void:
	v.draw_colored_polygon(shift(ellipse(radius, radius * 0.92, 12), at + Vector2(0, 0.5)),
		Color(0.34, 0.22, 0.08, 0.55))
	v.draw_colored_polygon(shift(ellipse(radius, radius * 0.92, 12), at), BRASS)
	v.draw_colored_polygon(shift(ellipse(radius * 0.44, radius * 0.4, 10), at + Vector2(-0.5, -0.5)),
		Color(1.0, 0.96, 0.82, 0.85))

## 凹槽：外圈暗、内圈更暗，底部一条浅边制造"陷进去"的错觉。
static func recess(v: CanvasItem, rect: Rect2, radius: float, fill: Color) -> void:
	fill_round(v, rect, radius, fill.darkened(0.10), fill.darkened(0.26), 8, 4)
	var shade := slice_between(round_rect(rect, radius, 4), rect.position.y, rect.position.y + 3.4)
	if shade.size() >= 3:
		v.draw_colored_polygon(shade, Color(0.20, 0.12, 0.05, 0.24))
	var rim := slice_between(round_rect(rect, radius, 4), rect.end.y - 1.6, rect.end.y)
	if rim.size() >= 3:
		v.draw_colored_polygon(rim, Color(1.0, 0.94, 0.80, 0.16))
	outline_round(v, rect, radius, Color(0.32, 0.20, 0.10, 0.34), 1.0, 4)

# ---------------------------------------------------------------- 种子

## 五种种子的统一入口。angle 是自转，scale 是整体缩放（判定尺寸不随缩放改变）。
static func seed_at(v: CanvasItem, at: Vector2, kind: int, angle: float, scale: float, alpha: float) -> void:
	if alpha <= 0.004 or scale <= 0.001:
		return
	# 稀有度靠体量区分：黄金种子略大，一眼看出"这个值钱"。
	var visual := 1.18 if kind == C.Kind.GOLD else (1.06 if kind == C.Kind.RAINBOW else 1.0)
	var s := scale * visual
	v.draw_set_transform(at, angle, Vector2(s, s))
	match kind:
		C.Kind.RED:
			_seed_red(v, alpha)
		C.Kind.GREEN:
			_seed_green(v, alpha)
		C.Kind.GOLD:
			_seed_gold(v, alpha)
		C.Kind.RAINBOW:
			_seed_rainbow(v, alpha)
		_:
			_seed_thorn(v, alpha)
	v.draw_set_transform(Vector2.ZERO)

## 红种子：饱满的莓果，顶部三瓣花萼 + 小叶片，轮廓圆中带凹。
static func _seed_red(v: CanvasItem, alpha: float) -> void:
	var body := _red_body()
	v.draw_colored_polygon(shift(ellipse(9.4, 9.0, 22), Vector2(0, 0.9)), Color(SEED_RED_DEEP, alpha * 0.55))
	v.draw_colored_polygon(body, Color(SEED_RED_DARK, alpha))
	var lit := scaled(body, 0.86, Vector2(-1.4, -1.6))
	v.draw_colored_polygon(shift(lit, Vector2(-1.0, -1.2)), Color(SEED_RED, alpha))
	v.draw_colored_polygon(shift(scaled(body, 0.56, Vector2(-2.4, -2.8)), Vector2(-2.6, -3.0)),
		Color(CLOTH_RED_LIT, alpha * 0.75))
	# 高光：左上一点实白 + 一圈柔光，避免塑料感。
	v.draw_colored_polygon(shift(ellipse(2.5, 2.0, 12), Vector2(-3.5, -3.9)), Color(1, 0.97, 0.93, alpha * 0.85))
	v.draw_colored_polygon(shift(ellipse(1.1, 0.9, 10), Vector2(-4.0, -4.4)), Color(1, 1, 1, alpha * 0.9))
	# 花萼：三片朝上的深红小瓣，是红种子独有的识别形状。
	var calyx := PackedVector2Array([
		Vector2(-4.6, -7.2), Vector2(-1.4, -9.8), Vector2(0.0, -6.8),
		Vector2(2.0, -9.6), Vector2(4.8, -7.0), Vector2(2.6, -5.2),
		Vector2(0.0, -6.2), Vector2(-2.6, -5.4)])
	v.draw_colored_polygon(calyx, Color(SEED_RED_DEEP, alpha))
	v.draw_polyline(closed(calyx), Color(SEED_RED_DEEP, alpha * 0.9), 0.9, true)
	# 果柄与叶片
	v.draw_line(Vector2(0.4, -8.0), Vector2(1.6, -12.6), Color(0.36, 0.26, 0.14, alpha), 1.8, true)
	var leaf := PackedVector2Array([Vector2(1.4, -11.2), Vector2(7.6, -13.8), Vector2(8.6, -11.2), Vector2(3.2, -9.6)])
	v.draw_colored_polygon(leaf, Color(0.40, 0.58, 0.30, alpha))
	v.draw_polyline(closed(leaf), Color(0.28, 0.42, 0.20, alpha), 0.9, true)
	v.draw_line(Vector2(2.0, -10.9), Vector2(7.0, -12.4), Color(0.66, 0.80, 0.52, alpha * 0.8), 0.8, true)
	# 底部暗部压一层，体积才立起来
	v.draw_colored_polygon(shift(scaled(body, 0.62, Vector2(1.8, 3.2)), Vector2(2.4, 3.0)),
		Color(SEED_RED_DEEP, alpha * 0.22))
	v.draw_polyline(closed(body), Color(SEED_RED_DEEP, alpha * 0.95), 1.5, true)

## 绿种子：水滴形嫩芽籽，尖端朝上，带卷曲芽茎和两片小叶。
static func _seed_green(v: CanvasItem, alpha: float) -> void:
	var body := _green_body()
	v.draw_colored_polygon(shift(scaled(body, 1.04), Vector2(0, 1.0)), Color(SEED_GREEN_DEEP, alpha * 0.5))
	v.draw_colored_polygon(body, Color(SEED_GREEN_DARK, alpha))
	v.draw_colored_polygon(shift(scaled(body, 0.80, Vector2(-1.0, 1.0)), Vector2(-1.0, -1.0)),
		Color(SEED_GREEN, alpha))
	v.draw_colored_polygon(shift(scaled(body, 0.44, Vector2(-2.4, 0.0)), Vector2(-2.8, -2.0)),
		Color(0.66, 0.83, 0.52, alpha * 0.7))
	# 叶脉：中脉 + 三条侧脉，这是绿种子与红种子最大的形状差异。
	v.draw_line(Vector2(-2.2, 7.4), Vector2(1.6, -6.2), Color(0.26, 0.45, 0.24, alpha * 0.65), 1.0, true)
	for i in range(3):
		var t := 0.30 + float(i) * 0.22
		var base := Vector2(-2.2, 7.4).lerp(Vector2(1.6, -6.2), t)
		v.draw_line(base, base + Vector2(4.4, -1.6), Color(0.26, 0.45, 0.24, alpha * 0.45), 0.8, true)
	# 芽茎：从顶端卷出来，两片小叶子
	v.draw_polyline(PackedVector2Array([
		Vector2(1.4, -6.4), Vector2(2.6, -10.2), Vector2(5.4, -12.0), Vector2(7.6, -11.0)]),
		Color(0.34, 0.50, 0.26, alpha), 1.7, true)
	var leaf_a := PackedVector2Array([Vector2(4.6, -11.4), Vector2(10.4, -14.2), Vector2(10.8, -11.4), Vector2(5.8, -9.8)])
	v.draw_colored_polygon(leaf_a, Color(0.48, 0.66, 0.34, alpha))
	var leaf_b := PackedVector2Array([Vector2(6.2, -11.6), Vector2(10.0, -8.4), Vector2(7.2, -8.0), Vector2(4.8, -10.2)])
	v.draw_colored_polygon(leaf_b, Color(0.40, 0.58, 0.30, alpha))
	v.draw_polyline(closed(leaf_a), Color(0.26, 0.40, 0.20, alpha), 0.8, true)
	v.draw_polyline(closed(leaf_b), Color(0.26, 0.40, 0.20, alpha), 0.8, true)
	v.draw_colored_polygon(shift(ellipse(1.8, 3.4, 10), Vector2(-1.6, 2.4)), Color(1, 1, 0.94, alpha * 0.55))
	v.draw_polyline(closed(body), Color(SEED_GREEN_DEEP, alpha * 0.95), 1.4, true)

## 彩虹种子：带棱面的花种。上圆下尖的籽形，棱面从中心切到轮廓上，不做整颗渐变。
static func _seed_rainbow(v: CanvasItem, alpha: float) -> void:
	var body := _rainbow_body()
	# 外光：一层很淡的暖彩，把稀有种子从背景里托起来
	v.draw_colored_polygon(shift(ellipse(13.4, 13.4, 18), Vector2(0, 0.6)), Color(1.0, 0.86, 0.60, alpha * 0.12))
	v.draw_colored_polygon(shift(scaled(body, 1.07), Vector2(0, 0.9)), Color(0.32, 0.22, 0.14, alpha * 0.55))
	v.draw_colored_polygon(body, Color(1.0, 0.96, 0.87, alpha))
	# 棱面：从中心切到轮廓，四块冷暖交替，被轮廓天然裁住
	var facets := _rainbow_facets()
	var tints := [Color(1.0, 0.74, 0.52, alpha * 0.85), Color(0.56, 0.86, 0.88, alpha * 0.80),
		Color(0.72, 0.64, 0.94, alpha * 0.78), Color(1.0, 0.70, 0.80, alpha * 0.80)]
	for i in range(facets.size()):
		v.draw_colored_polygon(facets[i], tints[i % tints.size()])
	# 中心一点高光，棱面才有"折"的感觉
	v.draw_colored_polygon(shift(ellipse(2.6, 2.2, 12), Vector2(-2.6, -3.2)), Color(1, 1, 1, alpha * 0.55))
	# 左上受光边：沿轮廓的一小段亮线
	var rim := PackedVector2Array()
	for i in range(5):
		var idx := (18 + i) % body.size()
		rim.append(Vector2(body[idx]) * 0.94)
	v.draw_polyline(rim, Color(1, 1, 1, alpha * 0.75), 1.2, true)
	# 轮廓：暖褐细线，任何时候都能读出这是种子
	v.draw_polyline(closed(body), Color(0.36, 0.24, 0.14, alpha * 0.92), 1.5, true)
	# 种脐：底部一个小凹点
	v.draw_colored_polygon(shift(ellipse(1.6, 1.2, 10), Vector2(0.2, 7.4)), Color(0.36, 0.24, 0.14, alpha * 0.5))
	# 一颗小星，克制
	var twinkle := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.002 + 0.6)
	_star4(v, Vector2(5.6, -5.2), 2.6, Color(1, 1, 0.98, 0.9 * twinkle * alpha))

## 黄金种子：麦粒，细长带芒，内部暖光。
static func _seed_gold(v: CanvasItem, alpha: float) -> void:
	var body := _gold_body()
	# 暖光：两层很淡的金色，稀有但不糊
	v.draw_colored_polygon(shift(ellipse(15.0, 9.6, 20), Vector2(0, 0)), Color(1.0, 0.86, 0.42, alpha * 0.14))
	v.draw_colored_polygon(shift(ellipse(11.4, 7.6, 20), Vector2(0, 0)), Color(1.0, 0.92, 0.62, alpha * 0.14))
	v.draw_colored_polygon(shift(scaled(body, 1.06), Vector2(0, 1.0)), Color(0.42, 0.28, 0.08, alpha * 0.55))
	v.draw_colored_polygon(body, Color(SEED_GOLD_DARK, alpha))
	v.draw_colored_polygon(shift(scaled(body, 0.86, Vector2(0, 1.0)), Vector2(0, -0.8)), Color(SEED_GOLD, alpha))
	v.draw_colored_polygon(shift(scaled(body, 0.50, Vector2(-1.6, -1.2)), Vector2(-2.2, -2.0)),
		Color(1.0, 0.92, 0.66, alpha * 0.9))
	# 中缝：一条压下去的暗线，麦粒才有"腹沟"
	v.draw_line(Vector2(-1.4, -6.0), Vector2(-0.6, 6.4), Color(0.46, 0.30, 0.08, alpha * 0.45), 1.1, true)
	# 麦芒：三根细线从顶端往上，方向收敛，不像触角
	for i in range(3):
		var spread := (float(i) - 1.0) * 0.22
		v.draw_line(Vector2(5.4, -5.0), Vector2(5.4 + 3.2 + spread * 6.0, -10.6 - float(i % 2) * 1.2),
			Color(0.62, 0.42, 0.12, alpha * 0.9), 1.0, true)
	v.draw_colored_polygon(shift(ellipse(1.9, 2.8, 10), Vector2(-3.4, -2.0)), Color(1, 1, 0.96, alpha * 0.85))
	v.draw_polyline(closed(body), Color(0.40, 0.26, 0.08, alpha * 0.9), 1.4, true)

## 荆棘种子：暗色刺球，尖端带钩，外围一层极淡的危险色。
static func _seed_thorn(v: CanvasItem, alpha: float) -> void:
	var spikes := _thorn_spikes()
	v.draw_colored_polygon(shift(ellipse(14.0, 14.0, 18), Vector2(0, 0)), Color(0.62, 0.16, 0.20, alpha * 0.10))
	v.draw_colored_polygon(shift(spikes, Vector2(0, 0.8)), Color(0.12, 0.10, 0.16, alpha * 0.8))
	v.draw_colored_polygon(spikes, Color(THORN_DARK, alpha))
	v.draw_colored_polygon(shift(ellipse(6.6, 6.4, 16), Vector2(-0.4, -0.4)), Color(THORN_BODY, alpha))
	v.draw_colored_polygon(shift(ellipse(3.4, 3.0, 12), Vector2(-1.8, -2.0)), Color(THORN_TIP, alpha * 0.8))
	v.draw_colored_polygon(shift(ellipse(1.2, 1.0, 8), Vector2(-2.2, -2.4)), Color(1, 0.92, 0.95, alpha * 0.55))
	v.draw_polyline(closed(spikes), Color(0.10, 0.08, 0.13, alpha * 0.9), 1.0, true)

# ---------------------------------------------------------------- 种子几何（只算一次）

static func _red_body() -> PackedVector2Array:
	if _geo.has("red"):
		return _geo["red"]
	var points := PackedVector2Array()
	for i in range(26):
		var a := TAU * float(i) / 26.0
		# 顶部两处轻微凹陷，让轮廓不像一个正圆。
		var notch := 1.0 - 0.075 * pow(maxf(0.0, cos(a * 2.0)), 6.0) * maxf(0.0, -sin(a))
		points.append(Vector2(cos(a) * 9.2 * notch, sin(a) * 8.9 * notch - 0.4))
	_geo["red"] = points
	return points

static func _green_body() -> PackedVector2Array:
	if _geo.has("green"):
		return _geo["green"]
	var points := PackedVector2Array()
	# 水滴：上窄下宽，尖端偏左，避免和红种子的圆轮廓混淆。
	for i in range(28):
		var a := TAU * float(i) / 28.0
		var y := sin(a)
		var x := cos(a)
		var taper := 1.0 - 0.42 * clampf(-y, 0.0, 1.0)
		points.append(Vector2(x * 7.6 * taper - y * 1.8, y * 10.6))
	_geo["green"] = points
	return points

static func _gold_body() -> PackedVector2Array:
	if _geo.has("gold"):
		return _geo["gold"]
	var points := PackedVector2Array()
	for i in range(26):
		var a := TAU * float(i) / 26.0
		var y := sin(a)
		var x := cos(a)
		# 麦粒：一端圆、一端收尖
		var taper := 1.0 - 0.30 * clampf(y, 0.0, 1.0)
		points.append(Vector2(x * 10.2 * taper + 0.6, y * 7.6).rotated(-0.26))
	_geo["gold"] = points
	return points

static func _rainbow_body() -> PackedVector2Array:
	if _geo.has("rainbow"):
		return _geo["rainbow"]
	var points := PackedVector2Array()
	# 花种：上圆下尖，轮廓比红种子更瘦长，和绿种子的叶形也不同。
	for i in range(24):
		var a := TAU * float(i) / 24.0
		var y := sin(a)
		var x := cos(a)
		var taper := 1.0 - 0.46 * clampf(y, 0.0, 1.0)
		points.append(Vector2(x * 9.2 * taper, y * 10.4))
	_geo["rainbow"] = points
	return points

static func _rainbow_facets() -> Array:
	if _geo.has("facets"):
		return _geo["facets"]
	var body := _rainbow_body()
	var center := Vector2(-0.6, -1.0)
	var facets: Array = []
	# 直接拿轮廓上的点当扇形边界，棱面一定落在种子里面。
	for i in range(4):
		var a: Vector2 = body[(i * 6) % body.size()]
		var b: Vector2 = body[((i + 1) * 6) % body.size()]
		var mid := (a + b) * 0.5
		facets.append(PackedVector2Array([center, a, mid.lerp(center, -0.10), b]))
	_geo["facets"] = facets
	return facets

## 四角星：彩虹种子和连击用的装饰，不用贴图。
static func _star4(v: CanvasItem, at: Vector2, extent: float, tint: Color) -> void:
	v.draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -extent), at + Vector2(extent * 0.24, -extent * 0.24),
		at + Vector2(extent, 0), at + Vector2(extent * 0.24, extent * 0.24),
		at + Vector2(0, extent), at + Vector2(-extent * 0.24, extent * 0.24),
		at + Vector2(-extent, 0), at + Vector2(-extent * 0.24, -extent * 0.24)]), tint)

static func _thorn_spikes() -> PackedVector2Array:
	if _geo.has("thorn"):
		return _geo["thorn"]
	var points := PackedVector2Array()
	var count := 9
	for i in range(count):
		var a := TAU * float(i) / float(count) - 0.3
		var tip := Vector2(cos(a), sin(a)) * 12.6
		var side := Vector2(-sin(a), cos(a))
		points.append(Vector2(cos(a), sin(a)) * 6.4 - side * 2.0)
		points.append(tip + side * 1.1)
		points.append(Vector2(cos(a), sin(a)) * 6.4 + side * 2.0)
	_geo["thorn"] = points
	return points

# ---------------------------------------------------------------- 篮子

static func basket_origin(v: CanvasItem, at: Vector2, scale: float, lean: float) -> void:
	v.draw_set_transform(at, lean, Vector2(scale, scale))

static func basket_shadow(v: CanvasItem, at: Vector2, scale: float, lift: float) -> void:
	var squash := 0.22 - lift * 0.004
	var alpha := clampf(0.34 - lift * 0.020, 0.14, 0.34)
	# 影子朝右下：和画面里统一的光向一致，篮子才像坐在草地上。
	var center := at + Vector2(3.0, BODY_H + 1.0)
	soft_shadow(v, center, 50.0 * scale, 50.0 * squash * scale, Color(0.16, 0.24, 0.08, alpha * 0.55), 4)
	soft_shadow(v, center, 36.0 * scale, 36.0 * squash * scale, Color(0.14, 0.20, 0.06, alpha * 0.75), 4)
	soft_shadow(v, center, 22.0 * scale, 22.0 * squash * scale, Color(0.12, 0.17, 0.05, alpha), 3)

## 提手：三遍叠出厚度（暗底、藤色、受光边），缠绕纹沿弧长均匀分布，两端各有一圈包藤。
static func basket_handle(v: CanvasItem, at: Vector2, scale: float, lean: float, sway: float) -> void:
	v.draw_set_transform(at + Vector2(0, 2.0), lean * 1.6 + sway, Vector2(scale, scale))
	var radius := 42.0
	var from := PI * 1.01
	var to := TAU - 0.01
	v.draw_arc(Vector2(0, 0), radius, from, to, 28, Color(0.26, 0.16, 0.06, 0.92), 5.4, true)
	v.draw_arc(Vector2(0, 0), radius, from, to, 28, RATTAN_MID, 3.9, true)
	v.draw_arc(Vector2(-0.5, -0.6), radius, from + 0.03, to - 0.03, 28, RATTAN, 2.4, true)
	v.draw_arc(Vector2(-0.9, -1.0), radius, from + 0.10, to - 0.10, 28, Color(RATTAN_LIT, 0.9), 1.0, true)
	# 缠绕：一道暗、一道亮，交替，读作"编出来的把手"
	var count := 16
	for i in range(count):
		var t := (float(i) + 0.5) / float(count)
		var a := lerpf(from, to, t)
		var dir := Vector2(cos(a), sin(a))
		var side := Vector2(-dir.y, dir.x)
		var p := dir * radius
		v.draw_line(p - dir * 2.4 + side * 1.2, p + dir * 2.4 - side * 1.2,
			Color(0.28, 0.17, 0.06, 0.38), 1.1, true)
		v.draw_line(p - dir * 2.2 - side * 1.0, p + dir * 2.2 + side * 1.0,
			Color(RATTAN_LIT, 0.55), 1.0, true)
	# 两端包藤：加粗的一小段，把提手"绑"在篮口上
	for side in range(2):
		var a := from + 0.06 if side == 0 else to - 0.06
		var p := Vector2(cos(a), sin(a)) * radius
		v.draw_colored_polygon(shift(ellipse(3.4, 4.6, 12), p), Color(0.30, 0.19, 0.08, 0.85))
		v.draw_colored_polygon(shift(ellipse(2.6, 3.8, 12), p + Vector2(-0.4, -0.4)), RATTAN_MID)
	v.draw_set_transform(Vector2.ZERO)

## 篮口 + 布料内衬。画在种子之前：布面是"底"，种子落在它上面。
static func basket_interior(v: CanvasItem, at: Vector2, scale: float, lean: float, state: Dictionary) -> void:
	var col: Color = state.get("cloth", CLOTH_RED)
	var lit: Color = state.get("cloth_lit", CLOTH_RED_LIT)
	var deep: Color = state.get("cloth_dark", CLOTH_RED_DARK)
	var pulse: float = state.get("pulse", 0.0)
	var flash: float = state.get("flash", 0.0)
	v.draw_set_transform(at, lean, Vector2(scale, scale))
	# 口沿：一圈缠出来的藤条。外描边 → 藤色 → 明暗斜纹，最后左上受光。
	v.draw_colored_polygon(ellipse(RIM_RX + 1.6, RIM_RY + 1.3, 40), Color(0.26, 0.15, 0.05, 0.55))
	v.draw_colored_polygon(ellipse(RIM_RX, RIM_RY, 40), RATTAN_MID)
	v.draw_colored_polygon(shift(ellipse(RIM_RX - 1.4, RIM_RY - 1.0, 40), Vector2(-0.6, -0.9)), RATTAN)
	for i in range(36):
		var a := TAU * float(i) / 36.0
		var p := Vector2(cos(a) * (RIM_RX - 1.2), sin(a) * (RIM_RY - 0.9))
		var n := Vector2(cos(a) / RIM_RX, sin(a) / RIM_RY).normalized()
		var tangent := Vector2(-n.y, n.x)
		# 斜纹横跨藤条厚度：这样才像一圈圈缠上去，而不是给圆环刷了层漆
		if i % 2 == 0:
			v.draw_line(p - n * 3.4 - tangent * 1.5, p + n * 3.4 + tangent * 1.5,
				Color(RATTAN_LIT, 0.55), 1.8, true)
		else:
			v.draw_line(p - n * 3.2 + tangent * 1.4, p + n * 3.2 - tangent * 1.4,
				Color(0.34, 0.20, 0.08, 0.38), 1.8, true)
	# 口沿受光：左上最亮的一段
	v.draw_arc(Vector2(-1.0, -0.8), RIM_RX - 2.4, PI * 1.06, PI * 1.72, 18,
		Color(1.0, 0.95, 0.82, 0.60), 1.8, true)
	# 篮口内侧的遮蔽阴影
	v.draw_colored_polygon(ellipse(OPEN_RX + 3.4, OPEN_RY + 2.4, 34), Color(0.26, 0.16, 0.08, 0.55))
	v.draw_colored_polygon(ellipse(OPEN_RX + 1.0, OPEN_RY + 0.6, 34), Color(0.32, 0.20, 0.10, 0.55))
	# 提手在布面上的投影：一道很淡的弧影，落在篮口后侧
	v.draw_arc(Vector2(0, -1.0), 26.0, PI * 1.05, PI * 1.95, 18, Color(0.22, 0.10, 0.05, 0.16), 5.0, true)
	# 布料：暗底 → 主色 → 后侧压深（布向后卷）→ 前侧提亮（布向前翻）
	v.draw_colored_polygon(shift(ellipse(OPEN_RX, OPEN_RY, 34), Vector2(0, 1.4)), deep)
	v.draw_colored_polygon(ellipse(OPEN_RX - 1.2, OPEN_RY - 1.0, 34), col)
	# 后侧遮蔽：篮口在布上压出的一道深影
	v.draw_colored_polygon(shift(ellipse(OPEN_RX - 4.0, OPEN_RY - 2.6, 30), Vector2(0, -3.4)),
		Color(0.28, 0.10, 0.06, 0.42))
	v.draw_colored_polygon(shift(ellipse(OPEN_RX - 9.0, OPEN_RY - 4.4, 26), Vector2(0, -2.2)),
		Color(0.26, 0.09, 0.05, 0.26))
	# 褶皱：四道从后沿拉到前沿的窄三角，暗亮相间
	for i in range(4):
		var t := (float(i) + 0.5) / 4.0
		var x0 := -22.0 + t * 44.0
		var x1 := x0 * 0.62
		var shade := Color(deep, 0.26) if i % 2 == 0 else Color(lit, 0.20)
		v.draw_colored_polygon(PackedVector2Array([
			Vector2(x0 - 3.0, -5.0), Vector2(x0 + 3.0, -5.0),
			Vector2(x1 + 4.4, 6.4), Vector2(x1 - 4.4, 6.4)]), shade)
	# 前沿受光：布从篮口翻出来，最靠前的一条最亮
	v.draw_colored_polygon(shift(ellipse(OPEN_RX - 7.0, OPEN_RY - 5.6, 24), Vector2(0, 3.6)),
		Color(lit, 0.30))
	v.draw_colored_polygon(shift(ellipse(OPEN_RX - 16.0, OPEN_RY - 6.6, 18), Vector2(-2.0, 3.0)),
		Color(lit, 0.22))
	_draw_cloth_motif(v, col, lit, deep, pulse)
	# 布边翻过口沿：一圈更亮的布料，把布和藤接起来
	v.draw_arc(Vector2(0, 0.6), OPEN_RX + 1.0, 0.0, PI, 30, Color(deep, 0.9), 3.2, true)
	v.draw_arc(Vector2(0, 0.2), OPEN_RX + 0.4, 0.0, PI, 30, Color(lit, 0.5), 1.4, true)
	# 状态光：颜色切换和接取时的短促提亮
	var glow := 0.5 + 0.5 * sin(float(state.get("clock", 0.0)) * 2.2)
	var boost := 1.0 + pulse * 2.2 + flash * 1.6
	v.draw_arc(Vector2.ZERO, RIM_RX + 2.4, 0, TAU, 40, Color(lit, 0.10 * boost), 4.0, true)
	v.draw_arc(Vector2.ZERO, RIM_RX + 1.2, 0, TAU, 40, Color(lit, (0.16 + 0.10 * glow) * boost), 1.6, true)
	v.draw_set_transform(Vector2.ZERO)

## 布料上的纹样：红=斜织纹，绿=叶纹，金=麦穗。颜色之外的第二重形状识别。
static func _draw_cloth_motif(v: CanvasItem, col: Color, lit: Color, deep: Color, pulse: float) -> void:
	var tint := Color(1.0, 0.97, 0.90, 0.085 + pulse * 0.10)
	if col.r > col.g and col.r > col.b:
		# 斜织：两组很淡的平行线，读作棉麻的织纹
		for i in range(6):
			var x := -20.0 + float(i) * 8.0
			v.draw_line(Vector2(x, -4.6), Vector2(x + 7.0, 4.6), tint, 0.8, true)
		for i in range(6):
			var x := -14.0 + float(i) * 8.0
			v.draw_line(Vector2(x, 4.6), Vector2(x + 7.0, -4.6), Color(tint, tint.a * 0.7), 0.8, true)
	elif col.g > col.r:
		for i in range(4):
			var x := -16.0 + float(i) * 11.0
			v.draw_line(Vector2(x, 4.0), Vector2(x + 1.0, -2.4), tint, 1.0, true)
			v.draw_line(Vector2(x + 1.0, -2.4), Vector2(x + 4.0, -0.6), tint, 0.9, true)
			v.draw_line(Vector2(x + 1.0, -2.4), Vector2(x - 1.6, -0.8), tint, 0.9, true)
	else:
		for i in range(5):
			var x := -14.0 + float(i) * 7.0
			v.draw_line(Vector2(x, 3.6), Vector2(x + 1.2, -3.2), tint, 1.0, true)
			v.draw_line(Vector2(x + 1.2, -3.2), Vector2(x + 3.2, -0.8), tint, 0.8, true)

## 篮身：藤编前壁。先铺藤条缝隙的暗色，再压横向藤条，缝里露出竖桩，
## 最后压口沿阴影、底缘和布带。横向藤条是主体，竖桩只从缝里透出来。
static func basket_body(v: CanvasItem, at: Vector2, scale: float, lean: float, state: Dictionary) -> void:
	var col: Color = state.get("cloth", CLOTH_RED)
	var lit: Color = state.get("cloth_lit", CLOTH_RED_LIT)
	var cloth_dark: Color = state.get("cloth_dark", CLOTH_RED_DARK)
	v.draw_set_transform(at, lean, Vector2(scale, scale))
	var body := _body_poly()
	# 落地暗部
	v.draw_colored_polygon(shift(body, Vector2(0, 1.6)), Color(0.22, 0.14, 0.05, 0.32))
	# 缝隙底色：整块压暗，后面横向藤条盖上去，露出来的就是缝
	v.draw_colored_polygon(body, Color(0.40, 0.27, 0.13, 1.0))
	var stakes := 13
	# 竖桩：从缝里透出来的短竖段，两端各一段
	for i in range(stakes):
		var t := float(i) / float(stakes - 1)
		var x := lerpf(-BODY_TOP_HALF + 1.0, BODY_TOP_HALF - 1.0, t)
		for k in range(2):
			var y0 := 15.4 + float(k) * 13.0
			var y1 := y0 + 11.4
			var xa := x * _half_at(y0) / BODY_TOP_HALF
			var xb := x * _half_at(y1) / BODY_TOP_HALF
			v.draw_line(Vector2(xa, y0), Vector2(xb, y1), Color(0.24, 0.15, 0.06, 0.55), 2.2, true)
			v.draw_line(Vector2(xa - 0.7, y0), Vector2(xb - 0.7, y1), Color(0.84, 0.66, 0.38, 0.30), 1.0, true)
	# 横向藤条：9 排细条，条间留 1px 缝
	var rows := 9
	var top_y := 14.4
	var step := 3.16
	var bend := 1.1
	var steps := 10
	for row in range(rows):
		var y := top_y + float(row) * step
		var hw := _half_at(y + 1.4) - 0.6
		var band := PackedVector2Array()
		var line_top := PackedVector2Array()
		var line_bot := PackedVector2Array()
		for i in range(steps + 1):
			var t := float(i) / float(steps)
			var dip := bend * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))
			band.append(Vector2(lerpf(-hw, hw, t), y + dip))
			line_top.append(Vector2(lerpf(-hw + 0.6, hw - 0.6, t), y + dip + 0.5))
			line_bot.append(Vector2(lerpf(-hw + 0.6, hw - 0.6, t), y + dip + 1.9))
		for i in range(steps + 1):
			var t := float(1.0 - float(i) / float(steps))
			var dip := bend * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))
			band.append(Vector2(lerpf(-hw, hw, t), y + 2.3 + dip))
		var tone := RATTAN if row % 2 == 0 else RATTAN_MID
		tone = tone.lerp(RATTAN_LIT, 0.10 * hash01(float(row) * 5.3))
		v.draw_colored_polygon(band, tone)
		v.draw_polyline(line_top, Color(RATTAN_LIT, 0.50), 0.9, true)
		v.draw_polyline(line_bot, Color(0.30, 0.19, 0.08, 0.30), 0.9, true)
		# 隔排把竖桩"压"到藤条上面：一小段竖亮条，形成真正的交错
		if row % 2 == 1:
			for i in range(stakes):
				var t := float(i) / float(stakes - 1)
				var x := lerpf(-hw + 1.4, hw - 1.4, t)
				var dip := bend * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))
				v.draw_line(Vector2(x, y + dip + 0.4), Vector2(x, y + dip + 2.1),
					Color(tone.lightened(0.20), 0.95), 1.9, true)
	# 竖桩：横条铺完再压一遍，编织的网格才立得住
	for i in range(stakes):
		var t := float(i) / float(stakes - 1)
		var x := lerpf(-BODY_TOP_HALF + 1.0, BODY_TOP_HALF - 1.0, t)
		var xa := x * _half_at(14.6) / BODY_TOP_HALF
		var xb := x * _half_at(BODY_H - 2.0) / BODY_TOP_HALF
		v.draw_line(Vector2(xa, 14.6), Vector2(xb, BODY_H - 2.0), Color(0.30, 0.18, 0.06, 0.20), 1.5, true)
		v.draw_line(Vector2(xa + 0.9, 14.6), Vector2(xb + 0.9, BODY_H - 2.0), Color(RATTAN_LIT, 0.16), 0.8, true)
	# 纤维：几道很短的深色须，破掉"规则排线"的机械感
	for i in range(22):
		var fy := 16.0 + float((i * 37) % 240) / 10.0
		var fx := -_half_at(fy) + 4.0 + float((i * 53) % 700) / 10.0
		if fx > _half_at(fy) - 4.0:
			continue
		v.draw_line(Vector2(fx, fy), Vector2(fx + 3.4, fy + 0.4), Color(0.32, 0.19, 0.07, 0.18), 0.8, true)
	# 圆柱受光：左侧亮带、右侧暗带
	var hw0 := _half_at(0.0)
	var hw1 := _half_at(BODY_H)
	v.draw_colored_polygon(PackedVector2Array([
		Vector2(-hw0, 12.0), Vector2(-hw0 * 0.34, 12.0),
		Vector2(-hw1 * 0.34, BODY_H), Vector2(-hw1, BODY_H)]),
		Color(1.0, 0.93, 0.74, 0.18))
	v.draw_colored_polygon(PackedVector2Array([
		Vector2(hw0 * 0.40, 12.0), Vector2(hw0, 12.0),
		Vector2(hw1, BODY_H), Vector2(hw1 * 0.40, BODY_H)]),
		Color(0.28, 0.16, 0.05, 0.24))
	# 口沿投影：篮口在篮身上压出的一道暗带，这是"有厚度"的关键
	for i in range(4):
		var y := 12.0 + float(i) * 2.2
		var hw := _half_at(y) - 0.4
		var strip := PackedVector2Array()
		for k in range(11):
			var t := float(k) / 10.0
			strip.append(Vector2(lerpf(-hw, hw, t), y + bend * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))))
		for k in range(11):
			var t := float(1.0 - float(k) / 10.0)
			strip.append(Vector2(lerpf(-hw, hw, t), y + 2.6 + bend * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))))
		v.draw_colored_polygon(strip, Color(0.22, 0.13, 0.05, 0.30 - float(i) * 0.062))
	# 底缘：一圈更粗的收口
	v.draw_colored_polygon(_base_band(), RATTAN_DARK)
	v.draw_polyline(_base_top(), Color(RATTAN_LIT, 0.42), 1.1, true)
	v.draw_polyline(_base_bottom(), Color(0.20, 0.12, 0.05, 0.45), 2.2, true)
	# 前侧布带：内衬布翻下来压在篮身上，是颜色状态的第二块实体色
	var band_top := 15.0
	var band := PackedVector2Array()
	var bw := _half_at(band_top) - 1.2
	for i in range(11):
		var t := float(i) / 10.0
		band.append(Vector2(lerpf(-bw, bw, t), band_top + 1.4 * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))))
	for i in range(11):
		var t := float(1.0 - float(i) / 10.0)
		band.append(Vector2(lerpf(-bw, bw, t), band_top + 5.2 + 1.4 * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))
			+ sin(t * 9.0) * 0.5))
	v.draw_colored_polygon(band, col)
	# 缝线：沿布带下缘一段虚线，布料才不是一块色块
	for i in range(9):
		var x := -bw + 4.0 + float(i) * (bw * 2.0 - 8.0) / 8.0
		v.draw_line(Vector2(x, band_top + 4.2), Vector2(x + 3.4, band_top + 4.2),
			Color(1.0, 0.96, 0.88, 0.45), 0.8, true)
	v.draw_polyline(PackedVector2Array([
		Vector2(-bw, band_top + 1.2), Vector2(0, band_top + 2.6), Vector2(bw, band_top + 1.2)]),
		Color(lit, 0.70), 1.2, true)
	v.draw_polyline(PackedVector2Array([
		Vector2(-bw, band_top + 5.6), Vector2(0, band_top + 6.8), Vector2(bw, band_top + 5.6)]),
		Color(cloth_dark, 0.80), 1.0, true)
	# 外轮廓：暖褐细线，不做粗黑描边
	v.draw_polyline(closed(body), Color(0.28, 0.17, 0.07, 0.65), 1.4, true)
	# 前侧口沿：压住布料内衬和落进来的种子
	v.draw_polyline(_rim_front_outer(), Color(0.22, 0.12, 0.04, 0.85), 7.2, true)
	v.draw_polyline(_rim_front_outer(), RATTAN_MID, 5.6, true)
	v.draw_polyline(shift(_rim_front_outer(), Vector2(0, -0.7)), RATTAN, 3.8, true)
	# 前侧口沿的缠绕纹：暗亮斜段交替，和篮口那一圈保持同一套画法
	for i in range(26):
		var t := (float(i) + 0.5) / 26.0
		var a := PI * t
		var p := Vector2(cos(a) * (BODY_TOP_HALF - 0.6), sin(a) * (RIM_RY - 0.4))
		var n := Vector2(cos(a) / BODY_TOP_HALF, sin(a) / RIM_RY).normalized()
		var tan := Vector2(-n.y, n.x)
		if i % 2 == 0:
			v.draw_line(p - n * 3.6 - tan * 1.6, p + n * 3.6 + tan * 1.6, Color(RATTAN_LIT, 0.50), 1.8, true)
		else:
			v.draw_line(p - n * 3.4 + tan * 1.5, p + n * 3.4 - tan * 1.5, Color(0.28, 0.16, 0.05, 0.34), 1.8, true)
	v.draw_polyline(shift(_rim_front_outer(), Vector2(0, -1.9)), Color(RATTAN_LIT, 0.75), 1.2, true)
	# 口沿内侧压一条暗边：布和藤的分界，没有它两者会糊在一起
	v.draw_polyline(shift(_rim_front_inner(), Vector2(0, 0.8)), Color(0.22, 0.12, 0.05, 0.55), 1.6, true)
	# 前侧布边：布从口沿翻出来的一条亮边
	v.draw_polyline(_rim_front_inner(), Color(lit, 0.55), 1.4, true)
	v.draw_set_transform(Vector2.ZERO)

## 吊牌：木牌 + 黄铜圈 + 种子图标。挂在篮子左侧，随篮子移动。
static func basket_badge(v: CanvasItem, at: Vector2, scale: float, kind: int, pop: float) -> void:
	var center := at + Vector2(-RIM_RX * scale - 12.0 * scale, 13.0 * scale)
	center.x = clampf(center.x, 22.0, 458.0)
	var r := 9.8 * scale * (1.0 + pop * 0.16)
	# 挂绳
	v.draw_line(at + Vector2(-RIM_RX * scale + 3.0, 2.0 * scale), center + Vector2(0, -r * 0.8),
		Color(0.42, 0.29, 0.16, 0.85), 1.5, true)
	v.draw_line(at + Vector2(-RIM_RX * scale + 3.6, 2.0 * scale), center + Vector2(0.6, -r * 0.8),
		Color(0.86, 0.72, 0.50, 0.55), 0.8, true)
	# 木牌
	v.draw_colored_polygon(shift(ellipse(r, r, 20), center + Vector2(0, 1.6)), Color(0.24, 0.16, 0.08, 0.22))
	v.draw_colored_polygon(shift(ellipse(r, r, 20), center), Color(CREAM, 0.97))
	v.draw_colored_polygon(shift(ellipse(r - 2.6, r - 2.6, 20), center), Color(0.97, 0.93, 0.82, 0.9))
	v.draw_arc(center, r - 0.4, 0, TAU, 24, BRASS_MID, 2.2, true)
	v.draw_arc(center, r - 1.4, PI * 1.02, PI * 1.72, 10, Color(BRASS_LIT, 0.8), 0.9, true)
	seed_at(v, center + Vector2(0, 0.4), kind, 0.08, 0.46 * (1.0 + pop * 0.12), 1.0)

# ---------------------------------------------------------------- 篮子几何（只算一次）

static func _half_at(y: float) -> float:
	var t := clampf(y / BODY_H, 0.0, 1.0)
	return lerpf(BODY_TOP_HALF, BODY_BOT_HALF, pow(t, 0.95))

static func _body_poly() -> PackedVector2Array:
	if _geo.has("body"):
		return _geo["body"]
	var points := PackedVector2Array()
	# 上缘：篮口前半圈。两侧收成直线弦，弦外那块由口沿盖住，避免轮廓自交。
	var steps := 12
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var a := lerpf(2.58, 0.565, t)
		points.append(Vector2(cos(a) * BODY_TOP_HALF, sin(a) * RIM_RY))
	points.append(Vector2(BODY_TOP_HALF, 0.0))
	# 右侧：沿篮壁收窄
	for i in range(1, 7):
		var y := (BODY_H - BOT_RY) * float(i) / 6.0
		points.append(Vector2(_half_at(y), y))
	# 底部：半椭圆
	for i in range(1, 13):
		var a := PI * float(i) / 12.0
		points.append(Vector2(cos(a) * BODY_BOT_HALF, BODY_H - BOT_RY + sin(a) * BOT_RY))
	# 左侧：回到篮口
	for i in range(5, 0, -1):
		var y := (BODY_H - BOT_RY) * float(i) / 6.0
		points.append(Vector2(-_half_at(y), y))
	_geo["body"] = points
	return points

static func _base_band() -> PackedVector2Array:
	if _geo.has("base"):
		return _geo["base"]
	var band := PackedVector2Array()
	var y0 := BODY_H - 5.6
	var hw := _half_at(y0)
	for i in range(9):
		var t := float(i) / 8.0
		band.append(Vector2(lerpf(-hw, hw, t), y0 + 0.8 * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))))
	for i in range(9):
		var t := float(1.0 - float(i) / 8.0)
		band.append(Vector2(lerpf(-hw, hw, t), BODY_H - 1.2 + 1.2 * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))))
	_geo["base"] = band
	return band

static func _base_top() -> PackedVector2Array:
	if _geo.has("base_top"):
		return _geo["base_top"]
	var hw := _half_at(BODY_H - 5.6)
	var line := PackedVector2Array()
	for i in range(9):
		var t := float(i) / 8.0
		line.append(Vector2(lerpf(-hw, hw, t), BODY_H - 5.6 + 0.8 * (1.0 - pow(absf(t * 2.0 - 1.0), 2.0))))
	_geo["base_top"] = line
	return line

static func _base_bottom() -> PackedVector2Array:
	if _geo.has("base_bottom"):
		return _geo["base_bottom"]
	var line := PackedVector2Array()
	for i in range(11):
		var a := PI * float(i) / 10.0
		line.append(Vector2(cos(a) * BODY_BOT_HALF, BODY_H - BOT_RY + sin(a) * BOT_RY * 0.92))
	_geo["base_bottom"] = line
	return line

static func _rim_front_outer() -> PackedVector2Array:
	if _geo.has("rim_outer"):
		return _geo["rim_outer"]
	var line := PackedVector2Array()
	for i in range(17):
		var a := PI * float(i) / 16.0
		line.append(Vector2(cos(a) * (BODY_TOP_HALF - 0.6), sin(a) * (RIM_RY - 0.4)))
	_geo["rim_outer"] = line
	return line

static func _rim_front_inner() -> PackedVector2Array:
	if _geo.has("rim_inner"):
		return _geo["rim_inner"]
	var line := PackedVector2Array()
	for i in range(17):
		var a := PI * float(i) / 16.0
		line.append(Vector2(cos(a) * (OPEN_RX + 1.0), sin(a) * (OPEN_RY + 0.8)))
	_geo["rim_inner"] = line
	return line
