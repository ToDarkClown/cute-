extends "res://tests/s5_campaign_test.gd"

func preview(id: String, historic_revision: int = -1) -> RefCounted:
	var model := Model.new()
	if historic_revision > 0:
		var archived: Dictionary = model.campaign.base_level(id, historic_revision)
		check(not archived.is_empty(), id + " 历史修订仍可读取")
		if not archived.is_empty():
			model.campaign.overrides[id] = archived
	check(model.start_campaign_preview(id, false, false, "C"), id + " 隔离出征")
	return model

func roundtrip(model: RefCounted, suffix: String) -> RefCounted:
	var store := Store.new()
	store.folder = "user://s7_2_mechanics_" + suffix
	var saved := store.save(model.state)
	check(saved, suffix + " 快照入盘 " + store.error)
	var disk: Variant = store.load_state() if saved else null
	check(disk is Dictionary, suffix + " 快照读回 " + store.error)
	var resumed := Model.new()
	resumed.campaign.enable_samples()
	resumed.campaign.install(resumed)
	resumed.state = disk if disk is Dictionary else model.state.duplicate(true)
	check(resumed.state.battle.get("mechanics", {}) == model.state.battle.get("mechanics", {}), suffix + " 机制配置保留")
	return resumed

func clear_queue(model: RefCounted) -> void:
	var b: Dictionary = model.state.battle
	b.spawn_cursor = model.wave_queue().size()
	b.enemies.clear()

func test_escort() -> void:
	var model := preview("S7M02")
	var b: Dictionary = model.state.battle
	check(model.place("bigmouth", 0) and model.start_wave(), "护送按正式入波部署")
	clear_queue(model)
	model.tick()
	check(b.phase == "battle" and b.goal.cart.distance > 0 and not b.goal.cart.arrived, "清场后继续实际行驶")
	while b.goal.cart.wait_left < 0 and b.tick < 900:
		model.tick()
	check(b.goal.cart.wait_left > 0, "第一站需要真实装卸计时")
	var resumed := roundtrip(model, "escort")
	for i in range(b.goal.cart.wait_left + 2):
		model.tick()
		resumed.tick()
	check(b.phase == resumed.state.battle.phase and b.goal.cart == resumed.state.battle.goal.cart, "站点跨存档按同样的帧推进")
	check(b.goal.cart.segment_done and not b.goal.cart.arrived and b.wave == 1, "中转站进入下一波准备")
	check(resumed.start_mission(false, "S7M02", "", false, true), "护送可正常重试")
	check(resumed.state.battle.goal.cart.stop_index == 0 and resumed.state.battle.goal.cart.distance == 0.0
		and resumed.state.battle.goal.cart.hp == resumed.state.battle.goal.cart.max_hp, "重试清空车程与伤害")

func test_cart_final_tick() -> void:
	var model := preview("S7M02")
	check(model.place("bigmouth", 0), "最终站测试布阵")
	var b: Dictionary = model.state.battle
	b.wave = model.level().waves.size() - 1
	check(model.start_wave(), "开始最后路段")
	clear_queue(model)
	var cart: Dictionary = b.goal.cart
	cart.stop_index = b.wave
	cart.distance = model.path_length(model.escort_lane())
	cart.wait_left = 1
	model.combat.spawn({"enemy":"slime", "lane":model.escort_lane(), "distance":cart.distance - 12.0, "cart_hunter":true})
	var enemy: Dictionary = b.enemies[0]
	enemy.cooldown = 0
	cart.hp = 1
	# Keep the blocker off the last stretch so the attack can resolve.
	b.guardians[0].hp = 0
	model.tick()
	check(b.phase == "defeat" and b.goal.result == "cart_lost" and not cart.arrived, "同帧摧毁优先于运输完成")
	check(not model.settle_defeat() and not b.has("defeat_reward"), "样板战败无永久金币")
	check(model.start_mission(false, "S7M02", "", false, true), "战败后重试")
	b = model.state.battle
	model.place("bigmouth", 0)
	b.wave = model.level().waves.size() - 1
	model.start_wave()
	clear_queue(model)
	cart = b.goal.cart
	cart.stop_index = b.wave
	cart.distance = model.path_length(model.escort_lane())
	cart.wait_left = 1
	model.combat.spawn({"enemy":"slime", "lane":model.escort_lane(), "distance":0.0})
	model.tick()
	check(cart.arrived and b.phase == "battle", "抵达后仍需处理剩余来敌")
	b.enemies[0].hp = 0
	var coins: int = model.state.profile.coins
	model.tick()
	check(b.phase == "victory" and model.state.profile.coins == coins and b.get("coins_earned", -1) == 0
		and "S7M02" not in model.state.profile.cleared, "真实到站及清场后获胜，无正式结算")

