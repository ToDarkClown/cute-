extends Control
## One cabinet-local presentation clock. Inputs are a snapshot of a committed round.
## 摇杆老虎机「C+B 融合精修版」：
## - 1 线（T1）：清脆轻巧（10 币飞入顶部钱包、单线高亮、0 震动 / 0 彩纸 / 0 中心大框，绝不喧宾夺主）
## - 2 线（T2）：加强双线赚翻感（COMBO ×2、双线飘字、窗顶勋章、26 币双弧入槽、微礼花与 2.6px 爽快微震）
## - 3~8 线（T3~T5）：加速连线 + 电弧给摇杆红球充能 → 红球反冲发射倍率能量球斜砸窗心 →
##   顿帧与十字激光冲击波 → 居中特大号流光金额破档飙升 + 两侧田园主角欢呼 + 双侧物理金币喷泉与彩纸暴雨。
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Cabinet = preload("res://scripts/garden_guard/s5_fruit_cabinet.gd")
const Profile = preload("res://scripts/garden_guard/s5_slot_win_profile.gd")
const TypeShader = preload("res://scripts/garden_guard/shaders/slot_win_type.gdshader")
const RewardText = preload("res://scripts/garden_guard/s5_reward_text.gd")

const GOLD := Color("ffd44f")
const COPPER := Color("d6a34c")
const WHITE_GOLD := Color("fff4cb")
const STAR := Color("fff9e9")
const CRIMSON_TOP := Color("dc2e16")
const CRIMSON_BOT := Color("6e0d06")
const FIRST_LINE := .055
const SWEEP := .10
const ORB_FLIGHT := .22
const HIT_FRACTIONS := [0.0, .5, 1.0]
const COIN_UVS := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
const CONFETTI_COLORS := [
	Color("ffe047"), Color("ff6448"), Color("78efb0"),
	Color("fff7cc"), Color("ff8ed4"), Color("66dcff"),
]
static var coin_texture: ImageTexture

var cabinet: Control
var profile: Dictionary
var paths: Array[PackedVector2Array] = []
var line_indices := PackedInt32Array()
var lit_line_indices := PackedInt32Array()
var line_starts := PackedFloat32Array()
var line_extends := PackedFloat32Array()
var events: Array = []
var next_event := 0
var amount := 0
var count_from := 0
var count_to := 0
var changed_at := 0.0
var count_time := .10
var final_counts := PackedInt32Array()
var hit_counts := PackedInt32Array()
var hit_times := PackedFloat32Array()
var cell_rects: Array[Rect2] = []
var star_origins := PackedVector2Array()
var star_velocities := PackedVector2Array()
var star_times := PackedFloat32Array()
var coin_velocities := PackedVector2Array()
var coin_traits := PackedVector4Array()
var coin_origins := PackedVector2Array()
var confetti_kin := PackedVector4Array()
var confetti_aux := PackedVector4Array()
# Transient juice arrays (cleared cleanly on clear(); small bounded counts).
var bolts: Array = []      # [{x0,y0,x1,y1,start,dur,color,size}]
var arcs: Array = []       # [{x0,y0,x1,y1,start,dur,color,seed}]
var floaters: Array = []   # [{x,y,text,start,dur,color,size}]
var shock_rings: Array = [] # [{x,y,r0,r1,start,dur,color,width}]

var time := 0.0
var total := 0.0
var resonance := 0.0
var burst := 0.0
var collection := -1.0
var first_arrival := 0.0
var coins_collected := false
var active := false
var reduced_fx := false
var shake_enabled := true
var full_board := false
var net_positive := false
var tier := 0
var win_symbol := 0
var mult_text := ""
var combo_count := 0
var lever_charge := 0.0
var lever_recoil_at := -10.0
var orb_launched := false
var orb_hit := false
var hero_active := false
var hero_shown_amount := 0
var tier_reached := 0
var hero_bump_at := -10.0
var rail_bump_at := -10.0
var payout_pulse_at := -10.0
var gleam_start_at := -10.0
var flash_at := -10.0
var flash_peak := 0.0
var hit_stop_left := 0.0
var second_wave_played := false
var last_ding_at := -10.0

# Fixed 5 children (preserves strict child_count == 5 test invariant).
var reward_label: Label
var title_label: Label
var voices: Array[AudioStreamPlayer] = []
var fanfare: AudioStreamPlayer

func setup(view: Control) -> void:
	cabinet = view
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 2
	size = cabinet.size
	material = cabinet.reel_shell_mask(cabinet.REEL_SHIFT)
	if coin_texture == null:
		coin_texture = make_coin_texture()
	var rail_local := Rect2(cabinet.ReelCabinet.RAIL_INNER.position - cabinet.REEL_SHIFT + Vector2(0.0, -2.5),
		cabinet.ReelCabinet.RAIL_INNER.size)
	reward_label = make_label(rail_local, 18)
	reward_label.add_theme_color_override("font_color", Kit.COIN_LIGHT)
	var win_local := Rect2(cabinet.ReelCabinet.WINDOW.position - cabinet.REEL_SHIFT, cabinet.ReelCabinet.WINDOW.size)
	title_label = make_label(Rect2(win_local.get_center().x - 110.0, win_local.position.y - 18.0, 220.0, 34.0), 20)
	for i in range(3):
		var voice := AudioStreamPlayer.new()
		voice.bus = cabinet.app.audio.ARCADE_BUS
		add_child(voice)
		voices.append(voice)
	fanfare = voices[0]
	for cue_name in ["reel_line_start", "reel_cell_hit", "reel_line_complete", "reel_intersection",
			"reel_coin_burst", "reel_coin_collect", "reel_confirm", "reel_charge_arc",
			"reel_orb_launch", "reel_orb_slam", "reel_tier_bump", "reel_double_pop",
			"small_spark", "small_wallet", "wallet_ding"]:
		cabinet.sounds.clip(cue_name)
	for level_def in Profile.LEVELS:
		cabinet.sounds.clip(str(level_def.audio))
	for i in range(9):
		var origin: Vector2 = cabinet.REEL_ORIGIN
		var step: Vector2 = cabinet.REEL_STEP
		cell_rects.append(Rect2(origin + Vector2(i % 3, floori(i / 3.0)) * step, cabinet.REEL_TILE_SIZE))
	final_counts.resize(9)
	hit_counts.resize(9)
	hit_times.resize(9)
	visible = false

func make_label(rect: Rect2, points: int) -> Label:
	var label := Label.new()
	add_child(label)
	label.position = rect.position
	label.size = rect.size
	label.pivot_offset = rect.size * .5
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", cabinet.app.ui_theme.default_font)
	label.add_theme_font_size_override("font_size", points + cabinet.font_size_bonus)
	label.add_theme_color_override("font_color", STAR)
	label.add_theme_color_override("font_outline_color", Color("51331d"))
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_shadow_color", Color(0.15, .08, .04, .75))
	label.add_theme_constant_override("shadow_offset_y", 3)
	var ink := ShaderMaterial.new()
	ink.shader = TypeShader
	ink.set_shader_parameter("baseline_height", rect.size.y)
	label.material = ink
	return label

func point_for(cell: int) -> Vector2:
	return cell_rects[cell].get_center()

