extends SceneTree

const AppScene = preload("res://scenes/garden_guard/app.tscn")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Tooltips = preload("res://scripts/garden_guard/s5_tooltip.gd")
const Slots = preload("res://scripts/garden_guard/s5_slot_view.gd")

var app: Node
var assertions := 0
var failures: Array[String] = []
var report: String
var captures: Array[String] = []
var geometry: Array[Dictionary] = []
var capture: bool

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		push_error(message)

func frames(count: int = 3) -> void:
	for i in count:
		await process_frame

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		quit(2)
		return
	report = args[0]
	capture = DisplayServer.get_name() != "headless"
	app = AppScene.instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 20000
	while app.main_view.get_node_or_null("ArcadeMenuButton") == null and Time.get_ticks_msec() < deadline:
		await process_frame
	app.close_modal()
	check(app.main_view.get_node_or_null("ArcadeMenuButton") != null, "main view starts")
	theme_test()
	await hub_test()
	popup_test()
	await notice_test()
	if capture:
		root.size = Vector2i(960, 540)
		await frames()
		await live_tip(root, app.root, "main_960", Vector2(25, 23), "短提示 · 点击查看")
		root.size = Vector2i(1440, 810)
		await frames()
		await live_tip(root, app.root, "main_1440", Vector2(1140, 650), "长中文提示用于确认自动换行与边界。".repeat(9))
		root.gui_embed_subwindows = false
		await live_tip(root, app.root, "native_tooltip", Vector2(1140, 23), "原生弹窗 · 检查屏幕工作区定位")
		root.gui_embed_subwindows = true
		app.switch_mode("garden")
		await frames()
		await live_tip(app.companion_window, app.companion_root, "garden", Vector2(18, 225), "小院提示ABCD0123456789".repeat(10))
		app.open_companion_menu("窗口适配", true, 440)
		await frames()
		await live_tip(app.companion_menu, app.modal, "companion_menu", Vector2(378, 12), "悬停说明 · 小院窗口与菜单独立定位")
		app.close_modal()
		app.switch_mode("pet")
		await frames()
		await screenshot("pet", app.companion_window)
		await toy_shop_test()
		app.switch_mode("main")
		await arcade_captures()
	app.flush_save()
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({
		"assertions": assertions, "failures": failures, "captures": captures,
		"geometry": geometry, "screens": DisplayServer.get_screen_count(), "test_user": OS.get_user_data_dir(),
	}, "\t"))
	quit(0 if failures.is_empty() else 1)

func theme_test() -> void:
	var theme := Theme.new()
	theme.default_font = app.ui_theme.default_font
	Kit.install(theme)
	var original := theme.get_stylebox("normal", "NavChip")
	var changed := [0]
	theme.changed.connect(func(): changed[0] += 1)
	Kit.install(theme)
	check(changed[0] == 0 and theme.get_stylebox("normal", "NavChip") == original, "unchanged theme emits no signals")
	Kit.install(theme, true)
	check(changed[0] == 1 and theme.get_font_size("font_size", "NavChip") == 16, "large text invalidates typography once")
	check(theme.get_stylebox("normal", "NavChip") == original, "large text reuses styles")
	var replacement := Theme.new()
	replacement.default_font = theme.default_font
	Kit.install(replacement)
	check(replacement.has_stylebox("normal", "NavChip"), "replacement Theme gets base styles")

