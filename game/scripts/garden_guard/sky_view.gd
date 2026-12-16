extends Control

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Progress = preload("res://scripts/garden_guard/sky_progress.gd")
const Battle = preload("res://scripts/garden_guard/sky_battle.gd")
const Audio = preload("res://scripts/garden_guard/sky_audio.gd")
const Art = preload("res://scripts/garden_guard/sky_art.gd")
const Tuning = preload("res://scripts/garden_guard/sky_tuning.gd")
const CANVAS := Progress.CANVAS
const CREAM := Color("fff0cd")
const GOLD := Color("f7c97e")
const MINT := Color("b4e7bb")
const PAGE_SIZE := 5
const PanelUI := preload("res://scripts/garden_guard/sky_choice_panel.gd")
const SKIP := Rect2(307, 587, 54, 22)
const LESSONS := {"S01": "移动鼠标或按方向键，飞机自动开火", "S02": "飞过去，接住强化！",
	"S03": "空格或右键放脉冲，蓄力后清弹", "S05": "看到预警，先移到安全处"}
var lesson_id := ""
var warning_seen := false
var chooser: PanelUI
var volume_panel: Control
var await_release := {}
var app: Node
var owner_view: Control
var controls: Control
var pause_button: Button
var super_button: Button
var art: Art
var cues := Audio.new()
var pointer := Vector2.INF
var held := {}
var page := 0
var selected := 1
var preview_clock := 0.0
var input_ready := false
var menu_level := 0
var menu_config := {}
var card_style := StyleBoxFlat.new()
var music_a: AudioStreamPlayer
var music_b: AudioStreamPlayer
var music_kind := ""
var music_mix := 0.0
var duck := 0.0
var boss_display := 1.0
var hull_display := 3.0
var energy_display := 0.0
var energy_glow := 0.0

func setup(controller: Node, companion: Control) -> void:
	app = controller
	owner_view = companion
	name = "RadishSky"
	size = Vector2(CANVAS)
	pivot_offset = size * .5
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art = Art.new(self, app.ui_theme.default_font)
	art.reduced = app.model.state.settings.reduced_motion
	card_style.bg_color = Color("28252bef")
	card_style.border_color = Color("bd925c")
	card_style.set_corner_radius_all(16)
	card_style.set_border_width_all(1)
	card_style.shadow_color = Color(.02, .03, .06, .55)
	card_style.shadow_size = 12
	card_style.shadow_offset = Vector2(0, 5)
	selected = int(activity().stage)
	@warning_ignore("integer_division")
	page = int((selected - 1) / PAGE_SIZE)
	music_a = AudioStreamPlayer.new()
	music_b = AudioStreamPlayer.new()
	for player in [music_a, music_b]:
		player.bus = app.audio.ARCADE_BUS
		player.volume_db = -80
		add_child(player)
	cues.prepare()
	# 两段循环在窗口打开时一次性烘焙，避免出航后第一秒卡帧。
	cues.music_stream("stage")
	cues.music_stream("boss")
	if app.model.camp_goals.sky_run != null:
		input_ready = not activity().paused
	owner_view.add_window_drag_region(self, Rect2(9, 7, 214, 49), false)
	owner_view.add_arcade_toolbar(self, 389, 17, 29)
	dress_sky_toolbar()
	volume_panel = get_node_or_null("ArcadeVolumeSettings")
	chooser = PanelUI.new(self, art.font)
	mouse_exited.connect(func(): pointer = Vector2.INF)
	get_window().focus_exited.connect(on_focus_left)
	build_controls()

func _exit_tree() -> void:
	for player in [music_a, music_b]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null

func activity() -> Dictionary:
	return app.model.state.camp.activity

func checkpoint() -> int:
	return Progress.next_stage(app.model.state.camp)

func build_controls() -> void:
	if is_instance_valid(controls):
		remove_child(controls)
		controls.queue_free()
	controls = Control.new()
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(controls)
	pause_button = null
	super_button = null
	var active := activity()
	match active.phase:
		"select":
			for index in range(PAGE_SIZE):
				var number := page * PAGE_SIZE + index + 1
				var title: String = Battle.Routes.TITLES[number - 1] if number <= 5 else ("大型目标" if number % 5 == 0 else "巡航航线")
				var caption := "%02d   %s" % [number, title]
				if number < checkpoint():
					caption += "   ·   已通关"
				elif number > checkpoint():
					caption += "   ·   未解锁"
				var button := action("SkyStage%d" % number, caption, Rect2(42, 218 + index * 47, 316, 39),
					choose.bind(number), number == selected)
				button.disabled = number > checkpoint()
				button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var previous := action("SkyPreviousPage", "‹", Rect2(42, 459, 42, 34), turn_page.bind(-1))
			var next := action("SkyNextPage", "›", Rect2(316, 459, 42, 34), turn_page.bind(1))
			previous.disabled = page == 0
			next.disabled = (page + 1) * PAGE_SIZE >= checkpoint()
			action("SkyLaunch", "出发", Rect2(42, 509, 316, 43), launch.bind(selected, {}), true)
		"flight":
			if app.model.camp_goals.sky_run == null:
				action("SkyLaunch", "出发", Rect2(92, 385, 216, 44), launch.bind(int(active.stage), active.loadout), true)
				action("SkySelect", "重选关卡", Rect2(92, 441, 216, 36), show_selection)
			else:
				pause_button = action("SkyPause", "Ⅱ", Rect2(227, 17, 36, 29), toggle_pause)
				pause_button.tooltip_text = "暂停 / 继续（P）"
				dress_sky_dark_key(pause_button)
				super_button = action("SkySuper", "脉冲", Rect2(282, 553, 80, 30), fire_super, true)
				super_button.tooltip_text = "丰收脉冲（空格 / 右键）"
				dress_sky_cta(super_button)
				var b: Battle = app.model.camp_goals.sky_run
				super_button.disabled = b.energy < 100 or b.blocked()
		"clear", "lost":
			var run: Battle = app.model.camp_goals.sky_run
			if run != null and run.phase == "death":
				return
			var won: bool = active.phase == "clear"
			build_report(active, won)
			action("SkyContinue", "下一关" if won else "重新出发", Rect2(59, 399, 282, 46),
				launch.bind(int(active.stage) + int(won), active.next_loadout if won else {}), true)
			var back := action("SkySelect", "返回选关", Rect2(59, 459, 282, 38), show_selection)
			dress_sky_dark_key(back)

