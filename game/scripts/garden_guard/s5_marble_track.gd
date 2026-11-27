extends RefCounted
## Arc-length track for 连珠小径.
##
## Control points are smoothed with a centripetal Catmull-Rom spline and then
## resampled at a fixed spacing, so every consumer only needs one coordinate:
## the distance travelled from the entrance. Corners cannot compress a chain
## because the chain never uses screen distance.

const STEP := 2.0
const SAMPLES := 16
static var _cache: Dictionary = {}

static func catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	# Centripetal parameterisation keeps tight bends from looping back on itself.
	var t0 := 0.0
	var t1 := t0 + sqrt(maxf(p0.distance_to(p1), 0.0001))
	var t2 := t1 + sqrt(maxf(p1.distance_to(p2), 0.0001))
	var t3 := t2 + sqrt(maxf(p2.distance_to(p3), 0.0001))
	var tt := lerpf(t1, t2, t)
	var a1 := p0 * ((t1 - tt) / (t1 - t0)) + p1 * ((tt - t0) / (t1 - t0))
	var a2 := p1 * ((t2 - tt) / (t2 - t1)) + p2 * ((tt - t1) / (t2 - t1))
	var a3 := p2 * ((t3 - tt) / (t3 - t2)) + p3 * ((tt - t2) / (t3 - t2))
	var b1 := a1 * ((t2 - tt) / (t2 - t0)) + a2 * ((tt - t0) / (t2 - t0))
	var b2 := a2 * ((t3 - tt) / (t3 - t1)) + a3 * ((tt - t1) / (t3 - t1))
	return b1 * ((t2 - tt) / (t2 - t1)) + b2 * ((tt - t1) / (t2 - t1))

static func build(control: Array, key: String = "") -> Dictionary:
	if not key.is_empty() and _cache.has(key):
		return _cache[key]
	var n := control.size()
	var raw := PackedVector2Array()
	if n < 3:
		for point in control:
			raw.append(Vector2(point))
		var flat := {"points": raw, "tangents": PackedVector2Array(), "length": 0.0}
		return flat
	var lead: Vector2 = Vector2(control[0]) * 2.0 - Vector2(control[1])
	var tail: Vector2 = Vector2(control[n - 1]) * 2.0 - Vector2(control[n - 2])
	var extended: Array[Vector2] = [lead]
	for i in range(n):
		extended.append(Vector2(control[i]))
	extended.append(tail)
	for i in range(1, extended.size() - 2):
		for s in range(SAMPLES):
			raw.append(catmull(extended[i - 1], extended[i], extended[i + 1], extended[i + 2],
				float(s) / SAMPLES))
	raw.append(extended[extended.size() - 2])
	var cumulative := PackedFloat32Array()
	cumulative.append(0.0)
	for i in range(1, raw.size()):
		cumulative.append(cumulative[i - 1] + raw[i - 1].distance_to(raw[i]))
	var total: float = cumulative[cumulative.size() - 1]
	var count := maxi(1, int(total / STEP))
	var points := PackedVector2Array()
	var cursor := 1
	for k in range(count + 1):
		var target := float(k) * STEP
		while cursor < raw.size() - 1 and cumulative[cursor] < target:
			cursor += 1
		var span: float = cumulative[cursor] - cumulative[cursor - 1]
		var f: float = 0.0 if span <= 0.00001 else (target - cumulative[cursor - 1]) / span
		points.append(raw[cursor - 1].lerp(raw[cursor], clampf(f, 0.0, 1.0)))
	var tangents := PackedVector2Array()
	for i in range(points.size()):
		var a := points[maxi(0, i - 1)]
		var b := points[mini(points.size() - 1, i + 1)]
		var direction := b - a
		tangents.append(direction.normalized() if direction.length_squared() > 0.000001 else Vector2.RIGHT)
	var track := {"points": points, "tangents": tangents, "length": float(points.size() - 1) * STEP,
		"control": control.duplicate()}
	if not key.is_empty():
		# A player can walk hundreds of levels in one session; the cache is a
		# comfort, not an archive.
		if _cache.size() > 96:
			_cache.clear()
		_cache[key] = track
	return track

static func point_at(track: Dictionary, distance: float) -> Vector2:
	var points: PackedVector2Array = track.points
	var n := points.size()
	if n == 0:
		return Vector2.ZERO
	var t := clampf(distance, 0.0, track.length) / STEP
	var index := int(t)
	if index >= n - 1:
		return points[n - 1]
	return points[index].lerp(points[index + 1], t - index)

static func tangent_at(track: Dictionary, distance: float) -> Vector2:
	var tangents: PackedVector2Array = track.tangents
	var n := tangents.size()
	if n == 0:
		return Vector2.RIGHT
	var t := clampf(distance, 0.0, track.length) / STEP
	var index := int(t)
	if index >= n - 1:
		return tangents[n - 1]
	return tangents[index].lerp(tangents[index + 1], t - index).normalized()

static func normal_at(track: Dictionary, distance: float) -> Vector2:
	return tangent_at(track, distance).orthogonal()

## Arc position of the closest point on the polyline. Used by the aim preview
## and by the insertion animation, never to decide gameplay outcomes.
static func nearest(track: Dictionary, target: Vector2) -> float:
	var points: PackedVector2Array = track.points
	var best := 0.0
	var best_distance := INF
	var stride := 2
	var i := 0
	while i < points.size() - 1:
		var a := points[i]
		var b := points[mini(points.size() - 1, i + stride)]
		var segment := b - a
		var length_squared := segment.length_squared()
		var f := 0.0 if length_squared <= 0.000001 else clampf((target - a).dot(segment) / length_squared, 0.0, 1.0)
		var distance := a.lerp(b, f).distance_squared_to(target)
		if distance < best_distance:
			best_distance = distance
			best = (float(i) + f * stride) * STEP
		i += stride
	return clampf(best, 0.0, track.length)
