extends Node2D

const BOARD_SIZE := Vector2(960,540)
const PALETTES := {
	"M01":["e6ebcd","b7ba91","aa8b62","d4b286","eed4a2","ddbd8c","fff0c9"],
	"M02":["e0e9cd","adb990","9f9275","c7b798","e5d8ba","d1c2a3","f6eccf"],
	"M03":["ede6ca","b9aa86","a88771","c7a286","e8ccb0","d6b295","f8e5cd"],
}
# x/y position and horizontal/vertical radii of each broad meadow wash.
const MEADOWS := {
	"M01":[Vector4(176,117,158,91),Vector4(549,239,207,133),Vector4(777,427,172,93),Vector4(227,438,173,78)],
	"M02":[Vector4(167,98,150,81),Vector4(735,138,215,115),Vector4(359,344,197,133),Vector4(756,445,157,76)],
	"M03":[Vector4(207,111,189,92),Vector4(713,153,212,124),Vector4(325,377,232,136),Vector4(759,438,152,79)]
}
const MEADOW_TONES := {
	"M01":[Color("c4d398"),Color("f4eed1"),Color("c9d6a1"),Color("c2ce9c")],
	"M02":[Color("bdcfa3"),Color("c2d4ad"),Color("edf0d4"),Color("b8c99d")],
	"M03":[Color("d0d2a0"),Color("f4ebcd"),Color("d1d0a0"),Color("c8cb9c")]
}
const WASH_POINTS := 34
const WIDTHS := [45.0,42.0,36.0]
var palette: Array[Color]=[]
var surface_id := ""
var centers := PackedVector2Array()
var edges := PackedVector2Array()
var locations: Array[Vector2i]=[]
var masks := PackedInt32Array()
var guard_pads := PackedVector2Array()

func setup(route: Dictionary, map_id: String) -> void:
	surface_id=map_id
	palette.clear()
	for hex in PALETTES[map_id]:palette.append(Color(hex))
	centers.clear()
	edges.clear()
	locations.clear()
	masks.clear()
	guard_pads.clear()
	for pad in route.pads:guard_pads.append(Vector2(pad[0],pad[1]))
	for key in route.masks:
		var coords: PackedStringArray=key.split(",")
		var cell := Vector2i(int(coords[0]),int(coords[1]))
		var point := Vector2(60,88)+Vector2(cell)*56.0
		var mask: int=route.masks[key]
		locations.append(cell)
		masks.append(mask)
		centers.append(point)
		# Every shared edge is drawn once, regardless of how many routes use it.
		if mask&2:edges.append_array(PackedVector2Array([point,point+Vector2(56,0)]))
		if mask&4:edges.append_array(PackedVector2Array([point,point+Vector2(0,56)]))
	queue_redraw()

func _draw() -> void:
	if palette.is_empty():return
	var frame := StyleBoxFlat.new()
	frame.bg_color=palette[0]
	frame.border_color=Color("8a7358")
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(21)
	draw_style_box(frame,Rect2(Vector2.ZERO,BOARD_SIZE))
	draw_meadow()
	var inset := StyleBoxFlat.new()
	inset.bg_color=Color.TRANSPARENT
	inset.border_color=Color(palette[1],.76)
	inset.set_border_width_all(1)
	inset.set_corner_radius_all(17)
	draw_style_box(inset,Rect2(Vector2(7,7),BOARD_SIZE-Vector2(14,14)))

	draw_road_band(49.0,palette[0].lerp(palette[1],.75),Vector2(0,3))
	for i in range(WIDTHS.size()):draw_road_band(WIDTHS[i],palette[i+2])
	for i in range(centers.size()):draw_surface_marks(i)

func draw_meadow() -> void:
	var washes: Array=MEADOWS[surface_id]
	var colors: Array=MEADOW_TONES[surface_id]
	for i in range(washes.size()):
		var shape: Vector4=washes[i]
		var center := Vector2(shape.x,shape.y)
		var span := Vector2(shape.z,shape.w)
		draw_meadow_wash(center,span,colors[i],float(i)*1.71)
	for i in range(washes.size()):
		var shape: Vector4=washes[i]
		draw_meadow_grain(Vector2(shape.x,shape.y),Vector2(shape.z,shape.w),i)

