extends RefCounted
## Selected subjects painted into a single transparent 960x540 vista. Never
## interpret the entire overlay (including dirt, cloud shadows and paths) as a prop.
const KEY := "vista_patch"
const AREAS := {
	"s74_g001_intro_terrain": [
		# Seedling rows and two small clusters of daisies.
		[Vector2(0,0), Vector2(270,0), Vector2(417,38), Vector2(388,86),
			Vector2(327,130), Vector2(276,149), Vector2(0,162)],
		[Vector2(706,482), Vector2(759,478), Vector2(792,514), Vector2(769,540), Vector2(710,533)],
		[Vector2(814,477), Vector2(867,469), Vector2(914,511), Vector2(893,525), Vector2(815,492)],
	],
	"s74_g112_vista_terrain": [
		# Wheat and the lower pumpkin bed, excluding the threshing floor.
		[Vector2(0,0), Vector2(430,0), Vector2(266,84), Vector2(130,146), Vector2(48,161), Vector2(0,155)],
		[Vector2(0,457), Vector2(119,426), Vector2(221,462), Vector2(278,517), Vector2(278,540), Vector2(0,540)],
	],
	"s74_g252_vista_terrain": [
		# Mossy ledge and terraced stone steps, not the forest canopy wash.
		[Vector2(0,156), Vector2(85,174), Vector2(224,152), Vector2(340,118),
			Vector2(416,43), Vector2(430,0), Vector2(460,0), Vector2(443,59),
			Vector2(352,158), Vector2(213,199), Vector2(80,218), Vector2(0,214)],
		[Vector2(275,540), Vector2(306,501), Vector2(404,447), Vector2(472,437),
			Vector2(538,444), Vector2(640,493), Vector2(684,540)],
	]
}
const RADIUS := Vector2(84, 60)
var focus := Vector2.ZERO
var feedback
var mesh: ArrayMesh

func start(alias: String, point: Vector2, bounce, reduced: bool) -> bool:
	for area in AREAS.get(alias, []):
		if Geometry2D.is_point_in_polygon(point, PackedVector2Array(area)):
			if not bounce.start_flat(KEY, reduced):
				return false
			feedback = bounce
			focus = point
			return true
	return false

func clear() -> void:
	feedback = null
	mesh = null

static func _axis(center: float, radius: float, size: float) -> PackedFloat32Array:
	var axis := PackedFloat32Array([0.0])
	for i in range(-6, 7):
		var value := center + radius * float(i) / 6.0
		if value > 0.0 and value < size:
			axis.append(value)
	axis.append(size)
	return axis

func draw_active(surface: Node2D, texture: Texture2D, size: Vector2) -> bool:
	if feedback == null:
		return false
	if not feedback.flat_active(KEY):
		clear()
		return false
	# One continuous mesh replaces only the painted overlay while it bends.
	# The board edges and all pixels beyond the local ellipse stay fixed.
	# Do not draw a second copy: that would leave ghost crops on the grass.
	var shape: Vector2 = feedback.flat_scale(KEY)
	var glow: float = feedback.flat_brightness(KEY)
	var xs := _axis(focus.x, RADIUS.x, size.x)
	var ys := _axis(focus.y, RADIUS.y, size.y)
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for y in ys:
		for x in xs:
			var p := Vector2(x, y)
			var delta := p - focus
			var weight := 1.0 - smoothstep(0.18, 1.0, (delta / RADIUS).length())
			weight *= smoothstep(0.0, 16.0, minf(minf(x, size.x - x), minf(y, size.y - y)))
			var value := lerpf(1.0, glow, weight)
			colors.append(Color(value, value, value))
			uvs.append(p / size)
			vertices.append(p + (delta - Vector2(0, 22)) * (shape - Vector2.ONE) * weight)
			if x != size.x and y != size.y:
				var a := vertices.size() - 1
				var b := a + xs.size()
				indices.append_array(PackedInt32Array([a, b, a+1, a+1, b, b+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	surface.draw_mesh(mesh, texture)
	return true
