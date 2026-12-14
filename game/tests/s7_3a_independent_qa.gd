extends SceneTree
## Run through tools/run_s7_1c_check.ps1 with -Project pointing to an
## isolated game copy containing the candidate world.json and its level JSON.
## The fixture drives wallet terminal transactions. It is not a battle win gate.

const Model = preload("res://scripts/garden_guard/s5_model.gd")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")
const WORLD := "res://data/campaign_s7/world.json"
var failures: Array = []
var assertions := 0
var payout_by_chapter := {}
var special: Dictionary = {}

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		printerr(message)

func prior(m: RefCounted, id: String) -> void:
	for level_id in m.campaign.predecessors(id):
		m.state.profile.cleared.append(level_id)
		m.unlock_clear(level_id)

func report() -> void:
	var data := {"assertions": assertions, "failures": failures, "payout_by_chapter": payout_by_chapter,
		"world_sha256": FileAccess.get_sha256(WORLD),
		"scope": "Candidate loaded through the formal directory in an isolated project. Wallet checks use terminal transaction fixtures.",
		"special": special}
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if output == null:
		push_error("Cannot write QA report")
		quit(2)
		return
	output.store_string(JSON.stringify(data, "\t"))
	output.close()
	print(JSON.stringify(data))
	quit(0 if failures.is_empty() else 1)

func test_snapshot() -> void:
	var legacy := Model.new()
	var stage := "G067"
	var newest: Dictionary = legacy.campaign.level(stage).duplicate(true)
	var old: Dictionary = legacy.campaign.base_level(stage, 2)
	check(not old.is_empty() and not newest.is_empty() and int(old.content_revision) != int(newest.content_revision),
		"Published previous stage revision remains addressable")
	if old.is_empty() or newest.is_empty():
		return
	check(old.goal == "escort" and not old.get("mechanics", {}).has("escort")
		and newest.get("mechanics", {}).has("escort"), "Fixture covers legacy escort and current segmented escort")
	legacy.campaign.overrides[stage] = old
	prior(legacy, stage)
	check(legacy.start_mission(false, stage) and legacy.place("bigmouth", 0) and legacy.start_wave(),
		"Legacy stage starts its actual authored wave")
	for index in range(81):
		legacy.tick()
	var snapshot: Dictionary = legacy.normalize(legacy.state.battle)
	var store := Store.new()
	store.folder = "user://qa_legacy_snapshot"
	check(store.save(legacy.state), "Store writes pre-update active wave " + store.error)
	var migrated: Variant = store.load_state()
	check(migrated is Dictionary, "Candidate Store loads old active wave " + store.error)
	if migrated is Dictionary:
		var candidate := Model.new()
		candidate.state = migrated
		check(migrated.battle == snapshot, "Saved legacy wave, queue, and targets retain their values")
		check(candidate.level().content_revision == old.content_revision and candidate.level(stage).content_revision == newest.content_revision,
			"Active snapshot is old while fresh stage is current")
		var before: Dictionary = candidate.state.battle
		legacy.tick()
		candidate.tick()
		check(before.tick == snapshot.tick + 1, "Old wave resumes through production tick")
		check(candidate.normalize(before) == legacy.normalize(legacy.state.battle),
			"Old wave advances identically before and after reload")
		check(candidate.start_mission(false, stage, "", false, true)
			and candidate.level().content_revision == old.content_revision,
			"Retry keeps active content revision")
		check(candidate.start_mission(false, stage)
			and candidate.level().content_revision == newest.content_revision,
			"Fresh start uses revised content")
	var row: Dictionary = legacy.campaign.entries[stage]
	special.snapshot = {"id": stage, "old_revision": old.content_revision, "current_revision": newest.content_revision,
		"current_sha256": FileAccess.get_sha256(row.path)}

func victory_fixture(m: RefCounted) -> void:
	var battle: Dictionary = m.state.battle
	var mechanics: Dictionary = battle.get("mechanics", {})
	if mechanics.has("boss"):
		battle.goal.boss_defeated = true
	if mechanics.has("orders"):
		battle.goal.shipped = mechanics.orders.duplicate(true)
	if mechanics.has("escort"):
		battle.goal.cart.spawned = true
		battle.goal.cart.distance = m.path_length(m.escort_lane())
		battle.goal.cart.stop_index = mechanics.escort.stops.size()
		battle.goal.cart.wait_left = 0
		battle.goal.cart.segment_done = true
		battle.goal.cart.arrived = true
	battle.goal.result = "success"
	battle.phase = "victory"

