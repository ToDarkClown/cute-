extends Control
## 接种子结算面板。金币是这里唯一的主视觉：种子飞进钱袋、数字滚动增长、到账音。
## 评价、纪录、统计按三级字号排开，不平铺、不抢金币。

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const C = preload("res://scripts/garden_guard/s5_seed_catalog.gd")
const CoinCount = preload("res://scripts/garden_guard/s5_coin_count.gd")

const INK := Color("43301f")
const MUTED := Color("7f6a54")
const CREAM := Color("fdf4dd")
const EDGE := Color("c9a97f")
const GOLD := Color("e8b53f")
const GOLD_DEEP := Color("a06f18")

var app: Node
var record: Dictionary
var font: Font
var clock := 0.0
var count_total := 0
var count_shown := 0
var balance_total := 0
var pending_amount := 0
var count_time := 0.0
var count_elapsed := -0.14
var reduced := false
var panel := StyleBoxFlat.new()
var coin_panel := StyleBoxFlat.new()
var record_panel := StyleBoxFlat.new()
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
	size = Vector2(480, 400)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.bg_color = CREAM
	panel.border_color = EDGE
	panel.set_border_width_all(3)
	panel.set_corner_radius_all(16)
	coin_panel.bg_color = Color("fbeecb")
	coin_panel.border_color = Color("dfbc72")
	coin_panel.set_border_width_all(2)
	coin_panel.set_corner_radius_all(12)
	record_panel.bg_color = Color(0.99, 0.95, 0.86, 0.9)
	record_panel.border_color = Color("dcc59a")
	record_panel.set_border_width_all(1)
	record_panel.set_corner_radius_all(12)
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

## 种子变成金币：从金币卡左下的几颗种子飞向数字，落地时数字跳一下。
func _build_flies() -> void:
	for i in range(7):
		flies.append({
			"age": -0.08 * float(i),
			"life": 0.55,
			"from": Vector2(46.0 + float(i % 4) * 13.0, 196.0 - float(i % 3) * 8.0),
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
	draw_style_box(panel, Rect2(2, 2, 476, 396))
	# 顶部一条暖色装饰带，把标题和面板分开
	draw_rect(Rect2(3, 3, 474, 4), Color(1.0, 0.94, 0.78, 0.9))
	_title()
	_grade_badge()
	_coin_card()
	_record_card()
	_stats()
	_footer()

func _title() -> void:
	if font == null:
		return
	draw_string(font, Vector2(24, 34), "丰收果园", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, INK)
	var info := C.stage(stage_index)
	var sub := "本局结束 · %s" % str(info.name)
	var w: float = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	draw_string(font, Vector2(456 - w, 33), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)

## 评价：一枚叶子徽章 + 一句短评，和金币区形成主次。
func _grade_badge() -> void:
	var at := Vector2(36, 72)
	var tints: Array = [Color("9aa87c"), Color("8fae63"), Color("7fae63"), Color("d8a63c")]
	var tint: Color = tints[clampi(grade, 0, 3)]
	draw_circle(at, 17.0, Color(tint, 0.20), true, -1.0, true)
	draw_circle(at, 14.0, tint, true, -1.0, true)
	# 叶片
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-6, 4), at + Vector2(-2, -6), at + Vector2(6, -7), at + Vector2(3, 3)]),
		Color(1.0, 0.98, 0.90, 0.92))
	draw_line(at + Vector2(-1, 3), at + Vector2(4, -4), Color(tint.darkened(0.3), 0.8), 1.2, true)
	if font == null:
		return
	draw_string(font, Vector2(60, 68), _grade_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("6b451a"))
	draw_string(font, Vector2(60, 84), _grade_note(), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)

