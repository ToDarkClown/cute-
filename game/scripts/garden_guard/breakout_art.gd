extends Control

const Rules = preload("res://scripts/garden_guard/breakout_rules.gd")
const Data = Rules.Data
const CREAM := Color("fff1d0")
const GOLD := Color("ffd272")
const MUTED := Color("d3bf9d")
const SHADOW := Color(.07, .08, .05, .56)
const FRUIT_COLORS := [Color("ee7557"), Color("ecad4c"), Color("d7796d")]
var font: Font
var styles := {}
var tile: Dictionary = {}
var tile_style := ""

func use_tile(b: Dictionary) -> void:
	var family := (int(b.row) + int(b.col)) % 3 if b.type == "F" else 0
	var style := "%s%d%d" % [b.type, b.hp, family]
	if style != tile_style:
		tile_style = style
		tile = {"type": b.type, "hp": b.hp, "row": b.row, "col": b.col}
		queue_redraw()

func _draw() -> void:
	if not tile.is_empty():
		brick(tile)

func slab(rect: Rect2, tint: Color, corner: int = 3) -> void:
	var key := (tint.to_rgba32() << 4) | corner
	if not styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = tint
		style.set_corner_radius_all(corner)
		styles[key] = style
	draw_style_box(styles[key], rect)

func line(p: Vector2, q: Vector2, tint: Color, width := 1.0) -> void:
	draw_line(p, q, tint, width, true)

func shape(points: Array, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), tint)

func text_at(text: String, p: Vector2, size_px: int, tint := CREAM, centered := false) -> void:
	if centered:
		p.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * .5
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, tint)

