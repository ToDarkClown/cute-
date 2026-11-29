extends Control
## Cabinet presentation. Outcomes are already committed when a reel or lamp starts moving.
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Sounds = preload("res://scripts/garden_guard/s5_slot_sounds.gd")
const ReelWinEffect = preload("res://scripts/garden_guard/s5_slot_win_effect.gd")
const SymbolDim = preload("res://scripts/garden_guard/shaders/slot_symbol_dim.gdshader")
const CoinCount = preload("res://scripts/garden_guard/s5_coin_count.gd")
const FruitWinEffect = preload("res://scripts/garden_guard/s5_fruit_win_effect.gd")
const RoundedPanelClip = preload("res://scripts/garden_guard/shaders/rounded_panel_clip.gdshader")
const CANVAS = Vector2i(680, 552)
const CABINET_INSET = 2.0
const CABINET_RADIUS = 22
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
const SPIN_TIME = 4.20
# The V3 spin has two pickup tones, a short run-up, then a slower closing phrase.
const SPIN_PICKUP_BEATS = [.30, .55, .69, .82, .93, 1.03]
const CRUISE_START = 1.33
const CRUISE_END = 2.55
const SPIN_CLOSING_BEATS = [2.99, 3.15, 3.35, 3.60, 3.85, SPIN_TIME]
# Measured note starts in the V3 draw and spawn WAVs, in source seconds.
const DRAW_FLASH_ONSETS = [0.0, .388, .643, .898]
const AWARD_SPAWN_NOTE_INTERVAL = .068
const AWARD_SPAWN_NOTE_COUNT = 19
const STOP_BEAT = .20
const EXTRA_AWARD_TRAVEL = .55
const TRAIN_AWARD_TRAVEL = .34
const MIN_LAMP_STEPS = 120
const AWARD_CHASE_RATE = 1.25
const REEL_STOPS = [1.08, 1.36, 1.64]
const REEL_COLORS = [Color("f3cdac"), Color("d6e6ab"), Color("e8cfeb")]
const REPEAT_DELAY = .35
const REPEAT_INTERVAL = .075
var app: Node
var owner_view: Control
var fruit: bool
var font_size_bonus: int
var counter: Label
var start_button: Button

var details_button: Button
var fruit_win: FruitWinEffect
var fruit_awards := PackedInt32Array()
var fruit_display_awards := PackedInt32Array()
var fruit_grade := 0
var fruit_preview: Dictionary
var last_fruit_round: Dictionary
var fruit_phase: AudioStreamPlayer
var fruit_fanfare: AudioStreamPlayer
var draw_flash_style: StyleBoxFlat
var portraits: Array[Texture2D] = []
var replay_portrait: Texture2D
var strips_tiles: Array = []
var reel_lines: Array = []
var reel_win: Control
var effects_key: Button
var shake_key: Button
var light_effects := false
var local_shake := true
var preview_grid: Array = []
var preview_lines: Array = []
var preview_paid := 0
var preview_enabled := false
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
var award_times: Array[Vector3] = []
var fruit_events: Array = []
var next_fruit_event := 0
var displayed_payout := 0
var last_coin_sound := -1.0
var refund_left := 0
var refund_tween: Tween
var held_index := -1
var held_button := MOUSE_BUTTON_NONE
var repeat_timer := 0.0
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
	preview_enabled = practice() and OS.is_debug_build() and "--slot-effects-debug" in OS.get_cmdline_user_args()
	if fruit:
		fruit_win.setup(self)
		fruit_grade = FruitWinEffect.grade(activity())
		visibility_changed.connect(finish_hidden_fruit)
		get_window().visibility_changed.connect(finish_hidden_fruit)
	else:
		reel_win = ReelWinEffect.new()
		add_child(reel_win)
		reel_win.setup(self)
	refresh()

func key(title: String, rect: Rect2, action: Callable) -> Button:
	var button: Button = app.button(self, title, rect, action)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14 + font_size_bonus)
	return button

func setup_fruit() -> void:
	draw_flash_style = StyleBoxFlat.new()
	draw_flash_style.set_corner_radius_all(7)
	fruit_phase = AudioStreamPlayer.new()
	add_child(fruit_phase)
	fruit_fanfare = AudioStreamPlayer.new()
	add_child(fruit_fanfare)
	fruit_win = FruitWinEffect.new()
	fruit_win.mouse_filter = MOUSE_FILTER_IGNORE
	fruit_win.z_index = 2
	add_child(fruit_win)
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
			var dim := ShaderMaterial.new()
			dim.shader = SymbolDim
			icon.material = dim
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
	var wager := Control.new()
	wager.name = "ReelWager"
	wager.position = Vector2(24, 407)
	wager.size = Vector2(287, 47)
	wager.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	wager.tooltip_text = "左键加押 · 右键减押 · 支持长按"
	wager.gui_input.connect(bet_input.bind(0))
	wager.mouse_exited.connect(stop_repeat)
	add_child(wager)
	effects_key = key(tr("完整特效"), Rect2(321, 412, 74, 38), toggle_effects)
	shake_key = key(tr("震动开"), Rect2(399, 412, 64, 38), toggle_shake)
	for option in [effects_key, shake_key]:
		option.add_theme_font_size_override("font_size", 12 + font_size_bonus)
	effects_key.tooltip_text = tr("切换完整或轻量中奖特效")
	shake_key.tooltip_text = tr("切换机身局部震动")

func toggle_effects() -> void:
	light_effects = not light_effects
	reel_win.reduced_fx = light_effects
	effects_key.text = tr("轻量特效") if light_effects else tr("完整特效")

func toggle_shake() -> void:
	local_shake = not local_shake
	reel_win.shake_enabled = local_shake
	shake_key.text = tr("震动开") if local_shake else tr("震动关")

func skip_reel_win() -> void:
	reel_win.clear()
	displayed_payout = preview_paid if not preview_grid.is_empty() else int(activity().paid)
	last_signature.clear()
	refresh()

func activity() -> Dictionary:
	return app.model.state.camp.activity

func practice() -> bool:
	return activity().get("practice", false)

func currency() -> String:
	return "筹码" if practice() else "金币"

