extends Control
## 接种子「丰收果园」的静态田园背景。只在阶段切换时重绘一次，
## 之后由 s5_seed_view 把它渲染成一张纹理逐帧复用，避免几百次绘制调用压在每帧上。
##
## 局部坐标左上角为 (0,0)，尺寸与场地一致（456x284）。

const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const FIELD := Rect2(0, 0, 456, 284)
const HORIZON := 96.0

var stage := 1

func setup(stage_index: int) -> void:
	var next := clampi(stage_index, 1, C.STAGE_COUNT)
	if next == stage:
		return
	stage = next
	queue_redraw()

func _draw() -> void:
	_draw_sky()
	_draw_hills()
	_draw_orchard()
	_draw_grass()
	_draw_fence()
	_draw_flowers()
	_draw_fence_contact()

# ---------------------------------------------------------------- sky

func _draw_sky() -> void:
	var top := Color("fff8e6")
	var mid := Color("f6f4da")
	var low := Color("e8f0d2")
	if stage >= 3:
		top = Color("fff4d8")
		mid = Color("f7eecc")
		low = Color("e6edca")
	for i in range(18):
		var t := float(i) / 17.0
		var tint := top.lerp(mid, minf(1.0, t * 2.2)) if t < 0.45 else mid.lerp(low, (t - 0.45) * 1.8)
		draw_rect(Rect2(0.0, t * HORIZON, FIELD.size.x, 7.0), tint)
	# 云：三团低透明度的软块，只在上半天空
	for i in range(3):
		var cx := 48.0 + float(i) * 148.0 + _hash(i * 19) * 26.0
		var cy := 23.0 + _hash(i * 23) * 14.0
		for k in range(4):
			draw_circle(Vector2(cx + float(k) * 13.0 - 20.0, cy + float(k % 2) * 3.0),
				12.0 - float(k % 2) * 2.0, Color(1, 0.99, 0.94, 0.42), true, -1.0, true)
	# 太阳与光晕
	var sun := Vector2(380, 35)
	# 光晕：由内到外逐层变淡
	for i in range(9):
		draw_circle(sun, 18.0 + float(i) * 6.0,
			Color(1.0, 0.94, 0.72, 0.045 - float(i) * 0.0045), true, -1.0, true)
	# 太阳本体：从外到内逐层变亮（单调递增，才不会出现一圈环）
	var ramp := [Color("ffe7b6"), Color("ffedc6"), Color("fff3d6"), Color("fff9e8"), Color("fffdf6")]
	var radii := [17.0, 14.0, 11.0, 8.0, 5.0]
	for i in range(5):
		draw_circle(sun, float(radii[i]), ramp[i], true, -1.0, true)

# ---------------------------------------------------------------- hills

func _draw_hills() -> void:
	var far := Color("d3ddb6") if stage < 3 else Color("d5dfb9")
	var near := Color("c0d29f") if stage < 3 else Color("c6d6a3")
	draw_colored_polygon(_hill(69.0, 22.0, 0.0), far)
	draw_polyline(_hill_ridge(69.0, 22.0, 0.0), Color(0.72, 0.79, 0.60, 0.55), 1.6, true)
	draw_colored_polygon(_hill(91.0, 16.0, 2.1), near)
	# 远处树篱：一整条起伏的矮树带，压住地平线
	var hedge := PackedVector2Array()
	hedge.append(Vector2(0.0, 113.0))
	var top := _hedge_top()
	hedge.append_array(top)
	hedge.append(Vector2(FIELD.size.x, 113.0))
	draw_colored_polygon(hedge, Color(0.66, 0.75, 0.55))
	draw_polyline(top, Color(0.56, 0.66, 0.46, 0.7), 1.4, true)

