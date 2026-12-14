extends SceneTree

const App = preload("res://scenes/garden_guard/app.tscn")
const Rules = preload("res://scripts/garden_guard/s5_arcade.gd").Deluxe
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false
var app: Node
var report: String
var baseline := false
var failures: Array[String] = []
var captures: Dictionary = {}
var checks := 0
var timings: Dictionary = {}

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func frames(count: int = 5) -> void:
	for frame in range(count):
		await process_frame

func capture(id: String, window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var screenshot := window.get_texture().get_image()
	var path := report.get_base_dir().path_join(id + ".png")
	check(screenshot != null and not screenshot.is_empty() and screenshot.save_png(path) == OK, "capture " + id)
	if screenshot != null:
		captures[id] = {"size": str(screenshot.get_size()), "dpi": DisplayServer.screen_get_dpi(window.current_screen)}

func settings_captures() -> void:
	for spec in [[.75, "minimum"], [1.0, "normal"], [1.25, "large"]]:
		app.set_main_window_scale(spec[0])
		await frames()
		var opened_at := Time.get_ticks_usec()
		app.main_view.get_node("SettingsButton").pressed.emit()
		if DisplayServer.get_name() != "headless":
			timings["settings_build_" + spec[1] + "_ms"] = (Time.get_ticks_usec() - opened_at) / 1000.0
		if DisplayServer.get_name() != "headless" and spec[1] == "minimum":
			await RenderingServer.frame_post_draw
			timings["first_settings_frame_ms"] = (Time.get_ticks_usec() - opened_at) / 1000.0
		await frames()
		check(is_instance_valid(app.content_scroll) and app.modal_open, "main settings from navigation")
		await capture("main-settings-" + spec[1], root)
		app.close_modal()

func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event, true)
	await frames()

