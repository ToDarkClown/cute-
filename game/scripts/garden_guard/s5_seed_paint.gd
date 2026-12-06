extends RefCounted
## 接种子美术资源层：篮子、内衬布、种子都是烘焙好的位图，这一层只负责
## 摆位置、切状态色、叠光影，不再用多边形和渐变去模拟材质。
##
## 坐标约定：篮子所有分层都用同一张原画切出来，几何写在 BASKET_* 常量里，
## 画的时候先 draw_set_transform 到篮口中心，再按 "篮子局部像素" 摆放，
## 这样倾斜、缩放、换层都是同一套变换，不会错位。

const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")

const ART := "res://assets/garden_guard_s5_seed_v2/"

const TEX_BACK := preload("res://assets/garden_guard_s5_seed_v2/basket_back.png")
const TEX_FRONT := preload("res://assets/garden_guard_s5_seed_v2/basket_front.png")
const TEX_WELL_RED := preload("res://assets/garden_guard_s5_seed_v2/cloth_well_red.png")
const TEX_WELL_GREEN := preload("res://assets/garden_guard_s5_seed_v2/cloth_well_green.png")
const TEX_WELL_GOLD := preload("res://assets/garden_guard_s5_seed_v2/cloth_well_gold.png")
const TEX_DRAPE_RED := preload("res://assets/garden_guard_s5_seed_v2/cloth_drape_red.png")
const TEX_DRAPE_GREEN := preload("res://assets/garden_guard_s5_seed_v2/cloth_drape_green.png")
const TEX_DRAPE_GOLD := preload("res://assets/garden_guard_s5_seed_v2/cloth_drape_gold.png")
const TEX_DRAPE_SHADOW := preload("res://assets/garden_guard_s5_seed_v2/cloth_drape_shadow.png")
const TEX_SEEDS := [
	preload("res://assets/garden_guard_s5_seed_v2/seed_red.png"),
	preload("res://assets/garden_guard_s5_seed_v2/seed_green.png"),
	preload("res://assets/garden_guard_s5_seed_v2/seed_gold.png"),
	preload("res://assets/garden_guard_s5_seed_v2/seed_rainbow.png"),
	preload("res://assets/garden_guard_s5_seed_v2/seed_thorn.png"),
]
const TEX_DOT := preload("res://assets/garden_guard_s5_seed_v2/fx_dot.png")
const TEX_PETAL := preload("res://assets/garden_guard_s5_seed_v2/fx_petal.png")
const TEX_GLOW := preload("res://assets/garden_guard_s5_seed_v2/fx_glow.png")
const TEX_SHADOW := preload("res://assets/garden_guard_s5_seed_v2/fx_shadow.png")

# ---------------------------------------------------------------- 色板
# 奶油白 + 深绿 + 暖褐，少量金色和果实红。避免整屏黄棕。
const INK := Color("3b3026")
const INK_SOFT := Color("6b5a49")
const INK_MUTED := Color("917f6b")
const CREAM := Color("fffdf6")
const CREAM_WARM := Color("fdf4e3")
const BORDER := Color("e6d7ba")
const LEAF := Color("5f8b45")
const LEAF_DEEP := Color("3f6330")
const GOLD := Color("e9b64a")
const GOLD_DEEP := Color("b6832a")
const RED := Color("cf4a3c")
const RED_DEEP := Color("97302a")
const GREEN := Color("5c9a53")
const GREEN_DEEP := Color("3d6f3d")

# ---------------------------------------------------------------- 篮子几何
## 原画 360x251（第三轮新筐子，裁切后 1231x858），篮口中心与内径按原画量出来。
const TEX_W := 360.0
const TEX_H := 251.0
const RIM_CX := 180.44
const RIM_CY := 80.71
## 篮口内衬布画布 = 内椭圆 + 8px 留白；翻边画布向下加高到布边垂出篮口。
const WELL_W := 266.33
const WELL_H := 121.28
const DRAPE_W := 266.33
const DRAPE_H := 160.43
## 屏幕上的篮子宽度（逻辑像素）。开口内半宽 = 40，与判定半宽严格一致。
const BASKET_W := 115.14
const K := BASKET_W / TEX_W

