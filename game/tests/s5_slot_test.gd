extends SceneTree

const Slots = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const View = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Sounds = preload("res://scripts/garden_guard/s5_slot_sounds.gd")
const CoinCount = preload("res://scripts/garden_guard/s5_coin_count.gd")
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
	event.button_index = button
	event.pressed = down
	app.companion_window.push_input(event, true)

func click(point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		mouse(point, button, down)
	await frames()

func press(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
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
		var far := image.get_size() - Vector2i(6, 6)
		for corner in [Vector2i(5, 5), Vector2i(far.x, 5), Vector2i(5, far.y), far]:
			check(image.get_pixelv(corner).a == 0.0, name + " leaves cabinet corner clear at " + str(corner))

func seed_for_draw() -> int:
	for candidate in range(1, 3000):
		var game := Slots.new_game(Slots.FRUIT, candidate)
		game.bets.fill(1)
		Slots.spin_fruit(game, {"coins": 100})
		if game.stop in Slots.DRAW_CELLS and game.special.is_empty() and game.paid < 40 and game.gifts.all(
				func(lamp): return Slots.TRACK[lamp][0] != 0):
			return candidate
	return 1

func seed_for_lamp(index: int) -> int:
	for candidate in range(1, 4096):
		var game := Slots.new_game(Slots.FRUIT, candidate)
		game.bets.fill(1)
		Slots.spin_fruit(game, {"coins": 100})
		if game.special.is_empty() and game.stop == index:
			return candidate
	return 1

func seed_for_feature(feature: String, gift_count: int = -1) -> int:
	for candidate in range(1, 16384):
		var game := Slots.new_game(Slots.FRUIT, candidate)
		game.bets.fill(1)
		Slots.spin_fruit(game, {"coins": 100})
		if game.special == feature and (gift_count < 0 or game.gifts.size() == gift_count):
			return candidate
	return 1

func seed_for_lines(count: int) -> int:
	for candidate in range(1, 100000):
		var game := Slots.new_game(Slots.REELS, candidate)
		Slots.spin_reels(game, {"coins": 100})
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
	check(Slots.REEL_MULTIPLIERS == [0, 2, 8, 16, 32, 64, 128, 256, 512], "multi-line payout table")
	for seed_value in range(1, 31):
		var reels := Slots.new_game(Slots.REELS, seed_value)
		reels.stake = 5
		var profile := {"coins": 10}
		var spun := Slots.spin_reels(reels, profile)
		var lines := Slots.winning_lines(reels.grid).size()
		check(spun and profile.coins == 5 + 5 * Slots.REEL_MULTIPLIERS[lines], "reel payout follows number of lines")
		for i in range(2):
			Slots.spin_reels(reels, profile)
		profile.coins = 4
		var before := reels.duplicate(true)
		check(not Slots.spin_reels(reels, profile) and reels == before, "insufficient reel funds preserve result")
	var all_bets := [2, 3, 4, 5, 6, 7, 8, 9]
	for index in range(Slots.TRACK.size()):
		var tile: Array = Slots.TRACK[index]
		check(Slots.lamp_payout(all_bets, index) == (0 if tile[0] == Slots.REPLAY else all_bets[tile[0]] * tile[1]), "fruit pays the landed multiplier")
	check(Slots.FRUIT_ACTORS.slice(0, 2) == ["deepseek", "claude"] and
		Slots.FRUIT_LABELS.slice(0, 2) == ["篮球鸡", "萝卜猫"], "fruit betting slots show chicken first and cat second")
	check([Slots.lamp_payout(all_bets, 2), Slots.lamp_payout(all_bets, 3), Slots.lamp_payout(all_bets, 4)] ==
		[100, 200, 50], "chicken track cells pay its stake at 50x, 100x and 25x")
	var triple_lamp: int = Slots.SPECIAL_LAMPS["large_triple"][-1]
	check(Slots.lamp_payout(all_bets, 14) == 6 and Slots.lamp_payout(all_bets, triple_lamp) == 120 and
		"萝卜猫 40 倍" in Slots.SPECIAL_RULES["large_triple"], "cat pays 2x and 40x, including the last large triple lamp")
	var m := Model.new()
	m.start_mission()
	m.state.mode = "pet"
	m.state.profile.coins = 100
	check(m.camp_goals.start_activity(Slots.FRUIT), "fruit starts through the companion model")
	var fruit: Dictionary = m.state.camp.activity
	for i in range(all_bets.size()):
		for unit in range(all_bets[i]):
			Slots.adjust_bet(fruit, m.state.profile, i, 1)
	check(m.state.profile.coins == 100, "fruit keeps the wallet unchanged until the round starts")
	fruit.rng = seed_for_draw()
	check(Slots.spin_fruit(fruit, m.state.profile) and fruit.gifts.size() == 1 and fruit.stop in Slots.DRAW_CELLS and
		Slots.TRACK[fruit.gifts[0]][1] > Slots.SMALL_MULTIPLIER, "ordinary draw awards exactly one large lamp")
	var winnings := 0
	for lamp in fruit.gifts:
		winnings += Slots.lamp_payout(all_bets, lamp)
	check(fruit.paid == winnings and m.state.profile.coins == 56 + winnings, "gifts pay directly after the opening stake is deducted")
	check(Slots.bet_total(fruit.bets) == 0 and fruit.repeat_bets == all_bets, "the next round retains the settled selection as an unfunded repeat")
	var followup := fruit.duplicate(true)
	var followup_wallet := {"coins": 43}
	check(not Slots.spin_fruit(followup, followup_wallet) and followup_wallet.coins == 43, "repeat cannot overdraw the wallet")
	check(Slots.adjust_bet(followup, followup_wallet, 0, -1) and followup_wallet.coins == 43,
		"reducing an unfunded repeat never issues a refund")
	check(Slots.spin_fruit(followup, followup_wallet) and followup.staked[0] == 1 and followup_wallet.coins == followup.paid,
		"replay charges the selected unpaid stake exactly once")
	Slots.adjust_bet(fruit, m.state.profile, 0, 1)
	Slots.adjust_bet(fruit, m.state.profile, 0, 1)
	Slots.adjust_bet(fruit, m.state.profile, 0, -1)
	check(fruit.repeat_bets[0] == 3 and m.state.profile.coins == 56 + winnings, "editing an unfunded stake leaves the wallet unchanged")
	var store := Store.new()
	store.folder = "user://slot_test"
	check(store.save(m.state), "save paid result " + store.error)
	var loaded: Variant = store.load_state()
	check(loaded != null and loaded.camp.activity == fruit and loaded.profile.coins == 56 + winnings, "reload preserves paid result and the unfunded draft")
	var prior_version: Dictionary = m.state.duplicate(true)
	prior_version.profile.coins -= 1
	prior_version.camp.activity.bets[0] = 1
	prior_version.camp.activity.version = 6
	prior_version.camp.activity.erase("repeat_bets")
	check(store.save(prior_version), "the pre-repeat fruit version remains valid")
	var migrated_v6: Variant = store.load_state()
	check(migrated_v6 != null and migrated_v6.camp.activity.bets[0] == 1 and
		Slots.bet_total(migrated_v6.camp.activity.repeat_bets) == 0 and migrated_v6.profile.coins == 55 + winnings,
		"migration preserves an already-funded draft")
	var corrupt: Dictionary = m.state.duplicate(true)
	corrupt.camp.activity.gifts.append(corrupt.camp.activity.gifts[0])
	check(not store.valid(corrupt), "save rejects duplicate gift lights")
	var legacy_gifts: Dictionary = m.state.duplicate(true)
	legacy_gifts.camp.activity.gifts = [0, 8, 11]
	legacy_gifts.camp.activity.paid = 0
	check(store.valid(legacy_gifts), "old three-lamp draw remains loadable")
	if loaded != null:
		m.state = loaded
		fruit = m.state.camp.activity
	var old: Dictionary = m.state.duplicate(true)
	old.profile.coins = 56
	var old_fruit: Dictionary = old.camp.activity
	old_fruit.version = 5
	old_fruit.win = winnings
	old_fruit.number = 0
	old_fruit.guess_high = false
	old_fruit.erase("round_stake")
	check(store.save(old), "legacy slot save is accepted")
	var migrated: Variant = store.load_state()
	check(migrated != null and migrated.profile.coins == 56 + winnings and Slots.bet_total(migrated.camp.activity.bets) == 0,
		"legacy payout is collected once and unpaid draft clears")
	check(migrated != null and m.migrate(migrated).profile.coins == 56 + winnings, "migration is idempotent")
	var repeat := Slots.new_game(Slots.FRUIT, 42)
	var repeat_wallet := {"coins": Slots.MAX_BET}
	for unit in range(Slots.MAX_BET):
		Slots.adjust_bet(repeat, repeat_wallet, 7, 1)
	check(not Slots.adjust_bet(repeat, repeat_wallet, 0, 1) and repeat_wallet.coins == Slots.MAX_BET, "fruit cannot select more than the wallet can fund")
	repeat_wallet.coins = Slots.MAX_BET + 1
	check(not Slots.adjust_bet(repeat, repeat_wallet, 7, 1), "per-character bet cap")
	var played: int = m.state.profile.arcade_completed
	m.camp_goals.activity_tick(10)
	m.camp_goals.finish_activity()
	m.camp_goals.stop_activity()
	m.camp_goals.stop_activity()
	check(m.state.profile.coins == 56 + winnings and m.state.profile.arcade_completed == played, "exit leaves the wallet unchanged with an unfunded selection")
	check(m.camp_goals.start_activity(Slots.FRUIT) and m.state.camp.activity.repeat_bets == all_bets,
		"reopening retains the last completed round's selection")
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
	for feature in Slots.SPECIAL_NAMES:
		var game := Slots.new_game(Slots.FRUIT, seed_for_feature(feature))
		game.bets.fill(1)
		var wallet := {"coins": 100}
		check(Slots.spin_fruit(game, wallet) and game.special == feature and game.stop in Slots.DRAW_CELLS and Slots.valid(game), "feature stops on a draw lamp and validates " + feature)
		var total := 0
		for lamp in game.gifts:
			total += Slots.lamp_payout(game.staked, lamp)
		var multiplier := 2 if feature == "super" else 1
		check(game.paid == total * multiplier and wallet.coins == 100 + game.paid, "feature pays each lamp once " + feature)
		var damaged := game.duplicate(true)
		damaged.gifts.append(damaged.gifts[0])
		check(not Slots.valid(damaged), "feature save rejects duplicate lamps " + feature)
	var draws := 0
	var ordinary := 0
	var large_only := true
	var specials_at_draws := true
	for i in range(1, 5001):
		var game := Slots.new_game(Slots.FRUIT, (i * 2654435761) & 0xffffffff)
		game.bets.fill(1)
		Slots.spin_fruit(game, {"coins": 100})
		if game.stop in Slots.DRAW_CELLS:
			draws += 1
			if game.special.is_empty():
				ordinary += 1
				large_only = large_only and game.gifts.size() == 1 and Slots.TRACK[game.gifts[0]][1] > Slots.SMALL_MULTIPLIER
		elif not game.special.is_empty() or not game.gifts.is_empty():
			specials_at_draws = false
	check(draws > 300 and ordinary > draws * .75 and ordinary < draws * .89, "most draw stops give a single prize")
	check(large_only and specials_at_draws, "ordinary draws never target small lamps and features always start at a draw lamp")
	var train_sizes := {}
	for i in range(1, 850):
		var train := Slots.new_game(Slots.FRUIT, (i * 2654435761) & 0xffffffff)
		train.stop = Slots.DRAW_CELLS[0]
		var track := Slots.train_lamps(train)
		train_sizes[track.size()] = true
	check(train_sizes.size() == 24 and train_sizes.has(1) and train_sizes.has(24), "train can occupy any length from one lamp to the whole board")

func open_from_menu(kind: String) -> void:
	app.desktop_view.interact("play")
	await frames()
	var button := app.companion_menu.find_child("Arcade_" + kind, true, false) as Button
	if button == null:
		check(false, "machine has an entry in the arcade menu")
		return
	button.pressed.emit()
	await frames()

func check_view() -> void:
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames()
	app.model.state.profile.coins = 100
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
	check(reel_view.find_children("*", "Button", true, false).all(
		func(button): return not (button.text.begins_with("暂停") or button.text.begins_with("继续"))),
		"reel cabinet omits pause and resume controls")
	reel.rng = seed_for_lines(3)
	await click(Vector2(168, 430))
	check(reel.stake == 2, "left click increases the reel wager")
	await click(Vector2(168, 430), MOUSE_BUTTON_RIGHT)
	check(reel.stake == 1, "right click reduces the reel wager")
	await click(Vector2(168, 430))
	await click(Vector2(560, 199))
	check(reel.spun and reel_view.motion == "spin", "pulling the lever starts reels through pointer input")
	var reel_time: float = reel_view.elapsed
	app.companion_window.focus_exited.emit()
	await press(KEY_P)
	check(not reel.paused and reel_view.elapsed > reel_time, "reels keep spinning after focus loss")
	var after_spin: int = app.model.state.profile.coins
	check(not app.resource_badges.visible, "wallet change badge leaves the cabinet exit visible")
	reel_view.elapsed = .22
	reel_view.refresh()
	var panel: Panel = reel_view.strips_tiles[0][1]
	var spinning_icon: TextureRect = panel.get_child(0)
	check(not is_zero_approx(panel.position.y), "reel travels between rows while spinning")
	check((spinning_icon.position + spinning_icon.size * .5).is_equal_approx(panel.size * .5), "portrait stays centered on its moving cell")
	await snapshot("s5_slots_reels_spinning", app.companion_window)
	await press(KEY_ENTER)
	check(app.model.state.profile.coins == after_spin, "enter during animation cannot debit again")
	check(reel_view.get_node_or_null("SlotResultLight") == null, "reel jackpot light waits for the last stop")
	reel_view.elapsed = reel_view.duration
	await frames()
	check(reel_view.motion.is_empty() and app.model.state.profile.coins == after_spin and reel.paid == 32, "three lines pay sixteen times the wager once")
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
	effect.advance(effect.resonance + .10 - effect.time)
	reel_view.refresh()
	check(effect.shown_amount() == reel.paid and effect.title_label.text == "多线大奖", "resonance shows the aggregate payout and qualified title")
	check(effect.hit_counts == effect.final_counts, "all actual intersections have accumulated before resonance")
	await snapshot("s5_slots_reels", app.companion_window)
	reel_view.set_process(true)
	await press(KEY_SPACE)
	check(not effect.active and effect.events.is_empty() and effect.coin_traits.is_empty() and app.model.state.profile.coins == after_spin,
		"Space clears the presentation without making a transaction")
	check(reel_view.strips_tiles.all(func(column): return column.all(func(tile): return tile.get_child(0).scale == Vector2.ONE)),
		"skip restores every symbol immediately")
	app.model.state.settings.reduced_motion = true
	reel.rng = seed_for_lines(2)
	await press(KEY_ENTER)
	check(Slots.winning_lines(reel.grid).size() == 2 and not effect.active and reel_view.reel_lines.size() == 2,
		"reduced motion shows the static result and the settled balance")
	after_spin = app.model.state.profile.coins
	app.model.state.settings.reduced_motion = false
	reel.rng = seed_for_lines(8)
	await press(KEY_ENTER)
	var full_board_wallet: int = after_spin - int(reel.round_stake) + int(reel.paid)
	check(reel_view.motion == "spin" and Slots.winning_lines(reel.grid).size() == 8 and reel.paid == 1024
		and app.model.state.profile.coins == full_board_wallet, "a real eight-line spin commits the 512× paytable result once")
	reel_view.elapsed = reel_view.duration
	await frames()
	check(effect.active and effect.full_board, "the actual eight-line outcome routes to the full-board profile")
	await press(KEY_ENTER)
	check(not effect.active and reel_view.motion.is_empty() and app.model.state.profile.coins == full_board_wallet,
		"Enter dismisses the celebration without starting or paying another spin")
	after_spin = full_board_wallet
	await check_reel_effects(reel_view)
	await click(Vector2(641, 31))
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
	var first := Vector2(58, 448)
	await click(first)
	check(fruit.repeat_bets[0] == 1 and app.model.state.profile.coins == after_spin, "left click adds an unfunded bet")
	await click(first, MOUSE_BUTTON_RIGHT)
	check(fruit.repeat_bets[0] == 0 and app.model.state.profile.coins == after_spin, "right click removes a bet without a refund")
	mouse(first, MOUSE_BUTTON_LEFT, true)
	await create_timer(.52).timeout
	mouse(first, MOUSE_BUTTON_LEFT, false)
	var held: int = fruit.repeat_bets[0]
	check(held > 1 and app.model.state.profile.coins == after_spin, "left hold adds multiple bets")
	mouse(first, MOUSE_BUTTON_RIGHT, true)
	await create_timer(.44).timeout
	mouse(first, MOUSE_BUTTON_RIGHT, false)
	var remaining: int = fruit.repeat_bets[0]
	check(remaining < held - 1 and app.model.state.profile.coins == after_spin, "right hold removes multiple bets")
	for i in range(remaining):
		await click(first, MOUSE_BUTTON_RIGHT)
	check(Slots.bet_total(fruit.repeat_bets) == 0 and app.model.state.profile.coins == after_spin, "removing all bets leaves the wallet unchanged")
	for i in range(8):
		await click(first + Vector2(i * 80, 0))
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
	app.companion_window.size = Vector2i((Vector2(View.CANVAS) * 1.65).round())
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
	check(app.model.state.profile.coins == after_spin - 8 + awarded and Slots.bet_total(fruit.bets) == 0, "fruit winnings go directly to the wallet")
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
	check(fruit_view.motion.is_empty() and app.model.state.profile.coins == after_spin - 8 + awarded, "reduced motion does not pay again")
	check(fruit_view.get_node_or_null("SlotResultLight") == null, "ordinary fruit win keeps its regular result")
	if DisplayServer.get_name() != "headless":
		check(fruit_view.fruit_fanfare.stream == Sounds.FRUIT_WIN, "fruit uses the imported win jingle")
	await snapshot("s5_slots_fruit", app.companion_window)
	await click(Vector2(287, 515))
	check(app.modal_open and app.companion_menu.title.contains("中奖详情"), "details opens the companion card menu")
	if app.modal_open:
		var labels: Array[Node] = app.companion_menu.find_children("*", "Label", true, false)
		check(labels.any(func(label): return label.text.contains("全部中奖倍率")) and
			labels.any(func(label): return label.text.contains("已到账")) and
			labels.any(func(label): return label.text.contains("本轮投入") and label.text.contains("实际净收益")),
			"details lists the previous stake, actual payout, net income and paytable")
		await snapshot("s5_slots_fruit_details", app.companion_menu)
		app.companion_menu_scroll.scroll_vertical = 450
		await frames()
		await snapshot("s5_slots_fruit_paytable", app.companion_menu)
		app.close_modal()
		await frames()
	fruit.paused = false
	check(fruit_view.start_button.text == "开始" and Slots.bet_total(fruit.repeat_bets) == 8, "start button keeps the same eight bets")
	for portrait in fruit_view.portraits:
		var large := View.fitted_portrait(portrait, Vector2.ZERO, View.LARGE_ICON_SIZE)
		var small := View.fitted_portrait(portrait, Vector2.ZERO, View.SMALL_ICON_SIZE)
		check(portrait is AtlasTexture and is_equal_approx(maxf(large.size.x, large.size.y), View.LARGE_ICON_SIZE) and
			is_equal_approx(maxf(small.size.x, small.size.y), View.SMALL_ICON_SIZE) and large.get_center().is_zero_approx() and
			small.get_center().is_zero_approx(), "both icon tiers fit around the center of the visible art")
	fruit.rng = seed_for_draw()
	await click(Vector2(119, 514))
	check(app.model.state.profile.coins == after_spin - 16 + awarded * 2 and fruit.staked == fruit.repeat_bets,
		"one press plays the previous bets and settles the second spin")
	await click(first)
	var toolbar: HBoxContainer = fruit_view.find_child("ArcadeToolbar", true, false)
	check(toolbar.get_children().map(func(button): return str(button.name)) == ["Exit"], "slot toolbar keeps only exit")
	await click(Vector2(641,31))
	check(app.model.state.camp.activity.is_empty() and app.model.state.profile.coins == after_spin - 16 + awarded * 2, "exit has no wallet impact for an unfunded bet")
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
					check((effect.get_global_transform() * path[step]).is_equal_approx(center),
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

func check_jackpots() -> void:
	app.model.state.settings.reduced_motion = false
	await open_from_menu(Slots.FRUIT)
	var fruit: Dictionary = app.model.state.camp.activity
	if fruit.is_empty():
		return
	var view: Control = app.desktop_view.get_child(0)
	for index in [4, 2, 3]:
		var tier: int = Slots.TRACK[index][1]
		fruit.paused = false
		fruit.rng = seed_for_lamp(index)
		var old_coins: int = app.model.state.profile.coins
		await press(KEY_ENTER)
		check(view.motion == "spin" and fruit.stop == index and fruit.paid == tier, "special outcome is committed before showing %d×" % tier)
		check(view.get_node_or_null("SlotResultLight") == null, "Claude light waits for the result %d×" % tier)
		view.elapsed = view.duration
		view._process(.01)
		var effect = view.fruit_win
		check(effect.active and effect.level == (4 if tier == 100 else 3), "funded special lamp celebrates at its economic tier")
		check(effect.arrived == 0 and view.counter.text.ends_with("  %d" % (old_coins - 8)),
			"clock starts with the debited wallet and defers the committed return")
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
		check(app.model.state.profile.coins == old_coins - 8 + tier, "celebration does not settle special prize again")
		if DisplayServer.get_name() != "headless":
			check(view.fruit_fanfare.stream == Sounds.FRUIT_WIN and view.fruit_fanfare.playing, "special prize plays the V3 fanfare %d×" % tier)
			if tier == 100:
				var directory := OS.get_cmdline_user_args()[0].get_base_dir()
				check(view.fruit_fanfare.stream.save_to_wav(directory.path_join("s5_slots_fruit_jackpot.wav")) == OK,
					"rendered jackpot audio preview")
				await snapshot("s5_slots_fruit_jackpot_pulse", app.companion_window)
				view._process(.93 - effect.time)
				await snapshot("s5_slots_fruit_jackpot", app.companion_window)
		view._process(1.19 - effect.time)
		check(effect.arrived_batches == 1 and effect.arrived > 0 and effect.arrived < tier and
			view.counter.text.ends_with("  %d" % (old_coins - 8 + effect.arrived)), "first batch updates the displayed wallet")
		if tier == 25:
			await press(KEY_SPACE)
		else:
			view._process(1.70 - effect.time)
		check(not effect.active and not effect.multiplier.visible and
			view.counter.text.ends_with("  %d" % (old_coins - 8 + tier)), "skip and natural completion show the same final wallet")
	fruit.repeat_bets[0] = 0
	fruit.rng = seed_for_lamp(3)
	fruit.paused = false
	var before_unbacked: int = app.model.state.profile.coins
	await press(KEY_ENTER)
	view.elapsed = view.duration
	view._process(.01)
	check(not view.fruit_win.active and view.fruit_grade == 0 and fruit.paid == 0 and fruit.staked[0] == 0,
		"unbacked special lamp has no celebration")
	check(app.model.state.profile.coins == before_unbacked - 7, "unbacked special never pays fantasy coins")
	fruit.rng = seed_for_lamp(4)
	app.model.state.settings.reduced_motion = true
	await press(KEY_ENTER)
	check(view.motion.is_empty() and not view.fruit_win.active, "reduced motion keeps the result and skips flashing")
	await check_features(view, fruit)
	await check_two_awards(view, fruit)
	await check_fruit_net_result(view, fruit)
	await check_fruit_preview(view)

func check_fruit_net_result(view: Control, fruit: Dictionary) -> void:
	fruit.repeat_bets = [49, 50, 50, 12, 0, 0, 0, 0]
	fruit.rng = seed_for_lamp(4)
	var before: int = app.model.state.profile.coins
	await press(KEY_ENTER)
	check(Slots.bet_total(fruit.staked) == 161 and fruit.paid == 1225 and
		app.model.state.profile.coins == before - 161 + 1225, "the amount example is a real, committed 25× spin")
	view.elapsed = view.duration
	view._process(.01)
	var effect = view.fruit_win
	view._process(.57 - (view.elapsed - View.SPIN_TIME))
	if DisplayServer.get_name() != "headless":
		await snapshot("s5_slots_fruit_net_multiplier", app.companion_window)
		check(effect.multiplier.visible and not effect.net_label.visible, "large odds appear briefly after the portrait")
	view._process(1.23 - (view.elapsed - View.SPIN_TIME) - effect.time)
	if DisplayServer.get_name() != "headless":
		await snapshot("s5_slots_fruit_net_count", app.companion_window)
		check(not effect.multiplier.visible and effect.net_label.visible and
			effect.net_label.text != "+1,225", "the payout counter appears while the odds fold into the heading")
	check(view.displayed_payout == 0 and view.counter.text.ends_with("  %d" % (before - 161)),
		"counting the result in the center does not release the pending wallet payout")
	view._process(2.0)
	if DisplayServer.get_name() != "headless":
		await snapshot("s5_slots_fruit_net_result", app.companion_window)
		check(effect.net_label.visible and effect.net_label.text == "+1,225" and
			effect.net_label.get_theme_font_size("font_size") >= 53, "the settled result emphasizes the formatted payout")
	check(view.counter.text.ends_with("  %d" % (before - 161 + 1225)), "the wallet lands on the full payout")
	view.show_details()
	await frames()
	if app.modal_open:
		var labels: Array[Node] = app.companion_menu.find_children("*", "Label", true, false)
		check(labels.any(func(label): return label.text.contains("1,225")) and
			labels.any(func(label): return label.text.contains("161") and label.text.contains("+1,064")) and
			labels.any(func(label): return label.text.contains("×25")), "details separate the base bet, odds, credited payout and net")
		app.close_modal()
		await frames()
	app.model.state.settings.reduced_motion = true
	for net in [0, -1, 1]:
		fruit.repeat_bets = [1 - net, 0, 0, 1, 0, 0, 0, 0]
		fruit.rng = seed_for_lamp(8)
		await press(KEY_ENTER)
		if DisplayServer.get_name() != "headless":
			await snapshot("s5_slots_fruit_net_%d" % net, app.companion_window)
			var paid: int = fruit.paid
			check(effect.net_label.text == View.FruitWinEffect.coin_text(paid, true) and
				(effect.net_label.material != null) == (paid > 0),
				"ordinary results show credited coins only")
			check(absf(effect.net_label.get_rect().get_center().y - View.FruitWinEffect.PANEL.get_center().y) < 10,
				"ordinary result amount is centered vertically")
	app.model.state.settings.reduced_motion = false

func check_fruit_preview(view: Control) -> void:
	if not view.preview_enabled:
		return
	var saved: Dictionary = view.activity().duplicate(true)
	var wallet: int = app.model.state.profile.coins
	for sample in range(6):
		view.preview_fruit_win(sample)
		check(view.fruit_grade == mini(sample, 4), "debug fixture selects the requested tier")
		check(view.activity() == saved and app.model.state.profile.coins == wallet,
			"debug spin leaves the live round and committed wallet untouched")
		if sample == 5:
			view.elapsed = view.award_times[1].y + .1
			view._process(.01)
			check(view.revealed_gifts() == 1 and view.flight_index() == 1, "first award remains during the second chase")
			check(view.award_chase(view.fruit_preview).x >= 0, "the award chase supplies the lit lamp head during travel")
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
				check(fruit_performance.max_ms < 1000.0 / 30.0, "native two-award celebration stays above 30 FPS")
		view.skip_fruit_win()
	view.preview_fruit_win(6)
	check(view.fruit_preview.gifts.size() == 2, "debug replay loads the previous award snapshot")
	view.elapsed = view.award_times[0].y + .1
	view._process(.01)
	view.hide()
	check(view.motion.is_empty() and not view.fruit_win.active and view.fruit_preview.is_empty() and
		not view.fruit_phase.playing and not view.fruit_fanfare.playing, "hiding the cabinet during a chase clears effect and audio")
	view.show()
	check(view.activity() == saved and app.model.state.profile.coins == wallet and
		view.counter.text.ends_with("  %d" % wallet), "hidden/reopened preview returns to the real wallet")
	# Exit through the real toolbar while a committed jackpot is in progress.
	var fruit: Dictionary = view.activity()
	fruit.repeat_bets.fill(1)
	fruit.rng = seed_for_lamp(3)
	await press(KEY_ENTER)
	view.elapsed = view.duration
	view._process(.01)
	var final_wallet: int = app.model.state.profile.coins
	check(view.fruit_win.active and view.displayed_payout == 0, "exit test opens before jackpot coins arrive")
	await click(Vector2(641, 31))
	check(app.model.state.camp.activity.is_empty() and app.model.state.profile.coins == final_wallet,
		"closing a live jackpot preserves the committed wallet")

func check_features(view: Control, fruit: Dictionary) -> void:
	app.model.state.settings.reduced_motion = false
	for feature in Slots.SPECIAL_NAMES:
		fruit.paused = false
		fruit.repeat_bets.fill(1)
		fruit.rng = seed_for_feature(feature)
		var before: int = app.model.state.profile.coins
		await press(KEY_ENTER)
		check(view.motion == "spin" and fruit.special == feature, "feature opens on actual spin " + feature)
		view.elapsed = view.lamp_beats[18]
		view._process(.01)
		var previous := posmod(view.highlight() - 1, Slots.TRACK.size())
		check(view.lamp_trail(previous, view.highlight()) > 0.3, "running lamp leaves a visible trail")
		if feature == "super":
			await snapshot("s5_slots_fruit_trail", app.companion_window)
		view.elapsed = lerpf(view.award_times[0].y, view.award_times[0].z, .52)
		view._process(.01)
		check(view.flight_index() == 0 and view.revealed_gifts() == 0 and fruit.stop in Slots.DRAW_CELLS,
			"special starts with a chase from the draw lamp " + feature)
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
		check(view.fruit_win.active and app.model.state.profile.coins == before - 8 + fruit.paid,
			"feature celebration plays without a duplicate debit or payout " + feature)
		if DisplayServer.get_name() != "headless":
			check(view.fruit_fanfare.stream == Sounds.FRUIT_WIN, "feature uses the supplied win jingle " + feature)
			if feature == "super":
				var directory := OS.get_cmdline_user_args()[0].get_base_dir()
				check(view.fruit_fanfare.stream.save_to_wav(directory.path_join("s5_slots_fruit_super.wav")) == OK, "super prize audio preview")
				await snapshot("s5_slots_fruit_super", app.companion_window)
		view._process(2.0)

func check_two_awards(view: Control, fruit: Dictionary) -> void:
	fruit.repeat_bets.fill(1)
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
	var expected := [Vector3(5.44, 6.512, 8.104), Vector3(8.414, 9.462, 10.734)]
	check(is_equal_approx(view.duration, 11.044) and is_equal_approx(view.duration + Sounds.FRUIT_WIN.get_length(), 12.694),
		"the unscaled win jingle plays after the sped-up chase")
	for i in range(2):
		var timing: Vector3 = view.award_times[i]
		check(timing.is_equal_approx(expected[i]), "the V3 clips set the launch, travel and landing times")
		for note in range(19):
			var onset := note * .068
			view.elapsed = timing.x + (onset + .012) / View.AWARD_CHASE_RATE
			check(view.draw_flash_strength() > .4, "the draw tile pulses on every spawn note")
			view.elapsed = timing.x + (onset + .06) / View.AWARD_CHASE_RATE
			check(is_zero_approx(view.draw_flash_strength()), "the draw tile dims between spawn accents")
		view.elapsed = timing.x + 1.30 / View.AWARD_CHASE_RATE
		check(is_zero_approx(view.draw_flash_strength()), "the silent tail does not start another pulse")
		view.elapsed = timing.y + .025
		check(view.draw_flash_strength() < 0.0, "the draw tile stops pulsing when the chase moves")
		var route: Vector2i = view.award_route(fruit, i)
		check(route.x == fruit.stop and posmod(route.x + route.y, Slots.TRACK.size()) == fruit.gifts[i], "each chase starts at the draw lamp and ends at its prize")
		for phase in range(3):
			view.elapsed = timing[phase]
			view._process(.025)
			if audible:
				check(view.fruit_phase.stream == Sounds.FRUIT_AWARDS[i][phase] and not view.fruit_fanfare.playing,
					"the correct V3 WAV plays for this award phase")
				check(is_equal_approx(view.fruit_phase.pitch_scale, View.AWARD_CHASE_RATE if phase < 2 else 1.0),
					"the spawn and travel audio use the same rate as the sped-up lamps")
			check(view.revealed_gifts() == i + int(phase == 2), "the prize is revealed only on landing")
			check(view.revealed_gift_lamps() == fruit.gifts.slice(0, i + int(phase == 2)),
				"only landed prize lamps are locked on, including prizes from earlier chases")
		view.elapsed = timing.z + .08
		view._process(.01)
		check(view.fruit_lamp_hit_age(fruit, fruit.gifts[i]) < View.FruitWinEffect.HIT_TIME and
			view.displayed_payout == 0, "the landing synchronizes the hit while the wallet waits for the summary")
		if i > 0:
			check(view.revealed_gifts() == 2 and view.fruit_awards[0] + view.fruit_awards[1] == fruit.paid,
				"both awards remain revealed and use the capped committed payout")
	view.elapsed = view.duration - .01
	view._process(.025)
	check(view.motion.is_empty() and app.model.state.profile.coins == before - 8 + fruit.paid,
		"the two-award presentation ends with a single settled payout")
	if audible:
		check(not view.fruit_phase.playing and view.fruit_fanfare.playing, "winning music plays only after both award landings")
	view._process(2.0)
	check(view.counter.text.ends_with("  %d" % app.model.state.profile.coins), "final batch matches the committed wallet")
	check(not view.fruit_win.active and view.revealed_gift_lamps() == fruit.gifts,
		"both prize lamps stay highlighted after the celebration ends")
	if DisplayServer.get_name() != "headless":
		await snapshot("s5_slots_fruit_award_net_result", app.companion_window)
		check(view.fruit_win.net_label.text == View.FruitWinEffect.coin_text(fruit.paid, true),
			"the special award summary shows the actual payout")

func run() -> void:
	check_coin_count()
	check(View.FruitWinEffect.coin_text(1000000, true) == "+1,000,000" and
		View.FruitWinEffect.coin_text(-1064, true) == "−1,064" and
		View.FruitWinEffect.coin_text(0, true) == "0", "result amounts group digits and show the appropriate sign")
	var sample := Slots.new_game(Slots.FRUIT, 1)
	sample.stop = 4
	sample.staked[0] = 1
	sample.staked[1] = 14
	sample.paid = 25
	check(View.FruitWinEffect.grade(sample) == 2, "a net gain of ten on a 15-coin stake gets a medium reveal")
	sample.paid = 2
	check(View.FruitWinEffect.grade(sample) == 1, "a return below the stake never gets a jackpot treatment")
	sample.gifts = [4, 3]
	check(View.FruitWinEffect.awards(sample) == PackedInt32Array([2, 0]), "per-lamp display respects the wallet cap")
	check_rules()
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
