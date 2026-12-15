extends SceneTree

const Registry = preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const AppScene = preload("res://scenes/garden_guard/app.tscn")
const Cards = preload("res://scripts/garden_guard/s5_card_collection.gd")

var app: Node
var assertions := 0
var failures: Array[String] = []
var window_samples: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		push_error(message)

func frames() -> void:
	for i in range(4):
		await process_frame

func send_key(window: Window, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	window.push_input(event)

## 启动是异步的（素材预热与界面线程），弱机上一帧内主界面还没重建完。
func wait_for_entry() -> Button:
	var deadline := Time.get_ticks_msec() + 8000
	var node := app.main_view.get_node_or_null("ArcadeMenuButton") as Button
	while node == null and Time.get_ticks_msec() < deadline:
		await process_frame
		node = app.main_view.get_node_or_null("ArcadeMenuButton") as Button
	return node

func wait_for_card() -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while app.card_cabinet_loading and Time.get_ticks_msec() < deadline:
		await process_frame

func launch_from_hub(id: String) -> void:
	var button: Button = app.arcade_hub.find_child("Arcade_" + id, true, false)
	check(button != null and not button.disabled, "registered game is actionable: " + id)
	if button != null and not button.disabled:
		button.pressed.emit()

func click_main(node: Button) -> void:
	var point: Vector2 = node.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	check(root.gui_get_hovered_control() == node, "pointer targets " + str(node.name))
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)

func check_hub() -> void:
	check(app.arcade_hub_open and app.arcade_hub.is_visible_in_tree() and not app.small_mode(), "hub owns the main canvas")
	check(not app.main_view.is_visible_in_tree() and not app.modal_open, "battlefield and menu are both inactive in the hub")

func check_arcade_audio(host: Control, id: String) -> void:
	var toolbar := host.find_child("ArcadeToolbar", true, false)
	check(toolbar != null, id + " exposes the arcade toolbar")
	if toolbar == null:
		return
	check(toolbar.get_node_or_null("Minimize") is Button, id + " exposes a minimize button")
	var volume := toolbar.get_node_or_null("Volume") as Button
	var panel := host.find_child("ArcadeVolumeSettings", true, false) as Control
	check(volume != null and panel != null and not panel.visible, id + " exposes a closed audio panel")
	if volume == null or panel == null:
		return
	volume.pressed.emit()
	check(panel.visible, id + " opens the audio panel")
	var slider := panel.get_node("ArcadeVolumeSlider") as HSlider
	check(is_equal_approx(slider.value, 1.0), id + " starts with its own default volume")
	slider.value = 0.0
	var bus := AudioServer.get_bus_index(app.audio.ARCADE_BUS)
	check(AudioServer.is_bus_mute(bus) and is_zero_approx(app.arcade_volume(id)), id + " mutes its own audio")
	slider.value = 0.35
	check(not AudioServer.is_bus_mute(bus) and is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.35)),
		"%s uses its own audio gain (muted: %s, gain: %f, mode: %d)" % [id, AudioServer.is_bus_mute(bus),
			AudioServer.get_bus_volume_db(bus), app.current_window().mode])
	volume.pressed.emit()
	check(not panel.visible, id + " closes the audio panel")

func victory_next_button() -> Button:
	return app.modal_actions.get_node_or_null("ResultContinue") as Button

