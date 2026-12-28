extends Node2D
## Holiday scenery for the official snow valley. All dimensions are board pixels;
## ownership, selection, waves, speed and save are independent of this layer.
const Squirrel = preload("res://scripts/garden_guard/s7_snow_squirrel.gd")
const RoamingFlight = preload("res://scripts/garden_guard/s7_4_roaming_flight.gd")
const Clearings = preload("res://scripts/garden_guard/s7_vista_clearings.gd")
const SAMPLE := "G250"
const PINE := "s74_g250_snowy_pine"
const FIR := "s74_g250_star_fir"
const ROCK := "s74_snow_sprite_034"
const COZY_TUB := "s74_snow_hero_cedar_warm_tub"
const SAMPLE_POSTS := [Vector2(516,514),Vector2(597,510),Vector2(735,486),Vector2(817,510)]
const BOUNDS := Rect2(2,2,956,536)
const LANDMARK_GAP := 64.0
const ROAD_GAP := 32.0
const PAD_GAP := 25.0
const LOCAL_PX := 155.0
const MAX_LEG := 310.0
const TRAVEL_BODY := Rect2(-12,-27,24,29)
const COVER_BODY := Rect2i(-11,-15,23,17)
const MAX_AT_ONCE := 2
const BIN_SIZE := 64
const BIN_WIDTH := 16
const BIN_HEIGHT := 9

var anchors: Array[Vector2] = []
var targets: Array[Sprite2D] = []
var paths: Array[PackedInt32Array] = []
var animals: Array[Squirrel] = []
var placed: Array[Sprite2D] = []
var marks: Array[Vector3] = []
var arrivals: Array[int] = []
var last_arrival := -1
var bounces := 0
var near_departures := 0
var long_departures := 0
var build_ms := 0.0
var clock_s := 0.0
var active := 0
var next_launch := 0.0
var coverage: Array[float] = []
var level_id := ""
var is_postcard := false
var last_status := ""
var _view
var _board: Dictionary = {}
var _cooldown := PackedFloat32Array()
var _palette_rng := RandomNumberGenerator.new()
var _next_actor := 0
var _escort := false
var _candidates: Array[Vector2] = []
var _pixels: Dictionary = {}
var _obstacles: Array[PackedVector3Array] = []
var _existing_landforms: Array[Rect2] = []
var _scene_anchors: Array[Vector2] = []

func install(view, id: String) -> void:
	var begin := Time.get_ticks_usec()
	_view = view
	level_id = id
	var level := int(id.substr(1))
	_palette_rng.seed = 18309 * level + 775
	_board = view._vista_board(false)
	for land: Sprite2D in view.vista_ground_nodes:
		_existing_landforms.append(_rect(land))
	_escort = str(view.app.model.state.battle.get("goal",{}).get("kind","")) == "escort"
	if _escort:
		var model = view.app.model
		var lane: int = model.escort_lane()
		for d in range(0,ceili(model.path_length(lane))+1,18):
			var cart: Vector2 = model.enemy_position({"lane":lane,"distance":float(d)})
			# Leave headroom for the cart's moving HP pill as well as its wheels.
			_board.protected.append(Rect2(cart-Vector2(47,70),Vector2(94,98)))
	var margins := {"pads":PAD_GAP,"facilities":34.0,"wetlands":28.0,"entries":47.0,"goals":61.0,
		"roads":36.0 if _escort else ROAD_GAP}
	_obstacles.resize(BIN_WIDTH*BIN_HEIGHT)
	for key in margins:
		var gap := float(margins[key])
		for p: Vector2 in _board[key]:
			var bin := _bin(p)
			_obstacles[bin.y*BIN_WIDTH + bin.x].append(Vector3(p.x,p.y,gap))
	# The curated postcard keeps its original terrain and hand-placed lower grove.
	var sample_rock := _find_alias(ROCK) if id == SAMPLE else null
	is_postcard = sample_rock != null and view.route_surface.theme.get("visual_id","") == "s74_snow"
	name = "SnowValleyHoliday"
	view.scenery_under_layer.add_child(self)
	view.scenery_under_layer.move_child(self,view.vista_ground_nodes.size())
	if is_postcard:
		_postcard(sample_rock)
	else:
		_separate_landmarks()
		if _view.vista_plan.get("authored_clearing",false):
			_install_room_trees()
		else:
			_add_shelters_before_decor()
	_collect_rock_perches()
	_link_paths()
	if _valid_starts().is_empty():
		# Crowded layouts prefer a compact ground-level pair to a forced grand tree.
		_rescue_pair()
		_link_paths()
	var safe := _valid_starts()
	var texture: Texture2D = view.app.art.texture("s74_g250_red_squirrel")
	if texture == null or safe.is_empty():
		last_status = "no runnable shelters"
		return
	var total := 3
	if not _escort and level != 250:
		total += int(safe.size() >= 6)
		total += int(safe.size() >= 9 and _board.lanes <= 2)
	_cooldown.resize(anchors.size())
	arrivals.resize(anchors.size())
	var taken: Array[int] = []
	for i in total:
		var home := _start_spot(safe,taken,i)
		taken.append(home)
		var animal := Squirrel.new()
		add_child(animal)
		animal.setup(texture,i,2506164 if is_postcard and i == 0 else 281039 * level + 831 * i,home)
		animals.append(animal)
	last_status = "ok"
	build_ms = (Time.get_ticks_usec()-begin)*0.001
	_pixels.clear()
	queue_redraw()

