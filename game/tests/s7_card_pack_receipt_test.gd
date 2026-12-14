extends "res://tests/s5_card_pack_test.gd"
## Native AppScene; use a separate test profile and the project's private desktop guard.
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass

class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--test-user") or DisplayServer.get_name() == "headless":
		quit(2)
		return
	run.call_deferred()

func _click(host: Control, id: String) -> bool:
	var button := host.find_child(id, true, false) as Button
	check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled, id)
	if not is_instance_valid(button):
		return false
	hover_input(button.get_global_transform_with_canvas() * (button.size * 0.5))
	click_card(button)
	hover_input(Vector2(12, 160))
	await process_frame
	return true

func _frames(n: int = 4) -> void:
	for i in n:
		await process_frame

func run() -> void:
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	while app.startup_restoring:
		await process_frame
	await _frames()
	app.model.state.profile.card_pack_rng = 731114
	app.model.state.settings.reduced_motion = false
	app.model.state.settings.large_text = true
	app.model.state.profile.coins = 20000
	app.switch_mode("main")
	await _frames()
	app.s4_menu.play_menu()
	if await activate(app.modal, "Arcade_play_pack"):
		await _open_first(app.card_opening)
	if is_instance_valid(app.card_opening) and failures.is_empty():
		app.card_opening.hide()
		for variant in ["even", "rare", "cap"]:
			await _fixture(variant)
		app.card_opening.show()
	check(app.boss_key.runner.is_empty() and app.typing_input.worker == null, "no hooks")
	app.flush_save()
	app.poll_arcade_covers(true)
	app.audio.stop_all()
	app.queue_free()
	await _frames()
	finish()

func _open_first(opening) -> void:
	check(app.modal.visible and app.card_stage and opening.size == Vector2(1280,720), "arcade entry visible")
	if not await wait_for_state(opening, Opening.State.WAIT_TEAR):
		check(false, "shop ready")
		return
	var pack: Control = app.modal.find_child("PackCard_premium", true, false)
	click_card(pack)
	await create_timer(0.5).timeout
	var cost := Collection.pack_price("premium")
	check(opening._payload != null and app.model.state.profile.coins == 20000 - cost, "one purchase")
	if opening._payload == null:
		return
	button_input(Vector2(128, 118), true)
	button_input(Vector2(308, 130), false)
	if not await wait_for_state(opening, Opening.State.WAIT_SELECTION):
		check(false, "tear")
		return
	await shot(root, "receipt_fan")
	if not await _click(opening, "PackAction") or not await wait_for_state(opening, Opening.State.RESULTS):
		check(false, "all five revealed")
		return
	var amount: int = opening._payload.meta.coin_total
	var balance := 20000 - cost + amount
	check(opening._cards.size() == 5 and opening._payload.meta.new_ids.size() == 5, "five new cards")
	check(opening._action.visible, "skippable")
	if opening._action.visible:
		check(not opening._action.get_global_rect().intersects(opening._finish_bar.get_global_rect()), "skip separate from replay and album")
	await _click(opening, "PackAction")
	await _frames()
	check(opening._wallet_tween == null and not opening._action.visible, "animation skipped")
	check(opening._reward_number.text == opening._signed(amount - cost), "net")
	check(app.store.load_state().profile.coins == balance, "settled on disk")
	economy.first = {"price": cost, "amount": amount, "balance": balance, "title": opening._reward_title.text, "summary": opening._reward_details.text}
	_check_receipt(opening, amount, cost, balance, 5)
	await shot(root, "receipt_first")
	click_card(opening._cards[2])
	await create_timer(0.30).timeout
	check(opening._focused and not opening._finish_bar.visible, "card inspection")
	var center_card: Control = opening._cards[2]
	check(opening._reward_header.get_global_rect().end.y + 6 < center_card.get_global_rect().position.y, "receipt above inspected card")
	await shot(root, "receipt_inspect")
	click_card(opening._cards[2])
	await create_timer(0.3).timeout
	await _click(opening, "CardPackDex")
	await _frames()
	check(is_instance_valid(opening._dex_layer), "album from receipt")
	press_escape()
	await _frames()
	check(not is_instance_valid(opening._dex_layer) and opening._finish_bar.visible, "back to receipt")
	await _click(opening, "CardPackAgain")
	await _frames(8)
	check(is_instance_valid(app.card_opening) and app.card_opening != opening and app.card_opening._payload == null, "back to shop")
	check(app.model.state.profile.coins == balance, "no automatic repurchase")

