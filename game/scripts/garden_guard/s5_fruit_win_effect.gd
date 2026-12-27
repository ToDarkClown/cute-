extends Control
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
## Reads snapshots of committed rounds. This controller has no wallet write path.
## 方案 A（游乐场狂欢派对）：按奖项等级与真实倍率拉开 4 档正反馈爆发，
## 含旋转太阳金芒、双侧物理金币喷泉吸纳入账、田园彩纸礼花、双倍 ×2 砸印顿帧与机身震动。

const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const TypeShader = preload("res://scripts/garden_guard/shaders/slot_win_type.gdshader")
const Gold := Color("ffd04a")
const WarmWhite := Color("fff5cc")
const Amber := Color("b86f1e")
const Crimson := Color("d6381c")
const JINGLE_ACCENT := 0.79
const HIT_TIME := 0.22
const REVEAL_START := 0.12
const REVEAL_TIME := 0.35
const MULTIPLIER_START := .46
const MULTIPLIER_HOLD := .33
const MULTIPLIER_SLIDE := .18
const NET_START := MULTIPLIER_START + MULTIPLIER_HOLD + MULTIPLIER_SLIDE
const NET_COUNT := .53
const NET_BOUNCE := .18
## T1 普通小奖专属紧致时间轴：零空屏等待，0.24s 倍率快闪即滚数弹跳并扫一道轻金光。
const T1_MULT_START := 0.0
const T1_MULT_HOLD := .14
const T1_MULT_SLIDE := .10
const T1_NET_START := T1_MULT_START + T1_MULT_HOLD + T1_MULT_SLIDE
const T1_NET_COUNT := .30
const T1_NET_BOUNCE := .16
const LAMP_INTERVAL := 0.033
const CENTER := Vector2(382.2, 230.7)
const SLAM_AT := 0.28
const SLAM_FREEZE := 0.068
const SECOND_WAVE_OFFSET := 0.86

# Level 0 has no celebration. Coin/confetti counts are visual density alone.
# T1 强化但绝不喧宾夺主：12 枚轻脆金币 + 命格金豆飞入 + 柔和扫光，但 0 太阳光 / 0 礼花 / 0 机身震动。
# Level 3 keeps duration <= 2.20 so existing timing assertions remain satisfied while feeling rich.
const LEVELS := [
	{"duration": 0.0, "burst": 0.0, "arrivals": [], "coins": 0, "confetti": 0, "rays": 0, "radius": 0.0, "portrait": 0.0, "shake": 0.0},
	{"duration": 1.05, "burst": .14, "arrivals": [.56, .84], "coins": 12, "confetti": 0, "rays": 0, "radius": 6.4, "portrait": 0.0, "shake": 0.0},
	{"duration": 1.42, "burst": .24, "arrivals": [.68, .92, 1.16], "coins": 22, "confetti": 20, "rays": 10, "radius": 7.4, "portrait": 48.0, "shake": 3.0},
	{"duration": 2.15, "burst": .48, "arrivals": [.86, 1.12, 1.38, 1.66], "coins": 44, "confetti": 44, "rays": 12, "radius": 8.8, "portrait": 68.0, "shake": 5.8},
	{"duration": 2.85, "burst": .44, "arrivals": [.86, 1.14, 1.44, 1.76, 2.12], "coins": 72, "confetti": 78, "rays": 16, "radius": 9.8, "portrait": 78.0, "shake": 8.2},
]

const CONFETTI_COLORS := [
	Color("ffd447"), Color("ff6e52"), Color("7ce8a4"),
	Color("fff4bc"), Color("ff92cf"), Color("6bd4ff"),
]

var cabinet: Control
var time := 0.0
var level := 0
var active := false
var committed_payout := 0
var arrived := 0
var arrived_batches := 0
var special_ding_batches := 0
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
var is_double_slam := false
var double_slammed := false
var is_jackpot := false
var burst_played := false
var second_wave_played := false
var hit_stop_left := 0.0
var primary_lamp := -1
var frame_style := StyleBoxFlat.new()

# Precomputed deterministic particle specs (allocated once per celebration, zero draw-time allocs).
# coin: Vector4(vx, vy, delay, flags) + coin_aux: Vector4(side, radius_scale, spin_speed, suction_start)
var coin_kin: PackedVector4Array = PackedVector4Array()
var coin_aux: PackedVector4Array = PackedVector4Array()
# confetti: Vector4(x0, y0, vx, vy) + confetti_aux: Vector4(size, rot0, vrot, color_shape)
var confetti_kin: PackedVector4Array = PackedVector4Array()
var confetti_aux: PackedVector4Array = PackedVector4Array()

