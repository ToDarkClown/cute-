extends SceneTree
## tools/run_s5_runtime.py s7_basket_terminal_test --visible
## Isolated preparation scenes only. Never launch a battle or change campaign files.
const AppScene = preload("res://scenes/garden_guard/app.tscn")
const Routes = preload("res://scripts/garden_guard/s5_routes.gd")
const Terminal = preload("res://scripts/garden_guard/s7_basket_terminal.gd")
const Bounce = preload("res://scripts/garden_guard/s7_4_scenery_bounce.gd")
const Health = preload("res://scripts/garden_guard/s5_goal_health.gd")
const SAMPLES := ["G020", "G090", "G119", "G163", "G226", "G262"]
const BOARD := Rect2(0, 0, 960, 540)
var app: Node
var visible_run := false
var output := ""
var checks := 0
var failures: Array[String] = []
var pictures: Array[String] = []
var levels: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		if failures.size() < 10:
			push_error(label)

func enter(id: String) -> void:
	app.close_modal()
	app.new_mission(false, id)
	app.paused = true
	app.close_modal()
	app.clear_notice()
	app.dismiss_resource_floats()
	await process_frame
	await process_frame
	check(app.model.state.battle.level == id and app.model.state.battle.phase == "prep", id + ": prep")

func capture(id: String) -> void:
	if not visible_run:
		return
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var name := "basket_" + id + ".png"
	var saved := picture != null and not picture.is_empty() and picture.save_png(output.get_base_dir().path_join(name)) == OK
	check(saved, id + ": native frame")
	if saved:
		pictures.append(name)

