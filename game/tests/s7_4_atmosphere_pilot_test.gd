extends SceneTree
## Isolated smoke test; with a real display also captures matched before/after frames.
const AppScene = preload("res://scenes/garden_guard/app.tscn")
const GrowthProfiles = preload("res://scripts/garden_guard/s7_growth_profiles.gd")
const Weather = preload("res://scripts/garden_guard/s7_4_atmosphere_weather.gd")
const Pilot = preload("res://scripts/garden_guard/s7_4_atmosphere_pilot.gd")
const Bounce = preload("res://scripts/garden_guard/s7_4_scenery_bounce.gd")
const Pop = preload("res://scripts/garden_guard/s7_4_scenery_pop.gd")
const AutumnLayer = preload("res://scripts/garden_guard/s7_4_autumn_demo.gd")
const RoamingFlight = preload("res://scripts/garden_guard/s7_4_roaming_flight.gd")
const DragonflyArt = preload("res://scripts/garden_guard/s7_4_dragonfly_art.gd")
var app: Node
var errors: Array[String] = []
var count := 0
var evidence := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		errors.append(label)
		push_error("ATMO PILOT: " + label)

func frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func enter(id: String) -> Node:
	app.paused = true
	app.close_modal()
	app.new_mission(false, id)
	app.close_modal()
	app.clear_notice()
	app.dismiss_resource_floats()
	await frames(4)
	check(str(app.model.state.battle.get("level", "")) == id, "official entry " + id)
	return app.main_view.atmosphere_pilot

func check_prep_motion(pilot: Node, tracks: Array) -> void:
	var battle: Dictionary = app.model.state.battle
	var tick: int = battle.tick
	var was_paused: bool = app.paused
	app.paused = true # Workbench preview opens in paused prep.
	var start: float = pilot.clock
	var origin: Vector2 = tracks[0].position
	for i in 60:
		app.main_view._process(0.05)
	check(pilot.clock > start and tracks[0].position != origin, pilot.mode + " scenery moves before guarding")
	check(battle.phase == "prep" and battle.tick == tick and battle.enemies.is_empty(), "prep remains idle")
	app.paused = was_paused

func shot(name: String) -> Image:
	await frames(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image != null and not image.is_empty() and image.save_png(evidence.path_join(name + ".png")) == OK, "render " + name)
	return image

func compare_frames(pilot: Node, label: String) -> void:
	var mode: String = pilot.mode
	app.main_view.set_process(false)
	app.main_view.ambient.show()
	pilot.hide()
	pilot.shade.hide()
	var before := await shot(label + "_before")
	app.main_view.ambient.hide()
	pilot.show()
	pilot.shade.visible = mode == "forest"
	var after := await shot(label + "_after")
	app.main_view.set_process(true)
	if before == null or after == null or before.is_empty() or after.is_empty():
		return
	# UI stays pixel-identical; only sample an inert part of the rail.
	check(before.get_pixel(1160, 100).is_equal_approx(after.get_pixel(1160, 100)), label + " sidebar is not tinted")
	if mode == "forest":
		var darker := 0
		var visible_pools := 0
		for y in range(138, 575, 11):
			for x in range(42, 884, 13):
				if before.get_pixel(x,y).get_luminance() - after.get_pixel(x,y).get_luminance() > 0.075:
					darker += 1
		for foot: Vector2 in pilot.torches:
			var floor_point := Vector2i(foot + Vector2(27, 90))
			var original := before.get_pixelv(floor_point).get_luminance()
			var lit := after.get_pixelv(floor_point).get_luminance()
			if original < 0.035 or lit > original * 0.53:
				visible_pools += 1
		check(darker > 100, "night mask darkens the actual board")
		check(visible_pools >= 4, "torch feet have locally lit ground")
		print("ATMO_RENDER dark_samples=", darker, " lit_torch_pools=", visible_pools)

