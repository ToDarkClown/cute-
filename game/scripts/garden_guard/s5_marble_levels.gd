extends RefCounted

const Limits := preload("res://scripts/garden_guard/s5_arcade_limits.gd")
const Levels := preload("res://scripts/garden_guard/s5_procedural_levels.gd")
const Track := preload("res://scripts/garden_guard/s5_marble_track.gd")
const GEN_VERSION := 2
const BEAD_RADIUS := 14.0
const PITCH := 30.0
const SAFE := Rect2(30, 74, 420, 246)
const LAUNCHER := Vector2(240, 197)
const MIN_LENGTH := 660.0
const MAX_LENGTH := 2100.0
const MIN_RADIUS := 24.0
const MIN_CLEARANCE := 44.0
const MIN_SIGHT := 0.23
const MIN_PLAY_TIME := 10.0
# Each circuit has its own landmark, pressure or type of shot to learn.
const HANDMADE := [
	{"template":"orchard","name":"绕篱初试","hint":"沿着外圈找两颗同色珠","w":2,"b":18,"c":4,"s":12,"pair":90,"tools":[],"meadow":"spring","challenge":"plain",
		"track":[95,256,77,237,66,215,63,193,69,171,82,150,103,132,131,116,163,104,199,97,237,94,275,96,311,103,345,114,373,129,395,147,410,168,417,189,415,212,406,233,388,253,364,270,334,284,300,294,263,299,225,300]},
	{"template":"bells","name":"风铃双湾","hint":"双珠成对，击爆栗纹珠清扫弯道","w":2,"b":16,"c":4,"s":13,"pair":95,"tools":[1],"meadow":"spring","challenge":"pairs",
		"track":[84,303,59,279,48,239,49,183,55,133,82,103,128,87,185,86,218,96,251,111,287,112,329,98,372,90,405,102,426,129,434,172,420,199,391,215,360,230,337,253,312,283,277,299,232,302]},
	{"template":"shell","name":"蜗牛信道","hint":"外圈开出缺口，穿隙狙击内圈与冰封珠","w":2,"b":22,"c":4,"s":14,"pair":78,"tools":[2],"meadow":"moss","challenge":"screen",
		"track":[128,291,99,273,78,252,65,228,61,204,65,180,78,158,98,138,124,121,155,109,189,101,224,97,258,99,291,105,320,116,344,130,362,146,374,165,378,185,377,204,368,223,354,240,335,254,312,265,287,272,261,276,235,276,210,271,188,264,170,254,156,241,146,227,142,212,146,191,158,176]},
	{"template":"brook","name":"溪流摆渡","hint":"急流来袭时消除回溯珠拉回队伍","w":2,"b":17,"c":4,"s":14,"pair":78,"tools":[3],"meadow":"spring","challenge":"tide",
		"track":[43,95,76,107,89,134,86,171,67,198,51,226,45,257,60,284,84,298,114,298,144,281,175,262,201,260,231,271,258,294,292,299,322,287,339,267,349,237,371,220,401,217,427,227,438,249,437,278]},
	{"template":"frost","name":"霜叶岔口","hint":"冰纹珠能让整条珠链停下来","w":2,"b":19,"c":5,"s":15,"pair":77,"tools":[2],"meadow":"moss","challenge":"frost",
		"track":[41,282,73,286,105,269,118,239,115,202,104,165,111,131,135,110,172,98,226,89,284,84,344,91,396,117,420,152,426,187,412,217,383,235,349,251,313,278,274,302,220,306]},
	{"template":"orchard_bomb","name":"爆栗果园","hint":"优先瞄准栗纹珠旁的同色对","w":2,"b":21,"c":5,"s":15,"pair":72,"tools":[1],"meadow":"spring","challenge":"bomb",
		"track":[340,303,280,306,221,300,169,295,122,302,82,303,54,280,43,245,46,208,69,182,102,167,133,146,154,120,183,99,222,91,272,96,319,113,355,122,394,121,424,141,436,172,431,204,407,225]},
	{"template":"relay","name":"驿站接力","hint":"三段短链，别把换色的机会留到下一波","w":3,"b":15,"c":5,"s":16,"pair":81,"tools":[],"meadow":"moss","challenge":"relay",
		"track":[46,293,52,259,74,230,107,221,136,226,168,243,189,269,214,283,249,289,283,279,316,268,347,244,376,230,406,218,424,193,429,168,419,138,391,113,360,104,337,110,324,124,320,143,325,163,335,181]},
	{"template":"rewind","name":"风筝折返","hint":"消掉回溯珠，把快进洞的队伍拉回来","w":2,"b":23,"c":5,"s":16,"pair":72,"tools":[3],"meadow":"dusk","challenge":"retro",
		"track":[416,288,372,293,322,291,268,290,216,295,165,306,110,306,69,295,47,266,47,233,67,210,97,196,121,177,132,147,152,117,184,103,234,102,284,104,336,113,366,132,378,163]},
	{"template":"petals","name":"六瓣花圃","hint":"颜色更多，右键换珠再决定打哪边","w":2,"b":23,"c":6,"s":17,"pair":58,"tools":[2],"meadow":"spring","challenge":"palette",
		"track":[44,177,51,136,77,105,118,92,163,96,202,114,239,121,277,111,322,91,369,89,411,106,432,138,432,177,416,204,387,226,361,248,344,274,314,293,278,291,246,277,213,270,179,280,148,298,112,304,79,290]},
	{"template":"festival","name":"灯会盘龙","hint":"内外圈轮换；把爆裂、冰封、回溯接起来","w":3,"b":22,"c":6,"s":18,"pair":65,"tools":[1,2,3],"meadow":"dusk","challenge":"mix",
		"track":[92,121,124,103,161,89,200,80,240,78,279,82,314,91,345,105,371,124,389,146,399,170,402,192,397,214,385,235,366,253,343,268,315,280,284,287,253,290,222,288,194,282,168,272,147,259,132,244,122,226,118,208,120,191,127,175,140,161,157,149,177,140,198,133,221,130,244,130]}
]
static var _cache: Dictionary = {}