func draw_meadow_wash(center: Vector2, span: Vector2, tint: Color, phase: float) -> void:
	# Two nested rings make a soft edge without a texture or a per-frame shader.
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var available := Rect2(Vector2(14,13),BOARD_SIZE-Vector2(28,26))
	for i in range(WASH_POINTS):
		var angle := TAU*float(i)/WASH_POINTS
		var variation := 1.0+.12*sin(3.0*angle+phase)+.07*cos(5.0*angle-phase)
		var reach := Vector2(cos(angle),sin(angle))*span*variation
		outer.append((center+reach).clamp(available.position,available.end))
		inner.append((center+reach*.63).clamp(available.position,available.end))
	var fade := PackedColorArray([Color(tint,.52),Color(tint,.52),Color(tint,0.0),Color(tint,0.0)])
	var fill := PackedColorArray([Color(tint,.66),Color(tint,.52),Color(tint,.52)])
	for i in range(WASH_POINTS):
		var next := (i+1)%WASH_POINTS
		draw_polygon(PackedVector2Array([center,inner[i],inner[next]]),fill)
		draw_polygon(PackedVector2Array([inner[i],inner[next],outer[next],outer[i]]),fade)

func draw_meadow_grain(center: Vector2, span: Vector2, patch: int) -> void:
	var ink := palette[0].lerp(palette[1],.53)
	for i in range(13):
		var angle := float(i)*2.39996+patch
		var distance := .28+.055*float(i)
		var p := center+Vector2(cos(angle),sin(angle))*span*distance
		if not Rect2(20,20,920,500).has_point(p) or not meadow_grain_clear(p):continue
		var width := 3.5+float(i%3)
		draw_polyline(PackedVector2Array([p,p+Vector2(width*.45,-1.6),p+Vector2(width,-2.0)]),ink,1.15,true)
		if i%3!=0:draw_line(p+Vector2(5,3),p+Vector2(8,1.4),ink,1.0,true)

func meadow_grain_clear(p: Vector2) -> bool:
	for point in guard_pads:
		if point.distance_squared_to(p)<35*35:return false
	for i in range(0,edges.size(),2):
		var road := Geometry2D.get_closest_point_to_segment(p,edges[i],edges[i+1])
		if road.distance_squared_to(p)<36*36:return false
	return true

func draw_road_band(width: float, color: Color, offset: Vector2 = Vector2.ZERO) -> void:
	for i in range(0,edges.size(),2):
		draw_line(edges[i]+offset,edges[i+1]+offset,color,width,true)
	for point in centers:draw_circle(point+offset,width*.5,color,true,-1,true)

func draw_surface_marks(index: int) -> void:
	var center := centers[index]
	var mask := masks[index]
	var cell := locations[index]
	var pattern := posmod(cell.x*19+cell.y*37,11)
	var straight := mask in [5,10]
	var along := Vector2.DOWN if mask==5 else Vector2.RIGHT
	var across := along.orthogonal()
	# The center stays quiet for enemies and arrows. Ruts and set stones sit on the shoulders.
	if straight:
		for side in [-1,1]:
			var verge: Vector2= center+across*side*15.0
			var offset := float(posmod(pattern+side*3,11)-5)
			match surface_id:
				"M01":
					draw_line(verge+along*(-19.0+offset),verge+along*(13.0+offset),palette[5],1.4,true)
				"M02":
					draw_line(verge+along*(-15.0+offset),verge+along*(10.0+offset),palette[6],1.4,true)
				"M03":
					for joint in [-16.0,-3.0,10.0]:
						var seam: Vector2=verge+along*(joint+side*3.0)
						draw_line(seam-across*2.0,seam+across*2.0,palette[2],1.2,true)
			if surface_id=="M03" or posmod(pattern+side,2 if surface_id=="M02" else 4)!=0:continue
			for step in [-1,1]:
				var stone: Vector2= verge+along*(offset+step*5.0)
				var points := PackedVector2Array([stone-along*4-across*2,stone+along*3-across*3,stone+along*5+across*1,stone+along*2+across*3,stone-along*4+across*2])
				draw_colored_polygon(points,palette[5])
				draw_line(points[0],points[1],palette[6],1.1,true)
	for i in range(3):
		var point := center+Vector2(posmod(pattern*7+i*13,27)-13,posmod(pattern*3+i*11,25)-12)
		draw_line(point,point+Vector2(2+i,0.6),Color(palette[5],.55),1.2,true)
	if mask in [1,2,4,8]:
		var outward: Vector2={1:Vector2.DOWN,2:Vector2.LEFT,4:Vector2.UP,8:Vector2.RIGHT}[mask]
		var threshold := center+outward*8.0
		draw_line(threshold-outward.orthogonal()*15,threshold+outward.orthogonal()*15,palette[5],2,true)
		draw_line(threshold+outward*3-outward.orthogonal()*13,threshold+outward*3+outward.orthogonal()*13,palette[6],1.5,true)