func action(id: String, label: String, rect: Rect2, pressed: Callable, primary := false) -> Button:
	var button: Button = app.button(controls, label, rect, pressed)
	button.name = id
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 17 if rect.size.y >= 35 else 13)
	if primary and id in ["SkyLaunch", "SkyContinue"]:
		var ok := false
		for state in Kit.Journal.STATES:
			var base := Kit.Journal.style("btn_accent_" + state)
			if base != null:
				ok = true
				var copy := base.duplicate() as StyleBoxTexture
				copy.content_margin_left = 14
				copy.content_margin_right = 14
				button.add_theme_stylebox_override(state, copy)
		if ok:
			if button.has_theme_stylebox_override("pressed"):
				button.add_theme_stylebox_override("hover_pressed", button.get_theme_stylebox("pressed"))
			for slot in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				button.add_theme_color_override(slot, Color("3c2414"))
			button.add_theme_color_override("font_disabled_color", Color("8f7d68"))
			return button
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(9)
		style.set_border_width_all(1)
		style.content_margin_left = 14
		style.content_margin_right = 14
		style.bg_color = Color("e5a958") if primary else Color("344544")
		style.border_color = Color("ffd18a") if primary else Color("8b9b7e")
		if state == "hover":
			style.bg_color = style.bg_color.lightened(.19)
		elif state == "pressed":
			style.bg_color = style.bg_color.darkened(.17)
		elif state == "disabled":
			style.bg_color = Color("313637")
			style.border_color = Color("555b52")
		button.add_theme_stylebox_override(state, style)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Color("30242b") if primary else CREAM)
	button.add_theme_color_override("font_disabled_color", Color("a2a597"))
	return button

func dress_sky_toolbar() -> void:
	var row := get_node_or_null("ArcadeToolbar")
	if row == null:
		return
	for child in row.get_children():
		if child is Button:
			dress_sky_dark_key(child)

func dress_sky_dark_key(control: Button) -> void:
	control.set_meta("icon_ink", Color("f7dda4"))
	for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(8)
		style.set_border_width_all(1)
		style.bg_color = Color("2d2632")
		style.border_color = Color("c8a05c")
		if state == "hover":
			style.bg_color = Color("3d3444")
			style.border_color = Color("e8c47e")
		elif state == "pressed" or state == "hover_pressed":
			style.bg_color = Color("201b24")
			style.border_color = Color("b28a46")
		elif state == "disabled":
			style.bg_color = Color("28242b")
			style.border_color = Color("6b5d49")
		control.add_theme_stylebox_override(state, style)
	for slot in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		control.add_theme_color_override(slot, Color("f7dda4"))
	control.add_theme_color_override("font_disabled_color", Color("8f816a"))

func dress_sky_cta(control: Button) -> void:
	for state in ["normal", "hover", "pressed"]:
		var base := Kit.Journal.style("btn_cta_" + state)
		if base != null:
			var copy := base.duplicate() as StyleBoxTexture
			copy.content_margin_left = 10
			copy.content_margin_right = 10
			copy.content_margin_top = 2
			copy.content_margin_bottom = 4
			control.add_theme_stylebox_override(state, copy)
	var dis := StyleBoxFlat.new()
	dis.bg_color = Color("352e3a")
	dis.border_color = Color("736352")
	dis.set_border_width_all(1)
	dis.set_corner_radius_all(12)
	dis.content_margin_left = 10
	dis.content_margin_right = 10
	control.add_theme_stylebox_override("disabled", dis)
	if control.has_theme_stylebox_override("pressed"):
		control.add_theme_stylebox_override("hover_pressed", control.get_theme_stylebox("pressed"))
	for slot in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		control.add_theme_color_override(slot, Color("fffaf0"))
	control.add_theme_color_override("font_disabled_color", Color("a89c92"))

func choose(stage: int) -> void:
	selected = stage
	activity().stage = stage
	build_controls()

func turn_page(direction: int) -> void:
	page += direction
	@warning_ignore("integer_division")
	choose(page * PAGE_SIZE + 1)

