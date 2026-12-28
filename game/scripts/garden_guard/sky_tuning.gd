extends RefCounted

# 萝卜空战 V4（经典雷电系）战斗数值。所有曲线集中在这里，实测后按本文件调整。
# 目标：小怪 0.3–1 秒、中型 1–3 秒、重甲 3–6 秒、精英 5–10 秒、每 3 关首领 22–45 秒。

# ── 玩家（一击破防 · 经典三条残机，上限五条） ─────────
const LIVES_START := 3
const LIVES_MAX := 5
const HULL_MAX := LIVES_START
const INVULN := 2.0
const RESPAWN_EXPLODE_TIME := 0.68
const RESPAWN_FLY_TIME := 0.60
const RESPAWN_INVULN := 3.0
const RESPAWN_CLEAR_RADIUS := 105.0
const SHIELD_INVULN := 1.0
const SHIELD_MAX := 2
const SHIELD_SHOCK_RADIUS := 76.0
const HIT_RADIUS := 5.4
const HIT_RADIUS_SQ := 29.16
const GRAZE_RADIUS := 22.0
const GRAZE_RADIUS_SQ := 484.0
const GRAZE_SCORE := 15
const GRAZE_ENERGY := 2
const PLAYER_SPEED := 348.0
const POINTER_SPEED := 1180.0
const POWER_MAX := 5

# ── 雷电式补给与过载 ────────────────────────────────────
const OVERDRIVE_TIME := 4.0
const OVERDRIVE_RATE := 0.78
const OVERDRIVE_SCORE := 300
const OVERDRIVE_CREDIT := 30
const OVERDRIVE_ENERGY := 30
const DROP_FALL := 54.0
const DROP_DRIFT := 44.0
const DROP_BOUNCE_VY := -68.0
const DROP_GRAVITY := 46.0
const DROP_PICKUP_RADIUS := 21.0
const DROP_PICKUP_SQ := 441.0
const MEDAL_FALL := 46.0
const MEDAL_SCORES := [100, 200, 350, 500, 750]
const MEDAL_ENERGY := 8
const PULSE_BULLET_SCORE := 10

# ── 转场节奏 ────────────────────────────────────────────
const EXIT_FLY_MAX := 1.05
const ENTER_FLY_TIME := 0.85
const INTERMISSION_TIME := 3.0

# ── 六系主武器（Lv1–Lv5 互斥切换，同系升级，满级触发过载） ──
# 1) 宽幅散射：广域火神弹幕 [偏移x, 角度]（中轴双联强火力 + 外翼扇面清群）
const SPREAD_VOLLEYS := [
	[[-6.0, -.12], [0.0, 0.0], [6.0, .12]],
	[[-12.0, -.24], [-5.0, -.04], [5.0, .04], [12.0, .24]],
	[[-16.0, -.34], [-9.0, -.15], [-4.0, 0.0], [4.0, 0.0], [9.0, .15], [16.0, .34]],
	[[-19.0, -.42], [-13.0, -.26], [-7.0, -.11], [-3.0, 0.0], [3.0, 0.0], [7.0, .11], [13.0, .26], [19.0, .42]],
	[[-22.0, -.48], [-16.0, -.34], [-11.0, -.20], [-6.0, -.08], [-3.0, 0.0], [0.0, 0.0], [3.0, 0.0],
		[6.0, .08], [11.0, .20], [16.0, .34], [22.0, .48]],
]
const SPREAD_DAMAGE := [5.4, 5.8, 5.6, 5.4, 5.2]
const SPREAD_INTERVAL := [.142, .136, .132, .128, .124]
const CANNON_SPEED := 980.0
const MUZZLE_SIZE := [13.0, 16.0, 19.0, 23.0, 27.0, 29.0]

# 2) 贯穿激光：持续穿透射线 [偏移x, 宽度, 每跳伤害]
const LASER_TICK := .090
const LASER_RAILS := [
	[[0.0, 12.0, 8.2]],
	[[-10.0, 11.0, 6.6], [10.0, 11.0, 6.6]],
	[[-15.0, 9.0, 5.2], [0.0, 15.0, 8.2], [15.0, 9.0, 5.2]],
	[[-18.0, 11.0, 6.8], [0.0, 18.0, 10.6], [18.0, 11.0, 6.8]],
	[[-22.0, 12.0, 8.0], [0.0, 24.0, 14.5], [22.0, 12.0, 8.0]],
]
const LASER_DAMAGE := 8.2
const LASER_BOSS := 8.2
const LASER_WIDTH := 18.0

