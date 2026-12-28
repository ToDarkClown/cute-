extends RefCounted
## 接种子「丰收果园」规则层。一次 tick 只推进固定小步长，判定与表现完全分离：
## 这里只改分数、连击、能量、种子位置，并发出带序号的事件；表现层只回放事件。
##
## 生成不是纯随机：按阶段权重抽「阵型」，同一片接取区不会同时要求两种颜色，
## 荆棘也和同色种子保持安全距离，保证每个阵型都可达。

const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")

const EVENTS := ["catch", "gold", "hurt", "miss", "combo", "harvest", "harvest_warn",
	"harvest_end", "energy", "stage", "finale", "finish", "perfect", "near_miss"]

const STEP := 1.0 / 120.0
const MAX_SEEDS := 40
const MAX_QUEUE := 16
## 同帧可接取冲突判定的时间/横向容差。
const ARRIVE_TOL := 0.26
const LANE_TOL := 78.0
const THORN_TOL := 64.0

## 落点候选偏移。分流/荆棘用更窄的偏移，保证阵型不会被「避让」挪散。
const PLACE_OFFSETS := [0.0, 130.0, -150.0, 86.0, -94.0, 200.0, -206.0, 280.0, -286.0]
const FORK_OFFSETS := [0.0, -26.0, 26.0, -58.0, 58.0, -96.0, 96.0]
const FORK_OFFSETS_R := [0.0, 26.0, -26.0, 58.0, -58.0, 96.0, -96.0]
const THORN_OFFSETS := [0.0, -30.0, 30.0, -64.0, 64.0, -104.0, 104.0, -150.0, 150.0]

# ---------------------------------------------------------------- lifecycle

static func start(a: Dictionary) -> void:
	a.pet_x = 240.0
	a.seeds = []
	a.queue = []
	a.spawn_in = 0.6
	a.spawn = 0
	a.catches = 0
	a.goldens = 0
	a.harvests = 0
	a.energy = 0.0
	a.combo = 0
	a.best_combo = 0
	a.color = 0
	a.stage = 1
	a.ready_for = 2.6
	a.switch_age = 9.0
	a.finale_done = false
	a.finale = false
	a.wind_dir = 1.0
	a.wind_in = 6.0
	a.harvest = {"phase": 0, "t": 0.0, "count": 0, "extra": 0, "warned": false, "final": false}

static func input(a: Dictionary, p: Vector2, fire: bool = false, swap: bool = false) -> bool:
	if a.paused or a.ended:
		return false
	a.pet_x = clampf(p.x, C.PET_MIN, C.PET_MAX)
	if fire or swap:
		# 颜色切换立即生效，表现层的过渡动画只负责视觉，不参与判定。
		a.color = 1 - int(a.color)
		a.switch_age = 0.0
	return true

static func tick(a: Dictionary, dt: float) -> void:
	if a.paused:
		return
	if a.ended:
		a.end_for = maxf(0.0, a.end_for - maxf(0.0, dt))
		return
	if a.ready_for > 0.0:
		a.ready_for = maxf(0.0, a.ready_for - maxf(0.0, dt))
		a.feedback_for = maxf(0.0, a.feedback_for - maxf(0.0, dt))
		return
	if a.stage_wait > 0.0:
		a.stage_wait = maxf(0.0, a.stage_wait - maxf(0.0, dt))
	var remaining := maxf(0.0, minf(maxf(0.0, dt), a.duration - a.elapsed))
	# 长帧（切窗口、拖拽、读档）一次最多推进整段剩余时间，不做 2 秒截断。
	var guard: int = mini(14000, int(ceil(remaining / STEP)) + 4)
	while remaining > 0.0 and not a.ended and guard > 0:
		guard -= 1
		var step: float = minf(remaining, STEP)
		remaining -= step
		advance(a, step)
	if a.elapsed >= a.duration - 0.00001 and not a.ended:
		a.elapsed = a.duration
		finish(a, true)

static func finish(a: Dictionary, won: bool) -> void:
	if a.ended:
		return
	a.ended = true
	a.won = won
	a.end_for = 1.1
	# 结束后场上残留的种子不再参与任何判定。
	a.seeds = []
	a.queue = []
	a.harvest = {"phase": 0, "t": 0.0, "count": int(a.harvest.get("count", 0)),
		"extra": int(a.harvest.get("extra", 0)), "warned": false, "final": bool(a.harvest.get("final", false))}
	var best: int = maxi(a.best_combo, a.combo)
	a.best_combo = best
	_emit(a, "finish", Vector2(240, 180), 0, a.score)

