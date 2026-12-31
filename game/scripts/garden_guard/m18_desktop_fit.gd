extends RefCounted
## Windows uses the S6 pointer polygon as a *visible* native region as well.
## Only the transparent pet uses these individual display passes. A title/seat
## can slide rather than making the body (or every other item) smaller. Long
## feathers keep their aspect ratio. Nothing here is a Control or an input area.
const PASS := [&"plate", &"seat", &"wings", &"rear_flight", &"front_flight", &"weather", &"title"]
const AbstractSkins18 = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const ShaderFinishes18 = preload("res://scripts/garden_guard/m18_shader_finishes.gd")
var _owner: WeakRef
var _slots: Array[Node2D] = []

class Slot extends Node2D:
	var fx
	var kind: StringName
	func _draw() -> void:
		if fx == null: return
		match kind:
			&"plate": fx._draw_fakepng_plate(self)
			&"seat":
				if fx.motion.styles.has("backdrop_fx"): fx.motion.draw_base(self)
				else: fx._draw_backdrop(self, fx.backdrop_id)
			&"wings": fx.motion.draw_wings(self)
			&"rear_flight", &"front_flight":
				var front := kind == &"front_flight"
				if fx.motion.styles.has("companion_fx"): fx.motion.draw_flight(self, front)
				else: fx._draw_companion(self, fx.companion_id, front)
			&"weather": fx._draw_weather(self, fx.weather_id)
			&"title":
				if fx.motion.styles.has("overhead_fx"): fx.motion.draw_title(self)
				else: fx._draw_overhead(self, fx.overhead_id)

func bind(fx, owner_ref: WeakRef) -> void:
	_owner = owner_ref
	for i in PASS.size():
		var slot := Slot.new()
		slot.fx = fx
		slot.kind = PASS[i]
		slot.name = "M18Desk%d" % i
		slot.hide()
		(fx.back_layer if i < 4 else fx.front_layer).add_child(slot)
		_slots.append(slot)

# Per-pass padded ink envelopes in the actual 128-unit drawing space.
# For followers use the moving anchor, NOT their whole orbit: the orbit can
# tighten slightly without reducing the size or detail of the moving item.
static func _ink(kind: StringName, fx) -> Rect2:
	var m = fx.motion
	match kind:
		&"plate": return Rect2(-48,-48,96,96)
		&"seat":
			match String(m.styles.get("backdrop_fx", "")):
				"chair": return Rect2(-53,-20,106,99)
				"stool":
					return Rect2(-66,22,126,60) if m._stick_cat else Rect2(-51,24,102,55)
				"carpet": return Rect2(-57,10,114,76)
				"sushi": return Rect2(-56,13,112,78)
			if fx.backdrop_id == "m18_back_buddha": return Rect2(-66,-70,132,132)
			return Rect2(-53,14,106,57)
		&"wings":
			if m._stick_cat:
				return Rect2(-69,-21,97,89)
			return Rect2(-91,-44,179,104)
		&"rear_flight", &"front_flight":
			var style := String(m.styles.get("companion_fx", ""))
			if style.is_empty(): return Rect2(-69,-60,138,110)
			var radius := ceilf(float(m.SIZES[style]) * .75 * float(m.size) + 3.)
			var ink := Rect2(Vector2(m.flight) - Vector2.ONE*radius, Vector2.ONE*radius*2.)
			if style == "heli":
				# Lamp, spinning rotor and cone are independent of the PNG silhouette.
				ink = ink.merge(Rect2(Vector2(m.flight)+Vector2(-7,-22),Vector2(85,94)))
			if style in ["slipper","scallion","guard","sausage","toilet"]:
				ink = ink.grow(6.)
			return ink
		&"weather":
			if fx.weather_id == "m18_weather_storm" and not fx.overhead_id.is_empty():
				return Rect2(-85,-67,69,142)
			return Rect2(-56,-85,112,144)
		&"title": return _title_ink(fx)
	return Rect2()

# Envelope of the CURRENT title stamp including transparent outer texels.
# It is tighter than a union of upright, sleeping, stamping and charged poses,
# so the crown has its own upper lane rather than sitting across an ear.
static func _title_ink(fx) -> Rect2:
	var m = fx.motion
	var style := String(m.styles.get("overhead_fx",""))
	if style.is_empty(): return Rect2(-40,-85,80,37)
	var t := float(m.time)
	var at := Vector2(0,-73. + (0. if m.quiet else sin(t*2.5)*2.) + 14.*float(m.rest))
	var stretch := Vector2(float(m.flip),.74)
	var angle := 0.
	if not m.quiet:
		match style:
			"champion":
				at.y -= 4.*float(m.beat)
				angle = sin(t*3.)*.04
			"certified":
				var stamp := sin(minf(1., fposmod(t,3.)*2.5)*PI)
				stretch *= 1.+.13*stamp
				angle = -.12*stamp
			"power":
				at += Vector2(sin(t*48.),cos(t*40.))*2.5*float(m.beat)
				stretch *= 1.+.1*float(m.beat)
	var side := float(m.SIZES[style])
	var pose := Transform2D(angle,stretch,0.,at)
	return (pose * Rect2(-Vector2.ONE*side*.5,Vector2.ONE*side)).grow(1.5)

