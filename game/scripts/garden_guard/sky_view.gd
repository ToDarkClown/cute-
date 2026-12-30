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
const PAGE_SIZE := 5
const PanelUI := preload("res://scripts/garden_guard/sky_choice_panel.gd")
const Cockpit := preload("res://scripts/garden_guard/sky_cockpit_ui.gd")
const Craft := preload("res://scripts/garden_guard/s8_craft_frame.gd")
const SKIP := Cockpit.SKIP
const LESSONS := {"S01": "移动鼠标或按方向键，飞机自动开火", "S02": "飞过去，接住强化！",
	"S03": "空格或右键放脉冲，蓄力后清弹", "S05": "看到预警，先移到安全处"}
var lesson_id := ""
var warning_seen := false
var chooser: PanelUI
var volume_panel: Control
var craft_help: Control
var sky_help_btn: Button
var await_release := {}
var app: Node
var owner_view: Control
var controls: Control
var pause_button: Button
var super_button: Button
var pause_resume: Button
var cockpit: Cockpit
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
var intermission_left := 0.0
var intermission_info := {}

var music_a: AudioStreamPlayer
var music_b: AudioStreamPlayer
var music_kind := ""
var music_mix := 0.0
var duck := 0.0
var boss_display := 1.0
var energy_display := 0.0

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
	cockpit = Cockpit.new(self, art.font)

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
	cues.music_stream("stage")
	cues.music_stream("boss")
	if app.model.camp_goals.sky_run != null:
		input_ready = not activity().paused
	owner_view.add_window_drag_region(self, Rect2(9, 7, 232, 30), false)
	owner_view.add_arcade_toolbar(self, 389, 9, 23)
	dress_sky_toolbar()
	volume_panel = get_node_or_null("ArcadeVolumeSettings")
	craft_help = Craft.make_help_popover(self, art.font, "萝卜空战 · 手账便签",
		"移动鼠标或方向键操控战机自动开火\n收集强化与勋章，擦弹可加速充能\n脉冲满 5 格按 Space / 右键清屏！", 389.0, 38.0, 236.0)
	var sky_help: Button = app.button(self, "", Rect2(243, 9, 26, 23), func():
		if craft_help != null:
			craft_help.visible = not craft_help.visible
			if craft_help.visible:
				craft_help.move_to_front()
				if volume_panel != null:
					volume_panel.visible = false)
	sky_help.name = "SkyHelp"
	sky_help.custom_minimum_size = Vector2(26, 23)
	sky_help.size = Vector2(26, 23)
	sky_help.focus_mode = Control.FOCUS_NONE
	sky_help.tooltip_text = "查看操作说明"
	sky_help.accessibility_name = "操作说明"
	dress_sky_dark_key(sky_help)
	sky_help.draw.connect(func():
		var dy := 0.5 if sky_help.is_pressed() else -0.5
		var tw := art.font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var by := sky_help.size.y * 0.5 + dy + (art.font.get_ascent(13) - art.font.get_descent(13)) * 0.48
		sky_help.draw_string(art.font, Vector2((sky_help.size.x - tw) * 0.5, by).round(), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Craft.INK))
	sky_help_btn = sky_help
	var vol_btn: Button = get_node_or_null("ArcadeToolbar/Volume")
	if vol_btn != null:
		vol_btn.pressed.connect(func():
			if craft_help != null:
				craft_help.visible = false)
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

func in_clear_transition(active: Dictionary, run: Battle) -> bool:
	return active.get("phase") == "clear" and run != null and (run.phase in ["death", "exit_fly"] or intermission_left > 0.0)

