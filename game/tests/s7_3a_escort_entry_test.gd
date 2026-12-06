extends "res://tests/s7_2b_battle_capture.gd"

const Escort := preload("res://scripts/garden_guard/s7_2_escort_cart.gd")
const SaveStore := preload("res://scripts/garden_guard/save_store.gd")
const Clock := preload("res://scripts/garden_guard/battle_clock.gd")

func late_stretch(id: String, fatal: bool = false) -> Dictionary:
	var b := launch(id)
	var model: RefCounted = app.model
	var lane: int = model.escort_lane()
	var cart: Dictionary = b.goal.cart
	var last: int = model.level().waves.size() - 1
	var segmented: bool = b.get("mechanics", {}).has("escort")
	start_staged_wave(b, last, {0: "bigmouth"})
	# Position a boundary fixture just before the last contact or unloading
	# tick, then run the production escort and enemy update from that tick.
	b.spawn_cursor = model.wave_queue().size()
	cart.spawned = true
	cart.distance = model.path_length(lane) - (.5 if not segmented else 0.0)
	if segmented:
		cart.stop_index = last
		cart.wait_left = 1
	if fatal:
		cart.hp = 1
		model.combat.spawn({"enemy": "slime", "lane": lane, "distance": cart.distance - 16.0, "cart_hunter": segmented})
		b.enemies[-1].cooldown = 0
		b.guardians[0].hp = 0
	else:
		model.combat.spawn({"enemy": "slime", "lane": lane, "distance": 0.0, "cart_hunter": segmented})
	return b

func reload_battle(name: String) -> Dictionary:
	var store := SaveStore.new()
	store.folder = "user://escort-entry-" + name
	check(store.save(app.model.state), name + " writes a valid battle snapshot: " + store.error)
	var loaded: Variant = store.load_state()
	check(loaded is Dictionary, name + " reloads through the save validator: " + store.error)
	return loaded if loaded is Dictionary else {}

func verify_arrival(id: String, take_pictures: bool) -> void:
	var b := late_stretch(id)
	var cart: Escort = app.main_view.escort_cart
	var state: Dictionary = b.goal.cart
	if take_pictures:
		await capture_state("01-doorstep.png", b, {"cart": state, "fixture": "最终站卸货倒计时最后一帧"})
	app.model.tick()
	cart.update_cart(0.0, false)
	check(state.arrived and b.phase == "battle" and not b.enemies.is_empty(), id + " 安全抵达但仍需清场")
	check(cart.visible and cart.delivered and cart.entry_elapsed == 0.0, id + " 进入入仓演出并收起车身状态")
	var full_hp: int = state.hp
	for _tick in range(7):
		app.model.tick()
		cart.update_cart(.05, true)
	var partial := cart.entry_elapsed
	cart.update_cart(.5, false)
	check(is_equal_approx(cart.entry_elapsed, partial), id + " 暂停时保持入仓进度")
	var restored := reload_battle(id + "-entry")
	if not restored.is_empty():
		app.model.state = restored
		b = app.model.state.battle
		app.main_view.rebuild()
		cart = app.main_view.escort_cart
		check(cart.visible and absf(cart.entry_elapsed - partial) < .055, id + " 读档续播当前画面")
	if take_pictures:
		await capture_state("02-through-door.png", b, {"cart": b.goal.cart, "progress_seconds": cart.entry_elapsed})
	for _tick in range(20):
		app.model.tick()
		cart.update_cart(.05, true)
	check(not cart.visible and b.goal.cart.hp == full_hp, id + " 车辆退出且来敌不能再攻击")
	if b.get("mechanics", {}).has("escort"):
		check(b.report.mechanics.filter(func(row): return row.kind == "cart_delivery").size() == 1, id + " 抵达事件仅一次")
	if take_pictures:
		await capture_state("03-inside.png", b, {"cart": b.goal.cart, "visible": cart.visible})
	restored = reload_battle(id + "-done")
	if not restored.is_empty():
		app.model.state = restored
		app.main_view.rebuild()
		cart = app.main_view.escort_cart
		check(not cart.visible, id + " 已入仓读档后车辆不会重现")
		check(app.model.start_mission(false, id, "", false, true), id + " 可按原配置重试")
		app.main_view.rebuild()
		check(app.main_view.escort_cart.visible and not app.model.state.battle.goal.cart.arrived, id + " 重试生成新车")

func verify_fatal(id: String) -> void:
	var b := late_stretch(id, true)
	app.model.tick()
	check(b.phase == "defeat" and b.goal.result == "cart_lost" and not b.goal.cart.arrived, id + " 同帧致命伤害优先于入仓")
	check(not b.goal.cart.has("arrival_tick"), id + " 损毁不写入抵达记录")

func verify_speeds() -> void:
	var signatures := []
	for speed in [1.0, 2.0, 3.0]:
		var b := late_stretch("S7M02")
		var clock := Clock.new()
		var model: RefCounted = app.model
		for unused in range(30):
			clock.advance(.05 / speed, speed, func():
				model.tick()
				return true)
		signatures.append([b.tick, b.goal.cart.distance, b.goal.cart.hp, b.goal.cart.arrival_tick, b.phase])
	check(signatures[0] == signatures[1] and signatures[1] == signatures[2], "1×、2×、3× 的入仓与战斗状态一致")

func verify_decline_reward() -> void:
	var b := launch("G009")
	start_staged_wave(b, 0, {0: "bigmouth"})
	app.model.finish_wave()
	check(b.phase == "reward" and not b.reward_queue.is_empty(), "第一波改良夹具进入实际奖励队列")
	if b.reward_queue.is_empty():
		return
	var source: String = b.reward_queue[0].source
	var before: int = b.food
	app.show_reward()
	while Time.get_ticks_msec() < app.reward_ready_at:
		await process_frame
	var options: Array = app.modal_actions.get_children().filter(func(node): return node is Button and node.text == "跳过本次改良")
	check(options.size() == 1, "正式改良页提供跳过入口")
	if options.is_empty():
		return
	var button: Button = options[0]
	check(button.is_visible_in_tree() and button.size.x > 0.0 and button.size.y > 0.0, "跳过改良在奖励页可见")
	button.pressed.emit()
	check(b.phase == "prep" and b.food == before and b.form.is_empty() and b.upgrades.is_empty(), "确认跳过后继续备战，粮食和改良没有变化")
	check(not app.model.decline_balance_reward(source), "同一改良来源不能重复处理")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	evidence = args[0].get_base_dir()
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames(18)
	root.size = Vector2i(1280, 720)
	await frames()
	await verify_arrival("S7M02", true)
	await verify_arrival("G067", false)
	verify_fatal("S7M02")
	verify_fatal("G067")
	verify_speeds()
	await verify_decline_reward()
	app.queue_free()
	await frames()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "screenshots": screenshots, "frames": observed}, "\t"))
	file.close()
	quit(0 if failures.is_empty() else 1)