func _check_receipt(opening, amount: int, cost: int, balance: int, fresh: int) -> void:
	var receipt: Control = opening._reward_header
	var bounds := receipt.get_global_rect()
	var tools: Control = app.modal.get_node_or_null("ArcadeToolbar")
	check(receipt.is_visible_in_tree() and receipt.name == "CardPackValue", "receipt visible")
	check(Rect2(Vector2.ZERO, opening.size).encloses(bounds), "within canvas")
	check(tools != null and not bounds.intersects(tools.get_global_rect()), "toolbar clearance")
	check(not bounds.intersects(opening._balance_label.get_global_rect()), "wallet clearance")
	check(opening._reward_number.text == opening._signed(amount - cost), "net uses actual wallet credit")
	var labels: Array[Rect2] = []
	for id in ["ValueTitle", "ValueAmount", "ValueDetails", "ValueCost", "ValueTotal", "ValueWallet"]:
		var node := receipt.find_child(id, true, false) as Label
		check(node != null and node.is_visible_in_tree() and node.get_line_count() == 1, "one visible line " + id)
		if node == null:
			continue
		var rect := node.get_global_rect()
		check(bounds.grow(1).encloses(rect), "paper contains " + id + " " + str(rect))
		for other in labels:
			check(not other.intersects(rect), "separate " + id + " " + str(rect) + " " + str(other))
		labels.append(rect)
		match id:
			"ValueDetails": check(node.text == "获得 %s 金币" % Model.Economy.format(amount), "received")
			"ValueCost": check(node.text == "开包投入 %s 金币" % Model.Economy.format(cost), "cost")
			"ValueTotal": check(node.text == "卡片总价值 %s" % Model.Economy.format(opening._pack_value()), "value")
			"ValueWallet": check(node.text == "当前金币 %s" % Model.Economy.format(balance), "balance")
	var caption := opening.find_child("CardAlbumCaption", true, false) as Control
	var tag := opening.find_child("PackNewCount", true, false) as Label
	check(is_instance_valid(tag) and tag.text == "新收集 %d 张" % fresh, "first-copy count")
	var highest := 0
	for i in opening._cards.size():
		var card = opening._cards[i]
		check(card.data == opening._payload.cards[i] and card.is_revealed and card._price_row.visible, "card and price " + str(i))
		check(card._price_row.get_global_rect().end.y < opening._finish_bar.get_global_rect().position.y, "price above buttons")
		highest = maxi(highest, card.data.star)
	var star := opening.find_child("PackTopStar", true, false) as Label
	check(is_instance_valid(star) and star.text == "最高 %d 星" % highest, "top star")
	check(is_instance_valid(caption) and bounds.end.y + 12 < caption.get_global_rect().position.y and caption.get_global_rect().end.y < 194, "caption gap")

func _fixture(variant: String) -> void:
	var opening := Opening.new()
	opening.reduced_motion = variant != "rare"
	opening.set_dex_context(func(): return app.model.state.profile, app.art.card_portrait, variant != "even")
	var payload := Payload.new()
	payload.pack_id = StringName("fixture_" + variant)
	payload.pack_style = "normal" if variant == "even" else "deluxe"
	var cost := Collection.pack_price(payload.pack_style)
	var fresh := [] if variant == "even" else [0,2,4]
	var pool := Collection.catalog()
	var total := 0
	var new_ids := []
	for i in 5:
		var star: int = [1,2,2,2,3][i] if variant == "even" else [2,3,5,4,1][i]
		var card = Collection.make_card(pool[i], star, app.art)
		if i in fresh:
			new_ids.append(String(card.card_id))
		card.coin_value = Collection.card_payout(Collection.PACKS[payload.pack_style].pay[star-1], i in fresh)
		if variant == "cap" and star == 5:
			card.display_name = "山谷里最喜欢照顾萝卜田和蘑菇小屋的伙伴"
		payload.cards.append(card)
		total += card.coin_value
	var amount := 3 if variant == "cap" else total
	var balance := 1000000000 if variant == "cap" else 20000 + amount - cost
	payload.meta = {"price": cost, "coin_total": total, "coins_awarded": amount,
		"title": Collection.PACKS[payload.pack_style].name, "new_ids": new_ids}
	opening.set_coin_balance(balance)
	app.modal.add_child(opening)
	check(opening.open_pack(payload), "fixture " + variant)
	await wait_for_state(opening, Opening.State.WAIT_TEAR)
	if variant == "rare":
		# Non-reduced flow needs each real flip, including _reveal_card_value.
		# Entering _show_results directly bypasses every price-row animation.
		await _click(opening, "PackAction")
		check(await wait_for_state(opening, Opening.State.WAIT_SELECTION), "rare pack torn")
		await _click(opening, "PackAction")
		var end := Time.get_ticks_msec() + 11000
		while Time.get_ticks_msec() < end:
			if opening.state == Opening.State.RESULTS and opening._wallet_tween == null and not opening._action.visible:
				break
			await process_frame
		check(opening.state == Opening.State.RESULTS, "rare pack flipped")
		if opening.state != Opening.State.RESULTS:
			opening.close_opening()
			opening.queue_free()
			await _frames()
			return
		check(opening._wallet_tween == null and not opening._action.visible, "natural end of wallet count")
	else:
		opening.skip_to_results()
	await _frames()
	_check_receipt(opening, amount, cost, balance, fresh.size())
	check((variant != "even" or amount == cost) and (variant != "rare" or amount > cost), "boundary fixture")
	if variant == "cap":
		var hero := opening.find_child("PackTopName", true, false) as Label
		check(hero != null and hero.size.x <= 153 and hero.text.length() > 16, "long name remains confined")
	economy[variant] = {"price": cost, "amount": amount, "balance": balance, "total": total, "title": opening._reward_title.text}
	await shot(root, "receipt_" + variant)
	opening.close_opening()
	opening.queue_free()
	await _frames()