func setup(view: Control) -> void:
	cabinet = view
	frame_style.draw_center = false
	frame_style.set_corner_radius_all(18)
	frame_style.set_border_width_all(4)
	multiplier = result_label(cabinet.app.ui_theme.default_font)
	var bold := FontVariation.new()
	bold.base_font = cabinet.app.ui_theme.default_font
	bold.variation_embolden = 1.15
	payout_label = result_label(bold)
	payout_ink = gold_ink(payout_label.size.y)
	multiplier.material = gold_ink(multiplier.size.y)

func result_label(font: Font) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_color_override("font_color", WarmWhite)
	label.add_theme_color_override("font_outline_color", Color("4a220c"))
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_shadow_color", Color("23130b"))
	label.add_theme_constant_override("shadow_offset_y", 2)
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

static func max_award_level(round: Dictionary) -> int:
	var best := 0
	var events: Array = round.get("fruit_result", {}).get("events", [])
	for entry in events:
		best = maxi(best, int(entry.get("level", 0)))
	if best == 0:
		var special := str(round.get("special", ""))
		if not special.is_empty():
			best = int(Rules.Fruit.config.awards.get(special, {}).get("level", 1))
	return best

static func best_winning_multiplier(round: Dictionary) -> int:
	var best := 0
	var lamps: Array = [round.get("stop", -1)] + (round.get("gifts", []) as Array)
	for lamp_val in lamps:
		var lamp := int(lamp_val)
		if lamp >= 0 and lamp < Rules.TRACK.size() and Rules.prize_for_lamp(round, lamp) > 0:
			best = maxi(best, int(Rules.TRACK[lamp][1]))
	return best

## 按「奖项级别 + 命中倍率 + 真实派彩」驱动正反馈等级，不再因押注总额或净盈亏把大奖压成小奖。
## 零派彩（paid <= 0）恒为 0，绝不假装发奖。
static func grade(round: Dictionary) -> int:
	var paid := int(round.get("paid", 0))
	if paid <= 0:
		return 0
	var award_lv := max_award_level(round)
	var mult := best_winning_multiplier(round)
	if award_lv >= 4 or mult >= 100 or (award_lv >= 3 and paid >= 10000):
		return 4
	if award_lv == 3 or mult >= 30 or paid >= 4000:
		return 3
	if award_lv >= 1 or mult >= 10 or paid >= 1500:
		return 2
	return 1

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
	special_ding_batches = 0
	burst_played = false
	second_wave_played = false
	hit_stop_left = 0.0
	primary_lamp = int(round.get("stop", -1))
	var starts: Array = round.gifts if not round.gifts.is_empty() else [round.stop]
	_build_distances(starts)
	pulse_at = float(LEVELS[level].burst)
	if banked:
		arrived = committed_payout
		arrived_batches = LEVELS[level].arrivals.size()
	_seed_particles(level, int(round.get("stop", 1)) * 97 + committed_payout)
	if level == 1 and cabinet != null:
		cabinet.play_fruit_accent("small_spark", 1.0)
	queue_redraw()

## 特殊奖的收尾：金额已经逐笔到账，这里演高潮爆发、双倍 ×2 砸印与金币喷泉入账。
func begin_special(round: Dictionary, span: float, celebration: int = 0) -> void:
	clear()
	committed_payout = int(round.paid)
	arrived = committed_payout
	level = clampi(celebration, 0, LEVELS.size() - 1)
	if level == 0 or committed_payout <= 0:
		return
	time = 0.0
	banked = true
	fly_banked = level >= 1
	var special := str(round.get("special", ""))
	is_double_slam = special in ["double_award", "grand_slam"] and level >= 3
	double_slammed = false
	is_jackpot = special == "jackpot"
	pulse_at = SLAM_AT if is_double_slam else minf(float(LEVELS[level].burst), maxf(.12, span * .18))
	special_close = maxf(span, float(LEVELS[level].duration) * .85)
	special_ding_batches = 0
	burst_played = false
	second_wave_played = false
	hit_stop_left = 0.0
	var starts: Array = round.gifts if not round.gifts.is_empty() else [round.stop]
	_build_distances(starts)
	_seed_particles(level, special.hash() + committed_payout)
	active = true
	queue_redraw()

func _build_distances(starts: Array) -> void:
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
	spread_time = farthest * LAMP_INTERVAL