func balance() -> int:
	if practice():
		return int(app.model.camp_goals.session_chips.get("chips", 0))
	@warning_ignore("integer_division")
	return int(app.model.state.profile.coins) / Rules.CHIP_UNIT

func available_amount() -> int:
	return balance() * Rules.CHIP_UNIT if practice() else int(app.model.state.profile.coins)

func ready_to_act() -> bool:
	var a := activity()
	return not a.is_empty() and not a.paused and motion.is_empty() and (not fruit or not fruit_win.active) and not app.modal_open and not app.save_failure and not app.store.blocked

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
	if change_wager(index, 1 if event.button_index == MOUSE_BUTTON_LEFT else -1):
		held_index = index
		held_button = event.button_index
		repeat_timer = REPEAT_DELAY
		queue_redraw()

func change_wager(index: int, amount: int) -> bool:
	return adjust_bet(index, amount) if fruit else adjust_stake(amount)

func adjust_stake(amount: int) -> bool:
	if not ready_to_act():
		return false
	var a := activity()
	var next := Rules.next_stake(int(a.stake), amount, false)
	if next == a.stake:
		return false
	a.stake = next
	if app.commit("", ""):
		cue("coin", .92 if amount < 0 else 1.0)
	refresh()
	return true

func adjust_bet(index: int, amount: int) -> bool:
	var previous_balance := balance()
	if not ready_to_act() or not Rules.adjust_bet(activity(), {"chips": balance()}, index, amount):
		return false
	if app.commit("", ""):
		if amount > 0:
			cue("coin")
		elif balance() > previous_balance:
			start_refund_count(balance() - previous_balance)
		else:
			cue("tick", .86)
	refresh()
	return true

func start_refund_count(amount: int) -> void:
	if refund_tween != null:
		refund_tween.kill()
	var total := refund_left + amount
	refund_tween = CoinCount.animate(self, total, app.model.state.settings.reduced_motion, func(shown: int, _previous: int) -> void:
		refund_left = total - shown
		refresh()
	, func(pitch: float) -> void: cue("coin_count", pitch))

func show_details() -> void:
	if app.modal_open or not motion.is_empty() or fruit_win.active:
		return
	stop_repeat()
	app.s4_menu.fruit_prizes(activity())

func cue(name: String, pitch: float = 1.0) -> void:
	if DisplayServer.get_name() != "headless":
		app.audio.cabinet_sound(sounds.clip(name), pitch)

func start() -> void:
	if ready_to_act() and practice() and balance() == 0:
		app.model.camp_goals.reset_slot_session()
		displayed_payout = 0
		last_signature = []
		refresh()
		return
	if fruit and can_skip_fruit() and not app.modal_open:
		skip_fruit_win()
		return
	if not fruit and reel_win.active and not app.modal_open:
		skip_reel_win()
		return
	if not ready_to_act() or refund_left > 0:
		return
	fruit_preview.clear()
	var a := activity()
	stop_repeat()
	prior_grid = a.grid.duplicate()
	prior_lamp = int(a.stop)
	var due := Rules.bet_total(a.repeat_bets) if fruit else 0
	var accepted: bool = app.model.camp_goals.play_cabinet_round(a.id, a.round_revision)
	if accepted and app.commit("", ""):
		if due > 0:
			app.resource_badge(currency(), -due * Rules.CHIP_UNIT, false, Rect2(20, 85, 190, 86))
		if not fruit:
			reel_win.clear()
			preview_grid.clear()
			preview_lines.clear()
		if refund_tween != null:
			refund_tween.kill()
		refund_left = 0
		elapsed = 0.0
		lamp_step = 0
		stops_played = 0
		gifts_shown = 0
		displayed_payout = 0
		last_coin_sound = -1.0
		motion = "spin"
		if fruit:
			begin_fruit_round(a)
		else:
			duration = REEL_SPIN_TIME
		if app.model.state.settings.reduced_motion:
			finish_motion()
		elif not fruit:
			cue("start")
		refresh()

func fruit_round() -> Dictionary:
	return activity() if fruit_preview.is_empty() else fruit_preview

func begin_fruit_round(a: Dictionary) -> void:
	fruit_phase.stop()
	fruit_fanfare.stop()
	fruit_win.clear()
	fruit_grade = FruitWinEffect.grade(a)
	fruit_awards = FruitWinEffect.awards(a)
	fruit_display_awards = FruitWinEffect.awards(a, true)
	if preview_enabled:
		last_fruit_round = a.duplicate(true)
	var count: int = Rules.TRACK.size()
	var offset := int(a.stop) - maxi(0, prior_lamp) - MIN_LAMP_STEPS
	lamp_beats = fruit_lamp_beats(MIN_LAMP_STEPS + posmod(offset, count))
	prepare_fruit_round(a)
	if not app.model.state.settings.reduced_motion and fruit_audio_enabled():
		play_fruit_events()

func finish_motion() -> void:
	var a := fruit_round() if fruit else activity()
	motion = ""
	var reduced_motion: bool = app.model.state.settings.reduced_motion
	if fruit:
		fruit_phase.stop()
		var paid := int(a.paid)
		if reduced_motion:
			skip_fruit_win()
		else:
			fruit_win.begin(a)
			displayed_payout = 0
			if not fruit_win.active and not fruit_preview.is_empty():
				fruit_preview.clear()
				fruit_grade = FruitWinEffect.grade(activity())
		if fruit_audio_enabled():
			fruit_fanfare.stream = Sounds.FRUIT_WIN if paid > 0 else sounds.clip("miss")
			fruit_fanfare.volume_db = linear_to_db(float(app.audio.volume))
			fruit_fanfare.play()
	else:
		var lines := Rules.winning_lines(a.grid)
		displayed_payout = int(a.paid)
		if not reduced_motion:
			if lines.is_empty():
				cue("miss")
			else:
				reel_win.play(lines, int(a.paid), int(a.round_stake), light_effects, local_shake)
	last_signature.clear()

func can_skip_fruit() -> bool:
	return fruit_win.active or (motion == "spin" and elapsed >= SPIN_TIME)

func skip_fruit_win() -> void:
	motion = ""
	fruit_win.clear()
	fruit_phase.stop()
	fruit_fanfare.stop()
	displayed_payout = int(fruit_round().paid)
	fruit_preview.clear()
	fruit_grade = FruitWinEffect.grade(activity())
	last_signature.clear()
	refresh()

