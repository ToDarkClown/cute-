extends RefCounted
const Limits := preload("res://scripts/garden_guard/s5_arcade_limits.gd")
## 连珠小径 (Zuma) rules.
##
## A level is one map and one to four waves. The chain is a queue of beads
## ordered from the head (nearest the exit) to the tail (at the entrance).
## Every bead stores one number: `s`, the distance travelled along the track.
## Movement, insertion, absorption and chain reactions are all solved in that
## one coordinate, so the result never depends on frame rate or on screen
## distance around a corner.
##
## Geometry lives in `s5_marble_levels.gd`; this file only reads numbers out of
## the level configuration, which is how a handcrafted level and a generated one
## run the exact same code path.
##
## Presentation consumes numbered events only; nothing here draws or animates.

const Track = preload("res://scripts/garden_guard/s5_marble_track.gd")
const Levels = preload("res://scripts/garden_guard/s5_marble_levels.gd")

const PITCH := 30.0
const BEAD_RADIUS := 14.0
const SHOT_RADIUS := 13.0
const SHOT_SPEED := 560.0
const MAG_CHARGE_TIME := 0.18
const MAG_CHAIN_CHARGE_TIME := 0.06
const MAG_PULL_MIN := 180.0
const MAG_PULL_MAX := 380.0
const MAG_CHAIN_PULL_MIN := 480.0
const MAG_CHAIN_PULL_MAX := 860.0
const CHAIN_KNOCKBACK := 48.0
const KNOCKBACK_SPEED := 220.0
const BOMB_WORLD_RADIUS := 76.0
const BERRY_RADIUS := 15.0
const RAINBOW_STREAK := 5
## The marble leaves the barrel mouth, not the pivot: the shot and the visible
## muzzle have to be the same point or the flight starts inside the launcher.
const SHOOTER := Vector2(240, 197)
## Muzzle length measured from the pivot. The wooden barrel is drawn a little
## short of it so the marble always appears to leave the opening.
const LAUNCHER_SCALE := 0.8
const MUZZLE := 54.0 * LAUNCHER_SCALE
const AIM_TURN := 34.0
const AIM_DEADZONE := 26.0
const ENTRY_TIME := 1.15
const ENTRY_MIN := 150.0
const ENTRY_MAX := 430.0
const ENTRY_FADE := 0.32
const MAX_BEADS := 96
const FIELD := Rect2(14, 57, 452, 280)
## A missed marble keeps flying until it is past the frame, then it is recycled.
const FLIGHT_EXIT := Rect2(-24, 26, 528, 348)
const SETTLE := 0.10
const FREEZE_TIME := 2.6
const RETRO_TIME := 0.55
const RETRO_DISTANCE := 185.0
const BOMB_REACH := 3
const SPECIAL_NONE := 0
const SPECIAL_BOMB := 1
const SPECIAL_FREEZE := 2
const SPECIAL_RETRO := 3
const SPECIAL_NAMES := ["", "爆裂", "冰封", "回溯"]
const Registry = preload("res://scripts/garden_guard/economy/arcade_registry.gd")
const EVENTS := ["merge", "bomb", "freeze", "retro", "warn", "level", "level_clear", "timeout",
	"mag_pull", "gap_shot", "berry_spawn", "berry_hit", "rainbow_ready"]
## Only used when a corrupt save has no track at all; still a real map.
const LEVEL_FALLBACK := [44.0, 268.0, 40.0, 210.0, 54.0, 148.0, 94.0, 100.0, 152.0, 72.0,
	222.0, 66.0, 292.0, 72.0, 352.0, 92.0, 404.0, 126.0, 436.0, 176.0, 438.0, 230.0,
	410.0, 272.0, 366.0, 292.0, 316.0, 292.0, 280.0, 272.0]
## Keeps arc positions at a precision a JSON save can round-trip exactly.
static func snap(value: float) -> float:
	return roundf(value * 1000.0) / 1000.0

static func level_config(a: Dictionary) -> Dictionary:
	var cfg: Variant = a.get("marble_cfg")
	return cfg if cfg is Dictionary else {}

## The launcher is part of the level, so a generated map can move it a little.
static func launcher(a: Dictionary) -> Vector2:
	var cfg := level_config(a)
	var spot: Variant = cfg.get("shooter")
	if spot is Array and spot.size() == 2:
		return Vector2(float(spot[0]), float(spot[1]))
	return SHOOTER

static func track_data(a: Dictionary) -> Dictionary:
	var cfg := level_config(a)
	var flat: Array = cfg.get("track", [])
	if flat.is_empty():
		return Track.build(Levels.points(LEVEL_FALLBACK), "")
	var key := "L%d|%d|%d" % [int(cfg.get("gen", 1)), int(cfg.get("level", 0)), int(cfg.get("seed", 0))]
	return Track.build(Levels.points(flat), key)

static func waves(a: Dictionary) -> Array:
	var cfg := level_config(a)
	var list: Variant = cfg.get("waves")
	return list if list is Array else []

static func wave_config(a: Dictionary) -> Dictionary:
	var list := waves(a)
	if list.is_empty():
		return {"beads": 16, "colors": 4, "speed": 14.0, "head": 0.30, "special": 0.0, "kinds": []}
	return list[clampi(int(a.get("stage", 1)) - 1, 0, list.size() - 1)]

static func field_length(a: Dictionary) -> float:
	return float(a.marble.get("length", 800.0))

static func emit(a: Dictionary, kind: String, at: Vector2 = Vector2.ZERO, color: int = 0,
		value: int = 0, balls: Array = []) -> void:
	a.event_seq += 1
	a.events.append({"seq": a.event_seq, "kind": kind, "x": at.x, "y": at.y, "color": color,
		"value": value, "balls": balls})
	a.events = a.events.slice(-24)

static func next_id(a: Dictionary) -> int:
	var value: int = a.next_id
	a.next_id += 1
	return value

static func random(a: Dictionary, n: int) -> int:
	var x := int(a.rng)
	x = ((x ^ (x << 13)) ^ (x >> 17)) & 0xffffffff
	a.rng = (x ^ (x << 5)) & 0xffffffff
	return a.rng % maxi(1, n)

# ---------------------------------------------------------------- level flow

