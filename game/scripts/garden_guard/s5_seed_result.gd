extends Control
## 接种子结算面板。金币是唯一的主视觉：种子飞进钱袋、数字滚动增长、到账音。
## 版式是一张铺在游戏画面上的羊皮纸，不做嵌套卡片：靠分隔线和字号分层。

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const CoinCount = preload("res://scripts/garden_guard/s5_coin_count.gd")
const Paint = preload("res://scripts/garden_guard/s5_seed_paint.gd")

const INK := Color("43301f")
const MUTED := Color("7f6a54")
const CREAM := Color("fdf4dd")
const EDGE := Color("c9a97f")
const GOLD := Color("e8b53f")
const GOLD_DEEP := Color("a06f18")

var app: Node
var record: Dictionary
var font: Font
var bold: Font
var clock := 0.0
var count_total := 0
var count_shown := 0
var balance_total := 0
var pending_amount := 0
var count_time := 0.0
var count_elapsed := -0.14
var reduced := false
var reveal := 0.0
var flies: Array = []
var landed := false
var best := 0
var stage_index := 1
var grade := 0

func setup(controller: Node, result: Dictionary) -> void:
	app = controller
	record = result
	font = app.ui_theme.default_font
	bold = Kit.font(font, 0.45)
	size = Vector2(480, 400)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	best = int(app.model.state.camp.get("arcade_best", {}).get("play_pea", 0))
	stage_index = C.stage_of(int(record.get("stage", 1)))
	grade = _grade()
	reduced = app.model.state.settings.reduced_motion
	_build_coins()
	_build_flies()

func _grade() -> int:
	var score := int(record.get("score", 0))
	if score >= int(C.COIN_GOALS[C.COIN_GOALS.size() - 1]):
		return 3
	if score >= int(C.COIN_GOALS[0]):
		return 2
	if score >= 60:
		return 1
	return 0

func _grade_text() -> String:
	return ["刚开园", "小有收获", "丰收", "大丰收"][clampi(grade, 0, 3)]

func _grade_note() -> String:
	var score := int(record.get("score", 0))
	match grade:
		3:
			return "整篮都是好种子 · %d 分" % score
		2:
			return "稳稳接住了一整篮 · %d 分" % score
		1:
			return "再快一点就能满档 · %d 分" % score
		_:
			return "果子还挂在树上 · %d 分" % score

func _build_coins() -> void:
	count_total = app.model.Economy.presented_amount(record, "coins")
	balance_total = int(app.model.state.profile.coins)
	var desktop: Node = app.get("desktop_view")
	var pending := int(desktop.get("pending_arcade_coins")) if desktop != null else 0
	# 结算面板创建时金币已经入库，pending 只在部分路径提前写入；
	# 取不到增量时按本局全额滚动，保证数字一定会动。
	var amount := clampi(pending, 0, count_total)
	if amount <= 0:
		amount = count_total
	if desktop != null:
		desktop.set("pending_arcade_coins", 0)
	pending_amount = amount
	count_shown = amount if (amount <= 0 or reduced) else 0
	if amount > 0 and not reduced:
		count_time = maxf(0.35, CoinCount.duration(amount))

## 种子变成金币：从金币区左下的几颗种子飞向数字，落地时数字跳一下。
func _build_flies() -> void:
	for i in range(7):
		flies.append({
			"age": -0.08 * float(i),
			"life": 0.55,
			"from": Vector2(52.0 + float(i % 4) * 13.0, 178.0 - float(i % 3) * 8.0),
			"delay": 0.0,
			"kind": [0, 1, 0, 1, 3, 0, 1][i],
		})

func _process(dt: float) -> void:
	clock += dt
	reveal = minf(1.0, reveal + dt * 3.2)
	for fly in flies:
		fly.age = float(fly.age) + dt
	if pending_amount > 0:
		count_elapsed += dt
		if count_elapsed >= 0.0:
			var ratio := clampf(count_elapsed / maxf(0.001, count_time), 0.0, 1.0)
			count_shown = CoinCount.amount_at(pending_amount, count_elapsed, count_time)
			if ratio >= 1.0:
				count_shown = pending_amount
				pending_amount = 0
				landed = true
				app.audio.sound("bell_chime")
	queue_redraw()