static func format_multiplier(line_count: int) -> String:
	var numerators: Array = Rules.schedule.reels.payout_numerators
	var denom: int = int(Rules.schedule.reels.payout_denominator)
	if line_count <= 0 or line_count >= numerators.size():
		return ""
	var num := int(numerators[line_count])
	if num <= 0:
		return ""
	if num % denom == 0:
		@warning_ignore("integer_division")
		return "×%d" % (num / denom)
	return "×%.1f" % (float(num) / float(denom))

static func line_index_of(line: Array) -> int:
	for i in range(Rules.LINES.size()):
		if Rules.LINES[i] == line:
			return i
	return -1

static func make_coin_texture() -> ImageTexture:
	var image := Image.create_empty(40, 40, false, Image.FORMAT_RGBA8)
	for y in range(40):
		for x in range(40):
			var point := Vector2(x - 19.5, y - 18.0)
			var face := 1.0 - smoothstep(15.2, 16.9, point.length())
			var thickness := 1.0 - smoothstep(16.0, 17.6, (point - Vector2(0, 2.5)).length())
			var rim := smoothstep(10.4, 12.0, point.length())
			var shine := .44 + .48 * (1.0 - smoothstep(-18.0, 11.0, point.x * .62 + point.y))
			var surface := COPPER.lerp(WHITE_GOLD, shine * (1.0 if rim > .5 else .67))
			var stamp := (1.0 - smoothstep(1.0, 2.4, absf(point.x))) * (1.0 - smoothstep(5.2, 6.6, absf(point.y)))
			surface = surface.lerp(Color("ac722a"), stamp * .65)
			var metal := Color("ad7134").lerp(surface, face)
			metal.a = maxf(face, thickness)
			image.set_pixel(x, y, metal)
	return ImageTexture.create_from_image(image)

func play(lines: Array, paid: int, stake: int, light_mode: bool, allow_shake: bool, grid: Array = []) -> void:
	clear()
	if lines.is_empty():
		return
	profile = Profile.for_lines(lines.size())
	reduced_fx = light_mode
	shake_enabled = allow_shake
	full_board = bool(profile.get("full_board", false))
	net_positive = paid > stake
	tier = int(profile.get("tier", 1))
	amount = paid
	mult_text = format_multiplier(lines.size())
	win_symbol = 0
	if not grid.is_empty():
		var first_cell := int(lines[0][0])
		if first_cell >= 0 and first_cell < grid.size():
			win_symbol = int(grid[first_cell])
	count_to = 0
	count_from = 0
	changed_at = 0.0
	time = 0.0
	total = float(profile.total)
	var qualified := paid - stake >= int(profile.get("title_min_net", 1))
	title_label.text = tr(str(profile.title)) if qualified else ""
	title_label.hide()
	hero_active = bool(profile.get("hero_banner", false)) and qualified and paid > 0
	hero_shown_amount = 0
	tier_reached = 0
	combo_count = 0
	lever_charge = 0.0
	lever_recoil_at = -10.0
	orb_launched = false
	orb_hit = false
	hero_bump_at = -10.0
	rail_bump_at = -10.0
	payout_pulse_at = -10.0
	gleam_start_at = -10.0
	flash_at = -10.0
	flash_peak = 0.0
	hit_stop_left = 0.0
	second_wave_played = false
	last_ding_at = -10.0
	reward_label.text = tr("中奖") + " 0 " + cabinet.currency()
	reward_label.scale = Vector2.ONE
	count_time = minf(.14, float(profile.interval))

	var random := RandomNumberGenerator.new()
	random.seed = 94321 + lines.size() * 313 + paid
	# Line 0 keeps exact FIRST_LINE + profile.extend cadence (preserves wavefront test invariant),
	# subsequent lines accelerate cleanly (Accelerando!).
	var cursor := FIRST_LINE
	var last_end := FIRST_LINE
	for index in range(lines.size()):
		var path := PackedVector2Array()
		var line: Array = lines[index]
		var line_idx := line_index_of(line)
		line_indices.append(line_idx)
		var frac := float(index) / maxf(1.0, float(lines.size() - 1)) if lines.size() > 1 else 0.0
		var ext: float = float(profile.extend) * (1.0 if index == 0 else lerpf(0.95, 0.78, frac))
		line_starts.append(cursor)
		line_extends.append(ext)
		for step in range(3):
			var cell: int = int(line[step])
			path.append(point_for(cell))
			final_counts[cell] += 1
			events.append([cursor + float(HIT_FRACTIONS[step]) * ext, index, step, cell])
		paths.append(path)
		last_end = maxf(last_end, cursor + ext)
		var step_gap: float = float(profile.interval) * (1.0 if index == 0 else (1.0 - 0.34 * frac))
		cursor += step_gap

	events.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	resonance = last_end + SWEEP
	var uses_orb := bool(profile.get("orb_launch", false)) and hero_active
	burst = resonance + (ORB_FLIGHT if uses_orb else (.04 if tier == 2 else .025))
	total = maxf(total, burst + (1.85 if full_board else (1.50 if tier == 4 else (1.25 if tier == 3 else (.86 if tier == 2 else .62)))))
	first_arrival = INF

	var stars: int = int(profile.stars) / (2 if reduced_fx else 1)
	for i in range(stars):
		var event: Array = events[i * events.size() / maxi(1, stars)]
		star_origins.append(point_for(int(event[3])))
		star_times.append(float(event[0]))
		star_velocities.append(Vector2.from_angle(random.randf_range(-PI, PI)) * random.randf_range(38, 130))

	var coins: int = int(profile.coins) / (2 if reduced_fx else 1) if paid > 0 else 0
	var center := board_center()
	for i in range(coins):
		var side := -1.0 if i % 2 == 0 else 1.0
		var ox := side * (random.randf_range(92.0, 165.0) if hero_active else random.randf_range(30.0, 105.0))
		var oy := random.randf_range(-42.0, 48.0)
		coin_origins.append(center + Vector2(ox, oy))
		var vx := side * random.randf_range(70.0, 245.0 if tier >= 4 else (195.0 if tier >= 2 else 130.0))
		var vy := -random.randf_range(155.0, 345.0 if tier >= 4 else (260.0 if tier >= 2 else 210.0))
		coin_velocities.append(Vector2(vx, vy))
		var delay_span := .42 if tier >= 5 else (.30 if tier >= 3 else (.18 if tier == 2 else .14))
		var delay := (float(i) / maxf(1.0, float(coins))) * delay_span
		var sz := random.randf_range(7.2, 10.0) if tier >= 4 else (random.randf_range(6.4, 8.8) if tier >= 2 else random.randf_range(5.8, 7.6))
		coin_traits.append(Vector4(sz, random.randf_range(0.0, TAU), random.randf_range(12.0, 21.0), delay))
		if tier <= 2 or i % 5 != 0:
			first_arrival = minf(first_arrival, delay + coin_life(i))

	var conf: int = int(profile.get("confetti", 0)) / (2 if reduced_fx else 1) if paid > 0 else 0
	for i in range(conf):
		var side := -1.0 if i % 2 == 0 else 1.0
		var x0 := center.x + side * random.randf_range(115.0, 195.0)
		var y0 := center.y + random.randf_range(-56.0, 56.0)
		var ang := -PI * .5 + side * random.randf_range(.15, 1.02)
		var spd := random.randf_range(145.0, 315.0 if tier >= 4 else 235.0)
		confetti_kin.append(Vector4(x0, y0, cos(ang) * spd + side * 42.0, sin(ang) * spd - 48.0))
		confetti_aux.append(Vector4(random.randf_range(3.8, 6.8), random.randf_range(0.0, TAU),
			random.randf_range(-10.0, 10.0), float(i % 24)))

	active = true
	show()
	update_type()
	queue_redraw()

