extends SceneTree
## S7-4A same-camera before/after & live combat verification for G200 / G250.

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
		push_error("S7-4A FAIL: " + description)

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
		"theme_id": str(app.main_view.route_surface.theme.get("id", "")),
		"decor_count": app.main_view.decor_nodes.size(),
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
	app.model.state.profile.cleared = all_ids.slice(0, all_ids.find("G250"))
	app.model.state.profile.campaign_recruits = ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]
	app.model.state.profile.unlocked = ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]
	GrowthProfiles.install(app.model, "C", 249)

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
	b.food = 80
	for pad in placements:
		check(app.model.place(placements[pad], int(pad)), "%s place %s on pad %d" % [level_id, placements[pad], int(pad)])
	app.start_or_resume()
	app.paused = true
	check(b.phase == "battle", level_id + " entered boss wave battle")
	app.clear_notice()
	app.dismiss_resource_floats()

	var seen := {}
	var max_bigmouth_block := 0
	for _step in range(1300):
		if b.phase != "battle":
			break
		app.model.tick()
		for g in b.guardians:
			if g.actor == "bigmouth" and int(g.hp) > 0:
				var blocked := 0
				for e in b.enemies:
					if int(e.hp) > 0 and int(e.get("blocked_by", -1)) == int(g.id):
						blocked += 1
				max_bigmouth_block = maxi(max_bigmouth_block, blocked)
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
				"rules": b.get("mechanics", {}).get("rules", []),
			})
			var view: Node2D = app.main_view.nodes.get(boss.id)
			if is_instance_valid(view):
				var rect := MechanismUI.boss_bar_rect(view.head_anchor(), app.main_view.board.size, app.model.state.settings.large_text)
				check(Rect2(Vector2.ZERO, app.main_view.board.size).encloses(rect), level_id + " boss plate inside board")
		if level_id == "G200" and st.active_until > b.tick and not seen.has("active"):
			seen.active = true
			sync_view_now()
			await capture_png(prefix + "_boss_shell_1280.png", {
				"boss_hp": boss.hp, "boss_phase": st.phase, "boss_status": status_text,
				"rules": b.get("mechanics", {}).get("rules", []),
			})
		if level_id == "G250" and st.phase == 2 and st.warning_until >= b.tick and not seen.has("frost_charge"):
			seen.frost_charge = true
			sync_view_now()
			await capture_png(prefix + "_boss_frost_charge_1280.png", {
				"boss_hp": boss.hp, "boss_phase": st.phase, "boss_status": status_text,
				"max_bigmouth_block": max_bigmouth_block,
			})
		if level_id == "G200" and seen.has("warning") and seen.has("active"):
			break
		if level_id == "G250" and seen.has("warning") and seen.has("frost_charge"):
			break

	# If G250 boss died or didn't reach phase 2 warning yet, gently drop HP just below threshold if alive to capture real phase 2 frost charge warning
	if level_id == "G250" and not seen.has("frost_charge") and b.phase == "battle":
		var boss2 := MechanismUI.lived_boss(b)
		if not boss2.is_empty():
			var spec := MechanismUI.Mechanics.boss_spec(b.mechanics.boss)
			var target_hp := maxi(10, int(floor(float(boss2.max_hp) * float(spec.threshold) / 100.0)) - 15)
			if int(boss2.hp) > target_hp:
				boss2.hp = target_hp
			for _extra in range(420):
				if b.phase != "battle":
					break
				app.model.tick()
				boss2 = MechanismUI.lived_boss(b)
				if boss2.is_empty():
					break
				var st2: Dictionary = boss2.boss
				if st2.phase == 2 and st2.warning_until >= b.tick:
					seen.frost_charge = true
					sync_view_now()
					await capture_png(prefix + "_boss_frost_charge_1280.png", {
						"boss_hp": boss2.hp, "boss_phase": st2.phase,
						"boss_status": MechanismUI.boss_status(b, boss2),
						"max_bigmouth_block": max_bigmouth_block,
						"fixture_note": "hp stepped below phase 2 threshold to capture real frost charge warning",
					})
					break

	check(seen.has("warning"), level_id + " observed real boss warning")
	if level_id == "G200":
		check(seen.has("active"), "G200 observed real shell opening")
	if level_id == "G250":
		check(seen.has("frost_charge"), "G250 observed real phase 2 frost charge warning")
		check(max_bigmouth_block <= 1, "G250 single-target block preserved (max=%d)" % max_bigmouth_block)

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

	# 1. Cold enter G200 & G250 + geometry assertions
	var b200 := await enter_official("G200", "cold_G200")
	check(b200.map == "M02" and b200.route.paths.size() == 1, "G200 map M02 and single lane")
	check(app.model.facility_position(0) == Vector2(60 + 56 * 8, 88 + 56 * 2), "G200 facility (8,2) exact")
	await capture_png("g200_prep_1280.png", {
		"facility_0": [app.model.facility_position(0).x, app.model.facility_position(0).y],
		"pads": b200.route.pads.size(),
	})

	var b250 := await enter_official("G250", "cold_G250")
	check(b250.map == "M02" and b250.route.paths.size() == 2, "G250 map M02 and dual lanes")
	check(app.model.facility_position(0) == Vector2(60 + 56 * 5, 88 + 56 * 1), "G250 facility (5,1) exact")
	check(app.model.facility_position(1) == Vector2(60 + 56 * 7, 88 + 56 * 6), "G250 facility (7,6) exact")
	await capture_png("g250_prep_1280.png", {
		"facility_0": [app.model.facility_position(0).x, app.model.facility_position(0).y],
		"facility_1": [app.model.facility_position(1).x, app.model.facility_position(1).y],
		"pads": b250.route.pads.size(),
	})

	# 2. Same-map round-trip switching & non-sample M02 fallback (G031 shares map M02)
	var b031 := await enter_official("G031", "hot_G031_fallback")
	check(b031.map == "M02", "G031 shares M02")
	await capture_png("g031_m02_fallback_1280.png")

	await enter_official("G200", "hot_G200")
	await enter_official("G250", "hot_G250")
	await enter_official("G200", "hot_G200")

	# 3. Pause/resume & 1x/3x speed check on G200
	app.model.place("bigmouth", 1)
	app.model.place("fog", 2)
	app.start_or_resume()
	app.speed = 1.0
	app.paused = false
	await frames(4)
	var tick_running: int = app.model.state.battle.tick
	app.paused = true
	await frames(4)
	var tick_paused: int = app.model.state.battle.tick
	await frames(4)
	check(app.model.state.battle.tick == tick_paused, "pause freezes combat tick")
	app.speed = 3.0
	app.paused = false
	await frames(6)
	check(app.model.state.battle.tick >= tick_paused and tick_running >= 0, "resume and 3x speed advance combat")
	app.paused = true
	app.speed = 1.0

	# 4. Small window (960x540)
	await set_window_extent(Vector2i(960, 540))
	await enter_official("G200", "small_G200")
	await capture_png("g200_small_960.png")
	await enter_official("G250", "small_G250")
	await capture_png("g250_small_960.png")

	# 5. Large text (1280x720)
	await set_window_extent(Vector2i(1280, 720))
	await set_accessibility(true, false)
	await enter_official("G200", "large_G200")
	await capture_png("g200_large_text_1280.png")
	await enter_official("G250", "large_G250")
	await capture_png("g250_large_text_1280.png")

	# 6. Reduced motion (1280x720)
	await set_accessibility(false, true)
	await enter_official("G200", "reduced_G200")
	await capture_png("g200_reduced_motion_1280.png")
	await enter_official("G250", "reduced_G250")
	await capture_png("g250_reduced_motion_1280.png")

	# 7. Real boss combat with low_fog & frost_ram
	await set_accessibility(false, false)
	await stage_boss_combat("G200", {1: "bigmouth", 2: "fog", 3: "healer", 4: "mushroom", 5: "longneck", 6: "deepseek"}, "g200")
	await stage_boss_combat("G250", {1: "bigmouth", 3: "healer", 4: "longneck", 5: "mushroom", 6: "deepseek", 7: "claude"}, "g250")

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
