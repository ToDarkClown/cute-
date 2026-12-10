extends SceneTree
## Summer light / breeze rollout and two-map visual checks. Never run against a real profile.
const AppScene = preload("res://scenes/garden_guard/app.tscn")
const GrowthProfiles = preload("res://scripts/garden_guard/s7_growth_profiles.gd")
const Vista = preload("res://scripts/garden_guard/s7_4_summer_vista.gd")
const Brook = preload("res://scripts/garden_guard/s7_4_summer_demo.gd")
var app: Node
var failures := 0
var checked := 0
var evidence := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		failures += 1
		push_error("SUMMER_VISTA: " + label)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func shot(name: String) -> Image:
	await frames(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image != null and image.save_png(evidence.path_join(name+".png")) == OK, "capture " + name)
	return image

func wet_bank_preview(id: String, pond: Rect2, stones: Sprite2D, index: int) -> void:
	# Optional QA proof from the production water and wet-stone textures.
	# This is an asset composite on a meadow swatch, not a viewport capture.
	if id != "G067" or evidence.is_empty() or Vista._pond_texture == null:
		return
	var bounds: Rect2 = pond.merge(stones.transform * stones.get_rect()).grow(12.0)
	var atlas := Image.create_empty(ceili(bounds.size.x*2.0),ceili(bounds.size.y*2.0),false,Image.FORMAT_RGBA8)
	atlas.fill(Color("#abc099"))
	var water := Vista._pond_texture.get_image().duplicate() as Image
	water.resize(roundi(pond.size.x*2.0),roundi(pond.size.y*2.0),Image.INTERPOLATE_LANCZOS)
	atlas.blend_rect(water,Rect2i(Vector2i.ZERO,water.get_size()),Vector2i((pond.position-bounds.position)*2.0))
	var bank: Rect2 = stones.transform * stones.get_rect()
	var rock := stones.texture.get_image().duplicate() as Image
	rock.resize(roundi(bank.size.x*2.0),roundi(bank.size.y*2.0),Image.INTERPOLATE_LANCZOS)
	atlas.blend_rect(rock,Rect2i(Vector2i.ZERO,rock.get_size()),Vector2i((bank.position-bounds.position)*2.0))
	check(atlas.save_png(evidence.path_join("G067_wet_bank_%d.png" % index)) == OK,"submerged bank asset sample saved")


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
	if visual:
		app.main_size = Vector2i(1280,720)
		app.last_main_window_size = app.main_size
		root.size = app.main_size
		await frames(6)
	var ids: Array[String] = ["G100","G067","G068","G200"]
	if "--summer-rollout" in OS.get_cmdline_user_args():
		ids.assign(["G050","G101","G200"])
		for n in range(51,101):
			ids.append("G%03d" % n)
	if "--flora-full-campaign" in OS.get_cmdline_user_args():
		ids.clear()
		for n in range(1,301):
			ids.append("G%03d" % n)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--summer-check-level="):
			ids.append(arg.get_slice("=",1))
	var modules_seen := {}
	var module_count := 0
	var total_willows := 0
	var pond_maps := 0
	var total_ornaments := 0
	var total_dry_glades := 0
	var total_stone_clusters := 0
	var stone_variants: Dictionary = {}
	var multi_pond_maps := 0
	var summers := 0
	var min_willows := 100
	var min_plants := 100
	var min_trees := 100
	for id in ids:
		app.paused = true
		app.close_modal()
		app.new_mission(false,id)
		app.close_modal()
		app.clear_notice()
		app.dismiss_resource_floats()
		await frames(5 if Vista.matches(id) or visual else 2)
		var view: Node = app.main_view
		check(app.model.state.battle.level == id, id + " official entry")
		check(view.summer_light.visible == Vista.matches(id) and view.summer_breeze.visible == Vista.matches(id), id + " pilot gating")
		var escort_cfg: Dictionary = app.model.state.battle.get("mechanics", {}).get("escort", {})
		var marks: Array[Dictionary] = view.escort_road_marks()
		if not escort_cfg.is_empty():
			check(is_instance_valid(view.escort_road_mark_layer) and view.escort_road_mark_layer.get_index() < view.actor_layer.get_index(), id + " markings render beneath combat")
			check(marks.size() >= escort_cfg.stops.size(),id + " all stations labeled")
			for i in escort_cfg.stops.size():
				var choice := "卸货" if i == escort_cfg.stops.size()-1 else "装货" if i == 0 else "中转"
				check(marks[i].tag == choice, id + " actual station job instead of a number")
			var ambush_points := 0
			for row in marks:
				check(Rect2(25,10,910,520).has_point(row.point), id + " marker stays visible on board")
				var close := false
				for p: Vector2 in view.road_samples:
					if p.distance_squared_to(row.point) < 18.0 * 18.0:
						close = true
						break
				check(close, id + " marker near the route center")
				if row.tone == "ambush":
					ambush_points += 1
					check(row.tag == "伏击", id + " prep ambush has a readable label")
			var expects_ambush := false
			for spawn in app.model.level().waves[0].spawns:
				expects_ambush = expects_ambush or spawn.has("ambush_progress")
			check(not expects_ambush or ambush_points > 0, id + " prep ambush guide survives layout")
			print("ESCORT_MARKS ", id, " ", marks)
		else:
			check(marks.is_empty(), id + " no road marks on a non-escort map")
		for prop in view.decor_nodes:
			if not is_instance_valid(prop):
				continue
			var alias := str(prop.get_meta("alias",""))
			check(not alias in Vista.CATTAIL_ALIASES and not alias in ["s5_scene_fern","s5_scene_wet_reeds"],
				id + " rejected ground decor never appears")
		if not Vista.matches(id):
			continue
		var light: Node2D = view.summer_light
		var breeze: Node2D = view.summer_breeze
		var data: Dictionary = light.debug_snapshot()
		var ground: Dictionary = breeze.debug_snapshot()
		check(light.board_plan() == breeze.board_plan(), id + " both layers use identical pond and bank placements")
		check(not is_same(light._ornamental_ponds,breeze._ornamental_ponds), id + " per-layer reset cannot clear the other layer")
		check(data.shade >= 2 and data.sun >= 2, id + " shade and glade anchors")
		for prop in view.scenery_under_layer.get_children():
			if prop.has_meta("summer_ground_module_from"):
				modules_seen[str(prop.get_meta("alias"))] = true
				module_count += 1
		var willows := 0
		var crowns := 0
		for prop in view.scenery_under_layer.get_children():
			if prop.has_meta("summer_canopy"):
				crowns += 1
			if prop.has_meta("summer_willow"):
				willows += 1
				check(prop.texture.get_size() == Vector2(264,249), id + " new transparent willow texture")
		check(willows == crowns - (2 if id == "G100" else 0) and willows >= 3, id + " existing trees switched, excluding shoreline composite props")
		check(int(data.tree_shadows) == crowns, id + " a directional shadow for each actual tree")
		summers += 1
		total_willows += willows
		min_willows = mini(min_willows, willows)
		min_plants = mini(min_plants, ground.plants.size())
		min_trees = mini(min_trees, int(data.tree_shadows))
		check(ground.plants.size() >= 2, id + " breeze clumps")
		check(data.floaters.size() >= 2 if id == "G100" else data.floaters.is_empty(), id + " only confirmed water gets floating leaves")
		var ornamental: Array[Rect2] = data.ornamental_ponds
		check(ornamental == ground.ornamental_ponds, id + " scenery layers agree on every pond")
		check(ornamental.size() <= 2, id + " at most two decorative ponds")
		var dry_glades: Array[Rect2] = data.dry_glades
		check(dry_glades == ground.dry_glades, id + " renderer and plants agree on former pond sites")
		total_dry_glades += dry_glades.size()
		var planted := 0
		for child in view.scenery_under_layer.get_children():
			if not child.has_meta("summer_dry_glade_accent"):
				continue
			planted += 1
			var bounds: Rect2 = child.transform * child.get_rect()
			check(dry_glades.any(func(box: Rect2): return box.encloses(bounds)),id + " accent fits inside a dry glade")
			check(view.decor_nodes.has(child) and str(child.get_meta("alias")) in ["s74_summer_sprite_016","s74_summer_sprite_018","s74_summer_hero_smooth_stone"], id + " native summer scenery reuse and click feedback")
		check(planted >= dry_glades.size() and planted <= dry_glades.size()*2, id + " one or two small accents per dry glade")
		var bank_variants: Array[int] = []
		var used_banks: Array[Rect2] = []
		for child in view.scenery_under_layer.get_children():
			if not child.has_meta("summer_pond_stone_count"):
				continue
			var count: int = child.get_meta("summer_pond_stone_count")
			var target: Rect2 = child.get_meta("summer_pond_stone_target")
			var bounds: Rect2 = child.transform * child.get_rect()
			var bank_distance: float = Vista._nearest_pond_contour(target,bounds)
			check(count in [2,3,4,5] and count not in bank_variants,id + " varied original stone clusters")
			check(target in ornamental and target not in used_banks,id + " no more than one group on a pond")
			var wet: float = child.get_meta("summer_pond_stone_wet")
			check(light._bank_stone_safe(bounds,target) and bank_distance < .87,id + " wet rocks stay by their own bank and away from routes")
			check(wet >= Vista.BANK_MIN_WET and wet <= Vista.BANK_MAX_WET and bounds.size.x >= 33.0,id + " larger stone is visibly partly submerged")
			check(view.decor_nodes.has(child),id + " stone group retains scenery feedback")
			bank_variants.append(count)
			used_banks.append(target)
			wet_bank_preview(id,target,child as Sprite2D,used_banks.size())
			stone_variants[count] = true
			total_stone_clusters += 1
		if id == "G067":
			check(4 in bank_variants or 5 in bank_variants,id + " preview includes a substantial pile")
		if not ornamental.is_empty():
			pond_maps += 1
			total_ornaments += ornamental.size()
			multi_pond_maps += int(ornamental.size() > 1)
			var earlier: Array[Rect2] = []
			for box in ornamental:
				check(light._pond_safe(box) and Vista._pond_separate(box,earlier), id + " pond leaves paths, pads, props and other water clear")
				earlier.append(box)
			print("SUMMER_ORNAMENT ",id," count=",ornamental.size()," bounds=",ornamental)
		if id == "G067":
			check(view.route_surface.wetland_cells.is_empty(), "G067 keeps native battle water unchanged")
			check(not ornamental.is_empty() and ornamental[0] == Rect2(153,132,154,88), "G067 keeps the approved pond")
		for p: Vector2 in ground.plants:
			check(breeze._can_plant(p), id + " plants avoid route/pads/props")
		for p: Vector2 in data.floaters:
			check(light._safe_leaf(p), id + " whole leaf drift fits the visible brook")
		var shore_points: Array[Vector2] = []
		for prop in view.scenery_under_layer.get_children():
			if not prop.has_meta("summer_shore_stone"):
				continue
			var sprite := prop as Sprite2D
			var rect: Rect2 = sprite.transform * sprite.get_rect()
			var at := rect.get_center()
			var close_to_water := false
			if id == "G100":
				close_to_water = view._shore_brook_near(at)
				check(view._shore_rock_clear_of_brook(rect), id + " rock pixels do not cover the brook")
			else:
				for pond: Vector2 in view.route_surface.wetland_cells:
					close_to_water = close_to_water or pond.distance_to(at) <= 75.0
					check(not rect.intersects(Rect2(pond - Vector2(25, 13), Vector2(50, 26))), id + " rock stays out of pond")
			check(close_to_water and view.decor_nodes.has(sprite), id + " a real clickable shore prop only beside water")
			check(rect.size.x >= 17.0 - 0.01 and rect.size.x < 30.0, id + " unobtrusive shore rock scale")
			for earlier in shore_points:
				check(at.distance_to(earlier) >= (92.0 if id == "G100" else 77.0) - 0.01, id + " shore rocks are spaced out")
			shore_points.append(at)
		var wet: bool = id == "G100" or not view.route_surface.wetland_cells.is_empty()
		check((shore_points.size() <= 4) if wet else shore_points.is_empty(), id + " sparse rocks only on wet maps")
		if id == "G100":
			check(not shore_points.is_empty(), "G100 has at least one sparse rock near the creek")
		print("SUMMER_SHORE ",id," count=",shore_points.size(), " positions=", shore_points)
		var start: float = ground.phase
		breeze.advance(0.1,true,true,false)
		check(is_equal_approx(float(breeze.debug_snapshot().phase),start), "reduced motion freezes the breeze")
		breeze.advance(0.0,false,false,false)
		print("SUMMER_VISTA ",id," light=",data," plants=",ground.plants)
		if visual:
			view.set_process(false)
			breeze.hide()
			light.hide()
			var before := await shot(id+"_before")
			breeze.show()
			light.show()
			var after := await shot(id+"_summer_a")
			for i in range(18):
				breeze.advance(0.10,true,false,false)
				light.advance(0.10,true,false,false)
			var moving := await shot(id+"_summer_b")
			var contrast := 0
			var animated := 0
			for y in range(95,620,3):
				for x in range(12,963,3):
					if absf(before.get_pixel(x,y).get_luminance() - after.get_pixel(x,y).get_luminance()) > 0.035:
						contrast += 1
					if absf(after.get_pixel(x,y).get_luminance() - moving.get_pixel(x,y).get_luminance()) > 0.04:
						animated += 1
			check(contrast >= 400 and animated >= 20,id + " sun and wind visibly change frame")
			check(before.get_pixel(1160,100).is_equal_approx(moving.get_pixel(1160,100)), id + " sidebar unchanged")
			print("SUMMER_VISTA_PIXELS ",id," texture_contrast=",contrast," moving=",animated)
			view.set_process(true)
	if summers == 50:
		check(modules_seen.size() == Vista.GROUND_MODULES.size() and module_count > 20,"native pale accents appear sparsely across official summer")
	if summers == 50:
		check(pond_maps >= 20 and multi_pond_maps > 0,"roomy summer scenes get ponds, including multiple when spaced")
	if summers == 50:
		check(stone_variants.size() == 4 and total_stone_clusters >= 20,"all four bank assets are exercised across summer")
		var evidence := OS.get_environment("S74_ATMO_EVIDENCE")
		if not evidence.is_empty():
			var atlas := Image.create_empty(840,156,false,Image.FORMAT_RGBA8)
			atlas.fill(Color("#b2c8a1"))
			for variant in 4:
				var art := Vista.StoneArt.texture(variant).get_image()
				atlas.blend_rect(art,Rect2i(Vector2i.ZERO,art.get_size()),Vector2i(12+variant*210,20))
			check(atlas.save_png(evidence.path_join("summer_pond_stone_groups.png")) == OK,"bank asset contact sheet saved")
	await verify_brook_cache()
	print("SUMMER_BANK_CLUSTERS ",total_stone_clusters," variants ",stone_variants.keys())
	print("SUMMER_DRY_GLADES ",total_dry_glades," with native dry accents")
	print("SUMMER_POND_ROLLOUT ",total_ornaments," ponds across ",pond_maps," maps; ",multi_pond_maps," with more than one")
	print("SUMMER_MODULES ",module_count," placements ",modules_seen.keys())
	print("SUMMER_VISTA_ROLLOUT ",summers," maps ",total_willows," willows; per-level minima: trees=",min_willows,
		" shadows=",min_trees," breeze=",min_plants)
	print("SUMMER_VISTA_MAPS ",ids.size())
	print("SUMMER_VISTA_RESULT ",checked," assertions ",failures," failures")
	quit(int(failures>0))


