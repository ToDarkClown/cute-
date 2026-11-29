extends SceneTree

const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")
const Registry = preload("res://scripts/garden_guard/economy/arcade_registry.gd")
const Slots = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const Cards = preload("res://scripts/garden_guard/s5_card_collection.gd")

var failures: Array[String] = []
var assertions := 0

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] == "--lock-probe":
		var lock := Store.new()
		lock.folder = args[1]
		var accepted := lock.lock_profile()
		print("ACQUIRED" if accepted else "BLOCKED")
		if accepted and args.size() > 2:
			await create_timer(float(args[2])).timeout
		quit(0 if accepted else 2)
		return
	if "--ui" in args:
		verify_ui.call_deferred()
		return
	run.call_deferred()

func run() -> void:
	var model := Model.new()
	var wallet = Model.Wallet
	var store := Store.new()
	store.folder = "user://economy_v3_test_%s" % Time.get_ticks_usec()
	check(model.state.profile.coins == 6000, "new wallet opens at 6000")
	check(store.valid(model.state), "fresh schema: " + store.error)
	check(model.migrate(model.state).profile.coins == 6000, "migration idempotent")
	var legacy := model.fresh()
	legacy.profile.erase("economy")
	legacy.profile.erase("economy_version")
	legacy.profile.coins = 37
	check(store.save(legacy), "legacy fixture writes: " + store.error)
	var loaded: Variant = store.load_state()
	check(loaded is Dictionary and loaded.get("profile", {}).get("coins") == 3700, "legacy ×100: " + store.error)
	if loaded is Dictionary:
		check(store.save(loaded), "migration writes: " + store.error)
		check(FileAccess.file_exists(store.folder + "/save.economy-original.json"), "migration preserves source")
		check(store.load_state().profile.coins == 3700, "migration persisted once")
		check(not store.save(legacy), "stale snapshot rejected")
	legacy.profile.coins = 10_000_001
	check(model.migrate(legacy).is_empty(), "oversize profile rejected")
	var recovery := Store.new()
	recovery.folder = "user://economy_v3_recovery_%s" % Time.get_ticks_usec()
	legacy.save_sequence = 0
	legacy.profile.coins = 37
	check(recovery.save(legacy) and recovery.save(legacy), "legacy recovery fixture")
	var original_backup := FileAccess.get_file_as_string(recovery.folder+"/save.bak.json")
	var corrupt := FileAccess.open(recovery.folder+"/save.json", FileAccess.WRITE)
	corrupt.store_string("broken")
	corrupt.close()
	var recovered: Dictionary = recovery.load_state()
	check(recovered.profile.coins == 3700 and recovery.persist_migration(recovered), "legacy backup recovers and migrates")
	check(FileAccess.get_file_as_string(recovery.folder+"/save.economy-original.json") == original_backup,
		"recovery preserves the exact unmigrated backup")
	var sum := 0
	for node in model.Progress.NODES:
		sum += model.talent_price(node)
	check(sum == 284400, "all 28 talents total")
	var start: Dictionary = model.state.duplicate(true)
	model.economy_persist = func():return false
	check(not model.buy_tree_talent("roots") and model.state == start, "talent write fault rollback")
	model.economy_persist = Callable()
	check(model.buy_tree_talent("roots") and model.buy_tree_talent("watch"), "early talents")
	check(not model.buy_tree_talent("orbit"), "insufficient coins")
	model.state = model.fresh()
	sum = 0
	for index in range(1, 101):
		var id := "G%03d" % index
		var quote := model.Economy.battle_quote(id, true)
		sum += quote.base + quote.chapter
		# Isolate settlement from combat and campaign selection prerequisites.
		model.state.mission_counter += 1
		model.state.battle = {"id":"mission_%d" % index, "level":id, "phase":"victory",
			"economy_version":3, "ruleset":"S5","modifier":""}
		check(model.settle(), "first-clear "+id)
		check(not model.settle(), "duplicate clear "+id)
	check(sum == 337500 and model.state.profile.coins == 343500, "100 first clears exact")
	model.state.mission_counter += 1
	model.state.battle = {"id":"mission_101", "level":"G001", "phase":"victory",
		"economy_version":3,"ruleset":"S5","modifier":""}
	check(model.settle() and model.state.battle.coins_earned == model.Economy.battle_quote("G001",false).replay, "replay frozen quote")
	model.state = model.fresh()
	check(model.camp_farm("daikon").contains("160") and model.state.profile.coins == 6160, "initial daikon")
	wallet.balance_change(model.state.profile, 136000, "legacy", "fund plots")
	for index in 3:
		check(model.camp_goals.buy_plot(), "expand %d" % index)
	check(not model.camp_goals.buy_plot(), "max plots")
	for index in 3:
		model.camp_goals.tend_plot(index, "carrot")
		model.camp_goals.tend_plot(index)
		check(model.camp_goals.production_plots()[index].remaining == 105, "independent water")
	model.camp_goals.tick(10.0)
	check(model.camp_goals.production_plots()[0].remaining == 105, "large dt cannot grow")
	model.camp_goals.tick(.1)
	check(model.camp_goals.production_plots()[0].remaining == 105, "main mode cannot grow")
	model.state.mode = "garden"
	model.camp_goals.tick(.1)
	check(model.camp_goals.production_plots()[0].remaining < 105, "garden mode grows")
	check(store.valid(model.state), "expanded profile valid: "+store.error)
	check(Registry.quote("play_pea", 100, 120000) == 500, "seed example")
	check(Registry.quote("play_ball", 100, 60000, 1) == 900, "breakout example")
	check(Registry.quote("play_bubble", 240, 60000, 2) == 910, "bubble example")
	check(Registry.quote("play_marble", 500, 60000, 3) == 800, "marble example")
	check(Registry.quote("play_pinball", 150, 60000) == 900, "pinball cap")
	check(Registry.quote("play_sky", 1000, 120000, 5) == 1400, "air-combat example")
	check(Registry.register("test_race", {"coefficient":[2,1],"clear":0},
		func(credit:int, _ms:int, stage:int):return credit <= 75 and stage == 0), "register extension")
	var activity := {"kind":"test_race","id":1}
	var first := Registry.settle(model.state, activity, 50, 60000)
	check(first.ok and first.applied == 100, "extension commits")
	check(not Registry.settle(model.state, activity, 50, 60000).ok, "extension dedup")
	check(Registry.quote("test_race", 76, 60000) == -1, "extension validator")
	var extension_store := Store.new()
	extension_store.folder = "user://economy_v3_extension_%s" % Time.get_ticks_usec()
	model.state.camp.test_race_checkpoint = activity
	check(extension_store.save(model.state), "extension saves: "+extension_store.error)
	var race_reloaded: Dictionary = extension_store.load_state()
	check(race_reloaded.profile.coins == model.state.profile.coins and
		not Registry.settle(race_reloaded, race_reloaded.camp.test_race_checkpoint, 50, 60000).ok,
		"extension checkpoint remains paid after reload")
	var balance: int = model.state.profile.coins
	var chips := {"chips":100}
	var fruit := Slots.new_game(Slots.FRUIT, 110)
	check(Slots.adjust_bet(fruit,chips,0,1) and Slots.spin_fruit(fruit,chips), "free fruit")
	var reels := Slots.new_game(Slots.REELS,110)
	check(Slots.spin_reels(reels,chips) and model.state.profile.coins == balance, "free reels isolate coins")
	check(Cards.pack_price("normal") == 1900 and Cards.pack_price("premium") == 3900 and Cards.pack_price("deluxe") == 7900, "pack quotes")
	var source := model.fresh()
	wallet.balance_change(source.profile, wallet.MAX_BALANCE - 6003, "legacy", "near cap")
	var capped: Dictionary = wallet.balance_change(source.profile, 100, "garden", "cap", "garden/1", 1)
	check(capped.applied == 3 and capped.requested == 100 and capped.balance_after == wallet.MAX_BALANCE, "partial credit at cap")
	check(not wallet.balance_change(source.profile, 100, "garden", "cap", "garden/1", 1).ok, "wallet checkpoint rejects duplicate")
	check(not wallet.balance_change(source.profile, 1, "invalid", "unknown").ok, "wallet rejects unknown source")
	var totals := {"main":0,"skin":0,"exchange":0,"furniture":0,"toys":0}
	for item in model.cosmetic_shop.items:
		if item.has("exchange") or item.has("token"):totals.exchange += 1
		else:
			totals.main += int(item.price)
			if item.kind == "skin":totals.skin += int(item.price)
	for spec in model.camp_goals.TOYS.values():
		totals.toys += model.Economy.shop_price(spec.price)
	for spec in model.camp_goals.PetProfiles.FURNITURE.values():
		totals.furniture += model.Economy.shop_price(spec.price)
	Registry.extensions.erase("test_race")
	check(not wallet.credit(source.profile, -1, "garden", "negative").ok, "reject negative credit")
	check(not wallet.spend(source.profile, 1.5, "shop", "fraction").ok, "reject fractional spending")
	check(not wallet.spend(source.profile, -100, "shop", "negative").ok, "reject negative spending")
	check(totals.main + totals.toys == 1136900 and totals.furniture == 88500 and totals.exchange == 8, "catalog totals and 8 exchanges")
	verify_live_settlement()
	verify_legacy_pending()
	var summary := {"complete":true,"assertions":assertions,"failures":failures,"catalog":totals}
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var output := FileAccess.open(args[0], FileAccess.WRITE)
		output.store_string(JSON.stringify(summary,"\t"))
		output.close()
	print(JSON.stringify(summary))
	call_deferred("quit", 0 if failures.is_empty() else 1)