func build_controls() -> void:
	if is_instance_valid(controls):
		remove_child(controls)
		controls.queue_free()
	controls = Control.new()
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(controls)
	pause_button = null
	super_button = null
	pause_resume = null
	var active := activity()
	match active.phase:
		"select":
			for index in range(PAGE_SIZE):
				var number := page * PAGE_SIZE + index + 1
				var route_cfg: Dictionary = Battle.Routes.stage(number, world_seed())
				var title: String = Battle.Routes.stage_title(number, int(route_cfg.get("theme", posmod(number - 1, 5))))
				if Battle.Routes.has_boss_stage(number):
					title += " · 首领"
				var r := Rect2(48, 210 + index * 47, 304, 38)
				var button := action("SkyStage%d" % number, "", r, choose.bind(number), number == selected)
				button.disabled = number > checkpoint()
				button.tooltip_text = title + (" · 航线未解锁" if button.disabled else "")
				button.accessibility_name = "第 %d 关 %s" % [number, title]
				button.draw.connect(draw_route_row.bind(button, Cockpit.new(button, art.font), number, title))

			var previous := action("SkyPreviousPage", "‹", Rect2(48, 453, 46, 34), turn_page.bind(-1))
			var next := action("SkyNextPage", "›", Rect2(306, 453, 46, 34), turn_page.bind(1))
			previous.disabled = page == 0
			next.disabled = (page + 1) * PAGE_SIZE >= checkpoint()
			action("SkyLaunch", "开始巡航", Rect2(48, 505, 304, 43), launch.bind(selected, {}, false), true)
		"flight":
			if app.model.camp_goals.sky_run == null:
				action("SkyLaunch", "恢复出航", Rect2(92, 379, 216, 42), launch.bind(int(active.stage), active.loadout, false), true)
				action("SkySelect", "重选关卡", Rect2(92, 433, 216, 36), show_selection)
			else:
				pause_button = action("SkyPause", "", Rect2(273, 9, 26, 23), toggle_pause)
				pause_button.custom_minimum_size = Vector2(26, 23)
				pause_button.size = Vector2(26, 23)
				pause_button.tooltip_text = "暂停 / 继续（P）"
				pause_button.accessibility_name = "暂停或继续"
				dress_sky_dark_key(pause_button)
				pause_button.draw.connect(func():
					var c := (pause_button.size * 0.5).floor() + Vector2(0, 0 if pause_button.is_pressed() else -0.5)
					if activity().paused:
						pause_button.draw_colored_polygon(PackedVector2Array([c + Vector2(-3.5, -5), c + Vector2(5, 0), c + Vector2(-3.5, 5)]), Craft.INK)
					else:
						pause_button.draw_line(c + Vector2(-2.6, -4.8), c + Vector2(-2.6, 4.8), Craft.INK, 2.4, true)
						pause_button.draw_line(c + Vector2(2.6, -4.8), c + Vector2(2.6, 4.8), Craft.INK, 2.4, true))
				super_button = action("SkySuper", "", Cockpit.PULSE, fire_super, true)
				super_button.tooltip_text = "丰收脉冲（空格 / 右键）"
				super_button.accessibility_name = "丰收脉冲 空格"
				dress_sky_cta(super_button)
				super_button.size = Cockpit.PULSE.size
				super_button.draw.connect(draw_sky_pulse_switch.bind(super_button))
				var b: Battle = app.model.camp_goals.sky_run
				super_button.disabled = b.energy < 100 or b.blocked() or b.phase in ["enter_fly", "exit_fly"]
				pause_resume = action("SkyResume", "继续飞行", Cockpit.RESUME, toggle_pause, true)
				pause_resume.visible = active.paused
		"clear", "lost":
			var run: Battle = app.model.camp_goals.sky_run
			if active.phase == "clear" and run != null:
				# 实机连关走「升空离场 → 3 秒半透明结算 → 底部进场自动续关」，不弹出阻断结算窗。
				return
			var won: bool = active.phase == "clear"
			build_report(active, won)
			var carry: Dictionary = active.get("next_loadout", {}) if won else {}
			var again := action("SkyContinue", "下一关" if won else "重新出发", Rect2(52, 428, 296, 42),
				launch.bind(int(active.stage) + int(won), carry, won), true)
			again.tooltip_text = ("保留主武器系、等级与残机：%s" % Progress.gear_label(carry)) if won else "本关以 3 条残机 · 宽幅散射 Lv1 重新出发"
			var back := action("SkySelect", "返回选关", Rect2(52, 479, 296, 32), show_selection)
			back.tooltip_text = "返回航线图（不重复结算）"
	if is_instance_valid(sky_help_btn):
		sky_help_btn.position.x = 243.0 if is_instance_valid(pause_button) else 273.0

func action(id: String, label: String, rect: Rect2, pressed: Callable, primary := false) -> Button:
	var button: Button = app.button(controls, label, rect, pressed)
	button.name = id
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", (19 if is_large() else 16) if rect.size.y >= 33 else (16 if is_large() else 13))
	if primary and id in ["SkyLaunch", "SkyContinue", "SkyResume"]:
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
			for slot in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
				button.add_theme_color_override(slot, Color("fff9e9"))
			button.add_theme_color_override("font_disabled_color", Color("d8cbb8"))
			button.add_theme_color_override("font_outline_color", Color("7a3b1c"))
			button.add_theme_constant_override("outline_size", 3)
			button.add_theme_font_override("font", Kit.font(art.font, .6))
			button.size = rect.size
			return button
	var secondary_ok := false
	if not primary:
		for state in Kit.Journal.STATES:
			var base := Kit.Journal.style("btn_secondary_" + state)
			if base != null:
				secondary_ok = true
				var copy := base.duplicate() as StyleBoxTexture
				copy.content_margin_left = 14
				copy.content_margin_right = 14
				copy.content_margin_top = 3
				copy.content_margin_bottom = 5
				button.add_theme_stylebox_override(state, copy)
	if secondary_ok:
		if button.has_theme_stylebox_override("pressed"):
			button.add_theme_stylebox_override("hover_pressed", button.get_theme_stylebox("pressed"))
		button.add_theme_stylebox_override("focus", Kit.Journal.focus_ring(10))
		for slot in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(slot, Kit.Journal.INK)
		button.add_theme_color_override("font_disabled_color", Color("8a7c6c"))
		button.size = rect.size
		return button
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(9)
		style.set_border_width_all(1)
		style.content_margin_left = 14
		style.content_margin_right = 14
		style.bg_color = Color("e5a958") if primary else Color("efdab4")
		style.border_color = Color("ffd18a") if primary else Color("b48b62")
		if state == "hover":
			style.bg_color = style.bg_color.lightened(.19)
		elif state == "pressed":
			style.bg_color = style.bg_color.darkened(.17)
		elif state == "disabled":
			style.bg_color = Color("e9d5b4")
			style.border_color = Color("cab08c")
		button.add_theme_stylebox_override(state, style)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Color("4d3326"))
	button.add_theme_color_override("font_disabled_color", Color("816b55"))
	button.size = rect.size
	return button