func test_wallet() -> void:
	var m := Model.new()
	check(m.campaign.ids().size() == 300 and m.campaign.chapter_rows.size() == 30, "Candidate world loads 300 levels and 30 chapters")
	var store := Store.new()
	store.folder = "user://qa_campaign_rewards"
	var old_g100: Dictionary = m.campaign.base_level("G100", 2)
	check(not old_g100.is_empty(), "Last level of the official hundred-stage release remains addressable")
	if old_g100.is_empty():
		return
	m.campaign.overrides["G100"] = old_g100
	prior(m, "G100")
	check(not m.available_level("G101"), "G101 remains locked before G100 clear")
	check(m.start_mission(false, "G100") and m.level().content_revision == old_g100.content_revision,
		"Start G100 with the old official content snapshot")
	victory_fixture(m)
	check(m.settle(), "First G100 settlement records the old release payout")
	var cleared: Array = m.state.profile.cleared.duplicate()
	var balance: int = m.state.profile.coins
	check(store.save(m.state), "Save the old release G100 terminal state " + store.error)
	var loaded: Variant = store.load_state()
	check(loaded is Dictionary and loaded.profile.cleared == cleared and loaded.profile.coins == balance,
		"Readback keeps all previously cleared IDs and wallet " + store.error)
	if not loaded is Dictionary:
		return
	m = Model.new()
	m.state = loaded
	check(not m.settle() and m.state.profile.coins == balance, "Restored old G100 win cannot pay again")
	check(m.campaign.next_id("G100") == "G101" and m.available_level("G101"), "The old G100 victory unlocks G101")
	var prior_clear: Dictionary = m.Economy.battle_quote("G100", false)
	check(m.start_mission(false, "G100") and m.level().content_revision != old_g100.content_revision,
		"G100 replay uses the current content after a prior clear")
	var old_balance: int = m.state.profile.coins
	victory_fixture(m)
	check(m.settle() and m.state.profile.coins - old_balance == prior_clear.replay
		and m.state.battle.economy_quote.chapter == 0, "G100 old claim does not duplicate chapter payout")
	check(m.start_mission(false, "G101"), "Save can enter G101")
	m.state.battle.phase = "defeat"
	check(not m.settle_defeat() and not m.state.battle.has("defeat_reward"), "Zero-contribution G101 defeat pays zero")
	m.state.battle.kills = 6
	m.state.battle.grown_waves = [0]
	var defeat_quote: int = m.defeat_quote(m.state.battle)
	var before_defeat: int = m.state.profile.coins
	var loss_id: String = m.state.battle.id
	var ledger: Dictionary = m.state.profile.economy.duplicate(true)
	var reports: Array = m.state.profile.reports.duplicate(true)
	var notices: Array = m.state.profile.growth_notices.duplicate()
	m.economy_persist = func(): return store.save(m.state)
	m.archive_report()
	check(defeat_quote == 0 and m.defeat_pending() and m.state.profile.coins == before_defeat
		and m.state.profile.economy == ledger and m.state.profile.reports == reports,
		"G101 contribution defeat does not post a credit or report before the player decides")
	check(m.finish_defeat() and m.state.profile.coins == before_defeat and m.state.profile.economy == ledger
		and "G101" not in m.state.profile.cleared and loss_id not in m.state.profile.settled
		and m.state.profile.growth_notices == notices, "G101 report commits without rewards or first clear " + store.error)
	check(not m.settle_defeat() and not m.finish_defeat() and m.state.profile.reports.count(m.state.battle.report) == 1,
		"G101 same defeat cannot pay or be reported twice")
	loaded = store.load_state()
	check(loaded is Dictionary and loaded.profile.coins == before_defeat and loaded.profile.economy == ledger
		and loaded.battle.get("report_saved", false) and not loaded.battle.has("defeat_reward")
		and not loaded.profile.reports.is_empty() and loaded.profile.reports[0].mission == loss_id,
		"G101 report and unchanged wallet survive reload " + store.error)
	if loaded is Dictionary:
		m.state = loaded
		check(not m.defeat_pending() and not m.retry_wave() and not m.finish_defeat(), "Final G101 defeat stays closed")
	check(m.restart_campaign() and m.state.battle.level == "G101" and m.state.battle.id != loss_id
		and m.state.profile.coins == before_defeat and m.state.profile.economy == ledger, "G101 full restart pays nothing")
	m.economy_persist = Callable()
	var first_victories := 0
	for index in range(101, 301):
		var level_id := "G%03d" % index
		if index > 101:
			var started := m.start_mission(false, level_id)
			check(started, level_id + " predecessor unlock and formal start")
			if not started:
				break
		var economy: Dictionary = m.level().get("economy", {})
		var expected: int = int(economy.get("first", 0)) + int(economy.get("chapter_end", 0))
		var before: int = m.state.profile.coins
		victory_fixture(m)
		var paid: bool = m.settle() and level_id in m.state.profile.cleared and m.state.profile.coins - before == expected and expected > 0
		check(paid, level_id + " authored first and chapter wallet amounts")
		if paid:
			first_victories += 1
		check(not m.settle() and m.state.profile.coins == before + expected, level_id + " first victory dedupe")
		var chapter := str(ceili(index / 10.0))
		payout_by_chapter[chapter] = payout_by_chapter.get(chapter, 0) + m.state.profile.coins - before
		if index in [101, 110, 150, 225, 250, 300]:
			check(store.save(m.state), level_id + " saved terminal " + store.error)
			loaded = store.load_state()
			check(loaded is Dictionary and loaded.profile.coins == m.state.profile.coins,
				level_id + " wallet readback " + store.error)
			if loaded is Dictionary:
				m.state = loaded
			check(not m.settle(), level_id + " restored terminal cannot claim again")
			check(m.start_mission(false, level_id), level_id + " formal replay")
			victory_fixture(m)
			before = m.state.profile.coins
			check(m.settle() and m.state.profile.coins - before == int(economy.get("replay", 0))
				and m.state.battle.economy_quote.chapter == 0 and m.state.battle.economy_quote.base == 0,
				level_id + " replay has no first or chapter payout")
	check(first_victories == 200, "All 200 extension levels completed their first-clear transaction fixture")
	special.wallet = {"first_victories": first_victories, "defeat_reward": defeat_quote,
		"final_wallet": m.state.profile.coins, "recorded_last_id": m.state.profile.cleared.back()}

