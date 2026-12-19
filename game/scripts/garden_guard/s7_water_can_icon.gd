extends Control
## A small enamel watering can, drawn at UI resolution like the other toy icons.
const INK:=Color("#694f3e")
const ENAMEL:=Color("#8db4a1")
const LIGHT:=Color("#bad2b4")
const SHADE:=Color("#689385")
const BRASS:=Color("#dfb079")

func fill(points: PackedVector2Array, tint: Color, width: float=1.8) -> void:
	draw_colored_polygon(points,tint)
	var edge:=points.duplicate()
	edge.append(points[0])
	draw_polyline(edge,INK,width,true)

func _draw() -> void:
	var unit:=minf(size.x/90.0,size.y/66.0)
	if unit<=0.0:return
	draw_set_transform((size-Vector2(90,66)*unit)*.5,0.0,Vector2.ONE*unit)
	# Arched handle behind the can, then a tapered spout with a brass rose.
	var handle:=PackedVector2Array([Vector2(52,21),Vector2(59,14),Vector2(66,13),Vector2(72,16),Vector2(76,22),Vector2(77,29),Vector2(75,35),Vector2(70,40),Vector2(62,43)])
	draw_polyline(handle,INK,6.0,true)
	draw_polyline(handle,BRASS,2.9,true)
	fill(PackedVector2Array([Vector2(39,34),Vector2(31,46),Vector2(14,33),Vector2(11,27),Vector2(16,24),Vector2(30,35)]),ENAMEL)
	fill(PackedVector2Array([Vector2(8,22),Vector2(14,16),Vector2(18,17),Vector2(20,20),Vector2(12,29),Vector2(9,28)]),BRASS,1.6)
	for p in [Vector2(12,23),Vector2(15,20)]:draw_circle(p,.9,INK,true,-1,true)
	var body:=PackedVector2Array([Vector2(32,24),Vector2(38,21),Vector2(55,20),Vector2(62,23),Vector2(65,44),Vector2(63,49),Vector2(56,52),Vector2(38,53),Vector2(32,50),Vector2(29,45)])
	fill(body,ENAMEL)
	draw_polyline(PackedVector2Array([Vector2(32,43),Vector2(35,47),Vector2(40,49),Vector2(54,48),Vector2(61,45)]),SHADE,3.0,true)
	draw_polyline(PackedVector2Array([Vector2(35,29),Vector2(35,36)]),LIGHT,3,true)
	fill(PackedVector2Array([Vector2(31,24),Vector2(37,20),Vector2(52,18),Vector2(59,20),Vector2(62,23),Vector2(56,25),Vector2(40,27),Vector2(33,27)]),LIGHT,1.5)
	draw_line(Vector2(39,23),Vector2(54,21),SHADE,2.0,true)
	# Stamped leaf and two droplets keep its purpose legible even when small.
	fill(PackedVector2Array([Vector2(45,40),Vector2(44,36),Vector2(47,32),Vector2(54,30),Vector2(52,36),Vector2(49,39)]),Color("#f0d68e"),1.1)
	draw_line(Vector2(43,42),Vector2(50,35),INK,1.2,true)
	for p in [Vector2(7,32),Vector2(3,39)]:
		draw_line(p,p+Vector2(-1.5,3),Color("#76a9b7"),2.4,true)
