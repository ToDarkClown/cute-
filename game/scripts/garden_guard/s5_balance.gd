extends RefCounted
## Versioned combat values. Old S5 battles never enter these methods.
const REVISION="S5-2"
const SCHEDULE="authored_v2"
const GUARDIAN_DISPLAY_NAMES={"deepseek":"大肥鱼","claude":"克劳德"}
static var latest: Dictionary={}

static func config() -> Dictionary:
	if latest.is_empty():latest=canonical(JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_balance_v2.json")))
	return latest

static func canonical(value: Variant) -> Variant:
	if value is float and is_finite(value) and value==floor(value):return int(value)
	if value is Array:return value.map(canonical)
	if value is Dictionary:
		var result={}
		for key in value:result[key]=canonical(value[key])
		return result
	return value

static func active(m: RefCounted) -> bool:
	return m.state.battle.get("balance_revision","")==REVISION

static func spec(m: RefCounted) -> Dictionary:
	return m.state.battle.get("balance_snapshot",config())

static func definition(m: RefCounted, actor: String, guardian: bool = true) -> Dictionary:
	var entry: Dictionary=m.lookup(spec(m).guardians if guardian else spec(m).enemies,actor)
	# A saved battle can carry the original display names in its balance snapshot.
	if guardian and not entry.is_empty() and GUARDIAN_DISPLAY_NAMES.has(actor):
		entry=entry.duplicate()
		entry.name=GUARDIAN_DISPLAY_NAMES[actor]
	return entry

static func stats(m: RefCounted, actor: String) -> Dictionary:
	var d=definition(m,actor).duplicate(true)
	if d.is_empty():return d
	var b=m.state.battle;var tree=b.get("tree",[]);var upgrades=b.get("upgrades",[]);var form=b.get("form","")
	var base_damage=d.damage;var damage_pct=0
	for id in tree:
		var node=spec(m).talent_mapping.get(id,{})
		d.radius+=node.get("radius",0)+node.get(actor+"_radius",0)
		d.hp+=node.get(actor+"_hp",0)
		damage_pct+=node.get(actor+"_damage_pct",0)
		if actor=="healer":d.heal+=node.get("healer_heal",0)
		if actor in ["longneck","mushroom","deepseek","claude"]:
			d.radius+=node.get("ranged_radius",0);damage_pct+=node.get("ranged_damage_pct",0)
	var multiplier=.9 if actor=="deepseek" and "tide_speed" in tree else 1.0
	for id in upgrades:
		var upgrade=m.lookup(m.data.upgrades,id)
		if upgrade.get("target")!=actor:continue
		match upgrade.get("stat",""):
			"damage":damage_pct+=15
			"hp":d.hp+=16
			"heal":d.heal+=2
			"cooldown_multiplier":multiplier*=.9
			"slow":d.slow=.3
			"radius","splash_radius","max_targets":d[upgrade.stat]+=upgrade.amount
			"block":d.block+=1
	d.damage=roundi(base_damage*(1.0+damage_pct/100.0))
	d.interval_ticks=maxi(1,roundi(d.interval_ticks*maxf(.7,multiplier)))
	d.interval_multiplier_applied=maxf(.7,multiplier)
	d.push=0 if form=="deepseek_pool" else mini(80,(32 if form=="deepseek_fan" else 48)+(16 if "tidal_push" in upgrades else 0))
	if actor=="bigmouth":
		if form=="bigmouth_bastion":d.block+=1;d.damage=maxi(1,d.damage-2)
		if form=="bigmouth_counter":d.block=1;d.hp+=8
		d.block=mini(3,d.block)
	if actor=="mushroom":
		if form=="mushroom_chain":d.damage=maxi(1,d.damage-1)
		if form=="mushroom_mycelium":d.damage=maxi(1,d.damage-2)
	if actor=="bell" and form=="bell_resonance":d.interval_multiplier=.7;d.buff_ticks=40;d.max_targets=2+(1 if "s3_bell_group" in upgrades else 0)
	d.seal_shield=mini(10,(7 if form=="claude_fold" else 5)+(1 if "paper_shield" in upgrades else 0)+(1 if "paper_guard" in tree else 0))
	return d

static func interval(m: RefCounted,g: Dictionary) -> int:
	var d=stats(m,g.actor)
	var multiplier=d.interval_multiplier_applied
	if g.get("buff_until",0)>m.state.battle.tick:multiplier*=g.buff_multiplier
	var base=definition(m,g.actor).interval_ticks
	if "highground" in m.level().enabled_terrain and g.pad==m.state.battle.route.highground_pad and g.actor in ["longneck","mushroom","deepseek","claude"]:multiplier*=1.1
	return maxi(1,roundi(base*maxf(.7,multiplier)))

static func install(m: RefCounted, previous: Dictionary, retry: bool) -> void:
	var b=m.state.battle
	if retry and previous.get("ruleset")=="S5" and previous.get("level")==b.level:
		if previous.get("balance_revision")==REVISION:
			b.balance_revision=REVISION;b.balance_snapshot=previous.balance_snapshot.duplicate(true);b.schedule_revision=SCHEDULE;b.lane_rules=SCHEDULE;b.armor_revision=2
			b.balance_level=previous.balance_level.duplicate(true);b.hp_multiplier=b.balance_level.hp_multiplier
		return
	# Old editor overrides deliberately stay v1; built-ins and classic new
	# expeditions enter v2. Conversion is an explicit editor operation.
	if b.level.begins_with("G") and m.level().get("balance_revision","")!=REVISION:return
	b.balance_revision=REVISION;b.balance_snapshot=config().duplicate(true);b.schedule_revision=SCHEDULE;b.lane_rules=SCHEDULE;b.armor_revision=2
	b.balance_level=m.level().duplicate(true)
	if not b.level.begins_with("G"):
		b.balance_level.hp_multiplier=1.0
		for wave in b.balance_level.waves:
			for spawn in wave.spawns:spawn.at_tick+=int(spawn.lane)*80
			wave.spawns.sort_custom(func(a,c):return a.at_tick<c.at_tick if a.at_tick!=c.at_tick else a.lane<c.lane)
			var first=wave.spawns[0].at_tick
			for spawn in wave.spawns:spawn.at_tick-=first
	b.hp_multiplier=b.balance_level.hp_multiplier
	# Freeze modifier/elite additions once, without the v1 first-spawn rewrite.
	for index in range(b.balance_level.waves.size()):
		var queue=b.balance_level.waves[index].spawns
		var end=0
		for spawn in queue:end=maxi(end,spawn.at_tick)
		if b.modifier=="rich":queue.append({"enemy":"slime","lane":0,"at_tick":end+40});queue.append({"enemy":"slime","lane":1,"at_tick":end+80})
		if b.elite and index==1 and not queue.any(func(s):return s.get("elite",false)):queue.append({"enemy":"armadillo","lane":0,"at_tick":end+100,"elite":true})
		queue.sort_custom(func(a,c):return a.at_tick<c.at_tick if a.at_tick!=c.at_tick else a.lane<c.lane)

static func damage(raw: int,resistance: int,penetration: int = 0) -> int:
	return maxi(1,roundi(raw*(100-clampi(resistance-penetration,0,60))/100.0))

static func shield(g: Dictionary, amount: int, tick: int, source: String) -> int:
	if g.hp<=0:return 0
	var pools=g.get("shield_pools",{})
	for key in pools.keys():
		if pools[key].until<=tick:pools.erase(key)
	var old=0
	for pool in pools.values():old+=pool.amount
	var prior=pools.get(source,{"amount":0}).amount
	var accepted=mini(maxi(prior,amount),maxi(0,10-old+prior))
	pools[source]={"amount":accepted,"until":tick+120}
	g.shield_pools=pools
	g.shield=mini(10,old-prior+accepted)
	return maxi(0,g.shield-mini(10,old))

static func effect(m: RefCounted,id: String) -> String:
	if id=="harvest_guard":return "准备期收获后，每名存活伙伴下一次普通行动后的冷却缩短0.5秒；不叠加，不加速独立技能。"
	for form in spec(m).forms:
		if form.id==id:return form.effect
	var upgrade=m.lookup(m.data.upgrades,id)
	match upgrade.get("stat",""):
		"damage":return "基础普通伤害 +15%（四舍五入）；定心叶刃附加伤害不加成。"
		"hp":return "大嘴生命上限与当前生命 +16。"
		"heal":return "普通治疗 +2；急救附加3不变。"
		"block":return "阻挡 +1，总上限3；已满则不出现。"
		"slow":return "常驻减速25% → 30%，不改变浓雾脉冲。"
		"seal_shield":return "结界授盾 +1，总盾上限10；同名护盾取较高值，6秒失效。"
	return upgrade.get("description",upgrade.get("effect",""))