func verify_live_settlement() -> void:
	var model := Model.new()
	var store := Store.new()
	store.folder = "user://economy_v3_live_%d" % Time.get_ticks_usec()
	model.economy_persist = func():return store.save(model.state)
	model.start_mission(false,"G001")
	model.state.battle.phase = "victory"
	model.state.battle.goal.result = "success"
	check(model.settle(), "campaign reward persists: "+store.error)
	check(store.load_state().profile.coins == 7600, "campaign reward readable from disk")
	for kind in ["play_pea", "play_ball", "play_bubble", "play_marble", "play_pinball"]:
		model.state = model.fresh()
		model.state.save_sequence = store.load_state().save_sequence
		check(model.camp_goals.start_activity(kind),"launch "+kind)
		var active: Dictionary = model.state.camp.activity
		active.score = 120
		active.economy_ms = 60000.0
		if kind == "play_bubble":active.bubble.credit = 240
		model.camp_goals.finish_activity()
		check(not model.state.camp.activity_result.is_empty(), "result persisted "+kind+": "+store.error)
		var loaded: Variant = store.load_state()
		var credit := 240 if kind == "play_bubble" else 120
		check(loaded is Dictionary and loaded.camp.get("activity_result",{}).get("coins",-1) == Registry.quote(kind,credit,60000),
			"durable results match "+kind)
		model.camp_goals.finish_activity()
		check(store.load_state().profile.coins == model.state.profile.coins,"end cannot repay "+kind)
	model.state = model.fresh()
	model.state.save_sequence = store.load_state().save_sequence
	check(model.camp_goals.start_activity("play_sky"),"launch sky")
	var model_sky: Script = model.camp_goals.SkyProgress
	check(model_sky.select_stage(model.state.camp.activity,1,1),"select sky")
	var gear := {"power":1,"weapons":[],"energy":0}
	check(model_sky.settle(model,true,450,gear,400,60000),"sky commit on Boss death: "+store.error)
	check(store.load_state().camp.activity.coins == 900,"sky durable first clear")
	check(not model_sky.settle(model,true,450,gear,400,60000),"sky cannot repay")
	model.economy_persist = Callable()

