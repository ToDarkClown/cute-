extends "res://tests/s7_1b_strategy_test.gd"
## Replays the sample strategies through the same commands used by the battle UI.

const ROSTERS := {
	"S7M01": ["bigmouth", "mushroom", "healer", "fog", "longneck", "mushroom"],
	"S7M02": ["bigmouth", "mushroom", "longneck", "fog", "healer", "bell"],
	"S7M03": ["bigmouth", "mushroom", "deepseek", "fog", "longneck", "healer", "bell", "bigmouth", "longneck"],
	"S7M04": ["mushroom", "bigmouth", "deepseek", "longneck", "healer", "fog", "mushroom"],
	"S7M05": ["bigmouth", "mushroom", "deepseek", "longneck", "healer", "fog", "claude", "mushroom", "longneck"],
	"S7M06": ["bigmouth", "deepseek", "mushroom", "longneck", "fog", "healer", "claude", "mushroom"],
	"S7M07": ["bigmouth", "mushroom", "deepseek", "longneck", "fog", "claude", "healer", "mushroom", "longneck"],
	"S7M08": ["bigmouth", "deepseek", "mushroom", "fog", "healer", "claude", "deepseek", "mushroom", "bigmouth"],
	"S7M09": ["bigmouth", "mushroom", "fog", "bell", "healer", "deepseek", "claude", "mushroom"],
	"S7M10": ["bigmouth", "deepseek", "healer", "claude", "fog", "deepseek", "longneck", "mushroom"],
	"S7M11": ["bigmouth", "healer", "longneck", "mushroom", "fog", "bigmouth", "healer", "claude", "longneck"],
	"S7M12": ["bigmouth", "mushroom", "longneck", "deepseek", "mushroom", "healer", "fog", "claude", "mushroom", "longneck", "deepseek"],
}
var growth_id := "C"
var rules_enabled := true
var live_model: RefCounted
var opening_wallet := 0
var opening_clears: Array

func setup_mission(id: String, _profile: String) -> RefCounted:
	var m := Model.new()
	if not rules_enabled:
		m.campaign.enable_samples()
		var comparison: Dictionary = m.campaign.level(id).duplicate(true)
		comparison.mechanics.rules = []
		m.campaign.cached_levels[id] = comparison
	if not m.start_campaign_preview(id, false, false, growth_id):
		return null
	m.allow_campaign_defeat_rewards = false
	live_model = m
	opening_wallet = m.state.profile.coins
	opening_clears = m.state.profile.cleared.duplicate()
	return m

func policy_roster(m: RefCounted, id: String, policy: String) -> Array:
	if policy.begins_with("mixed"):
		return ROSTERS[id].filter(func(actor): return m.can_recruit(actor))
	return super.policy_roster(m, id, policy)

func road_samples(m: RefCounted) -> Array:
	var roads := super.road_samples(m)
	var b: Dictionary = m.state.battle
	var pressure: Array = m.wave_queue()
	var escort: Dictionary = b.get("mechanics", {}).get("escort", {})
	for lane in range(roads.size()):
		var count := pressure.filter(func(spawn): return spawn.lane == lane).size()
		for index in range(roads[lane].size()):
			var point: Dictionary = roads[lane][index]
			point.weight *= 0.75 + 0.10 * count
			if lane == escort.get("lane", -1):
				var stop: float = escort.stops[b.wave].progress
				var progress: float = index * 24.0 / m.path_length(lane)
				point.weight *= 1.0 + maxf(0.0, 2.0 - 9.0 * absf(progress - stop))
	return roads

