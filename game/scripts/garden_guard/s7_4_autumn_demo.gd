extends Node2D
## Autumn board decoration. G150 keeps its approved authored placements; other layouts use actual geometry.

const CORNERS := [
	Vector2(75, 204), Vector2(107, 227), Vector2(262, 191),
	Vector2(293, 265), Vector2(94, 368), Vector2(265, 417),
	Vector2(497, 387), Vector2(532, 392), Vector2(470, 256),
	Vector2(770, 193), Vector2(818, 421), Vector2(862, 445)
]
const LEAF_HOME := [
	Vector2(132, 201), Vector2(255, 205), Vector2(474, 268), Vector2(784, 403),
	Vector2(808, 220), Vector2(195, 41), Vector2(540, 40), Vector2(647, 38),
	Vector2(170, 244), Vector2(307, 237), Vector2(350, 434), Vector2(729, 449),
	Vector2(882, 397), Vector2(52, 150), Vector2(53, 253), Vector2(220, 137),
	Vector2(312, 140), Vector2(450, 153), Vector2(550, 242), Vector2(703, 57),
	Vector2(769, 121), Vector2(922, 154), Vector2(95, 367), Vector2(205, 433),
	Vector2(278, 419), Vector2(426, 362), Vector2(498, 417), Vector2(690, 385),
	Vector2(913, 486), Vector2(827, 514)
]
# A pointed center lobe and two side lobes per half, with cut-in notches.
const LEAF := [
	Vector2(0.0, 5.4), Vector2(-3.6, 4.1), Vector2(-6.8, 4.9),
	Vector2(-6.2, 2.4), Vector2(-9.3, 0.9), Vector2(-7.0, -0.9),
	Vector2(-8.8, -4.9), Vector2(-5.3, -3.6), Vector2(-3.9, -2.2),
	Vector2(-3.0, -5.8), Vector2(-1.6, -5.0), Vector2(0.1, -9.7),
	Vector2(1.9, -5.2), Vector2(3.25, -5.9), Vector2(4.1, -2.6),
	Vector2(5.3, -3.8), Vector2(9.1, -4.8), Vector2(7.6, -1.0),
	Vector2(9.9, 0.4), Vector2(6.5, 2.4), Vector2(7.0, 4.6),
	Vector2(3.8, 4.05)
]
const LEAF_COLORS := [Color("#e8984f"), Color("#c86338"), Color("#efb75c"), Color("#bb5035"), Color("#d97640")]
const LEAF_SAFE_NEAR := 43.0
const LEAF_SAFE_FULL := 54.0
const ROAD_CELL := 64.0
const LEAF_LIMIT := 30
const WHEAT_LIMIT := 12

var _roads: Array[Vector2] = []
var _road_buckets := {}
var _props: Array[Rect2] = []
var _level_id := "G150"
var _authored := true
var _reserved := PackedVector2Array()
var _tufts := PackedVector2Array()
var _leaf_spots := PackedVector2Array()
var _clock := 0.0
var _wind := 0.0
var _motion := false
var _reduced := false
var _dense := false
var _configured := false
var _redraw_elapsed := 0.0
var _leaf_drawn := 0
var _last_tuft_count := 0

func configure(roads: Array[Vector2], occupied: PackedVector2Array, goals: Array[Vector2], fixtures: PackedVector2Array, theme: Dictionary) -> void:
	_level_id = str(theme.get("atmosphere_level_id", "G150"))
	_authored = _level_id == "G150"
	_roads.assign(roads)
	_road_buckets.clear()
	_props.clear()
	# Protect goal labels on both the authored boss map and regional layouts.
	for plate in theme.get("autumn_health_rects", []):
		_props.append(plate)
	if not _authored:
		for point in _roads:
			var cell := _road_cell(point)
			if not _road_buckets.has(cell):
				_road_buckets[cell] = []
			_road_buckets[cell].append(point)
		var prop_rects: Variant = theme.get("autumn_prop_rects", [])
		if prop_rects is Array:
			for rect in prop_rects:
				if rect is Rect2:
					var box: Rect2 = rect
					if box.has_area():
						_props.append(box)
	_reserved = occupied.duplicate()
	_reserved.append_array(fixtures)
	for goal in goals:
		_reserved.append(goal)
	_tufts = PackedVector2Array()
	_leaf_spots = PackedVector2Array()
	if _authored:
		for point in CORNERS:
			if _clearance(point) >= 42.0:
				_tufts.append(point)
		for point in LEAF_HOME:
			if _clearance(point) >= 44.0:
				_leaf_spots.append(point)
	else:
		_layout_anchors()
	_clock = 0.0
	_redraw_elapsed = 0.0
	_configured = true
	queue_redraw()

