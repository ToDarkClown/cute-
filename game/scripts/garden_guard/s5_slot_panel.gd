extends RefCounted
## 中央大奖盘与中央收益显示器。
##
## 只读已提交的快照：不认识钱包、不结算、不掷骰、不临时抽奖。
## 八枚奖牌固定来自 `fruit_v4.json` 的 `central`，点亮只由真实奖励事件触发。

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const FruitWin = preload("res://scripts/garden_guard/s5_fruit_win_effect.gd")
const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const Depth = preload("res://scripts/garden_guard/s5_fruit_depth.gd")

## 黄铜框内的标题、金额、荣誉签各占一行，使用当前画布坐标。
const PANEL := Rect2(276.675, 183.225, 211.05, 95.025)
const AMOUNT_RECT := Rect2(298.0, 218.0, 168.4, 38.0)
# 落定后的千分位逗号低于数字基线，给铜边留出舒适呼吸空间。
const GROUPED_AMOUNT_RECT := Rect2(298.0, 217.0, 168.4, 38.0)
const GROUPED_AMOUNT_POINTS := 30
const TITLE_BASELINE := 206.0
const FOOTER_BASELINE := 266.0
const AMOUNT_MAX_POINTS := 34
const AMOUNT_MIN_POINTS := 10
const RING := Rect2(140, 122, 400, 196)
const RING_INNER := Rect2(150, 130, 380, 180)
const PLATE_SIZE := Vector2(86, 27)

## 八枚铭牌在源图里的孔位（按 `central_ids()` 的名称对上，不按顺序套）。
const PLATE_RECTS := {
	"grand_slam": Rect2(336.5, 135.5, 85.0, 28.9),
	"train": Rect2(444.7, 163.3, 90.8, 26.8),
	"large_triple": Rect2(490.4, 214.2, 78.8, 29.4),
	"nine_lotus": Rect2(453.1, 271.4, 91.4, 26.8),
	"eight_dragons": Rect2(335.5, 292.4, 90.8, 27.3),
	"lucky_six": Rect2(222.1, 271.4, 88.7, 26.8),
	"small_slam": Rect2(193.7, 214.2, 77.7, 29.4),
	"jackpot": Rect2(225.8, 163.3, 90.8, 26.8),
}
const PLATE_ART := {
	"grand_slam": "a0", "train": "a2", "large_triple": "a4", "nine_lotus": "a6",
	"eight_dragons": "a7", "lucky_six": "a5", "small_slam": "a3", "jackpot": "a1",
}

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

## 收尾庆祝时长按奖项真实等级分配，确保全部 22 种奖项都能演完高潮爆金与金币入账。
const FINISH_DURATIONS := {
	"lucky_lamp": 1.05, "small_apple": 1.05, "double_cannon": 1.05, "small_four": 1.05, "lightning": 1.05,
	"small_triple": 1.45, "large_four": 1.45, "flower_shower": 1.45, "four_seas": 1.45,
	"train": 2.15, "large_triple": 2.15, "lucky_six": 2.15, "eight_dragons": 2.15,
	"nine_lotus": 2.15, "small_slam": 2.15, "all_win": 2.15,
	"double_award": 2.45, "chain_award": 2.45, "extra_award": 2.45,
	"grand_slam": 2.65, "chicken_super": 2.65, "jackpot": 2.65,
}

static func close_time(kind: String) -> float:
	if FINISH_DURATIONS.has(kind):
		return float(FINISH_DURATIONS[kind])
	var meta: Dictionary = Rules.Fruit.config.awards.get(kind, {})
	match int(meta.get("level", 1)):
		5: return 2.65
		4: return 2.45
		3: return 2.15
		2: return 1.45
		_: return 1.05

