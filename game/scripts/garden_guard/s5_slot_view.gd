extends Control
## Cabinet presentation. Outcomes are already committed when a reel or lamp starts moving.
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Sounds = preload("res://scripts/garden_guard/s5_slot_sounds.gd")
const ReelWinEffect = preload("res://scripts/garden_guard/s5_slot_win_effect.gd")
const SymbolDim = preload("res://scripts/garden_guard/shaders/slot_symbol_dim.gdshader")
const CoinCount = preload("res://scripts/garden_guard/s5_coin_count.gd")
const FruitWinEffect = preload("res://scripts/garden_guard/s5_fruit_win_effect.gd")
const SlotPanel = preload("res://scripts/garden_guard/s5_slot_panel.gd")
const SlotVoice = preload("res://scripts/garden_guard/s5_slot_voice.gd")
const RewardText = preload("res://scripts/garden_guard/s5_reward_text.gd")
const RoundedPanelClip = preload("res://scripts/garden_guard/shaders/rounded_panel_clip.gdshader")
const CelebrationRim = preload("res://scripts/garden_guard/shaders/slot_celebration_rim.gdshader")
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
const TRAIN_DEPARTURE_FLASH_ONSETS = [0.0, .26]
const TRAIN_DEPARTURE_FLASH_TIME := .49
const AWARD_SPAWN_NOTE_INTERVAL = .068
const AWARD_SPAWN_NOTE_COUNT = 19
const STOP_BEAT = .20
const SPECIAL_TITLE_TIME = .92
const MIN_LAMP_STEPS = 120
const AWARD_CHASE_RATE = 1.25
const REEL_STOPS = [1.08, 1.36, 1.64]
const REEL_COLORS = [Color("f3cdac"), Color("d6e6ab"), Color("e8cfeb")]
const REPEAT_DELAY = .35
const REPEAT_INTERVAL = .075
## 扣款飘字落在中央显示屏上：够大、可读，又不压住永久金币、灯圈与按钮。
const STAKE_BADGE_AREA = Rect2(286, 58, 374, 36)
const VOICE_TAIL = .08
const ORDINARY_CELEBRATION_TIME := 2.6
const SMALL_TRIPLE_STEP := .52
const LARGE_TRIPLE_STEP := .83
const BULB_COLORS := [Color("ff625e"), Color("ffa759"), Color("ffe26b"),
	Color("7ee294"), Color("57cbe9"), Color("b38bfa")]
var app: Node
var owner_view: Control
var fruit: bool
var font_size_bonus: int
var counter: Label
var start_button: Button

var details_button: Button
var stake_hint: String
var fruit_win: FruitWinEffect
var fruit_awards := PackedInt32Array()
var fruit_grade := 0
var fruit_preview: Dictionary
var last_fruit_round: Dictionary
var fruit_phase: AudioStreamPlayer
var fruit_fanfare: AudioStreamPlayer
var fruit_voice: AudioStreamPlayer
var narrator := SlotVoice.new()
var voice_kind := ""
var voice_at := -1.0
var reveal_at := -1.0
var awards_at := -1.0
var voice_played := false
var voice_duck := 0.0
var celebration_rim: ColorRect
var celebration_age := -1.0
var draw_count := 0
var total_label: Label
var total_ink: ShaderMaterial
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
var held_index := -1
var held_button := MOUSE_BUTTON_NONE
var hover_index := -1
var repeat_timer := 0.0
var lever_hit: Button
var last_signature: Array
var sounds := Sounds.new()
static var trimmed_portraits: Dictionary[Texture2D, Texture2D] = {}

func setup(controller: Node, parent_view: Control) -> void:
	app = controller
	owner_view = parent_view
	size = Vector2(CANVAS)
	mouse_filter = Control.MOUSE_FILTER_STOP
	fruit = activity().kind == Rules.FRUIT
	if fruit:
		stake_hint = "%d 起，每次 ±%d，上限 %s" % [
			Rules.FRUIT_BET_STEP, Rules.FRUIT_BET_STEP, app.model.Economy.format(Rules.FRUIT_BET_MAX)]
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
	preview_enabled = app.preview and OS.is_debug_build() and "--slot-effects-debug" in OS.get_cmdline_user_args()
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
	fruit_voice = AudioStreamPlayer.new()
	add_child(fruit_voice)
	celebration_rim = ColorRect.new()
	celebration_rim.size = Vector2(CANVAS)
	celebration_rim.mouse_filter = MOUSE_FILTER_IGNORE
	celebration_rim.z_index = 3
	var rim_material := ShaderMaterial.new()
	rim_material.shader = CelebrationRim
	rim_material.set_shader_parameter("canvas_size", Vector2(CANVAS))
	celebration_rim.material = rim_material
	celebration_rim.hide()
	add_child(celebration_rim)
	fruit_win = FruitWinEffect.new()
	fruit_win.mouse_filter = MOUSE_FILTER_IGNORE
	fruit_win.z_index = 2
	add_child(fruit_win)
	var bold := FontVariation.new()
	bold.base_font = app.ui_theme.default_font
	bold.variation_embolden = 1.15
	total_label = Label.new()
	total_label.position = Vector2(119, 208)
	total_label.size = Vector2(441, 46)
	total_label.pivot_offset = total_label.size * .5
	total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	total_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	total_label.mouse_filter = MOUSE_FILTER_IGNORE
	total_label.add_theme_font_override("font", bold)
	total_label.add_theme_color_override("font_color", FruitWinEffect.WarmWhite)
	total_label.add_theme_color_override("font_outline_color", Color("523329"))
	total_label.add_theme_constant_override("outline_size", 6)
	total_label.add_theme_color_override("font_shadow_color", Color("231813"))
	total_label.add_theme_constant_override("shadow_offset_y", 3)
	total_label.z_index = 1
	total_ink = FruitWinEffect.gold_ink(total_label.size.y)
	add_child(total_label)
	total_label.hide()
	start_button = key("开始", Rect2(25, 494, 193, 40), start)
	start_button.tooltip_text = "开始跑灯 · Enter"
	details_button = key("规则与结果", Rect2(228, 494, 117, 40), show_details)
	for i in range(Rules.FRUIT_ACTORS.size()):
		var target := Control.new()
		target.position = bet_position(i)
		target.size = Vector2(75, 71)
		target.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		target.gui_input.connect(bet_input.bind(i))
		target.mouse_entered.connect(hover_bet.bind(i))
		target.mouse_exited.connect(hover_bet.bind(-1))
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
	details_button = key("派彩概率", Rect2(541, 54, 110, 34), show_details)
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

func currency() -> String:
	return "金币"

func available_amount() -> int:
	return int(app.model.state.profile.coins)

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

