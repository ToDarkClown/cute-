extends RefCounted
## 中央大奖盘与中央收益显示器。
##
## 只读已提交的快照：不认识钱包、不结算、不掷骰、不临时抽奖。
## 八枚奖牌固定来自 `fruit_v4.json` 的 `central`，点亮只由真实奖励事件触发。

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const FruitWin = preload("res://scripts/garden_guard/s5_fruit_win_effect.gd")
const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")

## 中央显示器：整台机器的信息核心。金额永远占据最大的那块。
## 金额区按「墨迹」定位：数字以 `AMOUNT_INK_CENTER` 为中心排布，位数少时字号可以
## 撑到 48，位数多时按宽度自动收紧（`Cabinet.fit_points`），两种情况下都不会压到
## 上方标题（基线 330）和下方脚注（基线 398）。
const PANEL := Rect2(262, 297, 242, 106)
const AMOUNT_RECT := Rect2(264, 328, 238, 64)
const AMOUNT_CENTER_Y := 357.0
const AMOUNT_INK_CENTER := Cabinet.INK_CENTER
const AMOUNT_MAX_POINTS := 48
const AMOUNT_MIN_POINTS := 12
const RING := Rect2(150, 227, 466, 242)
const RING_INNER := Rect2(160, 237, 446, 222)
const PLATE_SIZE := Vector2(96, 28)

## 八枚固定铭牌的圆心（顺时针，从正上方开始）。顺序与 `central` 一致。
const SLOT_POSITIONS := [
	Vector2(383, 246), Vector2(528, 277), Vector2(588, 351), Vector2(528, 425),
	Vector2(383, 456), Vector2(238, 425), Vector2(178, 351), Vector2(238, 277),
]

const INK := Color("fff2c3")
const MINT := Color("c9e8a7")
const GOLD := Color("ffc464")
const AMBER := Color("c08a44")
const BRASS := Color("d8b06a")
const DIM := Color("9c8f74")
const BED := Color("102019")
const COOL := Color("3f5a49")

## 中央屏沿同一条表现时间轴推进。
const IDLE := 0         # 待机：说明 + 待投入
const SPINNING := 1     # 主跑灯
const CONFIRM := 2      # 特殊类型已确认，尚未揭晓
const AWARDS := 3       # 逐项派奖（含累计金额）
const RESULT := 4       # 单次派彩结算
const AWARD_RESULT := 5 # 特殊派奖结算（累计金额不再重数）
const DRAW_LOCKED := 6  # 抽奖格闪烁，尚未展示类型

const FINISH_DURATIONS := {
	"lucky_lamp": .68, "train": .86, "small_triple": .82, "large_triple": 1.02, "grand_slam": 1.30,
}

static func close_time(kind: String) -> float:
	return float(FINISH_DURATIONS.get("grand_slam" if kind == Rules.CHICKEN_SUPER else kind, .65))

static func state_of(view) -> int:
	var a: Dictionary = view.fruit_round()
	if a.is_empty() or not a.spun or int(a.stop) < 0:
		return IDLE
	# 有效改注之后上一局的结果已经让位给新的下注信息，面板回到待机。
	if view.get("hold_hidden") == true:
		return IDLE
	if view.motion == "spin" and view.elapsed < view.SPIN_TIME:
		return SPINNING
	if view.motion == "spin":
		if voice_kind(a).is_empty():
			return RESULT
		if view.elapsed < view.reveal_at:
			return DRAW_LOCKED
		return CONFIRM if view.elapsed < view.awards_at else AWARDS
	if not voice_kind(a).is_empty():
		return AWARD_RESULT
	return RESULT

static func special_name(a: Dictionary) -> String:
	return str(Rules.Fruit.config.awards.get(voice_kind(a), {}).get("name", ""))

static func voice_kind(a: Dictionary) -> String:
	return str(a.get("special", ""))

static func art_kind(a: Dictionary) -> String:
	return "grand_slam" if voice_kind(a) == Rules.CHICKEN_SUPER else voice_kind(a)

static func money(amount: int, show_plus: bool = true) -> String:
	return FruitWin.coin_text(amount, show_plus)

## 亏损与持平绝不写成「赚取 / 净赚」。这里只拼装文字，不参与结算。
static func net_phrase(net: int) -> String:
	if net > 0:
		return "净赚 " + money(net, true)
	if net < 0:
		return "净亏 " + money(-net, false)
	return "收支持平"

