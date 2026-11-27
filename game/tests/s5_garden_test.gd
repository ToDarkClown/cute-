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
	check(model.start_mission(false, "G022") and model.is_fertile_plot(PLOT), "campaign has a fertile second plot")
	var fertile_battle: Dictionary = model.state.battle
	for id in harvests:
		model.farm(PLOT, false, id)
		fertile_battle.plots[PLOT] = harvests[id][0]
		var expected: int = harvests[id][2]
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
	model.camp_tick(0)
	check(camp.crop and camp.crop_id == "tomato" and not camp.watered, "auto planting sows the selected vegetable")
	model.camp_tick(0)
	check(camp.watered and camp.remaining == model.crop("tomato").desktop_seconds - 15, "auto planting waters only once")
	camp.remaining = 1.0
	model.camp_tick(1)
	check(not camp.crop and camp.materials.tomato == 1 and profile.garden_harvests == 1, "auto planting puts harvest in storage once")
	model.camp_tick(0)
	camp.remaining = 0.0
	camp.materials.tomato = Garden.CAPACITY - 1
	profile.supply = 3
	model.camp_tick(0)
	check(not camp.crop and camp.materials.tomato == Garden.CAPACITY and profile.garden_harvests == 2,
		"automatic harvesting adds one vegetable at high stock even with full supplies")
	model.camp_tick(0)
	check(camp.crop and camp.crop_id == "tomato", "automation keeps planting at the numeric inventory cap")
	camp.remaining = 0.0
	model.camp_tick(0)
	check(not camp.crop and camp.materials.tomato == Garden.CAPACITY,
		"ripe harvest clears the plot at the cap without overflowing stock")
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
	model.camp_goals.select_wish("wish_bigmouth_1")
	model.camp_farm("daikon")
	camp.remaining = 0.0
	model.camp_farm()
	check(camp.materials.root == 1 and model.camp_goals.need("root") == 1, "harvest goes directly to the warehouse with a wish active")
	model.camp_tick(0)
	check(camp.materials.root == 0 and model.camp_goals.need("root") == 0 and camp.crop and camp.crop_id == "daikon",
		"following a wish uses stock first, then continues planting while waiting for the interaction")
	model.camp_goals.action("pet")
	check(model.camp_goals.ready() and model.camp_goals.claim(), "a wish remains claimable after stock delivery")
	check(camp.decor_slots.values().all(func(id): return id.is_empty()) and not "s4_photo_bigmouth" in profile.decor,
		"a claimed photo stays in the album")
	camp.active_wish = ""
	camp.crop = false
	var cycle: int = camp.cycle
	model.camp_tick(0)
	model.camp_tick(0)
	check(camp.crop and camp.watered and camp.cycle == cycle + 1, "an empty plot sows and waters without an active wish")
	camp.remaining = 0
	model.camp_tick(0)
	model.camp_tick(0)
	check(camp.crop and camp.cycle == cycle + 2, "automation harvests and reseeds without input")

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
	var window: Window = app.companion_menu if app.companion_menu.visible else app.companion_window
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
	var water := find_title(app.modal, "浇水")
	check(is_instance_valid(water), "right-click crop card includes watering")
	if is_instance_valid(water):
		await click(menu, water)
		check(camp.watered, "watering works from the context card")
	app.close_modal()
	camp.materials.tomato = 2
	app.model.state.settings.large_text = true
	app.refresh_text_size()
	await click(garden_window, app.desktop_view.garden_menu_button)
	await click(menu, find_title(app.modal, "仓库"))
	check(find_title(app.modal, "胡萝卜") != null and find_title(app.modal, "番茄") != null
		and find_title(app.modal, "南瓜") != null, "warehouse cards include the three new vegetables")
	check(find_title(app.modal, "2 份") != null, "warehouse displays actual stock at large text size")
	camp.materials.tomato = 123456789
	await create_timer(0.3).timeout
	check(find_title(app.modal, "123456789 份") != null, "warehouse displays high stock while it is open")
	await shot("warehouse")
	app.close_modal()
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
	await click(garden_window, find_title(app.desktop_view, "商城"))
	var shop: Control = app.shop_view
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
	await click(menu, tile)
	check(shop.buy_button.disabled and "番茄" in shop.buy_button.text and "兑换" in shop.buy_button.text, "shop shows a vegetable price and disables an unaffordable exchange")
	camp.materials.tomato = 3
	await frames()
	await shot("exchange")
	var coins: int = app.model.state.profile.coins
	await click(menu, shop.buy_button)
	check("scene_basket_leafwrap" in app.model.state.profile.cosmetics.owned and camp.materials.tomato == 0
		and app.model.state.profile.coins == coins, "shop exchanges the stock for an owned scene item")
	app.close_modal()
	app.flush_save()
	app.audio.stop_all()

func run() -> void:
	check_model()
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
