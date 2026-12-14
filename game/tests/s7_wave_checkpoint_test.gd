extends "res://tests/s5_campaign_test.gd"
## No real profiles. Exercise real start/deploy/tick/finish/restore APIs; a small
## number of explicit controlled fixtures shorten waves or inject a final hit.
var facts := {}


func open_level(id: String, assist: bool = false) -> RefCounted:
	var m := Model.new()
	profile_for(m, id)
	if assist:
		m.state.profile.supply = 1
	check(m.start_mission(assist, id), id + " begin")
	return m


func store_for(tag: String) -> RefCounted:
	var store := Store.new()
	store.folder = "user://wave_boundary_" + tag + "_" + str(Time.get_ticks_usec())
	return store


func resume(m: RefCounted, tag: String) -> RefCounted:
	var store := store_for(tag)
	check(store.save(m.state), tag + " isolated save " + store.error)
	var recovered: Variant = store.load_state()
	check(recovered is Dictionary, tag + " load " + store.error)
	var next := Model.new()
	next.state = recovered if recovered is Dictionary else m.state.duplicate(true)
	return next


func lose(m: RefCounted) -> void:
	var b: Dictionary = m.state.battle
	if b.phase == "prep":
		check(m.start_wave(), "start prepared " + b.level)
	check(b.phase == "battle", "active wave " + b.level)
	b.hp = 0
	m.tick()
	check(m.defeat_pending() and not b.get("report_saved", false), "pending loss " + b.level)
	check(not b.has("defeat_reward") and not b.has("coins_earned"), "not paid " + b.level)


func skip_enemies(m: RefCounted) -> void:
	var b: Dictionary = m.state.battle
	b.spawn_cursor = m.wave_queue().size()
	b.enemies.clear()
	m.tick()


func decline(m: RefCounted) -> void:
	var b: Dictionary = m.state.battle
	for i in 5:
		if b.phase != "reward":
			return
		check(m.decline_balance_reward(b.reward_queue[0].source), "decline by original source")


func first_and_legacy() -> void:
	var m := open_level("G001", true)
	var initial: Dictionary = m.state.battle.duplicate(true)
	check(m.place("bigmouth", 0) and m.start_wave(), "first actual deployment")
	m.tick()
	lose(m)
	check(m.retry_wave_number() == 1 and m.state.profile.supply == 0, "initial shield charged once")
	var lost: Dictionary = m.state.battle
	var profile: Dictionary = m.state.profile
	var wallet: Dictionary = profile.economy.duplicate(true)
	var bank: int = profile.coins
	m.economy_persist = func():return false
	for action in ["retry_wave", "finish_defeat", "restart_campaign"]:
		check(not m.call(action) and is_same(m.state.battle, lost) and m.defeat_pending(), action + " keeps original pending object on failed write")
		check(m.state.profile.reports.is_empty() and profile.coins == bank and profile.economy == wallet, action + " wallet/report unchanged")
	check(not m.replace_campaign("G001") and is_same(m.state.battle, lost), "failed cross-level write")
	m.economy_persist = Callable()
	check(not m.replace_campaign("G300") and is_same(m.state.battle, lost), "locked destination leaves pending choice")
	var pending := resume(m, "pending")
	check(pending.defeat_pending() and pending.can_retry_wave(), "pending survives application reload")
	pending.state.settings.large_text = true
	check(pending.buy_growth("roots", 1), "real permanent purchase while reviewing")
	var global: Dictionary = pending.state.profile.duplicate(true)
	var camp: Dictionary = pending.state.camp.duplicate(true)
	var file := store_for("retry")
	pending.economy_persist = func():return file.save(pending.state)
	check(pending.retry_wave(), "explicit retry commits " + file.error)
	pending.economy_persist = Callable()
	check(pending.state.battle == m.normalize(initial), "first retry restores exact pre-deployment including shield")
	check(pending.state.profile == global and pending.state.camp == camp and pending.state.settings.large_text, "permanent purchase, camp and settings stay live")
	check(not pending.retry_wave(), "second click rejected")
	var loaded: Variant = file.load_state()
	check(loaded is Dictionary and loaded.battle == m.normalize(initial), "restored phase also durable")
	for damage in ["absent", "checksum", "another_mission", "revision", "bad_actor", "nested"]:
		var copy: Dictionary = lost.duplicate(true)
		m.state.battle = copy
		var cp: Dictionary = copy.wave_checkpoint
		match damage:
			"absent": copy.erase("wave_checkpoint")
			"checksum": cp.payload.food += 1
			"revision": cp.level_revision += 1
			_:
				var raw: Dictionary = cp.payload
				if damage == "another_mission": raw.id = "mission_99999"
				elif damage == "nested": raw.wave_checkpoint = {}
				else: raw.guardians = [{"id": 999}]
				cp.checksum = m.WaveCheckpoint.signature(m, raw)
		var clean := resume(m, damage)
		check(not clean.state.battle.has("wave_checkpoint") and not clean.retry_wave() and clean.defeat_pending(), damage + " optional checkpoint dropped")
		check(clean.state.profile.coins == bank and clean.restart_campaign() and clean.state.profile.reports.size() == 1, damage + " no wallet fallback, whole level restart remains")
	m.state.battle = lost
	lost.erase("wave_checkpoint")
	lost.report_saved = true
	lost.defeat_reward = 27
	lost.coins_earned = 27
	lost.report.defeat_reward = 27
	profile.coins += 27
	var old := resume(m,"old_paid")
	check(not old.defeat_pending() and not old.can_retry_wave() and not old.finish_defeat(), "settled legacy failure stays final")
	check(old.restart_campaign() and old.state.profile.coins == bank + 27 and old.state.profile.supply == 0, "no clawback and no new supply debit")
	facts.first = {"checkpoint_bytes": JSON.stringify(initial.wave_checkpoint.payload).length(), "deployed": initial.guardians.size(), "shield": initial.shield}