func forest_checks(pilot: Node) -> void:
	check(pilot.mode == "forest" and pilot.shade.visible, "forest overlay active")
	check(pilot.torches.size() >= 5 and pilot.torches.size() <= 7, "5 to 7 placed torches")
	check(pilot.flies.size() == 12, "12 off-road fireflies")
	check(pilot.shade.mouse_filter == Control.MOUSE_FILTER_IGNORE and pilot.shade.show_behind_parent,
		"night overlay neither captures input nor covers actors/HUD")
	check(not app.main_view.ambient.visible, "legacy ambient does not double")
	_check_insect_depth(pilot.insect_layer)
	var texture: Texture2D = pilot.night_material.get_shader_parameter("readability")
	var mask := texture.get_image()
	var road_mask := 0.0
	for point: Vector2 in app.main_view.road_samples:
		var pos := Vector2i(point * Vector2(mask.get_size()) / Vector2(960, 540)).clamp(Vector2i.ZERO, mask.get_size() - Vector2i.ONE)
		road_mask = maxf(road_mask, mask.get_pixelv(pos).r)
	check(road_mask > 0.55, "route readability mask is non-empty")
	for i in range(app.model.map_data().pads.size()):
		var p: Vector2 = app.model.pad_position(i)
		var pos := Vector2i(p * Vector2(mask.get_size()) / Vector2(960, 540)).clamp(Vector2i.ZERO, mask.get_size() - Vector2i.ONE)
		check(mask.get_pixelv(pos).r >= 0.66, "readability at actual pad " + str(i))
		for torch: Vector2 in pilot.torches:
			check(torch.distance_to(p) >= 29.0, "torch is clear of pad " + str(i))
	var battle: Dictionary = app.model.state.battle.duplicate(true)
	var t: float = pilot.clock
	pilot.advance(0.3, false, false, false)
	check(is_equal_approx(t, pilot.clock), "pause does not tick")
	pilot.advance(0.3, true, false, false)
	check(is_equal_approx(t + 0.3, pilot.clock), "animated environment ticks when awake")
	pilot.advance(0.3, true, true, true)
	check(is_equal_approx(t + 0.3, pilot.clock), "reduced motion freezes environment")
	check(pilot.shade.visible, "crowded/reduced mode keeps safety lights")
	var lamps: PackedVector4Array = pilot.night_material.get_shader_parameter("lamps")
	var motes: PackedVector4Array = pilot.night_material.get_shader_parameter("motes")
	check(lamps[0].z >= 140.0 and motes[0].z >= 39.0, "larger torch and firefly falloff reaches shader")
	var fly: Vector4 = pilot.flies[0]
	check(pilot.firefly_tracks[0]._speed_scale < 0.8 and pilot._fly_strength(fly, 1.1) >= 0.57,
		"fireflies stay slower and pulse while roaming")
	check(pilot._firefly_clearance(app.main_view.road_samples[0]) < 0.4, "firefly glow softens over the lane")
	var lit_lamps := 0
	var lit_motes := 0
	for row in lamps:
		lit_lamps += int(row.w > 0.0)
	for row in motes:
		lit_motes += int(row.w > 0.0)
	check(lit_lamps == pilot.torches.size() and lit_motes == 6, "crowded mode keeps lamps and halves fireflies")
	check(app.model.state.battle == battle, "visual ticks leave entire battle state untouched")
	pilot.advance(0.0, false, false, false)
	_check_atmosphere_insects(pilot, "forest", 12)
	print("ATMO_FOREST route=", app.model.state.battle.route.variant, " torches=", pilot.torches, " flies=", pilot.flies.size())

func run() -> void:
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(2)
		return
	evidence = OS.get_environment("S74_ATMO_EVIDENCE")
	var visual := DisplayServer.get_name() != "headless" and not evidence.is_empty()
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(12)
	GrowthProfiles.install(app.model, "C", 299)
	app.model.state.profile.cleared = app.model.campaign.ids().duplicate()
	if "--regional-audit" in OS.get_cmdline_user_args():
		_regional_audit()
		return
	if "--scenery-audit" in OS.get_cmdline_user_args():
		_scenery_audit()
		return
	if visual:
		app.main_size = Vector2i(1280,720)
		app.last_main_window_size = app.main_size
		root.size = app.main_size
		await frames(6)
	var spring := await enter("G001")
	check(spring.mode == "spring" and spring.petals.size() == 29, "G001 two layers and 29 petal seeds")
	check(spring.spring_patches.size() >= 5, "G001 planted wind clumps in open areas")
	check(spring.butterflies.size() == 4, "G001 four small butterfly circuits")
	check_prep_motion(spring, spring.butterfly_tracks)
	print("ATMO_SPRING patches=", spring.spring_patches, " butterflies=", spring.butterflies)
	for p: Vector2 in spring.spring_patches:
		check(not spring._near(p, app.main_view.road_samples, 57.0) and not spring._near(p, spring.blockers, 46.0),
			"spring clumps stay off route and pads")
	for i in range(spring.butterflies.size()):
		check(absf(spring._butterfly_bob(i, 0.25) - spring._butterfly_bob(i, 0.9)) > 0.1, "butterfly keeps small vertical hover")
	_check_atmosphere_insects(spring, "spring", 4)
	check(not spring.shade.visible, "spring no tint")
	if visual:
		await compare_frames(spring, "G001")
	var forest := await enter("G200")
	check_prep_motion(forest, forest.firefly_tracks)
	forest_checks(forest)
	if visual:
		await compare_frames(forest, "G200")
		var b: Dictionary = app.model.state.battle
		b.food = 120
		for i in range(mini(3, b.route.pads.size())):
			app.model.place("bigmouth", i)
		app.start_or_resume()
		app.paused = true
		app.clear_notice()
		app.dismiss_resource_floats()
		for _step in range(140):
			if b.phase != "battle":
				break
			app.model.tick()
			if b.enemies.size() >= 2:
				break
		app.present_events()
		app.main_view.sync_actors()
		app.main_view.refresh()
		check(not b.enemies.is_empty(), "G200 live enemy in combat preview")
		await shot("G200_combat")
		app.model.state.settings.reduced_motion = true
		await frames(3)
		await shot("G200_reduced")
		app.model.state.settings.reduced_motion = false
	_rule_boundary_checks()
	for id in ["G002", "G023", "G050"]:
		var other_spring := await enter(id)
		check(other_spring.mode == "spring" and other_spring.petals.size() == 29 and not other_spring.shade.visible, id + " spring rollout")
		check(other_spring.butterflies.size() > 0 and other_spring.butterflies.size() <= 4, id + " butterflies fit actual route")
	for id in ["G151", "G152", "G174", "G199"]:
		var regional_forest := await enter(id)
		check(regional_forest.mode == "forest" and regional_forest.shade.visible, id + " forest rollout")
		check(regional_forest.torches.size() >= 3 and regional_forest.torches.size() <= 7, id + " torches fit actual banks")
		for p: Vector2 in regional_forest.torches:
			check(not regional_forest._near(p, app.main_view.road_samples, 35.0), id + " torch feet clear the route")
		print("ATMO_REGION ", id, " torches=", regional_forest.torches.size())
	if visual:
		await shot("G199_regional_forest")
	await _ordinary_season_cases()
	_check_prefer_near_and_rest_long()
	await _snow_demo_checks(visual)
	await _ancient_demo_checks(visual)
	await _other_season_demos(visual)
	await _scenery_checks(visual)
	var again := await enter("G200")
	check(again.mode == "forest" and again.shade.visible, "returning to G200 restores the pilot")
	print("ATMO_PILOT ", count, " assertions, ", errors.size(), " failures")
	quit(0 if errors.is_empty() else 1)

