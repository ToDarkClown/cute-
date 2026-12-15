extends "res://tests/s5_campaign_test.gd"

var evidence := {}

func clear_gate(m: RefCounted, id: String) -> void:
	if not id.is_empty() and id not in m.state.profile.cleared:
		m.state.profile.cleared.append(id)
		if m.campaign.positions.has(id):
			m.unlock_clear(id)

func buy_all(m: RefCounted, group: String) -> int:
	var spent := 0
	for id in m.Growth.items():
		var node: Dictionary = m.Growth.items()[id]
		if node.kind != group:
			continue
		var previous := 0
		for tier in range(1, node.levels.size() + 1):
			var next: Dictionary = m.Growth.level(id, tier)
			var price := int(next.cost)
			var balance: int = m.state.profile.coins
			clear_gate(m, next.gate)
			check(price > previous, id + " 价格严格递增，等级 " + str(tier))
			if tier > 2:
				check(next.effects == node.levels[tier - 2].effects, id + " 属性增量固定")
			check(m.buy_growth(id, tier) and m.state.profile.coins == balance - price, id + " 购买并准确扣款")
			check(not m.buy_growth(id, tier) and m.state.profile.coins == balance - price, id + " 同等级拒绝重复购买")
			previous = price
			spent += price
	return spent

func progression() -> void:
	var m := Model.new()
	var p: Dictionary = m.state.profile
	check(not m.buy_growth("bark", 1) and not m.buy_growth("roots", 2), "前置与目标等级非法时不扣款")
	check(not m.buy_growth("spec_bigmouth", 1), "G120 前无法购买大嘴专精")
	check(m.buy_growth("roots", 1) and m.buy_growth("watch", 1) and not m.buy_growth("watch", 2), "初版一级原价，后续等级受进度门槛约束")
	clear_gate(m, "G006")
	check(m.start_mission(false, "G001"), "正式关建立旧的战斗快照")
	var old_hp: int = m.stats("bigmouth").hp
	var balance: int = p.coins
	m.economy_persist = func():return false
	check(not m.buy_growth("bark", 1) and p.coins == balance and not "bark" in p.tree, "购买保存失败时完整回滚")
	m.economy_persist = Callable()
	check(not m.buy_growth("bark", 1) and p.coins == balance, "金币不足不改等级")
	m.add_coins(11000)
	check(m.buy_growth("bark", 1) and m.stats("bigmouth").hp == old_hp, "局外购买不能污染进行中的出征")
	check(m.start_mission(false, "G001", "", false, true) and m.stats("bigmouth").hp == old_hp + 4, "下次出征采用实际一级效果")
	clear_gate(m, "G050")
	check(m.buy_growth("bark", 2) and m.start_mission(false, "G001", "", false, true) and m.stats("bigmouth").hp == old_hp + 8, "二级提供相同基础生命增量")
	var profile: Dictionary = m.state.duplicate(true)
	profile.profile.erase("growth_ranks")
	profile.profile.tree.erase("bark")
	profile.battle = {}
	var migrated: Dictionary = m.migrate(profile)
	check(migrated.profile.coins == p.coins and migrated.profile.growth_ranks == {"roots": 1, "watch": 1}, "旧档保持钱包且已购天赋迁移一级")

