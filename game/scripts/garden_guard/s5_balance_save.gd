extends RefCounted
## Validate the complete v2 snapshot and clocks before publishing loaded state.
const Balance=preload("res://scripts/garden_guard/s5_balance.gd")
const Mechanics=preload("res://scripts/garden_guard/s7_2_mechanics.gd")
const Ember=preload("res://scripts/garden_guard/s7_chestnut_slinger.gd")
const Clover=preload("res://scripts/garden_guard/s7_clover_triage.gd")
static func number(value: Variant,lo: float,hi: float,integer: bool = true) -> bool:
	return (value is int or value is float) and is_finite(value) and value>=lo and value<=hi and (not integer or value==floor(value))

static func validate(m: RefCounted,b: Dictionary) -> String:
	if b.get("schedule_revision")!=Balance.SCHEDULE or b.get("lane_rules")!=Balance.SCHEDULE or b.get("armor_revision")!=2:return "v2出怪版本无效"
	if not b.get("balance_level") is Dictionary:return "v2关卡快照缺失"
	if not b.get("route") is Dictionary or not b.route.get("paths") is Array:return "v2道路快照缺失"
	var level=b.balance_level
	var tuned: bool=level.get("tuning_revision")==Balance.TUNING_REVISION
	if level.has("tuning_revision") and not tuned:return "v2数值版本不支持"
	if not b.get("balance_snapshot") is Dictionary:return "v2属性快照缺失"
	var snapshot: Dictionary = b.balance_snapshot.duplicate(true)
	# New battles quote six粮. Old live battles retain their saved price and refunds.
	if snapshot.has("mushroom_cost_revision"):
		if snapshot.mushroom_cost_revision != 1 or not snapshot.get("guardians") is Array:
			return "蘑菇投手费用版本无效"
		var changed := false
		for guard in snapshot.guardians:
			if guard is Dictionary and guard.get("id") == "mushroom" and guard.get("cost") == 6:
				guard.cost = 5
				changed = true
		if not changed:
			return "蘑菇投手费用不符"
		snapshot.erase("mushroom_cost_revision")
	if snapshot.has("regional_boss_block_revision"):
		var config_snapshot: Variant = level.get("mechanics", {})
		if not config_snapshot is Dictionary or not config_snapshot.get("boss") is Dictionary \
				or not config_snapshot.boss.get("id") is String or not level.get("id") is String \
				or level.get("campaign_rules") != 2 or not snapshot.has("single_block_rules") \
				or Balance.boss_rule_for_revision(level.id, config_snapshot.boss.id, snapshot.regional_boss_block_revision).is_empty():
			return "区域首领阻挡规则快照无效"
		snapshot.erase("regional_boss_block_revision")
	if snapshot.has("single_block_rules"):
		if snapshot.single_block_rules != Balance.single_block_config():
			return "阻挡规则快照无效"
		snapshot.erase("single_block_rules")
	if level.get("campaign_rules", 1) == 2:
		var stat_revision: Variant = snapshot.get("stat_revision")
		if not stat_revision is String or snapshot != Balance.authored_config(stat_revision):
			return "新版关卡属性快照不支持"
		if level.has("stat_revision") and level.stat_revision != stat_revision:
			return "新版关卡属性版本与关卡快照不符"
	elif not Balance.valid_snapshot(snapshot,tuned):return "v2属性快照损坏或版本不支持"
	if level.get("id")!=b.get("level") or level.get("map")!=b.get("map") or not level.get("waves") is Array:return "v2关卡快照不符"
	if not number(level.get("hp_multiplier"),.6,3,false) or b.get("hp_multiplier")!=level.hp_multiplier:return "v2生命倍率无效"
	if b.level.begins_with("G") or m.Campaign.valid_sample_id(b.level):
		var issue=m.Campaign.validate(level)
		if not issue.is_empty():return "v2快照："+issue
		if not b.get("campaign_snapshot") is Dictionary or not b.campaign_snapshot.get("level") is Dictionary or level.recipe!=b.campaign_snapshot.level.recipe:return "v2道路快照不同步"
		for revision in ["stat_revision", "farm_revision", "formation_revision", "mechanics", "intro_course", "sluice_revision", "sluice_waves", "sluice_labels", "counterraid"]:
			if level.get(revision) != b.campaign_snapshot.level.get(revision):
				return "关卡与战斗规则快照不同步"
	var minimum_waves := 2 if b.level in ["G001","G002","G003"] and level.get("intro_course",false) else 3
	if level.waves.size()<minimum_waves or level.waves.size()>8:return "v2波次数越界"
	if not level.get("mechanics", {}) is Dictionary:
		return "新版机制快照无效"
	var mechanics: Dictionary = level.get("mechanics", {})
	if b.get("mechanics", {}) != mechanics:
		return "新版机制与关卡快照不同步"
	var max_warning := 28 if "quick_convoy" in mechanics.get("rules", []) else 15
	var enemy_ids=Balance.config().enemies.map(func(e):return e.id)+Balance.SUPPORT_ENEMIES
	if Balance.campaign_number(b.level)>=21:enemy_ids.append(Balance.CHESTNUT)
	if tuned or level.get("campaign_rules", 1) == 2 or Balance.campaign_number(b.level)>=5:enemy_ids.append(Balance.SHELL_THROWER)
	for wave in level.waves:
		if not wave is Dictionary or not wave.get("spawns") is Array or wave.spawns.is_empty() or wave.spawns.size()>80:return "v2出场队列无效"
		var previous=-1
		for spawn in wave.spawns:
			if not spawn is Dictionary or not spawn.get("enemy") in enemy_ids or spawn.enemy=="slimelet" or not number(spawn.get("lane"),0,b.get("route",{}).get("paths",[]).size()-1) or not number(spawn.get("at_tick"),0,3600):return "v2出场事件无效"
			if spawn.at_tick<previous or (spawn.has("elite") and not spawn.elite is bool):return "v2队列排序或精英标志无效"
			if (spawn.enemy==Balance.SHELL_THROWER or spawn.has("throw_damage") or spawn.has("throw_armor")) and not Balance.valid_throw_spawn(level,wave.get("wave",0),spawn):return "v2远投出场配置无效"
			previous=spawn.at_tick
		if wave.spawns[0].at_tick!=0:return "v2首怪时间无效"
	if not number(b.get("wave"),0,level.waves.size()) or not number(b.get("spawn_cursor"),0,80):return "v2出场游标无效"
	if b.get("phase")=="battle" and b.wave<level.waves.size() and b.spawn_cursor>level.waves[b.wave].spawns.size():return "v2出场游标越过队列"
	for key in ["guardians","enemies","pending"]:
		if not b.get(key) is Array:return "v2实体列表无效"
	for g in b.guardians:
		if not g is Dictionary:return "v2守卫无效"
		for clock in ["attack_slow_until","freeze_until","freeze_ready"]:
			if not number(g.get(clock,0),0,b.tick+120):return "守卫状态时钟无效"
		for key in ["attack_count","skill_in","triage_in","brace_until","counter_until"]:
			if not number(g.get(key),0,1e12):return "v2守卫技能时钟无效"
		if g.skill_in>160 or g.triage_in>100 or not g.get("shield_pools") is Dictionary:return "v2技能或护盾池无效"
		if not number(g.get("harvest_recovery",0),0,10):return "v2收获回气无效"
		var sum_shield=0
		for key in g.shield_pools:
			if not key in ["harvest","seal","calm","basket"]:return "v2护盾来源无效"
			var pool=g.shield_pools[key]
			if not pool is Dictionary or not number(pool.get("amount"),0,10) or not number(pool.get("until"),0,1e12):return "v2护盾数值无效"
			sum_shield+=pool.amount
		if sum_shield>10 or sum_shield!=g.get("shield"):return "v2护盾池不同步"
	var active_bosses := 0
	for e in b.enemies:
		if not e is Dictionary:return "v2怪物无效"
		if e.has("throw_damage") or e.has("throw_armor") or e.has("throw_target") or e.has("throw_at") or e.get("actor")==Balance.SHELL_THROWER:
			if b.wave>=level.waves.size() or not e.get("actor") in ["slime",Balance.SHELL_THROWER]:return "远投怪不在对应波次"
			if not level.waves[b.wave].spawns.any(func(s):return s.enemy==e.actor and s.lane==(int(e.get("lane",0))%2 if b.has("sluice_auto") else e.get("lane")) and s.has("throw_damage") and s.throw_damage==e.get("throw_damage") and s.get("throw_armor",0)==e.get("throw_armor",0)):return "远投怪缺少队列配置"
			var earliest: int=Balance.THROW_INTERRUPTED if e.actor==Balance.SHELL_THROWER else -2
			if not number(e.get("throw_at"),earliest,b.tick+Balance.THROW_WINDUP) or not number(e.get("throw_target"),-1,b.get("next_id",0)):return "远投目标或时钟无效"
			if (e.throw_at==-1 and e.throw_target!=-1) or (e.throw_at!=-1 and e.throw_target<0):return "远投目标与时钟不同步"
			if e.has("throw_ready") and (e.actor!=Balance.SHELL_THROWER or not number(e.throw_ready,0,b.tick+Balance.THROW_RELOAD)):return "远投冷却时钟无效"
		for key in ["first_contact","charge_spent","impact_done","elite"]:
			if not e.get(key) is bool:return "v2怪物标志无效"
		for key in ["hard_ready","push_ready","heal_in","heal_warning","charge_warning","collision_pending"]:
			if not number(e.get(key),0,1e12):return "v2怪物技能时钟无效"
		if e.heal_in>60 or e.heal_warning>20 or e.charge_warning>max_warning or not number(e.get("push_at"),-1,1e12):return "v2怪物预警或后推时钟无效"
		if not number(e.get("resolved_factor"),.6,4.8,false):return "v2怪物倍率无效"
		var d=m.definition(e.get("actor",""),false)
		if d.is_empty():return "v2怪物类型无效"
		if e.has("boss"):
			active_bosses += 1
			var config: Dictionary = mechanics.get("boss", {})
			var mode := Balance.regional_boss_block_mode(b)
			var spec := Mechanics.boss_spec(config, mode, b.level)
			var state: Variant = e.boss
			if spec.is_empty() or active_bosses > 1 or e.get("max_hp") != spec.get("hp", config.hp) or not state is Dictionary \
					or state.get("id") != config.id or state.get("skill") != spec.skill or not number(state.get("phase"),1,2):
				return "首领状态或生命无效"
			if not number(state.get("ready"),0,b.tick + maxi(spec.interval, spec.get("first_ready", 32))) or not number(state.get("warning_until"),-1,b.tick+spec.windup) \
					or not number(state.get("active_until"),-1,b.tick+120) or not number(state.get("summoned"),0,spec.get("budget",0)):
				return "首领技能时钟或召唤预算无效"
			if e.has("boss_impact_pending") and (not e.boss_impact_pending is bool or e.collision_pending <= 0 or spec.skill != "charge"):
				return "首领待结算冲撞无效"
			if mode == "breakthrough":
				if not state.get("break_ready") is bool or not state.get("piercing") is bool \
						or not state.get("passed_pads") is Array or not b.route.get("pads") is Array \
						or not number(e.get("lane"),0,b.route.paths.size()-1) \
						or state.passed_pads.size() > b.route.pads.size() \
						or (state.piercing and (spec.skill != "charge" or state.break_ready or state.active_until < b.tick or state.warning_until >= 0)):
					return "首领破阵状态无效"
				var passed := {}
				for crossing in state.passed_pads:
					if not crossing is Array or crossing.size() != 2 or not number(crossing[0], 0, b.route.pads.size()-1) \
							or passed.has(int(crossing[0])) or not number(crossing[1], 0, m.path_length(e.lane), false):
						return "首领破阵守位无效"
					passed[int(crossing[0])] = true
			elif state.has("break_ready") or state.has("piercing") or state.has("passed_pads"):
				return "非破阵关卡含有破阵状态"
			if state.has("skill_phase") and (not config.has("tactics_revision") or not number(state.skill_phase, 1, state.phase)):
				return "首领蓄力阶段无效"
		elif e.get("max_hp")!=ceili(d.hp*e.resolved_factor):return "v2怪物生命快照不同步"
		if e.has("cart_hunter") and (not e.cart_hunter is bool or not mechanics.has("escort") or e.get("lane")!=mechanics.escort.lane):
			return "运输车追击标志无效"
		if not number(e.get("move_up_until",0),0,b.tick+44):return "怪物加速时钟无效"
		if not number(e.get("freeze_until",0),0,b.tick+24):return "怪物冻结时钟无效"
		if e.actor in Balance.SUPPORT_ENEMIES:
			if not number(e.get("cast_ready"),0,b.tick+135) or not number(e.get("cast_at"),-1,b.tick+20):return "怪物施法时钟无效"
			if not e.get("cast_targets") is Array or e.cast_targets.size()>d.cast.limit or (e.cast_at==-1)!=e.cast_targets.is_empty():return "怪物施法目标无效"
			for id in e.cast_targets:
				if not number(id,1,b.next_id-1):return "怪物施法目标编号无效"
		if not e.get("control_history") is Array or e.control_history.size()>2 or not e.get("heal_targets") is Array or e.heal_targets.size()>2:return "v2控制或治疗目标无效"
		for tick in e.control_history:
			if not number(tick,0,1e12):return "v2控制历史无效"
		if not e.get("s5_slows") is Array or e.s5_slows.size()>64:return "v2减速列表无效"
		for slow in e.s5_slows:
			if not slow is Dictionary or not number(slow.get("slow"),0,.5,false) or not number(slow.get("until"),0,1e12):return "v2减速无效"
	var projectiles=b.get("seed_projectiles",[])
	if not projectiles is Array or projectiles.size()>80:return "种子投掷列表无效"
	var shell_spawns: Array=level.waves[b.wave].spawns.filter(func(s):return s.enemy==Balance.SHELL_THROWER) if b.wave<level.waves.size() and not projectiles.is_empty() else []
	var launched=[]
	for seed in projectiles:
		if not seed is Dictionary or not number(seed.get("from"),1,b.next_id-1) or not number(seed.get("to"),1,b.next_id-1) or seed.from in launched:return "种子投掷目标无效"
		if not shell_spawns.any(func(s):return s.throw_damage==seed.get("damage")) or not number(seed.get("land"),b.tick,b.tick+Balance.THROW_FLIGHT):return "种子伤害或投掷时钟无效"
		if not seed.get("origin") is Array or seed.origin.size()!=2 or not number(seed.origin[0],0,960,false) or not number(seed.origin[1],0,540,false):return "种子投掷起点无效"
		launched.append(seed.from)
	var chestnut_authored: bool = b.wave<level.waves.size() and level.waves[b.wave].spawns.any(func(s):return s.enemy==Ember.ID)
	if not Ember.valid_state(b,chestnut_authored):return "灼烧状态或栗子投掷记录无效"
	if not Clover.validate(b):return "三叶药果急救状态无效"
	for child in b.pending:
		if not child is Dictionary or child.get("enemy")!="slimelet" or not number(child.get("resolved_factor"),.6,4.8,false) or not number(child.get("at_tick"),0,1e12):return "v2分裂事件无效"
		if not number(child.get("lane"),0,b.route.paths.size()-1) or not number(child.get("distance"),0,m.path_length(child.lane)) or not child.get("crossed") is bool or not child.get("cart_contact") is bool:return "v2分裂位置无效"
	return ""
