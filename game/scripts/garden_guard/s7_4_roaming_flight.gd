extends RefCounted
## Seeded, decoration-only flight between actual board-space perches.
## Heading is radians from +X; position is the body center in board pixels.
const LOCAL_TRIP_PROBABILITY := 0.79
const DEFAULT_LONG_CUTOFF_PX := 200.0
const REST_HALF_DISTANCE_PX := 180.0
const REST_SCALE := 2.0
const REST_VARIATION := 0.40

var position: Vector2 = Vector2.ZERO
var heading: float = 0.0
var perched: bool = true
var last_trip_px: float = 0.0
var arrivals: int = 0
var last_rest_s: float = 0.0
var last_rest_multiplier: float = 1.0
var last_trip_was_long: bool = false
var local_departures: int = 0
var long_departures: int = 0
var last_long_cutoff_px: float = DEFAULT_LONG_CUTOFF_PX

var _perches := PackedVector2Array()
var _visits := PackedInt32Array()
var _rng := RandomNumberGenerator.new()
var _rest_rng := RandomNumberGenerator.new()
var _at: int = 0
var _previous: int = -1
var _target: int = -1
var _elapsed: float = 0.0
var _duration: float = 0.0
var _from := Vector2.ZERO
var _ctrl_a := Vector2.ZERO
var _ctrl_b := Vector2.ZERO
var _to := Vector2.ZERO
var _current_distance: float = 0.0
var _speed_scale: float = 1.0
var _min_trip_px: float = DEFAULT_LONG_CUTOFF_PX
var _perch_min_s: float = 1.05
var _perch_max_s: float = 2.95
var _curve_scale: float = 1.0
var _custom_perch_time: bool = false
var _selected_long: bool = false

## Optional style tweaks travel speed, distance preference, hold time and curvature.
## The same seed and ordered safe perches replay deterministically. min_trip_px is
## the split for longer hops, not a requirement that excludes local perches.
func configure(perches: PackedVector2Array, seed: int, start_index: int, style: Dictionary = {}) -> void:
	_rng.seed = seed
	_rest_rng.seed = seed ^ 401928731
	_speed_scale = _style_value(style, "speed_scale", 1.0, 0.25, 3.0)
	_min_trip_px = _style_value(style, "min_trip_px", DEFAULT_LONG_CUTOFF_PX, 0.0, 950.0)
	_perch_min_s = _style_value(style, "perch_min_s", 1.05, 0.15, 12.0)
	_perch_max_s = _style_value(style, "perch_max_s", 2.95, 0.15, 12.0)
	if _perch_max_s < _perch_min_s:
		var tmp := _perch_min_s
		_perch_min_s = _perch_max_s
		_perch_max_s = tmp
	# A strictly increasing rest curve also needs room in a fixed custom interval.
	if is_equal_approx(_perch_min_s, _perch_max_s):
		if _perch_max_s >= 12.0:
			_perch_min_s = _perch_max_s - 0.18
		else:
			_perch_max_s = minf(12.0, _perch_min_s + 0.18)
	_custom_perch_time = style.has("perch_min_s") or style.has("perch_max_s")
	_curve_scale = _style_value(style, "curve_scale", 1.0, 0.0, 2.4)
	_perches = PackedVector2Array()
	var requested := Vector2.ZERO
	if not perches.is_empty():
		requested = perches[posmod(start_index, perches.size())]
	for point in perches:
		if not point.is_finite():
			continue
		if _perches.find(point) == -1:
			_perches.append(point)
	_visits = PackedInt32Array()
	_visits.resize(_perches.size())
	_at = maxi(0, _perches.find(requested))
	_previous = -1
	_target = -1
	_elapsed = 0.0
	_duration = _initial_hold_time()
	perched = true
	arrivals = 0
	last_trip_px = 0.0
	last_rest_s = 0.0
	last_rest_multiplier = 1.0
	last_trip_was_long = false
	local_departures = 0
	long_departures = 0
	last_long_cutoff_px = _min_trip_px
	_selected_long = false
	_current_distance = 0.0
	position = Vector2.ZERO if _perches.is_empty() else _perches[_at]
	heading = 0.0
	if not _perches.is_empty():
		_visits[_at] = 1
	if _perches.size() > 1:
		heading = position.angle_to_point(_perches[(_at + 1) % _perches.size()])

