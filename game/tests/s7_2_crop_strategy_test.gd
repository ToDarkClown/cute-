extends "res://tests/s7_1c_strategy_test.gd"
## Controlled crop yields over the production mission, growth, farm and combat APIs.

const CROP_IDS := ["leafy", "daikon", "edamame"]
const YIELDS := {"A": [1, 4, 7], "B": [2, 4, 7], "C": [2, 5, 9]}
const CROP_PLANS := ["leafy", "daikon", "edamame", "staggered", "emergency"]
const DUAL_ROSTERS := {
	"mixed_dual_arcane_no_skill": ["bigmouth", "deepseek", "mushroom", "deepseek", "healer", "fog", "longneck", "claude"],
	"mixed_dual_block_no_skill": ["bigmouth", "mushroom", "bigmouth", "deepseek", "healer", "fog", "claude", "longneck"],
	"mixed_dual_tools": ["bigmouth", "deepseek", "mushroom", "fog", "healer", "deepseek", "longneck", "claude"],
}

class YieldModel extends "res://scripts/garden_guard/model.gd":
	var crop_yields: Dictionary = {}

	func crop(id: String) -> Dictionary:
		var spec := super.crop(id)
		if crop_yields.has(id) and is_s5():
			spec = spec.duplicate()
			spec.main_food = crop_yields[id]
		return spec

var crop_plan := ""
var yield_case := "A"
var loss_wave := 0
var loss_injected := false
var concentrating_lanes := false

func setup_mission(id: String, _profile: String) -> RefCounted:
	var m := YieldModel.new()
	var future_after := 0
	if id in m.campaign.sample_ids() or id in m.campaign.s7_2_sample_ids():
		m.campaign.enable_samples()
		m.campaign.install(m)
		var sample: Dictionary = m.campaign.level(id)
		profile_at(m, sample.get("sample_after", 0))
		if id.begins_with("S7M"):
			future_after = sample.sample_after
	else:
		profile_for(m, id)
	if yield_case != "A":
		for index in range(CROP_IDS.size()):
			m.crop_yields[CROP_IDS[index]] = YIELDS[yield_case][index]
	m.allow_campaign_defeat_rewards = false
	applied = Profiles.install(m, selected_profile, future_after)
	if not m.start_mission(false, id):
		return null
	# Historical S7-2 yield comparison pinned its original battle economy.
	m.state.battle.erase("tactics_revision")
	for index in range(CROP_IDS.size()):
		check(m.crop(CROP_IDS[index]).main_food == YIELDS[yield_case][index], id + " controlled base yield " + CROP_IDS[index])
	last_model = m
	if selected_policy == "mixed_dual_tools":
		if "bean_bomb" in m.state.profile.tools:
			m.equip_tools(["radish_aid", "bean_bomb"])
	return m

func farm_phase(m: RefCounted, policy: String, actions: Array, sow: bool) -> void:
	if crop_plan.is_empty():
		super.farm_phase(m, policy, actions, sow)
		return
	var b: Dictionary = m.state.battle
	for plot in range(b.plots.size()):
		if m.mature(plot):
			var before: int = b.food
			m.farm(plot)
			if b.plots[plot] == -1:
				log_action(b, actions, "harvest", {"plot": plot, "crop": b.plot_crops[plot]}, before)
	if not sow:
		return
	var remaining: int = m.level().waves.size() - b.wave - 1
	for plot in range(b.plots.size()):
		if b.plots[plot] != -1:
			continue
		var choices: Array = [crop_plan]
		if crop_plan == "staggered":
			choices = [CROP_IDS[plot % CROP_IDS.size()], "daikon", "leafy"]
		elif crop_plan == "emergency":
			var last_loss: bool = b.guardians.any(func(guard): return guard.hp <= 0)
			choices = ["leafy", "daikon"] if b.wave == 0 or last_loss else ["edamame", "daikon", "leafy"]
		for seed in choices:
			if not m.battle_crop_open(seed) or m.crop(seed).main_waves > remaining:
				continue
			var before: int = b.food
			m.farm(plot, false, seed)
			if b.plots[plot] >= 0:
				log_action(b, actions, "plant", {"plot": plot, "crop": seed}, before)
				break

func policy_roster(m: RefCounted, id: String, policy: String) -> Array:
	if DUAL_ROSTERS.has(policy):
		return DUAL_ROSTERS[policy].filter(func(actor): return m.can_recruit(actor))
	return super.policy_roster(m, id, policy)

func setup_guards(m: RefCounted, roster: Array, policy: String, actions: Array, support: bool) -> void:
	concentrating_lanes = DUAL_ROSTERS.has(policy)
	if concentrating_lanes:
		var b: Dictionary = m.state.battle
		var basket := 0 if b.goal.hp[0] <= b.goal.hp[1] else 1
		var before: int = b.food
		if b.goal.hp[basket] <= 3 and m.repair(basket):
			log_action(b, actions, "repair", {"basket": basket}, before)
	super.setup_guards(m, roster, policy, actions, support)
	concentrating_lanes = false

