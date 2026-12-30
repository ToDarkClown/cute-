extends RefCounted
## 森系蜂蜜柚木 + 香槟金镶边（方案 B）统一精致工艺边框库。
##
## 只负责表现层绘制与样式生成，不持有玩法状态、不碰存档或经济逻辑。
## 通过三层立体剖面、有机柚木纹理、香槟金双细镶边、主题定制金属雕花包角、
## 嵌入式深翡翠/暖玻仪表凹槽与反应式镶嵌宝石灯，让各小游戏外围拥有高定手工盒质感。

const OAK_DARK := Color("633e1f")
const OAK_EDGE := Color("82542c")
const TEAK_DEEP := Color("bc8750")
const TEAK_MID := Color("d5a46d")
const TEAK_LIGHT := Color("e9c593")
const TEAK_SHEEN := Color("fff8e5")

const GOLD_DARK := Color("88581f")
const GOLD_MID := Color("d5a251")
const GOLD_LIGHT := Color("f6dda2")
const GOLD_SHINE := Color("fff8df")

const PARCHMENT_TOP := Color("fdf6e6")
const PARCHMENT_BOT := Color("efe0be")
const TIMBER_TRAY_TOP := Color("c99c68")
const TIMBER_TRAY_BOT := Color("b3834f")
const COCKPIT_TOP := Color("463226")
const COCKPIT_BOT := Color("2f2017")
const WALNUT_TOP := Color("533b29")
const WALNUT_BOT := Color("3b281b")
const IVORY_TOP := Color("fffcf2")
const IVORY_BOT := Color("f3e3c5")

const INK := Color("432917")
const INK_SOFT := Color("6f4e32")
const INK_MUTED := Color("8d6e4e")
const NUM_GOLD := Color("ffe594")
const NUM_CARAMEL := Color("8b4f0c")
const LABEL_WARM := Color("ead0a4")
const LABEL_MINT := Color("f0dfc0")
const SAGE_GOOD := Color("4f7d3a")
const DANGER_RED := Color("dc4c35")
const FEVER_GOLD := Color("f7c348")

static var _grain_tex: ImageTexture
static var _style_cache: Dictionary = {}

# ---------------------------------------------------------------- 几何与缓变圆角绘制

static func rounded_points(rect: Rect2, radius: float, segs: int = 7) -> PackedVector2Array:
	var r := clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	if r <= 0.5:
		return PackedVector2Array([
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y),
		])
	var pts := PackedVector2Array()
	var centers := [
		rect.position + Vector2(r, r),
		Vector2(rect.end.x - r, rect.position.y + r),
		rect.end - Vector2(r, r),
		Vector2(rect.position.x + r, rect.end.y - r),
	]
	for k in 4:
		for i in range(segs + 1):
			var a := PI + (float(k) + float(i) / float(segs)) * PI * 0.5
			pts.append(centers[k] + Vector2.from_angle(a) * r)
	return pts

