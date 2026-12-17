extends "res://tests/s7_3a_escort_entry_test.gd"
## UI and save boundary fixtures. The campaign gate supplies full battle trajectories.

func has_battle_failure(fragment: String) -> bool:
	var board: Control = app.main_view.board
	var feedback := board.get_node_or_null("BattleFailureFloat") as Control
	if feedback == null:
		return false
	var value := feedback.get_node("Value") as Label
	return fragment in value.text and feedback.is_visible_in_tree() \
		and feedback.mouse_filter == Control.MOUSE_FILTER_IGNORE and value.mouse_filter == Control.MOUSE_FILTER_IGNORE \
		and board.get_global_rect().encloses(value.get_global_rect()) and not fragment in app.toast.text

func check_order_and_failures() -> void:
	var b := launch("G035")
	var m: RefCounted = app.model
	var view: Control = app.main_view
	await frames()
	check(view.farm_order_title.text == "本关订单" and view.farm_order_counts.size() == b.mechanics.orders.size(),
		"Each authored order has an icon and visible progress in the farm")
	var intro: Button = view.find_child("DismissOrderIntro", true, false)
	check(intro != null and intro.is_visible_in_tree(), "First order has dismissible inline instructions")
	var shortcuts: Control = view.find_child("BattleShortcuts", true, false)
	check(shortcuts.get_global_rect().end.y <= view.start.get_global_rect().position.y + 1.0,
		"First-order guidance preserves access to the shortcuts")
	app.clear_notice()
	await capture_state("g035-orders.png", b, {"orders": b.mechanics.orders, "shipped": b.goal.shipped})
	if intro != null:
		await click(intro)
		view.rebuild()
		await frames()
		check(view.find_child("DismissOrderIntro", true, false) == null, "Dismissed guidance stays dismissed on rebuild")
	var plot: Button = view.find_child("Plot1", true, false)
	var shipment: Button = plot.get_node_or_null("ShipCrop")
	if shipment == null:
		check(false, "G035 first plot exposes a shipping button")
		return
	var food: int = b.food
	var id: String = b.plot_crops[0]
	var before_ship: int = b.goal.shipped.get(id, 0)
	await click(shipment)
	check(b.goal.shipped.get(id, 0) == before_ship + 1 and b.food == food, "Shipping consumes crop and awards no food")
	check("%d/" % (before_ship + 1) in view.farm_order_counts[id].text, "Farm progress refreshes from delivery")
	app.choose_seed(0)
	await frames()
	check(find_text(app, "订单还需"), "Seed selection marks pending orders")
	app.close_modal()
	m.farm(0, false, "daikon")
	view.refresh()
	var saved_plots: Array = b.plots.duplicate()
	await click_point(plot.get_global_transform_with_canvas() * Vector2(plot.size.x * .5, 38))
	check(has_battle_failure("作物未成熟") and b.plots == saved_plots and b.food == food, "Immature click gives battlefield feedback without changing state")
	b.plot_crops[0] = "edamame"
	b.plots[0] = 3
	view.refresh()
	await click(shipment)
	check(has_battle_failure("不需要这种作物") and b.food == food and b.plots[0] == 3, "Wrong crop shipment is rejected")
	var gain: int = m.plot_harvest_food(0)
	await click_point(plot.get_global_transform_with_canvas() * Vector2(plot.size.x * .5, 38))
	check(b.food == food + gain and b.plots[0] < 0, "Harvest grants its exact displayed yield")

	b.food = 0
	view.refresh()
	var recruit: Button = view.guard_buttons.filter(func(button): return button.actor_id == "bigmouth")[0]
	await click(recruit)
	check(has_battle_failure("筹备粮不足，还需 %d 粮" % m.definition("bigmouth").cost) and b.food == 0 and b.guardians.is_empty(),
		"Recruit with no food shows the exact deficit on the battlefield")
	await create_timer(.18).timeout
	var shortage_label: Label = view.board.get_node("BattleFailureFloat/Value")
	for float_node in app.resource_badges.get_children():
		var balance_label: Label = float_node.get_node("Value")
		check(not shortage_label.get_global_rect().intersects(balance_label.get_global_rect()),
			"Food shortage stays readable alongside balance floats")
	await capture_state("guard-food-shortfall.png", b, {"food": b.food})
	b.food = 40
	check(m.place("bigmouth", 0), "Fixture deploys an initial defender")
	view.refresh()
	await click(recruit)
	food = b.food
	await click_point(view.board.get_global_transform_with_canvas() * m.pad_position(0))
	check(has_battle_failure("部署位置已占用") and b.food == food and b.guardians.size() == 1,
		"Clicking an occupied pad while carrying another guard rejects deployment")
	var board: Control = view.board
	var empty_ground := Vector2(8, board.size.y * .5)
	check(view.nearest_pad(empty_ground) == -1, "Empty ground is outside all deployment pads")
	await click_point(board.get_global_transform_with_canvas() * empty_ground)
	check(has_battle_failure("请选择草垫守位") and view.selected == "bigmouth" and b.food == food,
		"Clicking empty ground explains the target and keeps the selected guard")
	var occupied: Vector2 = m.pad_position(0)
	var drag_data := {"actor": "bigmouth"}
	check(board._can_drop_data(occupied, drag_data), "The board receives a rejected drag to show its reason")
	board._drop_data(occupied, drag_data)
	check(has_battle_failure("部署位置已占用") and b.food == food and b.guardians.size() == 1,
		"Dropping on an occupied pad gives the same feedback without charging food")
	await create_timer(.18).timeout
	await capture_state("guard-pad-occupied.png", b, {"pad": 0, "food": food})
	view.cancel_drag()
	for pad in range(1, m.team_cap()):
		check(m.place("bigmouth", pad), "Fill actual roster slot %d" % pad)
	view.refresh()
	food = b.food
	app.commit("", "")
	app.clear_notice()
	app.dismiss_resource_floats()
	await click(recruit)
	var capacity: String = "%d/%d" % [m.team_cap(), m.team_cap()]
	check(has_battle_failure(capacity) and app.main_view.command_note.visible
		and b.food == food and b.guardians.size() == m.team_cap() and app.resource_badges.get_child_count() == 0,
		"Capacity feedback uses the active cap and leaves the command note and balance alone")
	await capture_state("guard-capacity.png", b, {"capacity": capacity, "food": food})
	var feedback: Control = board.get_node("BattleFailureFloat")
	var initial_y := feedback.position.y
	await create_timer(.25).timeout
	check(feedback.modulate.a >= .99 and (is_equal_approx(feedback.position.y, initial_y) if m.state.settings.reduced_motion else feedback.position.y < initial_y),
		"Feedback stays readable and respects reduced motion")
	await create_timer(1.85).timeout
	check(not is_instance_valid(feedback), "Battle feedback fades out and frees itself")

	# The last wave has cleared; the remaining ordered crop is already mature.
	b.goal.shipped = b.mechanics.orders.duplicate()
	b.goal.shipped[id] -= 1
	b.plot_crops[0] = id
	b.plots[0] = m.crop(id).main_waves
	b.wave = m.level().waves.size() - 1
	b.phase = "battle"
	m.finish_wave()
	view.refresh()
	app.clear_notice()
	check(b.phase == "goal" and "请补交" in view.farm_order_title.text and shipment.visible and shipment.text == "补交",
		"Last-wave shipment is conspicuous and waits for a player choice")
	await capture_state("g035-final-delivery.png", b, {"pending": MechanismUI.order_missing(m, b)})
	var goal_snapshot: Dictionary = m.state.duplicate(true)
	food = b.food
	await click(shipment)
	check(b.phase == "victory" and b.food == food and m.orders_complete() and not shipment.visible,
		"Supplementary shipment wins only once and clears the order action")
	m.state = goal_snapshot
	m.state.battle.plots[0] = -1
	m.complete_goal()
	check(m.state.battle.phase == "defeat" and m.crop_name(id) in app.defeat_reason(m.state.battle),
		"An impossible order fails and names the missing crop")

