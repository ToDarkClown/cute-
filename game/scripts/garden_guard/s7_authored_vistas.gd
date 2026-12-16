extends RefCounted
## Presentation-only deterministic layout planner. No game-state writes or RNG.
const ROOT := "res://data/s7_vistas/"
const DATA := ROOT + "rollout.json"
const CATALOG := ROOT + "region_groups.json"
const Clearings = preload("res://scripts/garden_guard/s7_vista_clearings.gd")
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
	if _near(r,data.get("pads",[]),31.0) or _near(r,data.get("roads",[]),33.0):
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

# The edge pass deliberately never samples the meadow between split lanes.
# Only use a whole empty clearing here, not gaps between individual pads.
# Try the middle of the fork first, then its shoulders, on the 56 px grid.
static func _infield_slot(board: Dictionary, blocked: Array[Rect2]) -> Rect2:
	var small := Rect2()
	for x in [340,284,396,228,452,172,508,116,564,620,676]:
		for y in [298,270,326,242,354,284,312,256,340]:
			var center := Vector2(x,y)
			var wide := Rect2(center - Vector2(99,66),Vector2(198,132))
			if safe_rect(wide,board,blocked):
				return wide
			if not small.has_area():
				var compact := Rect2(center - Vector2(73,52),Vector2(146,104))
				if safe_rect(compact,board,blocked):
					small = compact
	return small

static func _add_infield(groups: Array[Dictionary], rows: Array[Dictionary], picks: Dictionary,
		seed: int, board: Dictionary, blocked: Array[Rect2]) -> void:
	# Keep both the original edge clusters and the independent landform intact.
	# Never double up on fields, or add a second house to an existing farm.
	var has_yard := false
	for row in rows:
		if row.id in picks and row.kind == "yard":
			has_yard = true
	for group in groups:
		if group.ground_rect.has_area():
			blocked.append(group.ground_rect.grow(14.0))
	var slot := _infield_slot(board,blocked)
	if not slot.has_area():
		return
	var scale := .86 if slot.size.x > 146.0 else .62
	var flip := (seed / 257) % 2 == 0
	# Leave more space below the cluster for the heads of deployed guards.
	var center := slot.get_center() - Vector2(0,5)
	for i in range(rows.size()):
		var kit: Dictionary = rows[(seed / 7 + i) % rows.size()]
		if kit.id in picks or kit.kind == "field" or (has_yard and kit.kind == "yard"):
			continue
		var props := _nodes(center,kit,scale,flip,board,blocked)
		if props.is_empty():
			continue
		var hull := _footprint(props)
		if not slot.encloses(hull) or hull.size.x < 125.0 * scale:
			continue
		groups.append({"id":kit.id,"rect":hull,"ground_rect":Rect2(),"props":props,
			"scale":scale,"flip":flip,"infield":true})
		return

static func _snow_scene(level_id: String, board: Dictionary, initial: Array[Rect2]) -> Array[Dictionary]:
	var art_note := Clearings.notes(level_id)
	var groups: Array[Dictionary] = []
	var occupied := initial.duplicate()
	for block in art_note.get("groups",[]):
		var land := Rect2()
		var parts: Array[Dictionary] = []
		var hull := Rect2()
		if block.has("ground"):
			var r: Array = block.ground
			land = Rect2(r[0],r[1],r[2],r[3])
			if not safe_rect(land,board,occupied):
				return []
			occupied.append(land.grow(3.0))
			hull = land
		for part in block.get("props",[]):
			var r := Rect2(part[1],part[2],part[3],part[4])
			if not safe_rect(r,board,occupied):
				return []
			occupied.append(r.grow(2.5))
			hull = r if not hull.has_area() else hull.merge(r)
			parts.append({"alias":part[0],"rect":r})
		groups.append({"id":block.id,"rect":hull,"ground_rect":land,"props":parts,
			"scale":1.0,"flip":false,"hand_layout":true})
	return groups

# A wide space gets a point of interest and its related props at one shoulder.
# A compact space uses the same composition grammar at a smaller scale; does
# not get a center-dot filler, a second landmark, or ornaments between pads.
static func _fit_room(room: Rect2, board: Dictionary, blocked: Array[Rect2],
		rows: Array[Dictionary], used: Dictionary, seed: int, yards: bool, major_used: Dictionary,
		accent_only: bool) -> Dictionary:
	var wide := room.size.x >= 178.0 and room.size.y >= 101.0
	var steps := [1.10,1.0,.86,.72,.60] if wide and not accent_only else [.86,.74,.61,.53]
	var picks := []
	var first := -1.0 if seed % 2 == 0 else 1.0
	for frac in [Vector2(.16*first,-.08),Vector2(-.16*first,.09),Vector2(.08*first,.05),Vector2(-.065*first,-.03)]:
		picks.append(room.get_center() + room.size*frac)
	for scale: float in steps:
		var best := {}
		var best_score := -INF
		for i in rows.size():
			var kit := rows[(seed + i) % rows.size()]
			var id := str(kit.get("id",""))
			var kind := str(kit.get("kind",""))
			if id in used or (yards and kind == "yard"):
				continue
			for j in picks.size():
				var flip := (seed + i + j) % 2 != 0
				var parts := _nodes(picks[j],kit,scale,flip,board,blocked)
				if parts.is_empty():
					continue
				var hull := _footprint(parts)
				if not room.encloses(hull) or hull.get_area() >= room.get_area()*.88:
					continue
				var most := 0.0
				var area := 0.0
				var main_alias := ""
				for part in parts:
					var a: float = part.rect.get_area()
					area += a
					if a > most:
						most = a
						main_alias = str(part.alias)
				if wide and not accent_only and most < 2600.0:
					continue
				if (accent_only and most > 5200.0) or (most > 2100.0 and major_used.has(main_alias)):
					continue
				var weight := sqrt(most) + sqrt(area)*.37
				weight += (most/area)*12.0 + (picks[j] as Vector2).distance_to(room.get_center())*.15 - j*3.0
				weight += 8.0 if wide and kind in ["yard","grove","field","ruin","landmark"] else 0.0
				weight += (_seed(str(seed)+"|"+id) % 1024) * (16.0/1024.0)
				if weight > best_score:
					best_score = weight
					best = {"id":id,"rect":hull,"ground_rect":Rect2(),"props":parts,"main_alias":main_alias,
						"scale":scale,"flip":flip,"room":room,"role":"focal" if wide and not accent_only else "companion"}
		if not best.is_empty():
			return best
	return {}

