extends SceneTree
## Track lab: assembles tracks from real segments (line, arc, sine band) and
## measures the result through the shipping spline. Prints control points that
## are proven legal, which is how the five handcrafted maps were produced.

const L = preload("res://scripts/garden_guard/s5_marble_levels.gd")

func _initialize() -> void:
	call_deferred("run")

func line(a: Vector2, b: Vector2, step: float = 8.0) -> Array:
	var out := []
	var count := maxi(2, int(a.distance_to(b) / step))
	for i in range(count + 1):
		out.append(a.lerp(b, float(i) / float(count)))
	return out

## Half turn from angle a0 to a1; the caller picks the side by the sign.
func arc(center: Vector2, radius: float, a0: float, a1: float, step: float = 0.10) -> Array:
	var out := []
	var count := maxi(3, int(absf(a1 - a0) / step))
	for i in range(count + 1):
		var angle := lerpf(a0, a1, float(i) / float(count))
		out.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return out

func band(y: float, amp: float, period: float, x0: float, x1: float, step: float = 6.0) -> Array:
	var out := []
	var count := maxi(2, int(absf(x1 - x0) / step))
	for i in range(count + 1):
		var x := lerpf(x0, x1, float(i) / float(count))
		out.append(Vector2(x, y + amp * sin((x - x0) / period * TAU)))
	return out

func cos_band(y: float, amp: float, period: float, x0: float, x1: float, step: float = 6.0) -> Array:
	var out := []
	var count := maxi(2, int(absf(x1 - x0) / step))
	for i in range(count + 1):
		var x := lerpf(x0, x1, float(i) / float(count))
		out.append(Vector2(x, y + amp * cos((x - x0) / period * TAU)))
	return out

func spiral(center: Vector2, a: float, theta0: float, theta1: float, squash: float) -> Array:
	var out := []
	for i in range(100):
		var theta := lerpf(theta0, theta1, float(i) / 99.0)
		var r := a * theta
		out.append(center + Vector2(cos(theta) * r, sin(theta) * r * squash))
	return out

## Joins segments while dropping duplicated seams.
func join(parts: Array) -> Array:
	var out := []
	for part in parts:
		for point in part:
			if out.is_empty() or out[out.size() - 1].distance_to(point) > 1.0:
				out.append(point)
	return out

## Keeps every n-th point; the spline smooths the rest.
func thin(dense: Array, keep: int) -> Array:
	var out := []
	for i in range(dense.size()):
		if i % keep == 0 or i == dense.size() - 1:
			if out.is_empty() or out[out.size() - 1].distance_to(dense[i]) > 1.5:
				out.append(dense[i])
	return out

func design(name: String) -> Array:
	match name:
		"L1_grass":
			return _flat([44.0, 286.0, 41.2, 227.0, 56.1, 174.4, 90.3, 132.4, 145.6, 102.9,
				217.2, 90.0, 299.2, 90.6, 373.5, 107.5, 422.1, 145.4, 438.9, 195.2, 426.3, 244.2,
				389.5, 276.6, 337.6, 288.3, 289.3, 274.2, 265.7, 244.5, 262.0, 226.0])
		"L2_loop":
			return _flat([60.0, 276.0, 44.7, 214.0, 57.3, 145.3, 97.6, 101.1, 156.9, 79.8,
				241.4, 76.1, 332.4, 81.7, 397.2, 110.5, 430.3, 161.9, 428.6, 224.8, 400.6, 262.0,
				365.9, 262.7, 346.1, 237.7, 339.8, 203.6, 318.3, 171.5, 285.7, 155.3, 236.6, 150.4,
				180.6, 163.4, 158.0, 192.0, 162.0, 220.0, 176.0, 236.0, 196.0, 240.0])
		"L3_spiral":
			return thin(spiral(Vector2(238, 182), 15.4, 4.05 * PI, 1.45 * PI, 0.55), 2)
		"L4_wave":
			return join([
				cos_band(128.0, 16.0, 170.0, 52.0, 392.0),
				arc(Vector2(392, 185), 41.0, -PI * 0.5, PI * 0.5, 0.10),
				cos_band(216.0, 10.0, 166.0, 392.0, 60.0),
				arc(Vector2(60, 254), 28.0, -PI * 0.5, -PI * 1.5, 0.14),
				_flat([60, 282, 94, 289, 136, 290, 180, 284, 214, 272])
			])
		"L5_corridor":
			return join([
				band(95.0, 0.0, 400.0, 56.0, 392.0),
				arc(Vector2(392, 150), 55.0, -PI * 0.5, PI * 0.5, 0.09),
				band(205.0, 0.0, 400.0, 392.0, 58.0),
				arc(Vector2(58, 232), 26.0, -PI * 0.5, -PI * 1.5, 0.12),
				band(259.0, 0.0, 400.0, 58.0, 240.0),
				_flat([240, 259, 272, 268, 308, 272, 344, 276, 378, 272, 402, 256])
			])
	return []

## Drops points that sit on a straight run; keeps the ones that carry a bend.
func compress(points: Array, min_step: float, max_turn: float) -> Array:
	var out := [points[0]]
	for i in range(1, points.size() - 1):
		var a: Vector2 = out[out.size() - 1]
		var b: Vector2 = points[i]
		var c: Vector2 = points[i + 1]
		var turn := absf((b - a).angle_to(c - b))
		if a.distance_to(b) < min_step and turn < max_turn:
			continue
		out.append(b)
	out.append(points[points.size() - 1])
	return out

func _flat(values: Array) -> Array:
	var out := []
	for i in range(0, values.size(), 2):
		out.append(Vector2(float(values[i]), float(values[i + 1])))
	return out

func report(name: String, flat: Array) -> void:
	var cfg := {"track": flat, "shooter": [240, 306], "length": 0.0}
	var data := L.track_of(cfg)
	var pts: PackedVector2Array = data.points
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	var radius := L.min_radius(pts)
	var close := _closest(pts)
	var ok := (box.position.x >= 29.0 and box.position.y >= 73.0 and box.end.x <= 451.0
		and box.end.y <= 293.0 and radius >= 24.0 and close >= 44.0)
	print("%-12s len=%.0f r=%.1f gap=%.1f sight=%.2f box=[%.0f,%.0f..%.0f,%.0f] %s" % [
		name, data.length, radius, close, L.sight_ratio(pts, Vector2(240, 306)),
		box.position.x, box.position.y, box.end.x, box.end.y, "PASS" if ok else "FAIL"])
	print("%s pts=%d" % [name, flat.size() / 2])
	if ok:
		print("TRACK " + name + " " + JSON.stringify(flat))

func _closest(pts: PackedVector2Array) -> float:
	var best := INF
	var at := Vector2.ZERO
	var i := 0
	while i < pts.size():
		var j := i + 60
		while j < pts.size():
			if pts[i].distance_to(pts[j]) < best:
				best = pts[i].distance_to(pts[j])
				at = pts[i]
			j += 3
		i += 3
	if best < 44.0:
		print("   overlap at (%.1f,%.1f)" % [at.x, at.y])
	return best

func run() -> void:
	for name in ["L1_grass", "L2_loop", "L3_spiral", "L4_wave", "L5_corridor"]:
		var dense := design(name)
		var ctl := []
		var keep := 1 if name in ["L1_grass", "L2_loop"] else 2
		for p in compress(thin(dense, keep), 24.0, deg_to_rad(4.0)):
			ctl.append(p.x)
			ctl.append(p.y)
		report(name, ctl)
	quit(0)
