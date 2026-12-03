extends Control
## 接种子「丰收果园」的静态田园背景。整幅画布 480x400 一次画完，之后由 s5_seed_view
## 烘焙成一张纹理逐帧复用；只有阶段切换才重画。
##
## 构图（由远到近）：天空/云/太阳 → 远山与树线 → 远处果园 → 农舍 → 木栅栏 →
## 中景果树与灌木 → 草坡与土径 → 野花与草丛 → 前景草叶。中央下落带刻意留空。

const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")

const W := 480.0
const H := 400.0
const HORIZON := 148.0

const SKY_TOP := Color("8ac9e2")
const SKY_MID := Color("b7e0ee")
const SKY_LOW := Color("dcefe2")
const SUN := Color("fff6d2")
const CLOUD := Color("fffdf6")
const CLOUD_SHADE := Color("dbeaf0")

const HILL_FAR := Color("a9c78d")
const HILL_NEAR := Color("8bb26f")
const TREELINE := Color("7ba35c")

const LEAF := Color("6f9f4b")
const LEAF_LIGHT := Color("97c367")
const LEAF_DARK := Color("4a7231")
const LEAF_DEEP := Color("345325")
const TRUNK := Color("96653c")
const TRUNK_DARK := Color("6b4525")

const FENCE := Color("c08a52")
const FENCE_LIGHT := Color("d9ab74")
const FENCE_DARK := Color("8a6136")

const GRASS_FAR := Color("8bb85c")
const GRASS := Color("7cab4c")
const GRASS_LIGHT := Color("9bc86a")
const GRASS_DARK := Color("5f8c38")
const GRASS_DEEP := Color("46702a")
const PATH := Color("c9ab79")

var stage := 1

func setup(stage_index: int) -> void:
	var next := clampi(stage_index, 1, C.STAGE_COUNT)
	if next == stage:
		return
	stage = next
	queue_redraw()

func _draw() -> void:
	_sky()
	_hills()
	_far_orchard()
	_farmhouse()
	_fence()
	_mid_trees()
	_meadow()
	_path()
	_flowers()
	_foreground()
	_sunlight()
	_foreground_band()
	_vignette()

# ---------------------------------------------------------------- 天空

func _sky() -> void:
	# 竖向渐变用窄带铺，带间留 1px 重叠，避免出现条带。
	var bands := 30
	for i in range(bands):
		var t := float(i) / float(bands - 1)
		var tint := SKY_TOP.lerp(SKY_MID, minf(1.0, t * 1.9)) if t < 0.52 \
			else SKY_MID.lerp(SKY_LOW, (t - 0.52) / 0.48)
		var y0 := HORIZON * float(i) / float(bands)
		var y1 := HORIZON * float(i + 1) / float(bands) + 1.0
		draw_rect(Rect2(0, y0, W, y1 - y0), tint)
	# 太阳：左上，和篮子/种子的受光方向一致。
	var sun := Vector2(78, 44)
	for i in range(9):
		draw_circle(sun, 16.0 + float(i) * 7.5, Color(1.0, 0.95, 0.72, 0.052 - float(i) * 0.0048),
			true, -1.0, true)
	draw_circle(sun, 15.5, Color(1.0, 0.96, 0.80, 0.85), true, -1.0, true)
	draw_circle(sun, 11.5, SUN, true, -1.0, true)
	# 三束很淡的光，斜向右下
	for i in range(3):
		var a := 0.62 + float(i) * 0.16
		var spread := 0.028
		draw_colored_polygon(PackedVector2Array([
			sun + Vector2.from_angle(a - spread) * 22.0,
			sun + Vector2.from_angle(a - spread) * 210.0,
			sun + Vector2.from_angle(a + spread) * 210.0,
			sun + Vector2.from_angle(a + spread) * 22.0]), Color(1.0, 0.97, 0.80, 0.045))
	_cloud(Vector2(196, 34), 1.0)
	_cloud(Vector2(352, 56), 0.78)
	_cloud(Vector2(452, 26), 0.62)
	_cloud(Vector2(96, 84), 0.52)
	# 远处几只鸟：两个小折线，不抢视线
	for i in range(2):
		var at := Vector2(300.0 + float(i) * 16.0, 70.0 + float(i) * 7.0)
		draw_polyline(PackedVector2Array([at + Vector2(-3, 1), at + Vector2(-1.2, -0.6), at, at + Vector2(1.2, -0.6), at + Vector2(3, 1)]),
			Color(0.36, 0.44, 0.40, 0.35), 0.9, true)

