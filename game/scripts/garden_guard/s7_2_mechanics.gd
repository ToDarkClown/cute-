extends RefCounted
## Versioned level rules. The selected configuration travels with the battle snapshot.

const RULES := {
	"low_fog": ["低雾", "超过 128 像素的守卫物理攻击削弱 30%，近处与术式照常。"],
	"rain_channels": ["暴雨水渠", "标记湿地内的地面来敌减速 35%，非湿地照常。"],
	"market_crates": ["集市补给", "非最终波结束时，田里有至少两种作物就获得 2 粮。"],
	"quick_convoy": ["急行车队", "滚轮怪更早蓄力，预警延长至 1.4 秒。"],
}
const FORMATIONS := {
	"patrol": "普通巡进", "swarm": "密集虫群", "rush": "高速突袭",
	"armor": "重甲前排", "support": "前排与治疗", "offset": "多路错峰",
	"concentrated": "多路集中", "escort": "护送伏击", "elite": "精英护卫", "boss": "首领与援军",
}
const BOSSES := {
	"iron_shell": {"name": "厚壳石犰", "skill": "shell", "description": "收壳额外抵挡物理伤害。张壳时借术式与集中火力进攻。半血后张壳更久。",
		"windup": 40, "interval": 120, "threshold": 50, "armor": 24, "exposure": [65, 100]},
	"furrow_ram": {"name": "犁沟滚团", "skill": "charge", "description": "蓄力后沿道路冲锋，命中首名阻挡者。可冻结或推退打断。半血后更频繁。",
		"windup": 44, "interval": 140, "threshold": 50, "damage": 12, "duration": 44, "speed": 2.25},
	"bramble_caller": {"name": "荆篱召集者", "skill": "summon", "description": "预警后从身后召来小队，数量有限。半血后带来治疗支援，适合用群攻清场。",
		"windup": 42, "interval": 130, "threshold": 50, "budget": 8, "batches": [["slime", "slime"], ["slime", "slime", "herb_snail"]]},
	"lantern_warden": {"name": "萤灯伏壳", "skill": "shell", "description": "生命剩六成时更早进入第二阶段，张壳时间显著延长。雾中靠近或用术式，趁张壳集中火力。",
		"windup": 32, "interval": 152, "threshold": 60, "armor": 34, "exposure": [42, 108]},
	"frost_ram": {"name": "冻原碾角", "skill": "charge", "description": "蓄力明显，冲锋距离长。生命剩三成半后冲锋更频繁。先控住首领，再补上近身防线。",
		"windup": 62, "interval": 168, "threshold": 35, "damage": 16, "duration": 60, "speed": 2.15},
	"root_caller": {"name": "古根召集者", "skill": "summon", "description": "先召硬壳护卫；生命剩三分之二后改召卷球来客和药篓蜗牛。先压治疗并用范围火力清理援军。",
		"windup": 50, "interval": 144, "threshold": 66, "budget": 10, "batches": [["shell_slime", "slime"], ["roller", "herb_snail"]]},
}
const TACTICS_REVISION := 1
const BOSS_TACTICS := {
	"furrow_ram": {"damage": 15, "phase_impact_bonus": 2, "speed": 2.05,
		"description": "蓄力后冲撞第一位阻挡者，第二阶段冲撞更重。冻结、推退和诱饵控制都能打断，拦住后及时补血。"},
	"bramble_caller": {"interval": 115, "budget": 10,
		"batches": [["slime", "sprout_slime"], ["roller", "slime", "herb_snail"]],
		"description": "近处召集小队，分裂怪会抢占阻挡位，第二阶段还有滚轮怪和治疗。用群攻清场，援军数量有限。"},
	"lantern_warden": {"armor": 39, "exposure": [42, 112], "shell_burst": 17, "first_ready": 52,
		"description": "低雾压制远程物理。第二阶段张壳前会预警术式反击，只命中当前阻挡者。可用控制消除反击，张壳后集中火力。"},
	"frost_ram": {"damage": 17, "phase_impact_bonus": 4, "frost_ticks": 22, "phase_interval_cut": 42, "speed": 1.98,
		"description": "沿路蓄力冲锋。第二阶段冲撞会短暂冻结阻挡者，并缩短下次蓄力间隔。可用冻结、推退或诱饵控制打断。"},
	"root_caller": {"interval": 123, "budget": 13, "attack_bonus": [0, 3],
		"batches": [["brass_beetle", "shell_slime"], ["roller", "shell_slime", "herb_snail"]],
		"description": "先召重甲护卫，第二阶段加快召集并带来治疗援军，近身攻击也会增强。集中处理药篓蜗牛并保护前排，援军数量有限。"},
}