# ---------------------------------------------------------------- one step

static func advance(a: Dictionary, h: float) -> void:
	a.elapsed = minf(a.duration, a.elapsed + h)
	a.feedback_for = maxf(0.0, a.feedback_for - h)
	a.cooldown = maxf(0.0, a.cooldown - h)
	if a.has("switch_age"):
		a.switch_age = minf(9.0, float(a.switch_age) + h)
	_wind_step(a, h)
	_harvest_step(a, h)
	_finale_step(a)
	_spawn_step(a, h)
	_move_seeds(a, h)
	var stage: int = C.stage_at(a.elapsed)
	if stage != int(a.stage):
		a.stage = stage
		_emit(a, "stage", Vector2(240, 176), 0, stage)
		a.feedback = "%s · %s" % [C.level_name(stage), C.stage(stage).hint]
		a.feedback_for = 1.2

static func _wind_step(a: Dictionary, h: float) -> void:
	a.wind_in = float(a.wind_in) - h
	if float(a.wind_in) <= 0.0:
		a.wind_in = 5.2 + 2.4 * _roll_f(a)
		if _roll(a) < 0.5:
			a.wind_dir = -float(a.wind_dir)

# ---------------------------------------------------------------- harvest

static func harvest_phase(a: Dictionary) -> int:
	return int(a.get("harvest", {}).get("phase", 0))

static func harvest_active(a: Dictionary) -> bool:
	var phase := harvest_phase(a)
	return phase == 1 or phase == 2

static func harvest_final(a: Dictionary) -> bool:
	return bool(a.get("harvest", {}).get("final", false))

static func harvest_duration(a: Dictionary) -> float:
	return C.FINALE_SECONDS if harvest_final(a) else C.HARVEST_DURATION

static func harvest_left(a: Dictionary) -> float:
	if not harvest_active(a):
		return 0.0
	return maxf(0.0, harvest_duration(a) - float(a.harvest.t))

static func _harvest_step(a: Dictionary, h: float) -> void:
	var state: Dictionary = a.harvest
	var phase := int(state.phase)
	if phase == 0:
		return
	state.t = float(state.t) + h
	var span := harvest_duration(a)
	if phase == 1 and float(state.t) >= C.HARVEST_ENTER:
		state.phase = 2
		state.t = 0.0
	elif phase == 2:
		if not state.warned and float(state.t) >= span - C.HARVEST_WARN:
			state.warned = true
			_emit(a, "harvest_warn", Vector2(240, 180), 0, int(roundi(C.HARVEST_WARN * 10)))
		if float(state.t) >= span:
			state.phase = 3
			state.t = 0.0
			if not bool(state.final):
				_emit(a, "harvest_end", Vector2(240, 180), 0, int(state.count))
	elif phase == 3 and float(state.t) >= C.HARVEST_EXIT:
		state.phase = 0
		state.t = 0.0
		state.warned = false
		state.final = false
		a.finale = false

static func _finale_step(a: Dictionary) -> void:
	if bool(a.get("finale_done", false)):
		return
	if a.elapsed < C.FINALE_AT:
		return
	a.finale_done = true
	var running := harvest_phase(a) == 1 or harvest_phase(a) == 2
	if running:
		# 已经在丰收中：切换成终局丰收，时间重置到 10 秒，倍率不叠加。
		a.harvest.t = 0.0
		a.harvest.warned = false
		a.harvest.final = true
		a.harvest.phase = 2
	else:
		a.harvests = int(a.harvests) + 1
		a.energy = 0.0
		a.harvest = {"phase": 1, "t": 0.0, "count": 0, "extra": 0, "warned": false, "final": true}
		a.spawn_in = minf(float(a.spawn_in), 0.12)
	a.finale = true
	a.feedback = "终局丰收！最后 10 秒"
	a.feedback_for = 1.2
	_emit(a, "finale", Vector2(a.pet_x, C.BASKET_Y), 0, C.FINALE_SECONDS)

# ---------------------------------------------------------------- spawning

