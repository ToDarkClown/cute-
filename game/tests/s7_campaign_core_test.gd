extends SceneTree

const Model = preload("res://scripts/garden_guard/s5_model.gd")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")
var failures: Array = []
var assertions := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error(message)

func check_guard_replacement() -> void:
	var m := Model.new()
	if not (m.start_mission(false, "G001") and m.place("bigmouth", 0) and m.start_wave()):
		check(false, "阵亡补部署测试能够开波")
		return
	var b: Dictionary = m.state.battle
	var fallen: Dictionary = b.guardians[0]
	m.combat.apply_attack(m.combat.action(-1, fallen.id, 1000, "slime", "enemy"), {})
	check(fallen.hp == 0 and not m.place("bigmouth", 0), "守卫阵亡，但战斗中不能补部署")
	b.spawn_cursor = m.wave_queue().size()
	m.tick()
	while b.phase == "reward":
		if not m.choose_upgrade(b.candidates[0], b.reward_queue[0].source):
			break
	check(b.phase == "prep", "阵亡后进入下一波准备期")
	var store := Store.new()
	store.folder = "user://test_garden_guard_s7_replacement"
	check(store.save(m.state), "阵亡守卫所在的旧格式准备期可存档 " + store.error)
	var restored = store.load_state()
	if not restored is Dictionary:
		check(false, "可读回含阵亡守卫的准备期存档 " + store.error)
		return
	m.state = restored
	b = m.state.battle
	var cost: int = m.definition("bigmouth").cost
	b.food = cost - 1
	check(not m.place("bigmouth", 0) and b.food == cost - 1 and b.guardians[0].id == fallen.id,
		"筹备粮不足时补部署失败，守位和筹备粮保持原状")
	b.food = cost * 2
	check(m.placement_error("bigmouth", 0).is_empty() and m.place("bigmouth", 0), "读档后可直接在阵亡守卫原位部署")
	check(b.guardians.size() == 1 and b.guardians[0].id != fallen.id and b.guardians[0].hp > 0 and b.food == cost,
		"补部署仅占一个守位并扣除一份筹备粮")
	check(not m.place("bigmouth", 0) and b.food == cost, "仍然禁止在存活守卫的守位重复部署")
	check(store.save(m.state) and store.load_state() is Dictionary, "补部署后的战斗可保存并读回 " + store.error)

