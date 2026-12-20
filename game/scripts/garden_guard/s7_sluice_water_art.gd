extends RefCounted
## G038 r5 only. Renderer for the actual drain trace and the two authored wet
## cells. Never supplies hit areas, path geometry, status, timing or targeting.

const POOL_PATH: String = "res://assets/garden_guard_s7_4/special_pilots/sluice_shallow_water.png"
const POOL_EXTENT := Vector2(118.0, 29.0)
const BANDS := [-1.43, -1.04, -0.76, -0.39, 0.17, 0.61, 0.92, 1.28]
const CADENCE := [21.0, 76.0, 132.0, 181.0, 247.0, 300.0, 377.0, 425.0, 490.0, 568.0, 641.0, 694.0, 773.0, 812.0, 889.0, 946.0, 1024.0]
static var _pool_art: Texture2D
static var _checked := false
static var _canals: Dictionary = {}

static func surface(canvas: Node2D, center: Vector2) -> void:
	if not _checked:
		_checked = true
		if ResourceLoader.exists(POOL_PATH):
			_pool_art = load(POOL_PATH) as Texture2D
	if _pool_art != null:
		canvas.draw_texture_rect(_pool_art, Rect2(center - POOL_EXTENT * 0.5, POOL_EXTENT), false, Color(1.0,1.0,1.0,0.93))
		return
	# Graceful pre-import case, not a second wetland. Feather into the tan path.
	var outer := PackedVector2Array()
	for i in range(24):
		var a := TAU * float(i) / 24.0
		var r := Vector2(cos(a)*56.0,sin(a)*13.0) * (1.0 + 0.08*sin(a*3.0) + 0.05*cos(a*5.0))
		outer.append(center + r)
	var edge := Color(0.52,0.60,0.47,0.0)
	for i in outer.size():
		var j := (i+1)%outer.size()
		canvas.draw_polygon(PackedVector2Array([center,outer[i],outer[j]]),
				PackedColorArray([Color(0.49,0.68,0.60,0.65),edge,edge]))

static func current(canvas: Node2D, path: Array, fork: Vector2, center: Vector2, lane: int, t: float, paint_legacy_pool_sparkles: bool = true) -> void:
	var saved: Dictionary = _canals.get(lane,{})
	if saved.is_empty() or (not is_same(saved.path,path) and saved.path != path) or saved.center != center or saved.fork != fork:
		saved = {"path":path,"center":center,"fork":fork,"data":_channel(path,fork,center,lane)}
		_canals[lane] = saved
	var channel: Dictionary = saved.data
	if channel.is_empty():
		return
	canvas.draw_mesh(channel.mesh,null)
	var trace: PackedVector2Array = channel.trace
	var length := float(channel.length)
	# Uneven spacing and gentle transverse curves, not animated white dashes.
	for i in CADENCE.size():
		var drift := 0.5 if t <= 0.0 else fposmod(t*8.8 + float(i)*6.3,26.0) / 26.0
		var reach := float(CADENCE[i]) + (drift-0.5)*26.0
		if reach < 13.0 or reach > length - 30.0:
			continue
		var mid := clampi(roundi(reach / 4.0),1,trace.size()-2)
		var point := trace[mid]
		var flow := trace[mid-1].direction_to(trace[mid+1])
		var bank := flow.orthogonal()
		var blend := _pool_blend(point,center,lane)
		if blend > 0.37:
			continue
		var L := 3.4 + float(i%3)*1.08
		var bank_side := -1.0 if i%3==0 else 1.0
		var lift := 1.3 + 0.48 * sin(float(i) * 1.7 + t*0.93)
		var top := point + bank*bank_side*lift
		var alpha := (0.29 + 0.06 * sin(float(i)*1.63)) * sin(drift*PI)
		canvas.draw_polyline(PackedVector2Array([top-flow*L-bank*0.64,top-flow*L*0.19-bank*0.9,top+flow*L*0.43,top+flow*L+bank*0.47]),
				Color(0.87,0.94,0.74,alpha),1.15,true)
	if paint_legacy_pool_sparkles and center.x >= 0.0:
		_shallows(canvas,center,lane,t)

