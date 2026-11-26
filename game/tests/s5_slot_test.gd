extends SceneTree

const Slots = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const View = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Sounds = preload("res://scripts/garden_guard/s5_slot_sounds.gd")
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")
var assertions := 0
var failures := []
var app: Node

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
	event.position = point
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
	window.get_texture().get_image().save_png(directory.path_join(name + ".png"))

func seed_for_draw() -> int:
	for candidate in range(1, 3000):
		var game := Slots.new_game(Slots.FRUIT, candidate)
		game.bets.fill(1)
		Slots.spin_fruit(game, {"coins": 100})
		if game.stop in Slots.DRAW_CELLS and game.special.is_empty() and game.paid < 40 and View.highest_special(game) == 0:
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

func seed_for_feature(feature: String) -> int:
	for candidate in range(1, 8192):
		var game := Slots.new_game(Slots.FRUIT, candidate)
		game.bets.fill(1)
		Slots.spin_fruit(game, {"coins": 100})
		if game.special == feature:
			return candidate
	return 1

func seed_for_lines(count: int) -> int:
	for candidate in range(1, 500):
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
	var m := Model.new()
	m.start_mission()
	m.state.mode = "pet"
	m.state.profile.coins = 100
	check(m.camp_goals.start_activity(Slots.FRUIT), "fruit starts through the companion model")
	var fruit: Dictionary = m.state.camp.activity
	for i in range(all_bets.size()):
		for unit in range(all_bets[i]):
			Slots.adjust_bet(fruit, m.state.profile, i, 1)
	check(m.state.profile.coins == 56, "fruit debits each bet immediately")
	fruit.rng = seed_for_draw()
	check(Slots.spin_fruit(fruit, m.state.profile) and fruit.gifts.size() == 1 and fruit.stop in Slots.DRAW_CELLS and
		Slots.TRACK[fruit.gifts[0]][1] > Slots.SMALL_MULTIPLIER, "ordinary draw awards exactly one large lamp")
	var winnings := 0
	for lamp in fruit.gifts:
		winnings += Slots.lamp_payout(all_bets, lamp)
	check(fruit.paid == winnings and m.state.profile.coins == 56 + winnings, "gifts pay directly without charging the bet again")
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
	check(fruit.bets[0] == 1 and m.state.profile.coins == 55 + winnings, "one withdrawal refunds one coin")
	var store := Store.new()
	store.folder = "user://slot_test"
	check(store.save(m.state), "save paid result " + store.error)
	var loaded: Variant = store.load_state()
	check(loaded != null and loaded.camp.activity == fruit and loaded.profile.coins == 55 + winnings, "reload preserves paid result, repeat stake and refundable stake")
	var prior_version: Dictionary = m.state.duplicate(true)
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
	check(not Slots.adjust_bet(repeat, repeat_wallet, 0, 1) and repeat_wallet.coins == 0, "fruit cannot overdraw wallet")
	repeat_wallet.coins = 1
	check(not Slots.adjust_bet(repeat, repeat_wallet, 7, 1) and repeat_wallet.coins == 1, "per-character bet cap")
	var played: int = m.state.profile.arcade_completed
	m.camp_goals.activity_tick(10)
	m.camp_goals.finish_activity()
	m.camp_goals.stop_activity()
	m.camp_goals.stop_activity()
	check(m.state.profile.coins == 56 + winnings and m.state.profile.arcade_completed == played, "exit refunds pending bets once")
	check(m.camp_goals.start_activity(Slots.FRUIT) and m.state.camp.activity.repeat_bets == all_bets,
		"reopening retains the last completed round's selection")
	var bank := Sounds.new()
	for cue in Sounds.CUES:
		var stream := bank.clip(cue)
		check(stream.data.size() > 1000 and stream.data.has(255), "cabinet cue has synthesized PCM " + cue)
	check(bank.clip("jackpot").get_length() > bank.clip("win").get_length(), "jackpot fanfare extends regular win")
	check(bank.clip("fruit_jackpot").get_length() > 2.8 and bank.clip("fruit_jackpot").get_length() > bank.clip("fruit_win").get_length(),
		"fruit jackpot has its own extended two-part fanfare")
	var beats := View.fruit_lamp_beats(View.MIN_LAMP_STEPS)
	check(is_equal_approx(beats[-1], View.SPIN_TIME), "spin still finishes inside the spin time")
	check(beats.size() == Slots.TRACK.size() * 5 and View.BRAKE_STEPS > Slots.TRACK.size(), "fruit runner takes five full laps with a braking lap plus a crawl")
	var braking := beats.size() - View.BRAKE_STEPS
	for i in range(2, View.START_STEPS):
		check(beats[i] - beats[i - 1] < beats[i - 1] - beats[i - 2], "lamp intervals shrink during acceleration")
	var cruise := beats[View.START_STEPS] - beats[View.START_STEPS - 1]
	for i in range(View.START_STEPS + 1, braking):
		check(is_equal_approx(beats[i] - beats[i - 1], cruise), "the runner holds a steady mechanical cadence")
	check(cruise > .020 and cruise < .035, "the cruise stays inside a readable lamp rate")
	for i in range(braking, beats.size()):
		check(beats[i] - beats[i - 1] > beats[i - 1] - beats[i - 2], "the last full lap slows at each light")
	check(beats[-1] - beats[-2] > .30, "the closing lamp waits out its own beat")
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
	await open_from_menu(Slots.REELS)
	check(app.companion_window.content_scale_size == View.CANVAS, "reel cabinet opens in the companion window")
	var reel: Dictionary = app.model.state.camp.activity
	if reel.is_empty():
		return
	var reel_view: Control = app.desktop_view.get_child(0)
	check(reel_view.find_children("*", "Button", true, false).all(
		func(button): return not (button.text.begins_with("暂停") or button.text.begins_with("继续"))),
		"reel cabinet omits pause and resume controls")
	reel.rng = seed_for_lines(3)
	await click(Vector2(280, 430))
	check(reel.stake == 2, "large wager selector increases stake")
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
	check_rainbow(reel_view, false, "three winning reel lines")
	var lines := Slots.winning_lines(reel.grid)
	var winner_indices := []
	for line in lines:
		winner_indices.append_array(line)
	reel_view.celebrate = 0.0
	reel_view.refresh()
	check(reel_view.strips_tiles.all(func(column): return column.all(func(tile): return tile.get_child(0).scale == Vector2.ONE)),
		"the last reel stop leaves a short beat before the portraits grow")
	reel_view.celebrate = .40
	reel_view.refresh()
	check(reel_view.reel_lines == lines, "the display follows the committed winning paths")
	for col in range(3):
		var column: Array = reel_view.strips_tiles[col]
		check(not column[0].visible, "recycled offscreen tile stays hidden during celebration")
		for row in range(3):
			var tile: Panel = column[row + 1]
			var icon: TextureRect = tile.get_child(0)
			var rim: Panel = tile.get_child(1)
			var won := row * 3 + col in winner_indices
			check((icon.scale.x > 1.0) == won and rim.visible == won, "only winning symbols grow and receive a rim")
			check(tile.modulate == Color.WHITE and icon.modulate == Color.WHITE and tile.scale == Vector2.ONE, "celebration preserves colors and cell geometry")
	await snapshot("s5_slots_reels", app.companion_window)
	app.model.state.settings.reduced_motion = true
	reel_view.celebrate = .40
	reel_view._process(.01)
	check(reel_view.strips_tiles.all(func(column): return column.all(func(tile): return tile.get_child(0).scale == Vector2.ONE)),
		"reduced motion settles every symbol immediately")
	check(reel_view.reel_lines == lines and app.model.state.profile.coins == after_spin, "static result keeps the winning paths and credited payout")
	reel.rng = seed_for_lines(2)
	await press(KEY_ENTER)
	check(Slots.winning_lines(reel.grid).size() == 2 and reel_view.get_node_or_null("SlotResultLight") == null,
		"two lines keep the regular result and clear the previous jackpot light")
	after_spin = app.model.state.profile.coins
	app.model.state.settings.reduced_motion = false
	await click(Vector2(641, 31))
	check(app.model.state.camp.activity.is_empty(), "return closes reel cabinet")
	await open_from_menu(Slots.FRUIT)
	var fruit: Dictionary = app.model.state.camp.activity
	check(fruit.get("kind") == Slots.FRUIT, "fruit cabinet opens through arcade menu")
	if fruit.is_empty():
		return
	var fruit_view: Control = app.desktop_view.get_child(0)
	for index in [3, 5, 7]:
		var expected: AtlasTexture=app.art.portrait(Slots.FRUIT_ACTORS[index])
		check(fruit_view.portraits[index].atlas==expected.atlas,"current monster image in fixed betting slot "+str(index))
	var replay: AtlasTexture=app.art.portrait(Slots.REPLAY_ACTOR)
	check(fruit_view.replay_portrait.atlas==replay.atlas,"current monster image in draw slots")
	check(fruit_view.find_children("*", "Button", true, false).all(
		func(button): return not (button.text.begins_with("暂停") or button.text.begins_with("继续"))),
		"fruit cabinet omits pause and resume controls")
	var first := Vector2(58, 448)
	await click(first)
	check(fruit.bets[0] == 1 and app.model.state.profile.coins == after_spin - 1, "left card click pays immediately")
	await click(first, MOUSE_BUTTON_RIGHT)
	check(fruit.bets[0] == 0 and app.model.state.profile.coins == after_spin, "right card click refunds")
	mouse(first, MOUSE_BUTTON_LEFT, true)
	await create_timer(.52).timeout
	mouse(first, MOUSE_BUTTON_LEFT, false)
	var held: int = fruit.bets[0]
	check(held > 1 and app.model.state.profile.coins == after_spin - held, "left hold repeats debit")
	mouse(first, MOUSE_BUTTON_RIGHT, true)
	await create_timer(.44).timeout
	mouse(first, MOUSE_BUTTON_RIGHT, false)
	var remaining: int = fruit.bets[0]
	check(remaining < held - 1 and app.model.state.profile.coins == after_spin - remaining, "right hold repeats refunds")
	for i in range(remaining):
		await click(first, MOUSE_BUTTON_RIGHT)
	check(Slots.bet_total(fruit.bets) == 0 and app.model.state.profile.coins == after_spin, "per-card withdrawal refunds all selected units")
	for i in range(8):
		await click(first + Vector2(i * 80, 0))
	fruit.rng = seed_for_draw()
	await press(KEY_ENTER)
	check(fruit.gifts.size() == 1 and fruit_view.motion == "spin", "keyboard starts the fruit machine")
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
	check(not app.companion_window.borderless and not app.companion_window.unresizable,"arcade uses native resizable frame")
	app.companion_window.size=previous_size+Vector2i(50,40)
	await frames()
	check(app.companion_scale("pet") == previous_setting and app.companion_window.size.x>previous_size.x,"native resize leaves pet size unchanged")
	var resized: Vector2i=app.companion_window.size
	app.apply_mode()
	await frames()
	check(app.companion_window.size==resized,"native arcade size survives window layout refresh")
	check(app.desktop_view.get_child(0) == fruit_view and fruit_view.motion == "spin", "resizing retains the spinning view")
	var awarded: int = fruit.paid
	check(app.model.state.profile.coins == after_spin - 8 + awarded and Slots.bet_total(fruit.bets) == 0, "fruit winnings go directly to the wallet")
	fruit_view.elapsed = .55
	await frames()
	check(fruit_view.lamp_step > 0, "the first lamps have advanced")
	fruit_view.elapsed = View.SPIN_TIME - .01
	fruit_view._process(.04)
	fruit_view.elapsed = View.SPIN_TIME + View.STOP_BEAT + View.AWARD_FLIGHT * .5
	fruit_view._process(.01)
	check(fruit_view.flight_index() == 0 and fruit_view.highlight() == fruit.stop and fruit_view.displayed_payout == 0,
		"first gift travels from the draw lamp before lighting any destination")
	await snapshot("s5_slots_fruit_gift_flight", app.companion_window)
	fruit_view.elapsed = View.SPIN_TIME + View.STOP_BEAT + View.GIFT_TIME - .09
	await frames()
	check(fruit_view.gifts_shown == 1 and fruit_view.lamp_step == fruit_view.lamp_beats.size(), "fruit cue progression follows running, stopping and gift lights")
	app.model.state.settings.reduced_motion = true
	await frames()
	check(fruit_view.motion.is_empty() and app.model.state.profile.coins == after_spin - 8 + awarded, "reduced motion does not pay again")
	check(fruit_view.get_node_or_null("SlotResultLight") == null, "ordinary fruit win keeps its regular result")
	if DisplayServer.get_name() != "headless":
		for cue in ["fruit_start", "tick", "lamp_stop", "award_fly", "gift", "coin_count", "fruit_win"]:
			check(fruit_view.sounds.streams.has(cue), "fruit plays its cabinet cue " + cue)
	await snapshot("s5_slots_fruit", app.companion_window)
	await click(Vector2(287, 515))
	check(app.modal_open and app.companion_menu.title.contains("中奖详情"), "details opens the companion card menu")
	if app.modal_open:
		var labels: Array[Node] = app.companion_menu.find_children("*", "Label", true, false)
		check(labels.any(func(label): return label.text.contains("全部中奖倍率")) and
			labels.any(func(label): return label.text.contains("已到账")), "details lists recent payout and the paytable")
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
	check(app.model.state.camp.activity.is_empty() and app.model.state.profile.coins == after_spin - 16 + awarded * 2, "exit icon refunds only the newly funded bet")
	await check_jackpots()