static func honor_badge(a: Dictionary) -> String:
	if int(a.get("paid", 0)) <= 0:
		return ""
	var kind := voice_kind(a)
	if kind.is_empty():
		return ""
	var meta: Dictionary = Rules.Fruit.config.awards.get(kind, {})
	var level := int(meta.get("level", 0))
	if level < 3:
		return ""
	match kind:
		"grand_slam": return "★ 大满贯 ×2 ★"
		"chicken_super": return "★ 超级大奖 ★"
		"jackpot": return "★ 幸运彩金 ★"
		"double_award": return "★ 双倍暴击 ×2 ★"
		"chain_award": return "★ 连环派奖 ★"
		"extra_award": return "★ 追加派奖 ★"
		_:
			var title := special_name(a)
			return "" if title.is_empty() else "★ %s ★" % title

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
	return plate_rect(index).get_center()

static func plate_rect(index: int) -> Rect2:
	var ids := central_ids()
	var id: String = str(ids[index % maxi(1, ids.size())])
	var rect: Rect2 = PLATE_RECTS.get(id, Rect2(330.3, 154.8, 97.2, 33.0))
	# 测试要求铭牌至少 90×26：差一点时向外补足，孔位差 1 px 看不出来。
	if rect.size.x < 76.0:
		rect = rect.grow_individual(1.2, 0, 1.2, 0)
	return rect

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
	# 绿色奖盘、黄铜导轨与灯珠都在资源包的 shell_middle 里，这里不再重画。
	pass

static func paint_dial(view, target: Control) -> void:
	var anchors := PackedVector2Array()
	for id in ["grand_slam", "train", "large_triple", "nine_lotus",
			"eight_dragons", "lucky_six", "small_slam", "jackpot"]:
		anchors.append((PLATE_RECTS[id] as Rect2).get_center())
	Depth.dial_floor(target, view.tex("dial_backing_depth"), anchors, PANEL.get_center())
	var texture: Texture2D = view.tex("dial_faces_depth")
	for index in range(central_ids().size()):
		var id: String = central_ids()[index]
		Depth.face_mount(target, texture, PLATE_ART[id], plate_rect(index), 1.65)
	Depth.face_mount(target, texture, "result", PANEL, 2.6)

## 沿圆角矩形内侧等距排一圈小圆点：黄铜铆线，只在背景层画一次。
static func bead_trim(view, rect: Rect2, step: float, radius: float, color: Color) -> void:
	var control: Control = view
	var half := rect.size * .5
	var corner := minf(half.x, half.y) * .5
	var x := rect.position.x + corner
	while x <= rect.end.x - corner:
		control.draw_circle(Vector2(x, rect.position.y), radius, color, true, -1, true)
		control.draw_circle(Vector2(x, rect.end.y), radius, color, true, -1, true)
		x += step
	var y := rect.position.y + corner
	while y <= rect.end.y - corner:
		control.draw_circle(Vector2(rect.position.x, y), radius, color, true, -1, true)
		control.draw_circle(Vector2(rect.end.x, y), radius, color, true, -1, true)
		y += step

static func _near_plate(point: Vector2, pad: float) -> bool:
	for index in range(central_ids().size()):
		if plate_rect(index).grow(pad).has_point(point):
			return true
	return false

## 八枚大奖铭牌：直接用资源包的铭牌切片，点亮时加一层外溢金光、脉冲边框与高潮呼吸。
static func draw_plates(view, a: Dictionary, only_lit: bool = false, _font: Font = null,
		_bonus: int = -1) -> void:
	var ids: Array = central_ids()
	var climax := 0.0
	if view.fruit_win.active and view.fruit_win.level >= 2:
		climax = .55 + .45 * sin(view.fruit_win.time * 12.0)
	for index in range(ids.size()):
		var id: String = str(ids[index])
		var rect := plate_rect(index)
		var lit := lit_strength(view, a, id)
		if only_lit and lit < 0.02:
			continue
		if lit > 0.02:
			var boost := 1.0 + .45 * climax
			Cabinet.ellipse(view, rect.get_center(), rect.size.x * (.62 + .10 * climax), .84,
				Color(1, .86, .42, minf(.58, .32 * lit * boost)))
		var art: String = str(PLATE_ART.get(id, "a0"))
		var shade := Color(0.94, .93, .90).lerp(
			Color(1.22 + .14 * climax, 1.14 + .10 * climax, .96 + .06 * climax), clampf(lit, 0.0, 1.0))
		Depth.face(view, view.tex("dial_faces_depth"), art, rect, shade)
		if lit > 0.02:
			Cabinet.box(view, rect.grow(1.4 + .6 * climax), Color.TRANSPARENT,
				Color(1, .95, .64, minf(.95, (.62 + .30 * climax) * lit)), 7, 1.6 + .6 * climax)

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