func _draw() -> void:
	# 先压暗游戏画面：结算不是弹窗，是这一局自然的收尾
	draw_rect(Rect2(0, 0, 480, 400), Color(0.14, 0.12, 0.07, 0.52))
	var sheet := Rect2(16, 12, 448, 376)
	Paint.soft_shadow(self, Vector2(240, 206), 232, 196, Color(0.10, 0.08, 0.04, 0.35), 4)
	Paint.fill_round(self, sheet, 14, Color(0.99, 0.96, 0.87, 0.99), Color(0.95, 0.89, 0.75, 0.99), 16, 5)
	Paint.outline_round(self, sheet, 14, Color(0.42, 0.29, 0.15, 0.55), 1.6, 5)
	# 顶部木条：和游戏里的木牌是同一套材质
	Paint.wood(self, Rect2(16, 12, 448, 40), 14, Color("d9ae76"), Color("b0814b"))
	draw_rect(Rect2(30, 44, 420, 1.2), Color(0.36, 0.24, 0.12, 0.25))
	_title()
	_grade_badge()
	_coin_hero()
	_stats_band()
	_record_line()
	_footer()

func _title() -> void:
	if font == null:
		return
	draw_string(bold if bold != null else font, Vector2(34, 40), "丰收果园",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.24, 0.15, 0.06))
	var info := C.stage(stage_index)
	var sub := "本局结束 · %s" % str(info.name)
	var w: float = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	draw_string(font, Vector2(448 - w, 39), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9,
		Color(0.32, 0.21, 0.10, 0.85))

## 评价：一枚黄铜叶徽 + 一句短评。
func _grade_badge() -> void:
	var at := Vector2(48, 82)
	var tints: Array = [Color("8f9a74"), Color("7f9f4f"), Color("6f9a3f"), Color("d8a63c")]
	var tint: Color = tints[clampi(grade, 0, 3)]
	Paint.soft_shadow(self, at + Vector2(0, 2), 17, 15, Color(0.20, 0.14, 0.06, 0.18), 2)
	draw_circle(at, 16.0, Color(tint, 0.22), true, -1.0, true)
	draw_circle(at, 13.4, tint, true, -1.0, true)
	draw_arc(at, 13.4, PI * 1.02, PI * 1.7, 12, Color(1.0, 0.97, 0.86, 0.6), 1.2, true)
	# 叶片
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-5.6, 4.2), at + Vector2(-1.8, -5.6), at + Vector2(5.6, -6.4), at + Vector2(2.8, 2.8)]),
		Color(1.0, 0.98, 0.90, 0.95))
	draw_line(at + Vector2(-0.8, 3.0), at + Vector2(3.6, -3.8), Color(tint.darkened(0.35), 0.8), 1.1, true)
	if font == null:
		return
	draw_string(bold if bold != null else font, Vector2(72, 80), _grade_text(),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("6b451a"))
	draw_string(font, Vector2(72, 96), _grade_note(), HORIZONTAL_ALIGNMENT_LEFT, -1, 9.5, MUTED)

