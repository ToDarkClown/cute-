extends RefCounted
const Limits := preload("res://scripts/garden_guard/s5_arcade_limits.gd")
## 连珠小径 (Zuma) level catalogue: five handcrafted maps, then endless
## procedural ones built from verified track templates.
##
## A level is one map plus one to four waves. The rules layer never decides
## geometry; it asks this file for a configuration and then only reads numbers
## out of it, so a generated level and a handcrafted level run the same code.
##
## Every generated map is checked before it is handed out (bounds, curvature,
## self-clearance, launcher clearance, sight lines, playable time). Failing
## attempts are retried a bounded number of times and then fall back to the
## template's own verified shape, so the ladder can never stall.

const Levels = preload("res://scripts/garden_guard/s5_procedural_levels.gd")
const Track = preload("res://scripts/garden_guard/s5_marble_track.gd")

const GEN_VERSION := 1
const BEAD_RADIUS := 14.0
const PITCH := 30.0
## Everything the chain may touch. The cabinet frame sits outside this.
const SAFE := Rect2(30, 74, 420, 218)
## The launcher drum lives below the field; the chain must never enter it.
const LAUNCHER := Vector2(240, 306)
const MAX_TRIES := 12
const MIN_LENGTH := 660.0
const MAX_LENGTH := 2100.0
const MIN_RADIUS := 24.0
const MIN_CLEARANCE := 44.0
const MIN_SIGHT := 0.23
const MIN_PLAY_TIME := 10.0

const CHALLENGES := ["standard", "rush", "long", "waves", "palette", "maze", "bomb", "frost", "mixed"]

const NAMES := {
	"s_curve": ["青草小径", "风铃草坡", "露水石阶"],
	"moss_loop": ["苔藓回廊", "蘑菇圈", "藤蔓深处"],
	"spiral": ["蜗牛花园", "月桂旋梯", "年轮小径"],
	"wave": ["溪边小径", "涟漪草甸", "蝶舞花坡"],
	"double_arc": ["四季花园", "萤火回廊", "月光水道"]
}

# ---------------------------------------------------------------- handmade

