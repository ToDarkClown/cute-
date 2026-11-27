extends Control

var ink := Color("f8e4a4")
var front_star := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var unit := minf(size.x,size.y) / 100.0
	draw_set_transform(size * 0.5,0.0,Vector2.ONE * unit)
	if front_star > 0:
		_draw_front()
		return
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

func _draw_front() -> void:
	var line := Color(ink, 0.34)
	draw_arc(Vector2.ZERO, 42.0, 0.0, TAU, 96, line, 0.55, true)
	draw_arc(Vector2.ZERO, 45.0, 0.0, TAU, 96, Color(ink, 0.20), 0.42, true)
	if front_star == 1:
		for side in [-1.0, 1.0]:
			_draw_diamond(Vector2(0.0, side * 45.0), 1.7, line)
		return
	if front_star == 2:
		for side in [-1.0, 1.0]:
			for i in 5:
				var angle := PI * (0.23 + i * 0.133)
				var pos := Vector2(side * sin(angle), cos(angle)) * 45.0
				var dir := Vector2(side * sin(angle + 0.48), cos(angle + 0.48))
				var stem := pos - dir * 1.3
				var tip := pos + dir * 4.5
				var across := dir.orthogonal() * 1.1
				draw_colored_polygon(PackedVector2Array([stem, pos + across, tip, pos - across]), line)
		return

	draw_arc(Vector2.ZERO, 37.0, 0.0, TAU, 80, Color(ink, 0.24), 0.5, true)
	var count := 8 if front_star < 5 else 12
	var ring := PackedVector2Array()
	for i in count:
		var dir := Vector2.UP.rotated(TAU * float(i) / float(count))
		ring.append(dir * 42.0)
		_draw_diamond(dir * 45.0, 2.4 if i % 2 == 0 else 1.35, line)
		if front_star == 5:
			draw_line(dir * 34.0, dir * 48.0, Color(ink, 0.20), 0.5, true)
	ring.append(ring[0])
	if front_star >= 4:
		draw_polyline(ring, Color(ink, 0.28), 0.52, true)

func _draw_diamond(at: Vector2, radius: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		at + Vector2.UP * radius, at + Vector2.RIGHT * radius * 0.66,
		at + Vector2.DOWN * radius, at + Vector2.LEFT * radius * 0.66]), tint)
