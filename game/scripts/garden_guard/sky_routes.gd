extends RefCounted

# 航线、编队、补给运输艇与每 3 关首领计划。前六关手工编排，第七关起按档案种子生成。

const Tuning = preload("res://scripts/garden_guard/sky_tuning.gd")

const TITLES := ["田野巡航", "森林突袭", "河谷防线", "暴风空域", "铁壁外围", "天空要塞"]
const BOSSES := ["麦穗侦察机", "双翼猎隼", "铆钉空艇", "雷暴战机", "天空机械母舰"]
const SKILLS := ["裂扇齐射", "花环弹幕", "旋翼回环", "扫描激光", "锁定飞弹", "护航编队",
	"分裂火种", "侧翼交叉", "双列弹栅", "三连点射", "逆向螺旋", "散开的羽翼",
	"交替扫射", "边界迫击", "环形脉冲"]

# [耐久, 半径, 速度, 技能, 分值, 路径]
const SHIPS := [
	[36, 13, 88, 0, 9, "line"],
	[44, 14, 78, 1, 11, "snake"],
	[40, 13, 112, 2, 12, "flank"],
	[620, 18, 56, 8, 26, "armor"],
	[150, 15, 92, 4, 20, "hunt"],
	[210, 17, 70, 9, 24, "orbit"],
	[260, 17, 58, 3, 28, "turret"],
	[48, 15, 100, 7, 14, "cross"],
	[1200, 20, 104, 4, 70, "hunt"],
	[1400, 25, 56, 6, 84, "armor"],
	[1300, 23, 72, 12, 78, "orbit"],
	[1450, 24, 62, 13, 84, "turret"],
]
const ELITE_FROM := 8
const PRIMARY_POOL := ["spread", "laser", "plasma", "missile", "blade", "prism"]
const UTILITY_POOL := ["wing", "shield", "repair", "super"]

# 编队：xs 为入场横向占比，step 为队内间隔，bias 为整体横向偏置。
const FORMATIONS := [
	{"xs": [.50, .33, .67, .22, .78, .14, .86], "step": .075, "bias": 0.0},              # 0 V 字
	{"xs": [.30, .30, .30, .30, .30, .70, .70, .70, .70, .70], "step": .100, "bias": 0.0}, # 1 双列
	{"xs": [.50, .45, .40, .35, .30, .35, .40, .45], "step": .110, "bias": 0.0},         # 2 蛇形
	{"xs": [.10, .12, .14, .16, .18, .90, .88, .86, .84, .82], "step": .085, "bias": 0.0}, # 3 左右夹击
	{"xs": [.18, .29, .40, .51, .62, .73, .84], "step": .100, "bias": 0.0},               # 4 雁形
	{"xs": [.44, .52, .36, .58, .28, .66], "step": .060, "bias": 0.0},                    # 5 快速穿越
	{"xs": [.50, .32, .68, .20, .80, .14, .86], "step": .100, "bias": 0.0},               # 6 精英率领
	{"xs": [.16, .84, .30, .70, .44, .56], "step": .130, "bias": 0.0},                    # 7 交叉路径
	{"xs": [.30, .34, .38, .68, .72, .76, .50, .54, .58], "step": .090, "bias": 0.0},     # 8 连续多批
	{"xs": [.14, .24, .34, .44, .56, .66, .76, .86], "step": .075, "bias": 0.0},          # 9 横排墙
	{"xs": [.30, .38, .48, .60, .70, .66, .54, .42], "step": .120, "bias": 0.0},          # 10 螺旋
	{"xs": [.50, .36, .64, .28, .72, .36, .64, .50], "step": .100, "bias": 0.0},          # 11 菱形
	{"xs": [.34, .66, .24, .76, .20, .80], "step": .120, "bias": 0.0},                    # 12 双精英
	{"xs": [.50, .50, .46, .54, .42, .58, .38, .62], "step": .085, "bias": 0.0},          # 13 纵列
	{"xs": [.12, .20, .30, .42, .58, .70, .80, .88], "step": .095, "bias": 0.0},          # 14 弧形
	{"xs": [.22, .40, .58, .76, .30, .50, .70], "step": .100, "bias": 0.0},               # 15 追击
	{"xs": [.40, .60], "step": .180, "bias": 0.0},                                        # 16 双机
	{"xs": [.34, .50, .66], "step": .150, "bias": 0.0},                                   # 17 三机
]

