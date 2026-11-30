extends RefCounted
## 中央显示屏：把已提交的真实回合翻译成一块复古机台的信息屏。
## 只读快照，不认识钱包、不结算、不掷骰。所有金额都是已经到账的真实数字。

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const FruitWin = preload("res://scripts/garden_guard/s5_fruit_win_effect.gd")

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

## 中央屏沿同一条表现时间轴推进。
const IDLE := 0         # 待机：说明 + 待投入
const SPINNING := 1     # 主跑灯
const CONFIRM := 2      # 特殊类型已确认，尚未揭晓
const AWARDS := 3       # 逐项派奖（含累计金额）
const RESULT := 4       # 单次派彩结算
const AWARD_RESULT := 5 # 特殊派奖结算（累计金额不再重数）
const DRAW_LOCKED := 6  # 抽奖格闪烁，尚未展示类型
const TYPE_COLORS := {
	"random_big": Color("efce9d"), "train": Color("98dcc5"),
	"small_triple": Color("d9c9f3"), "large_triple": Color("efb79c"),
	"super": Color("ffe6a8"),
}
const FINISH_DURATIONS := {
	"random_big": .68, "train": .86, "small_triple": .82, "large_triple": 1.02, "super": 1.30,
}

static func close_time(kind: String) -> float:
	return float(FINISH_DURATIONS.get(kind, .65))

static func state_of(view) -> int:
	var a: Dictionary = view.fruit_round()
	if a.is_empty() or not a.spun or int(a.stop) < 0:
		return IDLE
	if view.motion == "spin" and view.elapsed < view.SPIN_TIME:
		return SPINNING
	if view.motion == "spin":
		if a.gifts.is_empty():
			return RESULT
		if view.elapsed < view.reveal_at:
			return DRAW_LOCKED
		return CONFIRM if view.elapsed < view.awards_at else AWARDS
	if not a.gifts.is_empty():
		return AWARD_RESULT
	return RESULT

## 语音与标题共用的真实类型。随机大图是「抽奖格 + 单个大图格」这一支。
static func special_name(a: Dictionary) -> String:
	var kind := str(a.get("special", ""))
	if kind == Rules.CHICKEN_SUPER:
		return Rules.SPECIAL_NAMES.super
	if not kind.is_empty():
		return str(Rules.SPECIAL_NAMES.get(kind, "特殊派奖"))
	if a.gifts.size() == 1:
		return "随机大图"
	if a.gifts.size() > 1:
		return "送灯"
	return ""

static func voice_kind(a: Dictionary) -> String:
	var kind := str(a.get("special", ""))
	if kind == Rules.CHICKEN_SUPER:
		return "super"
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
	view.total_label.visible = state == AWARD_RESULT or (state == AWARDS and (
		revealed > 0 or Rules.is_continuous_award(a) or Rules.chicken_base(a) > 0))
	view.box(PANEL, BED.lerp(GOLD, .10) if money_gold else BED.lerp(COOL, .10),
		GOLD if money_gold else COOL, 14)
	match state:
		IDLE:
			_draw_idle(view)
		SPINNING:
			_draw_spinning(view, invested)
		DRAW_LOCKED:
			line(view, "抽奖格已锁定", 264, 25, MINT)
		CONFIRM:
			_draw_title(view, a)
		AWARDS:
			_draw_special(view, a, revealed, invested, false, false)
		AWARD_RESULT:
			_draw_special(view, a, a.gifts.size(), invested, true, money_gold)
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
	line(view, "每项 %s 金币" % view.stake_hint, 276, 17, Kit.COIN_LIGHT)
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
	line(view, "本轮投入 %s 金币" % money(invested, false), 332, 13, Kit.COIN_LIGHT)