func finish_hidden_fruit() -> void:
	if is_inside_tree() and (not is_visible_in_tree() or not get_window().visible) and activity().get("kind") == Rules.FRUIT:
		skip_fruit_win()

func preview_fruit_win(sample: int) -> void:
	if not preview_enabled or not motion.is_empty() or fruit_win.active or sample < 0 or sample > 6:
		return
	if sample == 6:
		if last_fruit_round.is_empty():
			return
		fruit_preview = last_fruit_round.duplicate(true)
	else:
		fruit_preview = Rules.new_game(Rules.FRUIT, 1)
		fruit_preview.stop = [5, 8, 7, 4, 3, 9][sample]
		fruit_preview.staked.fill(1)
		fruit_preview.spun = true
		if sample == 0:
			fruit_preview.staked[7] = 0
		if sample == 5:
			fruit_preview.special = "train"
			fruit_preview.gifts = [10, 11]
			fruit_preview.staked[7] = 5
		for lamp in fruit_preview.gifts if sample == 5 else [fruit_preview.stop]:
			fruit_preview.paid += Rules.prize_for_lamp(fruit_preview, lamp)
	prior_lamp = int(activity().stop)
	elapsed = 0.0
	lamp_step = 0
	displayed_payout = 0
	last_coin_sound = -1.0
	motion = "spin"
	begin_fruit_round(fruit_preview)
	refresh()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if not fruit and preview_enabled and motion.is_empty() and not app.modal_open and event.keycode >= KEY_F1 and event.keycode <= KEY_F9:
		preview_reel_win(event.keycode - KEY_F1, event.shift_pressed)
	elif fruit and preview_enabled and event.keycode in [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7] and not app.modal_open:
		preview_fruit_win(event.keycode - KEY_F1)
	elif fruit and event.keycode == KEY_SPACE and can_skip_fruit() and not app.modal_open:
		skip_fruit_win()
	elif not fruit and event.keycode == KEY_SPACE and reel_win.active and not app.modal_open:
		skip_reel_win()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		start()
	else:
		return
	get_viewport().set_input_as_handled()

func preview_reel_win(count: int, alternate := false) -> void:
	if not preview_enabled or not motion.is_empty() or count < 0 or count > 8:
		return
	var samples := ["001001112", "000001112", "000001101", "001000100", "000001010",
		"000000001", "000000010", "000000000", "000000000"]
	var sample: String = "000000112" if count == 2 and alternate else samples[count]
	preview_grid = []
	for symbol in sample:
		preview_grid.append(int(symbol))
	preview_lines = Rules.winning_lines(preview_grid)
	if count == 7:
		# Seven lines cannot occur on this board. Preview the exact layer count only.
		preview_lines.pop_back()
	preview_paid = Rules.REEL_MULTIPLIERS[count]
	reel_win.clear()
	if not preview_lines.is_empty() and not app.model.state.settings.reduced_motion:
		reel_win.play(preview_lines, preview_paid, 1, light_effects, local_shake)
	elif count == 0:
		cue("miss")
	last_signature.clear()
	refresh()

func _process(dt: float) -> void:
	var a := activity()
	if a.is_empty():
		return
	if held_index >= 0:
		if not ready_to_act():
			stop_repeat()
		else:
			repeat_timer -= dt
			if repeat_timer <= 0.0:
				repeat_timer = REPEAT_INTERVAL
				if not change_wager(held_index, 1 if held_button == MOUSE_BUTTON_LEFT else -1):
					stop_repeat()
	if fruit and a.paused and not motion.is_empty():
		skip_fruit_win()
		return
	if not motion.is_empty() and not a.paused:
		elapsed += dt
		if not app.model.state.settings.reduced_motion:
			if fruit:
				while lamp_step < lamp_beats.size() and elapsed >= lamp_beats[lamp_step]:
					lamp_step += 1
				gifts_shown = revealed_gifts()
				if fruit_audio_enabled():
					play_fruit_events()
			else:
				while stops_played < REEL_STOPS.size() and elapsed >= REEL_STOPS[stops_played]:
					cue("reel_stop", 1.0 + stops_played * .12)
					stops_played += 1
		if elapsed >= duration or app.model.state.settings.reduced_motion:
			finish_motion()
	elif not fruit and reel_win.active:
		if app.model.state.settings.reduced_motion or a.paused:
			skip_reel_win()
		else:
			reel_win.advance(dt)
			displayed_payout = reel_win.shown_amount() if reel_win.active else (
				preview_paid if not preview_grid.is_empty() else int(a.paid))
	elif fruit and fruit_win.active:
		if app.model.state.settings.reduced_motion or a.paused:
			skip_fruit_win()
			return
		fruit_win.advance(dt)
		count_coins(fruit_win.arrived, fruit_win.time)
		if not fruit_win.active and not fruit_preview.is_empty():
			fruit_preview.clear()
			fruit_grade = FruitWinEffect.grade(a)
			last_signature.clear()
	refresh()

static func fruit_lamp_beats(steps: int) -> PackedFloat32Array:
	const RUN_UP_STEPS = 6
	const BRAKE_STEPS = 8
	var times := PackedFloat32Array(SPIN_PICKUP_BEATS)
	var cruise_steps := steps - times.size() - RUN_UP_STEPS - BRAKE_STEPS - SPIN_CLOSING_BEATS.size()
	for i in range(1, RUN_UP_STEPS + 1):
		var progress := ease(float(i) / RUN_UP_STEPS, .62)
		times.append(lerpf(SPIN_PICKUP_BEATS[-1], CRUISE_START, progress))
	for i in range(1, cruise_steps + 1):
		times.append(lerpf(CRUISE_START, CRUISE_END, float(i) / cruise_steps))
	for i in range(1, BRAKE_STEPS + 1):
		var progress := float(i) / BRAKE_STEPS
		times.append(lerpf(CRUISE_END, 2.84, lerpf(progress, progress * progress, .65)))
	times.append_array(PackedFloat32Array(SPIN_CLOSING_BEATS))
	return times

func fruit_audio_enabled() -> bool:
	return DisplayServer.get_name() != "headless" and app.audio.volume > 0.0

