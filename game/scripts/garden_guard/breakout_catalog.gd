extends RefCounted
const Limits := preload("res://scripts/garden_guard/s5_arcade_limits.gd")

const BRICKS := {
	"F": [1, 5, "e67e55"],
	"W": [2, 5, "d19a5e"],
	"S": [3, 5, "9db58a"],
	"X": [1, 5, "eb9f55"],
	"G": [2, 9, "ffcf65"],
	"L": [1, 5, "bca2e4"],
	"#": [0, 0, "7f9b83"],
}
# Name, seconds (or instant), strength, tint, drop weight.
const POWERS := {
	"triple": ["三重球", 0.0, 3, "a3e6e5", 13],
	"storm": ["弹球风暴", 0.0, 6, "8ec9ff", 5],
	"fire": ["火焰穿透", 11.0, 2, "ff9565", 10],
	"blast": ["爆炸球", 10.0, 52, "ffb885", 8],
	"wide": ["巨型挡板", 13.0, 1.56, "b9dc80", 14],
	"slow": ["弹球减速", 10.0, .73, "95d8ec", 11],
	"magnet": ["磁力挡板", 12.0, 1.9, "f7aaca", 9],
	"net": ["底部保护网", 14.0, 2, "95e4bb", 12],
	"gold": ["黄金球", 11.0, 2, "ffdf76", 9],
	"rapid": ["自动连射", 10.0, .28, "edb0f7", 9],
}
const MAX_BALLS := 8
const MAX_DROPS := 12
const MAX_SHOTS := 8
const DROP_CHANCE := 0.20
const DROP_SPEED := 96.0
const DROP_INTERVAL := .42
const CHAIN_RADIUS := 59.0
const BOLT_SPEED := 510.0
## Endless runs need headroom: the score keeps climbing past the coin tiers.
const SCORE_CAP := Limits.SCORE
const MAX_STAGE := Limits.STAGE
## Timed effects, in the order the bottom bar shows them.
const POWER_ORDER := ["triple", "storm", "fire", "blast", "wide", "slow", "magnet", "net",
	"gold", "rapid"]
## One line per effect, used by the pickup hover tips.
const POWER_HELP := {
	"triple": "立刻多两颗弹球",
	"storm": "一次铺开六颗弹球",
	"fire": "弹球穿透砖块，伤害翻倍",
	"blast": "撞到的砖会炸开周围",
	"wide": "挡板左右变长",
	"slow": "弹球变慢，更容易接",
	"magnet": "接住弹球，稍后弹出",
	"net": "底部织网，接住两次落球",
	"gold": "击碎砖块得分翻倍",
	"rapid": "挡板两侧自动连射",
}
## Coin tiers of the score, mirrored from the arcade economy. The view test
## asserts these stay equal to `Arcade.GOALS.play_ball` and `ARCADE_COINS`.
const TIERS := [30, 60]
const TIER_COINS := [2, 4, 7]
## Boards live in `breakout_levels.gd`: five handcrafted, then endless.
