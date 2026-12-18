extends SceneTree

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass

class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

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
	# The round help control intentionally extends 10 px past the sidebar grid; it uses a separate header margin.
	var help: Rect2 = view.get_node("MainHelpButton").get_global_rect()
	check(bounds.end.x == view.start.get_global_rect().end.x and bounds.end.x == 1256
		and help.end.x == 1266 and help.end.y < bounds.position.y, "sidebar/start align and help retains its header margin")
	var previous_bottom := bounds.position.y
	for section in sidebar.get_children():
		var rect: Rect2 = section.get_global_rect()
		var gap: float = 0.0 if section == sidebar.get_child(0) else sidebar.get_theme_constant("separation")
		check(rect.position.y == previous_bottom + gap and rect.size.x == bounds.size.x,
			"sidebar section has even spacing and full width: " + str(section.name))
		previous_bottom = rect.end.y
	var levels := find_text(shortcuts, "战役关卡") as Button
	var info := sidebar.find_child("BattleInfo", true, false) as Button
	var forecast := sidebar.find_child("WaveForecast", true, false) as Button
	check(levels != null and find_text(shortcuts, "战报") == null and info != null and info.text == "本局信息"
		and forecast != null and info.get_global_rect().position.y == forecast.get_global_rect().position.y,
		"battle info beside forecast replaces permanent report shortcut")
	for button in shortcuts.get_children():
		check(bounds.encloses(button.get_global_rect()), "shortcut fits inside the sidebar: " + button.text)

func open_reports() -> bool:
	await click(app.main_view.find_child("BattleLevels", true, false).get_global_rect().get_center())
	var selector := app.modal.find_child("CampaignChapterSelector", true, false) as OptionButton
	if selector == null:
		return false
	var catalog = app.model.campaign
	var fifth: int = catalog.visit_index.G041
	var target: Dictionary = catalog.journey_pages[fifth]
	for i in selector.item_count:
		if selector.get_item_metadata(i) == target.region:
			selector.select(i)
			selector.item_selected.emit(i)
			break
	await frames()
	var visits := app.modal.find_child("CampaignVisitSelector", true, false) as OptionButton
	if visits == null or visits.get_item_index(fifth) < 0:
		return false
	var index := visits.get_item_index(fifth)
	visits.select(index)
	visits.item_selected.emit(index)
	await frames()
	var recent := app.modal.find_child("CampaignRecentReports", true, false) as Button
	if recent == null or not recent.is_visible_in_tree():
		return false
	await click(recent.get_global_rect().get_center())
	return app.content_body != null and find_text(app.modal_actions, "返回选关") != null

func check_loss() -> void:
	# Lane first; the single most damaging wave globally must not eclipse a heavier combined lane.
	var rows := [
		{"wave": 5, "lane": 0, "amount": 4}, {"wave": 3, "lane": 1, "amount": 2},
		{"wave": 2, "lane": 1, "amount": 2}, {"wave": 0, "lane": 2, "amount": 1},
		{"wave": 1, "lane": 2, "amount": 3}
	]
	var ranked: Dictionary = app.s4_menu.report_loss({"leaks": rows, "contacts": [{"damage": 40}]})
	check(ranked == {"lane": 1, "wave": 2, "amount": 2, "count": 1, "lane_amount": 4, "lane_count": 2, "total": 12},
		"A07 tied lanes use hits then index; wave chosen only from that lane")
	rows.reverse()
	check(app.s4_menu.report_loss({"leaks": rows}) == ranked, "A07 ranking independent of report order")
	rows.append({"wave": 3, "lane": 1, "amount": 0})
	var tied: Dictionary = app.s4_menu.report_loss({"leaks": rows})
	check(tied.get("wave") == 3 and tied.get("count") == 2 and tied.get("amount") == 2,
		"A07 wave tie uses number of leaks without inventing loss")
	for entry in [{}, {"leaks":[]}, {"leaks":[{"wave":0, "lane":0, "amount":0}]},
			{"leaks":[rows[0], {"wave":1,"lane":1}]}, {"leaks":[{"amount":5, "wave":0}]}, {"leaks":[{"amount":2, "lane":1}]}]:
		check(app.s4_menu.report_loss(entry).is_empty(), "A07 no worst lane without complete positive loss")

