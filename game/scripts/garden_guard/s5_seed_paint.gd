extends RefCounted
## 接种子美术资源层：篮子、内衬布、种子都是烘焙好的位图，这一层只负责
## 摆位置、切状态色、叠光影，不再用多边形和渐变去模拟材质。
##
## 坐标约定：篮子所有分层都用同一张原画切出来，几何写在 BASKET_* 常量里，
## 画的时候先 draw_set_transform 到篮口中心，再按 "篮子局部像素" 摆放，
## 这样倾斜、缩放、换层都是同一套变换，不会错位。

const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")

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

static func _place(v: CanvasItem, at: Vector2, scale: float, lean: float, squash: float = 1.0) -> void:
	var sx := scale * (2.0 - squash)
	var sy := scale * squash
	v.draw_set_transform(at, lean, Vector2(sx, sy))

static func basket_back(v: CanvasItem, at: Vector2, scale: float, lean: float, squash: float = 1.0) -> void:
	_place(v, at, scale, lean, squash)
	v.draw_texture_rect(TEX_BACK, Rect2(-RIM_CX * K, -RIM_CY * K, TEX_W * K, TEX_H * K), false)
	v.draw_set_transform(Vector2.ZERO)

static func basket_front(v: CanvasItem, at: Vector2, scale: float, lean: float, squash: float = 1.0) -> void:
	_place(v, at, scale, lean, squash)
	v.draw_texture_rect(TEX_FRONT, Rect2(-RIM_CX * K, -RIM_CY * K, TEX_W * K, TEX_H * K), false)
	v.draw_set_transform(Vector2.ZERO)

## 篮口内衬布。state.color：0 红 / 1 绿 / 2 金（丰收）。
static func cloth_well(v: CanvasItem, at: Vector2, scale: float, lean: float, color: int, squash: float = 1.0) -> void:
	_place(v, at, scale, lean, squash)
	v.draw_texture_rect(_well_tex(color),
		Rect2(-WELL_W * K * 0.5, -WELL_H * K * 0.5, WELL_W * K, WELL_H * K), false)
	v.draw_set_transform(Vector2.ZERO)

## 前侧翻边：布沿篮口压出去一小段，画在前壁之上；翻边中央绘高辨识双编码绣章。
static func cloth_drape(v: CanvasItem, at: Vector2, scale: float, lean: float, color: int, squash: float = 1.0) -> void:
	_place(v, at, scale, lean, squash)
	# 翻边画布向下加高，篮口中心仍在 WELL_H/2 处，所以顶部与内衬布对齐。
	var rect := Rect2(-DRAPE_W * K * 0.5, -WELL_H * K * 0.5, DRAPE_W * K, DRAPE_H * K)
	v.draw_texture_rect(TEX_DRAPE_SHADOW, rect, false)
	v.draw_texture_rect(_drape_tex(color), rect, false)
	_draw_cloth_emblem(v, Vector2(0.0, 21.0), color, 1.0)
	v.draw_set_transform(Vector2.ZERO)