func _find_alias(alias: String) -> Sprite2D:
	for node in _view.decor_nodes:
		if node is Sprite2D and node.get_meta("alias","") == alias:
			return node
	return null

func _discard(node: Sprite2D) -> void:
	if not is_instance_valid(node):
		return
	_view.decor_nodes.erase(node)
	_view.canopy_nodes.erase(node)
	node.get_parent().remove_child(node)
	node.queue_free()

func _postcard(rock: Sprite2D) -> void:
	# The right middle snow house is baked together with two vats; remove that
	# whole plate and put only minor fixtures by the retained left bath pavilion.
	_discard(_find_alias("s74_snow_sprite_013"))
	_discard(_find_alias("s74_snow_sprite_005"))
	_register(rock,SAMPLE_POSTS[0])
	var i := 0
	for row in [[PINE,597,526,53], [FIR,735,512,78], [PINE,817,526,49]]:
		i += 1
		var n := _make_tree(str(row[0]),Vector2(row[1],row[2]),float(row[3]))
		var r := _register(n,SAMPLE_POSTS[i])
		if not r:
			_add_perch(n)
	# Three more festive trees echo the hero tree without repeating its scale.
	for row in [[FIR,232,91,52],[PINE,281,95,37],[FIR,83,365,49],[PINE,119,367,35],
			[FIR,630,101,60],[PINE,245,525,46],[PINE,321,527,39]]:
		var foot := Vector2(row[1],row[2])
		var h := float(row[3])
		if _clear_of_play(_tree_rect(str(row[0]),foot,h)):
			_add_perch(_make_tree(str(row[0]),foot,h))
	# A tiny soaking tub and a low stack of stones keep the pond edge intact.
	for row in [[COZY_TUB,Rect2(550,288,41,47)],[ROCK,Rect2(485,274,55,52)]]:
		if _clear_of_play(row[1]):
			_make_prop(row[0],row[1])

func _separate_landmarks() -> void:
	var kept: Array[Rect2] = []
	for node in _view.decor_nodes.duplicate():
		if not (node is Sprite2D):
			continue
		var alias := str(node.get_meta("alias",""))
		if alias not in ["s74_snow_hero_snow_spa_lodge",COZY_TUB] or node.has_meta("vista_group"):
			continue
		var rect: Rect2 = node.transform * node.get_rect()
		for big in kept:
			if rect.grow(LANDMARK_GAP * .5).intersects(big.grow(LANDMARK_GAP * .5)):
				_discard(node)
				break
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			kept.append(rect)

func _prepare_candidates() -> void:
	if not _candidates.is_empty():
		return
	for y in [73,105,137,169,200,232,267,300,335,369,405,443,472,500,529,49]:
		for x in range(42,944,37):
			var point := Vector2(x+_palette_rng.randf_range(-7.0,7.0), y+_palette_rng.randf_range(-5.0,3.0))
			_candidates.append(point)
	_candidates.sort_custom(func(a: Vector2,b: Vector2) -> bool: return _rim(a) < _rim(b))