func prepare_fruit_round(a: Dictionary) -> void:
	award_times.clear()
	fruit_events = [[0.0, Sounds.FRUIT_SPIN, 1.0]]
	next_fruit_event = 0
	var flash := draw_flash_time()
	var stop_cue := Sounds.FRUIT_DRAW if flash > 0.0 else sounds.clip("lamp_stop")
	fruit_events.append([SPIN_TIME, stop_cue, 1.0])
	duration = SPIN_TIME + maxf(STOP_BEAT, flash)
	if a.gifts.is_empty():
		return
	for index in range(a.gifts.size()):
		var clips: Array = Sounds.FRUIT_AWARDS[mini(index, 1)]
		var travel := duration
		var landing := travel + (TRAIN_AWARD_TRAVEL if a.special == "train" else EXTRA_AWARD_TRAVEL) / AWARD_CHASE_RATE
		if index < Sounds.FRUIT_AWARDS.size():
			fruit_events.append([duration, clips[0], AWARD_CHASE_RATE])
			travel += clips[0].get_length() / AWARD_CHASE_RATE
			fruit_events.append([travel, clips[1], AWARD_CHASE_RATE])
			landing = travel + clips[1].get_length() / AWARD_CHASE_RATE
		award_times.append(Vector3(duration, travel, landing))
		fruit_events.append([landing, clips[2], 1.0])
		duration = landing + clips[2].get_length()

func play_fruit_events() -> void:
	var event: Array = []
	while next_fruit_event < fruit_events.size() and elapsed >= fruit_events[next_fruit_event][0]:
		event = fruit_events[next_fruit_event]
		next_fruit_event += 1
	if event.is_empty():
		return
	var stream: AudioStreamWAV = event[1]
	var rate: float = event[2]
	var offset: float = (elapsed - event[0]) * rate
	if offset < stream.get_length():
		fruit_phase.stream = stream
		fruit_phase.pitch_scale = rate
		fruit_phase.volume_db = linear_to_db(float(app.audio.volume))
		fruit_phase.play(offset)

func count_coins(amount: int, clock: float) -> void:
	# The model has already credited the result. This counter controls presentation only.
	if CoinCount.should_tick(displayed_payout, amount, int(fruit_round().paid), clock - last_coin_sound):
		cue("coin_count", CoinCount.tick_pitch(amount, int(fruit_round().paid)))
		last_coin_sound = clock
	displayed_payout = amount

func refresh() -> void:
	var a := activity()
	var allowed := ready_to_act()
	var signature := [available_amount(), a.stake, a.stop, a.paid, a.spun, a.bets.hash(), a.repeat_bets.hash(), allowed, motion, refund_left,
		[fruit_win.active, displayed_payout, fruit_preview.hash()] if fruit else [],
		reel_win.active if not fruit else false, app.model.state.settings.reduced_motion]
	if signature == last_signature and motion.is_empty() and (not fruit_win.active if fruit else not reel_win.active):
		return
	last_signature = signature
	var shown_payout := int(a.paid)
	if motion == "spin" or (fruit and fruit_win.active):
		shown_payout = displayed_payout if fruit else 0
	if fruit and not fruit_preview.is_empty():
		shown_payout = int(a.paid)
	var shown_balance := (balance() - int(a.paid) + shown_payout - refund_left) * Rules.CHIP_UNIT if practice() else available_amount()
	counter.text = "%s  %s" % ["试玩筹码" if practice() else "永久金币", app.model.Economy.format(shown_balance)]
	var counting := motion == "spin" and last_coin_sound >= 0.0 and elapsed - last_coin_sound < .14
	var wallet_pop: float = fruit_win.wallet_pulse() if fruit else reel_win.wallet_pulse()
	counter.pivot_offset = counter.size * .5
	counter.scale = Vector2.ONE * (1.0 + .09 * wallet_pop)
	counter.add_theme_color_override("font_color", GOLD if counting or wallet_pop > .03 else CREAM)
	if fruit:
		var due := Rules.bet_total(a.repeat_bets)
		var total := Rules.bet_total(a.bets) + due
		var skippable := can_skip_fruit()
		start_button.text = "跳过庆祝" if skippable else "开始"
		start_button.tooltip_text = "同步余额 · Enter / 空格" if skippable else "开始跑灯 · Enter"
		start_button.disabled = app.modal_open or (not skippable and (not allowed or refund_left > 0 or total == 0 or due > balance()))
		details_button.disabled = not allowed
	else:
		reel_lines = preview_lines if not preview_grid.is_empty() else (
			Rules.winning_lines(a.grid) if motion.is_empty() and a.spun else [])
		start_button.text = tr("跳过庆祝  ↵") if reel_win.active else tr("拉摇杆  ↵")
		lever_hit.tooltip_text = tr("跳过庆祝 · Enter / 空格") if reel_win.active else tr("拉摇杆或按 Enter")
		start_button.disabled = not allowed or (not reel_win.active and balance() < a.stake)
		lever_hit.disabled = start_button.disabled
		update_reels(a.grid if preview_grid.is_empty() else preview_grid)
	if allowed and practice() and balance() == 0:
		start_button.text = "重开试玩"
		start_button.disabled = false
	queue_redraw()

func update_reels(grid: Array) -> void:
	var shake: Vector2 = reel_win.shake_offset()
	for col in range(3):
		var strip: Control = strips_tiles[col][0].get_parent()
		strip.position = REEL_ORIGIN + Vector2(col * REEL_STEP.x, 0) + shake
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
			var cell := row * 3 + col
			var highlight := 0.0
			var dim := 0.0
			var bounce := 1.0
			if row >= 0 and motion.is_empty():
				if reel_win.active:
					highlight = reel_win.rim_for(cell)
					dim = reel_win.dim_for(cell)
					bounce = reel_win.symbol_scale(cell)
				elif app.model.state.settings.reduced_motion and reel_lines.any(func(line): return cell in line):
					highlight = .55
			if icon.texture != portraits[symbol]:
				icon.texture = portraits[symbol]
				tile.add_theme_stylebox_override("panel", cabinet_style(REEL_COLORS[symbol], Color("a7895c"), 10))
			icon.scale = Vector2.ONE * bounce
			icon.material.set_shader_parameter("dim", dim)
			rim.visible = highlight > 0.0
			rim.modulate.a = highlight
			tile.self_modulate = Color.WHITE.lerp(Color("8b886c"), dim)