static func _draw_title(view, a: Dictionary) -> void:
	var kind := voice_kind(a)
	var tint: Color = TYPE_COLORS.get(kind, BRASS)
	var age: float = view.elapsed - view.reveal_at
	var open := ease(clampf(age / .24, 0.0, 1.0), .32)
	var face := Rect2(126, 173, 427, 167)
	view.box(face, BED.darkened(.16), Color(tint, .58), 12, 2)
	var center := Vector2(340, 222)
	match kind:
		"random_big":
			view.draw_arc(center, 32 * open, 0, TAU, 36, tint, 2.0, true)
			view.draw_circle(center, 22 * open, Color(tint, .12), true, -1, true)
			for side in [-1, 1]:
				var tab := center + Vector2(side * 37 * open, 0)
				view.draw_line(tab + Vector2(0, -16), tab + Vector2(0, 16), tint, 3, true)
		"train":
			for y in [-8, 8]:
				view.draw_line(center + Vector2(-124, y), center + Vector2(124, y), Color(tint, .65), 2, true)
			var offset := fposmod(age * 50, 20.0)
			for i in range(12):
				var x := -118 + i * 20 + offset
				view.draw_line(center + Vector2(x, -12), center + Vector2(x, 12), Color(tint, .45), 3)
			for i in range(3):
				view.box(Rect2(center + Vector2(-66 + i * (27 + open * 6), -16), Vector2(24, 28)),
					BED, tint, 4, 2)
			var nose := center + Vector2(47, 0)
			view.draw_colored_polygon(PackedVector2Array([nose + Vector2(14, 0), nose + Vector2(-7, -12),
				nose + Vector2(-7, 12)]), tint)
		"small_triple":
			for i in range(3):
				var pin := center + Vector2((i - 1) * 63.0, -11 if i == 1 else 7)
				view.draw_circle(pin, 20 * open, Color(tint, .17), true, -1, true)
				view.draw_arc(pin, 20 * open, 0, TAU, 24, tint, 2.0, true)
				_diamond(view, pin, 7 * open, tint)
		"large_triple":
			for side in [-1, 1]:
				var wing := center + Vector2(side * (38 + open * 24), 0)
				view.box(Rect2(wing - Vector2(20, 20), Vector2(40, 40)), BED, tint, 3, 2)
			_diamond(view, center, 32 * open, tint)
			_diamond(view, center, 21 * open, BED)
		"super":
			for i in range(8):
				var direction := Vector2.from_angle(float(i) * TAU / 8.0)
				var ray := Vector2(direction.x * 101, direction.y * 30)
				view.draw_line(center + ray * .38, center + ray * open, Color(tint, .63), 2.5, true)
			_diamond(view, center, 22 * open, tint)
	for side in [-1, 1]:
		var pin := Vector2(340 + side * 177, 289)
		_diamond(view, pin, 5, tint)
	line(view, special_name(a), 306 - 7 * open, 52, tint)
	view.draw_line(Vector2(340 - 114 * open, 321), Vector2(340 + 114 * open, 321), Color(tint, .64), 2, true)

static func _diamond(view, center: Vector2, radius: float, tone: Color) -> void:
	view.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -radius), center + Vector2(radius, 0),
		center + Vector2(0, radius), center + Vector2(-radius, 0)]), tone)

static func _draw_special(view, a: Dictionary, revealed: int, invested: int, closed: bool, profit: bool) -> void:
	var kind := voice_kind(a)
	var tint: Color = TYPE_COLORS.get(kind, BRASS)
	if closed and not profit:
		tint = Color("aabcad")
	line(view, special_name(a), 181, 16, tint)
	var total := int(a.paid) if closed else int(view.fruit_shown_total())
	var amount_rect := Rect2(133, 180, 414, 52)
	if kind == "random_big":
		amount_rect = Rect2(284, 235, 258, 61)
	_draw_close(view, kind, tint, closed, profit)
	if view.total_label.visible:
		_set_total(view, total, profit, amount_rect)
	match kind:
		"random_big":
			_draw_random_big(view, a, revealed, tint, closed)
		"small_triple":
			_draw_small_triple(view, a, revealed, tint)
		"large_triple":
			_draw_large_triple(view, a, revealed, tint)
		"super":
			if a.special == Rules.CHICKEN_SUPER:
				_draw_train(view, a, revealed, tint)
			else:
				_draw_super(view, a, revealed, tint)
		_:
			_draw_train(view, a, revealed, tint)
	var footer := "已确认 %d / %d" % [revealed, a.gifts.size()]
	if closed:
		footer = "本轮结算  ·  投入 %s  ·  %s" % [money(invested, false), net_phrase(total - invested)]
	elif Rules.is_continuous_award(a):
		footer = "本轮累计获得  ·  %s" % footer
	else:
		footer += "  ·  累计获得"
	line(view, footer, 346, 12, Kit.COIN_LIGHT if closed else MINT)

static func _set_total(view, total: int, profit: bool, rect: Rect2) -> void:
	var label: Label = view.total_label
	label.position = rect.position
	label.size = rect.size
	label.text = money(total, true)
	var points: int = 43 + view.font_size_bonus
	var font := label.get_theme_font("font")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	if width > rect.size.x - 16:
		points = maxi(22, floori(points * (rect.size.x - 16) / width))
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", Kit.COIN_LIGHT)
	label.material = view.total_ink if profit else null

