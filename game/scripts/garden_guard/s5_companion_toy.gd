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
	elif kind == "yarn":
		draw_set_transform(size * .5, angle, Vector2.ONE * unit)
		draw_circle(Vector2.ZERO, 16, OUTLINE, true, -1, true)
		draw_circle(Vector2.ZERO, 14.5, Color("bd817e"), true, -1, true)
		for y in [-4.0, 0.0, 4.0, 8.0]:
			draw_line(Vector2(-11, y + 3), Vector2(10, y - 6), Color("e6b0a1"), 1.6, true)
		draw_arc(Vector2(15, 14), 6, -.82, PI + .73, 12, OUTLINE, 1.5, true)
	elif kind == "feather":
		var feather := PackedVector2Array([Vector2(-1,9), Vector2(-7,-3), Vector2(-5,-14), Vector2(4,-20), Vector2(11,-19), Vector2(13,-9), Vector2(7,3)])
		draw_colored_polygon(feather, Color("aab68a"))
		feather.append(feather[0])
		draw_polyline(feather, OUTLINE, 1.4, true)
		draw_line(Vector2(-15,18), Vector2(9,-15), OUTLINE, 2.0, true)
		draw_line(Vector2(-1, 0), Vector2(-5,-7), Color("e7e0af"), 1.4, true)
	elif kind == "bubbles":
		draw_rect(Rect2(-9,-9,18,26), OUTLINE)
		draw_rect(Rect2(-7,-7,14,22), Color("86b3a7"))
		draw_rect(Rect2(-6,-14,12,6), Color("dfb973"))
		draw_circle(Vector2(8,-15), 5, Color("8fb9af"), false, 1.5, true)
		draw_circle(Vector2(-10,-17), 3, Color("8fb9af"), false, 1.2, true)
	elif kind == "music_box":
		draw_rect(Rect2(-18,-10,36,25), OUTLINE)
		draw_rect(Rect2(-16,-8,32,20), Color("c79165"))
		draw_rect(Rect2(-18,-11,36,6), Color("e6bc86"))
		draw_line(Vector2(-14, 1), Vector2(14, 1), Color("b28055"), 1.6, true)
		draw_circle(Vector2(0,4), 3, Color("f7d28a"), true, -1, true)
		draw_line(Vector2(8,-13), Vector2(8,-20), OUTLINE, 1.6, true)
		draw_line(Vector2(8,-20), Vector2(15,-20), OUTLINE, 1.6, true)
	elif kind == "chair":
		draw_arc(Vector2(0, 3), 18, .37, PI - .37, 20, OUTLINE, 2.9, true)
		draw_polyline(PackedVector2Array([Vector2(-12,-17), Vector2(-9,5), Vector2(10,5), Vector2(9,17)]), OUTLINE, 4, true)
		draw_line(Vector2(-7,6), Vector2(-7,16), OUTLINE, 3, true)
		draw_line(Vector2(-7,2), Vector2(10,2), Color("cf9769"), 4, true)
	elif kind == "m18_toy_muyu":
		draw_set_transform(size * .5, sin(angle) * 0.14, Vector2.ONE * unit)
		draw_circle(Vector2(0, 4), 16.0, OUTLINE, true, -1, true)
		draw_circle(Vector2(0, 4), 14.0, Color("d48835"), true, -1, true)
		draw_circle(Vector2(-4, -1), 6.5, Color("ffd17a", 0.65), true, -1, true)
		draw_rect(Rect2(1, 2, 13, 4), Color("4a2511"))
		draw_circle(Vector2(1, 4), 3.6, Color("4a2511"), true, -1, true)
		draw_line(Vector2(-15, -14), Vector2(4, -12), OUTLINE, 3.6, true)
		draw_line(Vector2(-15, -14), Vector2(4, -12), Color("e8b468"), 2.0, true)
		draw_circle(Vector2(6, -12), 5.0, OUTLINE, true, -1, true)
		draw_circle(Vector2(6, -12), 3.6, Color("fff0c2"), true, -1, true)
	elif kind == "m18_furn_box":
		draw_rect(Rect2(-18, -10, 36, 26), OUTLINE)
		draw_rect(Rect2(-16, -8, 32, 22), Color("d4a068"))
		draw_rect(Rect2(-18, -14, 36, 6), Color("e6b882"))
		draw_rect(Rect2(-4, -8, 8, 22), Color("b8834a"))
		draw_circle(Vector2(-6, -2), 2.5, Color("241715"), true, -1, true)
		draw_circle(Vector2(6, -2), 2.5, Color("241715"), true, -1, true)
