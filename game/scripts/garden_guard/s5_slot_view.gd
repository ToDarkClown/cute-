extends Control
## Cabinet presentation. Outcomes are already committed when a reel or lamp starts moving.
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Sounds = preload("res://scripts/garden_guard/s5_slot_sounds.gd")
const CoinCount = preload("res://scripts/garden_guard/s5_coin_count.gd")
const ResultLight = preload("res://scripts/garden_guard/s5_result_light.gd")
const CANVAS = Vector2i(680, 552)
const INK = Color("382c25")
const CREAM = Color("fff0cf")
const GOLD = Color("f7c46b")
const MINT = Color("c9e8a7")
const WARNING_RIM = Color("efa77f")
const WARNING_FILL = Color("523329")
const GREEN = Color("233f36")
const BED = Color("152e29")
const BARK = Color("704b38")
const REEL_SIZE = Vector2(124, 84)
const REEL_STEP = Vector2(132, REEL_SIZE.y)
const REEL_TILE_SIZE = REEL_SIZE - Vector2(0, 4)
const REEL_ICON_SIZE = Vector2(58, 58)
const REEL_ORIGIN = Vector2(26, 137)
const LAMP_ORIGIN = Vector2(25, 118)
const LAMP_STEP = Vector2(92, 41)
const LAMP_SIZE = Vector2(79, 36)
const LARGE_ICON_SIZE = 32.0
const SMALL_ICON_SIZE = 20.0
const LAMP_FRAMES = {
	0: [Color("6af4d1"), Color("438f91"), Color("c8fff0")],
	25: [Color("e38055"), Color("bd5537"), Color("ffd58d")],
	50: [Color("74bdf5"), Color("6374dc"), Color("c4edff")],
	100: [Color("ffb953"), Color("f188db"), Color("a99cfb"), Color("82ebd5"), Color("fff3a0")],
}
const REEL_SPIN_TIME = 1.65
const SPIN_TIME = 6.2
const STOP_BEAT = .20
const GIFT_TIME = .72
const AWARD_FLIGHT = .23
const SINGLE_COUNT_TIME = CoinCount.DURATION
const BRAKE_STEPS = 30
const MIN_LAMP_STEPS = 120
const START_STEPS = 10
const START_INTERVAL = .17
const CRUISE_ESTIMATE = .026
const BRAKE_FLOOR = .030
const BRAKE_INTERVAL = .34
const REEL_STOPS = [1.08, 1.36, 1.64]
const REEL_COLORS = [Color("f3cdac"), Color("d6e6ab"), Color("e8cfeb")]
const REEL_WIN_BEAT = .07
const REEL_WIN_STAGGER = .045
const REEL_WIN_RISE = .14
const REEL_WIN_HOLD = .12
const REEL_WIN_SETTLE = .30
const REPEAT_DELAY = .35
const REPEAT_INTERVAL = .075
const CELEBRATION_TIME = 1.05
const JACKPOT_TIMES = {25: 1.8, 50: 2.15, 100: 3.15}
const FEATURE_TIMES = {"super": 4.0, "train": 2.5, "large_triple": 2.7, "small_triple": 2.1}
const FEATURE_GAPS = {"super": .62, "train": .52, "large_triple": .78, "small_triple": .73}
const FEATURE_COLORS = {
	"super": [Color("ffba52"), Color("f78cdc"), Color("9ba5ff"), Color("74f5d3"), Color("fff4af")],
	"train": [Color("fbb449"), Color("ff6a45"), Color("ffe5a0")],
	"large_triple": [Color("f78dde"), Color("c695ff"), Color("ffe985")],
	"small_triple": [Color("70f5cb"), Color("5ebcff"), Color("ecffac")],
}

var app: Node
var owner_view: Control
var fruit: bool
var font_size_bonus: int
var counter: Label
var start_button: Button
var mutations: Array[Button] = []
var details_button: Button
var fruit_lights: Control
var fruit_fanfare: AudioStreamPlayer
var portraits: Array[Texture2D] = []
var replay_portrait: Texture2D
var strips_tiles: Array = []
var reel_lines: Array = []
var styles: Dictionary = {}
var motion := ""
var elapsed := 0.0
var duration := 0.0
var prior_grid: Array
var prior_lamp := -1
var lamp_beats := PackedFloat32Array()
var lamp_step := 0
var stops_played := 0
var gifts_shown := 0
var flying_to := -1
var displayed_payout := 0
var last_coin_sound := -1.0
var celebrate := CELEBRATION_TIME
var celebration_time := CELEBRATION_TIME
var special_tier := 0
var result_light: ColorRect
var held_index := -1
var held_button := MOUSE_BUTTON_NONE
var repeat_timer := 0.0
var border_time := 0.0
var lever_hit: Button
var last_signature: Array
var sounds := Sounds.new()

func setup(controller: Node, parent_view: Control) -> void:
	app = controller
	owner_view = parent_view
	size = Vector2(CANVAS)
	mouse_filter = Control.MOUSE_FILTER_STOP
	fruit = activity().kind == Rules.FRUIT
	font_size_bonus = 2 if app.model.state.settings.large_text else 0
	for actor in Rules.FRUIT_ACTORS if fruit else Rules.REEL_ACTORS:
		var portrait: Texture2D = app.art.portrait(actor)
		portraits.append(trim_portrait(portrait))
	if fruit:
		replay_portrait = trim_portrait(app.art.portrait(Rules.REPLAY_ACTOR))
		setup_fruit()
	else:
		setup_reels()
	owner_view.add_arcade_toolbar(self, 659, 15)
	get_window().focus_exited.connect(stop_repeat)
	counter = app.label(self, "", Vector2(25, 61), 17)
	counter.add_theme_color_override("font_color", CREAM)
	refresh()

func key(title: String, rect: Rect2, action: Callable) -> Button:
	var button: Button = app.button(self, title, rect, action)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14 + font_size_bonus)
	return button

