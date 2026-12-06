extends "res://tests/s5_campaign_test.gd"
## Plays fixed samples through the production battle model using visible player actions.
const IDS := ["G1001", "G1002", "G1003", "G1004", "G1005", "G1006", "G1007", "G1008"]
const ACTORS := ["bigmouth", "healer", "fog", "mushroom", "longneck", "bell", "deepseek", "claude"]
const POLICIES := ["mixed", "frontline", "ranged_control", "longneck", "mushroom", "bigmouth", "mismatched", "bad_positions", "mixed_tools", "mixed_no_farm", "mixed_rotation"]
const MIXED := {
	"G1001": ["bigmouth", "healer", "bigmouth", "bigmouth"],
	"G1002": ["bigmouth", "mushroom", "fog", "healer", "bigmouth"],
	"G1003": ["mushroom", "bigmouth", "fog", "mushroom", "longneck"],
	"G1004": ["bigmouth", "deepseek", "healer", "fog", "deepseek", "longneck"],
	"G1005": ["longneck", "bigmouth", "healer", "longneck", "mushroom", "bell"],
	"G1006": ["bigmouth", "deepseek", "mushroom", "healer", "fog", "longneck"],
	"G1007": ["mushroom", "longneck", "bigmouth", "bell", "mushroom", "deepseek", "claude"],
	"G1008": ["bigmouth", "deepseek", "claude", "healer", "deepseek", "longneck", "mushroom"],
}
const PROFILE_ROSTERS := {
	"frontline": ["bigmouth", "bigmouth", "healer", "bigmouth", "healer"],
	"ranged_control": ["longneck", "fog", "mushroom", "longneck", "fog", "deepseek"],
	"longneck": ["longneck"],
	"mushroom": ["mushroom"],
	"bigmouth": ["bigmouth"],
	"mismatched": ["longneck", "healer", "healer", "bell", "healer", "bell", "healer"],
}

func profile_at(m: RefCounted, prior_clears: int) -> void:
	for id in m.campaign.ids().slice(0, prior_clears):
		if id not in m.state.profile.cleared:
			m.state.profile.cleared.append(id)
			m.unlock_clear(id)
	m.state.profile.supply = 0
	m.state.profile.talent_equipped = []

func buy_available_tree(m: RefCounted) -> void:
	var budget := 0
	for id in m.state.profile.cleared:
		if not m.campaign.is_campaign(id):
			continue
		var quote: Dictionary = m.Economy.battle_quote(id, true)
		budget += quote.base + quote.chapter
	m.add_coins(budget)
	for id in m.Progress.NODES:
		if m.talent_tree_status(id).is_empty():
			check(m.buy_tree_talent(id), "buy available talent " + id)

func roster_for(m: RefCounted, id: String, policy: String) -> Array:
	var planned: Array = PROFILE_ROSTERS.get(policy, MIXED[id])
	var result := planned.filter(func(actor): return m.can_recruit(actor))
	if policy == "mismatched" and not result.any(func(actor): return m.stats(actor).damage > 0):
		result.push_front("bigmouth")
	if not result.any(func(actor): return m.stats(actor).damage > 0):
		return []
	return result

func log_action(b: Dictionary, history: Array, name: String, data: Dictionary, food_before: int) -> void:
	history.append({"action": name, "wave": b.wave + 1, "tick": b.tick, "food": b.food - food_before,
		"food_after": b.food, "detail": data})

func road_samples(m: RefCounted) -> Array:
	var samples := []
	for lane in range(m.map_data().paths.size()):
		var length: float = m.path_length(lane)
		var points := []
		for distance in range(0, int(length), 24):
			points.append({"position": m.enemy_position({"lane": lane, "distance": distance}), "weight": 0.7 + float(distance) / length})
		samples.append(points)
	return samples

func coverage_scores(m: RefCounted, actor: String, roads: Array) -> Array:
	# Same scoring as the historic harness. Resolve existing radii and coverage
	# once per candidate batch instead of repeatedly querying the live model.
	var radius: float = m.stats(actor).radius
	var occupied := {}
	for guard in m.state.battle.guardians:
		var stats: Dictionary = m.stats(guard.actor)
		occupied[guard.pad] = {"position": m.pad_position(guard.pad), "radius": stats.radius, "damage": stats.damage}
	var road_weights := []
	for lane in roads:
		var weights := []
		for point in lane:
			var covered := 0
			for guard in occupied.values():
				if guard.damage > 0 and guard.position.distance_to(point.position) <= guard.radius:
					covered += 1
			weights.append(point.weight / (1.0 + covered * 0.9))
		road_weights.append(weights)
	var pads := []
	for pad_index in range(m.map_data().pads.size()):
		if occupied.has(pad_index):
			continue
		var center: Vector2 = m.pad_position(pad_index)
		var value := 0.0
		if actor in ["healer", "bell"]:
			for guard in occupied.values():
				if center.distance_to(guard.position) <= radius:
					value += 1.0
		else:
			var lane_scores := []
			for lane_index in range(roads.size()):
				var lane_score := 0.0
				for point_index in range(roads[lane_index].size()):
					if center.distance_to(roads[lane_index][point_index].position) <= radius:
						lane_score += road_weights[lane_index][point_index]
				value += lane_score
				lane_scores.append(lane_score)
			value += lane_scores.min() * 0.8
		pads.append({"pad": pad_index, "value": value})
	return pads

