extends Node2D
## The cabinet's static artwork is recorded once by CanvasItem.
const Layout = preload("res://scripts/garden_guard/s5_pinball_layout.gd")
const BRASS := Color("e3b875")
const DARK_METAL := Color("50372b")
const PLANK := Color("8b5338")

func _draw() -> void:
	plate(Rect2(88, 56, 299, 294), 18, Color("493728"))
	plate(Rect2(85, 51, 299, 293), 16, Color("70462e"))
	plate(Rect2(89, 53, 291, 286), 14, Color("ca8a55"))
	plate(Rect2(94, 55, 281, 282), 12, Color("6b4630"))
	plate(Rect2(98, 57, 274, 275), 9, Color("65844a"))
	for i in range(47):
		var y := 59.0 + i * 5.8
		var tint := Color("9aa75e").lerp(Color("4f753f"), float(i) / 47)
		draw_rect(Rect2(100, y, 270, 6), tint)
	seeded_texture()
	garden_beds()
	draw_rect(Rect2(344, 99, 29, 242), Color("412f27"))
	for i in range(29):
		var y := 101.0 + i * 8
		draw_rect(Rect2(346, y, 25, 7.5), Color("b18055").lerp(PLANK, (i % 4) * .17))
		draw_line(Vector2(347, y + 1), Vector2(370, y + 1), Color("cea473"), .8, true)
	draw_rect(Rect2(180, 333, 85, 12), Color("302726"))
	for i in range(11):
		draw_line(Vector2(185 + i * 7.4, 334), Vector2(189 + i * 7.4, 343), Color("75543d"), 1, true)
	for path in Layout.WALLS:
		rail(path)
	for path in Layout.SLINGS:
		draw_colored_polygon(PackedVector2Array(path.slice(0, 3)), Color("cf9d63"))
		rail(path)
	for p in [Vector2(94, 64), Vector2(375, 64), Vector2(95, 337), Vector2(377, 337)]:
		rivet(p)
	bridge()

func seeded_texture() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7069
	for i in range(440):
		var p := Vector2(rng.randf_range(102, 369), rng.randf_range(60, 332))
		var length := rng.randf_range(.8, 3.1)
		draw_line(p, p + Vector2(1.4, -length), Color("d0dc86") if i % 4 == 0 else Color(0.18, .37, .17, .27), .75, true)
	for i in range(34):
		var y := 60.0 + i * 8.15
		for x in [87.0, 377.0]:
			var p := Vector2(x + rng.randf_range(0, 2.0), y)
			draw_line(p, p + Vector2(rng.randf_range(1.0, 3.8), 5.8), Color("e4ad71") if i % 4 == 0 else PLANK, .8, true)
	for i in range(19):
		var p := Vector2(93 + i * 14, 54 + sin(i * 1.7))
		draw_line(p, p + Vector2(11.0, 1.0), Color("edb980"), .9, true)
		draw_line(p + Vector2(1, 292), p + Vector2(12, 292), PLANK, 1, true)

