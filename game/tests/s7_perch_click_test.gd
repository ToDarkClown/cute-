extends "res://tests/s7_journey_rotation_test.gd"

func run() -> void:
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(1)
		return
	app = AppScene.instantiate()
	root.add_child(app)
	for i in 600:
		if app.main_view != null and app.main_view.board != null:
			break
		await process_frame
	await frames(3)
	app.close_modal()
	for i in range(1, 26):
		var id := "G%03d" % i
		app.model.state.profile.cleared.append(id)
		app.model.unlock_clear(id)
	for id in ["G001", "G006", "G016", "G021"]:
		ck(app.model.start_mission(false, id), id + " start")
		var v = app.main_view
		v.sync_scene()
		var pilot = v.atmosphere_pilot
		var actors: Array = pilot.butterfly_tracks
		if id == "G006": actors = v.atmosphere_summer_life._flights
		if id == "G016": actors = pilot.firefly_tracks
		if id == "G021" and v.snowbank != null: actors = v.snowbank.animals
		ck(not actors.is_empty(), id + " populated")
		var count := 0
		for a in actors:
			var snow: bool = id == "G021"
			if (a.destination >= 0 if snow else not a.perched):
				continue
			var point: Vector2 = v.snowbank.anchors[a.here] if snow else a.position
			var prop = v.snowbank.targets[a.here] if snow else v._perch_owners.get(point)
			ck(prop != null, id + " owner")
			var event := InputEventMouseButton.new()
			event.position = point
			# Click elsewhere on the same painted prop when possible.
			for offset in [Vector2(9, 4), Vector2(-8, 5), Vector2(0, 8)]:
				var at: Vector2 = v.board.get_global_transform() * (point + offset)
				if v.scenery_feedback.pick_sprite(v.decor_nodes, at) == prop and v.nearest_pad(point + offset) < 0:
					event.position += offset
					break
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = true
			v.board_input(event)
			if snow:
				ck(a.destination >= 0 and v.snowbank.paths[a.here].has(a.destination), id + " shelter " + str(point))
			else:
				ck(not a.perched and v._perch_owners.get(a._to) != prop, id + " fly " + str(point))
				var target: Vector2 = a._to
				v.board_input(event)
				ck(a._to == target, id + " no retarget")
			count += 1
		ck(count > 0, id + " exercised clicks")
		for a in actors:
			if id == "G021":
				var dest: int = a.destination
				ck(dest >= 0 and a.advance(a.duration) == dest and a.here == dest, id + " landed")
			else:
				var dest: Vector2 = a._to
				a.advance(a._duration)
				ck(a.perched and a.position == dest, id + " landed")
		proof[id] = count
	finish_report()
