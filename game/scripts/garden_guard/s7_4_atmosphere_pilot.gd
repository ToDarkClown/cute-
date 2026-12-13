extends Node2D

# World foreground: above props, roads and actors, below battle cues and HUD.
var insect_layer := Node2D.new()

func _ready() -> void:
	insect_layer.name = "InsectForeground"
	insect_layer.z_index = 1
	insect_layer.draw.connect(_draw_insects)
	add_child(insect_layer)
## Presentation-only trial for official G001 and G200. All positions use board pixels.
const BOARD := Vector2(960, 540)
const RoamingFlight := preload("res://scripts/garden_guard/s7_4_roaming_flight.gd")
const BUTTERFLY_STYLE := {"speed_scale":0.80 * 0.65, "min_trip_px":230.0, "perch_min_s":0.85, "perch_max_s":2.15, "curve_scale":1.22}
const FIREFLY_STYLE := {"speed_scale":0.50, "min_trip_px":160.0, "perch_min_s":0.75, "perch_max_s":2.55, "curve_scale":0.68}
const MASK_SIZE := Vector2i(160, 90)
const SHADE_SHADER := preload("res://scripts/garden_guard/shaders/s7_4_forest_night.gdshader")
const TORCH_ATLAS_PATH := "res://assets/garden_guard_s7_4/atmosphere/torch_atlas.png"
const FIREFLY_CORE_PATH := "res://assets/garden_guard_s7_4/atmosphere/firefly_core.png"
const SPRING_PETAL_CUP_PATH := "res://assets/garden_guard_s7_4/atmosphere/spring_petal_cup.png"
const SPRING_PETAL_SIDE_PATH := "res://assets/garden_guard_s7_4/atmosphere/spring_petal_side.png"
const FOOT := Vector2(64, 174)
const FLAME := Vector2(64, 65)
const CELL := Vector2(128, 192)
const TORCH_SCALE := 0.32
const TORCH_LIMIT := 7
const FIREFLIES := 12
const FAR_PETALS := 22
const NEAR_PETALS := 7
const SPRING_PATCHES := [Vector2(152, 91), Vector2(306, 78), Vector2(655, 64),
	Vector2(841, 105), Vector2(143, 394), Vector2(373, 407), Vector2(570, 448), Vector2(799, 443)]
const ANCHORS := [Vector2(112, 161), Vector2(182, 241), Vector2(333, 109),
	Vector2(438, 103), Vector2(531, 298), Vector2(625, 219), Vector2(742, 294)]

var mode := ""
var shade: ColorRect
var torches := PackedVector2Array()
var petals: Array[Vector4] = []
var flies: Array[Vector4] = []
var spring_patches := PackedVector2Array()
var butterflies := PackedVector2Array()
var butterfly_tracks: Array[RoamingFlight] = []
var firefly_tracks: Array[RoamingFlight] = []
var roam_perches := PackedVector2Array()
var _roam_roads: Array[Vector2] = []
var _firefly_lum := PackedFloat32Array()
var blockers := PackedVector2Array()
var clock := 0.0
var last_sample := -1
var reduced := false
var dense := false
var night_material: ShaderMaterial
var torch_atlas: Texture2D
var firefly_core: Texture2D
var petal_cup: Texture2D
var petal_side: Texture2D
var scenery_feedback: RefCounted

static func mode_for(level_id: String, visual_id: String) -> String:
	if level_id.length() != 4 or not level_id.begins_with("G") or not level_id.substr(1).is_valid_int():
		return ""
	if visual_id in ["s74_spring", "s74_spring_region"]:
		return "spring"
	if visual_id in ["s74_forest", "s74_forest_region"]:
		return "forest"
	var number := int(level_id.substr(1))
	if number >= 201 and number <= 250 and visual_id in ["s74_snow", "s74_snow_region"]:
		return "snow"
	if number >= 251 and number <= 300 and visual_id in ["s74_ancient", "s74_ancient_region"]:
		return "ancient"
	if number >= 51 and number <= 100 and visual_id in ["s74_summer", "s74_summer_region"]:
		return "summer"
	if number >= 101 and number <= 150 and visual_id in ["s74_autumn", "s74_autumn_region"]:
		return "autumn"
	return ""