func setup_fruit() -> void:
	fruit_fanfare = AudioStreamPlayer.new()
	add_child(fruit_fanfare)
	fruit_lights = Control.new()
	fruit_lights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fruit_lights.z_index = 2
	fruit_lights.draw.connect(draw_fruit_lights)
	add_child(fruit_lights)
	start_button = key("开始", Rect2(25, 494, 193, 40), start)
	start_button.tooltip_text = "开始跑灯 · Enter"
	details_button = key("中奖详情", Rect2(228, 494, 117, 40), show_details)
	for i in range(Rules.FRUIT_ACTORS.size()):
		var target := Control.new()
		target.position = bet_position(i)
		target.size = Vector2(75, 71)
		target.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		target.gui_input.connect(bet_input.bind(i))
		target.mouse_exited.connect(stop_repeat)
		add_child(target)

func setup_reels() -> void:
	# Port of the off-screen tile recycling and staggered stops in
	# CadanoX/Godot-Slot-Machine (MIT). See GODOT-SLOT-MACHINE-LICENSE.txt.
	for col in range(3):
		var strip := Control.new()
		strip.position = REEL_ORIGIN + Vector2(col * REEL_STEP.x, 0)
		strip.size = Vector2(REEL_SIZE.x, REEL_SIZE.y * 3)
		strip.clip_contents = true
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(strip)
		var tiles: Array[Panel] = []
		for row in range(4):
			var tile := Panel.new()
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.size = REEL_TILE_SIZE
			strip.add_child(tile)
			tiles.append(tile)
			var icon := TextureRect.new()
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.position = (REEL_TILE_SIZE - REEL_ICON_SIZE) * .5
			icon.size = REEL_ICON_SIZE
			icon.pivot_offset = icon.size * .5
			tile.add_child(icon)
			var rim := Panel.new()
			rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rim.size = tile.size
			rim.add_theme_stylebox_override("panel", cabinet_style(Color.TRANSPARENT, GOLD, 10))
			tile.add_child(rim)
		strips_tiles.append(tiles)
	lever_hit = key("", Rect2(473, 130, 178, 266), start)
	lever_hit.flat = true
	lever_hit.tooltip_text = "拉摇杆或按 Enter"
	lever_hit.button_down.connect(queue_redraw)
	lever_hit.button_up.connect(queue_redraw)
	start_button = key("拉摇杆  ↵", Rect2(473, 411, 178, 42), start)
	mutations.append(key("−", Rect2(24, 407, 51, 47), adjust_stake.bind(-1)))
	mutations.append(key("+", Rect2(260, 407, 51, 47), adjust_stake.bind(1)))

func activity() -> Dictionary:
	return app.model.state.camp.activity

func balance() -> int:
	return app.model.state.profile.coins

func ready_to_act() -> bool:
	var a := activity()
	return not a.is_empty() and not a.paused and motion.is_empty() and not app.modal_open and not app.save_failure and not app.store.blocked

func bet_position(index: int) -> Vector2:
	return Vector2(24 + index * 80, 409)

func stop_repeat() -> void:
	if held_index >= 0:
		held_index = -1
		held_button = MOUSE_BUTTON_NONE
		queue_redraw()

func bet_input(event: InputEvent, index: int) -> void:
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed:
		if event.button_index == held_button:
			stop_repeat()
		return
	if held_index >= 0:
		return
	if adjust_bet(index, 1 if event.button_index == MOUSE_BUTTON_LEFT else -1):
		held_index = index
		held_button = event.button_index
		repeat_timer = REPEAT_DELAY
		queue_redraw()

func adjust_stake(amount: int) -> void:
	if not ready_to_act():
		return
	var a := activity()
	a.stake = clampi(int(a.stake) + amount, 1, Rules.MAX_BET)
	if app.commit("", ""):
		cue("coin", .92 if amount < 0 else 1.0)
	refresh()

func adjust_bet(index: int, amount: int) -> bool:
	var previous_balance := balance()
	if not ready_to_act() or not Rules.adjust_bet(activity(), app.model.state.profile, index, amount):
		return false
	if app.commit("", ""):
		if amount > 0:
			cue("coin")
		elif balance() > previous_balance:
			cue("refund")
		else:
			cue("tick", .86)
	refresh()
	return true

func show_details() -> void:
	if app.modal_open or not motion.is_empty():
		return
	stop_repeat()
	app.s4_menu.fruit_prizes(activity())

func cue(name: String, pitch: float = 1.0) -> void:
	if DisplayServer.get_name() != "headless":
		app.audio.cabinet_sound(sounds.clip(name), pitch)

func start() -> void:
	if not ready_to_act():
		return
	var a := activity()
	stop_repeat()
	prior_grid = a.grid.duplicate()
	prior_lamp = int(a.stop)
	var profile: Dictionary = app.model.state.profile
	var accepted: bool = Rules.spin_fruit(a, profile) if fruit else Rules.spin_reels(a, profile)
	if accepted and app.commit("", ""):
		if is_instance_valid(result_light):
			remove_child(result_light)
			result_light.queue_free()
			result_light = null
		elapsed = 0.0
		lamp_step = 0
		stops_played = 0
		gifts_shown = 0
		flying_to = -1
		displayed_payout = 0
		last_coin_sound = -1.0
		special_tier = 0
		celebration_time = CELEBRATION_TIME
		celebrate = CELEBRATION_TIME
		motion = "spin"
		if fruit:
			fruit_fanfare.stop()
			var count: int = Rules.TRACK.size()
			var offset := int(a.stop) - maxi(0, prior_lamp) - MIN_LAMP_STEPS
			lamp_beats = fruit_lamp_beats(MIN_LAMP_STEPS + posmod(offset, count))
			duration = SPIN_TIME + STOP_BEAT
			if not a.gifts.is_empty():
				duration += gift_interval() * a.gifts.size()
			elif a.paid > 0:
				duration += SINGLE_COUNT_TIME
		else:
			duration = REEL_SPIN_TIME
		if app.model.state.settings.reduced_motion:
			finish_motion()
		else:
			cue("fruit_start" if fruit else "start")
			if fruit and DisplayServer.get_name() != "headless":
				sounds.clip.call_deferred(fruit_result_cue(a, highest_special(a)))
		refresh()