## Entry point. `level` is the ladder position the save already reached; the
## world seed makes every generated level reproducible.
static func start(a: Dictionary, level: int = 1) -> void:
	a.level = maxi(1, int(level))
	a.wave = 1
	a.stage = 1
	a.level_done = false
	a.level_done_for = 0.0
	a.hold_result = false
	a.combo_score = 0
	a.level_score_start = int(a.get("score", 0))
	a.chain = []
	a.chain_ids = []
	a.progress = 0.0
	a.marble = {}
	build_level(a, true)

## Rebuilds the marble state for `a.level`. Keeping this separate is what lets
## "next level" and "retry" share one path.
static func build_level(a: Dictionary, opening: bool = false, retained: Dictionary = {}) -> void:
	var world := int(a.get("world_seed", 0))
	var cfg := retained if not retained.is_empty() else Levels.config_for(int(a.level), world)
	a.marble_cfg = cfg
	a.marble = {
		"track": str(cfg.get("template", "")), "beads": [], "speed": 14.0, "colors": 4, "pending": 0,
		"freeze": 0.0, "retro": 0.0, "retro_left": 0.0, "settle": 0.0, "queue": [],
		"danger": 0.0, "warned": false, "tint": 0, "special_cd": 0.0, "clock": 0.0,
		"absorb": 0.0, "impact": 0.0, "shots_since": 0, "retry": -1,
		"entry": 0.0, "entry_speed": 0.0, "entry_target": 0.0, "entry_queue": [],
		"move_speed": 0.0, "mag_charge": 0.0, "mag_gap": -1, "streak": 0,
		"wild_loaded": false, "berry": {}, "berry_cd": 9.0, "total_wave_beads": 16
	}
	a.marble.length = float(cfg.get("length", 800.0))
	a.shot = {}
	a.combo = 0
	a.combo_score = 0
	a.misses = 0
	a.aim_angle = -PI * 0.5
	a.aim_target = -PI * 0.5
	a.stage = 1
	a.wave = 1
	a.level_done = false
	a.level_done_for = 0.0
	a.hold_result = false
	a.level_score_start = int(a.get("score", 0))
	a.ended = false
	a.won = false
	a.stage_wait = 0.0
	a.end_for = 0.0
	a.ready_for = 1.25
	a.feedback = ""
	a.feedback_for = 0.0
	board(a)
	emit(a, "level", Vector2(240, 178), 0, int(a.level))

## A cleared level waits for the player instead of ending the round, so the
## result panel can offer "next level" without paying out twice.
static func next_level(a: Dictionary) -> bool:
	if not a.get("level_done", false) or a.ended or int(a.level) >= Limits.STAGE:
		return false
	a.level = int(a.level) + 1
	build_level(a)
	return true

static func retry_level(a: Dictionary) -> bool:
	if a.get("level_done", false):
		return false
	a.score = int(a.get("level_score_start", 0))
	a.economy_attempt = int(a.get("economy_attempt", 1)) + 1
	Registry.retry(a)
	# A saved gen-1 attempt must retry its own map. Winning it enters the new catalogue.
	var saved := level_config(a)
	var keep := int(saved.get("gen", 0)) == 1 and int(saved.get("level", 0)) == int(a.level) and Levels.valid(saved)
	build_level(a, false, saved if keep else {})
	return true

## Used when a save from the previous build still holds a live marble round.
static func adopt(a: Dictionary) -> void:
	var previous_level := maxi(1, int(a.get("stage", 1)))
	var score := int(a.get("score", 0))
	a.level = previous_level
	start(a, previous_level)
	a.score = score
	a.level_score_start = score

# ---------------------------------------------------------------- dealing

## Deal one wave. The colours are planned head-first, then handed to the spawn
## queue tail-first: the chain rolls out of the grotto bead by bead instead of
## appearing as a finished line, and the wave's own seed means a retry deals the
## exact same sequence.
static func board(a: Dictionary) -> void:
	var m: Dictionary = a.marble
	if m.is_empty():
		return
	var wave := wave_config(a)
	var total_waves := maxi(1, waves(a).size())
	a.stage = clampi(int(a.get("stage", 1)), 1, total_waves)
	a.wave = a.stage
	m.beads = []
	m.pending = 0
	m.freeze = 0.0
	m.retro = 0.0
	m.retro_left = 0.0
	m.settle = 0.0
	m.queue = []
	m.danger = 0.0
	m.warned = false
	m.speed = float(wave.get("speed", 14.0))
	m.colors = int(wave.get("colors", 4))
	m.tide = bool(wave.get("tide", false))
	m.pair_pct = int(wave.get("pair_pct", 80))
	m.clock = 0.0
	m.move_speed = 0.0
	m.retry = -1
	# Each wave draws from its own saved seed: a retry replays the same colours.
	a.rng = int(wave.get("seed", 0)) & 0xffffffff
	a.shot = {}
	a.combo = 0
	a.combo_score = 0
	var length := field_length(a)
	var head: float = length * float(wave.get("head", 0.30))
	var total := mini(MAX_BEADS, int(wave.get("beads", 16)))
	var kinds: Array = wave.get("kinds", [])
	var odds: float = float(wave.get("special", 0.0))
	# Plan the whole wave head-first so the pairing rule sees the real order.
	var plan := []
	var slots: Dictionary = wave.get("slots", {})
	for i in range(total):
		var color := pick_board_color(a, plan, m.colors)
		var special := int(slots.get(str(i), SPECIAL_NONE))
		if special != SPECIAL_NONE and i > 0 and (i < 2 or int(plan[i-1].color) != int(plan[i-2].color)):
			color = int(plan[i-1].color)
		if slots.is_empty() and not kinds.is_empty() and odds > 0.0 and i > 5 and i % 7 == 3 \
				and random(a, 100) < int(odds * 100.0):
			special = int(kinds[random(a, kinds.size())])
		plan.append({"color": color, "special": special})
	m.entry_queue = []
	for i in range(plan.size() - 1, -1, -1):
		m.entry_queue.append(plan[i])
	m.pending = plan.size()
	m.total_wave_beads = maxi(1, plan.size())
	m.mag_charge = 0.0
	m.mag_gap = -1
	m.mag_start_gap = 0.0
	m.kb_left = 0.0
	m.wild_id = 0
	m.berry = {}
	m.berry_cd = 8.5
	m.entry_target = head
	m.entry_speed = clampf(head / ENTRY_TIME, ENTRY_MIN, ENTRY_MAX)
	m.entry = 1.0 if total > 0 else 0.0
	if total > 0:
		# Load the colours of the beads that reach the muzzle first: the opening
		# shots always have something to aim at while the chain is rolling in.
		var tail_index := plan.size() - 1
		a.color = int(plan[tail_index].color)
		a.next = int(plan[maxi(0, tail_index - 1)].color)
		if a.next == a.color:
			for j in range(tail_index - 1, -1, -1):
				if int(plan[j].color) != int(a.color):
					a.next = int(plan[j].color)
					break
	else:
		a.color = pick_color(a)
		a.next = pick_color(a)
	# The first bead is at the mouth the moment the wave is dealt: a wave never
	# starts with an empty track.
	if m.pending > 0:
		spawn_tail(a)
	mirror(a)