static func points(flat: Array) -> Array:
	var result := []
	var i := 0
	while i + 1 < flat.size():
		result.append(Vector2(float(flat[i]), float(flat[i + 1])))
		i += 2
	return result

static func flatten(list: Array) -> Array:
	var result := []
	for point in list:
		result.append(snappedf(point.x, 0.01))
		result.append(snappedf(point.y, 0.01))
	return result

static func track_of(cfg: Dictionary) -> Dictionary:
	return Track.build(points(cfg.get("track", [])), "")

static func waves_of(cfg: Dictionary) -> Array:
	var list: Array = cfg.get("waves", [])
	return list

static func level_name(cfg: Dictionary) -> String:
	return str(cfg.get("name", "小径"))

# ---------------------------------------------------------------- catalogue

static func config_for(level: int, world: int) -> Dictionary:
	level = maxi(1, level)
	var key := "%d|%d|%d" % [world, level, GEN_VERSION]
	var cached: Variant = _cache.get(key)
	if cached is Dictionary:
		return cached
	var cfg: Dictionary = handmade(level, world) if level <= HANDMADE.size() else generate(level, world)
	_cache[key] = cfg
	if _cache.size() > 24:
		_cache.clear()
		_cache[key] = cfg
	return cfg

static func handmade(level: int, world: int) -> Dictionary:
	return _deal(level, world, clampi(level - 1, 0, 9), false)

static func bag_for(block: int, world: int) -> Array:
	var deck := range(10)
	var rng := RandomNumberGenerator.new()
	rng.seed = Levels.stream(world, "play_marble", block + 1, GEN_VERSION, 107)
	for i in range(9, 0, -1):
		var j := rng.randi_range(0, i)
		var held: int = deck[i]
		deck[i] = deck[j]
		deck[j] = held
	return deck

static func generate(level: int, world: int) -> Dictionary:
	var block := floori(float(maxi(0, level - 11)) / 10.0)
	var offset := posmod(level - 11, 10)
	var deck := bag_for(block, world)
	# Swapping only the first two never changes the previous deck's last card.
	var previous: int = 9 if block == 0 else int(bag_for(block - 1, world)[9])
	if int(deck[0]) == previous:
		var held: int = deck[0]
		deck[0] = deck[1]
		deck[1] = held
	return _deal(level, world, int(deck[offset]), true)

