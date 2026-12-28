extends Node2D

# World foreground: above props, roads and actors, below battle cues and HUD.
var insect_layer := Node2D.new()

func _ready() -> void:
	insect_layer.name = "InsectForeground"
	insect_layer.z_index = 1
	insect_layer.draw.connect(_draw_insects)
	add_child(insect_layer)
## Summer board-local scenery only. No battle state, input or gameplay RNG.
const BOARD := Rect2(0.0, 0.0, 960.0, 540.0)
const PLANT_CAP := 6
const INSECT_CAP := 3
const FRAMES := 0.042
const RoamingFlight = preload("res://scripts/garden_guard/s7_4_roaming_flight.gd")
const DragonflyArt = preload("res://scripts/garden_guard/s7_4_dragonfly_art.gd")
const SAFE_FLIGHT_BOARD := Rect2(10.0, 10.0, 940.0, 520.0)
const FLY_SEED := 7314001
const PERCH_CAP := 32
const FLIGHT_CELL := 12.0
const FLIGHT_COLS := 80
const FLIGHT_ROWS := 45
const PLANT_SLOTS := [
	# Clear pockets verified against the installed G100 sample sprite rectangles.
	Vector2(116, 283), Vector2(508, 258), Vector2(565, 322),
	Vector2(831, 375), Vector2(176, 523), Vector2(872, 499),
	Vector2(255, 299), Vector2(309, 274), Vector2(505, 317),
	Vector2(342, 319), Vector2(831, 375), Vector2(768, 478),
	Vector2(542, 481), Vector2(197, 474), Vector2(54, 479),
	Vector2(106, 329), Vector2(85, 254), Vector2(265, 359),
	Vector2(508, 258), Vector2(565, 322), Vector2(892, 419),
	Vector2(803, 348), Vector2(45, 261), Vector2(299, 497),
	Vector2(613, 491), Vector2(239, 68), Vector2(317, 68),
	Vector2(470, 345), Vector2(529, 332), Vector2(869, 483),
	Vector2(792, 489), Vector2(903, 485), Vector2(95, 482),
	Vector2(584, 538), Vector2(323, 519), Vector2(827, 367),
]
const FLOWER_COLORS := [
	Color(0.97, 0.72, 0.27, 0.92),
	Color(0.97, 0.58, 0.42, 0.90),
	Color(1.0, 0.85, 0.58, 0.94),
]

var _plants: Array[Vector2] = []
var _flights: Array = []
var _perches := PackedVector2Array()
var _longest_trip_px := 0.0
var _prop_bounds: Array[Rect2] = []
var _water_rects: Array[Rect2] = []
var _wet_points := PackedVector2Array()
var _flight_mask := PackedByteArray()
var _scene_perches := 0
var _flower_perches := 0
var _level := 0
var _sample_brook := false
var _phase := 0.0
# Defaults to native individual circles; only injectable for isolated equivalence tests.
var flower_sequence_painter:Callable
var _tick := 0.0
var _reduced := false
var _dense := false


const Journey := preload("res://scripts/garden_guard/s7_region_journey.gd")

func configure(roads: Array[Vector2], occupied: PackedVector2Array, goals: Array[Vector2], fixtures: PackedVector2Array, theme: Dictionary) -> void:
	_plants.clear()
	_flights.clear()
	_perches = PackedVector2Array()
	_longest_trip_px = 0.0
	_prop_bounds.clear()
	_water_rects.clear()
	_wet_points.clear()
	_flight_mask.clear()
	_scene_perches = 0
	_flower_perches = 0
	var level_key := str(theme.get("atmosphere_level_id", theme.get("sample_level", ""))).trim_prefix("G")
	_level = int(level_key) if level_key.is_valid_int() else 0
	var ground: Dictionary = theme.get("ground", {})
	_sample_brook = _level == 100 and str(ground.get("terrain", "")) == "s74_summer_terrain"
	_phase = 0.0
	_tick = 0.0
	for box in theme.get("summer_life_prop_rects", []):
		if box is Rect2 and box.size.x > 0.0 and box.size.y > 0.0:
			_prop_bounds.append(box)
	if str(theme.get("atmosphere_region",Journey.override_for("G%03d" % _level))) != "region-02":
		queue_redraw()
		insect_layer.queue_redraw()
		return
	var wet_data: Variant = theme.get("summer_life_wetland_points", PackedVector2Array())
	if wet_data is PackedVector2Array or wet_data is Array:
		for p in wet_data:
			if p is Vector2 and p.is_finite():
				_wet_points.append(p)
	for box in theme.get("summer_life_water_rects", []):
		if box is Rect2 and box.size.x > 0.0 and box.size.y > 0.0:
			_water_rects.append(box)
	_prepare_flight_mask(roads, occupied, goals)
	if _sample_brook:
		for center in PLANT_SLOTS:
			var footprint := _plant_box(center)
			if _clear(footprint, roads, occupied, goals, fixtures) and _spread(center, _plants, 55.0):
				_plants.append(center)
			if _plants.size() >= PLANT_CAP:
				break
	if _plants.size() < PLANT_CAP:
		_fill_plant_pockets(roads, occupied, goals, fixtures)
	_configure_roam(fixtures, theme)
	DragonflyArt.warm()
	queue_redraw()
	insect_layer.queue_redraw()