## The five handcrafted levels. Their tracks are deliberately different in
## shape, not just in speed: a gentle S, the original moss loop, a two-turn
## spiral, a folded wave and a full garden circuit.
const HANDMADE := [
	{
		"level": 1, "name": "青草小径", "template": "s_curve", "challenge": "standard",
		"track": [
			44.0, 286.0, 41.2, 227.0, 56.1, 174.4, 90.3, 132.4, 145.6, 102.9, 217.2, 90.0,
			299.2, 90.6, 373.5, 107.5, 422.1, 145.4, 438.9, 195.2, 426.3, 244.2, 389.5, 276.6,
			337.6, 288.3, 289.3, 274.2, 265.7, 244.5, 262.0, 226.0
		],
		"shooter": [240, 306],
		"waves": [
			{"beads": 18, "colors": 4, "speed": 12.0, "head": 0.30, "special": 0.0, "kinds": [],
				"hint": "同色三连 · 收拢可再连锁"},
			{"beads": 20, "colors": 4, "speed": 13.5, "head": 0.30, "special": 0.0, "kinds": [],
				"hint": "瞄准缝隙，别急"}
		]
	},
	{
		"level": 2, "name": "花园回廊", "template": "moss_loop", "challenge": "standard",
		"track": [
			60.0, 276.0, 44.7, 214.0, 57.3, 145.3, 97.6, 101.1, 156.9, 79.8, 241.4, 76.1,
			332.4, 81.7, 397.2, 110.5, 430.3, 161.9, 428.6, 224.8, 400.6, 262.0, 365.9, 262.7,
			346.1, 237.7, 339.8, 203.6, 318.3, 171.5, 285.7, 155.3, 236.6, 150.4, 180.6, 163.4,
			158.0, 192.0, 162.0, 220.0, 176.0, 236.0, 196.0, 240.0
		],
		"shooter": [240, 306],
		"waves": [
			{"beads": 18, "colors": 5, "speed": 14.0, "head": 0.30, "special": 0.05, "kinds": [1],
				"hint": "爆裂珠能炸开一整段"},
			{"beads": 20, "colors": 5, "speed": 15.5, "head": 0.32, "special": 0.06, "kinds": [1],
				"hint": "回廊转角也是机会"},
			{"beads": 22, "colors": 5, "speed": 17.0, "head": 0.34, "special": 0.07, "kinds": [1],
				"hint": "最后一波，留住爆裂珠"}
		]
	},
	{
		"level": 3, "name": "蜗牛花园", "template": "spiral", "challenge": "standard",
		"track": [
			431.5, 198.9, 426.0, 163.9, 400.8, 132.7, 359.5, 108.5, 307.6, 93.3, 251.2, 88.5,
			196.7, 93.9, 149.8, 108.3, 115.2, 129.7, 95.8, 155.4, 92.9, 182.1, 105.6, 207.1,
			131.5, 227.6, 166.9, 241.8, 207.2, 248.5, 247.7, 247.6, 283.8, 239.8, 311.9, 226.5,
			329.7, 209.5, 335.9, 191.2, 331.1, 173.7, 316.7, 158.9, 295.4, 148.2, 270.3, 142.3,
			244.7, 141.5, 227.0, 143.9
		],
		"shooter": [232, 306],
		"waves": [
			{"beads": 20, "colors": 5, "speed": 15.0, "head": 0.28, "special": 0.07, "kinds": [2],
				"hint": "冰封珠让珠链停一停"},
			{"beads": 22, "colors": 5, "speed": 16.5, "head": 0.30, "special": 0.08, "kinds": [2],
				"hint": "螺旋深处更容易连锁"},
			{"beads": 24, "colors": 6, "speed": 18.0, "head": 0.32, "special": 0.09, "kinds": [2, 3],
				"hint": "冰冻与回溯都要用上"}
		]
	},
	{
		"level": 4, "name": "溪边小径", "template": "wave", "challenge": "standard",
		"track": [
			52.0, 144.0, 64.1, 142.4, 76.3, 138.0, 100.6, 124.4, 112.7, 118.0, 124.9, 113.6,
			137.0, 112.0, 149.1, 113.6, 161.3, 118.0, 185.6, 131.6, 197.7, 138.0, 209.9, 142.4,
			222.0, 144.0, 234.1, 142.4, 246.3, 138.0, 270.6, 124.4, 282.7, 118.0, 294.9, 113.6,
			307.0, 112.0, 319.1, 113.6, 331.3, 118.0, 355.6, 131.6, 367.7, 138.0, 379.9, 142.4,
			400.3, 144.8, 408.2, 147.3, 415.4, 151.3, 421.7, 156.8, 426.8, 163.3, 430.4, 170.8,
			432.5, 178.8, 432.9, 187.1, 431.7, 195.3, 428.8, 203.1, 424.4, 210.1, 418.7, 216.1,
			411.9, 220.8, 404.3, 224.1, 396.1, 225.8, 386.0, 225.7, 373.9, 223.7, 349.7, 215.7,
			337.7, 211.3, 325.6, 207.9, 313.5, 206.1, 301.5, 206.4, 289.4, 208.6, 265.2, 216.9,
			253.2, 221.2, 241.1, 224.4, 229.0, 225.9, 216.9, 225.4, 204.9, 223.0, 180.7, 214.6,
			168.7, 210.4, 156.6, 207.3, 144.5, 206.0, 132.4, 206.8, 120.4, 209.5, 96.2, 218.0,
			84.1, 222.1, 72.1, 225.0, 52.1, 227.1, 44.9, 230.4, 38.8, 235.7, 34.5, 242.4,
			32.3, 250.0, 32.3, 258.0, 34.5, 265.6, 38.8, 272.3, 44.9, 277.6, 52.1, 280.9,
			136.0, 290.0, 214.0, 272.0
		],
		"shooter": [248, 306],
		"waves": [
			{"beads": 20, "colors": 5, "speed": 15.0, "head": 0.28, "special": 0.06, "kinds": [3],
				"hint": "回溯珠把珠链送回上游"},
			{"beads": 24, "colors": 6, "speed": 16.5, "head": 0.30, "special": 0.07, "kinds": [1, 3],
				"hint": "六色上场，先做对子"},
			{"beads": 26, "colors": 6, "speed": 18.0, "head": 0.32, "special": 0.08, "kinds": [1, 3],
				"hint": "折返处容易看漏"},
			{"beads": 28, "colors": 6, "speed": 19.5, "head": 0.34, "special": 0.09, "kinds": [1, 3],
				"hint": "最后一波守好树洞"}
		]
	},
	{
		"level": 5, "name": "四季花园", "template": "double_arc", "challenge": "mixed",
		"track": [
			402.0, 256.0, 344.0, 276.0, 272.0, 268.0, 233.9, 259.0, 209.7, 259.0, 185.4, 259.0,
			161.1, 259.0, 136.9, 259.0, 112.6, 259.0, 88.3, 259.0, 64.1, 259.0, 54.9, 257.8,
			48.8, 256.3, 43.2, 253.4, 38.5, 249.2, 35.0, 244.1, 32.8, 238.2, 32.0, 232.0,
			32.8, 225.8, 35.0, 219.9, 38.5, 214.8, 43.2, 210.6, 48.8, 207.7, 54.9, 206.2,
			64.1, 205.0, 76.2, 205.0, 100.5, 205.0, 124.8, 205.0, 149.1, 205.0, 173.4, 205.0,
			197.7, 205.0, 222.0, 205.0, 246.3, 205.0, 270.5, 205.0, 294.8, 205.0, 319.1, 205.0,
			343.4, 205.0, 367.7, 205.0, 392.0, 205.0, 402.1, 204.1, 411.9, 201.3, 421.0, 196.8,
			429.1, 190.6, 435.9, 183.1, 441.2, 174.5, 444.9, 165.1, 446.8, 155.1, 446.8, 144.9,
			444.9, 134.9, 441.2, 125.5, 435.9, 116.9, 429.1, 109.4, 421.0, 103.2, 411.9, 98.7,
			402.1, 95.9, 392.0, 95.0, 368.0, 95.0, 344.0, 95.0, 320.0, 95.0, 296.0, 95.0,
			272.0, 95.0, 248.0, 95.0, 224.0, 95.0, 200.0, 95.0, 176.0, 95.0, 152.0, 95.0,
			128.0, 95.0, 104.0, 95.0, 80.0, 95.0, 56.0, 95.0
		],
		"shooter": [240, 306],
		"waves": [
			{"beads": 22, "colors": 5, "speed": 16.0, "head": 0.28, "special": 0.07, "kinds": [1, 2],
				"hint": "四季同场，先稳一手"},
			{"beads": 26, "colors": 6, "speed": 17.5, "head": 0.30, "special": 0.09, "kinds": [1, 2, 3],
				"hint": "特殊珠会越来越多"},
			{"beads": 28, "colors": 6, "speed": 19.0, "head": 0.32, "special": 0.10, "kinds": [1, 2, 3],
				"hint": "内圈窄，注意瞄准"},
			{"beads": 30, "colors": 6, "speed": 21.0, "head": 0.34, "special": 0.11, "kinds": [1, 2, 3],
				"hint": "最后一波，全凭手感"}
		]
	}
]