## 种子在屏幕上的基准尺寸。
const SEED_SIZE := 29.0
const SEED_K := SEED_SIZE / 96.0

static var _ui := {}

# ---------------------------------------------------------------- 篮子

static func _place(v: CanvasItem, at: Vector2, scale: float, lean: float) -> void:
	v.draw_set_transform(at, lean, Vector2(scale, scale))

static func basket_back(v: CanvasItem, at: Vector2, scale: float, lean: float) -> void:
	_place(v, at, scale, lean)
	v.draw_texture_rect(TEX_BACK, Rect2(-RIM_CX * K, -RIM_CY * K, TEX_W * K, TEX_H * K), false)
	v.draw_set_transform(Vector2.ZERO)

static func basket_front(v: CanvasItem, at: Vector2, scale: float, lean: float) -> void:
	_place(v, at, scale, lean)
	v.draw_texture_rect(TEX_FRONT, Rect2(-RIM_CX * K, -RIM_CY * K, TEX_W * K, TEX_H * K), false)
	v.draw_set_transform(Vector2.ZERO)

## 篮口内衬布。state.color：0 红 / 1 绿 / 2 金（丰收）。
static func cloth_well(v: CanvasItem, at: Vector2, scale: float, lean: float, color: int) -> void:
	_place(v, at, scale, lean)
	v.draw_texture_rect(_well_tex(color),
		Rect2(-WELL_W * K * 0.5, -WELL_H * K * 0.5, WELL_W * K, WELL_H * K), false)
	v.draw_set_transform(Vector2.ZERO)

## 前侧翻边：布沿篮口压出去一小段，画在前壁之上。投影先画，布边后画。
static func cloth_drape(v: CanvasItem, at: Vector2, scale: float, lean: float, color: int) -> void:
	_place(v, at, scale, lean)
	# 翻边画布向下加高，篮口中心仍在 WELL_H/2 处，所以顶部与内衬布对齐。
	var rect := Rect2(-DRAPE_W * K * 0.5, -WELL_H * K * 0.5, DRAPE_W * K, DRAPE_H * K)
	v.draw_texture_rect(TEX_DRAPE_SHADOW, rect, false)
	v.draw_texture_rect(_drape_tex(color), rect, false)
	v.draw_set_transform(Vector2.ZERO)

static func _well_tex(color: int) -> Texture2D:
	if color == 1:
		return TEX_WELL_GREEN
	if color == 2:
		return TEX_WELL_GOLD
	return TEX_WELL_RED

static func _drape_tex(color: int) -> Texture2D:
	if color == 1:
		return TEX_DRAPE_GREEN
	if color == 2:
		return TEX_DRAPE_GOLD
	return TEX_DRAPE_RED

## 落地投影：柔和椭圆 + 中心一块更实的接触影，篮子抬起时散开变淡。
static func basket_shadow(v: CanvasItem, at: Vector2, scale: float, lift: float) -> void:
	var k := BASKET_W * scale
	var spread := clampf(1.0 + lift * 0.02, 1.0, 1.16)
	var alpha := clampf(0.42 - lift * 0.03, 0.12, 0.42)
	var center := at + Vector2(2.0, 41.0 * scale)
	v.draw_texture_rect(TEX_SHADOW, Rect2(center.x - k * 0.62 * spread, center.y - k * 0.17 * spread,
		k * 1.24 * spread, k * 0.34 * spread), false, Color(0.18, 0.22, 0.09, alpha * 0.6))
	v.draw_texture_rect(TEX_SHADOW, Rect2(center.x - k * 0.44 * spread, center.y - k * 0.08 * spread,
		k * 0.88 * spread, k * 0.17 * spread), false, Color(0.13, 0.16, 0.06, alpha))