func show_selection() -> void:
	clear_flight_input()
	lesson_id = ""
	activity().phase = "select"
	activity().stage = mini(checkpoint(), int(activity().stage))
	activity().loadout = {}
	activity().next_loadout = {}
	activity().score = 0
	activity().coins = 0
	app.model.camp_goals.sky_run = null
	selected = int(activity().stage)
	@warning_ignore("integer_division")
	page = int((selected - 1) / PAGE_SIZE)
	build_controls()
	app.commit("", "")

func launch(stage: int, gear: Dictionary) -> void:
	var active := activity()
	if app.save_failure or app.store.blocked or (active.phase == "flight" and app.model.camp_goals.sky_run != null):
		return
	if not Progress.select_stage(active, stage, checkpoint(), gear):
		return
	var run := Battle.new(stage, world_seed(), gear)
	# 新手在真实编队中练两次；之后第一张在机库选，只打断一次飞行。
	var introductory := stage == 1 and int(Progress.record(app.model.state.camp).cleared) == 0
	run.begin_cards(active.id, active.economy_attempt, introductory, true)
	app.model.camp_goals.sky_run = run
	chooser.reset()
	lesson_id = ""
	warning_seen = false
	await_release.clear()
	cues.prepare()
	# 重新出航时从头播放，避免上一局淡出的播放器被复用。
	for player in [music_a, music_b]:
		player.stop()
		player.stream = null
	music_kind = ""
	music_mix = 0.0
	pointer = Vector2.INF
	held.clear()
	input_ready = true
	boss_display = 1.0
	hull_display = float(Tuning.HULL_MAX)
	energy_display = 0.0
	build_controls()
	app.commit("", "")

func on_focus_left() -> void:
	# 窗外释放按键可能不会传回；重获焦点后仍由暂停和 echo 拦截旧输入。
	await_release.clear()
	clear_flight_input()
	lesson_id = ""
	input_ready = false
	var active := activity()
	if active.get("phase") == "flight" and app.model.camp_goals.sky_run != null:
		active.paused = true

func toggle_pause() -> void:
	var active := activity()
	if active.get("phase") != "flight" or app.model.camp_goals.sky_run == null:
		return
	active.paused = not active.paused
	input_ready = not active.paused
	clear_flight_input()

func fire_super() -> void:
	var active := activity()
	var run: Battle = app.model.camp_goals.sky_run
	if run == null or not input_ready or active.get("phase") != "flight" or gated(active) or run.blocked(): return
	if run.use_super() and run.cards != null and app.guide_enabled("sky"):
		app.guide_mark("S03")

func gated(active: Dictionary) -> bool:
	return active.get("paused", false) or app.modal_open or app.save_failure or app.store.blocked or app.minimized_to_tray

func clear_flight_input() -> void:
	held.clear()
	pointer = Vector2.INF
	if chooser != null: chooser.cancel()

func card_rect(index: int) -> Rect2:
	return PanelUI.rect(index)

func submit_choice(run: Battle, index: int, request: Array) -> void:
	var a := activity()
	if not input_ready or gated(a) or a.get("kind") != Progress.KIND or a.get("phase") != "flight" \
			or app.model.camp_goals.sky_run != run or request.size() != 4 \
			or request[0] != a.id or request[1] != a.economy_attempt \
			or index < 0 or index >= run.cards.offer.size() or run.cards.offer[index] != request[3]:
		return
	if run.choose_card(request[0], request[1], request[2], request[3]):
		if app.guide_enabled("sky"): app.guide_mark("S04")
		clear_flight_input()
		lesson_id = ""
		chooser.reset()
		queue_redraw()

func token_for(run: Battle, index: int) -> Array:
	return [run.cards.activity_id, run.cards.attempt, run.cards.picks.size() + 1, run.cards.offer[index]]

func pick_input(event: InputEvent, run: Battle) -> bool:
	var c := run.cards
	if not c.frozen(): return false
	if event is InputEventMouse:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if p.y <= 70: # 顶栏的暂停、音量与退出继续走真实按钮。
			if event is InputEventMouseButton: chooser.cancel()
			return false
		var i := chooser.hover(p, c.offer.size())
		if event is InputEventMouseMotion and i >= 0:
			chooser.focus = i
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if c.resume_left > 0:
				if event.pressed and not event.double_click and c.resume_left < .48:
					c.preview(1)
			elif event.pressed:
				chooser.down = i
				if i >= 0:
					chooser.focus = i
					chooser.token = token_for(run, i)
			else:
				if i >= 0 and i == chooser.down:
					submit_choice(run, i, chooser.token)
				chooser.cancel()
		return true
	if not event is InputEventKey: return false
	if not event.pressed or event.echo: return true
	var code: Key = event.keycode
	if code == KEY_ESCAPE or code == KEY_P:
		toggle_pause()
	elif c.resume_left > 0:
		if code == KEY_ENTER or code == KEY_KP_ENTER: c.preview(1)
	else:
		var i := -1
		if code in [KEY_UP, KEY_DOWN]:
			chooser.focus = posmod(chooser.focus + (1 if code == KEY_DOWN else -1), c.offer.size())
		elif code == KEY_ENTER or code == KEY_KP_ENTER:
			i = chooser.focus
		elif code >= KEY_1 and code <= KEY_3:
			i = code - KEY_1
		if i >= 0 and i < c.offer.size():
			submit_choice(run, i, token_for(run, i))
	return true