static func _spawn_step(a: Dictionary, h: float) -> void:
	var queue: Array = a.queue
	if not queue.is_empty():
		var keep: Array = []
		for entry in queue:
			entry.t = maxf(0.0, float(entry.t) - h)
			if float(entry.t) <= 0.00001:
				if a.seeds.size() < MAX_SEEDS:
					_push_seed(a, entry)
			else:
				keep.append(entry)
		a.queue = keep
	if harvest_phase(a) == 3:
		return
	a.spawn_in = float(a.spawn_in) - h
	if float(a.spawn_in) > 0.0:
		return
	var hunting := harvest_active(a)
	var cap := 22 if hunting else 12
	if a.seeds.size() + a.queue.size() >= cap:
		a.spawn_in = 0.14
		return
	if not a.queue.is_empty():
		a.spawn_in = 0.10
		return
	var span := _build_plan(a)
	# 间隔 = 这一组落完 + 一段留白，终局丰收启用 FINALE_SPAWN_SCALE 进一步加密骤雨。
	a.spawn_in = maxf(0.16, span + C.spawn_gap(int(a.stage), hunting, harvest_final(a)))

## 把一组阵型写进待生成队列，返回这一组大概占用的秒数。
static func _build_plan(a: Dictionary) -> float:
	a.spawn = int(a.spawn) + 1
	if harvest_active(a):
		return _build_rain(a)
	var stage := int(a.stage)
	var plan_id := C.pick_plan(stage, _roll(a))
	if stage >= 2 and plan_id in ["single", "stream"] and _roll(a) < C.gold_chance(stage):
		plan_id = "goldline"
	elif stage >= 3 and plan_id in ["single", "stream", "alternate"] and _roll(a) < C.thorn_chance(stage):
		plan_id = "thorn"
	var data := C.plan(plan_id)
	var pending: Array = []
	var fall := C.fall_speed(stage, a.easy, false)
	var base := 88.0 + _roll_f(a) * 304.0
	var span := 0.0
	match str(data.builder):
		"lane":
			# 连珠 / 交替 / 波浪共用一条 builder：颜色在进循环前定死，
			# 交替才是真的「红绿红绿」，而不是每颗重抽一次的伪交替。
			var count := int(data.count)
			var lead := _plan_color(a, data)
			for i in range(count):
				var delay := float(i) * float(data.gap)
				var want := base + float(i) * float(data.step)
				var kind := lead if str(data.color) != "alternate" or i % 2 == 0 else 1 - lead
				var x := _place(a, pending, want, delay, kind, fall)
				_queue(a, pending, delay, kind, x, 0.0, float(data.sway), float(i) * 0.95, fall)
				span = maxf(span, delay)
		"fork":
			# 分流选择：左道同色连珠（保连击），右道两颗黄金（追分）。
			# 两条都标记为可选，没走的那一路静静落下，不判漏接、不断连击——这是选择，不是惩罚。
			var color := _plan_color(a, data)
			for i in range(int(data.count)):
				var delay := float(i) * float(data.gap)
				var x := _place(a, pending, 128.0, delay, color, fall, FORK_OFFSETS)
				_queue(a, pending, delay, color, x, 0.0, 0.0, 0.0, fall, true)
				span = maxf(span, delay)
			for i in range(2):
				var delay := 0.12 + float(i) * float(data.gap)
				var gx := _place(a, pending, 352.0, delay, C.Kind.GOLD, fall, FORK_OFFSETS_R)
				_queue(a, pending, delay, C.Kind.GOLD, gx, 0.0, 0.0, 0.0, fall, true)
				span = maxf(span, delay)
		"thorn":
			# 荆棘走中路，同色种子分列两侧：必须让开中间，但左右都能接。
			var color := _plan_color(a, data)
			# 先定荆棘的实际落点，再以它为基准往两侧排同色种子：
			# 这样无论荆棘被避让到哪，两侧永远留出 116px 的安全距离。
			var tx := _place(a, pending, 240.0, 0.0, C.Kind.THORN, fall, THORN_OFFSETS)
			_queue(a, pending, 0.0, C.Kind.THORN, tx, 0.0, 0.0, 0.0, fall)
			for i in range(int(data.count)):
				var delay := 0.32 + float(i) * float(data.gap)
				var side := -1.0 if i % 2 == 0 else 1.0
				var want := clampf(tx + side * 116.0, 62.0, 418.0)
				var x := _place(a, pending, want, delay, color, fall, [0.0, side * 16.0, -side * 16.0])
				_queue(a, pending, delay, color, x, 0.0, 0.0, 0.0, fall)
				span = maxf(span, delay)
		"goldline":
			# 黄金奖励波：一条竖线连落两颗，落得比普通种子慢，值得主动追过去。
			var lane := 80.0 + _roll_f(a) * 320.0
			for i in range(int(data.count)):
				var delay := float(i) * float(data.gap)
				var x := _place(a, pending, lane, delay, C.Kind.GOLD, fall)
				_queue(a, pending, delay, C.Kind.GOLD, x, 0.0, 0.0, 0.0, fall)
				span = maxf(span, delay)
		"fan":
			var lanes := [150.0, 240.0, 330.0]
			for i in range(int(data.count)):
				var delay := float(i) * float(data.gap)
				var kind := C.Kind.GOLD
				var x := _place(a, pending, float(lanes[i % lanes.size()]), delay, kind, fall)
				_queue(a, pending, delay, kind, x, 0.0, 0.0, 0.0, fall)
				span = maxf(span, delay)
		"rain":
			span = _build_rain(a)
		_:
			var kind := _pick_color(a)
			var x := _place(a, pending, base, 0.0, kind, fall)
			_queue(a, pending, 0.0, kind, x, 0.0, 0.0, 0.0, fall)
	return maxf(0.32, span)

