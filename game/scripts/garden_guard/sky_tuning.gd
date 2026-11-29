extends RefCounted

# 萝卜空战 V2 的战斗数值。所有曲线集中在这里，实测后按本文件调整。
# 目标：小怪 0.3–1 秒、中型 1–3 秒、重甲 3–6 秒、精英 5–10 秒。

# ── 玩家 ────────────────────────────────────────────────
const HULL_MAX := 3
const INVULN := 1.5
const HIT_RADIUS := 5.4
const HIT_RADIUS_SQ := 29.16
const CONTACT_PAD := 1.5
const PLAYER_SPEED := 342.0
const POINTER_SPEED := 1180.0

# ── 主炮六档 ────────────────────────────────────────────
# 每档为 [横向偏移, 角度]。外圈逐渐张开，覆盖变大而单点增益收敛。
const GUNS := [
	[[0.0, 0.0]],
	[[-6.0, 0.0], [6.0, 0.0]],
	[[-6.0, 0.0], [0.0, 0.0], [6.0, 0.0]],
	[[-8.0, 0.0], [-3.0, 0.0], [3.0, 0.0], [8.0, 0.0]],
	[[-18.0, -.26], [-10.0, 0.0], [-4.0, 0.0], [0.0, 0.0], [4.0, 0.0], [10.0, 0.0], [18.0, .26]],
	[[-22.0, -.32], [-11.0, 0.0], [-6.0, 0.0], [-2.0, 0.0], [2.0, 0.0], [6.0, 0.0], [11.0, 0.0], [22.0, .32]],
]
const CANNON_DAMAGE := [10.4, 9.2, 7.8, 6.6, 5.7, 4.9]
const CANNON_INTERVAL := [.150, .150, .146, .142, .138, .134]
const CANNON_SPEED := 980.0
const MUZZLE_SIZE := [13.0, 15.0, 17.0, 20.0, 23.0, 27.0]

# ── 副武器 ──────────────────────────────────────────────
const MISSILE_DAMAGE := 26.0
const MISSILE_INTERVAL := 1.25
const MISSILE_SPEED := 430.0
const LASER_TICK := .11
const LASER_DAMAGE := 5.0
const LASER_BOSS := 6.0
const LASER_WIDTH := 21.0
const CHAIN_INTERVAL := 1.55
const CHAIN_LINKS := 5
const CHAIN_DAMAGE := [24.0, 21.0, 18.5, 16.0, 14.0]
const CHAIN_RANGE := 330.0
const WING_INTERVAL := .30
const WING_DAMAGE := 6.0
const WING_SPEED := 940.0
const HOSTILE_BUDGET := 64
const SHOOTER_RATIO := 2

# ── 丰收脉冲 ────────────────────────────────────────────
const PULSE_CHARGE := .22
const PULSE_BURST := .10
const PULSE_SWEEP := .46
const PULSE_FADE := .40
const PULSE_TOTAL := PULSE_CHARGE + PULSE_BURST + PULSE_SWEEP + PULSE_FADE
const PULSE_RADIUS := 430.0
const PULSE_DAMAGE := 130.0
const PULSE_ELITE_DAMAGE := 95.0
const PULSE_BOSS_DAMAGE := 190.0
const PULSE_CORE_CLEAR := 44.0

# ── 敌机成长 ────────────────────────────────────────────
const HP_GROWTH := .12
const HP_CAP := 2.30
const ELITE_GROWTH := .07
const ELITE_CAP := 1.50
const FIRE_GROWTH := .022
const FIRE_CAP := .86
const SPEED_GROWTH := .006
const SPEED_CAP := 1.25

# ── Boss ────────────────────────────────────────────────
const BOSS_HP := [2200.0, 4300.0, 6100.0, 6700.0, 10700.0]
const BOSS_HP_CAP := 12000.0
const BOSS_ENTRY := 2.15
const BOSS_VULNERABLE_AT := 1.85
const BOSS_PHASE_LOCK := .85
const BOSS_THRESHOLD := [.50]
const BOSS_THRESHOLD_MAJOR := [.64, .30]
const BOSS_CADENCE := [1.95, 1.60, 1.28]
const BOSS_DEATH := 2.25

# ── 连击 ────────────────────────────────────────────────
const COMBO_HOLD := 2.55
const COMBO_TIERS := [5, 10, 20, 30]

static func hp_scale(stage: int, elite: bool) -> float:
	var steps := maxf(0.0, float(stage - 1))
	if elite:
		return clampf(1.0 + ELITE_GROWTH * steps, 1.0, ELITE_CAP)
	return clampf(1.0 + HP_GROWTH * steps, 1.0, HP_CAP)

static func fire_scale(stage: int) -> float:
	return clampf(1.0 - FIRE_GROWTH * float(stage - 1), FIRE_CAP, 1.0)

static func speed_scale(stage: int) -> float:
	return clampf(1.0 + SPEED_GROWTH * float(stage - 1), 1.0, SPEED_CAP)

static func boss_hp(stage: int, boss: int) -> float:
	if stage <= 5:
		return BOSS_HP[clampi(boss, 0, 4)]
	return minf(BOSS_HP_CAP, BOSS_HP[1] * (1.0 + .085 * float(stage - 5)))

static func boss_thresholds(major: bool) -> Array:
	return BOSS_THRESHOLD_MAJOR if major else BOSS_THRESHOLD