## Boards are dealt in pairs, the way a real Zuma level is: every colour has a
## partner to aim at, so the last few beads never lock into singles.
static func pick_board_color(a: Dictionary, beads: Array, colors: int) -> int:
	var color := random(a, colors)
	if beads.size() >= 1:
		var last: Dictionary = beads[beads.size() - 1]
		var before: Dictionary = beads[beads.size() - 2] if beads.size() >= 2 else {}
		if beads.size() % 2 == 1 and last.color != before.get("color", -1) and random(a, 100) < int(a.marble.get("pair_pct", 80)):
			color = int(last.color)
		elif beads.size() >= 2 and last.color == color and before.color == color:
			color = (color + 1 + random(a, maxi(1, colors - 1))) % colors
	return color

static func mirror(a: Dictionary) -> void:
	var m: Dictionary = a.marble
	var colors := []
	var ids := []
	for bead in m.beads:
		bead.s = snap(float(bead.s))
		colors.append(int(bead.color))
		ids.append(int(bead.id))
	a.chain = colors
	a.chain_ids = ids
	a.progress = float(m.beads[0].s) if not m.beads.is_empty() else 0.0

static func active_colors(a: Dictionary) -> Array:
	var result := []
	for bead in a.marble.beads:
		if not bead.color in result:
			result.append(int(bead.color))
	if result.is_empty():
		for i in range(int(a.marble.colors)):
			result.append(i)
	return result

## A colour is "useful" when it already sits next to a friend: those make the
## board playable without handing the player a perfect solution every shot.
static func pick_color(a: Dictionary) -> int:
	var beads: Array = a.marble.beads
	if beads.is_empty():
		return random(a, int(a.marble.colors))
	# A marble that just formed a pair comes back: the player should never be
	# stranded without a colour that can finish the run they started.
	var retry: int = int(a.marble.get("retry", -1))
	if retry >= 0 and retry < int(a.marble.colors) and random(a, 3) < 2:
		a.marble.retry = -1
		return retry
	var useful := []
	for i in range(beads.size()):
		var color: int = beads[i].color
		var neighbour: bool = (i > 0 and beads[i - 1].color == color) \
			or (i + 1 < beads.size() and beads[i + 1].color == color)
		if neighbour and not color in useful:
			useful.append(color)
	if useful.is_empty() or random(a, 3) == 0:
		return active_colors(a)[random(a, active_colors(a).size())]
	return useful[random(a, useful.size())]

# ---------------------------------------------------------------- input

## Aim is a real angle, not a fresh vector every frame: the short path around
## ±180° is taken and a mouse resting near the pivot cannot flip the barrel.
static func aim_angle_at(a: Dictionary) -> float:
	var offset := Vector2(a.aim[0], a.aim[1]) - launcher(a)
	if offset.length() < AIM_DEADZONE:
		return float(a.get("aim_angle", -PI * 0.5))
	var direction := offset.normalized()
	if int(level_config(a).get("gen", 1)) < 2 and direction.y > -0.22:
		direction = Vector2(direction.x, -0.22).normalized()
	return direction.angle()

static func input(a: Dictionary, p: Vector2, fire: bool = false, swap: bool = false) -> bool:
	if a.paused or a.ended or a.get("level_done", false):
		return false
	a.aim = [clampf(p.x, 18.0, 462.0), clampf(p.y, 58.0, 334.0)]
	var target := aim_angle_at(a)
	if not a.has("aim_angle"):
		a.aim_angle = target
	a.aim_target = target
	if swap:
		var held: int = a.color
		a.color = a.next
		a.next = held
		emit(a, "swap", launcher(a))
		return true
	if not fire:
		return true
	if a.ready_for > 0.0 or a.stage_wait > 0.0 or not a.shot.is_empty() or a.cooldown > 0.0:
		return false
	# The shot leaves exactly along the barrel the player is looking at; the
	# smoothed angle is snapped here so a fast flick can never fire wide.
	a.aim_angle = target
	var direction := Vector2.from_angle(target)
	var origin := launcher(a) + direction * MUZZLE
	var flight_speed := SHOT_SPEED
	var is_wild: bool = bool(a.marble.get("wild_loaded", false))
	a.marble.wild_loaded = false
	a.shot = {"x": origin.x, "y": origin.y, "vx": direction.x * flight_speed,
		"vy": direction.y * flight_speed, "color": a.color, "special": SPECIAL_NONE,
		"wild": is_wild, "gap_crossed": false}
	a.shots += 1
	# Do NOT prematurely reset a.combo on fire — preserve in-flight magnetic chains!
	a.color = a.next
	a.next = pick_color(a)
	a.cooldown = 0.14
	emit(a, "shoot", origin, int(a.shot.color))
	return true

static func finish(a: Dictionary, won: bool) -> void:
	if a.ended:
		return
	a.ended = true
	a.won = won
	a.end_for = 1.15
	emit(a, "finish", Vector2(240, 190), 0, a.score)

## A failed level keeps the round alive so the panel can offer a retry.
static func fail(a: Dictionary) -> void:
	if a.ended:
		return
	a.ended = true
	a.won = false
	a.hold_result = true
	a.end_for = 1.15
	emit(a, "finish", Vector2(240, 190), 0, a.score)

static func clear_stage(a: Dictionary) -> void:
	if a.ended or a.stage_wait > 0.0 or a.get("level_done", false):
		return
	var count := maxi(1, waves(a).size())
	if int(a.stage) >= count:
		a.level_done = true
		if a.has("cleared_count"):
			a.cleared_count += 1
		a.level_done_for = 0.85
		a.combo = 0
		emit(a, "level_clear", Vector2(240, 178), 0, int(a.level))
	else:
		emit(a, "clear", Vector2(240, 178), 0, int(a.stage))
		a.stage_wait = 1.15
		a.feedback = "清空！第 %d 波" % (int(a.stage) + 1)
		a.feedback_for = 1.25

