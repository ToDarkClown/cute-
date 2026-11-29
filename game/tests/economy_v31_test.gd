extends SceneTree

const Model := preload("res://scripts/garden_guard/model.gd")
const Store := preload("res://scripts/garden_guard/save_store.gd")
const Slots := preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Cards := preload("res://scripts/garden_guard/s5_card_collection.gd")
const CabinetRegistry := preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const SlotView := preload("res://scripts/garden_guard/s5_slot_view.gd")
const AppScene := preload("res://scenes/garden_guard/app.tscn")
const Dev := preload("res://scripts/garden_guard/economy/dev_statistics.gd")

# Exercise the production transaction behind the pending rules gate.
class GoldTestCompanion extends "res://scripts/garden_guard/s5_companion.gd":
	func _init(model: RefCounted) -> void:
		super(model)

	func cabinet_gold_approved(kind: String) -> bool:
		return kind in Arcade.Slots.NAMES

var assertions := 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)

func gold_model() -> RefCounted:
	var model := Model.new()
	model.camp_goals = GoldTestCompanion.new(model)
	return model

func open_round(model: RefCounted, kind: String) -> Dictionary:
	model.camp_goals.start_activity(kind)
	var active: Dictionary = model.state.camp.activity
	if kind == Slots.FRUIT:
		active.repeat_bets.fill(1)
	active.rng = 42
	return active

func test_gold_rounds() -> void:
	for kind in Slots.NAMES:
		var model := gold_model()
		model.economy_dev = Dev.new()
		var store := Store.new()
		store.folder = "user://v31_" + kind
		check(store.save(model.state), "seed persistent profile " + kind)
		model.economy_persist = func(): return store.save(model.state)
		var active := open_round(model, kind)
		var id := int(active.id)
		var expected := active.duplicate(true)
		var stake := 100 if kind == Slots.REELS else 800
		var payout := (Slots.reel_outcome(expected) if kind == Slots.REELS else Slots.fruit_outcome(expected)) * Slots.CHIP_UNIT
		check(model.camp_goals.session_chips.is_empty(), "gold starts without practice chips")
		var before: Dictionary = model.state.duplicate(true)
		var temp_path: String = store.folder + "/save.tmp.json"
		check(DirAccess.make_dir_absolute(temp_path) == OK, "block the real temporary write")
		check(not model.camp_goals.play_cabinet_round(id, 0) and model.state == before,
			"write failure rolls back both legs, RNG, draft and revision")
		check(store.load_state().profile.coins == before.profile.coins, "write failure retains old file")
		check(DirAccess.remove_absolute(temp_path) == OK, "unblock the temporary write")
		check(model.camp_goals.play_cabinet_round(id, 0), "retry uses same roll")
		active = model.state.camp.activity
		check(active.gold_paid == payout and active.rng == expected.rng, "retry matches original result")
		var ledger: Array = model.state.profile.economy.recent
		check(ledger[-2].source == "cabinet_stake" and ledger[-2].applied == -stake
			and ledger[-1].source == "cabinet_return" and ledger[-1].applied == payout
			and ledger[-2].tx_id == ledger[-1].tx_id, "paired durable wallet entries")
		var stats: Dictionary = model.economy_dev.bucket(kind)
		check(stats.spend == stake and stats.income == payout and stats.settlements == 1,
			"developer report includes both legs as one round")
		check(not model.camp_goals.play_cabinet_round(id, 0), "duplicate round input rejected")
		var balance: int = model.state.profile.coins
		model.camp_goals.stop_activity()
		var loaded: Dictionary = store.load_state()
		check(loaded.profile.coins == balance and loaded.camp.activity.is_empty(), "exit and reload keep one settlement")
		for mode in ["main", "garden", "pet"]:
			model.state.mode = mode
			check(model.state.profile.coins == balance, mode + " reads shared balance")
		active = open_round(model, kind)
		check(not model.camp_goals.play_cabinet_round(id, 0), "closed cabinet input cannot affect a reopened cabinet")
		model.state.profile.coins = stake - 1
		before = model.state.duplicate(true)
		check(not model.camp_goals.play_cabinet_round(active.id, 0) and model.state == before, "insufficient funds preserve state")
		model.state.profile.coins = Model.Wallet.MAX_BALANCE - 13
		for seed_value in range(1, 100):
			active.rng = seed_value
			expected = active.duplicate(true)
			payout = (Slots.reel_outcome(expected) if kind == Slots.REELS else Slots.fruit_outcome(expected)) * Slots.CHIP_UNIT
			if payout > stake + 13:
				break
		check(payout > stake + 13 and model.camp_goals.play_cabinet_round(active.id, 0)
			and active.gold_paid == stake + 13 and model.state.profile.coins == Model.Wallet.MAX_BALANCE,
			"wallet cap and receipt retain an exact, non-round amount")
		model.economy_persist = Callable()