func _input(event: InputEvent) -> void:
	if app == null or not is_visible_in_tree() or not app.small_mode(): return
	var a := activity()
	if a.get("kind") != Progress.KIND: return
	var run: Battle = app.model.camp_goals.sky_run
	var flight: bool = a.get("phase") == "flight" and run != null
	if event is InputEventKey:
		if not event.pressed:
			await_release.erase(event.keycode)
			held.erase(event.keycode)
		elif event.echo or await_release.has(event.keycode):
			get_viewport().set_input_as_handled()
			return
		elif flight and event.keycode in [KEY_UP, KEY_DOWN, KEY_1, KEY_2, KEY_3, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			await_release[event.keycode] = true
	if app.modal_open or app.save_failure or app.store.blocked or app.minimized_to_tray: return
	if is_instance_valid(volume_panel) and volume_panel.is_visible_in_tree():
		clear_flight_input()
		return
	if event is InputEventKey and event.pressed and owner_view.arcade_volume_has_focus(): return
	if flight and a.paused:
		if event is InputEventKey and event.pressed and (event.keycode == KEY_P or (run.blocked() and event.keycode == KEY_ESCAPE)):
			toggle_pause()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			owner_view.exit_activity.call_deferred()
			get_viewport().set_input_as_handled()
		return
	if flight and run.cards != null and pick_input(event, run):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse and flight and not run.blocked():
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if event is InputEventMouseMotion:
			pointer = point if Battle.FIELD.has_point(point) else Vector2.INF
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_RIGHT and Battle.FIELD.has_point(point):
				fire_super()
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_LEFT and not lesson_id.is_empty() and SKIP.has_point(point):
				app.guide_skip("sky")
				lesson_id = ""
				get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed: return
	if flight and event.keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN]:
		held[event.keycode] = true
	elif flight and event.keycode == KEY_P:
		toggle_pause()
	elif flight and event.keycode == KEY_SPACE:
		fire_super()
	elif event.keycode == KEY_ESCAPE:
		owner_view.exit_activity.call_deferred()
	else:
		return
	get_viewport().set_input_as_handled()

func movement() -> Vector2:
	return Vector2(int(held.has(KEY_D) or held.has(KEY_RIGHT)) - int(held.has(KEY_A) or held.has(KEY_LEFT)),
		int(held.has(KEY_S) or held.has(KEY_DOWN)) - int(held.has(KEY_W) or held.has(KEY_UP)))

func world_seed() -> int:
	return int(app.model.state.camp.get("arcade_seed", 1))

func muted() -> bool:
	return app.audio == null or app.audio.playback_muted()

func set_music(kind: String) -> void:
	if kind == music_kind:
		return
	music_kind = kind
	if kind.is_empty():
		return
	var stream: AudioStreamWAV = cues.music_stream(kind)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = stream.data.size() / 2
	var next := music_b if music_a.playing else music_a
	next.stream = stream
	next.volume_db = -80
	next.play()

func step_music(dt: float, paused: bool) -> void:
	var target := 0.0
	if not music_kind.is_empty() and not paused and not muted():
		# 选关/待出发当菜单，音乐压低当背景，进飞行再抬起来。
		var live: Battle = app.model.camp_goals.sky_run
		target = .55 if live == null else (.50 if live.blocked() else 1.0)
	duck = maxf(0.0, duck - dt)
	music_mix = move_toward(music_mix, target, dt * (2.6 if target > music_mix else 4.5))
	var base: float = app.audio.volume * .30 if app.audio != null else .3
	var level := linear_to_db(maxf(.0001, base * music_mix * (.55 if duck > 0.0 else 1.0)))
	var active_player := music_b if music_b.playing else music_a
	var idle_player := music_a if active_player == music_b else music_b
	if active_player.playing:
		active_player.volume_db = move_toward(active_player.volume_db, level, dt * 90.0)
	if idle_player.playing:
		idle_player.volume_db = move_toward(idle_player.volume_db, -80.0, dt * 130.0)
		if idle_player.volume_db <= -79.0:
			idle_player.stop()
			idle_player.stream = null

func lesson(run: Battle, frozen: bool) -> void:
	lesson_id = ""
	if run.cards == null or frozen or not app.guide_enabled("sky") or run.phase not in ["waves", "boss"]: return
	var c := run.cards
	if c.moved and not app.guide_seen("S01"): app.guide_mark("S01")
	if c.collected > 0 and not app.guide_seen("S02"): app.guide_mark("S02")
	if run.pulse_serial > 0 and not app.guide_seen("S03"): app.guide_mark("S03")
	if not c.offer.is_empty():
		if not app.guide_seen("S04"): lesson_id = "S04"
		return
	if c.resume_left > 0: return
	if run.phase == "boss" and run.pending_skill >= 0:
		if not app.guide_seen("S05"):
			lesson_id = "S05"
			warning_seen = true
		return
	if warning_seen and not app.guide_seen("S05"): app.guide_mark("S05")
	if not run.lasers.is_empty() or run.banner_left > 0: return
	if run.energy >= 100 and run.pulse_age < 0 and not app.guide_seen("S03"):
		lesson_id = "S03"
	elif not run.drops.is_empty() and not app.guide_seen("S02"):
		lesson_id = "S02"
	elif run.phase == "waves" and not app.guide_seen("S01") and run.clock < 12:
		lesson_id = "S01"

