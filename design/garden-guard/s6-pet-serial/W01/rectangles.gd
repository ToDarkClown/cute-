extends RefCounted
## W01: pure test geometry. No clock, input, display, IO, or scene references.
## All positions are physical pixels on one signed virtual work area. Rectangles
## have exclusive far edges. A valid pose is NOT permission to move or click.

static func actor(extent: Vector2i, logical: Vector2i, pivot: Vector2, size: Vector2) -> Dictionary:
	if extent.x < 1 or extent.y < 1 or logical.x < 1 or logical.y < 1 or not size.is_finite() or size.x <= 0 or size.y <= 0 or not pivot.is_finite():
		return {}
	var scale := float(extent.x) / logical.x
	var anchor := pivot * scale
	var corner := Vector2i((anchor - Vector2(size.x * .5, size.y) * scale).floor())
	var end := Vector2i((anchor + Vector2(size.x * .5, 0) * scale).ceil())
	var body := Rect2i(corner, end - corner)
	if not Rect2i(Vector2i.ZERO, extent).encloses(body):
		return {}
	return {"extent":extent, "anchor":anchor, "body":body, "gap":ceili(8.0 * scale)}

static func zone(placement: Dictionary, point: Vector2i) -> String:
	if not placement.get("ok", false) or not placement.canvas.has_point(point):
		return "outside"
	# A body box is an estimate. Neither zone establishes an actual native hit.
	return "body_box" if placement.body.has_point(point) else "margin_unknown"

static func reject(reason: String) -> Dictionary:
	return {"ok":false, "reason":reason}

static func propose(work: Rect2i, items: Array, token: int, revision: int, start: Vector2, shape: Dictionary) -> Dictionary:
	if not work.has_area() or not start.is_finite() or not Rect2(work).has_point(start) or revision <= 0 or token <= 0 or shape.is_empty():
		return reject("invalid")
	var target := Rect2i()
	var kind := ""
	var ids := {}
	var reserved: Array[Rect2i] = []
	for obj: Dictionary in items:
		if obj.get("id",0) <= 0 or obj.id in ids or not obj.get("kind","") in ["window","icon","avoid"] or not obj.get("rect",Rect2i()).has_area():
			return reject("invalid")
		ids[obj.id] = true
		if obj.id == token and obj.kind != "avoid":
			target = obj.rect
			kind = obj.kind
		else:
			reserved.append(obj.rect)
	if not target.has_area():
		return reject("removed")
	if not work.encloses(target):
		return reject("partial")
	for other in reserved:
		# Unknown stacking: do not invent a visible edge for obscured targets.
		if other.intersects(target):
			return reject("overlap")
	var best := reject("no_edge")
	for side: String in ["left","right","top","bottom"]:
		var fixed_axis := 0 if side in ["left","right"] else 1
		var along := 1 - fixed_axis
		var size: Vector2i = shape.extent
		var foot: Vector2 = shape.anchor
		var gap: int = shape.gap
		var pos := Vector2i.ZERO
		pos[fixed_axis] = target.end[fixed_axis] + gap if side in ["right","bottom"] else target.position[fixed_axis] - gap - size[fixed_axis]
		if pos[fixed_axis] < work.position[fixed_axis] or pos[fixed_axis] + size[fixed_axis] > work.end[fixed_axis]:
			continue
		# Clamp the actual (possibly fractional) foot to the target's span.
		var low := maxi(work.position[along], ceili(target.position[along] - foot[along]))
		var high := mini(work.end[along] - size[along], ceili(target.end[along] - foot[along]) - 1)
		if low > high:
			continue
		# The nearest integer point on a line survives, or the nearest free
		# component begins/ends next to an expanded blocker or a work boundary.
		var nearest := start[along] - foot[along]
		var points: Array[int] = [low,high,clampi(floori(nearest),low,high),clampi(ceili(nearest),low,high)]
		var bands: Array[Rect2i] = []
		for other in reserved:
			var pad := other.grow(gap)
			if pad.end[fixed_axis] <= pos[fixed_axis] or pad.position[fixed_axis] >= pos[fixed_axis]+size[fixed_axis]:
				continue
			bands.append(pad)
			points.append(pad.position[along]-size[along])
			points.append(pad.end[along])
		points.sort()
		for point in points:
			if point < low or point > high:
				continue
			pos[along] = point
			var box := Rect2i(pos,size)
			var clear := true
			for band in bands:
				if box.intersects(band):
					clear = false
					break
			if not clear:
				continue
			var at := Vector2(pos) + foot
			var cost := at.distance_squared_to(start)
			if not best.ok or cost < best.cost:
				var body: Rect2i = shape.body
				best = {"ok":true,"id":token,"kind":kind,"revision":revision,"target":target,"work":work,"side":side,"cost":cost,
					"foot":at,"canvas":box,"body":Rect2i(pos + body.position,body.size)}
	return best

static func recheck(old: Dictionary, work: Rect2i, items: Array, revision: int, shape: Dictionary) -> bool:
	# Any snapshot change invalidates a reservation, even on a reused token.
	# Re-test geometry too: never slide yesterday's target to a new position.
	if not old.get("ok",false) or old.revision != revision or old.work != work:
		return false
	var now := propose(work, items, old.id, revision, old.foot, shape)
	return now.ok and now.kind == old.kind and now.target == old.target and now.canvas == old.canvas and now.body == old.body and now.foot == old.foot and now.side == old.side