func check_reports(battle: Dictionary) -> void:
	check_loss()
	const Snapshot = preload("res://scripts/garden_guard/s7_report_snapshot.gd")
	var dual := {"kind":"dual", "hp":[0, 5]}
	for gate in ["G125", "G275"]:
		var config: Dictionary = app.model.level(gate).mechanics
		var names: Array = config.dual.names
		var details := Snapshot.goal_lines(app.model, dual, {"mechanics":config})
		check(details.size() == 1 and names[0] in details[0] and names[1] in details[0],
			"A06 dual uses both current basket names " + gate)
	check(Snapshot.goal_lines(app.model, {"kind":"harvest"}, {"harvest_count":1}) == PackedStringArray(["已收获 1 / 2 株"])
		and Snapshot.goal_lines(app.model, {"kind":"harvest"}, {}).is_empty(), "A09 no fabricated harvest denominator in legacy record")
	var profile: Dictionary = app.model.state.profile
	var original_reports: Array = profile.reports
	profile.reports = []
	var empty := await open_reports()
	check(empty and find_text(app.content_body, "暂无战报") != null, "A09 empty archive stays empty during unarchived play")
	if empty:
		await screenshot("report_empty")
		press(KEY_ESCAPE)
		await frames()
		check(app.campaign_view.chapter == 4 and app.modal.find_child("CampaignRecentReports", true, false) != null,
			"A09 empty archive returns to originating chapter")
	app.close_modal()
	var leaks := []
	for wave in range(7):
		for lane in range(5):
			leaks.append({"wave": wave, "lane": lane, "amount": 1})
	leaks.append({"wave": 0, "lane": 4, "amount": 2})
	profile.reports = [
		{"level": "G006", "outcome": "victory", "leaks": leaks, "goal": {"kind":"survive", "result":"success"},
			"damage": 0, "heal": 9, "shield_absorbed": 4, "tool_hits": 3, "push_distance": 52.5, "seal_absorbed": 1, "harvest": 3},
		{"level": "L01", "outcome": "defeat", "commands": [{"id": "focus"}]},
		{"level": "OLD_LEVEL", "outcome": "victory", "goal": {"kind":"dual", "hp":[2, 5]}, "leaks": [],
			"mechanics":[{"kind":"boss_defeated", "boss":"iron_shell", "wave":4}]},
	]
	var before: Dictionary = app.model.state.duplicate(true)
	for large_text in [false, true]:
		app.model.state.settings.large_text = large_text
		app.refresh_text_size()
		await frames()
		var info := app.main_view.find_child("BattleInfo", true, false) as Button
		if info != null:
			await click(info.get_global_rect().get_center())
		var route_name: String = app.model.level().recipe.name
		check(app.modal_open and find_text(app.content_body, "布阵中") != null and find_text(app.content_body, route_name) != null
			and app.modal.find_child("ReportLiveData", true, false) != null and find_text(app.content_body, "查看详情") == null,
			"A06 current phase and route are accessible separately from the archive")
		press(KEY_ESCAPE)
		await frames()
		check(not app.modal_open and info != null and info.has_focus(), "A06 close returns to battle info")
		var opened := await open_reports()
		check(opened, "A09 campaign CTA opens reports")
		if not opened:
			app.close_modal()
			break
		check(app.content_body.get_child_count() == 3 and find_text(app.content_body, "布阵中") == null,
			"A09 exactly three archived rows without active prep")
		check(find_text(app.content_body.get_child(0), "守住了") != null and find_text(app.content_body.get_child(1), "未守住") != null
			and find_text(app.content_body.get_child(2), "守住双筐") != null and find_text(app.content_body, "OLD_LEVEL") == null,
			"A09 victory, defeat and oldest unknown-level snapshot retained without internal IDs")
		await screenshot("report_list_large" if large_text else "report_list")
		for index in 3:
			var detail := app.content_body.find_child("ReportOpen%d" % index, true, false) as Button
			check(detail != null, "A09 archived row has a detail action")
			if detail == null:
				break
			app.content_scroll.ensure_control_visible(detail)
			await frames()
			await click(detail.get_global_rect().get_center())
			var back := find_text(app.modal_actions, "返回战报列表")
			check(back != null and back.get_global_rect().end.y <= app.active_box.get_global_rect().end.y,
				"A09 back is fixed in detail footer")
			if back == null:
				break
			if index == 0:
				check(find_text(app.content_body, "漏防 36 次 · 实际损失 37 点") != null, "A07 actual leak sum")
				check(find_text(app.content_body, "第 1 波 · 第 5 路　｜　漏防 2 次 · 损失 3 点") != null, "A07 repeated leaks by wave and lane")
				var scrollbar: VScrollBar = app.content_scroll.get_v_scroll_bar()
				check(scrollbar.max_value > scrollbar.page, "long report scrolls independently of actions")
				if large_text:
					await screenshot("report_detail_large")
				scrollbar.value = scrollbar.max_value - scrollbar.page
				await frames()
				var last_row := find_text(app.content_body, "第 7 波 · 第 5 路")
				check(last_row != null and app.content_scroll.get_global_rect().has_point(last_row.get_global_rect().get_center()),
					"last leak row is reachable by scrolling")
				check(find_text(app.content_body, "有效伤害　0") != null and find_text(app.content_body, "后推距离　52.5") != null,
					"zero and fractional recorded values are visible")
			elif index == 1:
				check(find_text(app.content_body, "使用指令　1 次") != null and find_text(app.content_body, "漏防与实际损失未记录") != null
					and find_text(app.content_body, "有效伤害") == null and find_text(app.content_body, "守住仓库") == null,
					"A09 missing snapshot data is not a hit, zero, or current goal")
			else:
				check(find_text(app.content_body, "上路粮筐 2") != null and find_text(app.content_body, "下路粮筐 5") != null
					and find_text(app.content_body, "漏防 0 次 · 实际损失 0 点") != null
					and find_text(app.content_body, "第 4 波　厚壳石犰已击败") != null,
					"A09 third detail uses saved baskets, explicit zero and one-based boss event")
				await screenshot("report_snapshot_large" if large_text else "report_snapshot")
			if index == 1:
				press(KEY_ESCAPE)
				await frames()
			else:
				await click(back.get_global_rect().get_center())
			var row := app.content_body.find_child("ReportOpen%d" % index, true, false) as Button
			check(app.content_body.get_child_count() == 3 and row != null and row.has_focus(), "A09 back to same list and row")
		var close := find_text(app.modal_actions, "返回选关")
		if close != null:
			await click(close.get_global_rect().get_center())
		var recent := app.modal.find_child("CampaignRecentReports", true, false) as Button
		check(recent != null and recent.has_focus() and app.campaign_view.chapter == 4, "A09 list returns to original chapter and CTA focus")
		app.close_modal()
	check(battle == before.battle and profile.reports == before.profile.reports and profile.coins == before.profile.coins
		and profile.settled == before.profile.settled, "archive views leave battle, history, settlement, and wallet unchanged")
	profile.reports = original_reports
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	await frames()