# ---------------------------------------------------------------- ticks

static func tick(a: Dictionary, dt: float) -> void:
	if a.paused:
		return
	if a.ended:
		a.end_for = maxf(0.0, a.end_for - dt)
		return
	if a.get("level_done", false):
		a.level_done_for = maxf(0.0, a.level_done_for - dt)
		return
	if a.ready_for > 0.0:
		# The wave rolls out of the grotto during the ready countdown, so the
		# chain is already moving when the player is allowed to shoot.
		a.ready_for = maxf(0.0, a.ready_for - dt)
		var leaving := maxf(0.0, dt)
		while leaving > 0.0 and not a.ended:
			var step := minf(leaving, 1.0 / 120.0)
			leaving -= step
			entry_step(a, step)
		return
	if a.stage_wait > 0.0:
		a.stage_wait = maxf(0.0, a.stage_wait - dt)
		if a.stage_wait <= 0.0:
			if int(a.stage) < waves(a).size():
				a.stage = int(a.stage) + 1
				a.wave = a.stage
				board(a)
				emit(a, "stage", Vector2(240, 178), 0, int(a.stage))
		return
	var remaining := maxf(0.0, dt)
	while remaining > 0.0 and not a.ended and a.stage_wait <= 0.0:
		var step := minf(remaining, 1.0 / 120.0)
		remaining -= step
		step_once(a, step)

static func step_once(a: Dictionary, step: float) -> void:
	var m: Dictionary = a.marble
	Limits.advance(a, step)
	a.cooldown = maxf(0.0, a.cooldown - step)
	a.feedback_for = maxf(0.0, a.feedback_for - step)
	m.clock += step
	m.absorb = maxf(0.0, m.absorb - step)
	m.impact = maxf(0.0, m.impact - step)
	if m.freeze > 0.0:
		m.freeze = maxf(0.0, m.freeze - step)
	turn_aim(a, step)
	tick_berry(a, step)
	move_shot(a, step)
	spawn_tail(a)
	pull_back(a, step)
	advance(a, step)
	settle(a, step)
	danger(a)

## Periodic Golden Dew Berry target floating in open meadow space for bonus score.
static func tick_berry(a: Dictionary, step: float) -> void:
	var m: Dictionary = a.marble
	if m.get("entry", 0.0) > 0.05 or m.beads.size() < 4:
		return
	var berry: Dictionary = m.get("berry", {})
	if not berry.is_empty():
		berry.ttl = float(berry.ttl) - step
		if float(berry.ttl) <= 0.0:
			m.berry = {}
			m.berry_cd = 12.0 + float(random(a, 5))
		return
	m.berry_cd = float(m.get("berry_cd", 10.0)) - step
	if float(m.berry_cd) > 0.0:
		return
	var data := track_data(a)
	var origin := launcher(a)
	var pts: PackedVector2Array = data.get("points", PackedVector2Array())
	if pts.size() < 6:
		m.berry_cd = 10.0
		return
	# Pick a clear spot well off the track and clear of the launcher.
	for attempt in range(8):
		var angle := TAU * float(random(a, 24)) / 24.0
		var dist := 98.0 + float(random(a, 62))
		var cand := origin + Vector2.from_angle(angle) * dist
		if not FIELD.grow(-28.0).has_point(cand):
			continue
		var near_s := Track.nearest(data, cand)
		if Track.point_at(data, near_s).distance_to(cand) >= 42.0:
			m.berry = {"x": snap(cand.x), "y": snap(cand.y), "ttl": 7.5}
			emit(a, "berry_spawn", cand, 3, 120)
			return
	m.berry_cd = 5.0

## Shortest-path easing towards the raw mouse angle. Small moves land inside a
## frame or two, a wide swing takes about 100 ms, and the barrel never spins
## the long way round.
static func turn_aim(a: Dictionary, step: float) -> void:
	var current: float = float(a.get("aim_angle", -PI * 0.5))
	var target: float = float(a.get("aim_target", current))
	var delta := wrapf(target - current, -PI, PI)
	if absf(delta) < 0.0005:
		a.aim_angle = target
		return
	a.aim_angle = wrapf(current + delta * (1.0 - exp(-AIM_TURN * step)), -PI, PI)

## Used by the ready countdown: only the grotto and the chain advance, no shot
## can be in flight and nothing can be matched yet.
static func entry_step(a: Dictionary, step: float) -> void:
	var m: Dictionary = a.marble
	if m.beads.is_empty() and m.pending <= 0:
		return
	m.clock += step
	spawn_tail(a)
	advance(a, step)

static func move_shot(a: Dictionary, step: float) -> void:
	if a.shot.is_empty():
		return
	var m: Dictionary = a.marble
	var data := track_data(a)
	var from := Vector2(a.shot.x, a.shot.y)
	var to := from + Vector2(a.shot.vx, a.shot.vy) * step
	# Check timed Golden Dew Berry bonus target (passes right through without consuming shot!)
	var berry: Dictionary = m.get("berry", {})
	if not berry.is_empty():
		var bpos := Vector2(float(berry.x), float(berry.y))
		if sweep(from, to, bpos, BERRY_RADIUS + SHOT_RADIUS) >= 0.0:
			m.berry = {}
			m.berry_cd = 13.0
			Registry.note_credit(a, 120)
			a.score = mini(Limits.SCORE, a.score + 120)
			emit(a, "berry_hit", bpos, 3, 120)
			emit(a, "score", bpos, 3, 120)
	var best := 2.0
	var hit_index := -1
	var beads: Array = m.beads
	# Track whether the shot threaded an open gap between disconnected chain segments (Gap-Shot!)
	if not bool(a.shot.get("gap_crossed", false)):
		var segs := group_bounds(beads)
		for g in range(1, segs.size()):
			var front_idx: int = segs[g - 1][1]
			var rear_idx: int = segs[g][0]
			var mid_s := (float(beads[front_idx].s) + float(beads[rear_idx].s)) * 0.5
			var gap_pt := Track.point_at(data, mid_s)
			if sweep(from, to, gap_pt, 24.0) >= 0.0:
				a.shot.gap_crossed = true
				break
	for i in range(beads.size()):
		var center := Track.point_at(data, beads[i].s)
		var t := sweep(from, to, center, BEAD_RADIUS + SHOT_RADIUS - 3.0)
		if t >= 0.0 and t < best:
			best = t
			hit_index = i
	if hit_index >= 0:
		var point := from.lerp(to, best)
		var is_wild: bool = bool(a.shot.get("wild", false))
		var insert_color: int = int(beads[hit_index].color) if is_wild else int(a.shot.color)
		var crossed_gap: bool = bool(a.shot.get("gap_crossed", false))
		insert(a, insert_index_for(a, hit_index, point), insert_color, point, crossed_gap, is_wild)
		a.shot = {}
		return
	if not FLIGHT_EXIT.has_point(to):
		m.streak = 0
		emit(a, "miss", Vector2(clampf(to.x, -20, 500), clampf(to.y, 28, 372)), a.shot.color)
		a.shot = {}
		return
	a.shot.x = to.x
	a.shot.y = to.y

