extends RefCounted
## G038 decorative waterwork only. Bounds at most gate+(-41,-40) to gate+(48,42);
## no controls, collision, routing, gameplay clocks, view motion or RNG.

const ROCK_FALLBACK := Color("a29377")
const PIER_EDGE := Color("817359")
const HOIST_PATH: String = "res://assets/garden_guard_s7_4/special_pilots/sluice_gear_base.png"
static var _foot: Texture2D
static var _cached_foot := false
const WARM := Color("aa7547")
const ISLAND := [
	Vector2(-39, 8), Vector2(-30, 1), Vector2(-17, -5), Vector2(-4, -6),
	Vector2(10, -3), Vector2(16, 4), Vector2(15, 12), Vector2(7, 19),
	Vector2(-4, 24), Vector2(-23, 23), Vector2(-35, 18), Vector2(-41, 13)
]

static func paint(canvas: Node2D, gate: Vector2, current: int, warning: bool, visual_t: float) -> void:
	# Negative time means steady state or reduced motion. Warning is anticipation;
	# during changeover 0...0.48 s interpolates the actual two gate positions.
	var switching := not warning and visual_t >= 0.0 and visual_t < 0.48
	var moved := smoothstep(0.0, 0.38, visual_t) if switching else 1.0
	_basin(canvas, gate)
	for side in range(2):
		var flow := -1.0 if side == 0 else 1.0
		var opening := (moved if side == current else 1.0 - moved)
		var sill := gate + Vector2(1, flow * (22.0 if side == 0 else 23.0))
		_sidewall(canvas, sill + Vector2(-13, 0), 1 if side == 0 else 3)
		_sidewall(canvas, sill + Vector2(12, 0), 2 if side == 0 else 4)
		_flap(canvas, sill, flow, opening)
		if side == current:
			_water_marks(canvas, sill, flow, visual_t if switching else -1.0)
		else:
			_dry_mark(canvas, sill, flow)
	_hoist(canvas, gate + Vector2(27, 5), current, warning, visual_t, moved)
	_reeds(canvas, gate + Vector2(-26, 21), -1.0)
	_reeds(canvas, gate + Vector2(21, 34), 1.0)

static func _poly(c: Node2D, origin: Vector2, points: Array, tone: Color) -> void:
	var shape := PackedVector2Array()
	for p: Vector2 in points:
		shape.push_back(origin + p)
	c.draw_colored_polygon(shape, tone)

static func _basin(c: Node2D, f: Vector2) -> void:
	var rim := PackedVector2Array()
	for p: Vector2 in ISLAND:
		rim.push_back(f + p)
	rim.push_back(f + ISLAND[0])
	c.draw_polyline(rim, Color("748e6e18"), 4.0, true)
	_poly(c, f, ISLAND, Color("829f7b47"))
	var water := PackedVector2Array()
	for p: Vector2 in ISLAND:
		water.push_back(f + Vector2(-9, 8) + (p - Vector2(-9, 8)) * 0.83)
	c.draw_colored_polygon(water, Color("80b6ac65"))
	_poly(c, f, [Vector2(-31,10),Vector2(-16,4),Vector2(-2,3),Vector2(10,7),Vector2(7,13),Vector2(-4,18),Vector2(-21,17),Vector2(-32,14)], Color("aed7bd49"))
	c.draw_polyline(PackedVector2Array([f + Vector2(-37,9), f + Vector2(-30,5), f + Vector2(-23,4), f + Vector2(-16,2)]), Color("d5e6bc9a"), 1.5, true)
	c.draw_line(f + Vector2(-20,13), f + Vector2(-11,11), Color("e2edc8a0"), 1.3, true)
	c.draw_line(f + Vector2(-8,10), f + Vector2(-4,9), Color("e2edc879"), 1.15, true)
	# Two stones in the wet lip keep it tied to the soft creek palette.
	_sidewall(c, f + Vector2(-32,18), 5, 0.59)
	_sidewall(c, f + Vector2(-35,15), 7, 0.45)

static func _sidewall(c: Node2D, p: Vector2, tint: int, s: float = 1.0) -> void:
	var bank := ROCK_FALLBACK.lerp(Color("c3b69a"), float(tint % 3) * 0.13)
	_poly(c, p, [Vector2(-6,4)*s,Vector2(-7,-2)*s,Vector2(-4,-7)*s,Vector2(3,-8)*s,Vector2(6,-5)*s,Vector2(7,3)*s,Vector2(5,6)*s,Vector2(-3,6)*s], PIER_EDGE)
	_poly(c, p, [Vector2(-6,3)*s,Vector2(-6,-2)*s,Vector2(-3,-6)*s,Vector2(2,-7)*s,Vector2(5,-4)*s,Vector2(6,2)*s,Vector2(4,3)*s,Vector2(-2,4)*s], bank)
	c.draw_line(p + Vector2(-4,-4)*s, p + Vector2(2,-6)*s, Color("e6d8b199"), 1.3*s, true)
	c.draw_line(p + Vector2(-1,3)*s, p + Vector2(5,1)*s, Color("e0c69b66"), 0.8*s, true)