func configure(next_mode: String, roads: Array[Vector2], occupied: PackedVector2Array,
		goals: Array[Vector2], fixtures: PackedVector2Array, level_id: String,
		perches: PackedVector2Array = PackedVector2Array(), spring_prop_keepout := Rect2(),
		spring_ground_keepouts: Array[Rect2] = []) -> void:
	mode = next_mode
	visible = not mode.is_empty()
	shade.hide()
	torches.clear()
	petals.clear()
	flies.clear()
	spring_patches.clear()
	butterflies.clear()
	butterfly_tracks.clear()
	firefly_tracks.clear()
	roam_perches = perches.duplicate()
	_roam_roads.assign(roads if next_mode == "forest" else [])
	_firefly_lum.clear()
	clock = 0.0
	last_sample = -1
	dense = false
	blockers = occupied.duplicate()
	for goal in goals:
		blockers.append(goal)
	if mode == "spring":
		if petal_cup == null:
			petal_cup = load(SPRING_PETAL_CUP_PATH)
			petal_side = load(SPRING_PETAL_SIDE_PATH)
		var wind := RandomNumberGenerator.new()
		wind.seed = 41001
		for i in range(FAR_PETALS + NEAR_PETALS):
			petals.append(Vector4(wind.randf(), wind.randf(), wind.randf(), wind.randf()))
		_place_spring_details(roads, occupied, goals, fixtures, spring_prop_keepout, spring_ground_keepouts)
		butterfly_tracks = _make_roamers(roam_perches, 4, 41001 + int(level_id.substr(1)), BUTTERFLY_STYLE)
		for insect in butterfly_tracks:
			butterflies.append(insect.position)
	elif mode == "forest":
		if torch_atlas == null:
			torch_atlas = load(TORCH_ATLAS_PATH)
			firefly_core = load(FIREFLY_CORE_PATH)
		if level_id == "G200":
			_place_torches(roads, occupied, goals, fixtures)
		if torches.size() < 4:
			_place_route_torches(roads, occupied, goals, fixtures)
		var fly_rng := RandomNumberGenerator.new()
		fly_rng.seed = 41200
		var night_perches := PackedVector2Array()
		for point in roam_perches:
			if not _near(point, roads, 49.0) and not _near(point, occupied, 43.0) and not _near(point, goals, 85.0):
				night_perches.append(point)
		if night_perches.size() < 5:
			night_perches = roam_perches
		roam_perches = night_perches
		firefly_tracks = _make_roamers(roam_perches, FIREFLIES, 41200 + int(level_id.substr(1)), FIREFLY_STYLE)
		for insect in firefly_tracks:
			var p := insect.position
			flies.append(Vector4(p.x, p.y, fly_rng.randf_range(0.0, TAU), fly_rng.randf_range(0.76, 1.25)))
		_firefly_lum.resize(flies.size())
		night_material = ShaderMaterial.new()
		night_material.shader = SHADE_SHADER
		night_material.set_shader_parameter("readability", _readability_mask(roads, occupied, goals))
		shade.material = night_material
		shade.show()
	_update_visuals()

static func spring_clump_bounds(at: Vector2) -> Rect2:
	return Rect2(at + Vector2(-29,-34),Vector2(58,45))


func _place_spring_details(roads: Array[Vector2], occupied: PackedVector2Array,
		goals: Array[Vector2], fixtures: PackedVector2Array, spring_prop_keepout: Rect2,
		ground_keepouts: Array[Rect2]) -> void:
	for anchor: Vector2 in SPRING_PATCHES:
		for delta: Vector2 in [Vector2.ZERO, Vector2(19, 12), Vector2(-21, -10), Vector2(8, -22), Vector2(-10, 23)]:
			var p := anchor + delta
			if spring_prop_keepout.has_area() and spring_prop_keepout.has_point(p):
				continue
			var plant := spring_clump_bounds(p)
			if ground_keepouts.any(func(r): return r.grow(3.0).intersects(plant)):
				continue
			if _near(p, roads, 57.0) or _near(p, occupied, 46.0) or _near(p, goals, 90.0) or _near(p, fixtures, 47.0):
				continue
			spring_patches.append(p)
			break