func _seed_particles(tier: int, seed_num: int) -> void:
	coin_kin.clear()
	coin_aux.clear()
	confetti_kin.clear()
	confetti_aux.clear()
	var profile: Dictionary = LEVELS[tier]
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(seed_num) + tier * 7919 + 137
	var coins := int(profile.coins)
	for i in range(coins):
		var side := -1.0 if i % 2 == 0 else 1.0
		var spread := 230.0 if tier >= 3 else (145.0 if tier == 2 else 118.0)
		var vx := side * rng.randf_range(58.0 if tier == 1 else 72.0, (58.0 if tier == 1 else 72.0) + spread)
		var vy := -rng.randf_range(135.0 if tier == 1 else 165.0, 290.0 if tier >= 4 else (235.0 if tier >= 2 else 190.0))
		var delay := (float(i) / maxf(1.0, float(coins))) * (0.48 if tier >= 4 else (0.30 if tier >= 3 else (0.16 if tier == 2 else 0.18)))
		# 80% 磁吸飞入顶部钱包槽，20% 向两侧抛物飞溅营造丰沛实体感；T1 小奖全部利落入袋。
		var to_wallet := 1.0 if (tier <= 1 or i % 5 != 0) else 0.0
		coin_kin.append(Vector4(vx, vy, delay, to_wallet))
		coin_aux.append(Vector4(side, rng.randf_range(.82, 1.14), rng.randf_range(12.0, 20.0),
			rng.randf_range(.32, .46)))
	var conf := int(profile.confetti)
	for i in range(conf):
		var side := -1.0 if i % 2 == 0 else 1.0
		# 从中央铭牌左右外侧喷出，避免遮挡中央标题与 +XXX 主数字。
		var x0 := CENTER.x + side * rng.randf_range(94.0, 164.0)
		var y0 := CENTER.y + rng.randf_range(-24.0, 26.0)
		var ang := -PI * .5 + side * rng.randf_range(.15, 1.05)
		var spd := rng.randf_range(135.0, 305.0 if tier >= 4 else 240.0)
		var vx := cos(ang) * spd + side * 46.0
		var vy := sin(ang) * spd - 45.0
		confetti_kin.append(Vector4(x0, y0, vx, vy))
		confetti_aux.append(Vector4(rng.randf_range(3.6, 6.8), rng.randf_range(0.0, TAU),
			rng.randf_range(-9.5, 9.5), float(i % 18)))

func clear() -> void:
	active = false
	special_close = 0.0
	fly_banked = false
	is_double_slam = false
	double_slammed = false
	is_jackpot = false
	burst_played = false
	second_wave_played = false
	hit_stop_left = 0.0
	primary_lamp = -1
	arrived = committed_payout
	coin_kin.clear()
	coin_aux.clear()
	confetti_kin.clear()
	confetti_aux.clear()
	hide_result()
	queue_redraw()

func total_length() -> float:
	return special_close if special_close > 0.0 else float(LEVELS[level].duration)

func displayed_special_total(a: Dictionary) -> int:
	if is_double_slam and not double_slammed:
		return roundi(float(committed_payout) * .5)
	return int(a.paid)

func advance(delta: float) -> void:
	if hit_stop_left > 0.0:
		hit_stop_left = maxf(0.0, hit_stop_left - delta)
		queue_redraw()
		return
	var prev_time := time
	time += delta
	# ×2 双倍砸印触发瞬间：顿帧 + 冲击音效 + 金额翻倍！
	if is_double_slam and not double_slammed and time >= SLAM_AT:
		double_slammed = true
		burst_played = true
		hit_stop_left = SLAM_FREEZE
		if cabinet != null:
			cabinet.play_fruit_accent("slam_x2", 1.0)
	# 普通大奖高潮爆发音
	elif not burst_played and level >= 3 and time >= pulse_at:
		burst_played = true
		if cabinet != null:
			cabinet.play_fruit_accent("climax_boom", 1.08 if level >= 4 else 1.0)
	# Level 4 第二波礼花高光
	if level >= 4 and not second_wave_played and time >= pulse_at + SECOND_WAVE_OFFSET:
		second_wave_played = true
		if cabinet != null:
			cabinet.play_fruit_accent("wallet_ding", 1.24)

	var profile: Dictionary = LEVELS[level]
	var arrivals: Array = profile.arrivals
	if not banked:
		while arrived_batches < arrivals.size() and time >= float(arrivals[arrived_batches]):
			arrived_batches += 1
			arrived = roundi(float(committed_payout) * arrived_batches / arrivals.size())
			if cabinet != null:
				if level >= 2:
					cabinet.play_fruit_accent("wallet_ding", .94 + float(arrived_batches) * .08)
				elif level == 1:
					cabinet.play_fruit_accent("small_wallet", .96 + float(arrived_batches) * .07)
	elif fly_banked and not arrivals.is_empty():
		var shift := pulse_at - float(LEVELS[level].burst)
		while special_ding_batches < arrivals.size() and time >= float(arrivals[special_ding_batches]) + shift:
			special_ding_batches += 1
			if cabinet != null:
				if level >= 2:
					cabinet.play_fruit_accent("wallet_ding", .96 + float(special_ding_batches) * .07)
				elif level == 1:
					cabinet.play_fruit_accent("small_wallet", .98 + float(special_ding_batches) * .06)

	if prev_time < total_length() and time >= total_length():
		clear()
		return
	queue_redraw()