func full_growth() -> void:
	var m := Model.new()
	m.add_coins(8000000)
	var total := {}
	for group in ["talents", "partners", "garden"]:
		total[group] = buy_all(m, group)
	evidence.totals = total
	var p: Dictionary = m.state.profile
	p.cleared = p.cleared.filter(func(id): return not id.begins_with("G") or m.campaign.positions.has(id))
	profile_for(m, "G099")
	check(m.start_mission(false, "G099"), "合法出征入口加载越级压力档")
	var b: Dictionary = m.state.battle
	check(b.food == 14 and m.stats("longneck").radius == 204 and m.stats("longneck").cost == 5, "极限成长开局 14 粮，长颈范围及价格沿用 S7-1B")
	check(m.stats("bigmouth").block <= 3 and m.stats("claude").seal_shield <= 10, "阻挡及护盾上限")
	check(m.aid_heal() == 52 and m.growth_bonus("whistle_damage") == 8 and m.growth_bonus("bomb_damage") == 12, "主动技能真实数值接入")
	check(m.stats("healer").heal > m.definition("healer").heal and m.stats("mushroom").damage > m.definition("mushroom").damage, "医师与蘑菇真实属性提升")
	check(m.growth_bonus("triage_heal") == 6 and m.growth_bonus("power_bonus") == 6 and m.growth_bonus("mist_ticks") == 12, "医师、长颈、雾团专精累加")
	check(m.growth_bonus("bell_ticks") == 12 and m.stats("deepseek").push == 66 and m.stats("claude").seal_shield == 9, "铃铛、鸡太美、萝卜猫专精数值")
	check(m.growth_bonus("brace_pct") == 12 and m.growth_bonus("splash_damage") == 3, "大嘴与蘑菇专精数值")
	check(m.place("bigmouth", 0), "压力夹具部署大嘴")
	var guard: Dictionary = b.guardians[0]
	guard.brace_until = b.tick + 1
	var expected := roundi(m.Balance.damage(20, m.stats("bigmouth").get("physical_resist_pct", 0)) * .58)
	check(m.combat.apply_attack(m.combat.action(-1, guard.id, 20, "slime", "enemy"), {}) == expected, "实打伤害遵守专精后的防御倍率")
	var store := Store.new()
	store.folder = "user://test_s7_1c_full_growth"
	check(store.save(m.state), "压力档全量成长与出征快照保存 · " + store.error)
	var saved: Variant = store.load_state()
	check(saved is Dictionary and saved.profile.growth_ranks == p.growth_ranks and saved.battle.growth_ranks == b.growth_ranks, "未来专精等级与成长快照往返")
	for actor in ["healer", "longneck", "mushroom", "fog", "bell", "deepseek", "claude"]:
		check_specialty(m, actor)

func close_enemies(m: RefCounted, pad_index: int, count: int) -> void:
	var center: Vector2 = m.pad_position(pad_index)
	var nearest := INF
	var sample := {"enemy": "slime", "lane": 0, "distance": 0.0}
	for lane in m.map_data().paths.size():
		for distance in range(0, int(m.path_length(lane)), 4):
			var point: Vector2 = m.enemy_position({"lane": lane, "distance": distance})
			if point.distance_squared_to(center) < nearest:
				nearest = point.distance_squared_to(center)
				sample.lane = lane
				sample.distance = float(distance)
	for index in count:
		m.combat.spawn(sample)