static func rule_name(id: String) -> String:
	return RULES[id][0] if RULES.has(id) else id

static func rule_description(id: String) -> String:
	return RULES[id][1] if RULES.has(id) else ""

static func boss_definition(id: String) -> Dictionary:
	return BOSSES.get(id, {})

# G156 uses the same guard contacts, not G100's hit points or charge tuning.
# The G100 profile requires BOTH the formal level and a compatible snapshot.
const G100_BREAKTHROUGH := {
	"hp": 610, "attack_bonus": [1, 2], "speed": 1.8, "duration": 32,
	"description": "大嘴可挡住它。第一次冲撞会停下，第二次会冲破防线，之后重新计数。空冲不算。可用冻结或推退打断冲锋。"
}

static func boss_spec(config: Dictionary, block_mode: String = "", level_id: String = "") -> Dictionary:
	var id: String = config.get("id", "")
	var spec := boss_definition(id)
	if config.get("tactics_revision", 0) == TACTICS_REVISION and BOSS_TACTICS.has(id):
		spec = spec.merged(BOSS_TACTICS[id], true)
	if level_id == "G100" and block_mode == "breakthrough" and id == "furrow_ram":
		return spec.merged(G100_BREAKTHROUGH, true)
	return spec

# Once the finite squad is exhausted, a held caller may still work its way
# out. Derive this from the existing snapshot: no new spawn or damage table.
static func pressure_skill(state: Dictionary, spec: Dictionary) -> String:
	if state.skill != "summon" or not state.has("break_ready") or state.summoned < spec.budget:
		return ""
	return "拨篱" if state.id == "bramble_caller" else "踏根"

static func reinforcement_distance(boss_distance: float, index: int, count: int, spaced: bool) -> float:
	if not spaced:
		return maxf(0.0, boss_distance - 45.0 - 14.0 * index)
	var offset := 28.0 * (count - 1)
	var distance := maxf(0.0, boss_distance - 40.0 - offset) + offset - 28.0 * index
	if absf(distance - boss_distance) < 20.0:
		return boss_distance + 24.0 + 28.0 * index
	return distance

static func integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(value) and value == floor(value) and value >= low and value <= high