func garden_beds() -> void:
	var path := PackedVector2Array([Vector2(223, 324), Vector2(221, 284), Vector2(211, 252),
		Vector2(178, 220), Vector2(180, 194), Vector2(208, 158), Vector2(229, 130), Vector2(227, 94), Vector2(220, 67)])
	draw_polyline(path, Color("567143"), 41, true)
	draw_polyline(path, Color("ad8f65"), 34, true)
	draw_polyline(path, Color("c5ad80"), 26, true)
	for i in range(path.size() - 1):
		var start := path[i]
		var end := path[i + 1]
		var across := (end - start).normalized().orthogonal()
		for t in range(1, 4):
			var p := start.lerp(end, t * .25)
			draw_line(p - across * 12, p + across * 12, Color("95815b"), 1.1, true)
			draw_line(p - across * 11 + Vector2.DOWN, p + across * 11 + Vector2.DOWN, Color("e2c997"), .8, true)
	for bed in [Rect2(149, 119, 64, 45), Rect2(238, 124, 64, 48), Rect2(188, 170, 68, 43),
			Rect2(173, 63, 97, 27), Rect2(260, 182, 62, 46)]:
		plate(bed.grow(2), 17, Color("547635"))
		plate(bed, 16, Color("74533b"))
		plate(bed.grow(-3), 14, Color("9a6d46"))
		for j in range(5):
			var p: Vector2 = bed.position + Vector2(11, 7 + (bed.size.y - 14) * j / 4.0)
			draw_line(p, p + Vector2(bed.size.x - 22, 0), Color("b8895e"), .9, true)
	var creek := PackedVector2Array([Vector2(103, 133), Vector2(126, 141), Vector2(139, 154),
		Vector2(144, 177), Vector2(163, 187)])
	draw_polyline(creek, Color("48736a"), 22, true)
	draw_polyline(creek, Color("648e87"), 17, true)
	draw_polyline(creek, Color("9bc0ab"), 10, true)
	for i in range(10):
		var p := Vector2(108 + i * 5.5, 134 + i * 5.7)
		draw_line(p, p + Vector2(5, 3), Color("d0e1ba"), 1, true)
	for line in [Vector2(107, 178), Vector2(306, 157), Vector2(161, 177), Vector2(257, 239), Vector2(141, 273), Vector2(296, 265)]:
		for i in range(7):
			var p: Vector2 = line + Vector2(i * 4, sin(i * 1.7) * 5)
			draw_line(p + Vector2(2, 4), p + Vector2(-2, -3), Color("41663b"), 1.5, true)
			draw_circle(p, 2, Color("e7d399") if i % 2 == 0 else Color("d7a582"), true, -1, true)

func plate(rect: Rect2, radius: int, tint: Color) -> void:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(radius)
	style.bg_color = tint
	draw_style_box(style, rect)

func rivet(p: Vector2) -> void:
	draw_circle(p + Vector2.DOWN, 3.5, DARK_METAL, true, -1, true)
	draw_circle(p, 2.65, BRASS, true, -1, true)
	draw_line(p + Vector2(-1.4, .75), p + Vector2(1.4, -.75), DARK_METAL, .85, true)

func rail(points: Array) -> void:
	var path := PackedVector2Array(points)
	var shadow := PackedVector2Array()
	for p in points:
		shadow.append(p + Vector2(2, 3))
	draw_polyline(shadow, Color("#26322294"), 8.0, true)
	draw_polyline(path, DARK_METAL, 7.0, true)
	draw_polyline(path, Color("aa7647"), 5.0, true)
	draw_polyline(path, BRASS, 2.5, true)
	for p in points:
		rivet(p)

func bridge() -> void:
	var path := PackedVector2Array(Layout.BRIDGE)
	var shadow := PackedVector2Array()
	for p in path:
		shadow.append(p + Vector2(5, 8))
	draw_polyline(shadow, Color("#28302277"), 18, true)
	for i in [1, 3, 5, 8, 9]:
		var p: Vector2 = path[i]
		draw_line(p, p + Vector2(4, 9), DARK_METAL, 4, true)
	draw_polyline(path, DARK_METAL, 15, true)
	draw_polyline(path, Color("bb8654"), 12, true)
	for i in range(1, 40):
		var t := i / 40.0
		var p := Layout.bridge_point(t)
		var normal := (Layout.bridge_point(t + .012) - p).normalized().orthogonal()
		draw_line(p - normal * 5, p + normal * 5, Color("765034"), 1, true)
		draw_line(p - normal * 4 + Vector2.DOWN, p + normal * 4 + Vector2.DOWN, Color("e8b67d"), .85, true)
	for side in [-1, 1]:
		var edging := PackedVector2Array()
		for i in range(17):
			var t := i / 16.0
			var normal := (Layout.bridge_point(t + .017) - Layout.bridge_point(t - .017)).normalized().orthogonal()
			edging.append(Layout.bridge_point(t) + normal * 6.0 * side)
		draw_polyline(edging, BRASS, 1.7, true)
