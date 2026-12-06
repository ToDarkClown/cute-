extends "res://tests/s5_campaign_test.gd"

const AppScene := preload("res://scenes/garden_guard/app.tscn")
const TalentInput := preload("res://tests/s7_talent_input.gd")
var app: Node
var trial: RefCounted
var evidence: Dictionary = {}
var evidence_dir := ""

func frames(count := 5) -> void:
	for i in count:
		await process_frame

func press(parent: Node, id: String) -> bool:
	var button := parent.find_child(id, true, false) as Button
	if button == null or button.disabled:
		check(false, "正式入口按钮可操作：" + id)
		return false
	button.pressed.emit()
	return true

func capture(filename: String, window: Window = null) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await frames()
	var viewport := root if window == null else window
	var bitmap := viewport.get_texture().get_image()
	check(bitmap != null and not bitmap.is_empty() and bitmap.save_png(evidence_dir.path_join(filename)) == OK,
		"写入截图：" + filename)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args or not "--preview" in args:
		quit(2)
		return
	evidence_dir = args[0].get_base_dir()
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(10)
	trial = app.model
	var settings := {"growth":"A", "progress_after":99, "starting_coins":400000,
		"partner_stars":0, "talent_ranks":{}}
	check(trial.start_campaign_preview("G099", false, false, "A", settings), "按工作台配置进入正式 G099")
	check(trial.state.battle.get("growth_ranks", {}).is_empty() and trial.state.profile.tree.is_empty(),
		"模拟通关进度仍可从零天赋、零专精开始")
	check(trial.state.profile.coins == 400000, "钱包按工作台金额独立初始化")
	var base_radius: int = trial.stats("bigmouth").radius
	var first_coins: int = trial.state.profile.coins
	app.s4_menu.talents(app.new_mission.bind(false, "G099"), "带当前成长重新出征")
	await frames()
	TalentInput.click(app.modal.find_child("Talent_roots", true, false), true)
	await frames()
	check(trial.Growth.rank(trial.state.profile, "roots") == 1 and trial.state.profile.coins < first_coins,
		"点正式天赋界面购买扎根，钱包实扣")
	check(trial.stats("bigmouth").radius == base_radius, "已冻结的战前属性仍属于原出征")
	app.new_mission(false, "G099")
	check(trial.stats("bigmouth").radius == base_radius + 8 and "roots" in trial.state.battle.tree,
		"重新出征后扎根实际增加 8 射程")
	evidence["talent"] = {"radius_before":base_radius, "radius_after":trial.stats("bigmouth").radius,
		"cost":first_coins - trial.state.profile.coins}

	var purchase_ranks := []
	for rank in range(1, 4):
		var gate: int = [100, 150, 250][rank - 1]
		trial.preview_growth_after = gate - 1
		check(not trial.growth_offer("spec_mushroom").ready, "%d 星在 G%d 前显示锁定" % [rank, gate])
		trial.preview_growth_after = gate
		app.s4_menu.talents(Callable(), "返回", "spec_mushroom")
		await frames()
		var funds: int = trial.state.profile.coins
		TalentInput.click(app.modal.find_child("Talent_spec_mushroom", true, false), true)
		await frames()
		check(trial.Growth.rank(trial.state.profile, "spec_mushroom") == rank,
			"正式天赋地图双击购买 %d 星专精" % rank)
		if rank == 1 or rank == 3:
			await capture("partner-purchased-%d.png" % rank)
		check(trial.growth_bonus("splash_damage") == rank - 1, "购买后的旧出征继续使用已冻结专精")
		app.new_mission(false, "G099")
		check(trial.growth_bonus("splash_damage") == rank, "新出征的蘑菇次级伤害加成 +%d" % rank)
		purchase_ranks.append({"rank":rank, "gate":gate, "cost":funds - trial.state.profile.coins,
			"splash_bonus":trial.growth_bonus("splash_damage")})
	evidence["specializations"] = purchase_ranks

	app.s4_menu.open_growth_garden()
	await frames(12)
	var before_seconds: int = trial.camp_goals.production_seconds("daikon")
	var before_funds: int = trial.state.profile.coins
	check(app.manage_open() and app.manage_center.page_id == "planting", "打开正式小院建设面板")
	press(app.manage_center, "GardenBuild_irrigation")
	await frames()
	var after_seconds: int = trial.camp_goals.production_seconds("daikon")
	check(trial.Growth.rank(trial.state.profile, "irrigation") == 1 and after_seconds == before_seconds - 6,
		"正式建设购买滴灌，白萝卜生长缩短 6 秒")
	evidence["garden"] = {"seconds_before":before_seconds, "seconds_after":after_seconds,
		"cost":before_funds - trial.state.profile.coins}
	await capture("garden-irrigation.png", app.manage_window)
	app.close_manage_center()
	app.switch_mode("main")
	check(trial.start_campaign_preview("S7M12", false, false, "C", {"partner_stars":0})
		and not trial.state.profile.growth_ranks.keys().any(func(id): return id.begins_with("spec_")),
		"晚期正常档显式关闭专精时不会继承自动购买")
	check(trial.start_campaign_preview("G100", true, false, "C", {"talent_ranks":{"strike":1}, "partner_ranks":{"spec_healer":2}})
		and trial.state.profile.tree.size() == 3 and trial.state.profile.tree.has("roots")
		and trial.state.battle.growth_ranks.get("spec_healer") == 2, "自定义档仅装入指定天赋、前置与专精")
	check(trial.start_campaign_preview("G100", true, false, "A", {"max_talents":true})
		and trial.Growth.items().keys().filter(func(id): return trial.Growth.items()[id].kind == "talents").all(
			func(id): return trial.Growth.rank(trial.state.profile,id) == trial.Growth.items()[id].levels.size()),
		"满天赋包括旧版基础树和全部扩展等级")
	evidence["preview"] = app.preview
	evidence["save_folder"] = app.store.folder
	check(app.preview and app.store.folder == "user://test_garden_guard_s5"
		and not FileAccess.file_exists(app.store.folder.path_join("save.json")), "试玩购买与成长保留在隔离内存")
	app.queue_free()
	await frames()
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions":assertions, "failures":failures, "evidence":evidence}, "\t"))
	output.close()
	quit(0 if failures.is_empty() else 1)