func tactics_spend(m: RefCounted, policy: String, roster: Array, history: Array, use_support: bool) -> void:
	var b: Dictionary = m.state.battle
	if policy != "mixed_no_farm":
		for plot in range(b.plots.size()):
			var before: int = b.food
			var crop: String = b.plot_crops[plot]
			if m.mature(plot):
				m.farm(plot)
				log_action(b, history, "harvest", {"plot": plot, "crop": crop}, before)
			if b.plots[plot] != -1:
				continue
			var candidates := ["edamame", "leafy", "daikon"] if policy == "mixed_rotation" and (plot + b.wave) % 2 == 0 else ["leafy", "daikon"]
			for seed in candidates:
				if m.battle_crop_open(seed) and m.crop(seed).main_waves < m.level().waves.size() - b.wave:
					m.farm(plot, false, seed)
					if b.plots[plot] >= 0:
						log_action(b, history, "plant", {"plot": plot, "crop": seed}, b.food)
						break
	for guard in b.guardians.duplicate():
		if guard.hp <= 0:
			var before: int = b.food
			if m.recall(guard.id):
				log_action(b, history, "recall", {"id": guard.id, "actor": guard.actor, "pad": guard.pad}, before)
	var present := {}
	for guard in b.guardians:
		present[guard.actor] = present.get(guard.actor, 0) + 1
	var roads := road_samples(m)
	for index in range(m.team_cap()):
		var actor: String = roster[index % roster.size()]
		if present.get(actor, 0) > 0:
			present[actor] -= 1
			continue
		if b.food < m.stats(actor).cost:
			continue
		var pads := coverage_scores(m, actor, roads)
		var poor_positions := policy == "bad_positions"
		pads.sort_custom(func(a, c):
			if is_equal_approx(a.value, c.value):
				return a.pad < c.pad
			return a.value < c.value if poor_positions else a.value > c.value)
		var before: int = b.food
		if not pads.is_empty() and m.place(actor, pads[0].pad):
			var unit: Dictionary = b.guardians.back()
			log_action(b, history, "place", {"id": unit.id, "actor": actor, "pad": unit.pad}, before)
	var before: int = b.food
	if b.goal.kind == "dual":
		var weak := 0 if b.goal.hp[0] <= b.goal.hp[1] else 1
		if b.goal.hp[weak] <= 4 and m.repair(weak):
			log_action(b, history, "repair", {"basket": weak}, before)
	elif b.hp < 8 and m.repair():
		log_action(b, history, "repair", {}, before)
	if use_support and not m.state.profile.tools.is_empty():
		var queue: Array = m.wave_queue()
		var pressure := []
		for lane in range(b.route.paths.size()):
			pressure.append(queue.filter(func(spawn): return spawn.lane == lane).size())
		var lane: int = pressure.find(pressure.max())
		var trap := "root_trap" if b.level == "G1006" else "pod_trap"
		before = b.food
		if b.food >= m.facility_cost(trap) + m.ACTIVE_SKILL_FOOD_COST and m.equip_facility(lane, trap):
			log_action(b, history, "facility", {"lane": lane, "facility": trap}, before)

func cast_if_useful(m: RefCounted, history: Array) -> void:
	var b: Dictionary = m.state.battle
	if b.tick % 12 != 0 or b.food < m.ACTIVE_SKILL_FOOD_COST:
		return
	var before: int = b.food
	if "radish_aid" in m.state.profile.tools:
		for guard in b.guardians:
			if guard.hp > 0 and guard.hp <= m.stats(guard.actor).hp * 0.38 and m.use_tool("radish_aid", Vector2.ZERO, guard.id):
				log_action(b, history, "tool", {"tool": "radish_aid", "target": guard.id}, before)
				return
	if "whistle_focus" in m.state.profile.tools:
		for enemy in b.enemies:
			var key_target: bool = enemy.actor in ["shell_thrower", "clover_medic", "frost_moth", "brass_beetle", "shell_slime"]
			var urgent: bool = m.path_length(enemy.lane) - enemy.distance <= 108
			var casting: bool = enemy.get("throw_at", -1) > b.tick or enemy.get("cast_at", -1) > b.tick
			if key_target and (casting or urgent) and m.use_tool("whistle_focus", Vector2.ZERO, enemy.id):
				log_action(b, history, "tool", {"tool": "whistle_focus", "target": enemy.id, "enemy": enemy.actor}, before)
				return

