extends SceneTree

var app: Node
var failures: Array[String] = []
var assertions := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error(message)

func frames() -> void:
	for i in range(6):
		await process_frame

func click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	for pressed in [true, false]:
		var input := InputEventMouseButton.new()
		input.position = point
		input.pressed = pressed
		input.button_index = MOUSE_BUTTON_LEFT
		root.push_input(input, true)
	await frames()

func press(key: Key) -> void:
	var input := InputEventKey.new()
	input.keycode = key
	input.pressed = true
	root.push_input(input, true)

func screenshot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var folder := OS.get_cmdline_user_args()[0].get_base_dir()
	root.get_texture().get_image().save_png(folder.path_join("s5_feedback_" + name + ".png"))

func find_text(node: Node, value: String) -> Control:
	if node == null:
		return null
	if (node is Label or node is Button) and value in node.text:
		return node
	for child in node.get_children():
		var match_node := find_text(child, value)
		if match_node != null:
			return match_node
	return null

func check_sidebar(view: Control) -> void:
	var sidebar := view.find_child("BattleSidebar", true, false) as VBoxContainer
	var board: Rect2 = view.board.get_global_rect()
	var bounds := sidebar.get_global_rect()
	var shortcuts := sidebar.get_node("BattleShortcuts") as GridContainer
	check(bounds.position.y == board.position.y and bounds.end.y == board.end.y,
		"sidebar aligns with the battlefield top and bottom")
	check(bounds.end.x == view.start.get_global_rect().end.x
		and bounds.end.x == view.get_node("MainHelpButton").get_global_rect().end.x,
		"sidebar, header and start button share a right edge")
	var previous_bottom := bounds.position.y
	for section in sidebar.get_children():
		var rect: Rect2 = section.get_global_rect()
		var gap: float = 0.0 if section == sidebar.get_child(0) else sidebar.get_theme_constant("separation")
		check(rect.position.y == previous_bottom + gap and rect.size.x == bounds.size.x,
			"sidebar section has even spacing and full width: " + str(section.name))
		previous_bottom = rect.end.y
	var levels := find_text(shortcuts, "关卡") as Button
	var reports := find_text(shortcuts, "战报") as Button
	check(levels != null and reports != null and levels.get_rect().position.y == reports.get_rect().position.y,
		"levels and reports share the first shortcut row")
	for button in shortcuts.get_children():
		check(bounds.encloses(button.get_global_rect()), "shortcut fits inside the sidebar: " + button.text)

func open_reports() -> bool:
	var button := find_text(app.main_view, "战报") as Button
	if button == null:
		return false
	await click(button.get_global_rect().get_center())
	return app.content_body != null

