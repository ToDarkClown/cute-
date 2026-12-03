extends "res://tests/s5_campaign_test.gd"
## Checks resource rules across normal entry, retry and old/new save round trips.

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	var m := Model.new()
	profile_for(m, "G099")
	check(m.start_mission(false, "G099"), "G099 正式出征")
	var b: Dictionary = m.state.battle
	check(b.food == 11 and m.team_cap() == 12 and m.stats("longneck").cost == 5, "G099 初粮、人数和长颈价格")
	check(m.place("longneck", 0) and m.place("longneck", 1) and not m.place("longneck", 2) and b.food == 1, "收获前恰好可招两名长颈")
	var first: Dictionary = b.guardians[0]
	check(m.swap_guardian(first.id, 2) and b.food == 1, "换位不产粮")
	check(m.recall(first.id) and b.food == 6 and not m.recall(first.id), "撤回最多返还一次实付粮")
	var ripe_yield: int = m.plot_harvest_food(0)
	m.farm(0)
	m.farm(0, false, "leafy")
	for tick in range(50):
		m.tick()
	check(b.food == 6 + ripe_yield and b.plots[0] == 0 and not m.mature(0), "准备期等待不会重复收获或推进作物")
	var store := Store.new()
	store.folder = "user://test_garden_guard_s7_1b"
	check(store.save(m.state), "新版粮账可保存 " + store.error)
	var saved = store.load_state()
	check(saved is Dictionary and saved.battle == m.normalize(b), "新版粮账和规则快照往返一致")
	if saved is Dictionary:
		m.state = saved
		check(not m.mature(0) and m.state.battle.food == 6 + ripe_yield, "读档不会补发已收获粮食")
		check(m.start_mission(false, "G099", "", false, true), "新版正常重试")
		check(m.state.battle.food == 11 and m.mature(0), "重试重建同一初期状态")
	var previous := Model.new()
	var entry: Dictionary = previous.campaign.entries.G099
	entry.merge(entry.history.back(), true)
	profile_for(previous, "G099")
	check(previous.start_mission(false, "G099"), "作为旧版正式目录进入 G099")
	check(previous.state.battle.food == 36 and previous.stats("longneck").cost == 4 and previous.crop("daikon").main_food == 2, "旧关原初粮、价格与田地")
	check(previous.place("longneck", 0) and previous.start_wave(), "旧版开波")
	for tick in range(20):
		previous.tick()
	var legacy_store := Store.new()
	legacy_store.folder = "user://test_garden_guard_s7_1b_legacy"
	check(legacy_store.save(previous.state), "旧版进行中可保存 " + legacy_store.error)
	var old_battle: Dictionary = previous.normalize(previous.state.battle)
	var old_saved = legacy_store.load_state()
	check(old_saved is Dictionary and old_saved.battle == old_battle, "新版目录载入旧进行中战斗保留快照")
	if old_saved is Dictionary:
		m.state = old_saved
		check(m.stats("longneck").cost == 4 and m.crop("daikon").main_food == 2, "旧进行中战斗的旧数值仍生效")
		check(m.start_mission(false, "G099", "", false, true) and m.state.battle.food == 36, "旧快照重试按原预算")
		check(m.start_mission(false, "G099") and m.state.battle.food == 11, "重新出征切换为新版预算")
	var wave_model := Model.new()
	check(wave_model.start_mission(false, "G001"), "使用早期正式关检查作物生长")
	var wave: Dictionary = wave_model.state.battle
	wave_model.farm(0)
	wave_model.farm(0)
	check(wave_model.place("bigmouth", 0) and wave_model.start_wave(), "开启真实首波")
	for step in range(1600):
		if wave.phase != "battle":
			break
		wave_model.tick()
	check(wave.grown_waves == [0] and wave.plots[0] == 1, "结算成功波次只增加一格进度")
	wave_model.finish_wave()
	check(wave.grown_waves == [0] and wave.plots[0] == 1, "重复结算及进入准备期不会刷新进度")
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"complete":true, "assertions":assertions, "failures":failures}))
	output.close()
	quit(0 if failures.is_empty() else 1)