func advance(dt: float, awake: bool, reduced: bool, dense: bool) -> void:
	var changed := reduced != _reduced or dense != _dense
	_reduced = reduced
	_dense = dense
	if changed:
		queue_redraw()
		insect_layer.queue_redraw()
	if not awake or _reduced or (_plants.is_empty() and _flights.is_empty()):
		return
	var step := clampf(dt, 0.0, 0.1)
	_phase += step
	for i in _visible_insects():
		var flight = _flights[i]
		flight.advance(step)
		_longest_trip_px = maxf(_longest_trip_px, flight.last_trip_px)
	_tick -= step
	if _tick <= 0.0:
		_tick = FRAMES
		queue_redraw()
		insect_layer.queue_redraw()


func _configure_roam(fixtures: PackedVector2Array, theme: Dictionary) -> void:
	var source: PackedVector2Array = theme.get("summer_roam_perches", PackedVector2Array())
	for point in source:
		if _perches.size() >= PERCH_CAP:
			break
		_try_roam_perch(point, fixtures)
	_scene_perches = _perches.size()
	if _perches.size() < INSECT_CAP:
		# A rendered bloom is a real perch, unlike a free-floating offset from
		# a prop. Use it only when this scene has too few structural perches.
		for i in _plants.size():
			var stalk_length := 6.3 + float((i * 2 + 1) % 4) * 1.3
			var top := _plants[i] + Vector2(0.0, 1.50 - stalk_length)
			_try_roam_perch(top, PackedVector2Array())
	_flower_perches = _perches.size() - _scene_perches
	if _perches.size() < 2:
		return

	var chosen := PackedInt32Array()
	for i in mini(INSECT_CAP, _perches.size()):
		var best := 0
		if not chosen.is_empty():
			var biggest_gap := -1.0
			for j in _perches.size():
				if chosen.has(j):
					continue
				var gap := INF
				for earlier in chosen:
					gap = minf(gap, _perches[j].distance_squared_to(_perches[earlier]))
				if gap > biggest_gap:
					biggest_gap = gap
					best = j
		chosen.append(best)
		var flight = RoamingFlight.new()
		flight.configure(_perches, FLY_SEED + (_level - 100) * 4271 + i * 7193, best)
		_flights.append(flight)


func _try_roam_perch(point: Vector2, fixtures: PackedVector2Array) -> void:
	if not point.is_finite() or not _perch_allowed(point):
		return
	if _water_excludes(Rect2(point - Vector2(3, 3), Vector2(6, 6))):
		return
	for fixture in fixtures:
		if fixture.distance_squared_to(point) < 17.0 * 17.0:
			return
	for earlier in _perches:
		if earlier.distance_squared_to(point) < 29.0 * 29.0:
			return
	_perches.append(point)


func _fill_plant_pockets(roads: Array[Vector2], occupied: PackedVector2Array, goals: Array[Vector2], fixtures: PackedVector2Array) -> void:
	# Staggered stage-local candidates. Test the complete painted footprint,
	# not its center, against the actual protected geometry for this map.
	var available: Array[Vector2] = []
	for row in range(16):
		for col in range(30):
			var px: int = 26 + col * 31 + posmod(col * 7 + row * 3 + _level * 9, 13) - 6
			var py: int = 26 + row * 32 + posmod(row * 5 + col * 2 + _level * 7, 13) - 6
			var center := Vector2(px, py)
			if _spread(center, _plants, 55.0) and _clear(_plant_box(center), roads, occupied, goals, fixtures):
				available.append(center)
	while _plants.size() < PLANT_CAP and not available.is_empty():
		var best := -1
		var best_score := -1.0
		for i in available.size():
			var center := available[i]
			if not _spread(center, _plants, 55.0):
				continue
			var nearest := 210.0 * 210.0
			for placed in _plants:
				nearest = minf(nearest, placed.distance_squared_to(center))
			var offset := posmod(floori(center.x) * 37 + floori(center.y) * 53 + _level * 17, 671)
			var score := nearest + float(offset)
			if score > best_score:
				best_score = score
				best = i
		if best < 0:
			break
		_plants.append(available[best])
		available.remove_at(best)