## 投入键的悬停只在水果机上做实体高亮；离开时同时结束长按连加。
func hover_bet(index: int) -> void:
	if index < 0:
		stop_repeat()
	if hover_index != index:
		hover_index = index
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
	if not ready_to_act() or not Rules.adjust_bet(activity(), available_amount(), index, amount):
		return false
	if app.commit("", ""):
		cue("coin" if amount > 0 else "tick", 1.0 if amount > 0 else .86)
	refresh()
	return true

func show_details() -> void:
	if not ready_to_act() or (not fruit and reel_win.active):
		return
	stop_repeat()
	app.s4_menu.fruit_prizes(activity())

func cue(name: String, pitch: float = 1.0) -> void:
	if DisplayServer.get_name() != "headless":
		app.audio.cabinet_sound(sounds.clip(name), pitch)

func start() -> void:
	if fruit and can_skip_fruit() and not app.modal_open:
		skip_fruit_win()
		return
	if not fruit and reel_win.active and not app.modal_open:
		skip_reel_win()
		return
	if not ready_to_act():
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
			# 扣款飘字落在中央显示屏上：看得清，又不压住永久金币、灯圈和按钮。
			app.resource_badge(currency(), -due, false, STAKE_BADGE_AREA)
		if not fruit:
			reel_win.clear()
			preview_grid.clear()
			preview_lines.clear()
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
	clear_celebration()
	fruit_phase.stop()
	fruit_fanfare.stop()
	fruit_voice.stop()
	fruit_win.clear()
	fruit_grade = FruitWinEffect.grade(a)
	fruit_awards = FruitWinEffect.awards(a)
	voice_kind = SlotPanel.voice_kind(a)
	voice_at = -1.0
	reveal_at = -1.0
	awards_at = -1.0
	voice_played = false
	if preview_enabled:
		last_fruit_round = a.duplicate(true)
	var count: int = Rules.TRACK.size()
	var offset := int(a.stop) - maxi(0, prior_lamp) - MIN_LAMP_STEPS
	lamp_beats = fruit_lamp_beats(MIN_LAMP_STEPS + posmod(offset, count))
	prepare_fruit_round(a)
	if fruit_audio_enabled() and jackpot_victory(a):
		sounds.clip("fruit_victory")
	if not app.model.state.settings.reduced_motion and fruit_audio_enabled():
		play_fruit_events()

func finish_motion() -> void:
	var a := fruit_round() if fruit else activity()
	motion = ""
	var reduced_motion: bool = app.model.state.settings.reduced_motion
	if fruit:
		fruit_phase.stop()
		stop_fruit_voice()
		var paid := int(a.paid)
		if reduced_motion:
			fruit_win.clear()
			displayed_payout = paid
			begin_celebration(a)
		elif not a.gifts.is_empty():
			fruit_win.begin_special(a, SlotPanel.close_time(SlotPanel.voice_kind(a)))
			displayed_payout = paid
		else:
			fruit_win.begin(a)
			displayed_payout = 0
			if not fruit_win.active and not fruit_preview.is_empty():
				fruit_preview.clear()
				fruit_grade = FruitWinEffect.grade(activity())
		if fruit_audio_enabled():
			# 音效跟着真实盈亏走：没赚到就只用中性到账声，不借庆祝旋律。
			fruit_fanfare.stream = fruit_settle_cue(a)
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

func jackpot_victory(a: Dictionary) -> bool:
	return not SlotPanel.voice_kind(a).is_empty() and FruitWinEffect.round_net(a) > 0

## 大奖的胜利曲从结算开始完整播放，其余回合沿用到账音。
func fruit_settle_cue(a: Dictionary) -> AudioStream:
	var net := int(a.paid) - Rules.bet_total(a.staked)
	if int(a.paid) <= 0:
		return sounds.clip("miss")
	if net > 0:
		return sounds.clip("fruit_victory") if jackpot_victory(a) else Sounds.FRUIT_WIN
	return sounds.clip("payout_even" if net == 0 else "payout_short")

func skip_fruit_win() -> void:
	motion = ""
	clear_celebration()
	fruit_win.clear()
	fruit_phase.stop()
	fruit_fanfare.stop()
	stop_fruit_voice()
	displayed_payout = int(fruit_round().paid)
	fruit_preview.clear()
	fruit_grade = FruitWinEffect.grade(activity())
	last_signature.clear()
	refresh()

func finish_hidden_fruit() -> void:
	if is_inside_tree() and (not is_visible_in_tree() or not get_window().visible) and activity().get("kind") == Rules.FRUIT:
		skip_fruit_win()

func begin_celebration(a: Dictionary) -> void:
	var jackpot: bool = not a.special.is_empty()
	var net := FruitWinEffect.round_net(a)
	if a.gifts.is_empty() or int(a.paid) <= 0 or net < 0 or (jackpot and net == 0):
		return
	celebration_age = 0.0
	celebration_rim.visible = jackpot
	update_celebration(0.0)

func clear_celebration() -> void:
	celebration_age = -1.0
	celebration_rim.hide()
	queue_redraw()

func update_celebration(dt: float) -> void:
	var last_frame := floori(celebration_age * 30.0)
	celebration_age += dt
	if not celebration_rim.visible and celebration_age >= ORDINARY_CELEBRATION_TIME:
		clear_celebration()
		return
	if dt > 0.0 and floori(celebration_age * 30.0) == last_frame:
		return
	var reduced: bool = app.model.state.settings.reduced_motion
	var material := celebration_rim.material as ShaderMaterial
	material.set_shader_parameter("phase", 0.0 if reduced else fposmod(celebration_age * .19, 1.0))
	material.set_shader_parameter("strength", celebration_strength() * (.45 if reduced else 1.0))
	queue_redraw()

func celebration_strength() -> float:
	var fade := 1.0 if celebration_rim.visible else smoothstep(0.0, .42, ORDINARY_CELEBRATION_TIME - celebration_age)
	return smoothstep(0.0, .18, celebration_age) * fade