func clear() -> void:
	active = false
	hide()
	paths.clear()
	line_indices.clear()
	lit_line_indices.clear()
	line_starts.clear()
	line_extends.clear()
	events.clear()
	next_event = 0
	final_counts.fill(0)
	hit_counts.fill(0)
	hit_times.fill(-1.0)
	star_origins.clear()
	star_velocities.clear()
	star_times.clear()
	coin_velocities.clear()
	coin_traits.clear()
	coin_origins.clear()
	confetti_kin.clear()
	confetti_aux.clear()
	bolts.clear()
	arcs.clear()
	floaters.clear()
	shock_rings.clear()
	collection = -1.0
	coins_collected = false
	lever_charge = 0.0
	lever_recoil_at = -10.0
	orb_launched = false
	orb_hit = false
	hero_active = false
	hero_shown_amount = 0
	tier_reached = 0
	combo_count = 0
	hit_stop_left = 0.0
	flash_at = -10.0
	flash_peak = 0.0
	second_wave_played = false
	for voice in voices:
		voice.stop()

func cue(event_name: String, pitch := 1.0, gain := .45, lead := false) -> void:
	if DisplayServer.get_name() == "headless" or cabinet.app.audio.volume <= 0:
		return
	for voice in voices:
		if (lead and voice == fanfare) or (voice != fanfare and not voice.playing):
			cabinet.app.audio.play_effect(voice, cabinet.sounds.clip(event_name), pitch, gain)
			return

func lever_ball_local() -> Vector2:
	return cabinet.ReelCabinet.BASE + Vector2(0.0, -cabinet.ReelCabinet.LEVER_ARM_LENGTH * cabinet.ReelCabinet.S) - position

func rail_center_local() -> Vector2:
	return cabinet.ReelCabinet.RAIL_INNER.get_center() - position

func board_center() -> Vector2:
	return cabinet.ReelCabinet.GLASS.get_center() - position

func lever_recoil() -> float:
	if not active or lever_recoil_at < 0.0:
		return 0.0
	var age := time - lever_recoil_at
	if age < 0.0 or age >= .22:
		return 0.0
	return sin(PI * clampf(age / .22, 0.0, 1.0))

func payout_pulse() -> float:
	if not active or payout_pulse_at < 0.0:
		return 0.0
	var age := time - payout_pulse_at
	if age < 0.0 or age >= .22:
		return 0.0
	return sin(PI * clampf(age / .22, 0.0, 1.0)) * (.55 if reduced_fx else 1.0)

func is_line_lit(index: int) -> bool:
	return index in lit_line_indices

func advance(delta: float) -> void:
	if hit_stop_left > 0.0:
		if delta > .06:
			hit_stop_left = 0.0
		elif delta <= hit_stop_left:
			hit_stop_left -= delta
			queue_redraw()
			return
		else:
			delta -= hit_stop_left
			hit_stop_left = 0.0
	var old_time := time
	time += delta
	if time >= total:
		clear()
		return
	var accent := ""
	var pitch := 1.0
	var uses_orb := bool(profile.get("orb_launch", false)) and hero_active
	while next_event < events.size() and float(events[next_event][0]) <= time:
		var event: Array = events[next_event]
		var line_num: int = int(event[1])
		var step: int = int(event[2])
		var cell: int = int(event[3])
		var ev_time: float = float(event[0])
		hit_counts[cell] += 1
		hit_times[cell] = ev_time
		if step == 2:
			count_from = amount_at(ev_time)
			count_to = roundi(float(amount) * float(line_num + 1) / float(paths.size()))
			changed_at = ev_time
			combo_count = line_num + 1
			var l_idx := line_indices[line_num]
			if l_idx >= 0 and not (l_idx in lit_line_indices):
				lit_line_indices.append(l_idx)
			# C-style per-line floater (T2+) + bolt to payout rail + charging arc to lever knob (T3+)!
			var mid_cell_pt := point_for(int(Rules.LINES[l_idx][1])) if l_idx >= 0 else point_for(cell)
			var end_pt := point_for(cell)
			if tier >= 2:
				var f_txt := "LINE %d · %s" % [combo_count, format_multiplier(combo_count)]
				var f_col := Color("ffea66") if combo_count >= 4 else Color("fff7c2")
				var spread_x := float(((combo_count - 1) % 3) - 1) * 44.0
				var spread_y := -16.0 - float((combo_count - 1) % 2) * 24.0
				floaters.append({"x": mid_cell_pt.x + spread_x, "y": mid_cell_pt.y + spread_y, "text": f_txt,
					"start": ev_time, "dur": .54, "color": f_col, "size": 18 if combo_count >= 4 else 16})
			if not reduced_fx:
				bolts.append({"x0": mid_cell_pt.x, "y0": mid_cell_pt.y,
					"x1": rail_center_local().x, "y1": rail_center_local().y,
					"start": ev_time, "dur": .15, "color": Color("ffe45e"), "size": 6.5 if tier >= 2 else 4.8})
			rail_bump_at = ev_time + .12
			payout_pulse_at = ev_time + .12
			if uses_orb:
				lever_charge = clampf(float(combo_count) / float(maxi(1, paths.size())), 0.0, 1.0)
				if not reduced_fx:
					var ball := lever_ball_local()
					arcs.append({"x0": end_pt.x, "y0": end_pt.y, "x1": ball.x, "y1": ball.y,
						"start": ev_time, "dur": .22,
						"color": Color("ff9947") if combo_count >= 5 else Color("ffe66e"),
						"seed": float(combo_count) * 17.3})
					shock_rings.append({"x": ball.x, "y": ball.y, "r0": 12.0, "r1": 46.0,
						"start": ev_time, "dur": .24, "color": Color("ffe885"), "width": 2.2})
				cue("reel_charge_arc", 1.0 + minf(.35, float(line_num) * .05), .32)
		var name := "reel_intersection" if hit_counts[cell] > 1 else (
			"reel_line_complete" if step == 2 else "reel_line_start" if step == 0 else "reel_cell_hit")
		if accent != "reel_intersection" or name == "reel_intersection":
			accent = name
			pitch = 1.0 + minf(float(line_num) * .045 + float(step) * .03, .42)
		next_event += 1
	if not accent.is_empty():
		cue(accent, pitch, .38 if tier == 1 else .46)

	# Resonance: either launch lever orb (T3~T5) or direct pop (T1 / T2)
	if old_time < resonance and time >= resonance:
		if uses_orb and not orb_launched:
			orb_launched = true
			lever_recoil_at = resonance
			cue("reel_orb_launch", 1.0 + (.08 if full_board else 0.0), .52)
			if not reduced_fx:
				var ball := lever_ball_local()
				shock_rings.append({"x": ball.x, "y": ball.y, "r0": 18.0, "r1": 72.0,
					"start": resonance, "dur": .30, "color": Color("ffe06b"), "width": 3.0})
		else:
			cue(str(profile.audio) if net_positive else "small_spark", 1.0, .64 if tier >= 2 else .44, true)
			if tier == 2 and net_positive:
				cue("reel_double_pop", 1.0, .52)
			elif tier >= 3:
				cue("reel_confirm", 1.0, .34)

	# Burst / Orb Impact!
	if old_time < burst and time >= burst:
		orb_hit = true
		lever_charge = 0.0
		gleam_start_at = burst
		rail_bump_at = burst
		payout_pulse_at = burst
		hero_bump_at = burst
		var c := board_center()
		if not reduced_fx:
			var fp := float(profile.get("flash", 0.0))
			if fp > 0.0:
				flash_at = burst
				flash_peak = fp
			var hs := float(profile.get("hit_stop", 0.0))
			if hs > 0.0 and delta <= .06 and (hero_active or tier == 2):
				hit_stop_left = hs
			shock_rings.append({"x": c.x, "y": c.y, "r0": 20.0,
				"r1": 310.0 if tier >= 5 else (260.0 if tier >= 3 else (180.0 if tier == 2 else 115.0)),
				"start": burst, "dur": .48 if tier >= 3 else .36,
				"color": Color("fff7cc"), "width": 4.4 if tier >= 3 else (2.8 if tier == 2 else 2.0)})
			if tier >= 2:
				shock_rings.append({"x": c.x, "y": c.y, "r0": 10.0,
					"r1": 240.0 if tier >= 3 else 140.0, "start": burst + .03,
					"dur": .54 if tier >= 3 else .40, "color": GOLD, "width": 3.0 if tier >= 3 else 2.2})
			if tier >= 5:
				shock_rings.append({"x": c.x, "y": c.y, "r0": 36.0, "r1": 360.0,
					"start": burst + .05, "dur": .65, "color": Color("ff7a42"), "width": 3.6})
		if uses_orb:
			cue("reel_orb_slam", 1.08 if full_board else 1.0, .66, true)
			cue(str(profile.audio), 1.0, .50)
		elif not coin_traits.is_empty():
			cue("reel_coin_burst", 1.0, .38 if tier >= 2 else .26)

	# Hero Center Big Money fast tier-up roll (T3~T5)
	if hero_active and orb_hit and time >= burst:
		var roll_dur := maxf(.45, float(profile.get("roll_dur", .90)))
		var p := clampf((time - burst) / roll_dur, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - p, 2.35)
		var start_frac := .28 if tier == 3 else .16
		hero_shown_amount = roundi(float(amount) * (start_frac + (1.0 - start_frac) * eased))
		var expected_tier := 3 if (p >= .84 and tier >= 5) else (2 if (p >= .52 and tier >= 4) else (1 if p >= .24 else 0))
		if expected_tier > tier_reached:
			tier_reached = expected_tier
			hero_bump_at = time
			payout_pulse_at = time
			gleam_start_at = time
			cue("reel_tier_bump", 1.0 + float(expected_tier) * .12, .52)
			if not reduced_fx:
				flash_at = time
				flash_peak = .20
				var c := board_center()
				shock_rings.append({"x": c.x, "y": c.y, "r0": 28.0, "r1": 295.0,
					"start": time, "dur": .45, "color": Color("fff4b8"), "width": 3.8})
		if full_board and not second_wave_played and time >= burst + 1.05:
			second_wave_played = true
			cue("wallet_ding", 1.26, .48)
			hero_bump_at = time
			if not reduced_fx:
				var c := board_center()
				shock_rings.append({"x": c.x, "y": c.y, "r0": 30.0, "r1": 330.0,
					"start": time, "dur": .52, "color": Color("fff8cc"), "width": 3.6})

	# Wallet coin arrivals
	if not coins_collected and time >= burst + first_arrival:
		collection = time
		coins_collected = true
		last_ding_at = time
		cue("small_wallet" if tier == 1 else "reel_coin_collect", 1.0, .44 if tier >= 2 else .34)
	elif coins_collected and tier >= 2 and time < burst + flight_end() + .35 and time - last_ding_at >= .11:
		last_ding_at = time
		cue("wallet_ding", .96 + fposmod(time * 1.7, .24), .30)

	update_type()
	queue_redraw()