# 3) 锁敌电浆（雷电 II 紫电弯曲光束）
const PLASMA_TICK := .135
const PLASMA_BEAMS := [1, 2, 3, 4, 5]
const PLASMA_DAMAGE := [13.5, 13.0, 12.6, 12.4, 12.5]
const PLASMA_JUMPS := [0, 0, 1, 1, 2]
const PLASMA_RANGE := 465.0
const PLASMA_JUMP_RANGE := 230.0
const PLASMA_BOSS_FACTORS := [1.0, .75, .62, .52, .45]

# 4) 齐射飞弹（追踪 + 溅射爆破）
const MISSILE_COUNT := [2, 3, 4, 5, 6]
const MISSILE_DAMAGE_TIER := [19.5, 19.0, 18.5, 18.0, 17.5]
const MISSILE_INTERVAL_TIER := [.42, .39, .36, .34, .31]
const MISSILE_SPLASH := [34.0, 40.0, 46.0, 52.0, 58.0]
const MISSILE_SPEED := 465.0
const MISSILE_DAMAGE := 20.0
const MISSILE_INTERVAL := .42

# 5) 旋风回刃（穿透回旋月牙刃，全屏弧线贯穿回扫）
const BLADE_COUNT := [2, 3, 4, 5, 6]
const BLADE_DAMAGE := [17.0, 17.5, 18.0, 18.5, 19.0]
const BLADE_INTERVAL := [.52, .48, .44, .41, .38]
const BLADE_TURN_TIME := 1.28

# 6) 折射棱镜（撞壁反弹 + 增伤 + Lv5 中路穿刺枪）
const PRISM_ANGLES := [
	[-.28, .28],
	[-.38, 0.0, .38],
	[-.46, -.14, .14, .46],
	[-.50, -.20, 0.0, .20, .50],
	[-.54, -.28, -.08, .08, .28, .54],
]
const PRISM_BOUNCES := [1, 1, 2, 2, 2]
const PRISM_DAMAGE := [11.5, 11.0, 10.5, 10.2, 9.8]
const PRISM_INTERVAL := [.23, .21, .195, .182, .170]
const PRISM_SPEED := 780.0
const PRISM_LANCE_DAMAGE := 18.0

# 兼容保留旧常量名（供遗留卡牌脚本/单测引用）
const GUNS := SPREAD_VOLLEYS
const CANNON_DAMAGE := SPREAD_DAMAGE
const CANNON_INTERVAL := SPREAD_INTERVAL
const CHAIN_INTERVAL := 1.40
const CHAIN_LINKS := 5
const CHAIN_DAMAGE := [24.0, 21.0, 18.5, 16.0, 14.0]
const CHAIN_RANGE := 330.0
const WING_INTERVAL := .26
const WING_DAMAGE := 7.2
const WING_SPEED := 960.0
const HOSTILE_BUDGET := 68
const SHOOTER_RATIO := 2

# ── 丰收脉冲 ────────────────────────────────────────────
const PULSE_CHARGE := .22
const PULSE_BURST := .10
const PULSE_SWEEP := .46
const PULSE_FADE := .40
const PULSE_TOTAL := PULSE_CHARGE + PULSE_BURST + PULSE_SWEEP + PULSE_FADE
const PULSE_RADIUS := 430.0
const PULSE_DAMAGE := 135.0
const PULSE_ELITE_DAMAGE := 98.0
const PULSE_BOSS_DAMAGE := 210.0
const PULSE_CORE_CLEAR := 44.0

# ── 敌机成长（无尽上界抬升，持久耐玩） ─────────────────
const HP_GROWTH := .12
const HP_CAP := 3.40
const ELITE_GROWTH := .08
const ELITE_CAP := 2.20
const FIRE_GROWTH := .022
const FIRE_CAP := .84
const SPEED_GROWTH := .006
const SPEED_CAP := 1.25

# ── Boss（每 3 关登场：血量 4 倍 + 高密度弹幕/翼炮 + 阶段破甲与定时补给机） ─
const BOSS_HP := [15200.0, 20800.0, 27200.0, 32800.0, 40800.0]
const BOSS_HP_CAP := 72000.0
const BOSS_SUPPLY_INTERVAL := 24.0
const BOSS_TURRET_INTERVAL := [1.35, 1.08, 0.86]
const BOSS_ENTRY := 2.15
const BOSS_VULNERABLE_AT := 1.85
const BOSS_PHASE_LOCK := .85
const BOSS_THRESHOLD := [.50]
const BOSS_THRESHOLD_MAJOR := [.64, .30]
const BOSS_CADENCE := [1.18, 0.96, 0.78]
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
	if stage <= 15:
		return BOSS_HP[clampi(boss, 0, 4)]
	var tier := maxf(0.0, float(stage - 15) / 3.0)
	return minf(BOSS_HP_CAP, BOSS_HP[clampi(boss, 0, 4)] * (1.0 + .12 * tier))

static func boss_thresholds(major: bool) -> Array:
	return BOSS_THRESHOLD_MAJOR if major else BOSS_THRESHOLD