func _spread(center: Vector2, taken: Array[Vector2], gap: float) -> bool:
	for previous in taken:
		if previous.distance_squared_to(center) < gap * gap:
			return false
	return true


func _clear(footprint: Rect2, roads: Array[Vector2], occupied: PackedVector2Array, goals: Array[Vector2], fixtures: PackedVector2Array) -> bool:
	if not BOARD.encloses(footprint) or _water_excludes(footprint):
		return false
	var road_box := footprint.grow(34.0)
	for point in roads:
		if road_box.has_point(point):
			return false
	var pad_box := footprint.grow(24.0)
	for point in occupied:
		if pad_box.has_point(point):
			return false
	var goal_box := footprint.grow(55.0)
	for point in goals:
		if goal_box.has_point(point):
			return false
	var fixture_box := footprint.grow(29.0)
	for point in fixtures:
		if fixture_box.has_point(point):
			return false
	for prop_bounds in _prop_bounds:
		if prop_bounds.grow(2.0).intersects(footprint):
			return false
	return true


static func _plant_box(at: Vector2) -> Rect2:
	return Rect2(at + Vector2(-12, -14), Vector2(25, 19))


func _water_excludes(footprint: Rect2) -> bool:
	var wet_pad := footprint.grow(34.0)
	for p in _wet_points:
		if wet_pad.has_point(p):
			return true
	for box in _water_rects:
		if box.grow(2.0).intersects(footprint):
			return true
	if _sample_brook:
		# G100 has an authored continuous decorative brook independent of
		# wetland cells. Reserve the full recorded width plus bank padding.
		for y in [footprint.position.y, footprint.get_center().y, footprint.end.y]:
			var row_y := float(y)
			var along := 149.0 + 33.0 * sin((row_y - 120.0) / 117.0) + 0.030 * row_y
			along += 22.0 * exp(-pow((row_y - 315.0) / 63.0, 2.0))
			along -= 36.0 * exp(-pow((row_y - 200.0) / 25.0, 2.0)) + 8.0 * exp(-pow((row_y - 368.0) / 24.0, 2.0))
			var half := 41.0 + 13.0 * pow(sin(row_y / 53.0 + 0.44), 2.0)
			half += 15.0 * exp(-pow((row_y - 317.0) / 72.0, 2.0)) + 6.0
			if footprint.position.x < along + half and footprint.end.x > along - half:
				return true
	return false


func _prepare_flight_mask(roads: Array[Vector2], occupied: PackedVector2Array, goals: Array[Vector2]) -> void:
	_flight_mask.resize(FLIGHT_COLS * FLIGHT_ROWS)
	_flight_mask.fill(0)
	# Conservative paint protection for the complete dragonfly wing span.
	# One precomputed lookup during each draw, no search through routes.
	for p in roads:
		_mask_circle(p, 33.0)
	for p in occupied:
		_mask_circle(p, 24.0)
	for p in goals:
		_mask_circle(p, 45.0)


func _mask_circle(at: Vector2, radius: float) -> void:
	var x0 := clampi(floori((at.x - radius) / FLIGHT_CELL), 0, FLIGHT_COLS - 1)
	var x1 := clampi(floori((at.x + radius) / FLIGHT_CELL), 0, FLIGHT_COLS - 1)
	var y0 := clampi(floori((at.y - radius) / FLIGHT_CELL), 0, FLIGHT_ROWS - 1)
	var y1 := clampi(floori((at.y + radius) / FLIGHT_CELL), 0, FLIGHT_ROWS - 1)
	var square := radius * radius
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var closest := Vector2(clampf(at.x, float(x) * FLIGHT_CELL, float(x + 1) * FLIGHT_CELL), clampf(at.y, float(y) * FLIGHT_CELL, float(y + 1) * FLIGHT_CELL))
			if at.distance_squared_to(closest) <= square:
				_flight_mask[y * FLIGHT_COLS + x] = 1


