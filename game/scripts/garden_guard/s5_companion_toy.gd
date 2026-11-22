extends Control
## Shared illustrations for the shop, toy cards, and the active toy.

const OUTLINE = Color("76513b")
const VANES = [Color("d8796b"), Color("eeb966"), Color("84a36e"), Color("82aba4")]
var kind := ""
var angle := 0.0

func _draw() -> void:
	var unit := minf(minf(size.x, size.y), 124.0) / 48.0
	if unit <= 0.0:
		return
	draw_set_transform(size * .5, 0, Vector2.ONE * unit)
	if kind == "bell_ball":
		draw_set_transform(size * .5, angle, Vector2.ONE * unit)
		draw_circle(Vector2.ZERO, 17, OUTLINE, true, -1, true)
		draw_circle(Vector2.ZERO, 15, Color("e9ad58"), true, -1, true)
		draw_circle(Vector2(-5, -5), 7, Color("f9cc78"), true, -1, true)
		draw_arc(Vector2.ZERO, 11, .28, PI - .28, 18, Color("fff0bf"), 2.5, true)
		draw_line(Vector2(-5, 3), Vector2(5, 3), OUTLINE, 2.5, true)
		draw_circle(Vector2(0, 5), 2, OUTLINE, true, -1, true)
	elif kind == "pinwheel":
		draw_line(Vector2(0, -4), Vector2(0, 22), OUTLINE, 4.0, true)
		draw_line(Vector2(0, -4), Vector2(0, 22), Color("d5a276"), 2.0, true)
		for i in range(4):
			draw_set_transform(size * .5 + Vector2(0, -4 * unit), angle + i * TAU / 4.0, Vector2.ONE * unit)
			var vane := PackedVector2Array([Vector2.ZERO, Vector2(-7, -17), Vector2(8, -15), Vector2(10, -5)])
			draw_colored_polygon(vane, VANES[i])
			vane.append(Vector2.ZERO)
			draw_polyline(vane, OUTLINE, 1.2, true)
		draw_set_transform(size * .5 + Vector2(0, -4 * unit), 0, Vector2.ONE * unit)
		draw_circle(Vector2.ZERO, 3, OUTLINE, true, -1, true)
		draw_circle(Vector2.ZERO, 1.8, Color("fff1bb"), true, -1, true)
