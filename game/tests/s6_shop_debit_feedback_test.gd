extends "res://tests/s5_shop_test.gd"
## Isolated purchase path; samples the debit in the shop's own viewport.
## Deliberately does not read the user's desktop or record any global input.

var geometries: Array = []

func receipt(win: Window, amount: int, tag: String) -> void:
	var badges: Control = app.resource_badges
	check(badges.get_child_count() == 1, tag + " one feedback")
	if badges.get_child_count() != 1: return
	var value := badges.get_child(0).get_node("Value") as Label
	check(value.get_window() == win and badges.get_parent() == win, tag + " native shop owns receipt, not pet silhouette")
	check(value.is_visible_in_tree() and value.text == app.model.Economy.format(amount) + " " + "\u91d1\u5e01", tag + " entire charged caption")
	check(badges.mouse_filter == Control.MOUSE_FILTER_IGNORE and value.mouse_filter == Control.MOUSE_FILTER_IGNORE, tag + " mouse remains usable")
	var ink := value.get_global_rect().grow(14)
	check(badges.get_global_rect().encloses(ink), tag + " outlined text inside host")
	check(win.get_visible_rect().encloses(ink), tag + " inside window")
	geometries.append({"tag":tag,"viewport":str(win.get_visible_rect()),"surface":str(badges.get_global_rect()),"text_and_edges":str(ink),"physical_size":str(win.size)})
	if DisplayServer.get_name() != "headless":
		await capture(tag, win)

func assert_no_replay(win: Window, tag: String) -> void:
	var id: int = app.resource_badges.get_child(0).get_instance_id() if app.resource_badges.get_child_count() == 1 else 0
	app.show_resource_changes()
	check(app.resource_badges.get_child_count() == 1 and app.resource_badges.get_child(0).get_instance_id() == id, tag + " rereading balance does not replay")

func press(button: Button, tag: String) -> bool:
	if not is_instance_valid(button) or button.disabled:
		check(false, tag + " missing or disabled")
		return false
	# Headless and native use the same shop Button signal, not synthetic
	# physical pixels (nested native Shop windows have their own transform).
	button.pressed.emit()
	await settle()
	return true

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		quit(2)
		return
	folder = args[0].get_base_dir().path_join("pet_shop_debit")
	DirAccess.make_dir_recursive_absolute(folder)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await settle()
	app.model.add_coins(300000)
	app.switch_mode("pet")
	await settle()
	app.dismiss_resource_floats()
	await app.open_shop()
	check(await storefront_ready(), "open pet full storefront")
	if app.shop_open():
		var shop: Control = app.shop_view
		var before: int = app.model.state.profile.coins
		await press(shop.grid.find_child("Product_straw_hat", false, false), "select straw hat")
		var price: int = shop.selected.get("price", 0)
		await press(shop.buy_button, "buy straw hat")
		await create_timer(.25).timeout
		check(app.model.state.profile.coins == before - price and price > 0, "native buy button charges exact listed price")
		await receipt(app.companion_menu, -price, "full-shop")
		assert_no_replay(app.companion_menu, "full-shop")
	app.close_modal()
	await settle()
	app.dismiss_resource_floats()
	app.model.state.settings.large_text = true
	app.model.state.camp.pet_life.mode = "rest"
	var pet_menu = app.s4_menu.pet_menu_ui()
	pet_menu.cosmetics("head")
	await settle()
	var actor: String = app.model.state.camp.selected_companion_id
	var item: Dictionary = {}
	var card: Button
	for candidate in pet_menu._cosmetic_items(actor, "head"):
		if candidate.id in app.model.state.profile.cosmetics.owned or candidate.has("exchange") or candidate.has("token"): continue
		for child in app.companion_menu_body.find_children("*", "Button", true, false):
			if child.tooltip_text == String(candidate.name):
				item = candidate
				card = child
				break
		if card != null: break
	check(card != null, "find unowned item in actual wardrobe")
	if card != null:
		var before: int = app.model.state.profile.coins
		await press(card, "buy wardrobe option")
		await create_timer(.23).timeout
		check(app.model.state.profile.coins == before - int(item.price), "rebuilt wardrobe buys exactly once")
		await receipt(app.companion_menu, -int(item.price), "wardrobe-large")
		assert_no_replay(app.companion_menu, "rebuilt wardrobe")
		# Engine model keeps the same design space when desktop scaling changes.
		# This exercises both a short content area and a denser native surface.
		var win: Window = app.companion_menu
		win.content_scale_size = Vector2i(428, 180)
		for factor in [.75, 1.5]:
			win.size = Vector2i(Vector2(win.content_scale_size) * factor)
			await settle()
			app.resource_badge("\u91d1\u5e01", -1000000000)
			await create_timer(.35).timeout
			await receipt(win, -1000000000, "long-" + str(factor))
			await create_timer(1.20).timeout
			await receipt(win, -1000000000, "rise-" + str(factor))
		check(app.model.state.profile.coins == before - int(item.price), "long display samples never charge a second time")
	app.close_modal()
	app.switch_mode("garden")
	await settle()
	await app.open_shop()
	var deadline := Time.get_ticks_msec() + 4000
	while (not is_instance_valid(app.manage_center) or not is_instance_valid(app.manage_center.shop_host)) and Time.get_ticks_msec() < deadline: await process_frame
	if is_instance_valid(app.manage_center) and is_instance_valid(app.manage_center.shop_host):
		var store: Control = app.manage_center.shop_host
		store.change_scope("monster")
		await settle()
		var before: int = app.model.state.profile.coins
		await press(store.grid.find_child("Product_slime_garden", false, false), "select garden slime")
		var price: int = store.selected.get("price", 0)
		await press(store.buy_button, "buy garden slime")
		await create_timer(.24).timeout
		check(app.model.state.profile.coins == before - price and price > 0, "garden shop paid price")
		await receipt(app.manage_window, -price, "garden-shop")
	else: check(false, "garden shop opened")
	app.flush_save()
	app.audio.stop_all()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"captures":captures,"geometries":geometries}))
	file.close()
	print("PET SHOP DEBIT: ", assertions, " assertions, failures: ", failures)
	quit(0 if failures.is_empty() else 1)

