extends RefCounted
## 接种子「丰收果园」配置表。玩法数值、种子属性、四阶段节奏、阵型表都在这里，
## 规则层与表现层只读这份数据，调平衡不需要改逻辑。
##
## 数值改动请同步 design/garden-guard/S5-接种子V2.1品质重构.md 的参数表。

enum Kind { RED, GREEN, GOLD, RAINBOW, THORN }

## 金币档位：与 Arcade.GOALS 共用，改这里就能同步 UI 与结算。
## 结合 90 秒并行队列 + 刹那换色 + 金橡果王重新校准：一档 120（新手稳过），二档 260（对齐铜杯挑战）。
const COIN_GOALS := [120, 260]

const DURATION := 90.0

## 四阶段节奏。stage 字段仍是数字 1..4；旧存档里 5..8 的关卡号由 stage_of() 兼容映射。
const STAGE_COUNT := 4
## 兼容上界：v4 存档可能存着旧 8 关的编号，校验时放宽到 8，读取时映射回 1..4。
const LEGACY_STAGE_MAX := 8

const STAGES := [
	{
		"name": "播种准备", "hint": "接住同色种子 · 左键换色",
		"from": 0.0, "to": 12.0,
		"fall": 104.0, "gap": 1.86, "gold": 0.02, "thorn": 0.0, "wind": 0.0,
		"plans": [["stream", 42], ["alternate", 30], ["single", 28]],
	},
	{
		"name": "快速成长", "hint": "同色连珠 · 交替换色 · 黄金雨",
		"from": 12.0, "to": 36.0,
		"fall": 116.0, "gap": 1.64, "gold": 0.06, "thorn": 0.0, "wind": 0.0,
		"plans": [["stream", 24], ["alternate", 26], ["goldline", 14], ["fork", 16], ["single", 12], ["goldfan", 8]],
	},
	{
		"name": "丰收挑战", "hint": "风会推种子 · 荆棘占中路",
		"from": 36.0, "to": 64.0,
		"fall": 126.0, "gap": 1.42, "gold": 0.06, "thorn": 0.11, "wind": 18.0,
		"plans": [["wave", 20], ["alternate", 20], ["fork", 20], ["thorn", 18], ["stream", 12], ["goldline", 10]],
	},
	{
		"name": "最后冲刺", "hint": "种子更密集 · 最后 10 秒终局丰收",
		"from": 64.0, "to": 90.0,
		"fall": 138.0, "gap": 1.22, "gold": 0.07, "thorn": 0.12, "wind": 26.0,
		"plans": [["stream", 18], ["alternate", 18], ["wave", 16], ["fork", 18], ["thorn", 16], ["goldfan", 10], ["goldline", 6]],
	},
]

## 得分。丰收中再乘 HARVEST_MULTIPLIER（不叠加、不递归）。
const SCORE := [1, 1, 8, 1, 0]
const GOLD_KING_SCORE := 12
const GOLD_KING_HARVEST_BASE := 6
const THORN_PENALTY := -3
const WRONG_COLOR_PENALTY := -1

## 深度操作奖励与防挫败缓冲
const PERFECT_WINDOW := 0.22
const PERFECT_BONUS := 1
const PERFECT_ENERGY := 4.0
const LATE_SWAP_GRACE := 0.07
const NEAR_MISS_MIN := 42.0
const NEAR_MISS_MAX := 68.0
const NEAR_MISS_BONUS := 1
const COMBO_HALVE_MIN := 15

const NAME := ["红种子", "绿种子", "黄金种子", "彩虹种子", "荆棘种子"]