static func _deal(level: int, world: int, index: int, remixed: bool) -> Dictionary:
	var spec: Dictionary = HANDMADE[index]
	var seed_value := Levels.stream(world, "play_marble", level, GEN_VERSION, 5)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var coords: Array = spec.track.duplicate()
	var faces := "原径"
	if remixed:
		var sx := -1.0 if rng.randi_range(0, 1) else 1.0
		var sy := -1.0 if rng.randi_range(0, 1) else 1.0
		var scale_factor := rng.randf_range(0.982, 1.006)
		var route := points(coords)
		for i in range(route.size()):
			route[i] = LAUNCHER + (route[i] - LAUNCHER) * Vector2(sx, sy) * scale_factor
		if rng.randi_range(0, 1):
			route.reverse()
			faces = "逆行"
		coords = flatten(route)
	var cfg := {"level": level, "gen": GEN_VERSION, "kind": "play_marble",
		"seed": seed_value, "template": spec.template, "challenge": spec.challenge,
		"name": spec.name, "hint": spec.hint, "meadow": spec.meadow, "direction": faces,
		"track": coords, "shooter": [LAUNCHER.x, LAUNCHER.y], "attempts": 1, "fallback": false,
		"decor": {"seed": Levels.stream(world, "play_marble", level, GEN_VERSION, 71), "density": 1.0}}
	cfg.length = track_of(cfg).length
	var pressure := clampf(float(level - 11) / 49.0, 0.0, 1.0)
	var count := int(spec.w)
	var beads := int(spec.b)
	var speed := float(spec.s)
	var colors := int(spec.c)
	var pair_pct := int(spec.pair)
	if remixed:
		count = maxi(2, count)
		beads = 20 + int(round(pressure * 7)) + (2 if spec.challenge == "bomb" else 0) - (3 if spec.challenge == "relay" else 0)
		speed = 16.5 + pressure * 6.5 + (1.0 if spec.challenge in ["relay","tide"] else 0.0)
		colors = maxi(colors, 5 if level < 35 else 6)
		pair_pct = maxi(54, pair_pct - 8 - int(pressure * 8.0))
	var stages := []
	for i in range(count):
		var tools: Array = spec.tools.duplicate()
		var wave_seed := Levels.stream(world, "play_marble", level * 31 + i, GEN_VERSION, 23)
		var amount := clampi(beads + i, 12, 34)
		var slots := {}
		# Deliberately introduce a special into an adjacent pair early enough to use.
		for j in range(tools.size()):
			var at := clampi(int(round((j + 1) * amount / float(tools.size() + 1))) + posmod(wave_seed + i, 3) - 1, 2, amount - 3)
			slots[str(at)] = tools[posmod(j + i, tools.size())]
		stages.append({"beads": amount, "colors": colors, "speed": speed + 0.65 * i,
			"head": 0.32, "special": 0.0, "kinds": tools, "slots": slots, "pair_pct": pair_pct,
			"tide": spec.challenge == "tide", "seed": wave_seed, "index": i + 1, "hint": spec.hint})
	cfg.waves = stages
	return cfg

static func play_time(cfg: Dictionary) -> float:
	var waves: Array = cfg.get("waves", [])
	if waves.is_empty():
		return 0.0
	var head := float(waves[0].get("head", 0.30))
	var speed := maxf(1.0, float(waves[0].get("speed", 16.0)))
	return float(cfg.get("length", 0.0)) * (1.0 - head) / speed

## Geometry is legal when the chain can actually be played: it stays inside the
## field, it never doubles back tighter than a bead, it never overlaps itself,
## the launcher sits clear of it, and most of it can be seen from the launcher.
static func validate(cfg: Dictionary) -> Dictionary:
	var reasons := []
	var flat: Array = cfg.get("track", [])
	if flat.size() < 6 or flat.size() % 2 != 0 or flat.size() > 200:
		return {"ok": false, "reasons": ["bad_points"]}
	for value in flat:
		if not (value is int or value is float) or not is_finite(value):
			return {"ok": false, "reasons": ["bad_points"]}
	var data := track_of(cfg)
	var pts: PackedVector2Array = data.points
	if pts.size() < 40:
		return {"ok": false, "reasons": ["too_short"]}
	for i in range(0, pts.size(), 3):
		if not SAFE.grow(1.0).has_point(pts[i]):
			reasons.append("out_of_bounds")
			break
	var length := float(data.length)
	if length < MIN_LENGTH:
		reasons.append("short_track")
	elif length > MAX_LENGTH:
		reasons.append("long_track")
	if min_radius(pts) < MIN_RADIUS:
		reasons.append("tight_corner")
	if not self_clear(pts):
		reasons.append("self_overlap")
	# The mouth and the hollow are both drawn as real openings: if they sit on
	# top of each other the map reads as a single blob.
	if pts[0].distance_to(pts[pts.size() - 1]) < 96.0:
		reasons.append("entry_exit_close")
	var shooter := launcher(cfg)
	if shooter_clear(pts, shooter) < (64.0 if int(cfg.get("gen", 1)) >= 2 else 24.0):
		reasons.append("launcher_touch")
	if sight_ratio(pts, shooter) < MIN_SIGHT:
		reasons.append("blind_zone")
	cfg.length = length
	if not waves_ok(cfg):
		reasons.append("bad_waves")
	if play_time(cfg) < MIN_PLAY_TIME:
		reasons.append("short_play")
	return {"ok": reasons.is_empty(), "reasons": reasons}

