extends RefCounted

const SOIL_EDGE := Color("9a8968")
const SHADE := Color("a8a983")
const PAD_TOP := Color("d6c699")
const PAD_LIGHT := Color("efdfb3")
const MOSS := Color("aab886")

static func oval(canvas: CanvasItem, at: Vector2, radii: Vector2, tint: Color) -> void:
	canvas.draw_set_transform(at,0.0,radii/radii.x)
	canvas.draw_circle(Vector2.ZERO,radii.x,tint,true,-1,true)
	canvas.draw_set_transform(Vector2.ZERO)

static func route_entry(canvas: CanvasItem, point: Vector2, direction: Vector2, strength: float, scale: float = 1.0) -> void:
	var side := direction.orthogonal()
	var ink := Color("a6876a").lerp(Color("9e4b2e"), strength)
	var halo := Color("f7e5c8").lerp(Color("fff3b7"), strength)
	if strength > 0.0:
		oval(canvas, point, Vector2(21,18)*scale, Color("f8ce72", strength*.52))
	for offset: float in [-5.0, 9.0]:
		var tip := point + direction * offset * scale
		var left := tip + (side * 8.0 - direction * 8.0) * scale
		var right := tip - (side * 8.0 + direction * 8.0) * scale
		var mark := PackedVector2Array([left, tip, right])
		canvas.draw_polyline(mark, halo, (5.0+strength) * scale, true)
		canvas.draw_polyline(mark, ink, 2.8 * scale, true)

static func granary(canvas: CanvasItem, point: Vector2, ground: Color, shadow: Color, scale: float) -> void:
	oval(canvas, point + Vector2(5, 6)*scale, Vector2(47, 16)*scale, Color(shadow, .40))
	oval(canvas, point + Vector2(2, 3)*scale, Vector2(43, 11)*scale, Color("78644d", .27))
	canvas.draw_set_transform(point, 0.0, Vector2.ONE*scale)
	var timber := Color("80604c")
	var stone := Color("a89379")
	var stone_top := Color("d3c2a1").lerp(ground, .22)
	facet(canvas, [Vector2(-33,-5), Vector2(22,-2), Vector2(42,-12), Vector2(40,-3),
		Vector2(22,7), Vector2(-32,3)], stone, timber)
	facet(canvas, [Vector2(-34,-11), Vector2(-14,-18), Vector2(42,-13), Vector2(22,-2),
		Vector2(-33,-5)], stone_top, timber)
	facet(canvas, [Vector2(21,-35), Vector2(37,-38), Vector2(37,-13), Vector2(22,-5)],
		Color("bd9873"), timber)
	facet(canvas, [Vector2(-31,-33), Vector2(-5,-51), Vector2(23,-33), Vector2(22,-5),
		Vector2(-30,-8)], Color("e9c89b"), timber)
	# Plaster and beams follow the front and side planes separately.
	for y in [-22, -15]:
		canvas.draw_line(Vector2(-26,y), Vector2(19,y+2), Color("c49b76"), 1.1, true)
		canvas.draw_line(Vector2(24,y+1), Vector2(34,y-4), Color("a47d5e"), 1.1, true)
	canvas.draw_line(Vector2(-28,-31), Vector2(-28,-9), timber, 3.0, true)
	canvas.draw_line(Vector2(20,-31), Vector2(20,-7), timber, 3.0, true)
	facet(canvas, [Vector2(-14,-8), Vector2(-14,-23), Vector2(-10,-27), Vector2(2,-27),
		Vector2(7,-22), Vector2(7,-6)], Color("987056"), Color("6f5141"))
	canvas.draw_line(Vector2(-4,-25), Vector2(-4,-8), Color("b88d67"), 1.2, true)
	canvas.draw_circle(Vector2(2,-16), 1.3, Color("efd3a3"), true, -1, true)
	facet(canvas, [Vector2(-16,-8), Vector2(8,-7), Vector2(10,-3), Vector2(-19,-4)],
		stone_top, stone)
	# Clay tiles catch the light on the wide plane and darken under the eave.
	var roof_ink := Color("80594b")
	facet(canvas, [Vector2(-39,-33), Vector2(-6,-60), Vector2(15,-66), Vector2(43,-43),
		Vector2(25,-29)], Color("a57461"), roof_ink)
	facet(canvas, [Vector2(-39,-33), Vector2(-6,-60), Vector2(24,-35), Vector2(25,-29)],
		Color("c18a6c"), roof_ink)
	facet(canvas, [Vector2(-6,-60), Vector2(15,-66), Vector2(43,-43), Vector2(24,-35)],
		Color("cf9b7b"), roof_ink)
	for row in [.30, .57, .81]:
		var near := Vector2(-6,-60).lerp(Vector2(24,-35), row)
		var far := Vector2(15,-66).lerp(Vector2(43,-43), row)
		canvas.draw_line(near, far, Color("ab765f"), 1.3, true)
		var joint := near.lerp(far, .37 if row < .5 else .63)
		canvas.draw_line(joint, joint + Vector2(4,3), Color("ab765f"), 1.3, true)
	canvas.draw_line(Vector2(-36,-34), Vector2(-6,-58), Color("e0ad88"), 2.0, true)
	canvas.draw_line(Vector2(-5,-60), Vector2(15,-66), Color("e0ad88"), 2.0, true)
	canvas.draw_line(Vector2(25,-29), Vector2(43,-42), roof_ink, 2.0, true)
	# A small shutter and a sack make the building read as a storehouse.
	canvas.draw_rect(Rect2(-11,-39,12,7), Color("795a47"))
	canvas.draw_line(Vector2(-5,-39), Vector2(-5,-33), Color("c29771"), 1.1, true)
	canvas.draw_line(Vector2(-13,-32), Vector2(3,-32), Color("b18461"), 2.0, true)
	canvas.draw_set_transform(Vector2.ZERO)
	oval(canvas, point + Vector2(27,3)*scale, Vector2(7,4)*scale, Color("93795b", .45))
	oval(canvas, point + Vector2(29,-1)*scale, Vector2(6.5,7)*scale, Color("9c825f"))
	oval(canvas, point + Vector2(28,-2)*scale, Vector2(5,5.5)*scale, Color("d9bd89"))
	canvas.draw_line(point + Vector2(27,-8)*scale, point + Vector2(31,-8)*scale, timber, 1.5*scale, true)