func test_orders() -> void:
	var model := preview("S7M04")
	var b: Dictionary = model.state.battle
	var food: int = b.food
	check(model.can_ship_order(0), "初始成熟订单作物可选择交货")
	model.ship_order(0)
	check(b.food == food and b.plots[0] == -1 and b.goal.shipped.daikon == 1
		and not model.can_ship_order(0) and b.harvest_count == 0, "交货占用成熟作物且不发粮、不重入")
	var resumed := roundtrip(model, "order")
	check(resumed.state.battle.goal.shipped == b.goal.shipped, "订单进度读回")
	b.phase = "goal"
	b.goal_deferred = true
	for id in b.mechanics.orders:
		b.goal.shipped[id] = b.mechanics.orders[id]
		b.goal.shipped[id] -= 1
		var index: int = b.plot_crops.size() - 1
		b.plot_crops[index] = id
		b.plots[index] = model.crop(id).main_waves
		model.ship_order(index)
	check(b.phase == "victory" and model.orders_complete(), "最后一笔任务货物完成独立胜利条件")
	var failed := preview("S7M05")
	failed.state.battle.phase = "goal"
	failed.state.battle.plots.fill(-1)
	failed.complete_goal()
	check(failed.state.battle.phase == "defeat" and failed.state.battle.goal.result == "failed_harvest", "末波无成熟货物时明确失败")

func test_boss() -> void:
	var model := preview("S7M11")
	var b: Dictionary = model.state.battle
	var wave_index: int = model.level().waves.find_custom(func(w): return w.spawns.any(func(s): return s.get("boss", false)))
	model.place("bigmouth", 0)
	b.wave = wave_index
	model.start_wave()
	clear_queue(model)
	var boss_spawn: Dictionary = model.wave_queue().filter(func(s): return s.get("boss", false))[0]
	model.combat.spawn(boss_spawn)
	var enemy: Dictionary = b.enemies[0]
	enemy.hp = floori(enemy.max_hp / 2.0)
	for i in range(34):
		model.tick()
	check(enemy.boss.phase == 2 and enemy.boss.warning_until > b.tick, "生命阈值进入第二阶段并给出可反应预警")
	var resumed := roundtrip(model, "boss")
	var resumed_b: Dictionary = resumed.state.battle
	check(resumed_b.enemies[0].boss == enemy.boss, "预警及首领阶段读回")
	enemy.control_until = b.tick + 5
	model.tick()
	check(enemy.boss.warning_until == -1 and b.report.mechanics.any(func(e): return e.kind == "boss_interrupt"), "正式控制状态作用于预警")
	enemy.hp = 0
	model.tick()
	check(b.goal.boss_defeated, "首领击败写入战斗目标")
	var escape_enemy: Dictionary = resumed_b.enemies[0]
	escape_enemy.distance = resumed.path_length(escape_enemy.lane)
	resumed.tick()
	check(resumed_b.phase == "defeat" and resumed_b.goal.result == "boss_escaped", "逃逸结果不可误判胜利")

