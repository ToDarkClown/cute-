extends "res://tests/campaign_s7_strategy_test.gd"
## Short, resumable evidence batches through the production mission and combat APIs.
const REPRESENTATIVES := ["G001", "G005", "G015", "G030", "G050", "G070", "G090", "G099", "G100"]
const MATRIX := ["mixed", "mixed_all", "mixed_full", "mixed_no_farm", "mixed_no_skill", "mixed_mistake",
	"mixed_fixed", "longneck", "longneck_fixed", "longneck_recruit", "bigmouth", "mushroom", "frontline",
	"magic", "mismatched", "bad_positions", "mixed_rotation", "mixed_move", "mixed_lanes"]
const GENERAL_ROSTER := ["bigmouth", "fog", "mushroom", "healer", "deepseek", "longneck", "claude", "bell"]
const MAGIC_ROSTER := ["fog", "deepseek", "fog", "deepseek", "claude"]
var openings := []
var stage := "D"
var variant_dir := ""
var history := false

func setup_mission(id: String, profile: String) -> RefCounted:
	var m := Model.new()
	if history:
		for entry in m.campaign.entries.values():
			var old: Array = entry.get("history", [])
			if entry.path.begins_with("res://data/campaign_s7/s7_1b/") and not old.is_empty():
				entry.merge(old.back(), true)
		m.campaign.sample_revisions.clear()
	if id in m.campaign.sample_ids():
		m.campaign.enable_samples()
		m.campaign.install(m)
		profile_at(m, m.campaign.level(id).get("sample_after", 0))
	else:
		profile_for(m, id)
	if profile != "progression":
		m.grant_campaign_preview_recruits()
	if profile == "all_full":
		for talent_id in m.Progress.NODES:
			m.grant_tree_node(talent_id)
		check(m.state.profile.tree.size() == m.Progress.NODES.size(), id + " full talent tree")
	if not variant_dir.is_empty():
		var variant: Dictionary = m.Campaign.read_json(variant_dir.path_join(id.to_lower() + ".json"))
		if variant.get("id") != id or not m.Campaign.validate(variant).is_empty():
			return null
		m.campaign.cached_levels[id] = variant
	if not m.start_mission(false, id):
		return null
	return m

func plots_of(m: RefCounted) -> Array:
	var b: Dictionary = m.state.battle
	var result := []
	for index in range(b.plots.size()):
		var id: String = b.plot_crops[index]
		var crop: Dictionary = m.crop(id)
		var ripe: bool = m.mature(index)
		result.append({"index": index, "crop": id if b.plots[index] >= 0 else "", "growth": b.plots[index],
			"maturity": crop.main_waves, "mature": ripe, "fertile": m.is_fertile_plot(index),
			"harvest_food": m.plot_harvest_food(index) if ripe else 0})
	return result

func guards_of(m: RefCounted) -> Array:
	return m.state.battle.guardians.filter(func(guard): return guard.hp > 0).map(func(guard):
		return {"id": guard.id, "actor": guard.actor, "pad": guard.pad, "hp": guard.hp})