static func _make_roamers(points: PackedVector2Array, count: int, seed: int, style: Dictionary) -> Array[RoamingFlight]:
	var result: Array[RoamingFlight] = []
	if points.is_empty():
		return result
	var chosen := PackedVector2Array()
	for i in range(count):
		var start := posmod(seed + i * 17, points.size())
		if not chosen.is_empty() and chosen.size() < points.size():
			var best := -1.0
			for j in range(points.size()):
				var clearance := INF
				for p in chosen:
					clearance = minf(clearance, points[j].distance_squared_to(p))
				if clearance > best:
					best = clearance
					start = j
		chosen.append(points[start])
		var insect := RoamingFlight.new()
		insect.configure(points, seed + i * 733, start, style)
		result.append(insect)
	return result

func insect_debug() -> Dictionary:
	var count := 0
	var arrived := 0
	var longest := 0.0
	var spots := PackedVector2Array()
	var insects := firefly_tracks if mode == "forest" else butterfly_tracks
	for insect in insects:
		count += int(insect.perched)
		arrived += insect.arrivals
		longest = maxf(longest, insect.last_trip_px)
		spots.append(insect.position)
	return {"count":insects.size(), "perches":roam_perches.size(), "perched":count,
		"arrivals":arrived, "longest_trip":longest, "positions":spots}

func _place_torches(roads: Array[Vector2], occupied: PackedVector2Array,
		goals: Array[Vector2], fixtures: PackedVector2Array) -> void:
	for anchor: Vector2 in ANCHORS:
		var best := Vector2.ZERO
		var best_score := INF
		for y in range(-32, 33, 8):
			for x in range(-32, 33, 8):
				var p := anchor + Vector2(x, y)
				if not Rect2(24.0, 68.0, 888.0, 440.0).has_point(p):
					continue
				if _near(p, roads, 33.0) or _near(p, occupied, 29.0) or _near(p, goals, 96.0):
					continue
				if _near(p, fixtures, 19.0) or _near(p, torches, 74.0):
					continue
				if not _near(p, roads, 99.0):
					continue
				var score := p.distance_squared_to(anchor)
				if score < best_score:
					best_score = score
					best = p
		if best_score < INF:
			torches.append(best)

func _place_route_torches(roads: Array[Vector2], occupied: PackedVector2Array,
		goals: Array[Vector2], fixtures: PackedVector2Array) -> void:
	# Ordinary regional maps do not have G200's authored coordinates. Find
	# banks beside the actual lane geometry and cover long gaps first.
	var candidates := PackedVector2Array()
	for i in range(2, roads.size() - 2, 3):
		var tangent := roads[i + 1] - roads[i - 1]
		if tangent.length_squared() < 4.0 or tangent.length_squared() > 28.0 * 28.0:
			continue
		var normal := tangent.normalized().orthogonal()
		for side in [-1.0, 1.0]:
			for distance in [41.0, 57.0, 72.0]:
				var p := roads[i] + normal * float(side) * float(distance)
				if not Rect2(29, 63, 882, 449).has_point(p):
					continue
				if _near(p, roads, 35.0) or _near(p, occupied, 32.0) or _near(p, goals, 95.0) or _near(p, fixtures, 22.0):
					continue
				candidates.append(p)
	# Use a board-sized safe fallback as well for unusual tight curves.
	if candidates.size() < TORCH_LIMIT * 2:
		for y in range(68, 520, 21):
			for x in range(35, 915, 23):
				var p := Vector2(x, y)
				if not _near(p, roads, 86.0) or _near(p, roads, 35.0) or _near(p, occupied, 32.0) or _near(p, goals, 95.0) or _near(p, fixtures, 22.0):
					continue
				candidates.append(p)
	while torches.size() < TORCH_LIMIT:
		var uncovered := PackedVector2Array()
		for q: Vector2 in roads:
			if not _near(q, torches, 94.0):
				uncovered.append(q)
		if uncovered.is_empty():
			break
		var best := Vector2.ZERO
		var best_score := 0.0
		for p: Vector2 in candidates:
			if _near(p, torches, 101.0):
				continue
			var score := 0.0
			for q: Vector2 in uncovered:
				var d2 := p.distance_squared_to(q)
				if d2 < 129.0 * 129.0:
					score += 1.0 - d2 / (129.0 * 129.0)
			if score > best_score:
				best_score = score
				best = p
		if best_score <= 0.20:
			break
		torches.append(best)

