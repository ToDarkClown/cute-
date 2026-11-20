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
	await check_reports(battle)

	for screen in [view.base_info, app.s4_menu.presets, app.s4_menu.tools, app.s4_menu.facilities, app.show_codex]:
		screen.call()
		await frames()
		var opened: bool = app.content_body != null and app.content_scroll != null
		check(opened and app.content_body.get_child_count() > 0, "dialog has visible content: " + str(screen.get_method()))
		if not opened:
			app.close_modal()
			continue
		check(app.active_box.size.y <= 660 and app.active_box.get_global_rect().end.y <= 720, "dialog fits the viewport")
		check(app.content_scroll.get_v_scroll_bar().max_value >= app.content_scroll.get_v_scroll_bar().page, "dialog can scroll when necessary")
		if screen == view.base_info:
			check(app.active_box.size.y < 350, "short base dialog shrinks")
			await screenshot("base_compact")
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
	check(app.toast_back.get_global_rect().position.y >= view.start.get_global_rect().end.y, "large-text notice below combat buttons")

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
	var remaining: int = battle.commands_left
	press(KEY_Q)
	check(battle.commands_left == remaining and app.aim_tool.is_empty(), "Q on empty wave preserves charges")
	model.combat.spawn({"enemy": model.data.enemies[0].id, "lane": 0, "distance": 80.0})
	var enemy: Dictionary = battle.enemies[0]
	enemy.target = guard.id
	var distance: float = enemy.distance
	model.combat.move_enemies()
	check(enemy.distance == distance, "a blocked melee contact stops moving")
	var hp: int = enemy.hp
	press(KEY_Q)
	check(enemy.hp < hp and battle.commands_left == remaining - 1 and app.aim_tool.is_empty(), "Q deals damage immediately and spends one charge")
	guard.hp -= 20
	var injured_hp: int = guard.hp
	press(KEY_W)
	check(guard.hp == injured_hp + 14 and battle.commands_left == remaining - 2 and app.aim_tool.is_empty(), "W immediately heals one injured guardian")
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