func check_specialty(m: RefCounted, actor: String) -> void:
	check(m.start_mission(false, "G099"), "专精演算出征 · " + actor)
	var b: Dictionary = m.state.battle
	check(m.place(actor, 0), "部署专精选手 · " + actor)
	var guard: Dictionary = b.guardians[0]
	var attacks: Array = []
	var heals: Array = []
	var stats: Dictionary = m.stats(actor)
	match actor:
		"healer":
			var pads: Array = nearby_pads(m, 0, stats.radius)
			check(not pads.is_empty() and m.place("bigmouth", pads[0]), "配置急救目标")
			b.guardians[1].hp = 1
			m.combat.rebuild_values()
			m.combat.guardians(attacks, heals)
			check(heals.size() == 1 and heals[0].amount == stats.heal + 9 and guard.triage_in == 100, "急救动作实际增加 6 点治疗且保留冷却")
		"longneck":
			close_enemies(m, 0, 1)
			guard.attack_count = 3
			m.combat.rebuild_values()
			m.combat.guardians(attacks, heals)
			check(attacks.size() == 1 and attacks[0].amount == stats.damage + stats.skill.bonus_damage + 6 and attacks[0].visual == "power_shot", "第四次普攻实际发出加成后的定心叶刃")
			var enemy: Dictionary = b.enemies[0]
			var ordinary: Dictionary = m.combat.action(guard.id, enemy.id, 10, actor, "normal")
			enemy.hp = 100
			check(m.combat.apply_attack(ordinary, {}) == 10, "叶刃打磨不提高对普通敌人的伤害")
			enemy.hp = 100
			enemy.actor = "shell_slime"
			var baseline: int = m.Balance.damage(10, m.enemy_armor(enemy))
			check(m.combat.apply_attack(ordinary, {}) == baseline + 3, "叶刃打磨每一级在物抗结算后保留一点固定增量")
		"mushroom":
			close_enemies(m, 0, 3)
			m.combat.rebuild_values()
			m.combat.guardians(attacks, heals)
			check(attacks.size() > 1 and attacks.size() <= stats.max_targets and attacks[1].amount == roundi(stats.damage * .7) + 3, "孢子实际强化次级目标，未增加目标数")
		"fog":
			close_enemies(m, 0, 3)
			m.combat.rebuild_values()
			m.combat.fog_fields()
			check(guard.skill_in == 160 and b.enemies[0].s5_slows.any(func(entry): return entry.until == b.tick + 52 and entry.slow == .4), "浓雾脉冲实际延长至 52 帧，冷却保持 160 帧")
		"bell":
			var pads: Array = nearby_pads(m, 0, stats.radius)
			check(pads.size() >= 2 and m.place("bigmouth", pads[0]) and m.place("mushroom", pads[1]), "配置团队增益目标")
			m.combat.rebuild_values()
			m.combat.bells()
			check(guard.cooldown == 60 and b.guardians[1].buff_until == b.tick + stats.buff_ticks + 12, "团队增益实际延长 12 帧且不增加触发率")
		"deepseek":
			close_enemies(m, 0, 1)
			m.combat.rebuild_values()
			m.combat.tidal(guard)
			check(guard.skill_in == 140 and b.enemies[0].push_distance == 66, "同路推退按 66 像素入队")
			b.form = "deepseek_pool"
			guard.skill_in = 0
			m.combat.rebuild_values()
			m.combat.tidal(guard)
			check(m.stats(actor).push == 0 and not b.zones.is_empty() and b.zones.back().kind == "tide", "水域形态仍提供区域减速")
		"claude":
			close_enemies(m, 0, 1)
			m.combat.rebuild_values()
			m.combat.paper(guard)
			check(guard.shield == 9 and guard.shield_pools.seal.until == b.tick + 120, "保护结界实际发放专精后的护盾和有效期")
			b.form = "claude_fold"
			guard.skill_in = 0
			m.combat.rebuild_values()
			m.combat.paper(guard)
			check(guard.shield == 10 and guard.shield_pools.size() == 1, "同名结界更新护盾，合计仍受 10 上限约束")

func nearby_pads(m: RefCounted, center: int, radius: float) -> Array:
	var result := []
	for index in range(1, m.map_data().pads.size()):
		if m.pad_position(index).distance_to(m.pad_position(center)) <= radius:
			result.append(index)
	return result