# 手工前六关（每关拉长至 18–20 波，约 98–112 秒战斗节奏，穿插中段精英与运输艇）：
const CAMPAIGN := [
	# 第 1 关：田野巡航（关底：双精锐先遣中队）
	[[1.0, 17, [0]], [5.8, 0, [0]], [10.6, 1, [0, 1]], [15.8, 4, [0, 1]], [21.0, 9, [0, 1]],
		[26.4, 13, [1]], [31.8, 14, [0, 2]], [37.2, 3, [2, 1]], [42.6, 6, [8, 0]],
		[49.0, 8, [0, 1, 2]], [54.6, 15, [0, 2]], [60.2, 0, [4, 0]], [65.8, 11, [1, 2]],
		[71.4, 12, [3, 0]], [77.2, 7, [2, 1]], [82.8, 6, [9, 1]], [89.0, 9, [4, 0]], [94.8, 3, [2, 1]]],
	# 第 2 关：森林突袭（关底：重甲护航精英队）
	[[1.0, 16, [1]], [5.8, 2, [1]], [10.8, 1, [2, 1]], [16.0, 4, [2, 1]], [21.2, 7, [2, 1]],
		[26.4, 9, [1, 2]], [31.8, 11, [1, 2]], [37.2, 8, [2, 4]], [42.8, 6, [8, 2]],
		[49.2, 3, [1, 2]], [54.8, 15, [4, 2]], [60.4, 12, [5, 1]], [66.0, 13, [2, 4]],
		[71.6, 10, [1, 2]], [77.2, 12, [3, 2]], [83.0, 6, [10, 2]], [89.2, 4, [4, 2]], [95.0, 14, [2, 5]]],
	# 第 3 关：河谷防线（每 3 关首领 #1：麦穗侦察机）
	[[1.0, 17, [2]], [5.8, 1, [2]], [10.8, 2, [1, 2]], [16.0, 11, [2, 4]], [21.2, 10, [2, 1]],
		[26.4, 4, [4, 2]], [31.8, 9, [2, 4]], [37.4, 6, [8, 4]], [43.8, 3, [2, 4]],
		[49.4, 8, [4, 2]], [55.0, 12, [4, 2]], [60.6, 5, [2, 1]], [66.2, 15, [5, 2]],
		[71.8, 12, [9, 2]], [78.0, 13, [4, 2]], [83.6, 10, [3, 2]], [89.4, 7, [5, 2]], [95.0, 9, [4, 2]]],
	# 第 4 关：暴风空域（关底：雷翼精英中队）
	[[1.0, 16, [7]], [5.6, 5, [7, 2]], [10.6, 2, [7, 2]], [15.8, 12, [4, 7]], [21.0, 7, [7, 4]],
		[26.2, 10, [2, 7]], [31.6, 6, [8, 7]], [38.0, 3, [7, 4]], [43.6, 12, [6, 2]],
		[49.2, 9, [4, 7, 2]], [54.8, 15, [7, 4]], [60.4, 14, [5, 7]], [66.0, 6, [9, 6]],
		[72.4, 8, [7, 4]], [78.0, 12, [3, 7]], [83.8, 6, [10, 4]], [90.0, 11, [6, 7]], [95.8, 3, [4, 7]]],
	# 第 5 关：铁壁外围（关底：双铁甲精锐舰队）
	[[1.0, 17, [2]], [5.8, 7, [7, 2]], [11.0, 1, [2, 7]], [16.2, 12, [4, 7]], [21.4, 15, [7, 2]],
		[26.6, 11, [2, 6]], [32.0, 6, [8, 7]], [38.4, 9, [4, 7, 2]], [44.0, 12, [3, 4]],
		[49.6, 15, [6, 7]], [55.2, 4, [7, 2]], [60.8, 10, [5, 7]], [66.4, 6, [9, 11]],
		[72.8, 3, [7, 4]], [78.4, 12, [3, 6]], [84.2, 6, [11, 7]], [90.4, 8, [4, 7, 2]], [96.2, 14, [6, 7]]],
	# 第 6 关：天空要塞（每 3 关首领 #2：双翼猎隼）
	[[1.0, 16, [7]], [5.6, 4, [2, 7]], [10.6, 11, [4, 7]], [15.8, 3, [7, 5]], [21.0, 10, [2, 6]],
		[26.4, 6, [8, 4]], [32.8, 9, [7, 2]], [38.4, 12, [3, 5]], [44.0, 15, [6, 7]],
		[49.6, 6, [10, 2]], [56.0, 8, [4, 7, 5]], [61.6, 14, [6, 2]], [67.2, 12, [9, 4]],
		[73.6, 5, [7, 2]], [79.2, 11, [3, 6]], [85.0, 6, [11, 4]], [91.2, 7, [5, 7]], [96.8, 9, [6, 4]]],
]

