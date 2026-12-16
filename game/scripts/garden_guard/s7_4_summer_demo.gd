extends Node2D
## Creek at G100; contained quiet ripples only on authored wetland cells elsewhere.
## Artwork in 960x540 battle coordinates: summer/terrain.png, not the grassy ground.png.
const SHADER: Shader = preload("res://scripts/garden_guard/shaders/s7_4_brook_current.gdshader")
const TERRAIN := "res://assets/garden_guard_s7_4/summer/terrain.png"
const BOUNDS := Rect2(64.0, 0.0, 246.0, 540.0)
const BOARD := Vector2i(960, 540)
const STEP_PX := 2
const MASK_W := 123
const MASK_H := 270
const UPDATE_STEP := 1.0 / 30.0
const SPEED := 38.0

static var _cache_texture_id := 0
static var _cache_color_mask: Image
# G100 is the only authored brook. Retain at most one finished layout
# across map node rebuilds; the animation/material stay per instance.
static var _cached_brook_key: Array = []
static var _cached_brook_bits := PackedByteArray()
static var _cached_brook_cells := 0
static var _cached_brook_texture: ImageTexture

var _enabled := false
var _time := 0.0
var _next_update := 0.0
var _travel := 0.0
var _wake := false
var _reduced := false
var _dense := false
var _mask_cells := 0
var _mask_bits := PackedByteArray()
var _mask_texture: ImageTexture
var _shader_mat: ShaderMaterial
var _ponds := PackedVector2Array()
var _pond_surface: Node2D
var _authored_wet_cells := 0


func configure(roads: Array[Vector2], occupied: PackedVector2Array, goals: Array[Vector2], fixtures: PackedVector2Array, theme: Dictionary) -> void:
	_enabled = false
	_time = 0.0
	_next_update = 0.0
	_travel = 0.0
	_wake = false
	_reduced = false
	_dense = false
	_mask_cells = 0
	_mask_bits.clear()
	_mask_texture = null
	_ponds.clear()
	_pond_surface = null
	_authored_wet_cells = 0
	# A missing/unknown layout is not a river. Use only proven native wet cells.
	if not _matches_sample(theme):
		var kind := str(theme.get("visual_id", ""))
		if kind.begins_with("s74_summer"):
			var actual: PackedVector2Array = theme.get("summer_life_wetland_points", PackedVector2Array())
			_authored_wet_cells = actual.size()
			for p in actual:
				if not Rect2(-21, -10, 1002, 560).has_point(p):
					continue
				_ponds.append(p)
			_pond_surface = theme.get("summer_pond_surface_owner") as Node2D
			if is_instance_valid(_pond_surface) and not _ponds.is_empty():
				# Draw as part of the wetland pass, so actual lily/reed/road art
				# occludes rather than erasing an entire small pond near a pad.
				_pond_surface.wetland_ripple_draw = _draw_ponds
				_pond_surface.queue_redraw()
			else:
				_ponds.clear()
		queue_redraw()
		return
	var source: Texture2D = theme.get("summer_brook_terrain_texture") as Texture2D
	if source == null and ResourceLoader.exists(TERRAIN, "Texture2D"):
		source = ResourceLoader.load(TERRAIN, "Texture2D") as Texture2D
	if source == null:
		queue_redraw()
		return
	if not _prepare_brook_mask(source, roads, occupied, goals, fixtures):
		queue_redraw()
		return
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = SHADER
	_shader_mat.set_shader_parameter("board_bounds", Vector4(BOUNDS.position.x, BOUNDS.position.y, BOUNDS.size.x, BOUNDS.size.y))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	material = _shader_mat
	_enabled = true
	_sync_shader()
	queue_redraw()


