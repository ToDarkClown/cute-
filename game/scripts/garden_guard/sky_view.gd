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
	owner_view.add_window_drag_region(self, Rect2(9, 7, 244, 49), false)
	owner_view.add_arcade_toolbar(self, 389, 17, 29)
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
				pause_button = action("SkyPause", "Ⅱ", Rect2(309, 17, 35, 29), toggle_pause)
				pause_button.tooltip_text = "暂停 / 继续（P）"
				super_button = action("SkySuper", "脉冲", Rect2(295, 556, 82, 30), fire_super)
				super_button.tooltip_text = "丰收脉冲（空格 / 右键）"
		"clear", "lost":
			var run: Battle = app.model.camp_goals.sky_run
			if run != null and run.phase == "death":
				return
			var won: bool = active.phase == "clear"
			action("SkyContinue", "下一关" if won else "重新出发", Rect2(61, 390, 278, 46),
				launch.bind(int(active.stage) + int(won), active.next_loadout if won else {}), true)
			action("SkySelect", "返回选关", Rect2(61, 447, 278, 37), show_selection)

func action(id: String, label: String, rect: Rect2, pressed: Callable, primary := false) -> Button:
	var button: Button = app.button(controls, label, rect, pressed)
	button.name = id
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 17 if rect.size.y >= 35 else 13)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(8)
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

func choose(stage: int) -> void:
	selected = stage
	activity().stage = stage
	build_controls()

func turn_page(direction: int) -> void:
	page += direction
	@warning_ignore("integer_division")
	choose(page * PAGE_SIZE + 1)

func show_selection() -> void:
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
	app.model.camp_goals.sky_run = Battle.new(stage, world_seed(), gear)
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
	music_mix = 0.0
	boss_display = 1.0
	hull_display = float(Tuning.HULL_MAX)
	energy_display = 0.0
	build_controls()
	app.commit("", "")

func on_focus_left() -> void:
	held.clear()
	pointer = Vector2.INF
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
	pointer = Vector2.INF
	held.clear()

func fire_super() -> void:
	var active := activity()
	var run: Battle = app.model.camp_goals.sky_run
	if run != null and not active.paused and not app.modal_open and input_ready:
		run.use_super()

func _input(event: InputEvent) -> void:
	if app == null or not is_visible_in_tree() or app.modal_open or not app.small_mode():
		return
	if event is InputEventMouse and activity().get("phase") == "flight":
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if event is InputEventMouseMotion:
			pointer = point if Battle.FIELD.has_point(point) else Vector2.INF
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and Battle.FIELD.has_point(point):
			fire_super()
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or (event.pressed and owner_view.arcade_volume_has_focus()):
		return
	if event.keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN]:
		if event.pressed:
			held[event.keycode] = true
		else:
			held.erase(event.keycode)
		get_viewport().set_input_as_handled()
	elif event.pressed and not event.echo:
		if event.keycode == KEY_P:
			toggle_pause()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_SPACE and activity().get("phase") == "flight":
			fire_super()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			owner_view.exit_activity.call_deferred()
			get_viewport().set_input_as_handled()

func movement() -> Vector2:
	return Vector2(int(held.has(KEY_D) or held.has(KEY_RIGHT)) - int(held.has(KEY_A) or held.has(KEY_LEFT)),
		int(held.has(KEY_S) or held.has(KEY_DOWN)) - int(held.has(KEY_W) or held.has(KEY_UP)))

func world_seed() -> int:
	return int(app.model.state.camp.get("arcade_seed", 1))

func muted() -> bool:
	# camp_mute 是「桌边环境静音」，只关闭小院/桌宠的环境声，
	# 不能连带把玩家主动打开的小游戏一起变哑。
	return app.audio == null or app.audio.volume <= 0 or app.model.state.settings.volume <= 0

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
		target = .55 if app.model.camp_goals.sky_run == null else 1.0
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

func _process(dt: float) -> void:
	if not is_instance_valid(app) or not app.small_mode() or app.minimized_to_tray or not is_visible_in_tree():
		return
	var active := activity()
	if active.get("kind") != Progress.KIND:
		return
	preview_clock += minf(dt, .05)
	var run: Battle = app.model.camp_goals.sky_run
	if active.phase == "flight" and run != null:
		var frozen: bool = active.paused or app.modal_open or app.save_failure or app.store.blocked
		if run.phase not in ["won", "lost"] and not frozen:
			var rate := 1.0
			if run.phase == "crash":
				rate = .62
			var before := run.economy_seconds
			run.advance(dt * rate, movement(), pointer)
			if app.economy_dev != null:
				app.economy_dev.tick(Progress.KIND, run.economy_seconds - before, app.economy_production_frame, false)
		if run.phase in ["death", "won", "lost"]:
			if (not app.save_failure and not app.store.blocked
					and Progress.settle(app.model, run.phase != "lost", run.score, run.loadout(),
						run.economy_credit, int(run.economy_seconds * 1000.0))):
				build_controls()
				app.commit("", "")
		if is_instance_valid(pause_button):
			pause_button.text = "▶" if active.paused else "Ⅱ"
		if is_instance_valid(super_button):
			super_button.disabled = run.energy < 100 or active.paused or run.phase not in ["waves", "boss", "entry"]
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
		and not art.reduced and not active.paused)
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
		draw_menu(active, config, run)
	draw_header(number, run.score if live else 0, live)

func draw_header(number: int, score: int, live: bool) -> void:
	draw_rect(Rect2(6, 6, 388, 64), Color("251f26"))
	draw_rect(Rect2(6, 67, 388, 2), Color("a88357"))
	art.title(Progress.TITLE, Vector2(20, 36), 24, CREAM)
	art.title("第 %d 关  ·  %06d" % [number, score] if live else "田园航线", Vector2(21, 56), 12, GOLD)