func opening_for(m: RefCounted, id: String, profile: String, geometry: bool) -> Dictionary:
	var entry: Dictionary = m.campaign.sample_entries.get(id, m.campaign.entries.get(id, {}))
	var raw: Dictionary = m.Campaign.read_json(entry.path)
	var base: Dictionary = m.campaign.base_level(id)
	var live: Dictionary = m.level()
	var b: Dictionary = m.state.battle
	var prices := {}
	var stats := {}
	var crops := {}
	for actor in ACTORS:
		var values: Dictionary = m.stats(actor)
		prices[actor] = values.cost
		stats[actor] = {"radius": values.radius, "interval_ticks": values.interval_ticks,
			"damage": values.get("damage", 0), "damage_type": values.get("damage_type", "")}
	for crop_id in ["daikon", "leafy", "edamame"]:
		var crop: Dictionary = m.crop(crop_id)
		crops[crop_id] = {"available": m.battle_crop_open(crop_id), "waves": crop.main_waves,
			"food": crop.main_food, "cost": crop.get("main_cost", 0), "fertile_bonus": crop.get("fertile_food", m.s5.terrain.fertile.food_per_harvest_add)}
	var talents: int = m.starting_food_bonus(b.tree)
	var legacy_cap: int = base.initial_food - raw.initial_food if live.get("campaign_rules", 1) == 1 else 0
	var wave_tuning: int = live.initial_food - base.initial_food if live.has("tuning_revision") else 0
	var lineup_coverage := []
	if geometry:
		var roads := road_samples(m)
		for actor in ["bigmouth", "fog", "mushroom", "longneck"]:
			var radius: float = m.stats(actor).radius
			for pad in range(m.map_data().pads.size()):
				var center: Vector2 = m.pad_position(pad)
				var length_by_lane := roads.map(func(lane):
					return lane.filter(func(point): return center.distance_to(point.position) <= radius).size() * 24)
				lineup_coverage.append({"actor": actor, "pad": pad, "approx_lane_px": length_by_lane})
	var shell: Dictionary = m.definition("shell_slime", false)
	return {"level": id, "stage": stage, "profile": profile, "source_path": entry.path,
		"raw_initial_food": raw.initial_food, "level_initial_food": live.initial_food, "runtime_initial_food": b.food,
		"sources": {"cap": legacy_cap, "wave_tuning": wave_tuning, "talents": talents, "external": 0,
			"residual": b.food - raw.initial_food - legacy_cap - wave_tuning - talents},
		"raw_team_cap": raw.team_cap, "team_cap": m.team_cap(), "wave_count": live.waves.size(),
		"campaign_rules": live.get("campaign_rules", 1), "content_revision": live.get("content_revision", 1),
		"tuning_revision": live.get("tuning_revision", ""), "stat_revision": b.balance_snapshot.get("stat_revision", ""),
		"balance_revision": b.balance_revision, "prices": prices, "stats": stats, "crops": crops,
		"recruits": b.campaign_recruits, "assist_used": b.assist_used, "tree": b.tree,
		"plots": plots_of(m), "goal": live.goal, "coverage": lineup_coverage,
		"lanes": b.route.paths.size(), "shell_armor": shell.get("physical_resist_pct", 0),
		"first_wave": m.wave_queue()}

func try_opening(m: RefCounted, actor: String) -> Dictionary:
	var initial: int = m.state.battle.food
	for pad in range(m.map_data().pads.size()):
		if not m.place(actor, pad):
			break
	var count: int = m.state.battle.guardians.size()
	return {"count": count, "cost": initial - m.state.battle.food, "food": m.state.battle.food}

func write_evidence(path: String, complete: bool) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"stage": stage, "complete": complete, "assertions": assertions,
			"failures": failures, "openings": openings, "traces": traces}))
		file.close()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	var ids := REPRESENTATIVES.duplicate()
	var policies := MATRIX.duplicate()
	for arg in args:
		if arg.begins_with("--ids="):
			ids = Array(arg.trim_prefix("--ids=").split(",", false))
		elif arg.begins_with("--policies="):
			policies = Array(arg.trim_prefix("--policies=").split(",", false))
		elif arg.begins_with("--stage="):
			stage = arg.trim_prefix("--stage=")
		elif arg.begins_with("--variant-dir="):
			variant_dir = arg.trim_prefix("--variant-dir=")
		elif arg == "--previous-catalog":
			history = true
	if "--audit-all" in args:
		ids = Model.new().campaign.ids()
		policies = []
	for id in ids:
		if policies.is_empty() or id == "G099":
			var m := setup_mission(id, "all_zero")
			if m == null:
				check(false, id + " main campaign entry")
				continue
			var row := opening_for(m, id, "all_zero", id in REPRESENTATIVES)
			row.opening_longneck = try_opening(m, "longneck")
			openings.append(row)
		for policy in policies:
			print("START ", id, " ", policy, " [", stage, "]")
			var trace := simulate_policy(id, policy)
			traces.append(trace)
			print(id, " ", policy, " ", trace.outcome, " hp=", trace.get("hp"), " leaks=", trace.get("leaks"))
			write_evidence(args[0], false)
	write_evidence(args[0], true)
	quit(0 if failures.is_empty() else 1)