static func highest_special(a: Dictionary) -> int:
	var tier := 0
	if a.get("stop", -1) < 0:
		return tier
	for lamp in [a.stop] + a.gifts:
		if Rules.TRACK[lamp][0] == 0:
			tier = maxi(tier, Rules.TRACK[lamp][1])
	return tier

static func fruit_result_cue(a: Dictionary, tier: int) -> String:
	var feature: String = a.get("special", "")
	if not feature.is_empty():
		return "fruit_" + feature if a.paid > 0 else "fruit_special"
	if a.paid > 0 and tier > 0 and a.staked[0] > 0:
		return "fruit_jackpot" if tier == 100 else "fruit_jackpot_%d" % tier
	if a.paid >= 40:
		return "fruit_jackpot_25"
	if a.paid > 0:
		return "fruit_win"
	return "fruit_special" if tier > 0 else "miss"

func finish_motion() -> void:
	var a := activity()
	motion = ""
	var reduced_motion: bool = app.model.state.settings.reduced_motion
	var featured: bool = fruit and not a.get("special", "").is_empty()
	var rainbow := false
	if fruit:
		displayed_payout = int(a.paid)
		special_tier = highest_special(a)
		rainbow = featured or special_tier > 0
		if featured:
			celebration_time = FEATURE_TIMES[a.special] if a.paid > 0 else 1.2
		elif special_tier > 0:
			celebration_time = JACKPOT_TIMES[special_tier] if a.staked[0] > 0 and a.paid > 0 else 1.2
		if DisplayServer.get_name() != "headless" and app.audio.volume > 0:
			fruit_fanfare.stream = sounds.clip(fruit_result_cue(a, special_tier))
			fruit_fanfare.volume_db = linear_to_db(maxf(.0001, float(app.audio.volume)))
			fruit_fanfare.play()
	else:
		var line_count := Rules.winning_lines(a.grid).size()
		rainbow = line_count >= 3
		cue(("jackpot" if line_count >= 2 else "win") if a.paid > 0 else "miss")
	celebrate = 0.0 if (a.paid > 0 or special_tier > 0 or featured) and not reduced_motion else celebration_time
	if rainbow:
		var light := ResultLight.new()
		light.name = "SlotResultLight"
		light.z_index = 3
		add_child(light)
		# The cabinet art is rendered below the overlay, so keep the rays translucent over the controls.
		light.play(ResultLight.RAINBOW, reduced_motion, 0.64)
		result_light = light

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		start()
		get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	var a := activity()
	if a.is_empty():
		return
	if fruit and not app.model.state.settings.reduced_motion:
		border_time = fposmod(border_time + dt, 5.0)
		queue_redraw()
	if held_index >= 0:
		if not ready_to_act():
			stop_repeat()
		else:
			repeat_timer -= dt
			if repeat_timer <= 0.0:
				repeat_timer = REPEAT_INTERVAL
				if not adjust_bet(held_index, 1 if held_button == MOUSE_BUTTON_LEFT else -1):
					stop_repeat()
	if not motion.is_empty() and not a.paused:
		var previous := elapsed
		elapsed += dt
		if not app.model.state.settings.reduced_motion:
			if fruit:
				if not a.gifts.is_empty() and elapsed > SPIN_TIME:
					elapsed = minf(elapsed, maxf(SPIN_TIME, previous) + minf(gift_interval() * .32, AWARD_FLIGHT * .7))
				play_lamp_cues(previous)
				count_coins(fruit_payout_at(a), elapsed)
			else:
				while stops_played < REEL_STOPS.size() and elapsed >= REEL_STOPS[stops_played]:
					cue("reel_stop", 1.0 + stops_played * .12)
					stops_played += 1
		if elapsed >= duration or app.model.state.settings.reduced_motion:
			finish_motion()
	elif celebrate < celebration_time:
		celebrate = celebration_time if app.model.state.settings.reduced_motion else minf(celebrate + dt, celebration_time)
		if not fruit:
			count_coins(roundi(a.paid * ease(minf(celebrate / .82, 1.0), .5)), REEL_SPIN_TIME + celebrate)
	refresh()

static func fruit_lamp_beats(steps: int) -> PackedFloat32Array:
	# Five laps: a short run-up, a steady mechanical cruise, then a braking tail
	# that hands the closing lamps their own beat.
	var start := mini(START_STEPS, maxi(1, steps - 2))
	var brake := mini(BRAKE_STEPS, steps - start)
	var cruise_steps := maxi(1, steps - start - brake)
	var cruise := CRUISE_ESTIMATE
	for attempt in range(3):
		cruise = maxf(.012, cruise + (SPIN_TIME - beat_total(steps, start, brake, cruise)) / cruise_steps)
	var times := PackedFloat32Array()
	var time := 0.0
	for i in range(start):
		time += start_beat(i, start, cruise)
		times.append(time)
	for i in range(cruise_steps):
		time += cruise
		times.append(time)
	for i in range(brake):
		time += brake_beat(i, brake)
		times.append(time)
	times[-1] = SPIN_TIME
	return times

static func start_beat(index: int, count: int, cruise: float) -> float:
	return cruise + (START_INTERVAL - cruise) * pow(1.0 - float(index) / count, 1.8)

static func brake_beat(index: int, count: int) -> float:
	return BRAKE_FLOOR + (BRAKE_INTERVAL - BRAKE_FLOOR) * pow(float(index + 1) / count, 3.2)