func flight_end() -> float:
	return minf(.68 if tier >= 3 else .54, maxf(.24, (total - burst) * .62))

func coin_life(index: int) -> float:
	return flight_end() * (1.0 + .09 * float(index % 4))

func shown_amount() -> int:
	return amount_at(time)

func amount_at(at: float) -> int:
	return roundi(lerpf(float(count_from), float(count_to), smoothstep(0.0, count_time, at - changed_at)))

func finish_fade() -> float:
	return 1.0 - smoothstep(total - .24, total, time)

func dim_for(cell: int) -> float:
	if not active or final_counts[cell] > 0:
		return 0.0
	var strength := .34 if tier >= 2 else .22
	return strength * smoothstep(0.0, .14, time) * finish_fade()

func rim_for(cell: int) -> float:
	if not active or hit_times[cell] < 0.0:
		return 0.0
	var pulse := 1.0 - smoothstep(.04, .26, time - hit_times[cell])
	var echo := 1.0 - smoothstep(0.0, .24, time - burst) if time >= burst else 0.0
	return minf(1.0, .38 + pulse * (.46 + float(hit_counts[cell]) * .07) + echo * .48) * finish_fade()

func symbol_scale(cell: int) -> float:
	if not active or hit_times[cell] < 0.0:
		return 1.0
	var age := time - hit_times[cell]
	var maximum: float = 1.0 + (float(profile.scale) - 1.0) * minf(1.0, .74 + float(hit_counts[cell]) * .14)
	if reduced_fx:
		maximum = lerpf(1.0, maximum, .52)
	var size_scale := lerpf(.984, 1.0, smoothstep(.21, .28, age))
	if age < .032:
		size_scale = lerpf(1.0, .962, smoothstep(0.0, .032, age))
	elif age < .105:
		size_scale = lerpf(.962, maximum, ease(clampf((age - .032) / .073, 0.0, 1.0), .45))
	elif age < .21:
		size_scale = lerpf(maximum, .984, smoothstep(.105, .21, age))
	var hop := 0.0
	if time >= burst:
		var hop_amp := .09 if tier >= 4 else (.065 if tier >= 2 else .03)
		hop = absf(sin((time - burst) * (10.5 if tier >= 4 else 8.0) + float(cell) * .6)) * hop_amp * finish_fade()
	return minf(maximum + .06, size_scale + hop * (0.5 if reduced_fx else 1.0))

func shake_offset() -> Vector2:
	if not active or not shake_enabled:
		return Vector2.ZERO
	var mul := .55 if reduced_fx else 1.0
	# Impact burst shake (T2~T5)
	if time >= burst:
		var age := time - burst
		var span := .36 if tier >= 5 else (.28 if tier >= 3 else .20)
		var decay := 1.0 - smoothstep(0.0, span, age)
		var mag := float(profile.shake) * decay
		# Extra tier-up punch shake
		if hero_active and tier_reached > 0 and hero_bump_at > burst:
			var b_age := time - hero_bump_at
			if b_age >= 0.0 and b_age < .18:
				mag = maxf(mag, (2.6 + float(tier_reached) * 1.6) * (1.0 - b_age / .18))
		if mag > .05:
			return Vector2(sin(age * 116.0), cos(age * 88.0) * .56) * mag * mul
	# Subtle crisp line-hit micro shake on multi-line combo (T2+)
	if tier >= 2 and rail_bump_at > 0.0 and time < burst:
		var r_age := time - (rail_bump_at - .12)
		if r_age >= 0.0 and r_age < .11:
			var m := (1.1 + float(combo_count) * .28) * (1.0 - r_age / .11)
			return Vector2(sin(r_age * 125.0), cos(r_age * 92.0) * .45) * m * mul
	return Vector2.ZERO

