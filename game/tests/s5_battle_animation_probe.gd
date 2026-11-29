extends SceneTree
## Isolated visible run used with tools/run_s5_runtime.py --visible.
const ROSTER := ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]
var app: Node
var folder: String
var failures: Array[String] = []
var event_counts := {}

func _initialize() -> void:
	call_deferred("run")

func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.save_png(folder.path_join(label + ".png")) != OK:
		failures.append("Capture failed: " + label)

func run() -> void:
	var report := OS.get_cmdline_user_args()[0]
	var sparse := "--sparse" in OS.get_cmdline_user_args()
	folder = report.get_base_dir()
	get_root().size = Vector2i(1600, 900)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://battle_animation_probe"
	root.add_child(app)
	for i in range(10):
		await process_frame
	root.size = Vector2i(1600, 900)
	app.close_modal()
	app.preview = true
	app.main_view.battle_presented.connect(func(event):
		event_counts[event.kind] = int(event_counts.get(event.kind, 0)) + 1)
	var m = app.model
	for id in m.campaign.levels:
		if id not in m.state.profile.cleared:
			m.state.profile.cleared.append(id)
			m.unlock_clear(id)
	m.state.profile.unlocked.assign(ROSTER)
	var samples := []
	var assets := {}
	var levels := ["G001", "G050", "G098"]
	for id in m.campaign.levels:
		if m.level(id).map == "M03":
			levels.append(id)
			break
	for index in range(levels.size()):
		var id: String = levels[index]
		event_counts.clear()
		if not m.start_mission(false, id):
			failures.append("Could not open " + id)
			continue
		var b: Dictionary = m.state.battle
		app.paused = false
		app.accumulator = 0.0
		m.state.settings.reduced_motion = index == 3
		b.food = 100
		app.main_view.rebuild()
		for slot in range(mini(m.team_cap(), m.map_data().pads.size())):
			var actor: String = ROSTER[(index * 3 + slot) % ROSTER.size()]
			if not m.place(actor, slot):
				failures.append("Could not place %s on %s" % [actor, id])
		app.main_view.sync_actors()
		for guard in b.guardians:
			var view = app.main_view.nodes[guard.id]
			var frames: SpriteFrames = view.sprite.sprite_frames
			var clips := {}
			for clip in frames.get_animation_names():
				clips[clip] = [frames.get_frame_count(clip), frames.get_animation_speed(clip), frames.get_animation_loop(clip)]
			assets[guard.actor] = clips
		await capture(id + "_idle")
		app.start_or_resume()
		m.state.settings.main_speed_index = 0 if sparse else index
		if id == "G098" and not sparse:
			# Stress sample on unchanged geometry, with all lanes populated.
			for lane in range(b.route.lanes.size()):
				for enemy in range(6):
					m.combat.spawn({"enemy":"slime", "lane":lane, "distance":48.0+30.0*enemy,
						"at_tick":b.tick, "resolved_factor":2.0})
		var changes := 0
		var previous := {}
		var interpolation_samples := 0
		var largest_error := 0.0
		var enemies := 0
		var timings: Array[float] = []
		var counts := {}
		var draw_calls := 0
		var peak_nodes := 0
		var peak_transients := 0
		var begin := Time.get_ticks_usec()
		for frame in range(240):
			var start := Time.get_ticks_usec()
			await process_frame
			timings.append((Time.get_ticks_usec() - start) / 1000.0)
			draw_calls = maxi(draw_calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			peak_nodes = maxi(peak_nodes, get_node_count())
			peak_transients = maxi(peak_transients, app.main_view.battle_tweens.size())
			counts[int(b.tick)] = true
			enemies = maxi(enemies, b.enemies.size())
			for entity in b.guardians + b.enemies:
				var view = app.main_view.nodes.get(entity.id)
				if not is_instance_valid(view):
					continue
				var pose: String = view.sprite.animation
				if previous.has(entity.id) and previous[entity.id] != pose:
					changes += 1
				previous[entity.id] = pose
				if not entity.has("pad"):
					var error: float = view.position.distance_to(m.enemy_position(entity))
					largest_error = maxf(largest_error, error)
					interpolation_samples += int(error > 0.01)
			if frame in [90, 179, 239]:
				await capture("%s_battle_%03d" % [id, frame])
		timings.sort()
		samples.append({"level":id,"theme":b.map,"speed":app.speed,"reduced":m.state.settings.reduced_motion,
			"tick":b.tick,"unique_frame_ticks":counts.size(),"seconds":(Time.get_ticks_usec()-begin)/1000000.0,
			"max_enemies":enemies,"nodes":get_node_count(),"clips_changed":changes,
			"battle_report":b.report.duplicate(), "events":event_counts.duplicate(),
			"peak_nodes":peak_nodes,"peak_draw_calls":draw_calls,"peak_transients":peak_transients,
			"over_33_ms":timings.filter(func(ms):return ms > 1000.0 / 30.0).size(),
			"median_ms":timings[120],"p95_ms":timings[227],"interpolated_samples":interpolation_samples,
			"max_render_error_px":largest_error,"video_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)})
	app.close_modal()
	m.state = m.fresh()
	m.start_mission(false, "G001")
	var store = load("res://scripts/garden_guard/save_store.gd").new()
	store.folder = "user://animation_probe_saves"
	var saves := []
	for repetition in range(5):
		var start := Time.get_ticks_usec()
		for i in range(5):
			if not store.save(m.state):
				failures.append(store.error)
		saves.append((Time.get_ticks_usec() - start) / 1000.0)
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"failures":failures,"viewport":str(root.size),
		"adapter":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"engine":Engine.get_version_info().string,"samples":samples,"assets":assets,"five_saves_ms":saves}, "\t"))
	output.close()
	app.audio.stop_all()
	quit(0 if failures.is_empty() else 1)