func run() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():
		quit(2)
		return
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://combat_ui_isolated"
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames()
	var model: RefCounted = app.model
	var view: Control = app.main_view
	app.model.state.settings.tutorial = false
	app.new_mission(false, "G001")
	await frames()
	var battle: Dictionary = model.state.battle
	if "--reports-only" in OS.get_cmdline_user_args():
		await check_reports(battle)
		await finish("reports")
		return
	check_sidebar(view)
	await screenshot("battle_sidebar")
	await click(find_text(view, "战役关卡").get_global_rect().get_center())
	check(app.modal_open and app.modal.find_child("CampaignChapterSelector", true, false) != null, "sidebar levels opens the campaign")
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
	for removed_entry in ["移除守卫","草案","基地说明","图鉴"]:
		check(not find_text(view,removed_entry),"battlefield omits " + removed_entry)
	for entry in ["路线设施","战役关卡"]:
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
		# Content modals leave at least 20 logical pixels on both sides of the 720 px viewport.
		var modal_rect: Rect2 = app.active_box.get_global_rect()
		check(modal_rect.size.y <= 680 and modal_rect.position.y >= 20 and modal_rect.end.y <= 700, "dialog fits the viewport")
		check(app.content_scroll.get_v_scroll_bar().max_value >= app.content_scroll.get_v_scroll_bar().page, "dialog can scroll when necessary")
		if screen == app.s4_menu.tools:
			await screenshot("tools_cards")
		var dialog_bounds: Rect2 = app.active_box.get_rect()
		var scroll_bounds: Rect2 = app.content_scroll.get_rect()
		var action_bounds: Rect2 = app.modal_actions.get_rect()
		app.notify("提示在独立图层")
		await frames()
		check(not app.toast_back.get_global_rect().intersects(app.active_box.get_global_rect()), "short notification stays outside the dialog")
		app.notify("多行提示\n出现时弹窗和滚动区保持原位\n底部按钮仍可正常点击")
		await frames()
		check(not app.toast_back.get_global_rect().intersects(app.modal_actions.get_global_rect()), "notification leaves dialog actions clear")
		check(app.active_box.get_rect() == dialog_bounds and app.content_scroll.get_rect() == scroll_bounds
			and app.modal_actions.get_rect() == action_bounds, "showing a multiline notification leaves dialog layout unchanged")
		app.toast_time = 0
		await frames()
		check(app.active_box.get_rect() == dialog_bounds and app.content_scroll.get_rect() == scroll_bounds
			and app.modal_actions.get_rect() == action_bounds, "expiring a notification leaves dialog layout unchanged")
		app.close_modal()

	check(model.place("bigmouth", 0), "deploy a guardian to celebrate the victory")
	var winning_guard: Dictionary = battle.guardians[0]
	battle.phase = "goal"
	battle.wave = model.level().waves.size()
	battle.goal_deferred = true
	battle.harvest_count = 1
	battle.plots[0] = model.crop(battle.plot_crops[0]).main_waves
	var coins_before: int = model.state.profile.coins
	var quote: Dictionary = model.Economy.battle_quote(battle.level, battle.level not in model.state.profile.cleared)
	var expected_coins: int = quote.base + quote.chapter + quote.replay
	view.plot_action(0)
	await frames()
	check(battle.phase == "victory" and "G001" in model.state.profile.cleared, "final harvest settles and unlocks the next level")
	check(app.battle_result_effect != null and not app.modal_open and app.battle_result_effect.won,
		"victory feedback plays over the field before the result dialog")
	check(model.state.profile.coins == coins_before + expected_coins,
		"victory coins are already credited while the animation plays")
	await create_timer(0.40).timeout
	var celebrant = view.nodes.get(winning_guard.id)
	check(celebrant != null and celebrant.position == model.pad_position(winning_guard.pad)
		and celebrant.sprite.position.y + celebrant.foot_offset * celebrant.sprite.scale.y < celebrant.ground_y,
		"a surviving guardian jumps without moving its sort anchor")
	check(not app.resource_badges.visible and find_text(app.battle_result_effect, "守住了！") != null
		and find_text(app.battle_result_effect, "通关奖励") == null,
		"the field responds once and leaves the posted amount to the sheet")
	await screenshot("victory_feedback")
	press(KEY_SPACE)
	await frames()
	check(app.battle_result_effect == null and model.state.profile.coins == coins_before + expected_coins,
		"skipping victory feedback clears the effect and preserves the single payout")
	check(find_text(app.active_box, "到账 +" + model.Economy.format(expected_coins)) != null and app.resource_badges.get_child_count() == 0,
		"the only result sheet shows the exact credited reward without overlapping floats")
	check(app.modal_open and app.modal_actions.get_child_count() == 3 and app.modal_actions.get_child(0).text == "重新挑战"
		and app.modal_actions.get_child(1).text == "返回选关" and app.modal_actions.get_child(2).text == "下一关", "next level is the rightmost action")
	var result_center: Vector2 = app.active_box.get_global_rect().get_center()
	var board_center: Vector2 = view.board.get_global_rect().get_center()
	check(result_center.distance_to(board_center) < 1, "battle result is centered on the board")
	app.toast_time = 0
	await frames()
	# The result plate is a content modal now: it must hug its own content
	# instead of reserving a fixed page height, and every row must stay whole.
	var plate: Rect2 = app.active_box.get_global_rect()
	var content_bounds: Rect2 = app.content_layout.get_global_rect()
	check(plate.size.y <= content_bounds.size.y + 46.0,
		"battle result plate hugs the content column")
	var clipped := 0
	for row in app.content_body.get_children():
		if row is Control and row.visible and row.get_combined_minimum_size().y > row.size.y + 1.5:
			clipped += 1
	check(clipped == 0, "no result row is vertically clipped")
	check(app.modal_actions.get_global_rect().end.y <= plate.end.y - 8.0,
		"result actions stay inside the plate")
	check(plate.position.y >= app.main_view.board.get_global_rect().position.y
		and plate.end.y <= view.command_note.get_global_rect().position.y,
		"result plate keeps the level sign and the battle bar uncovered")
	await screenshot("result_compact")
	app.close_modal()
	battle.phase = "prep"
	battle.wave = 0
	check(model.recall(winning_guard.id), "clear the formation for the next checks")
	app.model.state.settings.large_text = true
	app.refresh_text_size()
	app.notify("行动提示不盖住战场底部操作按钮")
	await frames()
	check_sidebar(view)
	await screenshot("battle_sidebar_large")
	check(app.toast_back.get_rect().end.y == view.command_note.get_rect().end.y
		and not app.toast_back.get_rect().intersects(view.speed_button.get_rect()), "large-text notice stays docked beside combat buttons")
	var shop: Button = view.get_node("CosmeticShopButton")
	var arcade: Button = view.get_node("ArcadeMenuButton")
	const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
	# Journal paints the shirt before the text and mounts the gamepad in a separate leading badge.
	var gamepad := false
	for art in arcade.find_children("*", "TextureRect", true, false):
		if art.texture != null and art.texture == Journal.texture("color/gamepad"):
			gamepad = art.is_visible_in_tree() and art.get_global_rect().end.x < arcade.get_global_rect().get_center().x
	check(shop.get_meta("centered_icon_bound", false) and shop.get_meta("centered_icon_id", "") == "color/shirt"
		and Journal.texture("color/shirt") != null and shop.get_theme_stylebox("normal").content_margin_left >= 20 and gamepad,
		"shop and arcade have leading icons")
	for button in [shop, arcade]:
		var overlaps := false
		for other in view.get_children():
			if other is Button and other != button and button.get_rect().intersects(other.get_rect()):
				overlaps = true
		check(not overlaps, "navigation icon button fits with large text: " + button.text)

	# First deployment correctly locks Q/W. Earn their requirements in the fixture, then start a fresh snapshot.
	check(not model.tool_open("whistle_focus") and not model.tool_open("radish_aid"), "new player has no early skill access")
	for skill in ["whistle_focus", "radish_aid"]:
		var gate: String = model.campaign.progression.tools_after[skill]
		if not gate in model.state.profile.cleared:
			model.state.profile.cleared.append(gate)
	check(not model.tool_open("whistle_focus") and not model.tool_open("radish_aid"), "current deployment keeps its permissions")
	app.new_mission(false, "G001")
	battle = model.state.battle
	await frames()
	check(model.tool_open("whistle_focus") and model.tool_open("radish_aid"), "both skills open on the next deployment")
	model.farm(0)
	var food: int = battle.food
	var recruit: Button = view.guard_buttons.filter(func(button): return button.actor_id == "bigmouth")[0]
	battle.form = "route_recruit"
	view.refresh()
	check(recruit.get_node("RecruitCost").text == "1粮" and recruit.tooltip_text.contains("1粮"), "route talent updates the existing recruit card")
	check(model.place("bigmouth", 0) and battle.food == food - 1, "placement deducts the displayed discounted price")
	check(model.recall(battle.guardians[0].id), "discounted test recruit can be removed")
	battle.form = ""
	view.refresh()
	check(recruit.get_node("RecruitCost").text == "2粮", "removing the route talent restores the display price")
	check(model.place("bigmouth", 0), "bigmouth can recruit")
	check(battle.food == food - 2 and model.stats("bigmouth").damage == 8 and model.stats("bigmouth").interval_ticks == 21, "rebalanced price and attack profile")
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
	enemy.hp = maxi(enemy.hp, model.whistle_damage() + 1)
	var hp: int = enemy.hp
	press(KEY_Q)
	check(enemy.hp < hp and battle.food == 2 and battle.commands_left == remaining - 1 and app.aim_tool.is_empty(), "Q deals damage immediately and spends grain and one charge")
	guard.hp -= 40
	var injured_hp: int = guard.hp
	press(KEY_W)
	check(guard.hp == injured_hp + 32 and battle.food == 0 and battle.commands_left == remaining - 2 and app.aim_tool.is_empty(), "W immediately heals one injured guardian")
	press(KEY_Q)
	check(battle.commands_left == 0, "empty charges cannot be spent")
	view.refresh_skills(battle)
	check("集火6秒" in view.skill_names[0].text and "用完" in view.skill_states[0].text, "focus timer coexists with depleted charges")
	check("指向敌人" in view.tool_buttons[0].tooltip_text and "生命比例" in view.tool_buttons[1].tooltip_text, "quick cast targeting explained")
	await screenshot("whistle_focus")
	var focused := battle.duplicate(true)
	focused.tick = focused.focus_until - 1
	view.refresh_skills(focused)
	check("集火1秒" in view.skill_names[0].text, "last focus tick rounds up")
	focused.enemies[0].hp = 0
	view.refresh_skills(focused)
	check("集火" not in view.skill_names[0].text, "no countdown on lethal cast")
	focused.enemies[0].hp = 1
	focused.tick = focused.focus_until
	view.refresh_skills(focused)
	check("集火" not in view.skill_names[0].text, "focus timer expires at the simulation boundary")
	view.refresh_skills(battle)

	if not "G010" in model.state.profile.cleared:model.state.profile.cleared.append("G010")
	var recruit_gate: String = model.campaign.progression.recruit_after.longneck
	if recruit_gate not in model.state.profile.cleared:
		model.state.profile.cleared.append(recruit_gate)
	# Pin the S5 trial revisions. Their authored successors have different spawn schedules.
	model.campaign.overrides.G011=model.campaign.base_level("G011", 1)
	model.campaign.cached_levels.erase("G011")
	app.new_mission(false,"G011")
	model.state.battle.wave=1
	await frames()
	check(view.throw_preview.visible and "10 物理" in view.throw_preview.text,"pilot preparation has a damage preview")
	await click(view.throw_preview.get_global_rect().get_center())
	check(view.throw_preview.button_pressed,"pilot preview toggles from the battlefield")
	app.s4_menu.wave_details()
	await frames()
	check(find_text(app.content_body,"0.00s 果壳投筐怪 · 远投 10 物理")!=null,"wave details show the named pilot spawn")
	app.close_modal()
	check(model.can_recruit("longneck") and model.place("longneck",1),"place a pilot target after clearing its recruitment gate")
	check(model.start_wave(),"start pilot for native feedback")
	app.paused=true
	model.tick()
	await frames()
	check(not view.throw_preview.visible and view.entry_cues.visible,"live cue replaces prep preview")
	check(not model.state.battle.enemies.is_empty() and view.nodes.has(model.state.battle.enemies[0].id)
		and view.nodes[model.state.battle.enemies[0].id].sprite.animation=="windup","battle actor plays the new windup art")
	await screenshot("shell_thrower_windup")
	for i in range(24):model.tick()
	await frames()
	check(model.state.battle.get("seed_projectiles",[]).size()==1,"new seed is in flight")
	for i in range(5):model.tick()
	await frames()
	check(not app.modal_open,"projectile is visible without a storage modal")
	await screenshot("shell_thrower_flight")
	for i in range(5):model.tick()
	app.present_events()
	check(find_text(view.board,"生命 −10")!=null,"pilot damage has a separate health caption")

	var previous_battle: Dictionary = model.state.battle
	app.campaign_view.show_chapter(2)
	await frames()
	var replay_button := find_text(app.modal_actions, "重玩本关") as Button
	check(replay_button != null, "chapter browser offers replay of the current level")
	if replay_button != null:
		await click(replay_button.get_global_rect().get_center())
		var confirm := app.active_box.find_child("RestartConfirm", true, false) as Button
		check(confirm != null and is_same(model.state.battle, previous_battle), "chapter replay waits for confirmation")
		if confirm != null:
			await click(confirm.get_global_rect().get_center())
		var restarted: Dictionary = model.state.battle
		check(not app.modal_open and restarted.level == "G011" and restarted.phase == "prep",
			"replay returns to preparation for the current level even while browsing another chapter")
		check(restarted.id != previous_battle.id and restarted.wave == 0
			and restarted.guardians.is_empty() and restarted.enemies.is_empty(),
			"replay starts a fresh deployment from the first wave")
		check(restarted.seed == previous_battle.seed and restarted.route == previous_battle.route,
			"replay keeps the current route and seed")

	if not "G031" in model.state.profile.cleared:model.state.profile.cleared.append("G031")
	model.campaign.overrides.G032=model.campaign.base_level("G032", 1)
	model.campaign.cached_levels.erase("G032")
	app.new_mission(false,"G032")
	model.state.battle.wave=3
	for pad in [11,6,7]:check(model.place("bigmouth",pad),"place a bigmouth on the reported formation")
	var lower_tank: Dictionary=model.state.battle.guardians[0]
	check(model.start_wave(),"start G032 wave four with the reported all-bigmouth formation")
	app.paused=true
	var flight_seen:=false
	var throw_damage:=0
	for i in range(220):
		model.tick()
		var flight: Array=model.state.battle.get("seed_projectiles",[])
		if not flight_seen and not flight.is_empty() and model.state.battle.tick==flight[0].land-4:
			flight_seen=true
			check(flight[0].to==lower_tank.id,"the seed is aimed at the lower bigmouth")
			await frames()
			await screenshot("shell_thrower_bigmouth_flight")
		for event in model.events:
			if event.kind=="s5_throw_hit" and event.to==lower_tank.id:throw_damage+=event.hp_lost
	check(flight_seen and throw_damage==10,"the reported formation sees a launched seed and 10 damage after physical resistance")

	if not "G099" in model.state.profile.cleared:model.state.profile.cleared.append("G099")
	# Revision 2 is the authored single armored thrower finale, not today's regional boss.
	model.campaign.overrides.G100=model.campaign.base_level("G100", 2)
	model.campaign.cached_levels.erase("G100")
	app.new_mission(false,"G100")
	model.state.battle.wave=model.level().waves.size()-1
	await frames()
	check(view.throw_preview.visible and "×1" in view.throw_preview.text,"G100 previews the finale thrower")
	check(view.throw_preview.tooltip_text.count("路")>=1,"late preparation identifies the throwing lane")
	app.s4_menu.wave_details()
	await frames()
	check(find_text(app.content_body,"披甲 · 远投 10 物理")!=null and find_text(app.content_body,"物抗10%")!=null,"late wave details show actual thrower armor and damage")
	app.close_modal()
	check(model.place("longneck",1) and model.start_wave(),"start G100 to inspect the armored actor")
	app.paused=true
	var finale: Array = model.wave_queue().filter(func(s):return s.enemy=="shell_thrower")
	check(finale.size() == 1, "the selected finale actually contains one armored thrower")
	if not finale.is_empty():
		for i in range(finale[0].at_tick+1):model.tick()
	await frames()
	var armored: Array=model.state.battle.enemies.filter(func(e):return e.actor=="shell_thrower")
	check(not armored.is_empty() and view.nodes[armored[0].id].armor==10,"armored thrower has its battle badge")

	app.new_mission(false, "G001")
	battle = model.state.battle
	app.paused = true
	check(model.place("bigmouth", 0) and model.start_wave(), "start a battle to verify terminal leak feedback")
	battle.hp = 1
	battle.shield = 0
	model.combat.spawn({"enemy": model.wave_queue()[0].enemy, "lane": 0, "distance": model.path_length(0)})
	app.combat_step()
	var defeat: Control = app.battle_result_effect
	check(battle.phase == "defeat" and model.defeat_pending() and not battle.get("report_saved", false)
		and defeat != null and not defeat.won and not app.modal_open,
		"the terminal leak leaves outcome pending and starts feedback before the sheet")
	check(find_text(defeat, "萝卜仓失守") != null, "defeat feedback names the failed objective")
	await create_timer(0.52).timeout
	await screenshot("defeat_feedback")
	await create_timer(1.05).timeout
	check(is_instance_valid(defeat) and defeat == app.battle_result_effect and not app.modal_open
		and defeat.duration == 5.0 and defeat.heading.modulate.a == 1.0, "loss remains readable after old 1.1s cue")
	if is_instance_valid(defeat):
		var deadline: int = defeat.started_usec + 6000000
		while is_instance_valid(app.battle_result_effect) and Time.get_ticks_usec() < deadline:
			await process_frame
	await frames()
	check(app.battle_result_effect == null and app.modal_open and find_text(app.active_box, "守护未完成") != null,
		"defeat automatically opens the result dialog when feedback finishes")
	var retry := find_text(app.modal_actions, "重新开始本关")
	check(retry is Button, "defeat offers a same-route retry")
	if retry is Button:
		await click(retry.get_global_rect().get_center())
		var confirm := app.active_box.find_child("RestartConfirm", true, false) as Button
		check(confirm != null and model.defeat_pending(), "restart waits for confirmation")
		if confirm != null:
			await click(confirm.get_global_rect().get_center())
	check(model.state.battle.phase == "prep" and model.state.battle.id != battle.id and not app.modal_open,
		"retry returns to deployment with a fresh battle")

	battle = model.state.battle
	battle.phase = "goal"
	battle.goal_deferred = true
	model.state.settings.reduced_motion = true
	app.start_or_resume()
	var gentle: Control = app.battle_result_effect
	check(gentle != null and gentle.reduced_motion and gentle.duration == 5.0
		and find_text(gentle, "收获不足") != null, "reduced motion preserves harvest failure reading time")
	if gentle != null:
		await frames()
		await click(gentle.center)
	check(app.battle_result_effect == null and app.modal_open, "a click skips the reduced-motion effect")

	app.close_modal()
	app.new_mission(false, "G001")
	battle = model.state.battle
	battle.wave = model.level().waves.size()
	battle.after_rewards = "victory"
	var reward_source: String = battle.id + "_last_card"
	model.offer(reward_source)
	model.next_reward()
	app.show_reward()
	app.reward_ready_at = 0
	app.s4_menu.select_reward(battle.candidates[0], reward_source)
	check(battle.phase == "victory" and app.battle_result_effect != null and not app.modal_open,
		"the last reward card hands off to victory feedback")
	app.switch_mode("garden")
	await create_timer(0.95).timeout
	check(app.battle_result_effect == null and not app.modal_open, "leaving the field cancels the pending result dialog")
	app.switch_mode("main")
	check(app.battle_result_effect == null and app.modal_open, "returning to a completed mission opens the summary without replay")

	await finish("combat_ui_feedback")

func finish(scope: String) -> void:
	await frames()
	app.audio.stop_all()
	var result := {"scope": scope, "assertions": assertions, "failures": failures}
	var report := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	report.store_string(JSON.stringify(result))
	report.close()
	print(JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