func _rule_boundary_checks() -> void:
	check(Pilot.mode_for("L01", "s74_spring_region").is_empty(), "classic levels never get regional additions")
	check(Pilot.mode_for("G001", "").is_empty(), "fallback theme does not get a mismatched atmosphere")
	check(Pilot.mode_for("G249", "s74_snow_region") == "snow", "snow extends to ordinary winter routes")
	check(Pilot.mode_for("G299", "s74_ancient_region") == "ancient", "continuous mist extends to ordinary ancient routes")
	check(Pilot.mode_for("G099", "s74_summer_region") == "summer", "summer extends to ordinary summer routes")
	check(Pilot.mode_for("G149", "s74_autumn_region") == "autumn", "autumn extends to ordinary autumn routes")
	check(Pilot.mode_for("G099", "").is_empty(), "fallback still does not invent an effect")
	var w := Weather.new()
	var restored := {"level": "G250", "id": "save"}
	w.restore(restored)
	check(w.tier_for(restored) == 1, "saved battle restores a neutral fallback without reroll")
	check(w.tier_for({"level": "G001"}) == -1, "other levels do not consume snow RNG")
	var last := 1
	var seen := {}
	for i in range(35):
		var b := {"level": "G250", "id": i, "route": ["fixture"]}
		var same := b.duplicate(true)
		var current := w.tier_for(b)
		check(current != last and current in [0,1,2] and w.tier_for(b) == current,
			"new battle differs from last; same battle retains the tier")
		check(b == same, "weather never writes to persistent battle fields")
		last = current
		seen[current] = true
	check(seen.size() == 3, "all weather tiers occur")
	var previous := w.tier_for({"level": "G217", "id": "one"})
	var snow_other := w.tier_for({"level": "G233", "id": "one"})
	check(previous in [0,1,2] and snow_other in [0,1,2], "ordinary winter maps receive weather")
	check(w.tier_for({"level": "G217", "id": "two"}) != previous, "a winter level remembers its own last tier across level travel")

func _snow_demo_checks(visual: bool) -> void:
	app.atmosphere_weather._rng.seed = 250118
	var seen := {}
	var last := -1
	var counts := [Vector2i(168,42), Vector2i(270,64), Vector2i(400,88)]
	for i in range(10):
		var snow_mode := await enter("G250")
		var view: Node = app.main_view
		var tier: int = view.atmosphere_snow_tier
		check(snow_mode.mode == "snow" and view.atmosphere_snow.visible and not view.ambient.visible, "G250 uses snow demo instead of legacy flakes")
		check(tier in [0,1,2] and tier != last, "actual re-entry chooses a different snow tier")
		if not tier in [0,1,2]:
			return
		check(view.atmosphere_snow.debug_counts() == counts[tier], "tier uses correct far and near flake caps")
		last = tier
		if not seen.has(tier):
			seen[tier] = true
			if visual:
				await _check_visible_demo(view.atmosphere_snow, ["G250_light", "G250_medium", "G250_heavy"][tier],
					[300, 550, 780][tier])
		if seen.size() == 3:
			break
	check(seen.size() == 3, "all 3 tiers were exercised through the actual entry point")
	print("ATMO_SNOW tiers=", seen.keys())
	var view: Node = app.main_view
	view.refresh()
	check(view.atmosphere_snow_tier == last, "refresh does not reroll snow")
	app.paused = true
	view.rebuild()
	await frames(3)
	check(view.atmosphere_snow_tier == last, "pause and scene rebuild keep snow tier")
	app.retry_current_mission()
	await frames(3)
	check(view.atmosphere_snow_tier != last, "explicit retry draws a fresh snow tier")
	view.atmosphere_snow.advance(0.0, false, true, true)
	check(view.atmosphere_snow.debug_counts().y == 0, "busy reduced-motion snow has no foreground flakes")