## 篮布双编码徽章（在局部坐标绘制）：红＝暖金菱星，绿＝嫩绿三叶，金＝麦穗星徽。
static func _draw_cloth_emblem(v: CanvasItem, c: Vector2, color: int, s: float) -> void:
	if color == 0:
		# 红篮：暖金菱星（四芒星 + 暗红绣边 + 奶油芯）
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in range(8):
			var ang := -PI * 0.5 + float(i) * PI * 0.25
			var r_out := (7.6 if i % 2 == 0 else 3.2) * s
			var r_in := (5.8 if i % 2 == 0 else 2.2) * s
			outer.append(c + Vector2.from_angle(ang) * r_out)
			inner.append(c + Vector2.from_angle(ang) * r_in)
		v.draw_colored_polygon(outer, Color(0.45, 0.12, 0.10, 0.72))
		v.draw_colored_polygon(inner, Color("ffe28a"))
		v.draw_circle(c, 1.6 * s, Color("fff9e4"), true, -1.0, true)
	elif color == 1:
		# 绿篮：嫩绿三叶草（三叶 + 短柄 + 墨绿绣边）
		var stem_a := c + Vector2(0.0, 1.8 * s)
		var stem_b := c + Vector2(0.0, 6.2 * s)
		v.draw_line(stem_a, stem_b, Color(0.15, 0.34, 0.16, 0.85), 2.4 * s, true)
		v.draw_line(stem_a, stem_b, Color("d8f3b5"), 1.1 * s, true)
		var offsets := [Vector2(0.0, -3.2 * s), Vector2(-3.3 * s, 0.9 * s), Vector2(3.3 * s, 0.9 * s)]
		for off in offsets:
			v.draw_circle(c + off, 3.4 * s, Color(0.14, 0.35, 0.16, 0.78), true, -1.0, true)
		for off in offsets:
			v.draw_circle(c + off, 2.35 * s, Color("e6f8c8"), true, -1.0, true)
		v.draw_circle(c + Vector2(0.0, -0.3 * s), 1.3 * s, Color("fffef0"), true, -1.0, true)
	else:
		# 金篮（丰收）：对称麦穗 + 中央五芒金星
		for side in [-1.0, 1.0]:
			var base := c + Vector2(side * 4.0 * s, 3.0 * s)
			var tip := c + Vector2(side * 10.0 * s, -2.5 * s)
			v.draw_line(base, tip, Color(0.55, 0.33, 0.06, 0.80), 1.6 * s, true)
			for g in range(3):
				var p := base.lerp(tip, 0.28 + 0.32 * float(g))
				var ang := (-0.55 if side > 0.0 else PI + 0.55)
				var grain := p + Vector2.from_angle(ang) * (2.6 * s)
				v.draw_line(p, grain, Color("fff3c4"), 1.6 * s, true)
		var star := PackedVector2Array()
		var edge := PackedVector2Array()
		for i in range(10):
			var ang := -PI * 0.5 + float(i) * TAU / 10.0
			var r_e := (6.2 if i % 2 == 0 else 2.8) * s
			var r_i := (4.8 if i % 2 == 0 else 2.1) * s
			edge.append(c + Vector2.from_angle(ang) * r_e)
			star.append(c + Vector2.from_angle(ang) * r_i)
		v.draw_colored_polygon(edge, Color(0.58, 0.34, 0.05, 0.82))
		v.draw_colored_polygon(star, Color("fff6cf"))

static func chip_emblem(v: CanvasItem, at: Vector2, color: int, scale: float = 0.72) -> void:
	_draw_cloth_emblem(v, at, color, scale)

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

## 口沿光：颜色状态和丰收时沿篮口打的一圈柔光，同步跟随篮子倾角 lean 与弹性形变 squash。
static func rim_light(v: CanvasItem, at: Vector2, scale: float, tint: Color, strength: float,
		lean: float = 0.0, squash: float = 1.0) -> void:
	if strength <= 0.01:
		return
	# 只沿着篮口画一圈光，不用整块柔光盖住布面（否则红/绿/金会被洗白）。
	var rx := 40.0 * scale
	var ry := 17.0 * scale
	v.draw_set_transform(at, lean, Vector2(2.0 - squash, (ry / rx) * squash))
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

## 金橡果王专属华冠与炽金星环：不新增贴图，全用 CanvasItem + 已有柔光纹理绘制。
static func king_aura(v: CanvasItem, at: Vector2, angle: float, clock: float, alpha: float, reduced: bool) -> void:
	if alpha <= 0.01:
		return
	var pulse := 1.0 if reduced else (0.88 + 0.12 * sin(clock * 6.0))
	var r := SEED_SIZE * 1.95 * pulse
	v.draw_texture_rect(TEX_GLOW, Rect2(at.x - r, at.y - r, r * 2.0, r * 2.0), false,
		Color(1.0, 0.85, 0.30, 0.44 * alpha))
	var spin := 0.0 if reduced else clock * 1.6
	for i in range(6):
		var a := spin + float(i) * TAU / 6.0
		var p0 := at + Vector2.from_angle(a) * 16.0
		var p1 := at + Vector2.from_angle(a) * (23.0 + (0.0 if reduced else 2.5 * sin(clock * 5.0 + float(i))))
		v.draw_line(p0, p1, Color(1.0, 0.93, 0.56, 0.72 * alpha), 1.6, true)
	v.draw_arc(at, 19.0 * pulse, 0.0, TAU, 28, Color(1.0, 0.86, 0.35, 0.55 * alpha), 1.5, true)

