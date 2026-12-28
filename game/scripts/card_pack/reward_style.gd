extends RefCounted

enum Profit { LOSS, EVEN, SMALL, HIGH, EXCEPTIONAL }

# 各档包价为 19 / 39 / 79。首获加成后的单卡实际金额用于计算表现。
const CARD_HIGH_RATIO := 0.45
const CARD_TOP_RATIO := 1.25
const HIGH_PROFIT_MIN := 15
const HIGH_PROFIT_RATIO := 0.5
const TOP_PROFIT_MIN := 55
const TOP_PROFIT_RATIO := 2.0

const CARD_FONT := [40, 44, 46]
const CARD_DELAY := 0.07
const EPIC_VALUE_DELAY := 0.56
const LEGENDARY_VALUE_DELAY := 0.80
const BULK_FLIP_SPEED := 2.05
const BULK_STEP_GAP := 0.05
const CARD_ROLL := [0.0, 0.14, 0.21]
const CARD_PEAK := [1.12, 1.18, 1.24]
const CARD_POP_UP := 0.08
const CARD_POP_DOWN := 0.12
const CARD_SPARKS := [3, 6, 9]
const TRANSFER_TIME := [0.22, 0.28, 0.34]
const COUNT_TIME := [0.12, 0.17, 0.23]
const NET_ROLL := [0.0, 0.0, 0.0, 0.18, 0.24]
const WALLET_COINS := [3, 4, 6, 9, 14]
const WALLET_TIME := [0.34, 0.37, 0.45, 0.56, 0.68]
const GOLD := Color("ffdb82")
const NEUTRAL := Color("d8cbb6")

static func card_tier(value: int, cost: int, star: int = 0) -> int:
	var basis := maxi(1, cost)
	var tier := 0
	if value >= maxi(25, ceili(basis * CARD_TOP_RATIO)):
		tier = 2
	elif value >= maxi(8, ceili(basis * CARD_HIGH_RATIO)):
		tier = 1
	if star >= 5:
		return 2
	if star == 4:
		return maxi(1, tier)
	return tier

static func profit_tier(net: int, cost: int) -> int:
	if net < 0:
		return Profit.LOSS
	if net == 0:
		return Profit.EVEN
	if net >= maxi(TOP_PROFIT_MIN, ceili(cost * TOP_PROFIT_RATIO)):
		return Profit.EXCEPTIONAL
	if net >= maxi(HIGH_PROFIT_MIN, ceili(cost * HIGH_PROFIT_RATIO)):
		return Profit.HIGH
	return Profit.SMALL