func verify_legacy_pending() -> void:
	var model := Model.new()
	var store := Store.new()
	store.folder = "user://economy_v3_pending_%d" % Time.get_ticks_usec()
	var profile: Dictionary = model.state.profile
	profile.erase("economy_version")
	profile.erase("economy")
	profile.coins = 31
	var cards := []
	for entry in Cards.catalog().slice(0,5):
		profile.card_dex[entry.id] = {"best_star":1,"stars":[1],"count":1}
		cards.append({"id":entry.id,"star":1,"coins":3,"first_copy":true})
	profile.card_pack_pending = {"id":"version_1_pack","style":"normal","price":19,"cards":cards,"pay_version":1}
	var old_slot := Slots.new_game(Slots.FRUIT, 7)
	old_slot.id = 1
	old_slot.actor = "bigmouth"
	old_slot.bets[0] = 7
	model.state.camp.activity_counter = 1
	model.state.camp.activity = old_slot
	check(store.save(model.state),"old pending fixture accepted: "+store.error)
	var loaded: Variant = store.load_state()
	check(loaded is Dictionary and loaded.profile.coins == 3800 and loaded.camp.activity.is_empty(),"prepaid fruit balance recovered once")
	check(Cards.pending_total(loaded.profile.card_pack_pending) == 1500,"old cards preserve frozen return")
	check(store.save(loaded),"pending pack migrated: "+store.error)
	check(store.load_state().profile.coins == 3800,"reloading cannot refund slot again")

func wallet_label_fits(label: Label) -> bool:
	var font := label.get_theme_font("font")
	return font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		label.get_theme_font_size("font_size")).x <= label.size.x

func verify_ui() -> void:
	var app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.model.state.profile.coins = 1_000_000_000
	for index in 3:
		check(app.model.camp_goals.buy_plot(), "UI fixture expansion %d" % (index + 2))
	app.switch_mode("garden")
	for index in 6:await process_frame
	var entry = app.desktop_view.find_child("ProductionPlots",true,false)
	check(entry is Button and entry.text.contains("田地"), "production has a visible garden entry")
	app.s4_menu.garden_plot_menu()
	for index in 8:await process_frame
	var visible_plots := 0
	for label in app.modal.find_children("*", "Label", true, false):
		if label.text in ["第 2 块地", "第 3 块地", "第 4 块地"]:
			visible_plots += 1
	check(visible_plots == 3, "production menu is reachable and lists all independent plots")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var window: Window = app.companion_menu
		var frame := window.get_texture().get_image()
		check(not frame.is_empty(), "native garden window frame")
		frame.save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/economy_garden_plots.png")
	app.close_modal()
	app.switch_mode("main")
	for index in 8:await process_frame
	app.model.state.profile.coins = 1_000_000_000
	root.size = root.min_size
	for index in 6:await process_frame
	app.main_view.refresh()
	check(app.main_view.coin_label.text == "1,000,000,000", "main wallet formats the maximum")
	check(wallet_label_fits(app.main_view.coin_label), "maximum wallet fits its label without clipping")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/economy_max_wallet.png")
	app.model.state.settings.large_text = true
	app.main_view.rebuild()
	check(wallet_label_fits(app.main_view.coin_label), "maximum wallet fits with large-text mode")
	var report := {"complete":true,"assertions":assertions,"failures":failures}
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	output.store_string(JSON.stringify(report))
	output.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
