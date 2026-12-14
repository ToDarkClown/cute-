extends "res://scripts/garden_guard/s6_window_glance.gd"
## W05, isolated icon fixtures only. Input in signed device pixels, except
## pointer_local which belongs to the controlled companion window. No polling.
const MARGIN := 32.0
const NEAR := 20.0
const LIMIT := 120.0
var backing := false
var start := Vector2i.ZERO

func target_kind() -> String:
	return "icon"

func clearance(pet: Node) -> int:
	return ceili(MARGIN * pet.app.desktop_view.window_factor())

func duration(pet: Node) -> float:
	return .82 if pet.actor == "fog" else 1.12

func pose(pet: Node) -> void:
	pet.facing = station.side
	pet.motion.body.flip_h = station.side < 0 if pet.actor == "claude" else station.side > 0
	var t := clampf(1.0 - pet.remaining / duration(pet), 0.0, 1.0)
	var weight := sin(PI * t)
	var root: Node2D = pet.motion.deformation_root
	if pet.actor == "deepseek":
		# A single planted fake: lean forward, check and straighten.
		root.rotation = .13 * station.side * weight * sin(TAU * t)
		root.scale.y = 1.0 - .045 * weight
	elif pet.actor == "fog":
		root.rotation = .026 * station.side * weight
		root.scale.y = 1.0 + .025 * weight
	else:
		root.rotation = .087 * station.side * weight
		root.scale.y = 1.0 - .048 * weight * weight

func accept(pet: Node, sample: Dictionary) -> bool:
	# The complete list is the only supported collision source. Never
	# silently ignore extra geometry from another provider contract.
	if (sample.has("avoid") or sample.get("kind") != "icon" or sample.get("synthetic_only") != true or sample.get("real_icons") != false
			or sample.get("exposed") != true or sample.get("visible") != true or sample.get("complete") != true
			or not sample.get("pointer_local") is Vector2i or not sample.get("work") is Rect2i
			or not sample.get("bounds") is Array or not sample.get("poses") is Array):
		return false
	var boxes: Array = sample.bounds
	var poses: Array = sample.poses
	if boxes.size() < 1 or boxes.size() > 48 or poses.size() != boxes.size():
		return false
	var window: Window = pet.app.companion_window
	var options := []
	for i in boxes.size():
		if (not boxes[i] is Rect2i or not boxes[i].has_area() or not sample.work.encloses(boxes[i])
				or not poses[i] is Rect2i):
			return false
		for j in i:
			if boxes[i].intersects(boxes[j]):
				return false
		# W01 supplies one pose per full item. Only a short, straight
		# approach has a known safe reverse path; never improvise a detour.
		var box: Rect2i = poses[i]
		if not box.has_area() or not sample.work.encloses(box):
			continue
		var delta := box.position - window.position
		if station.is_empty():
			if delta.y != 0 or absi(delta.x) > LIMIT * pet.app.desktop_view.window_factor():
				continue
		elif station.id != i + 1:
			continue
		options.append({"id":i+1,"distance":absi(delta.x)})
	options.sort_custom(func(a,b): return a.distance < b.distance if a.distance != b.distance else a.id < b.id)
	for option in options:
		var row := sample.duplicate()
		var index: int = option.id - 1
		row.id = option.id
		row.target = boxes[index]
		row.canvas = poses[index]
		row.avoid = boxes.duplicate()
		row.avoid.remove_at(index)
		var first := station.is_empty()
		if not super.accept(pet,row):
			continue
		if first:
			start = window.position
			if path(pet).is_empty():
				station.clear()
				continue
		return pointer(pet,sample.pointer_local)
	return false

func path(pet: Node) -> Array[Vector2]:
	if station.is_empty() or pet.app.companion_window.position != start:
		return []
	var dx: int = pet.app.pet_position_for(station.foot).x - start.x
	if dx * station.side <= 0:
		return []
	var route := super.path(pet)
	if route.size() != 1:
		return []
	return route

func pointer(pet: Node, local_px: Vector2i) -> bool:
	if not current(pet):
		return false
	var window: Window = pet.app.companion_window
	var scale: float = pet.app.desktop_view.window_factor()
	var cursor := window.position + local_px
	if not station.work.has_point(cursor):
		return false
	var end: Vector2i = start if backing else pet.app.pet_position_for(station.foot)
	var sweep := Rect2i(window.position, window.size).merge(Rect2i(end,window.size))
	if sweep.grow(ceili(5.0*scale)).has_point(cursor):
		return false # Never walk through a pointer on the retreat corridor.
	if backing or not station.target.grow(ceili(NEAR*scale)).has_point(cursor):
		return true
	if not engaged or pet.state not in ["desk_travel","desk_glance"]:
		return false
	# The full transparent canvas is already outside the hit margin.
	# Drop the pose immediately and back off along our own verified segment.
	var dx: int = (window.position.x - start.x) * station.side
	if dx < 1 or window.position.y != start.y:
		return false
	var at: Vector2 = pet.app.desktop_foot()
	var direction := Vector2(-station.side,0)
	var destination := at + direction * mini(dx,ceili(24.0*scale))
	var route: Array[Vector2] = pet.desktop_path(at,destination)
	if route.size() != 1 or pet.route_near_input(at,route):
		return false
	backing = true
	pet.motion.deformation_root.rotation = 0.0
	pet.motion.deformation_root.scale = Vector2.ONE
	pet.facing = -station.side
	pet.move_desk_foot(at + direction)
	if pet.app.desktop_foot() != at + direction or dx <= 2:
		return false
	pet.start_desk_walk(destination,route)
	return pet.state == "desk_travel"