func _coin_card() -> void:
	draw_style_box(coin_panel, Rect2(24, 96, 288, 112))
	draw_rect(Rect2(26, 98, 284, 3), Color(1.0, 0.97, 0.86, 0.8))
	if font == null:
		return
	draw_string(font, Vector2(42, 118), "本局获得", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("8a7048"))
	if count_total > 0:
		var number := str(count_shown)
		# 数字弹一下再落定，幅度很小，不抖
		var pop := 1.0
		if not landed and pending_amount > 0:
			pop = 1.0 + 0.03 * sin(count_elapsed * 26.0)
		var number_size := roundi(50 * pop)
		var w: float = font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x
		if w > 204.0:
			number_size = floori(number_size * 204.0 / w)
			w = font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x
		draw_string(font, Vector2(46, 172), number, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size, Kit.COIN_INK)
		draw_string(font, Vector2(46 + w + 6, 172), "金币", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("8a5f24"))
		# 金币图案：三枚叠在一起的圆
		var coin_at := Vector2(46 + w + 44, 158)
		draw_circle(coin_at + Vector2(0, 3), 8.0, Color(GOLD_DEEP, 0.35), true, -1.0, true)
		draw_circle(coin_at, 8.0, GOLD, true, -1.0, true)
		draw_circle(coin_at, 5.4, Color("ffe9a8"), true, -1.0, true)
		draw_arc(coin_at, 5.4, 3.4, 5.6, 8, Color(GOLD_DEEP, 0.5), 1.0, true)
		var balance_text := "余额 %s" % app.model.Economy.format(balance_total - count_total + count_shown)
		var bw: float = font.get_string_size(balance_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(font, Vector2(298 - bw, 196), balance_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Kit.COIN_INK)
	else:
		draw_string(font, Vector2(42, 150), "本局获得金币 +0", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Kit.COIN_INK)
		draw_string(font, Vector2(42, 172), "第一档需要 %d 分，再来一局" % int(C.COIN_GOALS[0]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
	# 种子 → 金币：飞行的小种子，落地前变成一枚小金币
	for fly in flies:
		if float(fly.age) < 0.0:
			continue
		var t := clampf(float(fly.age) / float(fly.life), 0.0, 1.0)
		if t >= 1.0:
			continue
		var from: Vector2 = fly.from
		var to := Vector2(214, 150)
		var at: Vector2 = from.lerp(to, ease(t, 0.42)) + Vector2(0, -22.0 * sin(PI * t))
		if t < 0.55:
			var kind := int(fly.kind)
			var tint := Color("d95b4c") if kind == 0 else (Color("5da35d") if kind == 1 else Color("e79ad8"))
			draw_circle(at, 4.6 * (1.0 - t * 0.3), Color(tint, 1.0 - t * 0.25), true, -1.0, true)
			draw_circle(at + Vector2(-1.2, -1.4), 1.5, Color(1, 1, 1, 0.7 * (1.0 - t)), true, -1.0, true)
		else:
			var k := (t - 0.55) / 0.45
			draw_circle(at, 4.4 * (1.0 - k * 0.5), Color(GOLD, 1.0 - k * 0.4), true, -1.0, true)
			draw_circle(at, 2.2 * (1.0 - k * 0.5), Color("fff0bb", 1.0 - k * 0.4), true, -1.0, true)

func _record_card() -> void:
	draw_style_box(record_panel, Rect2(322, 96, 134, 112))
	if font == null:
		return
	draw_string(font, Vector2(336, 116), "最高纪录", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
	var record_best := maxi(best, int(record.get("score", 0)))
	draw_string(font, Vector2(336, 142), "%d" % record_best, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("8a5312"))
	var is_record := int(record.get("score", 0)) >= record_best and int(record.get("score", 0)) > 0
	var label := "本局刷新" if is_record else "本局 %d" % int(record.get("score", 0))
	draw_string(font, Vector2(336, 158), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
		Color("b2721c") if is_record else MUTED)
	# 本局 vs 纪录的对比条
	var bar := Rect2(336, 170, 106, 6)
	draw_rect(bar, Color(0.86, 0.80, 0.66, 0.8))
	var ratio := clampf(float(record.get("score", 0)) / float(maxi(1, record_best)), 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)),
		Color("e2b64d") if is_record else Color("8fb264"))
	draw_rect(bar, Color(0.62, 0.52, 0.36, 0.5), false, 1.0)
	var gap := record_best - int(record.get("score", 0))
	draw_string(font, Vector2(336, 190), "新纪录" if is_record else "差 %d 分" % gap,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("8a7048"))
	draw_string(font, Vector2(336, 202), "最长连击 %d" % int(record.get("best_combo", 0)),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(MUTED, 0.9))

## 次要统计：一行四个，标签小、数值中等，不做卡片边框。
func _stats() -> void:
	if font == null:
		return
	draw_line(Vector2(24, 224), Vector2(456, 224), Color(EDGE, 0.55), 1.4, true)
	var items := [
		["接取种子", "%d 颗" % int(record.get("catches", 0))],
		["黄金种子", "%d 颗" % int(record.get("goldens", 0))],
		["丰收时刻", "%d 次" % int(record.get("harvests", 0))],
		["最终得分", "%d" % int(record.get("score", 0))],
	]
	for i in range(items.size()):
		var x := 26.0 + float(i) * 108.0
		draw_string(font, Vector2(x, 246), str(items[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MUTED)
		draw_string(font, Vector2(x, 266), str(items[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
		if i > 0:
			draw_line(Vector2(x - 12, 234), Vector2(x - 12, 266), Color(EDGE, 0.35), 1.0, true)
	draw_line(Vector2(24, 282), Vector2(456, 282), Color(EDGE, 0.35), 1.0, true)

func _footer() -> void:
	if font == null:
		return
	var tip := "金币已存入余额"
	if count_total > 0:
		tip = "金币已存入余额 · 丰收评价 %s" % _grade_text()
	draw_string(font, Vector2(26, 302), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(MUTED, 0.92))
	draw_string(font, Vector2(26, 320), "本局收获的种子已经换成金币，下一局可以刷新纪录",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(MUTED, 0.72))