func wallet_pulse() -> float:
	if not active or collection < 0.0:
		return 0.0
	var age := time - collection
	var p := sin(PI * clampf(age / .18, 0.0, 1.0)) if age < .18 else 0.0
	if last_ding_at > collection:
		var d_age := time - last_ding_at
		if d_age >= 0.0 and d_age < .14:
			p = maxf(p, sin(PI * clampf(d_age / .14, 0.0, 1.0)) * .75)
	return p * (.5 if reduced_fx else 1.0)

func update_type() -> void:
	var motion_scale := .55 if reduced_fx else 1.0
	var bump := 0.0
	if rail_bump_at >= 0.0:
		var b_age := time - rail_bump_at
		if b_age >= 0.0 and b_age < .20:
			bump = sin(PI * clampf(b_age / .20, 0.0, 1.0)) * (.16 if tier >= 2 else .08)
	var prefix := ("%s  " % mult_text) if not mult_text.is_empty() and tier >= 2 else ""
	reward_label.text = "%s获得 +%s 金币" % [prefix, RewardText.CoinFormat.format(shown_amount())]
	reward_label.scale = Vector2.ONE * (1.0 + bump * motion_scale)
	var scan := (time - gleam_start_at) / .38 if gleam_start_at >= 0.0 else -1.0
	reward_label.material.set_shader_parameter("gleam", lerpf(160.0, 440.0, scan)
		if scan >= 0.0 and scan <= 1.0 else -100.0)
	# Keep title_label hidden when custom crest/hero card renders cleanly on screen.
	title_label.hide()

static func point_on(path: PackedVector2Array, progress: float) -> Vector2:
	return path[0].lerp(path[1], progress * 2.0) if progress <= .5 else path[1].lerp(path[2], progress * 2.0 - 1.0)

func stroke(target: Control, path: PackedVector2Array, from: float, to: float, color: Color, width: float) -> void:
	var head := point_on(path, to)
	var tail := point_on(path, from)
	if from < .5 and to > .5:
		target.draw_polyline(PackedVector2Array([tail, path[1], head]), color, width, true)
		target.draw_circle(path[1], width * .48, color, true, -1, true)
	else:
		target.draw_line(tail, head, color, width, true)

func draw_paths(target: Control) -> void:
	var echo := 1.0 - smoothstep(0.0, .32, time - burst) if time >= burst else 0.0
	for index in range(paths.size()):
		var age := time - line_starts[index]
		if age <= 0.0:
			continue
		var path := paths[index]
		var extend := line_extends[index]
		var front := minf(1.0, age / maxf(.01, extend))
		var power := float(profile.light) * finish_fade() * (
			.94 - .30 * smoothstep(extend + SWEEP, extend + SWEEP + .24, age) + echo * .55)
		if reduced_fx:
			power *= .74
		var glow_col := Color("ff8e40") if tier >= 3 else GOLD
		stroke(target, path, 0.0, front, Color(glow_col, power * .28), 12.0 + 3.0 * echo)
		stroke(target, path, 0.0, front, Color(Color("c98e34"), power * .90), 5.6)
		stroke(target, path, 0.0, front, Color(WHITE_GOLD, minf(1.0, power * 1.35)), 2.4)
		var scan := age / extend if age < extend else (age - extend) / SWEEP
		if scan < 1.0:
			var head := point_on(path, scan)
			for trail in range(1, 5):
				var end := maxf(0.0, scan - float(trail - 1) * .045)
				var start := maxf(0.0, end - .045)
				if end > start:
					stroke(target, path, start, end, Color(STAR, .72 - float(trail) * .13), 4.8 - float(trail) * .55)
			target.draw_circle(head, 3.6, Color(STAR, .92), true, -1, true)
			if not reduced_fx:
				draw_star(target, head, 8.5, .90)

func draw_hits(target: Control) -> void:
	for cell in range(9):
		if hit_counts[cell] == 0:
			continue
		var age := time - hit_times[cell]
		var hit := hit_counts[cell]
		var rect := cell_rects[cell]
		if age < .18:
			var flash := 1.0 - smoothstep(0.0, .18, age)
			target.draw_rect(rect.grow(-4), Color(GOLD, flash * .12))
			var y := rect.position.y + 8.0 + age / .18 * (rect.size.y - 16.0)
			target.draw_line(Vector2(rect.position.x + 7.0, y), Vector2(rect.end.x - 7.0, y),
				Color(WHITE_GOLD, flash * .42), 2.2, true)
			draw_star(target, point_for(cell), 3.6 + 2.0 * float(hit), flash)
		if hit >= 2:
			draw_rings(target, point_for(cell), age, mini(hit, 1 if reduced_fx else 3), 28.0 + float(hit) * 4.5)
			draw_rings(target, point_for(cell), time - burst, mini(hit - 1, 1 if reduced_fx else 2), 38.0)
			if age < .22 and not reduced_fx:
				for i in range(hit + 2):
					var direction := Vector2.from_angle(TAU * float(i) / float(hit + 2) + float(cell))
					draw_star(target, point_for(cell) + direction * (7.0 + age * 155.0), 2.8, 1.0 - age / .22)
		if hit >= 3 and age < .20 and not reduced_fx:
			draw_rays(target, point_for(cell), 8, 7.0, 34.0, (1.0 - age / .20) * .36)
	for i in range(star_times.size()):
		var age := time - star_times[i]
		if age >= 0.0 and age < .28:
			draw_star(target, star_origins[i] + star_velocities[i] * age, 1.9 + float(i % 3), 1.0 - age / .28)

func draw_rings(target: Control, center: Vector2, age: float, layers: int, radius: float) -> void:
	for layer in range(layers):
		var p := (age - float(layer) * .038) / .26
		if p >= 0.0 and p < 1.0:
			target.draw_arc(center, lerpf(8.0, radius, p), 0.0, TAU, 24,
				Color(WHITE_GOLD if layer == 0 else GOLD, (1.0 - p) * .82), 2.0, true)

func draw_star(target: Control, point: Vector2, radius: float, alpha: float) -> void:
	target.draw_line(point - Vector2(radius, 0.0), point + Vector2(radius, 0.0), Color(STAR, alpha), 1.4, true)
	target.draw_line(point - Vector2(0.0, radius), point + Vector2(0.0, radius), Color(STAR, alpha), 1.4, true)

func draw_rays(target: Control, center: Vector2, count: int, inner: float, outer: float, alpha: float,
		aspect := 1.0, speed := .65) -> void:
	if count <= 0 or alpha <= .01:
		return
	var step_ang := TAU / float(count)
	var half := step_ang * .22
	for i in range(count):
		var a0 := step_ang * float(i) + time * speed
		var v1 := Vector2.from_angle(a0 - half)
		var v2 := Vector2.from_angle(a0 + half)
		var stretch := Vector2(1.0, aspect)
		var r_out := outer - 12.0 * float(i % 2)
		target.draw_polygon(PackedVector2Array([
			center + v1 * inner * stretch,
			center + v1 * r_out * stretch,
			center + v2 * r_out * stretch,
			center + v2 * inner * stretch,
		]), PackedColorArray([
			Color(WHITE_GOLD, alpha * .92), Color(GOLD, 0.0),
			Color(GOLD, 0.0), Color(WHITE_GOLD, alpha * .92),
		]))