# ---------------------------------------------------------------- 中央奖盘

## 八枚固定铭牌。返回顺序与 `config.central` 一致，供第三阶段取锚点。
static func central_ids() -> Array:
	return Rules.Fruit.config.central.duplicate()

static func plate_center(index: int) -> Vector2:
	return SLOT_POSITIONS[index % SLOT_POSITIONS.size()]

static func plate_rect(index: int) -> Rect2:
	var size := PLATE_SIZE
	return Rect2(plate_center(index) - size * .5, size)

## 完整一层：背景层已经画好盘面时，只调用后两个。
static func draw(view) -> void:
	var a: Dictionary = view.fruit_round()
	draw_ring(view)
	draw_plates(view, a)
	draw_screen(view, a)

## 八角奖盘：内外两圈黄铜八边形 + 放射灯路 + 分度刻度。
## 八枚铭牌压在外圈上，中央显示器落在内圈正中。
static func octagon(center: Vector2, radii: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(8):
		var angle := -PI * .5 + float(index) * TAU / 8.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	return points

static func close_outline(points: PackedVector2Array, offset: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var closed := PackedVector2Array()
	for point in points:
		closed.append(point + offset)
	closed.append(points[0] + offset)
	return closed

static func draw_ring(view) -> void:
	var control: Control = view
	var center := Vector2(383, 351)
	var outer := octagon(center, Vector2(232, 120))
	var inner := octagon(center, Vector2(152, 80))
	# 盘面：一块压进木壳的深色金属板。
	control.draw_colored_polygon(outer, Color("08120d"))
	control.draw_colored_polygon(octagon(center, Vector2(214, 108)), Color("122019"))
	control.draw_colored_polygon(octagon(center, Vector2(160, 86)), Color("16261d"))
	control.draw_polyline(close_outline(outer), Color(Cabinet.BRASS_DEEP, .85), 3.0, true)
	control.draw_polyline(close_outline(outer, Vector2(-1, -1)), Color(Cabinet.BRASS, .45), 1.2, true)
	control.draw_polyline(close_outline(inner), Color(Cabinet.BRASS, .42), 1.4, true)
	control.draw_polyline(close_outline(octagon(center, Vector2(146, 76))), Color(Cabinet.BRASS_DEEP, .55), 1.0, true)
	# 八条放射灯路：每个铭牌一条，压在铭牌下面。
	for index in range(8):
		var from: Vector2 = inner[index]
		var to: Vector2 = outer[index]
		control.draw_line(from, to, Color(Cabinet.BRASS_DEEP, .55), 2.4, true)
		control.draw_line(from, to, Color(Cabinet.BRASS, .28), 1.0, true)
		var node := from.lerp(to, .62)
		control.draw_circle(node, 2.2, Color(Cabinet.AMBER, .34), true, -1, true)
	# 放射纹：内圈到外圈之间的 24 道极淡刻线，读作机械盘面的导光槽。
	for index in range(12):
		var angle := -PI * .5 + float(index) * TAU / 12.0
		var near := center + Vector2(cos(angle) * 158.0, sin(angle) * 84.0)
		var far := center + Vector2(cos(angle) * 206.0, sin(angle) * 104.0)
		control.draw_line(near, far, Color(Cabinet.BRASS, .14), 1.0, true)
	# 分度刻度：沿外八边形每条边排三根短刻线。
	for index in range(8):
		var p0 := outer[index]
		var p1 := outer[(index + 1) % 8]
		var inward := (center - p0.lerp(p1, .5)).normalized()
		for step in range(1, 3):
			var at := p0.lerp(p1, float(step) / 3.0)
			control.draw_line(at, at + inward * 5.0, Color(Cabinet.BRASS, .30), 1.0, true)
	# 四角装饰铆钉，落在外圈的斜边上。
	for index in [1, 3, 5, 7]:
		Cabinet.rivet(view, outer[index].lerp(inner[index], .28), 3.0)
	# 相邻铭牌之间压一条黄铜连桥：八角盘读作一台有线路的机器，而不是一块空板。
	for index in range(8):
		var head: Vector2 = SLOT_POSITIONS[index]
		var tail: Vector2 = SLOT_POSITIONS[(index + 1) % 8]
		var bow: Vector2 = head.lerp(tail, .5).lerp(center, .22)
		var previous := head
		for step in range(1, 9):
			var t := float(step) / 8.0
			var point := head.lerp(bow, t).lerp(bow.lerp(tail, t), t)
			control.draw_line(previous, point, Color(Cabinet.BRASS_DEEP, .32), 1.2, true)
			previous = point
		control.draw_circle(bow, 1.6, Color(Cabinet.BRASS, .30), true, -1, true)
	# 中央屏外的一圈导光槽：把显示器与奖盘在结构上连起来。
	control.draw_polyline(close_outline(octagon(center, Vector2(138, 72))), Color(Cabinet.BRASS, .20), 1.0, true)
	# 四个斜向空隙里的田园纹样：一枚极小的芽，不堆装饰。
	for index in [0, 2, 4, 6]:
		var mid: Vector2 = SLOT_POSITIONS[index].lerp(SLOT_POSITIONS[(index + 1) % 8], .5)
		var inward: Vector2 = (center - mid).normalized()
		var stem: Vector2 = mid + inward * 17.0
		control.draw_line(stem, stem + inward * 15.0, Color(Cabinet.BRASS, .24), 1.2, true)
		for side in [-1.0, 1.0]:
			var tip: Vector2 = stem + inward * 9.0 + Vector2(-inward.y, inward.x) * side * 7.0
			control.draw_line(stem + inward * 4.0, tip, Color(Cabinet.MINT, .26), 1.0, true)
			control.draw_circle(tip, 2.1, Color(Cabinet.MINT, .20), true, -1, true)

static func _near_plate(point: Vector2, pad: float) -> bool:
	for index in range(SLOT_POSITIONS.size()):
		var rect := plate_rect(index).grow(pad)
		if rect.has_point(point):
			return true
	return false

## 八枚大奖铭牌：默认是暗铜，点亮是暖金 + 亮灯珠 + 外溢光。
## `only_lit` 为真时只画会亮的铭牌：背景层已经铺过全部暗版。
static func draw_plates(view, a: Dictionary, only_lit: bool = false, font: Font = null,
		bonus: int = -1) -> void:
	var ink_font: Font = font if font != null else view.app.ui_theme.default_font
	var extra: int = bonus if bonus >= 0 else int(view.font_size_bonus)
	var ids: Array = central_ids()
	for index in range(ids.size()):
		var id: String = str(ids[index])
		var rect := plate_rect(index)
		var lit := lit_strength(view, a, id)
		if only_lit and lit < 0.02:
			continue
		var name: String = str(Rules.Fruit.config.awards.get(id, {}).get("name", id))
		if id == "jackpot" and str(a.get("special", "")) == "jackpot":
			name = "幸运彩金"
		# 默认状态也要有金属感：暗铜底板 + 一条稳定的受光，不靠点亮才看得见文字。
		if lit > 0.02:
			Cabinet.disc(view, rect.get_center(), rect.size.x * .62, Color(Cabinet.AMBER, .12 * lit))
		Cabinet.plate(view, rect, 7, maxf(lit, .30))
		if lit > 0.02:
			# 点亮：铭牌内部透光 + 内沿亮线，不是只把边框调亮。
			(view as Control).draw_rect(rect.grow(-2), Color(Cabinet.AMBER_HOT, .16 * lit), true)
			Cabinet.box(view, rect.grow(-1), Color.TRANSPARENT, Color(Cabinet.BRASS_GLOW, .55 * lit), 8, 1)
		# 左侧一枚等级徽记，右端留给文字：读起来才像一块铸出来的铭牌。
		var badge := Vector2(rect.position.x + 10, rect.get_center().y)
		view.draw_colored_polygon(PackedVector2Array([
			badge + Vector2(0, -5), badge + Vector2(4, 0), badge + Vector2(0, 5), badge + Vector2(-4, 0)]),
			Color(Cabinet.BRASS_GLOW, .40 + .50 * lit))
		var tone: Color = Color("e6d0a4").lerp(Color("fff9e2"), lit)
		Cabinet.engrave(view, ink_font, name,
			Rect2(rect.position.x + 4, rect.position.y, rect.size.x - 8, rect.size.y),
			14 + extra, tone, Color("120a03"))
		# 每枚铭牌左右各一颗小灯珠，点亮时一起亮。
		for side in [-1.0, 1.0]:
			var bulb := Vector2(rect.get_center().x + side * (rect.size.x * .5 - 6.0),
				rect.position.y + 5.0)
			Cabinet.bulb(view, bulb, 2.2, maxf(lit, .12), Cabinet.AMBER)
		if lit > 0.02:
			Cabinet.box(view, rect.grow(1), Color.TRANSPARENT, Color(Cabinet.BRASS_GLOW, .45 * lit), 9, 1)

## 某一枚铭牌的点亮强度。只认真实事件：没有这个奖就是 0。
static func lit_strength(view, a: Dictionary, id: String) -> float:
	if a.is_empty() or not bool(a.get("spun", false)):
		return 0.0
	var events: Array = a.get("fruit_result", {}).get("events", [])
	if events.is_empty():
		return 0.0
	var found := false
	for entry in events:
		if str(entry.id) == id:
			found = true
			break
	if not found:
		return 0.0
	if view.motion == "spin":
		# 揭晓之前不亮：不能用「预亮」代替真实事件。
		if view.elapsed < view.reveal_at:
			return 0.0
		return smoothstep(0.0, .22, view.elapsed - view.reveal_at)
	if view.fruit_win.active:
		return clampf(1.0 - view.fruit_win.finish_fade() * .25, .6, 1.0)
	# 结果保持：铭牌一直亮着，只做很慢的呼吸（不再重复庆祝）。
	var age := 0.0
	if view.get("hold_age") != null:
		age = float(view.hold_age)
	return .88 + .12 * sin(age * 1.15 + float(absi(id.hash()) % 7))

# ---------------------------------------------------------------- 中央显示器

static func line(view, text: String, baseline: float, points: int, shade: Color) -> void:
	view.ink(text, Vector2(PANEL.position.x, baseline), points, shade, PANEL.size.x, true)

## 玻璃屏：内暗角 + 一道斜向反光。透明度压得很低，只加质感，不影响读数。
static func draw_screen(view, a: Dictionary) -> void:
	var state := state_of(view)
	var invested := Rules.bet_total(a.staked)
	var net := int(a.paid) - invested
	var revealed: int = view.revealed_gifts() if state == AWARDS else a.gifts.size()
	var closed: bool = state == RESULT or state == AWARD_RESULT
	var money_gold: bool = closed and net > 0
	var glow: Color = Cabinet.AMBER if (closed and int(a.paid) > 0) else Cabinet.BRASS
	# 显示器：三层外框 + 深玻璃，读作一台嵌进奖盘的小屏幕。
	Cabinet.box(view, PANEL.grow(3), Color("140d06"), Color("070402"), 10, 1)
	Cabinet.box(view, PANEL.grow(1.4), Color("3b2714"), Color(Cabinet.BRASS_DEEP, .9), 9, 1)
	Cabinet.box(view, PANEL, Cabinet.GLASS_DARK, Color(Cabinet.BRASS, .35), 8, 1)
	Cabinet.vgrad(view, Rect2(PANEL.position + Vector2(3, 2), Vector2(PANEL.size.x - 6, 26)),
		Color(glow, .10 if closed and int(a.paid) > 0 else .05), Color(glow, 0.0))
	if closed and int(a.paid) > 0:
		Cabinet.box(view, PANEL, Color.TRANSPARENT, Color(glow, .35), 9, 1)
	view.total_label.visible = state == AWARD_RESULT or (state == AWARDS and (
		revealed > 0 or Rules.is_continuous_award(a) or view.fruit_shown_total() > 0))
	match state:
		IDLE:
			_draw_idle(view)
		SPINNING:
			_draw_spinning(view, invested)
		DRAW_LOCKED:
			line(view, "派奖格已锁定", 338, 19, MINT)
			line(view, "即将揭晓", 360, 11, DIM)
		CONFIRM:
			_draw_title(view, a)
		AWARDS:
			_draw_special(view, a, revealed, invested, false)
		AWARD_RESULT:
			_draw_special(view, a, a.gifts.size(), invested, true)
		_:
			_draw_result(view, a, invested, net, money_gold)
	_draw_glass(view)
	# 顶部两颗指示灯：左侧表示「本轮已锁定」，右侧表示「已结算」。
	Cabinet.bulb(view, PANEL.position + Vector2(12, 8), 2.6, 1.0 if state != IDLE else .0, Cabinet.AMBER)
	Cabinet.bulb(view, PANEL.position + Vector2(PANEL.size.x - 12, 8), 2.6, 1.0 if closed else .0,
		Cabinet.MINT)

static func _draw_glass(view) -> void:
	var inner := PANEL.grow(-4)
	Cabinet.vgrad(view, Rect2(inner.position.x, inner.position.y, inner.size.x, 16),
		Color(1.0, .95, .82, .06), Color(1.0, .95, .82, 0.0))
	view.draw_colored_polygon(PackedVector2Array([
		Vector2(inner.position.x + 22, inner.position.y),
		Vector2(inner.position.x + 58, inner.position.y),
		Vector2(inner.position.x + 10, inner.end.y),
		Vector2(inner.position.x - 26, inner.end.y)]), Color(1, 1, 1, .030))

static func _draw_idle(view) -> void:
	# 待机时屏幕不空着：中间一枚极淡的黄铜纹章，下面两行提示。
	var center := PANEL.get_center()
	var control: Control = view
	control.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -22), center + Vector2(20, 0), center + Vector2(0, 22), center + Vector2(-20, 0)]),
		Color(Cabinet.BRASS, .10))
	control.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -13), center + Vector2(12, 0), center + Vector2(0, 13), center + Vector2(-12, 0)]),
		Color(Cabinet.BRASS, .16))
	line(view, "等待下注", 338, 20, MINT)
	line(view, "押选底部角色 · 每注 100 起", 364, 10, DIM)