static func king_crown(v: CanvasItem, at: Vector2, angle: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	v.draw_set_transform(at, angle, Vector2(1.0, 1.0))
	var crown := PackedVector2Array([
		Vector2(-7.5, -14.5), Vector2(-9.0, -22.5), Vector2(-3.5, -18.0),
		Vector2(0.0, -24.5), Vector2(3.5, -18.0), Vector2(9.0, -22.5), Vector2(7.5, -14.5)
	])
	v.draw_colored_polygon(crown, Color(1.0, 0.84, 0.28, alpha))
	var rim := PackedVector2Array(crown)
	rim.append(crown[0])
	v.draw_polyline(rim, Color(0.58, 0.34, 0.06, 0.85 * alpha), 1.2, true)
	for tip in [Vector2(-9.0, -22.5), Vector2(0.0, -24.5), Vector2(9.0, -22.5)]:
		v.draw_circle(tip, 1.4, Color(1.0, 0.98, 0.84, alpha), true, -1.0, true)
	v.draw_set_transform(Vector2.ZERO)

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
# 绘本相框：V2 木质画框贴图（外缘圆角 + 四角叶绿相角 + 内阴影已烘焙），
# 只有丰收模式的内沿流光每帧变化；不接收鼠标。

const FRAME_W := 7.0
const FRAME_OUTER_R := 16.0
const FRAME_INNER_R := 10.0

static var _inner_edge := PackedVector2Array()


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


static func game_frame(v: CanvasItem, warm: float, clock: float, reduced: bool) -> void:
	var frame_tex := Journal.texture("scene/seed/seed_frame")
	if frame_tex != null:
		v.draw_texture_rect(frame_tex, Rect2(0, 0, 480, 400), false)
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

# ---------------------------------------------------------------- 活态果园：树冠 / 风丝 / 金穗

const CANOPY_NODES := [
	[40.0, 56.0, 1.08], [92.0, 59.0, 1.00], [148.0, 55.0, 0.96],
	[198.0, 53.0, 0.92], [240.0, 56.0, 0.96], [282.0, 53.0, 0.92],
	[332.0, 55.0, 0.96], [388.0, 59.0, 1.00], [440.0, 56.0, 1.08],
]

## 顶部摇曳果树冠层 + 0.35s 抖枝预告：
## 贴合顶部 y=42..76 覆盖出生点，随农时天色和风向柔摆；即将落种处树枝轻颤并亮出对应色光苞。
static func canopy(v: CanvasItem, clock: float, wind_dir: float, wind_str: float,
		stage: int, warm: float, reduced: bool, alerts: Array) -> void:
	# 四个农时的树叶色盘：晨露淡青 → 明午翠绿 → 金风黄绿 → 暮色暖橄榄
	var deep_leaves := [Color("497c46"), Color("437c34"), Color("6c7c2d"), Color("65662a")]
	var bright_leaves := [Color("7db46a"), Color("7fb850"), Color("b2a241"), Color("b68c3d")]
	var si := clampi(stage - 1, 0, 3)
	var deep: Color = deep_leaves[si]
	var bright: Color = bright_leaves[si]
	if warm > 0.01:
		deep = deep.lerp(Color("857322"), warm * 0.55)
		bright = bright.lerp(Color("dfb54d"), warm * 0.60)
	var edge := deep.darkened(0.32)
	var wind_push := (0.0 if reduced else wind_dir * clampf(wind_str / 26.0, 0.0, 1.0))

	# 顶部两根暖褐果枝，左右伸展到画布中段
	var b_tint := Color("6e4e34").lerp(Color("7d592d"), warm * 0.4)
	v.draw_polyline(PackedVector2Array([
		Vector2(8.0, 44.0), Vector2(96.0, 54.0), Vector2(182.0, 50.0), Vector2(236.0, 54.0)
	]), Color(b_tint, 0.72), 3.4, true)
	v.draw_polyline(PackedVector2Array([
		Vector2(472.0, 44.0), Vector2(384.0, 54.0), Vector2(298.0, 50.0), Vector2(244.0, 54.0)
	]), Color(b_tint, 0.72), 3.4, true)

	# 9 簇摇曳树冠叶丛，读取 0.35s 预告计算局部抖枝
	for idx in range(CANOPY_NODES.size()):
		var node: Array = CANOPY_NODES[idx]
		var nx: float = float(node[0])
		var ny: float = float(node[1])
		var ns: float = float(node[2])
		var tremble := 0.0
		for alert in alerts:
			var dist := absf(float(alert.x) - nx)
			if dist < 44.0:
				var p: float = float(alert.p)
				var proximity := 1.0 - dist / 44.0
				tremble += (0.0 if reduced else sin(p * TAU * 3.2 + float(idx)) * (1.0 - p * 0.35) * 3.8 * proximity)
		var sway := 0.0 if reduced else sin(clock * 1.35 + float(idx) * 0.9) * 0.08 + wind_push * 0.16
		var base := Vector2(nx + tremble + (0.0 if reduced else wind_push * 4.5), ny + absf(tremble) * 0.25)
		# 后层柔和叶团阴影
		v.draw_texture_rect(TEX_GLOW, Rect2(base.x - 28.0 * ns, base.y - 16.0 * ns, 56.0 * ns, 32.0 * ns),
			false, Color(deep, 0.28))
		# 三片绘本垂叶
		_vine_leaf(v, base + Vector2(-8.0 * ns, -5.0), 1.92 + sway, 18.0 * ns, 6.2 * ns, Color(deep, 0.92), Color(edge, 0.65))
		_vine_leaf(v, base + Vector2(8.0 * ns, -5.0), 1.22 + sway, 17.0 * ns, 5.8 * ns, Color(deep, 0.90), Color(edge, 0.65))
		_vine_leaf(v, base + Vector2(0.0, -3.0), 1.57 + sway * 1.25, 19.5 * ns, 6.6 * ns, Color(bright, 0.94), Color(edge, 0.62))

	# 0.35s 预告光苞：在即将掉种的准确 X 坐标处亮出对应颜色的花苞/警兆
	for alert in alerts:
		var ax: float = float(alert.x)
		var p: float = clampf(float(alert.p), 0.0, 1.0)
		var kind: int = int(alert.kind)
		var is_king: bool = bool(alert.get("king", false))
		var bud := Vector2(ax, 66.0 + p * 6.0)
		var alpha := sin(p * PI * 0.85) * 0.95
		var glow_tint: Color = seed_color(kind)
		if kind == C.Kind.THORN:
			glow_tint = Color("8c4d7a")
		elif kind == C.Kind.RAINBOW:
			glow_tint = Color("ffe098")
		elif is_king:
			glow_tint = Color("ffcb3a")
		var gr := (17.0 if is_king else 12.5) * (0.65 + 0.55 * p)
		v.draw_texture_rect(TEX_GLOW, Rect2(bud.x - gr, bud.y - gr, gr * 2.0, gr * 2.0), false,
			Color(glow_tint, (0.65 if is_king else 0.48) * alpha))
		if kind == C.Kind.THORN:
			# 荆棘预告：紫红尖菱警兆
			var r := 3.6 + 2.2 * p
			var diamond := PackedVector2Array([
				bud + Vector2(0, -r), bud + Vector2(r * 0.8, 0),
				bud + Vector2(0, r), bud + Vector2(-r * 0.8, 0)
			])
			v.draw_colored_polygon(diamond, Color(0.55, 0.25, 0.44, alpha))
			v.draw_circle(bud, 1.5, Color(0.95, 0.72, 0.85, alpha), true, -1.0, true)
		else:
			var r := (4.8 if is_king else 3.4) * (0.55 + 0.55 * p)
			v.draw_circle(bud, r, Color(glow_tint.lightened(0.18), alpha), true, -1.0, true)
			v.draw_circle(bud + Vector2(-0.8, -0.8), r * 0.45, Color(1.0, 0.99, 0.92, alpha), true, -1.0, true)

## 阶段 3/4 可视化风丝与斜飘花叶：直接映射 a.wind_dir 与阶段风力，一眼看懂风向。
static func wind_streams(v: CanvasItem, clock: float, wind_dir: float, wind_str: float,
		stage: int, reduced: bool) -> void:
	if wind_str <= 0.5:
		return
	var power := clampf(wind_str / 26.0, 0.35, 1.0)
	var dir := 1.0 if wind_dir >= 0.0 else -1.0
	var streak_count := 3 if reduced else 6
	for i in range(streak_count):
		var seed_v := float(i) * 0.371 + 0.13
		var speed := 95.0 + 48.0 * float(i % 3)
		var travel := 0.0 if reduced else clock * speed
		var span := 540.0
		var raw_x := fposmod(seed_v * 480.0 + travel * dir, span) - 30.0
		var y_base := 96.0 + float(i) * 32.0 + sin(seed_v * 11.0) * 8.0
		var seg_len := 56.0 + 28.0 * power
		var pts := PackedVector2Array()
		for k in range(7):
			var kt := float(k) / 6.0
			var px := raw_x + kt * seg_len * dir
			var py := y_base + sin(kt * PI * 1.4 + seed_v * 6.0) * (4.5 + 2.0 * power) + kt * 6.0
			pts.append(Vector2(px, py))
		var edge_fade := clampf((raw_x + 20.0) / 70.0, 0.0, 1.0) * clampf((500.0 - raw_x) / 70.0, 0.0, 1.0)
		var alpha := (0.16 + 0.14 * power) * (0.85 if reduced else edge_fade)
		v.draw_polyline(pts, Color(1.0, 0.98, 0.92, alpha), 1.4 + 0.5 * power, true)
	# 斜飘花叶（低动态模式省略）
	if reduced:
		return
	var leaf_tint := Color("d6b458") if stage >= 4 else Color("b4c76b")
	for i in range(5):
		var sp := float(i) * 0.517 + 0.19
		var lx := fposmod(sp * 460.0 + clock * (72.0 + 26.0 * power) * dir, 510.0) - 15.0
		var ly := fposmod(sp * 240.0 + clock * (24.0 + float(i) * 5.0), 255.0) + 74.0
		var fade := clampf((ly - 74.0) / 30.0, 0.0, 1.0) * clampf((329.0 - ly) / 40.0, 0.0, 1.0)
		var rot := clock * (2.6 + float(i) * 0.4) * dir + sp * TAU
		v.draw_set_transform(Vector2(lx, ly), rot, Vector2(0.82, 0.82))
		v.draw_texture_rect(TEX_PETAL, Rect2(-4.0, -7.0, 8.0, 14.0), false,
			Color(leaf_tint, 0.52 * power * fade))
		v.draw_set_transform(Vector2.ZERO)

## 连击 30+ / 50+ 专属金穗与星冠分层装饰。
static func combo_wheat(v: CanvasItem, at: Vector2, scale: float, alpha: float, tier_index: int) -> void:
	if alpha <= 0.02 or tier_index < 4:
		return
	var s := scale
	var stalk_a := at + Vector2(4.0 * s, 9.0 * s)
	var stalk_b := at + Vector2(-4.0 * s, -10.0 * s)
	v.draw_line(stalk_a, stalk_b, Color(0.72, 0.45, 0.08, 0.85 * alpha), 1.6 * s, true)
	for i in range(4):
		var p := stalk_a.lerp(stalk_b, 0.25 + 0.22 * float(i))
		var left_tip := p + Vector2(-4.5 * s, -2.5 * s)
		var right_tip := p + Vector2(3.5 * s, -3.5 * s)
		v.draw_line(p, left_tip, Color(1.0, 0.86, 0.36, 0.95 * alpha), 2.1 * s, true)
		v.draw_line(p, right_tip, Color(1.0, 0.92, 0.54, 0.95 * alpha), 2.1 * s, true)
	if tier_index >= 5:
		# 50+ 传说档：顶部点亮璀璨四芒星冠
		var star_c := stalk_b + Vector2(-1.0 * s, -3.0 * s)
		var pts := PackedVector2Array()
		for i in range(8):
			var ang := -PI * 0.5 + float(i) * PI * 0.25
			var r := (6.2 if i % 2 == 0 else 2.2) * s
			pts.append(star_c + Vector2.from_angle(ang) * r)
		v.draw_colored_polygon(pts, Color(1.0, 0.95, 0.62, alpha))
		v.draw_circle(star_c, 1.8 * s, Color(1.0, 1.0, 0.95, alpha), true, -1.0, true)
