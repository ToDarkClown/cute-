extends "res://tests/s7_campaign_editor_test.gd"

var screenshots: Array[String] = []
var evidence: String

func frames(count: int = 5) -> void:
	for index in count:
		await process_frame

func find_text(parent: Node, fragment: String) -> bool:
	if (parent is Label or parent is Button) and parent.is_visible_in_tree() and fragment in parent.text:
		return true
	for child in parent.get_children():
		if find_text(child, fragment):
			return true
	return false

func screenshot(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await frames()
	var bitmap := root.get_texture().get_image()
	var saved := bitmap != null and not bitmap.is_empty() and bitmap.save_png(evidence.path_join(filename)) == OK
	check(saved, "截图 " + filename)
	if saved:
		screenshots.append(filename)

func click(control: Control) -> void:
	var point := control.get_global_transform_with_canvas() * (control.size * .5)
	await click_point(point)

func click_point(point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var input := InputEventMouseButton.new()
		input.position = point
		input.global_position = point
		input.button_index = button
		input.pressed = pressed
		root.push_input(input, true)
		await process_frame

func check_facility_input() -> void:
	var model: RefCounted = app.model
	check(model.start_campaign_preview("G099", false, false, "C"), "可进入设施点击测试关卡")
	var socket: Vector2 = model.facility_position(0)
	var guard_pad := socket + Vector2(24, 44)
	# Reproduce a socket inside the guardian's body hit box, above its pad radius.
	model.state.battle.route.pads[0] = [guard_pad.x, guard_pad.y]
	model.state.battle.food = 100
	check(model.place("bigmouth", 0), "可在设施旁放置守卫")
	var view: Control = app.main_view
	view.rebuild()
	await frames()
	var guard: Dictionary = view.guard_at(socket)
	check(guard.get("actor") == "bigmouth", "设施中心与守卫命中区域重叠")
	var board_transform: Transform2D = view.board.get_global_transform_with_canvas()
	var motion := InputEventMouseMotion.new()
	motion.position = board_transform * socket
	root.push_input(motion, true)
	check(view.hovered_facility == 0 and view.board.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND,
		"设施旁有守卫时，悬停仍高亮设施并显示手形光标")
	await click_point(board_transform * socket)
	check(app.modal_open and find_text(app.content_body, "路线 1 · 空置"), "左键命中重叠区域时打开设施所属路线")
	app.close_modal()
	await click_point(board_transform * (guard_pad - Vector2(0, 26)))
	check(not app.modal_open and view.selected_guard_id == guard.get("id", -2), "点击设施范围外的守卫仍可选中守卫")
	await click_point(board_transform * socket, MOUSE_BUTTON_RIGHT)
	check(app.modal_open and find_text(app.content_body, "生命"), "重叠区域的右键仍可打开守卫属性")
	app.close_modal()
	check(model.equip_facility(0, "root_trap"), "设施可在相邻守卫旁布设")
	view.refresh()
	await click_point(board_transform * socket)
	check(app.modal_open and find_text(app.content_body, "再次布设") and view.selected_guard_id == -1,
		"选中守卫后仍可点击已布设设施")
	app.close_modal()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args or not "--preview" in args or not "--campaign-level=S7M04" in args:
		quit(2)
		return
	evidence = args[0].get_base_dir()
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames(18)
	root.size = Vector2i(1280, 720)
	await frames()
	var model: RefCounted = app.model
	var begin := app.find_child("S72BeginDeployment", true, false) as Button
	check(model.state.battle.level == "S7M04" and app.modal_open and begin != null, "隔离样板入口先展示出征简报")
	check(find_text(app, "交货消耗作物") and find_text(app, "白萝卜 0/2"), "简报显示订单与粮食取舍")
	await screenshot("01-order-briefing.png")
	if begin != null:
		begin.pressed.emit()
	await frames()
	var plot := app.main_view.find_child("Plot1", true, false) as Button
	var shipment := plot.get_node_or_null("ShipCrop") as Button
	check(shipment != null and shipment.visible and "收获" in plot.get_node("PlotAction").text, "成熟作物同时提供收粮和交货")
	await screenshot("02-order-controls.png")
	var food: int = model.state.battle.food
	if shipment != null:
		await click(shipment)
	check(model.state.battle.goal.shipped.get("daikon", 0) == 1 and model.state.battle.food == food, "点击交货只推进订单，外层收粮按钮未收到点击")
	check("1/2" in app.main_view.farm_order_counts.daikon.text and "订单 1/" in app.main_view.phase_goal.text, "菜地显示分作物进度，任务区显示总进度")

	var shortcuts: GridContainer = app.main_view.find_child("BattleShortcuts", true, false)
	for button in shortcuts.get_children():
		if button.text == "战报":
			await click(button)
			break
	await frames()
	var fold := app.find_child("ReportMechanics", true, false) as FoldableContainer
	check(app.modal_open and fold != null and fold.folded and find_text(app.content_body, "查看详情"),
		"战报首页同时提供折叠的关卡机制和本场战报")
	check(app.main_view.find_child("S72MechanismBrief", true, false) == null, "战场已合并独立的关卡机制按钮")
	if fold != null:
		await click(fold)
		await frames()
		check(not fold.folded and find_text(fold, "白萝卜 1/2") and find_text(fold, "来敌威胁"),
			"在战报展开机制可查看实际交货进度和来敌威胁")
	app.close_modal()

	await app.open_editor("S7M02")
	var editor: Control = app.editor_layer
	check(editor.draft.id == "S7M02" and editor.visible, "现有编辑器可打开隔离护送样板")
	var source := editor.find_child("MechanicsConfig", true, false) as TextEdit
	var config: Dictionary = editor.draft.mechanics.duplicate(true)
	config.briefing = "测试简报：护送站点与伏击预览。"
	source.text = JSON.stringify(config)
	editor.apply_mechanics_json(source)
	check(editor.draft.mechanics.briefing == config.briefing and model.Campaign.validate(editor.draft).is_empty(), "编辑机制 JSON 应用到草稿并通过目录校验")
	editor.undo()
	check(editor.draft.mechanics.briefing != config.briefing, "机制编辑可撤销")
	editor.redo()
	check(editor.draft.mechanics.briefing == config.briefing, "机制编辑可重做")
	var tabs := editor.find_children("*", "TabContainer", true, false)
	if not tabs.is_empty():
		tabs[0].current_tab = 2
	await screenshot("03-escort-editor.png")
	var validation := editor.find_children("*", "Button", true, false)
	for button in validation:
		if button.text == "验证游玩":
			button.pressed.emit()
			break
	await frames()
	check(app.modal_open and find_text(app, config.briefing) and find_text(app, config.escort.stops[0].name), "编辑器草稿简报使用已编辑的内容及站点")
	begin = app.find_child("S72BeginDeployment", true, false)
	var snapshot: Dictionary = model.state.duplicate(true)
	if begin != null:
		begin.pressed.emit()
	await frames()
	check(not editor.visible and model.state.battle.mechanics.briefing == config.briefing and model.state.battle.editor_preview,
		"验证出征使用正式战斗入口与当前草稿")
	check("运菜车" in app.main_view.phase_goal.text, "护送进度在战场可读")
	await screenshot("04-escort-stations.png")
	await app.open_editor("S7M02")
	check(model.state == snapshot and editor.visible, "离开验证恢复样板原战斗和粮食")
	app.close_editor()
	app.close_modal()

	check(model.start_campaign_preview("S7M06", false, false, "C"), "双筐样板可出征")
	app.main_view.rebuild()
	var names: Array = model.state.battle.mechanics.dual.names
	check(names[0] in app.main_view.phase_goal.text and names[1] in app.main_view.phase_goal.text, "双筐 HUD 各显示名称与生命")
	await screenshot("05-dual-goals.png")
	check(model.start_campaign_preview("S7M10", false, false, "C"), "首领样板可出征")
	app.main_view.rebuild()
	app.campaign_view.show_mechanics(model.level())
	await frames()
	check(find_text(app, "厚壳石犰") and find_text(app, "半血后"), "首领简报显示名字、弱点与阶段规则")
	await screenshot("06-boss-briefing.png")
	app.close_modal()
	var battle: Dictionary = model.state.battle
	var waves: Array = model.level().waves
	battle.wave = waves.find_custom(func(row): return row.spawns.any(func(spawn): return spawn.get("boss", false)))
	check(battle.wave >= 0 and model.place("bigmouth", 0), "可从真实首领波部署预警取证夹具")
	app.start_or_resume()
	app.paused = true
	var warned := false
	for tick in range(220):
		if battle.phase != "battle":
			break
		model.tick()
		warned = battle.enemies.any(func(enemy): return enemy.get("boss", {}).get("warning_until", -1) >= battle.tick)
		if warned:
			break
	check(warned, "实战时钟触发首领预警")
	if warned:
		app.present_events()
		app.main_view.sync_actors()
		app.main_view.refresh()
		await screenshot("07-boss-warning.png")
	model.state.battle.phase = "victory"
	app.start_or_resume()
	check(app.modal_open and find_text(app, "守护胜利") and model.state.battle.id not in model.state.profile.settled,
		"隔离样板无需钱包流水即可查看战报")
	app.close_modal()
	await check_facility_input()
	app.queue_free()
	await frames()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "screenshots": screenshots}, "\t"))
	file.close()
	quit(0 if failures.is_empty() else 1)
