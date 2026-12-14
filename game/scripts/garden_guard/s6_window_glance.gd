extends RefCounted
## A short lease on one already-vetted W01 side pose. No external source:
## positions are signed physical pixels. Invalidations must be pushed at once.
const LOOK := 1.55
const TTL := .75
var engaged := false
var station := {}
var last_sequence := 0
var accepted_at := 0.0
var received_ms := 0

static func permitted(pet: Node) -> bool:
	var app: Node = pet.app
	var view: Control = app.desktop_view
	var window: Window = app.companion_window
	return (app.model.state.mode == "pet" and not app.typing_mode() and not view.activity_open()
		and not app.model.state.settings.get("pet_low_power",true) and app.pet_can_roam()
		and window.visible and window.mode != Window.MODE_MINIMIZED and not app.overlay_hidden
		and not app.minimized_to_tray and not app.modal_open and not app.shop_open()
		and not app.companion_menu.visible and not view.pressed and not view.dragging
		and app.window_drag_handle == null and app.desk_furniture.grabbed.is_empty()
		and app.desk_furniture.rolled.is_empty() and not pet.props_block_autonomy()
		and not pet.desk_manual and pet.interaction_id.is_empty() and pet.active() and pet.can_walk()
		and not pet.suspended and not pet.motion.falling and pet.life.mode == "free"
		and pet.life.activity != "quiet" and pet.last_input > .5 and pet.recent_until <= pet.clock
		and pet.stroll_glance <= pet.clock and pet.chicken_settle_until <= pet.clock)

func current(pet: Node, dt: float = 0.0) -> bool:
	return (not station.is_empty() and pet.clock + dt - accepted_at <= TTL
		and Time.get_ticks_msec() - received_ms <= 750 and permitted(pet)
		and station.work == pet.app.desk_furniture.area and station.size == pet.app.companion_window.size
		and station.policy == pet.app.position_range() and station.actor == pet.actor
		and (not engaged or (not pet.desk_layout_changed() and pet.desk_reachable(pet.desk_goal,false)
			and pet.app.desktop_foot().distance_to(pet.desk_goal if pet.state == "desk_glance" else pet.desk_position) <= 1.0)))

func target_kind() -> String:
	return "window"

func clearance(pet: Node) -> int:
	return ceili(8.0 * pet.app.desktop_view.window_factor())

func duration(_pet: Node) -> float:
	return LOOK

func accept(pet: Node, sample: Dictionary) -> bool:
	if (not permitted(pet) or (not engaged and pet.state != "idle")
			or sample.get("authorized") != true or sample.get("stable") != true
			or sample.get("clear") != true or sample.get("kind") != target_kind() or sample.get("state") != "normal"
			or not (sample.get("sequence") is int and sample.get("issued_ms") is int)
			or not (sample.get("id") is int and sample.get("revision") is int)
			or not (sample.get("target") is Rect2i and sample.get("canvas") is Rect2i)
			or not (sample.get("work") is Rect2i and sample.get("avoid") is Array)):
		return false
	var now := Time.get_ticks_msec()
	if (sample.sequence <= 0 or sample.revision <= 0 or sample.id <= 0 or sample.avoid.size()>64
			or sample.issued_ms > now or now - sample.issued_ms > 750 or sample.work != pet.app.desk_furniture.area):
		return false
	var target: Rect2i = sample.target
	var box: Rect2i = sample.canvas
	var gap := clearance(pet)
	var origin: Vector2 = pet.foot() * pet.app.desktop_view.window_factor()
	var foot := Vector2(box.position) + origin
	if (not target.has_area() or not sample.work.encloses(target) or not sample.work.encloses(box)
			or box.size != pet.app.companion_window.size or foot.y < target.position.y or foot.y >= target.end.y):
		return false
	var side := 1 if box.end.x + gap == target.position.x else -1 if target.end.x + gap == box.position.x else 0
	if side == 0:
		return false
	var padded: Array[Rect2i] = [target.grow(gap)]
	for rect in sample.avoid:
		if not rect is Rect2i or not rect.has_area() or rect.intersects(target) or rect.grow(gap).intersects(box):
			return false
		padded.append(rect.grow(gap))
	# Copy value types only; no titles, handles, caller dictionary or history.
	var value := {"id":sample.id, "revision":sample.revision, "target":target, "work":sample.work,
		"foot":foot, "size":box.size, "side":side, "padded":padded, "actor":pet.actor, "policy":pet.app.position_range()}
	if not station.is_empty():
		if value != station or not current(pet) or sample.sequence < last_sequence:
			return false
		if sample.sequence == last_sequence or pet.clock - accepted_at < .44:
			return true # A duplicate or early packet can never extend the lease.
		if sample.issued_ms < received_ms:
			return false
	station = value
	last_sequence = sample.sequence
	accepted_at = pet.clock
	received_ms = sample.issued_ms
	return true

func path(pet: Node) -> Array[Vector2]:
	if not current(pet):
		return []
	var here: Vector2 = pet.app.desktop_foot()
	if here.distance_to(station.foot) < 10.0 * pet.app.desktop_view.window_factor():
		return []
	var route: Array[Vector2] = pet.desktop_path(here, station.foot)
	if route.is_empty() or pet.route_near_input(here,route):
		return []
	# Reject a furniture detour that would sweep any part of the canvas
	# across a protected surface. Do not infer click-through from alpha.
	var origin: Vector2 = pet.foot() * pet.app.desktop_view.window_factor()
	var from := here - origin
	for waypoint in route:
		var to: Vector2 = waypoint - origin
		for rect: Rect2i in station.padded:
			var blocked := Rect2(Vector2(rect.position - station.size), Vector2(rect.size + station.size)).grow(-.25)
			if blocked.has_point(from) or blocked.has_point(to) or pet.segment_hits(from,to,blocked):
				return []
		from = to
	return route

func pose(pet: Node) -> void:
	pet.facing = station.side
	pet.motion.body.flip_h = station.side < 0 if pet.actor=="claude" else station.side > 0
	var weight := smoothstep(0,.38,LOOK - pet.remaining) * smoothstep(0,.42,pet.remaining)
	var root: Node2D = pet.motion.deformation_root
	root.rotation = -.105 * station.side * weight
	root.scale.y = 1.0 + .045 * weight