## Verified base shapes for the endless ladder. Each one is legal on its own,
## so the fallback after a failed warp is always a real, playable map.
const TEMPLATES := {
	"s_curve": {
		"track": [
			44.0, 286.0, 41.2, 227.0, 56.1, 174.4, 90.3, 132.4, 145.6, 102.9, 217.2, 90.0,
			299.2, 90.6, 373.5, 107.5, 422.1, 145.4, 438.9, 195.2, 426.3, 244.2, 389.5, 276.6,
			337.6, 288.3, 289.3, 274.2, 265.7, 244.5, 262.0, 226.0
		],
		"shooter": [240, 306]
	},
	"moss_loop": {
		"track": [
			60.0, 276.0, 44.7, 214.0, 57.3, 145.3, 97.6, 101.1, 156.9, 79.8, 241.4, 76.1,
			332.4, 81.7, 397.2, 110.5, 430.3, 161.9, 428.6, 224.8, 400.6, 262.0, 365.9, 262.7,
			346.1, 237.7, 339.8, 203.6, 318.3, 171.5, 285.7, 155.3, 236.6, 150.4, 180.6, 163.4,
			158.0, 192.0, 162.0, 220.0, 176.0, 236.0, 196.0, 240.0
		],
		"shooter": [240, 306]
	},
	"spiral": {
		"track": [
			431.5, 198.9, 426.0, 163.9, 400.8, 132.7, 359.5, 108.5, 307.6, 93.3, 251.2, 88.5,
			196.7, 93.9, 149.8, 108.3, 115.2, 129.7, 95.8, 155.4, 92.9, 182.1, 105.6, 207.1,
			131.5, 227.6, 166.9, 241.8, 207.2, 248.5, 247.7, 247.6, 283.8, 239.8, 311.9, 226.5,
			329.7, 209.5, 335.9, 191.2, 331.1, 173.7, 316.7, 158.9, 295.4, 148.2, 270.3, 142.3,
			244.7, 141.5, 227.0, 143.9
		],
		"shooter": [236, 306]
	},
	"wave": {
		"track": [
			52.0, 144.0, 64.1, 142.4, 76.3, 138.0, 100.6, 124.4, 112.7, 118.0, 124.9, 113.6,
			137.0, 112.0, 149.1, 113.6, 161.3, 118.0, 185.6, 131.6, 197.7, 138.0, 209.9, 142.4,
			222.0, 144.0, 234.1, 142.4, 246.3, 138.0, 270.6, 124.4, 282.7, 118.0, 294.9, 113.6,
			307.0, 112.0, 319.1, 113.6, 331.3, 118.0, 355.6, 131.6, 367.7, 138.0, 379.9, 142.4,
			400.3, 144.8, 408.2, 147.3, 415.4, 151.3, 421.7, 156.8, 426.8, 163.3, 430.4, 170.8,
			432.5, 178.8, 432.9, 187.1, 431.7, 195.3, 428.8, 203.1, 424.4, 210.1, 418.7, 216.1,
			411.9, 220.8, 404.3, 224.1, 396.1, 225.8, 386.0, 225.7, 373.9, 223.7, 349.7, 215.7,
			337.7, 211.3, 325.6, 207.9, 313.5, 206.1, 301.5, 206.4, 289.4, 208.6, 265.2, 216.9,
			253.2, 221.2, 241.1, 224.4, 229.0, 225.9, 216.9, 225.4, 204.9, 223.0, 180.7, 214.6,
			168.7, 210.4, 156.6, 207.3, 144.5, 206.0, 132.4, 206.8, 120.4, 209.5, 96.2, 218.0,
			84.1, 222.1, 72.1, 225.0, 52.1, 227.1, 44.9, 230.4, 38.8, 235.7, 34.5, 242.4,
			32.3, 250.0, 32.3, 258.0, 34.5, 265.6, 38.8, 272.3, 44.9, 277.6, 52.1, 280.9,
			136.0, 290.0, 214.0, 272.0
		],
		"shooter": [248, 306]
	},
	"double_arc": {
		"track": [
			402.0, 256.0, 344.0, 276.0, 272.0, 268.0, 233.9, 259.0, 209.7, 259.0, 185.4, 259.0,
			161.1, 259.0, 136.9, 259.0, 112.6, 259.0, 88.3, 259.0, 64.1, 259.0, 54.9, 257.8,
			48.8, 256.3, 43.2, 253.4, 38.5, 249.2, 35.0, 244.1, 32.8, 238.2, 32.0, 232.0,
			32.8, 225.8, 35.0, 219.9, 38.5, 214.8, 43.2, 210.6, 48.8, 207.7, 54.9, 206.2,
			64.1, 205.0, 76.2, 205.0, 100.5, 205.0, 124.8, 205.0, 149.1, 205.0, 173.4, 205.0,
			197.7, 205.0, 222.0, 205.0, 246.3, 205.0, 270.5, 205.0, 294.8, 205.0, 319.1, 205.0,
			343.4, 205.0, 367.7, 205.0, 392.0, 205.0, 402.1, 204.1, 411.9, 201.3, 421.0, 196.8,
			429.1, 190.6, 435.9, 183.1, 441.2, 174.5, 444.9, 165.1, 446.8, 155.1, 446.8, 144.9,
			444.9, 134.9, 441.2, 125.5, 435.9, 116.9, 429.1, 109.4, 421.0, 103.2, 411.9, 98.7,
			402.1, 95.9, 392.0, 95.0, 368.0, 95.0, 344.0, 95.0, 320.0, 95.0, 296.0, 95.0,
			272.0, 95.0, 248.0, 95.0, 224.0, 95.0, 200.0, 95.0, 176.0, 95.0, 152.0, 95.0,
			128.0, 95.0, 104.0, 95.0, 80.0, 95.0, 56.0, 95.0
		],
		"shooter": [240, 306]
	}
}