func test_practice() -> void:
	var model := Model.new()
	for kind in Slots.NAMES:
		var item := CabinetRegistry.game(kind)
		check(item.start_label == "进入免费试玩" and item.description.contains("金币场派彩待确认"), "practice is opt-in")
		check(not model.camp_goals.start_activity(kind) and model.camp_goals.session_chips.is_empty(),
			"unapproved normal route never grants chips or spends gold")
		var before: Dictionary = model.state.profile.duplicate(true)
		check(model.camp_goals.start_activity(kind, false, 1, true), "explicit practice opens")
		var active: Dictionary = model.state.camp.activity
		active.repeat_bets.fill(1)
		check(model.camp_goals.play_cabinet_round(active.id, 0), "practice input settles")
		check(not model.camp_goals.play_cabinet_round(active.id, 0), "duplicate practice input ignored")
		var data: Dictionary = model.state.duplicate(true)
		data.camp.activity.chips = 999999999
		var migrated: Dictionary = model.migrate(data)
		check(migrated.camp.activity.is_empty() and migrated.profile == before, "old session chips disappear without conversion")
		model.camp_goals.stop_activity()
		check(model.state.profile == before, "practice leaves wallet, journal and permanent progress intact")
	var draft := Slots.new_game(Slots.FRUIT, 42)
	draft.repeat_bets[0] = 1
	draft.bets[0] = 5
	var clean := draft.duplicate(true)
	clean.bets.fill(0)
	check(Slots.fruit_outcome(draft) == Slots.fruit_outcome(clean) and draft.staked[0] == 1,
		"historical prepaid fields cannot self-stack with charged drafts")

func crash_child(folder: String, publish: bool) -> void:
	var model := gold_model()
	var store := Store.new()
	store.folder = folder
	model.state = store.load_state()
	var active := open_round(model, Slots.REELS)
	model.economy_persist = func():
		if publish and not store.save(model.state):
			return false
		var marker := FileAccess.open(folder + "/ready", FileAccess.WRITE)
		marker.store_string(str(model.state.profile.coins))
		marker.close()
		# Parent terminates the process while it is inside the transaction.
		OS.delay_msec(15000)
		return false
	model.camp_goals.play_cabinet_round(active.id, 0)
	model.economy_persist = Callable()
	quit(2)

func test_crash(publish: bool) -> void:
	var store := Store.new()
	store.folder = "user://v31_crash_" + str(publish)
	var model := Model.new()
	check(store.save(model.state), "seed crash fixture")
	var original: int = model.state.profile.coins
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/economy_v31_test.gd", "--", "crash-child", store.folder, str(publish)])
	check(pid > 0, "spawn isolated cabinet process")
	if pid <= 0:
		return
	var marker: String = store.folder + "/ready"
	var deadline := Time.get_ticks_msec() + 10000
	while not FileAccess.file_exists(marker) and OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(.03).timeout
	var signaled := FileAccess.file_exists(marker)
	check(signaled, "child reached transaction boundary")
	check(OS.kill(pid) == OK, "terminate child process")
	var loaded: Variant = store.load_state()
	var expected := int(FileAccess.get_file_as_string(marker)) if publish and signaled else original
	check(loaded is Dictionary and loaded.profile.coins == expected and loaded.camp.activity.is_empty(),
		"crash recovery keeps " + ("both wallet legs" if publish else "neither wallet leg"))
	if loaded is Dictionary:
		var book: Dictionary = loaded.profile.economy
		check(book.watermarks.has("cabinet_stake") == publish and book.watermarks.has("cabinet_return") == publish,
			"crash cannot leave an unmatched debit or credit")

