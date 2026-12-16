extends SceneTree
## Official scene-entry gate for the S7 vista rollout, not the old global decor gate.
## Run through tools/run_s5_runtime.py with isolated user/temp directories.
## --scope=samples: approved opening, both new samples, and rollout controls.
## --scope=overlap: G006 and high-density cases from every region; auto-captures when visible.
## --scope=stage: partial rollout; control regions may still be disabled.
## --scope=representatives: one short cross-region pass; default all: 300 real enters.
## --capture: save representative preparation frames in a visible serial run.

const AppScene = preload("res://scenes/garden_guard/app.tscn")
const SceneTheme = preload("res://scripts/garden_guard/s5_scene_theme.gd")
const Routes = preload("res://scripts/garden_guard/s5_routes.gd")
const Vistas = preload("res://scripts/garden_guard/s7_authored_vistas.gd")
const AtmospherePilot = preload("res://scripts/garden_guard/s7_4_atmosphere_pilot.gd")
const BAKED_CROP_TREE := ["s74_spring_sprite_015", "s74_autumn_sprite_014"]
const SAMPLES := ["G001", "G112", "G252"]
const CONTROLS := ["G005", "G067", "G100", "G150", "G200", "G250", "G300"]
const OVERLAP := ["G006","G067","G071","G100","G125","G152","G162","G221","G261"]
const REPS := ["G001","G002","G003","G005","G006","G035","G050","G051","G067","G100","G101","G106","G112","G125","G150",
	"G151","G155","G162","G200","G201","G221","G250","G251","G252","G261","G300","G071","G152","G257"]
const BOSSES := ["G050","G100","G150","G200","G250","G300"]
const RANGES := {"roads":33.0,"pads":31.0,"facilities":36.0,"entries":52.0,"goals":66.0,"wetlands":34.0}
const BOUNDS := Rect2(3,3,954,534)

var app: Node
var scope := "all"
var output := ""
var capture := false
var assertions := 0
var failures: Array[String] = []
var levels := {}
var counts := {}
var region_counts := {}
var replay := {}
var pictures: Array[String] = []
var enters := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)
		if failures.size() <= 12:
			push_error("VISTA: " + label)

func enter(id: String) -> void:
	app.close_modal()
	app.new_mission(false, id)
	app.paused = true
	app.close_modal()
	app.clear_notice()
	app.dismiss_resource_floats()
	await process_frame
	await process_frame
	enters += 1
	check(app.model.state.battle.level == id and app.model.state.battle.phase == "prep", id + ": official prep")

func same_data(a: Variant, b: Variant) -> bool:
	# Save JSON decodes integral coordinates as floats.
	return JSON.parse_string(JSON.stringify(a)) == JSON.parse_string(JSON.stringify(b))

func verify_route(id: String) -> void:
	var model = app.model
	var b: Dictionary = model.state.battle
	var definition: Dictionary = model.campaign.level(id)
	var expected := Routes.resolve(definition.recipe, "A", definition.goal == "dual")
	check(b.level == id and b.map == definition.map and b.goal.kind == definition.goal, id + ": map and objective")
	check(same_data(b.route, expected), id + ": recipe and entire live route match catalog")
	check(same_data(model.map_data().paths, expected.lanes) and same_data(model.map_data().pads, expected.pads),
		id + ": gameplay lanes and pads unchanged")
	check(same_data(app.main_view.sample_route, expected), id + ": scene presents current route")