## 云：一簇大小不一的圆 + 底面一道冷色阴影，边缘用低透明度圆散开。
func _cloud(at: Vector2, size: float) -> void:
	var puffs := [
		Vector2(-26, 2), Vector2(-12, -6), Vector2(4, -9), Vector2(20, -5), Vector2(31, 2), Vector2(0, 3)
	]
	for puff in puffs:
		draw_circle(at + puff * size, (11.0 + 3.0 * float(absf(puff.x) < 8.0)) * size,
			Color(CLOUD_SHADE, 0.55), true, -1.0, true)
	for puff in puffs:
		draw_circle(at + puff * size - Vector2(0, 2.6), (10.0 + 3.0 * float(absf(puff.x) < 8.0)) * size,
			Color(CLOUD, 0.92), true, -1.0, true)
	# 顶部受光
	for puff in puffs:
		draw_circle(at + puff * size - Vector2(1.2, 4.6), 5.4 * size, Color(1, 1, 1, 0.35), true, -1.0, true)

# ---------------------------------------------------------------- 远山

func _hills() -> void:
	# 远山：两条脊线，越远越淡、越低对比
	_ridge(126.0, 14.0, 0.0, HILL_FAR, 0.55)
	_ridge(136.0, 11.0, 2.1, HILL_NEAR, 0.75)
	# 树线：远山脚下一条起伏的深色带，把山和果园分开
	var top := PackedVector2Array()
	for i in range(41):
		var t := float(i) / 40.0
		top.append(Vector2(t * W, 141.0 - sin(t * 17.0) * 2.4 - sin(t * 31.0 + 1.1) * 1.2))
	var band := top.duplicate()
	band.append(Vector2(W, 152.0))
	band.append(Vector2(0, 152.0))
	draw_colored_polygon(band, Color(TREELINE, 0.85))
	draw_polyline(top, Color(0.45, 0.56, 0.34, 0.35), 1.2, true)

func _ridge(base_y: float, amplitude: float, phase: float, tint: Color, alpha: float) -> void:
	var top := PackedVector2Array()
	var points := 34
	for i in range(points + 1):
		var t := float(i) / float(points)
		var wave := sin(t * PI * 1.3 + phase) * amplitude * 0.62 \
			+ sin(t * PI * 2.9 + phase * 1.7) * amplitude * 0.26 \
			+ sin(t * PI * 5.3 + phase * 0.6) * amplitude * 0.12
		top.append(Vector2(t * W, base_y - wave))
	var poly := top.duplicate()
	poly.append(Vector2(W, HORIZON + 6.0))
	poly.append(Vector2(0, HORIZON + 6.0))
	draw_colored_polygon(poly, Color(tint, alpha))
	draw_polyline(top, Color(tint.darkened(0.16), alpha * 0.55), 1.3, true)

# ---------------------------------------------------------------- 果树

