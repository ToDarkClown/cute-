extends Control
## The activity owns all gameplay. This view plays back its numbered effects.
const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const NoticeStyle = preload("res://scripts/garden_guard/s5_notice_style.gd")
const BubbleFeedback = preload("res://scripts/garden_guard/s5_bubble_feedback.gd")
const Rules = Arcade.Deluxe
const INK = Color("563a2c")
const SEED_COLORS = [Color("db594e"), Color("438747")]
const COLORS = [Color("ed9384"), Color("9ac47d"), Color("92bcd5"), Color("caa1d5")]
const FIELDS = {
	"play_bubble": Color("e8eed6"), "play_marble": Color("e1ead6"),
	"play_pea": Color("eef0d2"), "play_ball": Color("f3e6ce"),
	"play_pinball": Color("dcebe2")
}
const TIPS = {
	"play_marble": "同色三连，珠链收拢后可继续连锁",
	"play_pea": "鼠标移动 · 左键切换红绿 · 连对 5 颗触发狂暴",
	"play_ball": "用挡板边缘改变反弹角度，接住道具",
	"play_pinball": "Enter 发球 · A / D 翻板 · 点亮四盏花灯提升倍率"
}
const ORIGIN = Vector2(240, 330)
const CONTROL_ROW := Vector2(342, 29)
const BUBBLE_CONTROL_ROW := Vector2(352, 34)
var app: Node
var owner_view: Control
var status: Label
var score_label: Label
var detail: Label
var footer: Label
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

func setup(controller: Node, parent_view: Control) -> void:
	app = controller
	owner_view = parent_view
	size = Vector2(480, 400)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var a: Dictionary = activity()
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
	var row := BUBBLE_CONTROL_ROW if a.kind == "play_bubble" else CONTROL_ROW
	if a.kind == "play_pinball":
		var left := button("左挡 A", 12, 84, func(): pass)
		var right := button("右挡 D", 101, 84, func(): pass)
		left.button_down.connect(func(): left_held = true; tap_flipper(true))
		left.button_up.connect(func(): left_held = false)
		right.button_down.connect(func(): right_held = true; tap_flipper(false))
		right.button_up.connect(func(): right_held = false)
		action = button("发球 ⏎", 190, 83, activate)
	elif a.kind == "play_ball":
		action = button("发球 Enter", 12, 113, activate)
	elif a.kind in ["play_bubble", "play_marble"]:
		button("换色 X", 12, 92, swap_color, row)
		button("发射 Enter", 111, 113, activate, row)
	owner_view.add_arcade_toolbar(self, 468, row.x, row.y)
	get_window().focus_exited.connect(func():
		left_held = false
		right_held = false)
	if a.kind == "play_bubble":
		var guide: Label = app.label(self, "同色三连可消除\n掉落泡泡得双倍分", Vector2(148, 6), 12)
		guide.name = "BubbleGuide"
		guide.size.x = 150
		guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		guide.add_theme_color_override("font_color", Color("6d5647"))
		bubble_feedback = BubbleFeedback.new()
		bubble_feedback.add_theme_font_size_override("font_size", 17 if app.model.state.settings.large_text else 15)
		add_child(bubble_feedback)
	else:
		footer = app.label(self, "", Vector2(12, 375), 12)
		footer.name = "ArcadeFooter"
		footer.size = Vector2(456, 21)
	refresh_hud(a)

func button(title: String, x: float, width: float, handler: Callable, row: Vector2 = CONTROL_ROW) -> Button:
	var control: Button = app.button(self, title, Rect2(x, row.x, width, row.y), handler)
	control.add_theme_font_size_override("font_size", 13)
	control.focus_mode = Control.FOCUS_NONE
	return control

func activity() -> Dictionary:
	return app.model.state.camp.activity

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

func swap_color() -> void:
	var a := activity()
	if not a.is_empty():
		Rules.input(a, Vector2(a.aim[0], a.aim[1]), false, true)

