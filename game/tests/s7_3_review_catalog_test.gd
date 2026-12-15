extends "res://tests/s5_campaign_test.gd"

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 4 or not "--test-user" in args:
		quit(2)
		return
	var folder: String = args[1]
	var manifest: Dictionary = Model.Campaign.read_json(folder.path_join("manifest.json"))
	var start := args[2].to_int()
	var count := args[3].to_int()
	var results := []
	var m := Model.new()
	var stages: Array = ["G001", "G002", "G003", "G004", "G005", "G006", "G007"]
	for gate in m.campaign.progression.recruit_after.values():
		if gate not in stages:
			stages.append(gate)
	stages.sort()
	for entry in manifest.levels.slice(start, start + count):
		var path := folder.path_join(entry.path)
		var level := Model.Campaign.read_json(path)
		var id: String = entry.id
		var issue := Model.Campaign.validate(level)
		var row := {"id": id, "valid": issue.is_empty(), "validation_error": issue,
			"sha256": FileAccess.get_sha256(path), "started": false, "first_spawn": false}
		if row.valid:
			if not m.campaign.entries.has(id):
				m.campaign.sample_entries[id] = {}
				m.campaign.install(m)
			m.campaign.cached_levels[id] = level
			m.trial_level = id
			m.state = m.fresh()
			for stage in stages:
				if stage.trim_prefix("G").to_int() < id.trim_prefix("G").to_int():
					m.state.profile.cleared.append(stage)
					m.unlock_clear(stage)
			row.started = m.start_mission(false, id) and m.place("bigmouth", 0) and m.start_wave()
			if row.started:
				m.tick()
				row.first_spawn = m.state.battle.spawn_cursor > 0 and not m.state.battle.enemies.is_empty()
		check(row.valid, id + " validates " + issue)
		check(row.started, id + " starts through battle API")
		check(row.first_spawn, id + " releases authored first enemies")
		results.append(row)
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "stages": results}, "\t"))
	output.close()
	quit(0 if failures.is_empty() else 1)