func _ancient_demo_checks(visual: bool) -> void:
	await enter("G299")
	check(is_equal_approx(float(app.main_view.atmosphere_ancient.debug_snapshot().density), 1.6), "ordinary ancient uses approved G300 fog density")
	var ancient := await enter("G300")
	var view: Node = app.main_view
	check(ancient.mode == "ancient" and view.atmosphere_ancient.visible and not view.atmosphere_snow.visible, "G300 uses the distinct mist demo")
	var fog: Dictionary = view.atmosphere_ancient.debug_snapshot()
	check(float(fog.density) > 1.5, "G300 retains approved fog density")
	check(int(fog.textures) == 3 and int(fog.accepted_patches) >= 3, "G300 fog assets and safe pockets")
	print("ATMO_ANCIENT ", fog)
	check(int(fog.active_patches) >= 11, "streams have overlapping replacement plumes")
	for row in range(3):
		for time in [0.0, 1.0, 2.7, 4.5, 8.0, 11.4, 21.0, 31.9, 73.0]:
			check(int(view.atmosphere_ancient.debug_center_gap(row, time)) == 0, "continuous fog does not leave a central gap")
		var start: Rect2 = view.atmosphere_ancient._stream_rect(row, 1, 0.0)
		var follow: Rect2 = view.atmosphere_ancient._stream_rect(row, 1, 1.0)
		check(follow.get_center().x - start.get_center().x >= 26.0, "fog travels across the board")
		var wrap: float = ([223.0,213.0,221.0][row] - [62.0,171.0,110.0][row]) / [28.0,36.0,31.0][row]
		var before: Rect2 = view.atmosphere_ancient._stream_rect(row, 1, wrap - 0.001)
		var after: Rect2 = view.atmosphere_ancient._stream_rect(row, 2, wrap + 0.001)
		check(before.get_center().distance_to(after.get_center()) < 0.2, "existing fog moves smoothly while new band enters")
	var battle: Dictionary = app.model.state.battle.duplicate(true)
	if visual:
		await _check_visible_demo(view.atmosphere_ancient, "G300_ancient_mist", 4000)
		view.set_process(false)
		for frame in range(32):
			view.atmosphere_ancient.advance(0.10, true, false, false)
		await shot("G300_ancient_mist_drift")
		view.set_process(true)
	var phase: float = view.atmosphere_ancient._phase
	view.atmosphere_ancient.advance(0.3, true, true, false)
	check(is_equal_approx(view.atmosphere_ancient._phase, phase) and view.atmosphere_ancient.debug_snapshot().reduced, "reduced motion holds the fog still")
	var mist: Node = view.atmosphere_ancient
	mist.advance(0.10, true, false, false, true)
	var starting: float = mist.debug_snapshot().wave_opacity
	check(starting < 1.0 and starting > 0.90, "guarding fog begins to fade, not snap")
	for i in range(10):
		mist.advance(0.10, true, false, false, true)
	check(is_equal_approx(float(mist.debug_snapshot().wave_opacity), 0.5), "active wave uses half fog opacity")
	mist.advance(0.10, true, false, false, false)
	var recovering: float = mist.debug_snapshot().wave_opacity
	check(recovering > 0.5 and recovering < 0.60, "between waves fog begins to recover gradually")
	for i in range(10):
		mist.advance(0.10, true, false, false, false)
	check(is_equal_approx(float(mist.debug_snapshot().wave_opacity), 1.0), "between waves recover full mist")
	# No gameplay clocks are run by the mist; game state is not a weather store.
	check(app.model.state.battle == battle, "decorative mist does not touch battle state")