## 口沿光：颜色状态和丰收时沿篮口打的一圈柔光（用软贴图叠，不用描边）。
static func rim_light(v: CanvasItem, at: Vector2, scale: float, tint: Color, strength: float) -> void:
	if strength <= 0.01:
		return
	var k := BASKET_W * scale
	# 只沿着篮口画一圈光，不用整块柔光盖住布面（否则红/绿/金会被洗白）。
	var rx := 40.0 * scale
	var ry := 17.0 * scale
	v.draw_set_transform(at, 0.0, Vector2(1.0, ry / rx))
	for layer in [[rx, 6.0, 0.10], [rx - 2.0, 2.6, 0.20], [rx - 3.6, 0.9, 0.42]]:
		v.draw_arc(Vector2.ZERO, float(layer[0]), 0.0, TAU, 48, Color(tint, strength * float(layer[2])), float(layer[1]), true)
	v.draw_set_transform(Vector2.ZERO)

# ---------------------------------------------------------------- 种子

static func seed_color(kind: int) -> Color:
	match kind:
		C.Kind.RED:
			return RED
		C.Kind.GREEN:
			return GREEN
		C.Kind.GOLD:
			return GOLD
		C.Kind.RAINBOW:
			return Color("f0d7a4")
		_:
			return Color("5a4458")

static func seed_scale(kind: int) -> float:
	# 稀有度靠体量区分：黄金最大，荆棘略小但轮廓最尖锐。
	match kind:
		C.Kind.GOLD:
			return 1.16
		C.Kind.RAINBOW:
			return 1.12
		C.Kind.THORN:
			return 1.02
		C.Kind.RED:
			return 1.04
		_:
			return 1.0

## 画一颗种子。angle 是自转，scale 是整体缩放（判定尺寸不随缩放改变）。
static func seed_at(v: CanvasItem, at: Vector2, kind: int, angle: float, scale: float, alpha: float) -> void:
	if alpha <= 0.004 or scale <= 0.001:
		return
	var s := scale * SEED_K * seed_scale(kind)
	v.draw_set_transform(at, angle, Vector2(s, s))
	v.draw_texture_rect(TEX_SEEDS[clampi(kind, 0, TEX_SEEDS.size() - 1)],
		Rect2(-48, -48, 96, 96), false, Color(1, 1, 1, alpha))
	v.draw_set_transform(Vector2.ZERO)

## 种子的柔光底：稀有种子在画面里有一点点自身的光，不改变判定。
static func seed_glow(v: CanvasItem, at: Vector2, kind: int, scale: float, alpha: float) -> void:
	if kind == C.Kind.THORN or alpha <= 0.01:
		return
	var tint := seed_color(kind)
	var r := SEED_SIZE * 1.5 * scale
	v.draw_texture_rect(TEX_GLOW, Rect2(at.x - r, at.y - r, r * 2, r * 2), false,
		Color(tint, alpha * (0.34 if kind == C.Kind.GOLD else 0.12 if kind == C.Kind.RAINBOW else 0.10)))

# ---------------------------------------------------------------- 通用绘制

## 圆角面板：直接走 StyleBoxFlat（引擎侧有缓存，比逐帧切色带干净）。
static func card(v: CanvasItem, rect: Rect2, radius: int, fill: Color, border: Color = Color.TRANSPARENT,
		shadow: int = 0, border_width: int = 1) -> void:
	var key := "card_%d_%s_%s_%d_%d" % [radius, fill.to_html(), border.to_html(), shadow, border_width]
	var box: StyleBoxFlat = _ui.get(key)
	if box == null:
		box = StyleBoxFlat.new()
		box.bg_color = fill
		box.border_color = border
		box.set_border_width_all(border_width if border.a > 0.0 else 0)
		box.set_corner_radius_all(radius)
		box.anti_aliasing = true
		box.corner_detail = 8
		if shadow > 0:
			box.shadow_color = Color(0.22, 0.17, 0.10, 0.20)
			box.shadow_size = shadow
			box.shadow_offset = Vector2(0, 2)
		_ui[key] = box
	v.draw_style_box(box, rect)