func _rim(p: Vector2) -> float:
	return minf(minf(p.x,960.0-p.x),minf(p.y,540.0-p.y)) + 0.067 * absf(p.y-305.0)

func _install_room_trees() -> void:
	var planted_firs := 0
	var planted_pines := 0
	for item in Clearings.notes(level_id).get("trees",[]):
		var alias := FIR if item[0] == "fir" else PINE
		var foot := Vector2(item[1],item[2])
		var h := float(item[3])
		var rect := _tree_rect(alias,foot,h)
		if not _clear_of_play(rect) or _prop_conflicts(rect,false) < 0:
			continue
		_add_perch(_make_tree(alias,foot,h))
		planted_firs += int(alias == FIR)
		planted_pines += int(alias == PINE)
	if planted_firs < 2 or planted_pines < 1:
		_prepare_candidates()
		for i in range(planted_firs,2):
			_place_accent(FIR,54.0,89.0,true)
		if planted_pines < 1:
			_place_accent(PINE,46.0,47.0,false)

func _add_shelters_before_decor() -> void:
	for item in _view.decor_nodes:
		if not item is Sprite2D:
			continue
		var alias := str(item.get_meta("alias",""))
		if alias.contains("lodge") or alias.contains("berry_tree") or alias in [COZY_TUB,"s74_snow_hero_snow_rock"]:
			_scene_anchors.append(_rect(item).get_center())
	for land in _existing_landforms:
		_scene_anchors.append(land.get_center())
	_prepare_candidates()
	var lanes: int = _board.lanes
	var fir_count := 3 if lanes <= 3 else 2
	for i in fir_count:
		var height: float = [74.0,53.0,64.0][i]
		_place_accent(FIR,height,95.0,true)
	for i in (4 if lanes <= 2 else 3):
		var height: float = [54.0,45.0,62.0,39.0][i]
		_place_accent(PINE,height,46.0,false)
	# A handful of authored rock props make good resting places too.

func _place_accent(alias: String, height: float, separation: float, anchor_tree: bool) -> bool:
	for scale_factor: float in [1.0,0.84,0.69]:
		var h := maxf(34.0,height*scale_factor)
		var good := Vector2.ZERO
		var best := INF
		for foot in _candidates:
			var rect := _tree_rect(alias,foot,h)
			if not _clear_of_play(rect):
				continue
			var conflict := _prop_conflicts(rect,true)
			if conflict < 0:
				continue
			var closest := INF
			for tree in placed:
				if tree.get_meta("snow_holiday_tree","") == alias:
					closest = minf(closest,foot.distance_to(_rect(tree).get_center()))
			if closest < separation:
				continue
			# Trees hug a chosen room or existing scene, not the map frame.
			# A sparse spot at the same height as another tree is less valuable.
			var score := absf(_rim(foot)-92.0)*.66 + conflict * 18.0
			var scene_dist := INF
			for p in _scene_anchors:
				scene_dist = minf(scene_dist,foot.distance_to(p))
			if scene_dist < INF:
				score += absf(scene_dist-98.0)*.19
			var same_band := 0
			for tree in placed:
				var old_foot := Vector2(_rect(tree).get_center().x,_rect(tree).end.y)
				if absf(old_foot.x-foot.x) < 122.0:
					score += maxf(0.0,27.0-absf(old_foot.y-foot.y))*.85
				if foot.y >= 465.0 and old_foot.y >= 465.0:
					same_band += 1
				elif foot.y <= 91.0 and old_foot.y <= 91.0:
					same_band += 1
			score += maxi(0,same_band-1)*25.0
			if anchor_tree:
				# Spread the festive accents instead of forming a rigid row.
				score -= minf(closest,225.0)*0.16
			elif not anchors.is_empty():
				var near := INF
				for p in anchors:
					near = minf(near,foot.distance_to(p))
				score += absf(near-84.0) * 0.48
			if score < best:
				best = score
				good = foot
		if best < INF:
			var rect := _tree_rect(alias,good,h)
			_remove_minor_conflicts(rect)
			_add_perch(_make_tree(alias,good,h))
			return true
	return false