func _other_season_demos(visual: bool) -> void:
	var dragonfly_parts := DragonflyArt.render_parts()
	check(DragonflyArt.SIZE.x <= 20.0 and DragonflyArt.SIZE.y <= 20.0, "small dragonfly board footprint")
	check(dragonfly_parts.size() == 3, "cartoon dragonfly has separate body and two pairs of wing art")
	for part in dragonfly_parts:
		check(part.get_size() == Vector2i(108,102) and part.get_pixel(0,0).a == 0.0
			and part.get_used_rect().size.x >= 24, "dragonfly layer rasterizes at 3x with transparent margin")
	for entry in [["G100", "summer", "G100_summer_demo"], ["G150", "autumn", "G150_autumn_demo"]]:
		var pilot := await enter(entry[0])
		var view: Node = app.main_view
		var layer: Node2D = view.atmosphere_summer if entry[1] == "summer" else view.atmosphere_autumn
		check(pilot.mode == entry[1] and layer.visible and not view.ambient.visible, entry[0] + " selected atmosphere replaces legacy particles")
		var status: Dictionary = layer.debug_snapshot()
		print("ATMO_EXTRA_DEMO ", entry[0], " ", status)
		if entry[1] == "summer":
			check(int(status.get("flow_mask_cells", 0)) > 500 and int(status.get("flow_shader_quads", 0)) == 1,
				"only the actual creek is rendered by one water shader")
			var water_clip := layer.get_parent() as Control
			check(water_clip.show_behind_parent and water_clip.get_index() > view.route_surface.get_index()
				and water_clip.get_index() < view.scenery_under_clip.get_index(), "water is physically below foreground art")
			if layer.has_method("mask_covers"):
				check(not layer.mask_covers(Vector2(165,144)) and not layer.mask_covers(Vector2(184,424))
					and not layer.mask_covers(Vector2(450,260)), "bridges and dry land are excluded from the mask")
			var initial: float = float(status.get("flow_travel_px", -1000.0))
			for i in range(6):
				layer.advance(0.10, true, false, false)
			var moving: Dictionary = layer.debug_snapshot()
			check(float(moving.get("flow_travel_px", initial)) - initial > 5.0, "water surface advects down the creek")
			var living: Node2D = view.atmosphere_summer_life
			var living_now: Dictionary = living.debug_snapshot()
			print("ATMO_SUMMER_LIFE ", living_now)
			check(living.visible and int(living_now.get("plants", 0)) >= 3 and int(living_now.get("dragonflies", 0)) >= 2,
				"summer has visible life, not just water")
			check(int(living_now.get("roam_perches", 0)) >= 15, "G100 insects choose from actual scenery art")
			for i in range(340):
				living.advance(0.10, true, false, false)
			var roam: Dictionary = living.debug_snapshot()
			print("ATMO_SUMMER_ROAM ", roam)
			check(int(roam.get("roam_arrivals", 0)) >= 3 and float(roam.get("roam_longest_trip_px", 0.0)) >= 235.0,
				"G100 insects cross multiple pockets and land on scenery")
			_check_roaming_controller()
			if visual:
				await _check_brook_motion_frames(layer, living)
			living.advance(0.0, false, true, false)
			check(living.debug_snapshot().visible_dragonflies == 0, "reduced motion keeps plants and suppresses insects")
			living.advance(0.0, true, false, false)
			if visual:
				await _check_visible_demo(living, "G100_summer_life", 35, 0.075)
		else:
			check(int(status.get("leaf_anchors", 0)) >= 18, "enough distinct maple launches around the fields")
			for leaf in range(12):
				for step in range(20):
					var a := AutumnLayer.leaf_delta(float(step)/20.0, leaf)
					var b := AutumnLayer.leaf_delta(float(step+1)/20.0, leaf)
					check(b.y > a.y, "maple descent must not reverse upward")
			if visual:
				check(int(status.get("drawn_leaves", 0)) >= 16, "larger autumn leaves are visibly more numerous")
		if visual:
			await _check_visible_demo(layer, entry[2], 40 if entry[1] == "summer" else 9, 0.025 if entry[1] == "summer" else 0.105)

func _regional_audit() -> void:
	var min_torches := 7
	var min_butterflies := 4
	var min_spring_patches := 8
	var summer_plants := 999
	var autumn_leaves := 999
	var pond_effect_maps := 0
	var native_wet_maps := 0
	for n in range(1,301):
		var id := "G%03d" % n
		check(app.model.start_mission(false, id), id + " official route is valid")
		var view: Node = app.main_view
		view.sync_scene()
		var pilot: Node = view.atmosphere_pilot
		if n <= 50:
			check(pilot.mode == "spring" and pilot.petals.size() == 29, id + " spring treatment")
			check(pilot.butterfly_tracks.size() == 4 and pilot.roam_perches.size() >= 4, id + " shares mapped prop perches")
			min_butterflies = mini(min_butterflies, pilot.butterflies.size())
			min_spring_patches = mini(min_spring_patches, pilot.spring_patches.size())
		elif n <= 100:
			var life: Dictionary = view.atmosphere_summer_life.debug_snapshot()
			_check_insect_depth(view.atmosphere_summer_life.insect_layer)
			var road_center: Vector2 = view.road_samples[view.road_samples.size() >> 1]
			check(not view.atmosphere_summer_life._perch_allowed(road_center), id + " road is still not a landing spot")
			var water: Dictionary = view.atmosphere_summer.debug_snapshot()
			check(pilot.mode == "summer" and view.atmosphere_summer_life.visible and int(life.plants) >= 1 and int(life.dragonflies) >= 1, id + " summer life is adapted to this route")
			summer_plants = mini(summer_plants, int(life.plants))
			if n != 100:
				var wet: Array[Vector2] = view.route_surface.wetland_cells
				check(int(water.flow_shader_quads) == 0 and int(water.pond_cells) <= wet.size(), id + " never invents a creek or wet cell")
				pond_effect_maps += int(int(water.pond_cells) > 0)
				native_wet_maps += int(not wet.is_empty())
				if n in [55,59,72,99]: print("REGIONAL_WATER_PROBE ", id, " ", view.route_surface.theme.get("visual_id",""), " cells=", wet, " ", water)
		elif n <= 150:
			var fall: Dictionary = view.atmosphere_autumn.debug_snapshot()
			check(pilot.mode == "autumn" and view.atmosphere_autumn.visible and int(fall.leaf_anchors) >= 6 and int(fall.tuft_anchors) >= 3,
				id + " falling maple and wheat fit the local map")
			autumn_leaves = mini(autumn_leaves, int(fall.leaf_anchors))
		elif n <= 200:
			check(pilot.mode == "forest" and pilot.shade.visible and pilot.torches.size() >= 3, id + " forest treatment with route lights")
			check(pilot.firefly_tracks.size() == 12 and pilot.roam_perches.size() >= 4, id + " shares mapped prop perches")
			min_torches = mini(min_torches, pilot.torches.size())
		elif n <= 250:
			check(pilot.mode == "snow" and view.atmosphere_snow.visible and view.atmosphere_snow_tier in [0,1,2] and not view.atmosphere_ancient.visible,
				id + " winter regional treatment")
		else:
			check(pilot.mode == "ancient" and view.atmosphere_ancient.visible and view.atmosphere_ancient.debug_snapshot().active_patches >= 11 and not view.atmosphere_snow.visible,
				id + " ancient regional treatment")
		check(not view.ambient.visible and view.atmosphere_summer.visible == (n >= 51 and n <= 100)
			and view.atmosphere_autumn.visible == (n >= 101 and n <= 150), id + " only the intended effects are active")
	check(native_wet_maps == 0 or pond_effect_maps > 0, "ordinary summer wetland layouts have localized ripples when present")
	print("ATMO_REGIONAL_AUDIT 300 official maps, minimums: butterflies=", min_butterflies,
		", spring patches=", min_spring_patches, ", torches=", min_torches, ", summer plants=", summer_plants,
		", autumn leaf anchors=", autumn_leaves, "; ponds on ", pond_effect_maps, "/", native_wet_maps, " wet maps; ", count, " assertions, ", errors.size(), " failures")
	quit(0 if errors.is_empty() else 1)

