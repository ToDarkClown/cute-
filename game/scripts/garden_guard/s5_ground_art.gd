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