func wallet_pulse() -> float:
	if not active:
		return 0.0
	if banked and not fly_banked:
		return 0.0
	var arrivals: Array = LEVELS[level].arrivals
	if arrivals.is_empty():
		return 0.0
	var shift := (pulse_at - float(LEVELS[level].burst)) if special_close > 0.0 else 0.0
	var best := 0.0
	for arrival_val in arrivals:
		var t_arr := float(arrival_val) + shift
		var age := time - t_arr
		if age >= 0.0 and age < .16:
			best = maxf(best, sin(PI * clampf(age / .16, 0.0, 1.0)))
	return best

func climax_glow() -> float:
	if not active or level < 1:
		return 0.0
	if level == 1:
		# 小奖仅给柔和暖金微晕（上限 0.30），温润喜悦但不抢大奖的炽金光环。
		var age1 := time - pulse_at
		if age1 < 0.0:
			return smoothstep(0.0, maxf(.05, pulse_at), time) * .18
		return clampf(.30 * finish_fade() * (.88 + .12 * sin(age1 * 8.0)), 0.0, .32)
	var age := time - pulse_at
	if age < 0.0:
		return smoothstep(0.0, maxf(.08, pulse_at), time) * .35
	var base := (.65 if level == 2 else (.88 if level == 3 else 1.0)) * finish_fade()
	var pulse := .82 + .18 * sin(age * 11.0)
	return clampf(base * pulse, 0.0, 1.0)

func amount_pulse() -> float:
	if not active or level < 1:
		return 0.0
	if level == 1:
		# 在小奖滚数结束落点（T1_NET_START + T1_NET_COUNT = 0.54s）给一下轻脆小弹跳。
		return clampf(envelope(time - (T1_NET_START + T1_NET_COUNT - .04), .24) * .55, 0.0, .55)
	var pop := envelope(time - pulse_at, .36) * (.85 if level == 2 else 1.15)
	if level >= 4:
		pop = maxf(pop, envelope(time - (pulse_at + SECOND_WAVE_OFFSET), .30) * .72)
	return clampf(pop, 0.0, 1.25)

func gleam_position() -> float:
	if not active or level < 1:
		return -100.0
	if level == 1:
		var age1 := time - (T1_NET_START + T1_NET_COUNT - .08)
		if age1 >= 0.0 and age1 < .42:
			return lerpf(-30.0, 200.0, age1 / .42)
		return -100.0
	var age := time - pulse_at
	if age >= 0.0 and age < .58:
		return lerpf(-35.0, 210.0, age / .58)
	if level >= 4:
		var age2 := time - (pulse_at + SECOND_WAVE_OFFSET)
		if age2 >= 0.0 and age2 < .52:
			return lerpf(-35.0, 210.0, age2 / .52)
	return -100.0

func shake_offset() -> Vector2:
	if not active or level < 2:
		return Vector2.ZERO
	var strength := float(LEVELS[level].shake)
	if strength <= 0.0:
		return Vector2.ZERO
	var age := time - pulse_at
	if age < 0.0:
		return Vector2.ZERO
	var span := .34 if level >= 4 else (.24 if level == 3 else .16)
	var decay := envelope(age, span)
	if is_double_slam and double_slammed:
		strength *= 1.22
	if decay <= 0.005:
		return Vector2.ZERO
	return Vector2(sin(age * 118.0), cos(age * 89.0) * .62) * strength * decay

func finish_fade() -> float:
	var end := total_length()
	var tail := .26 if special_close > 0.0 else .20
	return 1.0 - smoothstep(end - tail, end, time)

func lamp_power(lamp: int) -> float:
	if not active or level < 1 or lamp < 0 or lamp >= distances.size():
		return 0.0
	var distance := distances[lamp]
	if level == 1:
		# 小奖仅让命中格及左右紧邻 1 格轻轻暖亮呼应一下，不扩散全圈，把灯波留给中大奖。
		return .46 * envelope(time - pulse_at - distance * .045, .30) if distance <= 1 else 0.0
	if level == 2:
		return .72 * envelope(time - pulse_at - distance * .030, .34) if distance <= 3 else 0.0
	var approach := envelope(time - (pulse_at - spread_time + distance * LAMP_INTERVAL), .17)
	var pulse := envelope(time - pulse_at, .26)
	var chase_time := time - pulse_at - .10
	var chase := 0.0
	var chase_span := 1.55 if level >= 4 else 1.05
	if chase_time >= 0.0 and chase_time < chase_span:
		var count := Rules.TRACK.size()
		var speed := 1.9 if level >= 4 else 1.45
		var head := fposmod(chase_time * speed * float(count), float(count))
		var origin: int = cabinet.highlight()
		var behind := fposmod(head - float(posmod(lamp - origin, count)), float(count))
		var wave1 := 1.0 - smoothstep(0.0, 4.5, behind)
		var wave2 := (1.0 - smoothstep(0.0, 4.5, fposmod(behind + 12.0, float(count)))) if level >= 4 else 0.0
		chase = maxf(wave1, wave2) * (1.0 - smoothstep(chase_span - .28, chase_span, chase_time))
	return maxf(approach * .82, maxf(pulse, chase * (.88 if level >= 4 else .76)))