func protected_space(id: String, mode: String) -> Dictionary:
	# Build independent constraints from gameplay, not the planner's board/safe_rect().
	var model = app.model
	var view = app.main_view
	var b: Dictionary = model.state.battle
	var route: Dictionary = b.route
	var z := {"roads":[], "entries":[], "goals":[], "pads":[], "facilities":[], "wetlands":[],
		"blocked":[Rect2(8,6,43,40)]}
	# The authored plates are checked against the actual tag; auto layouts
	# must additionally respect their planner's larger top-right safety strip.
	z.blocked.append(Rect2(754,-16,206,40) if mode == "authored" else Rect2(752,0,208,30))
	for lane in range(route.lanes.size()):
		z.entries.append(model.enemy_position({"lane":lane, "distance":0.0}))
		for d in range(0, int(model.path_length(lane)) + 1, 10):
			z.roads.append(model.enemy_position({"lane":lane, "distance":d}))
		if model.facilities_open():
			z.facilities.append(model.facility_position(lane))
	check(not z.roads.is_empty() and z.roads == view.road_samples, id + ": road sample positions")
	for p in route.pads:
		z.pads.append(Vector2(p[0],p[1]))
	for cell in route.wetland_cells:
		z.wetlands.append(Vector2(60 + 56 * cell[0],88 + 56 * cell[1]))
	if b.goal.kind == "dual":
		for lane in range(2):
			z.goals.append(model.enemy_position({"lane":lane, "distance":model.path_length(lane)}))
	else:
		var lane: int = model.escort_lane() if b.goal.kind == "escort" else 0
		var goal: Vector2 = model.enemy_position({"lane":lane, "distance":model.path_length(lane)})
		z.goals.append(goal)
		z.blocked.append(Rect2(goal + Vector2(-42,-142),Vector2(166,206)))
		z.blocked.append(view.active_granary_layout().visible_rect)
	if mode == "curated":
		# Check additions against existing scenery as blockers. Do not treat
		# old reeds, bank stones or willow transparencies as rollout errors.
		for prop in view.decor_nodes:
			if prop is Sprite2D and prop.texture != null and not prop.has_meta("vista_group"):
				var rect: Rect2 = prop.transform * prop.get_rect()
				z.blocked.append(rect)
	return z

func conflict(rect: Rect2, z: Dictionary, authored: bool) -> String:
	if not rect.has_area() or not rect.intersects(Rect2(0,0,960,540)):
		return "invisible"
	if not authored and not BOUNDS.encloses(rect):
		return "bounds"
	for blocker in z.blocked:
		if rect.intersects(blocker):
			return "reserved " + str(blocker)
	for field in RANGES:
		for point: Vector2 in z[field]:
			var closest := point.clamp(rect.position, rect.end)
			if point.distance_to(closest) + 0.001 < float(RANGES[field]):
				return str(field) + " " + str(point)
	return ""

func opening_fingerprint(view) -> Array:
	var opening: Dictionary = SceneTheme.visual_spec_for_region("region-01").opening_vista
	var result := []
	check(view.route_surface.theme.ground.terrain == "s74_g001_intro_terrain", "G001: original terrain")
	check(view.decor_nodes.size() == 14 and opening.sprites.size() == 14, "G001: original 14 props")
	for i in range(mini(view.decor_nodes.size(), opening.sprites.size())):
		var prop := view.decor_nodes[i] as Sprite2D
		var spec: Dictionary = opening.sprites[i]
		var a: Array = spec.anchor_board_px
		var dim: Array = spec.draw_size_board_px
		var box := Rect2(a[0],a[1],dim[0],dim[1])
		var alias := str(prop.get_meta("alias",""))
		check(prop.visible and prop.get_meta("g001_intro_prop",false) and alias == spec.alias
			and (prop.transform * prop.get_rect()).is_equal_approx(box), "G001: authored pose " + alias)
		if alias == "s74_g001_intro_windmill":
			check(prop.has_node("G001MillSails") and box == Rect2(210,23,109,133), "G001: working mill assembly")
		result.append([alias,str(box)])
	check(view.scenery_under_layer.has_node("G001PondRipples"), "G001: ripples survive")
	return result

# Animated grass and flowers are drawn procedurally, not as Sprite2D children.
# Use the full planted/sway envelope even when the run uses reduced motion.
func audit_planting(id: String, view, region: String, live: Array[Dictionary], totals: Dictionary) -> void:
	if id == "G001" or region not in ["region-01","region-02"]:
		return
	var spring := region == "region-01"
	var clumps: Array[Rect2] = []
	if spring:
		check(view.atmosphere_pilot.mode == "spring", id + ": live spring planting layer")
		for at: Vector2 in view.atmosphere_pilot.spring_patches:
			clumps.append(AtmospherePilot.spring_clump_bounds(at))
	else:
		var snapshot: Dictionary = view.summer_breeze.debug_snapshot()
		clumps.assign(view.summer_breeze.planted_bounds())
		check(view.summer_breeze.visible and snapshot.map == id and clumps.size() == snapshot.plants.size(),
			id + ": live summer clumps correspond to this board")
	for bounds in clumps:
		check(bounds.has_area(), id + ": nonempty clump footprint")
		for item in live:
			if not spring and not item.land:
				continue
			var field := "summer_land_clump" if not spring else "spring_land_clump" if item.land else "spring_prop_clump"
			totals[field] += 1
			var hit := bounds.intersects(item.rect)
			totals.overlaps += int(hit)
			check(not hit, "%s: %s %s intersects %s" % [id, field, bounds, item.label])
	if id == "G067" and Vistas.active(region):
		check(totals.summer_land_clump > 0, id + ": meadow checked against actual summer plants")