func _hill(base_y: float, amplitude: float, phase: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	result.append(Vector2(0.0, base_y + amplitude * 1.2))
	result.append_array(_hill_ridge(base_y, amplitude, phase))
	result.append(Vector2(FIELD.size.x, base_y + amplitude * 1.2))
	result.append(Vector2(FIELD.size.x, FIELD.size.y))
	result.append(Vector2(0.0, FIELD.size.y))
	return result

func _hill_ridge(base_y: float, amplitude: float, phase: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var points := 26
	for i in range(points + 1):
		var t := float(i) / float(points)
		var x := t * FIELD.size.x
		var wave := sin(t * PI * 1.5 + phase) * amplitude * 0.62 \
			+ sin(t * PI * 3.4 + phase * 1.7) * amplitude * 0.26 \
			+ sin(t * PI * 6.1 + phase * 0.6) * amplitude * 0.12
		var edge := minf(1.0, minf(t, 1.0 - t) * 6.0)
		result.append(Vector2(x, base_y - wave * (0.4 + 0.6 * edge)))
	return result

func _hedge_top() -> PackedVector2Array:
	var result := PackedVector2Array()
	var points := 30
	for i in range(points + 1):
		var t := float(i) / float(points)
		var x := t * FIELD.size.x
		var y := 95.0 - sin(t * 14.0) * 3.4 - sin(t * 31.0 + 1.2) * 1.8
		result.append(Vector2(x, y))
	return result

# ---------------------------------------------------------------- orchard

func _draw_orchard() -> void:
	var back := [30.0, 108.0, 190.0, 276.0, 358.0, 442.0]
	for i in range(back.size()):
		_tree(Vector2(float(back[i]) + (_hash(i * 13) - 0.5) * 18.0, 123.0 + _hash(i * 3) * 6.0),
			0.72 + _hash(i * 17) * 0.22, i + 40, true)
	var front := [6.0, 118.0, 226.0, 336.0, 452.0]
	for i in range(front.size()):
		_tree(Vector2(float(front[i]) + (_hash(i * 23) - 0.5) * 24.0, 145.0 + _hash(i * 29) * 8.0),
			1.05 + _hash(i * 31) * 0.52, i + 7, false)
	for i in range(5):
		var bx := 52.0 + float(i) * 96.0 + _hash(i * 41) * 20.0
		_bush(Vector2(bx, 153.0), 0.9 + _hash(i * 43) * 0.4, i)

func _tree(at: Vector2, size: float, variant: int, far: bool) -> void:
	var trunk := Color("a9774e") if not far else Color("b98d68")
	var trunk_dark := Color("7d5334") if not far else Color("9a7353")
	var leaf := Color("8fb066") if not far else Color("a8c184")
	var leaf_light := Color("adcb80") if not far else Color("c0d594")
	var leaf_dark := Color("6f8f4f") if not far else Color("8fac6e")
	var outline := Color("5f7a44") if not far else Color("78935c")
	if stage >= 3 and not far:
		leaf = Color("89a95f")
		leaf_light = Color("a6c279")
	if not far and variant % 4 == 1:
		leaf = leaf.lerp(Color("9cb461"), 0.55)
		leaf_light = leaf_light.lerp(Color("b8cd82"), 0.5)
	elif not far and variant % 4 == 3:
		leaf = leaf.lerp(Color("7fa35a"), 0.45)
	var bend := (_hash(variant * 7) - 0.5) * 8.0 * size
	var height := 34.0 * size
	if not far:
		draw_set_transform(Vector2(at.x + bend * 0.4, at.y - 2.0), 0.0, Vector2(1.0, 0.26))
		draw_circle(Vector2.ZERO, 22.0 * size, Color(0.34, 0.42, 0.22, 0.16), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(PackedVector2Array([
		Vector2(at.x - 5.0 * size, at.y), Vector2(at.x + 5.0 * size, at.y),
		Vector2(at.x + 2.6 * size + bend, at.y - height), Vector2(at.x - 2.6 * size + bend, at.y - height)]),
		outline)
	draw_colored_polygon(PackedVector2Array([
		Vector2(at.x - 3.6 * size, at.y), Vector2(at.x + 1.6 * size, at.y),
		Vector2(at.x + 0.8 * size + bend, at.y - height), Vector2(at.x - 1.9 * size + bend, at.y - height)]),
		trunk)
	draw_line(Vector2(at.x - 1.6 * size, at.y), Vector2(at.x - 0.6 * size + bend, at.y - height),
		trunk_dark, 1.3 * size, true)
	var branch_y := at.y - height * 0.80
	draw_line(Vector2(at.x + bend * 0.5, branch_y), Vector2(at.x + 11.0 * size, branch_y - 9.0 * size),
		outline, 3.4 * size, true)
	draw_line(Vector2(at.x + bend * 0.5, branch_y), Vector2(at.x + 11.0 * size, branch_y - 9.0 * size),
		trunk, 2.2 * size, true)
	var center := Vector2(at.x + bend * 0.8, at.y - height - 7.0 * size)
	var radius := 23.0 * size
	var crown := _canopy(center, radius, variant)
	draw_colored_polygon(_offset_poly(crown, 2.2), outline)
	draw_colored_polygon(crown, leaf)
	draw_colored_polygon(_canopy(center + Vector2(-0.26, -0.30) * radius, radius * 0.44, variant + 3), leaf_light)
	draw_colored_polygon(_canopy(center + Vector2(0.04, -0.48) * radius, radius * 0.24, variant + 5), leaf_light)
	# 顶部受光边：沿树冠上缘一条细高光，比整块亮斑更像"有光"
	var rim := PackedVector2Array()
	for i in range(11):
		var a0 := PI * 1.16 + float(i) * 0.075
		rim.append(center + Vector2(cos(a0) * 1.06, sin(a0) * 0.82) * radius * 0.98)
	draw_polyline(rim, Color(leaf_light.lightened(0.18), 0.55), 2.2, true)
	for i in range(2):
		var a0 := 0.34 + float(i) * 0.42
		draw_arc(center, radius * (0.74 - float(i) * 0.10), a0, a0 + 0.44, 10,
			Color(leaf_dark, 0.42), 4.4 - float(i) * 1.2, true)
	for i in range(4):
		var a1 := 3.3 + float(i) * 0.52 + _hash(variant * 3 + i) * 0.3
		draw_arc(center, radius * (0.90 + float(i % 2) * 0.03), a1, a1 + 0.34, 6,
			Color(leaf_dark, 0.34), 1.4, true)
	if not far and variant % 3 == 0:
		for i in range(2):
			var fx := center.x + (_hash(variant * 5 + i) - 0.5) * radius * 1.0
			var fy := center.y + (_hash(variant * 3 + i) - 0.5) * radius * 0.6 + radius * 0.18
			draw_circle(Vector2(fx, fy), 1.9 * size, Color("dd7358"), true, -1.0, true)
			draw_circle(Vector2(fx - 0.5, fy - 0.7), 0.7 * size, Color(1, 0.92, 0.86, 0.7), true, -1.0, true)

func _canopy(center: Vector2, radius: float, variant: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var count := 26
	for i in range(count):
		var a := TAU * float(i) / float(count)
		var wob := 1.0 + 0.11 * sin(a * 3.0 + float(variant) * 1.7) \
			+ 0.06 * sin(a * 5.0 + float(variant) * 2.9) \
			+ 0.035 * sin(a * 8.0 + float(variant) * 0.7)
		points.append(center + Vector2(cos(a) * 1.06, sin(a) * 0.82) * radius * wob)
	return points

func _bush(at: Vector2, size: float, variant: int) -> void:
	var leaf := Color("7f9f58")
	var light := Color("96b46c")
	var outline := Color("5a7442")
	var crown := _canopy(at + Vector2(0, -6.0 * size), 13.0 * size, variant + 21)
	draw_colored_polygon(_offset_poly(crown, 2.0), outline)
	draw_colored_polygon(crown, leaf)
	draw_colored_polygon(_canopy(at + Vector2(-4.0, -10.0) * size, 6.0 * size, variant + 4), light)

# ---------------------------------------------------------------- fence

func _draw_fence() -> void:
	var wood := Color("bf8d5f") if stage < 3 else Color("b8865a")
	var light := Color("d6a878") if stage < 3 else Color("cfa272")
	var dark := Color("8d6238")
	draw_rect(Rect2(0.0, 169.0, FIELD.size.x, 12.0), Color(0.45, 0.52, 0.30, 0.12))
	var x := 18.0
	var index := 0
	while x < FIELD.size.x + 14.0:
		var height := 24.0 + _hash(index * 17) * 7.0
		var top := 181.0 - height
		draw_rect(Rect2(x - 3.8 + 1.4, top + 1.6, 7.6, height + 8.0), Color(0.36, 0.28, 0.18, 0.16))
		draw_rect(Rect2(x - 3.8, top, 7.6, height + 8.0), dark)
		draw_rect(Rect2(x - 3.0, top + 1.0, 6.0, height + 6.0), wood)
		draw_rect(Rect2(x - 2.2, top + 2.0, 2.2, height), light)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 3.0, top + 0.4), Vector2(x + 3.0, top + 0.4), Vector2(x, top - 4.0)]), wood)
		draw_line(Vector2(x + 0.6, top + 6.0), Vector2(x + 0.6, top + height + 2.0),
			Color(0.42, 0.30, 0.18, 0.22), 1.0, true)
		x += 31.0 + _hash(index * 5) * 11.0
		index += 1
	for row in range(2):
		var y := 159.0 + float(row) * 10.0
		draw_line(Vector2(0.0, y + 2.4), Vector2(FIELD.size.x, y + 2.4), Color(0.34, 0.24, 0.14, 0.18), 4.6, true)
		draw_line(Vector2(0.0, y), Vector2(FIELD.size.x, y), dark, 4.6, true)
		draw_line(Vector2(0.0, y - 1.0), Vector2(FIELD.size.x, y - 1.0), wood, 3.4, true)
		draw_line(Vector2(0.0, y - 1.8), Vector2(FIELD.size.x, y - 1.8), Color(1, 0.96, 0.86, 0.45), 1.0, true)
		for i in range(9):
			var kx := 24.0 + float(i) * 50.0 + _hash(i * 7 + row * 3) * 14.0
			draw_line(Vector2(kx, y - 0.6), Vector2(kx + 10.0, y - 0.6), Color(0.55, 0.40, 0.24, 0.35), 1.0, true)
	# 立柱根部压一丛草，栅栏不是浮在草地上
	for i in range(30):
		var gx := 20.0 + float(i) * 15.0 + _hash(i * 9) * 8.0
		var gh := 5.0 + _hash(i * 11) * 5.0
		for k in range(3):
			var side := (float(k) - 1.0) * 2.2
			draw_line(Vector2(gx + side, 183.0), Vector2(gx + side + (float(k) - 1.0) * 1.6, 183.0 - gh),
				Color("82a054", 0.85), 1.5, true)