func reward_and_third() -> void:
	var m := open_level("G086")
	check(m.place("bigmouth", 0) and m.place("bigmouth", 1), "two guards")
	check(m.equip_facility(0,"pod_trap"), "persistent facility")
	var b: Dictionary = m.state.battle
	m.farm(0)
	m.farm(0,false,"daikon")
	check(m.start_wave(), "wave one")
	b.commands_left = 0
	skip_enemies(m)
	check(b.phase == "reward" and b.wave == 1 and b.commands_left == 1, "one command replenished before first roll")
	var rolled: Dictionary = b.duplicate(true)
	var choice: String = b.candidates[0]
	check(m.choose_upgrade(choice,b.reward_queue[0].source), "take first fork")
	lose(m)
	for i in 2:
		check(m.retry_wave_number() == 2 and m.retry_wave(), "retry second wave")
		b = m.state.battle
		check(b == rolled, "whole reward queue, source, RNG and effects restored exactly")
		if i == 0:
			check(m.choose_upgrade(choice,b.reward_queue[0].source), "same card selectable again")
			lose(m)
	decline(m)
	check(m.start_wave(), "next attempt selects another route")
	b.guardians[0].hp -= 3
	b.guardians[1].hp = 0
	b.guardians[0].skill_in = 6
	b.commands_left = 0
	var pre: Dictionary = m.normalize(b)
	skip_enemies(m)
	check(b.phase == "prep" and b.wave == 2 and b.grown_waves == [0,1], "second wave completion")
	var live_boundary: Dictionary = b.duplicate(true)
	var boundary: Dictionary = m.normalize(b)
	check(b.commands_left == 1 and b.guardians[1].hp == 0 and b.guardians[0].hp == pre.guardians[0].hp, "wounds and fallen status retained")
	check(b.plots[0] == mini(pre.plots[0]+1,m.crop("daikon").main_waves) and b.facilities[0].wave_id == 2, "crop increment and facility rearm applied once")
	check(m.swap_guardian(b.guardians[0].id,2), "move guard in prep")
	m.farm(0)
	check(m.place("bigmouth",1), "replace fallen guard")
	lose(m)
	check(m.state.profile.reports.is_empty() and m.retry_wave_number() == 3, "third wave precise loss, no archived attempt")
	var next := resume(m,"wave3")
	check(m.retry_wave() and m.state.battle == live_boundary, "unserialized wave-three restore preserves all runtime value types")
	var native: Dictionary = live_boundary.guardians[0]
	var old: Dictionary = m.normalize(JSON.parse_string(JSON.stringify(native,"",true,true)))
	var changed_types := {}
	for field in native:
		if typeof(native[field]) != typeof(old[field]):
			changed_types[field] = [type_string(typeof(native[field])),type_string(typeof(old[field])),type_string(typeof(m.state.battle.guardians[0][field]))]
	facts.preserved_types = {"old_equal":native==old, "now_equal":native==m.state.battle.guardians[0], "types":changed_types}
	check(next.retry_wave() and m.normalize(next.state.battle) == boundary, "all combat data rolled back to end of wave two across reload")
	check(next.events.is_empty() and next.combat.queue_key.is_empty(), "no dangling event or queue cache")
	lose(next)
	check(next.retry_wave() and m.normalize(next.state.battle) == boundary, "no duplicate growth, food, command, report, cooldown or resurrection")
	lose(next)
	var before: int = next.state.profile.coins
	check(next.replace_campaign("G001") and next.state.profile.reports.size() == 1 and next.state.profile.reports[0].outcome == "defeat", "cross-level decision writes one final result")
	check(not next.retry_wave() and next.state.profile.coins == before and next.state.battle.level == "G001", "cross-level isolation")
	facts.third = {"id": boundary.id, "pre_plots": pre.plots, "post_plots": boundary.plots, "pre_food": pre.food, "post_food": boundary.food,
			"hp":[boundary.guardians[0].hp,boundary.guardians[1].hp], "pads":[boundary.guardians[0].pad,boundary.guardians[1].pad],
			"reward":rolled.candidates,"turn":boundary.wave + 1,"checkpoint_bytes":JSON.stringify(boundary.wave_checkpoint.payload).length()}


