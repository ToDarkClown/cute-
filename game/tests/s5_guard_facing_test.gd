extends "res://tests/s7_guard_preview_test.gd"

func run() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():
		quit(2)
		return
	output = OS.get_cmdline_user_args()[0]
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.store.folder = "user://guard_facing_isolated"
	root.add_child(app)
	await frames(9)
	app.close_modal()
	var m = app.model
	m.state = m.fresh()
	m.state.settings.tutorial = false
	app.new_mission(false, "G001")
	app.clear_notice()
	await frames()
	var view = app.main_view
	var b: Dictionary = m.state.battle
	# Find two points within the same guard's range on the opening lane.
	var pad := -1
	var sides := {}
	var lane: int = 0
	for index in m.map_data().pads.size():
		sides.clear()
		var center: Vector2 = m.pad_position(index)
		for distance in range(0, int(m.path_length(lane)), 5):
			var point: Vector2 = m.enemy_position({"lane":lane, "distance":distance})
			if absf(point.x - center.x) > 20 and point.distance_to(center) < m.stats("bigmouth").radius:
				sides[point.x > center.x] = distance
		if sides.size() == 2:
			pad = index
			break
	if pad < 0 or not m.place("bigmouth", pad):
		print("Missing crossing fixture")
		quit(1)
		return
	view.sync_actors()
	var g: Dictionary = b.guardians[0]
	var body = view.nodes[g.id]
	var origin: Vector2 = body.position
	body.face_nearest_entry([[[origin.x - 5, origin.y + 100]], [[origin.x + 20, origin.y]]])
	check(not body.sprite.flip_h, "closest entrance by distance")
	body.face_nearest_entry([[[origin.x - 10, origin.y]], [[origin.x + 20, origin.y]]])
	check(body.sprite.flip_h, "left entrance")
	check(m.start_wave(), "start")
	m.combat.spawn(m.wave_queue()[0])
	var e: Dictionary = b.enemies[0]
	e.lane = lane
	g.cooldown = 10
	app.paused = false
	for right in [false, true, false]:
		e.distance = sides[right]
		b.tick += 1
		m.combat.guardians([], [])
		check(g.target == e.id, "combat selected the same enemy")
		view.sync_actors()
		check((view.nodes[e.id].position.x > origin.x) == right, "fixture target side %s" % right)
		check(body.sprite.flip_h != right, "track same target %s" % right)
	g.target = -1
	view.sync_actors()
	check(body.sprite.flip_h, "retain facing between targets")
	body.face_guard_target(origin.x)
	check(body.sprite.flip_h, "vertical alignment")
	for kind in ["bigmouth","longneck","healer","mushroom","claude","deepseek","bell","fog"]:
		var actor = preload("res://scripts/garden_guard/actor_view.gd").new()
		actor.setup(app.art, kind, .68, true)
		actor.enable_guard_animation()
		actor.guard_animation.release(&"attack", 1, 1)
		actor.render_guard()
		var forms = preload("res://tests/m8_form_view.gd")
		var keys := [""]
		forms.clips("bigmouth_bump:1")
		for key in forms.manifest:
			if key.begins_with(kind + "_"): keys.append(key)
		check(keys.size() == 5, kind + " has four evolved forms")
		for key in keys:
			var evolved: bool = key != ""
			if evolved:
				actor.sprite.sprite_frames = forms.clips(key)
				actor.current_pose = ""
			actor.set_meta("m8_art_ready", evolved)
			actor.render_guard()
			var right_sheet: bool = kind in (["longneck","claude","deepseek","fog"] if evolved else ["bigmouth","claude","deepseek","mushroom"])
			actor.face_guard_target(-10)
			check(actor.sprite.flip_h == right_sheet, "%s left %s" % [kind,key])
			actor.face_guard_target(10)
			check(actor.sprite.flip_h != right_sheet, "%s right %s" % [kind,key])
		actor.free()
	var report := FileAccess.open(output, FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks":checks,"failures":failures}, "\t"))
	report.close()
	print("Guard facing: %d checks, %d failures" % [checks.size(),failures.size()])
	app.audio.stop_all()
	app.queue_free()
	await frames(3)
	quit(0 if failures.is_empty() else 1)
