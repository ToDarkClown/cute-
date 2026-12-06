extends "res://tests/s7_2_strategy_test.gd"
## Candidate-only runner. Stage data, purchases and outcomes use production APIs.

const Profiles := preload("res://scripts/garden_guard/s7_growth_profiles.gd")
const Ledger := preload("res://scripts/garden_guard/s7_3_growth_ledger.gd")
const Objectives := preload("res://scripts/garden_guard/s7_2_battle_ui.gd")
var candidate_dir := ""
var prior_by_id := {}
var growth_receipt := {}
var candidates := {}
var active_policy := ""
var payout_plan := []
var progression_ids := []
var sequential_growth := false
var natural_seed := false
var formal_catalog := false
var block_rules := ""

func setup_mission(id: String, _profile: String) -> RefCounted:
	var m := Model.new()
	live_model = null
	var level: Dictionary = candidates[id].duplicate(true)
	var after := id.trim_prefix("G").to_int() - 1
	if sequential_growth:
		growth_receipt = Ledger.apply(m, growth_id, payout_plan, after, [], progression_ids)
	else:
		for previous in m.campaign.ids().slice(0, after):
			m.state.profile.cleared.append(previous)
			m.unlock_clear(previous)
		growth_receipt = Profiles.install(m, growth_id, after, [], prior_by_id[id])
	if formal_catalog:
		if not m.campaign.entries.has(id):
			return null
		var resolved: Dictionary = m.campaign.level(id)
		# The formal index supplies chapter captions and theme overrides.
		# Runtime rules, waves and map geometry must match the reviewed file.
		for key in ["unlock_after", "chapter", "chapter_name", "map"]:
			level[key] = resolved.get(key)
		if resolved != level:
			return null
	else:
		if not m.campaign.entries.has(id):
			# Isolated candidate entry. The production catalog is left untouched.
			m.campaign.sample_entries[id] = {}
			m.campaign.install(m)
		m.trial_level = id
		m.campaign.cached_levels[id] = level
	if natural_seed:
		m.state.mission_counter = after
	m.trial_block_rules = block_rules
	if not m.start_mission(false, id):
		return null
	if not formal_catalog:
		m.state.battle.growth_preview = true
	live_model = m
	return m

func opening_for(m: RefCounted, id: String, profile: String, _geometry: bool) -> Dictionary:
	var battle: Dictionary = m.state.battle
	var level: Dictionary = m.level()
	var schedules := []
	for wave in battle.balance_level.waves:
		var lineup := {}
		for spawn in wave.spawns:
			var enemy: Dictionary = m.definition(spawn.enemy, false)
			var key := "%s:%s:%s" % [spawn.enemy, spawn.get("elite", false), spawn.get("boss", "")]
			if not lineup.has(key):
				var factor: float = spawn.get("resolved_factor", battle.hp_multiplier * (1.6 if spawn.get("elite", false) else 1.0))
				var hp: int = battle.mechanics.boss.hp if spawn.get("boss", false) else ceili(enemy.hp * factor)
				lineup[key] = {"enemy": spawn.enemy, "total": 0, "hp": hp, "base_speed": enemy.speed,
					"physical_resist": enemy.get("physical_resist_pct", 0) + spawn.get("throw_armor", 0), "arcane_resist": enemy.get("arcane_resist_pct", 0),
					"boss": spawn.get("boss", ""), "elite": spawn.get("elite", false)}
			lineup[key].total += 1
		schedules.append({"spawns": wave.spawns.size(), "composition": lineup.values(), "last_tick": wave.spawns[-1].at_tick})
	return {"level": id, "profile": profile, "runtime_initial_food": battle.food,
		"base_initial_food": level.initial_food, "team_cap": battle.team_cap, "goal": level.goal,
		"lanes": battle.route.paths.size(), "first_wave": m.wave_queue(), "recruits": battle.campaign_recruits,
		"rules": level.get("mechanics", {}).get("rules", []), "terrain": level.enabled_terrain,
		"assist_used": battle.assist_used, "tree": battle.tree.duplicate(), "wave_schedules": schedules,
		"crop_plots": plots_of(m), "content_revision": level.content_revision,
		"mission_counter": m.state.mission_counter, "seed": battle.seed}

