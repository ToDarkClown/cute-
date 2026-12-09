extends SceneTree
## Production app, official maps, and the real cosmetic/save APIs.

const AppScene = preload("res://scenes/garden_guard/app.tscn")
const SceneTheme = preload("res://scripts/garden_guard/s5_scene_theme.gd")
const LEVELS := {"G001": "M01", "G031": "M02", "G066": "M03"}
const SKIN := "s74_landmark_home_summer_double_blue_mill"
const SKIN_REGION := "region-02"

var app: Node
var assertions := 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []
var captures: Array[String] = []
var output_path: String

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	assertions += 1
	if not condition:
		failures.append(description)

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := output_path.get_base_dir().path_join(label + ".png")
	var written := image != null and not image.is_empty() and image.save_png(path) == OK
	check(written, "viewport capture " + label)
	if written:
		captures.append(path.get_file())

func verify_scene(level_id: String, map_id: String, label: String) -> void:
	var battle: Dictionary = app.model.state.battle
	var view: Control = app.main_view
	var expected := SceneTheme.resolve_battle_theme(app.model, battle, app.art)
	check(app.model.level().id == level_id and app.model.level().map == map_id, label + " resolved official level")
	check(battle.map == map_id and view.route_surface.surface_id == map_id, label + " battle and surface select same map")
	check(view.scene_key.ends_with("|" + map_id) and view.route_surface.theme == expected, label + " theme is part of view cache")
	check(view.route_surface.lanes.size() == battle.route.lanes.size(), label + " rendered route count")
	var ground: Dictionary = expected.ground
	var base: Texture2D = app.art.texture(ground.base)
	var tile_alias := str(ground.get("tile", ""))
	check(base != null and (tile_alias.is_empty() or app.art.texture(tile_alias) != null), label + " themed base and material load")
	check(view.route_surface.palette[0] == Color(ground.wash[0]), label + " resolved palette")
	var style := SceneTheme.detail_style(expected)
	check(view.ground_details.all(func(point): return point.z == style), label + " themed ground details")
	var decor: Array = view.decor_nodes.map(func(node): return node.get_meta("alias"))
	observations.append({"transition": label, "level": level_id, "map": battle.map,
		"theme": expected.id, "base": ground.base, "base_path": base.resource_path if base != null else "",
		"road": expected.road, "decor": decor, "detail_style": expected.detail.style,
		"scene_key": view.scene_key, "board_size": [view.board.size.x, view.board.size.y],
		"window_size": [root.size.x, root.size.y]})

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		push_error("Use an isolated test environment and pass the report path plus --test-user.")
		quit(2)
		return
	output_path = args[0]
	app = AppScene.instantiate()
	root.add_child(app)
	await process_frame
	app.model.state.settings.reduced_motion = true
	# Only the profile fixture marks prerequisites complete. Each map enters
	# through the same mission action as the campaign selector.
	var campaign_ids: Array = app.model.campaign.ids()
	check(app.model.campaign.level("G005").map == "M02" and app.model.campaign.level("G009").map == "M03",
		"all three themes already appear in the first official chapter")
	app.model.state.profile.cleared = campaign_ids.slice(0, campaign_ids.find("G066"))
	for level_id in LEVELS:
		var map_id: String = LEVELS[level_id]
		app.new_mission(false, level_id)
		await process_frame
		verify_scene(level_id, map_id, "enter_" + map_id)
		await capture("campaign_" + map_id)

	var old_seed: int = app.model.state.battle.seed
	app.retry_current_mission()
	await process_frame
	check(app.model.state.battle.seed == old_seed, "retry preserves mission seed")
	verify_scene("G066", "M03", "retry_M03")
	await capture("retry_M03")

	var theme_key: String = app.main_view.scene_key
	# This fixture tests the storefront and theme layers, independently of
	# battle balance or how a player acquired the price of the cosmetic.
	var price: int = app.model.cosmetic_shop.by_id[SKIN].price
	var coins: int = app.model.state.profile.coins
	if coins < price:
		app.model.add_coins(price - coins)
	var purchase: String = app.model.buy_and_equip_cosmetic(SKIN, "scene_home", {SKIN_REGION: SKIN})
	check(purchase.is_empty(), "buy and equip via cosmetic transaction " + purchase)
	check(app.commit(), "refresh purchased scene skin")
	await process_frame
	check(app.cosmetic_visuals.scene_equipped(app.model.state.profile, "scene_home", SKIN_REGION) == SKIN, "warehouse skin equipped")
	check(app.main_view.scene_key == theme_key, "object skin does not invalidate environment")
	verify_scene("G066", "M03", "skin_M03")
	await capture("skin_M03")

	check(app.flush_save() and app.store.save(app.model.state), "persist the current official mission")
	var saved: Variant = app.store.load_state()
	check(saved is Dictionary, "read the battle snapshot")
	if saved is Dictionary:
		app.model.state = saved
		app.main_view.rebuild()
		await process_frame
		check(app.cosmetic_visuals.scene_equipped(app.model.state.profile, "scene_home", SKIN_REGION) == SKIN, "warehouse skin survives disk reload")
		verify_scene("G066", "M03", "reload_M03")
		await capture("reload_M03")

	var report := {"assertions": assertions, "failures": failures,
		"headless": DisplayServer.get_name() == "headless", "observations": observations,
		"captures": captures}
	var file := FileAccess.open(output_path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write theme test report " + output_path)
		quit(2)
		return
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify({"assertions": assertions, "failures": failures, "captures": captures}))
	app.audio.stop_all()
	app.flush_save()
	quit(0 if failures.is_empty() else 1)