static func _portrait(view, a: Dictionary, index: int, center: Vector2, extent: float, tint: Color = Color.WHITE) -> void:
	var tile: Array = Rules.TRACK[int(a.gifts[index])]
	var portrait: Texture2D = view.replay_portrait if int(tile[0]) == Rules.REPLAY else view.portraits[int(tile[0])]
	view.draw_texture_rect(portrait, view.fitted_portrait(portrait, center, extent), false, tint)

static func _hit(view, a: Dictionary, index: int, length: float) -> float:
	return FruitWin.envelope(view.fruit_lamp_hit_age(a, int(a.gifts[index])), length)

static func _draw_random_big(view, a: Dictionary, revealed: int, tint: Color, closed: bool) -> void:
	var center := Vector2(205, 259)
	view.draw_circle(center, 64, Color(tint, .09), true, -1, true)
	view.draw_arc(center, 63, 0, TAU, 54, Color(tint, .72), 2, true)
	if revealed == 0:
		view.draw_arc(center, 51, view.elapsed * 4, view.elapsed * 4 + PI * .7, 24, tint, 3, true)
		view.ink("等待开图", Vector2(283, 267), 25, DIM, 257, true)
		return
	var hit := 0.0 if closed else _hit(view, a, 0, .30)
	_portrait(view, a, 0, center, 119 - hit * 24)
	var odds := int(Rules.TRACK[a.gifts[0]][1])
	view.ink("实际倍率 ×%d" % odds, Vector2(282, 220), 17, tint, 260, true)
	view.ink("本轮获得", Vector2(282, 315), 14, MINT, 260, true)

static func _draw_train(view, a: Dictionary, revealed: int, tint: Color) -> void:
	var count: int = a.gifts.size()
	var gap := minf(34, 374.0 / maxf(1, count - 1))
	var left := 340 - (count - 1) * gap * .5
	for y in [303, 315]:
		view.draw_line(Vector2(140, y), Vector2(540, y), Color(tint, .32), 2, true)
	for i in range(count):
		var center := Vector2(left + i * gap, 309)
		var shade := Color(DIM, .38)
		if i < revealed:
			shade = tint if view.fruit_award(i) > 0 else DIM
		view.box(Rect2(center - Vector2(5, 8), Vector2(10, 16)), shade, BED, 3, 1)
	if revealed == 0:
		line(view, "全圈派奖" if a.special == Rules.CHICKEN_SUPER else "列车发车", 273, 18, tint)
		return
	var index := revealed - 1
	view.box(Rect2(184, 236, 312, 56), Color(tint, .10), Color(tint, .45), 8, 1)
	_portrait(view, a, index, Vector2(222, 264), 44)
	var unit := "格" if a.special == Rules.CHICKEN_SUPER else "节"
	view.ink("第 %d %s" % [revealed, unit], Vector2(254, 270), 14, tint, 92)
	view.ink(money(view.fruit_award(index)), Vector2(340, 273), 24,
		Kit.COIN_LIGHT, 142, true)

static func _draw_small_triple(view, a: Dictionary, revealed: int, tint: Color) -> void:
	var pins := [Vector2(204, 277), Vector2(340, 267), Vector2(476, 277)]
	view.draw_polyline(PackedVector2Array(pins), Color(tint, .43), 3, true)
	for i in range(a.gifts.size()):
		var center: Vector2 = pins[i]
		var locked := i < revealed
		var hit := _hit(view, a, i, .25) if locked else 0.0
		var shade := tint if locked else COOL
		view.draw_circle(center, 35, BED.darkened(.16), true, -1, true)
		view.draw_arc(center, 35, 0, TAU, 40, shade, 2.5, true)
		if locked:
			_portrait(view, a, i, center + Vector2(0, -8 * hit), 61)
			view.ink(money(view.fruit_award(i)), center + Vector2(-60, 51), 16, Kit.COIN_LIGHT, 120, true)
		else:
			_diamond(view, center, 8, shade)

