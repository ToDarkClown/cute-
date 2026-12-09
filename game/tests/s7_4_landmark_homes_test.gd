extends SceneTree
## Headless contract & runtime verification for S7-4 six-region landmark granaries (31 skins).

const AppScene = preload("res://scenes/garden_guard/app.tscn")
const SceneTheme = preload("res://scripts/garden_guard/s5_scene_theme.gd")
const LandmarkHomes = preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")

const SAMPLE_DEFAULTS := {
	"G050": {"region": "region-01", "skin": "s74_landmark_home_spring_default"},
	"G100": {"region": "region-02", "skin": "s74_landmark_home_summer_default"},
	"G150": {"region": "region-03", "skin": "s74_landmark_home_autumn_default"},
	"G200": {"region": "region-04", "skin": "s74_landmark_home_forest_default"},
	"G250": {"region": "region-05", "skin": "s74_landmark_home_snow_default"},
	"G300": {"region": "region-06", "skin": "s74_landmark_home_ancient_default"},
}

const REGION_NON_SAMPLES := {
	"G001": {"region": "region-01", "skin": "s74_landmark_home_spring_default"},
	"G051": {"region": "region-02", "skin": "s74_landmark_home_summer_default"},
	"G101": {"region": "region-03", "skin": "s74_landmark_home_autumn_default"},
	"G151": {"region": "region-04", "skin": "s74_landmark_home_forest_default"},
	"G201": {"region": "region-05", "skin": "s74_landmark_home_snow_default"},
	"G251": {"region": "region-06", "skin": "s74_landmark_home_ancient_default"},
}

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
		push_error("S7-4 LANDMARK HOME TEST FAIL: " + description)

