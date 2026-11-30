extends SceneTree
## S6 garden evidence. Every frame is the shipped renderer driven through
## the real garden state: 1-4 plots, window sizes, the management centre and the
## embedded shop. No fixture art, no mocked numbers.
## Run: godot --path game --script res://tests/s6_garden_capture.gd -- <out_dir>

var app: Node
var folder := ""
var failures: Array[String] = []
var manifest: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func frames(count: int = 4) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String, window: Window) -> void:
	await RenderingServer.frame_post_draw
	var image := window.get_texture().get_image()
	if image == null or image.is_empty():
		failures.append(label)
		return
	var path := folder.path_join(label + ".png")
	if image.save_png(path) == OK:
		manifest.append(label)

func run() -> void:
	var target := OS.get_cmdline_user_args()[0]
	# Accept either a folder or the runner's report path.
	folder = target.get_base_dir().path_join("s6-phase3b") if target.ends_with(".json") else target
	DirAccess.make_dir_recursive_absolute(folder)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://capture_garden_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(24)
	app.close_modal()
	for id in app.model.campaign.levels:
		if id not in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(id)
	app.model.state.profile.unlocked.assign(["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"])
	app.model.state.profile.crops = ["leafy", "daikon", "edamame", "carrot", "tomato", "pumpkin"]
	app.model.add_coins(400000)
	app.clear_notice()
	app.switch_mode("garden")
	await frames(20)
	app.set_companion_scale("garden", 2.0)
	await frames(10)

	var camp: Dictionary = app.model.state.camp
	camp.crop = true
	camp.crop_id = "daikon"
	camp.remaining = 0.0
	camp.watered = true
	app.desktop_view.refresh()
	await frames(8)
	app.clear_notice()
	await shoot("garden_1_plot", app.companion_window)

	# Two plots: one growing, one empty.
	app.model.camp_goals.buy_plot()
	app.model.camp_goals.tend_plot(0, "tomato")
	await create_timer(1.8).timeout
	app.desktop_view.refresh()
	await frames(20)
	await shoot("garden_2_plots", app.companion_window)

	app.model.camp_goals.buy_plot()
	app.model.camp_goals.tend_plot(1, "pumpkin")
	await create_timer(1.8).timeout
	app.desktop_view.refresh()
	await frames(20)
	app.model.state.camp.production_plots[1].remaining = 0.0
	app.desktop_view.refresh()
	await frames(10)
	await shoot("garden_3_plots", app.companion_window)

	app.model.camp_goals.buy_plot()
	app.model.camp_goals.tend_plot(2, "carrot")
	await create_timer(1.8).timeout
	app.desktop_view.refresh()
	await frames(24)
	await shoot("garden_4_plots", app.companion_window)

	# Window sizes: minimum, the smaller default, mid and the largest supported.
	app.set_companion_scale("garden", .75)
	await frames(16)
	await shoot("garden_min", app.companion_window)
	app.set_companion_scale("garden", 1.25)
	await frames(16)
	await shoot("garden_125", app.companion_window)
	app.set_companion_scale("garden", 1.75)
	await frames(16)
	await shoot("garden_175", app.companion_window)
	app.set_companion_scale("garden", 2.0)
	await frames(16)
	await shoot("garden_default", app.companion_window)

	# Growth stages on real beds: empty, sprout, growing, ripe.
	camp.crop = false
	camp.remaining = 0.0
	var plots_now: Array = app.model.state.camp.production_plots
	plots_now[0].crop_id = "leafy"
	plots_now[0].remaining = 150.0
	plots_now[0].watered = false
	plots_now[1].crop_id = "carrot"
	plots_now[1].remaining = 60.0
	plots_now[1].watered = true
	plots_now[2].crop_id = "pumpkin"
	plots_now[2].remaining = 0.0
	plots_now[2].watered = true
	app.desktop_view.refresh()
	await frames(12)
	await shoot("garden_growth_stages", app.companion_window)

	# Capture each vegetable in all three stages, using real scene textures.
	for crop: String in app.model.state.profile.crops:
		var duration: float = app.model.crop(crop).desktop_seconds
		for i in 3:
			var data: Dictionary = plots_now[i]
			data.crop_id = crop
			data.remaining = [duration * .95, duration * .48, 0.0][i]
			data.watered = i != 0
		app.desktop_view.refresh()
		await frames(3)
		await shoot("crop_" + crop, app.companion_window)

	# All eight companions, grounded on the same scene.
	for actor in ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]:
		app.model.camp_goals.select_actor(actor)
		app.model.camp_goals.animate("idle")
		app.desktop_view.refresh()
		await frames(10)
		await shoot("companion_" + actor, app.companion_window)
	app.model.camp_goals.select_actor("bigmouth")
	app.model.camp_goals.animate("idle")
	app.desktop_view.refresh()
	await frames(8)

	# Each earned theme is shown with identical production and companion state.
	var goals = app.model.camp_goals
	for wish: Dictionary in app.model.rules.wishes:
		if not goals.select_wish(wish.id):
			failures.append("wish selection " + String(wish.id))
			continue
		for material in wish.materials:
			camp.materials[material] = wish.materials[material]
		goals.deliver()
		goals.action(wish.action)
		if not goals.claim():
			failures.append("wish claim " + String(wish.id))
			continue
		if wish.reward_kind != "theme":
			continue
		var alias := String(wish.reward_alias)
		camp.theme = alias
		if not app.commit():
			failures.append("theme save " + alias)
		goals.animate("idle")
		await frames(4)
		app.clear_notice()
		await shoot("theme_" + alias.get_slice("_", 2), app.companion_window)
	camp.theme = ""
	app.commit()
	app.clear_notice()

	# Watering feedback: press the growing bed and capture mid-effect.
	var bed: Button = app.desktop_view.garden_scene.beds[1]
	var watered_plot: Dictionary = app.model.state.camp.production_plots[0]
	watered_plot.watered = false
	watered_plot.remaining = 120.0
	app.desktop_view.refresh()
	await frames(4)
	app.desktop_view.request_bed_action(1)
	await create_timer(0.26).timeout
	await shoot("garden_watering", app.companion_window)
	if bed.water_time <= 0.0:
		failures.append("watering feedback")

	# Management centre pages.
	app.open_manage_center("overview")
	await frames(16)
	await shoot("centre_overview", app.manage_window)
	for page in ["planting", "storage", "companions", "wishes", "codex", "settings"]:
		app.manage_center.open_page(page)
		await frames(12)
		await shoot("centre_" + page, app.manage_window)
	app.manage_center.open_page("shop")
	var deadline := Time.get_ticks_msec() + 8000
	while not is_instance_valid(app.manage_center.shop_host) and Time.get_ticks_msec() < deadline:
		await process_frame
	await shoot("centre_shop", app.manage_window)
	var shop: Control = app.manage_center.shop_host
	if is_instance_valid(shop):
		var product: Button = shop.grid.find_child("Product_straw_hat", false, false)
		if is_instance_valid(product):
			shop.scroll.ensure_control_visible(product)
			await frames(4)
			product.pressed.emit()
			await frames(6)
			await shoot("centre_shop_purchase", app.manage_window)
		else:
			failures.append("straw hat product")
	else:
		failures.append("embedded shop")
	app.close_manage_center()
	await frames(8)

	# Mode switches keep the garden scene intact when coming back.
	for mode in ["main", "garden", "pet", "garden", "typing", "garden"]:
		app.switch_mode(mode)
		await frames(10)
		if app.model.state.mode != mode:
			failures.append("mode " + mode)
	await frames(10)
	await shoot("garden_returned", app.companion_window)

	if not app.flush_save():
		failures.append("fixture save: " + app.store.error)
	var result := JSON.stringify({"frames": manifest, "failures": failures}, "  ")
	var output := FileAccess.open(folder.path_join("manifest.json"), FileAccess.WRITE)
	output.store_string(result)
	if target.ends_with(".json"):
		var runner_report := FileAccess.open(target, FileAccess.WRITE)
		runner_report.store_string(result)
	print("captured ", manifest.size(), " frames; failures ", failures)
	quit(0 if failures.is_empty() else 1)