static func _style_value(style: Dictionary, key: String, fallback: float, low: float, high: float) -> float:
	var raw: Variant = style.get(key, fallback)
	if raw is float or raw is int:
		var n := float(raw)
		if is_finite(n):
			return clampf(n, low, high)
	return fallback

func _initial_hold_time() -> float:
	if not _custom_perch_time:
		return REST_SCALE * (0.95 + _rng.randf() * 1.64)
	return REST_SCALE * _rng.randf_range(_perch_min_s, _perch_max_s)

## The center of the random rest range grows with real flight distance.
## A separate RNG keeps this variation from changing route selection.
func rest_duration_for_distance(distance_px: float, multiplier: float = 1.0) -> float:
	var d := maxf(0.0, distance_px) if is_finite(distance_px) else 0.0
	var m := clampf(multiplier, 1.0 - REST_VARIATION, 1.0 + REST_VARIATION) if is_finite(multiplier) else 1.0
	var closeness := d / (d + REST_HALF_DISTANCE_PX)
	return REST_SCALE * lerpf(_perch_min_s, _perch_max_s, closeness) * m

func advance(dt: float) -> void:
	if _perches.size() < 2 or dt <= 0.0 or not is_finite(dt):
		return
	var remainder := dt
	while remainder > 0.00001:
		var step := minf(remainder, _duration - _elapsed)
		remainder -= step
		_elapsed += step
		if not perched:
			_sample(_elapsed / _duration)
		if _elapsed >= _duration - 0.000001:
			if perched:
				_launch()
			else:
				_land()

func _quadrant(p: Vector2) -> int:
	return int(p.x >= 480.0) + 2 * int(p.y >= 270.0)

func leave_prop(sprite: Sprite2D, owners: Dictionary) -> bool:
	if not perched or owners.get(position) != sprite:
		return false
	# A large canopy can own several distinct landing points.
	return _launch(owners, sprite)

func leave_flower(bounds: Rect2) -> bool:
	return perched and bounds.has_point(position) and _launch()

func _choose_perch(owners: Dictionary, avoid: Sprite2D) -> int:
	var eligible := PackedInt32Array()
	var dist_by_index := PackedFloat32Array()
	dist_by_index.resize(_perches.size())
	var nearest := INF
	var farthest := 0.0
	for i in range(_perches.size()):
		# Never the perch underfoot, and no A -> B -> A with a third alternative.
		if i == _at or (avoid != null and owners.get(_perches[i]) == avoid):
			continue
		eligible.append(i)
	if eligible.is_empty():
		return -1
	if eligible.size() > 1 and eligible.has(_previous):
		eligible.remove_at(eligible.find(_previous))
	for i in eligible:
		var distance := position.distance_to(_perches[i])
		dist_by_index[i] = distance
		nearest = minf(nearest, distance)
		farthest = maxf(farthest, distance)
	var cutoff := _min_trip_px
	if nearest >= cutoff:
		# Scattered props: count the closest group as local rather than forcing long hops.
		cutoff = nearest + (farthest - nearest) * 0.36
	elif farthest <= cutoff and farthest - nearest >= 78.0 and farthest >= nearest * 1.60:
		# Compact clusters can still offer a meaningful longer hop.
		cutoff = nearest + (farthest - nearest) * 0.64
	last_long_cutoff_px = cutoff
	var local := PackedInt32Array()
	var long := PackedInt32Array()
	for i in eligible:
		if dist_by_index[i] <= cutoff + 0.01:
			local.append(i)
		else:
			long.append(i)
	_selected_long = not long.is_empty() and (local.is_empty() or _rng.randf() >= LOCAL_TRIP_PROBABILITY)
	var pool := long if _selected_long else local
	if _selected_long:
		long_departures += 1
	else:
		local_departures += 1
	return _weighted_perch(pool, dist_by_index, _selected_long)