func policy_roster(m: RefCounted, id: String, policy: String) -> Array:
	var roster: Array = MIXED.get(id, GENERAL_ROSTER)
	if policy.begins_with("longneck"):
		roster = ["longneck"]
	elif policy == "magic":
		roster = MAGIC_ROSTER
	elif policy.begins_with("mixed_lanes"):
		roster = ["bigmouth", "fog", "mushroom", "deepseek", "longneck", "healer", "claude", "mushroom", "fog", "bell"]
	elif PROFILE_ROSTERS.has(policy):
		roster = PROFILE_ROSTERS[policy]
	elif id == "G099" or id == "G100":
		roster = ["bigmouth", "fog", "mushroom", "deepseek", "healer", "longneck", "mushroom", "deepseek", "claude", "healer"]
	return roster.filter(func(actor): return m.can_recruit(actor))

func farm_phase(m: RefCounted, policy: String, history: Array, sow: bool) -> void:
	var b: Dictionary = m.state.battle
	for plot in range(b.plots.size()):
		if m.mature(plot):
			var before: int = b.food
			var crop: String = b.plot_crops[plot]
			m.farm(plot)
			if b.plots[plot] == -1:
				log_action(b, history, "harvest", {"plot": plot, "crop": crop}, before)
	if not sow:
		return
	for plot in range(b.plots.size()):
		if b.plots[plot] != -1:
			continue
		var remaining: int = m.level().waves.size() - b.wave - 1
		var choices := ["leafy", "daikon"] if plot == 0 else ["daikon", "leafy"]
		if policy == "mixed_rotation" or plot == 2:
			choices = ["edamame", "daikon", "leafy"]
		if plot == 1 and b.wave == 0:
			choices = ["leafy", "daikon"]
		for crop in choices:
			if not m.battle_crop_open(crop) or m.crop(crop).main_waves > remaining:
				continue
			var before: int = b.food
			m.farm(plot, false, crop)
			if b.plots[plot] >= 0:
				log_action(b, history, "plant", {"plot": plot, "crop": crop}, before)
				break

func setup_guards(m: RefCounted, roster: Array, policy: String, history: Array, support: bool) -> void:
	var b: Dictionary = m.state.battle
	for guard in b.guardians.duplicate():
		if guard.hp <= 0:
			var before: int = b.food
			if m.recall(guard.id):
				log_action(b, history, "recall", {"id": guard.id, "actor": guard.actor, "pad": guard.pad}, before)
	var present := {}
	for guard in b.guardians:
		present[guard.actor] = present.get(guard.actor, 0) + 1
	var roads := road_samples(m)
	var recruited := 0
	for index in range(m.team_cap()):
		var actor: String = roster[index % roster.size()]
		if present.get(actor, 0) > 0:
			present[actor] -= 1
			continue
		var reserve: int = m.ACTIVE_SKILL_FOOD_COST if support and b.wave >= 1 and b.guardians.size() >= 2 else 0
		if b.food - reserve < m.stats(actor).cost or (actor in ["healer", "bell"] and b.guardians.is_empty()):
			continue
		var candidates := coverage_scores(m, actor, roads)
		if policy.begins_with("mixed_lanes") and b.goal.kind == "dual" and m.stats(actor).damage > 0:
			var focused := coverage_scores(m, actor, least_defended_basket(m, roads))
			for i in range(candidates.size()):
				candidates[i].value += 1.6 * focused[i].value
		var poor: bool = policy == "bad_positions"
		candidates.sort_custom(func(a, c):
			if is_equal_approx(a.value, c.value):
				return a.pad < c.pad
			return a.value < c.value if poor else a.value > c.value)
		if candidates.is_empty():
			break
		var has_mistake := policy.ends_with("_mistake") or policy == "mixed_move"
		var option: int = 1 if has_mistake and b.wave == 0 and recruited == 0 and candidates.size() > 1 else 0
		var before: int = b.food
		if m.place(actor, candidates[option].pad):
			var guard: Dictionary = b.guardians.back()
			log_action(b, history, "place", {"id": guard.id, "actor": actor, "pad": guard.pad,
				"second_choice": option == 1}, before)
			recruited += 1
	if policy == "mixed_move" and b.wave == 1 and not b.guardians.is_empty():
		var guard: Dictionary = b.guardians[0]
		var pads := coverage_scores(m, guard.actor, roads)
		pads.sort_custom(func(a, c): return a.value > c.value)
		if not pads.is_empty():
			var previous_pad: int = guard.pad
			var before: int = b.food
			if m.swap_guardian(guard.id, pads[0].pad):
				log_action(b, history, "move", {"id": guard.id, "from": previous_pad, "to": pads[0].pad}, before)