func advance(dt: float, awake: bool, reduced: bool, dense: bool) -> void:
	var changed := _motion != awake or _reduced != reduced or _dense != dense
	_motion = awake
	_reduced = reduced
	_dense = dense
	if changed:
		queue_redraw()
	if not awake or reduced:
		return
	var step := clampf(dt, 0.0, 0.12)
	_clock = fmod(_clock + step, 3600.0)
	_redraw_elapsed += step
	if _redraw_elapsed >= 1.0 / 24.0:
		_redraw_elapsed = 0.0
		_wind = sin(_clock * 0.86) * 0.56 + sin(_clock * 1.67 + 0.48) * 0.20 + 0.30
		queue_redraw()

func _road_cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / ROAD_CELL), floori(p.y / ROAD_CELL))

func _reuses_space(anchors: PackedVector2Array, p: Vector2, spacing: float) -> bool:
	for other in anchors:
		if p.distance_squared_to(other) < spacing * spacing:
			return true
	return false

func _layout_anchors() -> void:
	# Walk a permuted, jittered lattice to distribute foliage without using gameplay RNG.
	var rng := RandomNumberGenerator.new()
	rng.seed = _level_id.hash() + 74150
	var candidates := PackedVector2Array()
	const COLS := 22
	const ROWS := 12
	const N := COLS * ROWS
	var offset := rng.randi_range(0, N - 1)
	for i in range(N):
		var n := posmod(i * 107 + offset, N)
		var x := 22.0 + float(n % COLS) * 43.4
		var y := 22.0 + float(floori(float(n) / COLS)) * 44.7
		var p := Vector2(x + rng.randf_range(-9.0, 9.0), y + rng.randf_range(-9.0, 9.0))
		if _clearance(p) >= 43.0:
			candidates.append(p)
	for pass_index in range(2):
		var leaf_spacing := 62.0 if pass_index == 0 else 42.0
		var wheat_spacing := 91.0 if pass_index == 0 else 65.0
		for p in candidates:
			if _leaf_spots.size() < LEAF_LIMIT and not _reuses_space(_leaf_spots, p, leaf_spacing):
				var index := _leaf_spots.size()
				var safe_samples := 0
				for u in [0.13, 0.28, 0.48, 0.69, 0.88]:
					if _clearance(p + leaf_delta(u, index)) >= (50.0 if pass_index == 0 else 46.0):
						safe_samples += 1
				if safe_samples >= (5 if pass_index == 0 else 4):
					_leaf_spots.append(p)
			if _tufts.size() < WHEAT_LIMIT and not _reuses_space(_tufts, p, wheat_spacing):
				# Include the stalk tips in the footprint, not only the roots.
				if _clearance(p + Vector2(0.0, -9.0)) >= 43.0:
					_tufts.append(p)
			if _leaf_spots.size() == LEAF_LIMIT and _tufts.size() == WHEAT_LIMIT:
				return

func _clearance(p: Vector2) -> float:
	var nearest_squared := 90000.0
	if _authored:
		for spot in _roads:
			nearest_squared = minf(nearest_squared, p.distance_squared_to(spot))
	else:
		# Nearest mask threshold is under one cell wide; checking nine cells is sufficient.
		nearest_squared = ROAD_CELL * ROAD_CELL
		var cell := _road_cell(p)
		for y in range(-1, 2):
			for x in range(-1, 2):
				var key := cell + Vector2i(x, y)
				if not _road_buckets.has(key):
					continue
				for spot in _road_buckets[key]:
					nearest_squared = minf(nearest_squared, p.distance_squared_to(spot))
	# Most road points are within a 10 px sample; the threshold includes lane half-width.
	var nearest := sqrt(nearest_squared)
	# Keep all pads, gates and fixtures free, independently of road sampling.
	for spot in _reserved:
		nearest = minf(nearest, p.distance_to(spot) + 10.0)
	for box in _props:
		# Distance from the rect itself; keep an extra 16 px around the leaf silhouette.
		nearest = minf(nearest, p.distance_to(p.clamp(box.position, box.end)) + 27.0)
	var rim := minf(minf(p.x, 960.0 - p.x), minf(p.y, 540.0 - p.y))
	return minf(nearest, rim + 26.0)

func _draw() -> void:
	_leaf_drawn = 0
	_last_tuft_count = 0
	if not _configured:
		return
	for i in range(_tufts.size()):
		if _dense and i % 2 == 1:
			continue
		var p := _tufts[i]
		var sway := 0.0 if _reduced else _wind * 3.6
		var strength := 0.43 if _dense or _reduced else 0.70
		_draw_wheat(p, i, sway, strength)
		_last_tuft_count += 1
	if not _motion or _reduced or _dense:
		return
	for i in range(_leaf_spots.size()):
		var cycle := 8.0 + float(i % 3) * 1.8
		var t := fposmod(_clock + float(i) * 3.39, cycle) / cycle
		if t > 0.87:
			continue
		var u := t / 0.87
		var h := _leaf_spots[i]
		var p := h + leaf_delta(u, i)
		var clear := smoothstep(LEAF_SAFE_NEAR, LEAF_SAFE_FULL, _clearance(p))
		var fade := smoothstep(0.0, 0.105, u) * (1.0 - smoothstep(0.79, 1.0, u)) * clear
		if fade < 0.035:
			continue
		_draw_leaf(p, i, u, fade)
		_leaf_drawn += 1

