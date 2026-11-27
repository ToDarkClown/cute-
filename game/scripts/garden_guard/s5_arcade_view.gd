extends Control
## The activity owns all gameplay. This view plays back its numbered effects.
const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const GardenBubbleView = preload("res://scripts/garden_guard/s5_bubble_view.gd")
const GardenBubbleAudio = preload("res://scripts/garden_guard/s5_bubble_audio.gd")
const GardenBubble = Arcade.Deluxe.Bubble
const NoticeStyle = preload("res://scripts/garden_guard/s5_notice_style.gd")
const BubbleFeedback = preload("res://scripts/garden_guard/s5_bubble_feedback.gd")
const Rules = Arcade.Deluxe
const PinballView = preload("res://scripts/garden_guard/s5_pinball_view.gd")
const PinballAudio = preload("res://scripts/garden_guard/s5_pinball_audio.gd")
const BreakoutView = preload("res://scripts/garden_guard/breakout_view.gd")
const BreakoutAudio = preload("res://scripts/garden_guard/breakout_audio.gd")
const INK = Color("563a2c")
const SEED_COLORS = [Color("db594e"), Color("438747")]
const COLORS = [Color("ed9384"), Color("9ac47d"), Color("92bcd5"), Color("caa1d5")]
const FIELDS = {
	"play_bubble": Color("e8eed6"), "play_marble": Color("e1ead6"),
	"play_pea": Color("eef0d2"), "play_ball": Color("f3e6ce"),
	"play_pinball": Color("dcebe2")
}
const TIPS = {
	"play_marble": "同色三连可消除\n珠链收拢可再连锁",
	"play_pea": "鼠标移动 · 左键换色\n连对 5 颗，狂暴 ×2",
	"play_ball": "鼠标 / A D 移动 · 左键 / Enter 发球",
	"play_pinball": "长按蓄力\n松手发球\n点击台面\n也可击球"
}
const ORIGIN = Vector2(240, 330)
const CONTROL_ROW := Vector2(342, 29)
const BUBBLE_CONTROL_ROW := Vector2(352, 34)
var app: Node
var owner_view: Control
var bound_activity: Dictionary
var status: Label
var score_label: Label
var detail: Label
var streak_label: Label
var guide: Label
var bubble_feedback: BubbleFeedback
var action: Button
var seen_event := 0
var effects: Array = []
var bead_positions := {}
var trail: Array[Vector2] = []
var last_trail := Vector2.INF
var styles := {}
var clock := 0.0
var left_held := false
var right_held := false
var sound_after: Dictionary = {}
var pinball_view: PinballView
var pinball_audio: PinballAudio
var garden_bubble_view: GardenBubbleView
var garden_bubble_audio: GardenBubbleAudio
var bubble_swap: Button
var breakout_view: BreakoutView
var breakout_audio: BreakoutAudio
var breakout_keys := {}
var shown_score := 0.0
var charge_input := ""

