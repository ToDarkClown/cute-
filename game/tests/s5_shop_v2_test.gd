extends "res://tests/s5_shop_test.gd"

func run() -> void:
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var report := OS.get_cmdline_user_args()[0]
	folder = report.get_base_dir() + "/shop_v2"
	DirAccess.make_dir_recursive_absolute(folder)
	Engine.set_meta("garden_guard_player", true)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await settle()
	app.set_process(false)
	app.close_modal()
	var model = app.model
	model.add_coins(90000)
	await app.open_shop()
	await settle()
	var shop = app.shop_view
	if not is_instance_valid(shop):
		check(false, "shop opens")
		await finish_report(report)
		return
	shop.target = "bigmouth"
	shop.change_scope("guardian")
	await settle()
	var ids := ["m18_comp_fairy", "m18_weather_stars", "m18_over_wifi", "m18_back_disco"]
	var total := 0
	for id in ids:
		var tile := product(id)
		check(tile != null, id)
		if tile == null: continue
		await click(tile)
		total += int(model.cosmetic_shop.by_id[id].price)
	check(shop.pending_ids().size() == 4, "4 previews")
	await hold_compare(shop, true)
	check(shop.comparing and shop.draft().size() == 4, "hold compares without changing trial")
	await hold_compare(shop, false)
	check(not shop.comparing, "release restores preview")
	var before: int = model.state.profile.coins
	check(shop.budget.text.contains(model.Economy.format(before - total)), "balance after")
	if DisplayServer.get_name() != "headless": await capture("outfit", root)
	var state: Dictionary = model.state.duplicate(true)
	verify_mixed_set(shop, ids)
	var save: Callable = model.economy_persist
	model.economy_persist = func(): return false
	check(not model.buy_and_equip_set(ids, shop.target, shop.draft()).is_empty() and model.state == state, "save failure rolls back")
	model.economy_persist = save
	model.state.profile.coins = total - 1
	var poor: Dictionary = model.state.duplicate(true)
	check(not model.buy_and_equip_set(ids, shop.target, shop.draft()).is_empty() and model.state == poor, "aggregate shortage rolls back")
	shop.refresh()
	await settle()
	await click(shop.action_button)
	check(is_instance_valid(shop.confirmation) and shop.confirm_button.disabled, "over budget cannot confirm")
	shop.close_confirmation()
	model.state.profile.coins = before
	shop.refresh()
	await settle()
	await click(shop.single_button)
	check(shop.pending_ids().size() == 3 and shop.draft().size() == 4 and ids[3] in model.state.profile.cosmetics.owned, "single preserves other trials")
	await click(shop.action_button)
	if is_instance_valid(shop.confirmation):
		var skip = shop.confirmation.find_child("Check_" + ids[1], true, false)
		await click(skip)
		check(shop.checked_ids.size() == 2, "checkbox removes one")
		if DisplayServer.get_name() != "headless": await capture("confirm", root)
		await click(shop.confirm_button)
		shop.confirm_set()
		check(shop.pending_ids() == [ids[1]], "unchecked stays a preview")
		check(model.state.profile.coins == before - total + model.cosmetic_shop.by_id[ids[1]].price, "exact debit once")
		check(model.cosmetic_shop.outfit(model.state.profile, shop.target).size() == 3, "three equipped")
		await click(shop.action_button)
		if is_instance_valid(shop.confirmation): await click(shop.confirm_button)
		check(model.state.profile.coins == before - total and shop.pending_ids().is_empty(), "remaining one")
	else:
		check(false, "opens confirmation")
	var bill: Dictionary = shop.quote(["scene_plot_keyhole", "scene_plot_sundial", "m18_comp_fairy"])
	check("白萝卜" in bill.text and "砖阵徽章" in bill.text and "金币" in bill.text and not bill.enough, "currencies quoted independently")
	await click(shop.slots.get_child(0).get_node("RemovePiece"))
	check(shop.draft().size() == 3, "remove only one")
	await click(shop.clear_button)
	check(shop.draft().is_empty() and shop.action_button.text == "应用搭配", "clear without saving")
	await click(shop.reset_button)
	check(shop.draft().size() == 4, "restore formal")
	await click(shop.affordable)
	check(shop.grid.get_children().all(func(tile): return shop.can_buy(model.cosmetic_shop.by_id[str(tile.name).trim_prefix("Product_")])), "affordable filter")
	if DisplayServer.get_name() != "headless":
		app.close_modal()
		await settle()
		for mode in ["garden", "pet"]:
			app.switch_mode(mode)
			await settle()
			await app.open_shop()
			await settle()
			if mode == "garden":
				var until := Time.get_ticks_msec() + 5000
				while not is_instance_valid(app.manage_center.shop_host) and Time.get_ticks_msec() < until: await process_frame
				shop = app.manage_center.shop_host
			else:
				shop = app.shop_view
			check(is_instance_valid(shop), mode + " shop mounted")
			if not is_instance_valid(shop): break
			shop.target = "bigmouth"
			shop.change_scope("guardian")
			shop.random_abstract_outfit()
			for extra in ["m18_skin_corgi_stickdog", "m18_finish_holo", "m18_over_vip"]:
				var piece: Dictionary = model.cosmetic_shop.by_id[extra]
				shop.draft()[piece.slot] = extra
				shop.selected = piece
			shop.refresh()
			await settle()
			await capture(mode, shop.get_viewport())
			for control in [shop.filters, shop.slot_scroll, shop.action_button]:
				check(shop.get_global_rect().grow(1).encloses(control.get_global_rect()), mode + " bounds " + str(control.get_global_rect()) + " in " + str(shop.get_global_rect()))
			shop.primary_action()
			await settle()
			check(is_instance_valid(shop.confirmation) and shop.get_global_rect().encloses(shop.confirm_button.get_global_rect()), mode + " confirmation fits")
			shop.close_confirmation()
			if mode == "garden": app.close_manage_center()
			else: app.close_modal()
			await settle()
	await finish_report(report)