func click_at(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.pressed = pressed
		event.button_index = MOUSE_BUTTON_LEFT
		root.push_input(event, true)
	await frames()

func settings_checks() -> void:
	app.set_main_window_scale(1.0)
	await frames()
	app.main_view.get_node("SettingsButton").pressed.emit()
	await frames()
	var close_button := app.active_box.find_child("JournalClose", true, false) as Button
	check(close_button != null and close_button.size == Vector2(38, 38), "close uses a 38 by 38 hit rect")
	var disabled_skin := close_button.get_theme_stylebox("disabled") as StyleBoxTexture
	check(disabled_skin != null and disabled_skin.modulate_color.a < 1.0, "close disabled keeps a subdued symbol")
	var tooltip: Control = close_button._make_custom_tooltip("关闭")
	check(tooltip.find_child("JournalTooltipTail", true, false) != null, "tooltip has a separate tail")
	tooltip.free()
	await click_at(close_button.get_global_rect().get_center() + Vector2(22, 0))
	check(app.modal_open, "close shadow carries no hit area")
	close_button.disabled = true
	await click_at(close_button.get_global_rect().get_center())
	check(app.modal_open, "disabled close ignores clicks")
	await capture("settings-disabled", root)
	close_button.disabled = false
	close_button.grab_focus()
	await frames()
	check(root.gui_get_focus_owner() == close_button, "close receives keyboard focus")
	check(close_button.get_theme_stylebox("focus") is StyleBoxFlat, "close has a focus ring")
	await capture("settings-focus", root)
	await key(KEY_SPACE)
	check(not app.modal_open and root.gui_get_focus_owner() == app.main_view.get_node("SettingsButton"), "keyboard close returns focus to settings entry")
	app.main_view.get_node("SettingsButton").pressed.emit()
	await frames()
	var hotkey := app.content_body.find_child("BossKey", true, false) as Button
	var old_binding: Array = app.boss_binding().duplicate()
	hotkey.pressed.emit()
	check(hotkey.get_theme_stylebox("normal") == Journal.style("keycap_recording"), "boss key shows recording state")
	await key(KEY_ESCAPE)
	check(app.boss_binding() == old_binding and app.modal_open and hotkey.get_theme_stylebox("normal") == Journal.style("keycap"), "Escape cancels hotkey recording and keeps settings")
	var large := app.content_body.find_child("Setting_large_text", true, false) as CheckBox
	var scroll: ScrollContainer = app.content_scroll
	scroll.ensure_control_visible(large)
	scroll.scroll_vertical = maxi(80, scroll.scroll_vertical)
	await frames()
	var offset := scroll.scroll_vertical
	await click_at(large.get_global_rect().get_center())
	await frames()
	large = app.content_body.find_child("Setting_large_text", true, false)
	check(app.model.state.settings.large_text and large.button_pressed and large.text == "已开启", "toggle updates and reads real settings")
	check(app.content_scroll.scroll_vertical == offset and root.gui_get_focus_owner() == large, "font change preserves scroll and focus")
	await capture("settings-large-text", root)
	var slider := app.content_body.find_child("VolumeSlider", true, false) as HSlider
	slider.grab_focus()
	await frames()
	var previous: float = slider.value
	await key(KEY_LEFT)
	check(slider.value < previous and is_equal_approx(app.model.state.settings.volume, slider.value), "keyboard slider updates saved volume")
	await drag_slider(slider)
	check(slider.value < previous and is_equal_approx(app.model.state.settings.volume, slider.value), "mouse drag updates the same volume")
	app.notify("设置已更新")
	await frames()
	check(app.toast_back.get_theme_stylebox("panel") == Journal.style("panel_toast"), "settings notice uses paper art")
	check(not app.toast_back.get_global_rect().intersects(app.active_box.get_global_rect()), "settings notice leaves the modal and actions readable")
	await capture("settings-scroll-notice", root)
	var long_copy := "放大界面文字后，仍可通过键盘查看这段说明并继续操作。".repeat(6)
	var reference_row := Journal.settings_row(app.content_body, "设置说明", long_copy, "mono/help", "tile_wheat")
	var description: Label = reference_row.find_children("*", "Label", true, false)[1]
	await frames()
	app.content_scroll.ensure_control_visible(description)
	await frames()
	check(description.get_line_count() >= 3 and description.size.y >= description.get_minimum_size().y, "long Chinese wraps without clipping")
	check(app.active_box.get_global_rect().encloses(app.modal_actions.get_global_rect()), "fixed actions stay inside after scrolling")
	await capture("settings-long-copy", root)
	if DisplayServer.get_name() != "headless":
		var samples: Array[float] = []
		var frame_start := Time.get_ticks_usec()
		for frame in range(30):
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			samples.append((now - frame_start) / 1000.0)
			frame_start = now
		samples.sort()
		timings["settings_frame_p50_ms"] = samples[15]
		timings["settings_frame_p95_ms"] = samples[28]
	app.close_modal()
	app.model.state.settings.large_text = false
	app.refresh_text_size()

func drag_slider(slider: HSlider) -> void:
	var bounds := slider.get_global_rect()
	var left := Vector2(bounds.position.x + bounds.size.x * .3, bounds.get_center().y)
	var right := left + Vector2(bounds.size.x * .25, 0)
	var press := InputEventMouseButton.new()
	press.position = right
	press.pressed = true
	press.button_index = MOUSE_BUTTON_LEFT
	root.push_input(press, true)
	check(slider.get_theme_icon("grabber_highlight") == Journal.texture("slider_knob_pressed"), "drag uses pressed art")
	var motion := InputEventMouseMotion.new()
	motion.position = left
	motion.relative = left - right
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	var release := InputEventMouseButton.new()
	release.position = left
	release.button_index = MOUSE_BUTTON_LEFT
	root.push_input(release, true)
	await frames()
	check(slider.get_theme_icon("grabber_highlight") == Journal.texture("slider_knob_hover"), "release restores hover art")

func asset_checks() -> void:
	var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Journal.MAP))
	for id in entries:
		var texture := Journal.texture(id)
		check(texture != null and texture == Journal.texture(id), "managed texture " + id)
	check(Journal.style("panel_paper") == Journal.style("panel_paper"), "style boxes are cached")
	check(Journal.texture("missing") == null, "unknown ID is safe")
	check(Journal.visible_size("rule_dashed").y == 3, "rule uses actual three pixel height")
	for part in [["slider_track", 1], ["slider_fill", 1], ["scroll_track", 0], ["scroll_grabber", 0], ["scroll_grabber_hover", 0]]:
		var spec := Journal.entry(part[0])
		check(spec.slice[part[1]] + spec.slice[part[1] + 2] < Journal.texture(part[0]).get_size()[part[1]], "rail retains a nine patch centre: " + part[0])

func battle_result_checks() -> void:
	var original: Dictionary = app.model.state.battle
	var battle := original.duplicate(true)
	battle.phase = "defeat"
	battle.goal.kind = "dual"
	battle.goal.hp = [6, 0]
	battle.goal.result = "basket_lost"
	battle.coins_earned = 0
	var wallet: int = app.model.state.profile.coins
	app.model.state.battle = battle
	app.show_result()
	app.model.state.battle = original
	await frames()
	check(app.modal_open and app.content_body.get_child_count() > 0, "valid dual defeat uses formal result body")
	check(app.modal_actions.get_children().any(func(action):
		return action.name == "ResultRestart" and action.text == "重新开始本关" and not action.disabled
			and not action.pressed.get_connections().is_empty()), "battle restart remains bound")
	check(app.model.state.profile.coins == wallet, "presenting result leaves wallet stable")
	app.close_modal()

