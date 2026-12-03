extends "res://tests/s5_campaign_test.gd"
## Collects shipped level definitions and the opening ledger from normal missions.

const ACTORS := ["bigmouth", "healer", "fog", "mushroom", "longneck", "bell", "deepseek", "claude"]

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	var m := Model.new()
	if "--previous-catalog" in args:
		for entry in m.campaign.entries.values():
			var history: Array = entry.get("history", [])
			if entry.path.begins_with("res://data/campaign_s7/s7_1b/") and not history.is_empty():
				entry.merge(history.back(), true)
		m.campaign.sample_revisions.clear()
	var rows := []
	var levels := {}
	var ids: Array = m.campaign.ids()
	m.campaign.enable_samples()
	m.campaign.install(m)
	for id in ids + m.campaign.sample_ids():
		m.state = m.fresh()
		var entry: Dictionary = m.campaign.entries.get(id, m.campaign.sample_entries.get(id, {}))
		var raw: Dictionary = m.Campaign.read_json(entry.path)
		if id in ids:
			profile_for(m, id)
			check(m.start_mission(false, id), id + " opens through start_mission")
		else:
			check(m.start_campaign_sample(id), id + " opens through start_campaign_sample")
		var level: Dictionary = m.level()
		var b: Dictionary = m.state.battle
		var prices := {}
		for actor in ACTORS:
			prices[actor] = m.stats(actor).cost
		var ripe := []
		for slot in range(b.plots.size()):
			if m.mature(slot):
				ripe.append({"plot": slot, "crop": b.plot_crops[slot], "food": m.plot_harvest_food(slot)})
		var raw_base: Dictionary = m.campaign.base_level(id)
		rows.append({"id":id, "source":entry.path, "raw_initial_food":raw.initial_food,
			"initial_food":b.food, "team_cap":m.team_cap(), "raw_team_cap":raw.team_cap,
			"campaign_rules":level.get("campaign_rules", 1), "content_revision":level.get("content_revision", 1),
			"balance_revision":b.balance_revision, "stat_revision":b.balance_snapshot.get("stat_revision", ""),
			"tuning_revision":level.get("tuning_revision", ""), "goal":level.goal,
			"waves":level.waves.size(), "lanes":b.route.paths.size(), "ripe":ripe, "prices":prices,
			"team_cap_food":raw_base.initial_food - raw.initial_food,
			"wave_tuning_food":level.initial_food - raw_base.initial_food,
			"tree_food":m.starting_food_bonus(b.tree), "external_food":0, "assist_used":b.assist_used,
			"unlocked":b.campaign_recruits})
		levels[id] = level.duplicate(true)
		check(m.Campaign.validate(level).is_empty(), id + " validates")
		check(Store.new().valid(m.state), id + " opening save validates")
		if id == "G099":
			var count := 0
			for slot in range(b.route.pads.size()):
				if m.place("longneck", slot):
					count += 1
			rows.back().opening_longnecks_before_harvest = count
			rows.back().opening_longnecks_food_left = b.food
			rows.back().opening_longneck_positions = b.guardians.map(func(g):return g.pad)
			print(id, " raw=", raw.initial_food, " runtime=", rows.back().initial_food, " cap=", m.team_cap(), " longnecks=", count)
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"complete":true, "assertions":assertions, "failures":failures,
		"openings":rows, "levels":levels}, "\t"))
	output.close()
	quit(0 if failures.is_empty() else 1)