const ORDER := ["s_curve", "moss_loop", "spiral", "wave", "double_arc"]

static var _cache: Dictionary = {}

# ---------------------------------------------------------------- helpers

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
	var source: Dictionary = HANDMADE[clampi(level - 1, 0, HANDMADE.size() - 1)]
	var cfg: Dictionary = source.duplicate(true)
	cfg.kind = "play_marble"
	cfg.level = level
	cfg.seed = Levels.stream(world, "play_marble", level, GEN_VERSION, 5)
	cfg.gen = GEN_VERSION
	cfg.attempts = 1
	cfg.fallback = false
	cfg.length = track_of(cfg).length
	cfg.decor = {"seed": Levels.stream(world, "play_marble", level, GEN_VERSION, 71), "density": 1.0}
	_deal_waves(cfg, world, level, {})
	return cfg

## One level seed per attempt so a retry explores a new shape, but the same
## level always starts from the same first attempt.
static func generate(level: int, world: int) -> Dictionary:
	var budget := Levels.budget(level)
	var challenge := challenge_for(level, world)
	var order := template_order(level, world)
	var last_bad := ""
	for attempt in range(MAX_TRIES):
		var template: String = order[attempt % order.size()]
		var rng := RandomNumberGenerator.new()
		rng.seed = Levels.stream(world, "play_marble", level, GEN_VERSION, 11 + attempt)
		var cfg := compose(level, world, budget, challenge, template, rng, attempt)
		var verdict := validate(cfg)
		if bool(verdict.ok):
			cfg.attempts = attempt + 1
			cfg.fallback = false
			return cfg
		last_bad = str(verdict.reasons)
	# Bounded fallback: the template's own verified shape, conservative numbers.
	var quiet := RandomNumberGenerator.new()
	quiet.seed = Levels.stream(world, "play_marble", level, GEN_VERSION, 991)
	var safe := compose(level, world, budget, challenge, order[0], quiet, MAX_TRIES)
	safe.track = (TEMPLATES[order[0]].track as Array).duplicate()
	safe.shooter = (TEMPLATES[order[0]].shooter as Array).duplicate()
	safe.length = track_of(safe).length
	safe.attempts = MAX_TRIES + 1
	safe.fallback = true
	safe.note = last_bad
	push_warning("marble: level %d fell back to %s (%s)" % [level, order[0], last_bad])
	return safe