static func _flap(c: Node2D, p: Vector2, flow: float, opening: float) -> void:
	# Pivot is always on the bank. Open flap folds away from the lane.
	var hinge := p + Vector2(-11, 0)
	var v := Vector2(1,0).rotated(flow * 1.08 * opening)
	var endpoint := hinge + v * 23.0
	var plank_normal := v.orthogonal()
	c.draw_line(hinge + Vector2(1.0,2.4), endpoint + Vector2(1.0,2.4), Color("5e5d446b"), 6.0, true)
	c.draw_line(hinge, endpoint, Color("765438"), 5.5, true)
	c.draw_line(hinge - plank_normal * 0.8, endpoint - plank_normal * 0.8, WARM, 3.3, true)
	c.draw_line(hinge + v * 4.0 - plank_normal * 1.1, endpoint - v * 1.4 - plank_normal * 1.1, Color("d8ae72"), 1.2, true)
	for u in [0.23, 0.72]:
		var strap := hinge.lerp(endpoint, u)
		c.draw_line(strap - plank_normal * 2.6, strap + plank_normal * 1.9, Color("756953"), 1.35, true)
	c.draw_circle(hinge, 2.5, Color("6e553b"), true, -1.0, true)
	c.draw_circle(hinge - Vector2(0.6,0.5), 1.1, Color("e0b46f"), true, -1.0, true)

static func _dry_mark(c: Node2D, p: Vector2, flow: float) -> void:
	var a := p + Vector2(1.0, flow * 7.0)
	c.draw_line(a + Vector2(-5,-flow), a + Vector2(4,flow), Color("9e8d693a"), 1.5, true)
	c.draw_line(a + Vector2(-3,flow*3.1), a + Vector2(0,flow*5.0), Color("a68f713d"), 1.15, true)
	c.draw_line(a + Vector2(4,flow*2.6), a + Vector2(6,flow*5.0), Color("a68f7135"), 1.0, true)

static func _water_marks(c: Node2D, p: Vector2, flow: float, t: float) -> void:
	if t < 0.0:
		for i in range(2):
			var base := p + Vector2(-1.0 + 4.5 * i, flow * (6.0 + i * 5.0))
			c.draw_line(base, base + Vector2(0, flow * 4.0), Color("e3f2d8aa"), 1.1, true)
		return
	# One two-ridge pulse, away from the sluice only. Leaves the lane markings alone.
	var progress := clampf(t / 0.48, 0.0, 1.0)
	for i in range(2):
		var dist := (4.6 + float(i) * 4.8 + 9.1 * progress) * flow
		var base := p + Vector2(0, dist)
		var half_width := 3.6 + float(i) * 1.1 + progress
		var alpha := (1.0 - progress) * (0.57 - float(i) * 0.12)
		c.draw_polyline(PackedVector2Array([base + Vector2(-half_width,-flow*1.1),base + Vector2(0,flow*1.9),base + Vector2(half_width,-flow*1.1)]), Color(0.88, 0.97, 0.83, alpha), 1.6, true)

static func _hoist(c: Node2D, p: Vector2, _lane: int, _warning: bool, _t: float, _moved: float) -> void:
	# One painted, planted crank now replaces the floating knob and its pedestal.
	# The free-moving gate leaves are still driven exclusively by the real gate.
	if not _cached_foot:
		_cached_foot = true
		if ResourceLoader.exists(HOIST_PATH):
			_foot = load(HOIST_PATH) as Texture2D
	if _foot != null:
		var foot := p + Vector2(7,10)
		var extent := Vector2(45,53)
		c.draw_texture_rect(_foot,Rect2(foot-Vector2(extent.x*.5,extent.y),extent),false)
	else:
		_sidewall(c,p+Vector2(-6,4),2,1.1)
		_sidewall(c,p+Vector2(5,4),1,1.14)
		c.draw_line(p+Vector2(-8,0),p+Vector2(8,0),WARM,4,true)

static func _reeds(c: Node2D, p: Vector2, tilt: float) -> void:
	for i in range(4):
		var u := float(i)
		var blade := p + Vector2((u-1.4)*2.0, 0)
		var top := blade + Vector2(tilt * (2.2+u*0.65), -5.5-u*0.88)
		var middle := blade.lerp(top,0.52) + Vector2(tilt * 0.6,0)
		_poly(c, blade, [Vector2(-0.6,1.0),middle-blade-Vector2(0.7,0),top-blade,middle-blade+Vector2(0.85,0.65),Vector2(0.9,1.0)], Color("66805da6").lerp(Color("acb078c2"),u/4.0))