func lamp_position(index: int) -> Vector2:
	if index < 7:
		return Vector2(index, 0)
	if index < 12:
		return Vector2(6, index - 6)
	if index < 19:
		return Vector2(18 - index, 6)
	return Vector2(0, 24 - index)

func highlight() -> int:
	var a := fruit_round()
	if motion != "spin":
		return int(a.stop)
	if elapsed >= SPIN_TIME:
		var gifts := revealed_gifts()
		return int(a.gifts[gifts - 1]) if gifts > 0 else int(a.stop)
	var count := Rules.TRACK.size()
	return posmod(maxi(0, prior_lamp) + lamp_step, count)

func revealed_gifts() -> int:
	if motion.is_empty():
		return fruit_round().gifts.size()
	var count := 0
	for timing in award_times:
		if elapsed < timing.z:
			break
		count += 1
	return count

func revealed_gift_lamps() -> Array:
	return fruit_round().gifts.slice(0, revealed_gifts())

func draw_flash_time() -> float:
	return Sounds.FRUIT_DRAW.get_length() if int(fruit_round().stop) in Rules.DRAW_CELLS else 0.0

func draw_flash_strength() -> float:
	var age := elapsed - SPIN_TIME
	if motion.is_empty() or age < 0.0 or draw_flash_time() <= 0.0:
		return -1.0
	if age < draw_flash_time():
		if age < DRAW_FLASH_ONSETS[1]:
			return 1.0 - smoothstep(.27, .344, age)
		return flash_on_beats(age, DRAW_FLASH_ONSETS, .145, .211)
	var flight := flight_index()
	if flight >= 0:
		var timing := award_times[flight]
		if elapsed < timing.y:
			var clip_time := (elapsed - timing.x) * AWARD_CHASE_RATE
			if clip_time >= AWARD_SPAWN_NOTE_COUNT * AWARD_SPAWN_NOTE_INTERVAL:
				return 0.0
			var note_age := fposmod(clip_time, AWARD_SPAWN_NOTE_INTERVAL)
			# Keep the rapid pulses softer than the four draw flashes.
			return .42 * (1.0 - smoothstep(.018, .053, note_age))
	return -1.0

static func flash_on_beats(age: float, onsets: Array, hold: float, fade_end: float) -> float:
	var strength := 0.0
	for onset in onsets:
		if age >= onset:
			strength = 1.0 - smoothstep(hold, fade_end, age - onset)
	return strength

func flight_index() -> int:
	if motion.is_empty():
		return -1
	var index := revealed_gifts()
	return index if index < award_times.size() and elapsed >= award_times[index].x else -1

func award_route(a: Dictionary, flight: int) -> Vector2i:
	var train: bool = a.get("special", "") == "train" and a.gifts.size() > 2
	var first: int = a.gifts[flight - 1] if train and flight > 0 else a.stop
	var count := Rules.TRACK.size()
	var steps := posmod(int(a.gifts[flight]) - first, count)
	if not train and a.gifts.size() <= 3 and steps < count / 2.0:
		steps += count
	return Vector2i(first, steps)