## 丰收种子雨：大量彩虹种子成片落下，按比例混入高价值「金橡果王」，允许吸附与任意颜色。
static func _build_rain(a: Dictionary) -> float:
	var final := harvest_final(a)
	var count := 4 + int(_roll(a) * 3.0)
	if final:
		count += 2
	var span := 0.0
	var pattern := _rng(a, 3)
	var fall := C.fall_speed(int(a.stage), a.easy, true)
	# 连续种子雨的起点与倾角必须在循环外定好，避免每颗重随变成乱撒。
	var stream_x := 112.0 + _roll_f(a) * 256.0
	var stream_dir := 1.0 if stream_x < 240.0 else -1.0
	# 按比例混入「金橡果王」（+12 分），打破丰收期全是 2 分彩虹种的平淡感，同时保持稀缺惊喜感。
	var king_slot := -1
	if _roll(a) < (0.68 if final else 0.48):
		king_slot = 1 + _rng(a, maxi(1, count - 1))
	for i in range(count):
		var delay := float(i) * 0.15
		var x := 60.0 + _roll_f(a) * 360.0
		if pattern == 0:
			# 扇形：一次性铺开，像一网兜头浇下来
			x = 76.0 + float(i) * (328.0 / float(maxi(1, count - 1)))
			delay = float(i % 2) * 0.08
		elif pattern == 1:
			# 连续种子雨：同一条微斜的弧线上依次排队
			x = stream_x + float(i) * 14.0 * stream_dir
			delay = float(i) * 0.16
		var is_king := (i == king_slot)
		var kind := C.Kind.GOLD if is_king else C.Kind.RAINBOW
		_queue(a, [], delay, kind, clampf(x, 46.0, 434.0), 0.0, 14.0 if is_king else 26.0,
			float(i) * 1.3, fall, false, is_king)
		span = maxf(span, delay)
	return maxf(0.3, span)

static func _queue(a: Dictionary, pending: Array, delay: float, kind: int, x: float,
		vx: float, sway: float, phase: float, fall: float, opt: bool = false, king: bool = false) -> void:
	if a.queue.size() >= MAX_QUEUE:
		return
	# 风力作用在 vx 上，风向会缓慢改变，形成阶段三/四的横向压力。
	var wind := C.wind_strength(int(a.stage))
	var drift := vx
	if wind > 0.0 and kind != C.Kind.THORN and _roll(a) < 0.45:
		drift = clampf(float(a.wind_dir) * wind * (0.6 + _roll_f(a) * 0.7), -88.0, 88.0)
	var entry := {"t": maxf(0.0, delay), "kind": kind, "x": x, "vx": drift,
		"wave": sway, "phase": clampf(phase, 0.0, TAU), "opt": opt}
	if king:
		entry["king"] = true
	a.queue.append(entry)
	pending.append([x, kind, delay + (C.CATCH_TOP - C.SPAWN_Y) / maxf(60.0, fall * C.kind_speed(kind))])

static func _push_seed(a: Dictionary, entry: Dictionary) -> void:
	var kind := int(entry.kind)
	var seed := {"id": next_id(a), "x": float(entry.x), "y": C.SPAWN_Y,
		"fall": C.fall_speed(int(a.stage), a.easy, harvest_active(a)) * C.kind_speed(kind),
		"vx": float(entry.vx), "dvx": float(entry.vx),
		"wave": float(entry.wave), "phase": float(entry.phase),
		"kind": kind, "spin": (_roll_f(a) - 0.5) * 1.8, "t": 0.0,
		"opt": bool(entry.get("opt", false))}
	if bool(entry.get("king", false)):
		seed["king"] = true
	a.seeds.append(seed)