## Which side of the bead was touched? Decided from the contact point against
## the track tangent, never from the array order alone.
static func insert_index_for(a: Dictionary, bead_index: int, point: Vector2) -> int:
	var data := track_data(a)
	var bead: Dictionary = a.marble.beads[bead_index]
	var center := Track.point_at(data, bead.s)
	var tangent := Track.tangent_at(data, bead.s)
	return bead_index if (point - center).dot(tangent) > 0.0 else bead_index + 1

## Analytic swept-circle test; a fast marble can never tunnel through a bead.
static func sweep(from: Vector2, to: Vector2, center: Vector2, radius: float) -> float:
	var delta := to - from
	var offset := from - center
	var a2 := delta.dot(delta)
	if a2 < 0.000001:
		return 0.0 if offset.length_squared() <= radius * radius else -1.0
	var b2 := 2.0 * offset.dot(delta)
	var c2 := offset.dot(offset) - radius * radius
	if c2 <= 0.0:
		return 0.0
	var disc := b2 * b2 - 4.0 * a2 * c2
	if disc < 0.0:
		return -1.0
	var t := (-b2 - sqrt(disc)) / (2.0 * a2)
	return t if t >= 0.0 and t <= 1.0 else -1.0

static func insert(a: Dictionary, index: int, color: int, from: Vector2 = Vector2.INF, gap_shot: bool = false, is_wild: bool = false) -> void:
	var m: Dictionary = a.marble
	var beads: Array = m.beads
	index = clampi(index, 0, beads.size())
	if from == Vector2.INF:
		from = Track.point_at(track_data(a), float(beads[mini(index, beads.size() - 1)].s) if not beads.is_empty() else 0.0)
	var s := 0.0
	if beads.is_empty():
		s = 0.0
	elif index == 0:
		s = float(beads[0].s) + PITCH
	elif index >= beads.size():
		s = float(beads[beads.size() - 1].s) - PITCH
	else:
		# Room comes from behind first. The head barely moves, otherwise every
		# shot would quietly push the chain towards the hollow.
		var front: float = beads[index - 1].s
		var back: float = beads[index].s
		var room := float(beads[beads.size() - 1].s)
		var back_shift := minf(PITCH, room)
		var front_shift := minf(2.0, PITCH - back_shift)
		s = front + front_shift - PITCH
		for i in range(index):
			beads[i].s = float(beads[i].s) + front_shift
		for i in range(index, beads.size()):
			beads[i].s = float(beads[i].s) - back_shift
		# A packed grotto leaves only one honest option: the head gives way.
		var deficit := PITCH - (back_shift + front_shift)
		if deficit > 0.0:
			for i in range(index):
				beads[i].s = float(beads[i].s) + deficit
			s += deficit
	var bead := {"id": next_id(a), "color": color, "s": maxf(0.0, s), "special": SPECIAL_NONE, "touching": false}
	beads.insert(index, bead)
	mirror(a)
	emit(a, "attach", from, color, index, [{"x": from.x, "y": from.y, "color": color, "id": bead.id}])
	m.settle = SETTLE
	m.queue = [bead.id]
	m.gap_pending = gap_shot
	m.wild_id = int(bead.id) if is_wild else 0
	m.impact = 0.16

static func spawn_tail(a: Dictionary) -> void:
	var m: Dictionary = a.marble
	var beads: Array = m.beads
	var queue: Array = m.get("entry_queue", [])
	if beads.is_empty():
		if m.pending > 0:
			var incoming := take_next(a, queue)
			beads.append({"id": next_id(a), "color": incoming.color, "s": 0.0,
				"special": incoming.special, "touching": false})
			m.pending -= 1
			mirror(a)
		return
	if m.pending <= 0:
		return
	var tail: float = beads[beads.size() - 1].s
	if tail - PITCH >= 0.0:
		var incoming := take_next(a, queue)
		beads.append({"id": next_id(a), "color": incoming.color, "s": tail - PITCH,
			"special": incoming.special, "touching": false})
		m.pending -= 1
		m.special_cd = maxf(0.0, m.special_cd - 1.0)
		mirror(a)

## A wave is dealt as a finished colour plan; the grotto hands it out one bead
## at a time. Anything spawned after the plan is drawn from the live board.
static func take_next(a: Dictionary, queue: Array) -> Dictionary:
	if not queue.is_empty():
		var spec: Variant = queue.pop_front()
		return {"color": int(spec.color), "special": int(spec.special)}
	var m: Dictionary = a.marble
	var wave := wave_config(a)
	var kinds: Array = wave.get("kinds", [])
	var special := SPECIAL_NONE
	if not kinds.is_empty() and float(wave.get("special", 0.0)) > 0.0 and m.special_cd <= 0.0 \
			and random(a, 100) < int(float(wave.special) * 100.0):
		special = int(kinds[random(a, kinds.size())])
		m.special_cd = 9.0
	return {"color": pick_color(a), "special": special}