func setup(controller: Node, parent_view: Control) -> void:
	app = controller
	owner_view = parent_view
	size = Vector2(480, 400)
	mouse_filter = Control.MOUSE_FILTER_STOP
	bound_activity = app.model.state.camp.activity
	var a := bound_activity
	if a.has("bubble"):
		setup_garden_bubble(a)
		return
	if a.kind == "play_ball" and a.has("breakout"):
		breakout_view = BreakoutView.new()
		breakout_view.configure(a, app.ui_theme.default_font, breakout_quote(a))
		add_child(breakout_view)
		breakout_audio = BreakoutAudio.new()
		breakout_audio.audio = app.audio
		add_child(breakout_audio)
		action = button("发球 Enter", 15, 94, activate, Vector2(349, 24))
		owner_view.add_arcade_toolbar(self, 461, 348, 24)
		setup_guide(Rect2(88, 47, 304, 19))
		get_window().focus_exited.connect(clear_breakout_keys)
		refresh_hud(a)
		return
	if a.kind == "play_pinball":
		Rules.Pinball.prepare(a)
		a.pinball.charging = false
		a.pinball.charge = 0.0
		shown_score = a.score
		pinball_view = PinballView.new()
		pinball_view.font = app.ui_theme.default_font
		add_child(pinball_view)
		pinball_view.refresh(a, 0.0, app.model.state.settings.reduced_motion)
		pinball_audio = PinballAudio.new()
		pinball_audio.audio = app.audio
		add_child(pinball_audio)
	seen_event = a.event_seq
	for key in ["outer", "field", "banner", "brick", "paddle"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(16 if key == "outer" else 7)
		style.set_border_width_all(2)
		style.border_color = Color("b28d6d")
		styles[key] = style
	app.label(self, Arcade.NAMES[a.kind], Vector2(17, 8), 19)
	status = app.label(self, "", Vector2(17, 33), 12)
	score_label = app.label(self, "", Vector2(251, 9), 19)
	score_label.size.x = 211
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	detail = app.label(self, "", Vector2(251, 34), 12)
	detail.size.x = 211
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if a.kind == "play_pea":
		streak_label = app.label(self, "", Vector2(332, 13), 11)
	var row := BUBBLE_CONTROL_ROW if a.kind == "play_bubble" else CONTROL_ROW
	if a.kind == "play_pinball":
		row = Vector2(348, 26)
		var left := button("左挡 A", 12, 84, func(): pass, row)
		var right := button("右挡 D", 101, 84, func(): pass, row)
		left.name = "LeftFlipper"
		right.name = "RightFlipper"
		left.button_down.connect(func(): left_held = true; tap_flipper(true))
		left.button_up.connect(func(): left_held = false; release_flipper(true))
		right.button_down.connect(func(): right_held = true; tap_flipper(false))
		right.button_up.connect(func(): right_held = false; release_flipper(false))
		action = button("按住蓄力", 190, 98, func(): pass, row)
		action.name = "Plunger"
		action.tooltip_text = "按住按钮或 Enter，松手发球"
		action.button_down.connect(charge_start.bind("button"))
		action.button_up.connect(charge_release.bind("button"))
	elif a.kind == "play_ball":
		action = button("发球 Enter", 12, 113, activate)
	elif a.kind in ["play_bubble", "play_marble"]:
		button("换色 X", 12, 92, swap_color, row)
		button("发射 Enter", 111, 113, activate, row)
	owner_view.add_arcade_toolbar(self, 440 if a.kind == "play_bubble" else 468, row.x, row.y)
	get_window().focus_exited.connect(func():
		left_held = false
		right_held = false
		release_flipper(true)
		release_flipper(false)
		cancel_charge())
	if a.kind == "play_bubble":
		guide = app.label(self, "同色三连可消除\n掉落泡泡得双倍分", Vector2(148, 6), 12)
		guide.name = "BubbleGuide"
		guide.size.x = 150
		guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		guide.add_theme_color_override("font_color", Color("6d5647"))
		bubble_feedback = BubbleFeedback.new()
		bubble_feedback.add_theme_font_size_override("font_size", 14 if app.model.state.settings.large_text else 12)
		add_child(bubble_feedback)
	elif a.kind == "play_pinball":
		setup_guide(Rect2(389, 192, 77, 96))
	else:
		setup_guide(Rect2(148, 5, 173, 47))
	refresh_hud(a)

func setup_garden_bubble(a: Dictionary) -> void:
	garden_bubble_view = GardenBubbleView.new()
	garden_bubble_view.configure(a, app.ui_theme.default_font, bubble_quote(a))
	garden_bubble_view.symbols = owner_view.get("bubble_symbols") == true
	garden_bubble_view.light_fx = owner_view.get("bubble_light_fx") == true
	add_child(garden_bubble_view)
	garden_bubble_audio = GardenBubbleAudio.new()
	garden_bubble_audio.service = app.audio
	add_child(garden_bubble_audio)
	var row := Vector2(356, 31)
	action = button("发射 · 空格", 27, 116, activate, row)
	dress_button(action, true, 14)
	var symbol_button := button("色弱符号", 152, 97, func(): pass, row)
	dress_button(symbol_button, false, 12)
	symbol_button.toggle_mode = true
	symbol_button.set_pressed_no_signal(garden_bubble_view.symbols)
	symbol_button.toggled.connect(func(enabled: bool):
		garden_bubble_view.symbols = enabled
		owner_view.bubble_symbols = enabled)
	var light_button := button("轻量特效", 257, 97, func(): pass, row)
	dress_button(light_button, false, 12)
	light_button.toggle_mode = true
	light_button.set_pressed_no_signal(garden_bubble_view.light_fx)
	light_button.toggled.connect(func(enabled: bool):
		garden_bubble_view.light_fx = enabled
		owner_view.bubble_light_fx = enabled)
	var hit: Rect2 = GardenBubbleView.NEXT_HIT
	bubble_swap = button("", hit.position.x, hit.size.x, swap_color, Vector2(hit.position.y, hit.size.y))
	bubble_swap.flat = true
	bubble_swap.tooltip_text = "交换当前和下一颗泡泡（X）"
	bubble_swap.accessibility_name = "交换泡泡"
	action.tooltip_text = "空格 / Enter / Z 发射，方向键移动瞄准"
	owner_view.add_arcade_toolbar(self, 452, row.x, row.y)

func dress_button(control: Button, primary: bool, font_size: int) -> void:
	# Primary action gets the warm accent; the optional toggles stay quiet.
	control.add_theme_font_size_override("font_size", font_size)
	var fill := Color("f6cb72") if primary else Color("f5e8cf")
	var edge := Color("9d7128") if primary else Color("d3bd97")
	var ink := Color("4e3310") if primary else Color("7d6a56")
	for kind in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		var shade := fill.lightened(.35)
		if kind == "normal":
			shade = fill
		elif kind == "pressed":
			shade = fill.darkened(.14)
		elif kind == "hover":
			shade = fill.darkened(.05)
		style.bg_color = shade
		style.border_color = edge
		style.set_border_width_all(2 if primary else 1)
		style.set_corner_radius_all(9)
		style.content_margin_left = 6
		style.content_margin_right = 6
		control.add_theme_stylebox_override(kind, style)
	for kind in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		control.add_theme_color_override(kind, ink)

func setup_guide(bounds: Rect2) -> void:
	guide = app.label(self, "", bounds.position, 11)
	guide.name = "ArcadeGuide"
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide.size = bounds.size

func button(title: String, x: float, width: float, handler: Callable, row: Vector2 = CONTROL_ROW) -> Button:
	var control: Button = app.button(self, title, Rect2(x, row.x, width, row.y), handler)
	control.add_theme_font_size_override("font_size", 13)
	control.focus_mode = Control.FOCUS_NONE
	return control

func activity() -> Dictionary:
	var current: Dictionary = app.model.state.camp.activity
	return bound_activity if is_same(current, bound_activity) else {}

func activate() -> void:
	var a := activity()
	if a.is_empty():
		return
	if a.kind in ["play_ball", "play_pinball"]:
		Rules.launch(a)
	else:
		fire(Vector2(a.aim[0], a.aim[1]))

func fire(p: Vector2) -> void:
	var a := activity()
	if not a.is_empty():
		Rules.input(a, p, true)

func tap_flipper(left: bool) -> void:
	var a := activity()
	if a.is_empty() or a.await_launch or a.paused or a.ended:
		return
	if left:
		a.left_for = .12
	else:
		a.right_for = .12

func release_flipper(left: bool) -> void:
	var a := activity()
	if not a.has("pinball"):
		return
	a["left_for" if left else "right_for"] = 0.0

func swap_color() -> void:
	var a := activity()
	if not a.is_empty():
		Rules.input(a, Vector2(a.aim[0], a.aim[1]), false, true)

func charge_start(source: String) -> void:
	var a := activity()
	if a.is_empty() or not a.await_launch or a.ready_for > 0 or a.paused or a.ended or not charge_input.is_empty():
		return
	charge_input = source
	a.pinball.charging = true
	a.pinball.charge = 0.0

func charge_release(source: String) -> void:
	if source != charge_input:
		return
	charge_input = ""
	var a := activity()
	if not a.is_empty() and a.has("pinball"):
		a.pinball.charging = false
		if not Rules.launch(a):
			a.pinball.charge = 0.0

func cancel_charge() -> void:
	if charge_input.is_empty():
		return
	charge_input = ""
	var a := activity()
	if not a.is_empty() and a.has("pinball"):
		a.pinball.charging = false
		a.pinball.charge = 0.0

func _gui_input(event: InputEvent) -> void:
	var a := activity()
	if a.is_empty() or app.modal_open:
		return
	if garden_bubble_view != null:
		if not app.small_mode() or not is_visible_in_tree():
			return
		if event is InputEventMouseMotion and GardenBubbleView.FIELD.has_point(event.position):
			GardenBubble.input(a, event.position, false, false)
		elif event is InputEventMouseButton and event.pressed and GardenBubbleView.FIELD.has_point(event.position):
			if event.button_index == MOUSE_BUTTON_LEFT:
				fire(event.position)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				swap_color()
		return
	if breakout_view != null:
		if event is InputEventMouseMotion:
			Rules.input(a, event.position)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
				and Rules.Breakout.FIELD.has_point(event.position):
			fire(event.position)
		return
	if pinball_view != null:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and Rect2(90, 54, 300, 294).has_point(event.position):
				if a.await_launch:
					charge_start("field")
				else:
					fire(event.position)
			elif not event.pressed:
				charge_release("field")
		return
	if event is InputEventMouseMotion:
		Rules.input(a, event.position)
	elif event is InputEventMouseButton and event.pressed and Rect2(12, 57, 456, 280).has_point(event.position):
		if event.button_index == MOUSE_BUTTON_RIGHT and a.kind in ["play_bubble", "play_marble"]:
			swap_color()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			fire(event.position)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if breakout_view != null and event.keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
		if event.pressed and not app.modal_open:
			breakout_keys[event.keycode] = true
		else:
			breakout_keys.erase(event.keycode)
		if not app.modal_open:
			get_viewport().set_input_as_handled()
		return
	if app.modal_open:
		return
	var a := activity()
	if a.is_empty():
		return
	if garden_bubble_view != null and (not app.small_mode() or not is_visible_in_tree()):
		return
	if garden_bubble_view != null and event.keycode == KEY_SPACE and event.pressed:
		if not event.echo:
			activate()
		get_viewport().set_input_as_handled()
		return
	if pinball_view != null and event.keycode in [KEY_ENTER, KEY_Z, KEY_SPACE]:
		if not event.echo:
			var key := str(event.keycode)
			if event.pressed:
				charge_start(key)
			else:
				charge_release(key)
		get_viewport().set_input_as_handled()
		return
	if pinball_view != null and event.keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
		if not event.echo:
			var left: bool = event.keycode in [KEY_A, KEY_LEFT]
			if event.pressed:
				tap_flipper(left)
			elif not (left_held if left else right_held):
				release_flipper(left)
		get_viewport().set_input_as_handled()
		return
	if not event.pressed:
		return
	if breakout_view != null and event.keycode == KEY_SPACE and not event.echo:
		activate()
	elif a.kind != "play_pea" and event.keycode in [KEY_ENTER, KEY_Z] and not event.echo:
		activate()
	elif event.keycode == KEY_X and a.kind in ["play_bubble", "play_marble"] and not event.echo:
		swap_color()
	elif event.keycode in [KEY_LEFT, KEY_RIGHT] and garden_bubble_view != null:
		var grid = GardenBubble.Grid
		var from := Vector2(a.aim[0], a.aim[1])
		var angle: float = Vector2.UP.angle_to(grid.direction(from))
		angle = clampf(angle + deg_to_rad(-3.0 if event.keycode == KEY_LEFT else 3.0), -grid.MAX_AIM, grid.MAX_AIM)
		Rules.input(a, grid.ORIGIN + Vector2.UP.rotated(angle) * 205)
	elif event.keycode in [KEY_LEFT, KEY_RIGHT] and a.kind in ["play_bubble", "play_marble"]:
		Rules.input(a, Vector2(a.aim[0] + (-17 if event.keycode == KEY_LEFT else 17), a.aim[1]))
	else:
		return
	get_viewport().set_input_as_handled()

func clear_breakout_keys() -> void:
	breakout_keys.clear()

func _physics_process(dt: float) -> void:
	if breakout_keys.is_empty() or app.modal_open or not app.small_mode():
		return
	var a := activity()
	if a.is_empty():
		return
	var axis := int(breakout_keys.has(KEY_RIGHT) or breakout_keys.has(KEY_D)) \
		- int(breakout_keys.has(KEY_LEFT) or breakout_keys.has(KEY_A))
	if axis != 0:
		Rules.input(a, Vector2(a.pet_x + axis * dt * 380.0, Rules.Breakout.PADDLE_Y))

func _get_tooltip(at_position: Vector2) -> String:
	return breakout_view.describe_tooltip(at_position) if breakout_view != null else ""

func bubble_quote(a: Dictionary) -> int:
	return app.model.Progress.ARCADE_COINS[GardenBubble.rank(a.bubble.credit)]

func breakout_quote(a: Dictionary) -> int:
	return app.model.Progress.ARCADE_COINS[Arcade.reward_rank(a.kind, a.score)]

func _process(dt: float) -> void:
	var a := activity()
	if a.is_empty() or a.get("version") != 4:
		return
	var reduced: bool = app.model.state.settings.reduced_motion
	if garden_bubble_view != null:
		garden_bubble_audio.set_muted(a.paused or app.modal_open or not app.small_mode() or app.minimized_to_tray or not is_visible_in_tree())
		garden_bubble_view.frame(a, dt, reduced, bubble_quote(a), garden_bubble_audio)
		action.disabled = not GardenBubble.can_play(a)
		bubble_swap.disabled = action.disabled
		return
	if breakout_view != null:
		breakout_view.refresh(dt, a, reduced, breakout_quote(a), breakout_audio)
		refresh_hud(a)
		return
	if pinball_view != null:
		if a.paused or app.modal_open:
			cancel_charge()
		elif app.small_mode() and not a.ended:
			if left_held or Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
				tap_flipper(true)
			if right_held or Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
				tap_flipper(false)
		pinball_audio.update(dt, a.pinball.multiball and not a.ended, a.paused or app.modal_open)
		if not a.paused:
			for event in a.events:
				if event.seq > seen_event:
					seen_event = event.seq
					pinball_view.event(event)
					pinball_audio.event(event)
		shown_score = a.score if reduced else move_toward(shown_score, a.score, dt * maxf(45.0, (a.score - shown_score) * 9))
		pinball_view.refresh(a, dt, reduced)
		refresh_hud(a)
		return
	if not a.paused:
		clock += dt
		for effect in effects:
			effect.age += dt
		effects = effects.filter(func(effect): return effect.age < effect.lifetime)
		for event in a.events:
			if event.seq <= seen_event:
				continue
			seen_event = event.seq
			play_effect(event, reduced)
		if a.kind == "play_marble":
			var next_positions := {}
			for i in range(a.chain.size()):
				var key: int = a.chain_ids[i]
				var target := Rules.path_point(a.progress - i * 30)
				next_positions[key] = target if reduced else Vector2(bead_positions.get(key, target)).lerp(target, minf(1, dt * 15))
			bead_positions = next_positions
		var moving := Input.get_axis("ui_left", "ui_right")
		if Input.is_physical_key_pressed(KEY_A):
			moving = -1
		elif Input.is_physical_key_pressed(KEY_D):
			moving = 1
		if app.small_mode() and a.kind in ["play_pea", "play_ball"] and moving != 0:
			Rules.input(a, Vector2(a.pet_x + moving * dt * 370, 300))
		var point := Vector2.INF
		if a.has("ball") and not a.await_launch:
			point = Vector2(a.ball[0], a.ball[1])
		elif not a.shot.is_empty():
			point = Vector2(a.shot.x, a.shot.y)
		if reduced or not point.is_finite():
			trail.clear()
			last_trail = Vector2.INF
		elif not last_trail.is_finite() or last_trail.distance_to(point) > 5:
			trail.append(point)
			last_trail = point
			if trail.size() > 9:
				trail.pop_front()
	refresh_hud(a)
	queue_redraw()

func refresh_hud(a: Dictionary) -> void:
	if breakout_view != null:
		var magnetic_hold: bool = a.breakout.balls.any(func(ball): return ball.hold > 0.0)
		var has_feedback: bool = a.feedback_for > 0.0 and not a.feedback.is_empty()
		var pickup: bool = breakout_view.pickup_until > breakout_view.clock and a.stage_wait <= 0.0
		var message: String = a.feedback if has_feedback else breakout_view.pickup_notice if pickup else TIPS["play_ball"]
		NoticeStyle.arcade_guide(guide, a.kind, message, has_feedback or pickup)
		action.disabled = (not a.await_launch and not magnetic_hold) or a.ready_for > 0 or a.stage_wait > 0 \
			or a.breakout.serve_in > 0 or a.ended or a.paused
		return
	var tier: Array = Arcade.GOALS[a.kind]
	var best: int = app.model.state.camp.get("arcade_best", {}).get(a.kind, 0)
	if pinball_view != null:
		status.text = "余 %d 球     ×%d" % [a.lives, a.multiplier]
		score_label.text = "%d 分" % roundi(shown_score)
		detail.text = "最高 %d" % best
		var message: String = TIPS[a.kind]
		if a.ended:
			message = "本局结束"
		elif a.pinball.charging:
			message = "对准绿刻度\n松手可获\n精准奖励"
		elif a.feedback_for > 0:
			message = a.feedback
		elif a.ready_for > 0:
			message = "准备发球"
		NoticeStyle.arcade_guide(guide, a.kind, message, a.feedback_for > 0 and not a.ended)
		action.disabled = not a.await_launch or a.ready_for > 0 or a.paused or a.ended
		return
	status.text = "第%d关   %d秒" % [a.stage, maxi(0, ceili(a.duration - a.elapsed))]
	if a.kind == "play_pea":
		var frenzy: float = a.get("frenzy_for", 0.0)
		streak_label.text = ("狂暴 %.1f秒" % frenzy) if frenzy > 0 else ("连击 %d/%d" % [a.streak, Rules.SEED_STREAK_TARGET])
	elif a.kind in ["play_ball", "play_pinball"]:
		status.text += "   ♥ %d" % a.lives
	score_label.text = "%d 分" % a.score
	detail.text = "最高 %d   目标 %d / %d" % [best, tier[0], tier[1]]
	if bubble_feedback != null:
		bubble_feedback.show_feedback(a.feedback, a.feedback_for, app.model.state.settings.reduced_motion)
		guide.visible = not bubble_feedback.visible
	else:
		var has_feedback: bool = a.feedback_for > 0 and not a.feedback.is_empty()
		var tip: String = "鼠标 / A D 移动\n左键 / Enter 发球" if a.kind == "play_ball" else TIPS[a.kind]
		NoticeStyle.arcade_guide(guide, a.kind, a.feedback if has_feedback else tip, has_feedback)
	if action != null:
		action.disabled = not a.await_launch or a.ready_for > 0 or a.paused or a.ended

func play_effect(event: Dictionary, reduced: bool) -> void:
	var lifetime := .42
	match event.kind:
		"score", "stage", "clear", "finish", "jackpot": lifetime = 1.0
		"fall": lifetime = .9
		"chain": lifetime = .42 + .15 * mini(4, event.value - 1)
		"descend": lifetime = .27
		"launch", "hurt": trail.clear()
	var sound: String = {
		"pop": "aid_pop", "chain": "spore_pop", "fall": "root_rustle",
		"clear": "wish_complete", "bumper": "bell_chime", "brick": "pod_snap",
		"catch": "s5_pet_play", "power": "wish_complete", "jackpot": "wish_complete",
		"launch": "order", "shoot": "click", "hurt": "dig_soft",
		"paddle": "pod_snap", "swap": "click", "target": "heal_blossom",
		"flipper": "pod_snap", "bounce": "click", "shield": "aid_pop",
		"finish": "wish_complete", "miss": "dig_soft"
	}.get(event.kind, "")
	if not sound.is_empty() and clock >= sound_after.get(sound, 0.0):
		sound_after[sound] = clock + .09
		app.audio.sound(sound)
	if reduced and event.kind not in ["score", "stage", "clear", "finish"]:
		return
	var effect := event.duplicate()
	effect.age = 0.0
	effect.lifetime = lifetime
	effects.append(effect)
	if effects.size() > 54:
		effects.pop_front()

func box(key: String, rect: Rect2, fill: Color) -> void:
	var style: StyleBoxFlat = styles[key]
	style.bg_color = fill
	draw_style_box(style, rect)

func copy(text: String, at: Vector2, font_size: int, ink: Color = INK) -> void:
	draw_string(app.ui_theme.default_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)

func centered(text: String, at: Vector2, font_size: int, ink: Color = INK) -> void:
	var width: float = app.ui_theme.default_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	copy(text, at - Vector2(width * .5, 0), font_size, ink)

func orb(p: Vector2, color: int, radius: float = 15, alpha: float = 1.0, stretch: float = 1.0) -> void:
	var tint: Color = COLORS[color]
	draw_set_transform(p, 0.0, Vector2(1.0, stretch))
	draw_circle(Vector2(0, 2), radius, Color(INK, .16 * alpha), true, -1, true)
	draw_circle(Vector2.ZERO, radius, Color(tint, alpha), true, -1, true)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 32, Color(INK, alpha), 1.4, true)
	draw_arc(Vector2.ZERO, radius - 3.3, 3.45, 5.35, 12, Color(1, 1, 1, .62 * alpha), 2, true)
	centered(str(color + 1), Vector2(0, 4), maxi(8, roundi(radius * .79)), Color(INK, alpha))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if app == null or breakout_view != null or garden_bubble_view != null:
		return
	var a := activity()
	if a.is_empty() or a.get("version") != 4:
		return
	box("outer", Rect2(2, 2, 476, 396), Color("fff3db"))
	if pinball_view != null:
		return
	box("field", Rect2(12, 55, 456, 284), FIELDS[a.kind])
	draw_field_trim(a.kind)
	draw_foliage()
	for i in range(trail.size()):
		var p := trail[i]
		draw_circle(p, 1.5 + i * .48, Color(.98, .98, .83, float(i + 1) / 24), true, -1, true)
	match a.kind:
		"play_bubble": draw_bubble_board(a)
		"play_marble": draw_marble_board(a)
		"play_pea": draw_seed_board(a)
		"play_ball": draw_brick_board(a)
	if a.kind in ["play_bubble", "play_marble"]:
		draw_shooter(a)
	for effect in effects:
		draw_effect(effect)
	if a.ended:
		banner("本局结束", "%d 分" % a.score)
	elif a.ready_for > 0:
		banner("准备好了吗", str(ceili(a.ready_for)))
	elif a.stage_wait > 0:
		banner("好极了！", "下一关即将开始")
	elif a.await_launch:
		banner("准备发球", "点击场地或按 Enter")

