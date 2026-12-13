extends SceneTree
## Headless contract verification for S7-4 Batch C (Global 6-region / 300-level rollout + G150 declutter).

const AppScene = preload("res://scenes/garden_guard/app.tscn")
const SceneTheme = preload("res://scripts/garden_guard/s5_scene_theme.gd")

const EXPECTED_REGION_THEME := {
	"region-01": "s74_spring_region",
	"region-02": "s74_summer_region",
	"region-03": "s74_autumn_region",
	"region-04": "s74_forest_region",
	"region-05": "s74_snow_region",
	"region-06": "s74_ancient_region",
}

const SAMPLE_LEVEL_THEME := {
	"G050": "s74_spring",
	"G100": "s74_summer",
	"G150": "s74_autumn",
	"G200": "s74_forest",
	"G250": "s74_snow",
	"G300": "s74_ancient",
}

const AUDIT_LEVELS := [
	"G001", "G005", "G009", "G015",
	"G051", "G057", "G059",
	"G101", "G111", "G112",
	"G151", "G152", "G162",
	"G201", "G206", "G211",
	"G251", "G252", "G261",
]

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
		push_error("S7-4C TEST FAIL: " + description)

func enter_level(level_id: String) -> Dictionary:
	app.close_modal()
	app.new_mission(false, level_id)
	app.close_modal()
	await process_frame
	await process_frame
	return app.model.state.battle

func rect_point_dist(rect: Rect2, pt: Vector2) -> float:
	var cx := clampf(pt.x, rect.position.x, rect.end.x)
	var cy := clampf(pt.y, rect.position.y, rect.end.y)
	return Vector2(cx - pt.x, cy - pt.y).length()