static func _channel(path: Array, fork: Vector2, center: Vector2, lane: int) -> Dictionary:
	var knots := PackedVector2Array()
	var start := false
	for k: Array in path:
		var p := Vector2(k[0],k[1])
		if p == fork:
			start = true
		if start:
			knots.append(p+Vector2(0,13.0))
	if knots.size() < 2:
		return {}
	var smooth := PackedVector2Array([knots[0]])
	for i in range(1,knots.size()-1):
		var p := knots[i]
		var reach := minf(14.0,minf(p.distance_to(knots[i-1]),p.distance_to(knots[i+1]))*0.45)
		var a := p + p.direction_to(knots[i-1])*reach
		var z := p + p.direction_to(knots[i+1])*reach
		smooth.append(a)
		for j in range(1,7):
			var f := float(j)/6.0
			smooth.append(a.lerp(p,f).lerp(p.lerp(z,f),f))
	smooth.append(knots[-1]-knots[-2].direction_to(knots[-1])*37.0)
	var trace := PackedVector2Array([smooth[0]])
	var reached := 0.0
	var step := 4.0
	for i in range(1,smooth.size()):
		var a := smooth[i-1]
		var length := a.distance_to(smooth[i])
		var d := a.direction_to(smooth[i])
		while step < reached + length:
			trace.append(a + d * (step - reached))
			step += 4.0
		reached += length
	trace.append(smooth[-1])
	var vertices := PackedVector2Array()
	var tint := PackedColorArray()
	var indices := PackedInt32Array()
	var ink: Array[Color] = [
		Color("79865c00"),Color("87936a46"),Color("7d9e8194"),Color("7ab2a492"),
		Color("9ccbb992"),Color("84af9e95"),Color("72897145"),Color("75896300")
	]
	for i in range(trace.size()):
		var p := trace[i]
		var flow := trace[maxi(0,i-1)].direction_to(trace[mini(trace.size()-1,i+1)])
		if flow == Vector2.ZERO:
			flow = Vector2.RIGHT
		var ortho := flow.orthogonal()
		var distance := float(i)*4.0
		var tails := smoothstep(0.0,18.0,distance)*(1.0-smoothstep(reached-26.0,reached,distance))
		var blend := _pool_blend(p,center,lane)
		var width := (5.0+0.77*sin(i*0.20)+0.51*cos(i*0.077))*(0.45+0.55*tails)
		var wiggle := (sin(i*.21)*0.69 + sin(i*.048)*0.91) * tails
		for j in BANDS.size():
			var signed := float(BANDS[j])
			vertices.append(p+ortho*(width*signed+wiggle))
			var wet := ink[j]
			var reflected := sin(float(i)*0.119 + float(j)*0.61)*0.023
			var strength := wet.a*tails*(1.0-0.96*blend)
			tint.append(Color(wet.r+reflected,wet.g+reflected,wet.b+reflected,strength))
			if i > 0 and j > 0:
				var k := vertices.size()-1
				var row := BANDS.size()
				indices.append_array(PackedInt32Array([k, k-row, k-row-1, k, k-row-1, k-1]))
	var geometry := []
	geometry.resize(Mesh.ARRAY_MAX)
	geometry[Mesh.ARRAY_VERTEX] = vertices
	geometry[Mesh.ARRAY_COLOR] = tint
	geometry[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,geometry)
	return {"mesh":mesh,"trace":trace,"length":reached}

static func _pool_blend(p: Vector2, center: Vector2, lane: int) -> float:
	if lane != 1 or center.x < 0.0:
		return 0.0
	var delta := (p-center) / Vector2(64.0,24.0)
	return (1.0-smoothstep(0.44,0.97,delta.length()))

static func _shallows(c: Node2D, center: Vector2, lane: int, t: float) -> void:
	for i in range(3):
		var seed := float(i)*1.86
		var move := sin(t*0.73+seed)*1.25
		var base := center+Vector2(-29.0+float(i)*24.0 + move, [2.5,-2.0,3.0][i])
		var v := 5.2 + float(i%2)*1.7
		var alpha := (0.12 if lane==0 else 0.19) + 0.044*sin(t*0.68+seed)
		c.draw_polyline(PackedVector2Array([base+Vector2(-v,0.8),base+Vector2(-v*0.4,-0.55),base+Vector2(v*0.36,-0.14),base+Vector2(v,1.1)]),Color(0.89,0.94,0.80,alpha),1.15,true)