## 开发环境固定样本：全部由正式规则拼出，只在本机预览，不碰真实回合与钱包。
const FRUIT_SAMPLES := [
	{"name": "零派彩", "stop": 8, "bets": {0: 100}},
	{"name": "投入1700 获得200", "stop": 8, "bets": {0: 1000, 3: 100, 1: 500, 2: 100}},
	{"name": "投入1700 获得500", "stop": 5, "bets": {0: 1000, 7: 100, 1: 500, 2: 100}},
	{"name": "收支持平", "stop": 8, "bets": {3: 500, 0: 500}},
	{"name": "投入1700 获得2000", "stop": 8, "bets": {3: 1000, 0: 500, 1: 100, 2: 100}},
	{"name": "送灯 · 随机大图", "stop": 9, "bets": {}, "lamp": 1},
	{"name": "随机大图 ×100", "stop": 9, "bets": {}, "lamp": 3},
	{"name": "开火车 1 节 · 净亏损", "stop": 9, "special": "train", "cars": 1,
		"bets": {7: 100, 0: 1000, 1: 500, 2: 100}},
	{"name": "开火车 4 节", "stop": 9, "special": "train", "cars": 4, "bets": {}},
	{"name": "开火车 12 节 · 含零金币格", "stop": 9, "special": "train", "cars": 12, "bets": {}},
	{"name": "小三元", "stop": 9, "special": "small_triple", "bets": {}},
	{"name": "大三元", "stop": 9, "special": "large_triple", "bets": {}},
	{"name": "大满贯", "stop": 9, "special": "super", "bets": {}},
	{"name": "大满贯 · 480000", "stop": 9, "special": "super", "stake": 1000, "bets": {}},
	{"name": "开火车 24 节 · 最长", "stop": 9, "special": "train", "cars": 24, "bets": {}},
	{"name": "左小篮球鸡 · 额外大三元", "stop": 2, "special": "large_triple", "bets": {}},
	{"name": "右小篮球鸡 · 额外小三元", "stop": 4, "special": "small_triple", "bets": {}},
	{"name": "大篮球鸡 · 全圈大满贯", "stop": 3, "special": "chicken_super", "bets": {0: 500, 2: 0, 7: 0}},
]

func sample_round(index: int) -> Dictionary:
	var spec: Dictionary = FRUIT_SAMPLES[index]
	var a := Rules.new_game(Rules.FRUIT, 1)
	a.round_revision = 1
	a.spun = true
	if spec.has("stake"):
		a.stake = int(spec.stake)
	# 样本下注默认全额铺满，个别样本再按真实档位覆盖。
	a.staked.fill(int(Rules.schedule.stakes[0]) if not spec.has("stake") else int(spec.stake))
	for actor in spec.get("bets", {}):
		a.staked[int(actor)] = int(spec.bets[actor])
	a.stop = int(spec.stop)
	if spec.has("lamp"):
		a.gifts = [int(spec.lamp)]
	elif spec.has("special"):
		a.special = str(spec.special)
		if Rules.is_continuous_award(a):
			a.gifts = Rules.train_lamps(a.stop, int(spec.get("cars", Rules.TRACK.size())))
		else:
			a.gifts = Rules.SPECIAL_LAMPS[a.special].duplicate()
	a.paid = Rules.fruit_payout(a)
	a["sample_name"] = str(spec.name)
	return a

func preview_fruit_win(sample: int) -> void:
	if not preview_enabled or not motion.is_empty() or fruit_win.active:
		return
	if sample < 0 or sample > FRUIT_SAMPLES.size():
		return
	if sample == FRUIT_SAMPLES.size():
		if last_fruit_round.is_empty():
			return
		fruit_preview = last_fruit_round.duplicate(true)
	else:
		fruit_preview = sample_round(sample)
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
	elif fruit and preview_enabled and event.alt_pressed and event.keycode in [KEY_F1, KEY_F2, KEY_F3] and not app.modal_open:
		preview_fruit_win(15 + event.keycode - KEY_F1)
	elif fruit and preview_enabled and event.keycode >= KEY_F1 and event.keycode <= KEY_F8 and not app.modal_open:
		var sample: int = event.keycode - KEY_F1 + (8 if event.shift_pressed else 0)
		if sample < 15:
			preview_fruit_win(sample)
	elif fruit and preview_enabled and event.keycode == KEY_F9 and not app.modal_open:
		preview_fruit_win(FRUIT_SAMPLES.size())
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
	preview_paid = Rules.reel_payout(int(Rules.schedule.stakes[0]), count)
	reel_win.clear()
	if not preview_lines.is_empty() and not app.model.state.settings.reduced_motion:
		reel_win.play(preview_lines, preview_paid, int(Rules.schedule.stakes[0]), light_effects, local_shake)
	elif count == 0:
		cue("miss")
	last_signature.clear()
	refresh()

func _process(dt: float) -> void:
	var a := activity()
	if a.is_empty():
		return
	if fruit and celebration_age >= 0.0 and not a.paused:
		update_celebration(dt)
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
	if fruit and (not motion.is_empty() or fruit_win.active or fruit_fanfare.playing):
		update_fruit_audio()
	if not motion.is_empty() and not a.paused:
		elapsed += dt
		if not app.model.state.settings.reduced_motion:
			if fruit:
				while lamp_step < lamp_beats.size() and elapsed >= lamp_beats[lamp_step]:
					lamp_step += 1
				gifts_shown = revealed_gifts()
				if fruit_audio_enabled():
					play_fruit_events()
					play_fruit_voice()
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
		if fruit_win.banked:
			# 多次派奖的钱在追光阶段就逐笔到账了，庆祝不再重数一遍。
			displayed_payout = int(fruit_round().paid)
		else:
			count_coins(fruit_win.arrived, fruit_win.time)
		if not fruit_win.active:
			begin_celebration(fruit_round())
		if not fruit_win.active and not fruit_preview.is_empty() and fruit_preview.gifts.is_empty():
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
	reveal_at = duration
	voice_at = reveal_at + .09
	var spoken := narrator.length(voice_kind) if fruit_audio_enabled() else 0.0
	awards_at = maxf(reveal_at + SPECIAL_TITLE_TIME, voice_at + spoken + VOICE_TAIL)
	if voice_kind == "train":
		awards_at += TRAIN_DEPARTURE_FLASH_TIME
	duration = awards_at
	if Rules.is_continuous_award(a):
		prepare_train(a)
	elif not a.special.is_empty():
		prepare_special_hits(a)
	else:
		prepare_ordinary_chase(a)

func prepare_train(a: Dictionary) -> void:
	var landings := PackedFloat32Array()
	var count: int = a.gifts.size()
	var train: bool = a.special == "train"
	var end_step := LARGE_TRIPLE_STEP if train else .41
	var cruise_step := SMALL_TRIPLE_STEP if count >= 10 else .65
	if not train:
		cruise_step = .185 if count >= 10 else .30
	for index in range(count):
		var ramp := minf(1.0, minf(index * .42, (count - 1 - index) * .40))
		var step := lerpf(end_step, cruise_step, ramp)
		var landing := duration + step
		award_times.append(Vector3(duration, duration, landing))
		landings.append(landing - awards_at)
		duration = landing
	fruit_events.append([awards_at, sounds.train_run(landings), 1.0])
	duration += .42

func prepare_special_hits(a: Dictionary) -> void:
	var step: float = {"small_triple": SMALL_TRIPLE_STEP, "large_triple": LARGE_TRIPLE_STEP, "super": .34}[voice_kind]
	for index in range(a.gifts.size()):
		var landing := duration + step
		award_times.append(Vector3(duration, duration, landing))
		var clip: AudioStreamWAV = Sounds.FRUIT_AWARDS[mini(index, 1)][2]
		fruit_events.append([award_times[-1].z, clip, 1.0])
		duration = landing
	duration += .38