func draw_foliage() -> void:
	for i in range(18):
		var x := 21.0 + i * 26.0
		var y := 58.0 + 4.0 * sin(i * 1.9)
		draw_line(Vector2(x, y), Vector2(x + 11, y + 6), Color("a4aa7b"), 2, true)
		draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + 9, y - 4), Vector2(x + 12, y + 1), Vector2(x + 6, y + 5)]), Color("b6bf8d"))

func draw_field_trim(kind: String) -> void:
	var field: Color = FIELDS[kind]
	var pale := field.lightened(.27)
	var dark := field.darkened(.10)
	for row in range(5):
		for column in range(10):
			var p := Vector2(36 + column * 45 + (row % 2) * 8, 90 + row * 48)
			draw_circle(p, 1.5, dark, true, -1, true)
			draw_circle(p + Vector2(9, 11), 1, pale, true, -1, true)
	draw_line(Vector2(22, 333), Vector2(458, 333), pale, 2, true)
	if kind == "play_ball":
		for x in [25.0, 455.0]:
			draw_line(Vector2(x, 72), Vector2(x, 286), Color("d7ba8c"), 3, true)
			for y in [83.0, 181.0, 281.0]:
				draw_circle(Vector2(x, y), 3.2, Color("ad865e"), true, -1, true)