## 阵型配色：current 跟随篮子当前颜色（连珠顺滑），favored 才掷骰。
static func _plan_color(a: Dictionary, data: Dictionary) -> int:
	match str(data.color):
		"gold":
			return C.Kind.GOLD
		"rainbow":
			return C.Kind.RAINBOW
		"current":
			return int(a.color)
		_:
			return _pick_color(a)

static func _need(kind: int) -> int:
	if kind == C.Kind.THORN:
		return -2
	return C.required_color(kind)

## 在目标位置附近找一个不会和已有种子「同帧要求两种颜色」的落点。
static func _place(a: Dictionary, pending: Array, wanted: float, delay: float,
		kind: int, fall: float, offsets: Array = PLACE_OFFSETS) -> float:
	var speed := fall * C.kind_speed(kind)
	var arrival := delay + (C.CATCH_TOP - C.SPAWN_Y) / maxf(60.0, speed)
	var need := _need(kind)
	for offset in offsets:
		var x := clampf(wanted + float(offset), 44.0, 436.0)
		if _slot_ok(a, pending, x, arrival, need):
			return x
	return clampf(wanted, 44.0, 436.0)

static func _slot_ok(a: Dictionary, pending: Array, x: float, arrival: float, need: int) -> bool:
	for seed in a.seeds:
		var other := maxf(40.0, float(seed.fall))
		var when: float = (C.CATCH_TOP - float(seed.y)) / other
		if absf(when - arrival) < ARRIVE_TOL and _clash(need, int(seed.kind),
				absf(float(seed.x) - x) - _drift_allowance(seed)):
			return false
	for row in pending:
		if absf(float(row[2]) - arrival) < ARRIVE_TOL and _clash(need, int(row[1]), absf(float(row[0]) - x)):
			return false
	return true

## 会横飘的种子（风、波浪）到位时间点的 x 和当前 x 可能差几十像素，
## 判定安全距离时先把这段漂移扣掉，否则表面分开、落地时撞色。
static func _drift_allowance(seed: Dictionary) -> float:
	return absf(float(seed.vx)) * 1.7 + absf(float(seed.wave)) * 0.8

static func _clash(need_a: int, kind_b: int, distance: float) -> bool:
	var need_b := C.required_color(kind_b)
	if need_a == -2 or kind_b == C.Kind.THORN:
		return distance < THORN_TOL
	if need_a >= 0 and need_b >= 0 and need_a != need_b:
		return distance < LANE_TOL
	return false

# ---------------------------------------------------------------- motion