static func circle(v: CanvasItem, at: Vector2, radius: float, fill: Color) -> void:
	v.draw_circle(at, radius, fill, true, -1.0, true)

static func soft_shadow(v: CanvasItem, at: Vector2, rx: float, ry: float, tint: Color, layers: int = 3) -> void:
	for i in range(layers):
		var k := 1.0 - float(i) / float(maxi(1, layers)) * 0.5
		var a := tint.a * (0.4 + 0.6 * float(i) / float(maxi(1, layers - 1)))
		v.draw_texture_rect(TEX_GLOW, Rect2(at.x - rx * k, at.y - ry * k, rx * 2.0 * k, ry * 2.0 * k),
			false, Color(tint, a))

## 旧接口保留：结算面板还在用横向渐变填充和描边。
static func fill_round(v: CanvasItem, rect: Rect2, radius: float, top: Color, bottom: Color,
		bands: int = 12, steps: int = 4) -> void:
	card(v, rect, int(radius), top.lerp(bottom, 0.5))

static func outline_round(v: CanvasItem, rect: Rect2, radius: float, tint: Color,
		width: float = 1.4, steps: int = 5) -> void:
	var key := "outline_%d_%.2f_%s" % [int(radius), width, tint.to_html()]
	var box: StyleBoxFlat = _ui.get(key)
	if box == null:
		box = StyleBoxFlat.new()
		box.bg_color = Color.TRANSPARENT
		box.border_color = tint
		box.set_border_width_all(int(round(width)))
		box.set_corner_radius_all(int(radius))
		box.anti_aliasing = true
		_ui[key] = box
	v.draw_style_box(box, rect)

## 一条柔和的暖光带（丰收模式的环境光），用软贴图横向铺开。
static func light_band(v: CanvasItem, rect: Rect2, tint: Color, strength: float) -> void:
	if strength <= 0.01:
		return
	v.draw_texture_rect(TEX_GLOW, rect, false, Color(tint, strength))


# ---------------------------------------------------------------- 游戏边框
# 绘本相框：外侧深色结构边 → 轻原木受光面 → 圆润倒角 → 内侧细暗边 → 画面内阴影。
# 木框用 StyleBoxFlat 的「只画边框」叠出同心环，圆角和接缝由引擎保证；
# 只有丰收模式的内沿流光每帧变化；不接收鼠标。

const FRAME_W := 7.6
const FRAME_OUTER_R := 14.0
const FRAME_INNER_R := 12.0

static var _frame_boxes := {}
static var _inner_edge := PackedVector2Array()


static func _frame_box(v: CanvasItem, inset: float, radius: float, width: float, tint: Color) -> void:
	var key := "frame_%.2f_%.2f_%.2f_%s" % [inset, radius, width, tint.to_html()]
	var box: StyleBoxFlat = _frame_boxes.get(key)
	if box == null:
		box = StyleBoxFlat.new()
		box.draw_center = false
		box.bg_color = Color.TRANSPARENT
		box.border_color = tint
		box.set_border_width_all(int(round(width)))
		box.set_corner_radius_all(int(round(radius)))
		box.corner_detail = 10
		box.anti_aliasing = true
		box.anti_aliasing_size = 0.6
		_frame_boxes[key] = box
	v.draw_style_box(box, Rect2(inset, inset, 480.0 - inset * 2.0, 400.0 - inset * 2.0))


static func _inner_edge_path() -> PackedVector2Array:
	if not _inner_edge.is_empty():
		return _inner_edge
	for i in range(32):
		_inner_edge.append(frame_point(float(i) / 32.0, FRAME_W + 1.2))
	_inner_edge.append(_inner_edge[0])
	return _inner_edge