static func launcher(cfg: Dictionary) -> Vector2:
	var spot: Variant = cfg.get("shooter", [LAUNCHER.x, LAUNCHER.y])
	if spot is Array and spot.size() == 2:
		return Vector2(float(spot[0]), float(spot[1]))
	return LAUNCHER

static func waves_ok(cfg: Dictionary) -> bool:
	var waves: Array = cfg.get("waves", [])
	if waves.is_empty() or waves.size() > 4:
		return false
	for wave in waves:
		if not wave is Dictionary:
			return false
		if not _number(wave.get("beads"), 12, 36) or not _number(wave.get("colors"), 4, 6):
			return false
		if not _number(wave.get("speed"), 10.0, 32.0) or not _number(wave.get("head"), 0.16, 0.50):
			return false
		if not _number(wave.get("special"), 0.0, 0.20) or not _number(wave.get("seed"), 0, 4294967295):
			return false
		var kinds: Variant = wave.get("kinds", [])
		if not kinds is Array or kinds.size() > 3:
			return false
		for kind in kinds:
			if not kind in [1, 2, 3]:
				return false
	return true

static func _number(value: Variant, lo: float, hi: float) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= lo and value <= hi

## Smallest circumscribed radius over a coarse walk of the polyline.
static func min_radius(pts: PackedVector2Array) -> float:
	var best := INF
	var step := 5
	var i := step
	while i + step < pts.size():
		var a := pts[i - step]
		var b := pts[i]
		var c := pts[i + step]
		var ab := a.distance_to(b)
		var bc := b.distance_to(c)
		var ca := c.distance_to(a)
		var s := (ab + bc + ca) * 0.5
		var area := sqrt(maxf(0.0, s * (s - ab) * (s - bc) * (s - ca)))
		if area > 0.01:
			best = minf(best, ab * bc * ca / (4.0 * area))
		i += step
	return best

## Two parts of the chain that are far apart along the track must be far apart
## on screen, otherwise beads from one lap visually sit on top of another.
static func self_clear(pts: PackedVector2Array) -> bool:
	var cell := MIN_CLEARANCE
	var grid := {}
	var arc_skip := int(120.0 / Track.STEP) / 3
	var stride := 3
	var index := 0
	while index < pts.size():
		var p := pts[index]
		var key := Vector2i(int(floor(p.x / cell)), int(floor(p.y / cell)))
		var bucket: Array = grid.get(key, [])
		for other in bucket:
			if absi(int(other) - index) <= arc_skip * stride:
				continue
			if p.distance_squared_to(pts[int(other)]) < MIN_CLEARANCE * MIN_CLEARANCE:
				return false
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				for other in grid.get(key + Vector2i(dx, dy), []):
					if absi(int(other) - index) <= arc_skip * stride:
						continue
					if p.distance_squared_to(pts[int(other)]) < MIN_CLEARANCE * MIN_CLEARANCE:
						return false
		bucket.append(index)
		grid[key] = bucket
		index += stride
	return true

static func shooter_clear(pts: PackedVector2Array, shooter: Vector2) -> float:
	var best := INF
	for i in range(0, pts.size(), 4):
		best = minf(best, pts[i].distance_to(shooter))
	return best

## Share of the track that has an unobstructed line from the launcher. Rings
## hide their far side, which is fair; a map where most of the chain is hidden
## is not.
static func sight_ratio(pts: PackedVector2Array, shooter: Vector2) -> float:
	var sampled := 0
	var clear := 0
	var target := 0
	var stride := 20
	while target < pts.size():
		var spot := pts[target]
		sampled += 1
		if not blocked(pts, shooter, spot, target, stride):
			clear += 1
		target += stride
	return 1.0 if sampled == 0 else float(clear) / float(sampled)

static func blocked(pts: PackedVector2Array, from: Vector2, to: Vector2, skip: int, stride: int) -> bool:
	var span := to - from
	var length_squared := span.length_squared()
	if length_squared < 1.0:
		return false
	var step := 3
	var i := 0
	while i < pts.size():
		if absi(i - skip) > stride * 3:
			var f := clampf((pts[i] - from).dot(span) / length_squared, 0.0, 1.0)
			if f > 0.10 and f < 0.94:
				if (from + span * f).distance_squared_to(pts[i]) < 17.0 * 17.0:
					return true
		i += step
	return false

## Cheap structural check used when a saved round is restored. Geometry was
## already proven when the level was dealt; this only rejects corrupt data.
static func valid(cfg: Dictionary) -> bool:
	if not cfg.get("track") is Array or not cfg.get("waves") is Array:
		return false
	if not _number(cfg.get("level"), 1, Limits.STAGE) or not _number(cfg.get("gen"), 1, 999):
		return false
	return waves_ok(cfg)