func _clear_of_play(rect: Rect2) -> bool:
	if not BOUNDS.encloses(rect):
		return false
	for protected: Rect2 in _board.protected:
		if protected.intersects(rect):
			return false
	var low := _bin(rect.position-Vector2.ONE*61.0)
	var high := _bin(rect.end+Vector2.ONE*61.0)
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			for row in _obstacles[y*BIN_WIDTH+x]:
				var point := Vector2(row.x,row.y)
				if point.distance_squared_to(point.clamp(rect.position,rect.end)) < row.z*row.z:
					return false
	return true

static func _bin(p: Vector2) -> Vector2i:
	return Vector2i(int(p.x/BIN_SIZE),int(p.y/BIN_SIZE)).clamp(Vector2i.ZERO,Vector2i(BIN_WIDTH-1,BIN_HEIGHT-1))

func _minor(node: Sprite2D) -> bool:
	if node.has_meta("vista_group") or node.has_meta("snow_holiday_tree") or node in placed:
		return false
	var role := str(node.get_meta("s74_region_role",""))
	var alias := str(node.get_meta("alias",""))
	return role in ["trees","accents"] and alias != ROCK and alias != "s74_snow_hero_snow_rock"

func _prop_conflicts(rect: Rect2, replace_minor: bool) -> int:
	if not clear_of_landforms(rect):
		return -1
	var clashes := 0
	for node in _view.decor_nodes:
		if not node is Sprite2D:
			continue
		var size: Rect2 = _rect(node)
		if not rect.grow(5.0 if size.size.x < 80.0 else 9.0).intersects(size):
			continue
		if replace_minor and _minor(node):
			clashes += 1
		else:
			return -1
	return clashes

func clear_of_landforms(rect: Rect2) -> bool:
	for land in _existing_landforms:
		if rect.grow(3.0).intersects(land):
			return false
	return true

func _remove_minor_conflicts(rect: Rect2) -> void:
	for node in _view.decor_nodes.duplicate():
		if node is Sprite2D and _minor(node) and rect.grow(5.0 if _rect(node).size.x < 80.0 else 9.0).intersects(_rect(node)):
			_discard(node)

func _tree_rect(alias: String, foot: Vector2, height: float) -> Rect2:
	var size := Vector2(height * (0.776 if alias == FIR else 0.947),height)
	return Rect2(foot-size*Vector2(0.5,0.974),size)

func _rect(n: Sprite2D) -> Rect2:
	return n.transform * n.get_rect()

func _make_tree(alias: String, foot: Vector2, height: float) -> Sprite2D:
	var rect := _tree_rect(alias,foot,height)
	var node := _make_prop(alias,rect)
	if node != null:
		node.set_meta("snow_holiday_tree",alias)
		marks.append(Vector3(foot.x,foot.y,rect.size.x*0.42))
	return node

func _make_prop(alias: String, rect: Rect2) -> Sprite2D:
	if not clear_of_landforms(rect):
		return null
	var node: Sprite2D = _view._vista_sprite(alias,rect,false)
	if node != null:
		node.set_meta("s74_region_prop",true)
		node.set_meta("snow_holiday_prop",true)
		_view.decor_nodes.append(node)
		placed.append(node)
	return node

func covered_pixels(node: Sprite2D, foot: Vector2) -> float:
	var pixels := 0
	var tex := node.texture
	if tex == null:
		return 0.0
	var key := tex.get_rid()
	if not _pixels.has(key):
		var im := tex.get_image()
		if im != null and im.is_compressed() and im.decompress() != OK:
			im = null
		_pixels[key] = im
	var image: Image = _pixels[key]
	var rect := node.get_rect()
	var local := node.transform.affine_inverse()
	for y in range(COVER_BODY.position.y,COVER_BODY.end.y):
		for x in range(COVER_BODY.position.x,COVER_BODY.end.x):
			var p := local * (foot+Vector2(x,y))
			if not rect.has_point(p):
				continue
			if image == null:
				if node.is_pixel_opaque(p):
					pixels += 1
				continue
			var uv := (p-rect.position)/rect.size
			if node.flip_h:
				uv.x = 1.0-uv.x
			if node.flip_v:
				uv.y = 1.0-uv.y
			var pixel := Vector2i(uv*Vector2(image.get_size())).clamp(Vector2i.ZERO,image.get_size()-Vector2i.ONE)
			if image.get_pixelv(pixel).a >= 0.65:
				pixels += 1
	return float(pixels) / COVER_BODY.get_area()