func check_facility_limit() -> void:
	var b := launch("G099")
	var m: RefCounted = app.model
	check(m.equip_facility(0, "root_trap"), "Start with one installed facility")
	app.s4_menu.facilities(0)
	await frames()
	var buttons: Array = app.content_body.find_children("*", "Button", true, false)
	var again := buttons.filter(func(button): return button.text == "再次布设")
	check(again.size() == 1, "Existing facility can be clicked for rejection feedback")
	var food: int = b.food
	if not again.is_empty():
		await click(again[0])
		check("设施数量已达上限" in app.toast.text and b.food == food and b.facilities.size() == 1,
			"Repeated facility attempt shows the actual one-per-route limit")
	app.close_modal()

func start_boss_fixture(id: String) -> Dictionary:
	var b := launch(id)
	var m: RefCounted = app.model
	var entry := MechanismUI.boss_appearance(m.level())
	b.food = 26
	b.wave = entry.wave - 1
	var lane: int = entry.lane
	var entry_point: Vector2 = m.enemy_position({"distance": 85.0, "lane": lane})
	var pads := range(m.map_data().pads.size())
	pads.sort_custom(func(a, c):
		var first: float = m.pad_position(a).distance_squared_to(entry_point)
		var second: float = m.pad_position(c).distance_squared_to(entry_point)
		return first < second)
	for index in range(mini(5, m.team_cap())):
		m.place(["bigmouth", "healer", "mushroom", "deepseek", "longneck"][index], pads[index])
	check(m.start_wave(), id + " enters an authored boss wave")
	app.main_view.refresh()
	return b