# Test final board-space sprite bounds, not plan hulls or the placement
# helper. Retained native props and summer substitutions may have no group
# metadata. A group is NOT a license to paint a second field under its props.
func audit_layers(id: String, view, mode: String, region: String) -> Dictionary:
	var live: Array[Dictionary] = []
	var counts_here := {"land_prop":0,"land_native":0,"land_land":0,"prop_prop":0,
		"same_group_props":0,"same_group_land_prop":0,"overlaps":0,
		"spring_land_clump":0,"spring_prop_clump":0,"summer_land_clump":0,"baked_crop_trees":0}
	var native_count := 0
	var nursery: Array[String] = []
	for item in view.scenery_under_layer.get_children():
		var sprite := item as Sprite2D
		if sprite == null or sprite.texture == null or not sprite.is_visible_in_tree():
			continue
		if sprite.modulate.a <= 0.0 or sprite.self_modulate.a <= 0.0:
			continue
		var alias := str(sprite.get_meta("alias",""))
		var ground := bool(sprite.get_meta("vista_landform",false))
		var gid := str(sprite.get_meta("vista_group",""))
		var generated: bool = not gid.is_empty() and mode not in ["authored","opening"]
		if ground or alias == Vistas.land_alias(region):
			check(ground and generated and sprite in view.vista_ground_nodes,
				id + ": landform is tagged, visible and registered")
		elif not generated:
			native_count += 1
		else:
			# These two old PNGs have trees baked into a planted plot. Their
			# internal overlap cannot be detected by any external rectangle test.
			counts_here.baked_crop_trees += int(alias in BAKED_CROP_TREE)
			check(alias not in BAKED_CROP_TREE, id + ": mixed crop/tree sprite " + alias)
			if id == "G006" and gid == "spring_garden_gate":
				nursery.append(alias)
		var rect := sprite.transform * sprite.get_rect()
		var label := "%s/%s %s" % [gid if generated else "native",alias,rect]
		for other in live:
			var other_ground: bool = other.land
			var same: bool = generated and gid == other.gid
			if ground and other_ground:
				counts_here.land_land += 1
			elif ground or other_ground:
				counts_here.land_prop += 1
				counts_here.land_native += int(not generated or not other.generated)
				counts_here.same_group_land_prop += int(same)
			elif generated and other.generated:
				counts_here.prop_prop += 1
				counts_here.same_group_props += int(same)
			else:
				# Hand-authored scenery and retained native props can have
				# deliberately overlapping silhouettes. No legacy-vs-legacy gate.
				continue
			var overlap: Rect2 = rect.intersection(other.rect)
			# Never tolerate field-to-prop or field-to-field penetration.
			# Abutting generated props can incur sub-pixel scale roundoff.
			var epsilon := 0.0 if ground or other_ground else 0.05
			var hit: bool = overlap.size.x > epsilon and overlap.size.y > epsilon
			counts_here.overlaps += int(hit)
			check(not hit, "%s: layer collision %s x %s, intersection=%s" % [
				id, label, other.label, overlap])
		live.append({"label":label,"land":ground,"gid":gid,"generated":generated,"rect":rect})
	audit_planting(id,view,region,live,counts_here)
	if mode == "native_fallback":
		check(native_count > 0, id + ": explicit fallback retains visible scenery")
	if id == "G006" and Vistas.active(region):
		check(mode == "grouped" and counts_here.land_prop > 0 and counts_here.same_group_props > 0,
			id + ": verify both live landforms and prop clusters, not an empty board")
		check("s74_spring_hero_nursery_bed" in nursery and "s74_spring_hero_spring_pear" in nursery,
			id + ": nursery and tree are separate objects in the farmhouse group")
		check(counts_here.spring_prop_clump > 0 and counts_here.spring_land_clump > 0,
			id + ": verify live flowers against both land and props")
	return counts_here