func award_step(route: Vector2i, timing: Vector3, time: float) -> int:
	var progress := clampf(inverse_lerp(timing.y, timing.z, time), 0.0, 1.0)
	var travel: float = Tween.interpolate_value(0.0, float(route.y), progress, 1.0, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	return floori(travel)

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
	box(Rect2(Vector2.ZERO, Vector2(CANVAS)).grow(-CABINET_INSET), BARK, Color("3f3028"), CABINET_RADIUS)
	box(Rect2(9, 9, 662, 533), GREEN, Color("b68b5c"), 17)
	box(Rect2(17, 52, 646, 41), BED, Color("52735b"))
	ink(Rules.NAMES[activity().kind], Vector2(25, 37), 23)
	if fruit:
		draw_fruit()
	else:
		draw_reels()

func draw_reels() -> void:
	var a := activity()
	draw_set_transform(reel_win.shake_offset())
	box(Rect2(17, 106, 430, 289), BED, Color("9c8050"), 14)
	var preview := not preview_grid.is_empty()
	var heading := ("特效预览 · %d 线" % reel_lines.size()) if preview else tr("横、竖、斜共 8 条线路")
	ink(heading, Vector2(27, 127), 13, MINT)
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
	draw_set_transform(Vector2.ZERO)
	box(Rect2(24, 407, 287, 47), Color("745025"), GOLD, 12)
	ink("投入  %d %s" % [a.stake * Rules.CHIP_UNIT, currency()], Vector2(25, 427), 17, CREAM, 285, true)
	ink("左键加押 · 右键减押", Vector2(25, 445), 12, MINT, 285, true)
	var result := ""
	var hint := "1 线 ×2   ·   2 线 ×8   ·   3 线 ×16   ·   最高 ×512"
	var won := false
	if motion == "spin":
		result = "转轮转动中…"
	elif a.spun or preview:
		var paid := preview_paid * Rules.CHIP_UNIT if preview else int(a.get("gold_paid", a.paid * Rules.CHIP_UNIT))
		var round_stake := (1 if preview else int(a.round_stake)) * Rules.CHIP_UNIT
		var net := paid - round_stake
		won = not reel_lines.is_empty()
		result = "返还 %d %s" % [paid, currency()]
		hint = "%d 线 · 投入 %d · 净变化 %+d" % [reel_lines.size(), round_stake, net]
		if preview:
			hint = tr("调试样本   ·   %s") % hint
	var short_of_coins: bool = motion.is_empty() and not preview and balance() < a.stake
	if short_of_coins:
		hint = "%s不足" % currency() if not a.spun else hint
	box(Rect2(223, 58, 428, 29), WARNING_FILL if short_of_coins else Color("594322") if won else BED,
		WARNING_RIM if short_of_coins else GOLD if won else Color("52735b"), 6)
	ink(hint, Vector2(231, 78), 14, CREAM if short_of_coins or won else MINT, 412, true)
	if not result.is_empty():
		box(Rect2(24, 461, 630, 75), Color("594322") if won else BED, GOLD if won else Color("52735b"))
		if not reel_win.active:
			ink(result, Vector2(28, 506), 29 if won else 20, GOLD, 622, true)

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
	var a := fruit_round()
	var feature: String = a.get("special", "")
	var highlighted := highlight()
	var shown_lamps := revealed_gift_lamps()
	var revealed := shown_lamps.size()
	var flash := draw_flash_strength()
	var chase := award_chase(a)
	var bets := a.staked as Array if motion == "spin" else Rules.next_bets(a)
	ink("左键加押 · 右键减少 · 100 / 500 / 1000 %s" % currency(), Vector2(222, 67), 12, MINT)
	box(Rect2(18, 112, 645, 294), BED, Color("9c8050"), 14)
	var shake := Vector2.ZERO
	var strike := elapsed + (fruit_win.time if fruit_win.active else 0.0) - SPIN_TIME
	if a.gifts.is_empty() and fruit_grade >= 3 and (motion == "spin" or fruit_win.active):
		shake.x = sin(strike * 95.0) * 2.6 * FruitWinEffect.envelope(strike, .115)
	draw_set_transform(shake)
	for i in range(Rules.TRACK.size()):
		var tile: Array = Rules.TRACK[i]
		var spot := LAMP_ORIGIN + lamp_position(i) * LAMP_STEP
		var flashing: bool = i == a.stop and flash >= 0.0
		var head := i == highlighted and not flashing
		var prize := i in shown_lamps
		var parked: bool = elapsed >= SPIN_TIME and i == a.stop and not flashing
		var selected := head or parked or prize
		var bet: int = 0 if tile[0] == Rules.REPLAY else bets[tile[0]]
		var rim := Color("fffbb0") if head else GOLD if selected else Color("b58746") if bet > 0 else Color("a99868")
		var frame: Array = LAMP_FRAMES[tile[1]] if tile[0] in [Rules.REPLAY, 0] else []
		var tile_rect := Rect2(spot, LAMP_SIZE)
		var surface := Color("ffd058") if head else Color("eec68a") if selected else Color("f7e5bf") if bet > 0 else Color("d8cba7")
		if not frame.is_empty() and not selected:
			surface = surface.lerp(frame[0], .29)
		var lamp_age := fruit_lamp_hit_age(a, i)
		var impact_grade := maxi(fruit_grade, 2) if not a.gifts.is_empty() else fruit_grade
		var zoom := FruitWinEffect.hit_scale(lamp_age, impact_grade)
		tile_rect = Rect2(tile_rect.get_center() - LAMP_SIZE * zoom * .5, LAMP_SIZE * zoom)
		var hit_flash := FruitWinEffect.envelope(lamp_age, FruitWinEffect.HIT_TIME) if impact_grade > 0 else 0.0
		var power: float = fruit_win.lamp_power(i)
		var behind := posmod(chase.x - i, Rules.TRACK.size())
		var chase_light := 1.0 - .18 * behind if chase.x >= 0 and behind <= chase.y else 0.0
		var dim := .26 * (1.0 - power) if not selected and not flashing and (
			(motion == "spin" and elapsed >= SPIN_TIME and not a.gifts.is_empty()) or fruit_win.active and fruit_grade >= 2) else 0.0
		if fruit_win.active:
			dim *= fruit_win.finish_fade()
		if chase_light > 0.0:
			dim = 0.0
			surface = surface.lerp(Color("ffdb83"), chase_light)
		surface = surface.darkened(dim).lerp(FruitWinEffect.WarmWhite, maxf(hit_flash * .65, power * .73))
		rim = rim.darkened(dim).lerp(FruitWinEffect.Gold, maxf(power, chase_light))
		box(tile_rect, surface, rim, 7)
		var trail := lamp_trail(i, highlighted)
		if trail > 0.0:
			draw_rect(tile_rect.grow(-3), Color("168eb3", trail * .83))
			draw_rect(tile_rect.grow(-3), Color("77ffe7", trail * .95), false, 3.0, true)
		var portrait := replay_portrait if tile[0] == Rules.REPLAY else portraits[tile[0]]
		var extent := SMALL_ICON_SIZE if tile[1] == Rules.SMALL_MULTIPLIER else LARGE_ICON_SIZE
		var shade := Color.WHITE.darkened(dim)
		draw_texture_rect(portrait, fitted_portrait(portrait, tile_rect.get_center(), extent * zoom), false, shade)
		var light := Color("fffde6") if selected else Color("81624a").lerp(Color("7bffed"), trail)
		light = light.lerp(FruitWinEffect.WarmWhite, maxf(power, hit_flash))
		var bulb := tile_rect.position + Vector2(tile_rect.size.x - 11, 10)
		draw_circle(bulb, 6.0 if head or prize else 3.5 + maxf(trail, power) * 2.0, light, true, -1, true)
		if not frame.is_empty():
			draw_lamp_frame(tile_rect, frame, selected)
			if tile[0] == Rules.REPLAY:
				var p := spot + Vector2(12, 17)
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -6), p + Vector2(4, 0), p + Vector2(0, 6), p + Vector2(-4, 0)]), frame[2])
		if flashing:
			draw_flash_style.bg_color = Color("1b332d", .34).lerp(Color("fff0a0", .65), flash)
			draw_style_box(draw_flash_style, tile_rect)
		if head or prize:
			draw_rect(tile_rect.grow(-3), Color("fff0a4"), false, 3.0, true)
			draw_rect(tile_rect.grow(-6), Color("fffde8"), false, 1.0, true)
		elif selected:
			var lock_alpha := fruit_win.finish_fade() if fruit_win.active else 1.0
			draw_rect(tile_rect.grow(-3), Color(FruitWinEffect.WarmWhite, lock_alpha), false, 1.6, true)
		if hit_flash > 0.0 and impact_grade >= 2:
			var ring := tile_rect.grow(lerpf(2.0, 8.0, 1.0 - hit_flash))
			draw_rect(ring, Color(FruitWinEffect.Gold, hit_flash * .75), false, 1.8, true)
		if chase_light > 0.0:
			var lead := behind == 0
			draw_rect(tile_rect.grow(-3), Color(FruitWinEffect.WarmWhite, chase_light), false, 3.5 if lead else 2.0, true)
			if lead:
				draw_circle(bulb, 6.0, FruitWinEffect.WarmWhite, true, -1, true)
	if feature == "train":
		for i in range(1, shown_lamps.size()):
			var first := LAMP_ORIGIN + lamp_position(shown_lamps[i - 1]) * LAMP_STEP + LAMP_SIZE * .5
			var second := LAMP_ORIGIN + lamp_position(shown_lamps[i]) * LAMP_STEP + LAMP_SIZE * .5
			var direction := (second - first).normalized()
			var trim := maxf(0.0, absf(direction.dot(LAMP_SIZE)) * .5 - 2.0)
			draw_line(first + direction * trim, second - direction * trim, Color("ff9950"), 5.0, true)
			draw_line(first + direction * trim, second - direction * trim, GOLD, 2.0, true)
	draw_fruit_result(a, revealed)
	draw_set_transform(Vector2.ZERO)
	var due := Rules.bet_total(a.repeat_bets)
	var total := Rules.bet_total(bets)
	var summary := "待投入 %d %s" % [total * Rules.CHIP_UNIT, currency()]
	var short_of_coins := motion.is_empty() and due > balance()
	if motion.is_empty() and due > 0:
		summary = "下轮投入 %d %s" % [due * Rules.CHIP_UNIT, currency()]
	if short_of_coins:
		summary = "差 %d %s · 右键减少投入" % [due * Rules.CHIP_UNIT - available_amount(), currency()]
		box(Rect2(215, 70, 436, 20), WARNING_FILL, WARNING_RIM, 6)
	ink(summary, Vector2(222, 86), 13, CREAM if short_of_coins else GOLD)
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
	for i in range(points.size() - 1):
		var shift := fposmod(float(i) / (points.size() - 1), 1.0) * palette.size()
		var color: Color = palette[int(shift)].lerp(palette[(int(shift) + 1) % palette.size()], fposmod(shift, 1.0))
		draw_line(points[i], points[i + 1], color, 3.5 if lit else 2.7, true)

