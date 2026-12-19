extends RefCounted
## Versioned level rules. The selected configuration travels with the battle snapshot.

const RULES := {
	"low_fog": ["低雾", "超过 128 像素的远程物理攻击削弱 30%，近身攻击与术式不受影响。"],
	"rain_channels": ["暴雨水渠", "湿地内的地面来客减速 35%，其他路段照常。"],
	"market_crates": ["集市补给", "每波结束时（末波除外），田里种有至少两种作物就多得 2 粮。"],
	"quick_convoy": ["急行车队", "卷球来客会更早蓄力冲锋，预警延长至 1.4 秒。"],
}
const FORMATIONS := {
	"patrol": "普通巡进", "swarm": "密集虫群", "rush": "高速突袭",
	"armor": "重甲前排", "support": "前排与治疗", "offset": "多路错峰",
	"concentrated": "多路集中", "escort": "护送伏击", "elite": "精英护卫", "boss": "首领与援军",
}
const BOSSES := {
	"iron_shell": {"name": "厚壳石犰", "skill": "shell", "description": "收壳时大幅抵挡物理伤害，可用术式消耗；张壳时集中火力进攻。半血后张壳时间更长。",
		"windup": 40, "interval": 120, "threshold": 50, "armor": 24, "exposure": [65, 100]},
	"furrow_ram": {"name": "犁沟滚团", "skill": "charge", "description": "蓄力后沿道路冲锋，撞向第一位阻挡者（可用冻结或后推打断）。半血后冲锋更频繁。",
		"windup": 44, "interval": 140, "threshold": 50, "damage": 12, "duration": 44, "speed": 2.25},
	"bramble_caller": {"name": "荆篱召集者", "skill": "summon", "description": "预警后从身后召来援军（总人数有限）。半血后会带出治疗同伴，适合用群攻清理。",
		"windup": 42, "interval": 130, "threshold": 50, "budget": 8, "batches": [["slime", "slime"], ["slime", "slime", "herb_snail"]]},
	"lantern_warden": {"name": "萤灯伏壳", "skill": "shell", "description": "生命降至六成时提前进入第二阶段，张壳时间大幅延长。雾中用近身或术式消耗，趁张壳集中火力。",
		"windup": 32, "interval": 152, "threshold": 60, "armor": 34, "exposure": [42, 108]},
	"frost_ram": {"name": "冻原碾角", "skill": "charge", "description": "蓄力时间长、冲锋距离远，生命降至 35% 后冲锋更频繁。先用控制打断，再稳住近身防线。",
		"windup": 62, "interval": 168, "threshold": 35, "damage": 16, "duration": 60, "speed": 2.15},
	"root_caller": {"name": "古根召集者", "skill": "summon", "description": "先召硬壳护卫，生命降至三分之二后改召卷球来客与药篓蜗牛。优先解决治疗，并用范围火力清理援军。",
		"windup": 50, "interval": 144, "threshold": 66, "budget": 10, "batches": [["shell_slime", "slime"], ["roller", "herb_snail"]]},
}
const TACTICS_REVISION := 1
const BOSS_TACTICS := {
	"furrow_ram": {"damage": 15, "phase_impact_bonus": 2, "speed": 2.05,
		"description": "蓄力后冲撞第一位阻挡者，第二阶段伤害更高。若带了收声哨，可在冲撞前打断蓄力；接住冲撞后记得给前排回血。"},
	"bramble_caller": {"interval": 115, "budget": 10,
		"batches": [["slime", "sprout_slime"], ["roller", "slime", "herb_snail"]],
		"description": "在附近召来援军（总人数有限），花苞史莱姆会抢占阻挡位，第二阶段还会带出卷球来客和药篓蜗牛，记得用群攻清场。"},
	"lantern_warden": {"armor": 39, "exposure": [42, 112], "shell_burst": 17, "first_ready": 52,
		"description": "低雾会削弱远程物理攻击。第二阶段张壳前会蓄力术式反击（只命中当前阻挡者），可用控制打断，趁张壳集中火力。"},
	"frost_ram": {"damage": 17, "phase_impact_bonus": 4, "frost_ticks": 22, "phase_interval_cut": 42, "speed": 1.98,
		"description": "沿路蓄力冲锋。第二阶段冲撞会短暂冻住阻挡者并加快下次蓄力，若带了收声哨，趁它蓄力时打断；同一阶段只能拦一次冲锋。"},
	"root_caller": {"interval": 123, "budget": 13, "attack_bonus": [0, 3],
		"batches": [["brass_beetle", "shell_slime"], ["roller", "shell_slime", "herb_snail"]],
		"description": "先召重甲护卫，第二阶段召唤更快并带来治疗援军，近身攻击也会增强。优先解决药篓蜗牛、护好前排（援军总数有限）。"},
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
	"description": "大嘴可以拦住它：第一次冲撞会停下，第二次会冲破防线，随后重新计数（空冲不算）。也可用冻结或后推打断冲锋。"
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
			return "让蘑菇投手清理援军，后排集中打首领和治疗怪。"
		"比较多路线合守与两筐独守。":
			return "兼顾多路合守与两筐分防，两边都要留足拦截火力。"
		"低雾限制远程物理火力，利用较长的二阶段张壳。":
			return "低雾会削弱远程物理攻击，留好火力等二阶段长时间张壳时猛攻。"
		"按两侧压力分配防线和补修机会。":
			return "按两侧压力分配守卫，把修补留给承压更重的一边。"
		"用短周期作物补人，规划最后一次交货。":
			return "用长得快的作物凑粮招人，同时算好最后一次交货时机。"
		"订单和招募争用同一批成熟作物。":
			return "交货和招人共用这批成熟作物，注意安排先后。"
		"让前哨护住转运点，并保留后段补位。":
			return "让前排守卫护住转运点，后段也留好补位火力。"
		"看到长蓄力后再出控制，避免首排孤立。":
			return "看到长蓄力预警再交控制，别让前排孤立无援。"
		"清场并击败厚壳石犰。铁壳闭合可挡物理，专家术式能持续伤害；开壳时把集中火力打进去。":
			return "清场并击败厚壳石犰。铁壳闭合时能抵挡物理攻击，用术式持续消耗；张壳时再集中火力猛攻。"
		"交两株叶菜、一颗白萝卜、两株毛豆。毛豆至少占用六个田波，头两波留田播种；先算最后一波补位的粮。":
			return "交两株叶菜、一颗白萝卜、两株毛豆。两株毛豆共需 6 波田地生长时间，头两波记得留田播种，并算好末波补位的筹备粮。"
		"每波收兵时田里至少种着两种不同作物，可多领两粮。滚滚更早尝试冲锋，预警更长；护粮和预留控制都能防止失速。":
			return "每波结束时，田里种有至少两种作物就能多领 2 粮。卷球来客会更早蓄力冲锋、预警更长，留好筹备粮和控制技能稳住节奏。"
		"荆篱召集者会分批唤伴，预算有限。群攻清理随从，长颈或主动集火处理医师与首领；上路合流和下路突袭同时存在。":
			return "荆篱召集者会分批召来援军（总人数有限）。用群攻清理随从，让长颈守住能同时打到药篓蜗牛和首领的位置。也要留意上路合流与下路突袭。"
		"犁沟滚团会预告冲锋。保留下路阻挡，雾团、鸡太美和主动控制可抢断；医师给前排恢复，另派守卫看住上路。":
			return "犁沟滚团冲锋前会有预警。留好下路拦截，用雾团、鸡太美或主动控制打断冲锋；医师照应前排，另派守卫看住上路。"
		"两条近路先合并，另一条要单独拦截，直到靠近仓库才会会合。":
			return "两条近路会先合并，另一条则要到仓库前才汇合，记得单独拦截。"
		"两路较早合流。在弯道旁布置射程较大的守卫，可以覆盖来路和合流段。":
			return "两路较早合流，在弯道旁放射程远的守卫，可以同时照顾来路与合流段。"
		"先在两条入口路段各放一个守卫，合流后留一个守位补漏。":
			return "先在两条入口各放一位守卫，合流后再留一位补漏。"
		"四个入口先收成两股，再汇入回弯。可分段削弱来敌。":
			return "四个入口先汇成两股，再并入回弯，可以分段拦截消耗来客。"
		"前哨分守，交汇处为漏怪留后备火力。":
			return "前路分头拦截，在交汇处留后备火力接住漏网来客。"
	return note

static func record(battle: Dictionary, event: Dictionary) -> void:
	event.wave = battle.wave + 1
	event.tick = battle.tick
	battle.report.mechanics.append(event)
