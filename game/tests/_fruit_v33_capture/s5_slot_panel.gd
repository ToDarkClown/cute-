extends RefCounted
## 中央显示屏：把已提交的真实回合翻译成一块复古机台的信息屏。
## 只读快照，不认识钱包、不结算、不掷骰。所有金额都是已经到账的真实数字。

const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const FruitWin = preload("res://tests/_fruit_v33_capture/s5_fruit_win_effect.gd")

const PANEL := Rect2(109, 159, 461, 199)
const SPAN := 441.0
const LEFT := 119.0
const INK := Color("fff2c3")
const MINT := Color("c9e8a7")
const GOLD := Color("ffc464")
const AMBER := Color("af702c")
const BRASS := Color("d8b06a")
const DIM := Color("8fa08a")
const BED := Color("152e29")
const COOL := Color("52735b")

## 中央屏的六种状态。演出只在这些状态之间按时间轴单向推进。
const IDLE := 0         # 待机：说明 + 待投入
const SPINNING := 1     # 主跑灯
const CONFIRM := 2      # 特殊类型已确认，尚未揭晓
const AWARDS := 3       # 逐项派奖（含累计金额）
const RESULT := 4       # 单次派彩结算
const AWARD_RESULT := 5 # 多次派奖结算（累计金额不再重数）

static func state_of(view) -> int:
	var a: Dictionary = view.fruit_round()
	if a.is_empty() or not a.spun or int(a.stop) < 0:
		return IDLE
	if view.motion == "spin" and view.elapsed < view.SPIN_TIME:
		return SPINNING
	if view.motion == "spin":
		if a.gifts.is_empty():
			return RESULT
		return AWARDS if view.revealed_gifts() > 0 else CONFIRM
	if a.gifts.size() > 1:
		return AWARD_RESULT
	return RESULT

## 语音与标题共用的真实类型。随机大图是「抽奖格 + 单个大图格」这一支。
static func special_name(a: Dictionary) -> String:
	var kind := str(a.get("special", ""))
	if not kind.is_empty():
		return str(Rules.SPECIAL_NAMES.get(kind, "特殊派奖"))
	if a.gifts.size() == 1:
		return "随机大图"
	if a.gifts.size() > 1:
		return "送灯"
	return ""

static func voice_kind(a: Dictionary) -> String:
	var kind := str(a.get("special", ""))
	if not kind.is_empty():
		return kind
	return "random_big" if a.gifts.size() == 1 else ""

static func money(amount: int, show_plus: bool = true) -> String:
	return FruitWin.coin_text(amount, show_plus)

## 亏损与持平绝不写成「赚取 / 净赚」。这里只拼装文字，不参与结算。
static func net_phrase(net: int) -> String:
	if net > 0:
		return "净赚 " + money(net, true)
	if net < 0:
		return "净亏 " + money(-net, false)
	return "收支持平"

static func line(view, text: String, baseline: float, points: int, shade: Color) -> void:
	view.ink(text, Vector2(LEFT, baseline), points, shade, SPAN, true)

static func draw(view) -> void:
	var a: Dictionary = view.fruit_round()
	var state := state_of(view)
	var invested := Rules.bet_total(a.staked)
	var net := int(a.paid) - invested
	var revealed: int = view.revealed_gifts() if state == AWARDS else a.gifts.size()
	# 派彩真正揭完之前不按最终盈亏上色：特殊类型的颜色只是机台结构色。
	var closed: bool = state == RESULT or state == AWARD_RESULT
	var money_gold: bool = closed and net > 0
	view.total_label.visible = state == CONFIRM or state == AWARDS or state == AWARD_RESULT
	view.box(PANEL, BED.lerp(GOLD, .10) if money_gold else BED.lerp(COOL, .10),
		GOLD if money_gold else COOL, 14)
	match state:
		IDLE:
			_draw_idle(view)
		SPINNING:
			_draw_spinning(view, invested)
		CONFIRM:
			_draw_multi(view, a, 0, invested, money_gold, true)
		AWARDS:
			_draw_multi(view, a, revealed, invested, money_gold, false)
		AWARD_RESULT:
			_draw_multi(view, a, a.gifts.size(), invested, money_gold, false)
		_:
			_draw_result(view, a, invested, net, money_gold)
	_draw_glass(view)