func least_defended_basket(m: RefCounted, roads: Array) -> Array:
	var coverage := [0.0, 0.0]
	for lane in range(roads.size()):
		for guard in m.state.battle.guardians:
			var stats: Dictionary = m.guardian_stats(guard)
			if stats.damage <= 0:
				continue
			var center: Vector2 = m.pad_position(guard.pad)
			var points: int = roads[lane].filter(func(point): return center.distance_to(point.position) <= stats.radius).size()
			coverage[lane % 2] += float(points * stats.damage) / stats.interval_ticks
	var basket := 0 if coverage[0] <= coverage[1] else 1
	var focused := []
	for lane in range(basket, roads.size(), 2):
		focused.append(roads[lane])
	return focused

func support_phase(m: RefCounted, history: Array, facility: bool) -> void:
	var b: Dictionary = m.state.battle
	var before: int = b.food
	if b.goal.kind == "dual":
		var weak := 0 if b.goal.hp[0] <= b.goal.hp[1] else 1
		if b.goal.hp[weak] <= 4 and m.repair(weak):
			log_action(b, history, "repair", {"basket": weak}, before)
	elif b.hp <= 7 and m.repair():
		log_action(b, history, "repair", {}, before)
	if facility and b.wave == m.level().waves.size() - 2 and b.food >= 5:
		before = b.food
		if m.equip_facility(0, "root_trap"):
			log_action(b, history, "facility", {"lane": 0, "facility": "root_trap"}, before)

func observe_tick(_model: RefCounted, _before: Dictionary) -> void:
	pass

func observe_before_tick(_model: RefCounted) -> Dictionary:
	return {}

