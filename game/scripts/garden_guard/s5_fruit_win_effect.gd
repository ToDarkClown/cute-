extends Control
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
## Reads snapshots of committed rounds. This controller has no wallet write path.

const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const TypeShader = preload("res://scripts/garden_guard/shaders/slot_win_type.gdshader")
const Gold := Color("ffc464")
const WarmWhite := Color("fff2c3")
const Amber := Color("af702c")
const JINGLE_ACCENT := 0.79
const HIT_TIME := 0.18
const REVEAL_START := 0.12
const REVEAL_TIME := 0.35
const MULTIPLIER_START := .46
const MULTIPLIER_HOLD := .33
const MULTIPLIER_SLIDE := .18
const NET_START := MULTIPLIER_START + MULTIPLIER_HOLD + MULTIPLIER_SLIDE
const NET_COUNT := .53
const NET_BOUNCE := .16
const LAMP_INTERVAL := 0.033
const CENTER := Vector2(383, 352)
const PANEL := Rect2(262, 300, 242, 112)
## 与 `SlotPanel.AMOUNT_RECT` 同一块金额区：中央累计金额和本轮派彩共用一套定位。
const AMOUNT_BOX := Rect2(264, 328, 238, 64)
# Level 0 has no celebration. Coin counts are visual density alone.
# 3 级与 4 级用不同的时长与结构：一次脉冲 vs 两段脉冲加金色环扫。
const LEVELS := [
	{"duration": 0.0, "burst": 0.0, "arrivals": [], "coins": 0, "radius": 0.0, "portrait": 0.0},
	{"duration": .25, "burst": 0.0, "arrivals": [.17], "coins": 3, "radius": 4.5, "portrait": 0.0},
	{"duration": .78, "burst": .23, "arrivals": [.54, .70], "coins": 8, "radius": 6.0, "portrait": 48.0},
	{"duration": 1.35, "burst": .52, "arrivals": [.86, 1.02, 1.18], "coins": 18, "radius": 8.0, "portrait": 68.0},
	{"duration": 2.10, "burst": .44, "arrivals": [.82, 1.04, 1.28, 1.52], "coins": 30, "radius": 9.5, "portrait": 78.0},
]

var cabinet: Control
var time := 0.0
var level := 0
var active := false
var committed_payout := 0
var arrived := 0
var arrived_batches := 0
var pulse_at := 0.0
var spread_time := 0.0
var distances := PackedInt32Array()
var multiplier: Label
var payout_label: Label
var payout_ink: ShaderMaterial
## 多次派奖的金额已经在追光阶段逐笔揭晓并入账，庆祝只负责收尾，不再重数一次。
var banked := false
## 特殊奖的收尾也允许金币飞进钱包：钱包数字早已到账，这里只是把过程演给玩家看。
var fly_banked := false
var special_close := 0.0
var frame_style := StyleBoxFlat.new()

func setup(view: Control) -> void:
	cabinet = view
	frame_style.draw_center = false
	frame_style.set_corner_radius_all(18)
	frame_style.set_border_width_all(3)
	multiplier = result_label(Rect2(272, 330, 222, 34), cabinet.app.ui_theme.default_font)
	var bold := FontVariation.new()
	bold.base_font = cabinet.app.ui_theme.default_font
	bold.variation_embolden = 1.15
	payout_label = result_label(Rect2(264, 328, 238, 64), bold)
	payout_ink = gold_ink(payout_label.size.y)
	multiplier.material = gold_ink(multiplier.size.y)

func result_label(rect: Rect2, font: Font) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.pivot_offset = rect.size * .5
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_color_override("font_color", WarmWhite)
	label.add_theme_color_override("font_outline_color", Color("523329"))
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_shadow_color", Color("231813"))
	label.add_theme_constant_override("shadow_offset_y", 3)
	add_child(label)
	label.hide()
	return label

static func gold_ink(height: float) -> ShaderMaterial:
	var ink := ShaderMaterial.new()
	ink.shader = TypeShader
	ink.set_shader_parameter("baseline_height", height)
	ink.set_shader_parameter("gleam", -100.0)
	return ink

static func coin_text(amount: int, show_plus := false) -> String:
	var digits := str(absi(amount))
	for index in range(digits.length() - 3, 0, -3):
		digits = digits.insert(index, ",")
	return ("−" if amount < 0 else "+" if show_plus and amount > 0 else "") + digits

static func round_net(round: Dictionary) -> int:
	return int(round.paid) - Rules.bet_total(round.staked)

