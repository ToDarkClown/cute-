extends SceneTree

const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")
const Garden = preload("res://scripts/garden_guard/s5_garden.gd")
var assertions := 0
var failures: Array[String] = []
var app: Node

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		push_error(message)

func check_model() -> void:
	var model := Model.new()
	var store := Store.new()
	store.folder = "user://test_garden_crops"
	var harvests := {"leafy": [1, 1, 4], "carrot": [1, 2, 3], "daikon": [2, 2, 5],
		"tomato": [2, 3, 4], "edamame": [3, 4, 5], "pumpkin": [3, 3, 6]}
	const PLOT := 1
	for id in harvests:
		model.state = model.fresh()
		model.state.profile.crops = harvests.keys()
		model.start_mission()
		model.farm(PLOT, false, id)
		var battle: Dictionary = model.state.battle
		var spec: Dictionary = model.crop(id)
		check(battle.plot_crops[PLOT] == id and battle.plots[PLOT] == 0, id + " can be planted in tower defense")
		check(store.valid(model.state), store.error)
		check(spec.main_waves == harvests[id][0], id + " keeps its original maturity time")
		for wave in spec.main_waves:
			battle.wave = wave
			battle.phase = "battle"
			model.finish_wave()
		check(model.mature(PLOT), id + " matures by defending waves")
		battle.phase = "prep"
		var expected: int = harvests[id][1]
		check(model.plot_harvest_food(PLOT) == expected, id + " previews the ordinary harvest")
		var food: int = battle.food
		model.farm(PLOT, false, id)
		check(battle.food == food + expected and battle.plots[PLOT] == -1, id + " grants the ordinary harvest")

	model.state = model.fresh()
	model.state.profile.cleared.append("G021")
	model.state.profile.crops = harvests.keys()
	# Plant all six crops using the supported prior-profile seed permissions.
	model.state.profile.campaign_legacy_systems = {"crops": harvests.keys(), "tools": [], "third_plot": false}
	check(model.start_mission(false, "G022") and model.is_fertile_plot(PLOT), "campaign has a fertile second plot")
	var fertile_battle: Dictionary = model.state.battle
	const S7_FERTILE := {"leafy": 2, "carrot": 2, "daikon": 5, "tomato": 5, "edamame": 8, "pumpkin": 8}
	for id in harvests:
		model.farm(PLOT, false, id)
		fertile_battle.plots[PLOT] = harvests[id][0]
		var expected: int = S7_FERTILE[id]
		var food: int = fertile_battle.food
		check(model.plot_harvest_food(PLOT) == expected, id + " previews the fertile harvest")
		model.farm(PLOT, false, id)
		check(fertile_battle.food == food + expected and fertile_battle.plots[PLOT] == -1, id + " grants the fertile harvest")

	model.state = model.fresh()
	model.start_mission()
	var profile: Dictionary = model.state.profile
	var camp: Dictionary = model.state.camp
	model.state.mode = "garden"
	camp.active_wish = ""
	camp.crop = false
	camp.auto_care = true
	camp.auto_mode = "fixed"
	camp.auto_seed = "tomato"
	var before_zero: Dictionary = camp.duplicate(true)
	model.camp_tick(0)
	check(camp == before_zero, "zero time does not sow, water or award production")
	model.camp_tick(.01)
	check(camp.crop and camp.crop_id == "tomato" and not camp.watered, "auto planting sows the selected vegetable")
	model.camp_tick(.01)
	check(camp.watered and is_equal_approx(camp.remaining, model.crop("tomato").desktop_seconds - 15.01), "auto planting waters only once")
	camp.remaining = 0.0
	model.camp_tick(.01)
	check(camp.crop and profile.garden_harvests == 0, "early tending leaves a ripe crop for manual harvest")
	profile.cleared.append("G042")
	model.add_coins(12000)
	check(model.buy_growth("caretaker", 1), "purchase automatic harvesting through the G042 offer")
	camp.remaining = 1.0
	model.camp_tick(1)
	check(camp.crop and camp.materials.tomato == 1 and profile.garden_harvests == 1, "auto planting puts harvest in storage once and resows")
	camp.remaining = 0.0
	camp.materials.tomato = Garden.CAPACITY - 1
	profile.supply = 3
	for i in range(900):model.camp_tick(2.0)
	check(camp.crop and camp.materials.tomato == Garden.CAPACITY and profile.garden_harvests == 2,
		"automatic harvesting adds one vegetable at high stock even with full supplies")
	check(camp.crop and camp.crop_id == "tomato", "automation keeps planting at the numeric inventory cap")
	camp.remaining = 0.0
	for i in range(900):model.camp_tick(2.0)
	check(camp.crop and camp.materials.tomato == Garden.CAPACITY and profile.garden_harvests == 3,
		"automatic harvest replants at the cap without overflowing stock")
	var shop = model.cosmetic_shop
	var item := "scene_basket_leafwrap"
	var coins: int = profile.coins
	check(shop.purchase(profile, item, camp.materials).is_empty(), "a new vegetable pays for a scene item")
	check(camp.materials.tomato == Garden.CAPACITY - 3 and profile.coins == coins, "exchange deducts vegetables only")
	check(not shop.purchase(profile, item, camp.materials).is_empty() and camp.materials.tomato == Garden.CAPACITY - 3,
		"repeat exchange cannot deduct twice")
	camp.materials.root = Garden.CAPACITY
	check(store.save(model.state), store.error)
	var loaded: Dictionary = store.load_state()
	check(loaded.camp.materials.root == Garden.CAPACITY and loaded.camp.materials.tomato == Garden.CAPACITY - 3
		and loaded.camp.auto_seed == "tomato" and item in loaded.profile.cosmetics.owned,
		"high stock for original and new vegetables survives reload with the plan and purchase")
	var old := model.fresh()
	for id in Garden.NEW_CROPS:
		old.camp.materials.erase(id)
		old.profile.crops.erase(id)
	old.camp.materials.bean = 2
	check(store.valid(old), store.error)
	var migrated := model.migrate(old)
	check(migrated.camp.materials.bean == 2 and migrated.camp.materials.pumpkin == 0
		and "carrot" in migrated.profile.crops, "migration adds seeds and empty storage while preserving old stock")
	var corrupt := model.state.duplicate(true)
	corrupt.camp.materials.pumpkin = Garden.CAPACITY + 1
	check(not store.valid(corrupt), "save rejects inventory above capacity")

	for kind in model.Cosmetics.ARCADE_TOKENS:
		var reward: Dictionary = model.Cosmetics.ARCADE_TOKENS[kind]
		check(not shop.purchase(profile, reward.item).is_empty(), "exchange rejects insufficient arcade items")
		check(model.camp_goals.start_activity(kind), "start qualifying arcade game")
		camp.activity.score = reward.score - 1
		model.camp_goals.finish_activity()
		check(not camp.activity_result.has("token_earned"), "a score below the threshold earns no token")
		for round_index in reward.cost:
			check(model.camp_goals.start_activity(kind), "start arcade round for token %d" % round_index)
			camp.activity.score = reward.score
			model.camp_goals.finish_activity()
			model.camp_goals.finish_activity()
			check(camp.activity_result.get("token_earned") == true and profile.arcade_tokens[kind] == round_index + 1,
				"a qualifying arcade round grants exactly one item")
		check(store.save(model.state), store.error)
		var saved: Dictionary = store.load_state()
		check(saved.profile.arcade_tokens[kind] == reward.cost and saved.camp.activity_result.token_earned,
			"arcade items and result survive reload")
		var balance: int = profile.coins
		check(shop.purchase(profile, reward.item).is_empty() and profile.arcade_tokens[kind] == 0
			and profile.coins == balance and reward.item in profile.cosmetics.owned, "exchange spends only the arcade items")
		check(not shop.purchase(profile, reward.item).is_empty(), "exchange cannot be repeated for owned stock")
	var old_profile := model.state.duplicate(true)
	old_profile.profile.erase("arcade_tokens")
	check(store.valid(old_profile) and model.migrate(old_profile).profile.arcade_tokens.is_empty(), "older saves start with empty token inventory")
	var bad_profile := model.state.duplicate(true)
	bad_profile.profile.arcade_tokens.play_ball = -1
	check(not store.valid(bad_profile), "negative token inventory is rejected")

	camp.auto_mode = "wish"
	camp.materials.root = 0
	camp.crop = false
	camp.remaining = 0.0
	model.camp_goals.select_wish("wish_bigmouth_1")
	model.camp_farm("daikon")
	camp.remaining = 0.0
	model.camp_farm()
	check(camp.materials.root == 1 and model.camp_goals.need("root") == 1, "harvest goes directly to the warehouse with a wish active")
	model.camp_tick(.01)
	check(camp.materials.root == 0 and model.camp_goals.need("root") == 0 and camp.crop and camp.crop_id == "daikon",
		"following a wish uses stock first, then continues planting while waiting for the interaction")
	model.camp_goals.action("pet")
	check(model.camp_goals.ready() and model.camp_goals.claim(), "a wish remains claimable after stock delivery")
	check(camp.decor_slots.values().all(func(id): return id.is_empty()) and not "s4_photo_bigmouth" in profile.decor,
		"a claimed photo stays in the album")
	camp.active_wish = ""
	camp.crop = false
	var cycle: int = camp.cycle
	model.camp_tick(.01)
	model.camp_tick(.01)
	check(camp.crop and camp.watered and camp.cycle == cycle + 1, "an empty plot sows and waters without an active wish")
	camp.remaining = 0
	for i in range(901):model.camp_tick(2.0)
	check(camp.crop and camp.cycle == cycle + 2, "automation harvests and reseeds without input")

