extends RefCounted
## 玩家可见的奖励措辞。只拼装展示文字，不参与任何结算、不读写存档。
## 规则：正常游戏收益一律用「获得 / 中奖 / 净赚」；「返还」只留给真实退款。

const CoinFormat = preload("res://scripts/garden_guard/economy/rules.gd")

## 带正负号的金额，千位分隔。
static func signed(amount: int) -> String:
	var prefix := "+" if amount > 0 else ""
	return prefix + CoinFormat.format(amount)

## 第一层：本轮实际收益。亏损与持平不得写成“净赚”。
static func net_title(net: int, unit: String) -> String:
	if net > 0:
		return "赚取 %s %s" % [CoinFormat.format(net), unit]
	if net < 0:
		return "净损失 %s %s" % [CoinFormat.format(-net), unit]
	return "收支持平"

## 第二层：中奖总额、本轮消耗、当前余额。
static func net_detail(prize: int, cost: int, balance: int, unit: String) -> String:
	var parts := PackedStringArray()
	parts.append("获得 %s 金币" % CoinFormat.format(prize))
	parts.append("投入 %s 金币" % CoinFormat.format(cost))
	parts.append("当前 %s %s" % [CoinFormat.format(balance), unit])
	return "  ·  ".join(parts)

## 通关 / 成绩 / 首通等正常金币奖励。
static func gain(amount: int, unit: String = "金币", verb: String = "获得") -> String:
	return "%s%s %s" % [verb, unit, signed(amount)]

## 真实退款、取消与异常回滚，才允许出现「退回」。
static func refunded(amount: int, unit: String = "金币") -> String:
	return "已退回%s %s" % [unit, CoinFormat.format(amount)]
