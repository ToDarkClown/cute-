extends SceneTree
## Headless contract verification for S7-4 Batch B (G050/G100/G150/G300 + Batch A G200/G250).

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
		push_error("S7-4B TEST FAIL: " + description)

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
	var sample_nodes: Array = view.decor_nodes.filter(func(n): return n.get_meta("s74_sample",false))
	check(sample_nodes.size() == expected_count and specs.size() == expected_count,
		"%s exact sample sprite count (%d == %d)" % [theme_id, sample_nodes.size(), expected_count])
	var max_err := 0.0
	var stripped_count := 0
	for i in range(mini(sample_nodes.size(), specs.size())):
		var sprite := sample_nodes[i] as Sprite2D
		var row: Dictionary = specs[i]
		if sprite == null:
			check(false, "%s decor %d is Sprite2D" % [theme_id, i])
			continue
		var actual_tl := sprite.position + sprite.offset * sprite.scale
		var exp_arr: Array = row.get("top_left_board_px", [0.0, 0.0])
		var exp_tl := Vector2(float(exp_arr[0]), float(exp_arr[1]))
		# Summer helper sprites are audited by s7_4_summer_vista_test.
		if not (sprite.has_meta("summer_willow") or sprite.has_meta("summer_ground_omitted")
				or sprite.has_meta("summer_ground_module_from")):
			max_err = maxf(max_err, actual_tl.distance_to(exp_tl))
		if sprite.get_parent() != view.scenery_under_layer:
			check(false, "%s sprite %s lives in scenery_under_layer" % [theme_id, str(row.get("asset_id", ""))])
		if sprite.material is ShaderMaterial and bool(sprite.material.get_shader_parameter("strip_buried_black")):
			stripped_count += 1
	check(max_err < 0.05, "%s single-pivot alignment max_err=%.4f < 0.05" % [theme_id, max_err])
	check(stripped_count == expected_count, "%s all sprites have strip_buried_black shader active (%d/%d)" % [theme_id, stripped_count, expected_count])
	details[theme_id + "_max_pivot_err"] = max_err

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		push_error("Pass report path and --test-user.")
		quit(2)
		return
	var report_path := args[0]

	# 1. Original map theme table & Batch B whitelist contract
	check(SceneTheme.ids() == ["M01", "M02", "M03"], "SceneTheme.ids() stays strictly M01/M02/M03")
	for vid in ["s74_spring", "s74_summer", "s74_autumn", "s74_forest", "s74_snow", "s74_ancient"]:
		check(not SceneTheme.registered(vid), vid + " is NOT registered as a gameplay map ID")
	var vcfg := SceneTheme.visual_data()
	check(str(vcfg.get("batch", "")) in ["B", "C"], "Visual config batch is B or C")
	check(vcfg.get("whitelist", []) == ["G050", "G100", "G150", "G200", "G250", "G300"],
		"Sample whitelist contains strictly the 6 sample levels")

	app = AppScene.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	app.model.state.settings.reduced_motion = true

	var all_ids: Array = app.model.campaign.ids()
	app.model.state.profile.cleared = all_ids.duplicate()
	app.model.state.profile.campaign_recruits = ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]

	var view: Control = app.main_view

	# 2. G050 -> s74_spring (M02)
	var b050 := await enter_level("G050")
	check(b050.map == "M02" and view.route_surface.surface_id == "M02", "G050 keeps map ID M02")
	check(view.route_surface.visual_theme_id == "s74_spring", "G050 activates s74_spring")
	check(view.scene_key.ends_with("|s74_spring|M02"), "G050 scene_key includes visual theme and M02")
	check(view.route_surface.uses_terrain_sprites and view.route_surface.terrain_sprite.visible, "G050 uses shader terrain overlay sprite")
	check(view.route_surface.active_bridge_spans.is_empty(), "G050 has no bridge spans")
	check(app.model.facility_position(0) == Vector2(60 + 56 * 8, 88 + 56 * 2), "G050 facility (8,2) unchanged")
	check_sprite_alignment(40, "s74_spring")

	# 3. G100 -> s74_summer (M02, dual visual bridges)
	var b100 := await enter_level("G100")
	check(b100.map == "M02" and view.route_surface.surface_id == "M02", "G100 keeps map ID M02")
	check(view.route_surface.visual_theme_id == "s74_summer", "G100 activates s74_summer")
	check(view.scene_key.ends_with("|s74_summer|M02|G100"), "G100 scene_key includes visual theme and M02")
	check(view.route_surface.uses_terrain_sprites, "G100 uses shader terrain overlay sprite")
	check(view.route_surface.active_bridge_spans.size() == 2, "G100 activates exactly 2 verified bridge spans")
	if view.route_surface.active_bridge_spans.size() == 2:
		var s0: Dictionary = view.route_surface.active_bridge_spans[0]
		var s1: Dictionary = view.route_surface.active_bridge_spans[1]
		check(int(s0.lane) == 0 and absf(float(s0.from[0]) - 109.8) < 2.0 and absf(float(s0.to[0]) - 209.9) < 2.0 and absf(float(s0.from[1]) - 144.0) < 1.5,
			"G100 top bridge span aligns with lane 0 stream crossing (109.8..209.9, y=144)")
		check(int(s1.lane) == 1 and absf(float(s1.from[0]) - 119.2) < 2.0 and absf(float(s1.to[0]) - 240.5) < 2.0 and absf(float(s1.from[1]) - 424.0) < 1.5,
			"G100 bottom bridge span aligns with lane 1 stream crossing (119.2..240.5, y=424)")
	check(view.route_surface.bridge_posts.size() == 12, "G100 symmetrical bridge rails have 6 post pairs (12 posts)")
	check(b100.route.wetland_cells.is_empty(), "G100 visual bridges do not add wetland slowdown")
	check(app.model.facility_position(0) == Vector2(60 + 56 * 5, 88 + 56 * 1)
		and app.model.facility_position(1) == Vector2(60 + 56 * 7, 88 + 56 * 6),
		"G100 facilities (5,1) and (7,6) unchanged")
	check_sprite_alignment(57, "s74_summer")

	# 4. G150 -> s74_autumn (M01, wetland + highground pad 3 = (9,5) furrow clearance check)
	var b150 := await enter_level("G150")
	check(b150.map == "M01" and view.route_surface.surface_id == "M01", "G150 keeps map ID M01")
	check(view.route_surface.visual_theme_id == "s74_autumn", "G150 activates s74_autumn")
	check(view.scene_key.ends_with("|s74_autumn|M01|G150"), "G150 scene_key includes visual theme and M01")
	check(view.route_surface.uses_terrain_sprites and bool(view.route_surface.terrain_material.get_shader_parameter("strip_buried_black")),
		"G150 strips underground black artifacts on autumn/terrain.png")
	check(b150.route.wetland_cells == [[10, 4]], "G150 preserves wetland cell [10,4]")
	check(int(b150.route.highground_pad) == 3, "G150 preserves highground pad 3 ([9,5])")
	check(app.model.pad_position(3) == Vector2(564, 368), "G150 pad 3 sits at (564,368)")
	check(app.model.facility_position(0) == Vector2(60 + 56 * 8, 88 + 56 * 0)
		and app.model.facility_position(1) == Vector2(60 + 56 * 6, 88 + 56 * 3)
		and app.model.facility_position(2) == Vector2(60 + 56 * 8, 88 + 56 * 7),
		"G150 facilities (8,0)/(6,3)/(8,7) unchanged")
	check_sprite_alignment(22, "s74_autumn")
	var furrow_nodes: Array = view.decor_nodes.filter(func(n): return str(n.get_meta("alias", "")) == "s74_autumn_sprite_028")
	check(furrow_nodes.size() == 1 and furrow_nodes[0].get_parent() == view.scenery_under_layer
		and furrow_nodes[0].material is ShaderMaterial
		and furrow_nodes[0].material.get_shader_parameter("pad_center") == Vector2(564, 368),
		"G150 furrow sprite 028 renders under pad (9,5) with local fade mask at (564,368)")
	check(view.scenery_under_clip.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"G150 scenery_under_clip never intercepts clicks")
	# Interactive placement verification on pad 3 (9,5)
	app.model.state.battle.food = 999
	check(view.select_recruit("longneck"), "Can select longneck in G150 prep")
	view.drop_actor("longneck", view.nearest_pad(Vector2(564, 368)))
	await process_frame
	var pad3_guards: Array = app.model.state.battle.guardians.filter(func(g): return int(g.pad) == 3)
	check(pad3_guards.size() == 1 and str(pad3_guards[0].actor) == "longneck",
		"G150 pad 3 (9,5) accepts unobstructed guardian deployment above furrow sprite 028")

	# 5. G300 -> s74_ancient (M01, no hero_stone_gate_reference)
	var b300 := await enter_level("G300")
	check(b300.map == "M01" and view.route_surface.surface_id == "M01", "G300 keeps map ID M01")
	check(view.route_surface.visual_theme_id == "s74_ancient", "G300 activates s74_ancient")
	check(view.scene_key.ends_with("|s74_ancient|M01"), "G300 scene_key includes visual theme and M01")
	check(b300.route.wetland_cells == [[10, 4]], "G300 preserves wetland cell [10,4]")
	check(not app.art.config.textures.has("hero_stone_gate_reference")
		and not app.art.config.textures.has("s74_ancient_hero_stone_gate_reference"),
		"hero_stone_gate_reference is NOT imported into art_library")
	check_sprite_alignment(20, "s74_ancient")

	# 6. Verify Batch A levels remain intact alongside Batch B
	await enter_level("G200")
	check(view.route_surface.visual_theme_id == "s74_forest" and view.decor_nodes.size() == 66 and view.route_surface.active_bridge_spans.size() == 1,
		"Batch A G200 stays intact with Batch B enabled")
	await enter_level("G250")
	check(view.route_surface.visual_theme_id == "s74_snow" and view.decor_nodes.size() == 38,
		"Batch A G250 stays intact with Batch B enabled")

	# 7. Non-whitelisted M01 and M02 neighbors never inherit sample terrain, bridges, or sample sprites
	var region_on := bool(vcfg.get("region_rollout", false))
	for other_id in ["G001", "G031", "G049", "G051", "G099", "G101", "G149", "G151", "G299"]:
		var bo := await enter_level(other_id)
		check(view.route_surface.active_bridge_spans.is_empty(), other_id + " has no s74 bridge spans")
		check(not view.route_surface.uses_terrain_sprites, other_id + " disables sample terrain overlay sprites")
		if region_on:
			check(view.route_surface.visual_theme_id.ends_with("_region"), other_id + " resolves to its region theme")
		else:
			check(view.route_surface.visual_theme_id.is_empty(), other_id + " has no s74 visual theme")
			check(view.scenery_under_layer.get_child_count() == 0, other_id + " has 0 s74 sprites")
			check(view.route_surface.theme == SceneTheme.theme(str(bo.map)), other_id + " uses clean legacy theme " + str(bo.map))

	# 8. Cross-theme round-trip switching without leaks
	for seq in [
		{"id": "G050", "vid": "s74_spring", "n": 40, "br": 0},
		{"id": "G100", "vid": "s74_summer", "n": 57, "br": 2},
		{"id": "G150", "vid": "s74_autumn", "n": 22, "br": 0},
		{"id": "G300", "vid": "s74_ancient", "n": 20, "br": 0},
		{"id": "G150", "vid": "s74_autumn", "n": 22, "br": 0},
		{"id": "G100", "vid": "s74_summer", "n": 57, "br": 2},
	]:
		await enter_level(str(seq.id))
		check(view.route_surface.visual_theme_id == str(seq.vid)
			and view.decor_nodes.filter(func(node): return node.get_meta("s74_sample",false)).size() == int(seq.n)
			and view.route_surface.active_bridge_spans.size() == int(seq.br),
			"Round-trip switch to %s cleanly yields vid='%s' sprites=%d bridges=%d" % [seq.id, seq.vid, seq.n, seq.br])

	# 9. Fallback guards on M01 (G150) and M02 (G100)
	await enter_level("G150")
	var bad_var: Dictionary = app.model.state.battle.duplicate(true)
	bad_var.route.variant = "B"
	var bv_theme := SceneTheme.resolve_battle_theme(app.model, bad_var, app.art)
	check(str(bv_theme.get("visual_id", "")) != "s74_autumn" and bv_theme.get("sample_sprites", []).is_empty(),
		"G150 variant mismatch drops curated sample layout")
	var bad_path: Dictionary = app.model.state.battle.duplicate(true)
	bad_path.route.paths[0][1] = [4, 1]
	var bp_theme := SceneTheme.resolve_battle_theme(app.model, bad_path, app.art)
	check(str(bp_theme.get("visual_id", "")) != "s74_autumn" and bp_theme.get("sample_sprites", []).is_empty(),
		"G150 altered path drops curated sample layout")
	var editor_b: Dictionary = app.model.state.battle.duplicate(true)
	editor_b.editor_preview = true
	check(SceneTheme.resolve_battle_theme(app.model, editor_b, app.art) == SceneTheme.theme("M01"),
		"G150 editor preview falls back to M01")
	var saved_tex: String = app.art.config.textures["s74_autumn_ground"]
	app.art.config.textures.erase("s74_autumn_ground")
	check(SceneTheme.resolve_battle_theme(app.model, app.model.state.battle, app.art) == SceneTheme.theme("M01"),
		"G150 missing ground texture falls back cleanly to M01")
	app.art.config.textures["s74_autumn_ground"] = saved_tex

	# G100 dual bridge auto-disable when lanes do not align
	await enter_level("G100")
	var fake_route: Dictionary = app.model.state.battle.route.duplicate(true)
	fake_route.lanes = [[[60, 256], [844, 256]]]
	view.route_surface.setup(fake_route, "M02", app.art, SceneTheme.visual_spec_for_level("G100"))
	check(view.route_surface.active_bridge_spans.is_empty(),
		"G100 dual bridges auto-disable when route geometry mismatches")

	# 10. Save/reload persistence on G150 (M01) and G100 (M02)
	for save_lv in [{"id": "G150", "vid": "s74_autumn", "map": "M01", "br": 0}, {"id": "G100", "vid": "s74_summer", "map": "M02", "br": 2}]:
		await enter_level(str(save_lv.id))
		check(app.flush_save() and app.store.save(app.model.state), "Save " + str(save_lv.id) + " cleanly")
		var raw_save := FileAccess.get_file_as_string(app.store.folder + "/save.json")
		check(not raw_save.contains("s74_"), str(save_lv.id) + " save JSON contains zero s74 visual keys")
		var loaded: Variant = app.store.load_state()
		check(loaded is Dictionary, str(save_lv.id) + " reloads cleanly")
		if loaded is Dictionary:
			app.model.state = loaded
			app.main_view.rebuild()
			await process_frame
			check(app.main_view.route_surface.visual_theme_id == str(save_lv.vid)
				and app.main_view.route_surface.surface_id == str(save_lv.map)
				and app.main_view.route_surface.active_bridge_spans.size() == int(save_lv.br),
				"Reloaded " + str(save_lv.id) + " restores " + str(save_lv.vid) + " cleanly")

	# 11. Instant rollback via whitelist=[] and region_rollout=false
	var saved_wl: Array = SceneTheme._visual_data["whitelist"].duplicate()
	var saved_rr: bool = bool(SceneTheme._visual_data.get("region_rollout", false))
	SceneTheme._visual_data["whitelist"] = []
	SceneTheme._visual_data["region_rollout"] = false
	for rb in [{"id": "G050", "m": "M02"}, {"id": "G100", "m": "M02"}, {"id": "G150", "m": "M01"}, {"id": "G300", "m": "M01"}]:
		await enter_level(str(rb.id))
		check(app.main_view.route_surface.visual_theme_id.is_empty()
			and app.main_view.route_surface.surface_id == str(rb.m)
			and app.main_view.scenery_under_layer.get_child_count() == 0,
			"Closing whitelist & region rollout reverts " + str(rb.id) + " immediately to " + str(rb.m))
	SceneTheme._visual_data["whitelist"] = saved_wl
	SceneTheme._visual_data["region_rollout"] = saved_rr

	var report := {"assertions": assertions, "failures": failures, "details": details}
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	app.audio.stop_all()
	app.flush_save()
	quit(0 if failures.is_empty() else 1)
