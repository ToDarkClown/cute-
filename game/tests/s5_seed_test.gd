extends SceneTree
## 接种子规则测试 + 机器玩家校准。规则部分不渲染；校准部分用同一个规则层跑完整局。
## godot --path game --script res://tests/seed_calibrate.gd [-- report.json]

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe
const Seed = preload("res://scripts/garden_guard/s5_seed_rules.gd")
const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")

var assertions := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error(message)

func fresh(seed_value: int = 79, easy: bool = false) -> Dictionary:
	var a: Dictionary = Rules.new_game("play_pea", seed_value, easy)
	a.ready_for = 0.0
	a.spawn_in = 1.9
	a.queue = []
	return a

func drop(a: Dictionary, kind: int, x: float = 240.0, y: float = C.CATCH_TOP + 1.0) -> void:
	a.seeds.append({"id": Seed.next_id(a), "x": x, "y": y, "fall": 120.0, "vx": 0.0, "dvx": 0.0,
		"wave": 0.0, "phase": 0.0, "kind": kind, "spin": 0.0, "t": 1.0})
	Rules.tick(a, 1.0 / 120.0)

func pump(a: Dictionary, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		var step := minf(left, 1.0 / 120.0)
		Rules.tick(a, step)
		left -= step

func run() -> void:
	basics()
	edge_catch()
	energy_and_harvest()
	thorn_and_gold()
	stages()
	wave_rules()
	patterns()
	finale()
	tamper_and_save()
	banner_layers()
	var report := calibrate()
	report_checks(report)
	report_result(report)

# ---------------------------------------------------------------- rules

func basics() -> void:
	var a := fresh()
	a.color = 1
	drop(a, C.Kind.RED)
	check(a.score == -1 and a.combo == 0 and Rules.valid(a), "错色扣一分并中断连击")
	Rules.input(a, Vector2(240, 300), true)
	check(a.color == 0, "左键把篮子切到红色")
	drop(a, C.Kind.RED)
	check(a.score == 0 and a.combo == 1 and a.catches == 1, "换色后同色 +1 且连击 1")
	check(a.energy > 0.0 and a.energy < C.energy_need(0), "接住会积累丰收能量")
	Rules.input(a, Vector2(240, 300), true)
	drop(a, C.Kind.GREEN)
	check(a.score == 1 and a.combo == 2, "绿种子接对也 +1")
	# 连击加分：10 / 25 / 50 连击分档加 +1 / +2 / +3，断连击后清零。
	var streak_run := fresh()
	streak_run.color = 0
	streak_run.combo = 10
	drop(streak_run, C.Kind.RED)
	check(streak_run.score == 2 and streak_run.combo == 11, "10 连击后普通种子 +2 分")
	streak_run.combo = 25
	streak_run.energy = 0.0
	drop(streak_run, C.Kind.RED)
	check(streak_run.score == 5 and streak_run.combo == 26, "25 连击后普通种子 +3 分")
	streak_run.combo = 50
	streak_run.energy = 0.0
	drop(streak_run, C.Kind.RED)
	check(streak_run.score == 9 and streak_run.combo == 51, "50 连击后普通种子 +4 分")
	# 局内暂停冻结倒计时与下落。
	streak_run.paused = true
	var paused_elapsed := float(streak_run.elapsed)
	pump(streak_run, 0.5)
	check(is_equal_approx(float(streak_run.elapsed), paused_elapsed), "暂停冻结接种子计时")
	streak_run.paused = false
	var before: int = int(a.score)
	a.seeds.clear()
	drop(a, C.Kind.RED, 40.0, 320.0)
	pump(a, 0.9)
	check(a.score == before and a.combo == 0, "漏接只中断连击，不扣分")
	var color := int(a.color)
	Rules.input(a, Vector2(200, 300), true)
	check(a.color == 1 - color and a.pet_x == 200.0, "左键立即换色并移动接取点")
	check(Rules.valid(a), "普通回合状态合法")

## 篮口边缘：视觉开口半宽 40 必须与判定一致，+40 接住、+40.5 漏掉。
func edge_catch() -> void:
	var a := fresh()
	a.color = 0
	a.pet_x = 240.0
	drop(a, C.Kind.RED, 280.0)
	check(a.catches == 1, "篮口右缘 +40 能接住")
	a.seeds.clear()
	drop(a, C.Kind.RED, 281.0)
	check(a.catches == 1, "超过 +40 不再接住")
	a.seeds.clear()
	drop(a, C.Kind.RED, 200.0)
	check(a.catches == 2, "篮口左缘 -40 能接住")
	a.seeds.clear()
	drop(a, C.Kind.RED, 199.0)
	check(a.catches == 2, "超过 -40 不再接住")
	check(Rules.valid(a), "边缘判定回合状态合法")

func energy_and_harvest() -> void:
	var a := fresh()
	a.color = 0
	var catches := 0
	while int(a.harvest.phase) == 0 and catches < 60:
		catches += 1
		drop(a, C.Kind.RED)
	check(int(a.harvests) == 1 and int(a.harvest.phase) >= 1, "能量满后进入丰收")
	check(catches >= 8 and catches <= 13, "首次丰收需要 8~13 颗正确接取（实际 %d）" % catches)
	check(a.energy == 0.0, "进入丰收时能量清零")
	check(int(a.combo) == catches, "进入丰收不清空连击（连击 %d / 接住 %d）" % [int(a.combo), catches])
	check(a.best_combo >= catches, "最高连击同步记录")
	var combo_before := int(a.combo)
	var score_before := int(a.score)
	var color_before := int(a.color)
	a.color = 1 - color_before
	drop(a, C.Kind.RED)
	check(a.score == score_before + 2, "丰收中错色也接得住且得分翻倍")
	check(int(a.combo) == combo_before + 1, "丰收中连击继续累积")
	check(int(a.harvest.count) >= 1, "丰收计数累加")
	check(int(a.harvest.extra) >= 1, "丰收额外得分被记录")
	pump(a, C.HARVEST_ENTER)
	check(int(a.harvest.phase) == 2, "启动阶段结束后进入持续丰收")
	var harvests := int(a.harvests)
	a.energy = C.energy_need(harvests)
	drop(a, C.Kind.RED)
	check(int(a.harvests) == harvests, "丰收期间不会重复触发")
	check(Seed.harvest_left(a) <= C.HARVEST_DURATION + 0.001, "丰收时长不超过 7.5 秒")
	a.energy = 0.0
	a.seeds.clear()
	a.queue.clear()
	pump(a, C.HARVEST_DURATION + 0.1)
	check(int(a.harvest.phase) == 3, "7.5 秒后进入收尾阶段")
	pump(a, C.HARVEST_EXIT + 0.1)
	check(int(a.harvest.phase) == 0, "收尾后回到普通状态")
	check(float(a.energy) < C.energy_need(int(a.harvests)) * 0.5, "丰收结束不会带着满能量重开")
	check(Rules.valid(a), "丰收结束后状态合法")
	# 门槛递增：第二次需要比第一次更多
	var need_first := C.energy_need(0)
	var need_second := C.energy_need(1)
	check(need_second > need_first, "丰收门槛逐次抬高（%.0f → %.0f）" % [need_first, need_second])

func thorn_and_gold() -> void:
	var a := fresh()
	drop(a, C.Kind.RED)
	var before := int(a.score)
	drop(a, C.Kind.THORN)
	check(a.score == before + C.THORN_PENALTY and int(a.combo) == 0, "误接荆棘扣分并清空连击")
	check(Rules.valid(a), "荆棘惩罚后状态合法")
	var gold := fresh()
	gold.color = 1
	drop(gold, C.Kind.GOLD)
	check(int(gold.score) == C.SCORE[C.Kind.GOLD] and int(gold.goldens) == 1, "黄金种子任意颜色可接")
	check(gold.energy > C.ENERGY_GAIN, "黄金种子给更多能量")
	var harvest_gold := fresh()
	harvest_gold.harvest = {"phase": 2, "t": 0.5, "count": 0, "extra": 0, "warned": false, "final": false}
	drop(harvest_gold, C.Kind.GOLD)
	check(int(harvest_gold.score) == C.SCORE[C.Kind.GOLD] * C.HARVEST_MULTIPLIER, "丰收中黄金种子得双倍")

func stages() -> void:
	check(C.stage_at(0.0) == 1 and C.stage_at(19.9) == 1, "0~20 秒是阶段一")
	check(C.stage_at(20.0) == 2 and C.stage_at(49.9) == 2, "20~50 秒是阶段二")
	check(C.stage_at(50.0) == 3 and C.stage_at(89.9) == 3, "50~90 秒是阶段三")
	check(C.stage_at(90.0) == 4 and C.stage_at(120.0) == 4, "90~120 秒是阶段四")
	check(C.stage_of(8) == 4 and C.stage_of(5) == 3 and C.stage_of(1) == 1, "旧 8 关编号能映射到 4 阶段")
	var a := fresh(31)
	var seen := {}
	for i in range(60 * 122):
		Rules.tick(a, 1.0 / 60.0)
		seen[int(a.stage)] = true
		if a.ended:
			break
	check(a.ended and a.won, "120 秒后正常结束并判定完成")
	check(seen.size() == 4, "一局内正好走完 4 个阶段：" + str(seen.keys()))
	check(int(a.stage) == 4, "结束时停在最后冲刺阶段")
	check(a.seeds.is_empty(), "结算后场上不再残留种子")
	check(Rules.valid(a), "长时间运行状态始终合法")
	# 各阶段的生成密度与下落速度递增
	var gaps: Array = []
	var speeds: Array = []
	for s in range(1, C.STAGE_COUNT + 1):
		gaps.append(C.spawn_gap(s, false))
		speeds.append(C.fall_speed(s, false, false))
	var increasing := true
	for i in range(1, gaps.size()):
		increasing = increasing and float(gaps[i]) < float(gaps[i - 1]) and float(speeds[i]) > float(speeds[i - 1])
	check(increasing, "阶段越往后生成越密、下落越快：" + str(gaps) + " / " + str(speeds))
	var normal_rate := _spawn_rate(false)
	var harvest_rate := _spawn_rate(true)
	check(harvest_rate >= normal_rate * 2.2,
		"丰收密度 >= 普通模式 2.2 倍（%.1f/s vs %.1f/s）" % [harvest_rate, normal_rate])

## 关键可达性：同一片接取区、同一时刻，不出现两种必须不同颜色的种子。
func wave_rules() -> void:
	# 分流阵型里没走的那一路标记为可选：漏掉只做视觉，不判惩罚、不断连击。
	var a := fresh()
	a.combo = 7
	a.best_combo = 7
	a.seeds.append({"id": Seed.next_id(a), "x": 240.0, "y": C.MISS_Y + 0.1, "fall": 120.0,
		"vx": 0.0, "dvx": 0.0, "wave": 0.0, "phase": 0.0, "kind": C.Kind.GOLD, "spin": 0.0,
		"t": 1.0, "opt": true})
	Rules.tick(a, 1.0 / 120.0)
	check(int(a.combo) == 7, "分流里没选的那一路不会断连击（连击 %d）" % int(a.combo))
	check(a.seeds.is_empty(), "可选种子漏接后正常回收")
	# 没有 opt 标记的普通种子漏接仍然断连击。
	var b := fresh()
	b.combo = 5
	b.best_combo = 5
	b.seeds.append({"id": Seed.next_id(b), "x": 240.0, "y": C.MISS_Y + 0.1, "fall": 120.0,
		"vx": 0.0, "dvx": 0.0, "wave": 0.0, "phase": 0.0, "kind": C.Kind.GREEN, "spin": 0.0,
		"t": 1.0, "opt": false})
	Rules.tick(b, 1.0 / 120.0)
	check(int(b.combo) == 0, "普通种子漏接仍然断连击")
	check(Rules.valid(a) and Rules.valid(b), "可选种子漏接后状态合法")
	# 黄金落得比普通种子慢，玩家有足够时间追过去。
	check(C.kind_speed(C.Kind.GOLD) < C.kind_speed(C.Kind.RED), "黄金种子下落更慢")
	check(C.kind_speed(C.Kind.THORN) > C.kind_speed(C.Kind.RED), "荆棘下落更快")
	# 连珠/波浪/分流固定跟随当前颜色，交替阵型才是真的红绿交替。
	var lane: Dictionary = C.plan("stream")
	check(str(lane.color) == "current", "同色连珠跟随篮子当前颜色")
	check(str(C.plan("alternate").color) == "alternate", "交替换色是真的交替")
	check(int(C.plan("stream").count) >= 4 and float(C.plan("stream").gap) <= 0.26,
		"同色连珠是紧凑的一串")

func patterns() -> void:
	var a := fresh(7)
	var worst := 0
	var checked := 0
	for i in range(60 * 120):
		Rules.tick(a, 1.0 / 60.0)
		# 只比较"还在场上、即将进入接取带"的种子，代价是 O(n^2)，n <= 20。
		var live: Array = []
		for seed in a.seeds:
			if float(seed.y) < 150.0:
				continue
			var need: int = -2 if int(seed.kind) == C.Kind.THORN else C.required_color(int(seed.kind))
			var when := (C.CATCH_TOP - float(seed.y)) / maxf(40.0, float(seed.fall))
			live.append([float(seed.x), need, when])
		for x in range(live.size()):
			for y in range(x + 1, live.size()):
				checked += 1
				if absf(float(live[x][2]) - float(live[y][2])) > 0.10:
					continue
				if absf(float(live[x][0]) - float(live[y][0])) > 58.0:
					continue
				var na := int(live[x][1])
				var nb := int(live[y][1])
				if na == -2 or nb == -2 or (na >= 0 and nb >= 0 and na != nb):
					worst += 1
		if a.ended:
			break
	check(checked > 1000, "可达性检查覆盖了足够多的种子组合（%d 对）" % checked)
	check(worst == 0, "整局没有出现必然失败的撞色阵型（%d 次）" % worst)
	# 阵型覆盖：4 个阶段里至少抽出 6 种不同阵型
	var plans := {}
	for s in range(1, C.STAGE_COUNT + 1):
		for k in range(120):
			plans[C.pick_plan(s, float(k) / 120.0)] = true
	for required in ["stream", "alternate", "wave", "fork", "thorn", "goldfan"]:
		check(plans.has(required), "阵型表包含 " + required)
	check(plans.size() >= 6, "阵型种类足够：" + str(plans.keys()))
	# 阵型必须是成组的，不是单颗随机
	for plan_id in ["stream", "wave", "fork", "goldfan"]:
		var data: Dictionary = C.plan(plan_id)
		check(int(data.count) >= 2, plan_id + " 是成组的")

func finale() -> void:
	var a := fresh(21)
	a.elapsed = C.FINALE_AT - 0.5
	a.score = 180
	a.stage = 4
	pump(a, 0.8)
	check(bool(a.harvest.final), "110 秒进入终局丰收")
	check(Seed.harvest_active(a), "终局丰收处于运行状态")
	check(Seed.harvest_duration(a) >= C.FINALE_SECONDS - 1.0, "终局丰收持续到本局结束")
	var harvests := int(a.harvests)
	pump(a, 9.6)
	check(int(a.harvests) == harvests, "终局丰收不会重复触发")
	var score_before := int(a.score)
	pump(a, 12.0)
	check(a.ended, "终局丰收后本局正常结束")
	check(int(a.score) >= score_before, "终局丰收期间仍在得分")
	check(Rules.valid(a), "终局结束后状态合法")
	# 已有普通丰收时切终局：不叠加倍率
	var b := fresh(22)
	b.elapsed = C.FINALE_AT - 0.2
	b.stage = 4
	b.harvest = {"phase": 2, "t": 2.0, "count": 5, "extra": 5, "warned": false, "final": false}
	b.harvests = 3
	pump(b, 0.5)
	check(bool(b.harvest.final) and int(b.harvests) == 3, "终局丰收接管已有丰收，不额外计数")
	check(int(b.harvest.phase) == 2, "接管后仍处于持续阶段")
	check(C.HARVEST_MULTIPLIER == 2, "倍率恒为 2，不做递归")

func tamper_and_save() -> void:
	var a := fresh()
	var bad := a.duplicate(true)
	bad.energy = 400.0
	check(not Rules.valid(bad), "能量越界被拒")
	bad = a.duplicate(true)
	bad.seeds = []
	for i in range(41):
		bad.seeds.append({"id": Seed.next_id(bad), "x": 200.0, "y": 100.0, "fall": 120.0, "vx": 0.0,
			"wave": 0.0, "phase": 0.0, "kind": 0, "spin": 0.0, "t": 1.0})
	check(not Rules.valid(bad), "种子数量越界被拒")
	bad = a.duplicate(true)
	bad.seeds = [{"id": 99, "x": 200.0, "y": 100.0, "fall": 120.0, "vx": 0.0, "wave": 0.0,
		"phase": 0.0, "kind": 9, "spin": 0.0, "t": 1.0}]
	check(not Rules.valid(bad), "未知种子类型被拒")
	bad = a.duplicate(true)
	bad.stage = 9
	check(not Rules.valid(bad), "关卡越界被拒")
	bad = a.duplicate(true)
	bad.stage = 7
	check(Rules.valid(bad), "旧存档的 5~8 关编号仍然可读")
	drop(a, C.Kind.RED)
	var m := Model.new()
	m.start_mission()
	var store := Store.new()
	store.folder = "user://seed_rules"
	m.state.mode = "pet"
	check(m.camp_goals.start_activity("play_pea"), "从模型开启接种子")
	var live: Dictionary = m.state.camp.activity
	live.ready_for = 0.0
	live.score = 42
	live.catches = 30
	live.energy = 55.5
	live.stage = 3
	live.seeds.append({"id": Seed.next_id(live), "x": 210.0, "y": 150.0, "fall": 130.0, "vx": 5.0,
		"wave": 20.0, "phase": 1.0, "kind": C.Kind.GOLD, "spin": 0.2, "t": 0.7})
	check(store.valid(m.state), "存档校验通过 " + store.error)
	check(store.save(m.state), "保存成功")
	var loaded: Variant = store.load_state()
	check(loaded != null and loaded.camp.activity == Model.normalize(m.state.camp.activity.duplicate(true)),
		"读档后状态逐字段一致")
	live = loaded.camp.activity if loaded != null else m.state.camp.activity
	var coins_before: int = loaded.profile.coins if loaded != null else 0
	Rules.end(live, true)
	live.end_for = 0.0
	m.state.camp.activity = live
	m.camp_goals.activity_tick(0.01)
	var after_first: int = m.state.profile.coins
	check(after_first >= coins_before, "结算发放金币")
	check(m.state.camp.activity_result.get("catches", -1) == live.catches, "结算记录接取数量")
	check(m.state.camp.activity_result.get("goldens", -1) == live.goldens, "结算记录黄金种子数")
	check(m.state.camp.activity_result.get("harvests", -1) == live.harvests, "结算记录丰收次数")
	m.camp_goals.finish_activity()
	check(m.state.profile.coins == after_first, "同一局不会重复发金币")
	check(store.valid(m.state), "结算后存档仍合法 " + store.error)

# ---------------------------------------------------------------- machine player

## 一个"合格的玩家"：优先接最近的可用种子，必要时换色，躲开荆棘。
## 不是最优解，只用来判断 120 秒能拿到多少分、能不能摸到金币档位。
func play_one(seed_value: int, easy: bool, skill: float = 1.0, teleport: bool = false) -> Dictionary:
	var a: Dictionary = Rules.new_game("play_pea", seed_value, easy)
	a.ready_for = 0.0
	var dt := 1.0 / 60.0
	var guard := 0
	var speed := 190.0 + 380.0 * skill
	var frame := 0
	while not a.ended and guard < 60 * 130:
		guard += 1
		frame += 1
		var hunting := Seed.harvest_active(a)
		var hesitate := _noise(frame, seed_value) > 0.55 + 0.45 * skill
		var target: Dictionary = {}
		var best := -1e9
		var thorn_near := false
		for seed in a.seeds:
			var kind := int(seed.kind)
			var y := float(seed.y)
			if y > C.CATCH_TOP + 6.0:
				continue
			var wait := (C.CATCH_TOP - y) / maxf(40.0, float(seed.fall))
			var dist := absf(float(seed.x) - float(a.pet_x))
			if dist > 300.0 and wait < 0.30:
				continue
			if kind == C.Kind.THORN:
				if dist < 76.0 and wait < 0.9:
					thorn_near = true
				continue
			var need := C.required_color(kind)
			var fits: bool = hunting or need < 0 or need == int(a.color)
			if not fits and wait < dist / (speed + 60.0) + 0.05:
				continue
			var priority := 1.0 - wait * 0.35 + (0.35 if fits else 0.0) - dist * 0.0016
			if priority > best:
				best = priority
				target = seed
		var want_x := float(a.pet_x)
		if thorn_near:
			want_x = clampf(float(a.pet_x) + (110.0 if float(a.pet_x) < 240.0 else -110.0), C.PET_MIN, C.PET_MAX)
		elif not target.is_empty() and not hesitate:
			want_x = clampf(float(target.x), C.PET_MIN, C.PET_MAX)
			var need := C.required_color(int(target.kind))
			var switch_ok := _noise(frame + 7, seed_value) < 0.35 + 0.65 * skill
			if not hunting and need >= 0 and need != int(a.color) and switch_ok and not _switch_unsafe(a, target):
				Seed.input(a, Vector2(want_x, 300.0), true)
		var step_limit := 10000.0 if teleport else speed * dt
		var cx := clampf(float(a.pet_x) + clampf(want_x - float(a.pet_x), -step_limit, step_limit),
			C.PET_MIN, C.PET_MAX)
		Seed.input(a, Vector2(cx, 300.0))
		Rules.tick(a, dt)
	var result := {
		"seed": seed_value,
		"score": int(a.score),
		"catches": int(a.catches),
		"goldens": int(a.goldens),
		"harvests": int(a.harvests),
		"best_combo": int(a.best_combo),
		"tier": Arcade.reward_rank("play_pea", int(a.score)),
	}
	return result

func _noise(a: int, b: int) -> float:
	var x := sin(float(a) * 12.9898 + float(b) * 78.233) * 43758.5453
	return x - floor(x)

## 十秒内实际生成的种子数（用 next_id 的增长量测），用来验证丰收密度。
func _spawn_rate(harvest: bool) -> float:
	var a := fresh(77)
	a.stage = 2
	if harvest:
		a.harvest = {"phase": 2, "t": 0.5, "count": 0, "extra": 0, "warned": false, "final": false}
		a.harvests = 1
	var before := int(a.next_id)
	var seconds := 10.0
	var step := 1.0 / 60.0
	var left := seconds
	while left > 0.0:
		Rules.tick(a, step)
		left -= step
	return float(int(a.next_id) - before) / seconds

## 换色会不会把另一颗马上要到的同色种子废掉。
func _switch_unsafe(a: Dictionary, target: Dictionary) -> bool:
	var need := 1 - int(a.color)
	for seed in a.seeds:
		if int(seed.kind) == C.Kind.THORN or is_same(seed, target):
			continue
		if C.required_color(int(seed.kind)) != need:
			continue
		var wait := (C.CATCH_TOP - float(seed.y)) / maxf(40.0, float(seed.fall))
		if wait < 0.34 and absf(float(seed.x) - float(target.x)) > 70.0:
			return true
	return false

## 两种机器玩家：
## - mirror：和 s5_arcade_deluxe_test 里完全相同的打法（接取点瞬移），分数可直接和上一版 346 比。
## - human：限制横移速度 570 px/s，用来估计真人能打到多少。
func calibrate() -> Dictionary:
	var mirror := _batch(0.95, false, 12, true)
	var human := _batch(0.95, false, 6, false)
	return {"good": mirror, "human": human, "median": int(mirror.median),
		"min": int(mirror.min), "max": int(mirror.max),
		"scores": mirror.scores, "harvests": mirror.harvests, "catches": mirror.catches, "tiers": mirror.tiers}

func _batch(skill: float, easy: bool, count: int, teleport: bool) -> Dictionary:
	var scores: Array = []
	var harvests: Array = []
	var catches: Array = []
	var tiers := [0, 0, 0]
	for i in range(count):
		var row := play_one(300 + i * 53, easy, skill, teleport)
		scores.append(int(row.score))
		harvests.append(int(row.harvests))
		catches.append(int(row.catches))
		tiers[int(row.tier)] += 1
	scores.sort()
	catches.sort()
	return {"scores": scores, "harvests": harvests, "catches": catches, "tiers": tiers,
		"median": int(scores[scores.size() / 2]), "min": int(scores[0]), "max": int(scores[scores.size() - 1])}

func report_checks(report: Dictionary) -> void:
	var good: Dictionary = report.good
	check(int(good.max) - int(good.min) > 20, "不同种子会打出不同结果，不是保底脚本")
	# V2.3 接入真实连击分档加分（10/25/50 连击 +1/+2/+3）及分流左道 4 颗连珠，
	# 熟练玩家中位数从 V2.2 的 458 提升至约 500，守住合理区间。
	check(int(good.median) >= 280 and int(good.median) <= 580,
		"熟练玩家中位数落在 280~580（%d 分，V2.2 无连击基线 458）" % int(good.median))
	var tiers: Array = good.tiers
	var scores: Array = good.scores
	check(int(tiers[2]) <= 12, "满档不是每局白送（%d/%d）" % [int(tiers[2]), scores.size()])
	check(int(good.median) >= int(C.COIN_GOALS[0]) * 1.5,
		"第一档金币是稳的（%d 分 vs 门槛 100）" % int(good.median))
	var harvest_counts: Array = good.harvests
	harvest_counts.sort()
	var median_harvests: int = int(harvest_counts[harvest_counts.size() / 2])
	check(median_harvests >= 4, "一局里会触发 4 次以上丰收（中位 %d 次）" % median_harvests)

func banner_layers() -> void:
	var SeedView := preload("res://scripts/garden_guard/s5_seed_view.gd")
	var a := fresh(79)
	var view := SeedView.new()
	view.configure(a, ThemeDB.fallback_font, 0)
	root.add_child(view)
	# Real harvest trigger: catch enough red seeds to fill harvest energy.
	for i in range(9):
		drop(a, C.Kind.RED)
	view.frame(a, 1.0 / 60.0, false, 0, null)
	check(view.banner == "丰收时刻" and view.banner_sub == "任意颜色都能接 · 种子变密" and view.banner_kind == "harvest",
		"real harvest event populates exact harvest banner copy")
	check(view._is_harvest_banner(), "harvest banner splits ribbon behind seeds while text renders in foreground")
	# Real 2-second harvest warning trigger.
	pump(a, C.HARVEST_ENTER + C.HARVEST_DURATION - C.HARVEST_WARN + 0.1)
	view.frame(a, 1.0 / 60.0, false, 0, null)
	check(view.banner == "即将结束" and view.banner_sub == "最后 2 秒" and view.banner_kind == "warn",
		"real harvest_warn event populates last-2s warning banner")
	check(not view._is_harvest_banner(), "countdown warning ribbon and text stay in foreground above seeds")
	# Real stage transition trigger.
	var b := fresh(83)
	view.configure(b, ThemeDB.fallback_font, 0)
	b.elapsed = float(C.stage(1).to) - 0.05
	pump(b, 0.2)
	view.frame(b, 1.0 / 60.0, false, 0, null)
	check(view.banner == str(C.stage(2).name) and view.banner_kind == "stage",
		"real stage event populates stage banner copy")
	check(not view._is_harvest_banner(), "stage hint ribbon and text stay in foreground above seeds")
	view.queue_free()

func report_result(report: Dictionary) -> void:
	var path: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
	var payload := {"assertions": assertions, "failures": failures, "calibration": report}
	if not path.is_empty():
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()
	print(JSON.stringify(payload))
	quit(0 if failures.is_empty() else 1)