static func grade(round: Dictionary) -> int:
	var paid := int(round.paid)
	var stake := Rules.bet_total(round.staked)
	var net := paid - stake
	if paid <= 0:
		return 0
	# 中奖但没赚到：到账要有反馈，但不能借用大奖的庆祝语言。
	if net <= 0:
		return 1
	if net < 1000:
		return 1
	var jackpot := cabinet_multiplier(round)
	if round.special in ["train", "small_triple", "large_triple", "grand_slam", Rules.CHICKEN_SUPER] or (not round.special.is_empty() and net >= 5000):
		return 4
	if (jackpot > 0 and net >= 1500) or (net >= 3000 and paid >= 2 * stake):
		return 3
	return 2 if paid >= 2000 else 1

static func cabinet_multiplier(round: Dictionary) -> int:
	var best := 0
	for lamp in [round.stop] + round.gifts:
		if lamp >= 0 and Rules.TRACK[lamp][0] == 0 and Rules.prize_for_lamp(round, lamp) > 0:
			best = maxi(best, Rules.TRACK[lamp][1])
	return best

static func awards(round: Dictionary) -> PackedInt32Array:
	return PackedInt32Array(round.get("gift_amounts", []))

func begin(round: Dictionary) -> void:
	clear()
	level = grade(round)
	committed_payout = int(round.paid)
	arrived = 0
	banked = round.gifts.size() > 1
	if level == 0:
		return
	active = true
	time = 0.0
	arrived_batches = 0
	var starts: Array = round.gifts if not round.gifts.is_empty() else [round.stop]
	var count := Rules.TRACK.size()
	distances.resize(count)
	var farthest := 0
	for lamp in range(count):
		var nearest := count
		for origin in starts:
			var clockwise := posmod(lamp - int(origin), count)
			nearest = mini(nearest, mini(clockwise, count - clockwise))
		distances[lamp] = nearest
		farthest = maxi(farthest, nearest)
	pulse_at = float(LEVELS[level].burst)
	# The opposing lamp fronts meet on the same beat as the gold pulse.
	spread_time = farthest * LAMP_INTERVAL
	if banked:
		arrived = committed_payout
		arrived_batches = LEVELS[level].arrivals.size()
	queue_redraw()

## 特殊奖的收尾：金额已经逐笔到账，这里只演「庆祝」。
## `celebration` 用真实派彩与净收益分级（0 表示不值得庆祝），与奖项等级无关。
func begin_special(round: Dictionary, span: float, celebration: int = 0) -> void:
	clear()
	time = 0.0
	level = clampi(celebration, 0, LEVELS.size() - 1)
	banked = true
	fly_banked = level >= 2
	pulse_at = float(LEVELS[level].burst)
	committed_payout = int(round.paid)
	arrived = committed_payout
	special_close = span
	active = true
	queue_redraw()

func clear() -> void:
	active = false
	special_close = 0.0
	fly_banked = false
	arrived = committed_payout
	hide_result()
	queue_redraw()

func advance(delta: float) -> void:
	time += delta
	if special_close > 0.0:
		if time >= special_close:
			clear()
		return
	var profile: Dictionary = LEVELS[level]
	if not banked:
		var arrivals: Array = profile.arrivals
		while arrived_batches < arrivals.size() and time >= arrivals[arrived_batches]:
			arrived_batches += 1
			arrived = roundi(float(committed_payout) * arrived_batches / arrivals.size())
	if time >= float(profile.duration):
		clear()
	queue_redraw()

func wallet_pulse() -> float:
	if not active:
		return 0.0
	if banked and not fly_banked:
		return 0.0
	var arrivals: Array = LEVELS[level].arrivals
	if arrivals.is_empty():
		return 0.0
	if special_close > 0.0:
		# 特殊奖收尾：金币最后飞进钱包时给一次脉冲（数字本身早已到账）。
		var arrival := float(arrivals[-1])
		var span := minf(.11, maxf(.04, special_close - arrival))
		return sin(PI * clampf((time - arrival) / span, 0.0, 1.0))
	if arrived_batches == 0:
		return 0.0
	var last := float(arrivals[arrived_batches - 1])
	var window := minf(.11, float(LEVELS[level].duration) - last)
	return sin(PI * clampf((time - last) / window, 0.0, 1.0))

func finish_fade() -> float:
	if special_close > 0.0:
		# 特殊奖收尾期间一直保持满亮，最后一小段才随关屏淡出。
		return 1.0 - smoothstep(special_close - .22, special_close, time)
	var end := float(LEVELS[level].duration)
	return 1.0 - smoothstep(end - .18, end, time)