func pressure_score(lengths: Array, enemies: Array) -> float:
	# Remaining threat inside the last 260 px of each road, weighted by progress.
	var value := 0.0
	for enemy in enemies:
		var remaining: float = lengths[enemy.lane] - enemy.distance
		if remaining < 260.0 and enemy.target == -1:
			value += float(enemy.hp) * (1.0 - remaining / 260.0)
	return value

func simulate(id: String, policy: String, tree: bool = false) -> Dictionary:
	var started := Time.get_ticks_usec()
	var m := Model.new()
	if not m.start_campaign_sample(id):
		return {"level": id, "policy": policy, "outcome": "invalid", "reason": m.last_error}
	var authored: Dictionary = m.campaign.level(id)
	if tree:
		profile_at(m, m.campaign.ids().size())
		buy_available_tree(m)
		check(m.state.profile.tree.size() == m.Progress.NODES.size(), "回访样板时已购买完整天赋树")
		if not m.start_mission(false, id, "", false, true):
			return {"level": id, "policy": policy, "outcome": "invalid", "reason": m.last_error}
	var roster := roster_for(m, id, policy)
	if roster.is_empty():
		return {"level": id, "policy": policy, "outcome": "not_applicable", "reason": "阵容守卫未解锁"}
	var coins_before: int = m.state.profile.coins
	var stats_before: Dictionary = m.state.profile.duplicate(true)
	var b: Dictionary = m.state.battle
	var lengths := []
	for lane in range(b.route.paths.size()):
		lengths.append(m.path_length(lane))
	var initial_food: int = b.food
	var initial_hp: int = b.hp
	var ledger := []
	var waves := []
	var deaths := {}
	var triggers := []
	var observation := {}
	m.combat.observation = observation
	var support := policy == "mixed_tools"
	var error := ""
	while b.phase == "prep":
		tactics_spend(m, policy, roster, ledger, support)
		var wave: int = b.wave + 1
		var pre_wave_food: int = b.food
		var pre_wave_hp: int = b.hp
		var pre_wave_leaks: int = b.leaks
		if not m.start_wave():
			error = "没有可上场的输出守卫"
			break
		log_action(b, ledger, "start_wave", {}, b.food)
		var ticks := 0
		var peak := 0.0
		var peak_enemies := 0
		while b.phase == "battle" and ticks < 4000:
			if support:
				cast_if_useful(m, ledger)
			m.tick()
			ticks += 1
			peak = maxf(peak, pressure_score(lengths, b.enemies))
			peak_enemies = maxi(peak_enemies, b.enemies.size())
			for guard in b.guardians:
				if guard.hp <= 0:
					deaths[guard.id] = guard.actor
			for event in m.events:
				if event.kind == "facility":
					triggers.append({"wave": wave, "tick": ticks, "facility": event.facility, "lane": event.slot})
		if b.phase == "battle":
			error = "战斗超过 200 秒上限"
			break
		var actions := ledger.filter(func(action): return action.wave == wave)
		var skill_cost: int = actions.reduce(func(sum, action): return sum - action.food if action.action == "tool" else sum, 0)
		waves.append({"wave": wave, "ticks": ticks, "seconds": ticks * m.STEP, "hp_start": pre_wave_hp, "hp_end": b.hp, "leaks": b.leaks - pre_wave_leaks, "peak_late_hp": snappedf(peak, 0.01), "peak_enemies": peak_enemies, "wave_food": b.food - pre_wave_food + skill_cost})
		for _choice in range(8):
			if b.phase != "reward":
				break
			var option := upgrade(m)
			var before: int = b.food
			if not m.choose_upgrade(option, b.reward_queue[0].source):
				break
			log_action(b, ledger, "upgrade", {"upgrade": option}, before)
		if b.phase == "reward":
			error = "奖励选择无法完成"
			break
	var signed_food: int = ledger.reduce(func(sum, action): return sum + action.food, 0)
	var wave_food: int = waves.reduce(func(sum, wave): return sum + wave.wave_food, 0)
	var food_gained: int = ledger.reduce(func(sum, action): return sum + maxi(0, action.food), 0) + wave_food
	var food_spent: int = ledger.reduce(func(sum, action): return sum + maxi(0, -action.food), 0)
	var valid := Store.new()
	check(initial_food + signed_food + wave_food == b.food, id + "/" + policy + " 粮账对齐")
	check(not b.assist_used and b.talents.is_empty(), id + "/" + policy + " 无外部补给")
	check(m.state.profile.coins == coins_before and m.state.profile.cleared == stats_before.cleared and m.state.profile.reports == stats_before.reports, id + "/" + policy + " 样板无永久结算")
	check(m.is_balance_v2() and b.balance_level.waves == authored.waves, id + "/" + policy + " 作者固定队列")
	var final_units: Array = b.guardians.map(func(g): return {"id": g.id, "actor": g.actor, "pad": g.pad, "hp": g.hp})
	return {
		"level": id, "policy": policy, "roster": roster, "seed": b.seed, "tree": b.tree, "profile_recruits": stats_before.campaign_recruits, "initial_hp": initial_hp,
		"stat_revision": b.balance_snapshot.get("stat_revision", ""),
		"outcome": b.phase if error.is_empty() else "invalid", "error": error, "hp": b.hp, "basket_hp": b.goal.hp, "leaks": b.leaks,
		"alive": final_units.filter(func(g): return g.hp > 0).size(), "deaths": deaths, "units": final_units, "guard_contribution": observation,
		"tools": b.tool_events, "facilities": triggers, "skills": b.report.get("skills", {}), "actors": b.report.actors, "push_distance": b.report.push_distance,
		"start_food": initial_food, "end_food": b.food, "food_gained": food_gained, "food_spent": food_spent, "operations": ledger.size(), "actions": ledger,
		"waves": waves, "elapsed_ms": (Time.get_ticks_usec() - started) / 1000.0, "save_accepted_by_production_validator": valid.valid(m.state), "save_validation_message": valid.error,
	}