func draw_bubble_board(a: Dictionary) -> void:
	var descend := 0.0
	for effect in effects:
		if effect.kind == "descend":
			descend = 1.0 - smoothstep(0.0, effect.lifetime, effect.age)
	draw_dashed_line(Vector2(22, 286), Vector2(458, 286), Color("a76555"), 1.5, 6)
	copy("警戒线", Vector2(24, 306), 11)
	for b in a.grid:
		var even := -18.0 if b.row % 2 == 1 else 18.0
		orb(Rules.bubble_position(b) + (Vector2(even, -31) if b.row > 0 else Vector2(0, -22)) * descend, b.color)
	for i in range(4):
		draw_circle(Vector2(388 + i * 17, 307), 5, Color("c47c69") if i < a.misses else Color("e3cbae"), true, -1, true)
	copy("下压", Vector2(354, 311), 11)

func draw_marble_board(a: Dictionary) -> void:
	var path := PackedVector2Array(Rules.PATH)
	draw_polyline(path, Color("ab9f76"), 35, true)
	draw_polyline(path, Color("d8c693"), 30, true)
	draw_polyline(path, Color("eedbad"), 19, true)
	var finish: Vector2 = Rules.PATH[-1]
	draw_circle(finish, 20, Color("79564a"), true, -1, true)
	draw_circle(finish, 15, Color("41362f"), true, -1, true)
	draw_arc(finish, 21, 0, TAU, 32, Color("b58761"), 2, true)
	for i in range(a.chain.size() - 1, -1, -1):
		orb(bead_positions.get(a.chain_ids[i], Rules.path_point(a.progress - i * 30)), a.chain[i], 14)