func open_cache_test_level(id: String) -> void:
	app.close_modal()
	app.new_mission(false,id)
	app.paused = true
	app.close_modal()
	await frames(3)


func verify_brook_cache() -> void:
	await open_cache_test_level("G100")
	var first: Node2D = app.main_view.atmosphere_summer
	var first_texture: Texture2D = first._mask_texture
	var first_bits: PackedByteArray = first._mask_bits.duplicate()
	check(first_texture != null and int(first.debug_snapshot().flow_mask_cells) > 500,"G100 builds the original visible river mask")
	if first_texture == null:
		return
	first.advance(.1,true,false,false)
	await open_cache_test_level("G067")
	await open_cache_test_level("G100")
	var reopened: Node2D = app.main_view.atmosphere_summer
	check(reopened._mask_texture == first_texture and reopened._mask_bits == first_bits,
		"G100 reuses the same texture and opaque cells after switching to another map")
	check(reopened.debug_snapshot().clock == 0.0,"cached board data does not carry the water animation clock")

	var probe := Brook.new()
	var source := load(Brook.TERRAIN) as Texture2D
	var roads: Array[Vector2] = []
	var goals: Array[Vector2] = []
	var occupied := PackedVector2Array()
	var fixtures := PackedVector2Array()
	check(probe._prepare_brook_mask(source,roads,occupied,goals,fixtures),"unobstructed creek data")
	var unobstructed: Texture2D = probe._mask_texture
	var bits: PackedByteArray = probe._mask_bits.duplicate()
	var index := bits.find(1)
	check(index >= 0,"creek has a wet pixel to use for the occlusion check")
	if index >= 0:
		var point := Brook.BOUNDS.position + Vector2(float(index % Brook.MASK_W),floorf(float(index) / Brook.MASK_W)) * Brook.STEP_PX + Vector2.ONE
		fixtures.append(point)
		check(probe._prepare_brook_mask(source,roads,occupied,goals,fixtures)
			and probe._mask_texture != unobstructed and probe._mask_bits[index] == 0,
			"moving geometry invalidates the final cache and keeps water off the prop")
		check(probe._prepare_brook_mask(source,roads,occupied,goals,PackedVector2Array())
			and probe._mask_bits == bits and probe._mask_texture.get_image().get_data() == unobstructed.get_image().get_data(),
			"regenerating the original geometry recovers identical cells and alpha bytes")
	probe.free()