func enter_level(level_id: String) -> Dictionary:
	app.close_modal()
	app.new_mission(false, level_id)
	app.close_modal()
	await process_frame
	await process_frame
	return app.model.state.battle

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		push_error("Pass report path and --test-user.")
		quit(2)
		return
	var report_path := args[0]

	# 1. Catalog & pricing invariants
	var cat := LandmarkHomes.catalog()
	var skins: Array = cat.get("skins", [])
	check(skins.size() == 31, "Catalog has exactly 31 landmark home skins")
	var default_skins := skins.filter(func(s): return str(s.get("role", "")) == "default")
	var shop_skins := skins.filter(func(s): return str(s.get("role", "")) == "shop")
	check(default_skins.size() == 6 and shop_skins.size() == 25, "6 defaults + 25 shop skins")
	check(LandmarkHomes.default_skin_id("region-05") == "s74_landmark_home_snow_default",
		"Snow warm terracotta is default for region-05")
	check(LandmarkHomes.skin("s74_landmark_home_snow_aurora_cold").get("role", "") == "shop",
		"Snow cold blue aurora variant is retained as shop skin")

	# Verify null-price guard: null/0/negative price candidates are NEVER listed or treated as 0 gold
	var null_fixture := {
		"regions": cat.get("regions", {}),
		"skins": [
			{"skin_id": "test_null", "region_id": "region-05", "name": "待定", "role": "shop", "available_by_default": false, "price_gold": null},
			{"skin_id": "test_zero", "region_id": "region-05", "name": "零价", "role": "shop", "available_by_default": false, "price_gold": 0},
			{"skin_id": "test_def", "region_id": "region-05", "name": "默认", "role": "default", "available_by_default": true, "price_gold": 8800},
			{"skin_id": "test_ok", "region_id": "region-05", "name": "有效", "role": "shop", "available_by_default": false, "price_gold": 8800},
		],
	}
	var built_fixture := LandmarkHomes.build_shop_items(null_fixture)
	check(built_fixture.size() == 1 and built_fixture[0].id == "test_ok" and built_fixture[0].price == 8800,
		"Null/zero price and default skins are never exposed as buyable shop products")

	app = AppScene.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	app.model.state.settings.reduced_motion = true

	# Verify old deleted granary aliases are gone and all 62 new aliases load cleanly
	check(not app.art.config.textures.has("s5_scene_bld_granary"), "Old s5_scene_bld_granary removed from art_library")
	var shop_items_home: Array = app.model.cosmetic_shop.items.filter(func(i): return "scene_home" in i.targets)
	check(shop_items_home.size() == 25, "Shop exposes exactly 25 scene_home skins (got %d)" % shop_items_home.size())
	check(shop_items_home.all(func(i): return int(i.price) == 8800), "All 25 scene_home shop skins are priced at exact 8800 gold")
	for dskin in default_skins:
		var sid := str(dskin.skin_id)
		check(not app.model.cosmetic_shop.by_id.has(sid), "Default skin %s has no shop product" % sid)
		check(app.art.texture(sid) != null and app.art.texture(sid + "_thumb") != null, "Default textures load: " + sid)
	for sskin in shop_skins:
		var sid := str(sskin.skin_id)
		check(app.art.texture(sid) != null and app.art.texture(sid + "_thumb") != null, "Shop textures load: " + sid)

	var all_ids: Array = app.model.campaign.ids()
	app.model.state.profile.cleared = all_ids.duplicate()
	app.model.state.profile.campaign_recruits = ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]

	# 2. Verify G250 warm <-> cold swap: zero threshold shift + live enemy west-entry HP deduction
	await enter_level("G250")
	var view: Control = app.main_view
	var g250_entry: Vector2 = view._granary_entry()
	check(g250_entry == Vector2(844.0, 256.0), "G250 runtime logic entry is exact (844, 256), got %s" % str(g250_entry))
	var warm_spec: Dictionary = view.active_granary_spec()
	var warm_layout: Dictionary = view.active_granary_layout()
	check(str(warm_spec.get("skin_id", "")) == "s74_landmark_home_snow_default", "G250 defaults to warm terracotta snow granary")
	check(warm_layout.entry == g250_entry and warm_layout.anchor == Vector2(164.0, 410.0) and is_equal_approx(float(warm_layout.scale), 0.245),
		"G250 warm layout binds exact threshold anchor (164, 410) at 0.245 scale")

	# Insufficient funds rejection
	app.model.state.profile.coins = 8799
	var err_short: String = app.model.buy_cosmetic("s74_landmark_home_snow_aurora_cold")
	check(not err_short.is_empty() and app.model.state.profile.coins == 8799 and not ("s74_landmark_home_snow_aurora_cold" in app.model.state.profile.cosmetics.owned),
		"Insufficient gold (8799 < 8800) blocks purchase without deducting coins")

	# Exact 8800 purchase + equip
	app.model.state.profile.coins = 20000
	var err_buy: String = app.model.buy_and_equip_cosmetic("s74_landmark_home_snow_aurora_cold", "scene_home", {"region-05": "s74_landmark_home_snow_aurora_cold"})
	check(err_buy.is_empty() and app.model.state.profile.coins == 11200, "Valid purchase deducts exact 8800 gold once (err=%s, coins=%d)" % [err_buy, app.model.state.profile.coins])
	# Duplicate purchase blocked
	var err_dup: String = app.model.buy_cosmetic("s74_landmark_home_snow_aurora_cold")
	check(not err_dup.is_empty() and app.model.state.profile.coins == 11200, "Duplicate purchase blocked with zero coin deduction")
	await process_frame

	var cold_spec: Dictionary = view.active_granary_spec()
	var cold_layout: Dictionary = view.active_granary_layout()
	check(str(cold_spec.get("skin_id", "")) == "s74_landmark_home_snow_aurora_cold", "G250 switches to equipped cold blue skin")
	check(cold_layout.draw_rect.position == warm_layout.draw_rect.position and cold_layout.draw_rect.size == warm_layout.draw_rect.size,
		"G250 warm <-> cold swap has 0.000 px threshold/rect drift")
	check(cold_layout.visible_rect.end.x < 960.0 and cold_layout.visible_rect.position.y > 0.0 and cold_layout.visible_rect.end.y < 540.0,
		"G250 granary stays cleanly inside 960x540 board bounds")
	var g250_bar: Vector2 = LandmarkHomes.health_bar_center(cold_layout.visible_rect, view.MAP_ORIGIN, view.SCENE_TAG_RECT)
	check(g250_bar.y + 18.0 <= view.MAP_ORIGIN.y + cold_layout.visible_rect.position.y,
		"G250 health bar sits completely above visible roof peak")
	check(g250_bar.x + 59.0 <= view.MAP_ORIGIN.x + 960.0,
		"G250 health bar stays inside right board edge")

	# Live battle west-approach entry & HP deduction on G250
	var b250: Dictionary = app.model.state.battle
	b250.shield = 0
	app.model.place("bigmouth", 0)
	var hp_before: int = int(b250.hp)
	var started: bool = app.model.start_wave()
	check(started, "G250 wave starts cleanly")
	var lane_len: float = app.model.path_length(0)
	var pre_pt: Vector2 = app.model.enemy_position({"lane": 0, "distance": maxf(0.0, lane_len - 20.0)})
	var end_pt: Vector2 = app.model.enemy_position({"lane": 0, "distance": lane_len})
	check(end_pt.x > pre_pt.x and absf(end_pt.y - pre_pt.y) < 0.01, "G250 enemy approaches strictly from west (+X)")
	var leaked := false
	for _step in range(5000):
		app.model.tick()
		if int(app.model.state.battle.hp) < hp_before:
			leaked = true
			break
	check(leaked and int(app.model.state.battle.hp) < hp_before,
		"Live G250 enemies enter at threshold and deduct granary HP normally (hp %d -> %d, phase=%s)" % [hp_before, int(app.model.state.battle.hp), str(app.model.state.battle.phase)])

	# 3. Cross-region independence, fallback, and save/reload persistence
	# Equip a spring skin while keeping snow cold blue equipped
	var err_buy2: String = app.model.buy_and_equip_cosmetic("s74_landmark_home_spring_pear_glass_bloom", "scene_home", {
		"region-05": "s74_landmark_home_snow_aurora_cold",
		"region-01": "s74_landmark_home_spring_pear_glass_bloom",
	})
	check(err_buy2.is_empty() and app.model.state.profile.coins == 2400, "Second region skin buys at 8800 and keeps region-05 equipped")
	# Cross-region invalid slot must be rejected
	var err_cross: String = app.model.cosmetic_shop.apply_outfit(app.model.state.profile, "scene_home", {
		"region-01": "s74_landmark_home_snow_aurora_cold",
	})
	check(not err_cross.is_empty(), "Cannot equip region-05 skin into region-01 slot")

	# Entering G200 (region-04, no equipped skin) falls back cleanly to region-04 default
	await enter_level("G200")
	check(str(view.active_granary_spec().get("skin_id", "")) == "s74_landmark_home_forest_default",
		"G200 (region-04) falls back to region-04 default when region-01 and region-05 have skins equipped")
	# Entering G050 (region-01) uses equipped spring skin
	await enter_level("G050")
	check(str(view.active_granary_spec().get("skin_id", "")) == "s74_landmark_home_spring_pear_glass_bloom",
		"G050 (region-01) renders equipped spring shop skin")

	# Persist and reload from disk
	check(app.flush_save() and app.store.save(app.model.state), "Save profile with multi-region granary skins")
	var reloaded: Variant = app.store.load_state()
	check(reloaded is Dictionary, "Reload multi-region granary save cleanly")
	if reloaded is Dictionary:
		app.model.state = reloaded
		var eq_loaded: Dictionary = app.model.state.profile.cosmetics.equipped.get("scene_home", {})
		check(eq_loaded.get("region-01", "") == "s74_landmark_home_spring_pear_glass_bloom"
			and eq_loaded.get("region-05", "") == "s74_landmark_home_snow_aurora_cold",
			"Both regional granary skins survive disk reload")

	# Restore region-01 and region-05 back to defaults
	check(app.model.cosmetic_shop.apply_outfit(app.model.state.profile, "scene_home", {}).is_empty(), "Restore all regions to default")
	for lid in SAMPLE_DEFAULTS:
		await enter_level(lid)
		var exp_skin: String = SAMPLE_DEFAULTS[lid].skin
		check(str(view.active_granary_spec().get("skin_id", "")) == exp_skin,
			"%s resolves cleanly to regional default %s" % [lid, exp_skin])
	for lid in REGION_NON_SAMPLES:
		await enter_level(lid)
		var exp_skin: String = REGION_NON_SAMPLES[lid].skin
		check(str(view.active_granary_spec().get("skin_id", "")) == exp_skin,
			"Non-sample %s resolves cleanly to regional default %s" % [lid, exp_skin])

	# 4. Audit ALL 300 official levels for region mapping + compiled route approach direction + bounds for all 31 skins
	var non_dual_count := 0
	var dual_count := 0
	var bad_approach: Array[String] = []
	var bad_bounds: Array[String] = []
	var entry_points_seen: Dictionary = {}
	for lid in all_ids:
		var reg := SceneTheme.region_for_level(app.model.campaign, str(lid))
		if reg.is_empty() or not LandmarkHomes.regions().has(reg):
			bad_approach.append(str(lid) + ":no_region")
			continue
		var lv: Dictionary = app.model.campaign.level(str(lid))
		var gk := str(lv.get("goal", {}).get("kind", "survive") if lv.get("goal") is Dictionary else lv.get("goal", "survive"))
		if gk == "dual":
			dual_count += 1
			continue
		non_dual_count += 1
		var recipe: Dictionary = lv.get("recipe", {})
		for v in recipe.get("variants", []):
			var resolved: Dictionary = app.model.Routes.resolve(recipe, str(v.id), false)
			var ends: Dictionary = {}
			for lane in resolved.lanes:
				var a := Vector2(float(lane[-2][0]), float(lane[-2][1]))
				var b := Vector2(float(lane[-1][0]), float(lane[-1][1]))
				ends["%d,%d" % [int(b.x), int(b.y)]] = b
				if not (b.x > a.x and absf(b.y - a.y) < 0.01):
					bad_approach.append("%s/%s:non_west" % [lid, str(v.id)])
			if ends.size() != 1:
				bad_approach.append("%s/%s:multi_end" % [lid, str(v.id)])
			else:
				for k in ends:
					entry_points_seen[k] = ends[k]

	check(non_dual_count == 275 and dual_count == 25, "300 official levels = 275 single-granary + 25 dual-basket")
	check(bad_approach.is_empty(), "All 275 single-granary official levels have compiled west-facing single entry: " + str(bad_approach))

	# Verify EVERY ONE of the 31 skins fits cleanly inside board bounds & health bar clearance at every observed entry point
	for k in entry_points_seen:
		var ep: Vector2 = entry_points_seen[k]
		for s in skins:
			var lay := LandmarkHomes.layout_rect(s, ep)
			var vr: Rect2 = lay.visible_rect
			var bar := LandmarkHomes.health_bar_center(vr, view.MAP_ORIGIN, view.SCENE_TAG_RECT)
			var bar_rect := Rect2(bar + Vector2(-59.0, -18.0), Vector2(118.0, 36.0))
			var vr_view := Rect2(view.MAP_ORIGIN + vr.position, vr.size)
			if vr.position.x < 0.0 or vr.end.x > 960.0 or vr.position.y < 0.0 or vr.end.y > 540.0:
				bad_bounds.append("%s@%s:board_clip" % [str(s.skin_id), k])
			if bar_rect.intersects(vr_view) or bar_rect.intersects(view.SCENE_TAG_RECT) or bar_rect.end.x > view.MAP_ORIGIN.x + 960.0:
				bad_bounds.append("%s@%s:bar_overlap" % [str(s.skin_id), k])
	check(bad_bounds.is_empty(), "All 31 skins clear board bounds, roof peaks, and SCENE_TAG_RECT at every runtime entry: " + str(bad_bounds))

	details = {
		"skins_total": skins.size(),
		"defaults": default_skins.size(),
		"shop_skins": shop_skins.size(),
		"non_dual_levels": non_dual_count,
		"dual_levels": dual_count,
		"entry_points_seen": entry_points_seen.keys(),
		"g250_warm_top_left": [warm_layout.draw_rect.position.x, warm_layout.draw_rect.position.y],
		"g250_cold_top_left": [cold_layout.draw_rect.position.x, cold_layout.draw_rect.position.y],
	}

	var report := {"assertions": assertions, "failures": failures, "details": details}
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	app.audio.stop_all()
	app.flush_save()
	quit(0 if failures.is_empty() else 1)