func mechanics() -> void:
	for id in ["G067","G111"]:
		var m := open_level(id)
		check(m.place("bigmouth",0) and m.start_wave(), id+" deploy")
		var b: Dictionary = m.state.battle
		if id == "G067": b.goal.cart.hp -= 2
		else: b.goal.hp = [3,5]
		skip_enemies(m)
		while b.phase == "battle" and b.tick < 2000:
			m.tick()
		check(b.wave == 1, id+" reached next preparation")
		var exact: Dictionary = m.normalize(b.goal)
		decline(m)
		if id == "G111": check(m.repair(0), "repair first basket before failure")
		check(m.start_wave(), id+" wave two")
		m.tick()
		lose(m)
		var next := resume(m, id)
		check(next.retry_wave() and m.normalize(next.state.battle.goal) == exact, id+" damaged cart/dual baskets and segment restored")
		facts[id] = exact
	var orders := open_level("G015")
	check(orders.place("bigmouth",0),"orders deployment")
	var o: Dictionary = orders.state.battle
	for i in orders.level().waves.size():
		decline(orders)
		check(orders.start_wave(),"orders wave "+str(i))
		skip_enemies(orders)
	check(o.goal.result == "failed_harvest" and orders.retry_wave_number() == orders.level().waves.size(), "final order failure is not N+1")
	var replay := resume(orders,"orders")
	check(replay.retry_wave(), "post-wave objective failure survives reload")
	decline(replay)
	o = replay.state.battle
	o.goal.shipped = {"leafy":2}
	o.plot_crops[0] = "daikon"
	o.plots[0] = replay.crop("daikon").main_waves
	check(replay.start_wave(), "last orders wave relaunch")
	skip_enemies(replay)
	check(o.phase == "goal" and not replay.can_retry_wave(), "available final shipment is not a defeat")
	var bank: int = replay.state.profile.coins
	replay.ship_order(0)
	check(o.phase == "victory" and o.report_saved and replay.state.profile.reports.size() == 1 and replay.state.profile.coins > bank, "one final win, no failed-attempt report")
	bank = replay.state.profile.coins
	check(not replay.settle() and replay.state.profile.coins == bank and not o.has("wave_checkpoint"), "no replay or duplicate victory payout")
	var ram := open_level("G100")
	var stale: Dictionary = ram.state.battle
	stale.balance_snapshot.regional_boss_block_revision = ram.Balance.REGIONAL_BOSS_BLOCK
	check(ram.place("bigmouth",0), "old ram deployment")
	lose(ram)
	check(ram.retry_wave() and ram.Balance.regional_boss_block_mode(ram.state.battle) == "charge", "same wave preserves historical G100")
	check(ram.restart_campaign() and ram.Balance.regional_boss_block_mode(ram.state.battle) == "breakthrough", "confirmed new mission takes G100 update")
	check(ram.state.profile.reports.is_empty(), "voluntary active restart does not invent a lost report")