func draw_menu(active: Dictionary, config: Dictionary, run: Battle) -> void:
	draw_rect(Battle.FIELD, Color(.10, .12, .14, .43))
	if active.phase == "select":
		var shape := Rect2(27, 120, 346, 449)
		card(shape)
		art.title("选择航线", Vector2(200, 153), 27, CREAM, true)
		var record := Progress.record(app.model.state.camp)
		art.title("最高 %06d   ·   已通关 %d" % [int(record.best_score), int(record.cleared)], Vector2(200, 182), 13, MINT, true)
		art.title("鼠标跟随 / 方向键或 WASD    空格 · 脉冲", Vector2(200, 204), 11, CREAM, true)
		art.title("%d / %d" % [page + 1, ceili(float(checkpoint()) / PAGE_SIZE)], Vector2(200, 481), 13, GOLD, true)
		return
	var title: String = Battle.Routes.TITLES[int(active.stage) - 1] if active.stage <= 5 else Battle.Routes.TITLES[config.theme]
	var won: bool = active.phase == "clear"
	var lost: bool = active.phase == "lost"
	card(Rect2(39, 194, 322, 310))
	art.ship("ship_00", Vector2(200, 253), Vector2(64, 68), .08 if won else 0.0)
	art.title("航线已守住" if won else "战机返航" if lost else title, Vector2(200, 316), 30, GOLD if won else CREAM, true)
	if won or lost:
		art.title("得分 %06d" % int(active.score), Vector2(102, 352), 17, MINT, true)
		art.title("获得金币 +%s" % app.model.Economy.format(app.model.Economy.presented_amount(active, "coins")),
			Vector2(264, 352), 17, Kit.COIN_LIGHT, true)
		if won:
			art.title("武器强化随下一次出航保留", Vector2(200, 376), 12, CREAM, true)
	else:
		art.title("方向键 / WASD / 鼠标移动", Vector2(200, 345), 15, CREAM, true)
		art.title("自动射击   ·   3 点耐久   ·   空格释放脉冲", Vector2(200, 367), 12, MINT, true)
	if run != null and won and run.config.major:
		art.title("大型目标已击毁", Vector2(200, 531), 15, GOLD, true)

func card(rect: Rect2) -> void:
	draw_style_box(card_style, rect)

func draw_flight(run: Battle, paused: bool) -> void:
	draw_hud(run)
	if run.phase in ["boss", "death"]:
		draw_boss_bar(run)
	if run.banner_left > 0 and not run.banner.is_empty():
		draw_banner(run)
	if run.notice_left > 0 and not run.notice.is_empty() and run.phase in ["waves", "boss"]:
		draw_toast(run)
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

func draw_toast(run: Battle) -> void:
	var t := clampf(run.notice_left / 1.1, 0.0, 1.0)
	var alpha := minf(1.0, t * 3.2)
	var at := Vector2(22, 528)
	draw_rect(Rect2(at.x - 8, at.y - 15, 168, 22), Color(.09, .11, .12, .62 * alpha))
	draw_circle(at + Vector2(0, -4), 4.0, Color(1, .86, .5, alpha), true, -1, true)
	art.title(run.notice, at, 12, Color(1, .93, .76, alpha))

func draw_hud(run: Battle) -> void:
	draw_rect(Rect2(8, 556, 384, 47), Color("251f26"))
	draw_rect(Rect2(18, 558, 364, 30), Color(.08, .07, .11, .88))
	for index in range(Tuning.HULL_MAX):
		var at := Vector2(36 + index * 22, 573)
		var alive: bool = float(index) < hull_display
		var pop: float = 1.0
		if index < run.hull and float(index) + 1.0 > hull_display:
			pop = 1.0 + (float(index) + 1.0 - hull_display) * .5
		var ink: Color = Color("ffcf82") if alive else Color("4e3d46")
		if run.hurt_flash > .18 and index == run.hull:
			ink = Color("ff8f6a")
		draw_set_transform(at, 0.0, Vector2(pop, pop))
		draw_colored_polygon(PackedVector2Array([Vector2(0, -8), Vector2(6, 2), Vector2(0, 8), Vector2(-6, 2)]), ink)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -4), Vector2(3, 2), Vector2(0, 5), Vector2(-3, 2)]),
			Color(.11, .09, .13) if alive else Color(.07, .06, .09))
		draw_set_transform(Vector2.ZERO)
	var meter := Rect2(122, 568, 132, 9)
	draw_rect(meter, Color("3c3746"))
	var fill := meter
	fill.size.x *= clampf(energy_display * .01, 0.0, 1.0)
	draw_rect(fill, MINT if run.energy < 100 else GOLD)
	for index in range(1, 5):
		var x := meter.position.x + meter.size.x * .2 * float(index)
		draw_line(Vector2(x, meter.position.y), Vector2(x, meter.end.y), Color(.13, .12, .16, .8), 1)
	if energy_glow > 0.0:
		var shine := fposmod(preview_clock * .6, 1.0)
		draw_rect(Rect2(meter.position.x + meter.size.x * shine, meter.position.y, 12, meter.size.y),
			Color(1, 1, .82, .28 * energy_glow))
		draw_rect(meter.grow(1.5), Color(1, .86, .48, .55 * energy_glow), false, 1)
	art.title("脉冲", Vector2(122, 588), 10, Color(.86, .92, .84, .8))
	if run.energy >= 100:
		art.title("就绪", Vector2(258, 588), 10, Color(1, .86, .48, .9), true)
	if is_instance_valid(super_button) and run.energy >= 100:
		draw_rect(Rect2(293, 554, 86, 34), Color(1, .84, .46, .35), false, 2)