func check_reports(battle: Dictionary) -> void:
	var profile: Dictionary = app.model.state.profile
	var original_reports: Array = profile.reports
	var original_report: Dictionary = battle.report.duplicate(true)
	profile.reports = []
	battle.report_saved = true
	await open_reports()
	check(find_text(app.content_body, "暂无战报") != null, "empty report page opens from the battlefield")
	app.close_modal()
	battle.erase("report_saved")
	profile.reports = [
		{"level": "L01", "outcome": "defeat", "commands": [{"id": "focus"}]},
		{"level": "L02", "outcome": "victory"},
		{"level": "OLD_LEVEL", "outcome": "victory"},
	]
	for wave in range(7):
		for lane in range(5):
			battle.report.leaks.append({"wave": wave, "lane": lane, "amount": 1})
	battle.report.leaks.append({"wave": 0, "lane": 4, "amount": 2})
	var before: Dictionary = app.model.state.duplicate(true)
	for large_text in [false, true]:
		app.model.state.settings.large_text = large_text
		app.refresh_text_size()
		await frames()
		var opened := await open_reports()
		check(opened, "report action opens the current battle report")
		if not opened:
			break
		check(app.content_body.get_child_count() == 3, "report list shows at most three cards including current battle")
		var route_name: String = app.model.level().recipe.name
		check(find_text(app.content_body.get_child(0), "布阵中") != null and find_text(app.content_body.get_child(0), route_name) != null, "current report shows phase and route name")
		check(find_text(app.content_body.get_child(1), "未守住") != null and find_text(app.content_body.get_child(2), "守住了") != null, "history distinguishes defeat and victory")
		if not large_text:
			await screenshot("report_list")
		var detail := find_text(app.content_body.get_child(0), "查看详情")
		if detail == null:
			check(false, "current battle report has a detail action")
			break
		await click(detail.get_global_rect().get_center())
		check(find_text(app.content_body, "漏防 36 次 · 实际损失 37 点") != null, "detail sums actual leak losses")
		check(find_text(app.content_body, "第 1 波 · 第 5 路　｜　漏防 2 次 · 损失 3 点") != null, "detail groups repeated leaks by actual wave and lane")
		var scrollbar: VScrollBar = app.content_scroll.get_v_scroll_bar()
		check(scrollbar.max_value > scrollbar.page, "long report scrolls with the actions outside the scroll area")
		var back := find_text(app.modal_actions, "返回战报列表")
		check(back.get_global_rect().end.y <= app.active_box.get_global_rect().end.y, "back button stays inside the report footer")
		if large_text:
			await screenshot("report_detail_large")
		scrollbar.value = scrollbar.max_value - scrollbar.page
		await frames()
		var last_row := find_text(app.content_body, "第 7 波 · 第 5 路")
		check(app.content_scroll.get_global_rect().has_point(last_row.get_global_rect().get_center()), "last leak row is reachable by scrolling")
		await click(back.get_global_rect().get_center())
		check(app.content_body.get_child_count() == 3, "detail returns to report list")
		var legacy_detail := find_text(app.content_body.get_child(1), "查看详情")
		await click(legacy_detail.get_global_rect().get_center())
		check(find_text(app.content_body, "使用指令　1 次") != null and find_text(app.content_body, "没有漏防记录") != null, "legacy detail does not present a command as a hit")
		var close := find_text(app.modal_actions, "返回游戏")
		await click(close.get_global_rect().get_center())
		check(not app.modal_open, "report closes using the fixed footer")
	check(battle == before.battle and profile.reports == before.profile.reports, "viewing reports does not change battle data or history")
	battle.report = original_report
	profile.reports = original_reports
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	await frames()