func draw_shooter(a: Dictionary) -> void:
	if a.shot.is_empty() and not a.ended and not a.paused:
		var direction := (Vector2(a.aim[0], a.aim[1]) - ORIGIN).normalized()
		if direction.y > -.15:
			direction = Vector2(direction.x, -.15).normalized()
		var p := ORIGIN
		for i in range(48):
			p += direction * 7
			if p.x < 23 or p.x > 457:
				p.x = clampf(p.x, 23, 457)
				direction.x = -direction.x
			if p.y < (84 if a.kind == "play_bubble" else 58):
				break
			var hit := false
			if a.kind == "play_bubble":
				hit = a.grid.any(func(b): return Rules.bubble_position(b).distance_to(p) < 33)
			else:
				for index in range(a.chain.size()):
					if Rules.path_point(a.progress - index * 30).distance_to(p) < 29:
						hit = true
						break
			draw_circle(p, 3 if hit else 1.5, Color("76836b"))
			if hit:
				break
	var recoil := maxf(0.0, a.cooldown - .1) * 48
	draw_arc(ORIGIN + Vector2(0, recoil), 19, PI, TAU, 24, Color("ab795b"), 5, true)
	orb(ORIGIN + Vector2(0, recoil), a.color, 12)
	orb(Vector2(293, 328), a.next, 10)
	copy("下一颗", Vector2(309, 332), 11)
	if not a.shot.is_empty():
		orb(Vector2(a.shot.x, a.shot.y), a.shot.color, 14)