func draw_reel_light(target: Control) -> void:
	if not active:
		return
	target.draw_set_transform(shake_offset())
	var glass_local := Rect2(cabinet.ReelCabinet.GLASS.position - cabinet.REEL_SHIFT, cabinet.ReelCabinet.GLASS.size)
	var c := glass_local.get_center()
	# Sunburst behind winning lines & hero card (full circular rays, no more squashed 0.17 needles!)
	if time >= burst and int(profile.rays) > 0:
		var fade := finish_fade()
		var ray_count: int = int(profile.rays) / (2 if reduced_fx else 1)
		var ray_alpha := (.58 if tier >= 5 else (.46 if tier >= 4 else (.36 if tier >= 3 else .22))) * fade
		draw_rays(target, c, ray_count, 16.0, 265.0 if tier >= 3 else 185.0, ray_alpha, 1.0, .65 + float(tier_reached) * .18)
	draw_paths(target)
	draw_hits(target)
	# Interior golden frame pulse inside the glass aperture
	if time >= burst and tier >= 2:
		var fade := finish_fade()
		var pulse := .72 + .28 * sin((time - burst) * 14.0)
		var rim_w := 5.5 if tier >= 5 else (4.2 if tier >= 3 else 2.8)
		target.draw_rect(glass_local.grow(-2.5), Color(GOLD, fade * pulse * (.88 if tier >= 3 else .58)), false, rim_w)
		# Soft vignette spotlight behind center big money hero card (T3~T5)
		if hero_active:
			var post := time - burst
			var vig := minf(1.0, post / .10) * fade
			target.draw_rect(glass_local, Color(0.06, 0.04, 0.03, .40 * vig))
	target.draw_set_transform(Vector2.ZERO)

func draw_cabinet() -> void:
	var fade := finish_fade()
	var c := board_center()
	# Electric charging arcs (Line end -> Red Lever Ball)
	for arc in arcs:
		var age := time - float(arc.start)
		var dur := float(arc.dur)
		if age < 0.0 or age >= dur:
			continue
		var a_fade := 1.0 - age / dur
		var p0 := Vector2(float(arc.x0), float(arc.y0))
		var p1 := Vector2(float(arc.x1), float(arc.y1))
		var mid := (p0 + p1) * .5 + Vector2(sin(float(arc.seed) + age * 40.0) * 16.0, -22.0 + cos(float(arc.seed) + age * 34.0) * 12.0)
		var pts := PackedVector2Array()
		for step in range(9):
			var u := float(step) / 8.0
			var inv := 1.0 - u
			pts.append(p0 * (inv * inv) + mid * (2.0 * inv * u) + p1 * (u * u))
		draw_polyline(pts, Color(arc.color, a_fade * .85), 4.6 * a_fade, true)
		draw_polyline(pts, Color(1.0, 1.0, 1.0, a_fade), 1.8 * a_fade, true)

	# Bolts (Line midpoint -> bottom payout rail)
	for b in bolts:
		var age := time - float(b.start)
		var dur := float(b.dur)
		if age < 0.0 or age >= dur:
			continue
		var u := clampf(age / dur, 0.0, 1.0)
		var e := u * (2.0 - u)
		var p0 := Vector2(float(b.x0), float(b.y0))
		var p1 := Vector2(float(b.x1), float(b.y1))
		var head := p0.lerp(p1, e) + Vector2(0.0, -sin(u * PI) * 24.0)
		var tail_u := maxf(0.0, u - .16)
		var tail_e := tail_u * (2.0 - tail_u)
		var tail := p0.lerp(p1, tail_e) + Vector2(0.0, -sin(tail_u * PI) * 24.0)
		draw_line(tail, head, b.color, float(b.size), true)
		draw_circle(head, float(b.size) * .68, Color.WHITE, true, -1, true)

	# Shockwave rings
	for r in shock_rings:
		var age := time - float(r.start)
		var dur := float(r.dur)
		if age < 0.0 or age >= dur:
			continue
		var p := age / dur
		var e := 1.0 - pow(1.0 - p, 2.2)
		var rad := lerpf(float(r.r0), float(r.r1), e)
		draw_arc(Vector2(float(r.x), float(r.y)), rad, 0.0, TAU, 44,
			Color(r.color, (1.0 - p) * .88), float(r.width) * (1.0 - p * .45), true)

	# Per-line combo callout floaters (T2+)
	var font: Font = cabinet.app.ui_theme.default_font
	for f in floaters:
		var age := time - float(f.start)
		var dur := float(f.dur)
		if age < 0.0 or age >= dur:
			continue
		var p := age / dur
		var alpha := minf(1.0, p * 8.0) * (1.0 - smoothstep(.58, 1.0, p))
		var sc := lerpf(.72, 1.12, clampf(p / .16, 0.0, 1.0)) if p < .16 else lerpf(1.12, 1.0, clampf((p - .16) / .14, 0.0, 1.0))
		var pos := Vector2(float(f.x), float(f.y) - 34.0 * ease(p, .45))
		draw_outlined_text(font, str(f.text), pos, roundi(float(f.size) * sc), Color(f.color, alpha), Color("3d1706", alpha * .92), 2.2)

	# Live COMBO ×N badge in top-right of reel glass (T2+; fades cleanly once center hero card lands)
	if combo_count >= 2:
		var combo_fade := fade
		if hero_active and time >= burst:
			combo_fade *= 1.0 - smoothstep(0.0, .14, time - burst)
		if combo_fade > .02:
			var glass_local := Rect2(cabinet.ReelCabinet.GLASS.position - position, cabinet.ReelCabinet.GLASS.size)
			var badge_pos := Vector2(glass_local.end.x - 66.0, glass_local.position.y + 24.0)
			var hot := clampf(float(combo_count - 1) / 6.0, 0.0, 1.0)
			var sc := 1.0 + (.10 if time < burst else .03) * sin(time * 16.0)
			var half_b := Vector2(56.0, 16.0) * sc
			var badge_rect := Rect2(badge_pos - half_b, half_b * 2.0)
			Cabinet.fill_round(self, badge_rect, 9.0 * sc,
				Color(Color("ff4836") if hot > .5 else Color("f29924"), combo_fade), Color("8f1a0c", combo_fade))
			Cabinet.box(self, badge_rect, Color.TRANSPARENT, Color("fff08a", combo_fade), 9, 2)
			draw_outlined_text(font, "COMBO ×%d" % combo_count, badge_pos + Vector2(0.0, 5.5 * sc),
				roundi(15.0 * sc), Color("fffbe0", combo_fade), Color("3d1205", combo_fade), 1.8)

	# T2 Double-Line Profit Crest on top edge of reel window (direct local coords, never clipped by shell shader!)
	if tier == 2 and net_positive and time >= burst:
		var win_local := Rect2(cabinet.ReelCabinet.WINDOW.position - position, cabinet.ReelCabinet.WINDOW.size)
		var pill_center := Vector2(c.x, win_local.position.y + 3.0)
		var post := time - burst
		var pop := lerpf(.78, 1.08, clampf(post / .14, 0.0, 1.0)) if post < .14 else lerpf(1.08, 1.0, clampf((post - .14) / .12, 0.0, 1.0))
		var half_p := Vector2(98.0, 15.0) * pop
		var pill := Rect2(pill_center - half_p, half_p * 2.0)
		Cabinet.fill_round(self, pill, 14.0 * pop, Color("2e805c", fade), Color("164834", fade))
		Cabinet.box(self, pill, Color.TRANSPARENT, Color("ffe58a", fade), 14, 2)
		draw_outlined_text(font, "⚡ 双线赚翻 · %s ⚡" % mult_text, pill_center + Vector2(0.0, 5.5 * pop),
			roundi(14.0 * pop), Color("fff9d6", fade), Color("1b301f", fade), 1.6)

	# Flying Blazing Multiplier Orb from Red Lever Knob -> Glass Center (T3~T5)
	if orb_launched and time >= resonance and time < burst:
		var u := clampf((time - resonance) / maxf(.01, burst - resonance), 0.0, 1.0)
		var e := u * u
		var ball := lever_ball_local()
		var orb_pt := ball.lerp(c, e) + Vector2(0.0, -sin(u * PI) * 56.0)
		draw_line(ball, orb_pt, Color("ffc648", .76 * (1.0 - u * .3)), 14.0 * (1.0 - u * .35), true)
		draw_orb_badge(font, orb_pt, mult_text, "暴击", .82 + .90 * u, 1.0)

	# Cross-laser horizontal flash right at orb impact!
	if hero_active and time >= burst and time < burst + .42 and not reduced_fx:
		var lf := 1.0 - (time - burst) / .42
		var glass_local := Rect2(cabinet.ReelCabinet.GLASS.position - position, cabinet.ReelCabinet.GLASS.size)
		var h_half := 18.0 * lf
		draw_rect(Rect2(glass_local.position.x, c.y - h_half, glass_local.size.x, h_half * 2.0), Color(WHITE_GOLD, lf * .65))
		draw_rect(Rect2(glass_local.position.x, c.y - h_half * .38, glass_local.size.x, h_half * .76), Color(1.0, 1.0, 1.0, lf * .92))

	# C+B Center Big Money Hero Plaque (T3 / T4 / T5)
	if hero_active and time >= burst:
		draw_hero_money_card(font, c, fade)

