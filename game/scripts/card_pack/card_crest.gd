extends Control

var ink := Color("f8e4a4")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var unit := minf(size.x,size.y) / 100.0
	draw_set_transform(size * 0.5,0.0,Vector2.ONE * unit)
	draw_arc(Vector2.ZERO,45.0,0.0,TAU,80,Color(ink,0.48),1.2,true)
	draw_arc(Vector2.ZERO,39.0,0.0,TAU,72,Color(ink,0.32),1.0,true)
	var root := PackedVector2Array([Vector2(-17,-9),Vector2(-10,-15),Vector2(4,-13),Vector2(14,-6),
		Vector2(14,3),Vector2(5,17),Vector2(-9,30),Vector2(-16,35),Vector2(-20,27),Vector2(-22,9),Vector2(-21,-2)])
	draw_colored_polygon(root,ink)
	root.append(root[0])
	draw_polyline(root,ink,1.4,true)
	for line in [[Vector2(-22,5),Vector2(-11,9)],[Vector2(-20,16),Vector2(-13,19)],[Vector2(10,7),Vector2(4,5)]]:
		draw_line(line[0],line[1],Color("564929"),2.0,true)
	for leaf in [
		[Vector2(1,-14),Vector2(-9,-22),Vector2(-10,-33),Vector2(1,-29),Vector2(5,-19)],
		[Vector2(6,-15),Vector2(7,-28),Vector2(20,-35),Vector2(18,-25),Vector2(12,-15)],
		[Vector2(11,-13),Vector2(22,-23),Vector2(30,-20),Vector2(26,-14),Vector2(15,-9)]
	]:
		draw_colored_polygon(PackedVector2Array(leaf),ink)
