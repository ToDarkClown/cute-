extends "res://tests/s7_2_strategy_test.gd"
## Counterfactual base damage and eight-guard strategy comparisons.

const GrowthProfiles := preload("res://scripts/garden_guard/s7_growth_profiles.gd")
const BASE_DAMAGE := {"A": 10, "B": 9, "C": 8}

class TrialModel extends "res://scripts/garden_guard/model.gd":
	var mushroom_damage := 10

	func definition(actor: String, guardian: bool = true) -> Dictionary:
		var spec := super.definition(actor, guardian)
		if guardian and actor == "mushroom" and is_balance_v2():
			spec = spec.duplicate()
			spec.damage = mushroom_damage
		return spec

var damage_case := "A"
var trial_model: TrialModel
var growth_data: Dictionary
var fixtures: Array = []

func setup_mission(id: String, _profile: String) -> RefCounted:
	var m := TrialModel.new()
	m.mushroom_damage = BASE_DAMAGE[damage_case]
	var horizon := 0
	if id in m.campaign.s7_2_sample_ids():
		m.campaign.enable_samples()
		m.campaign.install(m)
		horizon = m.campaign.level(id).sample_after
		profile_at(m, horizon)
	else:
		profile_for(m, id)
	m.allow_campaign_defeat_rewards = false
	growth_data = GrowthProfiles.install(m, growth_id, horizon)
	if not m.start_mission(false, id):
		return null
	# Counterfactuals change damage only, across the same historical economy.
	m.state.battle.erase("tactics_revision")
	trial_model = m
	return m

func policy_roster(m: RefCounted, id: String, policy: String) -> Array:
	if policy.begins_with("stack_"):
		return [policy.trim_prefix("stack_").trim_suffix("_focused")].filter(func(actor): return m.can_recruit(actor))
	if policy == "mixed_stack_mushroom":
		return ["mushroom"].filter(func(actor): return m.can_recruit(actor))
	var roster: Array = ROSTERS.get(id, GENERAL_ROSTER).duplicate()
	if policy.begins_with("mixed_main_"):
		var actor := policy.trim_prefix("mixed_main_")
		var blocker := "healer" if actor == "bigmouth" else "bigmouth"
		roster = [blocker, actor, actor, "deepseek", "healer", actor, "longneck", actor]
	return roster.filter(func(actor): return m.can_recruit(actor))

func setup_guards(m: RefCounted, roster: Array, policy: String, history: Array, support: bool) -> void:
	var placement := "mixed_lanes" if policy.ends_with("_focused") or policy == "mixed_stack_mushroom" else policy
	super.setup_guards(m, roster, placement, history, support)

func farm_phase(m: RefCounted, policy: String, history: Array, sow: bool) -> void:
	var rotation := "mixed_rotation" if policy.ends_with("_focused") or policy == "mixed_stack_mushroom" else policy
	super.farm_phase(m, rotation, history, sow)

func support_phase(m: RefCounted, history: Array, _facility: bool) -> void:
	# Control facility contribution across damage and roster comparisons.
	super.support_phase(m, history, false)

func summary(id: String, growth: String, policy: String, variant: String) -> Dictionary:
	trial_model = null
	growth_id = growth
	damage_case = variant
	var trace := simulate_policy(id, policy)
	trace.profile = growth
	trace.damage_case = variant
	if trial_model == null:
		return trace
	var b: Dictionary = trial_model.state.battle
	trace.seed = b.seed
	trace.goal = b.goal.duplicate(true)
	trace.growth = growth_data.ranks
	trace.growth_wallet_spent = growth_data.spent
	trace.unit_totals = {}
	var metrics: Dictionary = trace.get("guard_contribution", {})
	for action in trace.get("actions", []):
		if action.action != "place":
			continue
		var actor: String = action.detail.actor
		var unit_id: int = action.detail.id
		var row: Dictionary = trace.unit_totals.get_or_add(actor, {"food": 0, "placed": 0})
		row.food -= action.food
		row.placed += 1
		for key in metrics.get(unit_id, {}):
			if key != "actor":
				row[key] = row.get(key, 0) + metrics[unit_id][key]
	for row in trace.unit_totals.values():
		row.effective_damage_per_food = float(row.get("damage", 0)) / maxi(1, row.food)
		if row.has("mushroom_attacks"):
			row.secondaries_per_attack = float(row.get("splash_targets", 0)) / row.mushroom_attacks
		row.hp_damage_taken_per_food = float(row.get("hp_damage_taken", 0)) / maxi(1, row.food)
	var spec := trial_model.definition("mushroom")
	var final: Dictionary = trial_model.stats("mushroom")
	var resistances := {}
	for wave in trial_model.level().waves:
		for spawn in wave.get("spawns", []):
			var enemy: String = spawn.enemy
			if resistances.has(enemy):
				continue
			var resistance: int = trial_model.definition(enemy, false).get("physical_resist_pct", 0)
			resistances[enemy] = {"physical_resist_pct": resistance,
				"primary": trial_model.Balance.damage(spec.damage, resistance),
				"secondary": trial_model.Balance.damage(roundi(spec.damage * 0.7), resistance)}
	trace.mushroom = {"base_damage": spec.damage, "base_secondary_damage": roundi(spec.damage * 0.7),
		"base_cost": spec.cost, "base_range": spec.radius, "base_interval_ticks": spec.interval_ticks,
		"base_max_targets": spec.max_targets, "splash_radius": spec.splash_radius,
		"final_damage": final.damage, "final_max_targets": final.max_targets,
		"form": b.form, "enemy_base_damage": resistances}
	trace.final_upgrade_ids = b.upgrades
	trace.boss_config = b.get("mechanics", {}).get("boss", {})
	trace.erase("actions")
	trace.erase("report")
	trace.erase("guard_contribution")
	for row in trace.get("waves", []):
		for key in ["guards_start", "guards_end", "plots_open", "plots_start", "plots_end", "leak_events"]:
			row.erase(key)
	return trace