func text_at_right(text: String, right: float, y: float, size_px: int, tint := CREAM) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string(font, Vector2(right - width, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, tint)

func fruit(c: Vector2, tint: Color, radius: float, index: int) -> void:
	draw_circle(c + Vector2(-2.1, 1.4), radius, tint.darkened(.28), true, -1, true)
	draw_circle(c + Vector2(1.9, 1.3), radius, tint.darkened(.14), true, -1, true)
	draw_circle(c + Vector2(-2, .3), radius * .87, tint, true, -1, true)
	draw_arc(c + Vector2(-2, 0), radius * .61, 3.45, 4.79, 9, tint.lightened(.52), 1.05, true)
	line(c - Vector2(0, 2.9), c + Vector2(1, -7.1), Color("774725"), 1.2)
	var s := 1.0 if index % 2 == 0 else -1.0
	shape([c + Vector2(0, -4), c + Vector2(s * 3, -8.4), c + Vector2(s * 7, -8.7), c + Vector2(s * 4, -5)], Color("94ad54"))

func clover(c: Vector2, tint: Color, size_px: float) -> void:
	for i in range(4):
		var p := c + Vector2.from_angle(TAU * i / 4.0 + PI / 4.0) * size_px * .46
		draw_circle(p, size_px * .41, tint, true, -1, true)
	line(c, c + Vector2(-size_px * .38, size_px), tint, 1.15)

func brick(b: Dictionary) -> void:
	var type: String = b.type
	var hp: int = b.hp
	var base := Color(Data.BRICKS[type][2])
	slab(Rect2(-23, -6, 47, 19), SHADOW, 5)
	match type:
		"F":
			slab(Rect2(-22, -7, 44, 17), Color("6c442a"), 5)
			slab(Rect2(-21, -6, 42, 13), Color("a46b3d"), 4)
			line(Vector2(-17, 7), Vector2(17, 7), Color("be884e"))
			for i in range(3):
				fruit(Vector2(-13 + i * 13, -1 - i % 2), FRUIT_COLORS[(int(b.col) + int(b.row)) % 3], 6.0, i)
		"W":
			slab(Rect2(-23, -9, 46, 19), Color("67402a"), 2)
			slab(Rect2(-22, -9, 44, 15), base, 2)
			for y in [-6, -1, 4]:
				line(Vector2(-20, y), Vector2(20, y - 1), Color("986141"))
				line(Vector2(-17, y + 1), Vector2(18, y), Color("eab77a"))
			shape([Vector2(-21, 4), Vector2(-21, 0), Vector2(20, -8),
				Vector2(21, -5), Vector2(20, -2), Vector2(-20, 6)], Color("ad7549"))
			line(Vector2(-20, 0), Vector2(20, -8), Color("eac58a"))
			for x in [-19, 19]:
				for y in [-6, 4]:
					draw_circle(Vector2(x, y), 1.15, Color("554833"), true, -1, true)
		"S", "#":
			var outline := [Vector2(-23, 3), Vector2(-20, -6), Vector2(-13, -9), Vector2(12, -9),
				Vector2(22, -5), Vector2(23, 3), Vector2(18, 10), Vector2(-18, 9)]
			shape(outline, Color("485a4e"))
			shape([outline[0], outline[1], outline[2], outline[3], outline[4], Vector2(19, 2),
				Vector2(8, 6), Vector2(-17, 6)], base.darkened(.23))
			shape([Vector2(-20, -4), outline[2], outline[3], Vector2(16, -6), Vector2(2, -3),
				Vector2(-9, -5), Vector2(-16, -1)], base)
			for i in range(5):
				draw_circle(Vector2(-15 + i * 4, -6 + (i * 3) % 4), 1.25, Color("c0ce83"), true, -1, true)
			if type == "#":
				for x in [-12, 12]:
					draw_arc(Vector2(x, 1), 3, .18, TAU - .18, 12, Color("c3c1a3"), 1.2, true)
					line(Vector2(x - 2, 3), Vector2(x + 2, -1), Color("57655b"))
		"X":
			slab(Rect2(-22, -8, 44, 17), Color("6d3626"), 8)
			slab(Rect2(-21, -8, 42, 13), Color("ba5139"), 6)
			line(Vector2(-15, -5), Vector2(12, -5), Color("ef9b68"), 1.6)
			for x in [-11, 11]:
				line(Vector2(x - 2, -8), Vector2(x + 1, 8), Color("e3b06c"), 2.5)
				line(Vector2(x, -7), Vector2(x + 3, 7), Color("70402b"))
			draw_polyline(PackedVector2Array([Vector2(1, -4), Vector2(-4, 1), Vector2(1, 0),
				Vector2(-1, 5), Vector2(5, -2), Vector2(0, 0)]), Color("ffdf86"), 1.4, true)
			line(Vector2(17, -3), Vector2(20, -9), Color("f7ba66"), 1.6)
			draw_circle(Vector2(21, -8), 2, Color("ffed95"), true, -1, true)
		"G":
			shape([Vector2(-23, 7), Vector2(-17, -8), Vector2(17, -8), Vector2(23, 7),
				Vector2(18, 10), Vector2(-17, 10)], Color("a66a30"))
			shape([Vector2(-21, 5), Vector2(-16, -8), Vector2(16, -8), Vector2(21, 5)], base)
			shape([Vector2(-16, -8), Vector2(16, -8), Vector2(12, 1), Vector2(-12, 1)], Color("ffe7a1"))
			line(Vector2(-19, 5), Vector2(19, 5), Color("fdf1b9"))
			line(Vector2(-9, -4), Vector2(8, -4), Color("f5c85b"), 1.45)
			sparkle(Vector2(14, -3), 4, Color("fff7da"))
		"L":
			slab(Rect2(-22, -8, 44, 18), Color("594876"), 7)
			slab(Rect2(-21, -8, 42, 14), Color("8b6ba6"), 7)
			draw_circle(Vector2(0, -1), 8.2, Color("c3a8db"), true, -1, true)
			clover(Vector2(0, -2), Color("f7edba"), 5.6)
			for x in [-13, 13]:
				sparkle(Vector2(x, -1), 3.4, Color("dcc3f1"))
	if hp < int(Data.BRICKS[type][0]):
		var crack := PackedVector2Array([Vector2(-6, -8), Vector2(-3, -3), Vector2(-7, 0),
			Vector2(1, 1), Vector2(3, 7)])
		draw_polyline(crack, Color("50382b"), 1.5, true)
		line(Vector2(-3, -3), Vector2(5, -5), Color("604636"), 1.2)
		if hp == 1 and type == "S":
			line(Vector2(1, 1), Vector2(12, -2), Color("3e4937"), 1.4)
			line(Vector2(12, -2), Vector2(16, 5), Color("3e4937"), 1.2)

func paddle(p: Vector2, width: float, impact: float, slant: float, powers: Dictionary, recoil: float) -> void:
	draw_set_transform(p, slant, Vector2(1.0 + .07 * impact, 1.0 - .24 * impact))
	var x := width
	slab(Rect2(-x - 2, 5, x * 2 + 4, 13), SHADOW, 6)
	shape([Vector2(-x, 0), Vector2(x, 0), Vector2(x, 7), Vector2(x - 6, 14),
		Vector2(6 - x, 14), Vector2(-x, 7)], Color("71442b"))
	shape([Vector2(-x, 1), Vector2(5 - x, -2), Vector2(x - 5, -2),
		Vector2(x, 1), Vector2(x - 4, 7), Vector2(4 - x, 7)], Color("c2844d"))
	for y in [2, 4]:
		line(Vector2(10 - x, y), Vector2(x - 10, y - 1), Color("ebac6c"))
	line(Vector2(7 - x, -1), Vector2(x - 7, -1), Color("ffe0a5"), 1.4)
	for side in [-1, 1]:
		var cap: float = x * side
		line(Vector2(cap - side * 8, 0), Vector2(cap - side * 8, 10), Color("f7d48a"), 4)
		draw_circle(Vector2(cap - side * 8, 5), 1.3, Color("745237"), true, -1, true)
		if powers.has("wide"):
			line(Vector2(side * 27, 9), Vector2((x - 9) * side, 9), Color("e1be79"), 2)
		if powers.has("rapid"):
			var tip := Vector2((x - 8) * side, recoil * 3)
			slab(Rect2(tip + Vector2(-3, -7), Vector2(6, 14)), Color("b49784"), 2)
			line(tip - Vector2(0, 6), tip, Color("ffd4ef"), 1.6)
	slab(Rect2(-12, 2, 24, 10), Color("7b5a38"), 5)
	if powers.has("magnet"):
		draw_arc(Vector2(0, 5), 4, 0, PI, 12, Color("ffb6d4"), 2, true)
	else:
		clover(Vector2(0, 5), Color("e2c58b"), 3.1)
	draw_set_transform(Vector2.ZERO)

func sparkle(p: Vector2, r: float, tint: Color) -> void:
	if r < .65:
		return
	shape([p + Vector2(0, -r), p + Vector2(r * .24, -r * .24), p + Vector2(r, 0),
		p + Vector2(r * .24, r * .24), p + Vector2(0, r), p + Vector2(-r * .24, r * .24),
		p + Vector2(-r, 0), p + Vector2(-r * .24, -r * .24)], tint)

func sphere(p: Vector2, radius: float, tint: Color, stretch: float, angle: float) -> void:
	draw_circle(p + Vector2(1.4, 2.1), radius + 1, SHADOW, true, -1, true)
	draw_set_transform(p, angle, Vector2(stretch, 1.0 / stretch))
	draw_circle(Vector2.ZERO, radius, tint.darkened(.57), true, -1, true)
	draw_circle(Vector2(-.7, -.85), radius * .88, tint.darkened(.12), true, -1, true)
	draw_circle(Vector2(-1.25, -1.50), radius * .65, tint.lightened(.23), true, -1, true)
	draw_circle(Vector2(-1.9, -2.15), radius * .34, tint.lightened(.75), true, -1, true)
	draw_arc(Vector2.ZERO, radius - 1.1, .18, 1.54, 12, Color(tint.lightened(.48), .71), 1.1, true)
	draw_set_transform(Vector2.ZERO)

func glyph(kind: String, p: Vector2, tint: Color, radius := 6.0) -> void:
	draw_set_transform(p, 0, Vector2.ONE * radius / 6.0)
	match kind:
		"triple":
			# Three balls: the shape of the effect, not just its colour.
			for spot in [Vector2(0, -3.2), Vector2(-3.7, 3.1), Vector2(3.7, 3.1)]:
				draw_circle(spot, 2.4, tint, true, -1, true)
				draw_circle(spot + Vector2(-.7, -.7), .8, Color(tint.lightened(.55), .9), true, -1, true)
		"storm":
			for i in range(6):
				draw_circle(Vector2.from_angle(i * TAU / 6.0 - PI / 2) * 4.1, 1.5, tint, true, -1, true)
			draw_circle(Vector2.ZERO, 1.4, tint, true, -1, true)
		"fire":
			shape([Vector2(-4, 4.6), Vector2(-4.4, .6), Vector2(-1.4, -2.4), Vector2(-.4, -5.4),
				Vector2(1.6, -1.6), Vector2(4.2, -3.6), Vector2(4.6, 2.2), Vector2(2.2, 5.4)], tint)
			shape([Vector2(-1.4, 4.2), Vector2(-1, 1.6), Vector2(1, 3.4), Vector2(1.8, 4.4)],
				Color(tint.lightened(.5), .85))
		"blast":
			sparkle(Vector2.ZERO, 7.2, tint)
			for angle in [.7, 2.25, 3.9, 5.4]:
				draw_circle(Vector2.from_angle(angle) * 5.2, .9, tint, true, -1, true)
		"wide":
			# Paddle bar with outward arrows.
			slab(Rect2(-3.4, 2.6, 6.8, 3.4), tint, 1)
			for side in [-1, 1]:
				line(Vector2(side * 4.6, 4.2), Vector2(side * 4.6, -2.6), tint, 1.5)
				draw_polyline(PackedVector2Array([Vector2(side * 2.4, -4.6),
					Vector2(side * 4.6, -2.4), Vector2(side * 2.4, -.2)]), tint, 1.4, true)
		"slow":
			# Hourglass reads faster than a clock at this size.
			draw_polyline(PackedVector2Array([Vector2(-4.4, -5), Vector2(4.4, -5)]), tint, 1.5, true)
			draw_polyline(PackedVector2Array([Vector2(-4.4, 5), Vector2(4.4, 5)]), tint, 1.5, true)
			shape([Vector2(-3.4, -4.4), Vector2(3.4, -4.4), Vector2(.5, 0), Vector2(3.4, 4.4),
				Vector2(-3.4, 4.4), Vector2(-.5, 0)], Color(tint, .55))
		"magnet":
			draw_arc(Vector2(0, -.1), 4.2, 0, PI, 12, tint, 2.3, true)
			for x in [-4.2, 4.2]:
				line(Vector2(x, -4.6), Vector2(x, 1), tint, 2.2)
			for x in [-4.2, 4.2]:
				line(Vector2(x - 1.4, 1), Vector2(x + 1.4, 1), Color("f7e6ea"), 1.2)
		"net":
			# Shield outline so it never reads as a grid of crates.
			draw_polyline(PackedVector2Array([Vector2(-4.8, -4.6), Vector2(4.8, -4.6),
				Vector2(4.4, 1.4), Vector2(0, 5.4), Vector2(-4.4, 1.4), Vector2(-4.8, -4.6)]),
				tint, 1.4, true)
			for y in [-2.2, .6]:
				line(Vector2(-3.4, y), Vector2(3.4, y), Color(tint, .8), 1)
			line(Vector2(0, -4.4), Vector2(0, 3.4), Color(tint, .8), 1)
		"gold":
			draw_circle(Vector2.ZERO, 4.4, tint, true, -1, true)
			draw_circle(Vector2(-1.2, -1.3), 2.2, Color(tint.lightened(.55), .9), true, -1, true)
			sparkle(Vector2(3.6, -3.6), 2.6, Color("fffbe4"))
		"rapid":
			for x in [-2.9, 2.9]:
				line(Vector2(x, -4.6), Vector2(x, 2.4), tint, 1.9)
				draw_polyline(PackedVector2Array([Vector2(x - 2.2, -.4), Vector2(x, -3.2),
					Vector2(x + 2.2, -.4)]), tint, 1.4, true)
				draw_circle(Vector2(x, 4.6), 1.0, tint, true, -1, true)
	draw_set_transform(Vector2.ZERO)