# Positive board Y is down. The vertical curve never reverses, even during
# flutter; phase reversal affects only the lateral wind and sprite attitude.
static func leaf_delta(progress: float, index: int) -> Vector2:
	var u := clampf(progress, 0.0, 1.0)
	var phase := float(index) * 1.71
	var flutter := sin(phase + u * TAU * 1.44) * (4.2 + u * 2.4)
	var initial_speed := 13.0 + float(index % 4) * 1.0
	var fall := -12.0 + initial_speed * u + 12.0 * u * u
	return Vector2(lerpf(-17.0, 20.0, u) + flutter, fall)

func _draw_wheat(p: Vector2, index: int, sway: float, strength: float) -> void:
	var phase := float(index) * 1.73
	for j in range(4):
		var f := float(j)
		var root := p + Vector2((f - 1.5) * 2.25, sin(f * 1.4 + phase) * 1.13)
		var height := 5.0 + fmod(float(index * 11 + j * 7), 5.0) * 0.95
		var tilt := (f - 1.5) * 1.30 + sway * (0.69 + 0.11 * f)
		var middle := root + Vector2(tilt * 0.31, -height * 0.52)
		var tip := root + Vector2(tilt, -height)
		draw_polyline(PackedVector2Array([root, middle, tip]), Color(0.37, 0.28, 0.15, strength * 0.71), 0.85, true)
		var shoulders := tip + Vector2(-0.82, 1.5)
		draw_line(shoulders, tip + Vector2(0.65, -0.95), Color(0.79, 0.61, 0.31, strength), 1.50, true)
		draw_line(tip + Vector2(0.74, 1.19), tip + Vector2(1.04, -0.61), Color(0.91, 0.72, 0.41, strength * 0.74), 0.78, true)

func _leaf_point(origin: Vector2, point: Vector2, size: float, roll: float, turn: float) -> Vector2:
	return origin + (Vector2(point.x * roll, point.y) * size).rotated(turn)

func _draw_leaf(p: Vector2, index: int, travel: float, weight: float) -> void:
	var idf := float(index)
	var banking := sin(travel * TAU * 1.10 + idf)
	var roll := 0.72 + absf(banking) * 0.28
	var turn := -0.30 + sin(travel * TAU * 0.78 + idf * 1.50) * 0.74
	var sz := 0.89 + 0.11 * float(index % 4)
	var path := PackedVector2Array()
	for q in LEAF:
		path.append(_leaf_point(p, q, sz, roll, turn))
	var tone: Color = LEAF_COLORS[index % LEAF_COLORS.size()]
	tone.a = weight * (0.87 + 0.10 * banking)
	draw_colored_polygon(path, tone)
	path.append(path[0])
	draw_polyline(path, Color(0.46, 0.25, 0.14, weight * 0.60), 0.72, true)
	var center := _leaf_point(p, Vector2(0.0, 3.85), sz, roll, turn)
	var stem := _leaf_point(p, Vector2(-1.4, 8.85), sz, roll, turn)
	var top := _leaf_point(p, Vector2(0.1, -7.8), sz, roll, turn)
	draw_polyline(PackedVector2Array([stem, center, top]), Color(0.48, 0.23, 0.13, weight * 0.81), 0.95, true)
	var crease := Color(0.96, 0.77, 0.43, weight * 0.68)
	for sign_x in [-1.0, 1.0]:
		draw_line(center, _leaf_point(p, Vector2(sign_x * 6.45, -3.3), sz, roll, turn), crease, 0.68, true)

func debug_snapshot() -> Dictionary:
	return {
		"variant": _level_id,
		"layout_source": "g150_authored" if _authored else "regional_safe_sampling",
		"foreground_rects": _props.size(),
		"effect": "harvest_wind",
		"configured": _configured,
		"awake": _motion,
		"reduced": _reduced,
		"dense": _dense,
		"tuft_anchors": _tufts.size(),
		"leaf_anchors": _leaf_spots.size(),
		"leaf_fall_px": leaf_delta(1.0, 0).y - leaf_delta(0.0, 0).y,
		"leaf_fall_peak_px": leaf_delta(1.0, 3).y - leaf_delta(0.0, 3).y,
		"leaf_size_px": Vector2(19.2, 18.55),
		"drawn_tufts": _last_tuft_count,
		"drawn_leaves": _leaf_drawn,
	}