static func _near(p: Vector2, points, radius: float) -> bool:
	var r2 := radius * radius
	for q: Vector2 in points:
		if p.distance_squared_to(q) < r2:
			return true
	return false

func _readability_mask(roads: Array[Vector2], occupied: PackedVector2Array, goals: Array[Vector2]) -> ImageTexture:
	var field := PackedByteArray()
	field.resize(MASK_SIZE.x * MASK_SIZE.y)
	for p in roads:
		_stamp(field, p, 23.0, 56.0, 0.60)
	for p in occupied:
		_stamp(field, p, 16.0, 36.0, 0.69)
	for p in goals:
		_stamp(field, p, 24.0, 65.0, 0.72)
	return ImageTexture.create_from_image(Image.create_from_data(MASK_SIZE.x, MASK_SIZE.y, false, Image.FORMAT_L8, field))

static func _stamp(field: PackedByteArray, center: Vector2, core: float, radius: float, strength: float) -> void:
	var step := BOARD / Vector2(MASK_SIZE)
	var lo := Vector2i(((center - Vector2.ONE * radius) / step).floor()).clamp(Vector2i.ZERO, MASK_SIZE - Vector2i.ONE)
	var hi := Vector2i(((center + Vector2.ONE * radius) / step).ceil()).clamp(Vector2i.ZERO, MASK_SIZE - Vector2i.ONE)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var d := center.distance_to((Vector2(x, y) + Vector2(0.5, 0.5)) * step)
			if d >= radius:
				continue
			var value := roundi(255.0 * strength * (1.0 - smoothstep(core, radius, d)))
			var index := y * MASK_SIZE.x + x
			if value > field[index]:
				field[index] = value

func advance(dt: float, awake: bool, reduce_motion: bool, crowded: bool) -> void:
	if mode.is_empty():
		return
	var dirty := reduced != reduce_motion or dense != crowded
	reduced = reduce_motion
	dense = crowded
	if awake and not reduced:
		clock += dt
		if mode == "spring" and not dense:
			for insect in butterfly_tracks:
				insect.advance(dt)
		elif mode == "forest":
			for i in range(mini(firefly_tracks.size(), 6 if dense else FIREFLIES)):
				firefly_tracks[i].advance(dt)
	var sample := floori(clock * 30.0)
	if dirty or sample != last_sample:
		last_sample = sample
		_update_visuals()

func _time() -> float:
	return 0.0 if reduced else clock

func _firefly_clearance(p: Vector2) -> float:
	# Full-map flight is allowed; passing over a route or a pad dims the orb.
	var road := 3600.0
	for q in _roam_roads:
		road = minf(road, p.distance_squared_to(q))
	var pad := 2304.0
	for q in blockers:
		pad = minf(pad, p.distance_squared_to(q))
	return minf(lerpf(0.28, 1.0, smoothstep(380.0, 3600.0, road)),
		lerpf(0.30, 1.0, smoothstep(280.0, 2304.0, pad)))

func _fly_strength(row: Vector4, t: float) -> float:
	return 0.77 + 0.20 * sin(t * (0.91 + row.w * 0.21) + row.z)

func _update_visuals() -> void:
	if mode == "forest":
		var t := _time()
		var lamps := PackedVector4Array()
		var motes := PackedVector4Array()
		lamps.resize(TORCH_LIMIT)
		motes.resize(FIREFLIES)
		for i in range(torches.size()):
			var p := torches[i] + (FLAME - FOOT) * TORCH_SCALE * 0.44
			lamps[i] = Vector4(p.x, p.y, 140.0 + float(i % 3) * 7.0,
				0.91 if reduced else 0.91 + 0.036 * sin(t * 5.0 + float(i) * 2.1))
		var count := mini(flies.size(), 6 if dense or reduced else FIREFLIES)
		for i in range(count):
			var p := firefly_tracks[i].position
			_firefly_lum[i] = _fly_strength(flies[i], t) * _firefly_clearance(p)
			motes[i] = Vector4(p.x, p.y, 39.0, _firefly_lum[i] * 0.61)
		night_material.set_shader_parameter("lamps", lamps)
		night_material.set_shader_parameter("motes", motes)
	queue_redraw()
	insect_layer.queue_redraw()