static func pull_back(a: Dictionary, step: float) -> void:
	var m: Dictionary = a.marble
	if m.beads.is_empty():
		m.kb_left = 0.0
		return
	var beads: Array = m.beads
	var queue: Array = m.get("entry_queue", [])
	var moved := false
	if m.retro > 0.0:
		# True Zuma pullback: pull ALL beads back a full RETRO_DISTANCE even while the grotto is still feeding;
		# tail beads pushed past the grotto mouth tuck cleanly back into entry_queue & pending!
		var back: float = (RETRO_DISTANCE / RETRO_TIME) * step
		for bead in beads:
			bead.s = float(bead.s) - back
		while beads.size() > 1 and float(beads[beads.size() - 1].s) < -PITCH * 0.45:
			var tucked: Dictionary = beads.pop_back()
			queue.push_front({"color": int(tucked.color), "special": int(tucked.special)})
			m.pending = int(m.pending) + 1
		if not beads.is_empty() and float(beads[beads.size() - 1].s) < 0.0:
			var fix := -float(beads[beads.size() - 1].s)
			for bead in beads:
				bead.s = maxf(0.0, float(bead.s) + fix)
		m.entry_queue = queue
		m.retro = maxf(0.0, m.retro - step)
		moved = true
	var kb_left: float = float(m.get("kb_left", 0.0))
	if kb_left > 0.0:
		# Smooth chain-slam recoil: slides beads backward visibly; only tucks into grotto while wave still has pending beads.
		var kb_step: float = minf(kb_left, KNOCKBACK_SPEED * step)
		m.kb_left = maxf(0.0, kb_left - kb_step)
		for bead in beads:
			bead.s = float(bead.s) - kb_step
		while int(m.pending) > 0 and beads.size() > 1 and float(beads[beads.size() - 1].s) < -PITCH * 0.45:
			var tucked_kb: Dictionary = beads.pop_back()
			queue.push_front({"color": int(tucked_kb.color), "special": int(tucked_kb.special)})
			m.pending = int(m.pending) + 1
		if not beads.is_empty() and float(beads[beads.size() - 1].s) < 0.0:
			var fix_kb := -float(beads[beads.size() - 1].s)
			for bead in beads:
				bead.s = maxf(0.0, float(bead.s) + fix_kb)
			m.kb_left = 0.0
		m.entry_queue = queue
		moved = true
	if moved:
		mirror(a)

static func advance(a: Dictionary, step: float) -> void:
	var m: Dictionary = a.marble
	var beads: Array = m.beads
	if beads.is_empty():
		if m.pending <= 0:
			clear_stage(a)
		m.move_speed = 0.0
		return
	# A fresh wave rolls in fast and eases back to its level speed once the head
	# reaches the dealt position. Freeze wins over the entry boost.
	var speed: float = 0.0
	if m.freeze <= 0.0 and m.retro <= 0.0 and float(m.get("kb_left", 0.0)) <= 0.0:
		var normal: float = float(m.speed)
		if bool(m.get("tide", false)):
			# A visible change of pace, with a long quiet interval for planning.
			normal *= 1.30 if fmod(float(m.clock), 7.0) > 4.5 else 0.84
		var entry: float = float(m.get("entry", 0.0))
		if entry > 0.0:
			if float(beads[0].s) >= float(m.get("entry_target", 0.0)) or m.pending <= 0:
				m.entry = maxf(0.0, entry - step / ENTRY_FADE)
				entry = float(m.entry)
			speed = lerpf(normal, float(m.get("entry_speed", normal)), smoothstep(0.0, 1.0, entry))
		else:
			speed = normal
	m.move_speed = speed
	var groups := group_bounds(beads)
	if groups.size() == 1:
		# Single continuous chain advances normally.
		m.mag_charge = 0.0
		m.mag_gap = -1
		m.mag_start_gap = 0.0
		if speed > 0.0:
			for i in range(groups[0][0], groups[0][1] + 1):
				beads[i].s = float(beads[i].s) + speed * step
	else:
		# TRUE DUAL-STATE ZUMA GAP PHYSICS:
		# 1. Matching colors across a gap -> clear magnetic lock-on charge, then FRONT accelerates BACKWARD
		#    to collide into the rear segment so the player clearly watches the magnetic rollback!
		# 2. Non-matching colors across a gap -> FRONT eases while the rear segment steadily catches up.
		var active_mag := -1
		for g in range(1, groups.size()):
			var rear_start: int = groups[g][0]
			var front_end: int = groups[g - 1][1]
			var gap: float = float(beads[front_end].s) - float(beads[rear_start].s) - PITCH
			if gap <= 0.0001:
				continue
			if int(beads[front_end].color) == int(beads[rear_start].color):
				active_mag = g
				if int(m.get("mag_gap", -1)) != g:
					m.mag_gap = g
					m.mag_start_gap = gap
					m.mag_charge = MAG_CHAIN_CHARGE_TIME if a.combo >= 2 else MAG_CHARGE_TIME
					var mp := Track.point_at(track_data(a), (float(beads[front_end].s) + float(beads[rear_start].s)) * 0.5)
					emit(a, "mag_pull", mp, int(beads[rear_start].color), g)
				if float(m.get("mag_charge", 0.0)) > 0.0:
					m.mag_charge = maxf(0.0, float(m.mag_charge) - step)
				else:
					# Accelerating inverse-square magnetic pullback: starts deliberate & readable, snaps home with punch!
					var start_gap: float = maxf(PITCH * 2.0, float(m.get("mag_start_gap", gap)))
					var progress: float = clampf(1.0 - gap / start_gap, 0.0, 1.0)
					var pull_speed: float = lerpf(MAG_CHAIN_PULL_MIN, MAG_CHAIN_PULL_MAX, progress * progress) if a.combo >= 2 \
						else lerpf(MAG_PULL_MIN, MAG_PULL_MAX, progress * progress)
					var pull_step := minf(gap, pull_speed * step)
					for fg in range(0, g):
						for i in range(groups[fg][0], groups[fg][1] + 1):
							beads[i].s = maxf(0.0, float(beads[i].s) - pull_step)
			else:
				# Non-matching gap: front eases to a slow crawl (unless pulled by burrow suction near the mouth),
				# giving breathing room & a Gap-Shot window while the rear catches up smoothly.
				if m.freeze <= 0.0 and m.retro <= 0.0 and float(m.get("kb_left", 0.0)) <= 0.0:
					var front_rate := 1.0 if float(beads[0].s) >= float(m.length) * 0.90 else 0.28
					var front_move := speed * front_rate * step
					if front_move > 0.0:
						for fg in range(0, g):
							for i in range(groups[fg][0], groups[fg][1] + 1):
								beads[i].s = float(beads[i].s) + front_move
					var catch_speed := maxf(maxf(speed * 2.8, float(m.speed) * 2.8), 120.0)
					var move := minf(gap + front_move, catch_speed * step)
					for i in range(rear_start, groups[g][1] + 1):
						beads[i].s = float(beads[i].s) + move
		if active_mag < 0:
			m.mag_gap = -1
			m.mag_charge = 0.0
			m.mag_start_gap = 0.0
	# Contact is judged on the seam we already know, not on a freshly rebuilt
	# group list: a fast magnetic pull can close the last pixel inside one step.
	for g in range(1, groups.size()):
		var start: int = groups[g][0]
		var gap: float = float(beads[start - 1].s) - float(beads[start].s) - PITCH
		if gap > 0.9:
			beads[start].touching = false
			continue
		if beads[start].touching:
			continue
		var point := Track.point_at(track_data(a), beads[start].s)
		var same_color: bool = int(beads[start - 1].color) == int(beads[start].color)
		m.absorb = 0.24
		emit(a, "merge", point, int(beads[start].color), 2 if same_color else 1)
		if match_at(a, start):
			# Reward magnetic chain slams with smooth, visible knockback recoil!
			if a.combo >= 2 and not m.beads.is_empty():
				m.kb_left = maxf(float(m.get("kb_left", 0.0)), CHAIN_KNOCKBACK * float(mini(a.combo, 3)))
		if a.ended or a.stage_wait > 0.0 or a.get("level_done", false):
			return
		if beads.size() > start:
			beads[start].touching = true
		break
	if beads.is_empty():
		a.progress = 0.0
		return
	for bead in beads:
		bead.s = snap(float(bead.s))
	if float(beads[0].s) >= float(m.length):
		beads[0].s = float(m.length)
		a.progress = float(m.length)
		emit(a, "hurt", Vector2(240, 200), 0, 0)
		fail(a)
		return
	a.progress = snap(float(beads[0].s))

