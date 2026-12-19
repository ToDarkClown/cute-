extends Node2D
## Painted battlefield ground: unique base art, soft meadow washes, organic
## dirt roads generated from the authored route cells, and low ground detail.
## Geometry is rebuilt only when the route or map changes; the canvas item
## then keeps its cached draw commands.

const SceneTheme=preload("res://scripts/garden_guard/s5_scene_theme.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const PadLocalFadeShader=preload("res://scripts/garden_guard/shaders/pad_local_fade.gdshader")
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
const BasketTerminal = preload("res://scripts/garden_guard/s7_basket_terminal.gd")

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

	func distance_for_point(target: Vector2) -> float:
		var best_d2 := INF
		var best_distance := 0.0
		for i in range(points.size() - 1):
			var a := points[i]
			var b := points[i + 1]
			var ab := b - a
			var len2 := ab.length_squared()
			var t := clampf((target - a).dot(ab) / len2, 0.0, 1.0) if len2 > 0.0001 else 0.0
			var closest := a + ab * t
			var d2 := target.distance_squared_to(closest)
			if d2 < best_d2:
				best_d2 = d2
				best_distance = distances[i] + sqrt(len2) * t
		return best_distance

	func snap_point(target: Vector2) -> Vector2:
		if points.size() < 2:
			return target
		return point_at(distance_for_point(target))

var art: RefCounted
var surface_id := ""
var visual_theme_id := ""
var theme: Dictionary = {}
var palette: Array[Color] = []
var centers := PackedVector2Array()
var edges := PackedVector2Array()
var locations: Array[Vector2i] = []
var masks := PackedInt32Array()
var guard_pads := PackedVector2Array()
var lanes: Array[PackedVector2Array] = []
var basket_terminals := false
var actor_routes: Array[ActorRoute] = []
var road_mesh: ArrayMesh
var road_detail_mesh: ArrayMesh
var shoulder_mesh: ArrayMesh
var bridge_meshes: Array[ArrayMesh] = []
var bridge_rails: Array[PackedVector2Array] = []
var bridge_caps: Array[PackedVector2Array] = []
var bridge_posts: Array[Vector2] = []
var active_bridge_spans: Array[Dictionary] = []
var road_edge_lines: Array[PackedVector2Array] = []
var fringe: Array[Dictionary] = []
var gravel: Array[Dictionary] = []
var verge: Array[Vector2] = []
var ruts: Array[PackedVector2Array] = []
var washes: Array[Dictionary] = []
var patches: Array[Dictionary] = []
var wetland_cells: Array[Vector2] = []
var wetland_ripple_draw := Callable()
## -1 keeps the old authored/preview renderer; formal campaigns use 0 or 1.
var campaign_wetland := -1
var external_wet_art := false
var wet_road_marks := PackedVector2Array()
var board_ready := false
var ground_sprite: Sprite2D
var terrain_sprite: Sprite2D
var terrain_material: ShaderMaterial
var uses_terrain_sprites := false
var vista_touch := preload("res://scripts/garden_guard/s7_vista_touch.gd").new()


func _sync_ground_sprites() -> void:
	uses_terrain_sprites = false
	var ground: Dictionary = theme.get("ground", {})
	var terrain_alias := str(ground.get("terrain", ""))
	var strip_black := bool(ground.get("terrain_strip_underground_black", false))
	if art != null and not terrain_alias.is_empty() and strip_black:
		var base_tex: Texture2D = art.texture(ground.get("base", ""))
		var terrain_tex: Texture2D = art.texture(terrain_alias)
		if base_tex != null and terrain_tex != null and base_tex.get_size().x > 0.0 and terrain_tex.get_size().x > 0.0:
			if ground_sprite == null:
				ground_sprite = Sprite2D.new()
				ground_sprite.name = "GroundBaseSprite"
				ground_sprite.centered = false
				ground_sprite.show_behind_parent = true
				ground_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				add_child(ground_sprite)
			if terrain_sprite == null:
				terrain_sprite = Sprite2D.new()
				terrain_sprite.name = "TerrainOverlaySprite"
				terrain_sprite.centered = false
				terrain_sprite.show_behind_parent = true
				terrain_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				add_child(terrain_sprite)
			if terrain_material == null:
				terrain_material = ShaderMaterial.new()
				terrain_material.shader = PadLocalFadeShader
				terrain_material.set_shader_parameter("pad_center", Vector2(-9999.0, -9999.0))
				terrain_material.set_shader_parameter("strip_buried_black", true)
				terrain_material.set_shader_parameter("strip_dark_silhouette", true)
			ground_sprite.texture = base_tex
			ground_sprite.modulate = Color(ground.get("tint", "#ffffff"))
			ground_sprite.scale = Vector2(BOARD_SIZE.x / base_tex.get_size().x, BOARD_SIZE.y / base_tex.get_size().y)
			ground_sprite.visible = true
			terrain_sprite.texture = terrain_tex
			terrain_sprite.scale = Vector2(BOARD_SIZE.x / terrain_tex.get_size().x, BOARD_SIZE.y / terrain_tex.get_size().y)
			terrain_sprite.material = terrain_material
			terrain_sprite.visible = true
			uses_terrain_sprites = true
			return
	if ground_sprite != null:
		ground_sprite.visible = false
		ground_sprite.texture = null
	if terrain_sprite != null:
		terrain_sprite.visible = false
		terrain_sprite.texture = null


func setup(route: Dictionary, map_id: String, library: RefCounted, resolved_theme: Dictionary = {},
		wetland_rule: int = -1) -> void:
	basket_terminals = bool(route.get("dual", false))
	campaign_wetland = wetland_rule
	vista_touch.clear()
	surface_id = map_id
	art = library
	theme = resolved_theme if not resolved_theme.is_empty() else SceneTheme.theme(map_id)
	visual_theme_id = str(theme.get("visual_id", ""))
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
	bridge_meshes.clear()
	bridge_rails.clear()
	bridge_caps.clear()
	bridge_posts.clear()
	active_bridge_spans.clear()
	road_edge_lines.clear()
	fringe.clear()
	gravel.clear()
	verge.clear()
	ruts.clear()
	washes.clear()
	patches.clear()
	wetland_cells.clear()
	wet_road_marks.clear()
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
		var point := Vector2(60 + 56 * int(cell[0]), 88 + 56 * int(cell[1]))
		wetland_cells.append(point)
		if campaign_wetland == 1:
			var nearest := point
			var distance := INF
			for path in actor_routes:
				var snapped := path.snap_point(point)
				var d := snapped.distance_squared_to(point)
				if d < distance:
					nearest = snapped
					distance = d
			wet_road_marks.append(nearest)
	_sync_ground_sprites()
	_build_scene()
	queue_redraw()


func road_point(lane: int, logical_point: Vector2) -> Vector2:
	if lane >= 0 and lane < actor_routes.size():
		return actor_routes[lane].snap_point(logical_point)
	return logical_point


func _build_scene() -> void:
	var rng := [Routes.stream(913, str(theme.get("id", surface_id)) + "|" + str(lanes.size()), "ground")]
	var road_cfg: Dictionary = theme.get("road", {})
	var uv_scale := float(road_cfg.get("uv_scale", UV_SCALE))
	road_mesh = _build_ribbon_mesh(ROAD_HALF, false, uv_scale, 1.0)
	road_detail_mesh = _build_ribbon_mesh(ROAD_HALF - 3.0, false, maxf(360.0, uv_scale * 1.6), .12 if not visual_theme_id.is_empty() else .16)
	shoulder_mesh = _build_ribbon_mesh(ROAD_HALF + (9.0 if not visual_theme_id.is_empty() else 15.0), true, uv_scale, 1.0)
	_build_bridge_spans()
	_build_road_edges()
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
		if visual_theme_id.ends_with("_region"):
			_collect_verge(samples,lane_index)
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
		if fringe_density <= 0.001 or theme.get("road", {}).get("fringe", []).is_empty():
			continue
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


# Independent sampling keeps all gameplay and authored scene streams unchanged.
func _collect_verge(samples: PackedVector2Array, lane: int) -> void:
	var seed_state := [Routes.stream(319,visual_theme_id + str(lane),"verge")]
	var index := 11
	while index < samples.size() - 10:
		var normal := _tangent(samples,index).orthogonal()
		var side := 1 if Routes.uniform(seed_state,2) else -1
		var point := samples[index] + normal * side * (ROAD_HALF + 1)
		index += 9 + int(Routes.uniform(seed_state,9))
		if not Rect2(50,42,850,477).has_point(point): continue
		if _near_pad(point,37) or _near_road(point,ROAD_HALF - 2): continue
		if wetland_cells.any(func(q): return point.distance_squared_to(q) < 2500): continue
		if bridge_posts.any(func(q): return point.distance_squared_to(q) < 2500): continue
		if verge.any(func(q): return point.distance_squared_to(q) < 48 * 48): continue
		verge.append(point)

func _draw_verge() -> void:
	var snow := visual_theme_id.contains("snow")
	var dry := visual_theme_id.contains("autumn") or visual_theme_id.contains("ancient")
	var dark := Color("8395ad" if snow else "916637" if dry else "617c39",.74)
	var lit := Color("fffdf8" if snow else "efbb67" if dry else "b6ce69",.94)
	for i in verge.size():
		var at := verge[i]
		var flip := 1 if i % 2 else -1
		var variation := int(at.x + 3 * at.y) % 5
		if variation != 1:
			for j in 3:
				var root := at + Vector2(j * 1.7,0)
				var tip := root + Vector2((j - 1) * 3 + flip, -[4,7,5][j] + variation * .45)
				draw_colored_polygon(PackedVector2Array([root - Vector2(1.4,0),tip,root + Vector2(1.4,0)]),dark)
				draw_line(root,tip,lit,.85,true)
		for j in (0 if variation == 3 else 1 if variation == 2 else 2):
			var stone := at + Vector2(flip * (6 + 5*j), 1 + j * (variation - 2))
			draw_set_transform(stone,-.2 * flip,Vector2(1,.60))
			draw_circle(Vector2.ZERO,3.1-j,Color("78634e",.50),true,-1,true)
			draw_circle(Vector2(0,-1),2.6-j,Color("eaf5fa" if snow else "f3dfb8",.84),true,-1,true)
		draw_set_transform(Vector2.ZERO)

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
	var out := points.duplicate()
	var head := (points[1] - points[0]).normalized()
	var tail := (points[points.size() - 1] - points[points.size() - 2]).normalized()
	if not head.is_zero_approx():
		var reach := clampf(_border_reach(points[0], -head), 0.0, MOUTH_MAX_REACH)
		if reach > .5:
			out.insert(0, points[0] - head * reach)
	if not tail.is_zero_approx():
		var tuck := BasketTerminal.TUCK if basket_terminals else TAIL_TUCK
		var reach2 := minf(tuck, maxf(0.0, _border_reach(points[points.size() - 1], tail)))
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


# Keep paint, shoulder and both edge lines together as they tuck under the ramp,
# even when a purchased basket leaves the back corners of the dock exposed.
func _terminal_width(remaining: float) -> float:
	return lerpf(.49, 1.0, smoothstep(0.0, BasketTerminal.TUCK, remaining)) if basket_terminals else 1.0


func _build_ribbon_mesh(half_width: float, shoulder: bool, uv_scale: float = UV_SCALE, global_alpha: float = 1.0) -> ArrayMesh:
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var road_cfg: Dictionary = theme.get("road", {})
	var tint: Color = Color(road_cfg.get("tint", "#ffffff"))
	var wobble := float(road_cfg.get("organic_wobble", 1.0))
	var shoulder_alpha := float(road_cfg.get("shoulder_alpha", .34))
	if shoulder:
		tint = Color(road_cfg.get("shoulder", "#7f6847"))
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
			if not shoulder and wobble > 0.001:
				width += wobble * (1.5 * sin(travelled * .045 + phase) + 1.0 * sin(travelled * .113 + phase * 1.7))
			if basket_terminals:
				width *= _terminal_width(point.distance_to(samples[-1]))
			var organic := 1.0 + wobble * (.055 * sin(travelled * .09 + phase * 2.3) + .04 * sin(travelled * .31 + phase))
			for ring in range(RING_FACTORS.size()):
				var factor: float = RING_FACTORS[ring]
				var offset := width * factor * (organic if absf(factor) > .95 else 1.0)
				verts.append(point + normal * offset)
				uvs.append((point + normal * offset) / uv_scale)
				var alpha: float = RING_ALPHA[ring]
				if shoulder:
					alpha *= shoulder_alpha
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


func _polyline_cum_lengths(samples: PackedVector2Array) -> PackedFloat32Array:
	var cum := PackedFloat32Array([0.0])
	var total := 0.0
	for i in range(1, samples.size()):
		total += samples[i - 1].distance_to(samples[i])
		cum.append(total)
	return cum


func _project_onto_polyline(point: Vector2, samples: PackedVector2Array, cum: PackedFloat32Array) -> Vector2:
	# Returns Vector2(min_distance, arc_length_at_closest)
	var best_d2 := INF
	var best_s := 0.0
	for i in range(samples.size() - 1):
		var a := samples[i]
		var b := samples[i + 1]
		var ab := b - a
		var len2 := ab.length_squared()
		var t := clampf((point - a).dot(ab) / len2, 0.0, 1.0) if len2 > 0.0001 else 0.0
		var closest := a + ab * t
		var d2 := point.distance_squared_to(closest)
		if d2 < best_d2:
			best_d2 = d2
			best_s = lerpf(cum[i], cum[i + 1], t)
	return Vector2(sqrt(best_d2), best_s)


func _sample_at_arc(samples: PackedVector2Array, cum: PackedFloat32Array, s: float) -> Vector2:
	if samples.is_empty():
		return Vector2.ZERO
	if s <= 0.0:
		return samples[0]
	var total := cum[cum.size() - 1]
	if s >= total:
		return samples[samples.size() - 1]
	for i in range(samples.size() - 1):
		if s <= cum[i + 1]:
			var span := maxf(0.0001, cum[i + 1] - cum[i])
			return samples[i].lerp(samples[i + 1], (s - cum[i]) / span)
	return samples[samples.size() - 1]


func _slice_polyline_arc(samples: PackedVector2Array, cum: PackedFloat32Array, s_start: float, s_end: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.append(_sample_at_arc(samples, cum, s_start))
	for i in range(samples.size()):
		if cum[i] > s_start + 0.5 and cum[i] < s_end - 0.5:
			out.append(samples[i])
	out.append(_sample_at_arc(samples, cum, s_end))
	return out


func _build_bridge_spans() -> void:
	var road_cfg: Dictionary = theme.get("road", {})
	var bridge_alias := str(road_cfg.get("bridge_texture", ""))
	var spans: Array = road_cfg.get("bridge_spans_visual_only", [])
	if bridge_alias.is_empty() or spans.is_empty():
		return
	for span in spans:
		if not span is Dictionary:
			continue
		var f_arr: Variant = span.get("from_board_px", [])
		var t_arr: Variant = span.get("to_board_px", [])
		if not f_arr is Array or not t_arr is Array or f_arr.size() != 2 or t_arr.size() != 2:
			continue
		var from_pt := Vector2(float(f_arr[0]), float(f_arr[1]))
		var to_pt := Vector2(float(t_arr[0]), float(t_arr[1]))
		# Match against actual resampled lane geometry; disable span if layout does not align.
		for lane_index in range(lanes.size()):
			var path := _extend_ends(_rounded(lanes[lane_index], CORNER_RADIUS))
			var samples := _resample(path, SMOOTH_STEP)
			if samples.size() < 2:
				continue
			var cum := _polyline_cum_lengths(samples)
			var pf := _project_onto_polyline(from_pt, samples, cum)
			var pt := _project_onto_polyline(to_pt, samples, cum)
			if pf.x > 6.0 or pt.x > 6.0:
				continue
			var s_start := minf(pf.y, pt.y)
			var s_end := maxf(pf.y, pt.y)
			if s_end - s_start < 10.0:
				continue
			var slice := _slice_polyline_arc(samples, cum, s_start, s_end)
			var mesh := _build_bridge_mesh(slice)
			if mesh != null:
				bridge_meshes.append(mesh)
				_build_bridge_trim(slice)
				active_bridge_spans.append({
					"lane": lane_index,
					"s_start": s_start,
					"s_end": s_end,
					"from": [slice[0].x, slice[0].y],
					"to": [slice[slice.size() - 1].x, slice[slice.size() - 1].y],
				})
			break


func _build_bridge_mesh(slice: PackedVector2Array) -> ArrayMesh:
	if slice.size() < 2:
		return null
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var bridge_factors := [-1.0, -0.92, -0.78, 0.0, 0.78, 0.92, 1.0]
	var bridge_alpha := [0.0, 0.92, 1.0, 1.0, 1.0, 0.92, 0.0]
	var travelled := 0.0
	for i in range(slice.size()):
		if i > 0:
			travelled += slice[i - 1].distance_to(slice[i])
		var point := slice[i]
		var tangent := _tangent(slice, i)
		var normal := Vector2(-tangent.y, tangent.x)
		for ring in range(bridge_factors.size()):
			var offset: float = (ROAD_HALF - 0.5) * float(bridge_factors[ring])
			verts.append(point + normal * offset)
			# Plank seams run along texture U (x) and plank grain runs along V (y):
			# mapping travelled along U aligns planks perpendicular to the road tangent.
			uvs.append(Vector2(travelled / 440.0, (offset + ROAD_HALF) / 220.0))
			colors.append(Color(1.0, 1.0, 1.0, float(bridge_alpha[ring])))
	for i in range(slice.size() - 1):
		var row := i * bridge_factors.size()
		var next := row + bridge_factors.size()
		for ring in range(bridge_factors.size() - 1):
			var a := row + ring
			var b := a + 1
			var c := next + ring
			var d := c + 1
			indices.append_array(PackedInt32Array([a, c, b, b, c, d]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_bridge_trim(slice: PackedVector2Array) -> void:
	var rail_top := PackedVector2Array()
	var rail_bot := PackedVector2Array()
	var rail_offset := ROAD_HALF - 2.6
	for i in range(slice.size()):
		var point := slice[i]
		var tangent := _tangent(slice, i)
		var normal := Vector2(-tangent.y, tangent.x)
		rail_top.append(point - normal * rail_offset)
		rail_bot.append(point + normal * rail_offset)
	bridge_rails.append(rail_top)
	bridge_rails.append(rail_bot)
	var cum := _polyline_cum_lengths(slice)
	var total_len := cum[cum.size() - 1]
	if total_len > 12.0:
		var margin := minf(12.0, total_len * 0.18)
		var inner_len := maxf(0.0, total_len - margin * 2.0)
		var segments := maxi(1, int(round(inner_len / 48.0)))
		for k in range(segments + 1):
			var s := total_len * 0.5 if inner_len <= 1.0 else margin + inner_len * (float(k) / float(segments))
			var pt := _sample_at_arc(slice, cum, s)
			var p_prev := _sample_at_arc(slice, cum, maxf(0.0, s - 2.0))
			var p_next := _sample_at_arc(slice, cum, minf(total_len, s + 2.0))
			var t_vec := (p_next - p_prev).normalized()
			if t_vec.is_zero_approx():
				t_vec = Vector2.RIGHT
			var n_vec := Vector2(-t_vec.y, t_vec.x)
			bridge_posts.append(pt - n_vec * rail_offset)
			bridge_posts.append(pt + n_vec * rail_offset)
	var t0 := _tangent(slice, 0)
	var n0 := Vector2(-t0.y, t0.x)
	var t1 := _tangent(slice, slice.size() - 1)
	var n1 := Vector2(-t1.y, t1.x)
	if slice[0].x > 2.0:
		bridge_caps.append(PackedVector2Array([slice[0] - n0 * (ROAD_HALF - 1.5), slice[0] + n0 * (ROAD_HALF - 1.5)]))
	if slice[slice.size() - 1].x < BOARD_SIZE.x - 2.0:
		bridge_caps.append(PackedVector2Array([slice[slice.size() - 1] - n1 * (ROAD_HALF - 1.5), slice[slice.size() - 1] + n1 * (ROAD_HALF - 1.5)]))


func _build_road_edges() -> void:
	var road_cfg: Dictionary = theme.get("road", {})
	if float(road_cfg.get("edge_alpha", 0.0)) <= 0.001:
		return
	for lane_index in range(lanes.size()):
		var path := _extend_ends(_rounded(lanes[lane_index], CORNER_RADIUS))
		var samples := _resample(path, SMOOTH_STEP)
		if samples.size() < 2:
			continue
		var cum := _polyline_cum_lengths(samples)
		for side: float in [-1.0, 1.0]:
			var seg := PackedVector2Array()
			for i in range(samples.size()):
				var s := cum[i]
				var in_bridge := false
				for bspan in active_bridge_spans:
					if int(bspan.lane) == lane_index and s >= float(bspan.s_start) - 2.0 and s <= float(bspan.s_end) + 2.0:
						in_bridge = true
						break
				if in_bridge:
					if seg.size() >= 2:
						road_edge_lines.append(seg)
					seg = PackedVector2Array()
					continue
				var tangent := _tangent(samples, i)
				var normal := Vector2(-tangent.y, tangent.x)
				var pt: Vector2 = samples[i] + normal * ((ROAD_HALF - 1.2) * side * _terminal_width(cum[-1] - s))
				# Skip edge outline right inside road T-junctions where another lane passes over
				var inside_other := false
				for other_lane in range(lanes.size()):
					if other_lane == lane_index:
						continue
					var opath := lanes[other_lane]
					for k in range(opath.size() - 1):
						if Geometry2D.get_closest_point_to_segment(pt, opath[k], opath[k + 1]).distance_squared_to(pt) < (ROAD_HALF - 3.0) * (ROAD_HALF - 3.0):
							inside_other = true
							break
					if inside_other:
						break
				if inside_other:
					if seg.size() >= 2:
						road_edge_lines.append(seg)
					seg = PackedVector2Array()
				else:
					seg.append(pt)
			if seg.size() >= 2:
				road_edge_lines.append(seg)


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
	if not uses_terrain_sprites:
		var base_texture: Texture2D = art.texture(ground.get("base", ""))
		if base_texture:
			# Exactly the board: the texture used to overhang six pixels, which left
			# a hard-edged grass rectangle sitting on the page outside the frame.
			draw_texture_rect(base_texture, Rect2(Vector2.ZERO, BOARD_SIZE), false, Color(ground.get("tint", "#ffffff")))
		else:
			draw_rect(Rect2(0, 0, BOARD_SIZE.x, BOARD_SIZE.y), palette[0])
		var terrain_alias := str(ground.get("terrain", ""))
		if not terrain_alias.is_empty():
			var terrain_texture: Texture2D = art.texture(terrain_alias)
			if terrain_texture and not vista_touch.draw_active(self, terrain_texture, BOARD_SIZE):
				draw_texture_rect(terrain_texture, Rect2(Vector2.ZERO, BOARD_SIZE), false, Color.WHITE)
	var tile: Texture2D = art.texture(ground.get("tile", ""))
	var tile_alpha := float(ground.get("tile_alpha", .16))
	if tile and tile_alpha > 0.001:
		draw_texture_rect(tile, Rect2(Vector2.ZERO, BOARD_SIZE), true, Color(1, 1, 1, tile_alpha))
	if float(ground.get("wash_alpha", .34)) > 0.001:
		for wash in washes:
			_draw_wash(wash)
	var patch_alpha := float(ground.get("patch_alpha", .55))
	if patch_alpha > 0.001:
		for patch in patches:
			var alias := String(ground.get(String(patch.kind) + "_patch", "s5_scene_patch_" + String(patch.kind)))
			var texture: Texture2D = art.texture(alias)
			if texture == null:
				continue
			var size := Vector2(420, 300) * float(patch.scale) * (0.62 if patch.kind == "soil" else 1.0)
			draw_set_transform(patch.at, patch.rot, Vector2.ONE)
			var tint := Color(ground.get("patch_tint", "#ffffff"), patch.alpha * patch_alpha)
			draw_texture_rect(texture, Rect2(-size.x * .5, -size.y * .5, size.x, size.y), false, tint)
	draw_set_transform(Vector2.ZERO)
	# Campaign wet cells are on the path, not ornamental ponds. Old recipes
	# may contain them even when the wetland slowdown is disabled.
	if campaign_wetland < 0:
		_draw_wetland()
	var road_cfg: Dictionary = theme.get("road", {})
	var shoulder_alias := str(road_cfg.get("shoulder_texture", road_cfg.get("texture", "")))
	var road_alias := str(road_cfg.get("texture", ""))
	if shoulder_mesh:
		draw_mesh(shoulder_mesh, art.texture(shoulder_alias))
	if road_mesh:
		draw_mesh(road_mesh, art.texture(road_alias))
	if road_detail_mesh:
		draw_mesh(road_detail_mesh, art.texture(road_alias))
	if campaign_wetland == 1 and not external_wet_art:
		_draw_wet_road()
	var edge_alpha := float(road_cfg.get("edge_alpha", 0.0))
	if edge_alpha > 0.001 and not road_edge_lines.is_empty():
		var edge_ink := Color(road_cfg.get("edge_color", "#6f593f"), edge_alpha)
		for seg in road_edge_lines:
			draw_polyline(seg, edge_ink, 2.2, true)
	if not bridge_meshes.is_empty():
		var bridge_tex: Texture2D = art.texture(str(road_cfg.get("bridge_texture", "")))
		if bridge_tex != null:
			for bmesh in bridge_meshes:
				draw_mesh(bmesh, bridge_tex)
			for rail in bridge_rails:
				draw_polyline(rail, Color("6c4d35", .78), 4.2, true)
				draw_polyline(rail, Color("c99e77", .88), 2.0, true)
			for cap in bridge_caps:
				draw_polyline(cap, Color("6c4d35", .82), 3.6, true)
				draw_polyline(cap, Color("cfa680", .90), 1.6, true)
			for post in bridge_posts:
				draw_circle(post + Vector2(0, 1.2), 3.4, Color("473120", .42), true, -1, true)
				draw_circle(post, 3.0, Color("c99972", .96), true, -1, true)
				draw_arc(post, 3.0, 0.0, TAU, 12, Color("6c4d35", .85), 1.0, true)
	_draw_road_detail()
	if not verge.is_empty(): _draw_verge()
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


func _draw_wet_road() -> void:
	for point in wet_road_marks:
		# Inside the solid ribbon, even where the visual actor path rounds a
		# corner. Soft damp soil and two glints, no pond rim or reeds to peek
		# out from behind the road and read as an obstruction.
		var radius := Vector2(16.0,8.0)
		var outer := PackedVector2Array()
		var count := 20
		for i in count:
			var angle := TAU*float(i)/float(count)
			var shape := 1.0 + .10*sin(angle*3.0) + .07*cos(angle*5.0)
			var edge := Vector2.from_angle(angle)*radius*shape
			outer.append(point+edge)
		for i in count:
			draw_polygon(PackedVector2Array([point,outer[i],outer[(i+1)%count]]),
				PackedColorArray([Color("#657d72",.59),Color("#657d72",0.0),Color("#657d72",0.0)]))
		draw_line(point+Vector2(-8.0,1.0),point+Vector2(-2.0,.1),Color("#ebe9cf",.63),1.35,true)
		draw_line(point+Vector2(2.0,3.0),point+Vector2(6.0,2.5),Color("#ebe9cf",.48),1.05,true)
	if wetland_ripple_draw.is_valid() and not wet_road_marks.is_empty():
		wetland_ripple_draw.call(self)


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
	if wetland_ripple_draw.is_valid():
		wetland_ripple_draw.call(self)
	for point in wetland_cells:
		draw_circle(point + Vector2(-9, -4), 3.2, Color("cfe4cf", .5))
		draw_circle(point + Vector2(11, 6), 2.1, Color("cfe4cf", .35))
	# Standing water needs plants on the bank, otherwise the cells read as flat
	# grey puddles. A few lily pads and compact patches of grass, placed from the cell index
	# so the layout is stable across rebuilds.
	var lily: Texture2D = art.texture("s5_scene_wet_lily") if art != null else null
	var bank_grass: Texture2D = art.texture("s5_scene_grass_tuft") if art != null else null
	for point in wetland_cells:
		var seed := int(absf(point.x)) * 7 + int(absf(point.y)) * 13
		if lily != null and seed % 3 != 0:
			var at: Vector2 = point + Vector2(float(seed % 17) - 8.0, float(seed % 11) - 5.0)
			var lily_size := 19.0 + float(seed % 5)
			draw_set_transform(at, float(seed % 360) * PI / 180.0, Vector2(1, .62))
			draw_texture_rect(lily, Rect2(-lily_size * .5, -lily_size * .5, lily_size, lily_size), false, Color(1, 1, 1, .92))
			draw_set_transform(Vector2.ZERO)
		if bank_grass != null and seed % 4 == 0:
			var at2: Vector2 = point + Vector2(17.0, 3.0)
			var grass_size := 22.0 + float(seed % 6)
			draw_set_transform(at2, 0.0, Vector2(-1.0 if seed % 2 == 0 else 1.0, 1.0))
			draw_texture_rect(bank_grass, Rect2(-grass_size * .5, -grass_size * .78, grass_size, grass_size), false, Color(1, 1, 1, .9))
			draw_set_transform(Vector2.ZERO)


func _gradient_oval(at: Vector2, radii: Vector2, tint: Color) -> void:
	draw_set_transform(at, 0.0, radii / radii.x)
	draw_circle(Vector2.ZERO, radii.x, tint, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


func _draw_road_detail() -> void:
	var road_cfg: Dictionary = theme.get("road", {})
	var rut_alpha := float(road_cfg.get("rut_alpha", .17))
	if rut_alpha > 0.001:
		var rut_color: Color = Color(road_cfg.get("rut", "#6d5638"))
		for dash in ruts:
			draw_polyline(dash, Color(rut_color, rut_alpha), 3.6, true)
	var gravel_alias := str(road_cfg.get("gravel", "s5_scene_prop_stones"))
	var gravel_tex: Texture2D = art.texture(gravel_alias) if not gravel_alias.is_empty() else null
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