func test_editor() -> void:
	var app: Node = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	for index in range(3):
		await process_frame
	check(app.store.folder == "user://test_garden_guard_s5" and app.boss_key.runner.is_empty()
		and app.typing_input.worker == null and not app.store.blocked, "Editor uses isolated profile and no input workers")
	app.close_modal()
	await app.open_editor("G225")
	var editor: Control = app.editor_layer
	if not is_instance_valid(editor):
		check(false, "Expanded editor opened")
		return
	check(editor.selector.item_count == 300 and editor.draft.id == "G225",
		"Editor lists all levels and selects G225")
	var original: Dictionary = editor.draft.duplicate(true)
	check(original.get("mechanics", {}).has("escort"), "G225 editor receives escort data")
	editor.name_field.text = "G225 QA"
	editor.name_field.text_changed.emit(editor.name_field.text)
	editor.undo()
	check(editor.draft == original, "Expanded editor undo restores complete authored stage")
	editor.redo()
	check(editor.draft.name == "G225 QA", "Expanded editor redo restores edit")
	check(editor.save_map(), "Expanded editor writes an isolated local override")
	var concurrent := Model.new()
	check(concurrent.campaign.level("G225").name == "G225 QA", "Expanded editor override reads back")
	var saved: Dictionary = app.model.state.duplicate(true)
	app.start_editor_test(editor.draft)
	check(app.model.state.battle.level == "G225" and app.model.state.battle.get("editor_preview", false)
		and app.model.state.battle.mechanics.has("escort"), "Editor opens authored segmented escort for sandbox battle")
	await app.open_editor("G225")
	check(app.model.state == saved, "Editor sandbox restores player progress and wallet")
	app.close_editor()
	app.close_modal()
	app.audio.stop_all()
	special.editor = {"id": "G225", "rows": 300}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args[0].begins_with("--") or "--test-user" not in args or "--preview" in args:
		quit(2)
		return
	var catalog := Model.Campaign.new()
	check(catalog.ids().size() == 300, "Expected temporary world.json with 300 formal slots")
	if not failures.is_empty():
		report()
		return
	test_snapshot()
	test_wallet()
	await test_editor()
	report()

