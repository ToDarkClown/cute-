extends SceneTree

const Slots = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const View = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Sounds = preload("res://scripts/garden_guard/s5_slot_sounds.gd")
const CoinCount = preload("res://scripts/garden_guard/s5_coin_count.gd")
const SlotPanel = preload("res://scripts/garden_guard/s5_slot_panel.gd")
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")
var assertions := 0
var failures := []
var app: Node
var fruit_performance := {}

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error(message)

func frames() -> void:
	for i in range(3):
		await process_frame

func mouse(point: Vector2, button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point + app.companion_root.position
	if app.model.state.camp.activity.get("kind") == Slots.FRUIT:
		event.position.y += View.FRUIT_HEADER
	event.button_index = button
	event.pressed = down
	app.companion_window.push_input(event, true)

func click(point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point + app.companion_root.position
	if app.model.state.camp.activity.get("kind") == Slots.FRUIT:
		motion.position.y += View.FRUIT_HEADER
	app.companion_window.push_input(motion, true)
	await process_frame
	mouse(point, button, true)
	await process_frame
	mouse(point, button, false)
	await frames()

func press(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	app.companion_window.push_input(event)
	await process_frame
	event.pressed = false
	app.companion_window.push_input(event)
	await frames()

func snapshot(name: String, window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var directory := OS.get_cmdline_user_args()[0].get_base_dir()
	var image := window.get_texture().get_image()
	image.save_png(directory.path_join(name + ".png"))
	if window == app.companion_window:
		check(image.get_size() == window.size, name + " renders the full window without opaque bars")
		var painted := image.get_used_rect()
		check(painted.position.x > 0 and painted.position.y > 0
			and painted.end.x < image.get_width() and painted.end.y < image.get_height(),
			name + " keeps effects inside the cabinet edge")
		var corner_inset := 1 if name.begins_with("s5_slots_fruit") else 5
		var far := image.get_size() - Vector2i.ONE * (corner_inset + 1)
		for corner in [Vector2i(corner_inset, corner_inset), Vector2i(far.x, corner_inset),
				Vector2i(corner_inset, far.y), far]:
			check(image.get_pixelv(corner).a < .1, name + " leaves cabinet corner clear at " + str(corner))

func seed_for_draw() -> int:
	for candidate in range(1, 3000):
		var game := Slots.new_game(Slots.FRUIT, candidate)
		game.repeat_bets.fill(100)
		game.paid = Slots.fruit_outcome(game)
		if game.stop in Slots.draw_cells() and game.special == "lucky_lamp" and game.paid < 4000 and game.gifts.all(
				func(lamp): return Slots.TRACK[lamp][0] != 0):
			return candidate
	return 1

func seed_for_lamp(index: int) -> int:
	if index in [2, 4]:
		return seed_for_chicken(index, "")
	for candidate in range(1, 30000):
		var game := Slots.new_game(Slots.FRUIT, candidate)
		game.repeat_bets.fill(100)
		game.paid = Slots.fruit_outcome(game)
		if game.special.is_empty() and game.stop == index:
			return candidate
	return 1

func seed_for_feature(feature: String, gift_count: int = -1) -> int:
	if feature == "train" and gift_count == 2:
		return 29077448
	return {"train": 3370962997, "small_triple": 1392403797,
		"large_triple": 18341452, "grand_slam": 274813679}[feature]

func seed_for_chicken(index: int, special: String) -> int:
	const CASES := {
		2: {"": 2059710759, "small_triple": 92186270, "large_triple": 1199599093, "train": 2443651991},
		3: {"chicken_super": 1505369368},
		4: {"": 3461078192, "small_triple": 149401400, "large_triple": 3037216009, "train": 1752566320},
	}
	return CASES[index][special]

func seed_for_lines(count: int) -> int:
	for candidate in range(1, 100000):
		var game := Slots.new_game(Slots.REELS, candidate)
		Slots.reel_outcome(game)
		if Slots.winning_lines(game.grid).size() == count:
			return candidate
	return 1

func check_rules() -> void:
	for line in Slots.LINES:
		var grid := [0, 1, 2, 1, 2, 0, 2, 0, 1]
		for index in line:
			grid[index] = 2
		check(line in Slots.winning_lines(grid), "horizontal, vertical or diagonal line is recognized")
	check(Slots.winning_lines([0, 0, 0, 1, 1, 1, 2, 2, 2]).size() == 3, "lines of different roles each count")
	check(Slots.winning_lines([0, 0, 0, 0, 0, 0, 0, 0, 0]).size() == 8, "all eight lines can be highlighted")
	check(Slots.reel_distribution() == [7302, 8472, 3036, 648, 150, 48, 24, 0, 3], "all 19683 boards match the payline distribution")
	check(Slots.reel_payout(100, 1) == 50 and Slots.reel_payout(500, 2) == 1250
		and Slots.reel_payout(1000, 8) == 100000, "fractional multipliers use exact permanent coin amounts")
	check(Slots.valid_stake(99900) and not Slots.valid_stake(100000) and not Slots.valid_stake(201)
		and not Slots.valid_stake(200, false, Slots.FRUIT), "only reels accept the extended 100-coin grid")
	check(Slots.next_stake(100, -1, false) == 100 and Slots.next_stake(99800, 1, false) == 99900
		and Slots.next_stake(99900, 1, false) == 99900 and Slots.reel_payout(99900, 8) == 9990000,
		"the 99,900 cap applies to the stake, not to the payout")
	var all_bets := [100, 500, 1000, 100, 500, 1000, 100, 500]
	var sample := Slots.new_game(Slots.FRUIT, 1)
	sample.staked = all_bets
	for index in range(Slots.TRACK.size()):
		var tile: Array = Slots.TRACK[index]
		var expected := 0 if tile[0] == Slots.REPLAY else int(all_bets[int(tile[0])] * tile[1])
		check(Slots.prize_for_lamp(sample, index) == expected, "fruit pays the landed multiplier")
	check(Slots.FRUIT_ACTORS.slice(0, 2) == ["deepseek", "claude"] and
		Slots.FRUIT_LABELS.slice(0, 2) == ["鸡太美", "萝卜猫"], "fruit betting slots show chicken first and cat second")
	var m := Model.new()
	m.start_mission()
	m.state.mode = "pet"
	check(m.camp_goals.start_activity(Slots.FRUIT), "fruit starts through the companion model")
	var fruit: Dictionary = m.state.camp.activity
	var before: int = m.state.profile.coins
	for index in range(8):
		check(Slots.adjust_bet(fruit, before, index, 1), "draft selects permanent wager")
	check(m.state.profile.coins == before and Slots.bet_total(fruit.repeat_bets) == 800, "draft never moves coins")
	fruit.rng = seed_for_draw()
	check(m.camp_goals.play_cabinet_round(fruit.id, 0) and fruit.gifts.size() == 1 and fruit.stop in Slots.draw_cells(),
		"ordinary draw awards exactly one large lamp")
	check(View.SlotVoice.new().stream(SlotPanel.voice_kind(fruit)) == null,
		"the ordinary draw keeps its award but has no voice announcement")
	check(fruit.paid == Slots.fruit_payout(fruit) and m.state.profile.coins == before - 800 + fruit.paid, "wallet follows charged stake and payout")
	var store := Store.new()
	store.folder = "user://slot_test"
	check(store.save(m.state), "save permanent profile " + store.error)
	var loaded: Variant = store.load_state()
	check(loaded != null and loaded.camp.activity.paid == fruit.paid and loaded.profile.coins == m.state.profile.coins, "round and wallet persist")
	var corrupt: Dictionary = m.state.duplicate(true)
	corrupt.camp.activity.gifts.append(corrupt.camp.activity.gifts[0])
	check(not store.valid(corrupt), "save rejects duplicate gift lights")
	var reserve := Slots.new_game(Slots.FRUIT, 42)
	for expected in range(100, 10000, 100):
		check(Slots.adjust_bet(reserve, 10000, 7, 1) and reserve.repeat_bets[7] == expected,
			"each fruit bet increase is 100")
	check(not Slots.adjust_bet(reserve, 9900, 0, 1), "draft total cannot exceed wallet")
	check(not Slots.adjust_bet(reserve, 20000, 7, 1), "fruit bet is capped at 9900 per character")
	check(Slots.adjust_bet(reserve, 400, 7, -1) and reserve.repeat_bets[7] == 9800, "over-limit draft can be reduced by 100")
	check(not Slots.valid_bets([101, 0, 0, 0, 0, 0, 0, 0]) and not Slots.valid_bets([10000, 0, 0, 0, 0, 0, 0, 0]),
		"fruit rejects bets outside the 100-coin steps or maximum")
	check(not Slots.valid_bets([200, 0, 0, 0, 0, 0, 0, 0], Slots.REELS), "fruit bet steps do not apply to reels")
	var balance: int = m.state.profile.coins
	var played: int = m.state.profile.arcade_completed
	m.camp_goals.activity_tick(10)
	m.camp_goals.finish_activity()
	m.camp_goals.stop_activity()
	m.camp_goals.stop_activity()
	check(m.state.profile.coins == balance and m.state.profile.arcade_completed == played, "exit keeps the settled wallet")
	check(m.camp_goals.start_activity(Slots.FRUIT) and Slots.bet_total(m.state.camp.activity.repeat_bets) == 800,
		"reopening remembers the wager draft")
	var high_bet: Dictionary = m.state.camp.activity
	m.state.profile.coins = 25000
	high_bet.repeat_bets = [200, 0, 0, 9900, 0, 0, 0, 0]
	high_bet.rng = seed_for_lamp(8)
	check(m.camp_goals.play_cabinet_round(high_bet.id, 0) and Slots.valid(high_bet) and high_bet.paid == 29700
		and m.state.profile.coins == 44600, "a 9900 coin bet settles through the normal wallet transaction")
	var reel_model := Model.new()
	reel_model.start_mission()
	reel_model.state.mode = "pet"
	check(reel_model.camp_goals.start_activity(Slots.REELS), "max-stake test starts through the reel model")
	var capped: Dictionary = reel_model.state.camp.activity
	capped.stake = 99900
	capped.rng = seed_for_lines(1)
	reel_model.state.profile.coins = 99899
	check(not reel_model.camp_goals.play_cabinet_round(capped.id, 0) and capped.round_revision == 0 and reel_model.state.profile.coins == 99899,
		"99,900 wager rejects an insufficient wallet without a transaction")
	reel_model.state.profile.coins = 100000
	check(reel_model.camp_goals.play_cabinet_round(capped.id, 0) and capped.paid == 49950 and reel_model.state.profile.coins == 50050,
		"99,900 wager settles exactly 49,950 gross on one matching line")
	var max_store := Store.new()
	max_store.folder = "user://slot_test_reel_99900"
	check(max_store.save(reel_model.state), "max reel stake and posted credit save through the normal validator: " + max_store.error)
	var max_load: Variant = max_store.load_state()
	check(max_load != null and max_load.camp.activity.stake == 99900 and max_load.camp.activity.round_stake == 99900 and max_load.profile.coins == 50050,
		"reloading a high wager keeps the exact wallet and never credits a second time")
	var bank := Sounds.new()
	for cue in Sounds.CUES:
		var stream := bank.clip(cue)
		check(stream.data.size() > 1000 and stream.data.has(255), "cabinet cue has synthesized PCM " + cue)
	check(bank.clip("jackpot").get_length() > bank.clip("win").get_length(), "jackpot fanfare extends regular win")
	for stream: AudioStreamWAV in [Sounds.FRUIT_SPIN, Sounds.FRUIT_DRAW, Sounds.FRUIT_WIN] + Sounds.FRUIT_AWARDS[0] + Sounds.FRUIT_AWARDS[1]:
		check(stream.format == AudioStreamWAV.FORMAT_16_BITS and stream.mix_rate == 48000 and not stream.stereo,
			"the V3 import preserves the supplied 48 kHz mono PCM")
	var beats := View.fruit_lamp_beats(View.MIN_LAMP_STEPS)
	check(is_equal_approx(Sounds.FRUIT_SPIN.get_length(), View.SPIN_TIME), "spin lamps finish with the imported WAV")
	check(is_equal_approx(beats[-1], View.SPIN_TIME), "spin still finishes inside the spin time")
	check(beats.size() == Slots.TRACK.size() * 5, "the fruit runner keeps its five-lap minimum")
	check(is_equal_approx(beats[0], .30) and is_equal_approx(beats[1], .55) and is_equal_approx(beats[5], 1.03),
		"the runner follows the slow pickup and leads the first sweep slightly to align the visible acceleration")
	check(beats[6] - beats[5] > beats[11] - beats[10] and beats[11] - beats[10] > beats[12] - beats[11],
		"the approach to cruise accelerates after the pickup")
	check(is_equal_approx(beats[-7], 2.84) and beats[-1] - beats[-2] > .30,
		"the closing lamp beats follow the slower notes in the WAV")
	for offset in range(Slots.TRACK.size()):
		var schedule := View.fruit_lamp_beats(View.MIN_LAMP_STEPS + offset)
		var ordered := true
		for i in range(1, schedule.size()):
			ordered = ordered and schedule[i] > schedule[i - 1]
		check(ordered and schedule.size() == View.MIN_LAMP_STEPS + offset, "every landing offset has distinct ordered lamp beats")
	var draws := 0
	var rng := {"rng": 1234567}
	for i in range(5000):
		var result := Slots.Fruit.roll(rng, all_bets, int(Slots.Fruit.config.jackpot.seed))
		if result.stop in Slots.draw_cells():
			draws += 1
	check(draws > 650 and draws < 850, "weighted main stops match the V4 bonus rate")

func open_from_menu(kind: String) -> void:
	app.desktop_view.interact("play")
	await frames()
	# The arcade menu is built on a background interface thread, so the first
	# frame after the click is not always enough.
	var button := app.companion_menu.find_child("Arcade_" + kind, true, false) as Button
	var waited := 0
	while button == null and waited < 180:
		button = app.companion_menu.find_child("Arcade_" + kind, true, false) as Button
		waited += 1
		await frames()
	if button == null:
		check(false, "machine has an entry in the arcade menu")
		return
	button.pressed.emit()
	await frames()

func check_view() -> void:
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames()
	app.model.state.profile.coins = 10000
	app.model.state.settings.large_text = true
	app.switch_mode("pet")
	var native := DisplayServer.get_name() != "headless"
	var origin := DisplayServer.screen_get_usable_rect().position + Vector2i(60, 60)
	app.companion_window.position = origin
	await open_from_menu(Slots.REELS)
	if native:
		check(app.companion_window.position == origin, "reels open at the pet window position")
	check(app.companion_window.content_scale_size == View.CANVAS, "reel cabinet opens in the companion window")
	var reel: Dictionary = app.model.state.camp.activity
	if reel.is_empty():
		return
	var reel_view: Control = app.desktop_view.get_child(0)
	await snapshot("s5_slots_reels_idle", app.companion_window)
	check(reel_view.find_children("*", "Button", true, false).all(
		func(button): return not (button.text.begins_with("暂停") or button.text.begins_with("继续"))),
		"reel cabinet omits pause and resume controls")
	reel.rng = seed_for_lines(3)
	await click(Vector2(207, 514))
	check(reel.stake == 200, "left click increases the reel wager by 100")
	await click(Vector2(207, 514), MOUSE_BUTTON_RIGHT)
	check(reel.stake == 100, "right click reduces the reel wager")
	for i in range(4):
		await click(Vector2(207, 514))
	await click(Vector2(602, 347))
	check(reel.spun and reel_view.motion == "spin", "pulling the lever starts reels through pointer input")
	var reel_time: float = reel_view.elapsed
	app.companion_window.focus_exited.emit()
	await press(KEY_P)
	check(not reel.paused and reel_view.elapsed > reel_time, "reels keep spinning after focus loss")
	var after_spin: int = app.model.state.profile.coins
	var stake_badge: Control = app.slot_stake_badge
	var reel_feedback := app.resource_badges.find_child("Value", true, false) as Label
	check(reel_feedback != null and reel_feedback.text == "-500 金币" and app.resource_badges.get_child_count() == 1,
		"reel round starts with exactly one shared stake deduction")
	var exit_button := reel_view.find_child("Exit", true, false) as Button
	var badge_fits: bool = View.ReelCabinet.GLASS.has_point(app.resource_badges.position + app.resource_badges.size * .5)
	check(badge_fits and reel_feedback != null and exit_button != null
		and not reel_feedback.get_global_rect().intersects(exit_button.get_global_rect()),
		"wallet change badge leaves the cabinet exit visible")
	reel_view.elapsed = .22
	reel_view.refresh()
	var panel: Panel = reel_view.strips_tiles[0][1]
	var spinning_icon: TextureRect = panel.get_child(0)
	check(not is_zero_approx(panel.position.y), "reel travels between rows while spinning")
	check((spinning_icon.position + spinning_icon.size * .5).is_equal_approx(panel.size * .5), "portrait stays centered on its moving cell")
	await snapshot("s5_slots_reels_spinning", app.companion_window)
	await press(KEY_ENTER)
	check(app.model.state.profile.coins == after_spin, "enter during animation cannot debit again")
	check(not is_instance_valid(app.slot_stake_badge) or app.slot_stake_badge == stake_badge,
		"enter during animation cannot issue another stake badge")
	check(reel_view.get_node_or_null("SlotResultLight") == null, "reel jackpot light waits for the last stop")
	reel_view.elapsed = reel_view.duration
	await frames()
	check(reel_view.motion.is_empty() and app.model.state.profile.coins == after_spin and reel.paid == 2500, "three lines pay five times the wager once")
	var credit_badge := app.resource_badges.find_child("Value", true, false) as Label
	check(credit_badge != null and credit_badge.text == "获得金币 +2,500" and app.resource_badges.get_child_count() == 1,
		"real three-line win shows one gross credit, not the net profit")
	var effect: Control = reel_view.reel_win
	reel_view.set_process(false)
	check(effect.active and reel_view.get_node_or_null("SlotResultLight") == null,
		"the reel result uses the dedicated warm cabinet effect")
	var lines := Slots.winning_lines(reel.grid)
	check(reel_view.reel_lines == lines and effect.paths.size() == lines.size(), "the display follows every committed winning path")
	effect.advance(maxf(0.0, .145 - effect.time))
	reel_view.refresh()
	check(effect.next_event == 2 and effect.hit_counts[lines[0][0]] == 1 and effect.hit_counts[lines[0][2]] == 0,
		"the first energy front reaches the middle cell before the last cell")
	check(effect.shown_amount() == 0, "the first count waits for the line to finish")
	var active_panel: Panel = reel_view.strips_tiles[lines[0][0] % 3][lines[0][0] / 3 + 1]
	check(active_panel.get_child(0).scale.x > 1.0 and active_panel.get_child(1).visible and active_panel.scale == Vector2.ONE,
		"the first animal bounces inside its fixed cell")
	effect.advance(.16)
	check(effect.shown_amount() > 0 and effect.shown_amount() < reel.paid, "the rolling amount follows completed lines")
	check(reel_view.reel_shown_payout() == effect.shown_amount(), "both reel readouts use the same rolling gross payout")
	effect.advance(effect.resonance + .10 - effect.time)
	reel_view.refresh()
	check(effect.shown_amount() == reel.paid and effect.title_label.text == "多线大奖", "resonance shows the aggregate payout and qualified title")
	check(effect.hit_counts == effect.final_counts, "all actual intersections have accumulated before resonance")
	await snapshot("s5_slots_reels", app.companion_window)
	reel_view.set_process(true)
	await press(KEY_SPACE)
	check(not effect.active and effect.events.is_empty() and effect.coin_traits.is_empty() and app.model.state.profile.coins == after_spin,
		"Space clears the presentation without making a transaction")
	check(reel_view.reel_shown_payout() == reel.paid, "the reel readout keeps the gross payout after skipping")
	check(reel_view.strips_tiles.all(func(column): return column.all(func(tile): return tile.get_child(0).scale == Vector2.ONE)),
		"skip restores every symbol immediately")
	app.model.state.settings.reduced_motion = true
	reel.rng = seed_for_lines(2)
	await press(KEY_ENTER)
	check(Slots.winning_lines(reel.grid).size() == 2 and not effect.active and reel_view.reel_lines.size() == 2,
		"reduced motion shows the static result and the settled balance")
	credit_badge = app.resource_badges.find_child("Value", true, false) as Label
	check(credit_badge != null and credit_badge.text == "获得金币 +1,250", "reduced-motion result reveals the same gross prize")
	after_spin = app.model.state.profile.coins
	app.model.state.settings.reduced_motion = false
	reel.rng = seed_for_lines(8)
	await press(KEY_ENTER)
	var full_board_wallet: int = after_spin - 500 + 50000
	check(reel_view.motion == "spin" and Slots.winning_lines(reel.grid).size() == 8 and reel.paid == 50000
		and app.model.state.profile.coins == full_board_wallet, "a real eight-line spin commits the 100× paytable result once")
	reel_view.elapsed = reel_view.duration
	await frames()
	check(effect.active and effect.full_board, "the actual eight-line outcome routes to the full-board profile")
	await press(KEY_ENTER)
	check(not effect.active and reel_view.motion.is_empty() and app.model.state.profile.coins == full_board_wallet,
		"Enter dismisses the celebration without starting or paying another spin")
	await snapshot("s5_slots_reels_settled", app.companion_window)
	await click(View.ReelCabinet.TAG.get_center())
	check(app.modal_open and app.companion_menu.title.contains("派彩概率"), "reel probability disclosure opens directly")
	if app.modal_open:
		var labels: Array[Node] = app.companion_menu.find_children("*", "Label", true, false)
		check(labels.any(func(label): return label.text.contains("96.9669%")) and
			labels.any(func(label): return label.text.contains("×0.5") and label.text.contains("×2.5")),
			"reel disclosure matches the enumerated return and fractional multipliers")
		await snapshot("s5_slots_reels_odds", app.companion_menu)
		app.close_modal()
		await frames()
	# The common reward float is the wallet credit, even when the player lost coins overall.
	for _step in range(4):
		await click(Vector2(207, 514), MOUSE_BUTTON_RIGHT)
	app.model.state.settings.reduced_motion = true
	reel.rng = seed_for_lines(1)
	await press(KEY_ENTER)
	credit_badge = app.resource_badges.find_child("Value", true, false) as Label
	check(reel.paid == 50 and app.model.state.profile.coins == full_board_wallet - 50 and credit_badge != null
		and credit_badge.text == "获得金币 +50", "a gross return below stake is shown as +50, not -50")
	if native:
		await create_timer(.22).timeout
		app.show_resource_changes()
		check(credit_badge.is_visible_in_tree() and credit_badge.get_parent().modulate.a > .75
			and app.companion_root.get_global_rect().encloses(credit_badge.get_global_rect()),
			"gross credit remains visibly inside the real cabinet after the wallet observer refresh")
		await snapshot("s5_slots_reels_credit50", app.companion_window)
	var entry_count: int = app.model.state.camp.activity.round_revision
	reel.rng = seed_for_lines(0)
	await press(KEY_ENTER)
	check(reel.paid == 0 and reel.round_revision == entry_count + 1 and app.model.state.profile.coins == full_board_wallet - 150,
		"no-win spin only debits its 100 stake")
	credit_badge = app.resource_badges.find_child("Value", true, false) as Label
	check(credit_badge == null or not credit_badge.text.contains("+"), "misses do not show a gain")
	app.model.state.settings.reduced_motion = false
	after_spin = app.model.state.profile.coins
	await check_reel_effects(reel_view)
	await click(Vector2(708, 48))
	check(app.model.state.camp.activity.is_empty(), "return closes reel cabinet")
	if "--slot-reels-only" in OS.get_cmdline_user_args():
		return
	await open_from_menu(Slots.FRUIT)
	var fruit: Dictionary = app.model.state.camp.activity
	check(fruit.get("kind") == Slots.FRUIT, "fruit cabinet opens through arcade menu")
	if fruit.is_empty():
		return
	var fruit_view: Control = app.desktop_view.get_child(0)
	for index in [0, 1, 3, 5, 7]:
		var expected: Texture2D = app.art.portrait(Slots.FRUIT_ACTORS[index])
		var expected_sheet: Texture2D = expected.atlas if expected is AtlasTexture else expected
		var shown := fruit_view.portraits[index] as AtlasTexture
		check(shown != null and shown.atlas == expected_sheet, "current character image in fixed betting slot " + str(index))
	var replay: AtlasTexture=app.art.portrait(Slots.REPLAY_ACTOR)
	check(fruit_view.replay_portrait.atlas==replay.atlas,"current monster image in draw slots")
	check(fruit_view.find_children("*", "Button", true, false).all(
		func(button): return not (button.text.begins_with("暂停") or button.text.begins_with("继续"))),
		"fruit cabinet omits pause and resume controls")
	var first := Vector2(140, 435)
	await click(first)
	check(fruit.repeat_bets[0] == 100 and app.model.state.profile.coins == after_spin, "left click adds an unfunded bet")
	await click(first, MOUSE_BUTTON_RIGHT)
	check(fruit.repeat_bets[0] == 0 and app.model.state.profile.coins == after_spin, "right click removes a bet without a refund")
	mouse(first, MOUSE_BUTTON_LEFT, true)
	await create_timer(.52).timeout
	mouse(first, MOUSE_BUTTON_LEFT, false)
	var held: int = fruit.repeat_bets[0]
	check(held > 100 and app.model.state.profile.coins == after_spin, "left hold adds multiple bets")
	mouse(first, MOUSE_BUTTON_RIGHT, true)
	await create_timer(.44).timeout
	mouse(first, MOUSE_BUTTON_RIGHT, false)
	var remaining: int = fruit.repeat_bets[0]
	check(remaining < held - 1 and app.model.state.profile.coins == after_spin, "right hold removes multiple bets")
	for i in range(3 if remaining > 0 else 0):
		await click(first, MOUSE_BUTTON_RIGHT)
	check(Slots.bet_total(fruit.repeat_bets) == 0 and app.model.state.profile.coins == after_spin, "removing all bets leaves the wallet unchanged")
	for i in range(8):
		await click(first + Vector2(i * 70.4, 0))
	fruit.rng = seed_for_draw()
	await press(KEY_ENTER)
	check(fruit.gifts.size() == 1 and fruit_view.motion == "spin", "keyboard starts the fruit machine")
	var stake_feedback := app.resource_badges.find_child("Value", true, false) as Label
	check(stake_feedback != null and stake_feedback.text.contains("8"), "fruit starts with the shared stake deduction feedback")
	var track_size: int = Slots.TRACK.size()
	var steps: int = fruit_view.lamp_beats.size()
	check(steps == track_size * 5 + posmod(int(fruit.stop) - maxi(0, fruit_view.prior_lamp), track_size),
		"five laps add only the steps needed to reach the result lamp")
	var fruit_time: float = fruit_view.elapsed
	app.companion_window.focus_exited.emit()
	await press(KEY_SPACE)
	check(not fruit.paused and fruit_view.elapsed > fruit_time, "fruit lights keep running after focus loss")
	var previous_setting: float = app.companion_scale("pet")
	var previous_size: Vector2i = app.companion_window.size
	check(app.companion_window.borderless and app.arcade_resize_grip.visible,"arcade uses the borderless cabinet resize grip")
	app.companion_window.size = Vector2i((View.FRUIT_CANVAS * 1.7).round())
	# 窗口比例被改后，机台守卫会在 0.4 秒内把画布重新锚定；等它跑完再截图。
	await create_timer(.55).timeout
	await frames()
	check(app.companion_scale("pet") == previous_setting and app.companion_window.size.x>previous_size.x,"arcade resize leaves pet size unchanged")
	var resized: Vector2i=app.companion_window.size
	app.apply_mode()
	await frames()
	check(app.companion_window.size==resized,"arcade size survives window layout refresh")
	if native:
		check(is_equal_approx(app.companion_root.position.x * 2.0, app.companion_window.get_visible_rect().size.x - View.CANVAS.x),
			"resized cabinet stays centered")
	check(app.desktop_view.get_child(0) == fruit_view and fruit_view.motion == "spin", "resizing retains the spinning view")
	var awarded: int = fruit.paid
	check(app.model.state.profile.coins == after_spin - 800 + awarded, "fruit winnings go directly to the wallet")
	after_spin = app.model.state.profile.coins
	fruit_view.elapsed = .55
	await frames()
	check(fruit_view.lamp_step > 0, "the first lamps have advanced")
	fruit_view.elapsed = View.SPIN_TIME - .01
	fruit_view._process(.04)
	fruit_view.elapsed = lerpf(fruit_view.award_times[0].y, fruit_view.award_times[0].z, .5)
	fruit_view._process(.01)
	check(fruit_view.flight_index() == 0 and fruit_view.highlight() == fruit.stop and fruit_view.displayed_payout == 0,
		"first gift travels from the draw lamp before lighting any destination")
	await snapshot("s5_slots_fruit_gift_flight", app.companion_window)
	fruit_view.elapsed = fruit_view.award_times[0].z + .10
	await frames()
	check(fruit_view.gifts_shown == 1 and fruit_view.lamp_step == fruit_view.lamp_beats.size(), "fruit cue progression follows running, stopping and gift lights")
	app.model.state.settings.reduced_motion = true
	await frames()
	check(fruit_view.motion.is_empty() and app.model.state.profile.coins == after_spin, "reduced motion does not pay again")
	check(fruit_view.get_node_or_null("SlotResultLight") == null, "ordinary fruit win keeps its regular result")
	if DisplayServer.get_name() != "headless":
		check(fruit_view.fruit_fanfare.stream == fruit_view.fruit_settle_cue(fruit), "fruit settle cue follows the awarded result")
	await snapshot("s5_slots_fruit", app.companion_window)
	await click(Vector2(143, 522))
	check(app.modal_open and app.companion_menu.title.contains("规则与结果"), "details opens the companion card menu")
	if app.modal_open:
		var labels: Array[Node] = app.companion_menu.find_children("*", "Label", true, false)
		check(labels.any(func(label): return label.text.contains("幸运送灯")) and
			labels.any(func(label): return label.text.contains("获得") and label.text.contains("金币")) and
			labels.any(func(label): return label.text.contains("投入 800 金币")),
			"details lists the previous stake, prize, net result and paytable")
		await snapshot("s5_slots_fruit_details", app.companion_menu)
		app.companion_menu_scroll.scroll_vertical = 450
		await frames()
		await snapshot("s5_slots_fruit_paytable", app.companion_menu)
		app.close_modal()
		await frames()
	fruit.paused = false
	check(fruit_view.start_button.text == "开始" and Slots.bet_total(fruit.repeat_bets) == 800, "start button keeps the same eight bets")
	for portrait in fruit_view.portraits:
		var large := View.fitted_portrait(portrait, Vector2.ZERO, View.LARGE_ICON_SIZE)
		var small := View.fitted_portrait(portrait, Vector2.ZERO, View.SMALL_ICON_SIZE)
		check(portrait is AtlasTexture and is_equal_approx(maxf(large.size.x, large.size.y), View.LARGE_ICON_SIZE) and
			is_equal_approx(maxf(small.size.x, small.size.y), View.SMALL_ICON_SIZE) and large.get_center().is_zero_approx() and
			small.get_center().is_zero_approx(), "both icon tiers fit around the center of the visible art")
	fruit.rng = seed_for_draw()
	await click(Vector2(382, 520))
	check(app.model.state.profile.coins == after_spin - 800 + fruit.paid and fruit.staked == fruit.repeat_bets,
		"one press plays the previous bets and settles the second spin")
	after_spin = app.model.state.profile.coins
	await click(first)
	var toolbar: HBoxContainer = fruit_view.find_child("ArcadeToolbar", true, false)
	check(["Minimize", "Volume", "Exit"].all(func(id): return toolbar.has_node(id)),
		"slot toolbar exposes minimize, volume and exit")
	var exit_key := toolbar.get_node("Exit") as Button
	check(exit_key != null and exit_key.is_visible_in_tree(), "the exit key is drawn inside the cabinet")
	exit_key.pressed.emit()
	await frames()
	check(app.model.state.camp.activity.is_empty() and app.model.state.profile.coins == after_spin, "exit has no wallet impact for an unfunded bet")
	await check_jackpots()
	if native:
		app.desktop_view.exit_activity()
		app.switch_mode("main")
		root.position = origin
		app.s4_menu.play_menu()
		await frames()
		var start := app.modal.find_child("Arcade_" + Slots.FRUIT, true, false) as Button
		check(start != null, "main arcade offers the fruit machine")
		if start != null:
			start.pressed.emit()
			await frames()
			check(app.companion_window.position == origin, "fruit opens at the main window position")
			app.desktop_view.exit_activity()
			await frames()
			check(app.current_window() == root and root.position == origin, "leaving the fruit machine restores the main window position")

var reel_performance := {}

func check_reel_effects(view: Control) -> void:
	var wallet: int = app.model.state.profile.coins
	var saved: Dictionary = view.activity().duplicate(true)
	var effect: Control = view.reel_win
	if "--slot-effects-debug" in OS.get_cmdline_user_args():
		check(view.preview_enabled, "the source debug flag enables the preview shortcuts")
		await press(KEY_F3)
		check(view.preview_lines.size() == 2 and effect.active, "F3 opens the visual preview through the window")
	view.preview_enabled = true
	view.set_process(false)
	for count in range(9):
		view.preview_reel_win(count)
		check(not view.preview_grid.is_empty() and view.preview_lines.size() == count and effect.active == (count > 0),
			"debug sample %d exposes exactly its expected lines" % count)
		if count == 0:
			continue
		if count == 8:
			for line_index in range(view.preview_lines.size()):
				var route: Array = view.preview_lines[line_index]
				var path: PackedVector2Array = effect.paths[line_index]
				for step in range(route.size()):
					var cell: int = route[step]
					var icon: TextureRect = view.strips_tiles[cell % 3][cell / 3 + 1].get_child(0)
					var center := icon.get_global_transform() * (icon.size * .5)
					# The visible line and portrait are now drawn in the same SubViewport.
					check((view.reel_effects.get_global_transform() * path[step]).is_equal_approx(center),
						"full-board route %d point %d crosses the portrait center" % [line_index, step])
		effect.advance(effect.resonance + .15)
		view.refresh()
		check(effect.hit_counts == effect.final_counts and effect.shown_amount() == view.preview_paid,
			"tier %d completes every hit and confirms the displayed amount" % count)
		if count in [1, 2, 3, 5, 8]:
			if count == 8:
				effect.advance(.10)
				view.refresh()
			await snapshot("s5_slots_reels_tier_%d" % count, app.companion_window)
		if count == 8:
			check(effect.full_board and effect.hit_counts[4] == 4 and effect.coin_traits.size() == 64 and effect.title_label.text == "满盘中奖",
				"full-board presentation has a dedicated phase and the center receives four hits")
		effect.advance(effect.total - effect.time + .01)
		view.refresh()
		check(not effect.active and effect.paths.is_empty() and effect.star_times.is_empty() and effect.coin_traits.is_empty(),
			"tier %d releases all transient state" % count)
	view.preview_reel_win(2, true)
	check(effect.final_counts.count(2) == 0, "alternate two-line sample has no intersection")
	view.preview_reel_win(2)
	check(effect.final_counts.count(2) == 1, "two-line sample has one shared cell")
	view.preview_reel_win(3)
	check(effect.final_counts[4] == 3, "three-line sample strikes the same cell three times")
	view.toggle_effects()
	view.toggle_shake()
	view.preview_reel_win(8)
	effect.advance(effect.resonance + .036)
	check(effect.coin_traits.size() == 32 and effect.star_times.size() == 40 and effect.shake_offset() == Vector2.ZERO,
		"light mode halves particle counts and shake can be disabled")
	view.toggle_effects()
	view.toggle_shake()
	for amount in [0, 1, 2]:
		effect.play(view.preview_lines, amount, 2, false, true)
		effect.advance(effect.resonance + .20)
		check(effect.shown_amount() == amount and not effect.title_label.visible and (amount > 0 or effect.coin_traits.is_empty()), "loss or break-even gets the true return and no award title")
	for i in range(20):
		view.preview_reel_win(i % 8 + 1)
		effect.advance(.26)
		view.skip_reel_win()
	check(effect.get_child_count() == 5 and view.activity() == saved and app.model.state.profile.coins == wallet,
		"restarts retain fixed nodes and never modify the active game or saved wallet")
	view.set_process(true)
	if DisplayServer.get_name() != "headless":
		for count in [0, 8]:
			await sample_reel_framerate(view, count)
	view.preview_reel_win(8)
	check(effect.active, "leaving the cabinet will also exercise disposal during an active celebration")

func sample_reel_framerate(view: Control, count: int) -> void:
	view.preview_reel_win(count)
	await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var previous := start
	var samples := PackedFloat64Array()
	while Time.get_ticks_usec() - start < 2100000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now - previous) / 1000.0)
		previous = now
	samples.sort()
	reel_performance[str(count)] = {"frames": samples.size(),
		"fps": samples.size() * 1000000.0 / (previous - start),
		"p95_ms": samples[int((samples.size() - 1) * .95)], "max_ms": samples[-1]}

func check_coin_count() -> void:
	var quick := CoinCount.duration(49)
	var full := CoinCount.duration(50)
	check(quick <= .15 and full >= .8, "49 coins settle quickly and 50 coins get the full count")
	check(CoinCount.amount_at(49, quick, quick) == 49 and CoinCount.amount_at(50, quick, full) < 50,
		"small counts finish while large counts are still rolling")
	check(CoinCount.should_tick(49, 50, 50, .01) and not CoinCount.should_tick(50, 50, 50, 1.0),
		"the final increment always plays a tick and unchanged counts stay quiet")

func wallet_label(amount: int) -> String:
	return "  " + Model.Economy.format(amount)

func check_jackpots() -> void:
	app.model.state.settings.reduced_motion = false
	await open_from_menu(Slots.FRUIT)
	var fruit: Dictionary = app.model.state.camp.activity
	if fruit.is_empty():
		return
	var view: Control = app.desktop_view.get_child(0)
	fruit.repeat_bets.fill(100)
	for index in [4, 2]:
		var tier: int = Slots.TRACK[index][1]
		fruit.paused = false
		fruit.rng = seed_for_lamp(index)
		var old_coins: int = app.model.state.profile.coins
		var old_balance: int = view.available_amount()
		await press(KEY_ENTER)
		check(view.motion == "spin" and fruit.stop == index and fruit.paid == tier * 100, "special outcome is committed before showing %d×" % tier)
		check(view.get_node_or_null("SlotResultLight") == null, "Claude light waits for the result %d×" % tier)
		view.elapsed = view.duration
		view._process(.01)
		var effect = view.fruit_win
		check(effect.active and effect.level == 3, "funded special lamp celebrates at its economic tier")
		check(effect.arrived == 0 and view.counter.text.ends_with(wallet_label(old_balance - 800)),
			"the wallet holds the post-stake balance until the result is shown")
		effect.time = effect.pulse_at - effect.spread_time
		check(effect.lamp_power(index) > .7 and effect.lamp_power(index + 1) == 0.0,
			"gold propagation starts at the committed lamp")
		effect.time += effect.LAMP_INTERVAL + .001
		check(effect.lamp_power(index - 1) > .7 and effect.lamp_power(index + 1) > .7,
			"adjacent lamps receive both fronts symmetrically")
		effect.time = effect.pulse_at - .001
		view._process(.002)
		check(effect.lamp_power((index + 12) % 24) > .95 and effect.arrived == 0,
			"opposite fronts join on the music accent before the first coin batch")
		check(app.model.state.profile.coins == old_coins - 800 + fruit.paid, "celebration does not settle special prize again")
		if DisplayServer.get_name() != "headless":
			check(view.fruit_fanfare.stream == Sounds.FRUIT_WIN and view.fruit_fanfare.playing, "special prize plays the V3 fanfare %d×" % tier)
		view._process(float(effect.LEVELS[effect.level].arrivals[0]) + .02 - effect.time)
		check(effect.arrived_batches == 1 and effect.arrived > 0 and effect.arrived < fruit.paid and
			view.counter.text.ends_with(wallet_label(old_balance - 800 + effect.arrived)),
			"the display balance follows the coin batches without reading the committed payout")
		if index == 4:
			await press(KEY_SPACE)
		else:
			view._process(2.24 - effect.time)
		check(not effect.active and not effect.multiplier.visible and
			view.counter.text.ends_with(wallet_label(old_balance - 800 + fruit.paid)), "skip and natural completion show the same final wallet")
	fruit.repeat_bets[0] = 0
	fruit.rng = seed_for_lamp(2)
	fruit.paused = false
	var before_unbacked: int = app.model.state.profile.coins
	await press(KEY_ENTER)
	view.elapsed = view.duration
	view._process(.01)
	check(not view.fruit_win.active and view.fruit_grade == 0 and fruit.paid == 0 and fruit.staked[0] == 0,
		"unbacked special lamp has no celebration")
	check(app.model.state.profile.coins == before_unbacked - 700, "unbacked special never pays fantasy coins")
	fruit.rng = seed_for_lamp(4)
	app.model.state.settings.reduced_motion = true
	await press(KEY_ENTER)
	check(view.motion.is_empty() and not view.fruit_win.active, "reduced motion keeps the result and skips flashing")
	await check_features(view, fruit)
	await check_two_awards(view, fruit)
	await check_fruit_net_result(view, fruit)
	await check_fruit_idle_redraw(view)
	check_special_timeline(view)
	await check_fruit_cumulative(view)
	await check_fruit_preview(view)

func check_fruit_net_result(view: Control, fruit: Dictionary) -> void:
	fruit.repeat_bets = [1000, 1000, 1000, 500, 0, 0, 0, 0]
	fruit.rng = seed_for_lamp(4)
	var before: int = app.model.state.profile.coins
	var old_balance: int = view.available_amount()
	await press(KEY_ENTER)
	check(Slots.bet_total(fruit.staked) == 3500 and fruit.paid == 30000 and
		app.model.state.profile.coins == before - 3500 + 30000, "the amount example is a real, committed 30× spin")
	# 跑灯期间顶部余额停在本轮开始前的读数减去投入，绝不提前暴露已提交的派彩。
	view.elapsed = View.SPIN_TIME * .5
	view._process(.01)
	check(view.counter.text.ends_with(wallet_label(old_balance - 3500)),
		"the wallet holds the post-stake balance while the lamps are still running")
	check(view.display_balance() == old_balance - 3500 and view.available_amount() == before - 3500 + 30000,
		"the display balance is presentation only, the real wallet already holds the payout")
	view.elapsed = view.duration
	view._process(.01)
	var effect = view.fruit_win
	view._process(.57 - (view.elapsed - View.SPIN_TIME))
	if DisplayServer.get_name() != "headless":
		await snapshot("s5_slots_fruit_payout_multiplier", app.companion_window)
		check(effect.multiplier.visible and not effect.payout_label.visible, "large odds appear briefly after the portrait")
	view._process(1.23 - (view.elapsed - View.SPIN_TIME) - effect.time)
	if DisplayServer.get_name() != "headless":
		await snapshot("s5_slots_fruit_payout_count", app.companion_window)
		check(not effect.multiplier.visible and effect.payout_label.visible and
			effect.payout_label.text != "+30,000", "the payout counter appears while the odds fold into the heading")
	check(view.displayed_payout < 30000 and view.counter.text.ends_with(
		wallet_label(old_balance - 3500 + effect.arrived)),
		"the display balance counts up with the arriving payout")
	view._process(2.6)
	if DisplayServer.get_name() != "headless":
		await snapshot("s5_slots_fruit_payout_result", app.companion_window)
		# 大数字是本轮真实派彩，投入与净盈亏退到下面一行明细。
		check(effect.payout_label.visible and effect.payout_label.text == "+30,000" and
			effect.payout_label.get_theme_font_size("font_size") >= 24 and
			effect.payout_label.get_theme_font_size("font_size") <= SlotPanel.AMOUNT_MAX_POINTS + view.font_size_bonus,
			"the settled result emphasizes the real payout within its own row")
	check(view.counter.text.ends_with(wallet_label(old_balance - 3500 + 30000)), "the wallet lands on the full payout")
	check(SlotPanel.net_phrase(26500) == "净赚 +26,500" and SlotPanel.net_phrase(-1500) == "净亏 1,500" and
		SlotPanel.net_phrase(0) == "收支持平", "the detail line never calls a loss a profit")
	view.show_details()
	await frames()
	if app.modal_open:
		var labels: Array[Node] = app.companion_menu.find_children("*", "Label", true, false)
		check(labels.any(func(label): return label.text.contains("30,000")) and
			labels.any(func(label): return label.text.contains("3,500")) and
			labels.any(func(label): return label.text.contains("赚取 26,500")), "details separate the base bet, the credited payout and the net")
		app.close_modal()
		await frames()
	app.model.state.settings.reduced_motion = true
	# 0 持平 / -1 亏损 / 1 盈利：只要真实派彩 > 0，主数字与到账音都给予正反馈金色与派彩音，
	# 不再用净盈亏压灰扫兴。
	for sign in [0, -1, 1]:
		fruit.repeat_bets = [0, 0, 0, 100, 0, 0, 0, 0 if sign > 0 else 200 if sign == 0 else 500]
		fruit.rng = seed_for_lamp(8)
		await press(KEY_ENTER)
		await frames()
		var paid: int = fruit.paid
		var net_units: int = paid - Slots.bet_total(fruit.staked)
		check((net_units > 0) == (sign > 0) and (net_units == 0) == (sign == 0),
			"the ordinary sample lands on the intended sign %d" % sign)
		check(effect.payout_label.text == View.FruitWinEffect.coin_text(paid, true),
			"ordinary results put the gross payout in the big number")
		check((effect.payout_label.material != null) == (paid > 0),
			"any positive payout gets the warm gold treatment")
		check((view.fruit_fanfare.stream == Sounds.FRUIT_WIN) == (paid > 0),
			"any positive ordinary payout keeps the win jingle")
		if DisplayServer.get_name() != "headless":
			await snapshot("s5_slots_fruit_payout_%d" % sign, app.companion_window)
	app.model.state.settings.reduced_motion = false

func check_fruit_idle_redraw(view: Control) -> void:
	# 开奖结果保持期间是有意的持续灯光（奇偶灯珠交替、铭牌呼吸），
	# 但必须有上限：24 Hz，绝不是每帧重绘。
	await frames()
	var before: int = view.draw_count
	for i in range(40):
		await process_frame
	if view.hold_live():
		check(view.draw_count - before <= 26, "the held result repaints at the hold rate, not every frame")
		# 有效改注把上一局清掉之后，机台必须真的停下来。
		view.reset_result()
	await frames()
	before = view.draw_count
	for i in range(40):
		await process_frame
	check(view.draw_count - before <= 2, "an idle cabinet stops repainting itself")
	view.queue_redraw()
	await frames()
	check(view.draw_count > before, "an explicit redraw still reaches the painter")

func check_fruit_cumulative(view: Control) -> void:
	var sample: Dictionary = view.sample_round(8)
	check(sample.fruit_result.preview and sample.special == "train" and sample.gifts.size() == 4,
		"the four-car train sample is a legal committed round")
	view.fruit_preview = sample
	view.motion = "spin"
	view.elapsed = 0.0
	view.begin_fruit_round(sample)
	check(view.fruit_shown_total() == 0, "nothing is counted before the first real award lands")
	check(view.voice_kind == "train" and view.voice_at >= View.SPIN_TIME,
		"the announcer is queued on the same timeline as the awards")
	var spoken: float = view.narrator.length("train")
	check(not view.fruit_audio_enabled() or spoken <= 0.0 or view.awards_at >= view.voice_at + spoken - .001,
		"a present announcer clip finishes before the first award starts")
	var running := 0
	for i in range(sample.gifts.size()):
		view.elapsed = view.award_times[i].z + .01
		view._process(.005)
		running += view.fruit_award(i)
		check(view.fruit_shown_total() == running, "the cumulative total equals the sum of revealed awards")
		check(running <= int(sample.paid), "the cumulative total never runs past the committed payout")
	check(view.fruit_shown_total() == int(sample.paid), "the last award completes the cumulative total")
	view.elapsed = view.duration
	view._process(.01)
	await frames()
	check(SlotPanel.state_of(view) == SlotPanel.AWARD_RESULT, "the settled special stays in the accumulated layout")
	check(view.total_label.visible and view.total_label.text == View.FruitWinEffect.coin_text(int(sample.paid), true),
		"the big number keeps the accumulated payout instead of recounting")
	var settled_total: int = view.fruit_shown_total()
	view._process(.6)
	check(view.fruit_shown_total() == settled_total, "the settlement never resets the accumulated total")
	view.skip_fruit_win()
	view.fruit_preview.clear()
	check(view.fruit_round() == view.activity() and view.motion.is_empty(),
		"leaving the sample returns to the live round")

func check_fruit_preview(view: Control) -> void:
	if not view.preview_enabled:
		return
	var saved: Dictionary = view.activity().duplicate(true)
	var wallet: int = app.model.state.profile.coins
	# 每个固定样本都必须先通过正式规则校验，调试预览不允许出现规则里不存在的组合。
	for sample in range(View.FRUIT_SAMPLES.size()):
		var round: Dictionary = view.sample_round(sample)
		check(round.fruit_result.preview and not Slots.valid(round), "debug sample is isolated: " + str(View.FRUIT_SAMPLES[sample].name))
		check(int(round.paid) == Slots.fruit_payout(round), "debug sample pays exactly what the rules compute")
	for sample in range(View.FRUIT_SAMPLES.size()):
		view.preview_fruit_win(sample)
		check(SlotPanel.voice_kind(view.fruit_preview) == SlotPanel.voice_kind(view.sample_round(sample)),
			"debug fixture keeps the announcer tied to the real type")
		check(view.activity() == saved and app.model.state.profile.coins == wallet,
			"debug spin leaves the live round and committed wallet untouched")
		if sample == 8:
			view.elapsed = view.award_times[1].y + .1
			view._process(.01)
			check(view.revealed_gifts() == 1 and view.flight_index() == 1, "first car remains confirmed during travel to the second car")
			check(view.award_chase(view.fruit_preview).x < 0, "the train never enables the generic chase light")
			await snapshot("s5_slots_fruit_two_awards_first", app.companion_window)
			view.elapsed = view.duration
			view._process(.01)
			await snapshot("s5_slots_fruit_two_awards_summary", app.companion_window)
			if DisplayServer.get_name() != "headless":
				var start := Time.get_ticks_usec()
				var previous := start
				var frames_ms := PackedFloat64Array()
				while view.fruit_win.active:
					await RenderingServer.frame_post_draw
					var now := Time.get_ticks_usec()
					frames_ms.append((now - previous) / 1000.0)
					previous = now
				frames_ms.sort()
				fruit_performance = {"frames": frames_ms.size(), "fps": frames_ms.size() * 1000000.0 / (previous - start),
					"p95_ms": frames_ms[int((frames_ms.size() - 1) * .95)], "max_ms": frames_ms[-1]}
				check(fruit_performance.max_ms < 1000.0 / 30.0, "native multi-award celebration stays above 30 FPS")
		var shots := {6: "random_big", 9: "train12", 10: "small_triple",
			11: "large_triple", 12: "super", 13: "max_jackpot", 14: "train24"}
		if shots.has(sample) and not view.fruit_preview.is_empty() and DisplayServer.get_name() != "headless":
			if int((view.fruit_preview.get("gifts", []) as Array).size()) > 1:
				view.elapsed = View.SPIN_TIME + .06
				view._process(.001)
				await snapshot("s5_v33_%s_confirm" % shots[sample], app.companion_window)
				view.elapsed = view.award_times[mini(1, view.award_times.size() - 1)].z + .12
				view._process(.001)
				await snapshot("s5_v33_%s_cumulative" % shots[sample], app.companion_window)
			view.elapsed = view.duration
			view._process(.001)
			view._process(1.35)
			await snapshot("s5_v33_%s_result" % shots[sample], app.companion_window)
		view.skip_fruit_win()
	view.preview_fruit_win(View.FRUIT_SAMPLES.size())
	check(not view.fruit_preview.is_empty() and view.fruit_preview == view.last_fruit_round and
		Slots.valid(view.fruit_preview), "debug replay reloads the previous committed round")
	view.elapsed = (View.SPIN_TIME if view.award_times.is_empty() else view.award_times[0].y) + .1
	view._process(.01)
	view.hide()
	check(view.motion.is_empty() and not view.fruit_win.active and view.fruit_preview.is_empty() and
		not view.fruit_phase.playing and not view.fruit_fanfare.playing and not view.fruit_voice.playing,
		"hiding the cabinet during a chase clears effect and audio")
	view.show()
	check(view.activity() == saved and app.model.state.profile.coins == wallet and
		view.counter.text.ends_with(wallet_label(view.available_amount())), "hidden/reopened preview returns to the real wallet")
	# Exit through the real toolbar while a committed jackpot is in progress.
	var fruit: Dictionary = view.activity()
	fruit.repeat_bets.fill(100)
	fruit.rng = seed_for_lamp(2)
	await press(KEY_ENTER)
	view.elapsed = view.duration
	view._process(.01)
	var final_wallet: int = app.model.state.profile.coins
	check(view.fruit_win.active and view.displayed_payout == 0, "exit test opens before jackpot coins arrive")
	await click(Vector2(718, 28))
	check(app.model.state.camp.activity.is_empty() and app.model.state.profile.coins == final_wallet,
		"closing a live jackpot preserves the committed wallet")

func check_features(view: Control, fruit: Dictionary) -> void:
	app.model.state.settings.reduced_motion = false
	for feature in ["train", "small_triple", "large_triple", "grand_slam"]:
		fruit.paused = false
		fruit.repeat_bets.fill(100)
		fruit.rng = seed_for_feature(feature)
		var before: int = app.model.state.profile.coins
		await press(KEY_ENTER)
		check(view.motion == "spin" and fruit.special == feature, "feature opens on actual spin " + feature)
		view.elapsed = view.lamp_beats[18]
		view._process(.01)
		var previous := posmod(view.highlight() - 1, Slots.TRACK.size())
		check(view.lamp_trail(previous, view.highlight()) > .7,
			"the running lamp has a bright tail across the previous cells")
		# 第三阶段：余辉必须比灯头弱得多，而且不能一圈都亮，否则看不出停灯位置。
		check(is_zero_approx(view.lamp_trail(posmod(view.highlight() - 9, Slots.TRACK.size()), view.highlight())),
			"the tail never lights half the board")
		if feature == "grand_slam":
			await snapshot("s5_slots_fruit_trail", app.companion_window)
		view.elapsed = lerpf(view.award_times[0].y, view.award_times[0].z, .52)
		view._process(.01)
		check(view.flight_index() == 0 and view.revealed_gifts() == 0 and fruit.stop in Slots.draw_cells(),
			"the special reaches its first step without revealing results early " + feature)
		if feature != "train":
			check(view.award_chase(fruit).x >= 0, "the chase animates from the draw lamp before payout " + feature)
		check(view.get_node_or_null("SlotResultLight") == null, "feature light waits for the prize reveal " + feature)
		if feature == "large_triple":
			await snapshot("s5_slots_fruit_triple_flight", app.companion_window)
		for i in range(fruit.gifts.size()):
			view.elapsed = view.award_times[i].z + .12
			view._process(.01)
			check(view.revealed_gifts() == i + 1 and view.highlight() == fruit.gifts[i], "feature awards a single next lamp")
			check(view.displayed_payout <= fruit.paid, "running payout never exceeds actual credited total")
		view.elapsed = view.duration
		view._process(.01)
		check(view.fruit_win.active and app.model.state.profile.coins == before - 800 + fruit.paid,
			"feature celebration plays without a duplicate debit or payout " + feature)
		if DisplayServer.get_name() != "headless":
			check(view.fruit_fanfare.stream == view.sounds.clip("fruit_victory"), "profit plays the victory music after " + feature)
			if feature == "grand_slam":
				var directory := OS.get_cmdline_user_args()[0].get_base_dir()
				check(view.fruit_fanfare.stream.save_to_wav(directory.path_join("s5_slots_fruit_super.wav")) == OK, "super prize audio preview")
				await snapshot("s5_slots_fruit_super", app.companion_window)
		view._process(2.4)

func check_two_awards(view: Control, fruit: Dictionary) -> void:
	fruit.repeat_bets.fill(100)
	fruit.rng = seed_for_feature("train", 2)
	var before: int = app.model.state.profile.coins
	await press(KEY_ENTER)
	var started: bool = fruit.gifts.size() == 2 and fruit.paid > 0 and view.motion == "spin"
	check(started, "start a settled two-award draw (gifts %s, paid %d, motion %s, paused %s, save failure %s)" %
		[str(fruit.gifts), fruit.paid, view.motion, fruit.paused, app.save_failure])
	if not started:
		return
	var audible := DisplayServer.get_name() != "headless"
	if audible:
		check(view.fruit_phase.playing and view.fruit_phase.stream == Sounds.FRUIT_SPIN, "spin plays the imported runner")
	view.elapsed = View.SPIN_TIME - .01
	view._process(.03)
	if audible:
		check(view.fruit_phase.stream == Sounds.FRUIT_DRAW, "draw flashes use the supplied hit WAV")
	for onset in View.DRAW_FLASH_ONSETS:
		view.elapsed = View.SPIN_TIME + onset + .03
		check(view.draw_flash_strength() > .9 and view.flight_index() == -1, "draw lamp pulses before launching an award")
		if onset > 0.0:
			view.elapsed = View.SPIN_TIME + onset - .02
			check(is_zero_approx(view.draw_flash_strength()), "the draw lamp dims in the gap before the next note")
	check(view.fruit_events[2][0] == view.awards_at,
		"the train plays one continuous running track after the spin and draw flash")
	check(is_equal_approx(view.award_times[0].x, view.awards_at) and
		is_equal_approx(view.award_times[1].x, view.award_times[0].z),
		"the second car departs exactly when the first car arrives")
	if audible:
		view.elapsed = view.awards_at - View.TRAIN_DEPARTURE_FLASH_TIME + .02
		view.queue_redraw()
		await snapshot("s5_slots_fruit_train_departure", app.companion_window)
	var running := 0
	for i in range(fruit.gifts.size()):
		var timing: Vector3 = view.award_times[i]
		var route: Vector2i = view.award_route(fruit, i)
		check(route.x == (fruit.stop if i == 0 else fruit.gifts[i - 1]) and route.y == 1,
			"the train advances one actual clockwise lamp on each step")
		check(posmod(route.x + 1, Slots.TRACK.size()) == fruit.gifts[i],
			"the train reaches the committed next lamp")
		view.elapsed = (timing.x + timing.z) * .5
		view._process(.001)
		check(view.award_chase(fruit).x == -1 and view.draw_flash_strength() < 0.0,
			"travel cannot restart a spawn flash or ordinary chase")
		check(view.revealed_gifts() == i and view.fruit_shown_total() == running,
			"the upcoming car is unrevealed until arrival")
		if audible:
			check(view.fruit_phase.stream == view.fruit_events[2][1] and not view.fruit_fanfare.playing,
				"both steps use the same mechanical track without a separate hit player")
		view.elapsed = timing.z + .01
		view._process(.001)
		running += view.fruit_award(i)
		check(view.revealed_gift_lamps() == fruit.gifts.slice(0, i + 1) and view.fruit_shown_total() == running,
			"each arrival locks the exact lamp and adds its capped payout once")
	check(running == fruit.paid, "both early cars contribute the exact total")
	view.elapsed = view.duration - .01
	view._process(.025)
	check(view.motion.is_empty() and app.model.state.profile.coins == before - 800 + fruit.paid,
		"the two-award presentation ends with a single settled payout")
	if audible:
		check(not view.fruit_phase.playing and view.fruit_fanfare.playing, "winning music plays only after both award landings")
	view._process(2.4)
	check(view.counter.text.ends_with(wallet_label(view.available_amount())), "final batch matches the committed wallet")
	check(not view.fruit_win.active and view.revealed_gift_lamps() == fruit.gifts,
		"both prize lamps stay highlighted after the celebration ends")
	if DisplayServer.get_name() != "headless":
		await snapshot("s5_slots_fruit_award_result", app.companion_window)
	await frames()
	check(view.total_label.visible and view.total_label.text == View.FruitWinEffect.coin_text(fruit.paid, true),
		"the special award summary keeps the accumulated payout, not the net")
	check(SlotPanel.state_of(view) == SlotPanel.AWARD_RESULT, "a multi-award round settles in the accumulated layout")

func check_special_timeline(view: Control) -> void:
	var cache := View.SlotVoice.cache.duplicate()
	for sample in [7, 8, 9, 14]:
		var a: Dictionary = view.sample_round(sample)
		view.fruit_preview = a
		view.motion = "spin"
		view.elapsed = 0.0
		# Exercise the silent fallback with the same committed results.
		View.SlotVoice.cache["train"] = null
		view.begin_fruit_round(a)
		view.elapsed = view.reveal_at + .1
		check(SlotPanel.state_of(view) == SlotPanel.CONFIRM and view.revealed_gifts() == 0 and
			view.fruit_shown_total() == 0, "the name reveal precedes and conceals the train awards")
		var departure: float = view.awards_at - View.TRAIN_DEPARTURE_FLASH_TIME
		for onset in View.TRAIN_DEPARTURE_FLASH_ONSETS:
			view.elapsed = departure + onset + .02
			check(view.draw_flash_strength() > .95 and view.flight_index() == -1 and view.revealed_gifts() == 0,
				"the departure lamp pulses before the train moves or reveals payouts")
		view.elapsed = departure + .23
		check(is_zero_approx(view.draw_flash_strength()), "the departure lamp dims between the two pulses")
		view.elapsed = view.awards_at + .02
		check(SlotPanel.state_of(view) == SlotPanel.AWARDS and view.award_chase(a).x == -1 and
			view.draw_flash_strength() < 0.0 and view.flight_index() == 0,
			"the contiguous train starts while the first prize is still covered")
		var track_events := 0
		for event in view.fruit_events:
			if is_equal_approx(float(event[0]), view.awards_at):
				track_events += 1
		check(track_events == 1, "one mechanical track covers every train length")
		# 派奖完成的那一下收尾音：晚于最后一节车厢，不和机械音轨抢拍。
		check(view.fruit_events.size() == 4 and view.fruit_events[3][0] > view.award_times[-1].z,
			"every award closes with a single completion cue")
		var running := 0
		var prior_time: float = view.awards_at
		var previous: int = a.stop
		for i in range(a.gifts.size()):
			var timing: Vector3 = view.award_times[i]
			check(is_equal_approx(timing.x, prior_time) and timing.z > timing.x,
				"the entire train has adjacent travel segments")
			check(is_equal_approx(timing.z - timing.x, View.AWARD_PATH_STEP),
				"every car keeps the uniform 0.70 s beat")
			check(a.gifts[i] == posmod(previous + 1, Slots.TRACK.size()), "the next car is the actual clockwise cell")
			view.elapsed = timing.z - .01
			check(view.fruit_shown_total() == running, "no car credits a displayed payout early")
			view.elapsed = timing.z + .001
			running += view.fruit_award(i)
			check(view.revealed_gifts() == i + 1 and view.fruit_shown_total() == running,
				"every car including zero-payout cars confirms with the exact cumulative amount")
			prior_time = timing.z
			previous = a.gifts[i]
		check(running == a.paid, "the final displayed amount matches the committed payout")
		if sample == 7:
			check(view.fruit_settle_cue(a) == view.sounds.clip("fruit_victory"),
				"a bonus-cell train keeps its mechanical track and closes with victory even at a net loss")
		view.skip_fruit_win()
	View.SlotVoice.cache = cache
	for kind in ["train", "small_triple", "large_triple", "grand_slam"]:
		var stream: AudioStreamWAV = view.narrator.stream(kind) as AudioStreamWAV
		check(stream != null and stream.mix_rate == 32000 and stream.get_length() > 0.0,
			"the supplied announcement is imported at its original sample rate: " + kind)

func check_special_audio_and_skip(view: Control) -> void:
	var wallet: int = view.available_amount()
	var victory: AudioStreamWAV = view.sounds.clip("fruit_victory")
	check(victory.get_length() > 4.0 and victory.loop_mode == AudioStreamWAV.LOOP_DISABLED,
		"the victory music is a full one-shot fanfare")
	var audible := DisplayServer.get_name() != "headless"
	for sample in [6, 8, 10, 11, 12, 15, 16, 17]:
		view.preview_fruit_win(sample)
		check(view.fruit_settle_cue(view.fruit_round()) == victory, "each profitable special uses the victory music")
		view.elapsed = view.award_times[-1].z - .01
		view._process(.001)
		check(not view.fruit_fanfare.playing, "victory music waits for the last payout")
		view.elapsed = view.duration - .001
		view._process(.002)
		if audible:
			check(view.fruit_fanfare.playing and view.fruit_fanfare.stream == victory and not view.fruit_phase.playing,
				"settlement plays the full victory music after the phase sound")
		view.skip_fruit_win()
		check(not view.fruit_fanfare.playing, "skipping settlement stops the victory music")
	view.preview_fruit_win(8)
	if audible:
		view.elapsed = view.voice_cues.back()[0] + .17
		view._process(.001)
		check(view.fruit_voice.playing and view.fruit_voice.stream == view.narrator.stream("train"),
			"the train title plays only the matching spoken recording")
	var volume: float = app.audio.volume
	app.audio.volume = 0.0
	view._process(.001)
	check(not view.fruit_voice.playing and not view.fruit_phase.playing, "muting during the title stops both audio players")
	view.skip_fruit_win()
	check(view.motion.is_empty() and not view.fruit_fanfare.playing and view.available_amount() == wallet,
		"skipping the muted title cannot replay sound or move the wallet")
	app.audio.volume = volume
	if audible:
		for sample in [10, 11, 12]:
			view.preview_fruit_win(sample)
			var round: Dictionary = view.fruit_round()
			var kind := SlotPanel.voice_kind(round)
			view.elapsed = view.voice_cues.back()[0] + .15
			view._process(.001)
			check(view.fruit_voice.playing and view.fruit_voice.stream == view.narrator.stream(kind)
				and view.elapsed < view.awards_at, "the supplied voice plays before the award: " + str(round.sample_name))
			view.skip_fruit_win()

func check_v35_rules() -> void:
	var m := Model.new()
	m.start_mission()
	m.state.mode = "pet"
	var store := Store.new()
	store.folder = "user://slot_v35_test"
	for stop in [2, 4, 3]:
		var modes := ["", "small_triple", "large_triple", "train"] if stop != 3 else [Slots.CHICKEN_SUPER]
		for mode in modes:
			m.camp_goals.stop_activity()
			check(m.camp_goals.start_activity(Slots.FRUIT), "open a basketball chicken transaction")
			m.state.profile.coins = 100000
			var round: Dictionary = m.state.camp.activity
			round.repeat_bets = [500, 100, 0, 100, 100, 0, 100, 0]
			round.rng = seed_for_chicken(stop, mode)
			var spin_only := Slots.new_game(Slots.FRUIT, int(round.rng))
			Slots.next_light(spin_only)
			var revision: int = round.round_revision
			check(m.camp_goals.play_cabinet_round(round.id, revision) and round.stop == stop and round.special == mode,
				"natural stop follows the seeded basketball chicken branch %s/%s" % [stop, mode])
			var expected := 0
			if stop == 3:
				check(round.rng == spin_only.rng and round.gifts == Slots.train_lamps(3, 24) and round.gifts.count(3) == 1,
					"the dedicated super traverses all 24 cells once without a second draw")
			elif not round.gifts.is_empty():
				expected = 500 * int(Slots.TRACK[stop][1])
			for lamp in round.gifts if not round.gifts.is_empty() else [stop]:
				var tile: Array = Slots.TRACK[lamp]
				if tile[0] != Slots.REPLAY:
					expected += int(round.staked[tile[0]]) * int(tile[1]) * (2 if mode == "grand_slam" else 1)
			check(round.paid == expected and m.state.profile.coins == 100000 - Slots.bet_total(round.staked) + expected,
				"basketball base and real funded cells are paid in one transaction")
			check(Slots.valid(round) and not m.camp_goals.play_cabinet_round(round.id, revision), "old revisions cannot pay twice")
			check(store.save(m.state), "persist basketball chicken result")
			var restored: Variant = store.load_state()
			check(restored != null and Slots.Fruit.matches(restored.camp.activity.gifts, round.gifts) and int(restored.camp.activity.paid) == expected
				and restored.profile.coins == m.state.profile.coins, "reload restores the exact route and wallet")
			var bad := round.duplicate(true)
			bad.stop = 0
			if not round.gifts.is_empty():
				check(not Slots.valid(bad), "secondary lamps cannot originate another award")

func check_v35_effects(view: Control) -> void:
	view.preview_fruit_win(17)
	var round: Dictionary = view.fruit_round()
	check(round.gifts.size() == 24 and view.fruit_events[2][0] == view.awards_at and view.voice_kind == "chicken_super",
		"the dedicated grand slam uses one continuous running track")
	check(SlotPanel.special_name(round) == "超级大奖" and SlotPanel.special_name(view.sample_round(12)) == "大满贯"
		and view.narrator.line(view.voice_kind) == "超级大奖"
		and view.narrator.has(view.voice_kind)
		and view.narrator.stream(view.voice_kind) != view.narrator.stream("grand_slam"),
		"super and grand slam have distinct voice bindings")
	var running := 0
	for i in range(round.gifts.size()):
		view.elapsed = view.award_times[i].z - .001
		check(view.revealed_gifts() == i and view.fruit_shown_total() == running, "each lap award waits for its landing")
		view.elapsed += .002
		running += view.fruit_award(i)
		check(view.revealed_gifts() == i + 1 and view.fruit_shown_total() == running, "each lap landing updates the balance once")
	check(running == round.paid, "all 24 revealed amounts add up to the paid result")
	view.elapsed = view.duration
	view._process(.001)
	check(view.celebration_age < 0.0, "the rainbow waits for settlement")
	view._process(1.4)
	view._process(12.0)
	check(view.celebration_age >= 12.0 and view.celebration_rim.visible and view.ready_to_act(),
		"profit flows around the window without blocking input")
	check(view.celebration_rim.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the rim passes through all mouse input")
	view.hide()
	check(view.celebration_age < 0.0 and not view.celebration_rim.visible, "closing clears the overlay")
	view.show()
	for sample in [6, 7, 5, 4, 10, 11, 12, 15, 16]:
		view.preview_fruit_win(sample)
		if sample in [10, 11, 12, 15, 16]:
			for i in range(view.award_times.size()):
				check(view.fruit_events[2 + i][1] == Sounds.FRUIT_AWARDS[mini(i, 1)][2]
					and view.fruit_events[2 + i][0] == view.award_times[i].z, "original hit is synchronized to its landing")
		if sample in [15, 16]:
			view.elapsed = view.awards_at + .01
			check(view.fruit_shown_total() == Slots.chicken_base(view.fruit_round()),
				"small basketball chicken displays its base before special landings")
		view.elapsed = view.duration
		view._process(.001)
		view._process(2.7)
		check((view.celebration_age >= 0.0) == (sample not in [7, 4]), "only profitable draws or jackpots celebrate")
		check(view.celebration_rim.visible == (sample in [10, 11, 12, 15, 16]), "ordinary draws use bulbs only")
		view.skip_fruit_win()
		check(view.celebration_age < 0.0 and not view.celebration_rim.visible, "skip clears both visual effects")
	for paid in [0, 500, 800]:
		var draw: Dictionary = view.sample_round(5)
		draw.paid = paid
		view.begin_celebration(draw)
		check((view.celebration_age >= 0.0) == (paid == 800) and not view.celebration_rim.visible,
			"ordinary zero and losses stay neutral, while a break-even payout can light the bulbs")
		if view.celebration_age >= 0.0:
			view.update_celebration(3.0)
		check(view.celebration_age < 0.0, "ordinary bulbs still expire")
		view.clear_celebration()
	app.model.state.settings.reduced_motion = true
	view.preview_fruit_win(17)
	view._process(.01)
	view._process(.4)
	check(view.celebration_age >= 0.0 and view.celebration_rim.material.get_shader_parameter("phase") == 0.0
		and view.celebration_rim.material.get_shader_parameter("strength") <= .45, "reduced motion uses a dim stationary rim")
	view._process(3.0)
	check(view.celebration_age >= 3.0 and view.celebration_rim.visible, "the static overlay also lasts until the next spin")
	view.skip_fruit_win()
	app.model.state.settings.reduced_motion = false

func check_fruit_only() -> void:
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	app.main_view.hide()
	await frames()
	app.close_modal()
	app.main_view.hide()
	app.model.state.profile.coins = 10000
	app.model.state.camp.activity = {}
	check(app.model.camp_goals.start_activity(Slots.FRUIT), "the isolated model opens the real fruit cabinet")
	var view := View.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	view.preview_enabled = true
	check(view.counter.text.begins_with("金币  "), "the fruit machine uses the short wallet label")
	check_v35_effects(view)
	check_special_timeline(view)
	await check_fruit_cumulative(view)
	check_special_audio_and_skip(view)
	var a: Dictionary = view.activity()
	a.repeat_bets.fill(100)
	a.rng = seed_for_feature("train", 2)
	var before: int = view.available_amount()
	view.begin_celebration(view.sample_round(17))
	view.start()
	check(view.motion == "spin" and a.gifts.size() == 2, "the normal start commits the two-car result")
	check(view.celebration_age < 0.0 and not view.celebration_rim.visible, "the next actual spin clears the previous lights")
	check(view.available_amount() == before - 800 + int(a.paid) and view.display_balance() == before - 800,
		"the wallet is committed while the display holds unrevealed gold")
	view.elapsed = view.award_times[0].z + .01
	view._process(.001)
	check(view.display_balance() == before - 800 + view.fruit_award(0),
		"the first actual train landing updates the displayed balance once")
	view.hide()
	check(view.motion.is_empty() and view.display_balance() == view.available_amount() and
		view.available_amount() == before - 800 + int(a.paid), "closing the sequence shows the committed wallet")
	check(not view.fruit_phase.playing and not view.fruit_fanfare.playing and not view.fruit_voice.playing,
		"closing the real sequence stops the cabinet audio")

func run() -> void:
	check_coin_count()
	check(View.FruitWinEffect.coin_text(1000000, true) == "+1,000,000" and
		View.FruitWinEffect.coin_text(-1064, true) == "−1,064" and
		View.FruitWinEffect.coin_text(0, true) == "0", "result amounts group digits and show the appropriate sign")
	var sample := Slots.new_game(Slots.FRUIT, 1)
	sample.stop = 6
	sample.staked[5] = 100
	sample.paid = 1500
	check(View.FruitWinEffect.grade(sample) == 2, "a mid-multiplier hit uses a medium reveal")
	sample.stop = 8
	sample.staked[5] = 0
	sample.staked[3] = 100
	sample.paid = 300
	check(View.FruitWinEffect.grade(sample) == 1, "a low-multiplier small payout stays at tier 1")
	sample.stop = 4
	sample.staked[0] = 100
	sample.paid = 3000
	check(View.FruitWinEffect.grade(sample) == 3, "a 30x high-multiplier stop upgrades to tier 3")
	sample.paid = 0
	check(View.FruitWinEffect.grade(sample) == 0, "a zero payout never celebrates")
	sample.stop = 9
	sample.gifts = [4, 3]
	sample.gift_amounts = [200, 0]
	check(View.FruitWinEffect.awards(sample) == PackedInt32Array([200, 0]), "per-lamp display uses the result snapshot")
	check_rules()
	check_v35_rules()
	if "--fruit-v34-only" in OS.get_cmdline_user_args():
		await check_fruit_only()
	else:
		await check_view()
	app.audio.stop_all()
	app.flush_save()
	var report := {"assertions": assertions, "failures": failures, "reel_performance": reel_performance,
		"fruit_performance": fruit_performance}
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