func level_plaque_checks() -> void:
	var level: Dictionary = app.model.level()
	var original_name: String = level.name
	level.name = "暮色山谷的萝卜守卫联合巡逻与秋日收获演练"
	for spec in [[1.0, false, "normal"], [.75, true, "minimum-large-text"]]:
		app.model.state.settings.large_text = spec[1]
		app.refresh_text_size()
		app.set_main_window_scale(spec[0])
		await frames()
		var plaque := app.main_view.get_node("LevelPlaque") as Button
		var chapter := plaque.get_node("LevelChapter") as Label
		var title := plaque.get_node("LevelName") as Label
		var progress := plaque.get_node("LevelProgress") as Label
		check(title.text == level.name and progress.text.begins_with("已守"), "plaque shows the current level and campaign progress")
		check(not title.get_rect().intersects(progress.get_rect()), "level title leaves progress room at " + spec[2])
		check(not chapter.get_rect().intersects(progress.get_rect()), "chapter leaves progress room at " + spec[2])
		check(title.clip_text and title.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS,
			"long names show an ellipsis")
		check(plaque.tooltip_text.contains(level.name) and plaque.tooltip_text.contains(progress.text),
			"the plaque tooltip gives the full title and progress")
		plaque.grab_focus()
		await capture("battle-plaque-" + spec[2], root)
		await key(KEY_ENTER)
		check(app.modal_open, "plaque opens the level picker with the keyboard")
		app.close_modal()
	level.name = original_name
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	app.set_main_window_scale(1.0)

func compact_menu_check() -> void:
	var body: VBoxContainer = app.open_compact_menu(300, 190, true, true)
	Journal.settings_row(body, "桌宠设置", "按当前窗口内容适配纸面和投影。", "mono/help", "tile_wheat")
	await app.fit_compact_menu(body, true)
	await frames()
	check(app.active_box.offset_left == 18 and app.active_box.offset_bottom == -18, "compact paper has its own shadow inset")
	check(app.companion_menu_scroll.follow_focus and app.companion_menu.visible, "compact scroll retains its focus contract")
	await capture("compact-paper", app.companion_menu)
	app.close_modal()

func arcade_capture() -> void:
	app.switch_mode("pet")
	if not baseline:
		await compact_menu_check()
	app.model.state.profile.coins = 6100
	check(app.model.camp_goals.start_activity("play_bubble"), "bubble start")
	var current: Dictionary = app.model.state.camp.activity
	var game: Dictionary = Rules.new_game("play_bubble", 987654, false, 1, true)
	game.id = current.id
	game.actor = current.actor
	game.score = 240
	game.bubble.credit = 240
	game.economy_credit = 240
	game.economy_ms = 96000.0
	game.ready_for = 0.0
	app.model.state.camp.activity = game
	app.resize_companion()
	await frames()
	Rules.end(game, false)
	game.end_for = 0.0
	app._process(.01)
	app.desktop_view.refresh()
	await frames()
	check(app.desktop_view.find_child("ArcadeResultPanel", true, false) != null, "bubble shows the shared result")
	if DisplayServer.get_name() != "headless":
		await create_timer(1.4).timeout
	await capture("arcade-result", app.companion_window)
	if not baseline:
		var result_panel: Control = app.desktop_view.get_node("ArcadeResultPanel")
		app.notify("成就达成 · 花园试手")
		await frames()
		var coins: Label = result_panel.find_child("ArcadeCoinResult", true, false)
		check(not app.toast_back.get_global_rect().intersects(coins.get_global_rect()), "arcade notice leaves result coins readable")
		await capture("arcade-result-notice", app.companion_window)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args[0].begins_with("--") or "--test-user" not in args or "--preview" in args:
		quit(2)
		return
	report = args[0]
	baseline = "--baseline" in args
	app = App.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(12)
	check(app.store.folder == "user://test_garden_guard_s5" and app.boss_key.runner.is_empty()
		and app.typing_input.worker == null and not app.store.blocked, "isolated profile without desktop input hooks")
	app.close_modal()
	app.set_main_window_scale(1.0)
	await frames()
	await capture("battle-prep", root)
	await settings_captures()
	if not baseline:
		asset_checks()
		await settings_checks()
		await battle_result_checks()
		await level_plaque_checks()
	app.main_view.get_node("GardenModeButton").pressed.emit()
	await frames()
	app.desktop_view.garden_menu_button.pressed.emit()
	await frames()
	app.manage_center.nav_buttons["settings"].pressed.emit()
	await frames()
	check(app.manage_open() and app.manage_center.page_id == "settings", "garden settings from overlay and nav")
	await capture("garden-settings", app.manage_window)
	app.close_manage_center()
	await arcade_capture()
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"baseline": baseline, "checks": checks, "failures": failures, "captures": captures, "timings": timings}, "  "))
	output.close()
	print("Cute UI: %d checks, %d failures, %d captures" % [checks, failures.size(), captures.size()])
	quit(0 if failures.is_empty() else 1)