static func beat_total(steps: int, start: int, brake: int, cruise: float) -> float:
	var total := 0.0
	for i in range(start):
		total += start_beat(i, start, cruise)
	total += cruise * maxi(1, steps - start - brake)
	for i in range(brake):
		total += brake_beat(i, brake)
	return total

func play_lamp_cues(previous: float) -> void:
	var previous_step := lamp_step
	while lamp_step < lamp_beats.size() and elapsed >= lamp_beats[lamp_step]:
		lamp_step += 1
	if previous < SPIN_TIME and elapsed >= SPIN_TIME:
		cue("lamp_stop")
	elif elapsed < SPIN_TIME and lamp_step > previous_step:
		cue("tick", 1.0 if lamp_step % 2 == 0 else .95)
	var flight := flight_index()
	if flight >= 0 and flight != flying_to:
		cue("award_fly" if activity().get("special", "") != "train" else "train_move")
		flying_to = flight
	var shown := revealed_gifts()
	if shown > gifts_shown:
		var train: bool = activity().get("special", "") == "train"
		var pitch := 1.0 + ((shown - 1) % 4) * .07
		cue("train_step" if train else "gift", pitch)
		gifts_shown = shown

func count_coins(amount: int, clock: float) -> void:
	# The model has already credited the result. This counter controls presentation only.
	if amount > displayed_payout and clock - last_coin_sound >= CoinCount.TICK_INTERVAL:
		cue("coin_count", CoinCount.tick_pitch(amount, int(activity().paid)))
		last_coin_sound = clock
	displayed_payout = amount

func fruit_payout_at(a: Dictionary) -> int:
	var age := elapsed - SPIN_TIME - STOP_BEAT
	if age <= 0.0:
		return 0
	if a.gifts.is_empty():
		return CoinCount.amount_at(int(a.paid), age)
	var revealed := revealed_gifts()
	var paid := 0
	for i in range(revealed):
		var part := mini(int(a.paid) - paid, Rules.prize_for_lamp(a, a.gifts[i]))
		if i == revealed - 1:
			var progress := (age - i * gift_interval() - AWARD_FLIGHT) / (gift_interval() - AWARD_FLIGHT - .035)
			part = floori(part * ease(clampf(progress, 0.0, 1.0), .7))
		paid += part
	return paid

func refresh() -> void:
	var a := activity()
	var allowed := ready_to_act()
	var signature := [balance(), a.stake, a.stop, a.paid, a.spun, a.bets.hash(), a.repeat_bets.hash(), allowed, motion, celebrate]
	if signature == last_signature and motion.is_empty():
		return
	last_signature = signature
	var shown_payout := int(a.paid)
	if fruit and motion == "spin":
		shown_payout = displayed_payout
	elif motion == "spin":
		shown_payout = 0
	elif not fruit and celebrate < celebration_time:
		shown_payout = displayed_payout
	counter.text = "账户金币  %d" % (balance() - int(a.paid) + shown_payout)
	var counting := motion == "spin" and last_coin_sound >= 0.0 and elapsed - last_coin_sound < .14
	counter.add_theme_color_override("font_color", GOLD if counting or celebrate < celebration_time else CREAM)
	if fruit:
		var due := Rules.bet_total(a.repeat_bets)
		var total := Rules.bet_total(a.bets) + due
		start_button.disabled = not allowed or total == 0 or due > balance()
		details_button.disabled = not motion.is_empty()
		fruit_lights.queue_redraw()
	else:
		reel_lines = Rules.winning_lines(a.grid) if motion.is_empty() and a.spun and a.paid > 0 else []
		start_button.disabled = not allowed or balance() < a.stake
		lever_hit.disabled = start_button.disabled
		mutations[0].disabled = not allowed or a.stake == 1
		mutations[1].disabled = not allowed or a.stake == Rules.MAX_BET
		update_reels(a.grid)
	queue_redraw()

func update_reels(grid: Array) -> void:
	var winners := []
	for line in reel_lines:
		winners.append_array(line)
	for col in range(3):
		var steps := 9 + 3 * col
		var travel := float(steps)
		if motion == "spin":
			var delay := .10 * col
			var time := clampf((elapsed - delay) / (REEL_STOPS[col] - delay), 0, 1)
			travel *= Tween.interpolate_value(0.0, 1.0, time, 1.0, Tween.TRANS_QUART, Tween.EASE_OUT)
		var whole := int(floor(travel))
		for i in range(4):
			var tile: Panel = strips_tiles[col][i]
			var row := i - 1
			tile.visible=motion=="spin" or row>=0
			var index := row - whole
			var final_row := index + steps
			var symbol := posmod(index + col * 7, portraits.size())
			if motion == "spin" and index >= 0 and index < 3:
				symbol = int(prior_grid[index * 3 + col])
			if final_row >= 0 and final_row < 3:
				symbol = int(grid[final_row * 3 + col])
			tile.position.y = (row + fposmod(travel, 1.0)) * REEL_SIZE.y
			var icon: TextureRect = tile.get_child(0)
			var rim: Panel = tile.get_child(1)
			var lit := row * 3 + col in winners
			var time := celebrate - REEL_WIN_BEAT - (col + row) * REEL_WIN_STAGGER
			var raised := 0.0
			var glow := 0.0
			if lit:
				if time < REEL_WIN_RISE:
					raised = ease(clampf(time / REEL_WIN_RISE, 0, 1), .42)
				else:
					var settle := smoothstep(REEL_WIN_HOLD, REEL_WIN_HOLD + REEL_WIN_SETTLE, time - REEL_WIN_RISE)
					raised = 1.0 - settle
				glow = smoothstep(.04, REEL_WIN_RISE + .04, time)
				glow *= 1.0 - smoothstep(REEL_WIN_RISE + REEL_WIN_HOLD, REEL_WIN_RISE + REEL_WIN_HOLD + REEL_WIN_SETTLE, time)
			icon.texture = portraits[symbol]
			icon.scale = Vector2.ONE * (1.0 + .16 * raised)
			rim.visible = lit
			rim.modulate.a = .56 * smoothstep(0.0, REEL_WIN_RISE, time) + .44 * glow
			tile.add_theme_stylebox_override("panel", cabinet_style(REEL_COLORS[symbol], Color("a7895c"), 10))