func audit(id: String) -> void:
	var view = app.main_view
	var surface = view.route_surface
	var model = app.model
	var b: Dictionary = model.state.battle
	var reference := Routes.resolve(model.campaign.level(id).recipe, "A", true)
	check(JSON.stringify(b.route, "", true) == JSON.stringify(reference, "", true), id + ": official route, lanes and pads")
	check(surface.basket_terminals and b.goal.hp == [6, 6], id + ": dual HP")
	for lane in reference.lanes.size():
		var endpoint := Vector2(844, 200 if lane % 2 == 0 else 368)
		var real: Vector2 = model.enemy_position({"lane":lane, "distance":model.path_length(lane)})
		check(real.is_equal_approx(endpoint) and surface.actor_routes[lane].points[-1] == endpoint, id + ": true endpoint")
		var lane_points: PackedVector2Array = surface.lanes[lane]
		var drawn: PackedVector2Array = surface._extend_ends(surface._rounded(lane_points, surface.CORNER_RADIUS))
		check(drawn[-1] == endpoint + Vector2(48, 0) and lane_points[-1] == endpoint, id + ": extension is visual only")
	var snowy := id in ["G206","G223","G226","G229"]
	check(surface.visual_theme_id.contains("snow") == snowy, id + ": regional variant")
	var tex: Texture2D = app.art.texture("s74_basket_snow" if snowy else "s74_basket_harvest")
	check(tex != null, id + ": imported basket")
	if tex == null:
		return
	var win: PackedVector2Array = app.outcome_targets(b, true)
	for lane in 2:
		var point := Vector2(844, 200 if lane == 0 else 368)
		var names: Array = b.get("mechanics", {}).get("dual", {}).get("names", ["上筐", "下筐"])
		var font: Font = app.ui_theme.default_font
		for size in [12, 13]:
			var text_width := font.get_string_size(names[lane], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			var hp_width := font.get_string_size("6/6", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			check(text_width <= Health.DUAL_TITLE_SPACE and text_width + 5 + hp_width <= 84, id + ": full title + HP")
		var plate := Rect2(point + Terminal.PLATE - Vector2(59, 18), Vector2(118, 36))
		check(view._atmosphere_prop_footprints().any(func(box): return box.encloses(plate)), id + ": atmosphere protects plate")
		var focus := point + Terminal.FOCUS
		check(BOARD.encloses(plate) and win.has(view.board.position + focus), id + ": plate & victory focus")
		var fail := b.duplicate(true)
		fail.goal.result = "basket_lost"
		fail.goal.hp[lane] = 0
		var loss: PackedVector2Array = app.outcome_targets(fail, false)
		check(loss == PackedVector2Array([view.board.position + focus]), id + ": defeat focus")
		var foot := point + Terminal.FOOT
		for pose: Vector3 in Bounce.TRACK:
			var rect := Bounce.anchored_rect(Terminal.deck_rect(foot, tex), foot, Vector2(pose.y, pose.z))
			check(BOARD.encloses(rect) and not rect.intersects(plate) and is_equal_approx(rect.end.y, foot.y),
				id + ": bounce grounded & clear of plate")
		if visible_run:
			var key := "basket_%d" % lane
			check(view.scenery_feedback.pick_flat(focus) == key, id + ": alpha-tested click")
			check(view.scenery_feedback._hits.get(key, {}).get("texture") == tex, id + ": drawn art")
	levels.append(id)

func solid(image: Image, rect: Rect2, point: Vector2) -> bool:
	if not rect.has_point(point):
		return false
	var pixel := Vector2i((point - rect.position) / rect.size * Vector2(image.get_size()))
	return image.get_pixelv(pixel).a > .5

func audit_shop_seams() -> void:
	# Empty decks are shorter than the built-in basket. Check the composite
	# against the painted end of the road even at peak squash and stretch.
	for skin in ["crate", "crock", "hamper", "leafwrap", "trug", "tub"]:
		var tex: Texture2D = app.cosmetic_visuals.scene_texture("scene_basket", "scene_basket_" + skin)
		check(tex != null, "Shop skin: " + skin)
		if tex == null:
			continue
		var body := tex.get_image()
		for snowy in [true, false]:
			var base: Texture2D = app.art.texture(Terminal.base_alias(snowy, true))
			if base == null:
				continue
			var deck := base.get_image()
			var foot := Terminal.FOOT
			for pose: Vector3 in Bounce.TRACK:
				var shape := Vector2(pose.y, pose.z)
				var skin_box := Terminal.skin_rect(foot, shape)
				var dock_box := Terminal.empty_dock_rect(foot)
				var covered := true
				for x in range(40, 49):
					for y in range(-19, 20):
						var p := Vector2(x, y)
						if not solid(deck, dock_box, p) and not solid(body, skin_box, p):
							covered = false
				check(covered, "Road end covered by %s + dock (%s), %s" % [skin, snowy, shape])

func variants() -> void:
	var model = app.model
	var b: Dictionary = model.state.battle
	var outfit: Dictionary = model.state.profile.cosmetics.equipped
	var previous := outfit.duplicate(true)
	var hp: Array = b.goal.hp.duplicate()
	var large: bool = model.state.settings.large_text
	model.state.settings.large_text = true
	b.goal.hp[0] = 2
	app.main_view.sync_goal_health()
	app.main_view.queue_redraw()
	await process_frame
	await capture("G226_damage_large")
	check(app.main_view.goal_health[0].hp == 2 and app.main_view.goal_health[1].hp == 6, "Independent damage HUD")
	outfit.scene_basket = {"skin":"scene_basket_hamper"}
	app.main_view.queue_redraw()
	await process_frame
	await capture("G226_hamper")
	if visible_run:
		var image: Texture2D = app.cosmetic_visuals.scene_texture("scene_basket", "scene_basket_hamper")
		check(image != null and app.main_view.scenery_feedback._hits.get("basket_1", {}).get("texture") == image, "Paid skin on bare dock")
		audit_shop_seams()
		outfit.scene_basket = {"skin":"scene_basket_leafwrap"}
		app.main_view.queue_redraw()
		await process_frame
		await capture("G226_leafwrap")
	model.state.profile.cosmetics.equipped = previous
	model.state.settings.large_text = large
	b.goal.hp = hp
	app.main_view.sync_goal_health()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or "--test-user" not in args or args[0].begins_with("--"):
		quit(2)
		return
	output = args[0]
	visible_run = DisplayServer.get_name() != "headless"
	app = AppScene.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	var ids: Array = app.model.campaign.ids()
	app.model.state.profile.cleared = ids.duplicate()
	for alias in ["s74_basket_harvest", "s74_basket_snow", "s74_basket_dock", "s74_basket_dock_snow"]:
		check(app.art.texture(alias) != null, alias + ": imported")
	for id in ids:
		if app.model.campaign.level(id).goal != "dual":
			continue
		await enter(id)
		if id in SAMPLES:
			await capture(id)
		audit(id)
		if id == "G226":
			await variants()
	check(levels.size() == 25, "All 25 current dual levels")
	await enter("G212")
	check(not app.main_view.route_surface.basket_terminals, "No carry-over to G212")
	app.audio.stop_all()
	check(app.flush_save(), "Isolated save worker stopped")
	var out := FileAccess.open(output, FileAccess.WRITE)
	if out == null:
		quit(2)
		return
	out.store_string(JSON.stringify({"assertions":checks,"failures":failures,"screenshots":pictures,"levels":levels}, "\t"))
	out.close()
	print("BASKETS %d levels, %d checks, %d failures" % [levels.size(),checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