## 接取判定：竹篮口的一条横带，判定与视觉篮口对齐（半宽 40 ≈ 篮口半宽 38）。
const FIELD := Rect2(12, 55, 456, 284)
const CATCH_TOP := 296.0
const CATCH_BOTTOM := 328.0
const CATCH_HALF := 40.0
const EASY_HALF := 7.0
const BASKET_Y := 306.0
const SPAWN_Y := 76.0
const MISS_Y := 346.0
## 篮子横移范围。第三轮筐子外宽 115.1、丰收放大 1.04 后半宽约 60，
## 留出 8px 画框与 2px 余量，左右各收到 70 / 410；接取范围覆盖 30..450，
## 种子风漂边界夹持在 38..442，彻底杜绝左右物理不可达死角。
const PET_MIN := 70.0
const PET_MAX := 410.0
const SEED_MIN_X := 38.0
const SEED_MAX_X := 442.0
## 旧存档（第二版筐子）里的 pet_x 可能落在 54..426，读档校验沿用旧边界，避免丢进度。
const SAVE_PET_MIN := 54.0
const SAVE_PET_MAX := 426.0

## 丰收时刻。能量按「颗」计：首次满格 108 = 恰好 9 次普通接取（与 9 枚芽苞 1:1 对齐），
## 之后每一轮门槛抬升，让 90 秒内稳定触发 2~3 次普通丰收 + 1 次终局丰收。
const ENERGY_MAX := 108.0
const ENERGY_GAIN := 12.0
const ENERGY_GOLD := 14.0
const ENERGY_COMBO_BONUS := 2.0
const ENERGY_STEP := 144.0
const ENERGY_NEED_CAP := 396.0
## 能量条格数：一格 ≈ 一颗，玩家能直接数出"还差几颗"。
const ENERGY_CELLS := 9

const HARVEST_ENTER := 0.42
const HARVEST_DURATION := 7.0
const HARVEST_EXIT := 0.5
const HARVEST_WARN := 2.0
const HARVEST_MULTIPLIER := 2
const HARVEST_CATCH_SCALE := 1.70
const HARVEST_MAGNET := 108.0
const HARVEST_PULL := 330.0
const HARVEST_SPAWN_SCALE := 0.44
const HARVEST_SPEED_SCALE := 1.06

## 最后冲刺：最后 10 秒固定进入终局丰收，与普通丰收合并但不叠加倍率。
const FINALE_AT := 80.0
const FINALE_SECONDS := 10.0
const FINALE_SPAWN_SCALE := 0.34
const FINALE_CATCH_SCALE := 1.8
const SPRINT_AT := 78.0

## 连击里程碑：数字放大、音高、描边分级。
const COMBO_STEPS := [5, 10, 20, 30, 50]

## 阵型表。builder 决定落点排布，其余字段是纯数值。
## count 颗、间隔 gap 秒、每一颗相对上一颗的横向位移 step、摆动 sway、初速 vx。
## color：current = 篮子当前颜色（连珠顺滑）、alternate = 红绿交替、gold = 黄金、rainbow = 丰收。
const PLANS := {
	"single": {"builder": "single", "count": 1, "gap": 0.0, "step": 0.0, "sway": 0.0, "vx": 0.0, "color": "favored"},
	"stream": {"builder": "lane", "count": 4, "gap": 0.24, "step": 26.0, "sway": 0.0, "vx": 0.0, "color": "current"},
	"alternate": {"builder": "lane", "count": 4, "gap": 0.46, "step": 6.0, "sway": 0.0, "vx": 0.0, "color": "alternate"},
	"wave": {"builder": "lane", "count": 5, "gap": 0.26, "step": -14.0, "sway": 46.0, "vx": 0.0, "color": "current"},
	"fork": {"builder": "fork", "count": 4, "gap": 0.24, "step": 0.0, "sway": 0.0, "vx": 0.0, "color": "current"},
	"thorn": {"builder": "thorn", "count": 2, "gap": 0.32, "step": 0.0, "sway": 0.0, "vx": 0.0, "color": "current"},
	"goldline": {"builder": "goldline", "count": 2, "gap": 0.50, "step": 0.0, "sway": 0.0, "vx": 0.0, "color": "gold"},
	"goldfan": {"builder": "fan", "count": 3, "gap": 0.24, "step": 0.0, "sway": 0.0, "vx": 0.0, "color": "gold"},
	"rain": {"builder": "rain", "count": 5, "gap": 0.16, "step": 0.0, "sway": 0.0, "vx": 0.0, "color": "rainbow"},
}

