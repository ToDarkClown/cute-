extends "res://tests/s7_2_mechanics_test.gd"

func replay_legacy() -> void:
	var model := preview("G099")
	var b: Dictionary = model.state.battle
	b.erase("tactics_revision")
	b.report.erase("facility_events")
	var original_cost := int(model.facility_cost("pod_trap"))
	check(original_cost == 3 and model.facility_targets("pod_trap") == 8, "进行中旧档使用原始价格和范围")
	check(model.equip_facility(0, "pod_trap"), "旧豆荚入场")
	model.place("bigmouth", 0)
	model.start_wave()
	clear_queue(model)
	model.finish_wave()
	check(b.facilities.is_empty(), "旧设施仅在购买波保留")
	check(model.start_mission(false, "G099", "", false, true)
		and not model.persistent_facilities(), "重试冻结原战术版本")

func closest_on_lane(model: RefCounted, lane: int) -> float:
	var target: Vector2 = model.facility_position(lane)
	var best_distance := 0.0
	var smallest := INF
	for i in range(int(model.path_length(lane)) + 1):
		var point: Vector2 = model.enemy_position({"lane": lane, "distance": float(i)})
		var distance := target.distance_squared_to(point)
		if distance < smallest:
			smallest = distance
			best_distance = i
	return best_distance

func test_persistence() -> void:
	var model := preview("G099")
	var b: Dictionary = model.state.battle
	check(model.persistent_facilities() and model.facility_cost("pod_trap") == 2, "全新出征启用新价格与规则")
	var opening: int = b.food
	check(model.equip_facility(0, "root_trap") and model.equip_facility(0, "") and b.food == opening, "本波开打前撤回全额退粮")
	check(model.equip_facility(0, "pod_trap"), "豆荚可正常采购")
	var paid: int = b.facilities[0].paid
	check(paid > 0 and b.food == opening - paid and not model.equip_facility(0, "pod_trap"), "单槽不能重复购买")
	check(model.place("bigmouth", 0) and model.start_wave(), "带有设施正常开波")
	clear_queue(model)
	var distance := closest_on_lane(model, 0)
	for i in range(6):
		model.combat.spawn({"enemy":"slime", "lane":0, "distance":distance})
	var attacks: Array = []
	model.combat.facilities(attacks)
	model.combat.facilities(attacks)
	check(attacks.size() == 4 and b.report.facility_events.size() == 1 and b.facilities[0].state == "used",
		"豆荚一波只攻击一次，最多四个目标")
	check(b.report.facility_events[0].targets.size() == 4, "战报与实际触发目标一致")
	var resumed := roundtrip(model, "facility_used")
	check(resumed.state.battle.facilities == b.facilities, "耗尽状态和原付款读回")
	var resumed_attacks: Array = []
	resumed.combat.facilities(resumed_attacks)
	check(resumed_attacks.is_empty(), "读档不能重复触发")
	b.enemies.clear()
	opening = b.food
	model.finish_wave()
	check(b.facilities.size() == 1 and b.facilities[0].state == "armed" and b.facilities[0].wave_id == 1
		and b.facilities[0].installed_wave == 0 and b.food <= opening + 1, "下波恢复，旧付款和购买波冻结")
	resumed = roundtrip(model, "facility_rearmed")
	check(resumed.state.battle.facilities == b.facilities, "待开波的恢复状态可保存")
	while b.phase == "reward":
		model.choose_upgrade(b.candidates[0])
	check(model.start_wave(), "恢复后的下一波可开始")
	clear_queue(model)
	model.combat.spawn({"enemy":"slime", "lane":0, "distance":distance})
	var second: Array = []
	model.combat.facilities(second)
	check(second.size() == 1 and b.report.facility_events.size() == 2, "同一设施可在第二波真实触发")
	b.enemies.clear()
	model.finish_wave()
	while b.phase == "reward":
		model.choose_upgrade(b.candidates[0])
	opening = b.food
	check(model.equip_facility(0, "") and b.food == opening and b.facilities.is_empty(), "撤下已部署设施不重复返还投资")
	check(model.start_mission(false, "G099", "", false, true) and model.state.battle.facilities.is_empty()
		and model.persistent_facilities(), "重试清空布设并沿用新版规则")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	replay_legacy()
	test_persistence()
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures}, "\t"))
	output.close()
	print("S7-2B facilities: ", assertions, " assertions; ", failures)
	quit(0 if failures.is_empty() else 1)