func audit(id: String) -> Dictionary:
	verify_route(id)
	var view = app.main_view
	var region := SceneTheme.region_for_level(app.model.campaign, id)
	var theme: Dictionary = view.route_surface.theme
	var plan: Dictionary = view.vista_plan
	var mode := str(plan.get("mode",""))
	var groups: Array = plan.get("groups",[])
	var authored := id in ["G112","G252"]
	var active := Vistas.active(region)
	var fallback := mode == "native_fallback"
	var should_add := authored or (active and id != "G001" and not fallback)
	var fingerprint := [mode, str(theme.get("ground",{}).get("terrain",""))]
	check(bool(theme.get("opening_vista_active",false)) == (id == "G001"), id + ": opening is exclusive")
	check(bool(theme.get("authored_vista_active",false)) == authored, id + ": authored switch")
	if id == "G001":
		check(mode == "opening", "G001: opening mode")
		fingerprint.append(opening_fingerprint(view))
	elif authored:
		var spec := Vistas.sample(id)
		check(mode == "authored" and not spec.is_empty() and theme.ground.terrain == spec.get("terrain","")
			and view.decor_nodes.size() == spec.get("sprites",[]).size(), id + ": complete authored plate")
	elif active:
		check(fallback or (mode == "curated" if id in BOSSES else mode in ["grouped","edge"]),
			id + ": active mode " + mode)
	else:
		check(mode in ["","legacy_sample"], id + ": no premature rollout")
	check((not groups.is_empty()) == should_add, id + ": no silent fallback or disabled leakage")

	var expected := []
	var ids := []
	var infield := ""
	for row in groups:
		var gid := str(row.id)
		check(not gid.is_empty() and gid not in ids, id + ": unique group " + gid)
		ids.append(gid)
		if row.get("infield",false):
			check(infield.is_empty() and mode == "grouped" and view.sample_route.lanes.size() in [2,3],
				id + ": only one extra cluster on a generated fork")
			infield = gid
			var box: Rect2 = row.rect
			check(box.size.x > 75 and box.get_center().y > 220 and box.get_center().y < 360,
				id + ": coherent mid-board infield")
		var ground: Rect2 = row.ground_rect
		if ground.has_area():
			expected.append([gid, Vistas.land_alias(region), ground, true])
		for part in row.props:
			expected.append([gid, str(part.alias), part.rect, false])
		check(ground.has_area() or not row.props.is_empty(), id + ": real content " + gid)
		if mode == "grouped" and not bool(row.get("ground_only",false)):
			var accents: int = row.props.size() + int(bool(row.get("hand_layout",false)) and ground.has_area())
			check(accents >= 3, id + ": coherent group " + gid)
		if row.has("room"):
			var clearing: Rect2 = row.room
			var hull: Rect2 = row.rect
			check(clearing.encloses(hull) and hull.get_area() < clearing.get_area()*.88,
				id + ": organized clearing with space alongside " + gid)
	if active and id in ["G002","G003"]:
		check(infield == ("spring_pear_orchard" if id == "G002" else "spring_blossom_house"),
			id + ": distinct orchard and seedling house in the opening forks")
		check("open_landform" in ids and groups.size() == 4, id + ": existing field and edge clusters retained")
	var zones := protected_space(id, mode) if should_add else {}
	if should_add and region == "region-02" and is_instance_valid(view.summer_light):
		for pond: Rect2 in view.summer_light.board_plan().ponds:
			zones.blocked.append(pond.grow(9.0))
		for wet: Vector2 in view.route_surface.wetland_cells:
			zones.blocked.append(Rect2(wet-Vector2(55,36),Vector2(110,72)))
		if id == "G100":
			zones.blocked.append(Rect2(0,0,316,540))
	var nprops := 0
	var nland := 0
	for node in view.scenery_under_layer.get_children():
		if not node is Sprite2D or not node.has_meta("vista_group"):
			continue
		var sprite := node as Sprite2D
		var gid := str(sprite.get_meta("vista_group"))
		var alias := str(sprite.get_meta("alias",""))
		var ground := bool(sprite.get_meta("vista_landform",false))
		var rect: Rect2 = sprite.get_meta("board_rect",Rect2())
		var key := [gid,alias,rect,ground]
		var label := "%s/%s/%s %s" % [id,gid,alias,rect]
		check(key in expected, label + ": live sprite belongs to plan")
		expected.erase(key)
		check(sprite.is_visible_in_tree() and sprite.self_modulate.a > 0.0 and sprite.modulate.a > 0.0
			and sprite.texture != null and app.art.texture(alias) != null,
			label + ": visible registered texture")
		if ground:
			nland += 1
			check(sprite in view.vista_ground_nodes and not sprite in view.decor_nodes, label + ": ground kept separate from foreground props")
		else:
			nprops += 1
			check(sprite in view.decor_nodes, label + ": prop tracked")
		if not sprite.has_meta("summer_willow"):
			check((sprite.transform * sprite.get_rect()).is_equal_approx(rect), label + ": rendered pose")
		if should_add:
			var issue := conflict(rect,zones,authored)
			check(issue.is_empty(), label + ": clearance " + issue)
		fingerprint.append([gid,alias,str(rect),ground,sprite.flip_h])
	check(expected.is_empty(), id + ": unrendered " + str(expected))
	check(nland == view.vista_ground_nodes.size() and ((nland + nprops > 0) == should_add), id + ": live additions")
	var layer_counts := audit_layers(id,view,mode,region)
	var drawn := {}
	var evergreen_inside := 0
	for node in view.decor_nodes:
		if node is Sprite2D and node.is_visible_in_tree() and node.texture != null:
			var alias := str(node.get_meta("alias",""))
			drawn[alias] = int(drawn.get(alias,0))+1
			if node.has_meta("snow_holiday_tree"):
				var foot: Vector2 = (node.transform * node.get_rect()).end
				evergreen_inside += int(foot.y >= 115.0 and foot.y <= 465.0)
	return {"mode":mode, "region":region, "groups":ids, "infield":infield, "props":nprops, "landforms":nland,
		"layer_checks":layer_counts,"drawn_aliases":drawn,"evergreen_inside":evergreen_inside,
		"clearing_layout":bool(plan.get("clearings",false) or plan.get("authored_clearing",false)),
		"lanes":app.model.state.battle.route.lanes.size(), "goal":app.model.state.battle.goal.kind,
		"signature":JSON.stringify(fingerprint).sha256_text()}