static func challenge_for(level: int, world: int) -> String:
	if level <= 5:
		return "standard"
	var index := Levels.mix(world, 0x9a1, level, 3) % CHALLENGES.size()
	var previous := Levels.mix(world, 0x9a1, level - 1, 3) % CHALLENGES.size()
	if index == previous:
		index = (index + 1) % CHALLENGES.size()
	# The first endless levels stay gentle: no maze or six-colour wall yet.
	if level <= 8 and index not in [0, 1]:
		index = 0
	elif level <= 12 and index in [4, 5, 7]:
		index = 2 if index == 4 else 0
	return CHALLENGES[index]

## A challenge prefers a shape that suits it: long levels take the big circuit,
## rush levels the short meadow, maze levels the spiral.
const BIAS := {
	"long": "double_arc", "palette": "double_arc", "rush": "s_curve",
	"waves": "moss_loop", "bomb": "moss_loop", "maze": "spiral", "frost": "spiral",
	"mixed": "wave", "standard": ""
}

static func template_for(level: int, world: int) -> String:
	if level <= 5:
		return str(HANDMADE[clampi(level - 1, 0, 4)].get("template", "s_curve"))
	var want: String = BIAS.get(challenge_for(level, world), "")
	if not want.is_empty():
		return want
	return ORDER[Levels.mix(world, 0x77, level, 9) % ORDER.size()]

## Neighbouring levels never share the same base shape.
static func template_order(level: int, world: int) -> Array:
	var order := ORDER.duplicate()
	var want := template_for(level, world)
	if order.has(want):
		order.erase(want)
		order.push_front(want)
	else:
		var first := Levels.mix(world, 0x77, level, 9) % order.size()
		var head: String = order[first]
		order.remove_at(first)
		order.push_front(head)
	var previous := template_for(maxi(6, level - 1), world) if level > 6 else ""
	if order[0] == previous and order.size() > 1:
		var head: String = order.pop_front()
		order.push_back(head)
	return order