## 内沿周长上的一点，t=0..1 顺时针。用于丰收流光的缓慢移动。
static func frame_point(t: float, inset: float) -> Vector2:
	var rect := Rect2(inset, inset, 480.0 - inset * 2.0, 400.0 - inset * 2.0)
	var r := maxf(2.0, FRAME_INNER_R - (inset - FRAME_W))
	var straight_x := maxf(0.0, rect.size.x - r * 2.0)
	var straight_y := maxf(0.0, rect.size.y - r * 2.0)
	var arc := PI * 0.5 * r
	var total := (straight_x + straight_y) * 2.0 + arc * 4.0
	var d := fposmod(t, 1.0) * total
	if d < straight_x:
		return Vector2(rect.position.x + r + d, rect.position.y)
	d -= straight_x
	if d < arc:
		return Vector2(rect.end.x - r, rect.position.y + r) + Vector2.from_angle(-PI * 0.5 + d / r) * r
	d -= arc
	if d < straight_y:
		return Vector2(rect.end.x, rect.position.y + r + d)
	d -= straight_y
	if d < arc:
		return Vector2(rect.end.x - r, rect.end.y - r) + Vector2.from_angle(d / r) * r
	d -= arc
	if d < straight_x:
		return Vector2(rect.end.x - r - d, rect.end.y)
	d -= straight_x
	if d < arc:
		return Vector2(rect.position.x + r, rect.end.y - r) + Vector2.from_angle(PI * 0.5 + d / r) * r
	d -= arc
	if d < straight_y:
		return Vector2(rect.position.x, rect.end.y - r - d)
	d -= straight_y
	return Vector2(rect.position.x + r, rect.position.y + r) + Vector2.from_angle(PI + d / r) * r


## 圆角外侧的四个角：把木框圆角之外的画面补成木色。
## 画框外沿保持方角（窗口本身是方的），内侧开口仍是圆角；
## 再用 45° 拼接缝把四个角连起来，避免出现黑色直角或缺口。
static func _corner_crescents(v: CanvasItem, radius: float, tint: Color) -> void:
	var steps := 8
	var corners := [
		[Vector2(0, 0), Vector2(radius, radius), PI, PI * 1.5],
		[Vector2(480, 0), Vector2(480 - radius, radius), PI * 1.5, TAU],
		[Vector2(480, 400), Vector2(480 - radius, 400 - radius), 0.0, PI * 0.5],
		[Vector2(0, 400), Vector2(radius, 400 - radius), PI * 0.5, PI],
	]
	for data in corners:
		var origin: Vector2 = data[0]
		var center: Vector2 = data[1]
		var a0: float = data[2]
		var a1: float = data[3]
		var pts := PackedVector2Array([origin])
		for i in range(steps + 1):
			pts.append(center + Vector2.from_angle(lerpf(a0, a1, float(i) / float(steps))) * radius)
		v.draw_colored_polygon(pts, tint)