func _draw() -> void:
	match mode:
		"forest":
			_draw_forest()
		"spring":
			_draw_spring_ground()
			_draw_petals()

func _draw_forest() -> void:
	var t := _time()
	for i in range(torches.size()):
		var frame := 6 if reduced else posmod(floori(t * 12.0) + i * 3, 16)
		var row := floori(float(frame) / 4.0)
		var src := Rect2(Vector2(frame % 4, row) * CELL, CELL)
		var dst := Rect2(torches[i] - FOOT * TORCH_SCALE, CELL * TORCH_SCALE)
		var glow := 1.0
		if scenery_feedback != null:
			var key := "torch_%d" % i
			dst = scenery_feedback.anchored_rect(dst, torches[i], scenery_feedback.flat_scale(key))
			scenery_feedback.register_flat(key, torch_atlas, dst, src)
			glow = scenery_feedback.flat_brightness(key)
		draw_texture_rect_region(torch_atlas, dst, src, Color(glow, glow, glow))
func _draw_insects() -> void:
	if mode == "forest":
		for i in range(mini(flies.size(), 6 if dense or reduced else FIREFLIES)):
			var p := firefly_tracks[i].position
			var r := 4.2 + float(i % 3) * 0.55
			# The map lighting can dim over roads without hiding the insect itself.
			var alpha := maxf(0.58, _firefly_lum[i])
			insect_layer.draw_texture_rect(firefly_core, Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2.0),
				false, Color(1.0, 1.0, 0.76, alpha))
			insect_layer.draw_circle(p, 0.95, Color(1.0, 0.98, 0.73, alpha), true, -1.0, true)
	elif mode == "spring" and not dense and not reduced:
		for i in range(butterfly_tracks.size()):
			_draw_butterfly(butterfly_tracks[i], i, _time())

func _draw_spring_ground() -> void:
	var t := _time()
	for i in range(spring_patches.size()):
		var p := spring_patches[i]
		_draw_spring_clump(p, i, t)

