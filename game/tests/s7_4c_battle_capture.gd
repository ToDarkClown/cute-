extends SceneTree
## S7-4C visible-window verification: decluttered G150 + all 6 global region themes across diverse non-sample levels.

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

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	assertions += 1
	if not condition:
		failures.append(description)
		push_error("S7-4C CAPTURE FAIL: " + description)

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
		"level": b.get("level", ""),
		"map": b.get("map", ""),
		"goal": str(b.get("goal", {}).get("kind", "")),
		"window": [root.size.x, root.size.y],
		"large_text": bool(app.model.state.settings.large_text),
		"reduced_motion": bool(app.model.state.settings.reduced_motion),
		"visual_theme_id": app.main_view.route_surface.visual_theme_id,
		"decor_count": app.main_view.decor_nodes.size(),
		"uses_terrain": bool(app.main_view.route_surface.uses_terrain_sprites),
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
	timings[label] = {"call_usec": dt_call, "settled_usec": dt_total}
	return app.model.state.battle

func setup_profile() -> void:
	GrowthProfiles.install(app.model, "C", 299)
	app.model.state.profile.cleared = app.model.campaign.ids().duplicate()
	app.model.state.profile.campaign_recruits = ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]

func sync_view_now() -> void:
	app.present_events()
	app.main_view.sync_actors()
	app.main_view.refresh()
	app.main_view.queue_redraw()
	if is_instance_valid(app.main_view.mechanism_cues):
		app.main_view.mechanism_cues.queue_redraw()

func stage_boss_g150() -> void:
	var b := await enter_official("G150", "combat_G150")
	var waves: Array = app.model.level().waves
	var wave := waves.find_custom(func(row): return row.spawns.any(func(spawn): return spawn.get("boss", false)))
	b.wave = wave
	b.food = 120
	var placements := {0: "bigmouth", 1: "healer", 3: "longneck", 4: "mushroom", 5: "deepseek", 6: "claude"}
	for pad_idx in placements:
		if int(pad_idx) < b.route.pads.size():
			app.model.place(placements[pad_idx], int(pad_idx))
	app.start_or_resume()
	app.paused = true
	app.clear_notice()
	app.dismiss_resource_floats()
	var boss_seen := false
	for _step in range(1400):
		if b.phase != "battle":
			break
		app.model.tick()
		var boss := MechanismUI.lived_boss(b)
		if boss.is_empty():
			continue
		var st: Dictionary = boss.boss
		if st.warning_until >= b.tick:
			boss_seen = true
			sync_view_now()
			await capture_png("g150_decluttered_boss_1280.png", {"boss": boss.actor})
			break
	check(boss_seen, "G150 decluttered live boss warning captured")

func stage_quick_combat(level_id: String, filename: String) -> void:
	var b := await enter_official(level_id, "combat_" + level_id)
	b.food = 120
	var actors := ["bigmouth", "healer", "longneck", "mushroom", "deepseek"]
	for i in range(mini(actors.size(), b.route.pads.size())):
		app.model.place(actors[i], i)
	app.start_or_resume()
	app.paused = true
	app.clear_notice()
	app.dismiss_resource_floats()
	for _step in range(160):
		if b.phase != "battle":
			break
		app.model.tick()
	sync_view_now()
	await capture_png(filename)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		push_error("Pass report path and --test-user.")
		quit(2)
		return
	var report_path := args[0]
	evidence_dir = report_path.get_base_dir()

	app = AppScene.instantiate()
	root.add_child(app)
	await frames(16)
	setup_profile()
	await set_window_extent(Vector2i(1280, 720))
	await set_accessibility(false, false)

	# 1. Decluttered G150 prep + live boss
	await enter_official("G150", "cold_G150_decluttered")
	check(app.main_view.decor_nodes.size() == 16, "G150 decluttered has 16 sprites")
	await capture_png("g150_decluttered_prep_1280.png")
	await stage_boss_g150()

	# 2. All 6 global region themes across diverse non-sample levels
	var shots := [
		["G001", "r01_g001_spring_m01.png"],
		["G059", "r02_g059_summer_m03_wet.png"],
		["G112", "r03_g112_autumn_m02.png"],
		["G152", "r04_g152_forest_m03_wet.png"],
		["G211", "r05_g211_snow_m03_wet.png"],
		["G252", "r06_g252_ancient_m01.png"],
		["G111", "r03_g111_autumn_dual.png"],
		["G057", "r02_g057_summer_escort.png"],
		["G206", "r05_g206_snow_dual_wet.png"],
	]
	for item in shots:
		await enter_official(item[0], "cold_" + item[0])
		check(app.main_view.route_surface.visual_theme_id.ends_with("_region"), item[0] + " uses region theme")
		await capture_png(item[1])

	# 3. Live combat on non-sample region levels (Spring G001 & Autumn G112)
	await stage_quick_combat("G001", "r01_g001_combat_1280.png")
	await stage_quick_combat("G112", "r03_g112_combat_1280.png")

	# 4. Small window + large text spot checks
	await set_window_extent(Vector2i(960, 540))
	await enter_official("G150", "small_G150")
	await capture_png("g150_decluttered_small_960.png")
	await enter_official("G211", "small_G211")
	await capture_png("r05_g211_small_960.png")

	await set_window_extent(Vector2i(1280, 720))
	await set_accessibility(true, false)
	await enter_official("G001", "large_G001")
	await capture_png("r01_g001_large_text_1280.png")

	var report := {
		"assertions": assertions,
		"failures": failures,
		"screenshots": screenshots,
		"timings": timings,
		"observations": observations,
	}
	var out := FileAccess.open(report_path, FileAccess.WRITE)
	out.store_string(JSON.stringify(report, "\t"))
	out.close()
	print(JSON.stringify({"assertions": assertions, "failures": failures, "screenshots": screenshots.size()}))
	app.audio.stop_all()
	app.flush_save()
	quit(0 if failures.is_empty() else 1)