func hub_test() -> void:
	app.open_arcade_hub()
	var hub: Control = app.arcade_hub
	var stalls: Dictionary = hub.stalls.duplicate()
	check(stalls.size() == 9, "one card per arcade entry")
	var aid: Button = stalls.play_pack.action
	var bindings := aid.pressed.get_connections().size()
	hub.select_filter(hub.CARDS)
	check(stalls.play_pack.visible and not stalls.play_pea.visible, "category controls card visibility")
	for i in range(30):
		hub.select_filter(hub.TAB_ORDER[i % hub.TAB_ORDER.size()])
	hub.select_filter(hub.ALL)
	check(hub.stalls == stalls and aid.pressed.get_connections().size() == bindings, "category changes retain identities and signal count")
	app.close_arcade_hub()
	app.model.state.settings.large_text = true
	app.model.state.settings.reduced_motion = true
	app.refresh_text_size()
	app.open_arcade_hub()
	check(hub.stalls == stalls, "main and hub re-entry do not rebuild cards")
	check(stalls.play_pack.title_label.get_theme_font_size("font_size") == 17, "large text refreshes cached cards")
	stalls.play_pea.action.grab_focus()
	hub._set_hover(stalls.play_pea)
	check(stalls.play_pea.hovered_now and stalls.play_pea.hover_tween == null and stalls.play_pea.scale == Vector2.ONE, "reduced motion keeps focus treatment without motion")
	hub.select_filter(hub.CARDS)
	check(not stalls.play_pea.hovered_now and stalls.play_pea.hover_tween == null, "hidden cards release highlight")
	hub.select_filter(hub.ALL)
	app.model.state.camp.breakout_checkpoint = 3
	app.model.state.profile.card_pack_pending = {"ui_fixture": true}
	hub.select_filter(hub.ALL)
	check(stalls.play_ball.resume_button.visible and stalls.play_ball.resume_button.text.contains("3"), "checkpoint refreshed in the same card")
	check(stalls.play_pack.state_text == "待开卡包", "pending purchase refreshed in the same card")
	app.model.state.camp.erase("breakout_checkpoint")
	app.model.state.profile.card_pack_pending.clear()
	hub.select_filter(hub.ALL)
	check(not stalls.play_ball.resume_button.visible and stalls.play_pack.state_text.is_empty(), "cleared dynamic state is removed from the cached cards")
	await frames()
	if capture:
		await screenshot("hub_large", root)
	app.close_arcade_hub()

func popup_test() -> void:
	var owner := Button.new()
	app.root.add_child(owner)
	var other := PopupPanel.new()
	var heading := Label.new()
	heading.text = "普通弹出面板"
	other.add_child(heading)
	owner.add_child(other)
	check(not other.has_theme_stylebox_override("panel") and not heading.has_theme_font_size_override("font_size"), "ordinary PopupPanel is ignored")
	var rich: Control = app.tooltip_style.content_for(owner, "伤害 30\n攻击间隔 1.2 秒", "守卫属性", app.art.texture("crop_daikon"))
	check(rich is VBoxContainer and rich.get_child_count() == 2, "rich content supports a title, an icon and attributes")
	rich.free()
	for scale: float in [1.0, 1.25, 1.5]:
		var bounds := Rect2(Vector2(-1920, 40), Vector2(200, 100) * scale)
		for corner: Vector2 in [Vector2(0, 0), Vector2(180, 0), Vector2(0, 80), Vector2(180, 80)]:
			var target := Rect2(bounds.position + corner * scale, Vector2(20, 20) * scale)
			var extent := Vector2(95, 30) * scale
			var position := Tooltips.place(bounds, target, extent, 8.0 * scale)
			check(bounds.encloses(Rect2(position, extent)) and not Rect2(position, extent).intersects(target), "corner clamps within scaled viewport")
	owner.free()

func notice_test() -> void:
	app.notify("重复通知")
	var remaining: float = app.toast_time
	app.notify("重复通知")
	check(app.toast_time == remaining, "duplicate notice does not restart the timer")
	app.notify("保存失败 · 测试")
	var body: VBoxContainer = app.open_content_modal("尺寸测试", true, 680)
	for row in range(36):
		app.label(body, "说明 %d" % row, Vector2.ZERO, 18)
	app.notify("普通反馈")
	await frames()
	check(app.modal_open and app.toast.text.begins_with("保存失败"), "modal and important notification coexist")
	check(app.modal_actions.get_global_rect().end.y <= app.modal.size.y, "modal controls stay within logical canvas")
	check(app.content_scroll.get_v_scroll_bar().visible, "long modal text remains scrollable")
	if capture:
		await screenshot("notice_modal", root)
	app.close_modal()
	app.clear_notice()
	app.notify("成就达成 · 测试")
	app.notify("操作完成")
	check(app.toast.text == "操作完成", "an explicit action can replace the achievement temporarily")
	app.clear_notice()
	await frames()
	check(app.toast.text == "成就达成 · 测试", "the interrupted achievement is shown again")
	app.clear_notice()