func audit_region_level_clearance(level_id: String) -> void:
	var b := await enter_level(level_id)
	var view: Control = app.main_view
	var region_id := SceneTheme.region_for_level(app.model.campaign, level_id)
	var expected_vid := str(EXPECTED_REGION_THEME[region_id])
	check(view.route_surface.visual_theme_id == expected_vid,
		"%s resolves to %s (got '%s')" % [level_id, expected_vid, view.route_surface.visual_theme_id])
	check(not view.route_surface.uses_terrain_sprites, level_id + " does not reuse sample terrain.png")
	if level_id == "G001":
		check(bool(view.route_surface.theme.get("opening_vista_active", false)), "G001 loads the authored opening vista")
		check(view.route_surface.theme.ground.get("terrain", "") == "s74_g001_intro_terrain", "G001 uses its own terrain overlay")
		check(view.decor_nodes.any(func(n): return n.get_meta("alias", "") == "s74_g001_intro_windmill"), "G001 windmill instance is present")
	else:
		check(not bool(view.route_surface.theme.get("opening_vista_active", false)), level_id + " does not inherit G001 scenery")
	check(view.route_surface.active_bridge_spans.is_empty(), level_id + " does not reuse sample bridges")
	var count: int = view.decor_nodes.size()
	check(count >= 4 and count <= 15, "%s restrained prop count (%d in [4..15])" % [level_id, count])

	var pads: Array = app.model.map_data().pads
	var facilities: Array[Vector2] = []
	if app.model.facilities_open():
		for slot in range(b.route.paths.size()):
			facilities.append(app.model.facility_position(slot))
	var wetlands: Array[Vector2] = []
	for cell in b.route.get("wetland_cells", []):
		wetlands.append(Vector2(60.0 + 56.0 * float(cell[0]), 88.0 + 56.0 * float(cell[1])))
	var entries: Array[Vector2] = []
	for lane in range(b.route.lanes.size()):
		entries.append(Vector2(float(b.route.lanes[lane][0][0]), float(b.route.lanes[lane][0][1])))

	var rects: Array[Rect2] = []
	var road_viol := 0
	var pad_viol := 0
	var fac_viol := 0
	var wet_viol := 0
	var ent_viol := 0
	var goal_viol := 0
	var prop_overlap := 0

	for node in view.decor_nodes:
		var sp := node as Sprite2D
		if sp == null or sp.get_parent() != view.scenery_under_layer:
			check(false, level_id + " prop lives in scenery_under_layer")
			continue
		var r: Rect2 = sp.get_meta("board_rect", Rect2())
		if r.size.x <= 0.0:
			check(false, level_id + " prop carries board_rect metadata")
			continue
		for q in view.road_samples:
			if rect_point_dist(r, q) < 32.5:
				road_viol += 1
				break
		for pad in pads:
			if rect_point_dist(r, Vector2(float(pad[0]), float(pad[1]))) < 29.5:
				pad_viol += 1
				break
		for fac in facilities:
			if rect_point_dist(r, fac) < 35.5:
				fac_viol += 1
				break
		for wet in wetlands:
			if rect_point_dist(r, wet) < 33.5:
				wet_viol += 1
				break
		for ent in entries:
			if rect_point_dist(r, ent) < 51.5:
				ent_viol += 1
				break
		if b.goal.kind == "dual":
			for lane in range(2):
				var gp: Vector2 = app.model.enemy_position({"lane": lane, "distance": app.model.path_length(lane)})
				if rect_point_dist(r, gp) < 65.5:
					goal_viol += 1
					break
		elif view.structure_rect.size.x > 0.0 and r.intersects(view.structure_rect):
			goal_viol += 1
		for prev in rects:
			if r.intersects(prev):
				prop_overlap += 1
				break
		rects.append(r)

	check(road_viol == 0 and pad_viol == 0 and fac_viol == 0 and wet_viol == 0 and ent_viol == 0 and goal_viol == 0 and prop_overlap == 0,
		"%s full-bbox clearance (road=%d pad=%d fac=%d wet=%d ent=%d goal=%d prop=%d)" % [
			level_id, road_viol, pad_viol, fac_viol, wet_viol, ent_viol, goal_viol, prop_overlap])
	details[level_id] = {"vid": expected_vid, "map": str(b.map), "goal": str(b.goal.kind), "props": count}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		push_error("Pass report path and --test-user.")
		quit(2)
		return
	var report_path := args[0]

	# 1. Registry & config contract
	check(SceneTheme.ids() == ["M01", "M02", "M03"], "SceneTheme.ids() keeps strictly M01/M02/M03")
	var vcfg := SceneTheme.visual_data()
	check(str(vcfg.get("batch", "")) == "C" and bool(vcfg.get("region_rollout", false)),
		"Visual config enables Batch C global region rollout")
	for tid in vcfg.get("themes", {}).keys():
		check(not SceneTheme.registered(tid), str(tid) + " is NOT registered as a gameplay map ID")

	app = AppScene.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	app.model.state.settings.reduced_motion = true

	var all_ids: Array = app.model.campaign.ids()
	app.model.state.profile.cleared = all_ids.duplicate()
	app.model.state.profile.campaign_recruits = ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]
	check(all_ids.size() == 300, "Official campaign has 300 levels")

	# 2. Verify theme resolution across ALL 300 official campaign levels
	var resolved_counts: Dictionary = {}
	var bad_levels: Array[String] = []
	for level_id in all_ids:
		var reg := SceneTheme.region_for_level(app.model.campaign, str(level_id))
		var lv: Dictionary = app.model.campaign.level(level_id)
		var fake_battle := {
			"level": level_id,
			"map": str(lv.get("map", "M01")),
			"goal": {"kind": str(lv.get("goal", {}).get("kind", "survive") if lv.get("goal") is Dictionary else lv.get("goal", "survive"))},
			"route": {
				"variant": "A",
				"paths": [],
				"pads": [],
				"wetland_cells": [],
			},
		}
		# For sample levels, enter_level verifies exact route match; for non-sample levels resolve_battle_theme checks region_map directly
		if SAMPLE_LEVEL_THEME.has(level_id):
			continue
		var th := SceneTheme.resolve_battle_theme(app.model, fake_battle, app.art)
		var vid := str(th.get("visual_id", ""))
		var exp := str(EXPECTED_REGION_THEME.get(reg, ""))
		if vid != exp or not str(th.get("ground", {}).get("terrain", "")).is_empty() or not th.get("road", {}).get("bridge_spans_visual_only", []).is_empty():
			bad_levels.append("%s(%s->%s)" % [level_id, reg, vid])
		resolved_counts[vid] = int(resolved_counts.get(vid, 0)) + 1
	check(bad_levels.is_empty(), "All 294 non-sample official levels resolve cleanly to their region theme without sample terrain/bridges: " + str(bad_levels))
	details["region_level_counts"] = resolved_counts

	# 3. Verify excluded water/reference props are NOT imported
	for forbidden in ["s74_ancient_hero_stone_gate_reference", "s74_summer_hero_watermill", "s74_summer_hero_lotus_leaf", "s74_forest_hero_forest_lily"]:
		check(not app.art.config.textures.has(forbidden), forbidden + " is NOT imported into art_library")

	# 4. Verify G150 decluttered layout (16 sprites, 028 clear of both roads, pad 3 deploys cleanly)
	await enter_level("G150")
	var view: Control = app.main_view
	check(view.route_surface.visual_theme_id == "s74_autumn", "G150 keeps curated s74_autumn sample theme")
	check(view.decor_nodes.size() == 16, "G150 decluttered to 16 balanced sprites (got %d)" % view.decor_nodes.size())
	var f028: Array = view.decor_nodes.filter(func(n): return str(n.get_meta("alias", "")) == "s74_autumn_sprite_028")
	check(f028.size() == 1, "G150 retains tidied s74_autumn_sprite_028")
	if f028.size() == 1:
		var sp28 := f028[0] as Sprite2D
		var tl28 := sp28.position + sp28.offset * sp28.scale
		var sz28 := sp28.texture.get_size() * sp28.scale
		check(tl28.x >= 424.0 and tl28.x + sz28.x <= 590.0,
			"G150 sprite 028 stays clear of both vertical roads (x=%.1f..%.1f)" % [tl28.x, tl28.x + sz28.x])

	# 5. Live enter & full-bbox clearance audit on 19 diverse non-sample levels across all 6 regions
	for lid in AUDIT_LEVELS:
		await audit_region_level_clearance(lid)

	# 6. Save/reload persistence on non-sample region levels (G001, G112, G252)
	for save_case in [{"id": "G001", "vid": "s74_spring_region"}, {"id": "G112", "vid": "s74_autumn_region"}, {"id": "G252", "vid": "s74_ancient_region"}]:
		await enter_level(str(save_case.id))
		check(app.flush_save() and app.store.save(app.model.state), "Save " + str(save_case.id) + " cleanly")
		var raw := FileAccess.get_file_as_string(app.store.folder + "/save.json")
		check(not raw.contains("s74_"), str(save_case.id) + " save JSON leaks zero s74 keys")
		var loaded: Variant = app.store.load_state()
		check(loaded is Dictionary, str(save_case.id) + " reloads cleanly")
		if loaded is Dictionary:
			app.model.state = loaded
			app.main_view.rebuild()
			await process_frame
			check(app.main_view.route_surface.visual_theme_id == str(save_case.vid),
				"Reloaded " + str(save_case.id) + " restores " + str(save_case.vid))

	# 7. Missing prop texture fallback on region theme -> clean legacy map fallback
	await enter_level("G001")
	var saved_hero: String = app.art.config.textures["s74_spring_hero_pear_blossom"]
	app.art.config.textures.erase("s74_spring_hero_pear_blossom")
	check(SceneTheme.resolve_battle_theme(app.model, app.model.state.battle, app.art) == SceneTheme.theme("M01"),
		"Missing region prop texture reverts G001 cleanly to legacy M01")
	app.art.config.textures["s74_spring_hero_pear_blossom"] = saved_hero

	# 8. Two-tier rollback: region_rollout=false reverts non-sample levels while keeping 6 samples
	var saved_rr: bool = bool(SceneTheme._visual_data.get("region_rollout", false))
	SceneTheme._visual_data["region_rollout"] = false
	await enter_level("G001")
	check(app.main_view.route_surface.visual_theme_id.is_empty() and app.main_view.route_surface.theme == SceneTheme.theme("M01"),
		"Disabling region_rollout reverts G001 immediately to legacy M01")
	await enter_level("G150")
	check(app.main_view.route_surface.visual_theme_id == "s74_autumn",
		"Disabling region_rollout keeps G150 sample theme active")
	SceneTheme._visual_data["region_rollout"] = saved_rr

	var report := {"assertions": assertions, "failures": failures, "details": details}
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	app.audio.stop_all()
	app.flush_save()
	quit(0 if failures.is_empty() else 1)