static func game_frame(v: CanvasItem, warm: float, clock: float, reduced: bool) -> void:
	_corner_crescents(v, FRAME_OUTER_R, Color("c8935c"))
	# 1) 外侧深色结构边 + 原木主体 + 外侧受光 + 内侧背光 + 内侧细暗边
	_frame_box(v, 0.0, FRAME_OUTER_R, 7.8, Color(0.26, 0.16, 0.10, 0.97))
	_frame_box(v, 1.05, FRAME_OUTER_R - 1.0, 5.5, Color("c8935c"))
	_frame_box(v, 1.15, FRAME_OUTER_R - 1.1, 1.0, Color(0.94, 0.79, 0.55, 0.62))
	_frame_box(v, 5.05, FRAME_INNER_R + 1.0, 1.2, Color(0.47, 0.29, 0.16, 0.55))
	_frame_box(v, FRAME_W - 1.0, FRAME_INNER_R - 1.0, 0.9, Color(0.22, 0.13, 0.08, 0.7))
	# 2) 画面与框架之间的柔和内阴影：四条软边 + 四角
	var shadow := Color(0.19, 0.12, 0.07, 0.20)
	v.draw_texture_rect(TEX_GLOW, Rect2(FRAME_W, FRAME_W - 13.0, 480.0 - FRAME_W * 2.0, 34.0), false, shadow)
	v.draw_texture_rect(TEX_GLOW, Rect2(FRAME_W, 400.0 - FRAME_W - 21.0, 480.0 - FRAME_W * 2.0, 34.0), false, shadow)
	v.draw_texture_rect(TEX_GLOW, Rect2(FRAME_W - 13.0, FRAME_W, 34.0, 400.0 - FRAME_W * 2.0), false, shadow)
	v.draw_texture_rect(TEX_GLOW, Rect2(480.0 - FRAME_W - 21.0, FRAME_W, 34.0, 400.0 - FRAME_W * 2.0), false, shadow)
	for corner in [Vector2(FRAME_W, FRAME_W), Vector2(480.0 - FRAME_W, FRAME_W),
			Vector2(FRAME_W, 400.0 - FRAME_W), Vector2(480.0 - FRAME_W, 400.0 - FRAME_W)]:
		v.draw_texture_rect(TEX_GLOW, Rect2(corner.x - 27.0, corner.y - 27.0, 54.0, 54.0), false,
			Color(0.19, 0.12, 0.07, 0.15))
	# 2.5) 最外沿 1px 暗线：方角与直边连续，不留白边/黑直角
	v.draw_rect(Rect2(0.5, 0.5, 479.0, 399.0), Color(0.26, 0.16, 0.10, 0.9), false, 1.0)
	# 3) 每边几道很淡的木纹，只做方向感，不做密集纹理
	var grain := Color(0.38, 0.22, 0.11, 0.14)
	for i in range(4):
		var off := 2.0 + float(i) * 1.35
		v.draw_line(Vector2(50.0 + float(i) * 41.0, off), Vector2(128.0 + float(i) * 52.0, off + 0.5), grain, 0.7, true)
		v.draw_line(Vector2(318.0 + float(i) * 22.0, 400.0 - off), Vector2(404.0 + float(i) * 16.0, 400.0 - off - 0.4), grain, 0.7, true)
		v.draw_line(Vector2(off, 74.0 + float(i) * 46.0), Vector2(off + 0.5, 140.0 + float(i) * 44.0), grain, 0.7, true)
		v.draw_line(Vector2(480.0 - off, 216.0 + float(i) * 38.0), Vector2(480.0 - off - 0.4, 278.0 + float(i) * 34.0), grain, 0.7, true)
	# 4) 四角 45° 拼接缝
	for corner in [Vector2(3.4, 3.4), Vector2(476.6, 3.4), Vector2(3.4, 396.6), Vector2(476.6, 396.6)]:
		var sx := -1.0 if corner.x > 240.0 else 1.0
		var sy := -1.0 if corner.y > 200.0 else 1.0
		v.draw_line(corner, corner + Vector2(sx, sy) * 6.6, Color(0.24, 0.14, 0.08, 0.40), 1.0, true)
	# 6) 左右边中部的两簇小藤叶：少量精致装饰，避开 HUD 与篮口
	_sprig(v, Vector2(5.6, 150.0), 0.18, 0.74)
	_sprig(v, Vector2(474.4, 236.0), PI - 0.18, 0.68)

	if warm > 0.01:
		_frame_harvest(v, clampf(warm, 0.0, 1.0), clock, reduced)