func draw_course(run: Battle) -> void:
	var c := run.cards
	var show_guide: bool = app.guide_enabled("sky")
	var large: bool = app.model.state.settings.large_text
	if not c.offer.is_empty():
		chooser.draw(c, large, show_guide and lesson_id == "S04")
		return
	if c.resume_left > 0:
		var p := run.player
		var y := 120.0 if p.y > 270 else 442.0
		draw_arc(p, 31.0, -.5 * PI, -.5 * PI + TAU * c.resume_left / c.RETURN_TIME, 54, MINT, 2.4, true)
		var opacity := 1.0 if art.reduced else clampf(c.resume_left / .16, 0, 1)
		var heading := "准备起飞" if run.clock <= 0 else "准备继续"
		art.title(heading + "   ·   " + c.combo_name(), Vector2(200,y), 18 if large else 16, Color(CREAM, opacity), true)
		art.title("点击或按 Enter 继续", Vector2(200,y+24), 14, Color(MINT, opacity), true)
		return
	var note := ""
	var teaching: bool = show_guide and LESSONS.has(lesson_id)
	var collision_notice := run.notice_left > 0 and run.notice.begins_with("机体相撞")
	if collision_notice and run.pending_skill < 0 and run.lasers.is_empty():
		note = run.notice
		teaching = false
	elif teaching:
		note = LESSONS[lesson_id]
	elif run.phase == "waves" and run.lasers.is_empty():
		note = c.goal(run.clock)
		if not note.is_empty():
			var icon := {"squad": "◇", "elite": "⌖", "dodge": "↝"}
			note = str(icon.get(c.event_kind, "◇")) + "  " + note
	if note.is_empty() and run.notice_left > 0 and run.pending_skill < 0:
		note = run.notice
	if note.is_empty() and not c.picks.is_empty() and run.phase in ["waves", "boss"]:
		note = "本关 · " + c.combo_name()
	if not note.is_empty():
		draw_rect(Rect2(10,587,355,22),Color("152732"))
		chooser.text(note, Vector2(158 if teaching else 187,597), 15 if large else 13, CREAM if teaching else MINT, true)
		if teaching:
			draw_style_box(chooser.keycap, SKIP)
			chooser.text("跳过",SKIP.get_center(),13,GOLD,true)

func _process(dt: float) -> void:
	if not is_instance_valid(app) or not app.small_mode() or app.minimized_to_tray or not is_visible_in_tree():
		return
	var active := activity()
	if active.get("kind") != Progress.KIND:
		return
	preview_clock += minf(dt, .05)
	var run: Battle = app.model.camp_goals.sky_run
	if active.phase == "flight" and run != null:
		var frozen := gated(active)
		if frozen: clear_flight_input()
		if run.blocked():
			if not frozen and run.cards.resume_left > 0: run.cards.preview(minf(dt,.1))
		elif run.phase not in ["won", "lost"] and not frozen:
			var rate := 1.0
			if run.phase == "crash":
				rate = .62
			var before := run.economy_seconds
			run.advance(dt * rate, movement(), pointer)
			if run.blocked():
				clear_flight_input()
				chooser.reset()
			if app.economy_dev != null:
				app.economy_dev.tick(Progress.KIND, run.economy_seconds - before, app.economy_production_frame, false)
		lesson(run, frozen)
		if run.phase in ["death", "won", "lost"]:
			if (not app.save_failure and not app.store.blocked
					and Progress.settle(app.model, run.phase != "lost", run.score, run.loadout(),
						run.economy_credit, int(run.economy_seconds * 1000.0))):
				if run.cards != null and app.guide_enabled("sky"): app.guide_mark("sky.done")
				build_controls()
				app.commit("", "")
				# Only this just-settled sortie has its own persistent coin readout.
				if int(active.coins) > 0:
					app.dismiss_resource_floats()
		if is_instance_valid(pause_button):
			pause_button.text = "▶" if active.paused else "Ⅱ"
		if is_instance_valid(super_button):
			super_button.disabled = run.energy < 100 or frozen or run.blocked() or run.phase not in ["waves", "boss", "entry"]
	elif active.phase == "clear" and run != null and run.phase == "death":
		run.advance(dt * (.68 if not art.reduced else 1.0), Vector2.ZERO, Vector2.INF)
		if run.phase == "won":
			build_controls()
	if run != null:
		if run.phase in ["entry", "boss", "death"]:
			set_music("boss")
		elif run.phase in ["waves"]:
			set_music("stage")
		var loud := false
		for cue in run.sounds:
			if cue in ["final", "boss_boom", "super", "win", "lose"]:
				loud = true
				break
		cues.play(run.sounds, app.audio, preview_clock, run.combo,
			active.paused or app.modal_open or muted())
		if loud:
			duck = .38
	else:
		# 菜单界面也留一段低音量航线音乐，避免点进小游戏像没开声音。
		set_music("stage")
	step_music(dt, active.paused or app.modal_open)
	if run != null:
		hull_display = move_toward(hull_display, float(run.hull), dt * 8.0)
		energy_display = move_toward(energy_display, float(run.energy), dt * 140.0)
		boss_display = move_toward(boss_display, run.boss_hp / maxf(1.0, run.boss_max), dt * 3.6)
		if run.energy >= 100:
			energy_glow = minf(1.0, energy_glow + dt * 2.4)
		else:
			energy_glow = maxf(0.0, energy_glow - dt * 4.0)
	var shaking: bool = (run != null and (active.phase == "flight" or run.phase in ["death", "crash"])
		and not art.reduced and not active.paused and not run.blocked())
	rotation = sin(preview_clock * 69) * run.shake * .0012 if shaking else 0.0
	queue_redraw()