static func _move_seeds(a: Dictionary, h: float) -> void:
	var hunting := harvest_active(a)
	var final := harvest_final(a)
	var half := C.CATCH_HALF * (C.HARVEST_CATCH_SCALE if hunting else 1.0)
	if hunting and final:
		half = C.CATCH_HALF * C.FINALE_CATCH_SCALE
	if a.easy:
		half += C.EASY_HALF
	var magnet := C.HARVEST_MAGNET if hunting else 0.0
	var pull_cap := C.HARVEST_PULL * (1.22 if final else 1.0)
	for i in range(a.seeds.size() - 1, -1, -1):
		var seed: Dictionary = a.seeds[i]
		seed.t = float(seed.t) + h
		var kind := int(seed.kind)
		var required := C.required_color(kind)
		# 70ms 后置宽限缓冲：错色种子刚碰篮口时若在 0.07s 内补按切色，立刻挽救并触发妙手！
		if float(seed.get("grace", 0.0)) > 0.0:
			if hunting or required < 0 or required == int(a.color):
				a.seeds.remove_at(i)
				_collect(a, seed, Vector2(seed.x, C.BASKET_Y - 6.0), true)
				continue
			var next_grace := maxf(0.0, float(seed.grace) - h)
			seed.grace = next_grace
			seed.y = minf(C.CATCH_BOTTOM - 1.0, float(seed.y) + float(seed.fall) * 0.25 * h)
			if next_grace <= 0.00001:
				a.seeds.remove_at(i)
				_collect(a, seed, Vector2(seed.x, C.BASKET_Y - 6.0), false)
			continue
		var speed: float = float(seed.fall)
		seed.y = float(seed.y) + speed * h
		var drift: float = float(seed.vx)
		if float(seed.wave) > 0.0:
			drift += float(seed.wave) * sin(float(seed.t) * 2.6 + float(seed.phase))
		if magnet > 0.0 and kind != C.Kind.THORN and float(seed.y) > 168.0:
			var gap := float(a.pet_x) - float(seed.x)
			if absf(gap) < magnet:
				# 弹簧式横向加速，接入 C.HARVEST_PULL 控制拉动上限与响应加速度。
				var want := clampf(gap * 5.2, -pull_cap, pull_cap)
				seed.vx = move_toward(float(seed.vx), want, pull_cap * 4.5 * h)
				drift = float(seed.vx)
			else:
				# 离开吸附范围后缓慢回到风力给出的基准横向速度。
				seed.vx = move_toward(float(seed.vx), float(seed.get("dvx", 0.0)), 140.0 * h)
				drift = float(seed.vx)
		var next_x := float(seed.x) + drift * h
		# 夹持到 [38, 442]，确保阶段 3/4 刮风时绝不会把种子吹进左右物理不可达死角。
		if next_x < C.SEED_MIN_X:
			next_x = C.SEED_MIN_X
			if float(seed.vx) < 0.0:
				seed.vx = -float(seed.vx) * 0.25
		elif next_x > C.SEED_MAX_X:
			next_x = C.SEED_MAX_X
			if float(seed.vx) > 0.0:
				seed.vx = -float(seed.vx) * 0.25
		seed.x = next_x
		var dist := absf(float(seed.x) - float(a.pet_x))
		if float(seed.y) >= C.CATCH_TOP and float(seed.y) <= C.CATCH_BOTTOM and dist <= half:
			if required >= 0 and required != int(a.color) and not hunting:
				seed["grace"] = C.LATE_SWAP_GRACE
			else:
				a.seeds.remove_at(i)
				_collect(a, seed, Vector2(seed.x, C.BASKET_Y - 6.0), false)
		elif float(seed.y) > C.MISS_Y:
			a.seeds.remove_at(i)
			if kind != C.Kind.THORN:
				# 可选种子（分流阵型里没走的那一路）漏掉只做视觉，不判惩罚、不断连击。
				var optional := bool(seed.get("opt", false))
				if not optional:
					_break_combo(a, false)
				_emit(a, "miss", Vector2(seed.x, C.MISS_Y), kind, 0, {"opt": optional})
		elif kind == C.Kind.THORN and not bool(seed.get("grazed", false)) \
				and float(seed.y) >= C.CATCH_TOP + 6.0 and float(seed.y) <= C.MISS_Y \
				and dist > half and dist >= C.NEAR_MISS_MIN and dist <= C.NEAR_MISS_MAX:
			# 灵巧擦刺 Near-Miss：贴近荆棘边缘灵巧躲过，奖励 +1 分与微风弧光。
			seed["grazed"] = true
			a.score = mini(10000, int(a.score) + C.NEAR_MISS_BONUS)
			_emit(a, "near_miss", Vector2((float(seed.x) + float(a.pet_x)) * 0.5, C.BASKET_Y - 12.0),
				C.Kind.THORN, C.NEAR_MISS_BONUS)