func _draw_spring_clump(at: Vector2, index: int, t: float) -> void:
	# A few hand-planted clumps. Bases stay rooted; only tips and heads sway.
	var seed := float(index) * 1.66
	var breeze := sin(t * 1.68 + at.x * 0.016) * 2.4 + sin(t * 0.63 + seed) * 1.5
	var palettes := [Color("7f9855"), Color("91a966"), Color("a5b579")]
	for sprig in range(2):
		var base := at + Vector2(float(sprig) * 15.0 - 7.0, float(sprig) * 4.0)
		draw_set_transform(base, 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 10.0, Color(0.30, 0.44, 0.23, 0.15), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		for j in range(5):
			var n := float(j - 2)
			var base_leaf := base + Vector2(n * 2.0, 0.65 * absf(n))
			var h := 8.0 + fposmod(float(index * 7 + j * 11 + sprig * 5), 11.0)
			var bend := n * 4.0 + breeze * (0.8 + h * 0.02)
			var tip := base_leaf + Vector2(bend, -h)
			var mid := base_leaf + Vector2(bend * 0.28, -h * 0.55)
			var ink: Color = palettes[(index + sprig + j) % 3]
			draw_colored_polygon(PackedVector2Array([base_leaf + Vector2(-1.1, 0), mid + Vector2(-2.1, 0),
				tip, mid + Vector2(1.5, -0.3), base_leaf + Vector2(1.2, 0.8)]), ink)
			draw_polyline(PackedVector2Array([base_leaf, mid, tip]), ink.lightened(0.30), 0.65, true)
		if sprig == 0 or index % 3 == 1:
			var head := base + Vector2(3.0 + breeze * 1.2, -22.0 - float(index % 3) * 2.0)
			draw_polyline(PackedVector2Array([base, base.lerp(head, 0.5) + Vector2(-2, 0), head]), Color("80985f"), 1.4, true)
			var petals_color := Color("f3cdab") if index % 2 == 0 else Color("f6e7b7")
			for limb in range(5):
				draw_circle(head + Vector2.from_angle(float(limb) * TAU / 5.0) * 2.15, 1.8, petals_color, true, -1.0, true)
			draw_circle(head, 1.35, Color("d8a567"), true, -1.0, true)


func _butterfly_bob(index: int, t: float) -> float:
	var phase := float(index) * 2.4
	return 2.7 * sin(t * 5.6 + phase) + 0.8 * sin(t * 2.9 + phase)

func _draw_butterfly(insect: RoamingFlight, index: int, t: float) -> void:
	var phase := float(index) * 2.4
	var track := insect.position
	var bob := 0.0 if insect.perched else _butterfly_bob(index, t)
	var p := track + Vector2(0.0, bob)
	var wing := 0.34 if insect.perched else 0.42 + 0.58 * pow(0.5 + 0.5 * sin(t * 12.4 + phase), 1.4)
	var angle := insect.heading + PI * 0.5
	var outer := Color("e9be78") if index % 2 == 0 else Color("da9e92")
	var inner := Color("fff0b4") if index % 2 == 0 else Color("f9d4be")
	insect_layer.draw_set_transform(track + Vector2(4.0, 11.0), 0.0, Vector2(1.0, 0.32))
	insect_layer.draw_circle(Vector2.ZERO, 5.2 - bob * 0.10, Color(0.26, 0.35, 0.20, 0.14 + bob * 0.007), true, -1.0, true)
	insect_layer.draw_set_transform(p, angle, Vector2(wing, 1.0))
	for side in [-1.0, 1.0]:
		var sx := float(side)
		var silhouette := PackedVector2Array([Vector2.ZERO, Vector2(sx * 5.0, -6.5),
			Vector2(sx * 9.1, -6.7), Vector2(sx * 10.1, -3.1), Vector2(sx * 8.0, 0.7),
			Vector2(sx * 7.4, 4.7), Vector2(sx * 4.0, 5.3), Vector2(sx * 1.8, 2.5)])
		insect_layer.draw_colored_polygon(silhouette, outer)
		insect_layer.draw_colored_polygon(PackedVector2Array([Vector2(sx * 1.8, -0.3), Vector2(sx * 5.4, -5.3),
			Vector2(sx * 8.3, -5.5), Vector2(sx * 8.0, -2.1), Vector2(sx * 5.3, 0.2)]), inner)
		insect_layer.draw_circle(Vector2(sx * 4.7, 2.6), 1.3, inner, true, -1.0, true)
	insect_layer.draw_set_transform(p, angle)
	insect_layer.draw_line(Vector2(0, -3.9), Vector2(0, 3.2), Color("936b56"), 1.45, true)
	insect_layer.draw_line(Vector2(0, -3.2), Vector2(-2.3, -6.0), Color("936b56"), 0.65, true)
	insect_layer.draw_line(Vector2(0, -3.2), Vector2(2.3, -6.0), Color("936b56"), 0.65, true)
	insect_layer.draw_set_transform(Vector2.ZERO)

func _draw_petals() -> void:
	var t := _time()
	var count := 13 if dense or reduced else petals.size()
	for i in range(count):
		var s := petals[i]
		var close := i >= FAR_PETALS
		var x := fposmod(s.x * 1000.0 + t * lerpf(11.0, 27.0, s.z), 1000.0) - 20.0
		var y := fposmod(s.y * 580.0 + t * lerpf(3.0, 8.0, s.w), 580.0) - 20.0
		var p := Vector2(x + 15.0 * sin(t * 0.61 + s.w * TAU),
			y + 11.0 * sin(t * 0.41 + s.z * TAU))
		var margin := minf(minf(p.x, BOARD.x - p.x), minf(p.y, BOARD.y - p.y))
		var alpha := smoothstep(0.0, 27.0, margin) * (0.96 if close else 0.78)
		if _near(p, blockers, 24.0):
			alpha *= 0.42
		if alpha < 0.02:
			continue
		var size := lerpf(10.0, 15.5, s.w) + (5.0 if close else 0.0)
		var theta := s.y * TAU + sin(t * 1.12 + s.z * TAU) * 0.64 + t * (s.x - 0.5) * 0.5
		draw_set_transform(p, theta)
		var rect := Rect2(Vector2(-0.5, -0.39) * size, Vector2(1.0, 0.78) * size)
		draw_texture_rect(petal_side if i % 3 == 0 else petal_cup, rect, false, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO)