func check_rainbow(view: Control, reduced_motion: bool, result: String) -> void:
	var light := view.get_node_or_null("SlotResultLight") as ColorRect
	check(light != null, "shared jackpot light appears for " + result)
	if light == null:
		return
	var material := light.material as ShaderMaterial
	check(material.shader == View.ResultLight.RESULT_SHADER and material.get_shader_parameter("tier") == View.ResultLight.RAINBOW,
		"uses the card pack's full rainbow effect for " + result)
	check(light.size == view.size and light.mouse_filter == Control.MOUSE_FILTER_IGNORE and material.get_shader_parameter("reduced_motion") == reduced_motion,
		"covers the cabinet without blocking controls and respects motion settings for " + result)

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
		check(view.special_tier == tier and view.celebrate < view.celebration_time, "special lamp triggers whole-cabinet celebration %d×" % tier)
		check_rainbow(view, false, "Claude %d×" % tier)
		check(app.model.state.profile.coins == old_coins - 8 + tier, "celebration does not settle special prize again")
		if DisplayServer.get_name() != "headless":
			var cue := View.fruit_result_cue(fruit, tier)
			check(view.fruit_fanfare.stream == view.sounds.clip(cue) and view.fruit_fanfare.playing, "special prize uses its own fanfare %d×" % tier)
			if tier == 100:
				var directory := OS.get_cmdline_user_args()[0].get_base_dir()
				check(view.fruit_fanfare.stream.save_to_wav(directory.path_join("s5_slots_fruit_jackpot.wav")) == OK,
					"rendered jackpot audio preview")
				await snapshot("s5_slots_fruit_jackpot", app.companion_window)
	fruit.repeat_bets[0] = 0
	fruit.rng = seed_for_lamp(3)
	fruit.paused = false
	var before_unbacked: int = app.model.state.profile.coins
	await press(KEY_ENTER)
	view.elapsed = view.duration
	view._process(.01)
	check(view.special_tier == 100 and fruit.paid == 0 and View.fruit_result_cue(fruit, 100) == "fruit_special",
		"unbacked special lamp still flashes with a landing cue")
	check(app.model.state.profile.coins == before_unbacked - 7, "unbacked special never pays fantasy coins")
	check_rainbow(view, false, "Claude landing without a matching bet")
	fruit.rng = seed_for_lamp(4)
	app.model.state.settings.reduced_motion = true
	await press(KEY_ENTER)
	check(view.special_tier == 25 and view.celebrate == view.celebration_time, "reduced motion keeps the result and skips flashing")
	check_rainbow(view, true, "reduced-motion Claude landing")
	await check_features(view, fruit)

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
		var first := View.SPIN_TIME + View.STOP_BEAT
		view.elapsed = first + View.AWARD_FLIGHT * .52
		view._process(.01)
		check(view.flight_index() == 0 and view.revealed_gifts() == 0 and fruit.stop in Slots.DRAW_CELLS,
			"special starts with a flight from the draw lamp " + feature)
		check(view.get_node_or_null("SlotResultLight") == null, "feature light waits for the prize reveal " + feature)
		if feature == "large_triple":
			await snapshot("s5_slots_fruit_triple_flight", app.companion_window)
		for i in range(fruit.gifts.size()):
			view.elapsed = first + i * view.gift_interval() + view.gift_interval() - .06
			view._process(.01)
			check(view.revealed_gifts() == i + 1 and view.highlight() == fruit.gifts[i], "feature awards a single next lamp")
			check(view.displayed_payout <= fruit.paid, "running payout never exceeds actual credited total")
		check(view.last_coin_sound >= 0.0 or fruit.paid == 0, "increasing balance plays repeated coin cues")
		view.elapsed = view.duration
		view._process(.01)
		check(view.celebrate < view.celebration_time and app.model.state.profile.coins == before - 8 + fruit.paid,
			"feature celebration plays without a duplicate debit or payout " + feature)
		check_rainbow(view, false, feature)
		if DisplayServer.get_name() != "headless":
			check(view.fruit_fanfare.stream == view.sounds.clip("fruit_" + feature), "feature has a dedicated cue " + feature)
			if feature == "super":
				var directory := OS.get_cmdline_user_args()[0].get_base_dir()
				check(view.fruit_fanfare.stream.save_to_wav(directory.path_join("s5_slots_fruit_super.wav")) == OK, "super prize audio preview")
				await snapshot("s5_slots_fruit_super", app.companion_window)

func run() -> void:
	check_rules()
	await check_view()
	app.audio.stop_all()
	app.flush_save()
	var report := {"assertions": assertions, "failures": failures}
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