## 一片画出来的藤叶：圆头尖尾，带暗边与中脉，比旋转贴图更像手绘。
static func _vine_leaf(v: CanvasItem, base: Vector2, angle: float, length: float,
		width: float, fill: Color, edge: Color) -> void:
	var dir := Vector2.from_angle(angle)
	var side := Vector2.from_angle(angle + PI * 0.5)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var steps := 7
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var w := width * pow(sin(t * PI), 0.72) * (1.0 - 0.30 * t)
		var bend := side * (sin(t * PI) * width * 0.18)
		left.append(base + dir * (length * t) + bend + side * w)
		right.append(base + dir * (length * t) + bend - side * w)
	var outline := PackedVector2Array()
	for p in left:
		outline.append(p)
	for i in range(right.size() - 1, -1, -1):
		outline.append(right[i])
	# 投影
	var shadow := PackedVector2Array()
	for p in outline:
		shadow.append(p + Vector2(0.9, 1.2))
	v.draw_colored_polygon(shadow, Color(0.18, 0.12, 0.06, 0.18))
	v.draw_colored_polygon(outline, fill)
	var rim := PackedVector2Array(outline)
	rim.append(outline[0])
	v.draw_polyline(rim, edge, 0.7, true)
	# 中脉：从叶柄到叶尖的一条淡线
	v.draw_line(base, base + dir * (length * 0.94), Color(0.82, 0.88, 0.66, 0.35), 0.6, true)


## 一簇沿边框生长的迷你藤：S 形枝、交错叶片、两颗小果。
static func _sprig(v: CanvasItem, at: Vector2, angle: float, scale: float) -> void:
	var stem := Color(0.33, 0.42, 0.24, 0.95)
	var fill := Color(0.48, 0.61, 0.35, 0.96)
	var edge := Color(0.27, 0.36, 0.19, 0.95)
	var dir := Vector2.from_angle(angle)
	var side := Vector2.from_angle(angle + PI * 0.5)
	var pts := PackedVector2Array()
	for i in range(9):
		var t := float(i) / 8.0
		pts.append(at + dir * (22.0 * scale * t) + side * (sin(t * PI * 1.25) * 3.6 * scale))
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(0.8, 1.3))
	v.draw_polyline(shadow, Color(0.16, 0.10, 0.05, 0.22), 1.3, true)
	v.draw_polyline(pts, stem, 1.0, true)
	var spots := [[2, 1.0, 10.0], [3, -1.0, 11.5], [5, 1.0, 9.0], [6, -1.0, 7.0]]
	for spot in spots:
		var idx: int = spot[0]
		var flip: float = spot[1]
		var length: float = float(spot[2]) * scale
		var base: Vector2 = pts[mini(idx, pts.size() - 1)] + side * flip * 0.8
		var leaf_angle := angle + flip * 0.95
		_vine_leaf(v, base, leaf_angle, length, length * 0.34, fill, edge)
	v.draw_circle(pts[pts.size() - 1], 1.6 * scale, Color(0.90, 0.68, 0.32, 0.98), true, -1.0, true)
	v.draw_circle(pts[pts.size() - 2] + side * 1.4, 1.1 * scale, Color(0.80, 0.55, 0.25, 0.95), true, -1.0, true)