## 一棵果树：树干 + 分叉 + 由 13 团叶簇组成的树冠 + 果实。
## far=true 时整体降饱和、减少细节，用来做空气透视。
func _tree(at: Vector2, size: float, variant: int, far: bool) -> void:
	var trunk := TRUNK if not far else Color("b08a63")
	var trunk_dark := TRUNK_DARK if not far else Color("96714e")
	var leaf := LEAF if not far else Color("a2c07f")
	var leaf_light := LEAF_LIGHT if not far else Color("c0d79c")
	var leaf_dark := LEAF_DARK if not far else Color("8bab6b")
	if far:
		leaf = leaf.lerp(SKY_LOW, 0.13)
		leaf_light = leaf_light.lerp(SKY_LOW, 0.15)
		leaf_dark = leaf_dark.lerp(SKY_LOW, 0.10)
	var height := 30.0 * size
	var crown := at + Vector2(0, -height)
	var radius := 20.0 * size
	# 地面投影
	draw_set_transform(Vector2(at.x, at.y + 1.0), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, radius * 1.05, Color(0.30, 0.40, 0.20, 0.16), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	# 树干：上窄下宽，带一道暗边和受光边
	var bend := (float(variant % 5) - 2.0) * 1.6
	draw_colored_polygon(PackedVector2Array([
		Vector2(at.x - 4.2 * size, at.y + 1.0), Vector2(at.x + 4.2 * size, at.y + 1.0),
		Vector2(at.x + 2.2 * size + bend, at.y - height), Vector2(at.x - 2.2 * size + bend, at.y - height)]),
		trunk_dark)
	draw_colored_polygon(PackedVector2Array([
		Vector2(at.x - 3.2 * size, at.y), Vector2(at.x + 1.4 * size, at.y),
		Vector2(at.x + 0.6 * size + bend, at.y - height), Vector2(at.x - 1.6 * size + bend, at.y - height)]),
		trunk)
	# 分叉
	draw_line(Vector2(at.x + bend * 0.4, at.y - height * 0.72),
		Vector2(at.x + bend + 9.0 * size, at.y - height * 0.92), trunk_dark, 3.0 * size, true)
	draw_line(Vector2(at.x + bend * 0.4, at.y - height * 0.72),
		Vector2(at.x + bend + 9.0 * size, at.y - height * 0.92), trunk, 1.8 * size, true)
	# 树冠：底层暗、上层亮，每团叶簇都是一个软圆
	var puffs := 13
	var base_radius := radius * 0.62
	for i in range(puffs):
		var a := TAU * float(i) / float(puffs) + float(variant) * 0.7
		var ring := 0.52 + 0.34 * float(i % 3) / 2.0
		var p := crown + Vector2(cos(a) * radius * ring, sin(a) * radius * ring * 0.72)
		var r := base_radius * (0.72 + 0.34 * float(i % 4) / 3.0)
		draw_circle(p, r, leaf_dark, true, -1.0, true)
	for i in range(puffs):
		var a := TAU * float(i) / float(puffs) + float(variant) * 0.7
		var ring := 0.52 + 0.34 * float(i % 3) / 2.0
		var p := crown + Vector2(cos(a) * radius * ring, sin(a) * radius * ring * 0.72) - Vector2(0, 2.0 * size)
		var r := base_radius * (0.62 + 0.30 * float(i % 4) / 3.0)
		draw_circle(p, r, leaf, true, -1.0, true)
	# 左上受光：只给朝光的一侧加亮团
	for i in range(6):
		var a := PI * 1.02 + float(i) * 0.30
		var p := crown + Vector2(cos(a), sin(a) * 0.72) * radius * (0.42 + 0.08 * float(i % 3)) \
			- Vector2(0, 2.0 * size)
		draw_circle(p, base_radius * 0.48, leaf_light, true, -1.0, true)
	# 冠底暗部：让树冠压在树干上
	for i in range(3):
		var a := PI * 0.12 + float(i) * 0.30
		var p := crown + Vector2(cos(a), sin(a) * 0.6) * radius * 0.72
		draw_circle(p, base_radius * 0.42, Color(leaf_dark, 0.55), true, -1.0, true)
	# 果实：少量、成对，不做满树点
	if not far:
		for i in range(3):
			var a := 0.6 + float(i) * 1.9 + float(variant) * 0.4
			var p := crown + Vector2(cos(a), sin(a) * 0.7) * radius * 0.66
			draw_circle(p, 2.6 * size, Color("d8614c"), true, -1.0, true)
			draw_circle(p - Vector2(0.7, 0.9), 1.1 * size, Color(1.0, 0.80, 0.66, 0.85), true, -1.0, true)

func _far_orchard() -> void:
	var xs := [18.0, 66.0, 118.0, 176.0, 236.0, 296.0, 352.0, 404.0, 458.0]
	for i in range(xs.size()):
		var jitter: float = fmod(float(i) * 0.37 + 0.11, 1.0)
		_tree(Vector2(float(xs[i]) + (jitter - 0.5) * 10.0, 164.0 + jitter * 3.0),
			0.62 + jitter * 0.16, i + 3, true)

func _mid_trees() -> void:
	# 中景只在左右两侧放树：中央下落带必须干净。
	_tree(Vector2(30, 200), 1.30, 7, false)
	_tree(Vector2(452, 198), 1.18, 11, false)
	_bush(Vector2(74, 206), 1.0, 3)
	_bush(Vector2(404, 208), 0.9, 6)
	_bush(Vector2(146, 204), 0.72, 9)

func _bush(at: Vector2, size: float, variant: int) -> void:
	draw_set_transform(Vector2(at.x, at.y + 1.0), 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, 13.0 * size, Color(0.30, 0.40, 0.20, 0.14), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	for i in range(5):
		var a := TAU * float(i) / 5.0 + float(variant)
		var p := at + Vector2(cos(a) * 8.0, -5.0 + sin(a) * 4.0) * size
		draw_circle(p, 7.0 * size, LEAF_DARK, true, -1.0, true)
	for i in range(5):
		var a := TAU * float(i) / 5.0 + float(variant)
		var p := at + Vector2(cos(a) * 7.0, -6.4 + sin(a) * 3.4) * size
		draw_circle(p, 6.0 * size, LEAF, true, -1.0, true)
	draw_circle(at + Vector2(-3, -9) * size, 4.2 * size, LEAF_LIGHT, true, -1.0, true)

# ---------------------------------------------------------------- 农舍

func _farmhouse() -> void:
	var at := Vector2(58, 186)
	var wall := Rect2(at.x - 24, at.y - 22, 48, 22)
	# 影子
	draw_set_transform(Vector2(at.x, at.y + 1.0), 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, 28.0, Color(0.30, 0.40, 0.20, 0.16), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_rect(wall, Color("f0e2c2"))
	draw_rect(Rect2(wall.position.x, wall.position.y, wall.size.x, 3.0), Color("fbf1d8"))
	draw_rect(Rect2(wall.position.x, wall.end.y - 3.0, wall.size.x, 3.0), Color("d8c49c"))
	# 屋顶：红瓦，两侧各出檐
	draw_colored_polygon(PackedVector2Array([
		Vector2(at.x - 30, at.y - 21), Vector2(at.x, at.y - 34), Vector2(at.x + 30, at.y - 21)]),
		Color("b4543c"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(at.x - 28, at.y - 21), Vector2(at.x, at.y - 32), Vector2(at.x + 28, at.y - 21),
		Vector2(at.x + 26, at.y - 18), Vector2(at.x, at.y - 29), Vector2(at.x - 26, at.y - 18)]),
		Color("cc6a4c"))
	draw_line(Vector2(at.x - 26, at.y - 19), Vector2(at.x + 26, at.y - 19), Color("8f3f2c", 0.55), 1.2, true)
	# 门窗
	draw_rect(Rect2(at.x - 4, at.y - 13, 9, 13), Color("8a5a34"))
	draw_rect(Rect2(at.x - 4, at.y - 13, 9, 2.0), Color("a97445"))
	draw_rect(Rect2(at.x - 17, at.y - 15, 7, 6), Color("f7dfa4"))
	draw_rect(Rect2(at.x - 17, at.y - 15, 7, 6), Color("9a7244"), false, 0.8)
	# 烟囱
	draw_rect(Rect2(at.x + 12, at.y - 36, 6, 12), Color("c9a682"))
	draw_rect(Rect2(at.x + 11, at.y - 37, 8, 3), Color("a8835f"))

# ---------------------------------------------------------------- 栅栏

func _fence() -> void:
	var y := 206.0
	# 栏板下的投影
	draw_rect(Rect2(0, y + 4.0, W, 10.0), Color(0.32, 0.40, 0.20, 0.10))
	var x := 10.0
	var index := 0
	while x < W + 12.0:
		var tall := 26.0 + (float(index * 7 % 5) - 2.0) * 1.8
		var top := y - tall
		var lean := (float(index * 3 % 3) - 1.0) * 0.5
		# 柱子：暗边 + 亮面 + 尖端
		draw_rect(Rect2(x - 3.4 + 1.2, top + 2.0, 6.8, tall + 9.0), Color(0.32, 0.22, 0.12, 0.22))
		draw_rect(Rect2(x - 3.4, top, 6.8, tall + 9.0), FENCE_DARK)
		draw_rect(Rect2(x - 2.6, top + 1.0, 4.4, tall + 7.0), FENCE)
		draw_rect(Rect2(x - 2.0, top + 1.4, 1.6, tall + 6.0), FENCE_LIGHT)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 3.4, top + 0.6), Vector2(x + 3.4, top + 0.6), Vector2(x + lean, top - 4.2)]),
			FENCE_DARK)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 2.6, top + 0.6), Vector2(x + 2.6, top + 0.6), Vector2(x + lean, top - 3.0)]),
			FENCE)
		x += 34.0 + float(index * 11 % 7) * 1.6
		index += 1
	# 两道横杆：上沿受光、下沿落影
	for row in range(2):
		var ry := y - 19.0 + float(row) * 11.0
		draw_rect(Rect2(0, ry + 2.2, W, 4.4), Color(0.32, 0.22, 0.12, 0.18))
		draw_rect(Rect2(0, ry, W, 4.4), FENCE_DARK)
		draw_rect(Rect2(0, ry - 0.6, W, 3.0), FENCE)
		draw_rect(Rect2(0, ry - 1.0, W, 1.0), Color(1.0, 0.95, 0.84, 0.55))
		for i in range(12):
			var kx := 22.0 + float(i) * 40.0 + float((i * 13) % 9) * 1.2
			draw_line(Vector2(kx, ry + 0.4), Vector2(kx + 9.0, ry + 0.4), Color(0.52, 0.36, 0.20, 0.30), 0.9, true)
	# 栏根草丛：栅栏不是插在空气里
	for i in range(46):
		var gx := 8.0 + float(i) * 10.6 + float((i * 7) % 5) * 1.4
		var gh := 4.0 + float((i * 11) % 6) * 0.9
		for k in range(3):
			var side := (float(k) - 1.0) * 2.0
			draw_line(Vector2(gx + side, y + 10.0),
				Vector2(gx + side + (float(k) - 1.0) * 1.8, y + 10.0 - gh),
				Color(GRASS_DEEP, 0.75), 1.3, true)