# A bare phase change has no receipt and must not reveal the victory sheet.
# Finish a real G001 through combat_step, then return twice to catch duplicate settlement.
func check_victory_return() -> Dictionary:
	app.new_mission(false, "G001")
	var model = app.model
	var view = app.main_view
	var battle: Dictionary = model.state.battle
	var profile: Dictionary = model.state.profile
	var before: int = profile.coins
	var receipts: int = profile.settled.size()
	var trace := {"id": battle.id, "before": before, "returns": []}
	check(battle.level == "G001" and battle.phase == "prep" and battle.id not in profile.settled,
		"G001 starts without a receipt")
	view.plot_action(0)
	for pad in [0, 2, 4, 6]:
		if battle.food < model.definition("bigmouth").cost:
			break
		check(view.select_recruit("bigmouth"), "select G001 attacker")
		view.drop_actor("bigmouth", pad)
	var waves := 0
	for step in 16:
		if battle.phase == "prep":
			view.start.pressed.emit()
			if battle.phase != "battle":
				break
			waves += 1
			while battle.phase == "battle" and battle.tick < 1800:
				if not app.combat_step():
					break
		elif battle.phase == "reward" and not app.reward_buttons.is_empty():
			app.reward_ready_at = 0
			app.reward_buttons.front().pressed.emit()
		else:
			break
	trace.waves = waves
	trace.phase = battle.phase
	check(battle.phase == "victory" and waves == 3 and waves == model.level().waves.size(), "G001 three-wave victory")
	if battle.phase != "victory":
		return trace
	var balance: int = profile.coins
	var ledger: Array = profile.settled.duplicate()
	var snapshot: Dictionary = battle.duplicate(true)
	trace.paid = balance - before
	check(balance > before and balance - before == battle.get("coins_earned", -1)
		and ledger.size() == receipts + 1 and ledger.count(battle.id) == 1, "victory issued exactly one payment and receipt")
	if is_instance_valid(app.battle_result_effect):
		app.open_arcade_hub()
		check(not app.arcade_hub_open, "ending blocks hub navigation")
		app.finish_battle_result(battle, battle.phase, app.battle_result_effect)
	if not app.modal_open:
		app.start_or_resume()
	app.open_arcade_hub()
	check(app.modal_open and not app.arcade_hub_open and victory_next_button() != null, "victory modal blocks navigation")
	for visit in 2:
		app.close_modal()
		app.open_arcade_hub()
		check_hub()
		app.close_arcade_hub()
		var button := victory_next_button()
		var returned: bool = app.modal_open and not app.arcade_hub_open and button != null and not button.disabled
		trace.returns.append({"dialog": returned, "coins": model.state.profile.coins, "receipts": model.state.profile.settled.count(battle.id)})
		check(returned and model.state.battle == snapshot, "return restores phase and dialog: victory")
		check(model.state.profile.coins == balance and model.state.profile.settled == ledger, "return never repeats payment or receipt")
	var next := victory_next_button()
	if next != null and not next.disabled:
		next.pressed.emit()
	trace.next_level = model.state.battle.level
	check(trace.next_level == "G002" and model.state.profile.coins == balance and model.state.profile.settled == ledger,
		"continue to G002 without paying again")
	return trace

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" in args:
		quit(2)
		return
	app = AppScene.instantiate()
	root.add_child(app)
	await frames()
	app.close_modal()
	var entry: Button = await wait_for_entry()
	check(entry != null, "main view exposes the arcade entry")
	if entry == null:
		quit(1)
		return
	var prep: Dictionary = app.model.state.battle.duplicate(true)
	var cap: int = app.model.team_cap()
	app.model.state.battle.food = 200
	for pad in range(app.model.map_data().pads.size()):
		if app.model.state.battle.guardians.size() == cap:
			break
		app.model.place("bigmouth", pad)
	app.main_view.refresh()
	check(app.main_view.hud.text == "守卫 %d/%d" % [cap, cap], "roster displays the current guard count and limit")
	var rejected: bool = not app.main_view.select_recruit("bigmouth")
	var limit := app.main_view.board.get_node_or_null("BattleFailureFloat/Value") as Label
	check(rejected and limit != null and limit.is_visible_in_tree() and limit.text == "守卫数量已满 %d/%d" % [cap, cap],
		"recruiting at the limit tells the player why on the board")
	app.model.state.battle = prep.duplicate(true)
	app.clear_notice()
	app.main_view.refresh()
	entry.pressed.emit()
	check_hub()
	check(app.model.state.mode == "main" and app.arcade_hub.size == Vector2(1280, 720), "hub preserves saved mode and logical dimensions")
	for extent in [Vector2i(960, 540), Vector2i(1440, 720), Vector2i(960, 720)]:
		root.size = extent
		await frames()
		var ratio_ok: bool = (DisplayServer.get_name() == "headless" and root.size == extent) \
			or absf(float(root.size.x) - float(root.size.y) * 16.0 / 9.0) <= 1.5
		check(ratio_ok and app.arcade_hub.size == Vector2(1280, 720), "hub tracks proportional main resize: " + str(extent) + " -> " + str(root.size))
	send_key(root, KEY_ESCAPE)
	check(not app.arcade_hub_open and app.main_view.visible and app.model.state.battle == prep, "Escape returns to intact preparation")
	check(app.main_view.board.size == Vector2(960, 540), "battlefield coordinates are preserved")

	check(app.model.place("bigmouth", 0) and app.model.start_wave(), "battle fixture starts")
	app.paused = false
	app.model.tick()
	var snapshot: Dictionary = app.model.state.battle.duplicate(true)
	entry.pressed.emit()
	send_key(root, KEY_Q)
	send_key(root, KEY_W)
	app.start_or_resume()
	app._process(0.5)
	check(app.paused and snapshot == app.model.state.battle, "hub blocks battle clock and combat controls")
	check(Registry.entries().size() == 9, "all current arcade games are registered")

	for game in Registry.entries():
		var id: String = game.id
		var wallet: int = app.model.state.profile.coins
		var attempts: int = app.model.state.camp.activity_counter
		launch_from_hub(id)
		app.start_arcade_game(id)
		app.start_arcade_game("play_pea" if id != "play_pea" else "play_ball")
		if game.handler == "open_card_cabinet":
			await wait_for_card()
			await frames()
			check(app.card_stage and app.modal_open and not app.arcade_hub.visible, "card cabinet owns the main window")
			check(app.model.state.camp.activity_counter == attempts, "opening a card cabinet does not create a score round")
			check_arcade_audio(app.modal, id)
			if is_instance_valid(app.card_opening):
				app.card_opening.close_opening()
		else:
			await frames()
			check(app.current_window() == app.companion_window and app.companion_window.visible, "reuses native activity window: " + id)
			check(app.companion_window.content_scale_size == game.window, "window specification: " + id)
			check(app.model.state.camp.activity.get("kind") == id and app.model.state.camp.activity_counter == attempts + 1, "one activity created: " + id)
			check(app.model.state.mode == "main" and not app.companion_window.unfocusable, "main source and keyboard focus eligibility: " + id)
			check_arcade_audio(app.desktop_view, id)
			if id in ["play_pea", "play_slots", "play_sky"]:
				app.adjust_arcade_scale(.2)
				await frames()
				check(app.companion_window.has_focus(), "native focus reaches the game: " + id)
				window_samples.append({"id": id, "logical": str(game.window), "extent": str(app.companion_window.size),
					"dpi": DisplayServer.screen_get_dpi(app.companion_window.current_screen), "focused": app.companion_window.has_focus()})
			app.companion_window.close_requested.emit()
			app.desktop_view.exit_activity()
		await frames()
		check_hub()
		check(not app.companion_window.visible and app.model.state.camp.activity.is_empty(), "exit leaves no activity window: " + id)
		check(not app.arcade_hub.recent.is_empty() and app.arcade_hub.recent.front() == id, "recent matches the accepted launch: " + id)
		check(app.model.state.profile.coins == wallet, "opening and exiting without play does not charge: " + id)
		check(app.model.state.battle == snapshot, "battle snapshot survives: " + id)

	# Async loading can outlive the page. Leaving during the request cancels it.
	launch_from_hub("play_pack")
	if app.card_cabinet_loading:
		app.close_arcade_hub()
		await wait_for_card()
		check(not app.card_stage and not app.arcade_hub_open, "leaving the hub cancels a pending card load")
		app.open_arcade_hub()
	elif app.card_stage:
		app.close_modal()

	launch_from_hub("play_pack")
	await wait_for_card()
	var pack_wallet: int = app.model.state.profile.coins
	var purchase: Dictionary = app.purchase_card_pack("normal")
	check(purchase.has("payload"), "card cabinet uses its real purchase interface")
	if purchase.has("payload"):
		var price: int = Cards.pack_price("normal")
		check(app.purchase_card_pack("normal").has("error") and app.model.state.profile.coins == pack_wallet - price,
			"pending purchase rejects a duplicate charge")
		app.close_modal()
		launch_from_hub("play_pack")
		await wait_for_card()
		var payout: int = app.settle_card_pack(purchase.payload)
		check(payout >= 0 and app.settle_card_pack(purchase.payload) == -1
			and app.model.state.profile.coins == pack_wallet - price + payout, "reopened card cabinet settles the same purchased pack once")
	app.close_modal()
	check_hub()

	launch_from_hub("play_pea")
	var before: int = app.model.state.profile.coins
	var rounds: int = app.model.state.profile.arcade_completed
	var active: Dictionary = app.model.state.camp.activity
	active.score = 30
	active.elapsed = 10.0
	active.economy_ms = 10000.0
	active.ended = true
	var persist: Callable = app.model.economy_persist
	app.model.economy_persist = func(): return false
	app.desktop_view.exit_activity()
	check(app.small_mode() and app.arcade_source == "hub" and app.model.state.profile.coins == before,
		"failed settlement leaves the same window and wallet available for retry")
	app.model.economy_persist = persist
	app.desktop_view.exit_activity()
	var paid: int = app.model.state.profile.coins
	app.desktop_view.exit_activity()
	check(paid > before and app.model.state.profile.coins == paid and app.model.state.profile.arcade_completed == rounds + 1,
		"repeated close settles an ended score round once")
	app.close_arcade_hub()
	app._process(0.5)
	check(app.paused and app.model.state.battle == snapshot, "battle remains paused after returning")
	app.start_or_resume()
	check(not app.paused, "existing resume button starts the clock again")
	app.paused = true

	var campaign: Dictionary = app.model.state.battle
	for phase in ["reward", "defeat"]:
		campaign.phase = phase
		if phase == "reward":
			campaign.candidates = app.model.reward_candidates()
		var state: Dictionary = campaign.duplicate(true)
		if phase == "reward":
			app.show_reward()
			app.open_arcade_hub()
			check(not app.arcade_hub_open and app.modal_open, "an open improvement choice blocks navigation")
			app.close_modal()
		app.open_arcade_hub()
		app.close_arcade_hub()
		check(app.modal_open and app.model.state.battle == state, "return restores phase and dialog: " + phase)
		app.close_modal()
	app.model.state.battle = snapshot.duplicate(true)

	for mode in ["garden", "pet"]:
		app.switch_mode(mode)
		app.s4_menu.play_menu()
		var button: Button = app.modal.find_child("Arcade_play_slots", true, false)
		check(button != null and not button.disabled, "compact arcade menu still launches: " + mode)
		if button != null:
			button.pressed.emit()
			await frames()
			check(app.arcade_source == mode and app.model.state.camp.activity.get("kind") == "play_slots", "explicit compact source: " + mode)
			app.desktop_view.exit_activity()
			check(app.model.state.mode == mode and app.small_mode() and not app.arcade_hub_open, "returns to original compact mode: " + mode)
	app.switch_mode("main")

	# Persist a real suspended round and reload the application from the isolated profile.
	app.open_arcade_hub()
	launch_from_hub("play_pea")
	var session: int = app.model.state.camp.activity.id
	var saved_coins: int = app.model.state.profile.coins
	var saved_rounds: int = app.model.state.profile.arcade_completed
	app.model.state.camp.activity.paused = true
	app.flush_save()
	check(app.store.save(app.model.state), "activity and battle are accepted by the real save store: " + app.store.error)
	app.audio.stop_all()
	app.free()
	await frames()
	app = AppScene.instantiate()
	root.add_child(app)
	await frames()
	var elapsed: float = app.model.state.camp.activity.get("elapsed", -1)
	app._process(0.5)
	check(Registry.entries().all(func(game): return is_equal_approx(app.arcade_volume(game.id), 0.35)),
		"each game's volume persists through app restart")
	check(not app.arcade_hub_open and app.model.state.mode == "main" and app.paused, "restart restores safe main mode")
	check(app.model.state.profile.coins == saved_coins and app.model.state.profile.arcade_completed == saved_rounds,
		"restart preserves wallet and settlement counter")
	check(app.model.state.camp.activity.get("id") == session and app.model.state.camp.activity.get("elapsed") == elapsed, "persisted activity waits for player resume")
	app.open_arcade_hub()
	launch_from_hub("play_pea")
	check(app.model.state.camp.activity.get("id") == session, "resume reuses saved activity identity")
	app.desktop_view.exit_activity()
	app.close_arcade_hub()

	# Suspended boards take precedence over the restart checkpoint. Resolve the
	# real save again; the restored board and its actor must not be reconstructed.
	app.model.state.camp.breakout_checkpoint = 4
	app.open_arcade_hub()
	launch_from_hub("play_ball")
	await frames()
	var board_id: int = app.model.state.camp.activity.id
	app.model.state.camp.activity.paused = true
	check(app.flush_save() and app.store.save(app.model.state), "save suspended stage one with checkpoint four")
	app.audio.stop_all()
	app.free()
	await frames()
	app = AppScene.instantiate()
	root.add_child(app)
	await frames()
	app.close_modal()
	app.open_arcade_hub()
	await frames()
	var hub: Control = app.arcade_hub
	check(hub.recent.front() == "play_ball" and not hub.recent_hit.disabled, "suspended game is first in recent")
	check(not hub.stalls.play_ball.resume_button.visible, "new checkpoint stays hidden while a board exists")
	for id in hub.stalls:
		check(hub.stalls[id].action.disabled == (id != "play_ball"), "only the suspended board is playable: " + str(id))
	check(hub.cta.disabled and not hub.cta.tooltip_text.is_empty(), "featured CTA states why it cannot start")
	click_main(hub.cta)
	hub._launch("play_pack", 1)
	check(hub.recent.front() == "play_ball" and hub.visible and not app.card_stage, "rejected launch never replaces recent")
	click_main(hub.recent_hit)
	await frames()
	check(app.arcade_source == "hub" and not hub.visible and app.model.state.camp.activity.get("id") == board_id
		and app.model.state.camp.activity.get("stage") == 1, "recent resumes the exact suspended board")
	app.desktop_view.exit_activity()
	await frames()
	check(not hub.cta.disabled and hub.stalls.play_ball.resume_button.visible, "exit restores all controls")
	click_main(hub.recent_hit)
	await frames()
	check(app.model.state.camp.activity.get("stage") == 4 and app.model.state.camp.activity.get("id") != board_id,
		"recent starts the checkpoint when no board is suspended")
	app.desktop_view.exit_activity()
	await frames()
	hub._launch("play_bubble", -1)
	check(hub.recent.front() == "play_ball" and not app.small_mode(), "failed start leaves recent intact")
	app.close_arcade_hub()

	# Exercise the editor's actual isolated mission entry and rollback.
	app.flush_save()
	var player: Dictionary = app.model.state.duplicate(true)
	await app.open_editor("G001")
	if is_instance_valid(app.editor_layer):
		app.start_editor_test(app.editor_layer.draft)
		check(not app.editor_test_backup.is_empty(), "editor starts isolated validation")
		app.open_arcade_hub()
		app.start_arcade_game("play_pea")
		app.request_save()
		check(not app.arcade_hub_open and app.model.state.camp.activity.is_empty() and app.pending_save.is_empty(),
			"editor blocks arcade entry and persistence")
		await app.open_editor("G001")
		check(app.model.state == player, "editor rollback restores the player state")
	else:
		check(false, "editor could not open")

	if is_instance_valid(app.editor_layer):
		app.close_editor()
		app.close_modal()
	var victory := check_victory_return()
	var report := FileAccess.open(args[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "windows": window_samples, "victory": victory}, "\t"))
	print("S5 arcade hub: %d assertions, %d failures" % [assertions, failures.size()])
	app.audio.stop_all()
	app.queue_free()
	await frames()
	quit(0 if failures.is_empty() else 1)
