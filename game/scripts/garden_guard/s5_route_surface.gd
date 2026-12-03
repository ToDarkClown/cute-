extends Node2D
## Painted battlefield ground: unique base art, soft meadow washes, organic
## dirt roads generated from the authored route cells, and low ground detail.
## Geometry is rebuilt only when the route or map changes; the canvas item
## then keeps its cached draw commands.

const SceneTheme=preload("res://scripts/garden_guard/s5_scene_theme.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const BOARD_SIZE := Vector2(960, 540)
const UV_SCALE := 232.0
const ROAD_HALF := 27.0
const RING_FACTORS := [-1.0, -0.87, -0.62, 0.0, 0.62, 0.87, 1.0]
const RING_ALPHA := [0.0, 0.62, 1.0, 1.0, 1.0, 0.62, 0.0]
const SMOOTH_STEP := 7.0
const CORNER_RADIUS := 27.0
const MAX_ACTOR_OFFSET := 12.0
## A lane always starts on cell 0, sixty pixels inside the board, so a ribbon
## that simply stops there is cut by a vertical line in the middle of the
## meadow. The mouth is pushed out to the frame and the tail is tucked a little
## further under the goal building, which is what makes both ends read as a road
## running through the map instead of a painted rectangle.
const MOUTH_MAX_REACH := 132.0
const TAIL_TUCK := 18.0

class ActorRoute:
	var points: PackedVector2Array
	var distances: Array[float] = [0.0]
	var directions := PackedVector2Array()
	var radii := PackedFloat32Array()
	var facing := PackedByteArray()

	static func corner_radius(a: Vector2, b: Vector2, c: Vector2, radius: float = CORNER_RADIUS) -> float:
		if absf((b - a).normalized().dot((c - b).normalized())) > .999:
			return 0.0
		return minf(radius, minf(a.distance_to(b), b.distance_to(c)) * .45)

	static func corner_point(center: Vector2, incoming: Vector2, outgoing: Vector2, radius: float, t: float) -> Vector2:
		var start := center - incoming * radius
		var end := center + outgoing * radius
		return start.lerp(center, t).lerp(center.lerp(end, t), t)

	func _init(path: PackedVector2Array) -> void:
		points = path
		var right := true
		for i in range(1, points.size()):
			var step := points[i] - points[i - 1]
			if not is_zero_approx(step.x):
				right = step.x > 0.0
				break
		for i in range(1, points.size()):
			var step := points[i] - points[i - 1]
			distances.append(distances[-1] + step.length())
			directions.append(step.normalized())
			if not is_zero_approx(step.x):
				right = step.x > 0.0
			facing.append(int(right))
		radii.resize(points.size())
		for i in range(1, points.size() - 1):
			radii[i] = corner_radius(points[i - 1], points[i], points[i + 1])

	func segment(distance: float) -> int:
		return clampi(distances.bsearch(distance, false) - 1, 0, directions.size() - 1)

	func logical_point_at(distance: float, index: int) -> Vector2:
		var clamped := clampf(distance, 0.0, distances[-1])
		return points[index] + directions[index] * (clamped - distances[index])

	func point_at(distance: float) -> Vector2:
		distance = clampf(distance, 0.0, distances[-1])
		var index := segment(distance)
		var corner := index if distance - distances[index] < radii[index] else index + 1
		var radius := radii[corner]
		var offset := distance - distances[corner]
		if radius > 0.0 and absf(offset) < radius:
			return corner_point(points[corner], directions[corner - 1], directions[corner], radius,
				.5 + offset / (radius * 2.0))
		return points[index] + directions[index] * (distance - distances[index])

var art: RefCounted
var surface_id := ""
var theme: Dictionary = {}
var palette: Array[Color] = []
var centers := PackedVector2Array()
var edges := PackedVector2Array()
var locations: Array[Vector2i] = []
var masks := PackedInt32Array()
var guard_pads := PackedVector2Array()
var lanes: Array[PackedVector2Array] = []
var actor_routes: Array[ActorRoute] = []
var road_mesh: ArrayMesh
var road_detail_mesh: ArrayMesh
var shoulder_mesh: ArrayMesh
var fringe: Array[Dictionary] = []
var gravel: Array[Dictionary] = []
var ruts: Array[PackedVector2Array] = []
var washes: Array[Dictionary] = []
var patches: Array[Dictionary] = []
var wetland_cells: Array[Vector2] = []
var board_ready := false


func setup(route: Dictionary, map_id: String, library: RefCounted) -> void:
	surface_id = map_id
	art = library
	theme = SceneTheme.theme(map_id)
	palette.clear()
	for hex in theme.get("ground", {}).get("wash", ["#dfe6c4"]):
		palette.append(Color(hex))
	if palette.is_empty():
		palette.append(Color("dfe6c4"))
	centers.clear()
	edges.clear()
	locations.clear()
	masks.clear()
	guard_pads.clear()
	lanes.clear()
	actor_routes.clear()
	fringe.clear()
	gravel.clear()
	ruts.clear()
	washes.clear()
	patches.clear()
	wetland_cells.clear()
	for pad in route.pads:
		guard_pads.append(Vector2(pad[0], pad[1]))
	for key in route.masks:
		var coords: PackedStringArray = key.split(",")
		var cell := Vector2i(int(coords[0]), int(coords[1]))
		var point := Vector2(60, 88) + Vector2(cell) * 56.0
		var mask: int = route.masks[key]
		locations.append(cell)
		masks.append(mask)
		centers.append(point)
		if mask & 2:
			edges.append_array(PackedVector2Array([point, point + Vector2(56, 0)]))
		if mask & 4:
			edges.append_array(PackedVector2Array([point, point + Vector2(0, 56)]))
	for lane in route.lanes:
		var converted := PackedVector2Array()
		for p in lane:
			converted.append(Vector2(float(p[0]), float(p[1])))
		lanes.append(converted)
		actor_routes.append(ActorRoute.new(converted))
	for cell in route.get("wetland_cells", []):
		wetland_cells.append(Vector2(60 + 56 * int(cell[0]), 88 + 56 * int(cell[1])))
	_build_scene()
	queue_redraw()


func _build_scene() -> void:
	var rng := [Routes.stream(913, str(theme.get("id", surface_id)) + "|" + str(lanes.size()), "ground")]
	road_mesh = _build_ribbon_mesh(ROAD_HALF, false)
	road_detail_mesh = _build_ribbon_mesh(ROAD_HALF - 3.0, false, 410.0, .16)
	shoulder_mesh = _build_ribbon_mesh(ROAD_HALF + 15.0, true)
	_build_ground_layout(rng)
	_build_road_detail(rng)


func _build_ground_layout(rng: Array) -> void:
	# Large vegetated patches settle into the open ground; the base texture
	# supplies the actual material, these only break up its evenness.
	for i in range(7):
		var at := Vector2(90 + Routes.uniform(rng, 780), 70 + Routes.uniform(rng, 400))
		if _near_road(at, 40.0):
			continue
		patches.append({
			"at": at,
			"scale": .9 + Routes.uniform(rng, 60) / 100.0,
			"rot": Routes.uniform(rng, 100) / 100.0 * TAU,
			"kind": "grass" if i % 3 else "moss",
			"alpha": .5 + Routes.uniform(rng, 25) / 100.0,
		})
	for i in range(5):
		var at := Vector2(70 + Routes.uniform(rng, 820), 60 + Routes.uniform(rng, 420))
		if _near_road(at, 26.0) or _near_pad(at, 30.0):
			continue
		patches.append({
			"at": at,
			"scale": .55 + Routes.uniform(rng, 45) / 100.0,
			"rot": Routes.uniform(rng, 100) / 100.0 * TAU,
			"kind": "soil",
			"alpha": .16 + Routes.uniform(rng, 12) / 100.0,
		})
	for i in range(4):
		washes.append({
			"at": Vector2(120 + Routes.uniform(rng, 700), 90 + Routes.uniform(rng, 360)),
			"radius": Vector2(150 + Routes.uniform(rng, 130), 85 + Routes.uniform(rng, 70)),
			"color": palette[i % palette.size()],
			"phase": float(i) * 1.71,
		})


func _build_road_detail(rng: Array) -> void:
	for lane_index in range(lanes.size()):
		var path := _extend_ends(_rounded(lanes[lane_index], CORNER_RADIUS))
		var samples := _resample(path, SMOOTH_STEP)
		if samples.size() < 4:
			continue
		var length := 0.0
		for i in range(1, samples.size()):
			length += samples[i - 1].distance_to(samples[i])
		# Sparse wheel ruts stay on the shoulders and stop before junctions.
		var step := 0
		var dash := PackedVector2Array()
		for i in range(samples.size()):
			if i > 0:
				step += 1
			var tangent: Vector2 = _tangent(samples, i)
			var normal := Vector2(-tangent.y, tangent.x)
			if step % 9 < 5:
				dash.append(samples[i] + normal * 9.5)
			elif dash.size() > 1:
				ruts.append(dash)
				dash = PackedVector2Array()
			if step % 47 == 0:
				var side := -1.0 if Routes.uniform(rng, 2) == 0 else 1.0
				var at := samples[i] + normal * (ROAD_HALF - 5.0) * side
				gravel.append({"at": at, "scale": .10 + Routes.uniform(rng, 5) / 100.0, "rot": Routes.uniform(rng, 100) / 100.0 * TAU})
		if dash.size() > 1:
			ruts.append(dash)
		# Grass and low plants creep over the road edge to hide the ribbon.
		var fringe_density: float = theme.get("road", {}).get("fringe_density", .9)
		var spacing := maxi(3, int(round(9.0 / maxf(.2, fringe_density))))
		for i in range(1, samples.size() - 1, spacing):
			if i % 3 == 0:
				continue
			var tangent2: Vector2 = _tangent(samples, i)
			var normal2 := Vector2(-tangent2.y, tangent2.x)
			for side2 in [-1.0, 1.0]:
				if Routes.uniform(rng, 100) > 46:
					continue
				var offset := ROAD_HALF + 1.0 + Routes.uniform(rng, 7) / 10.0
				fringe.append({
					"at": samples[i] + normal2 * offset * side2,
					"scale": .12 + Routes.uniform(rng, 8) / 100.0,
					"rot": tangent2.angle() + (Routes.uniform(rng, 30) - 15) / 100.0,
					"flip": Routes.uniform(rng, 2) == 0,
					"side": side2,
				})


func _rounded(points: PackedVector2Array, radius: float) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var out := PackedVector2Array([points[0]])
	for i in range(1, points.size() - 1):
		var a := points[i - 1]
		var b := points[i]
		var c := points[i + 1]
		var d1 := (b - a).normalized()
		var d2 := (c - b).normalized()
		var r := ActorRoute.corner_radius(a, b, c, radius)
		if is_zero_approx(r):
			out.append(b)
			continue
		var p0 := b - d1 * r
		var p1 := b + d2 * r
		out.append(p0)
		for s in range(1, 5):
			var t := float(s) / 5.0
			out.append(ActorRoute.corner_point(b, d1, d2, r, t))
		out.append(p1)
	out.append(points[points.size() - 1])
	return out


## Push both ends of an authored lane onto the frame. The map is drawn by hand
## inside a 960x540 board but the route cells only cover 60..844, so without
## this the dirt ends on a clean vertical edge with meadow on both sides.
func _extend_ends(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() < 2:
		return points
	var out := points
	var head := (points[1] - points[0]).normalized()
	var tail := (points[points.size() - 1] - points[points.size() - 2]).normalized()
	if not head.is_zero_approx():
		var reach := clampf(_border_reach(points[0], -head), 0.0, MOUTH_MAX_REACH)
		if reach > .5:
			out.insert(0, points[0] - head * reach)
	if not tail.is_zero_approx():
		var reach2 := minf(TAIL_TUCK, maxf(0.0, _border_reach(points[points.size() - 1], tail)))
		if reach2 > .5:
			out.append(points[points.size() - 1] + tail * reach2)
	return out

## Distance until a ray leaves the board, used to stop an extension exactly on
## the frame instead of overshooting onto the page behind the map.
func _border_reach(point: Vector2, direction: Vector2) -> float:
	var best := INF
	if direction.x < -.0001:
		best = minf(best, (0.0 - point.x) / direction.x)
	elif direction.x > .0001:
		best = minf(best, (BOARD_SIZE.x - point.x) / direction.x)
	if direction.y < -.0001:
		best = minf(best, (0.0 - point.y) / direction.y)
	elif direction.y > .0001:
		best = minf(best, (BOARD_SIZE.y - point.y) / direction.y)
	return best if best < INF else 0.0

func _resample(points: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if points.size() < 2:
		return points
	var cumulative: Array[float] = [0.0]
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
		cumulative.append(total)
	if total <= 0.001:
		return points
	var count := int(total / step)
	var segment := 1
	for k in range(count + 1):
		var distance := minf(k * step, total)
		while segment < cumulative.size() - 1 and cumulative[segment] < distance:
			segment += 1
		var start: float = cumulative[segment - 1]
		var span: float = maxf(0.001, cumulative[segment] - start)
		out.append(points[segment - 1].lerp(points[segment], (distance - start) / span))
	return out


func _tangent(samples: PackedVector2Array, index: int) -> Vector2:
	var a := samples[maxi(0, index - 1)]
	var b := samples[mini(samples.size() - 1, index + 1)]
	var direction := b - a
	return direction.normalized() if direction.length() > .001 else Vector2.RIGHT


func _build_ribbon_mesh(half_width: float, shoulder: bool, uv_scale: float = UV_SCALE, global_alpha: float = 1.0) -> ArrayMesh:
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var tint: Color = Color(theme.get("road", {}).get("tint", "#ffffff"))
	if shoulder:
		tint = Color(theme.get("road", {}).get("shoulder", "#7f6847"))
	for lane_index in range(lanes.size()):
		var path := _extend_ends(_rounded(lanes[lane_index], CORNER_RADIUS))
		var samples := _resample(path, SMOOTH_STEP)
		if samples.size() < 2:
			continue
		var base := verts.size()
		var travelled := 0.0
		var phase := float(lane_index) * 2.31
		for i in range(samples.size()):
			if i > 0:
				travelled += samples[i - 1].distance_to(samples[i])
			var point := samples[i]
			var tangent := _tangent(samples, i)
			var normal := Vector2(-tangent.y, tangent.x)
			var width := half_width
			if not shoulder:
				width += 1.5 * sin(travelled * .045 + phase) + 1.0 * sin(travelled * .113 + phase * 1.7)
			var organic := 1.0 + .055 * sin(travelled * .09 + phase * 2.3) + .04 * sin(travelled * .31 + phase)
			for ring in range(RING_FACTORS.size()):
				var factor: float = RING_FACTORS[ring]
				var offset := width * factor * (organic if absf(factor) > .95 else 1.0)
				verts.append(point + normal * offset)
				uvs.append((point + normal * offset) / uv_scale)
				var alpha: float = RING_ALPHA[ring]
				if shoulder:
					alpha *= .34
				colors.append(Color(tint.r, tint.g, tint.b, alpha * global_alpha))
		for i in range(samples.size() - 1):
			var row := base + i * RING_FACTORS.size()
			var next := row + RING_FACTORS.size()
			for ring in range(RING_FACTORS.size() - 1):
				var a := row + ring
				var b := a + 1
				var c := next + ring
				var d := c + 1
				indices.append_array(PackedInt32Array([a, c, b, b, c, d]))
	if verts.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _near_road(point: Vector2, distance: float) -> bool:
	var limit := distance * distance
	for i in range(0, edges.size(), 2):
		var closest := Geometry2D.get_closest_point_to_segment(point, edges[i], edges[i + 1])
		if closest.distance_squared_to(point) < limit:
			return true
	return false


func _near_pad(point: Vector2, distance: float) -> bool:
	for pad in guard_pads:
		if pad.distance_squared_to(point) < distance * distance:
			return true
	return false


func _draw() -> void:
	if surface_id.is_empty() or art == null:
		return
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var ground: Dictionary = theme.get("ground", {})
	var base_texture: Texture2D = art.texture(ground.get("base", ""))
	if base_texture:
		# Exactly the board: the texture used to overhang six pixels, which left
		# a hard-edged grass rectangle sitting on the page outside the frame.
		draw_texture_rect(base_texture, Rect2(Vector2.ZERO, BOARD_SIZE), false, Color(ground.get("tint", "#ffffff")))
	else:
		draw_rect(Rect2(0, 0, BOARD_SIZE.x, BOARD_SIZE.y), palette[0])
	var tile: Texture2D = art.texture(ground.get("tile", ""))
	if tile:
		draw_texture_rect(tile, Rect2(0, 0, BOARD_SIZE.x, BOARD_SIZE.y), true, Color(1, 1, 1, ground.get("tile_alpha", .16)))
	for wash in washes:
		_draw_wash(wash)
	for patch in patches:
		var alias := String(ground.get(String(patch.kind) + "_patch", "s5_scene_patch_" + String(patch.kind)))
		var texture: Texture2D = art.texture(alias)
		if texture == null:
			continue
		var size := Vector2(420, 300) * float(patch.scale) * (0.62 if patch.kind == "soil" else 1.0)
		draw_set_transform(patch.at, patch.rot, Vector2.ONE)
		var tint := Color(ground.get("patch_tint", "#ffffff"), patch.alpha * ground.get("patch_alpha", .55))
		draw_texture_rect(texture, Rect2(-size.x * .5, -size.y * .5, size.x, size.y), false, tint)
	draw_set_transform(Vector2.ZERO)
	_draw_wetland()
	if shoulder_mesh:
		draw_mesh(shoulder_mesh, art.texture(theme.get("road", {}).get("texture", "")))
	if road_mesh:
		draw_mesh(road_mesh, art.texture(theme.get("road", {}).get("texture", "")))
	if road_detail_mesh:
		draw_mesh(road_detail_mesh, art.texture(theme.get("road", {}).get("texture", "")))
	_draw_road_detail()
	_draw_vignette()
	_draw_frame_soft()


func _draw_wash(wash: Dictionary) -> void:
	var center: Vector2 = wash.at
	var span: Vector2 = wash.radius
	var tint: Color = wash.color
	var phase: float = wash.phase
	var points := 30
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var available := Rect2(Vector2(10, 9), BOARD_SIZE - Vector2(20, 18))
	for i in range(points):
		var angle := TAU * float(i) / points
		var variation := 1.0 + .16 * sin(3.0 * angle + phase) + .09 * cos(5.0 * angle - phase)
		var reach := Vector2(cos(angle), sin(angle)) * span * variation
		outer.append((center + reach).clamp(available.position, available.end))
		inner.append((center + reach * .58).clamp(available.position, available.end))
	var inner_color := Color(tint, .30 * theme.get("ground", {}).get("wash_alpha", .34))
	var outer_color := Color(tint, 0.0)
	for i in range(points):
		var next := (i + 1) % points
		draw_polygon(PackedVector2Array([center, inner[i], inner[next]]), PackedColorArray([inner_color, inner_color, inner_color]))
		draw_polygon(PackedVector2Array([inner[i], inner[next], outer[next], outer[i]]), PackedColorArray([inner_color, inner_color, outer_color, outer_color]))


func _draw_wetland() -> void:
	if wetland_cells.is_empty():
		return
	var rim := Color("6f7452")
	var bank := Color("8e9a72")
	var water := Color("5f8f86")
	for layer in range(3):
		var radii := [Vector2(29, 15), Vector2(26, 13.5), Vector2(22, 10.5)][layer] as Vector2
		var tint := [rim, bank, water][layer] as Color
		for point in wetland_cells:
			for delta in [Vector2(56, 0), Vector2(0, 56)]:
				if point + delta in wetland_cells:
					draw_line(point, point + delta, tint, radii.y * 1.5 if delta.x > 0 else radii.x * 1.35, true)
		for point in wetland_cells:
			_gradient_oval(point, radii, tint)
	for point in wetland_cells:
		draw_circle(point + Vector2(-9, -4), 3.2, Color("cfe4cf", .5))
		draw_circle(point + Vector2(11, 6), 2.1, Color("cfe4cf", .35))
	# Standing water needs plants on the bank, otherwise the cells read as flat
	# grey puddles. One lily and one reed per cell, placed from the cell index
	# so the layout is stable across rebuilds.
	var lily: Texture2D = art.texture("s5_scene_wet_lily") if art != null else null
	var reed: Texture2D = art.texture("s5_scene_wet_reeds") if art != null else null
	for point in wetland_cells:
		var seed := int(absf(point.x)) * 7 + int(absf(point.y)) * 13
		if lily != null and seed % 3 != 0:
			var at: Vector2 = point + Vector2(float(seed % 17) - 8.0, float(seed % 11) - 5.0)
			var lily_size := 19.0 + float(seed % 5)
			draw_set_transform(at, float(seed % 360) * PI / 180.0, Vector2(1, .62))
			draw_texture_rect(lily, Rect2(-lily_size * .5, -lily_size * .5, lily_size, lily_size), false, Color(1, 1, 1, .92))
			draw_set_transform(Vector2.ZERO)
		if reed != null and seed % 4 == 0:
			var at2: Vector2 = point + Vector2(17.0, 3.0)
			var reed_size := 26.0 + float(seed % 7)
			draw_set_transform(at2, 0.0, Vector2(-1.0 if seed % 2 == 0 else 1.0, 1.0))
			draw_texture_rect(reed, Rect2(-reed_size * .5, -reed_size * .86, reed_size, reed_size), false, Color(1, 1, 1, .9))
			draw_set_transform(Vector2.ZERO)


func _gradient_oval(at: Vector2, radii: Vector2, tint: Color) -> void:
	draw_set_transform(at, 0.0, radii / radii.x)
	draw_circle(Vector2.ZERO, radii.x, tint, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


func _draw_road_detail() -> void:
	var rut_color: Color = Color(theme.get("road", {}).get("rut", "#6d5638"))
	for dash in ruts:
		draw_polyline(dash, Color(rut_color, .17), 3.6, true)
	var gravel_tex: Texture2D = art.texture(theme.get("road", {}).get("gravel", "s5_scene_prop_stones"))
	if gravel_tex:
		for stone in gravel:
			var size := Vector2(128, 128) * float(stone.scale)
			draw_set_transform(stone.at, stone.rot, Vector2(1, .82))
			draw_texture_rect(gravel_tex, Rect2(-size.x * .5, -size.y * .5, size.x, size.y), false, Color(1, 1, 1, .9))
	var fringe_items: Array = theme.get("road", {}).get("fringe", [])
	if not fringe_items.is_empty():
		for plant in fringe:
			var alias: String = fringe_items[posmod(int(plant.at.x) + int(plant.at.y), fringe_items.size())]
			var texture: Texture2D = art.texture(alias)
			if texture == null:
				continue
			var size := Vector2(160, 160) * float(plant.scale)
			draw_set_transform(plant.at, plant.rot, Vector2(-1.0 if plant.flip else 1.0, 1.0))
			draw_texture_rect(texture, Rect2(-size.x * .5, -size.y * .62, size.x, size.y), false, Color(1, 1, 1, .95))
	draw_set_transform(Vector2.ZERO)


func _draw_vignette() -> void:
	var ink: Color = Color(theme.get("ground", {}).get("vignette", "#4d5c38"))
	var strength: float = theme.get("ground", {}).get("vignette_alpha", .16)
	var outer_color := Color(ink, strength)
	var clear := Color(ink, 0.0)
	var inner := Rect2(Vector2(56, 46), BOARD_SIZE - Vector2(112, 92))
	var quads := [
		[Vector2(0, 0), Vector2(BOARD_SIZE.x, 0), Vector2(inner.end.x, inner.position.y), Vector2(inner.position.x, inner.position.y)],
		[Vector2(0, BOARD_SIZE.y), Vector2(inner.position.x, inner.end.y), Vector2(inner.end.x, inner.end.y), Vector2(BOARD_SIZE.x, BOARD_SIZE.y)],
		[Vector2(0, 0), Vector2(inner.position.x, inner.position.y), Vector2(inner.position.x, inner.end.y), Vector2(0, BOARD_SIZE.y)],
		[Vector2(BOARD_SIZE.x, 0), Vector2(BOARD_SIZE.x, BOARD_SIZE.y), Vector2(inner.end.x, inner.end.y), Vector2(inner.end.x, inner.position.y)],
	]
	var palettes := [
		[outer_color, outer_color, clear, clear],
		[outer_color, clear, clear, outer_color],
		[outer_color, clear, clear, outer_color],
		[outer_color, outer_color, clear, clear],
	]
	for i in range(quads.size()):
		draw_polygon(PackedVector2Array(quads[i]), PackedColorArray(palettes[i]))

## The last ten pixels before the frame. A road that reaches the border still
## needs the border itself to be a gradient rather than a cut, otherwise the map
## reads as a screenshot pasted into a panel.
func _draw_frame_soft() -> void:
	var ink: Color = Color(theme.get("ground", {}).get("vignette", "#4d5c38"))
	var edge := Color(ink, theme.get("ground", {}).get("vignette_alpha", .16) * 1.25)
	var clear := Color(ink, 0.0)
	var w := BOARD_SIZE.x
	var h := BOARD_SIZE.y
	var reach := 11.0
	var band := [
		[Rect2(0, 0, w, reach), [true, true, false, false]],
		[Rect2(0, h - reach, w, reach), [false, false, true, true]],
		[Rect2(0, 0, reach, h), [true, false, false, true]],
		[Rect2(w - reach, 0, reach, h), [false, true, true, false]],
	]
	for row in band:
		var rect: Rect2 = row[0]
		var near: Array = row[1]
		var points := PackedVector2Array([
			rect.position, Vector2(rect.end.x, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y)])
		var colors := PackedColorArray([
			edge if near[0] else clear, edge if near[1] else clear,
			edge if near[2] else clear, edge if near[3] else clear])
		draw_polygon(points, colors)