static func _draw_spinning(view, invested: int) -> void:
	line(view, "正在跑灯", 336, 19, MINT)
	line(view, "本轮投入 %s" % money(invested, false), 360, 12, Kit.COIN_LIGHT)
	# 一排跑动指示点：只用真实时间驱动，不透露任何结果。
	var beat: float = view.elapsed * .85
	for i in range(9):
		var lit := 1.0 - fposmod(beat - i * .10, 1.15)
		lit = clampf(lit, 0.0, 1.0)
		Cabinet.disc(view, Vector2(PANEL.get_center().x + (i - 4) * 20.0, 384), 2.0 + 1.6 * lit,
			Color(Cabinet.AMBER, .12 + .68 * lit))

static func _draw_title(view, a: Dictionary) -> void:
	var kind := art_kind(a)
	var age: float = view.elapsed - view.reveal_at
	var open := ease(clampf(age / .24, 0.0, 1.0), .32)
	var name := special_name(a)
	line(view, name, 334, 19 + roundi(3.0 * open), Color("ffe6b4"))
	# 一条对称的装饰线，随时间展开。
	var width := 66.0 * open
	view.draw_line(Vector2(PANEL.get_center().x - width, 344), Vector2(PANEL.get_center().x + width, 344),
		Color(Cabinet.BRASS, .55), 1.2, true)
	line(view, "已确认奖项", 366, 11, DIM)
	for side in [-1.0, 1.0]:
		Cabinet.bulb(view, Vector2(PANEL.get_center().x + side * 52.0, 356), 2.4, open, Cabinet.AMBER)