## 丰收边框：内沿一条缓慢流动的暖金光，四角少量金色叶片与光尘。
static func _frame_harvest(v: CanvasItem, warm: float, clock: float, reduced: bool) -> void:
	var pulse := 0.82 + 0.18 * sin(clock * 1.3)
	# 四条内沿柔光带 + 四角暖光：用贴图矩形，避免每帧对宽折线做 AA 细分
	var band := 14.0
	var tint := Color(1.0, 0.76, 0.34, 0.26 * warm * pulse)
	v.draw_texture_rect(TEX_GLOW, Rect2(FRAME_W, FRAME_W - band * 0.25, 480.0 - FRAME_W * 2.0, band), false, tint)
	v.draw_texture_rect(TEX_GLOW, Rect2(FRAME_W, 400.0 - FRAME_W - band * 0.75, 480.0 - FRAME_W * 2.0, band), false, tint)
	v.draw_texture_rect(TEX_GLOW, Rect2(FRAME_W - band * 0.25, FRAME_W, band, 400.0 - FRAME_W * 2.0), false, tint)
	v.draw_texture_rect(TEX_GLOW, Rect2(480.0 - FRAME_W - band * 0.75, FRAME_W, band, 400.0 - FRAME_W * 2.0), false, tint)
	for corner in [Vector2(FRAME_W + 6.0, FRAME_W + 6.0), Vector2(480.0 - FRAME_W - 6.0, FRAME_W + 6.0),
			Vector2(FRAME_W + 6.0, 400.0 - FRAME_W - 6.0), Vector2(480.0 - FRAME_W - 6.0, 400.0 - FRAME_W - 6.0)]:
		v.draw_texture_rect(TEX_GLOW, Rect2(corner.x - 19.0, corner.y - 19.0, 38.0, 38.0), false,
			Color(1.0, 0.78, 0.38, 0.24 * warm * pulse))
	# 内沿一条亮金线：暗金描底 + 亮线，只有 32 个采样点
	var edge_path := _inner_edge_path()
	v.draw_polyline(edge_path, Color(0.38, 0.20, 0.05, 0.34 * warm), 2.6, false)
	v.draw_polyline(edge_path, Color(1.0, 0.86, 0.46, 0.95 * warm * pulse), 1.3, true)
	# 三团缓慢绕行的暖光，让流动感明确
	for i in range(3):
		var t := float(i) / 3.0 + (0.0 if reduced else clock * 0.042)
		var at: Vector2 = frame_point(t, FRAME_W + 3.0)
		v.draw_texture_rect(TEX_GLOW, Rect2(at.x - 23.0, at.y - 23.0, 46.0, 46.0), false,
			Color(1.0, 0.70, 0.22, 0.50 * warm * pulse))
	# 流动光点：贴着内沿绕圈，约 18 秒一圈
	var count := 9
	for i in range(count):
		var t := float(i) / float(count) + (0.0 if reduced else clock * 0.055)
		var at: Vector2 = frame_point(t, FRAME_W + 4.5)
		var twinkle := 0.55 + 0.45 * sin(clock * 2.1 + float(i) * 1.7)
		var r := 4.6 + 2.0 * twinkle
		v.draw_texture_rect(TEX_DOT, Rect2(at.x - r, at.y - r, r * 2.0, r * 2.0), false,
			Color(1.0, 0.87, 0.46, 0.92 * warm * twinkle))
	# 左右边中部：金色叶片与光尘（四角被 HUD/状态条压住）
	for side in [[Vector2(11.0, 168.0), 0.22], [Vector2(469.0, 262.0), PI - 0.22]]:
		var anchor: Vector2 = side[0]
		var ang: float = side[1]
		var dir := Vector2.from_angle(ang)
		v.draw_texture_rect(TEX_GLOW, Rect2(anchor.x - 17.0, anchor.y - 17.0, 34.0, 34.0), false,
			Color(1.0, 0.78, 0.38, 0.26 * warm))
		_vine_leaf(v, anchor, ang, 8.2, 2.8, Color(1.0, 0.80, 0.38, 0.78 * warm), Color(0.55, 0.31, 0.07, 0.62 * warm))
		_vine_leaf(v, anchor + dir * 4.2 + Vector2(-dir.y, dir.x) * 1.8, ang + 0.85, 5.6, 2.0,
			Color(1.0, 0.90, 0.56, 0.70 * warm), Color(0.58, 0.34, 0.09, 0.55 * warm))
		_vine_leaf(v, anchor + dir * 5.4, ang - 0.55, 4.8, 1.8,
			Color(1.0, 0.86, 0.46, 0.62 * warm), Color(0.58, 0.34, 0.09, 0.50 * warm))
		for i in range(4):
			var drift := Vector2(sin(clock * 0.7 + float(i) * 2.1), cos(clock * 0.5 + float(i) * 1.3)) * 2.4
			var at: Vector2 = anchor + Vector2.from_angle(float(i) * 1.9 + 0.4) * (8.0 + float(i) * 3.5) + drift
			var r := 1.4 + 0.7 * sin(clock * 2.4 + float(i))
			v.draw_texture_rect(TEX_DOT, Rect2(at.x - r, at.y - r, r * 2.0, r * 2.0), false,
				Color(1.0, 0.92, 0.66, 0.55 * warm))