func policy_roster(m: RefCounted, id: String, policy: String) -> Array:
	if policy == "frontline":
		return ["bigmouth", "bigmouth", "healer", "fog"].filter(m.can_recruit)
	if policy == "mixed_healing":
		return ["bigmouth", "healer", "mushroom", "bigmouth", "healer", "longneck"].filter(m.can_recruit)
	if policy == "mixed_ranged":
		return ["longneck", "mushroom", "claude", "fog", "deepseek", "bigmouth"].filter(m.can_recruit)
	if not policy.begins_with("mixed"):
		return ["mushroom" if policy.begins_with("mushroom") else "longneck"].filter(m.can_recruit)
	var stage_data: Dictionary = m.level()
	var roster := ["bigmouth", "mushroom", "fog", "longneck", "healer", "deepseek", "claude", "bell"]
	if active_policy == "mixed_rebalance":
		roster = ["bigmouth", "longneck", "mushroom", "healer", "deepseek", "claude", "fog", "longneck"]
	elif stage_data.goal == "dual":
		roster = ["mushroom", "longneck", "fog", "bigmouth", "deepseek", "mushroom", "healer", "claude"]
	elif stage_data.goal == "escort" and active_policy == "mixed_escort":
		roster = ["bigmouth", "mushroom", "longneck", "fog", "bigmouth", "healer", "deepseek"]
	elif active_policy == "mixed_boss":
		roster = ["bigmouth", "longneck", "deepseek", "healer", "fog", "claude", "longneck", "mushroom"]
	elif stage_data.get("mechanics", {}).has("boss"):
		roster = ["bigmouth", "deepseek", "mushroom", "longneck", "healer", "fog", "claude"]
	elif id == "G001":
		roster = ["bigmouth", "bigmouth", "healer"]
	return roster.filter(m.can_recruit)

func farm_phase(m: RefCounted, policy: String, history: Array, sow: bool) -> void:
	var battle: Dictionary = m.state.battle
	if policy == "mixed_low" and battle.wave > 0 and battle.wave % 3 == 1 and battle.goal.kind != "harvest":
		return
	var single_crop: String = {"mixed_leafy": "leafy", "mixed_daikon": "daikon", "mixed_edamame": "edamame"}.get(policy, "")
	if battle.goal.kind != "harvest" and (not single_crop.is_empty() or policy == "mixed_emergency"):
		super.farm_phase(m, policy, history, false)
		if not sow:
			return
		var remaining: int = m.level().waves.size() - battle.wave - 1
		for plot in range(battle.plots.size()):
			if battle.plots[plot] >= 0:
				continue
			var crop := single_crop
			if policy == "mixed_emergency":
				crop = "leafy" if battle.wave == 0 or battle.food < 4 or remaining == 1 else "daikon" if plot < 2 else "edamame"
			if m.battle_crop_open(crop) and m.crop(crop).main_waves <= remaining:
				var before: int = battle.food
				m.farm(plot, false, crop)
				if battle.plots[plot] >= 0:
					log_action(battle, history, "plant", {"plot": plot, "crop": crop}, before)
		return
	super.farm_phase(m, policy, history, sow)

func road_samples(m: RefCounted) -> Array:
	# Placement uses geography, legal units and the current visible objective.
	var samples := []
	var battle: Dictionary = m.state.battle
	var escort: Dictionary = battle.get("mechanics", {}).get("escort", {})
	var boss_lane: int = Objectives.boss_appearance(m.level()).get("lane", -1) if active_policy == "mixed_boss" else -1
	var lane_pressure := []
	if active_policy == "mixed_rebalance":
		lane_pressure.resize(battle.route.paths.size())
		lane_pressure.fill(0.0)
		for spawn in m.wave_queue():
			lane_pressure[spawn.lane] += 1.8 if spawn.enemy in ["shell_slime", "shell_thrower", "brass_beetle"] else 1.0
	for lane in range(m.map_data().paths.size()):
		var length: float = m.path_length(lane)
		var points := []
		for distance in range(0, int(length), 24):
			var weight := 0.7 + float(distance) / length
			if lane == boss_lane:
				weight *= 1.8
			if not lane_pressure.is_empty():
				weight *= .75 + .14 * lane_pressure[lane]
			if active_policy == "mixed_escort" and lane == escort.get("lane", -1):
				var first_station: float = escort.stops[battle.wave].progress
				var start: float = 0.0 if battle.wave == 0 else escort.stops[battle.wave - 1].progress
				var progress := float(distance) / length
				if progress >= start - 0.08 and progress <= first_station + 0.13:
					weight *= 4.0
			points.append({"position": m.enemy_position({"lane": lane, "distance": distance}),
				"weight": weight})
		samples.append(points)
	return samples

func setup_guards(m: RefCounted, roster: Array, policy: String, history: Array, support: bool) -> void:
	super.setup_guards(m, roster, policy, history, support)
	var battle: Dictionary = m.state.battle
	if policy != "mixed_rebalance" or battle.wave == 0:
		return
	var roads := road_samples(m)
	var best_gain := 0.0
	var target := -1
	var source: Dictionary = {}
	for guard in battle.guardians:
		if guard.hp <= 0 or not guard.actor in ["longneck", "mushroom", "deepseek", "claude"]:
			continue
		var current: Vector2 = m.pad_position(guard.pad)
		var radius: float = m.guardian_stats(guard).radius
		for candidate in coverage_scores(m, guard.actor, roads):
			var destination: Vector2 = m.pad_position(candidate.pad)
			var gain := 0.0
			for lane in roads:
				for point in lane:
					var new_reach := int(destination.distance_to(point.position) <= radius)
					var old_reach := int(current.distance_to(point.position) <= radius)
					gain += (new_reach - old_reach) * float(point.weight)
			if gain > best_gain + .1:
				best_gain = gain
				target = candidate.pad
				source = guard
	if best_gain >= 3.0:
		var old_pad: int = source.pad
		var before: int = battle.food
		if m.swap_guardian(source.id, target):
			log_action(battle, history, "move", {"id": source.id, "from": old_pad, "to": target}, before)