func test_order_defeat_quote() -> void:
	# Use a formal run so the sample-mode restriction cannot hide a payout.
	var model := Model.new()
	profile_for(model, "G099")
	check(model.start_mission(false, "G099"), "从正式关检查交货败局")
	var balance: int = model.state.profile.coins
	var ledger: Dictionary = model.state.profile.economy.duplicate(true)
	var b: Dictionary = model.state.battle
	var waves: Array = model.level().waves
	b.grown_waves = range(waves.size())
	for wave in waves:
		for spawn in wave.spawns:
			b.kills += 3 if spawn.enemy == "sprout_slime" else 1
	b.phase = "defeat"
	var ordinary: int = model.defeat_quote(b)
	b.mechanics = {"orders": {"daikon": 2}}
	b.goal.shipped = {}
	var missed: int = model.defeat_quote(b)
	b.goal.shipped.daikon = 1
	var partial: int = model.defeat_quote(b)
	b.goal.shipped.daikon = 2
	check(ordinary == 0 and missed == 0 and partial == 0 and model.defeat_quote(b) == 0,
		"有击杀和过波时，普通、欠单、交部分和已交齐的败局都不计金币")
	check(not model.settle_defeat() and not b.has("defeat_reward") and model.state.profile.coins == balance
		and model.state.profile.economy == ledger, "交货进度不触发战败补偿或流水")

func test_individual_rules() -> void:
	var model := preview("S7M08")
	var b: Dictionary = model.state.battle
	model.farm(0)
	check(model.place("longneck", 0), "低雾对照准备远程物理守卫")
	var guard: Dictionary = b.guardians[0]
	model.start_wave()
	clear_queue(model)
	model.combat.spawn({"enemy": "slime", "lane": 0})
	var enemy: Dictionary = b.enemies[0]
	var raw: Dictionary = model.combat.action(guard.id, enemy.id, 20, guard.actor)
	var obscured: int = model.combat.apply_attack(raw, {})
	enemy.hp = enemy.max_hp
	b.mechanics.rules = []
	var clear_hit: int = model.combat.apply_attack(raw, {})
	check(obscured == 14 and clear_hit == 20, "低雾独立削减守卫远距物伤 30%")
	enemy.hp = enemy.max_hp
	enemy.distance = 56.0 * 5.0
	b.mechanics.rules = ["rain_channels"]
	model.combat.move_enemies()
	check(is_equal_approx(enemy.slow, 0.35), "雨渠在湿地对普通来敌减速 35%")
	enemy.distance = 56.0 * 5.0
	b.mechanics.rules = []
	model.combat.move_enemies()
	check(is_equal_approx(enemy.slow, 0.15), "相同湿地的旧值保持 15%")
	var convoy := preview("S7M09")
	b = convoy.state.battle
	convoy.combat.spawn({"enemy": "roller", "lane": 0})
	enemy = b.enemies[0]
	for i in range(28):
		convoy.combat.move_enemies()
	check(enemy.charge_warning == 28, "急行车队提前达到蓄力阈值并使用新预警时长")
	enemy.charge_warning = 0
	enemy.free_ticks = 0
	enemy.distance = 0.0
	b.mechanics.rules = []
	for i in range(28):
		convoy.combat.move_enemies()
	check(enemy.charge_warning == 0, "关闭规则仍保持旧蓄力阈值")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		quit(2)
		return
	var model := Model.new()
	var formal: Array = model.campaign.ids()
	var samples: Array = model.campaign.s7_2_sample_ids()
	check(formal.size() >= 100 and formal[99] == "G100" and samples.size() == 12
		and not samples.any(func(id): return id in formal), "旧主线编号与隔离样板目录分离")
	check(not model.start_mission(false, "S7M01"), "普通出征不可直接进入样板")
	var old := preview("G067", 2)
	check(not old.state.battle.has("mechanics") and old.state.battle.goal.cart.hp == 6, "G067 历史护送沿用原车规则")
	var legacy := roundtrip(old, "legacy_escort")
	check(not legacy.state.battle.has("mechanics"), "旧护送存档回读取原机制")
	test_escort()
	test_cart_final_tick()
	test_orders()
	test_boss()
	test_order_defeat_quote()
	test_individual_rules()
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures}, "\t"))
	output.close()
	print("S7-2 mechanics: ", assertions, " assertions; ", failures)
	quit(0 if failures.is_empty() else 1)