func _draw() -> void:
	if art == null:
		return
	var active := activity()
	if active.get("kind") != Progress.KIND:
		return
	var run: Battle = app.model.camp_goals.sky_run
	var number := int(active.stage)
	if run == null and number != menu_level:
		menu_level = number
		menu_config = Battle.Routes.stage(number, world_seed())
	var config := run.config if run != null else menu_config
	var live: bool = run != null and (active.phase == "flight" or run.phase in ["death", "crash"])
	art.scene(int(config.theme), run.clock if run != null else preview_clock)
	if live:
		art.combat(run)
		draw_flight(run, active.paused)
	else:
		draw_menu(active, config)
	draw_header(number, run.score if live else 0, live)

func draw_header(number: int, score: int, live: bool) -> void:
	draw_rect(Rect2(6, 6, 388, 64), Color("251f26"))
	draw_rect(Rect2(6, 67, 388, 2), Color("a88357"))
	art.title(Progress.TITLE, Vector2(20, 36), 24, CREAM)
	art.title("第 %d 关  ·  %06d" % [number, score] if live else "田园航线", Vector2(21, 56), 12, GOLD)

func draw_menu(active: Dictionary, config: Dictionary) -> void:
	draw_rect(Battle.FIELD, Color(.10, .12, .14, .43))
	if active.phase == "select":
		var shape := Rect2(27, 120, 346, 449)
		card(shape)
		art.title("选择航线", Vector2(200, 153), 27, CREAM, true)
		var record := Progress.record(app.model.state.camp)
		art.title("最高 %06d   ·   已通关 %d" % [int(record.best_score), int(record.cleared)], Vector2(200, 182), 13, MINT, true)
		art.title("鼠标移动 / 方向键   ·   空格释放脉冲", Vector2(200, 204), 11, CREAM, true)
		art.title("%d / %d" % [page + 1, ceili(float(checkpoint()) / PAGE_SIZE)], Vector2(200, 481), 13, GOLD, true)
		return
	if active.phase in ["clear", "lost"]:
		return
	var title: String = Battle.Routes.TITLES[int(active.stage) - 1] if active.stage <= 5 else Battle.Routes.TITLES[config.theme]
	card(Rect2(39, 194, 322, 310))
	art.ship("ship_00", Vector2(200, 253), Vector2(64, 68), 0.0)
	art.title(title, Vector2(200, 316), 30, CREAM, true)
	art.title("方向键 / WASD / 鼠标移动", Vector2(200, 345), 15, CREAM, true)
	art.title("自动射击   ·   3 点耐久   ·   空格释放脉冲", Vector2(200, 367), 12, MINT, true)