static func group_bounds(beads: Array) -> Array:
	var groups := []
	var start := 0
	for i in range(1, beads.size()):
		if float(beads[i - 1].s) - float(beads[i].s) > PITCH + 0.6:
			groups.append([start, i - 1])
			start = i
	groups.append([start, beads.size() - 1])
	return groups

static func match_at(a: Dictionary, index: int, min_run: int = 3) -> bool:
	var beads: Array = a.marble.beads
	if index < 0 or index >= beads.size():
		return false
	var color: int = beads[index].color
	var lo := index
	var hi := index
	while lo > 0 and beads[lo - 1].color == color:
		lo -= 1
	while hi + 1 < beads.size() and beads[hi + 1].color == color:
		hi += 1
	if hi - lo + 1 < min_run:
		return false
	clear_run(a, lo, hi)
	return true

static func clear_run(a: Dictionary, lo: int, hi: int) -> void:
	var m: Dictionary = a.marble
	var data := track_data(a)
	var beads: Array = m.beads
	# Collect ALL indices to remove: contiguous matched run + physical 76px cross-loop bomb radius
	# (plus chain-chaining any secondary bombs caught in the blast!)
	var remove_set := {}
	var bomb_centers: Array[Vector2] = []
	for i in range(lo, hi + 1):
		remove_set[i] = true
		if int(beads[i].special) == SPECIAL_BOMB:
			bomb_centers.append(Track.point_at(data, float(beads[i].s)))
			for j in range(maxi(0, lo - BOMB_REACH), mini(beads.size(), hi + BOMB_REACH + 1)):
				remove_set[j] = true
	var bomb := not bomb_centers.is_empty()
	var cursor := 0
	while cursor < bomb_centers.size():
		var bc: Vector2 = bomb_centers[cursor]
		cursor += 1
		for idx in range(beads.size()):
			if remove_set.has(idx):
				continue
			var pos := Track.point_at(data, float(beads[idx].s))
			if pos.distance_to(bc) <= BOMB_WORLD_RADIUS:
				remove_set[idx] = true
				if int(beads[idx].special) == SPECIAL_BOMB:
					bomb_centers.append(pos)
	var sorted_idx: Array = remove_set.keys()
	sorted_idx.sort()
	var balls := []
	var specials := {}
	for idx in sorted_idx:
		var b_item: Dictionary = beads[int(idx)]
		var point := Track.point_at(data, float(b_item.s))
		var sp: int = int(b_item.special)
		balls.append({"x": point.x, "y": point.y, "color": int(b_item.color), "special": sp})
		if sp != SPECIAL_NONE:
			specials[sp] = true
	var count := sorted_idx.size()
	var mid_idx: int = int(sorted_idx[count >> 1])
	var center := Track.point_at(data, float(beads[mid_idx].s))
	var color: int = int(beads[lo].color)
	var depth: int = a.combo + 1
	a.combo = depth
	a.best_combo = maxi(a.best_combo, depth)
	var points := int(round(float(count * 10) * (1.0 + 0.5 * float(mini(depth - 1, 6)))))
	a.combo_score = int(a.get("combo_score", 0)) + points
	emit(a, "pop", center, color, count, balls)
	if depth >= 2:
		emit(a, "chain", center, color, depth)
	if bomb:
		emit(a, "bomb", center, color, count)
	for k in range(sorted_idx.size() - 1, -1, -1):
		beads.remove_at(int(sorted_idx[k]))
	Registry.note_credit(a, points)
	a.score = mini(Limits.SCORE, a.score + points)
	emit(a, "score", center, color, points)
	mirror(a)
	# Activate EVERY special caught in the pop/blast (no more overwriting!)
	if specials.has(SPECIAL_FREEZE):
		m.freeze = FREEZE_TIME
		emit(a, "freeze", center, color)
	if specials.has(SPECIAL_RETRO):
		m.retro = RETRO_TIME
		emit(a, "retro", center, color)
	if beads.is_empty() and m.pending <= 0:
		clear_stage(a)

