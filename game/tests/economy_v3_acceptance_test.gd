extends SceneTree

const Model := preload("res://scripts/garden_guard/model.gd")
const Store := preload("res://scripts/garden_guard/save_store.gd")
const Dev := preload("res://scripts/garden_guard/economy/dev_statistics.gd")
var assertions := 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)

func progression() -> void:
	var model := Model.new()
	for i in range(1, 101):
		var id := "G%03d" % i
		var next := "G%03d" % (i+1)
		check(model.available_level(id), id + " unlocked after prerequisite")
		check(not model.available_level(next), next + " locked before prerequisite")
		for first in [true, false]:
			var wallet: int = model.state.profile.coins
			check(model.start_mission(false, id), "start " + id)
			model.state.battle.phase = "victory"
			var expected: Dictionary = model.Economy.battle_quote(id, first)
			check(model.settle() and model.state.profile.coins - wallet == expected.base + expected.chapter + expected.replay,
				id + (" first" if first else " repeat") + " reward")
			check(not model.settle(), id + " duplicate rejected")
	var talents := Model.new()
	talents.add_coins(300000)
	for id in talents.Progress.NODES:
		var spec: Dictionary = talents.Progress.NODES[id]
		if not spec.parent.is_empty() and spec.parent not in talents.state.profile.tree:
			check(not talents.buy_tree_talent(id), id + " parent enforced")
		var gate: String = talents.talent_gate(id)
		if not gate.is_empty():
			check(not talents.buy_tree_talent(id), id + " level gate enforced")
			talents.state.profile.cleared.append(gate)
		check(talents.buy_tree_talent(id), id + " purchasable with prerequisites")
		if not gate.is_empty():
			talents.state.profile.cleared.erase(gate)

func test_stale_wallet_snapshot() -> void:
	var model := Model.new()
	var store := Store.new()
	store.folder = "user://economy_acceptance_stale"
	check(store.save(model.state), "first wallet snapshot saved")
	var stale: Dictionary = model.state.duplicate(true)
	model.economy_persist = func():return store.save(model.state)
	check(model.buy_tree_talent("roots"), "newer wallet and ownership saved together")
	check(not store.save(stale), "old Economy V3 snapshot cannot be promoted on write")
	var loaded: Variant = store.load_state()
	check(loaded is Dictionary and loaded.profile.coins == 4500 and "roots" in loaded.profile.tree,
		"newer wallet and ownership survive the stale write")
	model.economy_persist = Callable()

func test_plots() -> void:
	var model := Model.new()
	var tracker := Dev.new()
	model.economy_dev = tracker
	model.state.mode = "garden"
	model.add_coins(146000)
	for _i in range(3):
		check(model.camp_goals.buy_plot(), "production slot unlock")
	model.state.profile.cleared.append("G042")
	check(model.buy_growth("caretaker", 1), "G042 automatic harvest is purchased for the four plots")
	var camp: Dictionary = model.state.camp
	camp.auto_care = true
	var lower: float = camp.online
	for plot in camp.production_plots:
		plot.auto = true
	for _tick in range(240):
		model.camp_goals.tick(1.0, false)
	check(is_equal_approx(float(camp.online)-lower, 240.0), "hidden garden production")
	for i in range(1, 5):
		check(tracker.bucket("garden/%d" % i).income >= 100, "plot independently harvested while hidden")
	var store := Store.new()
	store.folder = "user://economy_acceptance_plots"
	check(store.save(model.state), "four plots save: " + store.error)
	var restored: Array = store.load_state().camp.production_plots
	for i in range(3):
		var original: Dictionary = model.state.camp.production_plots[i]
		var plot: Dictionary = restored[i]
		check(plot.crop_id == original.crop_id and plot.cycle == original.cycle and plot.harvested == original.harvested
			and plot.watered == original.watered and plot.auto == original.auto and is_equal_approx(plot.remaining, original.remaining),
			"production plot %d round trip" % (i+2))

func marathon() -> void:
	const STAGES = {"play_ball":50000, "play_bubble":500000, "play_pinball":1, "play_marble":400000}
	var store := Store.new()
	for kind in STAGES:
		var model := Model.new()
		var stage: int = STAGES[kind]
		if kind == "play_ball":model.state.camp.breakout_checkpoint = stage
		check(model.camp_goals.start_activity(kind, false, stage), kind + " starts")
		var activity: Dictionary = model.state.camp.activity
		activity.elapsed = 1000000.0
		activity.economy_ms = 1000000000.0
		if kind == "play_ball":
			activity.shots = 1
			activity.breakout.next_drop = 1000002.0
		model.camp_goals.activity_tick(.01)
		if kind == "play_ball":
			check(activity.elapsed > 1000000.0 and activity.economy_ms > 1000000000.0,
				"breakout economy time advances after the former ten-hour limit")
		check(not activity.ended and not model.state.camp.activity.is_empty(), kind + " survives extended clock")
		check(store.valid(model.state), kind + " extended clock and generated stage validate: " + store.error)
		var disk := Store.new()
		disk.folder = "user://economy_marathon_" + kind
		check(disk.save(model.state), kind + " marathon file saves: " + disk.error)
		var restored: Variant = disk.load_state()
		check(restored is Dictionary and restored.camp.activity.get("kind") == kind
			and restored.camp.activity.get("economy_ms") >= 1e9, kind + " marathon file reloads")
		if kind == "play_ball":
			activity.score = 120000
			activity.breakout.seq = 1000005
			model.camp_goals.Arcade.Deluxe.Breakout.finish(activity, false)
			check(disk.save(model.state), "six-digit breakout score can save at game over: " + disk.error)
	var model := Model.new()
	check(model.camp_goals.start_activity("play_pea"), "seed starts")
	var activity: Dictionary = model.state.camp.activity
	activity.ready_for = 0.0
	check(activity.duration == 120.0, "seed runtime duration")
	activity.elapsed = 119.99
	model.camp_goals.activity_tick(.05)
	check(activity.ended, "seed ends at two simulated minutes")
	var battle := Model.new()
	check(battle.start_mission(false, "G001"), "start retry fixture")
	var old: Dictionary = battle.state.battle
	old.phase = "defeat"
	check(not battle.settle(), "defeat credits no campaign gold")
	check(battle.start_mission(false, "G001", "", false, true), "same mission retry accepted")
	check(battle.state.battle.seed == old.seed and battle.state.battle.id != old.id
		and battle.state.profile.coins == 6000, "retry keeps seed, gets a new mission id and no payout")