func _check_visible_demo(layer: Node2D, name: String, minimum: int, contrast: float = 0.105) -> void:
	var view: Node = app.main_view
	view.set_process(false)
	layer.hide()
	var before := await shot(name + "_off")
	layer.show()
	var after := await shot(name)
	view.set_process(true)
	if before == null or after == null or before.is_empty() or after.is_empty():
		return
	var strong := 0
	for y in range(91, 628):
		for x in range(14, 969):
			var a := before.get_pixel(x, y)
			var b := after.get_pixel(x, y)
			if maxf(absf(a.r-b.r), maxf(absf(a.g-b.g), absf(a.b-b.b))) > contrast:
				strong += 1
	check(strong >= minimum, name + " effect is visible on actual board pixels")
	if name == "G100_summer_demo":
		var foreground := 0
		var unchanged := 0
		for y in range(355,444,2):
			for x in range(184,267,2):
				var a := before.get_pixel(x,y)
				if a.r - a.b < 0.12 or a.g - a.b < 0.045:
					continue
				foreground += 1
				var b := after.get_pixel(x,y)
				if maxf(absf(a.r-b.r), maxf(absf(a.g-b.g), absf(a.b-b.b))) < 0.016:
					unchanged += 1
		check(foreground > 40 and unchanged >= int(float(foreground) * 0.95), "the wheel and roof are not tinted by the water")
		print("G100_WHEEL_OCCLUSION ", unchanged, "/", foreground)
	if name.begins_with("G300"):
		var road_clear := 0
		var road_hits := 0
		for point: Vector2 in view.road_samples:
			var pos := Vector2i(point + Vector2(12,90))
			if pos.x >= 967 or pos.y >= 627:
				continue
			road_hits += 1
			if absf(before.get_pixelv(pos).get_luminance() - after.get_pixelv(pos).get_luminance()) < 0.015:
				road_clear += 1
		check(road_clear >= int(float(road_hits) * 0.95), "fog leaves main road centers clear")
	print("ATMO_VISIBILITY ", name, " pixels over contrast threshold=", strong, " minimum=", minimum)

func _scenery_point(view: Node) -> Dictionary:
	var board_to_global: Transform2D = view.board.get_global_transform()
	for item in view.decor_nodes:
		var sprite := item as Sprite2D
		if not is_instance_valid(sprite) or not sprite.is_visible_in_tree():
			continue
		var rect := sprite.get_rect()
		for x in [0.43, 0.54, 0.67, 0.32]:
			for y in [0.45, 0.61, 0.31, 0.75]:
				var src := rect.position + rect.size * Vector2(x, y)
				if not sprite.is_pixel_opaque(src):
					continue
				var at := sprite.to_global(src)
				var board_point := board_to_global.affine_inverse() * at
				if not Rect2(Vector2(20,22),Vector2(890,490)).has_point(board_point):
					continue
				if view.nearest_pad(board_point) >= 0 or view.facility_socket_at(board_point) >= 0:
					continue
				if not view.scenery_feedback.pick_flat(board_point).is_empty() and DisplayServer.get_name() != "headless":
					continue
				var front := Bounce.pick_sprite(view.decor_nodes, at)
				if front == sprite:
					return {"sprite":sprite, "point":board_point}
	return {}