func garden() -> void:
	var m := Model.new()
	var profile: Dictionary = m.state.profile
	var camp: Dictionary = m.state.camp
	var goals = m.camp_goals
	m.add_coins(200000)
	m.state.mode = "garden"
	for id in ["G010", "G015", "G025", "G042"]:
		clear_gate(m, id)
	camp.crop = false
	camp.remaining = 0.0
	goals.farm("daikon")
	var base: int = goals.production_seconds("daikon")
	check(m.buy_growth("irrigation", 1) and is_equal_approx(float(camp.remaining), float(base - 6)), "灌溉升级立即作用于已种作物")
	check(m.buy_growth("cultivation", 1) and m.buy_growth("storage", 1), "收益和储藏升级")
	var before: int = profile.coins
	check(goals.buy_plot() and goals.buy_plot() and goals.buy_plot() and not goals.buy_plot(), "四块田上限，沿用扩建入口")
	check(before - profile.coins == 136000 and goals.production_plots().size() == 3, "扩建原价与购买数量")
	for i in range(400):
		m.camp_tick(2.0, false)
	check(goals.harvest_units(camp) == 2, "低帧率模拟运行时储藏成熟上限为两株")
	before = profile.coins
	var coins: int = goals.production_coins("daikon")
	check(goals.farm().contains("获得金币") and profile.coins - before == 2 * coins, "一次收获统一结算储藏作物")
	m.camp_tick(50.0, false)
	check(not camp.crop and profile.coins - before == 2 * coins, "休眠大步长不补发收入")
	check(m.buy_growth("caretaker", 1), "正式购买自动收种")
	var bed: Dictionary = goals.production_plots()[0]
	bed.auto = true
	goals.tend_plot(0, "daikon")
	bed.remaining = 0
	before = profile.coins
	m.camp_tick(1.0, false)
	check(profile.coins - before == coins and bed.crop_id == "daikon" and bed.cycle == 2, "低帧率自动收获一次并按播种方案续播")
	bed.remaining = 0
	for i in range(190):
		m.camp_tick(2.0, false)
	check(profile.coins - before == coins, "自动额度耗尽时不重复支付")
	m.economy_persist = func():return false
	bed.auto_credit = 2.0
	var status: String = goals.tend_plot(0, "", true)
	bed = goals.production_plots()[0]
	check(status.contains("保存失败") and bed.auto_credit == 2.0 and bed.crop_id == "daikon" and profile.coins - before == coins, "自动收获回滚额度、作物与金币")
	m.economy_persist = Callable()
	var store := Store.new()
	store.folder = "user://test_s7_1c_garden"
	check(store.save(m.state), "小院储藏和额度可保存 · " + store.error)
	var restored: Variant = store.load_state()
	check(restored is Dictionary and restored.camp.production_plots == m.normalize(goals.production_plots()) and restored.profile.coins == profile.coins, "重开不追算墙钟和现成作物")
	check(m.start_mission(false, "G001") and m.state.battle.food == m.level().initial_food, "建设与主线筹备粮独立")
	evidence.garden = {"base_seconds": base, "upgraded_gold": coins, "plots": 4}

func defeat() -> void:
	var m := Model.new()
	profile_for(m, "G099")
	check(m.start_mission(false, "G099"), "战败正式关入口")
	var b: Dictionary = m.state.battle
	var p: Dictionary = m.state.profile
	var balance: int = p.coins
	var zero: int = m.defeat_quote(b)
	b.kills = 3
	var early: int = m.defeat_quote(b)
	b.kills = 140
	b.grown_waves = [0, 1, 2, 3, 4]
	b.wave = 5
	var late: int = m.defeat_quote(b)
	var replay: int = m.Economy.battle_quote("G099", false).replay
	check(zero == 0 and early == 0 and late == 0 and replay > 0, "战败一律不发金币，重玩获胜仍有独立报价")
	b.phase = "defeat"
	var ledger: Dictionary = p.economy.duplicate(true)
	var reports: Array = p.reports.duplicate(true)
	var notices: Array = p.growth_notices.duplicate()
	m.economy_persist = func():return false
	m.archive_report()
	check(m.defeat_pending() and b.report.outcome == "defeat" and p.reports == reports, "先保留败因，不写战报")
	check(not m.finish_defeat() and m.defeat_pending() and is_same(b, m.state.battle)
		and p.coins == balance and p.economy == ledger and p.reports == reports and p.growth_notices == notices,
		"结束本局保存失败，待选败局、余额、战报和首通提醒均回滚")
	var store := Store.new()
	store.folder = "user://test_s7_1c_defeat"
	m.economy_persist = func():return store.save(m.state)
	check(m.finish_defeat(), "明确结束本局后保存败因 " + store.error)
	b = m.state.battle
	p = m.state.profile
	check(b.get("report_saved", false) and not b.has("defeat_reward") and not b.has("coins_earned")
		and p.coins == balance and p.economy == ledger and "G099" not in p.cleared
		and p.settled.is_empty() and p.growth_notices == notices, "不记账、不消耗结算号、无首通进度")
	check(not m.finish_defeat() and not m.retry_wave() and not m.settle_defeat() and not m.settle()
		and p.reports.size() == 1 and p.reports[0].mission == b.id and p.economy == ledger, "不能重复归档、回退或改领胜利")
	var saved: Variant = store.load_state()
	check(saved is Dictionary and saved.profile.coins == balance and saved.battle.report.outcome == "defeat"
		and not saved.battle.report.has("defeat_reward") and saved.profile.economy == ledger, "重开恢复战败结果而不补发")
	if saved is Dictionary and not saved.profile.reports.is_empty():
		legacy_defeat_record(saved.duplicate(true))
	m.economy_persist = Callable()
	check(m.start_campaign_preview("G099", true), "正式关隔离试玩入口")
	m.state.battle.kills = 10
	m.state.battle.phase = "defeat"
	m.archive_report()
	check(not m.state.battle.has("defeat_reward"), "隔离试玩不发正式奖励")
	evidence.defeat = {"zero": zero, "early": early, "late": late, "repeat_win": replay}

