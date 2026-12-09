extends SceneTree
## S7-4B same-camera before/after & live combat verification for G050 / G100 / G150 / G300.

const AppScene = preload("res://scenes/garden_guard/app.tscn")
const MechanismUI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")
const GrowthProfiles = preload("res://scripts/garden_guard/s7_growth_profiles.gd")

var app: Node
var assertions := 0
var failures: Array[String] = []
var screenshots: Array[String] = []
var observations: Array[Dictionary] = []
var timings: Dictionary = {}
var evidence_dir := ""
var mode := "after"

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	assertions += 1
	if not condition:
		failures.append(description)
		push_error("S7-4B FAIL: " + description)

func frames(count: int = 4) -> void:
	for _i in range(count):
		await process_frame

func capture_png(filename: String, meta: Dictionary = {}) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await frames(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var full_path := evidence_dir.path_join(filename)
	var ok := image != null and not image.is_empty() and image.save_png(full_path) == OK
	check(ok, "capture " + filename)
	if ok:
		screenshots.append(filename)
	var b: Dictionary = app.model.state.battle
	var row := {
		"file": filename,
		"mode": mode,
		"level": b.get("level", ""),
		"map": b.get("map", ""),
		"wave": int(b.get("wave", 0)) + 1,
		"tick": int(b.get("tick", 0)),
		"window": [root.size.x, root.size.y],
		"large_text": bool(app.model.state.settings.large_text),
		"reduced_motion": bool(app.model.state.settings.reduced_motion),
		"scene_key": app.main_view.scene_key,
		"surface_id": app.main_view.route_surface.surface_id,
		"visual_theme_id": app.main_view.route_surface.visual_theme_id,
		"theme_id": str(app.main_view.route_surface.theme.get("id", "")),
		"decor_count": app.main_view.decor_nodes.size(),
		"bridge_spans": app.main_view.route_surface.active_bridge_spans.size(),
	}
	row.merge(meta, true)
	observations.append(row)

func set_window_extent(extent: Vector2i) -> void:
	if DisplayServer.get_name() == "headless":
		return
	app.main_size = extent
	app.last_main_window_size = extent
	root.size = extent
	await frames(6)

func set_accessibility(large_text: bool, reduced_motion: bool) -> void:
	var changed: bool = app.model.state.settings.large_text != large_text or app.model.state.settings.reduced_motion != reduced_motion
	app.model.state.settings.large_text = large_text
	app.model.state.settings.reduced_motion = reduced_motion
	if changed:
		app.main_view.rebuild()
		app.main_view.refresh()
		await frames(4)

func enter_official(level_id: String, label: String) -> Dictionary:
	app.close_modal()
	app.paused = true
	var t0 := Time.get_ticks_usec()
	app.new_mission(false, level_id)
	var dt_call := Time.get_ticks_usec() - t0
	app.close_modal()
	app.clear_notice()
	app.dismiss_resource_floats()
	await frames(4)
	var dt_total := Time.get_ticks_usec() - t0
	if not timings.has(label):
		timings[label] = []
	timings[label].append({"call_usec": dt_call, "settled_usec": dt_total})
	return app.model.state.battle

func setup_profile_c() -> void:
	var all_ids: Array = app.model.campaign.ids()
	app.model.state.profile.cleared = all_ids.duplicate()
	app.model.state.profile.campaign_recruits = ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]
	app.model.state.profile.unlocked = ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]
	GrowthProfiles.install(app.model, "C", 299)

func sync_view_now() -> void:
	app.present_events()
	app.main_view.sync_actors()
	app.main_view.refresh()
	app.main_view.queue_redraw()
	if is_instance_valid(app.main_view.mechanism_cues):
		app.main_view.mechanism_cues.queue_redraw()