## Where the difficulty budget is spent for this challenge. No axis is pushed
## to its maximum by two different challenges at the same time.
static func spend(budget: Dictionary, challenge: String) -> Dictionary:
	var p: float = float(budget.pressure)
	var v: float = float(budget.variety)
	var s: float = float(budget.scale)
	var x: float = float(budget.complexity)
	var sp: float = float(budget.special)
	match challenge:
		"rush":
			p = minf(1.0, p + 0.20)
			s = maxf(0.05, s - 0.22)
		"long":
			s = minf(1.0, s + 0.34)
			p = maxf(0.05, p - 0.14)
		"waves":
			s = minf(1.0, s + 0.30)
			p = maxf(0.05, p - 0.10)
		"palette":
			v = minf(1.0, v + 0.40)
			s = maxf(0.05, s - 0.12)
		"maze":
			x = minf(1.0, x + 0.40)
			v = maxf(0.10, v - 0.10)
			p = maxf(0.05, p - 0.08)
		"bomb":
			sp = minf(1.0, sp + 0.30)
			p = maxf(0.05, p - 0.06)
		"frost":
			sp = minf(1.0, sp + 0.26)
			p = maxf(0.05, p - 0.05)
		"mixed":
			p = minf(1.0, p + 0.06)
			v = minf(1.0, v + 0.06)
			s = minf(1.0, s + 0.06)
			x = minf(1.0, x + 0.06)
	return {"pressure": p, "variety": v, "scale": s, "complexity": x, "special": sp}

static func compose(level: int, world: int, budget: Dictionary, challenge: String,
		template: String, rng: RandomNumberGenerator, attempt: int) -> Dictionary:
	var spend_budget := spend(budget, challenge)
	var base: Dictionary = TEMPLATES[template]
	var flat: Array = (base.track as Array).duplicate()
	var warp := warp_amount(spend_budget, attempt, rng, template)
	var control := warp_track(points(flat), warp, rng)
	var shooter := launcher_for(base.shooter as Array, spend_budget, rng)
	var cfg := {
		"kind": "play_marble",
		"level": level,
		"seed": Levels.stream(world, "play_marble", level, GEN_VERSION, 5),
		"gen": GEN_VERSION,
		"name": pick_name(template, level, world),
		"template": template,
		"challenge": challenge,
		"track": flatten(control),
		"shooter": [shooter.x, shooter.y],
		"difficulty": spend_budget,
		"decor": {
			"seed": Levels.stream(world, "play_marble", level, GEN_VERSION, 71),
			"density": lerpf(0.75, 1.0, float(spend_budget.scale))
		}
	}
	cfg.length = track_of(cfg).length
	_deal_waves(cfg, world, level, spend_budget)
	# A warped map that came out too short is padded with one packed wave
	# instead of being thrown away: the track is legal, playtime is not.
	var seconds := play_time(cfg)
	if seconds < MIN_PLAY_TIME and cfg.waves.size() > 1:
		cfg.waves = [cfg.waves[0]]
		cfg.length = track_of(cfg).length
	return cfg

## Tighter base shapes are warped less, so a legal template stays legal.
const TEMPLATE_WARP := {
	"s_curve": 1.0, "moss_loop": 0.85, "spiral": 0.9, "wave": 0.8, "double_arc": 0.5
}

static func warp_amount(budget: Dictionary, attempt: int, rng: RandomNumberGenerator,
		template: String = "s_curve") -> Dictionary:
	var x: float = float(budget.complexity)
	var room: float = float(TEMPLATE_WARP.get(template, 0.8))
	# A late attempt warps less: if the wild shapes keep failing, the generator
	# walks back towards the verified base instead of retrying the same extreme.
	var damp := 1.0 - clampf(float(attempt) / float(MAX_TRIES), 0.0, 0.75)
	# The first attempt is deliberately gentle so most levels keep the shape the
	# challenge asked for instead of sliding onto the safest template.
	var soft := 0.55 if attempt == 0 else 1.0
	var scale := room * damp * soft
	return {
		"mirror_x": rng.randf() < 0.5,
		"mirror_y": rng.randf() < 0.22,
		"reverse": rng.randf() < 0.5,
		"shear": rng.randf_range(-0.10, 0.10) * (0.4 + x) * scale,
		"bulge": rng.randf_range(-0.05, 0.05) * (0.4 + x) * scale,
		"jitter": rng.randf_range(1.5, 3.0 + 7.0 * x) * scale,
		"stretch": lerpf(1.0, rng.randf_range(0.94, 1.06), 1.0 if attempt < 2 else 0.45)
	}