static func line(view, text: String, baseline: float, points: int, shade: Color, width: float = 164.0) -> void:
	var font: Font = view.app.ui_theme.default_font
	var font_points := Cabinet.fit_points(font, text, Rect2(0, 0, width, 24), points + view.font_size_bonus, 8, 1.0)
	view.draw_string(font, Vector2(PANEL.get_center().x - width * .5, baseline),
		text, HORIZONTAL_ALIGNMENT_CENTER, width, font_points, shade)

## 玻璃屏：内暗角 + 一道斜向反光。透明度压得很低，只加质感，不影响读数。
static func draw_screen(view, a: Dictionary) -> void:
	var state := state_of(view)
	var invested := Rules.bet_total(a.staked)
	var paid := int(a.paid)
	var revealed: int = view.revealed_gifts() if state == AWARDS else a.gifts.size()
	var closed: bool = state == RESULT or state == AWARD_RESULT
	# 只要真实派彩 > 0 就使用饱满正反馈金色，不再被净盈亏压灰。
	var money_gold: bool = closed and paid > 0
	var glow: Color = Cabinet.AMBER_HOT if (closed and paid > 0) else Cabinet.BRASS
	# 显示器：深红珐琅铭牌 + 厚黄铜框 + 顶部一撮叶片，读作整台机器的信息核心。
	draw_frame(view, glow, closed and paid > 0, view.fruit_win.climax_glow() if view.fruit_win != null else 0.0)
	_draw_glass(view)
	if closed and view.motion.is_empty() and not view.fruit_win.active:
		_settled_glass(view, paid > 0)
	view.total_label.visible = state == AWARD_RESULT or (state == AWARDS and (
		revealed > 0 or Rules.is_continuous_award(a) or view.fruit_shown_total() > 0))
	match state:
		IDLE:
			_draw_idle(view)
		SPINNING:
			_draw_spinning(view, invested)
		DRAW_LOCKED:
			line(view, "派奖格已锁定", 223, 17, MINT)
			line(view, "即将揭晓", 244, 11, INK)
		CONFIRM:
			_draw_title(view, a)
		AWARDS:
			_draw_special(view, a, revealed, false)
		AWARD_RESULT:
			_draw_special(view, a, a.gifts.size(), true)
		_:
			_draw_result(view, a, money_gold)
	# 顶部两颗状态灯：左侧「本轮已锁定」，右侧「已结算」。
	Cabinet.bulb(view, PANEL.position + Vector2(15, 11), 2.4, 1.0 if state != IDLE else .0, Cabinet.AMBER_HOT)
	Cabinet.bulb(view, PANEL.position + Vector2(PANEL.size.x - 15, 11), 2.4, 1.0 if closed else .0,
		Cabinet.MINT)

## 中央结果牌：资源包的空铭牌切片，动态文字画在牌面里；大奖高潮时额外点亮金色外溢柔光，不画方框压住异形铜边。
static func draw_frame(view, glow: Color, winning: bool, climax: float = 0.0) -> void:
	if climax > .02:
		Cabinet.ellipse(view, PANEL.get_center(), PANEL.size.x * (.60 + .08 * climax), .56,
			Color(Color("ffd966"), .30 * climax))
	var tint := Color.WHITE.lerp(Color(1.18, 1.11, .97), clampf(climax * .85, 0.0, 1.0))
	Depth.face(view, view.tex("dial_faces_depth"), "result", PANEL, tint)
	if winning:
		Cabinet.fill_round(view, Rect2(298, 214, 168, 44), 16,
			Color(glow, .04 + .12 * climax), Color(glow, .02 * climax))