func fixture() -> void:
	var app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var tracker: RefCounted = app.economy_dev
	check(tracker != null, "editor executable permits explicit developer flag")
	if tracker == null:
		return
	var id: String = tracker.profile_id
	check(app.store.folder.begins_with("user://economy_dev/" + id + "/"), "profile is isolated")
	check(not FileAccess.file_exists("user://garden_guard/save.json"), "normal save path untouched")
	check(app.store.valid(app.model.state), "fixture validates: " + app.store.error)
	var coins: int = app.model.state.profile.coins
	check(coins == (1_000_000_000 if id == "F" else 6000), "fixture opening balance")
	var story: Array = app.model.state.profile.cleared.filter(func(level):return level.begins_with("G"))
	check(story.size() == Dev.PROFILES[id], "fixture progression")
	check(app.model.state.battle.level == "G%03d" % mini(100, int(Dev.PROFILES[id]) + 1), "fixture opens at its campaign frontier")
	check(app.model.state.camp.production_plots.size() == (3 if id == "E" else 0), "fixture expansion")
	check(app.store.load_state().profile.coins == coins, "reload preserves starting balance")
	check(app.model.buy_tree_talent("roots"), "developer wallet records talent purchase")
	app.model.add_coins(100)
	var rejected: Dictionary = Model.Wallet.spend(app.model.state.profile, Model.Wallet.MAX_BALANCE, "shop", "too_large")
	check(not rejected.ok, "insufficient funds fixture")
	var report: Dictionary = tracker.snapshot(app.model.state.profile.coins)
	check(report.spend == 1500 and report.gross_income == 100 and report.net_income == -1400, "run totals exclude fixture seeding")
	check(report.transaction_rejections.get("funds") == 1, "failed spend recorded")
	var path: String = tracker.export_report(app.model.state.profile.coins)
	for _attempt in range(40):
		await create_timer(.05).timeout
		if FileAccess.file_exists(path):
			break
	var exported: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(exported is Dictionary and exported.wallet == report.wallet and exported.spend == 1500, "exported local JSON")
	tracker.finish_export()
	if id == "A":
		verify_parallel_payout(app)
	elif id == "F":
		verify_caps_and_animation(app)

func verify_caps_and_animation(app: Node) -> void:
	app.model.add_coins(1300)
	var before: int = app.model.state.profile.coins
	check(app.model.camp_goals.start_activity("play_pinball"), "start cap fixture")
	var activity: Dictionary = app.model.state.camp.activity
	activity.score = 150
	activity.economy_ms = 60000.0
	app.model.camp_goals.finish_activity()
	var stats: Dictionary = app.economy_dev.snapshot(app.model.state.profile.coins)
	var row: Dictionary = stats.channels.play_pinball
	check(before == 999999900 and stats.wallet == 1000000000 and row.income == 100, "wallet cap tracks actual credit")
	check(row.regular == 900 and row.time_cap_withheld > 0 and row.wallet_cap_withheld == 800,
		"time and wallet cap withheld amounts are independent")
	check(app.model.state.camp.activity_result.coins == row.income, "result shows actual capped credit")
	var animation := preload("res://scripts/garden_guard/s5_coin_count.gd")
	var duration: float = animation.duration(1000000000)
	var previous := 0
	for step in range(101):
		var amount: int = animation.amount_at(1000000000, duration * step / 100.0, duration)
		check(amount >= previous and amount <= 1000000000, "large count animation is monotonic")
		previous = amount
	check(previous == 1000000000 and duration < 1.0, "large count reaches the exact value in fixed time")

func verify_parallel_payout(app: Node) -> void:
	app.switch_mode("garden")
	var camp: Dictionary = app.model.state.camp
	if not "G042" in app.model.state.profile.cleared:app.model.state.profile.cleared.append("G042")
	app.model.add_coins(9800)
	check(app.model.buy_growth("caretaker", 1), "purchase automatic harvest for the simultaneous payout fixture")
	camp.auto_care = true
	camp.remaining = 0.0
	check(app.model.camp_goals.start_activity("play_pea"), "start seed finish fixture")
	var activity: Dictionary = camp.activity
	activity.elapsed = 120.0
	activity.economy_ms = 120000.0
	activity.score = 100
	activity.ended = true
	activity.end_for = 0.0
	app.refresh_timer = 0.0
	var before: int = app.model.state.profile.coins
	app._process(.01)
	check(app.model.state.profile.coins - before == 660, "same-frame harvest and seed settlement both pay")
	check(camp.activity_result.get("coins") == 500 and app.desktop_view.pending_arcade_coins == 500,
		"seed result and its wallet animation exclude simultaneous garden income")

func run() -> void:
	if "--economy-dev" in OS.get_cmdline_user_args():
		await fixture()
	else:
		progression()
		test_stale_wallet_snapshot()
		test_plots()
		marathon()
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"complete":true,"assertions":assertions,"failures":failures}))
	output.close()
	print("Assertions: ", assertions, " failures: ", failures)
	quit(0 if failures.is_empty() else 1)