func lamp_center(lamp: int) -> Vector2:
	return LAMP_ORIGIN + lamp_position(lamp) * LAMP_STEP + LAMP_SIZE * .5

func fruit_lamp_hit_age(a: Dictionary, lamp: int) -> float:
	if app.model.state.settings.reduced_motion or (motion.is_empty() and not fruit_win.active):
		return -1.0
	var clock := elapsed + (fruit_win.time if fruit_win.active else 0.0)
	var gift: int = a.gifts.find(lamp)
	if gift >= 0 and gift < award_times.size() and clock >= award_times[gift].z:
		return clock - award_times[gift].z
	return clock - SPIN_TIME if lamp == a.stop else -1.0

func award_chase(a: Dictionary) -> Vector2i:
	var flight := flight_index()
	if flight < 0 or app.model.state.settings.reduced_motion:
		return Vector2i(-1, 0)
	var timing := award_times[flight]
	if elapsed < timing.y:
		return Vector2i(-1, 0)
	var route := award_route(a, flight)
	var step := award_step(route, timing, elapsed)
	return Vector2i(posmod(route.x + step, Rules.TRACK.size()), mini(4, step))

func draw_fruit_result(a: Dictionary, revealed: int) -> void:
	var rolling := motion == "spin" and elapsed < SPIN_TIME
	var awarded: bool = a.spun and not rolling
	var full := awarded and fruit_grade >= 3
	var rim := GOLD if full else Color("52735b")
	box(FruitWinEffect.PANEL, BED.lerp(rim, .10) if full else GREEN, rim, 14)
	if not awarded:
		fruit_win.hide_result()
		ink("正在跑灯" if rolling else "押选底部角色", Vector2(119, 230), 24, MINT, 441, true)
		ink("等待停灯" if rolling else "每项 100 / 500 / 1000 %s" % currency(), Vector2(119, 281), 17, CREAM, 441, true)
		return
	var paid := int(a.get("gold_paid", a.paid * Rules.CHIP_UNIT))
	var invested := Rules.bet_total(a.staked) * Rules.CHIP_UNIT
	var net_text := "投入 %d · 净变化 %+d %s" % [invested, paid - invested, currency()]
	var settled := motion.is_empty() and not fruit_win.active
	var special: bool = not str(a.special).is_empty() or a.gifts.size() > 1
	if not a.gifts.is_empty() and (revealed == 0 or (special and motion == "spin")):
		fruit_win.hide_result()
		var title: String = Rules.SPECIAL_NAMES.get(a.special, "抽奖格 · 送灯")
		ink(title, Vector2(119, 193), 22, GOLD if fruit_grade >= 2 else MINT, 441, true)
		if revealed == 0:
			ink("抽奖格已锁定", Vector2(119, 262), 18, MINT, 441, true)
			return
		draw_fruit_awards(a, revealed)
		ink("已揭晓 %d / %d" % [revealed, a.gifts.size()], Vector2(119, 338), 16, CREAM, 441, true)
		return
	fruit_win.multiplier.hide()
	if not full:
		ink("本轮返还 · " + currency(), Vector2(119, 191), 21, GOLD if paid > 0 else MINT, 441, true)
		var counting := not settled and fruit_grade == 2
		fruit_win.show_net(paid, fruit_win.time if counting else 1.0, .45 if counting else 0.0, .10, FruitWinEffect.PANEL.get_center().y)
		ink(net_text, Vector2(119, 348), 15, CREAM, 441, true)
		return
	if special:
		var title: String = "特殊派奖 · " + str(Rules.SPECIAL_NAMES.get(a.special, "送灯"))
		ink(title, Vector2(119, 191), 21, GOLD, 441, true)
		draw_fruit_summary_portraits(a)
		fruit_win.show_net(paid, 1.0 if settled else fruit_win.time - .12,
			0.0 if settled else FruitWinEffect.NET_COUNT, FruitWinEffect.NET_BOUNCE, 295)
	else:
		var lamp: int = a.stop if a.gifts.is_empty() else a.gifts[0]
		var age := 3.0 if settled else fruit_lamp_hit_age(a, lamp)
		var title := "头奖" if fruit_grade == 4 else "大奖"
		draw_fruit_odds(title, int(Rules.TRACK[lamp][1]), age)
		draw_fruit_reveal(lamp, age, settled)
		fruit_win.show_net(paid, age - FruitWinEffect.NET_START,
			0.0 if settled else FruitWinEffect.NET_COUNT, FruitWinEffect.NET_BOUNCE, 297)
	if fruit_win.net_label.visible:
		ink(net_text, Vector2(119, 348), 15, CREAM, 441, true)