func lamp_power(lamp: int) -> float:
	if not active or level < 2 or lamp < 0 or lamp >= distances.size():
		return 0.0
	var distance := distances[lamp]
	if level == 2:
		return .6 * envelope(time - pulse_at - distance * .035, .29) if distance <= 2 else 0.0
	var approach := envelope(time - (pulse_at - spread_time + distance * LAMP_INTERVAL), .17)
	var pulse := envelope(time - pulse_at, .22)
	var chase_time := time - pulse_at - .14
	var chase := 0.0
	if chase_time >= 0.0 and chase_time < .56:
		var count := Rules.TRACK.size()
		var head := float(count) * chase_time / .46
		var origin: int = cabinet.highlight()
		var behind := fposmod(head - float(posmod(lamp - origin, count)), float(count))
		chase = (1.0 - smoothstep(0.0, 4.0, behind)) * (1.0 - smoothstep(.39, .56, chase_time))
	return maxf(approach * .78, maxf(pulse, chase * .72))

static func envelope(age: float, length: float) -> float:
	return 1.0 - smoothstep(0.0, length, age) if age >= 0.0 else 0.0

static func hit_scale(age: float, grade_value: int) -> float:
	if age < 0.0 or age >= HIT_TIME or grade_value <= 0:
		return 1.0
	var strength := .08 if grade_value == 1 else .16
	if age < .026:
		return 1.0 + strength * (age / .026)
	return 1.0 + strength * cos((age - .026) * 20.0) * envelope(age - .026, HIT_TIME - .026)

func hide_result() -> void:
	multiplier.hide()
	payout_label.hide()

func show_multiplier(value: int, age: float, slide: float, target: Vector2, title_size: int) -> void:
	multiplier.visible = age >= 0.0
	if not multiplier.visible:
		return
	multiplier.text = "×%d" % value
	var points: int = 44 + cabinet.font_size_bonus
	multiplier.add_theme_font_size_override("font_size", points)
	var scale_value := 1.0
	if age < .085:
		scale_value = lerpf(.65, 1.20, smoothstep(0.0, .085, age))
	elif age < .18:
		scale_value = lerpf(1.20, .96, smoothstep(.085, .18, age))
	elif age < .25:
		scale_value = lerpf(.96, 1.0, smoothstep(.18, .25, age))
	multiplier.position = Vector2(PANEL.get_center().x, 352).lerp(target, slide) - multiplier.pivot_offset
	multiplier.scale = Vector2.ONE * lerpf(scale_value, float(title_size) / points, slide)

## 主数字永远是真实派彩 `paid`。`gold` 只表示本轮净收益是否为正，
## 亏损与持平时使用中性白色，不给庆祝性的金色与弹跳。
func show_payout(amount: int, gold: bool, age: float, count_time: float, bounce_time: float, center_y: float) -> void:
	payout_label.visible = age >= 0.0
	if not payout_label.visible:
		return
	var shown := amount
	var scale_value := 1.0
	if amount > 0 and count_time > 0.0:
		shown = roundi(amount * smoothstep(0.0, count_time, age))
		if gold:
			var bounce := clampf((age - count_time) / bounce_time, 0.0, 1.0)
			scale_value += .09 * sin(TAU * bounce) * (1.0 - bounce)
	payout_label.text = "+0" if amount > 0 and shown == 0 and count_time > 0.0 else coin_text(shown, true)
	payout_label.material = payout_ink if gold else null
	payout_label.add_theme_color_override("font_color", WarmWhite if gold else Kit.COIN_LIGHT)
	var font := payout_label.get_theme_font("font")
	# 数字位数少时撑满金额区，位数多时自动收小；滚动过程中按最终金额定字号，
	# 所以数位变化不会带着整块数字跳大小。
	var points: int = Cabinet.fit_points(font, coin_text(amount, true), AMOUNT_BOX,
		(50 if gold else 46) + cabinet.font_size_bonus, 12)
	payout_label.add_theme_font_size_override("font_size", points)
	# 和中央累计金额用同一套定位：支点落在数字墨迹中心，放大与弹跳都绕中心长。
	payout_label.size = Vector2(AMOUNT_BOX.size.x, maxf(AMOUNT_BOX.size.y, payout_label.get_minimum_size().y))
	# 金色渐变的基线跟着实际行盒走，大小字号的金顶都在同一条线上。
	payout_ink.set_shader_parameter("baseline_height", payout_label.size.y)
	payout_label.pivot_offset = Vector2(payout_label.size.x * .5, float(points) * Cabinet.INK_CENTER)
	payout_label.position = Vector2(AMOUNT_BOX.position.x, center_y - payout_label.pivot_offset.y)
	# 弹跳只放大到还放得下的程度：顶到玻璃边的长数字不再外溢。
	var ink_size := Vector2(font.get_string_size(coin_text(amount, true), HORIZONTAL_ALIGNMENT_LEFT, -1, points).x,
		float(points) * Cabinet.INK_HEIGHT)
	scale_value = minf(scale_value, Cabinet.scale_room(AMOUNT_BOX, ink_size))
	payout_label.scale = Vector2.ONE * scale_value