static func closed(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.is_empty():
		return pts
	var out := pts.duplicate()
	out.append(pts[0])
	return out

static func draw_grad_round(c: CanvasItem, rect: Rect2, radius: float, top_col: Color, bot_col: Color, segs: int = 7) -> void:
	if not rect.has_area():
		return
	var pts := rounded_points(rect, radius, segs)
	var colors := PackedColorArray()
	var h := maxf(1.0, rect.size.y)
	for pt in pts:
		var t := clampf((pt.y - rect.position.y) / h, 0.0, 1.0)
		colors.append(top_col.lerp(bot_col, t))
	c.draw_polygon(pts, colors)

static func draw_round_stroke(c: CanvasItem, rect: Rect2, radius: float, col: Color, width: float = 1.2, segs: int = 7) -> void:
	if not rect.has_area() or col.a <= 0.005:
		return
	c.draw_polyline(closed(rounded_points(rect, radius, segs)), col, width, true)

static func grain_texture() -> Texture2D:
	if _grain_tex != null:
		return _grain_tex
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229
	for y in range(96):
		var band := sin(float(y) * 0.31) * 0.5 + sin(float(y) * 0.13 + 1.1) * 0.5
		for x in range(96):
			var wave := sin(float(x) * 0.065 + float(y) * 0.18 + band * 1.4)
			var n := rng.randf()
			if wave > 0.58 and n > 0.35:
				img.set_pixel(x, y, Color(1.0, 0.96, 0.84, (wave - 0.58) * 0.22))
			elif wave < -0.52 and n > 0.3:
				img.set_pixel(x, y, Color(0.46, 0.27, 0.11, (-wave - 0.52) * 0.16))
			elif n > 0.92:
				img.set_pixel(x, y, Color(1.0, 0.97, 0.88, 0.08))
	_grain_tex = ImageTexture.create_from_image(img)
	return _grain_tex

# ---------------------------------------------------------------- 三层工艺蜂蜜柚木外框

## 绘制三层立体剖面蜂蜜柚木外壳 + 有机木纹 + 香槟金双细镶边。
## cutout 非空时会在外壳外围铺木纹但避开中心玩法区（由调用方随后覆盖或先画外壳再画中心）。
static func draw_teak_shell(c: CanvasItem, rect: Rect2, radius: float = 14.0,
		inlay_inset: float = 5.5, draw_grain: bool = true) -> void:
	# 1. 最外层烤橡木护框（稳住轮廓边缘）
	draw_grad_round(c, rect, radius, OAK_EDGE, OAK_DARK, 8)
	# 2. 中层主体蜂蜜柚木（上受光、下沉暖）
	var body := rect.grow(-2.0)
	draw_grad_round(c, body, maxf(2.0, radius - 2.0), TEAK_LIGHT, TEAK_DEEP, 8)
	# 3. 顶部与左侧柔光倒角高光、底沿暖棕承托影
	var bevel := body.grow(-1.0)
	draw_round_stroke(c, bevel, maxf(2.0, radius - 3.0), Color(TEAK_SHEEN, 0.68), 1.3)
	c.draw_line(Vector2(bevel.position.x + radius, bevel.position.y + 0.6),
		Vector2(bevel.end.x - radius, bevel.position.y + 0.6), Color(TEAK_SHEEN, 0.85), 1.5, true)
	c.draw_line(Vector2(bevel.position.x + radius, bevel.end.y - 0.8),
		Vector2(bevel.end.x - radius, bevel.end.y - 0.8), Color(OAK_DARK, 0.36), 1.8, true)
	# 4. 有机柚木细腻横纹（低对比不喧宾夺主）
	if draw_grain:
		c.draw_texture_rect(grain_texture(), body.grow(-3.0), true, Color(1, 1, 1, 0.52))
		var step := 10.0 if rect.size.y > 460.0 else 8.0
		var line_pts := PackedVector2Array()
		var rows := int((body.size.y - 14.0) / step)
		for i in range(1, rows):
			line_pts.clear()
			var y := body.position.y + 6.0 + float(i) * step
			var pad := radius * 0.72 if (y < body.position.y + 18.0 or y > body.end.y - 18.0) else 6.0
			var x0 := body.position.x + pad
			var x1 := body.end.x - pad
			if x1 <= x0 + 12.0:
				continue
			var count := maxi(6, int((x1 - x0) / 14.0))
			for j in range(count + 1):
				var x := lerpf(x0, x1, float(j) / float(count))
				var dy := sin(x * 0.036 + float(i) * 1.35) * 1.25 + sin(x * 0.017 + float(i) * 0.7) * 0.9
				line_pts.append(Vector2(x, y + dy))
			var col := Color(TEAK_SHEEN, 0.20) if i % 3 == 0 else Color(OAK_DARK, 0.095)
			c.draw_polyline(line_pts, col, 1.0, true)
	# 5. 双道香槟金细镶边（凹槽暗线 + 亮香槟金线）
	var inlay := rect.grow(-inlay_inset)
	var ir := maxf(2.0, radius - inlay_inset)
	draw_round_stroke(c, inlay.grow(0.9), ir + 0.9, Color(OAK_DARK, 0.48), 1.3)
	draw_round_stroke(c, inlay, ir, Color(GOLD_LIGHT, 0.92), 1.4)
	draw_round_stroke(c, inlay.grow(-1.2), maxf(1.5, ir - 1.2), Color(GOLD_DARK, 0.50), 0.9)

## 叠加在既有木柜画框外缘的三层蜂蜜柚木香槟金精修镶边（不遮挡中心，仅提升四周边框与层次）。
static func draw_bezel_trim(c: CanvasItem, rect: Rect2, radius: float = 15.0, inlay_inset: float = 4.5) -> void:
	draw_round_stroke(c, rect.grow(-0.8), radius, OAK_DARK, 2.2)
	draw_round_stroke(c, rect.grow(-2.4), maxf(2.0, radius - 1.8), Color(TEAK_SHEEN, 0.64), 1.3)
	var inlay := rect.grow(-inlay_inset)
	var ir := maxf(2.0, radius - inlay_inset)
	draw_round_stroke(c, inlay.grow(0.9), ir + 0.8, Color(OAK_DARK, 0.40), 1.1)
	draw_round_stroke(c, inlay, ir, Color(GOLD_LIGHT, 0.88), 1.35)
	draw_round_stroke(c, inlay.grow(-1.2), maxf(1.5, ir - 1.2), Color(GOLD_DARK, 0.42), 0.85)

# ---------------------------------------------------------------- 内凹舞台槽（包裹中心玩法）

## 中心玩法区的嵌入式舞台槽边框：外木唇边 + 香槟金细圈 + 内凹阴影 + 可选连击金流/危急暖红呼吸。
static func draw_stage_well(c: CanvasItem, field: Rect2, radius: float = 8.0,
		fever: float = 0.0, danger: float = 0.0, clock: float = 0.0, reduced: bool = false) -> void:
	# 外围一圈浅受光木唇 + 烤橡木压边
	draw_round_stroke(c, field.grow(3.2), radius + 3.0, Color(TEAK_SHEEN, 0.48), 1.6)
	draw_round_stroke(c, field.grow(1.8), radius + 1.8, Color(OAK_DARK, 0.72), 1.8)
	# 香槟金内唇细圈
	draw_round_stroke(c, field.grow(0.6), radius + 0.6, Color(GOLD_LIGHT, 0.78), 1.2)
	# 内凹顶边与左侧微阴影（制造真实“嵌下去”的舞台纵深）
	for i in range(3):
		var a := 0.22 - float(i) * 0.065
		var off := 1.0 + float(i) * 1.4
		c.draw_line(Vector2(field.position.x + radius, field.position.y + off),
			Vector2(field.end.x - radius, field.position.y + off), Color(0.10, 0.05, 0.02, a), 1.4, true)
		c.draw_line(Vector2(field.position.x + off, field.position.y + radius),
			Vector2(field.position.x + off, field.end.y - radius), Color(0.10, 0.05, 0.02, a * 0.82), 1.3, true)
	# 反应式危机暖红呼吸（优先于金流，兼容减弱动态）
	if danger > 0.02:
		var pulse := 0.78 if reduced else (0.48 + 0.52 * (0.5 + 0.5 * sin(clock * 6.0)))
		var k := clampf(danger, 0.0, 1.0) * pulse
		draw_round_stroke(c, field.grow(-1.2), maxf(2.0, radius - 1.0), Color(DANGER_RED, 0.78 * k), 2.8)
		draw_round_stroke(c, field.grow(-4.0), maxf(1.5, radius - 3.5), Color(DANGER_RED, 0.26 * k), 4.0)
	elif fever > 0.02:
		var pulse := 0.78 if reduced else (0.62 + 0.38 * (0.5 + 0.5 * sin(clock * 5.0)))
		var k := clampf(fever, 0.0, 1.0) * pulse
		draw_round_stroke(c, field.grow(-0.8), maxf(2.0, radius - 0.8), Color(FEVER_GOLD, 0.86 * k), 2.4)
		draw_round_stroke(c, field.grow(-3.2), maxf(1.5, radius - 3.0), Color(GOLD_SHINE, 0.32 * k), 2.2)

# ---------------------------------------------------------------- 四角定制金属雕花包角

## 四角定制香槟金/古黄铜包角。
## motif: "aviation"（空战铆钉翼）| "baroque"（卡包/弹珠台卷草雕花）| "botanical"（泡泡龙荷叶弧）| "craft"（弹球木工铜扣）
static func draw_corners(c: CanvasItem, rect: Rect2, motif: String = "craft",
		span: float = 24.0, inset: float = 2.0, glow: float = 0.0) -> void:
	var corners := [
		[rect.position + Vector2(inset, inset), Vector2(1.0, 1.0)],
		[Vector2(rect.end.x - inset, rect.position.y + inset), Vector2(-1.0, 1.0)],
		[rect.end - Vector2(inset, inset), Vector2(-1.0, -1.0)],
		[Vector2(rect.position.x + inset, rect.end.y - inset), Vector2(1.0, -1.0)],
	]
	for item in corners:
		_draw_one_corner(c, item[0], item[1], motif, span, glow)

static func _xform_pts(origin: Vector2, dir: Vector2, local_pts: Array, scale_s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in local_pts:
		var v: Vector2 = p
		out.append(origin + Vector2(v.x * dir.x, v.y * dir.y) * scale_s)
	return out

static func _draw_one_corner(c: CanvasItem, origin: Vector2, dir: Vector2, motif: String, span: float, glow: float) -> void:
	var s := span / 24.0
	var shadow_off := Vector2(1.2, 1.8)
	var plate_local: Array
	var inner_local: Array
	match motif:
		"aviation":
			plate_local = [
				Vector2(0, 22), Vector2(0, 5.5), Vector2(1.6, 1.6), Vector2(5.5, 0),
				Vector2(22, 0), Vector2(19.5, 5.4), Vector2(7.6, 5.4), Vector2(5.4, 7.6), Vector2(5.4, 19.5)
			]
			inner_local = [Vector2(2.4, 17.5), Vector2(2.4, 4.8), Vector2(4.8, 2.4), Vector2(17.5, 2.4)]
		"baroque":
			plate_local = [
				Vector2(0, 24), Vector2(0, 8), Vector2(2, 2.2), Vector2(8, 0), Vector2(24, 0),
				Vector2(19.5, 4.5), Vector2(13, 5.2), Vector2(9.2, 7.2), Vector2(7.2, 9.2),
				Vector2(5.2, 13), Vector2(4.5, 19.5)
			]
			inner_local = [Vector2(3.2, 17.5), Vector2(4.0, 9.5), Vector2(6.5, 6.5), Vector2(9.5, 4.0), Vector2(17.5, 3.2)]
		"botanical":
			plate_local = [
				Vector2(0, 21), Vector2(0, 7.5), Vector2(2.2, 2.2), Vector2(7.5, 0), Vector2(21, 0),
				Vector2(17.5, 4.8), Vector2(10.5, 5.2), Vector2(6.5, 6.5), Vector2(5.2, 10.5), Vector2(4.8, 17.5)
			]
			inner_local = [Vector2(3.2, 15.2), Vector2(3.8, 7.6), Vector2(7.6, 3.8), Vector2(15.2, 3.2)]
		_:
			plate_local = [
				Vector2(0, 21), Vector2(0, 6.5), Vector2(1.8, 1.8), Vector2(6.5, 0), Vector2(21, 0),
				Vector2(18.5, 5.4), Vector2(7.2, 5.4), Vector2(5.4, 7.2), Vector2(5.4, 18.5)
			]
			inner_local = [Vector2(2.8, 16.0), Vector2(2.8, 4.8), Vector2(4.8, 2.8), Vector2(16.0, 2.8)]

	var pts := _xform_pts(origin, dir, plate_local, s)
	var shadow_pts := PackedVector2Array()
	for p in pts:
		shadow_pts.append(p + shadow_off)
	c.draw_colored_polygon(shadow_pts, Color(0.18, 0.09, 0.03, 0.36))

	# 主体金属渐层（随角落方向带受光面）
	var cols := PackedColorArray()
	var hi := GOLD_LIGHT.lerp(GOLD_SHINE, clampf(glow * 0.55, 0.0, 0.55))
	var lo := GOLD_MID.darkened(0.10)
	for p in pts:
		var d := clampf((p - origin).length() / maxf(1.0, span * 1.15), 0.0, 1.0)
		cols.append(hi.lerp(lo, d))
	c.draw_polygon(pts, cols)
	c.draw_polyline(closed(pts), GOLD_DARK, 1.05, true)

	# 亮香槟金内高光棱线
	var ridge := _xform_pts(origin, dir, inner_local, s)
	c.draw_polyline(ridge, Color(GOLD_SHINE, 0.88), 1.25, true)

	# 主题铆钉与点缀细节
	var main_rivet := origin + Vector2(5.2 * dir.x, 5.2 * dir.y) * s
	draw_rivet(c, main_rivet, 2.2 * s, glow)
	if motif == "aviation":
		draw_rivet(c, origin + Vector2(14.5 * dir.x, 2.9 * dir.y) * s, 1.35 * s, glow)
		draw_rivet(c, origin + Vector2(2.9 * dir.x, 14.5 * dir.y) * s, 1.35 * s, glow)
	elif motif == "baroque":
		var bud := origin + Vector2(9.2 * dir.x, 9.2 * dir.y) * s
		c.draw_circle(bud, 1.8 * s, GOLD_DARK, true, -1, true)
		c.draw_circle(bud, 1.2 * s, GOLD_SHINE, true, -1, true)
	elif motif == "botanical":
		var leaf_p := origin + Vector2(9.6 * dir.x, 9.6 * dir.y) * s
		c.draw_circle(leaf_p, 2.1 * s, Color("486e3b"), true, -1, true)
		c.draw_circle(leaf_p - Vector2(0.4, 0.4), 1.15 * s, Color("a8d884"), true, -1, true)
	else:
		draw_rivet(c, origin + Vector2(13.8 * dir.x, 3.0 * dir.y) * s, 1.25 * s, glow)
		draw_rivet(c, origin + Vector2(3.0 * dir.x, 13.8 * dir.y) * s, 1.25 * s, glow)

static func draw_rivet(c: CanvasItem, at: Vector2, radius: float = 2.2, glow: float = 0.0) -> void:
	c.draw_circle(at + Vector2(0.4, 0.7), radius + 0.3, Color(0.18, 0.09, 0.03, 0.42), true, -1, true)
	c.draw_circle(at, radius, GOLD_DARK, true, -1, true)
	c.draw_circle(at - Vector2(0.15, 0.2), radius * 0.78, GOLD_MID.lerp(GOLD_SHINE, clampf(glow * 0.4, 0.0, 0.4)), true, -1, true)
	c.draw_circle(at - Vector2(radius * 0.28, radius * 0.32), maxf(0.55, radius * 0.34), GOLD_SHINE, true, -1, true)

# ---------------------------------------------------------------- 嵌入式凹槽仪表窗

## 嵌入式凹槽仪表窗：不再使用冷墨绿，按每款游戏原生色系匹配凹槽材质。
## variant: "parchment"（奶羊皮纸，弹珠/弹球）| "timber_tray"（深柚木凹槽，弹球道具槽）| "cockpit"（暖航空深胡桃，空战）| "walnut"（暖可可胡桃木，卡包）
static func draw_enamel_well(c: CanvasItem, rect: Rect2, radius: float = 9.0,
		variant: String = "parchment", highlight: float = 0.0) -> void:
	if not rect.has_area():
		return
	var top_col := PARCHMENT_TOP
	var bot_col := PARCHMENT_BOT
	var dark_glass := false
	match variant:
		"cockpit":
			top_col = COCKPIT_TOP
			bot_col = COCKPIT_BOT
			dark_glass = true
		"walnut":
			top_col = WALNUT_TOP
			bot_col = WALNUT_BOT
			dark_glass = true
		"timber_tray":
			top_col = TIMBER_TRAY_TOP
			bot_col = TIMBER_TRAY_BOT
		_:
			top_col = PARCHMENT_TOP
			bot_col = PARCHMENT_BOT
	# 槽口外缘受光（表现木板铣槽后的下唇高光）
	draw_round_stroke(c, rect.grow(1.1), radius + 1.0, Color(TEAK_SHEEN, 0.56), 1.25)
	draw_grad_round(c, rect, radius, top_col, bot_col, 7)
	# 顶部微妙内凹阴影（让仪表板像真正嵌进木框里，而不是浮在表面的纸片）
	var top_shadow_a := 0.38 if dark_glass else (0.24 if variant == "timber_tray" else 0.14)
	c.draw_line(Vector2(rect.position.x + radius, rect.position.y + 1.4),
		Vector2(rect.end.x - radius, rect.position.y + 1.4), Color(0.24, 0.13, 0.04, top_shadow_a), 1.7, true)
	c.draw_line(Vector2(rect.position.x + radius, rect.position.y + 3.0),
		Vector2(rect.end.x - radius, rect.position.y + 3.0), Color(0.24, 0.13, 0.04, top_shadow_a * 0.45), 1.2, true)
	if dark_glass:
		var gx0 := rect.position.x + minf(16.0, rect.size.x * 0.16)
		var gx1 := minf(rect.end.x - 10.0, gx0 + minf(48.0, rect.size.x * 0.38))
		if gx1 > gx0 + 8.0 and rect.size.y >= 18.0:
			var sheen := PackedVector2Array([
				Vector2(gx0, rect.position.y + 2.0),
				Vector2(gx1, rect.position.y + 2.0),
				Vector2(maxf(rect.position.x + 4.0, gx1 - rect.size.y * 0.45), rect.end.y - 2.0),
				Vector2(maxf(rect.position.x + 4.0, gx0 - rect.size.y * 0.45), rect.end.y - 2.0),
			])
			c.draw_colored_polygon(sheen, Color(1.0, 0.96, 0.85, 0.055 + 0.03 * clampf(highlight, 0.0, 1.0)))
	else:
		# 浅色手账纸/木槽底部一道柔和内亮边
		c.draw_line(Vector2(rect.position.x + radius, rect.end.y - 1.5),
			Vector2(rect.end.x - radius, rect.end.y - 1.5), Color(1.0, 0.99, 0.94, 0.55 if variant == "parchment" else 0.28), 1.1, true)
	var rim := GOLD_MID.lerp(GOLD_SHINE, clampf(0.24 + highlight * 0.55, 0.0, 0.92)) if dark_glass else Color("b48449").lerp(GOLD_LIGHT, clampf(highlight * 0.5, 0.0, 0.5))
	draw_round_stroke(c, rect, radius, rim, 1.4)
	draw_round_stroke(c, rect.grow(-1.2), maxf(1.5, radius - 1.2), Color(GOLD_DARK, 0.45 if dark_glass else 0.25), 0.85)

## 嵌入式暖奶油象牙铭牌槽（用于标题章与温和辅助槽）。
static func draw_ivory_well(c: CanvasItem, rect: Rect2, radius: float = 9.0, accent_rim: Color = GOLD_MID) -> void:
	if not rect.has_area():
		return
	draw_grad_round(c, rect.grow(0.8), radius + 0.8, Color(OAK_DARK, 0.30), Color(TEAK_SHEEN, 0.50), 6)
	draw_grad_round(c, rect, radius, IVORY_TOP, IVORY_BOT, 7)
	draw_round_stroke(c, rect, radius, accent_rim, 1.35)
	c.draw_line(Vector2(rect.position.x + radius, rect.position.y + 1.2),
		Vector2(rect.end.x - radius, rect.position.y + 1.2), Color(1, 1, 1, 0.85), 1.1, true)

## 嵌入式分段金色进度条（dark_bg=false 时使用暖木浅槽，适应奶油羊皮纸仪表）。
static func draw_gold_bar(c: CanvasItem, rect: Rect2, ratio: float, full_glow: bool = false, dark_bg: bool = true) -> void:
	if not rect.has_area():
		return
	var r := rect.size.y * 0.5
	var bg_top := Color(0.14, 0.09, 0.05, 0.72) if dark_bg else Color(0.55, 0.38, 0.20, 0.24)
	var bg_bot := Color(0.20, 0.13, 0.08, 0.65) if dark_bg else Color(0.55, 0.38, 0.20, 0.16)
	draw_grad_round(c, rect, r, bg_top, bg_bot, 4)
	draw_round_stroke(c, rect, r, Color(GOLD_DARK, 0.55 if dark_bg else 0.38), 0.85, 4)
	var fill_w := rect.size.x * clampf(ratio, 0.0, 1.0)
	if fill_w >= 3.0:
		var fr := Rect2(rect.position, Vector2(fill_w, rect.size.y))
		var top_c := GOLD_SHINE if full_glow else Color("ffdf7e")
		var bot_c := Color("e59620") if full_glow else Color("d99a32")
		draw_grad_round(c, fr, minf(r, fill_w * 0.5), top_c, bot_c, 4)

## 实体按钮内嵌键帽徽章（如 [A] [D] [Space]），复现 Demo 物理键帽触感。
static func draw_keycap(c: CanvasItem, font: Font, center: Vector2, text: String,
		px: int = 9, light_on_dark: bool = false) -> float:
	if font == null or text.is_empty():
		return 0.0
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var w := maxf(16.0, tw + 8.0)
	var h := float(px) + 6.0
	var rect := Rect2(center.x - w * 0.5, center.y - h * 0.5, w, h)
	var bg := Color(1.0, 0.96, 0.86, 0.22) if light_on_dark else Color(0.25, 0.15, 0.07, 0.13)
	var edge := Color(1.0, 0.94, 0.78, 0.48) if light_on_dark else Color(0.32, 0.19, 0.09, 0.34)
	var ink := Color("fffdf2") if light_on_dark else Color("4a2d14")
	draw_grad_round(c, rect, 4.0, bg, bg.darkened(0.08), 4)
	draw_round_stroke(c, rect, 4.0, edge, 0.95, 4)
	var baseline := rect.get_center().y + (font.get_ascent(px) - font.get_descent(px)) * 0.48
	c.draw_string(font, Vector2(rect.get_center().x - tw * 0.5, baseline).round(),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	return w

## 左上角小游戏工艺徽章圆/方金托。
static func draw_medallion(c: CanvasItem, rect: Rect2, radius: float = 7.0) -> void:
	draw_grad_round(c, rect.grow(0.8), radius + 0.8, Color(OAK_DARK, 0.38), Color(OAK_DARK, 0.18), 6)
	draw_grad_round(c, rect, radius, GOLD_SHINE, GOLD_MID.darkened(0.14), 6)
	draw_round_stroke(c, rect, radius, GOLD_DARK, 1.15, 6)
	draw_round_stroke(c, rect.grow(-1.3), maxf(1.5, radius - 1.3), Color(1.0, 0.99, 0.92, 0.72), 0.9, 6)

## 将小游戏顶栏右上工具条重排为统一精致象牙铜钮（与 Demo 顶栏系统键对齐）。
static func dress_compact_toolbar(row: HBoxContainer, right_x: float, top_y: float,
		chip_size: Vector2 = Vector2(24, 24), gap: float = 3.0, family: String = "ivory") -> void:
	if row == null:
		return
	var count := 0
	for child in row.get_children():
		if not child is Button:
			continue
		var btn := child as Button
		count += 1
		btn.custom_minimum_size = chip_size
		btn.size = chip_size
		btn.set_meta("icon_ink", INK)
		dress_button(btn, family, 7)
	row.add_theme_constant_override("separation", int(round(gap)))
	if count > 0:
		var total_w := chip_size.x * float(count) + gap * float(count - 1)
		row.position = Vector2(right_x - total_w, top_y)
		row.size = Vector2(total_w, chip_size.y)

## 创建点击 ? 展开的“手账便签”操作说明浮层（彻底替代机台常驻文字墙）。
static func make_help_popover(parent: Control, font: Font, title: String, body: String,
		right_x: float, top_y: float, width: float = 224.0) -> Control:
	var pop := Control.new()
	pop.name = "CraftHelpPopover"
	pop.z_index = 42
	pop.mouse_filter = Control.MOUSE_FILTER_STOP
	pop.visible = false
	pop.position = Vector2(right_x - width, top_y)
	pop.size = Vector2(width, 94.0)
	parent.add_child(pop)
	var bg := Control.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pop.add_child(bg)
	bg.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, bg.size)
		draw_grad_round(bg, Rect2(r.position + Vector2(0, 3), r.size), 11.0, Color(0.18, 0.10, 0.03, 0.28), Color(0.18, 0.10, 0.03, 0.28), 6)
		draw_ivory_well(bg, r, 10.0, GOLD_MID)
		draw_round_stroke(bg, r.grow(-2.5), 8.0, Color(GOLD_LIGHT, 0.65), 0.9))
	var head := Label.new()
	head.text = title
	head.position = Vector2(12, 8)
	head.size = Vector2(width - 42, 20)
	head.add_theme_font_override("font", font)
	head.add_theme_font_size_override("font_size", 12)
	head.add_theme_color_override("font_color", INK)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop.add_child(head)
	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close.position = Vector2(width - 28, 6)
	close.size = Vector2(20, 20)
	close.add_theme_font_override("font", font)
	close.add_theme_font_size_override("font_size", 12)
	dress_button(close, "ivory", 6)
	close.pressed.connect(func(): pop.visible = false)
	pop.add_child(close)
	var copy := Label.new()
	copy.text = body
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.position = Vector2(12, 30)
	copy.size = Vector2(width - 24, 58)
	copy.add_theme_font_override("font", font)
	copy.add_theme_font_size_override("font_size", 11)
	copy.add_theme_color_override("font_color", INK_SOFT)
	copy.add_theme_constant_override("line_spacing", 2)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop.add_child(copy)
	return pop

# ---------------------------------------------------------------- 侧框镶嵌宝石指示灯

## 在左右边框立梃上绘制竖排微型黄铜宝石灯（连击/进度依次亮金；危急转红）。
static func draw_side_jewels(c: CanvasItem, center_x: float, top_y: float, bottom_y: float,
		count: int, lit: int, danger: bool = false, radius: float = 3.1,
		clock: float = 0.0, reduced: bool = false) -> void:
	if count <= 0:
		return
	var pulse := 1.0 if reduced else (0.72 + 0.28 * sin(clock * 6.5))
	for i in range(count):
		var t := 0.5 if count == 1 else float(i) / float(count - 1)
		var y := lerpf(bottom_y, top_y, t)
		var at := Vector2(center_x, y)
		# 黄铜嵌座
		c.draw_circle(at + Vector2(0.4, 0.7), radius + 1.3, Color(0.20, 0.10, 0.03, 0.34), true, -1, true)
		c.draw_circle(at, radius + 1.15, GOLD_DARK, true, -1, true)
		c.draw_circle(at - Vector2(0.2, 0.25), radius + 0.55, GOLD_LIGHT, true, -1, true)
		if danger:
			c.draw_circle(at, radius * 2.2, Color(DANGER_RED, 0.24 * pulse), true, -1, true)
			c.draw_circle(at, radius * 0.85, Color("f0563c"), true, -1, true)
			c.draw_circle(at - Vector2(radius * 0.28, radius * 0.28), radius * 0.35, Color("ffdfd6"), true, -1, true)
		elif i < lit:
			c.draw_circle(at, radius * 2.35, Color(FEVER_GOLD, 0.28 * pulse), true, -1, true)
			c.draw_circle(at, radius * 0.88, Color("ffca4a"), true, -1, true)
			c.draw_circle(at - Vector2(radius * 0.28, radius * 0.28), radius * 0.36, Color("fffbe2"), true, -1, true)
		else:
			c.draw_circle(at, radius * 0.82, Color("3c2b1e"), true, -1, true)
			c.draw_circle(at - Vector2(radius * 0.25, radius * 0.25), radius * 0.26, Color("8a6a4d", 0.55), true, -1, true)

# ---------------------------------------------------------------- 实体 3D 按钮样式生成器

## 为 Button 施加方案 B 统一实体按压质感：family 可选 "ivory" | "brass" | "amber" | "leaf" | "emerald_chip"。
static func dress_button(b: Button, family: String = "ivory", radius: int = 8) -> void:
	var ink := INK
	if family == "leaf":
		ink = Color("fffef6")
	elif family == "emerald_chip":
		ink = GOLD_LIGHT
	elif family == "amber":
		ink = Color("422507")
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, button_box(family, st, radius))
	b.add_theme_stylebox_override("hover_pressed", button_box(family, "pressed", radius))
	for slot in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(slot, ink)
	b.add_theme_color_override("font_disabled_color", Color("9a8670") if family != "emerald_chip" else Color("8aa08e"))