func draw_orb_badge(font: Font, center: Vector2, main_txt: String, sub_txt: String, sc: float, alpha: float) -> void:
	Cabinet.disc(self, center, 58.0 * sc, Color("ffdc72", .32 * alpha))
	Cabinet.disc(self, center, 44.0 * sc, Color("ffe57a", alpha))
	Cabinet.disc(self, center, 40.0 * sc, Color("d92d18", alpha))
	draw_outlined_text(font, main_txt, center + Vector2(0.0, 4.0 * sc), roundi(26.0 * sc), Color("fff9d1", alpha), Color("471206", alpha), 2.4 * sc)
	draw_outlined_text(font, sub_txt, center + Vector2(0.0, 26.0 * sc), roundi(11.0 * sc), Color("ffe48f", alpha), Color("471206", alpha), 1.4 * sc)

func draw_hero_money_card(font: Font, center: Vector2, fade: float) -> void:
	var post := time - burst
	var enter := clampf(post / .09, 0.0, 1.0)
	var a := enter * fade
	if a <= .02:
		return
	var bump_age := time - hero_bump_at if hero_bump_at >= 0.0 else 9.0
	var bump := sin(PI * clampf(bump_age / .22, 0.0, 1.0)) * .14 if bump_age >= 0.0 and bump_age < .22 else 0.0
	var spring := 1.0 + .20 * exp(-post * 11.0) * cos(post * 26.0) + bump
	if reduced_fx:
		spring = lerpf(1.0, spring, .5)

	# Direct local coordinates around `center` (never shift transform origin into negative x,
	# so `rounded_panel_clip.gdshader` keeps both halves of the hero card 100% intact).
	var card_w := 334.0 * spring
	var card_h := 116.0 * spring
	var half := Vector2(card_w * .5, card_h * .5)
	var card := Rect2(center - half, Vector2(card_w, card_h))
	var top_col := CRIMSON_TOP if tier >= 5 else (Color("cc3f18") if tier == 4 else Color("b84c18"))
	var bot_col := CRIMSON_BOT if tier >= 5 else Color("631708")
	var wing_col := Color("ff5830", a) if tier >= 5 else Color("f09424", a)

	# Sharp golden-orange arcade wings
	for side in [-1.0, 1.0]:
		var wing := PackedVector2Array([
			center + Vector2(side * (half.x - 6.0 * spring), -20.0 * spring),
			center + Vector2(side * (half.x + 30.0 * spring), 0.0),
			center + Vector2(side * (half.x - 6.0 * spring), 20.0 * spring),
		])
		draw_colored_polygon(wing, wing_col)
		draw_polyline(PackedVector2Array([wing[0], wing[1], wing[2], wing[0]]), Color("fff29c", a), 2.0, true)

	# Main plaque
	Cabinet.fill_round(self, card, 19.0 * spring, Color(top_col, a), Color(bot_col, a))
	Cabinet.box(self, card, Color.TRANSPARENT, Color("ffe57a", a), roundi(19.0 * spring), 3)
	Cabinet.box(self, card.grow(-6.5 * spring), Color.TRANSPARENT, Color(1.0, .96, .78, .44 * a), roundi(14.0 * spring), 1)

	# Top crown pill with tier-up title
	var tier_title := "满盘神迹" if (tier_reached >= 3 or (full_board and tier_reached >= 2)) else (
		"超级暴击" if (tier_reached >= 2 or (tier >= 4 and tier_reached >= 1)) else (
		"四线暴击" if paths.size() == 4 else "多线暴击"))
	var pill_half := Vector2(114.0, 16.0) * spring
	var pill_center := center + Vector2(0.0, -half.y)
	var pill := Rect2(pill_center - pill_half, pill_half * 2.0)
	Cabinet.fill_round(self, pill, 15.0 * spring, Color("ffe066", a), Color("cc7914", a))
	Cabinet.box(self, pill, Color.TRANSPARENT, Color("fff8d4", a), roundi(15.0 * spring), 2)
	draw_outlined_text(font, "⚡ %s · %s ⚡" % [tier_title, mult_text], pill_center + Vector2(0.0, 5.5 * spring),
		roundi(15.0 * spring), Color("4e1306", a), Color("fff6cf", a * .55), 1.0)

	# Flanking cheering winning mascots!
	if not cabinet.portraits.is_empty() and win_symbol >= 0 and win_symbol < cabinet.portraits.size():
		var tex: Texture2D = cabinet.portraits[win_symbol]
		if tex != null:
			var hop := absf(sin(time * 11.5)) * (9.0 if not reduced_fx else 3.5) * spring
			var sz := Vector2(48.0, 48.0) * spring
			for side in [-1.0, 1.0]:
				var m_center := center + Vector2(side * (half.x - 38.0 * spring), 4.0 * spring - hop)
				draw_texture_rect(tex, Rect2(m_center - sz * .5, sz), false, Color(1.0, 1.0, 1.0, a))

	# Giant gleaming payout digits (+50,000)!
	var big_txt := "+" + RewardText.CoinFormat.format(maxi(hero_shown_amount, 1))
	var digit_box := Rect2(center + Vector2(-114.0 * spring, -24.0 * spring), Vector2(228.0 * spring, 52.0 * spring))
	var pts := Cabinet.fit_points(font, big_txt, digit_box, roundi(42.0 * spring), 22, 6.0, 1.0)
	draw_outlined_text(font, big_txt, center + Vector2(0.0, 16.0 * spring), pts, Color("ffe66e", a), Color("3d1205", a), 3.4)
	draw_string(font, center + Vector2(-180.0, 14.5 * spring), big_txt, HORIZONTAL_ALIGNMENT_CENTER, 360.0, pts, Color("fffff2", .48 * a))

	# Diagonal gleam sweep on burst & tier-ups
	if gleam_start_at >= 0.0 and not reduced_fx:
		var g_age := time - gleam_start_at
		if g_age >= 0.0 and g_age < .42:
			var gx := lerpf(-130.0, 130.0, g_age / .42) * spring
			var band := PackedVector2Array([
				center + Vector2(gx - 22.0 * spring, -34.0 * spring),
				center + Vector2(gx + 10.0 * spring, -34.0 * spring),
				center + Vector2(gx - 8.0 * spring, 34.0 * spring),
				center + Vector2(gx - 40.0 * spring, 34.0 * spring),
			])
			draw_colored_polygon(band, Color(1.0, 1.0, .94, .32 * a * sin(PI * g_age / .42)))

	# Purely positive footer caption
	draw_string(font, center + Vector2(-140.0, half.y - 12.0 * spring), "达成 %d 条连线 · 奖励直入钱包" % paths.size(),
		HORIZONTAL_ALIGNMENT_CENTER, 280.0, roundi(12.0 * spring), Color("ffefbc", a))