static func _collect(a: Dictionary, seed: Dictionary, p: Vector2, late_saved: bool = false) -> void:
	var kind := int(seed.kind)
	var is_king := bool(seed.get("king", false))
	var extra := {"vx": float(seed.vx), "vy": float(seed.fall), "spin": float(seed.spin)}
	if is_king:
		extra["king"] = true
	if kind == C.Kind.THORN:
		a.score = maxi(-999, int(a.score) + C.THORN_PENALTY)
		_break_combo(a, true)
		_emit(a, "hurt", p, C.Kind.THORN, C.THORN_PENALTY, extra)
		return
	var required := C.required_color(kind)
	var hunting := harvest_active(a)
	if required >= 0 and required != int(a.color) and not hunting:
		a.score = maxi(-999, int(a.score) + C.WRONG_COLOR_PENALTY)
		_break_combo(a, false)
		_emit(a, "hurt", p, kind, C.WRONG_COLOR_PENALTY, extra)
		return
	var streak := int(a.combo)
	var multiplier: int = C.HARVEST_MULTIPLIER if hunting else 1
	var bonus: int = C.combo_bonus(streak)
	var perfect := false
	if required >= 0 and not hunting and (late_saved or float(a.get("switch_age", 9.0)) <= C.PERFECT_WINDOW):
		perfect = true
		a.switch_age = 9.0
		extra["perfect"] = true
	var base_points: int = (C.GOLD_KING_HARVEST_BASE * multiplier if hunting else C.GOLD_KING_SCORE) \
		if is_king else C.base_score(kind) * multiplier
	var points: int = base_points + bonus + (C.PERFECT_BONUS if perfect else 0)
	a.score = mini(10000, int(a.score) + points)
	a.catches = int(a.catches) + 1
	if kind == C.Kind.GOLD:
		a.goldens = int(a.goldens) + 1
		_emit(a, "gold", p, kind, points, extra)
	else:
		_emit(a, "catch", p, kind, points, extra)
	if perfect:
		_emit(a, "perfect", p, kind, C.PERFECT_BONUS, {"late": late_saved})
	a.combo = streak + 1
	a.best_combo = maxi(int(a.best_combo), int(a.combo))
	if C.COMBO_STEPS.has(int(a.combo)):
		_emit(a, "combo", p, kind, int(a.combo))
	if hunting:
		a.harvest.count = int(a.harvest.count) + 1
		var base_ref: int = C.GOLD_KING_HARVEST_BASE if is_king else C.base_score(kind)
		a.harvest.extra = int(a.harvest.extra) + maxi(0, points - base_ref)
	else:
		_gain_energy(a, kind, C.PERFECT_ENERGY if perfect else 0.0)

static func _gain_energy(a: Dictionary, kind: int, bonus_energy: float = 0.0) -> void:
	if harvest_phase(a) != 0:
		return
	var gain: float = C.ENERGY_GAIN + bonus_energy
	if kind == C.Kind.GOLD:
		gain = C.ENERGY_GOLD + bonus_energy
	if int(a.combo) >= 10:
		gain += C.ENERGY_COMBO_BONUS
	var need := C.energy_need(int(a.harvests))
	a.energy = minf(need, float(a.energy) + gain)
	_emit(a, "energy", Vector2(24, 352), kind, int(round(float(a.energy) / maxf(1.0, need) * 100.0)))
	if float(a.energy) >= need - 0.001:
		_begin_harvest(a)

static func _begin_harvest(a: Dictionary) -> void:
	a.energy = 0.0
	a.harvest = {"phase": 1, "t": 0.0, "count": 0, "extra": 0, "warned": false, "final": false}
	a.harvests = int(a.harvests) + 1
	a.spawn_in = minf(float(a.spawn_in), 0.14)
	a.feedback = "丰收时刻！任意颜色都能接"
	a.feedback_for = 1.2
	_emit(a, "harvest", Vector2(a.pet_x, C.BASKET_Y), 0, int(a.combo))

static func _break_combo(a: Dictionary, hard: bool = false) -> void:
	var prev := int(a.combo)
	if prev <= 0:
		return
	if not hard and prev >= C.COMBO_HALVE_MIN:
		var halved := int(floor(float(prev) * 0.5))
		a.combo = halved
		_emit(a, "combo", Vector2(a.pet_x, C.BASKET_Y), 0, halved, {"halved": true, "prev": prev})
		return
	a.combo = 0
	_emit(a, "combo", Vector2(a.pet_x, C.BASKET_Y), 0, 0, {"halved": false, "prev": prev})

# ---------------------------------------------------------------- state checks

