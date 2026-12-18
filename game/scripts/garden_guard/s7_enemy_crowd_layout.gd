extends RefCounted
## Render-only shoulders on congested stretches of road. The simulation, targeting
## and saves never see these positions. Same physical cell on two merging routes
## is treated as one queue. The main view still enforces its old 12 px total cap.
const STEP_ASIDE := 11.0
const NEAR := 38.0
const SETTLE_PER_TICK := 3.0
var revision := 0
var tick := -1
var wave := -1
var count := -1
var current := {}
var previous := {}
var seats := {}
var groups: Array = []
var tracked: Array = []

func clear() -> void:
	revision += 1
	tick = -1
	wave = -1
	count = -1
	groups = []
	tracked = []
	current.clear()
	previous.clear()
	seats.clear()

func sample(id: int, phase: float) -> Vector2:
	if not current.has(id):
		return Vector2.ZERO
	var now: Vector2 = current[id]
	var old: Vector2 = previous.get(id, Vector2.ZERO)
	return old.lerp(now, clampf(phase, 0., 1.))

func update(b: Dictionary, routes: Array) -> void:
	var enemies: Array = b.enemies
	if tick == b.tick and wave == b.wave and count == enemies.size():
		return
	if wave != b.wave or tick > b.tick:
		clear()
	revision += 1
	tick = b.tick
	wave = b.wave
	count = enemies.size()
	previous = current
	current = {}
	if enemies.is_empty() or routes.is_empty() or (enemies.size() < 2 and previous.is_empty()):
		seats.clear()
		groups = []
		tracked = []
		return
	var points := PackedVector2Array()
	var normals := PackedVector2Array()
	var ids := PackedInt64Array()
	var strengths := PackedFloat32Array()
	var bins := {}
	var nonboss := PackedByteArray()
	for e in enemies:
		if e.hp <= 0 or e.lane < 0 or e.lane >= routes.size() or e.get("burrow_state", "ground") == "underground":
			continue
		var route = routes[e.lane]
		var distance: float = e.distance
		var s: int = route.segment(distance)
		var p: Vector2 = route.logical_point_at(distance, s)
		var dir: Vector2 = route.directions[s]
		var t := 1.
		if e.has("boss") or e.get("actor", "") == "frost_moth" or e.get("flying", false) or e.get("target", -1) >= 0 or e.get("pose", "move") != "move" or e.get("burrow_state", "ground") != "ground" or e.get("control_until", 0) > tick or e.get("freeze_until", 0) > tick:
			t = 0.
		else:
			# Fade before real turns (not collinear subdivisions), spawn and exit.
			if s == 0 or route.radii[s] > 0.:
				t *= smoothstep(3., 24., distance - float(route.distances[s]))
			if s+1 == route.directions.size() or route.radii[s+1] > 0.:
				t *= smoothstep(3., 24., float(route.distances[s+1]) - distance)
		var cell := Vector2i(floori(p.x/NEAR), floori(p.y/NEAR))
		if not bins.has(cell):
			bins[cell] = []
		bins[cell].append(ids.size())
		ids.append(e.id)
		nonboss.append(int(not e.has("boss")))
		points.append(p)
		normals.append(Vector2(-dir.y, dir.x))
		strengths.append(t)
	var next_seats := {}
	for i in ids.size():
		if strengths[i] <= 0.:
			continue
		var id := ids[i]
		var old: Vector2 = previous.get(id, Vector2.ZERO)
		var p := points[i]
		var cell := Vector2i(floori(p.x/NEAR), floori(p.y/NEAR))
		var costs := Vector3.ZERO # left, centre, right
		var proximity := 0.
		for y in range(-1, 2):
			for x in range(-1, 2):
				var k := cell + Vector2i(x,y)
				if not bins.has(k):
					continue
				for j: int in bins[k]:
					if i == j:
						continue
					var separation := p.distance_squared_to(points[j])
					if separation >= NEAR*NEAR:
						continue
					var weight := 1.-smoothstep(14.*14., NEAR*NEAR, separation)
					proximity = maxf(proximity, weight)
					# Parked units are at the centre. Assign in stable spawn order;
					# previous decisions are only for tie-breaking, never RNG.
					if strengths[j] <= 0. or next_seats.has(ids[j]):
						var other: int = int(next_seats.get(ids[j], 0)) + 1
						costs[other] += weight
		var desired := Vector2.ZERO
		if proximity > 0.:
			var preferred := int(seats.get(id, -1 if id % 2 else 1))
			costs[preferred+1] -= .16
			costs.y += .06
			# Choose the opposite shoulder before using the centre for a third unit.
			if costs.x > .25 and costs.z < .25: costs.z -= .09
			if costs.z > .25 and costs.x < .25: costs.x -= .09
			var seat := costs.min_axis_index()-1
			next_seats[id] = seat
			desired = normals[i] * (STEP_ASIDE * seat * proximity * strengths[i])
		var offset := old.move_toward(desired, SETTLE_PER_TICK)
		if not offset.is_zero_approx() or not old.is_zero_approx():
			current[id] = offset
	seats = next_seats
	update_groups(points, ids, bins, nonboss)

## At most two stable, severely crowded pockets. Each count is a disc around
## one actual enemy, never a transitive chain stretching along the whole road.
func update_groups(points: PackedVector2Array, ids: PackedInt64Array, bins: Dictionary, nonboss: PackedByteArray) -> void:
	groups = []
	if points.size() < 5:
		tracked = []
		return
	var candidates := []
	for i in points.size():
		if not nonboss[i]:continue
		var cell := Vector2i(floori(points[i].x/NEAR), floori(points[i].y/NEAR))
		var indices := PackedInt32Array()
		var centre := Vector2.ZERO
		for y in range(-1,2):
			for x in range(-1,2):
				var k := cell+Vector2i(x,y)
				if not bins.has(k):continue
				for j: int in bins[k]:
					if nonboss[j] and points[j].distance_squared_to(points[i])<=25.*25.:
						indices.append(j);centre+=points[j]
		if indices.size()>=5:
			candidates.append({"p":centre/indices.size(),"n":indices.size(),"id":ids[i]})
	var fresh := []
	while fresh.size()<2 and not candidates.is_empty():
		var best := 0
		for i in range(1,candidates.size()):
			if candidates[i].n>candidates[best].n:best=i
		var c: Dictionary=candidates[best]
		var age := 1
		for last: Dictionary in tracked:
			if last.p.distance_squared_to(c.p)<45.*45.:
				age=mini(last.age+1,4);break
		c.age=age
		fresh.append(c)
		if age>=4:groups.append(c)
		for i in range(candidates.size()-1,-1,-1):
			if candidates[i].p.distance_squared_to(c.p)<100.*100.:candidates.remove_at(i)
	tracked=fresh