const HAND_SKILLS := [
	[0, 9, 1, 6],
	[7, 4, 2, 11],
	[8, 3, 5, 13],
	[10, 12, 4, 14],
	[3, 6, 5, 13, 14, 2],
]

# 固定类型补给胶囊日程（无自动吸附；"same" 在生成瞬间定型为玩家当前主武器胶囊，飞行中不变）
const HAND_DROPS := [
	[[8.0, "same"], [17.0, "laser"], [27.0, "wing"], [36.0, "same"], [46.0, "plasma"],
		[55.0, "shield"], [65.0, "same"], [74.0, "missile"], [83.0, "repair"], [91.0, "super"]],
	[[8.0, "same"], [17.0, "blade"], [27.0, "shield"], [36.0, "same"], [46.0, "prism"],
		[55.0, "wing"], [65.0, "same"], [74.0, "laser"], [83.0, "repair"], [91.0, "super"]],
	[[8.0, "same"], [17.0, "plasma"], [27.0, "wing"], [36.0, "same"], [46.0, "missile"],
		[55.0, "shield"], [65.0, "same"], [74.0, "blade"], [83.0, "repair"], [91.0, "super"]],
	[[8.0, "same"], [17.0, "missile"], [27.0, "wing"], [36.0, "same"], [46.0, "prism"],
		[55.0, "shield"], [65.0, "same"], [74.0, "laser"], [83.0, "repair"], [91.0, "super"]],
	[[8.0, "same"], [17.0, "blade"], [27.0, "wing"], [36.0, "same"], [46.0, "spread"],
		[55.0, "shield"], [65.0, "same"], [74.0, "plasma"], [83.0, "repair"], [91.0, "super"]],
	[[8.0, "same"], [17.0, "prism"], [27.0, "wing"], [36.0, "same"], [46.0, "laser"],
		[55.0, "shield"], [65.0, "same"], [74.0, "missile"], [83.0, "repair"], [91.0, "super"]],
]

static func has_boss_stage(number: int) -> bool:
	return number > 0 and number % 3 == 0

static func boss_for_stage(number: int, rng: RandomNumberGenerator = null) -> int:
	if has_boss_stage(number):
		@warning_ignore("integer_division")
		var ordinal := (number / 3) - 1
		if ordinal < BOSSES.size():
			return ordinal
		return posmod(ordinal, BOSSES.size())
	if rng != null:
		return rng.randi_range(0, BOSSES.size() - 1)
	return posmod(number - 1, BOSSES.size())

static func stage_title(number: int, theme: int) -> String:
	if number <= TITLES.size():
		return TITLES[number - 1]
	if has_boss_stage(number):
		return "首领要塞" if number % 9 == 0 else "重防航线"
	return TITLES[clampi(theme, 0, TITLES.size() - 1)]