## 玻璃屏：内暗角 + 一道斜向反光。透明度压得很低，只加质感，不影响读数。
static func _draw_glass(view) -> void:
	var inner := PANEL.grow(-6)
	view.band(Rect2(inner.position.x, inner.position.y, inner.size.x, 22),
		Color(1.0, .95, .82, .07), Color(1.0, .95, .82, 0.0))
	view.band(Rect2(inner.position.x, inner.end.y - 26, inner.size.x, 26),
		Color(0, 0, 0, 0.0), Color(0, 0, 0, .12))
	view.draw_colored_polygon(PackedVector2Array([
		Vector2(inner.position.x + 34, inner.position.y),
		Vector2(inner.position.x + 96, inner.position.y),
		Vector2(inner.position.x + 18, inner.end.y),
		Vector2(inner.position.x - 44, inner.end.y)]), Color(1, 1, 1, .035))

static func _draw_idle(view) -> void:
	line(view, "押选底部角色", 232, 24, MINT)
	line(view, "每项 %s 金币" % view.stake_hint, 276, 17, INK)
	line(view, "转向抽奖格触发特殊派奖", 318, 12, DIM)

static func _draw_spinning(view, invested: int) -> void:
	line(view, "正在跑灯", 226, 24, MINT)
	line(view, "等待停灯", 262, 16, INK)
	# 一排跑动指示点：只用真实时间驱动，不透露任何结果。
	var beat: float = view.elapsed * .85
	for i in range(11):
		var lit := 1.0 - fposmod(beat - i * .09, 1.1)
		lit = clampf(lit, 0.0, 1.0)
		view.draw_circle(Vector2(340.0 + (i - 5) * 24.0, 296), 3.0 + 2.4 * lit,
			Color(GOLD, .16 + .74 * lit), true, -1, true)
	line(view, "本轮投入 %s 金币" % money(invested, false), 332, 13, Color("e8dcc0"))

## 多次派奖共用一套骨架：类型名 → 本轮累计获得 → 结果构图 → 进度与投入。
## 不同特殊类型只替换中间构图，累计金额永远停在同一位置。
static func _draw_multi(view, a: Dictionary, revealed: int, invested: int, money_gold: bool, confirm: bool) -> void:
	line(view, special_name(a), 182, 20, GOLD if money_gold else BRASS)
	line(view, "本轮累计获得", 204, 11, Color("d8e4c4"))
	_set_total(view, view.fruit_shown_total(), money_gold)
	_draw_composition(view, a, revealed)
	var footer := "已揭晓 %d / %d  ·  投入 %s" % [revealed, a.gifts.size(), money(invested, false)]
	if not confirm and revealed >= a.gifts.size():
		footer += "  ·  " + net_phrase(int(a.paid) - invested)
	line(view, footer, 346, 12, INK if revealed >= a.gifts.size() else MINT)

