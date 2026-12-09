extends SceneTree
## Headless contract verification for S7-4A (G200 forest + G250 snow).

const AppScene = preload("res://scenes/garden_guard/app.tscn")
const SceneTheme = preload("res://scripts/garden_guard/s5_scene_theme.gd")

var app: Node
var assertions := 0
var failures: Array[String] = []
var details: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	assertions += 1
	if not condition:
		failures.append(description)
		push_error("S7-4A TEST FAIL: " + description)

func enter_level(level_id: String) -> Dictionary:
	app.close_modal()
	app.new_mission(false, level_id)
	app.close_modal()
	await process_frame
	await process_frame
	return app.model.state.battle

func check_sprite_alignment(expected_count: int, theme_id: String) -> void:
	var view: Control = app.main_view
	var spec: Dictionary = view.route_surface.theme
	var specs: Array = spec.get("sample_sprites", [])
	check(view.decor_nodes.size() == expected_count and specs.size() == expected_count,
		"%s exact sample sprite count (%d == %d)" % [theme_id, view.decor_nodes.size(), expected_count])
	var max_err := 0.0
	for i in range(mini(view.decor_nodes.size(), specs.size())):
		var sprite := view.decor_nodes[i] as Sprite2D
		var row: Dictionary = specs[i]
		if sprite == null:
			check(false, "%s decor %d is Sprite2D" % [theme_id, i])
			continue
		var actual_tl := sprite.position + sprite.offset * sprite.scale
		var exp_arr: Array = row.get("top_left_board_px", [0.0, 0.0])
		var exp_tl := Vector2(float(exp_arr[0]), float(exp_arr[1]))
		max_err = maxf(max_err, actual_tl.distance_to(exp_tl))
		if sprite.get_parent() != view.scenery_under_layer:
			check(false, "%s sprite %s lives in scenery_under_layer" % [theme_id, str(row.get("asset_id", ""))])
	check(max_err < 0.05, "%s single-pivot alignment max_err=%.4f < 0.05" % [theme_id, max_err])
	details[theme_id + "_max_pivot_err"] = max_err

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		push_error("Pass report path and --test-user.")
		quit(2)
		return
	var report_path := args[0]

	# 1. Original map theme table and registry untouched
	check(SceneTheme.ids() == ["M01", "M02", "M03"], "SceneTheme.ids() keeps strictly M01/M02/M03")
	check(not SceneTheme.registered("s74_forest") and not SceneTheme.registered("s74_snow"),
		"New visual theme keys are NOT registered as map IDs")
	var vcfg := SceneTheme.visual_data()
	var wl: Array = vcfg.get("whitelist", [])
	check(str(vcfg.get("batch", "")) in ["A", "B", "C"] and "G200" in wl and "G250" in wl,
		"Whitelist enables G200 and G250 under Batch A/B/C")

	app = AppScene.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	app.model.state.settings.reduced_motion = true

	var all_ids: Array = app.model.campaign.ids()
	app.model.state.profile.cleared = all_ids.slice(0, all_ids.find("G252"))
	app.model.state.profile.campaign_recruits = ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]

	# 2. G200 -> s74_forest
	var b200 := await enter_level("G200")
	var view: Control = app.main_view
	check(b200.map == "M02" and view.route_surface.surface_id == "M02", "G200 keeps map ID M02")
	check(view.route_surface.visual_theme_id == "s74_forest", "G200 activates s74_forest visual theme")
	check(view.scene_key.ends_with("|s74_forest|M02"), "G200 scene_key includes visual theme and map")
	check(view.scenery_under_clip.mouse_filter == Control.MOUSE_FILTER_IGNORE, "scenery_under_clip does not catch input")
	check(view.scenery_under_clip.get_index() > view.route_surface.get_index()
		and view.scenery_under_clip.get_index() < view.ground_markers.get_index(),
		"Layer order: route_surface < scenery_under_clip < ground_markers < board/actors")
	check_sprite_alignment(66, "s74_forest")
	check(view.route_surface.active_bridge_spans.size() == 1, "G200 activates exactly 1 verified bridge span")
	if view.route_surface.active_bridge_spans.size() == 1:
		var span: Dictionary = view.route_surface.active_bridge_spans[0]
		check(int(span.lane) == 0 and absf(float(span.from[0]) - 0.0) < 1.5 and absf(float(span.to[0]) - 257.0) < 1.5
			and absf(float(span.from[1]) - 200.0) < 1.5, "G200 bridge span matches water crossing (0,200)-(257,200)")
	check(b200.route.wetland_cells.is_empty(), "G200 bridge over water does not add wetland slowdown")
	check(app.model.facility_position(0) == Vector2(60 + 56 * 8, 88 + 56 * 2), "G200 facility (8,2) unchanged")

	# 3. G250 -> s74_snow
	var b250 := await enter_level("G250")
	check(b250.map == "M02" and view.route_surface.surface_id == "M02", "G250 keeps map ID M02")
	check(view.route_surface.visual_theme_id == "s74_snow", "G250 activates s74_snow visual theme")
	check(view.scene_key.ends_with("|s74_snow|M02"), "G250 scene_key includes visual theme and map")
	check_sprite_alignment(38, "s74_snow")
	check(view.route_surface.active_bridge_spans.is_empty(), "G250 has no bridge spans")
	check(app.model.facility_position(0) == Vector2(60 + 56 * 5, 88 + 56 * 1)
		and app.model.facility_position(1) == Vector2(60 + 56 * 7, 88 + 56 * 6),
		"G250 facilities (5,1) and (7,6) unchanged")
	var terrace_nodes: Array = view.decor_nodes.filter(func(n): return str(n.get_meta("alias", "")) == "s74_snow_sprite_013")
	check(terrace_nodes.size() == 1 and terrace_nodes[0].material is ShaderMaterial
		and terrace_nodes[0].get_parent() == view.scenery_under_layer,
		"G250 warm spring terrace renders behind pads/units with local fade at (9,2)")

	# 4. Non-whitelisted levels sharing map M02 must NOT inherit sample terrain, bridges, or sample sprites
	var region_on := bool(vcfg.get("region_rollout", false))
	for other_id in ["G031", "G199", "G201", "G249", "G251"]:
		var bo := await enter_level(other_id)
		var is_m02: bool = bo.map == "M02"
		check(view.route_surface.active_bridge_spans.is_empty(), other_id + " has no s74 bridge spans")
		check(not view.route_surface.uses_terrain_sprites, other_id + " has no sample terrain overlay")
		if region_on:
			check(view.route_surface.visual_theme_id.ends_with("_region"), other_id + " uses clean region theme under Batch C")
		else:
			check(view.route_surface.visual_theme_id.is_empty(), other_id + " has no s74 visual theme")
			check(view.scenery_under_layer.get_child_count() == 0, other_id + " has 0 s74 sample sprites")
			if is_m02:
				check(view.route_surface.theme == SceneTheme.theme("M02"), other_id + " uses clean M02 theme")

	# 5. Same-map round-trip switching G200 -> G250 -> G031 -> G200 -> G250
	await enter_level("G200")
	check(view.route_surface.visual_theme_id == "s74_forest" and view.decor_nodes.size() == 66 and view.route_surface.active_bridge_spans.size() == 1,
		"Round-trip back to G200 restores s74_forest cleanly")
	await enter_level("G250")
	check(view.route_surface.visual_theme_id == "s74_snow" and view.decor_nodes.size() == 38 and view.route_surface.active_bridge_spans.is_empty(),
		"Round-trip back to G250 restores s74_snow cleanly")
	await enter_level("G031")
	if region_on:
		check(view.route_surface.visual_theme_id == "s74_spring_region" and not view.route_surface.uses_terrain_sprites,
			"Round-trip to G031 switches cleanly to s74_spring_region")
	else:
		check(view.route_surface.visual_theme_id.is_empty() and view.scenery_under_layer.get_child_count() == 0,
			"Round-trip to G031 clears s74 state cleanly")

	# 6. Fallback tests: variant mismatch, altered route, editor preview, missing asset, disabled whitelist
	await enter_level("G200")
	var mutated_variant: Dictionary = app.model.state.battle.duplicate(true)
	mutated_variant.route.variant = "B"
	var mv_theme := SceneTheme.resolve_battle_theme(app.model, mutated_variant, app.art)
	check(str(mv_theme.get("visual_id", "")) != "s74_forest" and mv_theme.get("sample_sprites", []).is_empty(),
		"Variant mismatch drops curated s74_forest sample layout")

	var mutated_path: Dictionary = app.model.state.battle.duplicate(true)
	mutated_path.route.paths[0][1] = [5, 2]
	var mp_theme := SceneTheme.resolve_battle_theme(app.model, mutated_path, app.art)
	check(str(mp_theme.get("visual_id", "")) != "s74_forest" and mp_theme.get("sample_sprites", []).is_empty(),
		"Altered path drops curated s74_forest sample layout")

	var editor_battle: Dictionary = app.model.state.battle.duplicate(true)
	editor_battle.editor_preview = true
	check(SceneTheme.resolve_battle_theme(app.model, editor_battle, app.art) == SceneTheme.theme("M02"),
		"Editor preview falls back to M02")

	# Missing key texture fallback
	var saved_ground: String = app.art.config.textures["s74_forest_ground"]
	app.art.config.textures.erase("s74_forest_ground")
	check(SceneTheme.resolve_battle_theme(app.model, app.model.state.battle, app.art) == SceneTheme.theme("M02"),
		"Missing key texture falls back cleanly to M02")
	app.art.config.textures["s74_forest_ground"] = saved_ground

	# Whitelist + rollout rollback without modifying levels or saves
	var saved_wl: Array = SceneTheme._visual_data["whitelist"].duplicate()
	var saved_rr: bool = bool(SceneTheme._visual_data.get("region_rollout", false))
	SceneTheme._visual_data["whitelist"] = []
	SceneTheme._visual_data["region_rollout"] = false
	check(SceneTheme.resolve_battle_theme(app.model, app.model.state.battle, app.art) == SceneTheme.theme("M02"),
		"Closing whitelist & region rollout immediately reverts G200 to M02")
	SceneTheme._visual_data["whitelist"] = saved_wl
	SceneTheme._visual_data["region_rollout"] = saved_rr

	# Non-official level (S7M10 sample) fallback
	check(app.model.start_campaign_sample("S7M10"), "Can enter S7M10 sample")
	app.main_view.sync_scene()
	check(view.route_surface.visual_theme_id.is_empty() and view.scenery_under_layer.get_child_count() == 0,
		"Non-official sample S7M10 falls back to original map theme")

	# Restore cleared profile after sample preview before testing official G200 save/reload
	app.model.state.profile.cleared = all_ids.slice(0, all_ids.find("G252"))
	app.model.state.profile.campaign_recruits = ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]

	# 7. Save/reload persistence: zero visual keys leaked into save JSON
	await enter_level("G200")
	check(app.flush_save() and app.store.save(app.model.state), "Save G200 battle state cleanly")
	var raw_save := FileAccess.get_file_as_string(app.store.folder + "/save.json")
	check(not raw_save.contains("s74_"), "Save JSON contains zero s74 visual keys")
	var loaded: Variant = app.store.load_state()
	check(loaded is Dictionary, "Saved G200 reloads cleanly")
	if loaded is Dictionary:
		app.model.state = loaded
		app.main_view.rebuild()
		await process_frame
		check(app.main_view.route_surface.visual_theme_id == "s74_forest"
			and app.main_view.route_surface.surface_id == "M02"
			and app.main_view.route_surface.active_bridge_spans.size() == 1,
			"Reloaded G200 restores s74_forest and bridge automatically")

	# 8. Bridge span disabled if route doesn't match span endpoints
	var fake_route: Dictionary = app.model.state.battle.route.duplicate(true)
	fake_route.lanes = [[[60, 424], [844, 424]]]
	view.route_surface.setup(fake_route, "M02", app.art, SceneTheme.visual_spec_for_level("G200"))
	check(view.route_surface.active_bridge_spans.is_empty(),
		"Bridge span auto-disabled when lane geometry does not align with water crossing")

	var report := {"assertions": assertions, "failures": failures, "details": details}
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	app.audio.stop_all()
	app.flush_save()
	quit(0 if failures.is_empty() else 1)