static func _draw_large_triple(view, a: Dictionary, revealed: int, tint: Color) -> void:
	# Centre gate first, then the two wings, in committed order.
	var gates := [Rect2(277, 228, 126, 99), Rect2(144, 244, 124, 83), Rect2(412, 244, 124, 83)]
	for i in range(a.gifts.size()):
		var rect: Rect2 = gates[i]
		var center := rect.get_center()
		var locked := i < revealed
		view.box(rect, Color(tint, .12) if locked else BED.darkened(.21), tint if locked else COOL, 5, 2)
		if locked:
			_portrait(view, a, i, center - Vector2(0, 9), 61 if i == 0 else 51)
			view.ink(money(view.fruit_award(i)), Vector2(rect.position.x, rect.end.y - 7), 16, Kit.COIN_LIGHT, rect.size.x, true)
		var flight: int = view.flight_index()
		if not locked or _hit(view, a, i, .42) > 0.0:
			var opening := 0.0
			if locked:
				opening = 1 - _hit(view, a, i, .42)
			elif flight == i:
				var timing: Vector3 = view.award_times[i]
				opening = .16 * smoothstep(timing.x, timing.z, view.elapsed)
			var leaf := (rect.size.x * .5 - 3) * (1 - opening)
			for side in [-1, 1]:
				var left := rect.position.x + 2 if side < 0 else rect.end.x - 2 - leaf
				view.draw_rect(Rect2(left, rect.position.y + 3, leaf, rect.size.y - 6), BED.lightened(.085))
				view.draw_line(Vector2(left + leaf * .5, rect.position.y + 13),
					Vector2(left + leaf * .5, rect.end.y - 13), Color(tint, .50), 1, true)

static func _draw_super(view, a: Dictionary, revealed: int, tint: Color) -> void:
	for i in range(a.gifts.size()):
		var lane := Rect2(124 + (i % 4) * 109, 232 + floori(i / 4.0) * 48, 105, 43)
		var locked := i < revealed
		var hit := _hit(view, a, i, .26) if locked else 0.0
		view.box(lane, Color(tint, .10) if locked else BED.darkened(.22),
			Color(tint, .67) if locked else Color(COOL, .65), 6, 1)
		if not locked:
			_diamond(view, lane.get_center(), 4, COOL)
			continue
		if hit > 0.0:
			view.draw_rect(lane.grow(-3), Color(tint, .12 * hit))
		_portrait(view, a, i, lane.position + Vector2(21, 21), 32 + 3 * hit)
		var value: int = view.fruit_award(i)
		view.ink(money(value), lane.position + Vector2(40, 27), 13, Kit.COIN_LIGHT, 62, true)

static func _draw_close(view, kind: String, tint: Color, closed: bool, profit: bool) -> void:
	if not closed or not view.fruit_win.active:
		return
	var progress: float = clampf(view.fruit_win.time / close_time(kind), 0.0, 1.0)
	var shade := Color(tint, (1 - progress) * (.74 if profit else .42))
	match kind:
		"random_big":
			view.draw_arc(Vector2(205, 259), 67, -PI / 2, -PI / 2 + TAU * progress, 48, shade, 2, true)
		"train":
			var width := 204 * (1.0 - pow(1 - progress, 3))
			view.draw_line(Vector2(340 - width, 330), Vector2(340 + width, 330), shade, 2, true)
		"small_triple":
			for i in range(3):
				_diamond(view, Vector2(204 + i * 136, 234 - sin(progress * PI) * 10), 4, shade)
		"large_triple":
			for side in [-1, 1]:
				var x: float = 340 + side * lerpf(210, 134, progress)
				view.draw_line(Vector2(x, 191), Vector2(x, 224), shade, 5, true)
		"super":
			var radius := 51 + 155 * progress
			view.draw_rect(Rect2(340 - radius, 185, radius * 2, 45), shade, false, 2, true)

## 单次派彩：最大数字是真实派彩，倍率退到脚注，净盈亏落在明细行。
static func _draw_result(view, a: Dictionary, invested: int, net: int, money_gold: bool) -> void:
	var settled: bool = view.motion.is_empty() and not view.fruit_win.active
	var paid := int(a.paid)
	line(view, "本轮获得" if paid > 0 else "本轮未获得金币", 183, 20, GOLD if money_gold else INK)
	var lamp := int(a.stop)
	var odds := int(Rules.TRACK[lamp][1])
	# 倍率降级为标题行右端的辅助信息，不参与金币数字的视觉中心。
	view.ink("×%d" % odds, Vector2(LEFT + SPAN - 76, 183), 13, AMBER, 76, true)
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
	line(view, "投入 %s  ·  %s" % [money(invested, false), net_phrase(net)], 344, 13, Kit.COIN_LIGHT)
