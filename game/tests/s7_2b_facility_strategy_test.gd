extends "res://tests/s7_2_strategy_test.gd"

class FacilityTrialModel extends "res://scripts/garden_guard/model.gd":
	var legacy_facilities := false

	func persistent_facilities() -> bool:
		return not legacy_facilities and super.persistent_facilities()

var treatment := "guards_only"

func setup_mission(id: String, _profile: String) -> RefCounted:
	var model := FacilityTrialModel.new()
	model.legacy_facilities = treatment == "legacy_pod"
	if not model.start_campaign_preview(id, false, false, "C"):
		return null
	model.allow_campaign_defeat_rewards = false
	return model

func policy_roster(m: RefCounted, _id: String, _policy: String) -> Array:
	return ["bigmouth", "mushroom", "deepseek", "longneck", "fog", "healer", "bell", "mushroom"].filter(
		func(actor): return m.can_recruit(actor))

func setup_guards(m: RefCounted, roster: Array, policy: String, history: Array, skills: bool) -> void:
	var b: Dictionary = m.state.battle
	if treatment == "facility_first" and b.wave == 0:
		for slot in range(b.route.paths.size()):
			if b.food >= 5:
				purchase(m, history, slot, "pod_trap" if slot % 2 == 0 else "root_trap")
	if treatment in ["pod", "legacy_pod"] and b.wave == 0:
		purchase(m, history, 0, "pod_trap")
	super.setup_guards(m, roster, policy, history, skills)

func purchase(m: RefCounted, history: Array, slot: int, id: String) -> void:
	var b: Dictionary = m.state.battle
	var before: int = b.food
	if m.equip_facility(slot, id):
		log_action(b, history, "facility", {"lane": slot, "facility": id}, before)

func support_phase(m: RefCounted, history: Array, _facility: bool) -> void:
	super.support_phase(m, history, false)
	var b: Dictionary = m.state.battle
	if treatment == "mixed" and b.wave == 1:
		purchase(m, history, 0, "root_trap")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	stage = "S7-2B"
	var ids := ["G067", "G099", "S7M06"]
	for arg in args:
		if arg.begins_with("--ids="):
			ids = Array(arg.trim_prefix("--ids=").split(",", false))
	for id in ids:
		for condition in ["guards_only", "legacy_pod", "pod", "facility_first", "mixed"]:
			treatment = condition
			var row := simulate_policy(id, "mixed" if condition == "mixed" else "mixed_no_skill")
			row.treatment = condition
			row.profile = "C"
			traces.append(row)
			write_evidence(args[0], false)
	write_evidence(args[0], true)
	quit(0 if failures.is_empty() else 1)