func check_production() -> void:
	# Every crop must advance on a real time step, and the three bought plots
	# must run or rest independently of the original field.
	var model := Model.new()
	model.state = model.fresh()
	model.state.mode = "garden"
	var profile: Dictionary = model.state.profile
	profile.crops = ["leafy", "daikon", "edamame", "carrot", "tomato", "pumpkin"]
	var camp: Dictionary = model.state.camp
	camp.auto_care = false
	for id in profile.crops:
		camp.crop = false
		camp.watered = false
		camp.remaining = 0.0
		model.camp_farm(id)
		var full := float(model.crop(id).desktop_seconds)
		check(camp.crop and camp.crop_id == id and is_equal_approx(camp.remaining, full),
			id + " plants with its own desktop duration")
		model.camp_tick(1.0)
		check(is_equal_approx(camp.remaining, full - 1.0), id + " advances on a positive step")
		check(not camp.watered and camp.crop, id + " stays unwatered without input")
	camp.crop = false
	camp.remaining = 0.0
	model.camp_tick(1.0)
	check(not camp.crop and camp.auto_status.contains("已关闭"), "auto planting off leaves the field empty")

	model.add_coins(200000)
	for i in 3:
		check(model.camp_goals.buy_plot(), "production plot %d bought" % (i + 1))
	if not "G042" in profile.cleared:profile.cleared.append("G042")
	check(model.buy_growth("caretaker", 1), "expansion plots have the purchased auto-harvest tier")
	check(model.camp_goals.production_plots().size() == 3, "three expansion plots are recorded")
	camp.auto_care = false
	camp.auto_mode = "fixed"
	camp.auto_seed = "carrot"
	camp.crop = false
	camp.remaining = 0.0
	var plots: Array = model.camp_goals.production_plots()
	plots[0].auto = true
	plots[1].auto = false
	plots[2].auto = true
	var before_zero: Array = plots.duplicate(true)
	model.camp_tick(0)
	check(plots == before_zero, "zero time leaves every expansion plot untouched")
	model.camp_tick(.01)
	check(plots[0].crop_id == "carrot" and plots[2].crop_id == "carrot" and plots[1].crop_id.is_empty(),
		"each expansion plot keeps its own auto switch")
	check(is_equal_approx(float(plots[0].remaining), float(model.crop("carrot").desktop_seconds)),
		"a fresh expansion plot starts at the crop duration")
	var coins: int = profile.coins
	var harvests: int = profile.garden_harvests
	for i in 62:
		model.camp_tick(2.0)
	check(plots[0].harvested == 1 and plots[2].harvested == 1 and plots[1].harvested == 0,
		"each auto plot harvests once after a full growth cycle")
	check(profile.garden_harvests == harvests + 2,
		"two auto plots credit two harvests and the resting plot none")
	check(profile.coins == coins + 2 * model.Economy.harvest(int(model.crop("carrot").desktop_seconds)),
		"the auto plots credit the unified wallet exactly once each")
	plots[1].auto = true
	model.camp_tick(.01)
	check(plots[1].crop_id == "carrot", "enabling a plot starts its own planting")
	plots[1].auto = false
	plots[1].crop_id = ""
	plots[1].remaining = 0.0
	model.camp_tick(.01)
	check(plots[1].crop_id.is_empty(), "disabling a plot stops it again")
	camp.auto_mode = "wish"
	camp.materials.root = 0
	camp.active_wish = "wish_bigmouth_1"
	plots[1].auto = true
	plots[1].crop_id = ""
	plots[1].remaining = 0.0
	model.camp_tick(.01)
	check(plots[1].crop_id == "daikon", "wish mode sows what the active wish still needs")
	camp.active_wish = ""

