extends SceneTree

const AppScene := preload("res://scenes/garden_guard/app.tscn")
const Growth := preload("res://scripts/garden_guard/s7_growth_profiles.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var headless := DisplayServer.get_name() == "headless"
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		quit(2)
		return
	Engine.max_fps = 60
	var app = AppScene.instantiate()
	root.add_child(app)
	for j in 12:
		await process_frame
	app.preview = true
	Growth.install(app.model, "C", 299)
	app.model.state.profile.cleared = app.model.campaign.ids().duplicate()
	app.paused = true
	app.close_modal()
	app.new_mission(false, "G008")
	app.close_modal()
	app.clear_notice()
	app.dismiss_resource_floats()
	var model = app.model
	var b: Dictionary = model.state.battle
	if not model.place("bigmouth", 0) or not model.start_wave():
		quit(3)
		return
	b.spawn_cursor = model.wave_queue().size()
	b.guardians.clear()
	for pair in [["wind_hare",150], ["slime",214], ["slime",266], ["clover_medic",323]]:
		model.combat.spawn({"enemy": pair[0], "lane": 0, "distance": float(pair[1])})
		var e = b.enemies.back()
		if pair[0] == "slime":
			e.hp -= 9
		else:
			e.cast_ready = 1 if pair[0] == "wind_hare" else 23
	for distance in [100, 195]:
		model.combat.spawn({"enemy":"slime", "lane":1, "distance":float(distance)})
	b.enemies[4].control_until = 80
	b.enemies[5].s5_slows.append({"slow":.4, "until":80})
	var ally: Dictionary = b.enemies[1]
	var initial: int = ally.hp
	var failures := []
	var captures := [5,10,19,33,47,56,69,85]
	var samples := []
	app.paused = false
	app.focused = true
	for j in 440:
		if headless:
			await process_frame
			app.main_view.sync_actors()
		else:
			await RenderingServer.frame_post_draw
		if b.tick < captures[0]: continue
		var tick: int = captures.pop_front()
		var views: Dictionary = app.main_view.nodes
		var marks: Array = views[ally.id].statuses.duplicate()
		samples.append([b.tick, ally.hp, marks])
		if tick == 5:
			var grain := app.resource_badges.get_child(0) as Control
			if grain == null or grain.anchor_ratio.y != 0 or grain.get_node("Value").label_settings.font_size > 28:
				failures.append("grain placement")
		if tick == 19 or tick == 33:
			if ally.hp != initial or not "move_up" in marks: failures.append("speed must not heal")
			if not "held" in views[b.enemies[4].id].statuses: failures.append("missing root")
			if not "move_down" in views[b.enemies[5].id].statuses: failures.append("missing slow")
		if tick == 47 and (ally.hp <= initial or views[ally.id].recovery_time <= 0):
			failures.append("missing recovery")
		if tick == 56:
			model.state.settings.reduced_motion = true
			app.resource_badge("粮", 94)
		if tick == 85 and ("held" in views[b.enemies[4].id].statuses or "move_down" in views[b.enemies[5].id].statuses):
			failures.append("movement marks did not expire")
		if tick == 69 and "move_up" in marks: failures.append("speed did not expire")
		if not headless:
			var path := args[0].get_base_dir().path_join("support_%d.png" % tick)
			if root.get_texture().get_image().save_png(path) != OK: failures.append("capture failed")
		if captures.is_empty(): break
	if not captures.is_empty(): failures.append("incomplete wave")
	var report := FileAccess.open(args[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"samples": samples, "failures": failures}))
	report.close()
	app.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