## 数字区域按最终总额预留宽度，累计增长时不会把整行推来推去。
static func _set_total(view, total: int, money_gold: bool) -> void:
	var label: Label = view.total_label
	label.text = money(total, true) if total > 0 else "0"
	label.modulate.a = 1.0 if total > 0 else .55
	var points: int = 40 + view.font_size_bonus
	var font := label.get_theme_font("font")
	var widest := money(maxi(total, int(view.fruit_round().paid)), true)
	var width := font.get_string_size(widest, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	if width > PANEL.size.x - 60.0:
		points = maxi(22, floori(points * (PANEL.size.x - 60.0) / width))
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", Color("fff2c3"))
	label.material = view.total_ink if money_gold else null

static func _draw_composition(view, a: Dictionary, revealed: int) -> void:
	match voice_kind(a):
		"super":
			_draw_super(view, a, revealed)
		"large_triple", "small_triple":
			_draw_triple(view, a, revealed, a.special == "large_triple")
		"train":
			_draw_train(view, a, revealed)
		"random_big":
			_draw_random_big(view, a, revealed)
		_:
			_draw_train(view, a, revealed)

## 随机大图：一张脸就是构图，倍率与实得金额跟在下面。
static func _draw_random_big(view, a: Dictionary, revealed: int) -> void:
	if revealed <= 0:
		line(view, "抽奖格已锁定 · 等待开图", 300, 14, DIM)
		return
	var lamp := int(a.gifts[0])
	var tile: Array = Rules.TRACK[lamp]
	var portrait: Texture2D = view.portraits[int(tile[0])]
	var center := Vector2(340, 282)
	var hit := FruitWin.envelope(view.fruit_lamp_hit_age(a, lamp), .30)
	view.draw_texture_rect(portrait, view.fitted_portrait(portrait, center, 58.0 + hit * 6.0), false)
	line(view, "×%d 倍率" % int(tile[1]), 334, 13, AMBER)

## 开火车：保留最近三节车厢，卡片里带节次，累计金额在上方持续刷新。
static func _draw_train(view, a: Dictionary, revealed: int) -> void:
	if revealed <= 0:
		line(view, "抽奖格已锁定 · 列车待发", 300, 14, DIM)
		return
	var count := mini(a.gifts.size(), 3)
	var first := maxi(0, revealed - count)
	for i in range(first, revealed):
		var center := Vector2(340 + (float(i - first) - (count - 1) * .5) * 140, 292)
		_draw_card(view, a, i, Rect2(center + Vector2(-62, -31), Vector2(124, 62)),
			view.fruit_lamp_hit_age(a, a.gifts[i]), str(i + 1))

## 三元：三张等宽卡片；大三元换成更厚的黄铜框。
static func _draw_triple(view, a: Dictionary, revealed: int, brass: bool) -> void:
	if revealed <= 0:
		line(view, "抽奖格已锁定 · 三元待揭", 300, 14, DIM)
		return
	# 三个位置从一开始就占好，未揭晓的只是空槽，不会因为补位而让整排漂移。
	for i in range(a.gifts.size()):
		var center := Vector2(340 + (i - (a.gifts.size() - 1) * .5) * 150, 292)
		var rect := Rect2(center + Vector2(-68, -33), Vector2(136, 66))
		if i < revealed:
			_draw_card(view, a, i, rect, view.fruit_lamp_hit_age(a, a.gifts[i]), "", brass)
		else:
			_draw_slot(view, rect)

## 超级大奖：八位角色一字排开，这是唯一一次「全员」构图。
static func _draw_super(view, a: Dictionary, revealed: int) -> void:
	if revealed <= 0:
		line(view, "抽奖格已锁定 · 八位角色待揭", 300, 14, DIM)
		return
	var count: int = a.gifts.size()
	var spacing := minf(50.0, 384.0 / maxf(1.0, float(count)))
	for i in range(count):
		var center := Vector2(340 + (i - (count - 1) * .5) * spacing, 274)
		if i >= revealed:
			view.draw_circle(center, 17.0, Color(BED.lightened(.18), .85), true, -1, true)
			view.draw_arc(center, 17.0, 0, TAU, 18, Color(COOL, .8), 1.4, true)
			continue
		var lamp := int(a.gifts[i])
		var tile: Array = Rules.TRACK[lamp]
		var portrait: Texture2D = view.portraits[int(tile[0])]
		var hit := FruitWin.envelope(view.fruit_lamp_hit_age(a, lamp), .26)
		view.draw_texture_rect(portrait, view.fitted_portrait(portrait, center, 36.0 + hit * 4.0), false)
		view.ink("×%d" % (int(tile[1]) * int(Rules.schedule.fruit.super_factor)),
			Vector2(center.x - spacing * .5, 322), 10, GOLD, spacing, true)

static func _draw_slot(view, rect: Rect2) -> void:
	view.box(rect, Color("11231e"), Color(COOL, .55), 9, 1)
	view.draw_line(rect.position + Vector2(12, rect.size.y * .5), Vector2(rect.end.x - 12, rect.position.y + rect.size.y * .5),
		Color(COOL, .35), 1.0, true)

static func _draw_card(view, a: Dictionary, index: int, card: Rect2, age: float, ordinal: String, brass: bool = false) -> void:
	var lamp := int(a.gifts[index])
	var tile: Array = Rules.TRACK[lamp]
	var hit := FruitWin.envelope(age, .24)
	var border := BRASS.lerp(GOLD, hit) if brass else GOLD.darkened(.32 - .22 * hit)
	view.box(card, BED, border, 9, 3 if brass else 2)
	var portrait: Texture2D = view.replay_portrait if int(tile[0]) == Rules.REPLAY else view.portraits[int(tile[0])]
	var image_center := card.position + Vector2(30, card.size.y * .5)
	view.draw_texture_rect(portrait, view.fitted_portrait(portrait, image_center, 30.0 + hit * 4.0), false)
	var right := card.position.x + 56.0
	var width := card.size.x - 62.0
	if not ordinal.is_empty():
		view.ink("#" + ordinal, Vector2(right, card.position.y + 15), 10, DIM, width)
	var odds := "抽奖格" if int(tile[0]) == Rules.REPLAY else "×%d" % int(tile[1])
	view.ink(odds, Vector2(right, card.position.y + 30), 12, GOLD, width)
	view.ink(FruitWin.coin_text(view.fruit_award(index), true), Vector2(right, card.position.y + 52), 15, INK, width)

## 单次派彩：最大数字是真实派彩，倍率退到脚注，净盈亏落在明细行。
static func _draw_result(view, a: Dictionary, invested: int, net: int, money_gold: bool) -> void:
	var settled: bool = view.motion.is_empty() and not view.fruit_win.active
	var paid := int(a.paid)
	line(view, "本轮获得" if paid > 0 else "本轮未获得金币", 183, 20, GOLD if money_gold else INK)
	var lamp: int = int(a.stop) if a.gifts.is_empty() else int(a.gifts[0])
	var odds := int(Rules.TRACK[lamp][1])
	if a.special == "super":
		odds *= int(Rules.schedule.fruit.super_factor)
	# 倍率降级为标题行右端的辅助信息，不参与金币数字的视觉中心。
	view.ink("×%d" % odds, Vector2(LEFT + SPAN - 76, 183), 13, AMBER, 76, true)
	# 特殊类型名留在倍率下方，右对齐成一列，不占肖像与数字的行。
	if not a.gifts.is_empty():
		view.ink(special_name(a), Vector2(LEFT + SPAN - 90, 204), 11, Color("d8e4c4"), 90, true)
	var age: float = 3.0 if settled else view.fruit_lamp_hit_age(a, lamp)
	view.draw_fruit_reveal(lamp, age, settled)
	# 倍率先在数字位闪一下，再折成脚注；随后同一位置开始数真实派彩。
	if not settled and age < FruitWin.NET_START:
		view.fruit_win.multiplier.visible = false
		view.fruit_win.show_multiplier(odds, age - FruitWin.MULTIPLIER_START,
			smoothstep(FruitWin.MULTIPLIER_START + FruitWin.MULTIPLIER_HOLD, FruitWin.NET_START, age),
			Vector2(340, 286), 21 + view.font_size_bonus)
		view.fruit_win.payout_label.hide()
		return
	var counted: float = 0.0 if settled else age - FruitWin.NET_START
	view.fruit_win.multiplier.hide()
	view.fruit_win.show_payout(paid, money_gold, counted, 0.0 if settled else FruitWin.NET_COUNT,
		FruitWin.NET_BOUNCE, 286)
	line(view, "投入 %s  ·  %s" % [money(invested, false), net_phrase(net)], 344, 13,
		MINT if money_gold else Color("d5dfcf"))
