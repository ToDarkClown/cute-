extends RefCounted
const RouteUpgrades = preload("res://scripts/garden_guard/s5_route_upgrades.gd")
## Versioned combat values. Old S5 battles never enter these methods.
const REVISION="S5-2"
const CAMPAIGN_MUSHROOM_COST := 6
const SINGLE_BLOCK := "S7-3C"
const MULTI_BLOCK := "S7-3B"
# Independent of the single-slot ruleset: old S7-3C saves must not opt in on resume.
const REGIONAL_BOSS_BLOCK := "S7-5B-1"
const G100_BREAKTHROUGH := "G100-breakthrough-1"
const REGIONAL_BREAKTHROUGH := "regional-breakthrough-1"
# The second column is intentionally frozen: it belongs to S7-5B-1 saves.
const REGIONAL_BLOCK_MODES := {
	"G050": ["iron_shell", "hold"], "G100": ["furrow_ram", "charge"],
	"G150": ["bramble_caller", "pass"], "G200": ["lantern_warden", "hold"],
	"G250": ["frost_ram", "charge"], "G300": ["root_caller", "pass"],
	"G156": ["furrow_ram", ""], "G266": ["bramble_caller", ""],
}
const SCHEDULE="authored_v2"
const WaveTuning=preload("res://scripts/garden_guard/s5_wave_tuning.gd")
const TUNING_REVISION="support_20261125"
const THROW_RANGE=84.0
const THROW_SEGMENT=112.0
const THROW_WINDUP=24
const THROW_INTERRUPTED=-3
const THROW_RELOAD=40
const THROW_INTERRUPT_RECOVERY=20
const SHELL_THROWER="shell_thrower"
const SHELL_THROW_RANGE=196.0
const THROW_FLIGHT=10
const TRIAL_THROW_TICKS={
	"G011":[80,0,152,56],
	"G032":[0,125,0,86,126],
}
const GUARDIAN_DISPLAY_NAMES={"deepseek":"鸡太美","claude":"萝卜猫"}
const SUPPORT_ENEMIES=["clover_medic","wind_hare","brass_beetle","frost_moth"]
const SUPPORT_WAVE_LIMITS={"G082":6,"G090":1,"G092":6}
static var latest: Dictionary={}
static var single_block_values: Dictionary={}
static var thrower_data: Dictionary={}
static var support_data: Dictionary={}
static var tuning_data: Dictionary={}
static var tuned_values: Dictionary={}
const AUTHORED_STATS := "campaign_s7_1_r2"
const AUTHORED_STATS_EARLIER := "campaign_s7_1"
const CAMPAIGN_S7_1B := "campaign_s7_1b"
# Used for comparisons that freeze an original mainline queue as authored data.
const AUTHORED_TUNED_CONTROL := "campaign_support_control"
static var authored_values: Dictionary = {}
static var pre_refresh_values: Dictionary={}

static func authored_config(revision: String = AUTHORED_STATS) -> Dictionary:
	if not revision in [AUTHORED_STATS_EARLIER, AUTHORED_STATS, CAMPAIGN_S7_1B, AUTHORED_TUNED_CONTROL]:
		return {}
	if not authored_values.has(revision):
		var values := tuned_config().duplicate(true)
		values.stat_revision = revision
		for guardian in values.guardians:
			if guardian.id == "longneck":
				if revision != AUTHORED_TUNED_CONTROL:
					guardian.cost += 1
				if revision in [AUTHORED_STATS, CAMPAIGN_S7_1B]:
					guardian.interval_ticks = 22
				if revision == CAMPAIGN_S7_1B:
					guardian.radius = 184
					guardian.skill.bonus_damage = 3
					guardian.skill.trigger = "每第4次有效普通攻击附加3点物理伤害。跨波保留计数。"
		if revision == CAMPAIGN_S7_1B:
			for enemy in values.enemies:
				if enemy.id == "shell_slime":
					enemy.physical_resist_pct = 58
					enemy.skill = "58%物理抗性，受到完整术式伤害。"
		authored_values[revision] = values
	return authored_values[revision]