func prepare_ordinary_chase(a: Dictionary) -> void:
	for index in range(a.gifts.size()):
		var clips: Array = Sounds.FRUIT_AWARDS[mini(index, 1)]
		var travel := duration
		var landing := travel + .55 / AWARD_CHASE_RATE
		if index < Sounds.FRUIT_AWARDS.size():
			fruit_events.append([duration, clips[0], AWARD_CHASE_RATE])
			travel += clips[0].get_length() / AWARD_CHASE_RATE
			fruit_events.append([travel, clips[1], AWARD_CHASE_RATE])
			landing = travel + clips[1].get_length() / AWARD_CHASE_RATE
		award_times.append(Vector3(duration, travel, landing))
		fruit_events.append([landing, clips[2] if fruit_awards[index] > 0 else sounds.clip("dry_latch"), 1.0])
		duration = landing + clips[2].get_length()

func update_fruit_audio() -> void:
	var volume := float(app.audio.volume)
	var duck := -4.0 if fruit_voice.playing else 0.0
	voice_duck = duck
	var gain := linear_to_db(maxf(volume, .0001))
	fruit_phase.volume_db = gain + duck
	fruit_fanfare.volume_db = gain
	fruit_voice.volume_db = gain
	if volume <= 0.0:
		if motion == "spin" and voice_at >= 0.0 and elapsed >= voice_at:
			stop_fruit_voice()
		fruit_phase.stop()
		fruit_fanfare.stop()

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
		# 播报期间把机台音效压低 4dB，让语音自己站出来，而不是整体拉高音量。
		fruit_phase.volume_db = linear_to_db(float(app.audio.volume)) + voice_duck
		fruit_phase.play(offset)

## 播报每轮最多一次；跳帧导致已经错过整条语音时直接放弃，不补播过期声音。
func play_fruit_voice() -> void:
	if voice_played or voice_at < 0.0 or elapsed < voice_at or not fruit_audio_enabled():
		return
	var clip := narrator.stream(voice_kind)
	if clip == null or voice_at + clip.get_length() + VOICE_TAIL > awards_at + .001:
		voice_played = true
		return
	var offset := elapsed - voice_at
	if offset >= clip.get_length():
		voice_played = true
		return
	voice_played = true
	voice_duck = -4.0
	fruit_voice.stream = clip
	fruit_voice.pitch_scale = 1.0
	fruit_voice.volume_db = linear_to_db(float(app.audio.volume))
	fruit_voice.play(offset)

func stop_fruit_voice() -> void:
	voice_played = true
	voice_duck = 0.0
	fruit_voice.stop()
	fruit_voice.stream = null

func count_coins(amount: int, clock: float) -> void:
	# The model has already credited the result. This counter controls presentation only.
	if CoinCount.should_tick(displayed_payout, amount, int(fruit_round().paid), clock - last_coin_sound):
		cue("coin_count", CoinCount.tick_pitch(amount, int(fruit_round().paid)))
		last_coin_sound = clock
	displayed_payout = amount

func refresh() -> void:
	var a := activity()
	var allowed := ready_to_act()
	var signature := [available_amount(), a.stake, a.stop, a.paid, a.spun, a.repeat_bets.hash(), allowed, motion,
		[fruit_win.active, displayed_payout, fruit_preview.hash()] if fruit else [],
		reel_win.active if not fruit else false, app.model.state.settings.reduced_motion]
	if signature == last_signature and motion.is_empty() and (not fruit_win.active if fruit else not reel_win.active):
		return
	last_signature = signature
	var balance_prefix := "金币" if fruit else "永久金币"
	counter.text = "%s  %s" % [balance_prefix, app.model.Economy.format(display_balance())]
	details_button.disabled = not allowed or (not fruit and reel_win.active)
	var counting := motion == "spin" and last_coin_sound >= 0.0 and elapsed - last_coin_sound < .14
	var wallet_pop: float = fruit_win.wallet_pulse() if fruit else reel_win.wallet_pulse()
	counter.pivot_offset = counter.size * .5
	counter.scale = Vector2.ONE * (1.0 + .09 * wallet_pop)
	counter.add_theme_color_override("font_color", GOLD if counting or wallet_pop > .03 else CREAM)
	if fruit:
		var due := Rules.bet_total(a.repeat_bets)
		var skippable := can_skip_fruit()
		start_button.text = "跳过庆祝" if skippable else "开始"
		start_button.tooltip_text = "跳过庆祝 · Enter / 空格" if skippable else "开始跑灯 · Enter"
		start_button.disabled = app.modal_open or (not skippable and (not allowed or due == 0 or due > available_amount()))
	else:
		reel_lines = preview_lines if not preview_grid.is_empty() else (
			Rules.winning_lines(a.grid) if motion.is_empty() and a.spun else [])
		start_button.text = tr("跳过庆祝  ↵") if reel_win.active else tr("拉摇杆  ↵")
		lever_hit.tooltip_text = tr("跳过庆祝 · Enter / 空格") if reel_win.active else tr("拉摇杆或按 Enter")
		start_button.disabled = not allowed or (not reel_win.active and available_amount() < a.stake)
		lever_hit.disabled = start_button.disabled
		update_reels(a.grid if preview_grid.is_empty() else preview_grid)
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
		if Rules.is_continuous_award(a) and not a.gifts.is_empty():
			return int(a.gifts[-1])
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

## 某一格在表现层应显示的金额（已被钱包上限截断，只用于展示）。
func fruit_award(index: int) -> int:
	var amounts: PackedInt32Array = fruit_awards if motion == "spin" or fruit_win.active \
		else FruitWinEffect.awards(fruit_round())
	return amounts[index] if index >= 0 and index < amounts.size() else 0

## 已经揭晓并入账的真实派彩之和。多次派奖时它就是累计金额。
func fruit_shown_total() -> int:
	var a := fruit_round()
	var count: int = a.gifts.size() if motion.is_empty() else revealed_gifts()
	var total := mini(int(a.paid), Rules.chicken_base(a))
	for i in range(mini(count, a.gifts.size())):
		total += fruit_award(i)
	return total

## 本轮已经到账、但还没演给玩家看的金额。展示余额把它扣掉，不提前剧透结果。
func fruit_pending() -> int:
	if not fruit or not fruit_preview.is_empty():
		return 0
	var a := activity()
	if a.is_empty() or not a.spun or a.paused:
		return 0
	var paid := int(a.paid)
	var shown := 0
	if motion == "spin":
		shown = fruit_shown_total() if not a.gifts.is_empty() and elapsed >= SPIN_TIME else 0
	elif fruit_win.active:
		shown = maxi(fruit_win.arrived, fruit_shown_total())
	else:
		shown = paid
	return maxi(0, paid - shown)

## 顶部余额是真实钱包减去「尚未演出」的派彩：只影响读数，不参与任何判定。
func display_balance() -> int:
	return maxi(0, available_amount() - fruit_pending())