func run() -> void:
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://combat_ui_isolated"
	root.add_child(app)
	await frames()
	var model: RefCounted = app.model
	var view: Control = app.main_view
	app.model.state.settings.tutorial = false
	app.new_mission(false, "G001")
	await frames()
	var battle: Dictionary = model.state.battle
	check_sidebar(view)
	await screenshot("battle_sidebar")
	await click(find_text(view, "关卡").get_global_rect().get_center())
	check(app.modal_open and find_text(app.modal, "百夜守田") != null, "sidebar levels button opens the campaign")
	app.close_modal()
	await check_reports(battle)
	check(find_text(view, "成就") == null, "achievements moved out of the main navigation")
	var help: Button = view.get_node("MainHelpButton")
	await click(help.get_global_rect().get_center())
	var achievements := find_text(app.content_body, "成就")
	check(achievements is Button, "help offers the achievements page")
	if achievements is Button:
		await click(achievements.get_global_rect().get_center())
		var back := find_text(app.content_body, "返回帮助")
		check(back is Button and app.content_body.get_child_count() > 1, "achievement list opens and can return to help")
		if back is Button: await click(back.get_global_rect().get_center())
	app.close_modal()
	for removed_entry in ["移除守卫","草案","基地说明"]:
		check(not find_text(view,removed_entry),"battlefield omits " + removed_entry)
	for entry in ["设施","图鉴"]:
		check(find_text(view,entry) is Button,"battlefield retains " + entry)
	var skills := find_text(view, "主动技能")
	check(skills is Button, "the battlefield has an active skills button")
	if skills is Button:
		await click(skills.get_global_rect().get_center())
		check(find_text(app.content_body, "消耗 2 粮") != null, "skill menu explains the grain cost")
		app.close_modal()

	for screen in [app.s4_menu.tools, app.s4_menu.facilities, app.show_codex]:
		screen.call()
		await frames()
		var opened: bool = app.content_body != null and app.content_scroll != null
		check(opened and app.content_body.get_child_count() > 0, "dialog has visible content: " + str(screen.get_method()))
		if not opened:
			app.close_modal()
			continue
		check(app.active_box.size.y <= 660 and app.active_box.get_global_rect().end.y <= 720, "dialog fits the viewport")
		check(app.content_scroll.get_v_scroll_bar().max_value >= app.content_scroll.get_v_scroll_bar().page, "dialog can scroll when necessary")
		if screen == app.s4_menu.tools:
			await screenshot("tools_cards")
		app.notify("弹窗内的提示单独占一行")
		await frames()
		check(not app.toast_back.get_global_rect().intersects(app.modal_actions.get_global_rect()), "notification leaves dialog actions clear")
		app.close_modal()
		app.toast_time = 0
		await frames()

	battle.phase = "victory"
	model.state.profile.cleared.append("G001")
	app.show_result()
	await frames()
	check(app.active_box.size.y < 320, "battle result hugs content")
	check(app.modal_actions.get_child_count() == 4, "all result actions retained")
	await screenshot("result_compact")
	app.close_modal()
	battle.phase = "prep"
	app.model.state.settings.large_text = true
	app.refresh_text_size()
	app.notify("行动提示不盖住战场底部操作按钮")
	await frames()
	check_sidebar(view)
	await screenshot("battle_sidebar_large")
	check(app.toast_back.get_global_rect().position.y >= view.start.get_global_rect().end.y, "large-text notice below combat buttons")
	var shop: Button = view.get_node("CosmeticShopButton")
	var arcade: Button = view.get_node("ArcadeMenuButton")
	check(shop.icon != null and arcade.icon != null and shop.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT
		and arcade.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT, "shop and arcade have leading icons")
	for button in [shop, arcade]:
		var overlaps := false
		for other in view.get_children():
			if other is Button and other != button and button.get_rect().intersects(other.get_rect()):
				overlaps = true
		check(not overlaps, "navigation icon button fits with large text: " + button.text)

	model.farm(0)
	var food: int = battle.food
	check(model.place("bigmouth", 0), "bigmouth can recruit")
	check(battle.food == food - 2 and model.stats("bigmouth").damage == 8 and model.stats("bigmouth").interval_ticks == 22, "rebalanced price and attack profile")
	var old_guard: Dictionary = battle.guardians[0]
	old_guard.paid=2
	check(model.recall(old_guard.id) and battle.food == food, "before first wave withdrawal refunds its paid two grain")
	check(model.place("bigmouth", 0), "recruit after recall")
	var guard: Dictionary = battle.guardians[0]
	var click_point: Vector2 = view.MAP_ORIGIN + model.pad_position(guard.pad)
	await click(click_point)
	check(view.selected_guard_id == guard.id and view.guard_info.visible, "one click selects guardian and stats")
	await click(Vector2(850, 604))
	check(view.selected_guard_id == -1 and view.selected_pad == -1 and not view.guard_info.visible, "empty left click clears stats and range")

	check(model.start_wave(), "start wave")
	app.paused = true
	battle.food = 4
	var remaining: int = battle.commands_left
	press(KEY_Q)
	check(battle.food == 4 and battle.commands_left == remaining and app.aim_tool.is_empty(), "Q on empty wave preserves grain and charges")
	model.combat.spawn({"enemy": model.data.enemies[0].id, "lane": 0, "distance": 80.0})
	var enemy: Dictionary = battle.enemies[0]
	enemy.target = guard.id
	var distance: float = enemy.distance
	model.combat.move_enemies()
	check(enemy.distance == distance, "a blocked melee contact stops moving")
	var hp: int = enemy.hp
	press(KEY_Q)
	check(enemy.hp < hp and battle.food == 2 and battle.commands_left == remaining - 1 and app.aim_tool.is_empty(), "Q deals damage immediately and spends grain and one charge")
	guard.hp -= 40
	var injured_hp: int = guard.hp
	press(KEY_W)
	check(guard.hp == injured_hp + 32 and battle.food == 0 and battle.commands_left == remaining - 2 and app.aim_tool.is_empty(), "W immediately heals one injured guardian")
	press(KEY_Q)
	check(battle.commands_left == 0, "empty charges cannot be spent")

	await frames()
	app.audio.stop_all()
	var result := {"assertions": assertions, "failures": failures}
	var report := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	report.store_string(JSON.stringify(result))
	report.close()
	print(JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
