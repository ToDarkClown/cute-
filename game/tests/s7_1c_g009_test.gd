extends "res://tests/s5_campaign_test.gd"

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		quit(2)
		return
	var model := Model.new()
	check(model.start_campaign_preview("G009", true), "G009 正式关入口、全守卫、零天赋")
	var battle: Dictionary = model.state.battle
	check(battle.tree.is_empty() and model.can_recruit("claude"), "已具备结界守卫但无天赋")
	model.farm(0)
	check(model.place("claude", 0), "正式部署萝卜猫")
	battle.wave = model.level().waves.size() - 1
	for wave in battle.wave:
		battle.grown_waves.append(wave)
	check(model.start_wave(), "最后一波快进夹具")
	var guardian: Dictionary = battle.guardians[0]
	guardian.hp -= 3
	model.combat.grant_shield(guardian, 2, "harvest")
	model.combat.grant_shield(guardian, 5, "seal")
	model.combat.apply_attack(model.combat.action(-1, guardian.id, 3, "slime", "enemy"), {})
	check(guardian.shield > 0 and guardian.shield < 7, "多来源盾已消耗且尚有剩余")
	var wounds: int = guardian.hp
	var store := Store.new()
	store.folder = "user://test_garden_guard_s7_1c_g009"
	var save_errors: Array[String] = []
	model.economy_persist = func() -> bool:
		var ok := store.save(model.state)
		if not ok:
			save_errors.append(store.error)
		return ok
	var quote := model.Economy.battle_quote("G009", true)
	var before: int = model.state.profile.coins
	var queue: Array = model.wave_queue()
	battle.spawn_cursor = queue.size()
	model.combat.spawn(queue.back())
	battle.enemies[0].hp = 0
	model.tick()
	check(battle.phase == "victory" and battle.kills == 1, "最后一只怪物死亡触发结算")
	check(save_errors.is_empty(), "最终结算写入有效护盾快照")
	check(guardian.hp == wounds and guardian.shield == 0 and guardian.shield_pools.is_empty(), "收尾保留伤势并终止各来源护盾")
	check(model.state.profile.coins == before + quote.base and not model.settle(), "首通仅支付一次")
	var saved: Variant = store.load_state()
	check(saved is Dictionary and saved.battle.phase == "victory" and saved.battle.get("coins_earned") == quote.base, "磁盘恢复最终战斗和到账")
	model.economy_persist = Callable()
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "save_errors": save_errors, "coins": model.state.profile.coins - before}, "\t"))
	output.close()
	quit(0 if failures.is_empty() else 1)