func draw_flash_time() -> float:
	var a := fruit_round()
	var draw_stop: bool = int(a.stop) in Rules.draw_cells() or a.special == "train"
	return Sounds.FRUIT_DRAW.get_length() if draw_stop else 0.0

func draw_flash_strength() -> float:
	var age := elapsed - SPIN_TIME
	if motion.is_empty() or age < 0.0 or draw_flash_time() <= 0.0:
		return -1.0
	if voice_kind == "train" and elapsed >= awards_at - TRAIN_DEPARTURE_FLASH_TIME and elapsed < awards_at:
		var departure_age := elapsed - (awards_at - TRAIN_DEPARTURE_FLASH_TIME)
		return flash_on_beats(departure_age, TRAIN_DEPARTURE_FLASH_ONSETS, .09, .21)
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
	var train := Rules.is_continuous_award(a)
	var first: int = a.gifts[flight - 1] if train and flight > 0 else a.stop
	var count := Rules.TRACK.size()
	var steps := posmod(int(a.gifts[flight]) - first, count)
	if not a.special.is_empty() and not train and steps > count / 2.0:
		steps -= count
	elif a.special.is_empty() and steps < count / 2.0:
		steps += count
	return Vector2i(first, steps)

func award_distance(route: Vector2i, timing: Vector3, time: float) -> float:
	var progress := clampf(inverse_lerp(timing.y, timing.z, time), 0.0, 1.0)
	return Tween.interpolate_value(0.0, float(absi(route.y)), progress, 1.0, Tween.TRANS_SINE, Tween.EASE_IN_OUT)

func lamp_trail(index: int, head: int) -> float:
	if motion != "spin" or elapsed >= SPIN_TIME:
		return 0.0
	var behind := posmod(head - index, Rules.TRACK.size())
	if behind == 0 or behind > 10 or behind > lamp_step:
		return 0.0
	var passed := elapsed - lamp_beats[lamp_step - behind]
	return clampf(1.28 - passed / .95 - float(behind) / 12.0, 0.0, 1.0)

func cabinet_style(fill: Color, border: Color, radius: int, width: int = 2) -> StyleBoxFlat:
	var id := [fill, border, radius, width]
	if not styles.has(id):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = border
		style.set_border_width_all(width)
		style.set_corner_radius_all(radius)
		styles[id] = style
	return styles[id]

func box(rect: Rect2, fill: Color, border: Color, radius: int = 10, width: int = 2) -> void:
	draw_style_box(cabinet_style(fill, border, radius, width), rect)

## 竖向渐变带：一次多边形，两个颜色，用来做环境光和压暗。
func band(rect: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))

func ink(message: String, at: Vector2, points: int, shade: Color = CREAM, width: float = -1, centered: bool = false) -> void:
	draw_string(app.ui_theme.default_font, at, message,
		HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT, width, points + font_size_bonus, shade)

func _draw() -> void:
	draw_count += 1
	if app == null or activity().is_empty():
		return
	box(Rect2(Vector2.ZERO, Vector2(CANVAS)).grow(-CABINET_INSET), BARK, Color("3f3028"), CABINET_RADIUS)
	box(Rect2(9, 9, 662, 533), GREEN, Color("b68b5c"), 17)
	box(Rect2(17, 52, 646, 41), BED, Color("52735b"))
	ink(Rules.NAMES[activity().kind], Vector2(25, 37), 23)
	if fruit and preview_enabled:
		var hint := "调试样本 F1–F8 / Shift+F1–F8 / F9 回放"
		if not fruit_preview.is_empty():
			hint = "调试样本 · %s" % str(fruit_preview.get("sample_name", "上次真实回合"))
		ink(hint, Vector2(286, 38), 12, MINT)
	_draw_chassis()
	if fruit:
		draw_fruit()
	else:
		draw_reels()

## 机台外壳：木框高光、黄铜包边、四角铆钉和顶部环境光。
## 只加材质与光线，不加任何玩法或提示，读数优先级不变。
func _draw_chassis() -> void:
	var inner := Rect2(9, 9, 662, 533)
	band(Rect2(inner.position.x + 12, inner.position.y + 10, inner.size.x - 24, 126),
		Color(1.0, .84, .58, .10), Color(1.0, .84, .58, 0.0))
	band(Rect2(inner.position.x + 12, inner.end.y - 138, inner.size.x - 24, 128),
		Color(0, 0, 0, 0.0), Color(0, 0, 0, .20))
	# 黄铜条：外层亮、内层暗，像一条压进木头里的金属线。
	box(inner.grow(-1), Color.TRANSPARENT, Color("c9a24a", .34), 16, 1)
	box(inner.grow(-4), Color.TRANSPARENT, Color("33241a", .22), 14, 1)
	# 木框受光：顶边一条暖高光，底边一条暗边。
	draw_line(Vector2(34, 3.5), Vector2(CANVAS.x - 34, 3.5), Color(1.0, .90, .74, .22), 1.6, true)
	draw_line(Vector2(34, CANVAS.y - 4.5), Vector2(CANVAS.x - 34, CANVAS.y - 4.5), Color(.18, .11, .07, .32), 1.8, true)
	# 木纹：三条极淡的年轮线，只做质感，不参与任何状态变化。
	for grain in range(3):
		var y := 3.0 + grain * 2.6
		draw_polyline(PackedVector2Array([
			Vector2(70 + grain * 26, y), Vector2(300, y + 1.2), Vector2(520, y + .4), Vector2(610 - grain * 18, y + 1.6)]),
			Color(.35, .20, .10, .16), 1.0, true)
	# 灯区凹槽：上沿压暗、下沿提亮，读作嵌进木头的内腔。
	draw_line(Vector2(30, 113.5), Vector2(651, 113.5), Color(0, 0, 0, .38), 2.0, true)
	draw_line(Vector2(30, 404.5), Vector2(651, 404.5), Color(1.0, .92, .76, .12), 1.6, true)
	for corner in [Vector2(23, 23), Vector2(657, 23), Vector2(657, 528), Vector2(23, 528)]:
		draw_circle(corner + Vector2(0, 1.5), 4.2, Color(0, 0, 0, .24), true, -1, true)
		draw_circle(corner, 3.7, Color("b98d43"), true, -1, true)
		draw_circle(corner - Vector2(1.1, 1.2), 1.5, Color("f0d79a"), true, -1, true)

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
	ink("投入  %d %s" % [a.stake, currency()], Vector2(25, 427), 17, CREAM, 285, true)
	ink("左键加押 · 右键减押", Vector2(25, 445), 12, MINT, 285, true)
	var result := ""
	var detail := ""
	var hint := "按有效连线数派彩"
	var won := false
	if motion == "spin":
		result = "转轮转动中…"
	elif a.spun or preview:
		var paid := preview_paid if preview else int(a.paid)
		var round_stake := (int(Rules.schedule.stakes[0]) if preview else int(a.round_stake))
		var net := paid - round_stake
		# 收益决定语气：只有真正赚到才用金色，中奖但净亏仍然是亏损。
		won = net > 0
		result = RewardText.net_title(net, currency())
		detail = RewardText.net_detail(paid, round_stake, available_amount(), currency())
		hint = "连成 %d 线" % reel_lines.size() if not reel_lines.is_empty() else "本轮未连线"
		if preview:
			hint = tr("调试样本   ·   %s") % hint
	var short_of_coins: bool = motion.is_empty() and not preview and available_amount() < a.stake
	if short_of_coins:
		hint = "%s不足" % currency() if not a.spun else hint
	box(Rect2(223, 58, 428, 29), WARNING_FILL if short_of_coins else Color("594322") if won else BED,
		WARNING_RIM if short_of_coins else GOLD if won else Color("52735b"), 6)
	ink(hint, Vector2(231, 78), 14, CREAM if short_of_coins or won else MINT, 306, true)
	if not result.is_empty():
		box(Rect2(24, 455, 630, 84), Color("594322") if won else BED, GOLD if won else Color("52735b"))
		if not reel_win.active:
			ink(result, Vector2(28, 483), 24 if won else 19, GOLD if won else CREAM, 622, true)
			if not detail.is_empty():
				ink(detail, Vector2(28, 507), 13, MINT, 622, true)