# The live catalog currently puts crop and badge exchanges on scene slots.
# Simulate these prices on compatible slots in memory only, with no disk writes.
func verify_mixed_set(shop: Control, ids: Array) -> void:
	var model = app.model
	var save: Callable = model.economy_persist
	var state: Dictionary = model.state.duplicate(true)
	var commits := [0]
	model.economy_persist = func():
		commits[0] += 1
		return true
	var catalog: Dictionary = model.cosmetic_shop.by_id
	var key: String = model.Garden.material("daikon")
	catalog[ids[0]].exchange = catalog.scene_plot_keyhole.exchange
	catalog[ids[1]].token = catalog.scene_plot_sundial.token
	catalog[ids[2]].exchange = catalog.scene_plot_keyhole.exchange
	model.state.profile.arcade_tokens.play_ball = 2
	model.state.camp.materials[key] = 5
	var poor: Dictionary = model.state.duplicate(true)
	check(not shop.quote(ids).enough, "same material aggregated")
	check(not model.buy_and_equip_set(ids, shop.target, shop.draft()).is_empty() and model.state == poor and commits[0] == 0, "mixed failure rolls back all currencies")
	model.state.camp.materials[key] = 6
	check(shop.quote(ids).enough and model.buy_and_equip_set(ids, shop.target, shop.draft()).is_empty(), "mixed checkout")
	check(commits[0] == 1 and model.state.profile.coins == state.profile.coins - catalog[ids[3]].price and model.state.profile.arcade_tokens.play_ball == 0 and model.state.camp.materials[key] == 0, "one write and exact mixed debit")
	check(not model.buy_and_equip_set(ids, shop.target, shop.draft()).is_empty() and commits[0] == 1, "duplicate rejected")
	catalog[ids[0]].erase("exchange")
	catalog[ids[1]].erase("token")
	catalog[ids[2]].erase("exchange")
	model.rollback_economy(state)
	model.economy_persist = save