func draw_outlined_text(font: Font, text: String, pos: Vector2, pts: int, fill: Color, outline: Color, thick: float) -> void:
	if font == null or text.is_empty():
		return
	var width := 360.0
	var x := pos.x - width * .5
	for dir in [Vector2(-thick, 0.0), Vector2(thick, 0.0), Vector2(0.0, -thick), Vector2(0.0, thick),
			Vector2(-thick * .7, -thick * .7), Vector2(thick * .7, -thick * .7),
			Vector2(-thick * .7, thick * .7), Vector2(thick * .7, thick * .7)]:
		draw_string(font, Vector2(x + dir.x, pos.y + dir.y), text, HORIZONTAL_ALIGNMENT_CENTER, width, pts, outline)
	draw_string(font, Vector2(x, pos.y), text, HORIZONTAL_ALIGNMENT_CENTER, width, pts, fill)

func draw_confetti() -> void:
	var age := time - burst
	if age < 0.0 or confetti_kin.is_empty():
		return
	for i in range(confetti_kin.size()):
		var kin := confetti_kin[i]
		var aux := confetti_aux[i]
		var life := 1.05 + .07 * float(i % 9)
		if age >= life:
			continue
		var t := age / life
		var alpha := minf(1.0, age * 10.0) * (1.0 - smoothstep(.66, 1.0, t))
		var drag := 1.0 - exp(-age * 2.2)
		var x := kin.x + kin.z * drag * .48
		var y := kin.y + kin.w * drag * .48 + 145.0 * age * age
		var col: Color = CONFETTI_COLORS[int(aux.w) % CONFETTI_COLORS.size()]
		col.a = alpha
		var s := aux.x
		var rot := aux.y + aux.z * age
		var wobble := .4 + .6 * absf(cos(age * 9.0 + rot))
		var shape := int(aux.w) % 3
		if shape == 0:
			var rx := Vector2.from_angle(rot) * s
			var ry := rx.orthogonal() * (.45 * wobble)
			draw_colored_polygon(PackedVector2Array([
				Vector2(x, y) - rx - ry, Vector2(x, y) + rx - ry,
				Vector2(x, y) + rx + ry, Vector2(x, y) - rx + ry]), col)
		elif shape == 1:
			var rx := Vector2.from_angle(rot) * s
			var ry := rx.orthogonal() * .68
			draw_colored_polygon(PackedVector2Array([
				Vector2(x, y) - ry, Vector2(x, y) + rx,
				Vector2(x, y) + ry, Vector2(x, y) - rx]), col)
		else:
			draw_circle(Vector2(x, y), s * .56, col, true, -1, true)

func draw_coins() -> void:
	var age := time - burst
	if age < 0.0:
		return
	var shell_local := Rect2(cabinet.ReelCabinet.SHELL.grow(-8.0).position - position,
		cabinet.ReelCabinet.SHELL.grow(-8.0).size)
	var destination: Vector2 = cabinet.counter.get_rect().get_center() - position
	for i in range(coin_traits.size()):
		var traits := coin_traits[i]
		var local_time := age - traits.w
		var life := coin_life(i)
		if local_time < 0.0 or local_time >= life:
			continue
		var t := local_time / life
		var origin := coin_origins[i] if i < coin_origins.size() else board_center()
		var velocity := coin_velocities[i]
		var point := origin + velocity * local_time + Vector2(0.0, 440.0 * local_time * local_time)
		if tier <= 2 or i % 5 != 0:
			var suck_start := .20 if tier <= 2 else .28
			var pull := pow(clampf((t - suck_start) / (1.0 - suck_start), 0.0, 1.0), 2.15)
			point = point.lerp(destination, pull) + Vector2(36.0 * sin(traits.y), -38.0) * sin(PI * pull)
		if not shell_local.has_point(point):
			continue
		var spin := cos(traits.y + local_time * traits.z)
		var alpha := minf(1.0, local_time * 16.0) * (1.0 - smoothstep(.83, 1.0, t)) * .96
		var horizontal := maxf(.20, absf(spin)) * signf(spin) if not is_zero_approx(spin) else .20
		var axis := Vector2.from_angle(.40 * sin(traits.y + local_time * 6.0)) * (traits.x + 1.0)
		var right := axis * horizontal
		var down := axis.orthogonal()
		var shine := lerpf(.76, 1.0, absf(horizontal))
		draw_colored_polygon(PackedVector2Array([point - right - down, point + right - down,
			point + right + down, point - right + down]), Color(1.0, shine, shine, alpha), COIN_UVS, coin_texture)
	var pulse := wallet_pulse()
	if pulse > 0.0:
		draw_rings(self, destination, time - collection, 1, 32.0)
		draw_star(self, destination + Vector2(28.0, 0.0), 8.0, pulse)

func _draw() -> void:
	if not active:
		return
	draw_set_transform(shake_offset())
	draw_cabinet()
	draw_confetti()
	draw_set_transform(Vector2.ZERO)
	draw_coins()
	# Warm cabinet flash on impact & tier-ups
	if flash_at >= 0.0 and flash_peak > 0.0 and not reduced_fx:
		var f_age := time - flash_at
		if f_age >= 0.0 and f_age < .28:
			var alpha := flash_peak * (1.0 - f_age / .28)
			var shell_local := Rect2(cabinet.ReelCabinet.SHELL.position - position, cabinet.ReelCabinet.SHELL.size)
			draw_rect(shell_local, Color(1.0, .96, .80, alpha))
