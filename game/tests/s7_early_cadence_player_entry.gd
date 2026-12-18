extends "res://tests/s7_campaign_player_flow_test.gd"
## Normal AppScene and campaign picker action, with only prior clears seeded.
## Not a rendered/desktop input or subjective difficulty test.

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args or DisplayServer.get_name() != "headless" or "--preview" in args:
		quit(2)
		return
	await start_app()
	var m = app.model
	for previous in m.campaign.ids().slice(0, 14):
		if previous not in m.state.profile.cleared:
			m.state.profile.cleared.append(previous)
			m.unlock_clear(previous)
	var samples := []
	for id in ["G005", "G010", "G015"]:
		app.mission_prompt(id)
		# Same confirmations a player sees when leaving an underway defense or viewing the order.
		for action_name in ["S72BeginDeployment", "RestartConfirm"]:
			var action: Button = app.modal.find_child(action_name, true, false)
			if action != null and action.is_visible_in_tree():
				action.pressed.emit()
		var b: Dictionary = m.state.battle
		check(b.level == id and b.phase == "prep", id + " opened from normal campaign screen")
		if b.level != id:
			break
		var live_level: Dictionary = m.level()
		var reference: Dictionary = m.campaign.base_level(id, int(live_level.content_revision) - 1)
		check(not reference.is_empty() and reference.waves != live_level.waves, id + " previous version still resolvable")
		check(m.wave_queue() == live_level.waves[0].spawns, id + " first wave matches authored queue")
		check(b.campaign_snapshot.level.waves[-1] == live_level.waves[-1], id + " final wave is frozen on the campaign snapshot")
		check(app.main_view.select_recruit("bigmouth"), id + " chose available guard")
		app.main_view.drop_actor("bigmouth",0)
		app.main_view.start.pressed.emit()
		for step in 16:
			if b.phase != "battle" or not app.combat_step():
				break
		check(b.phase == "battle" and b.spawn_cursor > 0, id + " deployment and beginning of live combat")
		samples.append({"id":id,"content_revision":live_level.content_revision,"goal":b.goal.kind,"first_spawns":b.spawn_cursor,"last_tick":live_level.waves[-1].spawns[-1].at_tick})
		app.paused = true
	await close_app()
	var out := FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"samples":samples},"\t"))
	out.close()
	quit(0 if failures.is_empty() else 1)