static func trim_portrait(portrait: Texture2D) -> Texture2D:
	if trimmed_portraits.has(portrait):
		return trimmed_portraits[portrait]
	var sheet := portrait
	var frame := Rect2i(Vector2i.ZERO, Vector2i(portrait.get_size()))
	if portrait is AtlasTexture:
		sheet = portrait.atlas
		frame = Rect2i(portrait.region)
	var image := sheet.get_image()
	if image == null or image.is_empty() or not frame.has_area():
		trimmed_portraits[portrait] = portrait
		return portrait
	var visible := image.get_region(frame).get_used_rect()
	if not visible.has_area():
		trimmed_portraits[portrait] = portrait
		return portrait
	# Use the visible part of the original texture without changing the source resource.
	var trimmed := AtlasTexture.new()
	trimmed.atlas = sheet
	trimmed.region = Rect2(visible.position + frame.position, visible.size)
	trimmed.filter_clip = true
	trimmed_portraits[portrait] = trimmed
	return trimmed

static func fitted_portrait(portrait: Texture2D, center: Vector2, extent: float) -> Rect2:
	var size := portrait.get_size()
	var fitted := size * (extent / maxf(size.x, size.y))
	return Rect2(center - fitted * .5, fitted)

func draw_fruit() -> void:
	var a := fruit_round()
	var highlighted := highlight()
	var shown_lamps := revealed_gift_lamps()
	var flash := draw_flash_strength()
	var chase := award_chase(a)
	var bets := a.staked as Array if motion == "spin" else a.repeat_bets as Array
	ink("左键加押 · 右键减少 · %s" % stake_hint, Vector2(222, 67), 12, MINT)
	box(Rect2(18, 112, 645, 294), BED, Color("9c8050"), 14)
	var shake := Vector2.ZERO
	var strike := elapsed + (fruit_win.time if fruit_win.active else 0.0) - SPIN_TIME
	if a.gifts.is_empty() and fruit_grade >= 3 and (motion == "spin" or fruit_win.active):
		shake.x = sin(strike * 95.0) * 2.6 * FruitWinEffect.envelope(strike, .115)
	draw_set_transform(shake)
	for i in range(Rules.TRACK.size()):
		draw_lamp(a, i, highlighted, shown_lamps, flash, chase, bets)
	if Rules.is_continuous_award(a):
		draw_train_couplings(a, shown_lamps)
	elif not a.special.is_empty() and chase.x >= 0:
		draw_special_chase_light(a)
	SlotPanel.draw(self)
	draw_set_transform(Vector2.ZERO)
	# 底部操作台：一体压铸的凹面板，投入键与开始键都坐在上面。
	box(Rect2(16, 407, 648, 133), Color("1c332b"), Color("4d6b53"), 14)
	draw_line(Vector2(30, 408.5), Vector2(650, 408.5), Color(0, 0, 0, .34), 2.0, true)
	draw_line(Vector2(30, 538.5), Vector2(650, 538.5), Color(1.0, .92, .76, .10), 1.4, true)
	var due := Rules.bet_total(a.repeat_bets)
	var total := Rules.bet_total(bets)
	var summary := "待投入 %d %s" % [total, currency()]
	var short_of_coins := motion.is_empty() and due > available_amount()
	if motion == "spin":
		summary = "本轮投入 %d %s" % [total, currency()]
	elif due > 0:
		summary = "下轮投入 %d %s" % [due, currency()]
	if short_of_coins:
		summary = "差 %d %s · 右键减少投入" % [due - available_amount(), currency()]
		box(Rect2(215, 70, 436, 20), WARNING_FILL, WARNING_RIM, 6)
	ink(summary, Vector2(222, 86), 13, CREAM if short_of_coins else GOLD)
	draw_bet_keys(a, bets, due)