func _perch_allowed(point: Vector2) -> bool:
	if _flight_mask.is_empty() or not SAFE_FLIGHT_BOARD.has_point(point):
		return false
	var index := floori(point.y / FLIGHT_CELL) * FLIGHT_COLS + floori(point.x / FLIGHT_CELL)
	return _flight_mask[index] == 0


func _draw() -> void:
	for i in _plants.size():
		_draw_spray(_plants[i], i)


func _draw_insects() -> void:
	for i in _visible_insects():
		var flight = _flights[i]
		# Only landings use the exclusion mask. In flight, cross every type of terrain.
		if BOARD.has_point(flight.position):
			DragonflyArt.paint(insect_layer, flight.position, flight.heading, flight.perched, _phase, i)


func _draw_spray(root: Vector2, i: int) -> void:
	var wave := 0.0 if _reduced or (_dense and i % 2 != 0) else sin(_phase * 2.1 + float(i) * 2.3)
	var stalk := Color(0.23, 0.43, 0.26, 0.92)
	for j in 3:
		var base := root + Vector2(float(j - 1) * 5.4, float(j % 2) * 2.2)
		var length := 6.3 + float((i * 2 + j) % 4) * 1.3
		var top := base + Vector2(float(j - 1) * 2.05 + wave * (0.82 + 0.39 * float(j)), -length)
		var middle := base.lerp(top, 0.55)
		draw_polyline(PackedVector2Array([base, middle, top]), stalk, 1.02, true)
		var side := -1.0 if (i + j) % 2 == 0 else 1.0
		draw_colored_polygon(PackedVector2Array([middle, middle + Vector2(side * 1.9, -2.45), middle + Vector2(side * 3.55, -2.7), middle + Vector2(side * 2.33, 0.10)]), Color(0.43, 0.61, 0.30, 0.89))
		var bloom: Color = FLOWER_COLORS[(i + 2 * j) % FLOWER_COLORS.size()]
		if flower_sequence_painter.is_valid():
			flower_sequence_painter.call(self,top,float(i % 3)*0.77,bloom,false);continue
		for k in 5:
			var a := TAU * float(k) / 5.0 + float(i % 3) * 0.77
			draw_circle(top + Vector2.from_angle(a) * 1.30, 0.98, bloom, true, -1.0, true)
		draw_circle(top, 0.86, Color(0.69, 0.40, 0.15, 0.96), true, -1.0, true)


func disturb_flower(point: Vector2) -> bool:
	if _flower_perches == 0:
		return false
	var moved := false
	for root in _plants:
		var bounds := _plant_box(root)
		if bounds.has_point(point):
			for i in _visible_insects():
				if _flights[i].leave_flower(bounds):
					moved = true
			break
	return moved

func disturb(sprite: Sprite2D, owners: Dictionary) -> void:
	for i in _visible_insects():
		_flights[i].leave_prop(sprite, owners)

func _visible_insects() -> int:
	if _reduced:
		return 0
	return mini(1, _flights.size()) if _dense else _flights.size()


func debug_snapshot() -> Dictionary:
	var positions := PackedVector2Array()
	var resting_flags: Array[bool] = []
	var resting_count := 0
	var arrivals := 0
	for flight in _flights:
		positions.append(flight.position)
		resting_flags.append(flight.perched)
		if flight.perched:
			resting_count += 1
		arrivals += int(flight.arrivals)
	return {
		"level": _level,
		"sample_water_mask": _sample_brook,
		"wetland_points": _wet_points.size(),
		"water_rects": _water_rects.size(),
		"scene_perches": _scene_perches,
		"flower_perches": _flower_perches,
		"plants": _plants.size(),
		"dragonflies": _flights.size(),
		"visible_dragonflies": _visible_insects(),
		"prop_bounds": _prop_bounds.size(),
		"plant_anchors": _plants.duplicate(),
		"dragonfly_anchors": positions,
		"roam_perches": _perches.size(),
		"roam_arrivals": arrivals,
		"roam_longest_trip_px": _longest_trip_px,
		"roam_positions": positions,
		"roam_perched": resting_count,
		"roam_perched_flags": resting_flags,
		"dense": _dense,
		"reduced": _reduced,
	}