func _prepare_brook_mask(source: Texture2D, roads: Array[Vector2], occupied: PackedVector2Array,
		goals: Array[Vector2], fixtures: PackedVector2Array) -> bool:
	_mask_cells = 0
	_mask_bits = PackedByteArray()
	_mask_texture = null
	var source_id := source.get_instance_id()
	var key := [source_id, PackedVector2Array(roads), occupied.duplicate(), PackedVector2Array(goals), fixtures.duplicate()]
	if key == _cached_brook_key:
		_mask_cells = _cached_brook_cells
		_mask_bits = _cached_brook_bits.duplicate()
		_mask_texture = _cached_brook_texture
		return _mask_texture != null
	if _cache_color_mask == null or _cache_texture_id != source_id:
		var terrain_image := source.get_image()
		if terrain_image == null or terrain_image.is_empty() or terrain_image.get_size() != BOARD:
			return false
		if terrain_image.is_compressed() and terrain_image.decompress() != OK:
			return false
		_cache_color_mask = _extract_water_mask(terrain_image)
		_cache_texture_id = source_id
	var mask := _cache_color_mask.duplicate() as Image
	# Protect the actual route and live board locations too. Final sprite layering
	# is below scenery, not a shader attempting to guess its silhouette.
	for p in roads:
		_stamp_clear(mask, p, 30.0, 39.0)
	for p in occupied:
		_stamp_clear(mask, p, 20.0, 26.0)
	for p in goals:
		_stamp_clear(mask, p, 59.0, 68.0)
	for p in fixtures:
		_stamp_clear(mask, p, 3.0, 7.0)
	_mask_bits.resize(MASK_W * MASK_H)
	_mask_bits.fill(0)
	for y in range(MASK_H):
		for x in range(MASK_W):
			if mask.get_pixel(x, y).a > 0.025:
				_mask_cells += 1
				_mask_bits[y * MASK_W + x] = 1
	if _mask_cells > 0:
		_mask_texture = ImageTexture.create_from_image(mask)
	_cached_brook_key = key
	_cached_brook_bits = _mask_bits.duplicate()
	_cached_brook_cells = _mask_cells
	_cached_brook_texture = _mask_texture
	return _mask_texture != null


func advance(dt: float, awake: bool, reduced: bool, dense: bool) -> void:
	if not _enabled and _ponds.is_empty():
		return
	var changed := _reduced != reduced or _dense != dense
	_wake = awake
	_reduced = reduced
	_dense = dense
	if awake and not reduced:
		_time += clampf(dt, 0.0, 0.1)
		if _time >= _next_update:
			_next_update = _time + UPDATE_STEP
			_travel = _time * SPEED
			changed = true
	if changed:
		if _enabled:
			_sync_shader()
		if not _ponds.is_empty() and is_instance_valid(_pond_surface):
			_pond_surface.queue_redraw()


func debug_snapshot() -> Dictionary:
	return {
		"enabled": _enabled or not _ponds.is_empty(),
		"pond_cells": _ponds.size(),
		"authored_wet_cells": _authored_wet_cells,
		"water_layout": "authored_brook" if _enabled else ("native_wetlands" if not _ponds.is_empty() else "dry"),
		"clock": _time,
		"awake": _wake,
		"reduced": _reduced,
		"dense": _dense,
		"flow_shader_quads": 1 if _enabled else 0,
		"flow_mask_cells": _mask_cells,
		"flow_mask_px": Vector2i(MASK_W, MASK_H),
		"flow_mask_source": "terrain_png_cyan_alpha" if _enabled else "none",
		"flow_travel_px": _travel if _enabled and not _reduced else 0.0,
		"flow_speed_px_s": SPEED if _enabled and _wake and not _reduced else 0.0,
		"flow_ripple_phase": fposmod(_travel, 91.0) / 91.0 if _enabled and not _reduced else 0.0,
		"flow_ripple_ink": 0.0 if not _enabled or _reduced else (0.66 if _dense else 1.0),
		"flow_lanes": 0,
		"flow_draw_segments": 0,
		"glints": 0,
		"ripples": 0,
		"reed_tips": 0,
	}


func mask_covers(point: Vector2) -> bool:
	if not _enabled or not BOUNDS.has_point(point):
		return false
	var local := (point - BOUNDS.position) / float(STEP_PX)
	return _mask_bits[floori(local.y) * MASK_W + floori(local.x)] != 0


func _draw() -> void:
	if _enabled and _mask_texture != null:
		draw_texture_rect(_mask_texture, BOUNDS, false)

func _draw_ponds(surface: CanvasItem) -> void:
	# Formal wet-road glints stay inside the small damp mark; old preview
	# layouts still put these ripples inside the native pond.
	var on_road: bool = surface.campaign_wetland == 1
	var limit := Vector2(13.0,6.6) if on_road else Vector2(20.0,9.7)
	var active := _ponds.size() if not _dense else mini(4, _ponds.size())
	for i in range(active):
		var p := _ponds[i]
		var seed := int(absf(p.x)) * 7 + int(absf(p.y)) * 13
		var phase := fposmod((_time if not _reduced else 0.0) * 0.47 + float(seed % 79) / 79.0, 1.0)
		var radius := lerpf(3.5, 10.5 if on_road else 17.5, phase)
		var alpha := 0.48 * smoothstep(0.0, 0.17, phase) * (1.0 - smoothstep(0.63, 1.0, phase))
		if _reduced:
			alpha *= 0.52
		var segment := PackedVector2Array()
		for j in range(19):
			var angle := (0.05 + float(seed % 6) * 0.16) + float(j) * TAU / 21.0
			var offset := Vector2(cos(angle), sin(angle) * 0.43) * radius
			var at := p + Vector2(-3.5, 2.0) + offset
			var relative := (at - p) / limit
			if not Rect2(Vector2.ZERO, Vector2(BOARD)).has_point(at) or relative.length_squared() > 1.0:
				if segment.size() >= 2:
					surface.draw_polyline(segment, Color(0.78, 0.95, 0.85, alpha), 1.0, true)
				segment.clear()
			else:
				segment.append(at)
		if segment.size() >= 2:
			surface.draw_polyline(segment, Color(0.78, 0.95, 0.85, alpha), 1.0, true)