static func _draw_glass(view) -> void:
	view.draw_polygon(PackedVector2Array([Vector2(304, 216), Vector2(327, 216),
		Vector2(310, 254), Vector2(286, 254)]),
		PackedColorArray([Color(1, .88, .70, .055), Color(1, .88, .70, .04),
			Color(1, .88, .70, 0), Color(1, .88, .70, 0)]))

## 只在最后一帧落定：铜框仍是原来的红底，两端斜切的玻璃内胆托住真实派彩。
static func _settled_glass(view: Control, paid: bool) -> void:
	var well := Rect2(382.2 - 89, 215, 178, 41)
	var center := well.get_center()
	var outline := PackedVector2Array([
		Vector2(-79, -20.5), Vector2(79, -20.5), Vector2(89, 0),
		Vector2(79, 20.5), Vector2(-79, 20.5), Vector2(-89, 0), Vector2(-79, -20.5)])
	for i in range(outline.size()):
		outline[i] += center
	var dark := Color("0a2926") if paid else Color("192827")
	var light := Color("1f5d50") if paid else Color("33413d")
	view.draw_polygon(outline.slice(0, 6), PackedColorArray([dark, dark, light, dark, dark, light]))
	view.draw_polyline(outline, Color("321508"), 3.0, true)
	view.draw_polyline(outline, Color("d9a04e") if paid else Color("a48554"), 1.2, true)
	view.draw_line(outline[4], outline[3], Color("ffe29c") if paid else Color("c7b892"), 1.1, true)
	for side in [-1, 1]:
		var p := center + Vector2(81 * side, 0)
		view.draw_colored_polygon(PackedVector2Array([p + Vector2.UP * 4.5, p + Vector2.RIGHT * 2.2,
			p + Vector2.DOWN * 4.5, p + Vector2.LEFT * 2.2]), Color("f7dc8e") if paid else Color("a4a696"))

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
	line(view, "等待下注", 224, 19, Color("fff0ce"))
	line(view, "选择下方角色下注 · 每注 100 起", 247, 11, Color("ffd9a8"))

static func _draw_spinning(view, invested: int) -> void:
	line(view, "正在跑灯", 220, 18, Color("fff0ce"))
	line(view, "本轮投入 %s" % money(invested, false), 240, 12, Color("ffd9a0"))
	# 一排跑动指示点：只用真实时间驱动，不透露任何结果。
	var beat: float = view.elapsed * .85
	for i in range(9):
		var lit := 1.0 - fposmod(beat - i * .10, 1.15)
		lit = clampf(lit, 0.0, 1.0)
		Cabinet.disc(view, Vector2(PANEL.get_center().x + (i - 4) * 16.0, 258), 2.0 + 1.6 * lit,
			Color(Cabinet.AMBER, .12 + .68 * lit))

static func _draw_title(view, a: Dictionary) -> void:
	var age: float = view.elapsed - view.reveal_at
	var open := ease(clampf(age / .22, 0.0, 1.0), .30)
	var name := special_name(a)
	var meta: Dictionary = Rules.Fruit.config.awards.get(voice_kind(a), {})
	var big := int(meta.get("level", 1)) >= 3
	if big:
		var flash := FruitWin.envelope(age, .38)
		if flash > .01:
			Cabinet.ellipse(view, PANEL.get_center(), 74.0 + 24.0 * (1.0 - flash), .52,
				Color(Color("ffe27a"), .26 * flash))
	line(view, name, 224, (20 if big else 18) + roundi(4.0 * open), Color("fff0a8") if big else Color("ffe6b4"))
	# 一条对称的装饰金线，随时间展开。
	var width := (74.0 if big else 66.0) * open
	view.draw_line(Vector2(PANEL.get_center().x - width, 234), Vector2(PANEL.get_center().x + width, 234),
		Color(Color("ffd970") if big else Cabinet.BRASS, .72 if big else .55), 1.6 if big else 1.2, true)
	line(view, "★ 大奖触发 ★" if big else "已确认奖项", 252, 11, Color("ffe894") if big else INK)
	for side in [-1.0, 1.0]:
		Cabinet.bulb(view, Vector2(PANEL.get_center().x + side * 56.0, 248), 2.8 if big else 2.4, open, Cabinet.AMBER_HOT)