func _draw_fence_contact() -> void:
	for i in range(3):
		draw_rect(Rect2(0.0, 177.0 + float(i) * 3.0, FIELD.size.x, 4.0),
			Color(0.40, 0.48, 0.26, 0.07 - float(i) * 0.018))

# ---------------------------------------------------------------- grass

func _draw_grass() -> void:
	var base := Color("aac47c")
	var band := Color("b6cd8a")
	var band2 := Color("a2bd72")
	var deep := Color("94b068")
	if stage >= 3:
		base = Color("a8c176")
		band = Color("b4cb84")
		band2 = Color("9eba6d")
	var crest := _band_top(149.0, 7.0, 12, 3)
	draw_colored_polygon(_band_complete(crest), base)
	draw_polyline(crest, Color(0.55, 0.66, 0.36, 0.45), 1.6, true)
	# 坡顶的落影：紧贴山脊的一条暗带，让远近两层草地分开
	for i in range(3):
		var shadow := PackedVector2Array()
		for p in crest:
			shadow.append(Vector2(p.x, p.y + 3.0 + float(i) * 4.0))
		draw_polyline(shadow, Color(0.42, 0.52, 0.26, 0.16 - float(i) * 0.04), 5.0, true)
	for i in range(34):
		var t := (float(i) + 0.5) / 34.0
		var cx := t * FIELD.size.x
		var cy := 149.0 + sin(t * 6.2 + 3.0) * 7.0 + sin(t * 13.0 + 1.8) * 3.15
		var blade := 4.0 + _hash(i * 5) * 4.0
		draw_line(Vector2(cx, cy + 1.0), Vector2(cx + (_hash(i * 7) - 0.5) * 3.0, cy - blade),
			Color("93ac66", 0.55), 1.3, true)
	draw_colored_polygon(_band(187.0, 6.0, 10, 41), band)
	draw_colored_polygon(_band(231.0, 5.0, 9, 77), band2)
	draw_colored_polygon(_band(265.0, 3.5, 7, 23), deep)
	for i in range(8):
		var x := 34.0 + _hash(i * 37) * 410.0
		var y := 177.0 + _hash(i * 41) * 96.0
		draw_circle(Vector2(x, y), 18.0 + _hash(i * 43) * 26.0, Color(1.0, 0.97, 0.76, 0.09), true, -1.0, true)
	# 接取带：一条被踩出来的浅色土路
	for i in range(5):
		var t := float(i) / 4.0
		draw_rect(Rect2(0.0, 239.0 + t * 34.0, FIELD.size.x, 8.0),
			Color(0.96, 0.91, 0.70, 0.26 * (1.0 - t * 0.5)))
	draw_line(Vector2(0.0, 241.0), Vector2(FIELD.size.x, 241.0), Color(1, 0.98, 0.88, 0.4), 1.4, true)
	for i in range(58):
		var x := 5.0 + _hash(i * 7 + 3) * (FIELD.size.x - 10.0)
		var y := 161.0 + _hash(i * 13 + 5) * 120.0
		if y > 233.0 and y < 279.0 and i % 3 == 0:
			continue
		var near := y > 261.0
		var lean := (_hash(i * 3 + 1) - 0.5) * 5.0
		var tall := (5.0 + _hash(i * 11) * 5.0) * (1.5 if near else 1.0)
		var tint := Color("7f9b52", 0.9) if i % 3 else Color("93ac66", 0.85)
		if near:
			tint = Color("6d8a48", 0.95)
		for k in range(3):
			var side := (float(k) - 1.0) * 2.6
			draw_line(Vector2(x + side, y), Vector2(x + side + lean + float(k) * 0.8, y - tall + absf(float(k) - 1.0) * 2.0),
				tint, 1.6, true)