# Construct the old paid schema only in a detached fixture, never through live settlement.
func legacy_defeat_record(old: Dictionary) -> void:
	var old_balance: int = old.profile.coins
	var credit := Model.Wallet.credit(old.profile, 17, "campaign_defeat", old.battle.id, "campaign", int(old.mission_counter))
	check(credit.ok and credit.applied == 17, "旧档样本含已入账的战败补偿")
	old.battle.defeat_policy = 1
	old.battle.defeat_reward = credit.applied
	old.battle.coins_earned = credit.applied
	old.battle.report.defeat_reward = credit.applied
	old.profile.reports[0].defeat_reward = credit.applied
	var store := Store.new()
	store.folder = "user://test_s7_1c_legacy_defeat"
	check(store.save(old), "旧战败账目可存档 " + store.error)
	var loaded: Variant = store.load_state()
	check(loaded is Dictionary, "可读取旧战败账目 " + store.error)
	if not loaded is Dictionary:
		return
	var m := Model.new()
	m.state = loaded
	m.archive_report()
	check(not m.defeat_pending() and not m.finish_defeat() and not m.retry_wave() and not m.settle_defeat()
		and m.state.profile.coins == old_balance + 17 and m.state.profile.economy == old.profile.economy
		and m.state.profile.reports == old.profile.reports and m.state.battle.get("defeat_reward") == 17,
		"既往余额和战报原样保留，不追扣、不补发、不能回退")

func audit_catalog() -> void:
	var m := Model.new()
	var catalog := []
	for id in m.Growth.items():
		var item: Dictionary = m.Growth.items()[id]
		var name: String = item.name
		if item.kind == "partners":
			name = m.lookup(m.data.guardians, item.actor).name + " · " + name
		catalog.append({"id": id, "name": name, "kind": item.kind, "parent": item.parent, "legacy": item.legacy, "levels": item.levels})
	evidence.catalog = catalog
	evidence.milestones = m.Growth.milestones(m)
	evidence.crops = m.data.crops.map(func(crop): return {"id": crop.id, "name": m.crop_name(crop.id),
		"seconds": crop.desktop_seconds, "coins": m.camp_goals.production_coins(crop.id)})
	var items = m.cosmetic_shop.items.filter(func(item): return item.get("price", 0) > 0)
	evidence.shop_examples = items.slice(0, 5).map(func(item): return {"name": item.name, "price": item.price})
	var arcade = m.camp_goals.Registry
	evidence.skill_game = {"name": m.camp_goals.Arcade.NAMES.play_pea, "kind": "play_pea", "credit": 100, "seconds": 120,
		"coins": arcade.quote("play_pea", 100, 120000)}

func check_notices() -> void:
	var m := Model.new()
	profile_for(m, "G006")
	check(m.start_mission(false, "G006"), "里程碑正式出征")
	m.state.battle.phase = "victory"
	check(m.settle() and "talents/G006" in m.state.profile.growth_notices, "首通才登记本级成长通知")
	var store := Store.new()
	store.folder = "user://test_s7_1c_notices"
	m.economy_persist = func():return store.save(m.state)
	check(not m.take_growth_notices().is_empty() and m.take_growth_notices().is_empty(), "通知只呈现一次")
	var saved: Variant = store.load_state()
	check(saved is Dictionary and saved.profile.growth_notices.is_empty() and "talents/G006" in saved.profile.growth_seen, "读档不会重新排队")
	m.economy_persist = Callable()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		quit(2)
		return
	progression()
	full_growth()
	garden()
	defeat()
	check_notices()
	audit_catalog()
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "evidence": evidence}, "\t"))
	output.close()
	quit(0 if failures.is_empty() else 1)