static func fraction(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= low and value <= high

static func validate(level: Dictionary) -> String:
	var config: Variant = level.get("mechanics", {})
	if not config is Dictionary:
		return "机制配置须为对象"
	if not level.has("mechanics"):
		for wave in level.waves:
			for spawn in wave.spawns:
				if spawn.has("boss") or spawn.has("cart_hunter") or spawn.has("ambush_progress"):
					return "首领或伏击需要已登记的机制"
		return ""
	if config.get("version") != 1 or level.get("campaign_rules") != 2 or not config.get("briefing") is String \
			or config.briefing.is_empty() or config.briefing.length() > 150 or not config.get("rules") is Array or config.rules.size() > 2:
		return "机制版本、简报或特殊规则数量无效"
	var seen := []
	for id in config.rules:
		if not id is String or not RULES.has(id) or id in seen:
			return "特殊规则未知或重复"
		seen.append(id)
	if "rain_channels" in seen and ("wetland" not in level.enabled_terrain or level.recipe.wetland_cells.is_empty()):
		return "暴雨水渠需要已启用的湿地"
	var escort: Variant = config.get("escort", {})
	if config.has("escort"):
		var lanes: Array = level.recipe.variants[0].paths
		if level.goal != "escort" or not escort is Dictionary or not integer(escort.get("lane"), 0, lanes.size() - 1) \
				or not integer(escort.get("hp"), 4, 20) or not integer(escort.get("speed"), 20, 90) \
				or not escort.get("stops") is Array or escort.stops.size() != level.waves.size():
			return "分段护送需要合法路线、生命、速度及每波一个站点"
		var previous := 0.0
		for stop in escort.stops:
			if not stop is Dictionary or not fraction(stop.get("progress"), previous + 0.01, 1.0) \
					or not integer(stop.get("wait_ticks"), 15, 200) or not stop.get("name") is String \
					or stop.name.is_empty() or stop.name.length() > 24:
				return "护送站点须沿道路依次排列并设置停靠时间"
			previous = stop.progress
		if previous != 1.0:
			return "最后一站必须是道路终点"
	var orders: Variant = config.get("orders", {})
	if config.has("orders"):
		if level.goal != "harvest" or not orders is Dictionary or orders.is_empty():
			return "收获模式需要作物订单"
		# One initial daikon is ripe. Reserve at least one plot-cycle for combat food.
		var work := 0
		var growth_ticks := {"leafy": 1, "daikon": 2, "edamame": 3}
		for crop in orders:
			if not growth_ticks.has(crop) or not integer(orders[crop], 1, 8):
				return "订单作物或数量无效"
			work += growth_ticks[crop] * orders[crop]
		if work - (2 if orders.has("daikon") else 0) >= level.waves.size() * 2:
			return "订单超过两块基础田的波次容量"
	var dual: Variant = config.get("dual", {})
	if config.has("dual"):
		if not dual is Dictionary or level.goal != "dual" or not dual.get("names") is Array or dual.names.size() != 2 \
				or not dual.get("pressure") is Array or dual.pressure.size() != level.waves.size():
			return "双筐需要两侧名称及逐波威胁"
		for label in dual.names + dual.pressure:
			if not label is String or label.is_empty() or label.length() > 40:
				return "双筐名称或威胁说明无效"
	var boss: Variant = config.get("boss", {})
	if config.has("boss") and (level.goal != "survive" or not boss is Dictionary or not BOSSES.has(boss.get("id")) \
			or not integer(boss.get("hp"), 60, 1600) or (boss.has("tactics_revision") \
			and (boss.tactics_revision != TACTICS_REVISION or not BOSS_TACTICS.has(boss.id)))):
		return "首领需要守仓目标、已注册首领及合法生命"
	var bosses := 0
	for wave in level.waves:
		var ambushes := 0
		for spawn in wave.spawns:
			if (spawn.has("cart_hunter") or spawn.has("ambush_progress")) and (not config.has("escort") \
					or not spawn.get("cart_hunter") is bool or spawn.lane != escort.lane):
				return "追击和伏击只能配置在护送路线"
			if spawn.has("ambush_progress"):
				ambushes += 1
				if not spawn.cart_hunter or not fraction(spawn.ambush_progress, 0.10, 0.92) or spawn.at_tick < 60:
					return "伏击必须提前三秒预警并设在路线内部"
			if spawn.has("boss"):
				if not config.has("boss") or spawn.boss != true or spawn.get("elite", false) or spawn.has("throw_damage") \
						or not spawn.enemy in ["armadillo", "shell_slime", "roller", "slime"]:
					return "首领出场信息无效"
				bosses += 1
		if ambushes > 3:
			return "每波最多三名伏击敌人"
	if bosses != int(config.has("boss")):
		return "每场首领战必须恰有一名首领"
	return ""

## Keep authored and historical snapshots intact. Custom briefings pass through.
static func player_briefing(note: String) -> String:
	match note:
		"给第一排留补位粮，预留控制打断冲锋。":
			return "大嘴在前排拦截，两名长颈哨兵集中输出。留粮补位，冲锋预警时可用控场打断。"
		"复核冲锋打断及错路补救。":
			return "先看首领从哪条路进场。看到冲锋预警时用控场打断，后段留一个位置补防。"
		"复核召唤上限、后援点杀和近战补位。":
			return "让蘑菇投手清理援军。留粮等召唤预警，指向首领施放哨声突击，集火结束后再吹哨。"
	return note

static func record(battle: Dictionary, event: Dictionary) -> void:
	event.wave = battle.wave + 1
	event.tick = battle.tick
	battle.report.mechanics.append(event)
