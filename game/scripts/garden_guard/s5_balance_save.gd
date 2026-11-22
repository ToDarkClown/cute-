extends RefCounted
## Validate the complete v2 snapshot and clocks before publishing loaded state.
const Balance=preload("res://scripts/garden_guard/s5_balance.gd")
static func number(value: Variant,lo: float,hi: float,integer: bool = true) -> bool:
	return (value is int or value is float) and is_finite(value) and value>=lo and value<=hi and (not integer or value==floor(value))

static func validate(m: RefCounted,b: Dictionary) -> String:
	if not b.get("balance_snapshot") is Dictionary or b.balance_snapshot!=Balance.config():return "v2属性快照缺失、损坏或版本不支持"
	if b.get("schedule_revision")!=Balance.SCHEDULE or b.get("lane_rules")!=Balance.SCHEDULE or b.get("armor_revision")!=2:return "v2出怪版本无效"
	if not b.get("balance_level") is Dictionary:return "v2关卡快照缺失"
	if not b.get("route") is Dictionary or not b.route.get("paths") is Array:return "v2道路快照缺失"
	var level=b.balance_level
	if level.get("id")!=b.get("level") or level.get("map")!=b.get("map") or not level.get("waves") is Array:return "v2关卡快照不符"
	if not number(level.get("hp_multiplier"),.6,3,false) or b.get("hp_multiplier")!=level.hp_multiplier:return "v2生命倍率无效"
	if b.level.begins_with("G"):
		var issue=m.Campaign.validate(level)
		if not issue.is_empty():return "v2快照："+issue
		if not b.get("campaign_snapshot") is Dictionary or not b.campaign_snapshot.get("level") is Dictionary or level.recipe!=b.campaign_snapshot.level.recipe:return "v2道路快照不同步"
	if level.waves.size()<3 or level.waves.size()>8:return "v2波次数越界"
	var enemy_ids=Balance.config().enemies.map(func(e):return e.id)
	for wave in level.waves:
		if not wave is Dictionary or not wave.get("spawns") is Array or wave.spawns.is_empty() or wave.spawns.size()>80:return "v2出场队列无效"
		var previous=-1
		for spawn in wave.spawns:
			if not spawn is Dictionary or not spawn.get("enemy") in enemy_ids or spawn.enemy=="slimelet" or not number(spawn.get("lane"),0,b.get("route",{}).get("paths",[]).size()-1) or not number(spawn.get("at_tick"),0,3600):return "v2出场事件无效"
			if spawn.at_tick<previous or (spawn.has("elite") and not spawn.elite is bool):return "v2队列排序或精英标志无效"
			previous=spawn.at_tick
		if wave.spawns[0].at_tick!=0:return "v2首怪时间无效"
	if not number(b.get("wave"),0,level.waves.size()) or not number(b.get("spawn_cursor"),0,80):return "v2出场游标无效"
	if b.get("phase")=="battle" and b.wave<level.waves.size() and b.spawn_cursor>level.waves[b.wave].spawns.size():return "v2出场游标越过队列"
	for key in ["guardians","enemies","pending"]:
		if not b.get(key) is Array:return "v2实体列表无效"
	for g in b.guardians:
		if not g is Dictionary:return "v2守卫无效"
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
	for e in b.enemies:
		if not e is Dictionary:return "v2怪物无效"
		for key in ["first_contact","charge_spent","impact_done","elite"]:
			if not e.get(key) is bool:return "v2怪物标志无效"
		for key in ["hard_ready","push_ready","heal_in","heal_warning","charge_warning","collision_pending"]:
			if not number(e.get(key),0,1e12):return "v2怪物技能时钟无效"
		if e.heal_in>60 or e.heal_warning>20 or e.charge_warning>15 or not number(e.get("push_at"),-1,1e12):return "v2怪物预警或后推时钟无效"
		if not number(e.get("resolved_factor"),.6,4.8,false):return "v2怪物倍率无效"
		var d=m.definition(e.get("actor",""),false)
		if d.is_empty() or e.get("max_hp")!=ceili(d.hp*e.resolved_factor):return "v2怪物生命快照不同步"
		if not e.get("control_history") is Array or e.control_history.size()>2 or not e.get("heal_targets") is Array or e.heal_targets.size()>2:return "v2控制或治疗目标无效"
		for tick in e.control_history:
			if not number(tick,0,1e12):return "v2控制历史无效"
		if not e.get("s5_slows") is Array or e.s5_slows.size()>64:return "v2减速列表无效"
		for slow in e.s5_slows:
			if not slow is Dictionary or not number(slow.get("slow"),0,.5,false) or not number(slow.get("until"),0,1e12):return "v2减速无效"
	for child in b.pending:
		if not child is Dictionary or child.get("enemy")!="slimelet" or not number(child.get("resolved_factor"),.6,4.8,false) or not number(child.get("at_tick"),0,1e12):return "v2分裂事件无效"
		if not number(child.get("lane"),0,b.route.paths.size()-1) or not number(child.get("distance"),0,m.path_length(child.lane)) or not child.get("crossed") is bool or not child.get("cart_contact") is bool:return "v2分裂位置无效"
	return ""