func draw_reel_lines() -> void:
	for line in reel_lines:
		for i in range(line.size() - 1):
			var first: int = line[i]
			var next: int = line[i + 1]
			var start := Vector2(first % 3, floori(first / 3.0))
			var end := Vector2(next % 3, floori(next / 3.0))
			var origin := REEL_ORIGIN + REEL_TILE_SIZE * .5
			var start_time := REEL_WIN_BEAT + (start.x + start.y) * REEL_WIN_STAGGER
			var light := smoothstep(start_time + .03, start_time + .16, celebrate)
			draw_line(origin + start * REEL_STEP, origin + end * REEL_STEP, Color(GOLD, .72 * light), 2.5, true)

func lamp_position(index: int) -> Vector2:
	if index < 7:
		return Vector2(index, 0)
	if index < 12:
		return Vector2(6, index - 6)
	if index < 19:
		return Vector2(18 - index, 6)
	return Vector2(0, 24 - index)

func highlight() -> int:
	var a := activity()
	if motion != "spin":
		return int(a.stop)
	if elapsed >= SPIN_TIME:
		var gifts := revealed_gifts()
		return int(a.gifts[gifts - 1]) if gifts > 0 else int(a.stop)
	var count := Rules.TRACK.size()
	return posmod(maxi(0, prior_lamp) + lamp_step, count)

func revealed_gifts() -> int:
	var count: int = activity().gifts.size()
	if motion.is_empty():
		return count
	return clampi(1 + floori((elapsed - SPIN_TIME - STOP_BEAT - AWARD_FLIGHT) / gift_interval()), 0, count)

func gift_interval() -> float:
	return FEATURE_GAPS.get(activity().get("special", ""), GIFT_TIME)

func flight_index() -> int:
	if motion.is_empty():
		return -1
	var age := elapsed - SPIN_TIME - STOP_BEAT
	if age < 0.0:
		return -1
	var index := floori(age / gift_interval())
	return index if index < activity().gifts.size() and fposmod(age, gift_interval()) < AWARD_FLIGHT else -1

func lamp_trail(index: int, head: int) -> float:
	if motion != "spin" or elapsed >= SPIN_TIME:
		return 0.0
	var behind := posmod(head - index, Rules.TRACK.size())
	if behind == 0 or behind > 7 or behind > lamp_step:
		return 0.0
	var passed := elapsed - lamp_beats[lamp_step - behind]
	return clampf(1.17 - passed / .63 - float(behind) / 10.0, 0.0, 1.0)