func check_boss_art(id: String) -> void:
	var b := start_boss_fixture(id)
	var m: RefCounted = app.model
	var spec := MechanismUI.Mechanics.boss_spec(b.mechanics.boss)
	var warning := false
	var phase_two := false
	for unused in range(1450):
		if b.phase != "battle":
			break
		m.tick()
		var enemy := MechanismUI.lived_boss(b)
		if enemy.is_empty():
			continue
		if not warning and enemy.boss.warning_until >= b.tick:
			warning = true
			app.main_view.sync_actors()
			var view: Node2D = app.main_view.nodes.get(enemy.id)
			var rect := MechanismUI.boss_bar_rect(view.head_anchor(), app.main_view.board.size, m.state.settings.large_text)
			check(Rect2(Vector2.ZERO, app.main_view.board.size).encloses(rect)
				and app.main_view.find_child("BossHealthHUD", true, false) == null, id + " draws a bounded, non-Control boss bar")
			await capture_state(id.to_lower() + "-warning.png", b, {"hp": enemy.hp, "boss": enemy.boss,
				"threshold": spec.threshold, "status": MechanismUI.boss_status(b, enemy), "bar": str(rect)})
		if not phase_two and enemy.boss.phase == 2:
			phase_two = true
			check(enemy.hp * 100 <= enemy.max_hp * spec.threshold, id + " enters its configured second phase")
			await capture_state(id.to_lower() + "-phase2.png", b, {"hp": enemy.hp, "boss": enemy.boss, "threshold": spec.threshold})
		if warning and phase_two:
			break
	check(warning, id + " previews a real warning with its combat timer")