static func button_box(family: String, state: String, radius: int = 8) -> StyleBoxFlat:
	var key := "%s_%s_%d" % [family, state, radius]
	if _style_cache.has(key):
		return _style_cache[key]
	var box := StyleBoxFlat.new()
	var pressed := state == "pressed"
	var fill := IVORY_TOP
	var border := GOLD_MID
	var bottom_lip := OAK_EDGE
	match family:
		"brass":
			fill = Color("ecc47a")
			border = GOLD_DARK
			bottom_lip = Color("6e4518")
		"amber":
			fill = Color("f7c454")
			border = Color("965812")
			bottom_lip = Color("7a440a")
		"leaf":
			fill = Color("7da952")
			border = Color("436626")
			bottom_lip = Color("35541d")
		"emerald_chip":
			fill = Color("463226")
			border = GOLD_MID
			bottom_lip = Color("261910")
		_:
			fill = Color("fdf3dc")
			border = Color("a97f4c")
			bottom_lip = Color("7e5932")
	if state == "hover":
		fill = fill.lightened(0.08)
		border = border.lightened(0.10)
	elif pressed:
		fill = fill.darkened(0.08)
	elif state == "disabled":
		fill = Color("dfd3bc") if family != "emerald_chip" else Color("2b3730")
		border = Color("b29f84") if family != "emerald_chip" else Color("5c6e60")
		bottom_lip = Color("9b8a72") if family != "emerald_chip" else Color("1d2621")
	box.bg_color = fill
	box.border_color = border
	box.set_corner_radius_all(radius)
	box.corner_detail = 10
	box.anti_aliasing = true
	box.border_width_left = 1
	box.border_width_right = 1
	box.border_width_top = 2 if pressed else 1
	box.border_width_bottom = 1 if pressed else 3
	if not pressed:
		box.shadow_color = Color(bottom_lip, 0.32)
		box.shadow_size = 2
		box.shadow_offset = Vector2(0, 1)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 2 if pressed else 1
	box.content_margin_bottom = 1 if pressed else 2
	_style_cache[key] = box
	return box
