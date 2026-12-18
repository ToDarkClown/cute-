extends Node2D
## Cosmetic snow canvas. Caller owns trial selection and frame timing.
## All arguments use the canonical 960 x 540 local battle coordinates.

const SIZE := Vector2(960.0, 540.0)
const FAR_PATH := "res://assets/garden_guard_s7_4/atmosphere/snow_far_flake.png"
const NEAR_PATH := "res://assets/garden_guard_s7_4/atmosphere/snow_near_flake.png"
const FAR_CAP := [168, 270, 400]
const NEAR_CAP := [42, 64, 88]
const BUSY_FAR_CAP := [126, 210, 308]
const STATIC_FAR_CAP := [85, 140, 210]
const FAR_POOL := 400
const NEAR_POOL := 88
const STEP := 1.0 / 30.0
const GRID_STEP := 8.0
const GRID_WIDTH := 120
const GRID_HEIGHT := 68
const PAD_MARGIN := 23.0
const GOAL_MARGIN := 75.0
const ROAD_MARGIN := 32.0
const HARD_BIT := 1
const ROAD_BIT := 2

var _tier := -1
var _clock := 0.0
var _next_paint := 0.0
var _traffic := 0.0
var _reduced := false
var _dense := false
var _rects: Array[Rect2] = []
var _cell_veto := PackedByteArray()
var _occupied := PackedVector2Array()
var _goals: Array[Vector2] = []
var _road := PackedVector2Array()
var _starts := PackedVector2Array()
var _traits := PackedVector4Array()
var _far_texture: Texture2D
var _near_texture: Texture2D
# Reserve one canvas item per flake in original paint order. The circular
# flakes retain their anti-aliased geometry; textured flakes keep the former
# absolute rectangle so their screen-space samples stay on the same pixels.
var _flakes: Array[RID] = []
var _visible_flakes := PackedByteArray()
var _read_epoch := 0
var _epochs := PackedInt64Array()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for item in _flakes:RenderingServer.free_rid(item)

func _setup_flakes() -> void:
	for item in _flakes:RenderingServer.free_rid(item)
	_flakes.clear()
	_visible_flakes.resize(FAR_POOL + NEAR_POOL)
	_visible_flakes.fill(0)
	_epochs.resize(FAR_POOL + NEAR_POOL)
	_epochs.fill(0)
	for i in range(FAR_POOL + NEAR_POOL):
		var close := i >= FAR_POOL
		var item := RenderingServer.canvas_item_create()
		_flakes.append(item)
		RenderingServer.canvas_item_set_parent(item,get_canvas_item())
		RenderingServer.canvas_item_set_draw_index(item,i)
		RenderingServer.canvas_item_set_visible(item,false)
		var v := _traits[i]
		var tex := _near_texture if close else _far_texture
		if tex == null or not (close or i % 3 == 0):
			RenderingServer.canvas_item_add_circle(item,Vector2.ZERO,v.y*(0.79 if close else 0.68),Color.WHITE,true)



func configure(tier: int, occupied: PackedVector2Array, goals: Array[Vector2]) -> void:
	_tier = clampi(tier, 0, 2)
	_occupied = occupied.duplicate()
	_goals.assign(goals)
	_clock = 0.0
	_next_paint = STEP
	_traffic = 0.0
	_reduced = false
	_dense = false
	_rects.clear()
	_road.clear()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_far_texture = _try_texture(FAR_PATH)
	_near_texture = _try_texture(NEAR_PATH)
	_grid_prepare()
	_starts.resize(FAR_POOL + NEAR_POOL)
	_traits.resize(FAR_POOL + NEAR_POOL)
	for i in range(FAR_POOL + NEAR_POOL):
		var close := i >= FAR_POOL
		var j := i - FAR_POOL if close else i
		var col := (j * 5 + int(close) * 3) % 13
		var row := (j * 7 + int(close) * 2) % 6
		# Lower tiers still reach both ends of the board from their first frame.
		var x := (float(col) + _u(i, 0)) * SIZE.x / 13.0
		var y := (float(row) + _u(i, 1)) * SIZE.y / 6.0
		_starts[i] = Vector2(x, y)
		_traits[i] = Vector4(
			lerpf(44.0, 64.0, _u(i, 2)) if close else lerpf(17.0, 32.0, _u(i, 2)),
			lerpf(3.2, 5.6, _u(i, 3)) if close else lerpf(1.65, 3.25, _u(i, 3)),
			lerpf(0.68, 0.91, _u(i, 4)) if close else lerpf(0.66, 0.93, _u(i, 4)),
			_u(i, 5) * TAU
		)
	_setup_flakes()
	queue_redraw()


func set_road_points(points: PackedVector2Array) -> void:
	# The route owner gives authoritative, densified board centers.
	_road = points.duplicate()
	_grid_prepare()
	queue_redraw()


func set_protected_rects(rects: Array[Rect2]) -> void:
	# Optional, already culled, board-coordinate AOE / actors / UI regions.
	# Check the painted footprint, not just its center.
	_rects.assign(rects)


func advance(dt: float, awake: bool, reduced: bool, dense: bool) -> void:
	if _tier < 0:
		return
	var changed := reduced != _reduced or dense != _dense
	_reduced = reduced
	_dense = dense
	if not awake or reduced:
		if changed:
			queue_redraw()
		return
	var elapsed := clampf(dt, 0.0, 0.10)
	_clock += elapsed
	_traffic = move_toward(_traffic, 1.0 if dense else 0.0, elapsed * 1.8)
	if changed or _clock >= _next_paint:
		_next_paint = _clock + STEP
		queue_redraw()