func toy_shop_test() -> void:
	await app.open_shop()
	var shop: Control = app.shop_view
	check(is_instance_valid(shop), "shop opens in the companion menu")
	if not is_instance_valid(shop):
		return
	shop.change_scope("toys")
	check(not shop.buy_button.visible, "toy purchase waits for a selection")
	app.model.state.profile.coins = 50000
	shop.select_toy("bell_ball")
	check(shop.buy_button.is_visible_in_tree() and not shop.buy_button.disabled, "selecting a toy restores the purchase affordance")
	var price: int = shop.selected.price
	shop.buy_selected()
	check("bell_ball" in app.model.state.camp.companion_affection.toys and app.model.state.profile.coins == 50000 - price, "toy purchase uses the existing transaction once")
	check(shop.buy_button.visible and shop.buy_button.disabled, "owned toy shows a disabled ownership state")
	check(not app.model.camp_goals.buy_toy("bell_ball").is_empty() and app.model.state.profile.coins == 50000 - price, "a repeated toy purchase never charges again")
	app.close_modal()

func live_tip(window: Window, parent: Control, name: String, point: Vector2, value: String) -> void:
	var button := Button.new()
	button.text = "查看说明"
	button.tooltip_text = value
	button.position = point
	button.size = Vector2(88, 28)
	button.z_index = 200
	parent.add_child(button)
	await frames()
	var event := InputEventMouseMotion.new()
	event.position = button.get_global_rect().get_center()
	window.push_input(event, true)
	var deadline := Time.get_ticks_msec() + 2400
	var entry: Dictionary = {}
	var panel: PopupPanel
	while Time.get_ticks_msec() < deadline:
		entry = app.tooltip_style._active.get(window.get_instance_id(), {})
		panel = entry.get("panel") as PopupPanel
		if is_instance_valid(panel) and panel.visible:
			break
		await process_frame
	check(is_instance_valid(panel) and panel.visible, "Godot creates a scoped tooltip in " + name)
	if is_instance_valid(panel) and panel.visible:
		await frames()
		var label := panel.get_child(0) as Label
		check(label != null and label.get_theme_font_size("font_size") == 15, "tooltip uses large text in " + name)
		check(label != null and label.text == value, "tooltip keeps full text in " + name)
		if value.length() > 40:
			check(label.get_line_count() > 1, "tooltip wraps long text in " + name)
		var area := window.get_visible_rect() if panel.is_embedded() else window.get_screen_transform() * window.get_visible_rect()
		check(area.grow(2).encloses(Rect2(panel.position, panel.size)), "tooltip bounds stay within its window in " + name)
		geometry.append({"capture": name, "window": str(window.size), "logical": str(window.get_visible_rect()), "dpi": DisplayServer.screen_get_dpi(window.current_screen), "popup": str(Rect2(panel.position, panel.size)), "embedded": panel.is_embedded()})
		await screenshot(name, window if panel.is_embedded() else panel)
		if name == "main_1440":
			var position := window.position
			window.position += Vector2i(12, 8)
			await frames()
			check(not app.tooltip_style._active.has(window.get_instance_id()), "moving the host dismisses the tooltip")
			window.position = position
	button.free()
	await frames()
	check(not app.tooltip_style._active.has(window.get_instance_id()), "destroyed target removes tooltip in " + name)

func arcade_captures() -> void:
	app.open_arcade_hub()
	app.model.state.settings.reduced_motion = false
	app.start_arcade_game("play_fruit")
	var cabinet: Control
	for child in app.desktop_view.get_children():
		if child.get_script() == Slots:
			cabinet = child
	check(cabinet != null, "cabinet launches in its own native view")
	if cabinet == null:
		return
	app.adjust_arcade_scale(-1.0)
	app.model.state.camp.activity.repeat_bets[0] = 100
	cabinet.start()
	await create_timer(.20).timeout
	var stake := app.resource_badges.find_child("Value", true, false) as Label
	check(stake != null and stake.text.contains("金币") and stake.get_global_rect().position.y - app.companion_root.get_global_rect().position.y >= 93.0, "stake badge stays below the cabinet title and wallet")
	await screenshot("cabinet_stake", app.companion_window)
	app.desktop_view.exit_activity()
	app.start_arcade_game("play_pack")
	var deadline := Time.get_ticks_msec() + 5000
	while app.card_cabinet_loading and Time.get_ticks_msec() < deadline:
		await process_frame
	check(app.card_stage and is_instance_valid(app.card_opening), "the full-window cabinet is ready")
	if app.card_stage:
		await screenshot("card_pack", root)
	app.close_modal()
	app.close_arcade_hub()

func screenshot(name: String, window: Window) -> void:
	await RenderingServer.frame_post_draw
	var image := window.get_texture().get_image()
	if image == null or image.is_empty():
		return
	var path := report.get_base_dir().path_join(name + ".jpg")
	if image.save_jpg(path, .90) == OK:
		captures.append(path)