func production_splash(rank: int) -> void:
	var model := Model.new()
	profile_for(model, "G100")
	model.preview_growth_after = 250
	model.add_coins(150000)
	var wallet: int = model.state.profile.coins
	for tier in range(1, rank + 1):
		check(model.buy_growth("spec_mushroom", tier), "production specialization purchases tier %d" % tier)
	check(model.start_mission(false, "G100"), "production guard trial starts")
	var battle: Dictionary = model.state.battle
	var stats: Dictionary = model.stats("mushroom")
	check(stats.damage == 8 and stats.cost == 5 and stats.radius == 208 and stats.interval_ticks == 40
		and stats.max_targets == 4 and stats.splash_radius == 84, "production revision only changes base damage")
	var distance := 0.0
	var pad := 0
	for index in range(model.map_data().pads.size()):
		for sample in range(0, int(model.path_length(0)), 24):
			if model.pad_position(index).distance_to(model.enemy_position({"lane": 0,"distance": sample})) < 100:
				pad = index
				distance = sample
				break
		if distance > 0:
			break
	check(model.place("mushroom", pad) and model.start_wave(), "production guard placed and wave starts")
	for i in range(5):
		model.combat.spawn({"enemy": "slime", "lane": 0})
		battle.enemies[-1].distance = distance
	var attacks: Array = []
	model.combat.guardians(attacks, [])
	var actual := []
	for attack in attacks:
		actual.append(model.combat.apply_attack(attack, {}))
	check(actual == [8, 6 + rank, 6 + rank, 6 + rank], "tier %d affects three real splash hits" % rank)
	fixtures.append({"level": "G100", "specialization": rank, "wallet_spent": wallet - model.state.profile.coins,
		"actual_damage": actual, "primary_and_secondary_targets": attacks.size(), "base_stats": stats})

func production_legacy_save() -> void:
	var model := Model.new()
	profile_for(model, "G100")
	check(model.start_mission(false, "G100"), "production start for unversioned save fixture")
	check(model.stats("mushroom").damage == 8, "versioned battle starts at 8")
	model.state.battle.erase("tactics_revision")
	var store := Store.new()
	store.folder = "user://s7_2b_guard_legacy"
	check(store.save(model.state), "unversioned stat snapshot saves: " + store.error)
	var disk: Variant = store.load_state()
	check(disk is Dictionary, "unversioned stat snapshot loads: " + store.error)
	if disk is Dictionary:
		model.state = disk
		check(model.stats("mushroom").damage == 10, "unversioned stat snapshot retains 10 base")
		check(model.start_mission(false, "G100", "", false, true) and model.stats("mushroom").damage == 10,
			"legacy retry retains 10 base")

func write_evidence(path: String, complete: bool) -> void:
	var report := FileAccess.open(path, FileAccess.WRITE)
	if report != null:
		report.store_string(JSON.stringify({"stage": stage, "complete": complete, "assertions": assertions,
			"failures": failures, "fixtures": fixtures, "traces": traces}, "\t"))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	stage = "S7-2B guards"
	for arg in args:
		if arg == "--production":
			for rank in range(4):
				production_splash(rank)
			production_legacy_save()
			continue
		if not arg.begins_with("--case="):
			continue
		var fields := arg.trim_prefix("--case=").split(":")
		if fields.size() != 4:
			check(false, "expected --case=id,id:profile,profile:policy,policy:A,B,C")
			continue
		var policies := Array(fields[2].split(",", false))
		for prefix in ["stack_all", "mixed_main_all"]:
			if prefix in policies:
				policies.erase(prefix)
				for actor in ACTORS:
					policies.append(prefix.trim_suffix("all") + actor)
		for id in fields[0].split(",", false):
			for growth in fields[1].split(",", false):
				for policy in policies:
					for variant in fields[3].split(",", false):
						if not BASE_DAMAGE.has(variant) or not GrowthProfiles.PROFILES.has(growth):
							check(false, "unknown damage/growth variant")
							continue
						var trace := summary(id, growth, policy, variant)
						traces.append(trace)
						print(id, "/", growth, "/", policy, "/", variant, " -> ", trace.outcome, " hp ", trace.get("hp"))
						write_evidence(args[0], false)
	check(not traces.is_empty() or not fixtures.is_empty(), "at least one guard comparison was requested")
	write_evidence(args[0], true)
	quit(0 if failures.is_empty() else 1)