static func _fit_clearings(usable: Array[Dictionary], board: Dictionary,
		blockers: Array[Rect2], seed: int, limit: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var picks := {}
	var major_used := {}
	var has_yard := bool(board.get("has_native_yard",false))
	for index in limit:
		var options := Clearings.rooms(board,blockers)
		var scores := {}
		for room in options:
			var center := room.get_center()
			var distance := 380.0
			var occupied_quadrant := 0
			for prior in result:
				var at: Vector2 = prior.rect.get_center()
				distance = minf(distance,center.distance_to(at))
				occupied_quadrant += int((center.x >= 480.0) == (at.x >= 480.0) and (center.y >= 270.0) == (at.y >= 270.0))
			var rim := minf(minf(center.x,960.0-center.x),minf(center.y,540.0-center.y))
			scores[room] = sqrt(room.get_area()) + minf(distance,330.0)*.30 + minf(95.0,rim)*.22 - occupied_quadrant*64.0
		options.sort_custom(func(a: Rect2,b: Rect2) -> bool: return scores[a] > scores[b])
		var group := {}
		for room in options:
			if index >= 2 and room.get_area() < 11500.0:
				continue
			group = _fit_room(room,board,blockers,usable,picks,seed + int(room.position.x),has_yard,major_used,index>=2)
			if not group.is_empty():
				break
		if group.is_empty():
			break
		blockers.append(group.rect.grow(15.0))
		picks[group.id] = true
		major_used[group.main_alias] = true
		for row in usable:
			if row.id == group.id and row.kind == "yard":
				has_yard = true
				break
		result.append(group)
	return result

static func plan_for(level_id: String, region_id: String, board: Dictionary, groups_cfg: Dictionary) -> Dictionary:
	var lane_count := int(board.get("lanes",1))
	var curated := bool(board.get("curated",false))
	var seed := _seed(level_id + "|" + region_id + "|" + str(board.get("variant","")))
	var blockers := _blockers(board)
	if region_id == "region-05" and not curated:
		var designed := _snow_scene(level_id,board,blockers)
		if not designed.is_empty():
			return {"mode":"grouped","groups":designed,"seed":seed,"authored_clearing":true}
	if curated:
		return _edge_plan("curated" if curated else "edge",seed,_edge_ground(seed,board,blockers,2))
	var preserve := level_id in ["G002","G003","G006","G067"]
	if bool(board.get("keep_native",false)) and preserve:
		var layers: Array[Dictionary] = []
		_add_open_landmark(layers,seed,board,blockers,lane_count)
		if layers.is_empty():
			layers = _edge_ground(seed,board,blockers,2)
		return _edge_plan("edge",seed,layers)
	var rows: Array = groups_cfg.get(region_id, [])
	var usable: Array[Dictionary] = []
	for row in rows:
		if row is Dictionary and not bool(row.get("water_only",false)) and row.get("props",[]).size() >= 3:
			if region_id == "region-02" and row.kind == "bank":
				# A spare dry pocket should not imply a new streambank.
				continue
			usable.append(row)
	if not preserve:
		var capacity := 4 if lane_count == 1 else (3 if lane_count == 2 else (2 if lane_count == 3 else 1))
		if region_id == "region-02":
			# The willow shore already carries the main detail. Add at most
			# one tucked-away group after reserving the real shore and ponds.
			capacity = 1
		var rooms := _fit_clearings(usable,board,blockers,seed,capacity)
		if not rooms.is_empty():
			var retained := "edge" if lane_count >= 4 or bool(board.get("keep_native",false)) else "grouped"
			return {"mode":retained,"groups":rooms,"seed":seed,"clearings":true}
		if lane_count >= 4 or bool(board.get("keep_native",false)):
			if region_id == "region-02":
				var layers: Array[Dictionary] = []
				_add_open_landmark(layers,seed,board,blockers,lane_count)
				if not layers.is_empty():
					return _edge_plan("edge",seed,layers)
			return _edge_plan("edge",seed,_edge_ground(seed,board,blockers,2))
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
				break
			if groups.size() >= max_groups:
				break
		if groups.size() >= max_groups:
			break
	if not groups.is_empty():
		if preserve:
			_add_open_landmark(groups,seed,board,blockers,lane_count)
			if lane_count in [2,3]:
				_add_infield(groups,usable,picks,seed,board,blockers)
		return {"mode":"grouped","groups":groups,"seed":seed}
	return _edge_plan("edge",seed,_edge_ground(seed,board,blockers,2))