func debug_counts() -> Vector2i:
	# Current tier/crowd budget, not visible-on-screen count: exclusions can reduce it.
	if _tier < 0:
		return Vector2i.ZERO
	if _reduced:
		var still: int = STATIC_FAR_CAP[_tier]
		return Vector2i((still >> 1) if _dense else still, 0)
	if _dense:
		return Vector2i(BUSY_FAR_CAP[_tier], 0)
	return Vector2i(FAR_CAP[_tier], NEAR_CAP[_tier])


func _draw() -> void:
	if _tier < 0:
		return
	var t := 0.0 if _reduced else _clock
	# Reuse geometry until the next normal redraw; visibility follows the
	# original masks, positions, alpha, weather budgets and timing below.
	_read_epoch+=1
	var counts := debug_counts()
	# Normal crowd transitions fade budget tails; newly busy frames hide near flakes instantly.
	if _dense and not _reduced:
		counts.x = FAR_CAP[_tier]
	var busy_floor: int = BUSY_FAR_CAP[_tier]
	for i in range(counts.x):
		var weight := 1.0
		if i >= busy_floor:
			weight = 1.0 - _traffic
		if _reduced:
			weight *= 0.90
		_draw_flake(i, t, weight, false)
	for i in range(counts.y):
		_draw_flake(FAR_POOL + i, t, 1.0 - _traffic, true)
	for i in range(_flakes.size()):
		if _visible_flakes[i] != 0 and _epochs[i] != _read_epoch:
			_visible_flakes[i]=0
			RenderingServer.canvas_item_set_visible(_flakes[i],false)


func _draw_flake(i: int, t: float, weight: float, close: bool) -> void:
	if weight <= 0.018:
		return
	var start := _starts[i]
	var v := _traits[i]
	var fall := v.x * (1.0 + 0.13 * float(_tier))
	var y := fposmod(start.y + t * fall, SIZE.y)
	var x := fposmod(start.x + t * fall * (0.34 + 0.13 * float(_tier)) + sin(t * 0.62 + v.w) * 13.0, SIZE.x)
	var p := Vector2(x, y)
	var edge := minf(minf(x, SIZE.x - x), minf(y, SIZE.y - y))
	if edge <= v.y or edge < 2.0:
		return
	var alpha := v.z * weight * smoothstep(v.y, v.y + 19.0, edge)
	if alpha < 0.013:
		return
	var grid := floori(y / GRID_STEP) * GRID_WIDTH + floori(x / GRID_STEP)
	var flags := _cell_veto[grid]
	if (flags & HARD_BIT) != 0:
		return
	if (flags & ROAD_BIT) != 0:
		if close:
			return
		alpha *= 0.49
	for rect in _rects:
		if rect.grow(v.y).has_point(p):
			return
	# Density does the work. No dark ring, shadow, or contrasting outline.
	var white := Color(1.0, 1.0, 1.0, alpha)
	var item:=_flakes[i]
	_epochs[i]=_read_epoch
	if _visible_flakes[i] == 0:
		_visible_flakes[i]=1
		RenderingServer.canvas_item_set_visible(item,true)
	var tex := _near_texture if close else _far_texture
	if tex != null and (close or i % 3 == 0):
		var span := Vector2.ONE * (v.y * (2.55 if close else 2.25))
		RenderingServer.canvas_item_clear(item)
		RenderingServer.canvas_item_add_texture_rect(item,Rect2(p-span*.5,span),tex.get_rid(),false,white)
	else:
		RenderingServer.canvas_item_set_transform(item,Transform2D(0.0,p))
		RenderingServer.canvas_item_set_self_modulate(item,white)


func _grid_prepare() -> void:
	# Conservative, board-locked density mask. Setup O(samples * local mask area);
	# paint does an O(1) grid lookup. The 7px margin covers all sprite corners.
	_cell_veto.resize(GRID_WIDTH * GRID_HEIGHT)
	_cell_veto.fill(0)
	for center in _occupied:
		_mark_cells(center, PAD_MARGIN + 7.0, HARD_BIT)
	for center in _goals:
		_mark_cells(center, GOAL_MARGIN + 7.0, HARD_BIT)
	for center in _road:
		_mark_cells(center, ROAD_MARGIN + 7.0, ROAD_BIT)


func _mark_cells(center: Vector2, radius: float, flag: int) -> void:
	var x0 := clampi(floori((center.x - radius) / GRID_STEP), 0, GRID_WIDTH - 1)
	var y0 := clampi(floori((center.y - radius) / GRID_STEP), 0, GRID_HEIGHT - 1)
	var x1 := clampi(floori((center.x + radius) / GRID_STEP), 0, GRID_WIDTH - 1)
	var y1 := clampi(floori((center.y + radius) / GRID_STEP), 0, GRID_HEIGHT - 1)
	var radius_sq := radius * radius
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var nearest := Vector2(
				clampf(center.x, float(x) * GRID_STEP, float(x + 1) * GRID_STEP),
				clampf(center.y, float(y) * GRID_STEP, float(y + 1) * GRID_STEP)
			)
			if center.distance_squared_to(nearest) <= radius_sq:
				var index := y * GRID_WIDTH + x
				_cell_veto[index] = _cell_veto[index] | flag


static func _u(index: int, slot: int) -> float:
	# Fixed cosmetic stream: no mutable random generator and no simulation input.
	var n := (index + 19) * 6743653 + (slot + 13) * 167777
	n = ((n >> 11) ^ n) * 1871949
	n = (n >> 17) ^ n
	return float(n & 65535) / 65536.0


static func _try_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path, "Texture2D"):
		return ResourceLoader.load(path, "Texture2D") as Texture2D
	return null