func _weighted_perch(pool: PackedInt32Array, distances: PackedFloat32Array, longer: bool) -> int:
	var lowest_visit := 2147483647
	var nearest := INF
	for i in pool:
		lowest_visit = mini(lowest_visit, _visits[i])
		nearest = minf(nearest, distances[i])
	var q := _quadrant(position)
	var weights := PackedFloat32Array()
	var total := 0.0
	for i in pool:
		# Visit fatigue is bounded so a cluster keeps natural variation.
		var use_penalty := float(mini(10, _visits[i] - lowest_visit)) * 0.36
		var near_penalty := 0.0 if longer else maxf(0.0, distances[i] - nearest) * 0.009
		var weight := 1.0 / (1.0 + use_penalty + near_penalty)
		if longer and _quadrant(_perches[i]) != q:
			weight *= 1.21
		weights.append(weight)
		total += weight
	var ticket := _rng.randf() * total
	for index in pool.size():
		ticket -= weights[index]
		if ticket <= 0.0:
			return pool[index]
	return pool[pool.size() - 1]

func _inner(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, 20.0, 940.0), clampf(p.y, 20.0, 520.0))

func _launch(owners: Dictionary = {}, avoid: Sprite2D = null) -> bool:
	_target = _choose_perch(owners, avoid)
	if _target < 0:
		return false
	_from = position
	_to = _perches[_target]
	var delta := _to - _from
	var dist := delta.length()
	var normal := delta.normalized().orthogonal()
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	var bend := clampf(dist * _rng.randf_range(0.15, 0.26), 9.0, 123.0) * side * _curve_scale
	_ctrl_a = _inner(_from + delta * 0.27 + normal * bend)
	_ctrl_b = _inner(_from + delta * 0.70 - normal * bend * _rng.randf_range(0.37, 0.78))
	_elapsed = 0.0
	_duration = clampf((1.5 + dist * 0.0063) * _rng.randf_range(0.92, 1.10), 1.5, 6.7) / _speed_scale
	_current_distance = 0.0
	heading = (_ctrl_a - _from).angle()
	perched = false
	return true

func _sample(fraction: float) -> void:
	# Smoothstep brings horizontal speed to zero on touchdown rather than loops or snaps.
	var u := clampf(fraction, 0.0, 1.0)
	var t := u * u * (3.0 - 2.0 * u)
	var a := 1.0 - t
	var p := _from * a * a * a + _ctrl_a * 3.0 * a * a * t + _ctrl_b * 3.0 * a * t * t + _to * t * t * t
	var tangent := (_ctrl_a - _from) * a * a + (_ctrl_b - _ctrl_a) * 2.0 * a * t + (_to - _ctrl_b) * t * t
	if tangent.length_squared() > 0.0001:
		heading = tangent.angle()
	_current_distance += position.distance_to(p)
	position = p

func _land() -> void:
	position = _to
	last_trip_px = maxf(_from.distance_to(_to), _current_distance)
	_previous = _at
	_at = _target
	_visits[_at] += 1
	arrivals += 1
	_elapsed = 0.0
	last_trip_was_long = _selected_long
	# No per-trip jitter: any longer flight by this insect rests strictly longer.
	last_rest_multiplier = _rest_rng.randf_range(1.0 - REST_VARIATION, 1.0 + REST_VARIATION)
	last_rest_s = rest_duration_for_distance(last_trip_px, last_rest_multiplier)
	_duration = last_rest_s
	perched = true