func draw_seed_board(a: Dictionary) -> void:
	draw_rect(Rect2(18, 298, 444, 34), Color("c4d099"))
	draw_dashed_line(Vector2(20, 300), Vector2(460, 300), Color("889368"), 1.5, 7)
	for seed in a.seeds:
		var p := Vector2(seed.x, seed.y)
		if seed.kind == 2 and a.get("frenzy_for", 0.0) > 0.0:
			draw_rainbow_seed(p)
		else:
			var color_id := int(seed.kind == 1)
			draw_circle(p, 10, INK, true, -1, true)
			draw_circle(p, 8, SEED_COLORS[color_id], true, -1, true)
			centered("绿" if color_id == 1 else "红", p + Vector2(0, 4), 11, Color.WHITE)
	var p := Vector2(a.pet_x, 300)
	var portrait: Texture2D = app.art.portrait(a.actor)
	if portrait:
		var jump := 0.0
		for effect in effects:
			if effect.kind == "catch":
				jump = 10.0 * sin(PI * clampf(effect.age / effect.lifetime, 0, 1))
		draw_texture_rect(portrait, Rect2(p + Vector2(-36, -60 - jump), Vector2(72, 72)), false)
	var frenzy: bool = a.get("frenzy_for", 0.0) > 0.0
	var color_id := int(a.color == 1)
	box("paddle", Rect2(p - Vector2(33, 1), Vector2(66, 21)), Color("814b92") if frenzy else SEED_COLORS[color_id])
	centered("×2" if frenzy else ("绿" if color_id == 1 else "红"), p + Vector2(0, 14), 13, Color.WHITE)