## 灯格四种状态：未点亮 / 主跑灯 / 余辉 / 已确认派奖。
## 光只加在灯格内部和边缘，不加在全屏遮罩上，主灯与结果始终最亮。
func draw_lamp(a: Dictionary, index: int, highlighted: int, shown_lamps: Array, flash: float,
		chase: Vector2i, bets: Array) -> void:
	var tile: Array = Rules.TRACK[index]
	var spot := LAMP_ORIGIN + lamp_position(index) * LAMP_STEP
	var flashing: bool = index == a.stop and flash >= 0.0
	var head: bool = index == highlighted and not flashing
	var prize: bool = index in shown_lamps
	var parked: bool = elapsed >= SPIN_TIME and index == a.stop and not flashing
	var locked := prize or parked or (head and motion != "spin")
	var bet: int = 0 if tile[0] == Rules.REPLAY else bets[tile[0]]
	var frame: Array = LAMP_FRAMES[tile[1]] if tile[0] in [Rules.REPLAY, 0] else []
	var tile_rect := Rect2(spot, LAMP_SIZE)
	var lamp_age := fruit_lamp_hit_age(a, index)
	var impact_grade := maxi(fruit_grade, 2) if not a.gifts.is_empty() else fruit_grade
	var zero_award := prize and fruit_award(a.gifts.find(index)) == 0
	var continuous := Rules.is_continuous_award(a)
	if zero_award:
		impact_grade = 0
	var zoom := FruitWinEffect.hit_scale(lamp_age, impact_grade)
	tile_rect = Rect2(tile_rect.get_center() - LAMP_SIZE * zoom * .5, LAMP_SIZE * zoom)
	var hit_flash := FruitWinEffect.envelope(lamp_age, FruitWinEffect.HIT_TIME) if impact_grade > 0 else 0.0
	var power: float = fruit_win.lamp_power(index)
	var direction := -1 if chase.y < 0 else 1
	var behind := posmod((chase.x - index) * direction, Rules.TRACK.size())
	var chase_light := 1.0 - .18 * behind if chase.x >= 0 and behind <= absi(chase.y) else 0.0
	var trail := lamp_trail(index, highlighted)
	var glow: float = maxf(maxf(power, hit_flash), maxf(chase_light, trail))
	var dim := 0.0
	if not head and not locked and not flashing and (
			(motion == "spin" and elapsed >= SPIN_TIME and not a.gifts.is_empty()) or fruit_win.active and fruit_grade >= 2):
		dim = .30 * (1.0 - glow)
		if fruit_win.active:
			dim *= fruit_win.finish_fade()
	# 未点亮：奶油玻璃，保留角色与倍率可读性，只是整体压低。
	var surface := Color("f7e7c4") if bet > 0 else Color("ecd9b4")
	var rim := Color("b58746") if bet > 0 else Color("a99868")
	if not frame.is_empty():
		surface = surface.lerp(frame[0], .22)
	if locked:
		surface = Color("f4d79c")
		rim = GOLD
	if prize and continuous:
		surface = Color("c9e3c8")
		rim = Color("6ca398")
	if zero_award:
		surface = Color("ccd1c0")
		rim = Color("8d9b8e")
	if head or chase_light > .02:
		if not zero_award:
			surface = Color("8be3c6") if prize and continuous else Color("ffc94f")
			rim = Color("e5fff0") if prize and continuous else Color("fff8cc")
	if trail > 0.0 and not head:
		# 余辉：比主灯暗一档的暖色，只染边与底色，不盖住格子内容。
		surface = surface.lerp(Color("ffae40"), trail * .84)
		rim = rim.lerp(Color("ffd98a"), trail)
	surface = surface.darkened(dim).lerp(FruitWinEffect.WarmWhite, maxf(hit_flash * .55, glow * .62))
	rim = rim.darkened(dim).lerp(FruitWinEffect.Gold, maxf(glow, .0))
	if not zero_award and (head or chase_light > .5) and (motion == "spin" or fruit_win.active):
		draw_circle(tile_rect.get_center(), LAMP_SIZE.x * .56, Color(Color("ffcf6e"), .15), true, -1, true)
	box(tile_rect, surface, rim, 7)
	# 玻璃厚度：上沿一道冷反光，下沿一道内阴影。
	draw_line(tile_rect.position + Vector2(9, 1.6), Vector2(tile_rect.end.x - 9, tile_rect.position.y + 1.6),
		Color(1, 1, 1, .30 + .12 * glow), 1.4, true)
	draw_line(Vector2(tile_rect.position.x + 9, tile_rect.end.y - 1.6), Vector2(tile_rect.end.x - 9, tile_rect.end.y - 1.6),
		Color(0, 0, 0, .16), 1.2, true)
	var portrait := replay_portrait if tile[0] == Rules.REPLAY else portraits[tile[0]]
	var extent := SMALL_ICON_SIZE if tile[1] == (int(Rules.schedule.fruit.large_lamp_min) - 1) else LARGE_ICON_SIZE
	var shade := Color.WHITE.darkened(dim)
	draw_texture_rect(portrait, fitted_portrait(portrait, tile_rect.get_center(), extent * zoom), false, shade)
	var light := Color("778b82") if zero_award else Color("fffde6") if head or locked else Color("81624a").lerp(Color("ffd08a"), trail)
	light = light.lerp(FruitWinEffect.WarmWhite, maxf(power, hit_flash))
	var bulb := tile_rect.position + Vector2(tile_rect.size.x - 11, 10)
	draw_circle(bulb, 6.0 if head or prize else 3.5 + maxf(trail, power) * 2.0, light, true, -1, true)
	if not frame.is_empty():
		draw_lamp_frame(tile_rect, frame, head or locked)
		if tile[0] == Rules.REPLAY:
			var p := spot + Vector2(12, 17)
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -6), p + Vector2(4, 0), p + Vector2(0, 6), p + Vector2(-4, 0)]), frame[2])
	if flashing:
		draw_flash_style.bg_color = Color("1b332d", .34).lerp(Color("fff0a0", .65), flash)
		draw_style_box(draw_flash_style, tile_rect)
	if head or prize:
		var lip := Color("899e94") if zero_award else Color("65c3a9") if prize and continuous else Color("fff0a4")
		draw_rect(tile_rect.grow(-3), lip, false, 3.0, true)
		draw_rect(tile_rect.grow(-6), lip.lightened(.55), false, 1.0, true)
	elif locked:
		var lock_alpha := fruit_win.finish_fade() if fruit_win.active else 1.0
		draw_rect(tile_rect.grow(-3), Color(FruitWinEffect.WarmWhite, .9 * lock_alpha), false, 1.6, true)
	if hit_flash > 0.0 and impact_grade >= 2:
		var ring := tile_rect.grow(lerpf(2.0, 8.0, 1.0 - hit_flash))
		draw_rect(ring, Color(FruitWinEffect.Gold, hit_flash * .75), false, 1.8, true)
	if chase_light > 0.0:
		var lead := behind == 0
		draw_rect(tile_rect.grow(-3), Color(FruitWinEffect.WarmWhite, chase_light), false, 3.5 if lead else 2.0, true)
		if lead:
			draw_circle(bulb, 6.0, FruitWinEffect.WarmWhite, true, -1, true)
	if trail > 0.0 and not head:
		draw_line(Vector2(tile_rect.position.x + 10, tile_rect.end.y - 5),
			Vector2(tile_rect.end.x - 10, tile_rect.end.y - 5), Color("ffb74f", .66 * trail), 2.5, true)
	if celebration_age >= 0.0:
		draw_celebration_bulb(bulb, index, light)

func draw_celebration_bulb(bulb: Vector2, index: int, original: Color) -> void:
	var age := celebration_age
	var reduced: bool = app.model.state.settings.reduced_motion
	var phase := float(index) + (0.0 if reduced else age * 3.1)
	var hue := floori(phase) % BULB_COLORS.size()
	var color: Color = BULB_COLORS[hue].lerp(BULB_COLORS[(hue + 1) % BULB_COLORS.size()], fposmod(phase, 1.0))
	var pulse := .6 if reduced else .81 + .19 * cos(TAU * (age * .8 - float(index) / 24.0))
	var strength := celebration_strength() * pulse
	draw_circle(bulb, 8.0, Color(color, strength * .19), true, -1, true)
	draw_circle(bulb, 6.0, Color(color, strength * .34), true, -1, true)
	draw_circle(bulb, 4.4, original.lerp(color, strength), true, -1, true)