static func valid(a: Dictionary) -> bool:
	if a.get("version") != 4 or a.get("kind") != "play_pea":
		return false
	if not _finite(a.get("pet_x"), C.SAVE_PET_MIN, C.SAVE_PET_MAX):
		return false
	if not int(a.get("color", -1)) in [0, 1]:
		return false
	if not _finite(a.get("energy"), 0.0, C.ENERGY_NEED_CAP):
		return false
	for key in ["catches", "goldens", "harvests", "spawn"]:
		if not _int(a.get(key), 0, 1000):
			return false
	if not _int(a.get("stage"), 1, C.LEGACY_STAGE_MAX):
		return false
	if not _int(a.get("combo"), 0, 1000) or not _int(a.get("best_combo"), 0, 1000):
		return false
	if int(a.get("combo")) > int(a.get("best_combo")):
		return false
	if not a.get("seeds") is Array or a.seeds.size() > MAX_SEEDS:
		return false
	if not a.get("queue") is Array or a.queue.size() > MAX_QUEUE:
		return false
	if not a.get("harvest") is Dictionary:
		return false
	if not _finite(a.get("spawn_in"), -0.5, 3.6):
		return false
	var state: Dictionary = a.harvest
	var phase: int = int(state.get("phase", -1))
	if phase < 0 or phase > 3 or not _finite(state.get("t"), 0.0, C.DURATION + 1.0):
		return false
	if not _int(state.get("count"), 0, 1000) or not _int(state.get("extra"), 0, 10000):
		return false
	if not state.get("warned") is bool:
		return false
	if phase >= 1 and phase <= 2 and not _finite(a.get("elapsed"), 0.0, a.get("duration", C.DURATION)):
		return false
	var ids := {}
	for seed in a.seeds:
		if not seed is Dictionary:
			return false
		if not _int(seed.get("id"), 1, int(a.get("next_id", 1)) - 1) or ids.has(seed.id):
			return false
		ids[seed.id] = true
		if not _finite(seed.get("x"), 0.0, 480.0) or not _finite(seed.get("y"), C.SPAWN_Y - 4.0, C.MISS_Y + 2.0):
			return false
		if not _finite(seed.get("fall"), 40.0, 260.0) or not _finite(seed.get("vx"), -460.0, 460.0):
			return false
		if not _finite(seed.get("wave"), 0.0, 60.0) or not _finite(seed.get("phase"), -1.0, TAU + 1.0):
			return false
		if not _finite(seed.get("spin"), -2.0, 2.0) or not _finite(seed.get("t"), 0.0, 40.0):
			return false
		if not seed.get("opt", false) is bool:
			return false
		if seed.has("king") and not seed.king is bool:
			return false
		if seed.has("grazed") and not seed.grazed is bool:
			return false
		if seed.has("grace") and not _finite(seed.grace, 0.0, 0.15):
			return false
		if not int(seed.get("kind")) in [0, 1, 2, 3, 4]:
			return false
	for entry in a.queue:
		if not entry is Dictionary:
			return false
		if not _finite(entry.get("t"), 0.0, 4.0) or not _finite(entry.get("x"), 0.0, 480.0):
			return false
		if not _finite(entry.get("vx"), -460.0, 460.0) or not _finite(entry.get("wave"), 0.0, 60.0):
			return false
		if not _finite(entry.get("phase"), -1.0, TAU + 1.0):
			return false
		if not entry.get("opt", false) is bool:
			return false
		if entry.has("king") and not entry.king is bool:
			return false
		if not int(entry.get("kind")) in [0, 1, 2, 3, 4]:
			return false
	return true

static func _finite(value: Variant, lo: float, hi: float) -> bool:
	return (value is int or value is float) and is_finite(value) and float(value) >= lo and float(value) <= hi

static func _int(value: Variant, lo: int, hi: int) -> bool:
	return _finite(value, lo, hi) and float(value) == float(int(value))

# ---------------------------------------------------------------- helpers

static func next_id(a: Dictionary) -> int:
	var n := int(a.next_id)
	a.next_id = n + 1
	return n

static func _emit(a: Dictionary, kind: String, p: Vector2, color: int = 0, value: int = 0,
		extra: Dictionary = {}) -> void:
	a.event_seq = int(a.event_seq) + 1
	var event := {"seq": int(a.event_seq), "kind": kind, "x": p.x, "y": p.y,
		"color": color, "value": value, "balls": []}
	for key in extra:
		event[key] = extra[key]
	a.events.append(event)
	if a.events.size() > 24:
		a.events = a.events.slice(-24)

static func _rng(a: Dictionary, n: int) -> int:
	var x := int(a.rng)
	x = ((x ^ (x << 13)) ^ (x >> 17)) & 0xffffffff
	a.rng = (x ^ (x << 5)) & 0xffffffff
	return int(a.rng) % maxi(1, n)

static func _roll(a: Dictionary) -> float:
	return float(_rng(a, 10000)) / 10000.0

static func _roll_f(a: Dictionary) -> float:
	return float(_rng(a, 10000)) / 10000.0

## 单颗种子偏向当前篮子颜色，但不至于永远同色：约 6 成同色、4 成另一色。
## 连珠/波浪/分流这类阵型则固定用"当前颜色"，保证那一段是顺滑的节奏而不是突然换色。
static func _pick_color(a: Dictionary) -> int:
	if _roll(a) < 0.62:
		return int(a.color)
	return 1 - int(a.color)
