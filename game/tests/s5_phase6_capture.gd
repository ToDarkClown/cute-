extends SceneTree
## S5 sixth-phase visual evidence. Every frame is the shipped renderer: the
## hub, the map, the shop and the battle are driven through the real views.
## Run: godot --path game --script res://tests/s5_phase6_capture.gd -- <report.json>

var app: Node
var folder := ""
var failures: Array[String] = []
var manifest := {"frames": [], "notes": []}
const ROSTER := ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 4) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String, group: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null:
		failures.append("capture " + label)
		return
	image.save_png(folder.path_join(label + ".png"))
	manifest.frames.append({"file": label + ".png", "group": group})

func open_level(id: String, roster: Array = []) -> void:
	var m = app.model
	if not m.start_mission(false, id):
		failures.append("open " + id)
		return
	app.paused = true
	app.accumulator = 0.0
	m.state.battle.food = 160
	app.main_view.rebuild()
	var capacity: int = mini(m.map_data().pads.size(), m.team_cap())
	for index in range(mini(roster.size(), capacity)):
		m.place(roster[index], index)
	app.main_view.sync_actors()
	app.main_view.refresh()

func run() -> void:
	var report := OS.get_cmdline_user_args()[0]
	folder = report.get_base_dir().path_join("phase6")
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1600, 900)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://phase6_capture_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	for id in app.model.campaign.levels:
		if id not in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(id)
			app.model.unlock_clear(id)
	app.model.state.profile.unlocked.assign(ROSTER)

	# 1. Arcade hub: nine stalls, wooden sign, canopy, categories.
	app.open_arcade_hub()
	await frames(10)
	await shoot("01_hub_full", "hub")
	var feature_hit := app.arcade_hub.find_child("Arcade_play_bubble", true, false) as Button
	if feature_hit != null:
		var motion := InputEventMouseMotion.new()
		motion.position = feature_hit.get_global_rect().get_center()
		root.push_input(motion, true)
		await create_timer(.35).timeout
		await shoot("02_hub_featured_hover", "hub")
		motion.position = Vector2(4, 4)
		root.push_input(motion, true)
		await frames(6)
	var hover_card := app.arcade_hub.find_child("ArcadeCard_play_bubble", true, false) as Control
	if hover_card != null:
		var hit := hover_card.find_child("Arcade_play_bubble", true, false) as Button
		if hit != null:
			hit.mouse_entered.emit()
			await create_timer(.25).timeout
			await shoot("03_hub_hover", "hub")
			hit.mouse_exited.emit()
			await frames(4)
	app.close_arcade_hub()
	await frames(6)

	# 2. Main maps with the new ground anchors and shadows.
	for id in ["G001", "G002", "G098"]:
		await open_level(id, ROSTER)
		await frames(10)
		await shoot("04_map_" + id, "map")

	# 3. Pad states: idle, hover, selected guardian, deployed.
	await open_level("G001", [])
	await frames(8)
	await shoot("05_pad_idle", "pad")
	var pad_point: Vector2 = app.model.pad_position(1)
	var motion := InputEventMouseMotion.new()
	motion.position = app.main_view.board.get_global_transform_with_canvas() * pad_point
	root.push_input(motion, true)
	await frames(6)
	await shoot("05_pad_hover", "pad")
	app.main_view.selected = "bigmouth"
	app.main_view.selected_guard_id = -1
	app.main_view.refresh()
	await frames(6)
	await shoot("06_pad_deploy_preview", "pad")
	app.main_view.cancel_drag()
	await open_level("G001", ROSTER)
	await frames(8)
	await shoot("07_pad_deployed", "pad")

	# 4. Shop: purchase-and-wear states.
	app.model.state.profile.coins = 60000
	await app.open_shop()
	await frames(8)
	var shop = app.shop_view
	await shoot("08_shop_guardian", "shop")
	var product = shop.grid.find_child("Product_straw_hat", false, false)
	if product != null:
		await _click(shop, product)
		await frames(6)
		await shoot("09_shop_buy_and_wear", "shop")
	await _click(shop, shop.buy_button)
	await frames(8)
	await shoot("10_shop_in_use", "shop")
	app.model.state.profile.coins = 0
	await _click(shop, shop.grid.find_child("Product_night_cap", false, false))
	await frames(6)
	await shoot("11_shop_not_enough_coins", "shop")
	app.model.state.profile.coins = 60000
	shop.target = "claude"
	shop.change_scope("guardian")
	await frames(6)
	await shoot("12_shop_claude", "shop")
	shop.change_scope("scene")
	await frames(6)
	await shoot("13_shop_scene", "shop")
	shop.change_scope("toys")
	await frames(6)
	await shoot("14_shop_toys", "shop")
	app.close_modal()
	await frames(6)

	# 5. Bought barn skins on the real map.
	await open_level("G001", ROSTER)
	for id in ["s74_landmark_home_spring_pear_glass_bloom", "s74_landmark_home_spring_mint_roof_vent", "s74_landmark_home_spring_honey_seed_exchange"]:
		if id not in app.model.state.profile.cosmetics.owned:
			app.model.state.profile.cosmetics.owned.append(id)
		app.model.state.profile.cosmetics.equipped["scene_home"] = {"region-01": id}
		app.main_view.refresh()
		await frames(6)
		await shoot("15_barn_" + id, "scene_skin")
	app.model.state.profile.cosmetics.equipped.erase("scene_home")
	app.main_view.refresh()
	await frames(6)

	# 6. Equipped guardian in battle, then 1x / 3x motion.
	var hats := ["straw_hat"]
	for id in hats:
		if id not in app.model.state.profile.cosmetics.owned:
			app.model.state.profile.cosmetics.owned.append(id)
	app.model.state.profile.cosmetics.equipped["bigmouth"] = {"head": "straw_hat"}
	await open_level("G098", ROSTER)
	app.main_view.sync_actors()
	await frames(10)
	await shoot("16_guard_skin_prep", "battle")
	for speed_index in [0, 3]:
		var tag := "1x" if speed_index == 0 else "3x"
		await open_level("G098", ROSTER)
		app.model.state.settings.main_speed_index = speed_index
		app.paused = false
		app.start_or_resume()
		app.paused = false
		await frames(26)
		for step in range(3):
			await shoot("17_battle_%s_%02d" % [tag, step], "battle_" + tag)
			await frames(14)
		app.paused = true
	app.model.state.settings.main_speed_index = 0

	# 7. Save round-trip.
	app.model.state.profile.cosmetics.equipped["bigmouth"] = {"head": "straw_hat"}
	app.pending_save = app.model.state.duplicate(true)
	app.poll_save()
	await frames(6)
	app.flush_save()
	var reloaded: Dictionary = app.store.load_state()
	manifest.notes.append("save round-trip head=" + str(reloaded.profile.cosmetics.equipped.get("bigmouth", {}).get("head", "")))
	manifest.notes.append("save round-trip owned straw_hat=" + str("straw_hat" in reloaded.profile.cosmetics.owned))

	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"failures": failures, "frames": manifest.frames.size(), "manifest": manifest}, "\t"))
	output.close()
	print("PHASE6_CAPTURE ", manifest.frames.size(), " frames")
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)

func _click(shop, control) -> void:
	if control == null or not is_instance_valid(control):
		return
	shop.scroll.ensure_control_visible(control)
	await frames(4)
	var event := InputEventMouseButton.new()
	event.position = control.get_global_rect().get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	control.get_window().push_input(event, true)
	event.pressed = false
	control.get_window().push_input(event, true)
	await frames(4)