static func envelope(age: float, length: float) -> float:
	return 1.0 - smoothstep(0.0, length, age) if age >= 0.0 else 0.0

static func hit_scale(age: float, grade_value: int) -> float:
	if age < 0.0 or age >= HIT_TIME or grade_value <= 0:
		return 1.0
	var strength := .14 if grade_value == 1 else (.18 if grade_value == 2 else .23)
	if age < .030:
		return 1.0 + strength * (age / .030)
	return 1.0 + strength * cos((age - .030) * 19.0) * envelope(age - .030, HIT_TIME - .030)

func hide_result() -> void:
	multiplier.hide()
	payout_label.hide()

func show_multiplier(value: int, age: float, slide: float, area: Rect2, target: Vector2, title_size: int) -> void:
	multiplier.visible = age >= 0.0
	if not multiplier.visible:
		return
	multiplier.text = "×%d" % value
	var points: int = 34 + cabinet.font_size_bonus
	var scale_value := 1.0
	if age < .085:
		scale_value = lerpf(.65, 1.24, smoothstep(0.0, .085, age))
	elif age < .18:
		scale_value = lerpf(1.24, .96, smoothstep(.085, .18, age))
	elif age < .25:
		scale_value = lerpf(.96, 1.0, smoothstep(.18, .25, age))
	layout_amount(multiplier, multiplier.material, multiplier.text, area, points, 10, scale_value)
	var displayed_points := multiplier.get_theme_font_size("font_size")
	multiplier.scale = multiplier.scale.lerp(Vector2.ONE * (float(title_size) / displayed_points), slide)
	multiplier.position = area.get_center().lerp(target, slide) - multiplier.pivot_offset

## 主数字永远是真实派彩 `paid`。中奖即给予暖金正反馈，不再用亏损压灰扫兴。
func show_payout(amount: int, gold: bool, age: float, count_time: float, bounce_time: float,
		area: Rect2, max_points: int, min_points: int) -> void:
	payout_label.visible = age >= 0.0
	if not payout_label.visible:
		return
	var shown := amount
	var scale_value := 1.0
	if amount > 0 and count_time > 0.0:
		shown = roundi(amount * smoothstep(0.0, count_time, age))
		if gold:
			var bounce := clampf((age - count_time) / bounce_time, 0.0, 1.0)
			scale_value += .14 * sin(TAU * bounce) * (1.0 - bounce)
	if active and gold:
		scale_value += .08 * amount_pulse()
	payout_label.text = "+0" if amount > 0 and shown == 0 and count_time > 0.0 else coin_text(shown, true)
	payout_label.material = payout_ink if gold else null
	if payout_ink != null:
		payout_ink.set_shader_parameter("gleam", gleam_position() if gold else -100.0)
	payout_label.add_theme_color_override("font_color", WarmWhite if gold else Kit.COIN_LIGHT)
	layout_amount(payout_label, payout_ink, coin_text(amount, true), area, max_points, min_points, scale_value)