static func settle(a: Dictionary, step: float) -> void:
	var m: Dictionary = a.marble
	if m.settle <= 0.0:
		return
	m.settle = maxf(0.0, m.settle - step)
	if m.settle > 0.0:
		return
	var queue: Array = m.queue
	var gap_bonus: bool = bool(m.get("gap_pending", false))
	var wild_id: int = int(m.get("wild_id", 0))
	m.queue = []
	m.gap_pending = false
	m.wild_id = 0
	var matched := false
	for id in queue:
		var index := find_bead(a, id)
		if index >= 0:
			var beads_now: Array = a.marble.beads
			var is_wild_bead: bool = (int(id) == wild_id and wild_id > 0)
			if is_wild_bead and beads_now.size() >= 2:
				# Morning Dew Rainbow Bead: pick whichever adjacent color gives the largest run, and pop even a pair (>=2)!
				var best_color: int = int(beads_now[index].color)
				var best_len := 1
				for cand_idx: int in [index - 1, index + 1]:
					if cand_idx < 0 or cand_idx >= beads_now.size():
						continue
					var cand_color: int = int(beads_now[cand_idx].color)
					var run_len := 1
					var li := index - 1
					while li >= 0 and int(beads_now[li].color) == cand_color:
						run_len += 1
						li -= 1
					var ri := index + 1
					while ri < beads_now.size() and int(beads_now[ri].color) == cand_color:
						run_len += 1
						ri += 1
					if run_len > best_len:
						best_len = run_len
						best_color = cand_color
				beads_now[index].color = best_color
			var color: int = int(beads_now[index].color)
			if match_at(a, index, 2 if is_wild_bead else 3):
				matched = true
			else:
				m.retry = color
	if matched:
		m.streak = int(m.get("streak", 0)) + 1
		if gap_bonus:
			var gpos := launcher(a) + Vector2(0, -34.0)
			Registry.note_credit(a, 60)
			a.score = mini(Limits.SCORE, a.score + 60)
			emit(a, "gap_shot", gpos, 3, 60)
			emit(a, "score", gpos, 3, 60)
		if int(m.streak) >= RAINBOW_STREAK and not bool(m.get("wild_loaded", false)):
			m.streak = 0
			m.wild_loaded = true
			emit(a, "rainbow_ready", launcher(a), 3, 0)
	else:
		m.streak = 0
		a.combo = 0
		a.combo_score = 0

static func find_bead(a: Dictionary, id: int) -> int:
	var beads: Array = a.marble.beads
	for i in range(beads.size()):
		if int(beads[i].id) == id:
			return i
	return -1

static func danger(a: Dictionary) -> void:
	var m: Dictionary = a.marble
	var beads: Array = m.beads
	if beads.is_empty():
		return
	var ratio: float = float(beads[0].s) / maxf(1.0, float(m.length))
	m.danger = ratio
	if ratio >= 0.86 and not m.warned:
		m.warned = true
		emit(a, "warn", Track.point_at(track_data(a), beads[0].s), 0, int(ratio * 100.0))
	elif ratio < 0.80:
		m.warned = false

## Aim preview: the guide stops at the first bead the marble would touch. It is
## cast from the same muzzle and angle the shot will use, so the dots, the
## barrel and the marble can never disagree.
static func preview(a: Dictionary) -> Dictionary:
	var data := track_data(a)
	var direction := Vector2.from_angle(float(a.get("aim_angle", -PI * 0.5)))
	var origin := launcher(a) + direction * MUZZLE
	var far := origin + direction * 560.0
	var limit := 1.0
	var bounds := FIELD.grow(8.0)
	for axis in range(2):
		if absf(direction[axis]) > 0.0001:
			var edge: float = bounds.end[axis] if direction[axis] > 0.0 else bounds.position[axis]
			limit = minf(limit, (edge - origin[axis]) / (560.0 * direction[axis]))
	var index := -2
	var beads: Array = a.marble.beads
	for i in range(beads.size()):
		var center := Track.point_at(data, float(beads[i].s))
		var hit := sweep(origin, far, center, BEAD_RADIUS + SHOT_RADIUS - 3.0)
		if hit >= 0.0 and hit < limit:
			limit = hit
			index = i
	return {"point": origin.lerp(far, limit), "index": index}

# ---------------------------------------------------------------- validation

static func valid(a: Dictionary) -> bool:
	if not a.get("marble") is Dictionary:
		return false
	var m: Dictionary = a.marble
	if not m.get("beads") is Array or m.beads.size() > MAX_BEADS:
		return false
	if not finite(m.get("speed"), 4.0, 60.0) or not integer(m.get("colors"), 2, 6):
		return false
	if not integer(m.get("pending"), 0, 200) or not finite(m.get("freeze"), 0.0, FREEZE_TIME):
		return false
	if not finite(m.get("settle"), 0.0, SETTLE + 0.01) or not finite(m.get("retro"), 0.0, RETRO_TIME):
		return false
	if not integer(m.get("retry", -1), -1, 5) or not finite(m.get("danger"), 0.0, 1.2) \
			or not m.get("queue") is Array or m.queue.size() > 4:
		return false
	if not finite(m.get("length"), 200.0, 4000.0):
		return false
	# Entry bookkeeping is derived state, but a corrupt queue would spawn beads
	# in a colour the palette does not own.
	var queue: Variant = m.get("entry_queue", [])
	if not queue is Array or queue.size() > MAX_BEADS:
		return false
	for spec in queue:
		if not spec is Dictionary or not integer(spec.get("color"), 0, int(m.colors) - 1) \
				or not integer(spec.get("special"), 0, 3):
			return false
	var ids := []
	for bead in m.beads:
		if not bead is Dictionary:
			return false
		if not integer(bead.get("id"), 1, a.next_id - 1) or int(bead.id) in ids:
			return false
		if not integer(bead.get("color"), 0, int(m.colors) - 1):
			return false
		if not integer(bead.get("special"), 0, 3):
			return false
		if not finite(bead.get("s"), 0.0, float(m.length) + 0.5):
			return false
		ids.append(int(bead.id))
	if not a.get("chain") is Array or a.chain.size() != m.beads.size():
		return false
	if not a.get("chain_ids") is Array or a.chain_ids.size() != m.beads.size():
		return false
	if not finite(a.get("progress"), 0.0, float(m.length) + 0.5):
		return false
	# Level fields are optional so a round saved by the previous build still
	# validates; it is adopted into the ladder the next time it ticks.
	if not a.has("marble_cfg"):
		return true
	if not Levels.valid(a.marble_cfg):
		return false
	if not integer(a.get("level"), 1, Limits.STAGE) or not integer(a.get("stage"), 1, 4):
		return false
	if not integer(a.get("world_seed", 0), 0, 2147483647):
		return false
	if not finite(a.get("level_score_start", 0), 0, Limits.SCORE) or not a.get("level_done") is bool:
		return false
	if not finite(a.get("combo_score", 0), 0, 999999):
		return false
	if not finite(a.get("level_done_for", 0.0), 0.0, 2.0) or not a.get("hold_result", false) is bool:
		return false
	return true

static func finite(value: Variant, lo: float, hi: float) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= lo and value <= hi

static func integer(value: Variant, lo: int, hi: int) -> bool:
	return finite(value, lo, hi) and value == int(value)
