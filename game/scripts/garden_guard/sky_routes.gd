extends RefCounted

# 航线、编队与关卡计划。手工前五关固定，第六关起按档案种子生成。

const Tuning = preload("res://scripts/garden_guard/sky_tuning.gd")

const TITLES := ["田野巡航", "森林突袭", "河谷防线", "暴风空域", "机械要塞"]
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

# 手工前五关：[时间, 编队, 机种]。节奏为清扫 → 密集 → 中型 → 缓冲 → 精英 → 大批。
const CAMPAIGN := [
	[[1.0, 17, [0]], [5.6, 0, [0]], [10.2, 1, [0, 1]], [15.0, 4, [0, 1]], [19.8, 9, [0, 1]],
		[24.8, 13, [1]], [29.6, 14, [0, 2]], [34.6, 3, [2, 1]], [39.6, 8, [0, 1, 2]],
		[44.6, 15, [0, 2]], [49.6, 0, [4, 0]], [54.6, 6, [8, 0]]],
	[[1.0, 16, [1]], [5.4, 2, [1]], [10.0, 1, [2, 1]], [14.8, 4, [2, 1]], [19.6, 7, [2, 1]],
		[24.4, 9, [1, 2]], [29.4, 11, [1, 2]], [34.4, 8, [2, 4]], [39.4, 3, [1, 2]],
		[44.4, 15, [4, 2]], [49.4, 6, [8, 2]], [54.4, 13, [2, 4]]],
	[[1.0, 17, [2]], [5.2, 1, [2]], [9.8, 2, [1, 2]], [14.6, 11, [2, 4]], [19.4, 10, [2, 1]],
		[24.2, 4, [4, 2]], [29.2, 9, [2, 4]], [34.2, 6, [8, 4]], [39.2, 3, [2, 4]],
		[44.2, 8, [4, 2]], [49.2, 12, [4, 2]], [54.2, 12, [9, 2]]],
	[[1.0, 16, [7]], [5.0, 5, [7, 2]], [9.6, 2, [7, 2]], [14.4, 12, [4, 7]], [19.2, 7, [7, 4]],
		[24.0, 10, [2, 7]], [29.0, 6, [8, 7]], [34.0, 3, [7, 4]], [39.0, 12, [6, 2]],
		[44.0, 9, [4, 7, 2]], [49.0, 15, [7, 4]], [54.0, 6, [9, 6]]],
	[[1.0, 17, [2]], [5.4, 7, [7, 2]], [10.6, 1, [2]], [15.4, 12, [4, 7]], [20.2, 15, [7, 2]],
		[25.2, 11, [2, 6]], [30.2, 6, [8, 7]], [35.2, 9, [4, 7, 2]], [40.2, 12, [3, 4]],
		[45.2, 15, [6, 7]], [50.2, 4, [7, 2]], [55.2, 6, [9, 11]]],
]
# 加的是实际可交战的收尾编队，而不是停船等计时，也不改变首领原始 HP。
const ENCORE := [
	[[17, [0, 2]], [11, [1, 2]], [3, [4, 0]], [9, [0, 1]]],
	[[16, [1, 2]], [2, [1, 2]], [12, [4, 2]], [7, [2, 1]]],
	[[5, [2, 1]], [1, [4, 1]], [4, [4, 2]], [13, [1, 2]]],
	[[7, [7, 2]], [5, [7, 4]], [6, [6, 2]], [3, [4, 7]]],
	[[17, [2, 7]], [10, [7, 4]], [12, [3, 4]], [8, [4, 7, 2]]],
]
const HAND_SKILLS := [[0, 9, 1, 6], [7, 4, 2, 11], [8, 3, 5, 13], [10, 12, 4, 14], [3, 6, 5, 13, 14, 2]]
const DROPS := [[8, "power"], [15, "missile"], [26, "power"], [34, "laser"], [43, "power"],
	[51, "chain"], [59, "wing"], [66, "power"], [74, "super"]]