## The route includes the draw cell as the starting point, including a full lap back to it.
func draw_train_couplings(a: Dictionary, shown_lamps: Array) -> void:
	if motion == "spin" and elapsed < awards_at:
		return
	var first := lamp_center(a.stop)
	for lamp in shown_lamps:
		var second := lamp_center(lamp)
		var direction := (second - first).normalized()
		var trim := maxf(0.0, absf(direction.dot(LAMP_SIZE)) * .5 - 2.0)
		draw_line(first + direction * trim, second - direction * trim, Color("6b4526"), 7.0, true)
		draw_line(first + direction * trim, second - direction * trim, Color("7fc1a9"), 3.4, true)
		draw_circle(first.lerp(second, .5), 3.2, Color("ffe0a2"), true, -1, true)
		first = second
	var flight := flight_index()
	if flight < 0:
		return
	var target := lamp_center(a.gifts[flight])
	var direction := (target - first).normalized()
	var trim := maxf(0.0, absf(direction.dot(LAMP_SIZE)) * .5 - 2.0)
	var source := first + direction * trim
	var timing := award_times[flight]
	var progress := clampf(inverse_lerp(timing.x, timing.z, elapsed), 0.0, 1.0)
	draw_line(source, source.lerp(target - direction * trim, progress), Color("9ae5c5"), 3.4, true)

func draw_special_chase_light(a: Dictionary) -> void:
	var flight := flight_index()
	var route := award_route(a, flight)
	var timing := award_times[flight]
	var travel := award_distance(route, timing, elapsed)
	var first := route.x + floori(travel) * signi(route.y)
	var count := Rules.TRACK.size()
	var source := lamp_center(posmod(first, count))
	var target := lamp_center(posmod(first + signi(route.y), count))
	var bulb := source.lerp(target, fposmod(travel, 1.0)) + Vector2(28, -8)
	draw_circle(bulb, 9.0, Color("ffcf6e", .25), true, -1, true)
	draw_circle(bulb, 4.5, FruitWinEffect.WarmWhite, true, -1, true)

## 底部投入区：实体按键。按下真的往下走，悬停抬亮，不可用时明显退灰。
func draw_bet_keys(a: Dictionary, bets: Array, due: int) -> void:
	var live := ready_to_act()
	for i in range(Rules.FRUIT_ACTORS.size()):
		var spot := bet_position(i)
		var on: bool = bets[i] > 0
		var pressed := held_index == i
		var hovered := hover_index == i and live
		var lift := 2.0 if pressed else -1.2 if hovered else 0.0
		var base := Rect2(spot, Vector2(75, 71))
		var face := Rect2(base.position + Vector2(0, lift), base.size)
		if lift < 0.0:
			box(Rect2(base.position + Vector2(0, 2.5), base.size), Color("16281f"), Color("24382c"), 10)
		var fill := Color("6d4f26") if pressed else Color("7a5a2c") if on else Color("2f4535")
		if hovered:
			fill = fill.lightened(.10)
		var edge := GOLD if on else Color("52735b")
		if hovered:
			edge = edge.lightened(.22)
		if not live:
			fill = fill.darkened(.35)
			edge = edge.darkened(.30)
		box(face, fill, edge, 10)
		draw_line(face.position + Vector2(10, 1.6), Vector2(face.end.x - 10, face.position.y + 1.6),
			Color(1, .93, .78, .18 if live else .08), 1.4, true)
		draw_line(Vector2(face.position.x + 10, face.end.y - 1.6), Vector2(face.end.x - 10, face.end.y - 1.6),
			Color(0, 0, 0, .22), 1.2, true)
		var shade := Color.WHITE if live else Color(.62, .66, .58)
		draw_texture_rect(portraits[i], fitted_portrait(portraits[i], spot + Vector2(0, lift) + Vector2(24, 26), 34.0), false, shade)
		var max_bet: bool = bets[i] == Rules.FRUIT_BET_MAX
		ink(str(bets[i]), spot + Vector2(34, 34) + Vector2(0, lift), 12 if max_bet else 14,
			GOLD if on and live else MINT if live else Color("8b9a84"), 39 if max_bet else 35, true)
		var label: String = Rules.FRUIT_LABELS[i]
		var label_size := 13 - font_size_bonus if label.length() >= 5 else 13
		ink(label, spot + Vector2(3, 60) + Vector2(0, lift), label_size,
			CREAM if live else Color("8b9a84"), 69, true)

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
	if flight < 0 or app.model.state.settings.reduced_motion or Rules.is_continuous_award(a):
		return Vector2i(-1, 0)
	var timing := award_times[flight]
	if elapsed < timing.y:
		return Vector2i(-1, 0)
	var route := award_route(a, flight)
	var step := floori(award_distance(route, timing, elapsed)) * signi(route.y)
	return Vector2i(posmod(route.x + step, Rules.TRACK.size()), mini(4, absi(step)) * signi(step))

## 单次派彩的角色飞入：从真实停下的灯格升到中央肖像位。
func draw_fruit_reveal(lamp: int, age: float, settled: bool) -> void:
	var tile: Array = Rules.TRACK[lamp]
	var portrait := replay_portrait if int(tile[0]) == Rules.REPLAY else portraits[int(tile[0])]
	var destination := Vector2(340, 220)
	if fruit_grade <= 1:
		draw_texture_rect(portrait, fitted_portrait(portrait, destination, 43.0), false)
		return
	var progress := 1.0 if settled else smoothstep(FruitWinEffect.REVEAL_START,
		FruitWinEffect.REVEAL_START + FruitWinEffect.REVEAL_TIME, age)
	var center := lamp_center(lamp).lerp(destination, progress)
	center.y -= sin(PI * progress) * 26.0
	var size_start := SMALL_ICON_SIZE if tile[1] == (int(Rules.schedule.fruit.large_lamp_min) - 1) else LARGE_ICON_SIZE
	# 肖像高度封顶：给标题和主数字留出各自的行，不互相压。
	var size_end: float = minf(FruitWinEffect.LEVELS[fruit_grade].portrait, 56.0)
	var extent := lerpf(size_start, size_end, progress) + 5.0 * FruitWinEffect.envelope(age - .46, .16)
	if age >= FruitWinEffect.REVEAL_START:
		draw_fruit_halo(destination, age - .45)
		draw_texture_rect(portrait, fitted_portrait(portrait, center, extent), false)

func draw_fruit_halo(center: Vector2, age: float) -> void:
	var flash := FruitWinEffect.envelope(age, .36)
	if flash <= 0.0:
		return
	draw_circle(center, 37.0, Color(GOLD, flash * .13), true, -1, true)
	for i in range(8):
		var direction := Vector2.from_angle(float(i) * TAU / 8.0)
		draw_line(center + direction * 33, center + direction * (42 + i % 3 * 3),
			Color(GOLD, flash * .67), 1.7, true)
