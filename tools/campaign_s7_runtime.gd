extends SceneTree
## Candidate smoke check through production mission setup. The catalog override lives in memory.
const Model := preload("res://scripts/garden_guard/model.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3 or args[2] != "--test-user":
		quit(2)
		return
	var candidate: Dictionary = Model.Campaign.read_json(args[1])
	var evidence := check_candidate(candidate)
	evidence.sha256 = FileAccess.get_sha256(args[1])
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(evidence, "\t"))
		file.close()
	quit(0 if file != null and evidence.get("ok", false) else 1)

func check_candidate(candidate: Dictionary) -> Dictionary:
	var issue: String = Model.Campaign.validate(candidate)
	if not issue.is_empty():
		return {"error": issue}
	if candidate.get("campaign_rules") != 2:
		return {"error": "候选必须使用固定波次规则"}

	var model := Model.new()
	var gate: Variant = candidate.unlock_after
	if gate != null:
		if not model.campaign.is_campaign(gate):
			return {"error": "前置关卡未登记"}
		for previous_id in model.campaign.predecessors(gate) + [gate]:
			model.state.profile.cleared.append(previous_id)
			model.unlock_clear(previous_id)
	model.campaign.sample_entries[candidate.id] = {}
	model.campaign.cached_levels[candidate.id] = candidate.duplicate(true)
	model.campaign.install(model)
	if not model.start_mission(false, candidate.id):
		return {"error": model.last_error}

	var battle: Dictionary = model.state.battle
	if battle.food != candidate.initial_food or battle.team_cap != candidate.team_cap or battle.map != candidate.map:
		return {"error": "实战初粮、上限或主题与关卡数据不一致"}
	var available: Array = battle.campaign_recruits
	for index in range(candidate.waves.size()):
		battle.wave = index
		var authored_wave: Dictionary = candidate.waves[index]
		if model.wave_queue() != authored_wave.spawns:
			return {"error": "实际出怪与固定候选编队不一致"}
		for counters in authored_wave.get("counter_groups", []):
			if not counters.any(func(actor): return actor in available):
				return {"error": "当前主线进度缺少可招募克制守卫", "wave": index + 1, "counters": counters}
	battle.wave = 0
	return {"ok": true, "id": candidate.id, "lanes": battle.route.paths.size(),
		"waves": candidate.waves.size(), "initial_food": battle.food,
		"team_cap": battle.team_cap, "available_recruits": available}