func send_guard(m: RefCounted, pad: int) -> bool:
	# No forced phase, health, attack, time or spawn changes. A fallen guard may
	# be replaced on the same pad using only the current harvest and food.
	decline(m)
	if m.state.battle.phase != "prep":
		return false
	if not m.can_start():
		if m.mature(0):
			m.farm(0)
		if not m.place("bigmouth",pad):
			return false
	return m.start_wave()


func play_to_boundary(m: RefCounted) -> void:
	while m.state.battle.phase == "battle" and m.state.battle.tick < 3200:
		m.tick()


func natural_run() -> void:
	var attempts := []
	facts.live_paths = attempts
	for trial in [["G003",0],["G003",2],["G006",0],["G013",0],["G086",0]]:
		var m := open_level(trial[0])
		var b: Dictionary = m.state.battle
		var timeline := []
		attempts.append([b.level,trial[1],timeline])
		var boundary := {}
		for index in m.level().waves.size():
			boundary = m.normalize(b)
			if not send_guard(m,trial[1]):
				break
			play_to_boundary(m)
			timeline.append([b.phase, b.tick, b.hp, b.kills, b.leaks])
			if b.phase in ["defeat","victory"]:
				break
		if b.phase != "defeat":
			continue
		check(m.retry_wave_number() == boundary.wave + 1, "natural loss offers the actual failed wave")
		var loaded := resume(m,"natural")
		var recovered: bool = loaded.retry_wave()
		check(recovered and m.normalize(loaded.state.battle) == boundary, "natural loss exact previous boundary on reopen")
		if not recovered:
			return
		check(send_guard(loaded,trial[1]), "deploy again without editing the simulation")
		var after: Dictionary = loaded.state.battle
		play_to_boundary(loaded)
		check(after.phase == "defeat" and after.tick == b.tick and after.leaks == b.leaks and after.kills == b.kills, "natural deterministic second defeat")
		var coins: int = loaded.state.profile.coins
		check(loaded.state.profile.reports.is_empty() and loaded.finish_defeat() and loaded.state.profile.reports.size() == 1 and loaded.state.profile.coins == coins, "both attempts make a single final report with no payout")
		facts.live = {"level":b.level,"pad":trial[1],"wave":boundary.wave+1,"waves":timeline,"replay_tick":after.tick,"replay_hp":after.hp,
				"retained_hp":boundary.hp,"retained_guard":boundary.guardians[0].hp if not boundary.guardians.is_empty() else -1,
				"replay_kills":after.kills,"replay_leaks":after.leaks}
		return
	check(false, "natural loss not reached")


func automatic_credit() -> void:
	var m := open_level("G168")
	var b: Dictionary = m.state.battle
	m.farm(1,false,"leafy")
	check(m.place("bigmouth",0) and m.start_wave(), "market crates deployment")
	var start_food: int = b.food
	skip_enemies(m)
	var credited: int = b.food
	check(credited == start_food + 2 and b.report.mechanics.back().kind == "market_crates", "automatic market food before checkpoint")
	for i in 2:
		decline(m)
		lose(m)
		check(m.retry_wave() and m.state.battle.food == credited and m.state.battle.report.mechanics.size() == 1, "do not replay food award or event")
	facts.market = [start_food, credited, m.state.battle.food]
	var preview := Model.new()
	check(preview.start_campaign_preview("G001") and preview.restart_campaign() and preview.state.battle.get("growth_preview", false), "preserve legacy preview restart without publishing it to the real campaign")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args or args[0].begins_with("--"):
		quit(2)
		return
	first_and_legacy()
	reward_and_third()
	mechanics()
	automatic_credit()
	natural_run()
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"facts":facts}, "\t"))
	file.close()
	print("Wave checkpoints: ",assertions," assertions; ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