func _sync_shader() -> void:
	_shader_mat.set_shader_parameter("travel_px", 0.0 if _reduced else _travel)
	_shader_mat.set_shader_parameter("effect_strength", 0.31 if _reduced else (0.72 if _dense else 1.0))
	_shader_mat.set_shader_parameter("motion_cues", 0.0 if _reduced else (0.66 if _dense else 1.0))


static func _matches_sample(theme: Dictionary) -> bool:
	if str(theme.get("visual_id", theme.get("id", ""))) != "s74_summer":
		return false
	var ground: Dictionary = theme.get("ground", {})
	if str(ground.get("terrain", "")) != "s74_summer_terrain":
		return false
	var route: Dictionary = theme.get("road", {})
	var spans: Array = route.get("bridge_spans_visual_only", [])
	if spans.size() != 2:
		return false
	var first: Dictionary = spans[0]
	var last: Dictionary = spans[1]
	var a: Array = first.get("from_board_px", [])
	var b: Array = last.get("from_board_px", [])
	return a.size() == 2 and b.size() == 2 and absf(float(a[1]) - 144.0) < 0.1 and absf(float(b[1]) - 424.0) < 0.1


static func _extract_water_mask(image: Image) -> Image:
	var mask := Image.create_empty(MASK_W, MASK_H, false, Image.FORMAT_RGBA8)
	mask.fill(Color.TRANSPARENT)
	for y in range(MASK_H):
		var py := y * STEP_PX + 1
		var road_dist := minf(absf(float(py) - 144.0), absf(float(py) - 424.0))
		var clip := smoothstep(34.0, 47.0, road_dist) * smoothstep(2.0, 9.0, minf(float(py), 540.0 - float(py)))
		if clip <= 0.0:
			continue
		for x in range(MASK_W):
			var px := int(BOUNDS.position.x) + x * STEP_PX + 1
			var center := _water_strength(image.get_pixel(px, py))
			if center <= 0.0:
				continue
			var inside := minf(_water_strength(image.get_pixel(px - 2, py)), _water_strength(image.get_pixel(px + 2, py)))
			inside = minf(inside, _water_strength(image.get_pixel(px, maxi(0, py - 2))))
			inside = minf(inside, _water_strength(image.get_pixel(px, mini(BOARD.y - 1, py + 2))))
			# Color samples, including bank beige and transparent pixels, erode
			# the painted edge instead of relying on an estimated width.
			var coverage := center * lerpf(0.53, 1.0, inside) * clip
			mask.set_pixel(x, y, Color(1.0, 1.0, 1.0, coverage))
	return mask


static func _water_strength(c: Color) -> float:
	# Deployed sample's water has a blue/turquoise separation from red;
	# plants/grass, beige bank and transparent backdrop do not.
	var aqua := smoothstep(0.117, 0.205, minf(c.g, c.b) - c.r)
	var cool := smoothstep(-0.035, 0.019, c.b - c.g)
	return aqua * cool * smoothstep(0.89, 1.0, c.a)


static func _stamp_clear(mask: Image, center: Vector2, inner: float, outer: float) -> void:
	var p := (center - BOUNDS.position) / float(STEP_PX)
	var r := outer / float(STEP_PX)
	if p.x + r < 0.0 or p.x - r >= float(MASK_W) or p.y + r < 0.0 or p.y - r >= float(MASK_H):
		return
	var x0 := maxi(0, floori(p.x - r))
	var x1 := mini(MASK_W - 1, ceili(p.x + r))
	var y0 := maxi(0, floori(p.y - r))
	var y1 := mini(MASK_H - 1, ceili(p.y + r))
	var inner_sq := inner * inner
	var outer_sq := outer * outer
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var c := mask.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var q := BOUNDS.position + (Vector2(float(x), float(y)) + Vector2(0.5, 0.5)) * float(STEP_PX)
			var d := q.distance_squared_to(center)
			if d < outer_sq:
				c.a *= smoothstep(inner_sq, outer_sq, d)
				mask.set_pixel(x, y, c)