## 金币：本局唯一的大数字，不加卡片，靠字号和留白撑起来。
func _coin_hero() -> void:
	if font == null:
		return
	draw_string(font, Vector2(34, 128), "本局获得", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("8a7048"))
	if count_total > 0:
		var number := str(count_shown)
		var pop := 1.0
		if not landed and pending_amount > 0:
			pop = 1.0 + 0.03 * sin(count_elapsed * 26.0)
		var number_size := roundi(46 * pop)
		var w: float = font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x
		if w > 220.0:
			number_size = floori(number_size * 220.0 / w)
			w = font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x
		draw_string(bold if bold != null else font, Vector2(34, 178), number,
			HORIZONTAL_ALIGNMENT_LEFT, -1, number_size, Kit.COIN_INK)
		draw_string(font, Vector2(38 + w, 176), "金币", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("8a5f24"))
		# 金币图案：三枚叠在一起的圆
		var coin_at := Vector2(34 + w + 58, 160)
		draw_circle(coin_at + Vector2(0, 3), 9.0, Color(GOLD_DEEP, 0.30), true, -1.0, true)
		draw_circle(coin_at, 9.0, GOLD, true, -1.0, true)
		draw_circle(coin_at, 6.0, Color("ffe9a8"), true, -1.0, true)
		draw_arc(coin_at, 6.0, 3.4, 5.6, 8, Color(GOLD_DEEP, 0.5), 1.0, true)
		var balance_text := "余额 %s" % app.model.Economy.format(balance_total - count_total + count_shown)
		var bw: float = font.get_string_size(balance_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, Vector2(448 - bw, 196), balance_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
			Kit.COIN_INK)
	else:
		draw_string(bold if bold != null else font, Vector2(34, 168), "本局获得金币 +0",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Kit.COIN_INK)
		draw_string(font, Vector2(34, 190), "第一档需要 %d 分，再来一局" % int(C.COIN_GOALS[0]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
	# 种子 → 金币：飞行的小种子，落地前变成一枚小金币
	for fly in flies:
		if float(fly.age) < 0.0:
			continue
		var t := clampf(float(fly.age) / float(fly.life), 0.0, 1.0)
		if t >= 1.0:
			continue
		var from: Vector2 = fly.from
		var to := Vector2(150, 158)
		var at: Vector2 = from.lerp(to, ease(t, 0.42)) + Vector2(0, -22.0 * sin(PI * t))
		if t < 0.55:
			var kind := int(fly.kind)
			var tint := Paint.SEED_RED if kind == 0 else (Paint.SEED_GREEN if kind == 1 else Color("e79ad8"))
			draw_circle(at, 4.6 * (1.0 - t * 0.3), Color(tint, 1.0 - t * 0.25), true, -1.0, true)
			draw_circle(at + Vector2(-1.2, -1.4), 1.5, Color(1, 1, 1, 0.7 * (1.0 - t)), true, -1.0, true)
		else:
			var k := (t - 0.55) / 0.45
			draw_circle(at, 4.4 * (1.0 - k * 0.5), Color(GOLD, 1.0 - k * 0.4), true, -1.0, true)
			draw_circle(at, 2.2 * (1.0 - k * 0.5), Color("fff0bb", 1.0 - k * 0.4), true, -1.0, true)

## 四项统计：一行排开，靠竖分隔线分开，不做卡片。
func _stats_band() -> void:
	if font == null:
		return
	draw_line(Vector2(30, 210), Vector2(450, 210), Color(EDGE, 0.55), 1.2, true)
	var items := [
		["接取种子", "%d 颗" % int(record.get("catches", 0))],
		["黄金种子", "%d 颗" % int(record.get("goldens", 0))],
		["丰收时刻", "%d 次" % int(record.get("harvests", 0))],
		["最终得分", "%d" % int(record.get("score", 0))],
	]
	for i in range(items.size()):
		var x := 34.0 + float(i) * 105.0
		draw_string(font, Vector2(x, 230), str(items[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MUTED)
		draw_string(bold if bold != null else font, Vector2(x, 252), str(items[i][1]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
		if i > 0:
			draw_line(Vector2(x - 14, 218), Vector2(x - 14, 254), Color(EDGE, 0.35), 1.0, true)
	draw_line(Vector2(30, 266), Vector2(450, 266), Color(EDGE, 0.35), 1.0, true)

## 纪录：一行字，不做纪录卡。
func _record_line() -> void:
	if font == null:
		return
	var record_best := maxi(best, int(record.get("score", 0)))
	var is_record := int(record.get("score", 0)) >= record_best and int(record.get("score", 0)) > 0
	var gap := record_best - int(record.get("score", 0))
	draw_string(font, Vector2(34, 288), "最高纪录", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MUTED)
	draw_string(bold if bold != null else font, Vector2(88, 289), "%d" % record_best,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("8a5312"))
	var label := "本局刷新纪录" if is_record else "本局 %d · 差 %d 分" % [int(record.get("score", 0)), gap]
	draw_string(font, Vector2(140, 288), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9.5,
		Color("b2721c") if is_record else MUTED)
	draw_string(font, Vector2(300, 288), "最长连击 %d" % int(record.get("best_combo", 0)),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 9.5, MUTED)
	# 本局 vs 纪录的对比条
	var bar := Rect2(34, 296, 200, 5)
	draw_rect(bar, Color(0.86, 0.80, 0.66, 0.75))
	var ratio := clampf(float(record.get("score", 0)) / float(maxi(1, record_best)), 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)),
		Color("e2b64d") if is_record else Color("8fb264"))
	draw_rect(bar, Color(0.62, 0.52, 0.36, 0.4), false, 1.0)

func _footer() -> void:
	if font == null:
		return
	var tip := "金币已存入余额"
	if count_total > 0:
		tip = "金币已存入余额 · 丰收评价 %s" % _grade_text()
	draw_string(font, Vector2(34, 318), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 9.5, Color(MUTED, 0.95))
	draw_string(font, Vector2(34, 332), "本局收获的种子已经换成金币，下一局可以刷新纪录",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(MUTED, 0.7))