func simulate_policy(id: String, policy: String) -> Dictionary:
	var started := Time.get_ticks_usec()
	var profile := "progression"
	if policy.begins_with("longneck") or policy == "mixed_all":
		profile = "all_zero"
	if policy == "mixed_full":
		profile = "all_full"
	var result := {"level": id, "stage": stage, "policy": policy, "profile": profile, "outcome": "invalid"}
	var m := setup_mission(id, profile)
	if m == null:
		result.error = "campaign entry rejected"
		check(false, id + "/" + policy + " campaign entry")
		return result
	var roster := policy_roster(m, id, policy)
	if roster.is_empty() or not roster.any(func(actor): return m.stats(actor).get("damage", 0) > 0):
		result.outcome = "not_applicable"
		result.error = "profile lacks a damaging guard for this policy"
		return result
	var b: Dictionary = m.state.battle
	var opening := opening_for(m, id, profile, false)
	var lengths := []
	for lane in range(b.route.paths.size()):
		lengths.append(m.path_length(lane))
	var actions := []
	var waves := []
	var deaths := {}
	var first_wounds := {}
	var facility_triggers := []
	var observation := {}
	var idle := {}
	m.combat.observation = observation
	var fixed := policy.ends_with("_fixed")
	var farm := not fixed and not policy.ends_with("_no_farm") and policy != "longneck_recruit"
	var initial_harvest := farm or policy in ["longneck_recruit", "mixed_harvest_strict_fixed"]
	var skills := policy.begins_with("mixed") and not fixed and not policy.contains("_no_skill")
	var facility := policy.begins_with("mixed") and not fixed
	var error := ""
	var wall_food := 0
	var seen_waves := []
	while b.phase == "prep":
		var wave: int = b.wave + 1
		if wave in seen_waves:
			error = "preparation repeated"
			break
		seen_waves.append(wave)
		var row := {"wave": wave, "food_open": b.food, "plots_open": plots_of(m)}
		if farm or (initial_harvest and wave == 1):
			farm_phase(m, policy, actions, farm)
		if not fixed or wave == 1:
			setup_guards(m, roster, policy, actions, skills)
		if not fixed:
			support_phase(m, actions, facility)
		row.food_start = b.food
		row.hp_start = b.hp
		row.basket_hp_start = b.goal.hp.duplicate()
		row.guards_start = guards_of(m)
		row.guardians_start = row.guards_start.size()
		row.plots_start = plots_of(m)
		if not m.start_wave():
			result.blocked_wave = row
			break
		log_action(b, actions, "start_wave", {}, b.food)
		var tick := 0
		var peak := 0.0
		var peak_enemies := 0
		var before_leaks: int = b.report.leaks.size()
		var first_action: int = actions.size()
		var damage_before: int = b.report.damage
		var heal_before: int = b.report.heal
		while b.phase == "battle" and tick < 4000:
			if skills:
				cast_if_useful(m, actions)
			var before_tick := observe_before_tick(m)
			m.tick()
			observe_tick(m, before_tick)
			tick += 1
			peak = maxf(peak, pressure_score(lengths, b.enemies))
			peak_enemies = maxi(peak_enemies, b.enemies.size())
			for guard in b.guardians:
				if not first_wounds.has(guard.id) and guard.hp < m.combat.values(guard).hp:
					first_wounds[guard.id] = {"actor": guard.actor, "wave": wave, "tick": tick, "hp": guard.hp}
				if guard.hp <= 0 and not deaths.has(guard.id):
					deaths[guard.id] = {"actor": guard.actor, "wave": wave, "tick": tick}
				elif guard.hp > 0 and guard.actor not in ["healer", "bell"] and guard.cooldown == 0 and guard.target == -1:
					idle[guard.id] = idle.get(guard.id, 0) + 1
			for event in m.events:
				if event.kind == "facility":
					facility_triggers.append({"wave": wave, "tick": tick, "facility": event.facility,
						"lane": event.slot, "targets": event.get("targets", [])})
		if b.phase == "battle":
			error = "wave exceeds 200 simulation seconds"
		var skill_delta: int = actions.slice(first_action).reduce(func(sum, a): return sum + a.food, 0)
		row.wave_food = b.food - row.food_start - skill_delta
		wall_food += row.wave_food
		row.ticks = tick
		row.seconds = tick * m.STEP
		row.peak_late_hp = snappedf(peak, 0.01)
		row.peak_enemies = peak_enemies
		row.effective_damage = b.report.damage - damage_before
		row.healing = b.report.heal - heal_before
		row.leak_events = b.report.leaks.slice(before_leaks)
		row.leaks = row.leak_events.size()
		row.leak_damage = row.leak_events.reduce(func(sum, e): return sum + e.amount, 0)
		row.hp_end = b.hp
		row.basket_hp_end = b.goal.hp.duplicate()
		row.guards_end = guards_of(m)
		row.guardians_end = row.guards_end.size()
		row.plots_end = plots_of(m)
		row.matured = []
		for plot in row.plots_end:
			if plot.mature and not row.plots_start[plot.index].mature:
				row.matured.append(plot.index)
		waves.append(row)
		for _selection in range(8):
			if b.phase != "reward":
				break
			if policy.ends_with("_strict_fixed"):
				var source: String = b.reward_queue[0].source
				if not m.decline_balance_reward(source):
					break
				log_action(b, actions, "decline_upgrade", {"source": source}, b.food)
				continue
			var choice: String = b.candidates[0] if fixed else upgrade(m)
			var before: int = b.food
			if not m.choose_upgrade(choice, b.reward_queue[0].source):
				break
			log_action(b, actions, "upgrade", {"upgrade": choice}, before)
		if b.phase == "reward":
			error = "reward selection rejected"
		if b.phase == "goal" and farm:
			farm_phase(m, policy, actions, false)
			m.complete_goal()
		row.food_end = b.food
		print(id, "/", policy, " wave ", wave, ": ", b.phase, " after ", tick, " ticks")
		if not error.is_empty():
			break
	var sources := {"initial": opening.runtime_initial_food, "harvest": 0, "net_farming": 0,
		"wave": wall_food, "upgrades": 0, "refunds": 0, "other": 0}
	var spending := {}
	for action in actions:
		if action.food < 0:
			spending[action.action] = spending.get(action.action, 0) - action.food
		elif action.food > 0:
			var source: String = {"harvest": "harvest", "upgrade": "upgrades", "recall": "refunds"}.get(action.action, "other")
			sources[source] += action.food
	sources.net_farming = sources.harvest - spending.get("plant", 0)
	var tracked_food: int = opening.runtime_initial_food + wall_food + actions.reduce(func(sum, a): return sum + a.food, 0)
	check(tracked_food == b.food, id + "/" + policy + " food ledger reconciles")
	var outcome: String = b.phase
	if b.phase in ["prep", "goal"]:
		outcome = "defeat"
		result.defeat_reason = "no damage dealer to start next wave" if b.phase == "prep" else "harvest objective not fulfilled"
	if not error.is_empty():
		outcome = "invalid"
		check(false, id + "/" + policy + ": " + error)
	var unit_stats := {}
	for action in actions:
		if action.action == "place":
			var unit_id: int = action.detail.id
			unit_stats[unit_id] = observation.get(unit_id, {}).duplicate()
			unit_stats[unit_id].actor = action.detail.actor
			unit_stats[unit_id].ready_no_target_ticks = idle.get(unit_id, 0)
	result.merge({"outcome": outcome, "error": error, "opening": opening, "roster": roster,
		"allow": {"harvest": farm or initial_harvest, "sow": farm, "recruit_after_opening": not fixed,
			"repair": not fixed, "move": policy == "mixed_move", "skill": skills, "facility": facility},
		"hp": b.hp, "basket_hp": b.goal.hp, "cart": b.goal.cart, "goal_result": b.goal.result,
		"leaks": b.leaks, "leak_damage": b.report.leaks.reduce(func(sum, e): return sum + e.amount, 0),
		"start_food": opening.runtime_initial_food, "end_food": b.food, "food_sources": sources,
		"food_spending": spending, "opening_count": waves[0].guardians_start if not waves.is_empty() else 0,
		"opening_recruit_cost": actions.filter(func(a): return a.wave == 1 and a.action == "place").reduce(func(sum, a): return sum - a.food, 0),
		"alive": guards_of(m).size(), "deaths": deaths, "first_wounds": first_wounds, "actions": actions, "operations": actions.size(),
		"waves": waves, "guard_contribution": unit_stats, "facilities": facility_triggers, "tools": b.tool_events,
		"report": b.report, "seconds": waves.reduce(func(sum, w): return sum + w.seconds, 0),
		"compute_ms": (Time.get_ticks_usec() - started) / 1000.0}, true)
	return result