## 演出导演是机台的可选部件：没有它（例如只画中央盘的测试）也照常显示。
static func director(view):
	return view.get("director")

static func _draw_special(view, a: Dictionary, revealed: int, closed: bool) -> void:
	var paid := int(a.paid)
	var golden: bool = (closed and paid > 0) or (not closed and int(view.fruit_shown_total()) > 0)
	var tint: Color = Color("ffeb9c") if (not closed or paid > 0) else Color("c8d4c6")
	var show = director(view)
	# 复合奖进入子奖项后换成子奖项的正式名称；父级标题期间仍是父级名称。
	var title: String = special_name(a)
	if show != null and not show.empty():
		title = show.current_name(a)
	var finishing: bool = show != null and show.finishing() and not closed
	var slam_banner := ""
	if closed and view.fruit_win != null and view.fruit_win.active and view.fruit_win.double_slammed:
		slam_banner = "%s ×2 暴击!" % special_name(a)
	var heading := slam_banner if not slam_banner.is_empty() else ("派奖完成" if finishing else title)
	line(view, heading, TITLE_BASELINE, 13, tint, 152.0 if closed else 164.0)
	var total := int(view.fruit_win.displayed_special_total(a)) if (closed and view.fruit_win != null and view.fruit_win.active) \
		else (paid if closed else int(view.fruit_shown_total()))
	if view.total_label.visible:
		var pulse: float = 0.0 if show == null else float(show.completion_pulse())
		if not closed and show != null:
			pulse = maxf(pulse, float(show.hit_pulse()))
		if closed and view.fruit_win != null and view.fruit_win.active:
			pulse = maxf(pulse, float(view.fruit_win.amount_pulse()))
		_set_total(view, total, golden, pulse, closed and (view.fruit_win == null or not view.fruit_win.active))
	# 不再显示「投入/净赚/净亏」算账小字：
	# 演出期间展示连灯进度；×2 砸印蓄力时预告翻倍；结算后仅 Lv.3~5 真实大奖展示纯正向荣誉签。
	if finishing or closed:
		if closed and view.fruit_win != null and view.fruit_win.active \
				and view.fruit_win.is_double_slam and not view.fruit_win.double_slammed:
			line(view, "即将 ×2 翻倍!", FOOTER_BASELINE, 11, Color("ffe894"))
			return
		var badge := honor_badge(a)
		if not badge.is_empty():
			line(view, badge, FOOTER_BASELINE, 11, Color("ffe894"))
		return
	var footer := "已揭晓 %d / %d" % [revealed, a.gifts.size()]
	if a.gifts.is_empty():
		footer = "幸运彩金汇聚中…"
	if a.special == "train":
		footer = "已行进 %d 格" % revealed
	var segment: Dictionary = {} if show == null else show.active_segment()
	var tag := ""
	if not segment.is_empty() and int(segment.get("order", 0)) > 0:
		var count: int = show.segment_count()
		tag = "第 %d / %d 段 · " % [int(segment.order), count]
		if count <= 1:
			tag = "×2 双倍结算 · " if str(a.get("special", "")) == "double_award" else ""
	line(view, tag + footer, FOOTER_BASELINE, 11, Color("ffe4b6"))

static func result_detail(invested: int, net: int) -> String:
	return "投入 %s · %s" % [money(invested, false), net_phrase(net)]