func cabinet_style(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var id := [fill, border, radius]
	if not styles.has(id):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = border
		style.set_border_width_all(2)
		style.set_corner_radius_all(radius)
		styles[id] = style
	return styles[id]

func box(rect: Rect2, fill: Color, border: Color, radius: int = 10) -> void:
	draw_style_box(cabinet_style(fill, border, radius), rect)

func ink(message: String, at: Vector2, points: int, shade: Color = CREAM, width: float = -1, centered: bool = false) -> void:
	draw_string(app.ui_theme.default_font, at, message,
		HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT, width, points + font_size_bonus, shade)

func _draw() -> void:
	if app == null or activity().is_empty():
		return
	box(Rect2(2, 2, 676, 548), BARK, Color("3f3028"), 22)
	box(Rect2(9, 9, 662, 533), GREEN, Color("b68b5c"), 17)
	box(Rect2(17, 52, 646, 41), BED, Color("52735b"))
	ink(Rules.NAMES[activity().kind], Vector2(25, 37), 23)
	if fruit:
		draw_fruit()
	else:
		draw_reels()
	if celebrate < celebration_time and activity().paid > 0:
		draw_coin_burst()

func draw_reels() -> void:
	var a := activity()
	box(Rect2(17, 106, 430, 289), BED, Color("9c8050"), 14)
	draw_reel_lines()
	ink("横、竖、斜共 8 条线路", Vector2(27, 127), 13, MINT)
	var lever_base := Vector2(561, 340)
	var pressed := lever_hit.is_pressed() or motion == "spin" and elapsed < .2
	var knob := Vector2(561, 171).lerp(Vector2(610, 292), 1.0 if pressed else 0.0)
	box(Rect2(473, 106, 178, 289), BED, Color("9c8050"), 14)
	draw_circle(lever_base, 41, Color("735843"), true, -1, true)
	draw_circle(lever_base, 29, Color("2e2825"), true, -1, true)
	draw_line(lever_base, knob, Color("a87948"), 17, true)
	draw_line(lever_base + Vector2(-3, 0), knob + Vector2(-3, 0), GOLD, 5, true)
	draw_circle(knob, 26, Color("864737"), true, -1, true)
	draw_circle(knob - Vector2(2, 4), 21, Color("d98262"), true, -1, true)
	draw_circle(knob - Vector2(9, 12), 6, Color("ffd59a"), true, -1, true)
	box(Rect2(83, 407, 169, 47), Color("745025"), GOLD, 12)
	ink("押注  %d 金币" % a.stake, Vector2(85, 439), 21, CREAM, 165, true)
	var result := "拉下摇杆开始"
	var hint := "1 线 ×2   ·   2 线 ×8   ·   3 线 ×16   ·   最高 ×512"
	var won := false
	if motion == "spin":
		result = "转轮转动中…"
	elif a.spun:
		won = a.paid > 0
		result = "+%d 金币" % a.paid if won else "本局未连线"
		if won:
			var lines := Rules.winning_lines(a.grid).size()
			hint = "%d 条连线   ×%d   ·   本局净赚 %d 金币" % [lines, Rules.REEL_MULTIPLIERS[lines], maxi(0, a.paid - a.round_stake)]
	box(Rect2(24, 461, 630, 75), Color("594322") if won else BED, GOLD if won else Color("52735b"))
	ink(result, Vector2(28, 498), 29 if won else 20, GOLD, 622, true)
	var short_of_coins: bool = motion.is_empty() and balance() < a.stake
	if short_of_coins:
		hint = "金币不足，下局需 %d 金币" % a.stake
		box(Rect2(171, 502, 338, 29), WARNING_FILL, WARNING_RIM, 6)
	ink(hint, Vector2(28, 523), 14, CREAM if short_of_coins or won else MINT, 622, true)

func draw_coin_burst() -> void:
	var t := celebrate / celebration_time
	for i in range(16):
		var direction := Vector2.from_angle(-PI + .18 + (PI - .36) * i / 15.0)
		var center := Vector2(339, 489) if not fruit else Vector2(235, 287)
		var point := center + direction * (28 + t * (115 + 14 * (i % 4))) + Vector2(0, 76 * t * t)
		var shade := Color(GOLD, (1.0 - t) * .95)
		draw_circle(point, 3 + i % 3, shade, true, -1, true)
		draw_arc(point, 3 + i % 3, -PI, 0, 8, Color(CREAM, shade.a), 1, true)

static func trim_portrait(portrait: Texture2D) -> Texture2D:
	var sheet := portrait
	var frame := Rect2i(Vector2i.ZERO, Vector2i(portrait.get_size()))
	if portrait is AtlasTexture:
		sheet = portrait.atlas
		frame = Rect2i(portrait.region)
	var image := sheet.get_image()
	if image == null or image.is_empty() or not frame.has_area():
		return portrait
	var visible := image.get_region(frame).get_used_rect()
	if not visible.has_area():
		return portrait
	# Use the visible part of the original texture without changing the source resource.
	var trimmed := AtlasTexture.new()
	trimmed.atlas = sheet
	trimmed.region = Rect2(visible.position + frame.position, visible.size)
	trimmed.filter_clip = true
	return trimmed

static func fitted_portrait(portrait: Texture2D, center: Vector2, extent: float) -> Rect2:
	var size := portrait.get_size()
	var fitted := size * (extent / maxf(size.x, size.y))
	return Rect2(center - fitted * .5, fitted)

func draw_fruit() -> void:
	var a := activity()
	var feature: String = a.get("special", "")
	var highlighted := highlight()
	var revealed := revealed_gifts()
	var shown_lamps: Array = a.gifts.slice(0, revealed)
	var sweep_all: bool = feature == "super" and motion.is_empty()
	var bets := a.staked as Array if motion == "spin" else Rules.next_bets(a)
	ink("左键加押 · 右键减少 · 支持长按", Vector2(25, 108), 12, MINT)
	ink("每个角色最多押 50 金币", Vector2(463, 108), 12, MINT)
	box(Rect2(18, 112, 645, 294), BED, Color("9c8050"), 14)
	for i in range(Rules.TRACK.size()):
		var tile: Array = Rules.TRACK[i]
		var spot := LAMP_ORIGIN + lamp_position(i) * LAMP_STEP
		var head := i == highlighted
		var selected: bool = head or (motion.is_empty() or elapsed >= SPIN_TIME) and i == a.stop or i in shown_lamps
		var bet: int = 0 if tile[0] == Rules.REPLAY else bets[tile[0]]
		var rim := Color("fffbb0") if head else Color("80edba") if selected else Color("b58746") if bet > 0 else Color("a99868")
		var frame: Array = LAMP_FRAMES[tile[1]] if tile[0] in [Rules.REPLAY, 0] else []
		var tile_rect := Rect2(spot, LAMP_SIZE)
		var surface := Color("ffd058") if head else Color("9de8ad") if selected else Color("f7e5bf") if bet > 0 else Color("d8cba7")
		if not frame.is_empty() and not selected:
			surface = surface.lerp(frame[0], .29)
		box(tile_rect, surface, rim, 7)
		var trail := lamp_trail(i, highlighted)
		if trail > 0.0:
			draw_rect(tile_rect.grow(-3), Color("168eb3", trail * .83))
			draw_rect(tile_rect.grow(-3), Color("77ffe7", trail * .95), false, 3.0, true)
		var portrait := replay_portrait if tile[0] == Rules.REPLAY else portraits[tile[0]]
		var extent := SMALL_ICON_SIZE if tile[1] == Rules.SMALL_MULTIPLIER else LARGE_ICON_SIZE
		draw_texture_rect(portrait, fitted_portrait(portrait, tile_rect.get_center(), extent), false)
		var light := Color("fffde6") if selected or sweep_all else Color("81624a").lerp(Color("7bffed"), trail)
		draw_circle(spot + Vector2(LAMP_SIZE.x - 11, 10), 6.0 if head else 3.5 + trail * 2.0, light, true, -1, true)
		if not frame.is_empty():
			draw_lamp_frame(tile_rect, frame, selected)
			if tile[0] == Rules.REPLAY:
				var p := spot + Vector2(12, 17)
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -6), p + Vector2(4, 0), p + Vector2(0, 6), p + Vector2(-4, 0)]), frame[2])
		if head:
			draw_rect(tile_rect.grow(-3), Color("fff0a4"), false, 3.0, true)
			draw_rect(tile_rect.grow(-6), Color("fffde8"), false, 1.0, true)
	if feature == "train":
		for i in range(1, shown_lamps.size()):
			var first := LAMP_ORIGIN + lamp_position(shown_lamps[i - 1]) * LAMP_STEP + LAMP_SIZE * .5
			var second := LAMP_ORIGIN + lamp_position(shown_lamps[i]) * LAMP_STEP + LAMP_SIZE * .5
			var direction := (second - first).normalized()
			var trim := maxf(0.0, absf(direction.dot(LAMP_SIZE)) * .5 - 2.0)
			draw_line(first + direction * trim, second - direction * trim, Color("ff9950"), 5.0, true)
			draw_line(first + direction * trim, second - direction * trim, GOLD, 2.0, true)
	draw_fruit_result(a, revealed)
	draw_award_motion(a, revealed)
	var due := Rules.bet_total(a.repeat_bets)
	var total := Rules.bet_total(bets)
	var summary := "已押  %d 金币" % total
	var short_of_coins := motion.is_empty() and due > balance()
	if motion.is_empty() and due > 0:
		summary = "押分 %d · 开局扣 %d 金币" % [total, due]
	if short_of_coins:
		summary = "差 %d 金币 · 右键减少押分" % (due - balance())
		box(Rect2(349, 502, 300, 29), WARNING_FILL, WARNING_RIM, 6)
	ink(summary, Vector2(361, 522), 14, CREAM if short_of_coins else GOLD)
	for i in range(Rules.FRUIT_ACTORS.size()):
		var spot := bet_position(i)
		var on: bool = bets[i] > 0
		box(Rect2(spot, Vector2(75, 71)), Color("695028") if held_index == i else Color("414c33") if on else BED,
			GOLD if on else Color("52735b"), 10)
		draw_texture_rect(portraits[i], fitted_portrait(portraits[i], spot + Vector2(24, 26), 34.0), false)
		ink(str(bets[i]), spot + Vector2(36, 34), 18, GOLD if on else MINT, 35, true)
		var label: String = Rules.FRUIT_LABELS[i]
		var label_size := 13 - font_size_bonus if label.length() >= 5 else 13
		ink(label, spot + Vector2(3, 60), label_size, CREAM, 69, true)