func coverage_scores(m: RefCounted, actor: String, roads: Array) -> Array:
	if not concentrating_lanes or actor in ["healer", "bell"]:
		return super.coverage_scores(m, actor, roads)
	var b: Dictionary = m.state.battle
	var waves: Array = m.level().waves
	var danger := []
	var armor := []
	danger.resize(roads.size())
	danger.fill(0.0)
	armor.resize(roads.size())
	armor.fill(0.0)
	for wave in range(b.wave, mini(b.wave + 2, waves.size())):
		for spawn in waves[wave].spawns:
			var enemy: Dictionary = m.definition(spawn.enemy, false)
			var lane: int = spawn.lane
			var demand: float = sqrt(float(enemy.hp)) * (1.0 if wave == b.wave else 0.6)
			danger[lane] += demand
			armor[lane] += demand * float(enemy.get("physical_resist_pct", 0)) * 0.01
	var weighted: Array = roads.duplicate(true)
	for lane in range(roads.size()):
		var factor: float = danger[lane] / maxf(1.0, danger.max())
		factor *= 1.0 + (6 - b.goal.hp[lane % 2]) * 0.25
		if (b.level == "G070" and b.wave < 3 and lane == 1) or (b.level == "G080" and b.wave >= 5 and lane % 2 == 0):
			factor *= 1.65
		if m.stats(actor).damage_type == "arcane":
			factor *= 1.0 + armor[lane] / maxf(1.0, danger[lane])
		for point in weighted[lane]:
			point.weight *= factor
	return super.coverage_scores(m, actor, weighted)

func support_phase(m: RefCounted, actions: Array, facility: bool) -> void:
	if not DUAL_ROSTERS.has(selected_policy):
		super.support_phase(m, actions, facility)
		return
	super.support_phase(m, actions, false)
	var b: Dictionary = m.state.battle
	var lane := 1 if b.level == "G070" else 2
	if selected_policy == "mixed_dual_tools" and b.wave > 0 and (b.wave == 1 or b.wave == m.level().waves.size() - 1):
		var before: int = b.food
		if m.equip_facility(lane, "root_trap"):
			log_action(b, actions, "facility", {"lane": lane, "facility": "root_trap"}, before)

func cast_if_useful(m: RefCounted, actions: Array) -> void:
	var b: Dictionary = m.state.battle
	if not loss_injected and b.wave + 1 == loss_wave and b.tick >= 220:
		for guard in b.guardians:
			if guard.actor == "bigmouth" and guard.hp > 0:
				var attack: Dictionary = m.combat.action(-1, guard.id, 1000, "slime", "enemy")
				var hp: int = guard.hp
				m.combat.apply_attack(attack, {})
				loss_injected = true
				log_action(b, actions, "fixture_front_loss", {"id": guard.id, "actor": guard.actor, "pad": guard.pad, "hp_before": hp, "hp_after": guard.hp}, b.food)
				break
	if selected_policy == "mixed_dual_tools" and b.tick % 12 == 0:
		for enemy in b.enemies:
			var point: Vector2 = m.enemy_position(enemy)
			var targets: Array = m.tool_preview("bean_bomb", point)
			if targets.size() < 3 or m.path_length(enemy.lane) - enemy.distance > 150:
				continue
			var before: int = b.food
			if m.use_tool("bean_bomb", point):
				log_action(b, actions, "tool", {"tool": "bean_bomb", "lane": enemy.lane, "targets": targets.size()}, before)
				return
	super.cast_if_useful(m, actions)

func trial(id: String, variant: String, planting: String, profile: String, policy: String, fixture: int = 0) -> void:
	crop_plan = planting
	yield_case = variant
	loss_wave = fixture
	loss_injected = false
	selected_profile = profile
	selected_policy = policy
	last_model = null
	var trace := simulate_policy(id, policy)
	trace.profile = profile
	trace.growth = applied.duplicate(true)
	trace.crop_case = variant
	trace.crop_plan = planting
	trace.fixture_loss_wave = fixture
	if last_model != null:
		trace.seed = last_model.state.battle.seed
		trace.kills = last_model.state.battle.kills
		trace.has_harvest_boost = "harvest_yield" in last_model.state.battle.tree
		if id.begins_with("S7M"):
			check(last_model.state.profile.coins == applied.remaining, id + " sample has no permanent income")
	if fixture > 0:
		check(loss_injected, id + " front guard loss in wave " + str(fixture))
	traces.append(trace)
	print("S7-2 ", id, " ", variant, " ", planting, " / ", profile, " ", policy, " = ", trace.outcome, " HP ", trace.get("hp"), " baskets ", trace.get("basket_hp"))
	write_evidence(OS.get_cmdline_user_args()[0], false)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	stage = "S7-2 crop and dual-basket comparison"
	for arg in args:
		if not arg.begins_with("--case="):
			continue
		var fields := arg.trim_prefix("--case=").split(":")
		if fields.size() < 2 or not fields[1] in YIELDS:
			check(false, "expected --case=level:yield case[:crop plan[:profile[:policy[:loss wave]]]]")
			continue
		var id: String = fields[0]
		var variant: String = fields[1]
		var planting: String = fields[2] if fields.size() > 2 else "all"
		var profile: String = fields[3] if fields.size() > 3 else "C"
		var policy: String = fields[4] if fields.size() > 4 else "mixed_crops"
		var fixture: int = fields[5].to_int() if fields.size() > 5 else 0
		for plan in CROP_PLANS if planting == "all" else [planting]:
			trial(id, variant, plan, profile, policy, fixture)
	check(not traces.is_empty(), "at least one crop or dual-basket case was requested")
	write_evidence(args[0], true)
	quit(0 if failures.is_empty() else 1)