static func support() -> Dictionary:
	if support_data.is_empty():
		support_data=canonical(JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_battle_support.json")))
	return support_data

static func install_support_enemies(level: Dictionary) -> void:
	var number:=campaign_number(level.id)
	if number==0:return
	# Keep the authored peak by default. These stages were tuned against both lineups.
	var setup_waves:=mini(level.waves.size(),SUPPORT_WAVE_LIMITS.get(level.id,level.waves.size()-1))
	for index in range(setup_waves):
		var used={}
		for spawn in level.waves[index].spawns:
			if spawn.get("elite",false):continue
			var replacement: String
			match spawn.enemy:
				"armadillo":
					if number>=8:
						replacement="wind_hare" if number<22 or (index+spawn.lane)%2==0 else "brass_beetle"
				"roller":
					if number>=33 and (index+spawn.lane)%3==1:replacement="frost_moth"
				"herb_snail":
					replacement="clover_medic"
			# Avoid piling up repeated casts on one lane in the same wave.
			var key: String=replacement+str(spawn.lane)
			if replacement.is_empty() or used.has(key):continue
			spawn.enemy=replacement
			used[key]=true

const CHESTNUT := "chestnut_slinger"
static var chestnut_data: Dictionary = {}
static var chestnut_art_confirmed := false

static func chestnut() -> Dictionary:
	if chestnut_data.is_empty():
		chestnut_data=canonical(JSON.parse_string(FileAccess.get_file_as_string("res://data/s7_chestnut_slinger.json")))
	return chestnut_data

## An incomplete resource sync must not publish a broken shop/guide entry.
## Remember success only; a subsequent import can make the entry available.
static func chestnut_art_ready() -> bool:
	if chestnut_art_confirmed:
		return true
	var pack := chestnut()
	var frame_paths: Dictionary = pack.get("frames",{})
	var skin: String = pack.get("item",{}).get("id","")
	if skin.is_empty():
		return false
	for outfit in ["default",skin]:
		var path: String = frame_paths.get(CHESTNUT + "/" + outfit + "/battle","")
		if path.is_empty() or not ResourceLoader.exists(path,"SpriteFrames"):
			return false
		for dependency in ResourceLoader.get_dependencies(path):
			# Imported resources may describe a UID plus a fallback path.
			# Do not mistake a dependency's optional type field for a path.
			var dependency_path := ""
			for part in dependency.split("::",false):
				if part.begins_with("res://"):
					dependency_path = part
					break
				if part.begins_with("uid://"):
					dependency_path = part
			if dependency_path.is_empty() or not ResourceLoader.exists(dependency_path):
				return false
		var frames := ResourceLoader.load(path,"SpriteFrames") as SpriteFrames
		if frames == null:
			return false
		for clip in ["idle","move","windup","attack","interrupt","hurt"]:
			if not frames.has_animation(clip) or frames.get_frame_count(clip) == 0:
				return false
			for index in frames.get_frame_count(clip):
				var frame := frames.get_frame_texture(clip,index)
				if frame == null or (frame is AtlasTexture and frame.atlas == null):
					return false
	chestnut_art_confirmed = true
	return true

static func shell_thrower() -> Dictionary:
	if thrower_data.is_empty():
		thrower_data=canonical(JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_shell_thrower.json")))
	return thrower_data

static func legacy_throw_damage(level_id: String, wave: int, spawn: Dictionary) -> int:
	if wave!=2 or spawn.get("enemy")!="slime" or spawn.get("lane")!=1 or spawn.get("elite",false):return 0
	var tick=spawn.get("at_tick")
	if level_id=="G011" and tick==0:return 10
	if level_id=="G032" and tick in [125,155,185]:return 15
	return 0

static func campaign_number(id: String) -> int:
	return id.substr(1).to_int() if id.begins_with("G") else 0

static func campaign_team_cap(number: int) -> int:
	if number>=96:return 12
	if number>=91:return 11
	if number>=86:return 10
	if number>=71:return 9
	if number>=61:return 8
	if number>=51:return 7
	if number>=41:return 6
	return 5 if number>=11 else 4

static func peak_thrower_count(number: int) -> int:
	if number>=96:return 5
	if number>=86:return 4
	if number>=61:return 3
	if number>=36:return 2
	return 1 if number>=5 else 0

static func thrower_damage(number: int) -> int:
	return 10 if number<=20 else 12

static func thrower_armor(number: int) -> int:
	return 30 if number>=96 else 20 if number>=86 else 0

static func valid_throw_spawn(level: Dictionary, wave: int, spawn: Dictionary) -> bool:
	var level_id: String=level.id
	var number:=campaign_number(level_id)
	var damage=spawn.get("throw_damage")
	if level.get("campaign_rules", 1) == 2:
		var armor = spawn.get("throw_armor", 0)
		return spawn.enemy == SHELL_THROWER and not spawn.get("elite", false) 			and damage is int and damage >= 1 and damage <= 40 and armor is int and armor >= 0 and armor <= 50
	if level.get("tuning_revision")==TUNING_REVISION:
		if spawn.enemy!=SHELL_THROWER or spawn.get("elite",false):return false
		var rank: int=tuning().classic.get(level_id,{}).get("rank",number)
		var stats:=WaveTuning.throw_stats(rank)
		return rank>=5 and damage==stats.throw_damage and spawn.get("throw_armor",0)==stats.get("throw_armor",0)
	if spawn.enemy!=SHELL_THROWER:
		var legacy:=legacy_throw_damage(level_id,wave,spawn)
		return not spawn.has("throw_armor") and legacy>0 and damage==legacy
	if number<5 or spawn.get("elite",false):return false
	if not spawn.has("throw_armor") and level_id=="G032" and spawn.lane==1 and damage==15:return true
	return damage==thrower_damage(number) and spawn.get("throw_armor",0)==thrower_armor(number)

static func install_campaign_throws(level: Dictionary) -> void:
	var number:=campaign_number(level.id)
	var peak:=peak_thrower_count(number)
	if peak==0:return
	var trial_ticks: Array=TRIAL_THROW_TICKS.get(level.id,[])
	for index in range(level.waves.size()):
		var count:=maxi(1,peak-1) if index<level.waves.size()-1 else peak
		var queue: Array=level.waves[index].spawns
		# Rebuild from the same slots on retry, including saves from the first trial.
		for spawn in queue:
			if not spawn.has("throw_damage"):continue
			if spawn.enemy==SHELL_THROWER:spawn.enemy="slime"
			spawn.erase("throw_damage")
			spawn.erase("throw_armor")
		var candidates:=queue.filter(func(s):return s.enemy=="slime" and not s.get("elite",false))
		var lane_counts: Dictionary={}
		var end_tick: int=queue.back().at_tick
		for slot in range(mini(count,candidates.size())):
			var desired_tick:=end_tick*float(slot+1)/(count+1)
			var trial_tick: int=trial_ticks[index] if index<trial_ticks.size() else -1
			var chosen: int=candidates.find_custom(func(s):return s.lane==1 and s.at_tick==trial_tick)
			if chosen<0:
				var best:=INF
				for i in range(candidates.size()):
					var candidate: Dictionary=candidates[i]
					var score: float=absf(candidate.at_tick-desired_tick)+lane_counts.get(candidate.lane,0)*(end_tick+1)
					if score<best:best=score;chosen=i
			var spawn: Dictionary=candidates.pop_at(chosen)
			lane_counts[spawn.lane]=lane_counts.get(spawn.lane,0)+1
			spawn.enemy=SHELL_THROWER
			spawn.erase("elite")
			spawn.throw_damage=thrower_damage(number)
			var armor:=thrower_armor(number)
			if armor>0:spawn.throw_armor=armor

static func config() -> Dictionary:
	if latest.is_empty():
		latest=canonical(JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_balance_v2.json")))
		single_block_values = latest.single_block_rules
		latest.erase("single_block_rules")
	return latest

static func single_block_config() -> Dictionary:
	config()
	return single_block_values

static func tuning() -> Dictionary:
	if tuning_data.is_empty():tuning_data=canonical(JSON.parse_string(FileAccess.get_file_as_string(WaveTuning.PATH)))
	return tuning_data

static func tuned_config() -> Dictionary:
	if tuned_values.is_empty():
		var data:=tuning()
		tuned_values=config().duplicate(true)
		tuned_values.tuning_revision=data.revision
		tuned_values.attack_slow_multiplier=data.attack_slow_multiplier
		for entry in tuned_values.guardians:entry.merge(data.guardian_overrides.get(entry.id,{}),true)
		for entry in tuned_values.enemies:entry.merge(data.enemy_overrides.get(entry.id,{}),true)
		var special:=support().enemies.duplicate(true) as Dictionary
		special[SHELL_THROWER]=shell_thrower().enemy.duplicate(true)
		for actor in data.special_overrides:
			var changes: Dictionary=data.special_overrides[actor].duplicate()
			if changes.has("cast"):
				special[actor].cast.merge(changes.cast,true)
				changes.erase("cast")
			special[actor].merge(changes,true)
		tuned_values.special_enemies=special
	return tuned_values

static func valid_snapshot(snapshot: Dictionary,tuned: bool) -> bool:
	if tuned:return snapshot==tuned_config()
	if snapshot==config():return true
	if pre_refresh_values.is_empty():
		pre_refresh_values=config().duplicate(true)
		for guardian in pre_refresh_values.guardians:
			match guardian.id:
				"deepseek":guardian.name="DeepSeek·潮汐引路员";guardian.skill.name="回潮"
				"claude":guardian.name="Claude·纸叶结界师";guardian.skill.name="纸叶结界"
		for form in pre_refresh_values.forms:
			if form.id in ["deepseek_fan","deepseek_pool","claude_fold","claude_trap"]:form.erase("name")
	return snapshot==pre_refresh_values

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

static func guardian_ids_by_food(costs: Dictionary = {}) -> Array:
	if costs.is_empty():
		costs = {}
		for guardian in tuned_config().guardians:
			costs[guardian.id] = guardian.cost
	var original := costs.keys()
	var ordered := original.duplicate()
	ordered.sort_custom(func(a, b):
		if costs[a] == costs[b]:
			return original.find(a) < original.find(b)
		return costs[a] < costs[b])
	return ordered

static func spec(m: RefCounted) -> Dictionary:
	return m.state.battle.get("balance_snapshot",tuned_config())

static func single_block(m: RefCounted) -> bool:
	return m.state.battle.is_empty() or spec(m).has("single_block_rules")

static func regional_boss_block_mode_for_level(level_id: String, boss_id: String) -> String:
	var pair: Array = REGIONAL_BLOCK_MODES.get(level_id, [])
	if pair.is_empty() or pair[0] != boss_id:
		return ""
	return "hold" if level_id == "G050" else "breakthrough"

static func boss_block_revision(level_id: String) -> String:
	match level_id:
		"G050": return REGIONAL_BOSS_BLOCK
		"G100": return G100_BREAKTHROUGH
	return REGIONAL_BREAKTHROUGH if REGIONAL_BLOCK_MODES.has(level_id) else ""

static func upgrades_boss_block(b: Dictionary) -> bool:
	var id: String = b.get("mechanics", {}).get("boss", {}).get("id", "")
	return regional_boss_block_mode_for_level(b.level, id) == "breakthrough" and regional_boss_block_mode(b) != "breakthrough"

static func regional_boss_block_mode(b: Dictionary) -> String:
	var snapshot: Dictionary = b.get("balance_snapshot", {})
	if not snapshot.has("single_block_rules") or not snapshot.has("regional_boss_block_revision"):
		return ""
	return boss_rule_for_revision(b.level, b.get("mechanics", {}).get("boss", {}).get("id", ""), snapshot.regional_boss_block_revision)

static func boss_rule_for_revision(level_id: String, id: String, revision: Variant) -> String:
	var mode := regional_boss_block_mode_for_level(level_id, id)
	if mode.is_empty():
		return ""
	if revision == REGIONAL_BOSS_BLOCK:
		return REGIONAL_BLOCK_MODES[level_id][1]
	return mode if revision == boss_block_revision(level_id) else ""

static func block_config(m: RefCounted) -> Dictionary:
	return spec(m).get("single_block_rules", single_block_config())

static func block_rules_revision(m: RefCounted) -> String:
	return block_config(m).revision if single_block(m) else MULTI_BLOCK

static func upgrade_allowed(m: RefCounted, id: String) -> bool:
	return not single_block(m) or not id in block_config(m).excluded_upgrades

static func form_allowed(m: RefCounted, id: String) -> bool:
	return not single_block(m) or not id in block_config(m).excluded_forms

static func definition(m: RefCounted, actor: String, guardian: bool = true) -> Dictionary:
	var values:=spec(m)
	if not guardian:
		if values.get("special_enemies",{}).has(actor):return values.special_enemies[actor]
		if actor==CHESTNUT:return chestnut().enemy
		if actor==SHELL_THROWER:return shell_thrower().enemy
		if actor in SUPPORT_ENEMIES:return support().enemies[actor]
	var entry: Dictionary=m.lookup(values.guardians if guardian else values.enemies,actor)
	if guardian and actor == "bigmouth" and single_block(m):
		entry = entry.duplicate()
		entry.block = block_config(m).bigmouth_capacity
	# A saved battle can carry the original display names in its balance snapshot.
	if guardian and not entry.is_empty() and GUARDIAN_DISPLAY_NAMES.has(actor):
		entry=entry.duplicate()
		entry.name=GUARDIAN_DISPLAY_NAMES[actor]
	if guardian and actor == "mushroom" and m.state.battle.get("tactics_revision", 0) == 1:
		entry = entry.duplicate(true)
		entry.damage -= 2
		var secondary := roundi(entry.damage * entry.secondary_damage_pct / 100.0)
		entry.skill.trigger = "基础普通攻击对主目标造成%d点物理伤害，爆心%d内最近%d名次目标各受%d点伤害。" % [entry.damage, entry.splash_radius, entry.max_targets - 1, secondary]
	return entry

static func stats(m: RefCounted, actor: String) -> Dictionary:
	var d: Dictionary = m.definition(actor).duplicate(true)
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
	if b.has("growth_ranks"):
		d.hp += m.growth_bonus(actor + "_hp")
		d.damage += m.growth_bonus(actor + "_damage")
		if actor in ["longneck", "mushroom", "deepseek", "claude"]:
			d.damage += m.growth_bonus("ranged_damage")
		if actor == "healer":
			d.heal += m.growth_bonus("healer_heal")
	d.interval_multiplier_applied=maxf(.7,multiplier)
	d.push=0 if form=="deepseek_pool" else mini(80,(32 if form=="deepseek_fan" else 48)+(16 if "tidal_push" in upgrades else 0)+(m.growth_bonus("tidal_pixels") if actor=="deepseek" else 0))
	if actor=="bigmouth":
		if form=="bigmouth_bastion" and not single_block(m):d.block+=1;d.damage=maxi(1,d.damage-2)
		if form=="bigmouth_counter":d.block=1;d.hp+=8
		d.block=mini(block_config(m).bigmouth_capacity if single_block(m) else 3,d.block)
	if actor=="mushroom":
		if form=="mushroom_chain":d.damage=maxi(1,d.damage-1)
		if form=="mushroom_mycelium":d.damage=maxi(1,d.damage-2)
	if actor=="bell" and form=="bell_resonance":d.interval_multiplier=.7;d.buff_ticks=40;d.max_targets=2+(1 if "s3_bell_group" in upgrades else 0)
	d.seal_shield=mini(10,(7 if form=="claude_fold" else 5)+(1 if "paper_shield" in upgrades else 0)+(1 if "paper_guard" in tree else 0)+(m.growth_bonus("seal_shield") if actor=="claude" else 0))
	if d.damage > 0:
		d.damage += RouteUpgrades.attack_bonus(form, actor)
	if actor == "healer" and form == "route_heal":
		d.heal += 4
	if form == "route_health":
		d.hp += 8
	d.attack_rate = RouteUpgrades.attack_rate(form, d.damage)
	d.interval_ticks = maxi(1, roundi(d.interval_ticks * d.interval_multiplier_applied / d.attack_rate))
	return d

static func interval(m: RefCounted,g: Dictionary) -> int:
	var d=stats(m,g.actor)
	var multiplier=d.interval_multiplier_applied
	if g.get("buff_until",0)>m.state.battle.tick:multiplier*=g.buff_multiplier
	var base=definition(m,g.actor).interval_ticks
	if "highground" in m.level().enabled_terrain and g.pad==m.state.battle.route.highground_pad and g.actor in ["longneck","mushroom","deepseek","claude"]:multiplier*=1.1
	return maxi(1,roundi(base*maxf(.7,multiplier)*attack_slow(m,g,m.state.battle.tick)/d.attack_rate))

static func attack_slow_multiplier(m: RefCounted) -> float:
	return spec(m).get("attack_slow_multiplier",1.4)

static func attack_slow(m: RefCounted,entity: Dictionary,tick: int) -> float:
	return attack_slow_multiplier(m) if entity.get("attack_slow_until",0)>tick else 1.0

static func frozen(entity: Dictionary,tick: int) -> bool:
	return entity.get("freeze_until",0)>tick

static func install(m: RefCounted, previous: Dictionary, retry: bool) -> void:
	var b=m.state.battle
	if retry and previous.get("ruleset")=="S5" and previous.get("level")==b.level:
		if previous.get("balance_revision")==REVISION:
			b.balance_revision=REVISION;b.balance_snapshot=previous.balance_snapshot.duplicate(true);b.schedule_revision=SCHEDULE;b.lane_rules=SCHEDULE;b.armor_revision=2
			if not single_block(m):
				b.upgrades = previous.upgrades.duplicate()
				b.form = previous.form
				if previous.has("reward_history"):
					b.reward_history = previous.reward_history.duplicate(true)
			b.balance_level=previous.balance_level.duplicate(true);b.hp_multiplier=b.balance_level.hp_multiplier
			if not b.level.begins_with("G"):
				b.food+=b.balance_level.initial_food-m.level(b.level).initial_food
			if not b.balance_level.has("tuning_revision") and b.balance_level.get("campaign_rules", 1) == 1:
				if b.has("campaign_snapshot"):
					var shipped: Dictionary=m.campaign.base_level(b.level, b.campaign_snapshot.level.get("content_revision", 1))
					var saved_level: Dictionary=b.campaign_snapshot.level
					var updated:=saved_level.duplicate()
					updated.team_cap=shipped.team_cap
					updated.initial_food=shipped.initial_food
					if not shipped.is_empty() and updated==shipped:
						b.campaign_snapshot.level=updated
						b.balance_level.team_cap=updated.team_cap
						b.balance_level.initial_food=updated.initial_food
						b.food+=updated.initial_food-saved_level.initial_food
				install_campaign_throws(b.balance_level)
			b.team_cap=b.balance_level.team_cap
		elif not b.level.begins_with("G"):
			b.food+=m.lookup(m.data.levels,b.level).initial_food-m.level(b.level).initial_food
		return
	# Old editor overrides deliberately stay v1; built-ins and classic new
	# expeditions enter v2. Conversion is an explicit editor operation.
	if b.level.begins_with("G") and m.level().get("balance_revision","")!=REVISION:return
	b.balance_level=m.level(b.level).duplicate(true)
	var authored: bool = b.balance_level.get("campaign_rules", 1) == 2
	var tuned: bool=b.balance_level.get("tuning_revision")==TUNING_REVISION
	b.balance_revision=REVISION;b.balance_snapshot=(authored_config(b.balance_level.get("stat_revision", AUTHORED_STATS)) if authored else tuned_config() if tuned else config()).duplicate(true);b.schedule_revision=SCHEDULE;b.lane_rules=SCHEDULE;b.armor_revision=2
	if m.trial_block_rules != MULTI_BLOCK:
		b.balance_snapshot.single_block_rules = single_block_config().duplicate(true)
		if authored and REGIONAL_BLOCK_MODES.has(b.level) and m.campaign.positions.has(b.level) \
				and not m.campaign.cached_levels.has(b.level) and not m.campaign.overrides.has(b.level) \
				and not regional_boss_block_mode_for_level(b.level, b.get("mechanics", {}).get("boss", {}).get("id", "")).is_empty():
			b.balance_snapshot.regional_boss_block_revision = boss_block_revision(b.level)
	if m.campaign.positions.has(b.level):
		for guardian in b.balance_snapshot.guardians:
			if guardian.id == "mushroom":
				guardian.cost = CAMPAIGN_MUSHROOM_COST
				b.balance_snapshot.mushroom_cost_revision = 1
				break
	b.hp_multiplier=b.balance_level.hp_multiplier
	if authored and b.modifier != "rich" and not b.elite:
		return
	# Freeze modifier/elite additions once, without the v1 first-spawn rewrite.
	for index in range(b.balance_level.waves.size()):
		var queue=b.balance_level.waves[index].spawns
		var end=0
		for spawn in queue:end=maxi(end,spawn.at_tick)
		if b.modifier=="rich":queue.append({"enemy":"slime","lane":0,"at_tick":end+40});queue.append({"enemy":"slime","lane":m.escort_lane(),"at_tick":end+80})
		if b.elite and index==1 and not queue.any(func(s):return s.get("elite",false)):queue.append({"enemy":"armadillo","lane":0,"at_tick":end+100,"elite":true})
		queue.sort_custom(func(a,c):return a.at_tick<c.at_tick if a.at_tick!=c.at_tick else a.lane<c.lane)
	if not tuned and not authored:install_campaign_throws(b.balance_level)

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
	if id=="harvest_guard":return "准备期收获后，所有存活伙伴下次普通行动冷却缩短 0.5 秒（不叠加，不加速技能）。"
	if id=="last_basket":return "每波仓库首次扣血时，为所有存活守卫各加 3 点护盾（护盾抵挡或运菜车等目标受损不触发）。"
	if id=="tidal_push":return "后推距离 +16（最高 80，缓冲球印形态不适用）。"
	if id=="paper_range":return "萝卜猫的攻击与结界施放范围 +30。"
	if single_block(m):
		match id:
			"bigmouth_counter":return "阻挡上限仍为 1，生命上限 +8；自身扣血时会反击 5 点物理伤害（每秒最多 1 次）。"
			"bigmouth_bastion", "double_block":return "旧战局专用，单目标阻挡规则下不会出现。"
	match id:
		"bigmouth_bastion":return "阻挡 2→3，普攻伤害 8→6（护田架势不变，阻挡上限 3）。"
		"bigmouth_counter":return "阻挡 2→1，生命 72→80；自身扣血时会反击 5 点物理伤害（每秒最多 1 次）。"
		"mushroom_chain":return "普攻伤害 10→9（溅射仍为 70%）；赶跑主目标时，会对半径 54 内最多 3 名来客追加 4 点物理伤害（不会连续触发）。"
		"mushroom_mycelium":return "普攻伤害 10→8（溅射仍为 70%）；命中后留下半径 60 的 20% 减速菌毯，持续 2 秒（每位只留最新一块，多减速取最强）。"
		"bell_resonance":return "攻速增益提高至 30%（持续 2 秒，每 3 秒触发），同时生效人数由 3 人减为 2 人。"
		"bell_calm":return "改为护盾支援：每 4 秒为最多 3 名其他伙伴加 4 点护盾（持续 6 秒，总盾上限 10，优先缺盾伙伴）。"
		"deepseek_fan":return "拍球震退目标上限 3→5，后推距离 48→32（精英 16，触发间隔不变）。"
		"deepseek_pool":return "拍球改为在地面留下半径 88 的减速区（减速 30%，持续 3 秒，冷却 7 秒，每位只留最新一处，不再后推）。"
		"claude_fold":return "结界护盾 5→7、保护人数 2→1、护盾范围 112→128，触发半径 64→48（普攻不变）。"
		"claude_trap":return "结界不再提供护盾；改为影响最多 4 名来客，减速提升至 40%（精英上限 35%）、持续 3 秒，触发半径扩大至 80。"
	for form in spec(m).forms:
		if form.id==id:return form.effect
	var upgrade=m.lookup(m.data.upgrades,id)
	match upgrade.get("stat",""):
		"damage":return "基础普攻伤害 +15%（四舍五入，不加成定心叶刃的额外伤害）。"
		"hp":return "大嘴生命上限 +16，并立即回复 16 点生命。"
		"heal":return "普通治疗 +2（急救额外回复的 3 点不变）。"
		"block":return "阻挡上限 +1（最高 3 名）。"
		"slow":return "常驻减速 25% → 30%（不影响浓雾脉冲）。"
		"seal_shield":return "结界护盾 +1（总盾上限 10，同类护盾取高值，持续 6 秒）。"
	return upgrade.get("description",upgrade.get("effect",""))

static func codex_guardian_skill(id: String, definition: Dictionary, stats: Dictionary) -> String:
	match id:
		"bigmouth":
			return "阻挡来客且生命低于 60% 时自动触发减伤（开波即就绪）。"
		"healer":
			return "治疗生命低于 35% 的伙伴时，本次治疗额外 +3（不能给自己或基地回血，不能复活；没有其他伤员不耗冷却）。"
		"longneck":
			var bonus: int = int(definition.get("skill", {}).get("bonus_damage", 4))
			return "每第 4 次有效普攻附带 %d 点额外物理伤害，计数跨波保留。" % bonus
		"fog":
			return "范围内至少有 3 名地面来客时自动触发强力减速，优先覆盖最靠近终点的来客（与常驻减速取最强值，不叠加）。"
		"mushroom":
			var radius: int = int(stats.get("splash_radius", definition.get("splash_radius", 76)))
			var extras: int = maxi(1, int(stats.get("max_targets", definition.get("max_targets", 4))) - 1)
			return "普攻命中主目标，同时波及周围半径 %d 内最近 %d 名来客。" % [radius, extras]
		"bell":
			return "范围内至少有 2 名其他伙伴时自动奏响，为最多 3 名伙伴缩短 20% 普攻／治疗间隔（不加速技能）。"
		"deepseek":
			return "以射程内最靠近终点的来客为中心，将同路附近最多 3 名未被阻挡的地面来客向后震退（精英距离减半，无目标时不耗冷却）。"
	return str(definition.get("skill", {}).get("trigger", ""))

static func codex_enemy_skill(id: String, fallback: String) -> String:
	match id:
		"clover_medic":
			# The original dose comes from this battle snapshot. Only its display text changes.
			return fallback.replace("受伤同伴","受伤目标").replace("最低的同伴","最低的目标")+" 被拦住也能施法，包括救自己。"
		"slime":
			return "没有特殊技能，沿路线慢步前进。"
		"armadillo":
			return "天生移速快，被阻挡时攻击频率也很高。"
		"shell_slime":
			if "不再给所有物种" in fallback:
				return "拥有高额物理抗性，但会受到完整术式伤害。"
			return fallback
		"roller":
			return "连续 3 秒未被阻挡后会先警示 0.75 秒，随后高速冲锋；首次撞上大嘴会追加 6 点伤害（每只仅触发一次，被成功拦下后不再蓄势）。"
		"sprout_slime":
			return "被赶跑后会在原地分裂出 2 只小花苞团子（小团子不再分裂，漏进基地也不会分裂）。"
		"herb_snail":
			return "每 4 秒蓄力 1 秒，为同路附近最多 2 名受伤同伴各回 5 点生命（不治疗自己、其他蜗牛及地下目标）。"
		"burrow_mole":
			return "遇到前方能拦住它的大嘴，会刨土预警约 1 秒，再从下方绕过。每只只试一次，潜行时打不到，露头后可以再打。"
		"shell_thrower":
			return "只瞄当前射程内的守卫，优先打后排；够不到后排就打近处前排。投出种子后会重新装填，被拦住也能再投。"
		"slimelet":
			return "由花苞史莱姆分裂而成，不会再次分裂，也不会产出筹备粮。"
	return fallback

static func codex_enemy_counter(id: String, fallback: String, model: Variant = null) -> String:
	# Historical AI/combat snapshots retain their original text; never suggest a
	# skill a player cannot equip on this expedition, or tell them to cast an empty slot.
	var whistle := ""
	if id in ["shell_thrower","chestnut_slinger","clover_medic"] and model != null and model.new_skill_kit() and model.tool_open("quiet_whistle"):
		whistle = " 蓄力时用收声哨打断。" if "quiet_whistle" in model.state.battle.get("tools",[]) else " 准备时可装备收声哨，打断蓄力。"
	match id:
		"shell_thrower":return "大嘴能挡路，挡不住它投种子。让医师离来路远些，留在能奶到前排的位置。"+whistle
		"chestnut_slinger":return "大嘴拦住它也会挨热栗。医师照看前排，别让同一名守卫一直吃灼烧。"+whistle
		"clover_medic":return "叶帽发亮是在备药，拦住也照样能救自己。让两名守卫的火力盖住它经过的那段路。"+whistle
		"burrow_mole":
			return "在大嘴后面另留火力，等它露头。"
		"slime":
			return "任意输出都能应对：零散时用单体，成团时用群攻。"
		"shell_slime":
			return "让大嘴拦住，给其他守卫多留几次出手的时间。术式伤害不吃它的物抗。"
		"roller":
			return "提前阻挡、范围减速或后推；大嘴需留够生命迎接冲撞。"
		"wind_hare":
			return "哨兔会催同一路的来客快跑，把两处火力叠在拐角，别让它们一口气冲过去。"
	return fallback