func draw_lamp_frame(rect: Rect2, palette: Array, lit: bool) -> void:
	var points := PackedVector2Array()
	var radius := 6.0
	var inner := rect.grow(-2.0)
	var corners := [inner.position + Vector2.ONE * radius, Vector2(inner.end.x - radius, inner.position.y + radius),
		inner.end - Vector2.ONE * radius, Vector2(inner.position.x + radius, inner.end.y - radius)]
	for corner in range(corners.size()):
		for i in range(5):
			var angle := -PI + corner * PI * .5 + i * PI / 8
			points.append(corners[corner] + Vector2.from_angle(angle) * radius)
	points.append(points[0])
	var phase := 0.0 if app.model.state.settings.reduced_motion else border_time * .6
	for i in range(points.size() - 1):
		var shift := fposmod(float(i) / (points.size() - 1) + phase, 1.0) * palette.size()
		var color: Color = palette[int(shift)].lerp(palette[(int(shift) + 1) % palette.size()], fposmod(shift, 1.0))
		draw_line(points[i], points[i + 1], color, 3.5 if lit else 2.7, true)

func draw_fruit_lights() -> void:
	if celebrate >= celebration_time or app.model.state.settings.reduced_motion:
		return
	var feature: String = activity().get("special", "")
	if special_tier == 0 and feature.is_empty():
		return
	var t := celebrate / celebration_time
	var decay := 1.0 - pow(t, 1.65)
	var pulse := .5 + .5 * cos(celebrate * TAU * 1.8)
	var energy := decay * (.25 + .75 * pulse * pulse)
	var palette: Array = FEATURE_COLORS[feature] if not feature.is_empty() else LAMP_FRAMES[special_tier]
	var large := special_tier == 100 or feature == "super"
	var color_step := floori(celebrate * 4.0)
	var tint: Color = palette[color_step % palette.size()].lerp(Color("ffe8b2"), .26)
	var whole := Rect2(5, 5, CANVAS.x - 10, CANVAS.y - 10)
	fruit_lights.draw_rect(whole, Color(tint, energy * (.43 if feature == "super" else .36 if large else .29)))
	fruit_lights.draw_rect(whole.grow(-4), Color(tint, .42 + .55 * energy), false, 6.0 + 3.0 * energy, true)
	fruit_lights.draw_rect(whole.grow(-12), Color(tint, energy * .62), false, 2.0, true)
	for i in range(Rules.TRACK.size()):
		var tile := Rect2(LAMP_ORIGIN + lamp_position(i) * LAMP_STEP, LAMP_SIZE)
		var wave := .5 + .5 * cos(i * TAU / 12.0 - celebrate * TAU * 2.0)
		fruit_lights.draw_rect(tile.grow(-3), Color(palette[(i + color_step) % palette.size()], decay * (.32 + .63 * wave)), false, 2.0 + 2.0 * wave, true)
	var center := Vector2(340, 273)
	var ray_count := 20 if feature == "super" else 14 if large else 8
	for i in range(ray_count):
		var angle := i * TAU / ray_count + celebrate * .43
		var beam := PackedVector2Array([center + Vector2.from_angle(angle) * 106.0,
			center + Vector2.from_angle(angle - .062) * 378.0, center + Vector2.from_angle(angle + .062) * 378.0])
		fruit_lights.draw_colored_polygon(beam, Color(palette[i % palette.size()], energy * .22))
	var count := 56 if feature == "super" else 38 if large else 24
	for i in range(count):
		var age := clampf((celebrate - .018 * (i % 9)) / celebration_time, 0.0, 1.0)
		var direction := Vector2.from_angle(i * 2.39996)
		var point := center + direction * (78 + (170 + i % 5 * 26) * ease(age, .66)) + Vector2(0, age * age * 70.0)
		var color := Color(palette[i % palette.size()].lerp(CREAM, .48), (1.0 - age) * .92)
		var radius := 2.0 + i % 4
		fruit_lights.draw_line(point - Vector2(radius * 1.5, 0), point + Vector2(radius * 1.5, 0), color, 2.0, true)
		fruit_lights.draw_line(point - Vector2(0, radius * 1.8), point + Vector2(0, radius * 1.8), color, 2.0, true)