# ---------------------------------------------------------------- 草地

func _meadow() -> void:
	# 远草坡：一条柔和的上缘，压住栅栏根部
	var top := PackedVector2Array()
	for i in range(41):
		var t := float(i) / 40.0
		top.append(Vector2(t * W, 214.0 + sin(t * 5.6 + 0.8) * 3.0 + sin(t * 11.0) * 1.4))
	var far := top.duplicate()
	far.append(Vector2(W, H))
	far.append(Vector2(0, H))
	draw_colored_polygon(far, GRASS_FAR)
	draw_polyline(top, Color(0.42, 0.52, 0.28, 0.35), 1.4, true)
	# 三条色带：靠上偏冷、靠下偏暖，制造纵深
	_band(246.0, 6.0, GRASS, 0.55)
	_band(292.0, 5.0, GRASS_LIGHT, 0.42)
	_band(330.0, 4.0, GRASS_DARK, 0.30)
	# 树影：从左右两棵中景树往右下拖一道长影，草地立刻有了空间关系
	for i in range(3):
		draw_set_transform(Vector2(96.0 + float(i) * 14.0, 236.0 + float(i) * 6.0), -0.30,
			Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 66.0 - float(i) * 10.0, Color(0.22, 0.34, 0.14, 0.055), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
	for i in range(3):
		draw_set_transform(Vector2(392.0 - float(i) * 12.0, 238.0 + float(i) * 6.0), -0.34,
			Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, 58.0 - float(i) * 10.0, Color(0.22, 0.34, 0.14, 0.05), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
	# 栅栏在草上的一道横影
	for i in range(3):
		draw_rect(Rect2(0, 219.0 + float(i) * 4.0, W, 5.0), Color(0.20, 0.30, 0.12, 0.045 - float(i) * 0.012))
	# 阳光池：两块被云缝照亮的草地，明暗交替才像画出来的
	draw_set_transform(Vector2(206, 268), 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, 118.0, Color(1.0, 0.97, 0.72, 0.055), true, -1.0, true)
	draw_circle(Vector2.ZERO, 74.0, Color(1.0, 0.98, 0.78, 0.06), true, -1.0, true)
	draw_set_transform(Vector2(360, 300), 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, 62.0, Color(1.0, 0.97, 0.72, 0.045), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	# 阳光斑：篮子和落点附近的一块暖光，把主体托出来
	for i in range(4):
		draw_set_transform(Vector2(240, 300), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2(0, float(i) * 3.0), 150.0 - float(i) * 26.0,
			Color(1.0, 0.97, 0.74, 0.055), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
	# 草的排线：远景细、近景粗，密度跟着透视走
	for i in range(170):
		var t := float(i) / 170.0
		var y := 218.0 + pow(t, 0.8) * 176.0
		var x := (float((i * 61) % 479)) + 0.5
		var near := clampf((y - 218.0) / 176.0, 0.0, 1.0)
		var tall := (3.0 + float((i * 7) % 5) * 1.1) * (0.7 + near * 1.5)
		var lean := (float((i * 13) % 7) - 3.0) * 0.8
		var tint := Color(GRASS_DARK, 0.62) if i % 3 else Color(GRASS_DEEP, 0.58)
		for k in range(2):
			var side := (float(k) - 0.5) * 2.4 * (0.6 + near)
			draw_line(Vector2(x + side, y), Vector2(x + side + lean, y - tall), tint, 0.9 + near * 0.6, true)
	# 三叶草与裸土斑
	for i in range(16):
		var x := 12.0 + float((i * 83) % 456)
		var y := 226.0 + float((i * 47) % 150)
		for k in range(3):
			var p := Vector2(x, y) + Vector2.from_angle(TAU * float(k) / 3.0 + 0.5) * 2.2
			draw_circle(p, 2.2, Color(GRASS_DEEP, 0.55), true, -1.0, true)
	for i in range(5):
		var x := 40.0 + float((i * 97) % 400)
		var y := 250.0 + float((i * 53) % 110)
		draw_set_transform(Vector2(x, y), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 13.0, Color(0.86, 0.78, 0.56, 0.30), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)

func _band(y: float, amplitude: float, tint: Color, alpha: float) -> void:
	var top := PackedVector2Array()
	for i in range(29):
		var t := float(i) / 28.0
		top.append(Vector2(t * W, y + sin(t * 5.2 + y) * amplitude + sin(t * 9.0) * amplitude * 0.4))
	var poly := top.duplicate()
	poly.append(Vector2(W, H))
	poly.append(Vector2(0, H))
	draw_colored_polygon(poly, Color(tint, alpha))

## 篮子脚下的一小块土径：椭圆 + 边缘散开的草，避免"悬在草地上"。
func _path() -> void:
	draw_set_transform(Vector2(240, 316), 0.0, Vector2(1.0, 0.30))
	draw_circle(Vector2.ZERO, 92.0, Color(0.80, 0.78, 0.48, 0.16), true, -1.0, true)
	draw_circle(Vector2.ZERO, 68.0, Color(0.84, 0.80, 0.52, 0.20), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	# 踩秃的草：一圈更短的草叶，不是一块土色
	for i in range(26):
		var a := TAU * float(i) / 26.0 + 0.2
		var p := Vector2(240 + cos(a) * (58.0 + float((i * 13) % 14)), 314 + sin(a) * 18.0)
		draw_line(p, p + Vector2(0.6, -3.4), Color(GRASS_DEEP, 0.45), 1.1, true)
	# 土径上的小石子与断草，打散色块
	for i in range(9):
		var a := TAU * float(i) / 9.0 + 0.4
		var p := Vector2(240 + cos(a) * (52.0 + float((i * 17) % 12)), 314 + sin(a) * 15.0)
		draw_circle(p, 1.4, Color(0.72, 0.62, 0.44, 0.5), true, -1.0, true)

func _flowers() -> void:
	var spots := [
		Vector2(96, 236), Vector2(140, 262), Vector2(330, 240), Vector2(376, 268),
		Vector2(62, 280), Vector2(410, 300), Vector2(180, 330), Vector2(300, 336),
		Vector2(48, 322), Vector2(430, 250), Vector2(210, 246), Vector2(268, 258),
	]
	for i in range(spots.size()):
		var at: Vector2 = spots[i]
		var size := 0.8 + float(i % 3) * 0.18
		var tint := Color("fff8e6") if i % 4 else Color("ffd9e2")
		draw_line(at, at + Vector2(0.8, 7.0 * size), Color(GRASS_DEEP, 0.8), 1.1, true)
		for k in range(5):
			var p := at + Vector2.from_angle(TAU * float(k) / 5.0 + 0.5) * 2.2 * size
			draw_circle(p, 1.8 * size, tint, true, -1.0, true)
		draw_circle(at, 1.2 * size, Color("e8b45f"), true, -1.0, true)
	# 零散的黄色小花
	for i in range(7):
		var at := Vector2(30.0 + float((i * 67) % 420), 250.0 + float((i * 39) % 90))
		draw_circle(at, 1.3, Color("ffdf8a"), true, -1.0, true)

func _foreground() -> void:
	# 前景草叶：只压在左右下角，中央留给篮子和掉落
	for side in range(2):
		var base_x := 8.0 if side == 0 else W - 8.0
		var dir := 1.0 if side == 0 else -1.0
		for i in range(9):
			var x := base_x + dir * float(i) * 4.2
			var tall := 26.0 + float((i * 7) % 5) * 7.0
			var lean := dir * (4.0 + float(i % 3) * 3.0)
			var p0 := Vector2(x, H - 30.0 + float(i % 4) * 4.0)
			var p1 := p0 + Vector2(lean * 0.4, -tall * 0.55)
			var p2 := p0 + Vector2(lean, -tall)
			draw_colored_polygon(PackedVector2Array([
				p0 + Vector2(-3.2, 0), p1 + Vector2(-2.4, 0), p2,
				p1 + Vector2(2.4, 0), p0 + Vector2(3.2, 0)]),
				Color(GRASS_DEEP, 0.95) if i % 2 == 0 else Color("7fa054", 0.95))
			draw_polyline(PackedVector2Array([p0 + Vector2(-0.6, 0), p1, p2]),
				Color(0.42, 0.56, 0.28, 0.45), 0.9, true)
	# 两片大叶，把画面收进一个自然的画框
	for side in range(2):
		var at := Vector2(-6.0 if side == 0 else W + 6.0, H - 6.0)
		var flip := 1.0 if side == 0 else -1.0
		draw_colored_polygon(PackedVector2Array([
			at, at + Vector2(30.0 * flip, -46.0), at + Vector2(54.0 * flip, -30.0),
			at + Vector2(38.0 * flip, -4.0)]), Color("6d9146", 0.9))
		draw_polyline(PackedVector2Array([at, at + Vector2(32.0 * flip, -40.0)]),
			Color(0.40, 0.54, 0.26, 0.5), 1.0, true)

## 阳光：从左上打过来的一层暖光，右下压一层冷影，整幅画的明暗关系就统一了。
func _sunlight() -> void:
	for i in range(4):
		var r := 380.0 - float(i) * 60.0
		draw_circle(Vector2(60, 40), r, Color(1.0, 0.94, 0.70, 0.012), true, -1.0, true)
	for i in range(3):
		var r := 280.0 - float(i) * 60.0
		draw_circle(Vector2(470, 380), r, Color(0.26, 0.34, 0.28, 0.014), true, -1.0, true)

## 前景压暗：画面下缘一层更深的草色，把操作台和篮子从背景里托出来。
func _foreground_band() -> void:
	for i in range(10):
		var y := 316.0 + float(i) * 8.4
		draw_rect(Rect2(0, y, W, 9.0), Color(0.20, 0.30, 0.12, 0.030 + float(i) * 0.012))

## 四角压暗：让视线落在中央，也让 HUD 文字更清楚。
func _vignette() -> void:
	for i in range(6):
		var inset := float(i) * 5.0
		var a := 0.050 - float(i) * 0.007
		draw_rect(Rect2(inset, inset, W - inset * 2.0, 5.0), Color(0.16, 0.20, 0.10, a))
		draw_rect(Rect2(inset, H - inset - 5.0, W - inset * 2.0, 5.0), Color(0.16, 0.20, 0.10, a))
		draw_rect(Rect2(inset, inset, 5.0, H - inset * 2.0), Color(0.16, 0.20, 0.10, a))
		draw_rect(Rect2(W - inset - 5.0, inset, 5.0, H - inset * 2.0), Color(0.16, 0.20, 0.10, a))