func _register(n: Sprite2D, pt: Vector2) -> bool:
	if n == null or targets.has(n) or not _clear_of_play(Rect2(TRAVEL_BODY.position+pt,TRAVEL_BODY.size)):
		return false
	var cover := covered_pixels(n,pt)
	if cover < 0.985:
		return false
	anchors.append(pt)
	targets.append(n)
	coverage.append(cover)
	return true

func _add_perch(n: Sprite2D) -> void:
	if n == null or targets.has(n):
		return
	var rect := _rect(n)
	for y in [0.67,0.58,0.74,0.5,0.81]:
		for x in [0.5,0.37,0.63]:
			if _register(n,rect.position+rect.size*Vector2(x,y)):
				return

func _collect_rock_perches() -> void:
	for n in _view.decor_nodes:
		if n is Sprite2D and str(n.get_meta("alias","")) in [ROCK,"s74_snow_hero_snow_rock"]:
			_add_perch(n)

func route_clear(a: Vector2,b: Vector2) -> bool:
	var dist := a.distance_to(b)
	if dist < 44.0 or dist > MAX_LEG:
		return false
	var samples := ceili(dist/8.0)
	for i in range(samples+1):
		var point := Squirrel.ground_point(a,b,float(i)/samples)
		if not _clear_of_play(Rect2(TRAVEL_BODY.position+point,TRAVEL_BODY.size)):
			return false
	return true

func _link_paths() -> void:
	paths.clear()
	for a in anchors.size():
		var neighbors := PackedInt32Array()
		for b in anchors.size():
			if a != b and route_clear(anchors[a],anchors[b]):
				neighbors.append(b)
		paths.append(neighbors)

func _valid_starts() -> PackedInt32Array:
	var safe := PackedInt32Array()
	for i in paths.size():
		if not paths[i].is_empty():
			safe.append(i)
	return safe

func _rescue_pair() -> void:
	_prepare_candidates()
	# Fine offsets find skinny pockets left of junctions or along a lower bank.
	for foot in _candidates:
		var point := foot-Vector2(0,8)
		if not _clear_of_play(Rect2(TRAVEL_BODY.position+point,TRAVEL_BODY.size)):
			continue
		var rect := _tree_rect(PINE,foot,34.0)
		if not _clear_of_play(rect) or _prop_conflicts(rect,true) < 0:
			continue
		for offset in [Vector2(62,0),Vector2(-62,0),Vector2(0,59),Vector2(0,-59),Vector2(50,37),Vector2(-50,37)]:
			var other: Vector2 = foot+offset
			var other_rect := _tree_rect(PINE,other,37.0)
			if not _clear_of_play(other_rect) or _prop_conflicts(other_rect,true) < 0 or not route_clear(point,other-Vector2(0,9)):
				continue
			_remove_minor_conflicts(rect)
			_remove_minor_conflicts(other_rect)
			_add_perch(_make_tree(PINE,foot,34.0))
			_add_perch(_make_tree(PINE,other,37.0))
			return

func _start_spot(safe: PackedInt32Array,taken: Array[int],index: int) -> int:
	if is_postcard and index == 0 and 1 in safe and anchors[1].is_equal_approx(SAMPLE_POSTS[1]):
		return 1
	var best := safe[0]
	var score := -INF
	for choice in safe:
		var separation := 0.0 if taken.is_empty() else INF
		for p in taken:
			separation = minf(separation,anchors[p].distance_to(anchors[choice]))
		var value := separation + paths[choice].size()*9.0 - _rim(anchors[choice])*0.14
		if value > score:
			score = value
			best = choice
	return best

func _span(a: int,b: int) -> Rect2:
	return Rect2(anchors[a],Vector2.ZERO).expand(anchors[b]).grow(37.0)