func test_card_pack() -> void:
	var app := AppScene.instantiate()
	root.add_child(app)
	await process_frame
	app.flush_save()
	app.store.folder = "user://v31_card"
	var profile: Dictionary = app.model.state.profile
	profile.coins = 1899
	check(app.store.save(app.model.state), "seed card store")
	check(app.purchase_card_pack("normal").has("error"), "card purchase requires its cabinet")
	app.card_stage = true
	check(app.purchase_card_pack("normal").has("error") and profile.coins == 1899, "insufficient gold cannot open a pack")
	profile.coins = 1900
	var bought: Dictionary = app.purchase_card_pack("normal")
	check(bought.has("payload") and profile.coins == 0, "purchase requires full Economy V3 price")
	if not bought.has("payload"):
		app.queue_free()
		return
	var pending: Dictionary = profile.card_pack_pending.duplicate(true)
	check(app.purchase_card_pack("normal").has("error"), "cannot buy another pack while one is pending")
	var reloaded: Dictionary = app.store.load_state()
	check(reloaded.profile.coins == 0 and reloaded.profile.card_pack_pending == pending,
		"stopping after purchase retains exact pending payload")
	app.model.state = reloaded
	var payload := Cards.restore_pending(pending, app.art)
	var profile_after: Dictionary = reloaded.profile
	var temp_path: String = app.store.folder + "/save.tmp.json"
	check(DirAccess.make_dir_absolute(temp_path) == OK, "block card settlement write")
	check(app.settle_card_pack(payload) == -1 and profile_after.card_pack_pending == pending and profile_after.coins == 0,
		"failed card return restores pending entitlement")
	check(DirAccess.remove_absolute(temp_path) == OK, "unblock card write")
	profile_after.coins = Model.Wallet.MAX_BALANCE - 13
	check(app.settle_card_pack(payload) == 13 and profile_after.coins == Model.Wallet.MAX_BALANCE,
		"card return reports only what wallet actually credited")
	check(app.settle_card_pack(payload) == -1 and not app.store.load_state().profile.has("card_pack_pending"),
		"duplicate return rejected on disk and in memory")

	var legacy := pending.duplicate(true)
	legacy.id = "historical_pending"
	legacy.pay_version = 1
	legacy.price = 19
	for card in legacy.cards:
		card.coins = Cards.card_payout(Cards.PACKS.normal.pay[int(card.star) - 1], card.first_copy)
	profile_after.card_pack_pending = legacy
	profile_after.coins = 0
	check(app.store.save(app.model.state), "write migrated older card payload")
	app.model.state = app.store.load_state()
	var old_payload := Cards.restore_pending(legacy, app.art)
	check(app.settle_card_pack(old_payload) == Cards.pending_total(legacy) and app.settle_card_pack(old_payload) == -1,
		"old pending payout uses frozen legacy value exactly once")
	app.card_stage = false
	app.queue_free()
	await process_frame

func test_gold_views() -> void:
	var app := AppScene.instantiate()
	root.add_child(app)
	await process_frame
	app.flush_save()
	app.store.folder = "user://v31_gold_views"
	app.model.camp_goals = GoldTestCompanion.new(app.model)
	app.model.state.settings.reduced_motion = true
	for kind in Slots.NAMES:
		app.model.state.profile.coins = 1599
		var entry := CabinetRegistry.game(kind)
		entry.economy = "cabinet_gold"
		app.launch_arcade_activity(entry, 1, "main_menu")
		await process_frame
		var view: Control
		for child in app.desktop_view.get_children():
			if child is SlotView:
				view = child
				break
		check(is_instance_valid(view) and view.counter.text == "永久金币  1,599",
			"gold cabinet shows the full permanent balance " + kind)
		if not is_instance_valid(view):
			app.queue_free()
			return
		var active: Dictionary = app.model.state.camp.activity
		active.rng = 42
		if kind == Slots.FRUIT:
			active.repeat_bets.fill(1)
		view.start()
		var formatted: String = Model.Economy.format(app.model.state.profile.coins)
		check(active.spun and view.counter.text == "永久金币  " + formatted and
			app.observed_coins == app.model.state.profile.coins, "round refreshes cabinet and global wallet immediately")
		app.desktop_view.exit_activity()
		await process_frame
		check(app.main_view.coin_label.text == formatted, "return to main mode shows the updated wallet")
	app.queue_free()
	await process_frame

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args[0] == "crash-child":
		crash_child(args[1], args[2] == "true")
		return
	test_gold_rounds()
	test_practice()
	await test_crash(false)
	await test_crash(true)
	await test_card_pack()
	await test_gold_views()
	var report := {"assertions": assertions, "failures": failures, "complete": true}
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