func repeat_and_restore(id: String) -> void:
	await enter(id)
	var again := audit(id)
	check(again == levels[id], id + ": same layout after re-entry")
	check(app.flush_save() and app.store.save(app.model.state), id + ": isolated disk save")
	var raw := FileAccess.get_file_as_string(app.store.folder + "/save.json")
	check(not raw.is_empty() and not raw.contains("vista_") and not raw.contains("s7_vistas/")
		and not raw.contains("s74_g001_"), id + ": no scene metadata in save")
	var loaded: Variant = app.store.load_state()
	check(loaded is Dictionary and loaded.get("battle",{}).get("level","") == id, id + ": disk resume")
	if not loaded is Dictionary:
		return
	app.model.state = loaded
	app.main_view.rebuild()
	app.main_view.refresh()
	await process_frame
	await process_frame
	var restored := audit(id)
	check(restored == levels[id], id + ": restored layout matches live placement")
	replay[id] = {"reentry":again == levels[id],"disk":restored == levels[id]}

func picture(id: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var file := "vista_" + id + "_prep.png"
	var ok := image != null and not image.is_empty() and image.save_png(output.get_base_dir().path_join(file)) == OK
	check(ok, id + ": native screenshot")
	if ok:
		pictures.append(file)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or "--test-user" not in args or args[0].begins_with("--"):
		push_error("Pass an isolated report path and --test-user")
		quit(2)
		return
	output = args[0]
	for i in range(1,args.size()):
		if args[i].begins_with("--scope="):
			scope = args[i].trim_prefix("--scope=")
		elif args[i] == "--scope" and i+1 < args.size():
			scope = args[i+1]
	if scope not in ["samples","stage","overlap","representatives","all"]:
		push_error("Use --scope=samples|stage|overlap|representatives|all")
		quit(2)
		return
	capture = DisplayServer.get_name() != "headless" and ("--capture" in args or scope in ["samples","overlap"])
	check("--capture" not in args or capture, "Native captures require --visible")
	var start := Time.get_ticks_msec()
	app = AppScene.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	app.model.state.settings.reduced_motion = not capture
	var all_ids: Array = app.model.campaign.ids()
	app.model.state.profile.cleared = all_ids.duplicate()
	app.model.state.profile.campaign_recruits = ["bigmouth","healer","longneck","fog","mushroom","bell","deepseek","claude"]
	check(all_ids.size() == 300, "Official 300-level campaign")
	for i in range(all_ids.size()):
		check(all_ids[i] == "G%03d" % (i+1), "Official contiguous level " + str(i+1))
	if scope in ["overlap","representatives","all"]:
		for i in range(1,7):
			check(Vistas.active("region-%02d" % i), "Region rollout enabled: " + str(i))
	var targets: Array = all_ids
	var capture_ids: Array = REPS
	var repeat_ids := ["G001","G002","G003","G005","G006","G067","G112","G150","G162","G221","G252","G300"]
	match scope:
		"samples":
			targets = SAMPLES + CONTROLS
			capture_ids = SAMPLES
			repeat_ids = SAMPLES
		"stage","representatives":
			targets = REPS
		"overlap":
			targets = OVERLAP
			capture_ids = OVERLAP
			repeat_ids = ["G006","G067"]
	var layer_totals := {}
	var fallback_ids := []
	var rollout_counts := {"active":0,"inactive":0}
	for id in targets:
		await enter(id)
		if app.model.state.battle.level != id:
			continue
		var row := audit(id)
		levels[id] = row
		counts[row.mode] = int(counts.get(row.mode,0)) + 1
		region_counts[row.region] = int(region_counts.get(row.region,0)) + 1
		for counter in row.layer_checks:
			layer_totals[counter] = int(layer_totals.get(counter,0)) + int(row.layer_checks[counter])
		if row.mode == "native_fallback":
			fallback_ids.append(id)
		var key := "active" if id in SAMPLES or Vistas.active(row.region) else "inactive"
		rollout_counts[key] += 1
		if capture and id in capture_ids:
			await picture(id)
		if levels.size() % 50 == 0:
			print("VISTA %d/%d, %d failures" % [levels.size(),targets.size(),failures.size()])
	check(levels.size() == targets.size(), "All requested levels entered")
	if scope == "all":
		for i in range(1,7):
			check(region_counts.get("region-%02d" % i,0) == 50, "50 levels in region " + str(i))
	if scope in ["all","representatives","overlap"]:
		check(int(layer_totals.get("land_native",0)) > 0, "Check landforms against retained native scenery")
		check(int(layer_totals.get("same_group_props",0)) > 0, "Check same-group prop clearances")
	for id in repeat_ids:
		if levels.has(id):
			await repeat_and_restore(id)
	app.audio.stop_all()
	check(app.flush_save(), "Final isolated save worker stopped")
	var report := {"scope":scope,"assertions":assertions,"failures":failures,"enters":enters,
		"unique_levels":levels.size(),"modes":counts,"regions":region_counts,"replay":replay,
		"elapsed_ms":Time.get_ticks_msec()-start,"screenshots":pictures,"levels":levels,
		"layer_checks":layer_totals,"native_fallbacks":fallback_ids,"rollout_counts":rollout_counts,
		"coverage":"Official prep instances + new composition clearance only; not legacy decor, wave or release acceptance."}
	var out := FileAccess.open(output, FileAccess.WRITE)
	if out == null:
		push_error("Cannot write vista gate report")
		quit(2)
		return
	out.store_string(JSON.stringify(report,"\t"))
	out.close()
	print("VISTA scope=%s levels=%d modes=%s checks=%d failures=%d elapsed_ms=%d" % [
		scope,levels.size(),counts,assertions,failures.size(),report.elapsed_ms])
	quit(0 if failures.is_empty() else 1)