## 演出导演是机台的可选部件：没有它（例如只画中央盘的测试）也照常显示。
static func director(view):
	return view.get("director")

static func _draw_special(view, a: Dictionary, revealed: int, invested: int, closed: bool) -> void:
	var profit := closed and int(a.paid) - invested > 0
	var tint: Color = Color("ffe6b4") if not closed or profit else Color("c8d4c6")
	var show = director(view)
	# 复合奖进入子奖项后换成子奖项的正式名称；父级标题期间仍是父级名称。
	var title: String = special_name(a)
	if show != null and not show.empty():
		title = show.current_name(a)
	var finishing: bool = show != null and show.finishing() and not closed
	line(view, title, 330, 14, tint)
	var total := int(a.paid) if closed else int(view.fruit_shown_total())
	if view.total_label.visible:
		_set_total(view, total, profit, 0.0 if show == null else show.completion_pulse())
	var footer := "已揭晓 %d / %d" % [revealed, a.gifts.size()]
	if a.gifts.is_empty():
		footer = "彩金到账"
	if a.special == "train" and not closed:
		footer = "已行进 %d 格" % revealed
	# 复合奖的分段提示：父级只作分段标记，金额来自子事件。和脚注同一行，避免两行挤在一起。
	var segment: Dictionary = {} if show == null else show.active_segment()
	var tag := ""
	if not closed and not segment.is_empty() and int(segment.get("order", 0)) > 0:
		var count: int = show.segment_count()
		tag = "第 %d / %d 段 · " % [int(segment.order), count]
		if count <= 1:
			tag = "×2 双倍结算 · " if str(a.get("special", "")) == "double_award" else ""
	if finishing:
		# 派奖完成：这一局的钱已经全部到账，先把「完成」说清楚，再进结算。
		footer = "派奖完成  ·  投入 %s  ·  %s" % [money(invested, false), net_phrase(total - invested)]
		tag = ""
	elif closed:
		footer = "投入 %s  ·  %s" % [money(invested, false), net_phrase(total - invested)]
		# 复合奖：结果保持阶段保留子奖项摘要，玩家不用回忆刚才演了哪几段。
		var record: Dictionary = view.get("hold") if view.get("hold") != null else {}
		if record is Dictionary and str(record.get("summary", "")) != "":
			footer = "%s  ·  %s" % [str(record.summary), net_phrase(total - invested)]
	line(view, tag + footer, 398, 9, Kit.COIN_LIGHT if closed or finishing else MINT)