static func stage_drops(number: int, seed_value: int, gate: float, reward_pool: Array) -> Array:
	if number <= HAND_DROPS.size() and reward_pool.is_empty():
		return HAND_DROPS[number - 1].duplicate(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, number, "sky-raiden-drops-v4"])
	var schedule := []
	var featured: String = PRIMARY_POOL[posmod(number - 1 + rng.randi_range(0, 2), PRIMARY_POOL.size())]
	var alt_a: String = PRIMARY_POOL[posmod(PRIMARY_POOL.find(featured) + 1 + rng.randi_range(0, 1), PRIMARY_POOL.size())]
	var alt_b: String = PRIMARY_POOL[posmod(PRIMARY_POOL.find(alt_a) + 1 + rng.randi_range(0, 2), PRIMARY_POOL.size())]
	var times := [8.0, 17.0, 27.0, 36.0, 46.0, 56.0, 66.0, 75.0, 84.0, maxf(90.0, gate - 9.0)]
	var kinds := ["same", alt_a, "wing", "same", alt_b, "shield", "same", featured, "repair", "super"]
	for i in range(times.size()):
		if times[i] < gate - 3.0:
			schedule.append([times[i], kinds[i]])
	if not reward_pool.is_empty():
		schedule.append([maxf(6.0, gate - 12.0), reward_pool[rng.randi_range(0, reward_pool.size() - 1)]])
		schedule.sort_custom(func(a, b): return a[0] < b[0])
	return schedule

static func stage_carriers(number: int, seed_value: int, gate: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, number, "sky-carriers-v4"])
	var first_w: String = PRIMARY_POOL[posmod(number + rng.randi_range(0, 2), PRIMARY_POOL.size())]
	var second_w: String = PRIMARY_POOL[posmod(PRIMARY_POOL.find(first_w) + 2, PRIMARY_POOL.size())]
	var out := [
		{"time": 24.5, "dir": 1.0 if number % 2 == 1 else -1.0, "y": 144.0, "drop": first_w, "bonus": "medal"},
		{"time": minf(68.0, gate - 18.0), "dir": -1.0 if number % 2 == 1 else 1.0, "y": 158.0,
			"drop": second_w, "bonus": "wing" if number % 2 == 1 else "shield"},
	]
	return out

static func finale_squad(number: int, seed_value: int, enemy_pool: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, number, "sky-finale-squad-v4"])
	var elites := enemy_pool.filter(func(id): return id >= ELITE_FROM)
	var escorts := enemy_pool.filter(func(id): return id < ELITE_FROM and int(SHIPS[id][0]) <= 260)
	if elites.is_empty():
		elites = [8, 9, 10, 11]
	if escorts.is_empty():
		escorts = [2, 4, 7]
	var ace_count := 2 if number <= 2 else 3
	var members := []
	var ace_xs := [.32, .68] if ace_count == 2 else [.24, .50, .76]
	for i in range(ace_count):
		var ace_type: int = elites[posmod(number + i + rng.randi_range(0, elites.size() - 1), elites.size())]
		members.append({"type": ace_type, "x": ace_xs[i], "delay": float(i) * 0.25, "ace": true})
	var escort_xs := [.15, .40, .60, .85]
	for i in range(escort_xs.size()):
		var esc_type: int = escorts[posmod(number + i, escorts.size())]
		members.append({"type": esc_type, "x": escort_xs[i], "delay": 0.45 + float(i) * 0.14, "ace": false})
	return members

static func stage(number: int, seed_value: int, budget: int = -1, enemy_pool: Array = [],
		formation_pool: Array = [], background_pool: Array = [], skill_pool: Array = [],
		reward_pool: Array = []) -> Dictionary:
	var has_boss := has_boss_stage(number)
	var boss_id := boss_for_stage(number)
	var major := (number % 9 == 0) or (has_boss and boss_id == 4)
	var config := {
		"number": number, "theme": 0, "boss": boss_id, "has_boss": has_boss, "major": major,
		"flights": [], "skills": [], "drops": [], "carriers": [], "finale_elites": [], "gate": 96.0,
	}
	if number <= CAMPAIGN.size():
		var index := number - 1
		config.theme = mini(index, 4)
		for wave in CAMPAIGN[index]:
			config.flights.append(flight(wave[0], wave[1], wave[2]))
		var base_skills: Array = HAND_SKILLS[clampi(boss_id, 0, HAND_SKILLS.size() - 1)].duplicate()
		config.skills = base_skills if major else base_skills.slice(0, 4)
		config.gate = float(config.flights.back()[0]) + 4.8
		config.drops = stage_drops(number, seed_value, float(config.gate), reward_pool)
		config.carriers = stage_carriers(number, seed_value, float(config.gate))
		if not has_boss:
			config.finale_elites = finale_squad(number, seed_value, range(SHIPS.size()))
		return config
	return generated(config, number, seed_value, budget, enemy_pool, formation_pool,
		background_pool, skill_pool, reward_pool)