func frames() -> void:
	for i in 4:
		await process_frame

func find_title(node: Node, title: String) -> Control:
	if node is Button or node is Label:
		if node.text == title and node.is_visible_in_tree():
			return node
	for child in node.get_children():
		var found := find_title(child, title)
		if found != null:
			return found
	return null

func click(window: Window, control: Control, button := MOUSE_BUTTON_LEFT) -> void:
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	window.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = button
		event.pressed = pressed
		window.push_input(event, true)
	await frames()

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var window: Window = app.manage_window if app.manage_open() else app.companion_menu if app.companion_menu.visible else app.companion_window
	var filename := OS.get_cmdline_user_args()[0].get_base_dir() + "/s5_garden_" + name + ".png"
	window.get_texture().get_image().save_png(filename)

func check_window() -> void:
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames()
	app.switch_mode("garden")
	await frames()
	var camp: Dictionary = app.model.state.camp
	var garden_window: Window = app.companion_window
	var menu: Window = app.companion_menu
	camp.active_wish = ""
	camp.crop = false
	app.model.camp_farm("carrot")
	var plot: Button = app.desktop_view.garden_plot_button
	var original_time: float = camp.remaining
	await click(garden_window, plot)
	check(camp.watered and camp.remaining <= original_time - 15.0, "left-click on a growing crop waters it")
	await shot("watering")
	camp.watered = false
	await click(garden_window, app.desktop_view.garden_plot_button, MOUSE_BUTTON_RIGHT)
	var water := find_title(app.manage_center, "浇水")
	check(is_instance_valid(water), "right-click crop card includes watering")
	if is_instance_valid(water):
		await click(app.manage_window, water)
		check(camp.watered, "watering works from the context card")
	app.close_manage_center()
	camp.materials.tomato = 2
	app.model.state.settings.large_text = true
	app.refresh_text_size()
	await click(garden_window, app.desktop_view.garden_menu_button)
	var manage: Window = app.manage_window
	await click(manage, find_title(manage, "仓库与料理"))
	check(find_title(manage, "胡萝卜") != null and find_title(manage, "番茄") != null
		and find_title(manage, "南瓜") != null, "warehouse cards include the three new vegetables")
	check(find_title(manage, "2 份") != null, "warehouse displays actual stock at large text size")
	camp.materials.tomato = 123456789
	await create_timer(0.3).timeout
	check(find_title(manage, "123456789 份") != null, "warehouse displays high stock while it is open")
	await shot("warehouse")
	app.close_manage_center()
	app.model.state.settings.large_text = false
	app.refresh_text_size()

	var shown_sizes: Array[Vector2i] = []
	var capture_open := func():
		if menu.visible:
			shown_sizes.append(menu.size)
	menu.visibility_changed.connect(capture_open)
	app.s4_menu.story(app.model.rules.wishes[0])
	await frames()
	var first_size := menu.size
	check(shown_sizes == [first_size] and first_size.y < 600, "short story opens at its fitted size (shown %s, settled %s, fitted %d)" % [shown_sizes, first_size, app.menu_fitted_height])
	app.notify("这张心愿照片已经收入相册。可以使用底部的按钮返回游戏，再在小院菜单打开相册和其它收藏。")
	await frames()
	check(menu.size == first_size, "wrapping feedback does not resize the story window")
	await shot("story")
	app.toast_time = 0.01
	await create_timer(0.1).timeout
	check(menu.size == first_size, "story window size remains stable when feedback expires")
	menu.visibility_changed.disconnect(capture_open)

	app.model.camp_goals.select_wish("wish_bigmouth_1")
	camp.materials.root = 1
	app.model.camp_goals.deliver()
	app.model.camp_goals.action("pet")
	app.model.camp_goals.claim()
	app.s4_menu.collections()
	await frames()
	check(find_title(app.modal, "查看照片") != null and find_title(app.modal, "布置挂饰") == null, "album displays photos without hanging controls")
	app.model.state.profile.decor.append("camp_decor_01")
	app.s4_menu.decor("B")
	await frames()
	await click(menu, find_title(app.modal, "挂在中间"))
	check(camp.decor_slots.B == "camp_decor_01" and app.desktop_view.garden_decor.B.texture != null, "selected hanging decoration appears in the garden")
	app.close_modal()
	app.desktop_view.toggle_garden_quick_bar()
	await frames()
	await click(garden_window, app.desktop_view.garden_quick_bar.get_child(4))
	var deadline := Time.get_ticks_msec() + 5000
	while not is_instance_valid(app.manage_center.shop_host) and Time.get_ticks_msec() < deadline:
		await process_frame
	var shop: Control = app.manage_center.shop_host
	check(is_instance_valid(shop), "garden shortcut opens the embedded shop")
	if not is_instance_valid(shop):
		return
	shop.change_scope("scene")
	for i in shop.targets.item_count:
		if shop.targets.get_item_metadata(i) == "scene_basket":
			shop.targets.select(i)
			shop.targets.item_selected.emit(i)
			break
	await frames()
	var tile := shop.find_child("Product_scene_basket_leafwrap", true, false) as Control
	shop.scroll.ensure_control_visible(tile)
	await frames()
	camp.materials.tomato = 2
	await click(app.manage_window, tile)
	check(shop.buy_button.disabled and shop.buy_button.text == "材料不足" and "番茄" in shop.buy_button.tooltip_text, "shop shows a vegetable price and disables an unaffordable exchange")
	camp.materials.tomato = 3
	await frames()
	await shot("exchange")
	var coins: int = app.model.state.profile.coins
	await click(app.manage_window, shop.buy_button)
	check("scene_basket_leafwrap" in app.model.state.profile.cosmetics.owned and camp.materials.tomato == 0
		and app.model.state.profile.coins == coins, "shop exchanges the stock for an owned scene item")
	app.close_manage_center()
	app.flush_save()
	app.audio.stop_all()

func run() -> void:
	check_model()
	check_production()
	if DisplayServer.get_name() != "headless":
		await check_window()
	var result := {"assertions": assertions, "failures": failures}
	var report := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	report.store_string(JSON.stringify(result, "\t"))
	report.close()
	print(JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)

func _initialize() -> void:
	run.call_deferred()