func check_boss_snapshot() -> void:
	var battle := start_boss_fixture("G250")
	var m: RefCounted = app.model
	var boss := {}
	for unused in range(230):
		m.tick()
		boss = MechanismUI.lived_boss(battle)
		if not boss.is_empty() and boss.boss.warning_until > battle.tick:
			break
	check(not boss.is_empty() and boss.boss.warning_until > battle.tick, "Save checkpoint contains an active live boss windup")
	var restored := reload_battle("g250-windup")
	if restored.is_empty():
		return
	var restored_boss := MechanismUI.lived_boss(restored.battle)
	check(restored.battle.mechanics.boss.tactics_revision == 1 and restored_boss.boss.skill_phase == boss.boss.skill_phase,
		"New tactics version and telegraphed phase survive a validated disk round trip")
	var outcomes := []
	for speed in [1.0, 2.0, 3.0]:
		m.state = restored.duplicate(true)
		var clock := Clock.new()
		for unused in range(170):
			clock.advance(.05 / speed, speed, func():
				m.tick()
				return true)
		outcomes.append(m.normalize(m.state.battle))
	check(outcomes[0] == outcomes[1] and outcomes[1] == outcomes[2], "Boss clock, enemies and attacks agree at all speeds after reload")
	check(m.start_mission(false, "G250", "", false, true) and m.state.battle.mechanics.boss.tactics_revision == 1
		and m.state.battle.enemies.is_empty(), "Retry keeps the tactics revision and resets the boss")

	var newest: Dictionary = m.campaign.entries.G250
	var old: Dictionary = m.campaign.base_level("G250", newest.revision - 1)
	if old.is_empty():
		check(false, "Previous G250 authored revision is addressable")
		return
	m.campaign.overrides.G250 = old
	battle = start_boss_fixture("G250")
	for unused in range(180):
		m.tick()
		if not MechanismUI.lived_boss(battle).is_empty():
			break
	check(not battle.mechanics.boss.has("tactics_revision"), "Historical boss keeps its original mechanics")
	var legacy := reload_battle("g250-old")
	check(not legacy.is_empty() and legacy.battle.mechanics.boss == battle.mechanics.boss, "Legacy boss loads without new fields")

func check_bar_input() -> void:
	var battle := start_boss_fixture("G100")
	var m: RefCounted = app.model
	var boss := {}
	for unused in range(220):
		m.tick()
		boss = MechanismUI.lived_boss(battle)
		if not boss.is_empty() and boss.boss.warning_until > battle.tick:
			break
	if boss.is_empty():
		check(false, "Input fixture contains the live boss bar")
		return
	var view: Control = app.main_view
	view.sync_actors()
	var actor: Node2D = view.nodes[boss.id]
	var bar := MechanismUI.boss_bar_rect(actor.head_anchor(), view.board.size, m.state.settings.large_text)
	var pad: int = range(battle.route.pads.size()).filter(func(i): return not battle.guardians.any(func(g): return g.pad == i))[0]
	# A hit-test fixture places a legal prep pad underneath the actual drawn bar.
	battle.phase = "prep"
	var point := bar.get_center()
	battle.route.pads[pad] = [point.x, point.y]
	battle.food = 10
	view.refresh()
	var before: int = battle.guardians.size()
	check(view.select_recruit("bigmouth"), "Select a defender for the overlap fixture")
	await click_point(view.board.get_global_transform_with_canvas() * point)
	check(battle.guardians.size() == before + 1 and battle.guardians.back().pad == pad,
		"Mouse click through the actual boss bar deploys on the underlying pad")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args or not "--preview" in args:
		quit(2)
		return
	evidence = args[0].get_base_dir()
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames(18)
	root.size = Vector2i(1024, 576) if "--qa-compact" in args else Vector2i(1280, 720)
	if "--qa-compact" in args:
		app.model.state.settings.reduced_motion = true
	await frames()
	await check_order_and_failures()
	await check_facility_limit()
	for id in ["G050", "G100", "G150", "G200", "G250", "G300"]:
		await check_boss_art(id)
	await check_bar_input()
	check_boss_snapshot()
	app.audio.stop_all()
	app.queue_free()
	await frames()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions": assertions, "failures": failures,
		"screenshots": screenshots, "frames": observed}, "\t"))
	file.close()
	quit(0 if failures.is_empty() else 1)