func _gui_input(event: InputEvent) -> void:
	var a := activity()
	if a.is_empty() or app.modal_open:
		return
	if event is InputEventMouseMotion:
		Rules.input(a, event.position)
	elif event is InputEventMouseButton and event.pressed and Rect2(12, 57, 456, 280).has_point(event.position):
		if event.button_index == MOUSE_BUTTON_RIGHT and a.kind in ["play_bubble", "play_marble"]:
			swap_color()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			fire(event.position)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or app.modal_open:
		return
	var a := activity()
	if a.is_empty():
		return
	if a.kind != "play_pea" and event.keycode in [KEY_ENTER, KEY_Z] and not event.echo:
		activate()
	elif a.kind == "play_pinball" and event.keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
		if not event.echo:
			tap_flipper(event.keycode in [KEY_A, KEY_LEFT])
	elif event.keycode == KEY_X and a.kind in ["play_bubble", "play_marble"] and not event.echo:
		swap_color()
	elif event.keycode in [KEY_LEFT, KEY_RIGHT] and a.kind in ["play_bubble", "play_marble"]:
		Rules.input(a, Vector2(a.aim[0] + (-17 if event.keycode == KEY_LEFT else 17), a.aim[1]))
	else:
		return
	get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	var a := activity()
	if a.is_empty() or a.get("version") != 4:
		return
	var reduced: bool = app.model.state.settings.reduced_motion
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
		if app.small_mode() and a.kind == "play_pinball":
			if left_held or Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
				tap_flipper(true)
			if right_held or Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
				tap_flipper(false)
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
	var tier: Array = Arcade.GOALS[a.kind]
	var best: int = app.model.state.camp.get("arcade_best", {}).get(a.kind, 0)
	status.text = "第%d关   %d秒" % [a.stage, maxi(0, ceili(a.duration - a.elapsed))]
	if a.kind == "play_pea":
		var frenzy: float = a.get("frenzy_for", 0.0)
		status.text += ("   狂暴 %.1f秒 ×2" % frenzy) if frenzy > 0 else ("   连击 %d/%d" % [a.streak, Rules.SEED_STREAK_TARGET])
	elif a.kind in ["play_ball", "play_pinball"]:
		status.text += "   ♥ %d" % a.lives
	score_label.text = "%d 分" % a.score
	detail.text = "最高 %d   目标 %d / %d" % [best, tier[0], tier[1]]
	if bubble_feedback != null:
		bubble_feedback.show_feedback(a.feedback, a.feedback_for, app.model.state.settings.reduced_motion)
	else:
		var has_feedback: bool = a.feedback_for > 0 and not a.feedback.is_empty()
		NoticeStyle.arcade_footer(footer, a.kind, a.feedback if has_feedback else TIPS[a.kind], has_feedback)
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
	if app == null:
		return
	var a := activity()
	if a.is_empty() or a.get("version") != 4:
		return
	box("outer", Rect2(2, 2, 476, 396), Color("fff3db"))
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
		"play_pinball": draw_pinball(a)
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

func draw_pinball(a: Dictionary) -> void:
	var center := Vector2(240, 208)
	draw_circle(center, 91, Color("d0e1c5"), true, -1, true)
	for radius in [74.0, 91.0]:
		draw_arc(center, radius, 0, TAU, 72, Color("edecd4"), 2.5, true)
	for i in range(8):
		var leaf := Vector2.from_angle(TAU * i / 8.0) * 85
		draw_circle(center + leaf, 3.5, Color("9cb18c"), true, -1, true)

	draw_line(Vector2(423, 314), Vector2(423, 127), Color("b4c9a7"), 42, true)
	draw_line(Vector2(423, 314), Vector2(423, 127), Color("dbe5c8"), 32, true)
	for rail in Rules.PINBALL_RAILS:
		var path := PackedVector2Array(rail)
		draw_polyline(path, Color("84634e"), 7, true)
		draw_polyline(path, Color("d3ab7a"), 3, true)
	draw_line(Rules.SHOOTER_GATE[0], Rules.SHOOTER_GATE[1], Color("b49b78"), 2, true)
	for y in range(314, 330, 4):
		draw_line(Vector2(414, y), Vector2(432, y + 2), Color("8aa279"), 2, true)
	for i in range(Rules.LANTERNS.size()):
		var p: Vector2 = Rules.LANTERNS[i]
		if a.targets[i]:
			draw_circle(p, 16, Color("f5d789"), true, -1, true)
		draw_circle(p, 10, Color("e9a85c") if a.targets[i] else Color("b9c1a0"), true, -1, true)
		draw_arc(p, 10, 0, TAU, 24, Color("92725d"), 2, true)
		draw_circle(p - Vector2(2,2), 3, Color("fff5d6"), true, -1, true)
	for i in range(Rules.BUMPERS.size()):
		var p: Vector2 = Rules.BUMPERS[i]
		var tint: Color = COLORS[i]
		for petal in range(8):
			var delta := Vector2.from_angle(TAU * petal / 8.0) * 15
			draw_circle(p + delta, 9 + a.bumper_cd[i] * 15, tint, true, -1, true)
		draw_circle(p, 17, Color("fff0be"), true, -1, true)
		draw_arc(p, 17, 0, TAU, 32, Color("a38258"), 1.4, true)
		centered("+%d" % (10 * a.multiplier), p + Vector2(0, 4), 12)
	var angles: Array = a.get("flipper_angles", [.32,.32])
	for side in range(2):
		var pivot: Vector2 = Rules.PIVOTS[side]
		var tip := Rules.pinball_flipper_tip(side, angles[side])
		draw_line(pivot, tip, Color("547853"), 12, true)
		draw_line(pivot, tip, Color("98bb7c"), 6, true)
		draw_circle(pivot, 9, Color("547853"), true, -1, true)
		draw_circle(pivot, 4, Color("ead9a8"), true, -1, true)
	draw_arc(Vector2(240, 330), 17, PI, TAU, 24, Color("82bcab") if a.save_for > 0 else Color("a47963"), 3, true)
	steel(Vector2(a.ball[0], a.ball[1]))
	centered("×%d" % a.multiplier, Vector2(240, 260), 16)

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