static func _set_total(view, total: int, profit: bool, pulse: float = 0.0) -> void:
	var label: Label = view.total_label
	label.text = money(total, true)
	var font := label.get_theme_font("font")
	# 位数少就大、位数多就小：字号一直算到能放进金额区为止。
	var points: int = Cabinet.fit_points(font, label.text, AMOUNT_RECT,
		AMOUNT_MAX_POINTS + view.font_size_bonus, AMOUNT_MIN_POINTS)
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", Kit.COIN_LIGHT)
	label.material = view.total_ink if profit else null
	# Label 的 size 会被最小高度撑大，所以位置按「墨迹中心」反推：
	# 支点落在数字中心，脉冲放大时两头一起长，不会只往下坠。
	label.size = Vector2(AMOUNT_RECT.size.x, maxf(AMOUNT_RECT.size.y, label.get_minimum_size().y))
	view.total_ink.set_shader_parameter("baseline_height", label.size.y)
	label.pivot_offset = Vector2(label.size.x * .5, float(points) * AMOUNT_INK_CENTER)
	label.position = Vector2(AMOUNT_RECT.position.x, AMOUNT_CENTER_Y - label.pivot_offset.y)
	# 完成脉冲只在还有余量时放大，长数字不会被顶出玻璃屏。
	var ink_size := Vector2(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x,
		float(points) * Cabinet.INK_HEIGHT)
	var room := Cabinet.scale_room(AMOUNT_RECT, ink_size)
	# 放大上限仍是 13%（和封版时一致），长数字只会更少，不会更多。
	label.scale = Vector2.ONE * (1.0 + minf(room - 1.0, .13) * clampf(pulse, 0.0, 1.0))