static func generated(config: Dictionary, number: int, seed_value: int, budget: int,
		enemy_pool: Array, formation_pool: Array, background_pool: Array, skill_pool: Array,
		reward_pool: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, number, "sky-routes-v4"])
	var threat := clampi(budget if budget >= 0 else 16 + int(log(float(number)) * 6.0), 12, 45)
	if enemy_pool.is_empty():
		enemy_pool = range(SHIPS.size())
	if formation_pool.is_empty():
		formation_pool = range(FORMATIONS.size())
	if background_pool.is_empty():
		background_pool = range(5)
	if skill_pool.is_empty():
		skill_pool = range(SKILLS.size())
	config.theme = background_pool[rng.randi_range(0, background_pool.size() - 1)]
	config.boss = boss_for_stage(number, rng)
	var lights := enemy_pool.filter(func(id): return id < ELITE_FROM and int(SHIPS[id][0]) <= 100)
	var mids := enemy_pool.filter(func(id): return id < ELITE_FROM and int(SHIPS[id][0]) > 100)
	var elites := enemy_pool.filter(func(id): return id >= ELITE_FROM)
	if lights.is_empty():
		lights = [0, 1, 2]
	var previous := -1
	var count := 18 + int(config.major)
	var clock := 1.0
	for index in range(count):
		var formation: int = formation_pool[rng.randi_range(0, formation_pool.size() - 1)]
		if formation == previous and formation_pool.size() > 1:
			formation = formation_pool[(formation_pool.find(formation) + 1) % formation_pool.size()]
		previous = formation
		var group := [lights[rng.randi_range(0, lights.size() - 1)]]
		if index > 1:
			group.append(lights[rng.randi_range(0, lights.size() - 1)])
		if index > 2 and not mids.is_empty() and (index % 3 == 2 or threat >= 26):
			group.append(mids[rng.randi_range(0, mids.size() - 1)])
		if not elites.is_empty() and (index in [6, 12, count - 2] or (threat >= 28 and index % 5 == 4)):
			group.append(elites[rng.randi_range(0, elites.size() - 1)])
		config.flights.append(flight(clock, formation, group))
		var breath := 6.4 if index % 4 == 2 else 5.3
		clock += maxf(4.6, breath - .025 * float(mini(threat, 24)))
	config.gate = clock + 3.2
	var pool := skill_pool.duplicate()
	var skills := mini(pool.size(), 6 if config.major else (5 if threat >= 34 else 4))
	for index in range(skills):
		config.skills.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	config.drops = stage_drops(number, seed_value, float(config.gate), reward_pool)
	config.carriers = stage_carriers(number, seed_value, float(config.gate))
	if not config.has_boss:
		config.finale_elites = finale_squad(number, seed_value, enemy_pool)
	return config

static func flight(start: float, formation: int, types: Array) -> Array:
	var spec: Dictionary = FORMATIONS[formation]
	var xs: Array = spec.xs
	var members := []
	for index in range(xs.size()):
		var x: float = xs[index]
		members.append([int(types[index % types.size()]), x, float(index) * float(spec.step),
			(x - .5) * 2.0])
	return [start, formation, members]

static func arrivals(config: Dictionary) -> Array:
	var schedule := []
	for entry in config.flights:
		for member in entry[2]:
			schedule.append([entry[0] + member[2], member[0], member[1], member[3]])
	schedule.sort_custom(func(a, b): return a[0] < b[0])
	return schedule

static func enemy_hp(type: int, stage: int) -> float:
	var elite: bool = type >= ELITE_FROM
	return float(SHIPS[type][0]) * Tuning.hp_scale(stage, elite)

static func enemy_speed(type: int, stage: int) -> float:
	return float(SHIPS[type][2]) * Tuning.speed_scale(stage)