func read_attributes(m: RefCounted) -> Dictionary:
	var normal := {}
	for actor in ACTORS:
		normal[actor] = m.stats(actor)
	var enemies := {}
	for actor in m.campaign.ENEMIES + [m.Balance.SHELL_THROWER] + m.Balance.SUPPORT_ENEMIES + ["slimelet"]:
		enemies[actor] = m.definition(actor, false)
	var forms := {}
	for item in m.Balance.spec(m).forms:
		m.state.battle.form = item.id
		var actor: String = item.id.get_slice("_", 0)
		forms[item.id] = {"rule": item, "effective": m.stats(actor)}
	m.state.battle.form = ""
	var spec: Dictionary = m.Balance.spec(m)
	return {"stats": normal, "enemies": enemies, "forms": forms, "tree": m.state.battle.tree, "installed": spec.get("tuning_revision", ""), "stat_revision": spec.get("stat_revision", ""), "campaign_rules": m.level().get("campaign_rules", 1)}

func attributes() -> Dictionary:
	var m := Model.new()
	m.campaign.enable_samples()
	m.campaign.install(m)
	profile_at(m, 100)
	check(m.start_mission(false, "G050"), "基准关运行时属性")
	var legacy := read_attributes(m)
	check(m.start_mission(false, "G1008"), "样板关运行时属性")
	var authored := read_attributes(m)
	buy_available_tree(m)
	check(m.start_mission(false, "G1008"), "满天赋运行时属性")
	var fully_talented := read_attributes(m)
	return {"legacy": legacy, "authored": authored, "authored_with_full_tree": fully_talented}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var selected := IDS.duplicate()
	var policies := POLICIES.duplicate()
	for arg in args:
		if arg.begins_with("--level="):
			selected = [arg.get_slice("=", 1)]
		if arg.begins_with("--policy="):
			policies = [arg.get_slice("=", 1)]
	for id in selected:
		var first := traces.size()
		for policy in policies:
			var result := simulate(id, policy)
			traces.append(result)
			print(id, " ", policy, " ", result.outcome, " hp=", result.get("hp"), " leaks=", result.get("leaks"), " ", result.get("error", ""))
			check(result.outcome != "invalid", id + "/" + policy + " 模拟有终点 " + str(result.get("reason", result.get("error", ""))))
		if policies == POLICIES:
			check(traces.slice(first).any(func(row): return row.policy.begins_with("mixed") and row.outcome == "victory"), id + " 常规阵容有解")
		checkpoint()
	if "G1008" in selected and policies == POLICIES:
		var full_tree := simulate("G1008", "mixed_tools", true)
		full_tree.policy = "mixed_tools_full_tree"
		traces.append(full_tree)
	var stats := attributes()
	var report := {"complete": true, "assertions": assertions, "failures": failures, "attributes": stats, "traces": traces}
	if not args.is_empty():
		var output := FileAccess.open(args[0], FileAccess.WRITE)
		output.store_string(JSON.stringify(report, "\t"))
		output.close()
	print(JSON.stringify({"assertions": assertions, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