static func facet(canvas: CanvasItem, points: PackedVector2Array, fill: Color, edge: Color) -> void:
	canvas.draw_colored_polygon(points, fill)
	var outline := points.duplicate()
	outline.append(points[0])
	canvas.draw_polyline(outline, edge, 1.45, true)

static func pad(canvas: CanvasItem, p: Vector2, raised: bool, selected: bool) -> void:
	if raised:
		oval(canvas,p+Vector2(2,8),Vector2(27,15),SHADE)
		oval(canvas,p+Vector2(0,7),Vector2(26,16),SOIL_EDGE)
		oval(canvas,p+Vector2(0,2),Vector2(26,13),PAD_TOP)
		oval(canvas,p+Vector2(-1,-3),Vector2(22,10),Color("e4d6ac"))
		for x in [-15,0,15]:
			oval(canvas,p+Vector2(x,14-abs(x)*.19),Vector2(6,3),Color("b6a382"))
		# A double cut on the front rim identifies the elevated pad.
		for y in [12,17]:
			canvas.draw_polyline(PackedVector2Array([p+Vector2(-4,y),p+Vector2(0,y-3),p+Vector2(4,y)]),Color("f7e5bd"),1.3,true)
	else:
		oval(canvas,p+Vector2(1,3),Vector2(28,16),Color("bdc397"))
		oval(canvas,p+Vector2(0,1),Vector2(25,14),Color("aaa77d"))
		oval(canvas,p,Vector2(24,12.5),Color("d0d3a4"))
		oval(canvas,p+Vector2(-2,-1.5),Vector2(19,9),Color("dbdeb1"))
	canvas.draw_line(p+Vector2(-17,-5),p+Vector2(-10,-9),PAD_LIGHT,1.4,true)
	if selected:
		canvas.draw_set_transform(p,0.0,Vector2(1,.64))
		canvas.draw_arc(Vector2.ZERO,31,0,TAU,48,Color("507559"),2.6,true)
		canvas.draw_set_transform(Vector2.ZERO)

# Extract the shoreline silhouette from the wet cells, then layer bank, shallows
# and glints over it. This follows the shoreline/animation split in Blobsmith.
static func wetland(canvas: CanvasItem, points: Array[Vector2], clock: float) -> void:
	for layer in range(3):
		var radii := [Vector2(28,15),Vector2(26,13),Vector2(21,9)][layer] as Vector2
		var tint := [Color("9b906e"),Color("a5bda7"),Color("89ab9d")][layer] as Color
		for point in points:
			for delta in [Vector2(56,0),Vector2(0,56)]:
				if point+delta in points:
					canvas.draw_line(point,point+delta,tint,radii.y*1.4 if delta.x>0 else radii.x*1.2,true)
		for point in points:oval(canvas,point,radii,tint)
	for i in range(points.size()):
		var p := points[i]
		for j in range(2):
			var x := sin(clock*1.25+i*.7+j*1.9)*3.0
			var at := p+Vector2(x+j*7-9,j*6-4)
			canvas.draw_polyline(PackedVector2Array([at,at+Vector2(5,-1),at+Vector2(11,0)]),Color("e0e9cc"),1.4,true)
		oval(canvas,p+Vector2(-17,10),Vector2(5,2.5),Color("c7b691"))
		oval(canvas,p+Vector2(18,-9),Vector2(3.6,2.0),Color("ded0ac"))

static func verge(canvas: CanvasItem, p: Vector2, style: int, ground: Color) -> void:
	# Each vignette shares one low patch of moss and has a single visual focus.
	var moss := ground.lerp(MOSS,.30)
	oval(canvas,p+Vector2(-8,5),Vector2(21,8),moss)
	oval(canvas,p+Vector2(9,3),Vector2(19,7),moss)
	if style==0:
		for i in range(3):
			var at := p+Vector2(i*10-11,sin(i*2.0)*3)
			var scale := 1.0 if i==1 else .67
			oval(canvas,at+Vector2(1,3),Vector2(8,4)*scale,Color("a3a889"))
			oval(canvas,at,Vector2(7,4)*scale,Color("c4b795"))
			canvas.draw_line(at+Vector2(-4,-1)*scale,at+Vector2(1,-3)*scale,Color("e5d9b7"),1.4,true)
		return
	for i in range(5):
		var foot := p+Vector2(i*7-14,sin(i*1.8)*2)
		var top := foot+Vector2(float(i-2)*1.3,-6.0-float((i+style)%3)*4.0)
		canvas.draw_line(foot,top,Color("8f9e72"),1.65,true)
		if style==2 and i%2==0:
			canvas.draw_circle(top,2.8,Color("ebd5a1") if i==2 else Color("dcb19a"),true,-1,true)
			canvas.draw_circle(top,.85,Color("a78261"),true,-1,true)

