extends RefCounted
## Presentation-only deterministic layout planner. No game-state writes or RNG.
const ROOT := "res://data/s7_vistas/"
const DATA := ROOT + "rollout.json"
const CATALOG := ROOT + "region_groups.json"
const BOUNDS := Rect2(3, 3, 954, 534)
const GROUP_FIT := [1.0, .83, .68, .55]
const EDGE_WIDTHS := [148.0, 116.0, 92.0]
const LAND_ALIASES := {
	"region-01":"s74_spring_vista_landform", "region-02":"s74_summer_vista_landform",
	"region-03":"s74_autumn_vista_landform", "region-04":"s74_forest_vista_landform",
	"region-05":"s74_snow_vista_landform", "region-06":"s74_ancient_vista_landform",
}
static var _cache: Dictionary = {}

static func _config(path: String) -> Dictionary:
	if not _cache.has(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_cache[path] = parsed if parsed is Dictionary else {}
	return _cache[path]

static func catalog() -> Dictionary:
	return _config(CATALOG)

static func active(region_id: String) -> bool:
	return region_id in _config(DATA).get("regions", [])

static func sample(level_id: String) -> Dictionary:
	if level_id not in _config(DATA).get("samples", []) or level_id not in ["G112", "G252"]:
		return {}
	var row := _config(ROOT + level_id.to_lower() + ".json")
	return row if str(row.get("level", "")) == level_id and row.get("sprites", []) is Array else {}

static func land_alias(region_id: String) -> String:
	return str(LAND_ALIASES.get(region_id, ""))

static func _seed(text: String) -> int:
	var n: int = 19
	for i in range(text.length()):
		n = (n * 131 + text.unicode_at(i)) % 2147483647
	return n

static func _near(rect: Rect2, points: Variant, min_dist: float) -> bool:
	var lo := rect.position
	var hi := rect.end
	var check := rect.grow(min_dist)
	var dist := min_dist * min_dist
	for raw in points:
		var p: Vector2 = raw if raw is Vector2 else Vector2(float(raw[0]), float(raw[1]))
		if check.has_point(p) and p.distance_squared_to(Vector2(clampf(p.x, lo.x, hi.x), clampf(p.y, lo.y, hi.y))) < dist:
			return true
	return false

static func safe_rect(r: Rect2, data: Dictionary, blocked: Array[Rect2]) -> bool:
	if not r.has_area() or not BOUNDS.encloses(r):
		return false
	for rr in blocked:
		if rr.intersects(r):
			return false
	if _near(r,data.get("roads",[]),33.0) or _near(r,data.get("pads",[]),31.0):
		return false
	if _near(r,data.get("entries",[]),52.0) or _near(r,data.get("goals",[]),66.0):
		return false
	return not _near(r,data.get("facilities",[]),36.0) and not _near(r,data.get("wetlands",[]),34.0)

static func _nodes(p: Vector2, row: Dictionary, scale: float, flip: bool, board: Dictionary,
		blocked: Array[Rect2]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for part in row.get("props", []):
		if not part is Dictionary:
			return []
		var alias := str(part.get("alias", ""))
		var dim := Vector2(float(part.get("w",0)),float(part.get("h",0))) * scale
		var offset := Vector2(float(part.get("x",0)) * (-1.0 if flip else 1.0), float(part.get("y",0))) * scale
		var r := Rect2(p + offset - dim * .5, dim)
		if alias.is_empty() or not safe_rect(r, board, blocked):
			return []
		# Authored objects within the same kit must not overlap either.
		for prior in result:
			if r.grow(-.05).intersects(prior.rect):
				return []
		result.append({"alias":alias,"rect":r})
	return result

static func _footprint(props: Array[Dictionary]) -> Rect2:
	var hull: Rect2 = props[0].rect
	for i in range(1,props.size()):
		hull = hull.merge(props[i].rect)
	return hull

static func _blockers(board: Dictionary) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for key in ["occupied", "protected"]:
		for item in board.get(key,[]):
			if item is Rect2:
				result.append(item)
	return result

static func _pockets(seed: int) -> Array[Vector2]:
	# Role order alternates upper/lower and left/right to spread visual weight.
	var rows := [65.0, 473.0, 102.0, 437.0, 148.0, 392.0]
	var cols := [134.0, 495.0, 709.0, 257.0, 590.0, 380.0, 817.0]
	var result: Array[Vector2] = []
	for j in range(cols.size()):
		for y in range(rows.size()):
			var x: int = (j + seed % cols.size() + y * 2) % cols.size()
			result.append(Vector2(cols[x], rows[y]))
	return result

static func _edge_ground(seed: int, board: Dictionary, blocked: Array[Rect2], max_count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	# A terrain motif is an entire painted object, never a squashed trim strip.
	for width in EDGE_WIDTHS:
		var dim := Vector2(float(width),float(width)*250.0/480.0)
		for i in range(52):
			var k := (i + seed % 52) % 52
			var center: Vector2
			if k < 32:
				center = Vector2(53 + (k % 16)*56, 8.0+dim.y*.5 if k < 16 else 532.0-dim.y*.5)
			else:
				var side := k - 32
				center = Vector2(9.0+dim.x*.5 if side < 10 else 951.0-dim.x*.5,54.0+(side%10)*48.0)
			var r := Rect2(center - dim*.5,dim)
			if not safe_rect(r,board,blocked):
				continue
			result.append({"id":"edge_%02d" % k,"ground_rect":r,"rect":r,"props":[],"scale":1.0,
				"flip":k%2==1,"ground_only":true})
			blocked.append(r.grow(16.0))
			if result.size() >= max_count:
				return result
		if not result.is_empty():
			return result
	return result


static func _edge_plan(mode: String, seed: int, groups: Array[Dictionary]) -> Dictionary:
	return {"mode":mode if not groups.is_empty() else "native_fallback","groups":groups,"seed":seed}

static func _add_open_landmark(groups: Array[Dictionary], seed: int, data: Dictionary,
		blocked: Array[Rect2], lanes: int) -> void:
	# Props alone can still look like stickers, so reserve a separate larger
	# landform only when the landscape has a genuinely clear pocket.
	var widths := [300.0,260.0,218.0,178.0] if lanes == 1 else [272.0,232.0,194.0,155.0] if lanes == 2 else [197.0,170.0,146.0]
	for w in widths:
		var size := Vector2(float(w),float(w)*250.0/480.0)
		for i in range(30):
			var k := (i + seed%30)%30
			var col: int = k%6
			var row: int = k/6
			var center := Vector2(117+col*136,[467,87,377,158,270][row])
			var box := Rect2(center-size*.5,size)
			if not safe_rect(box,data,blocked):
				continue
			groups.append({"id":"open_landform","rect":box,"ground_rect":box,"props":[],
				"scale":1.0,"flip":seed%2!=0,"ground_only":true})
			return

static func plan_for(level_id: String, region_id: String, board: Dictionary, groups_cfg: Dictionary) -> Dictionary:
	var lane_count := int(board.get("lanes",1))
	var curated := bool(board.get("curated",false))
	var seed := _seed(level_id + "|" + region_id + "|" + str(board.get("variant","")))
	var blockers := _blockers(board)
	if curated or lane_count >= 4:
		return _edge_plan("curated" if curated else "edge",seed,_edge_ground(seed,board,blockers,2))
	if bool(board.get("keep_native",false)):
		var layers: Array[Dictionary] = []
		_add_open_landmark(layers,seed,board,blockers,lane_count)
		if layers.is_empty():
			layers = _edge_ground(seed,board,blockers,2)
		return _edge_plan("edge",seed,layers)
	var rows: Array = groups_cfg.get(region_id, [])
	var usable: Array[Dictionary] = []
	for row in rows:
		if row is Dictionary and not bool(row.get("water_only",false)) and row.get("props",[]).size() >= 3:
			usable.append(row)
	var max_groups := 2 if lane_count >= 2 else 3
	var scale_steps: Array = [.82,.68,.55] if lane_count == 3 else GROUP_FIT
	var groups: Array[Dictionary] = []
	var centers: Array[Vector2] = []
	var picks: Dictionary = {}
	var pockets := _pockets(seed)
	for scale in scale_steps:
		if usable.is_empty():
			break
		for pocket in pockets:
			var is_near := false
			for point in centers:
				if point.distance_squared_to(pocket) < 188.0*188.0:
					is_near = true
					break
			if is_near:
				continue
			for j in range(usable.size()):
				var variant: Dictionary = usable[(seed % usable.size() + j + groups.size()) % usable.size()]
				var gid := str(variant.get("id",""))
				if gid in picks:
					continue
				var flip := (seed + j + int(pocket.x)) % 2 != 0
				var props := _nodes(pocket, variant, float(scale), flip, board, blockers)
				if props.is_empty():
					continue
				var hull := _footprint(props)
				# These are separate built objects. The regional plate often
				# contains crops, rocks or trees of its own; never use it as backing.
				groups.append({"id":gid,"rect":hull,"ground_rect":Rect2(),"props":props,"scale":scale,"flip":flip})
				picks[gid] = true
				centers.append(pocket)
				blockers.append(hull.grow(14.0))
				if groups.size() >= max_groups:
					_add_open_landmark(groups,seed,board,blockers,lane_count)
					return {"mode":"grouped","groups":groups,"seed":seed}
				break
	if not groups.is_empty():
		_add_open_landmark(groups,seed,board,blockers,lane_count)
		return {"mode":"grouped","groups":groups,"seed":seed}
	return _edge_plan("edge",seed,_edge_ground(seed,board,blockers,2))