static func layout_amount(label: Label, ink: ShaderMaterial, final_text: String, area: Rect2,
		max_points: int, min_points: int, requested_scale: float) -> void:
	var font := label.get_theme_font("font")
	var points := Cabinet.fit_points(font, final_text, area, max_points, min_points)
	var ink_height := float(points) * Cabinet.INK_HEIGHT
	var ink_size := Vector2(font.get_string_size(final_text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x, ink_height)
	label.add_theme_font_size_override("font_size", points)
	label.size = Vector2(area.size.x, label.get_minimum_size().y)
	ink.set_shader_parameter("baseline_height", label.size.y)
	label.pivot_offset = Vector2(area.size.x * .5, font.get_ascent(points) - ink_height * .4)
	label.position = area.get_center() - label.pivot_offset
	label.scale = Vector2.ONE * minf(requested_scale, Cabinet.scale_room(area, ink_size))

## 旋转金色太阳放射光束：由机台在中央屏下方调用，光芒从铭牌背后盛放而不遮挡数字。
func draw_sunburst(target: Control) -> void:
	if not active or level < 2:
		return
	var age := time - pulse_at
	if age < -0.05:
		return
	var rays := int(LEVELS[level].rays)
	if rays <= 0:
		return
	var fade := smoothstep(-0.05, .14, age) * finish_fade()
	if fade <= .01:
		return
	var max_r := 148.0 if level == 2 else (196.0 if level == 3 else 248.0)
	var base_alpha := (.20 if level == 2 else (.36 if level == 3 else .50)) * fade
	var rot := time * (.55 if level < 4 else .82)
	var step := TAU / float(rays)
	for i in range(rays):
		var a0 := rot + float(i) * step
		var a1 := a0 + step * .44
		var r := max_r * (1.0 if i % 2 == 0 else .82)
		var alpha := base_alpha * (1.0 if i % 2 == 0 else .64)
		var p1 := CENTER + Vector2.from_angle(a0) * r
		var p2 := CENTER + Vector2.from_angle(a1) * r
		target.draw_polygon(PackedVector2Array([CENTER, p1, p2]),
			PackedColorArray([Color(WarmWhite, alpha), Color(Gold, 0.0), Color(Gold, 0.0)]))

func _draw() -> void:
	if not active:
		return
	var level_profile: Dictionary = LEVELS[level]
	var age := time - pulse_at

	# 0. 单格命中轻盈连结（含 T1 小奖）：命中格轻金环 + 4 颗小星芒 + 2~3 颗金豆弧线飞进中央屏！
	if not banked and primary_lamp >= 0 and time < .46:
		_draw_single_cell_spark()

	# 1. 短暂暖金高潮闪光（低透明度速退，给视觉冲击又不刺眼；T1 不闪全屏）
	if level >= 2 and age >= 0.0:
		var flash_peak := .12 if level == 2 else (.22 if level == 3 else .30)
		var flash := envelope(age, .26) * flash_peak
		if flash > .005:
			Cabinet.fill_round(self, Rect2(68, 14, 624, 544), 22,
				Color(WarmWhite, flash), Color(Gold, flash * .45))

	# 2. 灯盘内框金色冲击边 + 双层扩散冲击波环（严格贴合灯盘内腔，不压遮阳棚与底部草地）
	if level == 1 and age >= 0.0:
		# 小奖只在中央铭牌外轻轻漾开一圈克制的细金涟漪，绝不抢大奖风头。
		var ripple := envelope(age, .32)
		if ripple > 0.0:
			draw_arc(CENTER, lerpf(36.0, 92.0, 1.0 - ripple), 0, TAU, 36,
				Color(WarmWhite, ripple * .48), 1.8, true)
	if level >= 2 and age >= 0.0:
		var pulse := envelope(age, .48 if level >= 4 else .38)
		if pulse > 0.0:
			if level >= 3:
				frame_style.set_corner_radius_all(12)
				frame_style.border_color = Color(Gold, pulse * .90)
				draw_style_box(frame_style, Rect2(Vector2(101, 86), Vector2(559, 282)))
			var r_end := 140.0 if level == 2 else (210.0 if level == 3 else 265.0)
			draw_arc(CENTER, lerpf(38.0, r_end, 1.0 - pulse), 0, TAU, 48,
				Color(Gold, pulse * .82), 3.6 if level >= 3 else 2.2, true)
			if level >= 3:
				var inner := envelope(age, .34)
				if inner > 0.0:
					draw_arc(CENTER, lerpf(24.0, r_end * .74, 1.0 - inner), 0, TAU, 40,
						Color(WarmWhite, inner * .78), 2.4, true)
	if level >= 4:
		var wave2 := envelope(time - (pulse_at + SECOND_WAVE_OFFSET), .62)
		if wave2 > 0.0:
			draw_arc(CENTER, lerpf(44.0, 250.0, 1.0 - wave2), 0, TAU, 48,
				Color(Color("ffe680"), wave2 * .72), 3.2, true)
			draw_arc(CENTER, lerpf(32.0, 185.0, 1.0 - wave2), 0, TAU, 40,
				Color(WarmWhite, wave2 * .52), 1.8, true)

	# 3. 幸运彩金：顶部彩金槽金色光瀑倾泻入中央
	if is_jackpot and age >= -0.05 and age < .95:
		_draw_jackpot_cascade(age + .05)

	# 4. 田园彩纸与金星礼花
	if level >= 2 and age >= 0.0:
		_draw_confetti(age)
		if level >= 4 and time >= pulse_at + SECOND_WAVE_OFFSET:
			_draw_confetti(time - (pulse_at + SECOND_WAVE_OFFSET), .65)

	# 5. 双侧物理金币喷泉 + 磁吸飞入顶部持有金币槽
	draw_coins(level_profile)

	# 6. 钱包数码管收币金色脉冲光环
	var wp := wallet_pulse()
	if wp > 0.0:
		var target := wallet_target()
		draw_arc(target, lerpf(18.0, 42.0, 1.0 - wp), 0, TAU, 32, Color(Gold, wp * .78), 2.4, true)
		Cabinet.disc(self, target, 18.0 * wp, Color(WarmWhite, wp * .26))

	# 7. 双倍派奖 / 大满贯 ×2 重锤砸印徽章（在 SLAM_AT 前高速坠落砸向数字）
	if is_double_slam and not double_slammed:
		_draw_double_slam_seal()

## 普通单格中奖（尤其是高频的 T1 小奖）：让命中格与中央总分之间立刻有看得见的“中奖连接感”。
func _draw_single_cell_spark() -> void:
	if cabinet == null or primary_lamp < 0 or primary_lamp >= Rules.TRACK.size():
		return
	var origin: Vector2 = cabinet.lamp_center(primary_lamp)
	# 1. 命中格扩散暖金轻环 + 4 颗四角小星芒
	if time < .36:
		var p := time / .36
		var alpha := (1.0 - p) * (.72 if level == 1 else .88)
		draw_arc(origin, lerpf(10.0, 34.0 if level == 1 else 46.0, 1.0 - pow(1.0 - p, 2.2)),
			0, TAU, 24, Color(WarmWhite if level == 1 else Gold, alpha), 1.9 if level == 1 else 2.6, true)
		for s in range(4):
			var ang := float(s) * PI * .5 + PI * .25
			var dist := lerpf(10.0, 28.0 if level == 1 else 38.0, 1.0 - pow(1.0 - p, 2.0))
			var pt := origin + Vector2.from_angle(ang) * dist
			var r := (3.2 if level == 1 else 4.5) * (1.0 - p * .55)
			draw_line(pt - Vector2(r, 0), pt + Vector2(r, 0), Color(WarmWhite, alpha), 1.4, true)
			draw_line(pt - Vector2(0, r), pt + Vector2(0, r), Color(WarmWhite, alpha), 1.4, true)
	# 2. 2~3 颗金豆从命中格弧线飞入中央屏，让玩家一眼看见“这格把金币送进来了”
	var beans := 2 if level == 1 else 4
	for b in range(beans):
		var delay := float(b) * .04
		var b_age := time - delay
		var life := .24
		if b_age < 0.0 or b_age >= life:
			continue
		var bp := b_age / life
		var ep := bp * (2.0 - bp)
		var offset := Vector2((float(b) - float(beans - 1) * .5) * 12.0, -4.0)
		var pt := (origin + offset).lerp(CENTER, ep) + Vector2(0.0, -sin(PI * bp) * 26.0)
		var tail := (origin + offset).lerp(CENTER, maxf(0.0, ep - .22)) + Vector2(0.0, -sin(PI * maxf(0.0, bp - .18)) * 26.0)
		draw_line(tail, pt, Color(Gold, .76), 2.8 if level == 1 else 3.8, true)
		Cabinet.disc(self, pt, 2.8 if level == 1 else 3.6, Color(WarmWhite, .94))

func _draw_double_slam_seal() -> void:
	var p := clampf((time - .03) / maxf(.01, SLAM_AT - .03), 0.0, 1.0)
	if p <= 0.0:
		return
	var fall := p * p * p
	var pos := Vector2(CENTER.x, lerpf(CENTER.y - 135.0, CENTER.y, fall))
	var sc := lerpf(1.75, 1.08, fall)
	var radius := 24.0 * sc
	Cabinet.disc(self, pos, radius * 1.38, Color(Gold, .28 * p))
	Cabinet.disc(self, pos, radius, Crimson)
	draw_arc(pos, radius, 0, TAU, 32, Color("fff39c"), 3.2, true)
	var font: Font = cabinet.app.ui_theme.default_font
	var pts: int = roundi(22.0 * sc)
	var sz: Vector2 = font.get_string_size("×2", HORIZONTAL_ALIGNMENT_LEFT, -1, pts)
	var origin := Vector2(pos.x - sz.x * .5, pos.y + font.get_ascent(pts) * .36)
	draw_string(font, origin + Vector2(0, 1.5), "×2", HORIZONTAL_ALIGNMENT_LEFT, -1, pts, Color("3b1206"))
	draw_string(font, origin, "×2", HORIZONTAL_ALIGNMENT_LEFT, -1, pts, Color.WHITE)

func _draw_jackpot_cascade(age: float) -> void:
	var jx: float = cabinet.JACKPOT_RECT.position.x + cabinet.JACKPOT_RECT.size.x * .66
	var jy: float = cabinet.JACKPOT_RECT.get_center().y
	var start := Vector2(jx, jy)
	var fade := 1.0 - smoothstep(.60, .95, age)
	if fade <= .01:
		return
	for i in range(12):
		var phase := fposmod(age * 2.4 - float(i) * .085, 1.0)
		var sway := sin(float(i) * 1.7 + phase * 6.0) * 18.0 * sin(PI * phase)
		var pt := start.lerp(CENTER, phase) + Vector2(sway, 0.0)
		var tail := start.lerp(CENTER, maxf(0.0, phase - .14)) + Vector2(sway * .7, 0.0)
		draw_line(tail, pt, Color(Gold, .72 * fade), 4.0, true)
		Cabinet.disc(self, pt, 3.6, Color(WarmWhite, .92 * fade))

func _draw_confetti(age: float, scale_alpha: float = 1.0) -> void:
	var count := confetti_kin.size()
	if count == 0:
		return
	var bounds := Rect2(70, 20, 620, 520)
	for i in range(count):
		var kin := confetti_kin[i]
		var aux := confetti_aux[i]
		var life := 1.15 + float(i % 7) * .12
		if age < 0.0 or age >= life:
			continue
		var p := age / life
		var drag := (1.0 - exp(-age * 2.2)) / 2.2
		var pos := Vector2(kin.x + kin.z * drag, kin.y + kin.w * drag + 160.0 * age * age)
		if not bounds.has_point(pos):
			continue
		var alpha := (1.0 - smoothstep(.65, 1.0, p)) * scale_alpha * finish_fade()
		if alpha <= .02:
			continue
		var col: Color = CONFETTI_COLORS[int(aux.w) % CONFETTI_COLORS.size()]
		col.a = alpha
		var sz := aux.x
		var rot := aux.y + aux.z * age
		var shape := int(aux.w) % 3
		draw_set_transform(pos, rot, Vector2.ONE)
		if shape == 0:
			# 彩纸缎带
			var flutter := maxf(.28, absf(cos(age * 11.0 + aux.y)))
			draw_rect(Rect2(-sz, -sz * .38 * flutter, sz * 2.0, sz * .76 * flutter), col)
		elif shape == 1:
			# 四角星芒
			var s := sz * 1.15
			var m := sz * .36
			draw_colored_polygon(PackedVector2Array([
				Vector2(0, -s), Vector2(m, -m), Vector2(s, 0), Vector2(m, m),
				Vector2(0, s), Vector2(-m, m), Vector2(-s, 0), Vector2(-m, -m),
			]), col)
		else:
			# 闪光圆片
			Cabinet.disc(self, Vector2.ZERO, sz * .62, col)
		draw_set_transform(Vector2.ZERO)

func wallet_target() -> Vector2:
	var counter: Label = cabinet.counter
	return get_global_transform_with_canvas().affine_inverse() * (
		counter.get_global_transform_with_canvas() * (counter.size * .5))

func draw_coins(profile: Dictionary) -> void:
	var arrivals: Array = profile.arrivals
	var count := coin_kin.size()
	if arrivals.is_empty() or count == 0:
		return
	var target := wallet_target()
	var shift := (pulse_at - float(profile.burst)) if special_close > 0.0 else 0.0
	var bounds := Rect2(68, 36, 624, 496)
	for i in range(count):
		var kin := coin_kin[i]
		var aux := coin_aux[i]
		var side := aux.x
		var batch := int(i / 2.0) % arrivals.size()
		var age := time - pulse_at - kin.z
		var life := maxf(.38, float(arrivals[batch]) + shift - pulse_at - kin.z)
		if age < 0.0 or age >= life:
			continue
		var phase := age / life
		var start := CENTER + Vector2(side * (78.0 if level >= 2 else 46.0), 22.0)
		var suction := aux.w
		var t_ballistic := minf(age, life * suction)
		var point := start + Vector2(kin.x * t_ballistic, kin.y * t_ballistic + 340.0 * t_ballistic * t_ballistic)
		if kin.w > .5 and phase > suction:
			var pull := pow((phase - suction) / maxf(.01, 1.0 - suction), 1.55)
			var bend := Vector2(lerpf(point.x, target.x, .35) + side * 42.0, minf(point.y - 36.0, 92.0))
			point = point.lerp(bend, pull).lerp(bend.lerp(target, pull), pull)
		elif kin.w <= .5 and phase > suction:
			point = start + Vector2(kin.x * age, kin.y * age + 430.0 * age * age)
		if not bounds.has_point(point):
			continue
		var radius := float(profile.radius) * aux.y * lerpf(1.0, .42, smoothstep(.58, 1.0, phase))
		var turn := cos(age * aux.z + float(i) * 1.1)
		var opacity := (1.0 - smoothstep(.84, 1.0, phase)) * finish_fade()
		draw_set_transform(point, side * .16, Vector2(maxf(.20, absf(turn)), 1.0))
		Cabinet.disc(self, Vector2(1.1, 1.5), radius, Color(Amber, opacity))
		Cabinet.disc(self, Vector2.ZERO, radius, Color(Gold, opacity))
		draw_arc(Vector2.ZERO, radius * .74, 0, TAU, 14, Color(WarmWhite, opacity * .92), 1.3, true)
		draw_line(Vector2(0, -radius * .35), Vector2(0, radius * .35), Color(Amber, opacity * .85), 1.4, true)
		draw_set_transform(Vector2.ZERO)