func draw_fruit_odds(title: String, odds: int, age: float) -> void:
	var slide_start := FruitWinEffect.MULTIPLIER_START + FruitWinEffect.MULTIPLIER_HOLD
	if age >= FruitWinEffect.NET_START:
		fruit_win.multiplier.hide()
		ink("%s · ×%d" % [title, odds], Vector2(119, 191), 21, GOLD, 441, true)
		return
	var slide := smoothstep(slide_start, FruitWinEffect.NET_START, age)
	var font: Font = app.ui_theme.default_font
	var points := 21 + font_size_bonus
	var heading := title + " · "
	var heading_width := font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var odds_width := font.get_string_size("×%d" % odds, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var target := Vector2(340 + heading_width * .5, 191 - (font.get_ascent(points) - font.get_descent(points)) * .5)
	ink(heading if slide > .05 else title, Vector2(119 - odds_width * .5 * slide, 191), 21, GOLD, 441, true)
	fruit_win.show_multiplier(odds, age - FruitWinEffect.MULTIPLIER_START, slide, target, points)

func draw_fruit_reveal(lamp: int, age: float, settled: bool) -> void:
	var tile: Array = Rules.TRACK[lamp]
	var portrait := portraits[int(tile[0])]
	var destination := Vector2(340, 228)
	if fruit_grade <= 1:
		draw_texture_rect(portrait, fitted_portrait(portrait, destination, 43.0), false)
		return
	var progress := 1.0 if settled else smoothstep(FruitWinEffect.REVEAL_START,
		FruitWinEffect.REVEAL_START + FruitWinEffect.REVEAL_TIME, age)
	var center := lamp_center(lamp).lerp(destination, progress)
	center.y -= sin(PI * progress) * 26.0
	var size_start := SMALL_ICON_SIZE if tile[1] == Rules.SMALL_MULTIPLIER else LARGE_ICON_SIZE
	var size_end: float = FruitWinEffect.LEVELS[fruit_grade].portrait
	var extent := lerpf(size_start, size_end, progress) + 5.0 * FruitWinEffect.envelope(age - .46, .16)
	if age >= FruitWinEffect.REVEAL_START:
		draw_fruit_halo(destination, age - .45)
		draw_texture_rect(portrait, fitted_portrait(portrait, center, extent), false)

func draw_fruit_summary_portraits(a: Dictionary) -> void:
	var gifts: Array = a.gifts
	var count := mini(gifts.size(), 8)
	var spacing := minf(78.0, 388.0 / count)
	for i in range(count):
		var tile: Array = Rules.TRACK[gifts[gifts.size() - count + i]]
		var portrait := replay_portrait if tile[0] == Rules.REPLAY else portraits[int(tile[0])]
		var center := Vector2(340 + (i - (count - 1) * .5) * spacing, 219)
		draw_texture_rect(portrait, fitted_portrait(portrait, center, minf(45.0, spacing - 5.0)), false)
		if tile[0] != Rules.REPLAY:
			var odds := int(tile[1]) * (2 if a.special == "super" else 1)
			ink("×%d" % odds, Vector2(center.x - spacing * .5, 255), 12, GOLD, spacing, true)

func draw_fruit_halo(center: Vector2, age: float) -> void:
	var flash := FruitWinEffect.envelope(age, .36)
	if flash <= 0.0:
		return
	draw_circle(center, 43.0, Color(GOLD, flash * .13), true, -1, true)
	for i in range(8):
		var direction := Vector2.from_angle(float(i) * TAU / 8.0)
		draw_line(center + direction * 39, center + direction * (48 + i % 3 * 3),
			Color(GOLD, flash * .67), 1.7, true)

func draw_fruit_awards(a: Dictionary, revealed: int) -> void:
	var amounts := fruit_display_awards if motion == "spin" or fruit_win.active else FruitWinEffect.awards(a, true)
	if a.gifts.size() in range(4, 9):
		for i in range(revealed):
			var center := Vector2(176 + (i % 4) * 109, 229 + int(i / 4.0) * 60)
			var rect := Rect2(center - Vector2(51, 25), Vector2(102, 51))
			draw_fruit_award(a.gifts[i], amounts[i], rect, true, fruit_lamp_hit_age(a, a.gifts[i]))
		return
	# Long trains retain the latest three cards and keep the total lamp count visible.
	var count := mini(a.gifts.size(), 3)
	var first := maxi(0, revealed - count)
	for i in range(first, revealed):
		var center := Vector2(340 + (float(i - first) - (count - 1) * .5) * 135, 244)
		var rect := Rect2(center + Vector2(-59, -36), Vector2(118, 109))
		draw_fruit_award(a.gifts[i], amounts[i], rect, false, fruit_lamp_hit_age(a, a.gifts[i]))

func draw_fruit_award(lamp: int, paid: int, card: Rect2, compact: bool, age: float) -> void:
	var symbol: Array = Rules.TRACK[lamp]
	var hit := FruitWinEffect.envelope(age, .24)
	box(card, BED, GOLD.darkened(.30 - .20 * hit), 9)
	var portrait := replay_portrait if symbol[0] == Rules.REPLAY else portraits[int(symbol[0])]
	var center := card.position + (Vector2(23, 25) if compact else Vector2(59, 36))
	draw_texture_rect(portrait, fitted_portrait(portrait, center, (33.0 if compact else 47.0) + hit * 5.0), false)
	var odds := "抽奖格" if symbol[0] == Rules.REPLAY else "×%d" % symbol[1]
	var coins := "+%d" % paid if compact else "+%d %s" % [paid, currency()]
	var number := card.position + (Vector2(43, 20) if compact else Vector2(4, 76))
	var width := 57 if compact else 110
	ink(odds, number, 14 if compact else 16, GOLD, width, true)
	ink(coins, number + Vector2(0, 19 if compact else 22), 14, CREAM, width, true)