## 单次派彩：最大数字是真实派彩，倍率退到标题行，净盈亏落在明细行。
static func _draw_result(view, a: Dictionary, invested: int, net: int, money_gold: bool) -> void:
	var settled: bool = view.motion.is_empty() and not view.fruit_win.active
	var paid := int(a.paid)
	var lamp := int(a.stop)
	var odds := int(Rules.TRACK[lamp][1])
	line(view, "本轮获得" if paid > 0 else "本轮未获得金币", 330, 14,
		Color("ffe6b4") if money_gold or paid > 0 else INK)
	view.ink("×%d" % odds, Vector2(PANEL.position.x + PANEL.size.x - 58, 330), 10, AMBER, 46, true)
	# 倍率先在数字位闪一下，再折成脚注；随后同一位置开始数真实派彩。
	var age: float = 3.0 if settled else view.fruit_lamp_hit_age(a, lamp)
	if not settled and age < FruitWin.NET_START:
		view.fruit_win.multiplier.visible = false
		view.fruit_win.show_multiplier(odds, age - FruitWin.MULTIPLIER_START,
			smoothstep(FruitWin.MULTIPLIER_START + FruitWin.MULTIPLIER_HOLD, FruitWin.NET_START, age),
			Vector2(PANEL.get_center().x, 356), 16 + view.font_size_bonus)
		view.fruit_win.payout_label.hide()
		line(view, "投入 %s" % money(invested, false), 398, 9, Kit.COIN_LIGHT)
		return
	var counted: float = 0.0 if settled else age - FruitWin.NET_START
	view.fruit_win.multiplier.hide()
	view.fruit_win.show_payout(paid, money_gold, counted, 0.0 if settled else FruitWin.NET_COUNT,
		FruitWin.NET_BOUNCE, AMOUNT_CENTER_Y)
	line(view, "投入 %s  ·  %s" % [money(invested, false), net_phrase(net)], 398, 9, Kit.COIN_LIGHT)
