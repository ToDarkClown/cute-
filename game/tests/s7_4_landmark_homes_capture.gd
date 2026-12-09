extends SceneTree
## Visible single-instance capture for S7-4 six-region landmark granaries (31 skins).

const AppScene = preload("res://scenes/garden_guard/app.tscn")
const LandmarkHomes = preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")

var app: Node
var out_dir := ""
var assertions := 0
var failures: Array[String] = []
var captures: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	assertions += 1
	if not condition:
		failures.append(description)
		push_error("S7-4 LANDMARK CAPTURE FAIL: " + description)

func frames(count: int = 4) -> void:
	for _i in range(count):
		await process_frame

func enter_level(level_id: String) -> void:
	app.close_modal()
	app.new_mission(false, level_id)
	app.close_modal()
	await frames(6)

func shoot(name: String, meta: Dictionary = {}) -> void:
	if app.has_method("dismiss_resource_floats"):
		app.dismiss_resource_floats()
	await frames(2)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	var ok := img != null and not img.is_empty() and img.save_png(path) == OK
	check(ok, "capture " + name)
	if ok:
		var row := meta.duplicate()
		row["file"] = name + ".png"
		captures.append(row)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or "--test-user" not in args:
		push_error("Pass report path, output directory, and --test-user.")
		quit(2)
		return
	var report_path := args[0]
	out_dir = args[1]
	DirAccess.make_dir_recursive_absolute(out_dir)

	app = AppScene.instantiate()
	root.add_child(app)
	await frames(6)
	app.model.state.settings.reduced_motion = true
	var all_ids: Array = app.model.campaign.ids()
	app.model.state.profile.cleared = all_ids.duplicate()
	app.model.state.profile.campaign_recruits = ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]

	# 1. G250 warm default vs cold blue shop skin (same frame alignment)
	await enter_level("G250")
	var view: Control = app.main_view
	var warm_lay: Dictionary = view.active_granary_layout()
	await shoot("01_g250_snow_warm_default", {"level": "G250", "skin": view.active_granary_spec().get("skin_id", "")})

	app.model.state.profile.coins = 50000
	var buy_err: String = app.model.buy_and_equip_cosmetic("s74_landmark_home_snow_aurora_cold", "scene_home", {
		"region-05": "s74_landmark_home_snow_aurora_cold",
	})
	check(buy_err.is_empty(), "buy & equip snow aurora cold: " + buy_err)
	view.queue_redraw()
	await frames(6)
	var cold_lay: Dictionary = view.active_granary_layout()
	check(warm_lay.draw_rect == cold_lay.draw_rect, "G250 warm/cold draw_rect identical")
	await shoot("02_g250_snow_aurora_cold", {"level": "G250", "skin": view.active_granary_spec().get("skin_id", "")})

	# Reset snow skin back to default for remaining captures
	app.model.cosmetic_shop.apply_outfit(app.model.state.profile, "scene_home", {})

	# 2. G200 forest default (check tree canopy & threshold)
	await enter_level("G200")
	await shoot("03_g200_forest_default", {"level": "G200", "skin": view.active_granary_spec().get("skin_id", "")})

	# 3. Remaining 4 regional sample defaults
	for row in [
		["04_g050_spring_default", "G050"],
		["05_g100_summer_default", "G100"],
		["06_g150_autumn_default", "G150"],
		["07_g300_ancient_default", "G300"],
	]:
		await enter_level(row[1])
		await shoot(row[0], {"level": row[1], "skin": view.active_granary_spec().get("skin_id", "")})

	# 4. Non-sample global rollout + tall skin check (autumn harvest_bell_gate on G112 + damaged HP)
	await enter_level("G112")
	app.model.buy_and_equip_cosmetic("s74_landmark_home_autumn_harvest_bell_gate", "scene_home", {
		"region-03": "s74_landmark_home_autumn_harvest_bell_gate",
	})
	app.model.state.battle.hp = 4
	view.sync_goal_health()
	view.queue_redraw()
	await frames(6)
	await shoot("08_g112_autumn_bell_tower_damaged", {"level": "G112", "skin": view.active_granary_spec().get("skin_id", ""), "hp": 4})

	# 5. Shop UI: scene_home with region filter & 8,800 gold cards
	await app.open_shop()
	await frames(8)
	var shop: Control = app.shop_view
	check(is_instance_valid(shop), "Shop view opened")
	if is_instance_valid(shop):
		shop.change_scope("scene")
		await frames(4)
		for i in range(shop.targets.item_count):
			if str(shop.targets.get_item_metadata(i)) == "scene_home":
				shop.targets.select(i)
				shop.targets.item_selected.emit(i)
				break
		await frames(6)
		# Filter to region-05 (snow) and select aurora_cold
		for i in range(shop.category_picker.item_count):
			if str(shop.category_picker.get_item_metadata(i)) == "region-05":
				shop.category_picker.select(i)
				shop.category_picker.item_selected.emit(i)
				break
		await frames(4)
		var cold_tile := shop.find_child("Product_s74_landmark_home_snow_aurora_cold", true, false) as Button
		if cold_tile != null:
			cold_tile.pressed.emit()
		await frames(6)
		await shoot("09_shop_scene_home_snow", {"shop": "scene_home", "region": "region-05"})
		app.close_modal()
		await frames(4)

	var report := {"assertions": assertions, "failures": failures, "captures": captures}
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	app.audio.stop_all()
	app.flush_save()
	quit(0 if failures.is_empty() else 1)