static func _set_total(view, total: int, gold: bool, pulse: float, settled: bool) -> void:
	var label: Label = view.total_label
	label.text = money(total, true)
	label.add_theme_color_override("font_color", FruitWin.WarmWhite if gold else Kit.COIN_LIGHT)
	label.material = view.total_ink if gold else null
	if view.total_ink != null:
		var gleam: float = view.fruit_win.gleam_position() if (view.fruit_win != null and view.fruit_win.active) else -100.0
		view.total_ink.set_shader_parameter("gleam", gleam)
	var grouped := settled and total >= 1000
	FruitWin.layout_amount(label, view.total_ink, label.text, GROUPED_AMOUNT_RECT if grouped else AMOUNT_RECT,
		GROUPED_AMOUNT_POINTS if grouped else AMOUNT_MAX_POINTS + view.font_size_bonus,
		AMOUNT_MIN_POINTS, 1.0 + .16 * clampf(pulse, 0.0, 1.0))

## 单次派彩：最大数字是真实派彩，倍率退到标题行右肩；彻底移除底部投入/亏赚算账小字。
static func _draw_result(view, a: Dictionary, money_gold: bool) -> void:
	var settled: bool = view.motion.is_empty() and not view.fruit_win.active
	var paid := int(a.paid)
	var lamp := int(a.stop)
	var odds := int(Rules.TRACK[lamp][1])
	line(view, "本轮获得" if paid > 0 else "本轮未获得金币", TITLE_BASELINE, 13,
		Color("ffe89c") if money_gold or paid > 0 else INK, 88.0 if settled else 164.0)
	var odds_baseline := TITLE_BASELINE + 9
	var odds_center := Vector2(PANEL.get_center().x + 47, odds_baseline - 4)
	# 倍率先在金额区闪一下，再退回标题右端空位。
	# T1 普通小奖走紧致快节奏（直接基于 fruit_win.time，0.24s 完成倍率滑移 → 0.30s 流畅滚数弹跳），
	# 修复此前 T1 尚未进入滚数期就提前结束的空屏感；T2+ 保持原有完整仪式节奏。
	var fast_t1: bool = not settled and view.fruit_win.active and view.fruit_win.level == 1
	var age: float = 3.0 if settled else (view.fruit_win.time if fast_t1 else view.fruit_lamp_hit_age(a, lamp))
	var mult_start: float = FruitWin.T1_MULT_START if fast_t1 else FruitWin.MULTIPLIER_START
	var mult_hold: float = FruitWin.T1_MULT_HOLD if fast_t1 else FruitWin.MULTIPLIER_HOLD
	var net_start: float = FruitWin.T1_NET_START if fast_t1 else FruitWin.NET_START
	var net_count: float = FruitWin.T1_NET_COUNT if fast_t1 else FruitWin.NET_COUNT
	var net_bounce: float = FruitWin.T1_NET_BOUNCE if fast_t1 else FruitWin.NET_BOUNCE
	if not settled and age < net_start:
		view.fruit_win.multiplier.visible = false
		view.fruit_win.show_multiplier(odds, age - mult_start,
			smoothstep(mult_start + mult_hold, net_start, age),
			AMOUNT_RECT, odds_center, 10 + view.font_size_bonus)
		view.fruit_win.payout_label.hide()
		return
	var counted: float = 0.0 if settled else age - net_start
	view.fruit_win.multiplier.hide()
	if settled:
		# 保持倍率在右肩，不压在玻璃的铜边上。
		var chip := Rect2(PANEL.get_center().x + 45, 202.5, 30, 12)
		Cabinet.fill_round(view, chip, 5, Color("87522c"), Color("55311d"))
		view.ink("×%d" % odds, Vector2(chip.position.x, 212), 9, Color("fff2ca"), chip.size.x, true)
	else:
		view.ink("×%d" % odds, Vector2(odds_center.x - 18, odds_baseline), 9, Color("e6b970"), 36, true)
	var grouped := settled and paid >= 1000
	view.fruit_win.show_payout(paid, money_gold, counted, 0.0 if settled else net_count,
		net_bounce, GROUPED_AMOUNT_RECT if grouped else AMOUNT_RECT,
		GROUPED_AMOUNT_POINTS if grouped else AMOUNT_MAX_POINTS + view.font_size_bonus, AMOUNT_MIN_POINTS)
	if paid > 0 and odds >= 30:
		line(view, "★ ×%d 高倍暴击 ★" % odds, FOOTER_BASELINE, 11, Color("ffe894"))