func draw_rainbow_seed(p: Vector2) -> void:
	draw_circle(p, 10, INK, true, -1, true)
	for i in range(COLORS.size()):
		draw_arc(p, 5.5, TAU * i / COLORS.size(), TAU * (i+1) / COLORS.size(), 8, COLORS[i], 6, true)
	draw_circle(p, 2, Color.WHITE, true, -1, true)

func draw_brick_board(a: Dictionary) -> void:
	for b in a.bricks:
		if b.hp <= 0:
			continue
		var p := Vector2(b.x, b.y)
		var tint: Color = COLORS[b.color]
		box("brick", Rect2(p, Vector2(54, 19)), tint.lerp(Color("fff1d5"), .19))
		draw_line(p + Vector2(8, 5), p + Vector2(43, 5), Color(tint.lightened(.45)), 2, true)
		if b.max_hp > 1:
			for i in range(b.hp):
				draw_circle(p + Vector2(22 + i * 6, 12), 2, INK)
	for item in a.powerups:
		var p := Vector2(item.x, item.y)
		orb(p, item.kind + 1, 11)
		centered(["宽", "慢", "盾"][item.kind], p + Vector2(0, 20), 10)
	var half := 57 if a.wide_for > 0 else 47 if a.easy else 37
	box("paddle", Rect2(a.pet_x - half, 306, half * 2, 12), Color("92ad72"))
	draw_line(Vector2(a.pet_x - half + 8, 309), Vector2(a.pet_x + half - 8, 309), Color("cad9a4"), 2, true)
	if a.shield > 0:
		draw_line(Vector2(22, 329), Vector2(458, 329), Color("81aaad"), 3, true)
	steel(Vector2(a.pet_x, 296) if a.await_launch else Vector2(a.ball[0], a.ball[1]))