func dress_sky_toolbar() -> void:
	var row := get_node_or_null("ArcadeToolbar") as HBoxContainer
	if row == null:
		return
	Craft.dress_compact_toolbar(row, 389.0, 9.0, Vector2(26, 23), 4.0, "ivory")

func dress_sky_dark_key(control: Button) -> void:
	control.set_meta("icon_ink", Craft.INK)
	Craft.dress_button(control, "ivory", 7)

func dress_sky_cta(control: Button) -> void:
	Craft.dress_button(control, "amber", 10)
	var dis := Craft.button_box("brass", "normal", 10).duplicate() as StyleBoxFlat
	dis.bg_color = Color("d8b272")
	dis.border_color = Color("865822")
	control.add_theme_stylebox_override("disabled", dis)

func draw_sky_pulse_switch(btn: Button) -> void:
	var run: Battle = app.model.camp_goals.sky_run
	if run == null or cockpit == null:
		return
	var hud := pulse_hud_state(run)
	var ready: bool = hud.ready and not btn.disabled
	var dy := 1.0 if btn.is_pressed() else -1.0
	var title := "⚡ 掀盖脉冲" if ready else "脉冲充能"
	var ink_c := Color("422507") if ready else Color("4a2d12")
	var tw := cockpit.bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var cy := 15.0 + dy
	var base_y := cy + (cockpit.bold.get_ascent(12) - cockpit.bold.get_descent(12)) * 0.48
	btn.draw_string(cockpit.bold, Vector2(10.0, base_y).round(), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink_c)
	Craft.draw_keycap(btn, art.font, Vector2(btn.size.x - 24.0, cy), "Space", 8, false)
	# 5 格充能灯条直接嵌在实体大推钮下沿（与 Demo 完全一致）
	var units: float = hud.bar_units
	var seg_x := 10.0
	var seg_y := 30.0 + dy
	var seg_w := 14.5
	var seg_gap := 3.0
	for i in 5:
		var r := Rect2(seg_x + float(i) * (seg_w + seg_gap), seg_y, seg_w, 6.5)
		Craft.draw_grad_round(btn, r, 3.0, Color(0.24, 0.13, 0.04, 0.45), Color(0.24, 0.13, 0.04, 0.35), 3)
		var fill := clampf(units - float(i), 0.0, 1.0)
		if fill > 0.02:
			var fr := Rect2(r.position, Vector2(r.size.x * fill, r.size.y))
			Craft.draw_grad_round(btn, fr, 2.5, Color("fffbe0") if ready else Color("fff0b4"), Color("ffe070"), 3)
	var pct_txt := "%d/5" % int(hud.pips)
	var pw := art.font.get_string_size(pct_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	btn.draw_string(art.font, Vector2(btn.size.x - pw - 8.0, seg_y + 6.5).round(), pct_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ink_c)

func is_large() -> bool:
	return app.model.state.settings.large_text

func draw_route_row(button: Button, skin: Cockpit, number: int, title: String) -> void:
	var large := is_large()
	var chosen := number == selected
	var shut := button.disabled
	var ink := Color("7b6452") if shut else Cockpit.INK
	var n := button.get_rect().size.x
	var tick := Rect2(12, 7, 32, 24)
	button.draw_style_box(skin.recessed if chosen else skin.block, tick)
	skin.label("%02d" % number, tick, 15 if large else 13, Cockpit.WARM_WHITE if chosen else Cockpit.INK,
		HORIZONTAL_ALIGNMENT_CENTER, true)
	skin.label(title, Rect2(53, 2, n - 137, 34), 17 if large else 15, ink, HORIZONTAL_ALIGNMENT_LEFT, true)
	var status := "未解锁" if shut else ("已通关" if number < checkpoint() else "可出发")
	# 选中行是橙色底，状态字改用深褐，绿字留给浅色行。
	skin.label(status, Rect2(n - 76, 2, 64, 34), 14 if large else 12,
		ink if shut or chosen else Color("526135"), HORIZONTAL_ALIGNMENT_RIGHT, chosen)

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
	intermission_left = 0.0
	intermission_info.clear()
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

func launch(stage: int, gear: Dictionary, animate_entry: bool = false) -> void:
	var active := activity()
	if app.save_failure or app.store.blocked or (active.phase == "flight" and app.model.camp_goals.sky_run != null):
		return
	var start_gear := Progress.launch_gear(active, stage, gear)
	if not Progress.select_stage(active, stage, checkpoint(), start_gear):
		return
	var run := Battle.new(stage, world_seed(), start_gear, animate_entry)
	app.model.camp_goals.sky_run = run
	intermission_left = 0.0
	intermission_info.clear()
	chooser.reset()
	lesson_id = ""
	warning_seen = false
	await_release.clear()
	cues.prepare()
	for player in [music_a, music_b]:
		player.stop()
		player.stream = null
	music_kind = ""
	music_mix = 0.0
	pointer = Vector2.INF
	held.clear()
	input_ready = true
	boss_display = 1.0
	energy_display = 0.0
	build_controls()
	app.commit("", "")

func begin_intermission(active: Dictionary, run: Battle) -> void:
	var stage := int(active.stage)
	var route: String = Battle.Routes.stage_title(stage, int(run.config.theme))
	var carried: Dictionary = active.get("next_loadout", {})
	var coins: int = app.model.Economy.presented_amount(active, "coins")
	var stats := "勋章 %d · 擦弹 %d" % [run.medals_collected, run.graze_count]
	if run.overdrive_count > 0:
		stats += " · 过载 %d 次" % run.overdrive_count
	var carry_text := "下关保留：%s" % Progress.gear_label(carried)
	if run.boss_cleared and run.lives < Tuning.LIVES_MAX:
		carry_text += "（首领+1命）"
	var rank := "S" if run.lives >= 3 and (run.graze_count >= 4 or run.combo_peak >= 12) else ("A" if run.lives >= 2 else "B")
	intermission_info = {
		"stage": stage,
		"route": route,
		"rank": rank,
		"score_raw": int(active.score),
		"coins_raw": coins,
		"score_text": app.model.Economy.format(int(active.score)),
		"coins_text": app.model.Economy.format(coins),
		"stats_line": stats,
		"carry_line": carry_text,
	}
	intermission_left = Tuning.INTERMISSION_TIME

func on_focus_left() -> void:
	await_release.clear()
	clear_flight_input()
	lesson_id = ""
	input_ready = false
	var active := activity()
	if active.get("phase") == "flight" and app.model.camp_goals.sky_run != null:
		active.paused = true
		sync_pause(true)

func sync_pause(paused: bool) -> void:
	if is_instance_valid(pause_button):
		pause_button.text = "▶" if paused else "Ⅱ"
	if is_instance_valid(pause_resume):
		pause_resume.visible = paused

func toggle_pause() -> void:
	var active := activity()
	if active.get("phase") != "flight" or app.model.camp_goals.sky_run == null:
		return
	active.paused = not active.paused
	input_ready = not active.paused
	clear_flight_input()
	sync_pause(active.paused)

func fire_super() -> void:
	var active := activity()
	var run: Battle = app.model.camp_goals.sky_run
	if run == null or not input_ready or active.get("phase") != "flight" or gated(active) or run.blocked():
		return
	if run.use_super() and run.cards != null and app.guide_enabled("sky"):
		app.guide_mark("S03")

func gated(active: Dictionary) -> bool:
	return active.get("paused", false) or app.modal_open or app.save_failure or app.store.blocked or app.minimized_to_tray

func clear_flight_input() -> void:
	held.clear()
	pointer = Vector2.INF
	if chooser != null:
		chooser.cancel()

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
		if app.guide_enabled("sky"):
			app.guide_mark("S04")
		clear_flight_input()
		lesson_id = ""
		chooser.reset()
		queue_redraw()

func token_for(run: Battle, index: int) -> Array:
	return [run.cards.activity_id, run.cards.attempt, run.cards.picks.size() + 1, run.cards.offer[index]]

func pick_input(event: InputEvent, run: Battle) -> bool:
	var c := run.cards
	if not c.frozen():
		return false
	if event is InputEventMouse:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if p.y <= 70:
			if event is InputEventMouseButton:
				chooser.cancel()
			return false
		var i := chooser.hover(p, c.offer.size())
		if event is InputEventMouseMotion and i >= 0:
			chooser.focus = i
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				chooser.down = i
				if i >= 0:
					chooser.focus = i
					chooser.token = token_for(run, i)
			else:
				if i >= 0 and i == chooser.down:
					submit_choice(run, i, chooser.token)
				chooser.cancel()
		return true
	if not event is InputEventKey:
		return false
	if not event.pressed or event.echo:
		return true
	var code: Key = event.keycode
	if code == KEY_ESCAPE or code == KEY_P:
		toggle_pause()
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
	if app == null or not is_visible_in_tree() or not app.small_mode():
		return
	var a := activity()
	if a.get("kind") != Progress.KIND:
		return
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
	if app.modal_open or app.save_failure or app.store.blocked or app.minimized_to_tray:
		return
	if is_instance_valid(volume_panel) and volume_panel.is_visible_in_tree():
		clear_flight_input()
		return
	if event is InputEventKey and event.pressed and owner_view.arcade_volume_has_focus():
		return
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
			elif event.button_index == MOUSE_BUTTON_LEFT and SKIP.has_point(point) and flight_context(run, false).get("skip", false):
				app.guide_skip("sky")
				lesson_id = ""
				get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed:
		return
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
		var live: Battle = app.model.camp_goals.sky_run
		target = .55 if live == null else (.50 if live.blocked() or intermission_left > 0.0 else 1.0)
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
	if run.cards == null or frozen or not app.guide_enabled("sky") or run.phase not in ["waves", "boss"]:
		return
	var c := run.cards
	if c.moved and not app.guide_seen("S01"):
		app.guide_mark("S01")
	if c.collected > 0 and not app.guide_seen("S02"):
		app.guide_mark("S02")
	if run.pulse_serial > 0 and not app.guide_seen("S03"):
		app.guide_mark("S03")
	if not c.offer.is_empty():
		if not app.guide_seen("S04"):
			lesson_id = "S04"
		return
	if run.phase == "boss" and run.pending_skill >= 0:
		if not app.guide_seen("S05"):
			lesson_id = "S05"
			warning_seen = true
		return
	if warning_seen and not app.guide_seen("S05"):
		app.guide_mark("S05")
	if not run.lasers.is_empty() or run.banner_left > 0:
		return
	if run.energy >= 100 and run.pulse_age < 0 and not app.guide_seen("S03"):
		lesson_id = "S03"
	elif not run.drops.is_empty() and not app.guide_seen("S02"):
		lesson_id = "S02"
	elif run.phase == "waves" and not app.guide_seen("S01") and run.clock < 12:
		lesson_id = "S01"

func flight_context(run: Battle, frozen: bool) -> Dictionary:
	if frozen or run.blocked() or run.phase not in ["enter_fly", "waves", "finale", "entry", "boss", "crash", "death", "exit_fly"]:
		return {}
	var can_teach: bool = run.cards != null and app.guide_enabled("sky") and LESSONS.has(lesson_id)
	if run.pending_skill >= 0 and run.warning > 0:
		return {"kind": "danger", "text": "首领蓄力 · 避开预警区域", "skip": can_teach and lesson_id == "S05"}
	if not run.lasers.is_empty():
		return {"kind": "danger", "text": "危险激光 · 快避开光束区域"}
	if run.notice_left > 0 and run.notice.begins_with("机体相撞"):
		return {"kind": "impact", "text": run.notice}
	if run.banner_left > 0 and not run.banner.is_empty():
		return {"kind": "danger", "text": run.banner}
	if can_teach:
		return {"kind": "lesson", "text": LESSONS[lesson_id], "skip": true}
	if run.phase == "waves" and run.cards != null:
		var goal := run.cards.goal(run.clock)
		if not goal.is_empty():
			return {"kind": "event", "text": "支线 · " + goal}
	if run.notice_left > 0:
		return {"kind": "supply", "text": run.notice}
	return {}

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
		if frozen:
			clear_flight_input()
		if not run.blocked() and run.phase not in ["won", "lost"] and not frozen:
			var rate := .62 if run.phase == "crash" else 1.0
			var before := run.economy_seconds
			run.advance(dt * rate, movement(), pointer)
			if run.blocked():
				clear_flight_input()
				chooser.reset()
			if app.economy_dev != null:
				app.economy_dev.tick(Progress.KIND, run.economy_seconds - before, app.economy_production_frame, false)
		lesson(run, frozen)
		if run.phase in ["death", "exit_fly", "won", "lost"]:
			if (not app.save_failure and not app.store.blocked
					and Progress.settle(app.model, run.phase != "lost", run.score, run.loadout(),
						run.economy_credit, int(run.economy_seconds * 1000.0), run.boss_cleared)):
				if run.cards != null and app.guide_enabled("sky"):
					app.guide_mark("sky.done")
				build_controls()
				app.commit("", "")
				if int(active.coins) > 0:
					app.dismiss_resource_floats()
				if active.phase == "clear" and run.phase == "won":
					begin_intermission(active, run)
		sync_pause(active.paused)
		if is_instance_valid(super_button):
			super_button.disabled = run.energy < 100 or frozen or run.blocked() or not run.player_controllable()
			super_button.queue_redraw()
	elif active.phase == "clear" and run != null:
		var frozen := gated(active)
		if run.phase in ["death", "exit_fly"]:
			if not frozen:
				var rate := (.68 if not art.reduced else 1.0) if run.phase == "death" else 1.0
				run.advance(dt * rate, Vector2.ZERO, Vector2.INF)
			if run.phase == "won" and intermission_info.is_empty():
				begin_intermission(active, run)
		elif run.phase == "won":
			if intermission_info.is_empty():
				begin_intermission(active, run)
			elif not frozen:
				intermission_left = maxf(0.0, intermission_left - dt)
				if intermission_left <= 0.0:
					launch(int(active.stage) + 1, active.get("next_loadout", {}), true)
					return
	if run != null:
		if run.phase in ["entry", "boss", "death", "finale"]:
			set_music("boss")
		elif run.phase in ["waves", "enter_fly", "exit_fly", "won"]:
			set_music("stage")
		var loud := false
		for cue in run.sounds:
			if cue in ["final", "boss_boom", "super", "win", "lose", "boost", "one_up"]:
				loud = true
				break
		cues.play(run.sounds, app.audio, preview_clock, run.combo,
			active.paused or app.modal_open or muted())
		if loud:
			duck = .38
	else:
		set_music("stage")
	step_music(dt, active.paused or app.modal_open)
	if run != null:
		energy_display = move_toward(energy_display, float(run.energy), dt * 140.0)
		boss_display = move_toward(boss_display, run.boss_hp / maxf(1.0, run.boss_max), dt * 3.6)
	var shaking: bool = (run != null and (active.phase == "flight" or run.phase in ["death", "crash"])
		and not art.reduced and not active.paused and not run.blocked())
	rotation = sin(preview_clock * 69) * run.shake * .0008 if shaking else 0.0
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
	var transitioning: bool = active.phase == "clear" and run != null
	var live: bool = run != null and (active.phase == "flight" or run.phase in ["death", "crash", "exit_fly"] or transitioning)
	var scroll_clock: float = preview_clock if (run == null or (transitioning and run.phase == "won")) else run.clock
	var shake_vec := Vector2.ZERO
	if live and not art.reduced and not active.paused and not run.blocked() and run.shake > .05:
		var amp := minf(6.5, run.shake * 1.45)
		shake_vec = Vector2(sin(preview_clock * 91.0) * amp, cos(preview_clock * 73.0) * amp * .85)
	if shake_vec != Vector2.ZERO:
		draw_set_transform(shake_vec)
	art.frame_fever = 1.0 if (live and (run.energy >= 100 or run.overdrive > 0.0 or run.combo >= 8)) else 0.0
	art.frame_danger = 1.0 if (live and (run.lives <= 1 or run.hurt_flash > 0.16)) else 0.0
	art.scene(int(config.theme), scroll_clock)
	if live:
		art.combat(run)
		if shake_vec != Vector2.ZERO:
			draw_set_transform(Vector2.ZERO)
		draw_flight(run, active.paused)
		if transitioning and run.phase == "won" and not intermission_info.is_empty():
			cockpit.intermission_overlay(intermission_info, intermission_left, Tuning.INTERMISSION_TIME, is_large(), art.reduced)
	else:
		if shake_vec != Vector2.ZERO:
			draw_set_transform(Vector2.ZERO)
		draw_menu(active, config)
	if live:
		var est_coins: int = app.model.camp_goals.Registry.quote(Progress.KIND, run.economy_credit, int(run.economy_seconds * 1000.0))
		var route_lbl: String = Battle.Routes.stage_title(number, int(run.config.theme))
		cockpit.flight_header(number, app.model.Economy.format(run.score), flight_context(run, gated(active)), is_large(),
			run.combo, est_coins, route_lbl)
	else:
		var page_name := "田园航线图 · 选择巡航航线" if active.phase == "select" else ("航行战报 · 本次巡航记录" if active.phase in ["clear", "lost"] else "待出航 · 准备起飞")
		cockpit.land_header(Progress.TITLE, page_name)
	# 航空铆钉香槟金包角 + 侧框反应式宝石灯
	var lit_jewels := 0
	if live:
		lit_jewels = clampi(int(floor(float(run.energy) / 25.0)), 0, 4)
		if run.combo >= 6:
			lit_jewels = maxi(lit_jewels, mini(4, int(run.combo / 3)))
	var danger_on: bool = live and (run.lives <= 1 or run.hurt_flash > 0.16)
	Craft.draw_side_jewels(self, 7.0, 148.0, 476.0, 4, lit_jewels, danger_on, 2.5, preview_clock, art.reduced)
	Craft.draw_side_jewels(self, 393.0, 148.0, 476.0, 4, lit_jewels, danger_on, 2.5, preview_clock, art.reduced)
	Craft.draw_corners(self, Rect2(0, 0, 400, 610), "aviation", 17.0, 1.5, art.frame_fever)

func draw_menu(active: Dictionary, config: Dictionary) -> void:
	draw_rect(Battle.FIELD, Color(.12, .08, .07, .36))
	var large := is_large()
	var centered := HORIZONTAL_ALIGNMENT_CENTER
	if active.phase == "select":
		cockpit.shell(Cockpit.SELECT)
		cockpit.propeller(Vector2(200, 127), .85)
		cockpit.label("田园航线图", Rect2(58, 141, 284, 36), 29 if large else 26, Cockpit.INK, centered, true)
		var record := Progress.record(app.model.state.camp)
		var numbers := "已通关 %d     ·     最高分 %s" % [int(record.cleared), app.model.Economy.format(int(record.best_score))]
		cockpit.label(numbers, Rect2(52, 180, 296, 22), 16 if large else 14, Cockpit.QUIET, centered)
		cockpit.rule(205, 49, 351)
		var span := maxi(1, ceili(float(checkpoint()) / PAGE_SIZE))
		cockpit.label("%d  /  %d" % [page + 1, span], Rect2(112, 454, 176, 32), 17 if large else 15, Cockpit.INK, centered, true)
		return
	if active.phase in ["clear", "lost"]:
		return
	var title: String = Battle.Routes.stage_title(int(active.stage), int(config.theme))
	cockpit.shell(Cockpit.RESUME_FLIGHT)
	art.ship("ship_00", Vector2(200, 242), Vector2(82, 84), -.09)
	cockpit.label(title, Rect2(60, 285, 280, 38), 27 if large else 24, Cockpit.INK, centered, true)
	cockpit.label("上次从这里离开", Rect2(60, 324, 280, 24), 16 if large else 14, Cockpit.QUIET, centered)
	cockpit.label("继续后将从本关起点重新出发", Rect2(60, 348, 280, 22), 15 if large else 13, Cockpit.QUIET, centered)

func build_report(active: Dictionary, won: bool) -> void:
	var plate := Control.new()
	plate.name = "SkyReport"
	plate.size = Vector2(CANVAS)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.add_child(plate)
	var skin := Cockpit.new(plate, art.font)
	plate.draw.connect(draw_report_face.bind(plate, skin, won))

	var stage := int(active.stage)
	var route: String = Battle.Routes.stage_title(stage, posmod(stage - 1, 5))
	if won and Battle.Routes.has_boss_stage(stage):
		route = "首领已击毁"
	var run: Battle = app.model.camp_goals.sky_run
	var carry: Dictionary = active.get("next_loadout", {})
	var note := "本关航行记录已存档"
	if run != null:
		note = "主力装备：%s Lv%d" % [Progress.weapon_label(run.weapon), run.power]
		if run.wing_count > 0:
			note += " · 僚机 ×%d" % run.wing_count
		if run.medals_collected > 0:
			note += " · 勋章 %d" % run.medals_collected
	var reset_line := ("下一关完整保留：%s" % Progress.gear_label(carry)) if won else "重新出发时恢复 3 条残机与宽幅散射 Lv1"
	var coins: int = app.model.Economy.presented_amount(active, "coins")
	var shift := 2 if is_large() else 0
	report_text(plate, "Outcome", "航线已守住" if won else "航线失守", Rect2(56, 187, 288, 45),
		28 + shift, Color("4f6339") if won else Color("8a4938"))
	report_text(plate, "Stage", "第 %d 关   ·   %s" % [stage, route], Rect2(54, 239, 292, 31), 16 + shift, Cockpit.INK)
	report_text(plate, "ScoreTitle", "本关得分", Rect2(61, 281, 122, 25), 14 + shift, Cockpit.QUIET)
	report_text(plate, "Score", app.model.Economy.format(int(active.score)), Rect2(53, 308, 141, 39),
		27 + shift, Cockpit.INK)
	report_text(plate, "CoinsTitle", "获得金币", Rect2(215, 281, 122, 25), 14 + shift, Color("795123"))
	report_text(plate, "Coins", "+" + app.model.Economy.format(coins), Rect2(206, 308, 141, 39),
		27 + shift, Color("83531a"))
	report_text(plate, "Equipment", note, Rect2(51, 365, 298, 25), 14 + shift, Cockpit.INK)
	report_text(plate, "GearReset", reset_line, Rect2(51, 390, 298, 23), 13 + shift, Cockpit.QUIET)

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

func draw_report_face(plate: Control, skin: Cockpit, won: bool) -> void:
	skin.shell(Cockpit.REPORT)
	var center := Vector2(200, 159)
	var painter := Art.new(plate, art.font)
	var accent := Color("7a884f") if won else Color("997553")
	plate.draw_circle(center, 30, Color("e6c998"), true, -1, true)
	plate.draw_arc(center, 33, 0, TAU, 56, accent, 1.3, true)
	for side in [-1, 1]:
		for row in 3:
			var start := center + Vector2(side * 38, row * 7 - 7)
			plate.draw_line(start, start + Vector2(side * (32 - 7 * row), 0), accent, 1.4, true)
	painter.ship("ship_00", center, Vector2(58, 62), -.11 if won else -.22)
	skin.rule(275, 49, 351)
	plate.draw_style_box(skin.block, Rect2(52, 278, 296, 72))
	plate.draw_line(Vector2(199, 283), Vector2(199, 345), Color("c09c72"), 1, true)
	var coin := Kit.Journal.texture("color/coin")
	if coin == null:
		coin = Kit.coin_icon()
	if coin != null:
		plate.draw_texture_rect(coin, Rect2(223, 286, 15, 15), false)
	skin.rule(358, 52, 348)
	skin.rule(416, 52, 348)

func draw_flight(run: Battle, paused: bool) -> void:
	draw_hud(run)
	if paused:
		draw_rect(Battle.FIELD, Color(.13, .08, .06, .43))
		cockpit.shell(Cockpit.PAUSED)
		cockpit.propeller(Vector2(200, 235), .88)
		cockpit.label("飞行暂停", Rect2(81, 247, 238, 31), 24 if is_large() else 22, Cockpit.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
		cockpit.label("移动：鼠标 / 方向键 / WASD", Rect2(81, 281, 238, 21), 15 if is_large() else 13, Cockpit.QUIET, HORIZONTAL_ALIGNMENT_CENTER)
		cockpit.label("脉冲：空格 / 右键      继续：P", Rect2(81, 303, 238, 21), 15 if is_large() else 13, Cockpit.QUIET, HORIZONTAL_ALIGNMENT_CENTER)
	elif run.cards != null and run.blocked():
		chooser.draw(run.cards, is_large(), app.guide_enabled("sky") and lesson_id == "S04")

static func energy_pips(energy_value: float) -> int:
	return clampi(int(floor(energy_value / 20.0)), 0, 5)

func pulse_hud_state(run: Battle) -> Dictionary:
	var steps := energy_pips(float(run.energy))
	var ready := run.energy >= 100
	var easing := clampf(energy_display / 20.0, 0.0, 5.0)
	var bars := clampf(easing, float(steps), float(steps + 1))
	if ready:
		bars = 5.0
	elif steps == 0 and run.energy <= 0:
		bars = 0.0
	return {"pips": steps, "ready": ready, "bar_units": bars, "easing_units": easing}

func draw_hud(run: Battle) -> void:
	var large := is_large()
	# Boss / 精英编队血条上移至战场顶部全宽，底栏常驻显示玩家主武器/过载/护盾！
	if run.phase in ["boss", "death"]:
		var opening := 0.0
		if run.boss_lock > 0:
			opening = 1.0 - run.boss_lock / Tuning.BOSS_PHASE_LOCK
		cockpit.arena_boss_bar(Battle.Routes.BOSSES[run.config.boss], run.boss_phase, 3 if run.config.major else 2,
			clampf(boss_display, 0, 1), Tuning.boss_thresholds(bool(run.config.major)), opening, large)
	elif run.phase == "finale":
		var st := run.finale_status()
		cockpit.arena_finale_bar(int(st.remaining), float(st.ratio), large)
	cockpit.console()
	cockpit.lives_gauge(run.lives, Tuning.LIVES_MAX, run.hurt_flash > .18, large)
	var parts: Array[String] = []
	if run.overdrive > 0.0:
		parts.append("过载中 %.1fs" % run.overdrive)
	if run.wing_count > 0:
		parts.append("僚机×%d" % run.wing_count)
	if run.shield > 0:
		parts.append("护盾×%d" % run.shield)
	if parts.is_empty():
		parts.append("勋章 %d · 擦弹 %d" % [run.medals_collected, run.graze_count])
	var w_label := Progress.weapon_label(run.weapon)
	var accent := Art.weapon_color(run.weapon).lerp(Cockpit.WARM_WHITE, .35)
	cockpit.flight_loadout(w_label, run.power, " · ".join(parts), accent, large)
	var hud := pulse_hud_state(run)
	var pulse_shown: bool = is_instance_valid(super_button) and super_button.visible and not super_button.is_queued_for_deletion()
	cockpit.pulse(hud.bar_units, hud.pips, preview_clock, art.reduced, pulse_shown)
