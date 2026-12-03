extends "res://tests/s7_1b_strategy_test.gd"

const Profiles := preload("res://scripts/garden_guard/s7_growth_profiles.gd")
const HARD := ["G067", "G070", "G078", "G080", "G081", "G082", "G083", "G085", "G086", "G087", "G088", "G089", "G095", "G098", "G100"]
var selected_profile := "C"
var selected_policy := ""
var applied: Dictionary = {}
var last_model: RefCounted

func setup_mission(id: String, _profile: String) -> RefCounted:
	var m := Model.new()
	if id in m.campaign.sample_ids():
		m.campaign.enable_samples()
		m.campaign.install(m)
		profile_at(m, m.campaign.level(id).get("sample_after", 0))
	else:
		profile_for(m, id)
	m.allow_campaign_defeat_rewards = false
	applied = Profiles.install(m, selected_profile)
	if not m.start_mission(false, id):
		return null
	last_model = m
	return m

func cast_if_useful(m: RefCounted, history: Array) -> void:
	var b: Dictionary = m.state.battle
	if selected_policy == "mixed_recovery" and b.wave == 0 and b.tick == 220:
		for guard in b.guardians:
			if guard.actor == "bigmouth" and guard.hp > 0:
				var attack: Dictionary = m.combat.action(-1, guard.id, 1000, "slime", "enemy")
				m.combat.apply_attack(attack, {})
				log_action(b, history, "fixture_front_loss", {"actor": guard.actor, "hp": guard.hp}, b.food)
				break
	super.cast_if_useful(m, history)

func add_trace(id: String, policy: String, profile: String) -> void:
	if traces.any(func(row): return row.level == id and row.policy == policy and row.profile == profile):
		return
	selected_profile = profile
	selected_policy = policy
	var trace := simulate_policy(id, policy)
	trace.profile = profile
	trace.growth = applied.duplicate(true)
	trace.opening.profile = profile
	var level: Dictionary = last_model.level()
	trace.replay_quote = last_model.Economy.battle_quote(id, false, level.get("economy", {})).replay
	trace.kills = last_model.state.battle.kills
	trace.loss_quote = last_model.defeat_quote(last_model.state.battle) if trace.outcome == "defeat" else 0
	traces.append(trace)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		quit(2)
		return
	stage = "S7-1C"
	for arg in args:
		if arg.begins_with("--resume="):
			var previous: Variant = JSON.parse_string(FileAccess.get_file_as_string(arg.trim_prefix("--resume=")))
			if previous is Dictionary and previous.stage == stage:
				traces.assign(previous.traces)
				assertions = int(previous.assertions)
				failures.assign(previous.failures)
	if "--recovery" in args:
		add_trace("G099", "mixed_recovery", "C")
	elif "--focus" in args:
		add_trace("G099", "longneck", "E")
		write_evidence(args[0], false)
		add_trace("G099", "mixed_recovery", "C")
		write_evidence(args[0], false)
		for id in ["G070", "G080"]:
			add_trace(id, "mixed_no_skill", "C")
			write_evidence(args[0], false)
	elif "--balance" in args:
		add_trace("G099", "mixed_recovery", "C")
		write_evidence(args[0], false)
		for id in ["G050", "G100", "G1003", "G1004"]:
			add_trace(id, "longneck", "E")
			add_trace(id, "mixed_no_skill", "E")
			write_evidence(args[0], false)
	elif "--hard" in args:
		for id in HARD:
			add_trace(id, "mixed_no_skill", "C")
			write_evidence(args[0], false)
	else:
		for profile in Profiles.PROFILES:
			add_trace("G099", "mixed", profile)
			write_evidence(args[0], false)
		for profile in ["A", "C", "D", "E"]:
			add_trace("G099", "mixed_mistake", profile)
			write_evidence(args[0], false)
		for profile in ["A", "C-guard", "E", "G"]:
			add_trace("G099", "longneck", profile)
			write_evidence(args[0], false)
		for id in ["G001", "G009", "G030", "G050", "G075"]:
			add_trace(id, "mixed_no_skill", "C")
	write_evidence(args[0], true)
	quit(0 if failures.is_empty() else 1)