static func stage(number: int, seed_value: int, budget: int = -1, enemy_pool: Array = [],
		formation_pool: Array = [], background_pool: Array = [], skill_pool: Array = [],
		reward_pool: Array = []) -> Dictionary:
	var major := number % 5 == 0
	var config := {"number": number, "theme": 0, "boss": 0, "major": major, "flights": [],
		"skills": [], "drops": DROPS.duplicate(true), "gate": 52.0}
	if number <= CAMPAIGN.size():
		var index := number - 1
		config.theme = index
		config.boss = index
		for wave in CAMPAIGN[index]:
			config.flights.append(flight(wave[0], wave[1], wave[2]))
		var beat: float = config.flights.back()[0]
		for wave in ENCORE[index]:
			beat += 5.3
			config.flights.append(flight(beat, wave[0], wave[1]))
		config.skills = HAND_SKILLS[index].duplicate()
		config.gate = config.flights.back()[0] + 5.0
		return config
	return generated(config, number, seed_value, budget, enemy_pool, formation_pool,
		background_pool, skill_pool, reward_pool)

static func generated(config: Dictionary, number: int, seed_value: int, budget: int,
		enemy_pool: Array, formation_pool: Array, background_pool: Array, skill_pool: Array,
		reward_pool: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, number, "sky-routes-v2"])
	var threat := clampi(budget if budget >= 0 else 15 + int(log(float(number)) * 6.0), 12, 45)
	if enemy_pool.is_empty():
		enemy_pool = range(SHIPS.size())
	if formation_pool.is_empty():
		formation_pool = range(FORMATIONS.size())
	if background_pool.is_empty():
		background_pool = range(TITLES.size())
	if skill_pool.is_empty():
		skill_pool = range(SKILLS.size())
	config.theme = background_pool[rng.randi_range(0, background_pool.size() - 1)]
	config.boss = 4 if config.major else rng.randi_range(0, 4)
	var lights := enemy_pool.filter(func(id): return id < ELITE_FROM and int(SHIPS[id][0]) <= 100)
	var mids := enemy_pool.filter(func(id): return id < ELITE_FROM and int(SHIPS[id][0]) > 100)
	var elites := enemy_pool.filter(func(id): return id >= ELITE_FROM)
	if lights.is_empty():
		lights = [0, 1, 2]
	var previous := -1
	var count := 10 + int(config.major)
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
		if not elites.is_empty() and (index == count - 2 or (threat >= 24 and index % 4 == 3)):
			group.append(elites[rng.randi_range(0, elites.size() - 1)])
		config.flights.append(flight(clock, formation, group))
		var breath := 6.8 if index % 4 == 2 else 5.4
		clock += maxf(4.6, breath - .03 * float(mini(threat, 24)))
	# 延伸段使用独立随机流，不改变原生成关主题、首领技能、前半段编队。
	var finale := RandomNumberGenerator.new()
	finale.seed = hash([seed_value, number, "sky-finale-v31"])
	for i in 3:
		var form := int(formation_pool[finale.randi_range(0, formation_pool.size() - 1)])
		if form == previous and formation_pool.size() > 1:
			form = int(formation_pool[(formation_pool.find(form) + 1) % formation_pool.size()])
		var group := [lights[finale.randi_range(0,lights.size() - 1)], lights[finale.randi_range(0,lights.size() - 1)]]
		if i == 1 and not mids.is_empty(): group.append(mids[finale.randi_range(0,mids.size() - 1)])
		config.flights.append(flight(clock, form, group))
		clock += 5.5
		previous = form
	config.gate = clock + 2.6
	var pool := skill_pool.duplicate()
	var skills := mini(pool.size(), 6 if config.major else (5 if threat >= 35 else 4))
	for index in range(skills):
		config.skills.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	if not reward_pool.is_empty():
		config.drops.append([maxf(6.0, config.gate - 12.0), reward_pool[rng.randi_range(0, reward_pool.size() - 1)]])
		config.drops.sort_custom(func(a, b): return a[0] < b[0])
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
