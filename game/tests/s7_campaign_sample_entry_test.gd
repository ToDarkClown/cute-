extends SceneTree

const AppScene := preload("res://scenes/garden_guard/app.tscn")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args or not "--preview" in args:
		quit(2)
		return
	var level_id := "G1008"
	for arg in args:
		if arg.begins_with("--campaign-level=") or arg.begins_with("--campaign-sample="):
			level_id = arg.get_slice("=", 1).to_upper()
	var app := AppScene.instantiate()
	root.add_child(app)
	await process_frame
	if "--normal-entry" in args:
		verify_normal_entry(app, args[0])
		app.queue_free()
		await process_frame
		return
	var failures: Array[String] = []
	var model: RefCounted = app.model
	var battle: Dictionary = model.state.battle
	var level: Dictionary = model.campaign.shipped_level(level_id)
	var is_sample: bool = level.has("sample_after")
	if battle.get("level") != level_id or not app.preview:
		failures.append("preview argument reaches production app")
	if is_sample != model.campaign.sample_entries.has(level_id) or is_sample == model.campaign.ids().has(level_id):
		failures.append("preview preserves formal and sample catalog separation")
	if battle.campaign_snapshot.level != level or model.wave_queue() != level.waves[0].spawns:
		failures.append("preview uses the shipped level and authored queue")
	var cleared: Array = model.state.profile.cleared.filter(func(id): return model.campaign.entries.has(id))
	var expected_clears: Array = model.campaign.ids().slice(0, level.sample_after) if is_sample else model.campaign.predecessors(level_id)
	if cleared != expected_clears:
		failures.append("preview applies normal campaign progression")
	var roster: Array = model.campaign.progression.initial.duplicate()
	for actor in model.campaign.progression.recruit_after:
		if "--campaign-recruits=all" in args or model.campaign.progression.recruit_after[actor] in expected_clears:
			roster.append(actor)
	if battle.campaign_recruits != roster:
		failures.append("preview applies requested recruit permissions")
	if roster.any(func(actor): return not model.placement_error(actor, 0).is_empty() and battle.food >= model.stats(actor).cost):
		failures.append("preview roster can be deployed through the actual placement gate")
	var tree: Array = model.Progress.NODES.keys() if "--campaign-talents=full" in args else []
	if battle.tree != tree:
		failures.append("preview applies requested talent tree")
	if battle.food != level.initial_food + model.starting_food_bonus(tree) or battle.assist_used or model.state.profile.supply != 0:
		failures.append("preview adds no test food or outside supplies")
	app.flush_save()
	if FileAccess.file_exists(app.store.folder.path_join("save.json")):
		failures.append("preview leaves the isolated profile unwritten")
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions":9, "failures":failures, "level":battle.get("level", ""),
		"start_food":battle.food, "recruits":battle.campaign_recruits, "talent_count":battle.tree.size(),
		"campaign_rules":level.get("campaign_rules", 1), "stat_revision":battle.balance_snapshot.get("stat_revision", "")}))
	output.close()
	app.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)

func verify_normal_entry(app: Node, report: String) -> void:
	var model: RefCounted = app.model
	var entry: Dictionary = model.campaign.entries.G099
	var current := entry.duplicate(true)
	var rows := []
	var failures: Array[String] = []
	for older in [true, false]:
		entry.assign(current)
		if older:
			entry.merge(current.history.back(), true)
		model.campaign.shipped.erase("G099")
		model.start_campaign_preview("G098")
		model.state.profile.cleared.append("G098")
		model.unlock_clear("G098")
		app.mission_prompt("G099")
		var battle: Dictionary = model.state.battle
		if battle.get("level") != "G099" or battle.get("phase") != "prep":
			failures.append("G099 did not open through the standard campaign prompt")
			continue
		var food: int = battle.food
		var cost: int = model.stats("longneck").cost
		var harvested: int = model.plot_harvest_food(0)
		for pad in range(battle.route.pads.size()):
			if not model.place("longneck", pad):
				break
		var deployed: int = battle.guardians.size()
		if [food, cost, deployed, battle.food] != ([36, 4, 9, 0] if older else [11, 5, 2, 1]):
			failures.append("actual G099 opening does not match the published ledger")
		rows.append({"previous_catalog":older, "food":food, "unit_cost":cost, "deployed":deployed,
			"food_left":battle.food, "ripe_daikon":harvested})
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"complete":true, "assertions":4, "failures":failures, "app_entry":rows}))
	output.close()
	quit(0 if failures.is_empty() else 1)