func steel(p: Vector2) -> void:
	draw_circle(p + Vector2(2, 2), 8, Color("#4d433751"), true, -1, true)
	draw_circle(p, 8, Color("ddebe6"), true, -1, true)
	draw_arc(p, 8, 0, TAU, 24, Color("66544b"), 1.5, true)
	draw_circle(p - Vector2(2, 2), 2.4, Color("fff8e1"), true, -1, true)

func banner(title: String, sub: String) -> void:
	box("banner", Rect2(118, 154, 244, 70), Color("fff7df"))
	centered(title, Vector2(240, 180), 20)
	centered(sub, Vector2(240, 207), 13, Color("6d6148"))

func draw_effect(e: Dictionary) -> void:
	var p := Vector2(e.x, e.y)
	var age: float = e.age
	var t := clampf(age / e.lifetime, 0, 1)
	var tint: Color = COLORS[e.color]
	match e.kind:
		"pop", "chain":
			var delay := .15 * mini(4, int(e.value) - 1) if e.kind == "chain" else 0.0
			for b in e.balls:
				var bp := Vector2(b.x, b.y)
				var fade := clampf((age - delay) / .35, 0, 1)
				# Adapted scale and fade timing from Civax's MIT Bubble Shooter.
				orb(bp, b.color, 14 * lerpf(1, 1.5, 1 - pow(1 - fade, 3)), 1 - fade)
				sparks(bp, COLORS[b.color], fade, 6)
		"fall":
			for i in range(e.balls.size()):
				var b: Dictionary = e.balls[i]
				var fall := maxf(0.0, age - .09 - fmod(i * .03, .15))
				var q := Vector2(b.x + (i % 3 - 1) * 28 * fall, b.y + 315 * fall * fall)
				if q.y < 330:
					orb(q, b.color, 14, 1 - smoothstep(.48, .8, fall), 1 + minf(.18, fall * .35))
		"score":
			var q := Vector2(clampf(p.x, 41, 445), clampf(p.y - (1 - pow(1 - t, 2)) * 34, 78, 322))
			var alpha := 1 - smoothstep(.45, 1.0, t)
			var points := "%+d" % e.value
			centered(points, q + Vector2(0, 1), 16, Color(INK, alpha))
			centered(points, q, 16, Color(Color("ffd8ce") if e.value < 0 else Color("fff3b8"), alpha))
		"clear", "jackpot":
			for i in range(10):
				sparks(p + Vector2.from_angle(TAU * i / 10.0) * 52, COLORS[i % 4], t, 4)
		"brick", "bumper", "target", "catch", "power", "shield", "launch", "attach", "bounce", "paddle", "flipper", "hurt", "miss":
			if e.kind == "hurt" or e.kind == "miss":
				tint = Color("ce7b67")
			var radius := lerpf(6, 26, t)
			draw_arc(p, radius, 0, TAU, 24, Color(tint, (1 - t) * .85), 2, true)
			sparks(p, tint, t, 6 if e.kind in ["brick", "catch", "power", "bumper"] else 3)

func sparks(p: Vector2, tint: Color, t: float, count: int) -> void:
	for i in range(count):
		var direction := Vector2.from_angle(TAU * i / count + .36)
		var q := p + direction * (9 + 26 * t) + Vector2(0, 6 * t * t)
		if Rect2(18, 60, 444, 272).has_point(q):
			draw_line(q, q + direction * (6 * (1 - t)), Color(tint, 1 - t), 2, true)