func draw_fruit_result(a: Dictionary, revealed: int) -> void:
	var feature: String = a.get("special", "") if motion.is_empty() or elapsed >= SPIN_TIME else ""
	var tier := highest_special(a) if a.spun and motion.is_empty() else 0
	var rim: Color = FEATURE_COLORS[feature][0] if not feature.is_empty() else LAMP_FRAMES[tier][0] if tier > 0 else Color("52735b")
	var featured := not feature.is_empty() or tier > 0
	box(Rect2(109, 159, 461, 199), BED.lerp(rim, .15) if featured else GREEN, rim, 14)
	var title := "押选底部角色"
	var primary := "每项 1–50 金币"
	var detail := "同一局可以押多个角色"
	var shown_payout := 0
	if motion == "spin" and elapsed < SPIN_TIME:
		title = "正在跑灯"
		primary = "•  •  •"
		detail = "等待停灯"
	elif a.spun:
		title = "抽奖格 · 送灯" if not a.gifts.is_empty() else "本局开奖结果"
		shown_payout = displayed_payout if motion == "spin" else int(a.paid)
		primary = "+%d 金币" % shown_payout if shown_payout > 0 else "停灯" if motion == "spin" else "未中奖"
		detail = "金币已到账" if a.paid > 0 else "停在已押角色时得分"
		if motion == "spin":
			var flight := flight_index()
			if a.gifts.is_empty():
				detail = "正在派彩金币" if a.paid > 0 else "本格未得分"
			elif flight >= 0:
				detail = "飞向第 %d / %d 格" % [flight + 1, a.gifts.size()]
			elif revealed == 0:
				detail = "抽奖格已锁定"
			else:
				var prior := 0
				for i in range(revealed - 1):
					prior += Rules.prize_for_lamp(a, a.gifts[i])
				var prize := mini(maxi(0, int(a.paid) - prior), Rules.prize_for_lamp(a, a.gifts[revealed - 1]))
				detail = "第 %d / %d 格" % [revealed, a.gifts.size()]
				detail += "   ·   本格 +%d 金币" % prize if prize > 0 else "   ·   本格未得分"
	if not feature.is_empty():
		title = Rules.SPECIAL_NAMES[feature]
		if feature == "super":
			draw_super_prize_lamps(a, revealed)
		if motion == "spin":
			if shown_payout == 0:
				primary = "点亮 %d / %d" % [revealed, a.gifts.size()]
	elif tier > 0:
		title = "头奖  ×100" if tier == 100 else "大奖  ×%d" % tier
		if a.staked[0] == 0:
			detail = "大奖格未押分"
	ink(title, Vector2(119, 207), 26 if featured else 17, rim.lerp(CREAM, .44) if featured else MINT, 441, true)
	ink(primary, Vector2(119, 270), 41 if featured else 29, GOLD, 441, true)
	ink(detail, Vector2(119, 318), 14, CREAM, 441, true)

func lamp_center(lamp: int) -> Vector2:
	return LAMP_ORIGIN + lamp_position(lamp) * LAMP_STEP + LAMP_SIZE * .5

func draw_award_motion(a: Dictionary, revealed: int) -> void:
	if motion.is_empty() or app.model.state.settings.reduced_motion:
		return
	var age := elapsed - SPIN_TIME - STOP_BEAT
	if age < 0.0 or a.gifts.is_empty():
		return
	var t := fposmod(age, gift_interval())
	var flight := flight_index()
	if flight >= 0:
		var train: bool = a.get("special", "") == "train"
		var first := lamp_center(a.gifts[flight - 1] if train and flight > 0 else a.stop)
		var target := lamp_center(a.gifts[flight])
		var middle := (first + target) * .5
		if not train:
			middle = middle.lerp(Vector2(340, 263), .62)
		var progress := clampf(t / AWARD_FLIGHT, 0.0, 1.0)
		var previous := first
		var tint := Color("ffa952") if train else Color("71ffe3")
		for i in range(1, 13):
			var p := progress * i / 12.0
			var point := first.lerp(middle, p).lerp(middle.lerp(target, p), p)
			draw_line(previous, point, Color(tint, lerpf(.15, .95, i / 12.0)), 5.0, true)
			previous = point
		draw_circle(previous, 11.0, Color(tint, .32), true, -1, true)
		draw_circle(previous, 5.3, Color("fffce8"), true, -1, true)
	elif revealed > 0:
		var hit_age := t - AWARD_FLIGHT
		var flash := clampf(1.0 - hit_age / .26, 0.0, 1.0)
		var center := lamp_center(a.gifts[revealed - 1])
		draw_arc(center, 14.0 + (1.0 - flash) * 20.0, 0.0, TAU, 28, Color("fff6b1", flash), 4.0, true)
		for i in range(7):
			var ray := Vector2.from_angle(i * TAU / 7.0)
			var point := center + ray * (16.0 + (1.0 - flash) * 22.0)
			draw_line(point, point + ray * 5.0, Color("fff4a1", flash), 2.0, true)

func draw_super_prize_lamps(a: Dictionary, revealed: int) -> void:
	for i in range(a.gifts.size()):
		var lamp: int = a.gifts[i]
		var symbol: int = Rules.TRACK[lamp][0]
		var center := Vector2(142 if i < 4 else 537, 185 + (i % 4) * 46)
		var on := i < revealed
		var colors: Array = FEATURE_COLORS["super"]
		var color: Color = colors[i % colors.size()]
		draw_circle(center, 19.0, Color(color, .45) if on else BED, true, -1, true)
		draw_arc(center, 18.0, 0.0, TAU, 24, color if on else Color("526d5f"), 2.0, true)
		var image_modulate := Color.WHITE if on else Color(.63, .68, .65, .62)
		draw_texture_rect(portraits[symbol], fitted_portrait(portraits[symbol], center, 28.0), false, image_modulate)