func _band_top(y: float, amplitude: float, points: int, seed_offset: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in range(points + 1):
		var t := float(i) / float(points)
		var x := t * FIELD.size.x
		var wave := sin(t * 6.2 + float(seed_offset)) * amplitude \
			+ sin(t * 13.0 + float(seed_offset) * 0.6) * amplitude * 0.45
		result.append(Vector2(x, y + wave))
	return result

func _band_complete(top: PackedVector2Array) -> PackedVector2Array:
	var result := top.duplicate()
	result.append(Vector2(FIELD.size.x, FIELD.size.y))
	result.append(Vector2(0.0, FIELD.size.y))
	return result

func _band(y: float, amplitude: float, points: int, seed_offset: int) -> PackedVector2Array:
	return _band_complete(_band_top(y, amplitude, points, seed_offset))

func _draw_flowers() -> void:
	for i in range(11):
		var x := 28.0 + _hash(i * 31 + 7) * 424.0
		var y := 167.0 + _hash(i * 17 + 11) * 100.0
		if y > 235.0 and y < 277.0:
			y -= 44.0
		var tint := Color("f8ecc4") if i % 3 else Color("f0c6cf")
		if i % 7 == 0:
			tint = Color("e8d6f0")
		var petal := 2.1 if i % 2 == 0 else 1.8
		draw_line(Vector2(x, y), Vector2(x + 1.0, y + 8.0), Color("82a05a", 0.75), 1.3, true)
		for k in range(5):
			draw_circle(Vector2(x, y) + Vector2.from_angle(TAU * float(k) / 5.0 + 0.4) * petal * 1.35,
				petal, tint, true, -1.0, true)
		draw_circle(Vector2(x, y), petal * 0.7, Color("e8b45f"), true, -1.0, true)
	for i in range(7):
		var x := 36.0 + _hash(i * 23 + 13) * 408.0
		var y := 209.0 + _hash(i * 29 + 3) * 62.0
		draw_circle(Vector2(x, y), 2.4 + _hash(i * 19) * 1.4, Color("b9c096"), true, -1.0, true)
		draw_circle(Vector2(x - 0.8, y - 0.8), 1.0, Color(1, 1, 0.95, 0.5), true, -1.0, true)
	# 裸土斑：草地上几块被踩秃的浅土色，打散大片纯绿
	for i in range(4):
		var x := 60.0 + _hash(i * 61 + 5) * 340.0
		var y := 196.0 + _hash(i * 67 + 9) * 66.0
		draw_set_transform(Vector2(x, y), _hash(i * 71) * 1.4, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 11.0 + _hash(i * 73) * 7.0, Color(0.86, 0.80, 0.58, 0.35), true, -1.0, true)
		draw_circle(Vector2(-2.0, -1.0), 6.0, Color(0.90, 0.84, 0.62, 0.30), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
	# 三叶草丛：几组贴地的深色小叶，草地才有"长东西"
	for i in range(9):
		var x := 34.0 + _hash(i * 83 + 3) * 396.0
		var y := 176.0 + _hash(i * 89 + 7) * 96.0
		for k in range(3):
			var at := Vector2(x, y) + Vector2.from_angle(TAU * float(k) / 3.0 + 0.6) * 2.6
			draw_circle(at, 2.6, Color("7d9a52", 0.85), true, -1.0, true)
		draw_circle(Vector2(x, y), 1.2, Color("688444", 0.9), true, -1.0, true)

# ---------------------------------------------------------------- helpers

func _offset_poly(poly: PackedVector2Array, amount: float) -> PackedVector2Array:
	var center := Vector2.ZERO
	for p in poly:
		center += Vector2(p)
	center /= float(maxi(1, poly.size()))
	var result := PackedVector2Array()
	for p in poly:
		var dir := (Vector2(p) - center).normalized()
		result.append(Vector2(p) + dir * amount)
	return result

func _hash(value: int) -> float:
	var x := sin(float(value) * 12.9898 + 4.1414) * 43758.5453
	return x - floor(x)