func cast_if_useful(m: RefCounted, history: Array) -> void:
	if active_policy == "mixed_low" and (m.state.battle.wave % 2 == 0 or m.state.battle.tick % 60 != 0):
		return
	if active_policy != "mixed_boss":
		super.cast_if_useful(m, history)
		return
	var battle: Dictionary = m.state.battle
	if battle.tick % 12 != 0:
		return
	var boss := Objectives.lived_boss(battle)
	if boss.is_empty():
		return
	var before: int = battle.food
	for guard in battle.guardians:
		if guard.id == boss.target and guard.hp <= m.stats(guard.actor).hp * .4:
			if m.use_tool("radish_aid", Vector2.ZERO, guard.id):
				log_action(battle, history, "tool", {"tool": "radish_aid", "target": guard.id}, before)
				return
	if boss.target >= 0 and battle.focus_until <= battle.tick and m.use_tool("whistle_focus", Vector2.ZERO, boss.id):
		log_action(battle, history, "tool", {"tool": "whistle_focus", "target": boss.id, "enemy": boss.actor}, before)

func support_phase(m: RefCounted, ledger: Array, facility: bool) -> void:
	var battle: Dictionary = m.state.battle
	var before: int = battle.food
	if battle.goal.kind == "dual":
		var basket := 0 if battle.goal.hp[0] <= battle.goal.hp[1] else 1
		if battle.goal.hp[basket] <= 4 and m.repair(basket):
			log_action(battle, ledger, "repair", {"basket": basket}, before)
	elif battle.hp <= 7 and m.repair():
		log_action(battle, ledger, "repair", {}, before)
	if facility and battle.wave == 2 and battle.food >= 5:
		var lane: int = battle.get("mechanics", {}).get("escort", {}).get("lane", 0)
		before = battle.food
		if m.equip_facility(lane, "root_trap"):
			log_action(battle, ledger, "facility", {"lane": lane, "facility": "root_trap"}, before)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 5 or not "--test-user" in args:
		quit(2)
		return
	args.remove_at(args.find("--test-user"))
	if args.size() < 5:
		quit(2)
		return
	stage = "S7-3 representatives"
	candidate_dir = args[1]
	var manifest: Dictionary = Model.Campaign.read_json(candidate_dir.path_join("manifest.json"))
	if not manifest.get("levels") is Array:
		printerr("Candidate manifest is missing or invalid: ", candidate_dir)
		quit(2)
		return
	sequential_growth = "--sequential-growth" in args
	natural_seed = "--natural-seed" in args
	formal_catalog = "--formal-catalog" in args
	block_rules = "S7-3B" if "--multi-block" in args else ""
	var stop_at_win := "--first-win" in args
	payout_plan = manifest.get("progression_payouts", [])
	var paths := {}
	for entry in manifest.levels:
		progression_ids.append(entry.id)
		prior_by_id[entry.id] = entry.candidate_prior_income_after_g100
		paths[entry.id] = entry.get("path", entry.id.to_lower() + ".json")
	for id in args[2].split(",", false):
		var path := candidate_dir.path_join(paths[id])
		var level: Dictionary = Model.Campaign.read_json(path)
		var validation := Model.Campaign.validate(level)
		check(validation.is_empty(), id + " validates: " + validation)
		if not validation.is_empty():
			continue
		candidates[id] = level
		for profile in args[3].split(",", false):
			growth_id = profile
			for policy in args[4].split(",", false):
				var selected := "mixed_lanes" if policy == "mixed" and level.goal == "dual" else policy
				if policy == "mixed_story":
					if level.get("mechanics", {}).has("escort"):
						selected = "mixed_escort"
					elif level.goal == "dual":
						selected = "mixed_lanes"
					elif level.get("mechanics", {}).get("boss", {}).get("id") == "frost_ram":
						selected = "mixed_boss"
					else:
						selected = "mixed"
				active_policy = selected
				var row := simulate_policy(id, selected)
				row.profile = profile
				row.requested_policy = policy
				row.formal_catalog = formal_catalog
				row.growth = growth_receipt.duplicate(true)
				row.sha256 = FileAccess.get_sha256(path)
				if live_model != null:
					var battle: Dictionary = live_model.state.battle
					row.kills = battle.kills
					row.block_rules = live_model.Balance.block_rules_revision(live_model)
					row.goal = battle.goal.duplicate(true)
					row.defeat_quote = live_model.defeat_quote(battle) if battle.phase == "defeat" else 0
				traces.append(row)
				write_evidence(args[0], false)
				if stop_at_win and row.outcome == "victory":
					break
	write_evidence(args[0], true)
	quit(0 if failures.is_empty() else 1)