# One static instrument face per result. No draw callback changes the activity or wallet.
func build_report(active: Dictionary, won: bool) -> void:
	var plate := Control.new()
	plate.name = "SkyReport"
	plate.size = Vector2(CANVAS)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.add_child(plate)
	plate.draw.connect(draw_report_face.bind(plate, won))

	var stage := int(active.stage)
	var major := stage % 5 == 0
	var route := "大型目标" if major else "巡航航线"
	if stage <= Battle.Routes.TITLES.size():
		route = Battle.Routes.TITLES[stage - 1]
	if won and major:
		route = "大型目标已击毁"
	var note := "下一关保留武器强化" if won else "重新出发时，武器将恢复初始状态"
	var run: Battle = app.model.camp_goals.sky_run
	if run != null and run.cards != null and not run.cards.picks.is_empty() and is_same(active, activity()):
		var brief := run.cards.report_line(run)
		if not brief.is_empty():
			note = "本关 · " + brief
	var coins: int = app.model.Economy.presented_amount(active, "coins")
	report_text(plate, "Outcome", "航线已守住" if won else "航线失守", Rect2(98, 178, 204, 46),
		29, Color("422619") if won else Color("712d26"))
	report_text(plate, "Stage", "第 %d 关   ·   %s" % [stage, route], Rect2(52, 230, 296, 26), 16, CREAM)
	report_text(plate, "ScoreTitle", "本关得分", Rect2(94, 266, 72, 40), 16, Color("c1d5ce"))
	report_text(plate, "Score", app.model.Economy.format(int(active.score)), Rect2(170, 266, 158, 40),
		27, Color("e4fcf5"), HORIZONTAL_ALIGNMENT_RIGHT)
	report_text(plate, "CoinsTitle", "获得金币", Rect2(94, 311, 72, 40), 16, Color("f1d4a7"))
	report_text(plate, "Coins", "+" + app.model.Economy.format(coins), Rect2(170, 311, 158, 40),
		27, Kit.COIN_LIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	report_text(plate, "Equipment", note, Rect2(51, 360, 298, 30), 15, MINT if won else Color("f2c5b4"))

func report_text(parent: Control, id: String, text: String, bounds: Rect2, px: int, ink: Color,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var label := Label.new()
	label.name = id
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var face := Kit.font(art.font, .55) if px > 20 else art.font
	while px > 12 and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > bounds.size.x:
		px -= 1
	label.add_theme_font_override("font", face)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", ink)
	label.position = bounds.position
	label.size = bounds.size
	parent.add_child(label)

func draw_report_face(plate: Control, won: bool) -> void:
	var center := Vector2(200, 136)
	var accent := Color("88dcc0") if won else Color("e5a087")
	var rim := Color("d9aa6c")
	var plane := Art.new(plate, art.font)
	plate.draw_style_box(Kit.paper(Color("664736"), Color("322322"), 20, 2, 12), Rect2(31, 115, 338, 412))
	plate.draw_style_box(Kit.paper(Color("1f2e39"), rim, 16, 2), Rect2(35, 118, 330, 404))
	plate.draw_style_box(Kit.outline(Color("755844"), 12, 1), Rect2(40, 123, 320, 394))
	for at in [Vector2(51, 134), Vector2(349, 134), Vector2(51, 506), Vector2(349, 506)]:
		plate.draw_circle(at, 3.5, Color("956944"), true, -1, true)
		plate.draw_circle(at + Vector2(0, -1), 2.5, rim, true, -1, true)
		plate.draw_line(at - Vector2(1, 1), at + Vector2(1, 1), Color("654331"), 1, true)
	# Wing bars converge on the same dial, brass on clear, muted steel on return.
	plane.glow(center, 100, Color(accent, .22))
	for side in [-1, 1]:
		for i in range(3):
			var start := center + Vector2(side * 39, i * 9 - 5)
			var end := center + Vector2(side * (103 - 15 * i), i * 9 - 5)
			var edge := end - Vector2(side * 7, -6)
			plate.draw_colored_polygon(PackedVector2Array([start, end, edge, start + Vector2(0, 6)]),
				Color("bd8651") if won else Color("78888c"))
			plate.draw_line(start, end, GOLD if won else Color("b8c6ca"), 1.5, true)
	plate.draw_circle(center, 48, Color("241f26"), true, -1, true)
	plate.draw_circle(center, 44, Color("163e43") if won else Color("49353a"), true, -1, true)
	plate.draw_arc(center, 45, 0, TAU, 80, rim, 2, true)
	plate.draw_arc(center, 31, 0, TAU, 64, Color(accent, .45), 1, true)
	for i in range(32):
		var ray := Vector2.from_angle(i * TAU / 32.0)
		plate.draw_line(center + ray * (34 if i % 4 == 0 else 39), center + ray * 42, accent, 1, true)
	plane.glow(center, 47, Color(accent, .52))
	plane.ship("ship_00", center, Vector2(72, 76), .08 if won else -.18)
	plate.draw_style_box(Kit.Journal.style("plaque_wood"), Rect2(83, 178, 234, 46))
	plate.draw_style_box(Kit.paper(Color("14232e"), Color("4a6264"), 10), Rect2(55, 262, 290, 93))
	plate.draw_line(Vector2(71, 308), Vector2(329, 308), Color("364852"))
	plate.draw_texture_rect(Kit.coin_icon(), Rect2(68, 320, 22, 22), false)
	var star := PackedVector2Array()
	for i in range(10):
		star.append(Vector2(79, 286) + Vector2.from_angle(i * TAU / 10.0 - PI / 2) * (11 if i % 2 == 0 else 5.5))
	plate.draw_colored_polygon(star, Color("8dd4c6"))

func card(rect: Rect2) -> void:
	draw_style_box(card_style, rect)

func draw_flight(run: Battle, paused: bool) -> void:
	draw_hud(run)
	if run.phase in ["boss", "death"]:
		draw_boss_bar(run)
	if run.banner_left > 0 and not run.banner.is_empty():
		draw_banner(run)
	if run.cards != null and not paused and run.phase in ["waves", "boss"]:
		draw_course(run)

	if paused:
		draw_rect(Battle.FIELD, Color(.11, .10, .15, .62))
		card(Rect2(66, 253, 268, 108))
		art.title("飞行暂停", Vector2(200, 302), 27, CREAM, true)
		art.title("按 P 或窗口右上角继续", Vector2(200, 331), 14, MINT, true)

func draw_boss_bar(run: Battle) -> void:
	var box := Rect2(44, 87, 312, 8)
	draw_rect(Rect2(36, 71, 328, 31), Color(.09, .07, .09, .52))
	draw_rect(Rect2(36, 100, 328, 1), Color(1, .78, .5, .25))
	art.title("%s" % Battle.Routes.BOSSES[run.config.boss], Vector2(44, 81), 11, Color("ffe6b6"))
	var pips := 3 if run.config.major else 2
	for index in range(pips):
		var at := Vector2(378 - float(pips - 1 - index) * 11.0, 79)
		draw_circle(at, 3.2, Color("ffd074") if index < run.boss_phase else Color("5d4a52"), true, -1, true)
	draw_rect(box, Color("3a2630"))
	var ratio := clampf(boss_display, 0.0, 1.0)
	var fill := box
	fill.size.x *= ratio
	var heat: Color = [Color("f2a35f"), Color("f0824f"), Color("e8624b")][run.boss_phase - 1]
	draw_rect(fill, heat)
	draw_rect(Rect2(box.position, Vector2(box.size.x * ratio, 2)), Color("ffd9a2"))
	for threshold in Tuning.boss_thresholds(bool(run.config.major)):
		var x := box.position.x + box.size.x * (1.0 - float(threshold))
		draw_line(Vector2(x, box.position.y - 1), Vector2(x, box.end.y + 1), Color("2a1c22"), 2)
	if run.boss_lock > 0:
		var t := 1.0 - run.boss_lock / Tuning.BOSS_PHASE_LOCK
		draw_rect(Rect2(box.position.x, box.position.y - 2, box.size.x * t, 1.6), Color(1, .9, .7, .8))

func draw_banner(run: Battle) -> void:
	var t := clampf(run.banner_left / maxf(.001, run.banner_max), 0.0, 1.0)
	var show := minf(1.0, (1.0 - t) * 6.0) * minf(1.0, t * 4.5)
	var y := 220 + (1.0 - show) * 10.0
	draw_rect(Rect2(14, y - 32, 372, 58), Color(.12, .07, .10, .84 * show))
	draw_rect(Rect2(14, y - 32, 372, 2), Color(1, .75, .42, .8 * show))
	draw_rect(Rect2(14, y + 24, 372, 2), Color(1, .75, .42, .8 * show))
	art.title(run.banner, Vector2(200, y + 6), 23, Color(1, .92, .72, show), true)

static func energy_pips(energy_value: float) -> int:
	return clampi(int(floor(energy_value / 20.0)), 0, 5)

func pulse_hud_state(run: Battle) -> Dictionary:
	return {
		"pips": energy_pips(float(run.energy)),
		"ready": run.energy >= 100,
		"bar_units": clampf(energy_display / 20.0, 0.0, 5.0),
	}

func draw_hud(run: Battle) -> void:
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color("28212be8")
	bar.border_color = Color("9c7c4c")
	bar.set_border_width_all(1)
	bar.set_corner_radius_all(11)
	bar.anti_aliasing = true
	draw_style_box(bar, Rect2(8, 549, 384, 38))
	for index in range(Tuning.HULL_MAX):
		var at := Vector2(30 + index * 22, 563)
		var alive: bool = float(index) < hull_display
		var pop: float = 1.0
		if index < run.hull and float(index) + 1.0 > hull_display:
			pop = 1.0 + (float(index) + 1.0 - hull_display) * .5
		var ink: Color = Color("f2a89c") if alive else Color("544752")
		if run.hurt_flash > .18 and index == run.hull:
			ink = Color("ff7f64")
		draw_set_transform(at, 0.0, Vector2(pop, pop))
		if alive:
			draw_colored_polygon(PackedVector2Array([Vector2(0, -7.5), Vector2(6.5, 0), Vector2(0, 7.5), Vector2(-6.5, 0)]),
				Color("ffdfd6"))
			draw_colored_polygon(PackedVector2Array([Vector2(0, -6.2), Vector2(5.4, 0), Vector2(0, 6.2), Vector2(-5.4, 0)]), ink)
		else:
			draw_polyline(PackedVector2Array([Vector2(0, -6.5), Vector2(5.6, 0), Vector2(0, 6.5), Vector2(-5.6, 0), Vector2(0, -6.5)]),
				ink, 1.5, true)
		draw_set_transform(Vector2.ZERO)
	art.title("耐久", Vector2(22, 583), 10, Color(.90, .86, .80, .85))
	var seg_x := 112.0
	var seg_y := 559.0
	var seg_w := 23.0
	var seg_gap := 4.0
	var seg_h := 9.0
	var filled_units := clampf(energy_display / 20.0, 0.0, 5.0)
	var ready_all := run.energy >= 100
	for index in range(5):
		var rect := Rect2(seg_x + index * (seg_w + seg_gap), seg_y, seg_w, seg_h)
		var frac := clampf(filled_units - float(index), 0.0, 1.0)
		var slot := StyleBoxFlat.new()
		slot.bg_color = Color("362f3e")
		slot.border_color = Color("998a7c") if frac <= 0.0 else (Color("f5cd82") if ready_all else Color("cbe4ed"))
		slot.set_border_width_all(1)
		slot.set_corner_radius_all(4)
		slot.anti_aliasing = true
		draw_style_box(slot, rect)
		if frac > 0.02:
			var fill_box := StyleBoxFlat.new()
			fill_box.bg_color = GOLD if ready_all else Color("98cde0")
			fill_box.set_corner_radius_all(3)
			fill_box.anti_aliasing = true
			draw_style_box(fill_box, Rect2(rect.position + Vector2(1, 1), Vector2((rect.size.x - 2.0) * frac, rect.size.y - 2.0)))
	var pips := energy_pips(float(run.energy))
	art.title("%d/5" % pips, Vector2(seg_x + 5.0 * (seg_w + seg_gap) + 2.0, 568), 11,
		GOLD if ready_all else Color(.88, .86, .84, .92))
	art.title("脉冲", Vector2(seg_x, 583), 10, Color(.90, .86, .80, .85))
	if ready_all:
		art.title("就绪", Vector2(seg_x + 36, 583), 10, GOLD)
	if is_instance_valid(super_button) and ready_all:
		draw_rect(Rect2(280, 551, 84, 34), Color(1, .84, .46, .35), false, 2)
