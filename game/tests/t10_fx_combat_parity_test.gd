extends "res://tests/t10_food_accounts_test.gd"
## Full fixed-seed G134 rules replay. Only the FX metadata flag changes.
## The native presenters themselves are exercised by the separate on/off viewport galleries.
class TraceModel extends "res://tests/rework_trial_session.gd":
	var snapshots: Dictionary = {}
	var current: Dictionary = {}
	var streams: Dictionary = {}
	var tick_count := 0
	var hit_count := 0
	var total_hp_loss := 0
	var total_heal := 0
	const KEYS = ["damage_and_events","actors_and_targets","food_and_treasure","rules_rng_and_result"]

	func record(label: String, values: Array) -> void:
		streams[label].update((JSON.stringify(values, "", true, true) + "\n").to_utf8_buffer())

	func tick() -> void:
		var b: Dictionary = state.battle
		var wave := int(b.wave)
		var at := int(b.tick)
		if b.phase != "battle":
			super.tick()
			return
		if streams.is_empty():
			current = {"ticks":0,"hits":0,"hp_loss":0,"heal":0}
			for label in KEYS:
				var ctx := HashingContext.new()
				ctx.start(HashingContext.HASH_SHA256)
				streams[label] = ctx
		super.tick()
		tick_count += 1
		current.ticks += 1
		var committed: Array = []
		for raw in events:
			if raw.kind == "hit":
				var damage := int(raw.get("amount", 0))
				hit_count += 1
				total_hp_loss += damage
				current.hits += 1
				current.hp_loss += damage
			if raw.kind == "heal":
				var healed := int(raw.get("amount", 0))
				total_heal += healed
				current.heal += healed
			var clean: Dictionary = {}
			for k in raw:
				if not str(k).begins_with("t10_"):
					clean[k] = raw[k]
			committed.append(clean)
		record("damage_and_events", [wave, at, committed])
		record("actors_and_targets", [wave, at, b.guardians, b.enemies])
		record("food_and_treasure", [wave, at, b.food, b.plots, b.commands_left, left, order, paid])
		record("rules_rng_and_result", [wave, at, b.wave, b.tick, b.phase, b.hp, b.spawn_cursor, b.seed, b.reward_rng, state.mission_counter, _draft_seed, b.reward_queue, selected_cards])
		if b.phase != "battle" or int(b.wave) != wave:
			for label in KEYS:
				current[label] = streams[label].finish().hex_encode()
			current["rng_tail"] = [b.seed, b.reward_rng, state.mission_counter, _draft_seed]
			current["box_tail"] = left.duplicate(true)
			current["food_tail"] = b.food
			current["phase_tail"] = b.phase
			snapshots[str(wave + 1)] = current
			streams = {}

var compare_fx := false
var last_model: TraceModel

func build(id: String, pressure: String, profile: String, waves: bool, growth: bool):
	var m := TraceModel.new()
	if not m.enable_trial_session() or not m.configure_t10(growth, waves, compare_fx, pressure, 13402, false, {"fx":compare_fx and "--r2-fx" in OS.get_cmdline_user_args()}):
		return null
	var pred: Array = m.campaign.predecessors(id)
	m.state.profile = history_profile(m, id)
	var receipt = Profiles.install(m, profile, pred.size())
	if not m.start_mission(false, id) or not m.active():
		return null
	last_model = m
	return [m, receipt]

func arm(fx: bool) -> Dictionary:
	compare_fx = fx
	last_model = null
	var result: Dictionary = run_arm("G134", "focus", "near", "base")
	if last_model == null or result.is_empty():
		return {}
	check(last_model.t10_fx == fx and last_model.t10_growth and last_model.t10_waves, "requested FX flag and identical growth/wave flags")
	return {"result":result, "trace":last_model.snapshots, "ticks":last_model.tick_count,
		"hits":last_model.hit_count, "hp_loss":last_model.total_hp_loss, "heal":last_model.total_heal}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not ("--test-user" in args and "--preview" in args and "--rework" in args):
		quit(2)
		return
	var off := arm(false)
	var on := arm(true)
	check(not off.is_empty() and not on.is_empty(), "both complete arms present")
	if not off.is_empty() and not on.is_empty():
		for key in ["result", "ticks", "hits", "hp_loss", "heal"]:
			check(off[key] == on[key], "same " + key + " with just FX toggled")
		check(off.result.outcome == "victory" and on.result.outcome == "victory", "both survive G134")
		check(off.trace.size() == 6 and on.trace.size() == 6, "six settled battle waves in both")
		check(off.hits > 0 and off.hp_loss > 0 and off.result.first_II_before > 0, "damage and tier II actually exercised")
		check(not off.result.opened.is_empty() and off.result.box_coin > 0, "treasure actively exercised")
		for wave in range(1, 7):
			var k := str(wave)
			if not off.trace.has(k) or not on.trace.has(k):
				continue
			for key in TraceModel.KEYS:
				check(off.trace[k][key] == on.trace[k][key], "W" + k + " " + key + " exact per-tick parity")
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	if f == null:
		quit(2)
		return
	f.store_string(JSON.stringify({"method":"Formal deterministic G134 resolver, 6 trial waves, legal C growth, I/II purchase, near treasure; only trial FX metadata flag toggled. Transient t10_* paint fields excluded. Model-only, not native timing or full campaign.", "r2_fx_checked":"--r2-fx" in args,"assertions":assertions,"failures":failures,"fx_off":off,"fx_on":on}, "\t"))
	f.close()
	quit(int(not failures.is_empty()))
