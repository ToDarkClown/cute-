extends RefCounted
## G150/G200 share the original left-facing 512x384 idle/cast cut and pivot.
## Distance and direction come from the moving view; no clock or model writes.
const STEP_AUTUMN := 22.0
const STEP_FOREST := 16.0
const BEATS_AUTUMN := [0.0,.5]
const BEATS_FOREST := [0.0,.5,.085] # far fore, near fore, trailing hind
# Band edges enclose the painted soles. Keep leg, heel and toe together;
# transfer strain to the soft belly instead of rubber-stretching each foot.
const X_AUTUMN := [0,48,132,193,245,292,356,425,512]
const X_FOREST := [0,52,106,176,246,315,371,454,512]
const Y := [0,90,203,255,283,305,325,343,363,384]
const AUTUMN_LOAD := [0,0,0,0,.19,.48,.78,1,1,1]
const FOREST_LOAD := [0,0,0,0,.04,.23,.61,1,1,1]
static var _uv := {}
static var _triangles := PackedInt32Array()

static func foot_offsets(id: String, distance: float, tangent: Vector2, walking: bool) -> PackedVector2Array:
	var autumn := id=="G150"
	var beats := BEATS_AUTUMN if autumn else BEATS_FOREST
	var cycle := STEP_AUTUMN if autumn else STEP_FOREST
	var stance := .54 if autumn else .56
	var offsets := PackedVector2Array()
	for phase in beats:
		if not walking:
			offsets.append(Vector2.ZERO)
			continue
		var t := fposmod(distance/cycle+float(phase),1.0)
		# Exact inverse travel in stance, then a rounded recovery on the same axis.
		var swing := maxf(0.0,(t-stance)/(1.0-stance))
		var slide := (.5*stance-t+smoothstep(0.0,1.0,swing))*cycle
		var lift := sin(PI*swing)
		var sole := (1.25 if autumn else .8)-(3.1 if autumn else 2.25)*lift*lift
		offsets.append(tangent*slide+Vector2(0,sole))
	return offsets

static func _prepare(id: String, columns: Array) -> void:
	var points := PackedVector2Array()
	var build := _triangles.is_empty()
	var width := columns.size()
	for y in Y:
		for x in columns:
			var i := points.size()
			points.append(Vector2(x/512.0,y/384.0))
			if build and x>0 and y>0:
				_triangles.append_array(PackedInt32Array([i-width-1,i-width,i-1,i-1,i-width,i]))
	_uv[id]=points

static func draw_walk(view: Node2D, id: String, texture: Texture2D, rect: Rect2, tint: Color, distance: float, tangent: Vector2, walking: bool) -> void:
	if not walking:
		view.draw_texture_rect(texture,rect,false,tint)
		return
	var autumn := id=="G150"
	var columns := X_AUTUMN if autumn else X_FOREST
	var loads := AUTUMN_LOAD if autumn else FOREST_LOAD
	if not _uv.has(id):
		_prepare(id,columns)
	var uv: PackedVector2Array = _uv[id]
	var feet := foot_offsets(id,distance,tangent,true)
	var angle := TAU*fposmod(distance/(STEP_AUTUMN if autumn else STEP_FOREST),1.0)
	var weight_shift := sin(angle)
	var body := Vector2((1.0 if autumn else .35)*weight_shift,-(1.10 if autumn else .56)*weight_shift*weight_shift)
	var belly := body-Vector2(0,1.8 if autumn else .92)
	var bands: Array
	if autumn:
		bands=[body,body,feet[0],feet[0],belly,feet[1],feet[1],body,body]
	else:
		bands=[feet[0],feet[0],feet[0],feet[1],feet[1],belly,feet[2],feet[2],feet[2]]
	var vertices := PackedVector2Array()
	var sway := sin(angle-.85)
	for r in Y.size():
		for c in columns.size():
			var coord := uv[vertices.size()]
			var delta := body.lerp(bands[c],loads[r])
			# A delayed rustle at the crown, not a rocking face or hinged shell.
			if autumn and r<2:
				delta.x += sway*(1.2 if r==0 else .68)*coord.x
			vertices.append(rect.position+coord*rect.size+delta)
	RenderingServer.canvas_item_add_triangle_array(view.get_canvas_item(),_triangles,vertices,
		PackedColorArray([tint]),uv,PackedInt32Array(),PackedFloat32Array(),texture.get_rid())