## 每种种子的下落速度系数：黄金更慢（值得追），荆棘略快（逼你提前让开）。
const KIND_SPEED := [1.0, 1.0, 0.88, 0.92, 1.06]

static func stage_count() -> int:
	return STAGE_COUNT

## 旧存档兼容：1..8 的旧关卡号折算到 1..4 的新阶段。
static func stage_of(stage: int) -> int:
	var s := clampi(stage, 1, LEGACY_STAGE_MAX)
	if s <= STAGE_COUNT:
		return s
	return clampi(1 + int(floor(float(s - 1) * STAGE_COUNT / LEGACY_STAGE_MAX)), 1, STAGE_COUNT)

static func stage(stage_index: int) -> Dictionary:
	return STAGES[clampi(stage_index, 1, STAGE_COUNT) - 1]

static func level_name(stage_index: int) -> String:
	return stage(stage_index).name

static func stage_at(elapsed: float) -> int:
	var t := maxf(0.0, elapsed)
	for i in range(STAGES.size()):
		if t < float(STAGES[i].to):
			return i + 1
	return STAGE_COUNT

static func stage_left(stage_index: int, elapsed: float) -> float:
	var info := stage(stage_index)
	return maxf(0.0, float(info.to) - maxf(0.0, elapsed))

static func fall_speed(stage_index: int, easy: bool, harvest: bool) -> float:
	var speed: float = float(stage(stage_index).fall)
	if easy:
		speed *= 0.82
	if harvest:
		speed *= HARVEST_SPEED_SCALE
	return speed

## 同一下落速度下，按种子类型做微调（黄金慢、荆棘快）。
static func kind_speed(kind: int) -> float:
	return float(KIND_SPEED[clampi(kind, 0, KIND_SPEED.size() - 1)])

static func spawn_gap(stage_index: int, harvest: bool, final: bool = false) -> float:
	var gap: float = float(stage(stage_index).gap)
	if harvest:
		gap *= FINALE_SPAWN_SCALE if final else HARVEST_SPAWN_SCALE
	return maxf(0.10, gap)

static func gold_chance(stage_index: int) -> float:
	return float(stage(stage_index).gold)

static func thorn_chance(stage_index: int) -> float:
	return float(stage(stage_index).thorn)

static func wind_strength(stage_index: int) -> float:
	return float(stage(stage_index).wind)

## 阵型抽签：返回 plan id。权重取自当前阶段数据表。
static func pick_plan(stage_index: int, roll: float) -> String:
	var pool: Array = stage(stage_index).plans
	var total := 0
	for row in pool:
		total += int(row[1])
	if total <= 0:
		return "single"
	var target := roll * float(total)
	var acc := 0
	for row in pool:
		acc += int(row[1])
		if target < float(acc):
			return str(row[0])
	return str(pool[pool.size() - 1][0])

static func plan(plan_id: String) -> Dictionary:
	return PLANS.get(plan_id, PLANS["single"])

static func base_score(kind: int) -> int:
	return SCORE[clampi(kind, 0, SCORE.size() - 1)]

## 连击加分：进入 10 / 25 / 50 连击后，每颗正确接取额外加 +1 / +2 / +3 分。
static func combo_bonus(streak: int) -> int:
	if streak >= 50:
		return 3
	if streak >= 25:
		return 2
	if streak >= 10:
		return 1
	return 0

## 该种子需要的篮子颜色；-1 表示任意颜色都能接。
static func required_color(kind: int) -> int:
	if kind == Kind.RED:
		return 0
	if kind == Kind.GREEN:
		return 1
	return -1

## 本次丰收的能量门槛：达标所需能量，随丰收次数抬高。
static func energy_need(harvests: int) -> float:
	return minf(ENERGY_NEED_CAP, ENERGY_MAX + ENERGY_STEP * float(maxi(0, harvests)))

## 下一次丰收还需接住几颗（UI 用近似值）。
static func catches_left(energy: float, harvests: int) -> int:
	var gap := ENERGY_GAIN
	return maxi(0, int(ceil(maxf(0.0, energy_need(harvests) - energy) / gap)))