static func _enabled(kind: StringName, fx) -> bool:
	match kind:
		&"plate": return fx.fakepng
		&"seat": return not fx.backdrop_id.is_empty()
		&"wings": return fx.motion.styles.has("wing_fx")
		&"rear_flight", &"front_flight":
			if fx.motion.styles.has("companion_fx"):
				return (kind == &"front_flight") == bool(fx.motion.front)
			return not fx.companion_id.is_empty()
		&"weather": return not fx.weather_id.is_empty()
		&"title": return not fx.overhead_id.is_empty()
	return false

# All axes here are in the pet window, not the potentially mirrored, leaned,
# bobbing and DPI-scaled actor frame. Apply a uniform scale only if translation
# alone cannot fit the ink; never enlarge an item.
static func _placement(parent_to_pet: Transform2D, ink: Rect2, safe: Rect2, nudge: Vector2) -> Transform2D:
	var moved := parent_to_pet * Transform2D(0., nudge)
	var box: Rect2 = moved * ink
	var k := minf(1., minf(safe.size.x/maxf(.01,box.size.x), safe.size.y/maxf(.01,box.size.y)))
	var half_size := box.size * k * .5
	var center := box.get_center().clamp(safe.position + half_size, safe.end - half_size)
	var fit := Transform2D(Vector2.RIGHT*k, Vector2.DOWN*k, center - box.get_center()*k)
	return parent_to_pet.affine_inverse() * fit * moved

func sync(fx) -> void:
	var pet = _owner.get_ref() if _owner != null else null
	if not is_instance_valid(pet): return
	# The exact same S6 foot rectangle as input_polygon(), plus a 2px
	# antialiasing margin; the OS polygon is neither grown nor regenerated.
	var safe: Rect2 = pet.s6_pet_rect(pet.foot()).intersection(Rect2(Vector2.ZERO, Vector2(pet.CANVAS))).grow(-2.)
	if not safe.has_area(): return
	var to_pet: Transform2D = pet.global_transform.affine_inverse() * fx.back_layer.global_transform
	for i in _slots.size():
		var slot := _slots[i]
		var kind: StringName = PASS[i]
		slot.visible = _enabled(kind,fx)
		if not slot.visible: continue
		var nudge := Vector2.ZERO
		if kind in [&"front_flight", &"rear_flight"] and fx.motion.styles.has("companion_fx"):
			nudge.x = -float(fx.motion.flight.x)*.17
			# A top title owns the top lane; the rotor/brain still flies on the
			# side and keeps its full size, original pulse, rest and movement.
			if not fx.overhead_id.is_empty():
				nudge.y = maxf(0., -22. - float(fx.motion.flight.y)) * (1. - float(fx.motion.rest))
		var ink := _ink(kind,fx)
		var pre := Transform2D.IDENTITY
		if kind == &"wings" and fx.motion._stick_cat:
			# Reserve the front third for the open face even after OS clamping.
			pre = Transform2D(Vector2.RIGHT*.61, Vector2.DOWN*.81, Vector2(-11,3))
		if kind == &"seat" and fx.motion.styles.get("backdrop_fx","") == "stool":
			# Squash only the stool under the feet, never the pet or its hit region.
			pre = Transform2D(Vector2.RIGHT*.91, Vector2.DOWN*.51, Vector2(0,28))
		if kind in [&"front_flight", &"rear_flight"] and fx.motion.styles.get("companion_fx","") in ["copy","heli"]:
			var pivot:Vector2 = fx.motion.flight
			var k := .69 if fx.motion._stick_cat else .78
			if fx.motion._stick_cat and fx.motion.styles.companion_fx == "copy":
				k = .48
				ink = Rect2(pivot-Vector2.ONE*24.,Vector2.ONE*48.)
			pre = Transform2D(Vector2.RIGHT*k, Vector2.DOWN*k, pivot*(1.-k))
			nudge.x = -5.
			if fx.motion.styles.companion_fx == "heli": nudge.y += 10.
		if kind == &"title":
			var k := .58 if fx.motion.styles.get("overhead_fx","") == "champion" else .71
			var pivot := ink.get_center()
			pre = Transform2D(Vector2.RIGHT*k, Vector2.DOWN*k, pivot*(1.-k))
			var box: Rect2 = (to_pet*pre)*ink
			var hover := 0. if fx.reduced_motion else 1.5+1.5*sin(float(fx.clock)*2.5)
			var dy := safe.position.y + 1.5 + hover + 2.*float(fx.motion.rest) - box.position.y
			pre = to_pet.affine_inverse() * Transform2D(0.,Vector2(0,dy)) * to_pet * pre
		slot.self_modulate = fx.body.self_modulate # Parent self_modulate is deliberately not inherited by CanvasItem.
		var want_neon: bool = AbstractSkins18.tube_revision() and (
			(kind == &"wings" and fx.motion.styles.get("wing_fx", "") == "tube")
			or (kind in [&"rear_flight", &"front_flight"] and fx.motion.styles.get("companion_fx", "") == "copy")
		)
		slot.material = ShaderFinishes18.neon_material("default", 1.0, fx.reduced_motion, 1.0, true) if want_neon else null
		slot.transform = pre * _placement(to_pet*pre, ink, safe, nudge)
		slot.queue_redraw()