func _choose(animal: Squirrel, free: PackedInt32Array) -> int:
	var nearest := INF
	var farthest := 0.0
	for idx in free:
		var d := anchors[animal.here].distance_to(anchors[idx])
		nearest = minf(nearest,d)
		farthest = maxf(farthest,d)
	var cutoff := LOCAL_PX
	if nearest >= cutoff or farthest <= cutoff:
		cutoff = nearest+(farthest-nearest)*0.56
	var local: Array[int] = []
	var long: Array[int] = []
	for point in free:
		if anchors[animal.here].distance_to(anchors[point]) <= cutoff+0.01:
			local.append(point)
		else:
			long.append(point)
	animal.long_trip = not animal.last_trip_was_long and not long.is_empty() and animal.rng.randf() >= RoamingFlight.LOCAL_TRIP_PROBABILITY
	var pool := long if animal.long_trip else local
	if pool.size() > 1:
		pool.erase(animal.previous)
	var total := 0.0
	var weights: Array[float] = []
	for idx in pool:
		var weight := 1.0 if animal.long_trip else 1.0/(1.0+(anchors[animal.here].distance_to(anchors[idx])-nearest)*0.009)
		weights.append(weight)
		total += weight
	var ticket := animal.rng.randf()*total
	for i in pool.size():
		ticket -= weights[i]
		if ticket <= 0.0:
			return pool[i]
	return pool.back()

func advance(dt: float,awake: bool,reduced: bool,dense: bool) -> void:
	active = 0
	if reduced:
		for animal in animals:
			animal.cancel()
		return
	if not awake or animals.is_empty():
		return
	var tick := clampf(dt,0.0,0.08)
	clock_s += tick
	for animal in animals:
		var arrived := animal.advance(tick)
		if arrived >= 0:
			last_arrival = arrived
			arrivals[arrived] += 1
			_cooldown[arrived] = clock_s + 1.25
			if _view.scenery_feedback.start_sprite(targets[arrived],false):
				bounces += 1
		if animal.destination >= 0:
			active += 1
	if dense or active >= (1 if _escort or _board.lanes >= 3 else MAX_AT_ONCE) or clock_s < next_launch:
		return
	for shift in animals.size():
		var i := (_next_actor+shift) % animals.size()
		var animal := animals[i]
		if animal.destination >= 0 or animal.rest > 0.0:
			continue
		var free := PackedInt32Array()
		for idx in paths[animal.here]:
			if clock_s < _cooldown[idx]:
				continue
			var span := _span(animal.here,idx)
			var duration := Squirrel.hops_for(anchors[animal.here].distance_to(anchors[idx])) * Squirrel.HOP_SECONDS
			var busy := false
			for other in animals:
				if other.destination >= 0 and (span.intersects(_span(other.here,other.destination)) or
						absf(duration - (other.duration - other.elapsed)) < 0.28):
					busy = true
					break
			if not busy:
				free.append(idx)
		if free.is_empty():
			continue
		_depart(i, free)
		return

func disturb(sprite: Sprite2D) -> void:
	var source := targets.find(sprite)
	if source < 0 or paths[source].is_empty():
		return
	# A click skips the idle timer, but still uses the validated shelter links.
	for i in animals.size():
		var animal := animals[i]
		if animal.destination < 0 and animal.here == source:
			_depart(i, paths[source])

func _depart(i: int, options: PackedInt32Array) -> void:
	var animal := animals[i]
	var dest := _choose(animal,options)
	animal.launch(dest,anchors[animal.here],anchors[dest])
	near_departures += int(not animal.long_trip)
	long_departures += int(animal.long_trip)
	next_launch = clock_s + 1.34
	active += 1
	_next_actor = (i+1) % animals.size()

func _draw() -> void:
	for m in marks:
		draw_set_transform(Vector2(m.x,m.y),0,Vector2(1.0,0.29))
		for i in range(4):
			draw_circle(Vector2(1.5,1),m.z*(1.0-i*0.17),Color(0.29,0.30,0.50,0.048),true,-1.0,true)
	draw_set_transform(Vector2.ZERO)