func _press_scenery(view: Node, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	view.board_input(event)

func _scenery_checks(visual: bool) -> void:
	var stream := Pop.stream()
	check(is_same(stream, Pop.stream()) and stream.mix_rate == 24000 and stream.data.size() > 3000 and not stream.stereo, "original wood-pop stream is valid and cached")
	var test_image := Image.create_empty(12,12,false,Image.FORMAT_RGBA8)
	test_image.fill(Color.TRANSPARENT)
	test_image.fill_rect(Rect2i(4,4,4,4), Color.WHITE)
	var tex := ImageTexture.create_from_image(test_image)
	var feedback := Bounce.new()
	feedback.register_flat("dummy", tex, Rect2(20,20,120,120))
	if visual:
		check(feedback.pick_flat(Vector2(75,75)) == "dummy" and feedback.pick_flat(Vector2(25,25)).is_empty(), "drawn props hit alpha not transparent bounds")
	for id in ["G001", "G100", "G150", "G152", "G250", "G300"]:
		await enter(id)
		var view: Node = app.main_view
		var hit := _scenery_point(view)
		check(not hit.is_empty(), id + " has a real clickable prop")
		if hit.is_empty():
			continue
		var sprite: Sprite2D = hit.sprite
		var base := sprite.transform
		var before: Dictionary = app.model.state.battle.duplicate(true)
		var anchor: Vector2 = view.board.get_global_transform() * hit.point
		check(Bounce.pick_sprite(view.decor_nodes, anchor) == sprite, id + " hits the front opaque art")
		_press_scenery(view, hit.point)
		var key := sprite.get_instance_id()
		check(view.scenery_feedback._sprites.has(key), id + " click reaches only the decorative handler")
		if not view.scenery_feedback._sprites.has(key):
			continue
		view.scenery_feedback.advance(0.079)
		var pose := sprite.transform
		check(not pose.is_equal_approx(base), id + " visibly squashes")
		var pivot: Vector2 = view.scenery_feedback._sprites[key].pivot
		check((pose * pivot).is_equal_approx(base * pivot), id + " prop foot stays fixed")
		_press_scenery(view, hit.point)
		check(is_equal_approx(float(view.scenery_feedback._sprites[key].time), 0.079), id + " quick repeat cannot stack")
		if visual and id == "G001":
			var heard := false
			for player: AudioStreamPlayer in app.audio.effects:
				heard = heard or is_same(player.stream, stream)
			check(heard, "real viewport click requests the original Q sound from the SFX pool")
		for i in range(5):
			view.scenery_feedback.advance(0.085)
		check(sprite.transform == base and app.model.state.battle == before, id + " restores exact sprite and never changes battle state")
		var pad: Vector2 = app.model.pad_position(0)
		_press_scenery(view, pad)
		check(view.scenery_feedback._sprites.is_empty() and view.scenery_feedback._flat.is_empty(), id + " free pad click does not bounce a prop")
		app.model.state.settings.reduced_motion = true
		_press_scenery(view, hit.point)
		view.scenery_feedback.advance(0.07)
		check(sprite.transform == base and sprite.self_modulate.r > 1.0, id + " reduced motion uses a brief glint instead of scaling")
		view.scenery_feedback.clear()
		app.model.state.settings.reduced_motion = false

func _scenery_audit() -> void:
	var safe := 0
	for n in range(1,301):
		var id := "G%03d" % n
		check(app.model.start_mission(false,id), id + " official mission")
		var view: Node = app.main_view
		view.sync_scene()
		var hit := _scenery_point(view)
		check(not hit.is_empty(), id + " uses generic opaque hit handling")
		if not hit.is_empty():
			safe += 1
			_press_scenery(view, hit.point)
			check(view.scenery_feedback._sprites.has(hit.sprite.get_instance_id()), id + " board click activates shared bounce")
	print("SCENERY_AUDIT ", safe, " official levels, ", count, " assertions, ", errors.size(), " failures")
	quit(0 if errors.is_empty() else 1)

func _check_brook_motion_frames(layer: Node2D, living: Node2D) -> void:
	var view: Node = app.main_view
	view.set_process(false)
	living.hide()
	var before := await shot("G100_water_motion_a")
	for i in range(15):
		layer.advance(0.10, true, false, false)
	var after := await shot("G100_water_motion_b")
	living.show()
	view.set_process(true)
	if before == null or after == null or before.is_empty() or after.is_empty():
		return
	var changed := 0
	var dry_changed := 0
	for y in range(100, 620):
		for x in range(76, 322):
			var a := before.get_pixel(x,y)
			var b := after.get_pixel(x,y)
			var diff := maxf(absf(a.r-b.r), maxf(absf(a.g-b.g), absf(a.b-b.b)))
			if diff > 0.035:
				if layer.mask_covers(Vector2(x - 12, y - 90)):
					changed += 1
				elif diff > 0.065:
					dry_changed += 1
	check(changed > 300, "running brook visibly changes between actual rendered frames")
	check(dry_changed <= 12, "strong movement remains confined to wet pixels")
	print("ATMO_BROOK_ANIMATION ", changed, " changing wet pixels; ", dry_changed, " dry outliers")

func _check_roaming_controller() -> void:
	var points := PackedVector2Array([Vector2(74,110),Vector2(900,124),Vector2(842,460),
		Vector2(140,451),Vector2(415,363),Vector2(240,174)])
	var flier := RoamingFlight.new()
	flier.configure(points, 38452, 0)
	var did_move := false
	var did_perch := false
	var held := 0
	var was_at := flier.position
	var longest := 0.0
	for i in range(500):
		flier.advance(0.10)
		longest = maxf(longest, flier.last_trip_px)
		if flier.perched:
			did_perch = true
			check(flier.position in points, "an insect rests only at an exact art point")
			held += int(flier.position.is_equal_approx(was_at))
		elif not flier.position.is_equal_approx(was_at):
			did_move = true
		was_at = flier.position
	check(did_move and did_perch and held > 15 and flier.arrivals >= 3 and longest > 350.0,
		"generic travel crosses the map, settles and takes off repeatedly")

func _check_atmosphere_insects(pilot: Node, label: String, expected: int) -> void:
	var initial: Dictionary = pilot.insect_debug()
	check(int(initial.count) == expected and int(initial.perches) >= 5, label + " uses actual decoration perches")
	var mover: RoamingFlight = pilot.butterfly_tracks[0] if label == "spring" else pilot.firefly_tracks[0]
	var direction_samples := 0
	var aligned := 0
	for i in range(360):
		var previous := mover.position
		pilot.advance(0.10, true, false, false)
		var delta := mover.position - previous
		if not mover.perched and delta.length() > 0.7:
			direction_samples += 1
			aligned += int(Vector2.RIGHT.rotated(mover.heading).dot(delta.normalized()) > 0.85)
	var finished: Dictionary = pilot.insect_debug()
	check(int(finished.arrivals) >= 3 and float(finished.longest_trip) >= 195.0, label + " insects land and still occasionally travel farther")
	check(direction_samples > 18 and aligned >= int(float(direction_samples) * 0.90),
		label + " heads remain aligned to full-map flight")
	print("ATMO_SHARED_ROAM ", label, " perches=", finished.perches,
		" arrivals=", finished.arrivals, " longest=", finished.longest_trip)

func _check_insect_depth(layer: Node2D) -> void:
	var view: Node = app.main_view
	check(layer.is_visible_in_tree() and layer.z_index > view.actor_layer.z_index
		and layer.z_index > view.scenery_under_layer.z_index and layer.z_index > view.route_surface.z_index
		and layer.z_index < view.battle_fx.z_index, "insects draw above world sprites but below battle effects")

func _ordinary_season_cases() -> void:
	for id in ["G051", "G059", "G099", "G101", "G125", "G149"]:
		var pilot := await enter(id)
		var view: Node = app.main_view
		check(not view.ambient.visible and not pilot.shade.visible, id + " does not double its old ambient FX")
		if id < "G101":
			var life: Dictionary = view.atmosphere_summer_life.debug_snapshot()
			var water: Dictionary = view.atmosphere_summer.debug_snapshot()
			check(pilot.mode == "summer" and int(life.plants) >= 2 and int(life.dragonflies) >= 2,
				id + " summer life survives on the actual map")
			check(int(water.flow_shader_quads) == 0, id + " does not inherit the G100 artwork creek")
			print("ATMO_ORDINARY_SUMMER ", id, " flowers=", life.plants, " insects=", life.dragonflies, " ponds=", water.pond_cells)
		else:
			var fall: Dictionary = view.atmosphere_autumn.debug_snapshot()
			check(pilot.mode == "autumn" and fall.layout_source == "regional_safe_sampling" and int(fall.leaf_anchors) >= 8 and int(fall.tuft_anchors) >= 3,
				id + " autumn falls and wheat are present with safe placement")
			print("ATMO_ORDINARY_AUTUMN ", id, " leaves=", fall.leaf_anchors, " wheat=", fall.tuft_anchors)

func _check_prefer_near_and_rest_long() -> void:
	var points := PackedVector2Array()
	for center: Vector2 in [Vector2(110,115), Vector2(800,125), Vector2(122,432), Vector2(805,430)]:
		for delta: Vector2 in [Vector2(-42,-7), Vector2(32,-19), Vector2(5,25), Vector2(-1,-19), Vector2(-18,14)]:
			points.append(center + delta)
	var fly := RoamingFlight.new()
	fly.configure(points, 817025, 0)
	var past := 0
	var consistent := true
	var distinct := {}
	check(is_equal_approx(fly.rest_duration_for_distance(0.0), 2.10), "nominal perching time is doubled")
	for i in range(12000):
		fly.advance(0.32)
		if fly.arrivals > past:
			var center := fly.rest_duration_for_distance(fly.last_trip_px)
			consistent = consistent and fly.last_rest_s >= center * 0.60 - 0.00001 and fly.last_rest_s <= center * 1.40 + 0.00001
			distinct[roundi(fly.last_rest_multiplier * 100.0)] = true
			past = fly.arrivals
		if fly.arrivals >= 320:
			break
	var total := fly.local_departures + fly.long_departures
	var ratio := float(fly.long_departures) / maxf(1.0, float(total))
	check(total >= 300 and ratio >= 0.15 and ratio <= 0.27, "prefer shorter flights with occasional distant flights")
	check(consistent and distinct.size() >= 45 and int(distinct.keys().min()) <= 65 and int(distinct.keys().max()) >= 135 and fly.rest_duration_for_distance(60.0) < fly.rest_duration_for_distance(120.0)
		and fly.rest_duration_for_distance(120.0) < fly.rest_duration_for_distance(270.0)
		and fly.rest_duration_for_distance(270.0) < fly.rest_duration_for_distance(600.0),
		"arrival rest varies, and the rest range rises with real flight distance")
	print("ATMO_ROAM_POLICY near=", fly.local_departures, " far=", fly.long_departures, " far_share=", ratio,
		" rest_60/270/600=", fly.rest_duration_for_distance(60), "/", fly.rest_duration_for_distance(270), "/", fly.rest_duration_for_distance(600))