func check_mixed_checkpoint(mixed: Dictionary, old_battle: Dictionary, old_wallet: int) -> void:
	# Negative control: the checkpoint is intact, but its permissions belong to
	# a newer generation of the battle. Drop only that boundary on load.
	var store := Store.new()
	store.folder = "user://test_garden_guard_s7_mixed_checkpoint"
	check(store.save(mixed), "混代检查点样本可写 " + store.error)
	var disk: Variant = store.read_file(store.folder + "/save.json")
	if not disk is Dictionary or not disk.battle.has("wave_checkpoint"):
		check(false, "混代样本写入后仍含检查点")
		return
	var model := Model.new()
	var cp: Dictionary = disk.battle.wave_checkpoint
	check(cp.checksum == model.WaveCheckpoint.signature(model, cp.payload)
		and cp.payload.has("campaign_recruits") and cp.payload.has("campaign_systems")
		and not disk.battle.has("campaign_recruits") and not disk.battle.has("campaign_systems"),
		"混代检查点校验和完整，但与旧战斗权限不一致")
	var migrated: Variant = store.load_state()
	check(migrated is Dictionary and not migrated.battle.has("wave_checkpoint")
		and migrated.battle == model.normalize(old_battle) and migrated.profile.coins == old_wallet,
		"混代存档只剥离失配检查点，完整保留旧战斗和金币")
	if migrated is Dictionary:
		model.state = migrated
		check(model.restart_campaign() and model.state.battle.route.paths.size() == 2
			and model.state.profile.coins == old_wallet, "混代存档仍可按旧双路线整关重开")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		quit(2)
		return
	check_guard_replacement()
	var started := Time.get_ticks_usec()
	var m := Model.new()
	var index_usec := Time.get_ticks_usec() - started
	var catalog = m.campaign
	check(catalog.shipped.is_empty(), "目录仅建立轻量索引")
	var validation_started := Time.get_ticks_usec()
	for id in catalog.ids():
		check(m.Campaign.validate(catalog.level(id)).is_empty(), "正式关完整校验 " + id)
	var validation_usec := Time.get_ticks_usec() - validation_started
	check(catalog.shipped.size() <= m.Campaign.CACHE_LIMIT, "关卡缓存有界")
	check(catalog.next_id("G010") == "G011" and catalog.chapter_index("G011") == 1, "跨章读取目录")
	check(catalog.next_id(catalog.ids().back()).is_empty(), "末尾不依赖隐式编号")
	check(m.start_mission(false, "G001"), "新档进入单路线正式主线")
	var b: Dictionary = m.state.battle
	check(b.route.paths.size() == 1 and m.wave_queue() == catalog.level("G001").waves[0].spawns, "新版使用逐条相同的编队")
	check(m.can_recruit("bigmouth") and m.can_recruit("healer") and not m.can_recruit("longneck"), "初始只开放两个战斗守卫")
	check(not m.tool_open("whistle_focus") and not m.facilities_open(), "首关工具及设施门槛")
	var before_deploy: Dictionary = b.duplicate(true)
	check(m.place("bigmouth", 0) and m.start_wave(), "实际部署并开波")
	for i in range(81): m.tick()
	var store := Store.new()
	store.folder = "user://test_garden_guard_s7"
	check(store.save(m.state), "保存单路进行中战斗 " + store.error)
	var restored = store.load_state()
	check(restored is Dictionary and restored.battle == m.normalize(m.state.battle), "读档保留进行中战斗")
	if restored is Dictionary:
		# Positive control: a valid boundary survives disk and restores the
		# original mission, not merely another start of the same level.
		var resumed := Model.new()
		resumed.state = restored.duplicate(true)
		resumed.state.battle.hp = 0
		resumed.tick()
		check(resumed.retry_wave_number() == 1 and resumed.retry_wave(), "合法检查点读档后失守可重打首波")
		check(resumed.state.battle == m.normalize(before_deploy) and resumed.state.profile.coins == restored.profile.coins,
			"合法检查点精确回到首次部署前且不改金币")
		m.state = restored
		check(m.start_mission(false, "G001", "", false, true) and m.state.battle.route.paths.size() == 1, "重试单路版本")
	var previous := Model.new()
	var old: Dictionary = m.Campaign.read_json("res://data/campaign100/g001.json")
	previous.Balance.WaveTuning.apply(old, previous.Balance.tuning())
	previous.campaign.overrides.G001 = old
	check(previous.start_mission(false, "G001"), "构造旧目录战斗")
	previous.state.profile.erase("campaign_recruits")
	previous.state.battle.erase("campaign_recruits")
	previous.state.battle.erase("campaign_systems")
	previous.state.profile.unlocked.append("longneck")
	# The old format predates wave checkpoints. Keep the intentionally
	# inconsistent transitional fixture separate from this genuine legacy one.
	var mixed: Dictionary = previous.state.duplicate(true)
	previous.state.battle.erase("wave_checkpoint")
	var old_wallet: int = previous.state.profile.coins
	var old_battle: Dictionary = previous.state.battle.duplicate(true)
	check_mixed_checkpoint(mixed, old_battle, old_wallet)
	var legacy_store := Store.new()
	legacy_store.folder = "user://test_garden_guard_s7_legacy"
	check(legacy_store.save(previous.state), "合法旧档可写 " + legacy_store.error)
	var migrated = legacy_store.load_state()
	check(migrated is Dictionary and migrated.battle == previous.normalize(old_battle) and migrated.profile.coins == old_wallet, "旧战斗和金币逐字段保留")
	if migrated is Dictionary:
		check("longneck" in migrated.profile.campaign_recruits and legacy_store.persist_migration(migrated), "保留已取得招募权限并保存迁移")
		check(FileAccess.file_exists(legacy_store.folder + "/save.campaign-original.json"), "迁移保留原始存档文件")
		m.state = migrated
		check(m.start_mission(false, "G001", "", false, true) and m.state.battle.route.paths.size() == 2, "旧战斗原路重试")
	var fresh := Model.new()
	check(fresh.start_mission(false, "G001"), "新档测试首通事务")
	fresh.state.battle.phase = "victory"
	var opening: int = fresh.state.profile.coins
	var first_quote: Dictionary = fresh.Economy.battle_quote("G001", true)
	check(fresh.settle() and fresh.state.profile.coins - opening == first_quote.base, "首次只支付正式首通奖励")
	check(not fresh.settle() and fresh.state.profile.coins - opening == first_quote.base, "同一战斗到账去重")
	check("longneck" in fresh.state.profile.unlocked and "longneck" not in fresh.state.profile.campaign_recruits, "营地权限独立于主线招募")
	for id in fresh.campaign.ids().slice(1, 35):
		fresh.state.profile.cleared.append(id)
		fresh.unlock_clear(id)
	check(fresh.state.profile.campaign_recruits == ["bigmouth","healer","longneck","fog","mushroom"], "G035 有五位守卫，鸡、猫、铃铛依次在后续章节招募")
	check(fresh.start_mission(false, "G001"), "推进后可从目录重新进入首关")
	check(fresh.facilities_open() and fresh.equip_facility(0, "root_trap"), "一条路线可装备正式路线设施")
	check(not fresh.equip_facility(1, "root_trap"), "第二个槽不存在")
	var escort: Dictionary = fresh.campaign.level("G001").duplicate(true)
	escort.goal = "escort"
	fresh.campaign.cached_levels.G001 = escort
	check(fresh.start_mission(false, "G001") and fresh.escort_lane() == 0, "单路护送使用唯一车道")
	var courier: Dictionary = fresh.state.battle
	check(fresh.place("bigmouth", 0) and fresh.start_wave(), "单路护送战斗可启动")
	while courier.phase == "battle" and courier.tick < 1000:
		fresh.tick()
	while courier.phase == "reward":
		if not fresh.choose_upgrade(courier.candidates[0], courier.reward_queue[0].source):
			break
	check(courier.phase == "prep" and courier.wave == 1 and fresh.start_wave(), "单路护送触发第二波")
	if courier.phase == "battle":
		var initial_distance: float = courier.goal.cart.distance
		fresh.tick()
		check(courier.goal.cart.distance > initial_distance, "运菜车沿唯一车道移动")
		check(store.valid(fresh.state), "单路护送进行中存档校验 " + store.error)
	fresh.campaign.cached_levels.erase("G001")
	var draft: Dictionary = fresh.campaign.level("G001").duplicate(true)
	draft.id = "G2401"
	draft.chapter = 241
	draft.recipe.id = "G2401_map"
	draft.route_pool = [draft.recipe.id]
	draft.legacy_milestone = ""
	check(fresh.Campaign.validate(draft).is_empty(), "大于 1000 的 ID 与章节通过几何和关卡校验")
	var legacy_lookup := []
	var indexed_lookup := []
	for i in range(5):
		var begin := Time.get_ticks_usec()
		for chapter in range(10):
			var old_id := "G%03d" % (chapter * 10 + 1)
			var old_level := m.Campaign.read_json("res://data/campaign100/" + old_id.to_lower() + ".json")
			m.Balance.WaveTuning.apply(old_level, m.Balance.tuning())
			check(not old_level.chapter_name.is_empty(), "旧菜单读取章节标题")
		legacy_lookup.append(Time.get_ticks_usec() - begin)
		begin = Time.get_ticks_usec()
		for chapter in catalog.chapter_rows:
			check(not chapter.name.is_empty(), "新目录返回章节标题")
		indexed_lookup.append(Time.get_ticks_usec() - begin)
	legacy_lookup.sort()
	indexed_lookup.sort()
	var report := {"assertions":assertions, "failures":failures, "catalog_levels":catalog.ids().size(),
		"legacy_chapter_titles_median_usec":legacy_lookup[2], "indexed_chapter_titles_median_usec":indexed_lookup[2],
		"index_and_model_usec":index_usec, "validation_usec":validation_usec, "cache_resident_levels":catalog.shipped.size()}
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "	"))
	file.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