func _draw() -> void:
	if not active:
		return
	var level_profile: Dictionary = LEVELS[level]
	if level >= 3:
		var pulse := envelope(time - pulse_at, .34)
		if pulse > 0.0:
			frame_style.border_color = Color(Gold, pulse * .86)
			draw_style_box(frame_style, Rect2(10, 10, 740, 700))
			draw_arc(CENTER, lerpf(49.0, 145.0, 1.0 - pulse), 0, TAU, 48, Color(Gold, pulse * .72), 2.5, true)
	if level >= 4:
		# 头奖多一段慢速黄铜环扫，用它代替更大面积的频闪。
		var sweep := envelope(time - pulse_at - .30, .95)
		if sweep > 0.0:
			var radius := lerpf(56.0, 168.0, 1.0 - sweep)
			draw_arc(CENTER, radius, -PI * .72, PI * .28, 40, Color(Color("e6c078"), sweep * .55), 2.0, true)
			draw_arc(CENTER, radius + 5.0, PI * .2, PI * 1.18, 40, Color(Color("e6c078"), sweep * .28), 1.2, true)
	if level >= 2:
		var flash := envelope(time - pulse_at, .23)
		if flash > 0.0:
			for i in range(8):
				var side := -1.0 if i % 2 == 0 else 1.0
				var direction := Vector2.from_angle(i * .56)
				var spark := CENTER + Vector2(side * 116.0, 30.0) + direction * lerpf(31.0, 4.0, flash)
				draw_line(spark, spark + direction * (3.0 + i % 3), Color(WarmWhite, flash * .8), 1.6, true)
	var pulse := wallet_pulse()
	if pulse > 0.0:
		var target := wallet_target()
		draw_arc(target, lerpf(22.0, 34.0, 1.0 - pulse), 0, TAU, 28, Color(Gold, pulse * .55), 1.8, true)
	draw_coins(level_profile)

func wallet_target() -> Vector2:
	var counter: Label = cabinet.counter
	return get_global_transform_with_canvas().affine_inverse() * (
		counter.get_global_transform_with_canvas() * (counter.size * .5))

func draw_coins(profile: Dictionary) -> void:
	var arrivals: Array = profile.arrivals
	if arrivals.is_empty():
		return
	var target := wallet_target()
	var coins := int(profile.coins)
	for i in range(coins):
		var side := -1.0 if i % 2 == 0 else 1.0
		var batch := int(i / 2.0) % arrivals.size()
		var age := time - pulse_at - .012 * float(i % 4)
		var life := float(arrivals[batch]) - pulse_at - .012 * float(i % 4)
		if age < 0.0 or age >= life:
			continue
		var phase := age / life
		var lift := float(11 + (i * 17) % 40)
		var start := CENTER + Vector2(side * (86.0 if level >= 2 else 48.0), 41)
		var arc := start + Vector2(side * float(31 + (i * 13) % 68), -lift)
		var point := start.lerp(arc, ease(minf(phase / .42, 1.0), .45))
		point.y -= sin(PI * minf(phase / .42, 1.0)) * lift * .50
		if phase > .42:
			var pull := pow((phase - .42) / .58, 1.65)
			if banked and not fly_banked:
				# 钱早就入账了，这里只是金币散落的收尾，不再飞向钱包。
				point = arc.lerp(arc + Vector2(side * 26.0, 40.0), pull)
			else:
				# Travel up the sides of the reveal before curving back toward the wallet.
				var bend := Vector2(arc.x, 87)
				point = arc.lerp(bend, pull).lerp(bend.lerp(target, pull), pull)
		if not Rect2(26, 180, 708, 356).has_point(point):
			continue
		var depth := .72 + (i * 7 % 5) * .10
		var radius := float(profile.radius) * depth * lerpf(1.0, .33, smoothstep(.50, 1.0, phase))
		var turn := cos(age * (17.0 + i % 5) + i)
		var opacity := lerpf(.68, 1.0, (depth - .72) / .4)
		if level >= 2 and phase < .54:
			draw_line(start.lerp(point, .80), point, Color(Gold, opacity * .25), 2.0, true)
		draw_set_transform(point, side * .17, Vector2(maxf(.18, absf(turn)), 1.0))
		Cabinet.disc(self, Vector2(1, 1.5), radius, Color(Amber, opacity))
		Cabinet.disc(self, Vector2.ZERO, radius, Color(Gold, opacity))
		draw_arc(Vector2.ZERO, radius * .76, 0, TAU, 14, Color(WarmWhite, opacity), 1.2, true)
		draw_line(Vector2(0, -radius * .36), Vector2(0, radius * .36), Color(Amber, opacity), 1.4, true)
		draw_set_transform(Vector2.ZERO)