func farm_phase(m: RefCounted, policy: String, ledger: Array, sow: bool) -> void:
	var b: Dictionary = m.state.battle
	var orders: Dictionary = b.get("mechanics", {}).get("orders", {})
	if orders.is_empty() or not policy.begins_with("mixed"):
		super.farm_phase(m, "mixed_rotation" if b.level == "S7M01" else policy, ledger, sow)
		return
	for plot in range(b.plots.size()):
		if not m.mature(plot):
			continue
		var crop: String = b.plot_crops[plot]
		var prior: int = b.food
		if b.wave > 0 and m.can_ship_order(plot):
			m.ship_order(plot)
			log_action(b, ledger, "ship_order", {"plot": plot, "crop": crop}, prior)
		else:
			m.farm(plot)
			log_action(b, ledger, "harvest", {"plot": plot, "crop": crop}, prior)
	if not sow:
		return
	for plot in range(b.plots.size()):
		if b.plots[plot] != -1:
			continue
		var crop := "leafy"
		for candidate in ["edamame", "daikon", "leafy"]:
			var planted := 0
			for index in range(b.plots.size()):
				planted += int(b.plots[index] >= 0 and b.plot_crops[index] == candidate)
			if orders.get(candidate, 0) > b.goal.shipped.get(candidate, 0) + planted:
				crop = candidate
				break
		var waves_left: int = m.level().waves.size() - b.wave
		if m.crop(crop).main_waves <= waves_left:
			var prior: int = b.food
			m.farm(plot, false, crop)
			if b.plots[plot] >= 0:
				log_action(b, ledger, "plant", {"plot": plot, "crop": crop}, prior)

func support_phase(m: RefCounted, ledger: Array, facility: bool) -> void:
	var b: Dictionary = m.state.battle
	super.support_phase(m, ledger, false)
	if not facility or b.wave != m.level().waves.size() - 2 or b.food < 4:
		return
	var escort: Dictionary = b.get("mechanics", {}).get("escort", {})
	var counts := []
	var queue: Array = m.wave_queue()
	for lane in range(b.route.paths.size()):
		counts.append(queue.filter(func(spawn): return spawn.lane == lane).size())
	var lane: int = escort.get("lane", counts.find(counts.max()))
	var item := "root_trap" if b.goal.kind in ["dual", "escort"] or b.level == "S7M11" else "pod_trap"
	var prior: int = b.food
	if m.equip_facility(lane, item):
		log_action(b, ledger, "facility", {"lane": lane, "facility": item}, prior)

func trace_sample(id: String, policy: String) -> Dictionary:
	live_model = null
	var row := simulate_policy(id, policy)
	row.profile = growth_id
	if live_model == null:
		return row
	var b: Dictionary = live_model.state.battle
	var profile: Dictionary = live_model.state.profile
	var spent := 0
	for key in profile.growth_ranks:
		for rank in range(1, int(profile.growth_ranks[key]) + 1):
			spent += int(live_model.Growth.level(key, rank).cost)
	row.growth = {"ranks": profile.growth_ranks.duplicate(), "spent": spent, "wallet_at_start": opening_wallet,
		"sample_after": live_model.level().sample_after, "future_income": maxi(0, live_model.level().sample_after - 100) * 3500}
	row.rules = b.mechanics.rules.duplicate()
	row.rules_variant = "configured" if rules_enabled else "rules_disabled_test_control"
	row.goal = b.goal.duplicate(true)
	row.coins_earned = b.get("coins_earned", 0)
	row.kills = b.kills
	row.completed_waves = b.grown_waves.size()
	check(profile.coins == opening_wallet and profile.cleared == opening_clears and not id in profile.cleared,
		id + " sample never pays or clears a formal stage")
	return row

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	stage = "S7-2"
	var ids: Array = ROSTERS.keys()
	var profiles: Array = ["C"]
	var policies: Array = ["mixed"]
	var compare_rules := "--compare-rules" in args
	if compare_rules:
		ids = ["S7M08", "S7M09"]
	for arg in args:
		if arg.begins_with("--ids="):
			ids = Array(arg.trim_prefix("--ids=").split(",", false))
		elif arg.begins_with("--profiles="):
			profiles = Array(arg.trim_prefix("--profiles=").split(",", false))
		elif arg.begins_with("--policies="):
			policies = Array(arg.trim_prefix("--policies=").split(",", false))
	for id in ids:
		for selected_profile in profiles:
			growth_id = selected_profile
			for selected_policy in policies:
				var policy: String = "mixed_lanes" if selected_policy == "mixed" and id in ["S7M06", "S7M07"] else selected_policy
				for enabled in [true, false] if compare_rules else [true]:
					rules_enabled = enabled
					var row := trace_sample(id, policy)
					traces.append(row)
					print(id, "/", growth_id, "/", policy, " -> ", row.outcome, " ", row.get("goal", {}))
					write_evidence(args[0], false)
	write_evidence(args[0], true)
	quit(0 if failures.is_empty() else 1)