func stage_boss_combat(level_id: String, placements: Dictionary, prefix: String) -> void:
	var b := await enter_official(level_id, "combat_" + level_id)
	var waves: Array = app.model.level().waves
	var wave := waves.find_custom(func(row): return row.spawns.any(func(spawn): return spawn.get("boss", false)))
	check(wave >= 0, level_id + " has boss wave")
	b.wave = wave
	b.food = 90
	for pad in placements:
		check(app.model.place(placements[pad], int(pad)), "%s place %s on pad %d" % [level_id, placements[pad], int(pad)])
	app.start_or_resume()
	app.paused = true
	check(b.phase == "battle", level_id + " entered boss wave battle")
	app.clear_notice()
	app.dismiss_resource_floats()

	var seen := {}
	for _step in range(1400):
		if b.phase != "battle":
			break
		app.model.tick()
		var boss := MechanismUI.lived_boss(b)
		if boss.is_empty():
			continue
		var st: Dictionary = boss.boss
		var status_text := MechanismUI.boss_status(b, boss)
		if st.warning_until >= b.tick and not seen.has("warning"):
			seen.warning = true
			sync_view_now()
			await capture_png(prefix + "_boss_warning_1280.png", {
				"boss_hp": boss.hp, "boss_phase": st.phase, "boss_status": status_text,
			})
			var view: Node2D = app.main_view.nodes.get(boss.id)
			if is_instance_valid(view):
				var rect := MechanismUI.boss_bar_rect(view.head_anchor(), app.main_view.board.size, app.model.state.settings.large_text)
				check(Rect2(Vector2.ZERO, app.main_view.board.size).encloses(rect), level_id + " boss plate inside board")
			break
	check(seen.has("warning"), level_id + " observed real boss warning")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		push_error("Pass report path and --test-user.")
		quit(2)
		return
	var report_path := args[0]
	evidence_dir = report_path.get_base_dir()
	for arg in args:
		if arg.begins_with("--mode="):
			mode = arg.substr(7)

	app = AppScene.instantiate()
	root.add_child(app)
	await frames(16)
	setup_profile_c()
	await set_window_extent(Vector2i(1280, 720))
	await set_accessibility(false, false)

	# 1. Cold enter all 4 Batch B levels + geometry assertions
	var b050 := await enter_official("G050", "cold_G050")
	check(b050.map == "M02" and b050.route.paths.size() == 1, "G050 map M02 single lane")
	check(app.model.facility_position(0) == Vector2(60 + 56 * 8, 88 + 56 * 2), "G050 facility (8,2) exact")
	await capture_png("g050_prep_1280.png")

	var b100 := await enter_official("G100", "cold_G100")
	check(b100.map == "M02" and b100.route.paths.size() == 2, "G100 map M02 dual lanes")
	check(app.model.facility_position(0) == Vector2(60 + 56 * 5, 88 + 56 * 1)
		and app.model.facility_position(1) == Vector2(60 + 56 * 7, 88 + 56 * 6), "G100 facilities (5,1)/(7,6) exact")
	await capture_png("g100_prep_1280.png")

	var b150 := await enter_official("G150", "cold_G150")
	check(b150.map == "M01" and b150.route.paths.size() == 3, "G150 map M01 triple lanes")
	check(app.model.facility_position(0) == Vector2(60 + 56 * 8, 88 + 56 * 0)
		and app.model.facility_position(1) == Vector2(60 + 56 * 6, 88 + 56 * 3)
		and app.model.facility_position(2) == Vector2(60 + 56 * 8, 88 + 56 * 7), "G150 facilities exact")
	await capture_png("g150_prep_1280.png")

	var b300 := await enter_official("G300", "cold_G300")
	check(b300.map == "M01" and b300.route.paths.size() == 3, "G300 map M01 triple lanes")
	check(app.model.facility_position(0) == Vector2(60 + 56 * 8, 88 + 56 * 0)
		and app.model.facility_position(1) == Vector2(60 + 56 * 6, 88 + 56 * 3)
		and app.model.facility_position(2) == Vector2(60 + 56 * 8, 88 + 56 * 7), "G300 facilities exact")
	await capture_png("g300_prep_1280.png")

	# 2. Hot round-trip switching & non-whitelisted M01/M02 fallback
	await enter_official("G001", "hot_G001_m01_fallback")
	await capture_png("g001_m01_fallback_1280.png")
	await enter_official("G050", "hot_G050")
	await enter_official("G100", "hot_G100")
	await enter_official("G150", "hot_G150")
	await enter_official("G300", "hot_G300")

	# 3. Small window (960x540) across G100 (dual bridges) and G150 (3 lanes + furrow pad)
	await set_window_extent(Vector2i(960, 540))
	await enter_official("G100", "small_G100")
	await capture_png("g100_small_960.png")
	await enter_official("G150", "small_G150")
	await capture_png("g150_small_960.png")

	# 4. Large text & reduced motion spot checks
	await set_window_extent(Vector2i(1280, 720))
	await set_accessibility(true, false)
	await enter_official("G050", "large_G050")
	await capture_png("g050_large_text_1280.png")
	await enter_official("G300", "large_G300")
	await capture_png("g300_large_text_1280.png")

	await set_accessibility(false, true)
	await enter_official("G100", "reduced_G100")
	await capture_png("g100_reduced_motion_1280.png")
	await enter_official("G150", "reduced_G150")
	await capture_png("g150_reduced_motion_1280.png")

	# 5. Live boss combat captures for all 4 Batch B levels
	await set_accessibility(false, false)
	await stage_boss_combat("G050", {1: "bigmouth", 2: "healer", 3: "longneck", 4: "mushroom", 5: "deepseek"}, "g050")
	await stage_boss_combat("G100", {1: "bigmouth", 2: "healer", 3: "longneck", 4: "mushroom", 5: "deepseek", 6: "claude"}, "g100")
	# Place Longneck explicitly on pad 3 = (9,5) (the furrow-clearance & highground pad!)
	await stage_boss_combat("G150", {0: "bigmouth", 1: "healer", 3: "longneck", 4: "mushroom", 5: "deepseek", 6: "claude"}, "g150")
	await stage_boss_combat("G300", {0: "bigmouth", 1: "healer", 3: "longneck", 4: "mushroom", 5: "deepseek", 6: "claude"}, "g300")

	var report := {
		"mode": mode,
		"assertions": assertions,
		"failures": failures,
		"screenshots": screenshots,
		"timings": timings,
		"observations": observations,
	}
	var out := FileAccess.open(report_path, FileAccess.WRITE)
	out.store_string(JSON.stringify(report, "\t"))
	out.close()
	print(JSON.stringify({"mode": mode, "assertions": assertions, "failures": failures, "screenshots": screenshots.size()}))
	app.audio.stop_all()
	app.flush_save()
	quit(0 if failures.is_empty() else 1)