static func warp_track(control: Array, warp: Dictionary, rng: RandomNumberGenerator) -> Array:
	var list := control.duplicate()
	var center := SAFE.get_center()
	if bool(warp.reverse):
		list.reverse()
	if bool(warp.mirror_x):
		for i in range(list.size()):
			list[i] = Vector2(center.x * 2.0 - list[i].x, list[i].y)
	if bool(warp.mirror_y):
		for i in range(list.size()):
			list[i] = Vector2(list[i].x, center.y * 2.0 - list[i].y)
	var shear := float(warp.shear)
	var bulge := float(warp.bulge)
	var jitter := float(warp.jitter)
	for i in range(list.size()):
		var t := float(i) / float(maxi(1, list.size() - 1))
		var point: Vector2 = list[i]
		var away := point - center
		var weight := sin(PI * t)
		var moved := point + Vector2(0.0, shear * (point.x - center.x))
		moved += away * (bulge * weight)
		moved += Vector2(rng.randf_range(-jitter, jitter), rng.randf_range(-jitter, jitter)) * weight
		list[i] = moved
	# A mild global stretch around the centre changes the track length without
	# turning the shape into something the template never promised.
	var stretch := float(warp.stretch)
	if absf(stretch - 1.0) > 0.001:
		for i in range(list.size()):
			list[i] = center + (list[i] - center) * stretch
	return list

static func launcher_for(base: Array, budget: Dictionary, rng: RandomNumberGenerator) -> Vector2:
	var offset := 0.0
	if float(budget.complexity) > 0.55:
		offset = rng.randf_range(-10.0, 10.0)
	return Vector2(clampf(float(base[0]) + offset, 214.0, 266.0), float(base[1]))

static func pick_name(template: String, level: int, world: int) -> String:
	var pool: Array = NAMES.get(template, ["苔藓小径"])
	return str(pool[Levels.mix(world, 0x51, level, 7) % pool.size()])

## Waves are generated from the same seed but with their own sub-stream, so a
## wave always deals the same colours, and a retry never reshuffles the map.
static func _deal_waves(cfg: Dictionary, world: int, level: int, budget: Dictionary) -> void:
	var design: Dictionary = cfg
	if budget.is_empty():
		# Handcrafted levels bring their own numbers; only stamp the sub-seed.
		var waves: Array = design.get("waves", [])
		for i in range(waves.size()):
			var wave: Dictionary = waves[i]
			wave.seed = Levels.stream(world, "play_marble", level * 31 + i, GEN_VERSION, 23)
			wave.index = i + 1
		design.waves = waves
		return
	var p: float = float(budget.pressure)
	var v: float = float(budget.variety)
	var s: float = float(budget.scale)
	var sp: float = float(budget.special)
	var count := clampi(1 + int(round(s * 3.0)), 1, 4)
	var colors := clampi(4 + int(round(v * 2.0)), 4, 6)
	var beads := int(round(lerpf(16.0, 30.0, s)))
	var speed := lerpf(13.0, 29.5, p)
	var head := lerpf(0.30, 0.24, p)
	var special := lerpf(0.0, 0.12, sp)
	var waves := []
	for i in range(count):
		var lift := float(i) / float(maxi(1, count))
		var wave := {
			"beads": clampi(beads + int(round(lift * 4.0)), 14, 34),
			"colors": clampi(colors + (1 if i == count - 1 and colors < 6 and v > 0.6 else 0), 4, 6),
			"speed": clampf(speed + lift * 2.4, 12.0, 30.0),
			"head": clampf(head - lift * 0.03, 0.20, 0.42),
			"special": clampf(special + lift * 0.02, 0.0, 0.14),
			"kinds": _kinds_for(cfg.challenge, sp),
			"seed": Levels.stream(world, "play_marble", level * 31 + i, GEN_VERSION, 23),
			"index": i + 1,
			"hint": ""
		}
		waves.append(wave)
	design.waves = waves
	design.attempts = int(cfg.get("attempts", 1))

static func _kinds_for(challenge: String, special: float) -> Array:
	if special < 0.02:
		return []
	match challenge:
		"bomb":
			return [1, 1, 2]
		"frost":
			return [2, 3, 3]
		"maze":
			return [1, 3]
		"palette":
			return [1, 2]
		"mixed":
			return [1, 2, 3]
		_:
			return [1, 2, 3] if special > 0.07 else [1, 3]

# ---------------------------------------------------------------- validation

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
	if shooter_clear(pts, shooter) < 24.0:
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
