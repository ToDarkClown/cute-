extends "res://tests/s7_2_crop_strategy_test.gd"
## Production harvest paths with controlled A/B/C bonuses and actual recruit commands.

class TrialCropModel extends "res://scripts/garden_guard/model.gd":
	var variant := "A"

	func half_leafy_bonus(crop_id: String) -> bool:
		return crop_id == "leafy" and variant == "C"

	func crop(id: String) -> Dictionary:
		var spec := super.crop(id)
		if id == "leafy" and variant != "A":
			spec = spec.duplicate()
			spec.main_food = 2
		return spec

var fixture_traces: Array = []

func setup_mission(id: String, _profile: String) -> RefCounted:
	var m := TrialCropModel.new()
	m.variant = yield_case
	var horizon := 0
	if id in m.campaign.s7_2_sample_ids():
		m.campaign.enable_samples()
		m.campaign.install(m)
		horizon = m.campaign.level(id).sample_after
		profile_at(m, horizon)
	else:
		profile_for(m, id)
	m.allow_campaign_defeat_rewards = false
	applied = Profiles.install(m, selected_profile, horizon)
	if not m.start_mission(false, id):
		return null
	check(m.crop("leafy").main_food == (1 if yield_case == "A" else 2), id + " controlled leafy base yield")
	last_model = m
	return m

func farm_phase(m: RefCounted, policy: String, actions: Array, sow: bool) -> void:
	var b: Dictionary = m.state.battle
	var orders: Dictionary = b.get("mechanics", {}).get("orders", {})
	if orders.is_empty():
		super.farm_phase(m, policy, actions, sow)
		return
	for plot in range(b.plots.size()):
		if not m.mature(plot):
			continue
		var crop: String = b.plot_crops[plot]
		var before: int = b.food
		if b.wave > 0 and m.can_ship_order(plot):
			m.ship_order(plot)
			log_action(b, actions, "ship_order", {"plot": plot, "crop": crop}, before)
		else:
			m.farm(plot)
			log_action(b, actions, "harvest", {"plot": plot, "crop": crop}, before)
	if not sow:
		return
	for plot in range(b.plots.size()):
		if b.plots[plot] != -1:
			continue
		var planted := false
		for crop in ["edamame", "daikon", "leafy"]:
			var reserved := 0
			for slot in range(b.plots.size()):
				reserved += int(b.plots[slot] >= 0 and b.plot_crops[slot] == crop)
			if int(orders.get(crop, 0)) <= int(b.goal.shipped.get(crop, 0)) + reserved:
				continue
			if not m.battle_crop_open(crop) or m.crop(crop).main_waves > m.level().waves.size() - b.wave:
				continue
			var before: int = b.food
			m.farm(plot, false, crop)
			log_action(b, actions, "plant", {"plot": plot, "crop": crop}, before)
			planted = true
			break
		if not planted and m.level().waves.size() - b.wave > 1:
			var before: int = b.food
			m.farm(plot, false, "leafy")
			log_action(b, actions, "plant", {"plot": plot, "crop": "leafy"}, before)

func emergency_fixture(id: String, wave: int, variant: String) -> void:
	yield_case = variant
	selected_profile = "A"
	var m := setup_mission(id, "")
	if m == null:
		check(false, id + " emergency fixture start")
		return
	var b: Dictionary = m.state.battle
	var actor := "bigmouth"
	var cost: int = m.stats(actor).cost
	check(m.place(actor, 0), id + " front guard recruited")
	var guard: Dictionary = b.guardians[0]
	b.wave = wave - 1
	b.plots[0] = 1
	b.plot_crops[0] = "leafy"
	for slot in range(1, b.plots.size()):
		b.plots[slot] = 1
		b.plot_crops[slot] = "daikon" if slot == 1 else "edamame"
		check(not m.mature(slot), id + " longer crop still growing")
	m.combat.apply_attack(m.combat.action(-1, guard.id, 1000, "slime", "enemy"), {})
	check(guard.hp == 0, id + " standard resolver removes the front guard")
	check(m.recall(guard.id), id + " remove fallen guard from the pad")
	b.food = cost - 2
	var food_open: int = b.food
	var preview: int = m.plot_harvest_food(0)
	m.farm(0)
	var paid: int = b.food - food_open
	check(preview == paid, id + " mature crop preview equals paid food")
	var available: int = b.food
	var replaced: bool = m.place(actor, 0)
	check(replaced == (variant != "A"), id + " affordability observed through normal recruitment")
	fixture_traces.append({"level": id, "upcoming_wave": wave, "crop_case": variant,
		"growth": "A", "guard": actor, "guard_cost": cost, "food_open": food_open,
		"harvest_food": paid, "food_before_recruitment": available, "immediate_replacement": replaced,
		"food_after_recruitment": b.food, "growing": b.plot_crops.slice(1),
		"opening_state": "controlled: one ready leafy plot, other plots still growing, 2 food short after front loss"})

func harvest_fixture(variant: String, bonuses: Array) -> void:
	yield_case = variant
	selected_profile = "A"
	var m := setup_mission("G099", "")
	var b: Dictionary = m.state.battle
	if "harvest_yield" in bonuses:
		b.tree.append("harvest_yield")
	if "harvest_bonus" in bonuses:
		b.upgrades.append("harvest_bonus")
	var results := {}
	for crop in CROP_IDS:
		var payouts := []
		for harvest in range(4):
			var plot: int = harvest % b.plots.size()
			b.plot_crops[plot] = crop
			b.plots[plot] = m.crop(crop).main_waves
			var opening: int = b.food
			var preview: int = m.plot_harvest_food(plot)
			m.farm(plot)
			check(b.food - opening == preview, variant + " " + crop + " pays mature preview")
			payouts.append({"yield": b.food - opening, "fertile": m.is_fertile_plot(plot),
				"remaining_half": b.get("leafy_bonus_remainder", 0)})
		results[crop] = payouts
	fixture_traces.append({"level": "G099", "crop_case": variant, "fixed_bonuses": bonuses, "payouts": results})

func saved_leafy_bonus() -> void:
	var m := Model.new()
	profile_for(m, "G099")
	Profiles.install(m, "C-field")
	check(m.start_mission(false, "G099"), "G099 production ruleset opens")
	var b: Dictionary = m.state.battle
	check(b.tactics_revision == 1, "fresh battle pins S7-2B rules")
	if not "harvest_yield" in b.tree:
		check(false, "field growth profile buys 实穗")
		return
	b.plot_crops[0] = "leafy"
	b.plots[0] = 1
	check(m.plot_harvest_food(0) == 2, "one extra half does not round up")
	m.farm(0)
	check(b.leafy_bonus_remainder == 1, "half credit persists after harvest")
	var store := Store.new()
	store.folder = "user://s7_2b_crop_roundtrip"
	check(store.save(m.state), "new crop state saves: " + store.error)
	var disk: Variant = store.load_state()
	check(disk is Dictionary, "new crop state reloads: " + store.error)
	if not disk is Dictionary:
		return
	m.state = disk
	b = m.state.battle
	b.plot_crops[1] = "leafy"
	b.plots[1] = 1
	check(m.plot_harvest_food(1) == 3, "next leafy plot receives the accumulated bonus")
	m.farm(1)
	check(b.leafy_bonus_remainder == 0, "saved half credit pays exactly once")
	b.erase("tactics_revision")
	b.erase("leafy_bonus_remainder")
	b.plot_crops[0] = "leafy"
	b.plots[0] = 1
	check(m.crop("leafy").main_food == 1 and m.plot_harvest_food(0) == 2, "unversioned battle retains original base and full bonus")
	check(store.save(m.state) and store.load_state() is Dictionary, "unversioned crop state remains loadable")
	check(m.start_mission(false, "G099", "", false, true) and m.crop("leafy").main_food == 1,
		"legacy retry retains original crop rules")

func trial(id: String, variant: String, planting: String, profile: String, policy: String, fixture: int = 0) -> void:
	super.trial(id, variant, planting, profile, policy, fixture)
	var trace: Dictionary = traces.back()
	if last_model == null:
		return
	var totals := {}
	var first_harvest_wave := 0
	var minimum: int = trace.start_food
	var recovery := []
	for row in trace.waves:
		minimum = mini(minimum, mini(row.food_start, row.food_end))
	for action in trace.actions:
		if action.action == "harvest":
			var crop: String = action.detail.crop
			totals[crop] = totals.get(crop, 0) + action.food
			if first_harvest_wave == 0 and action.wave > 1:
				first_harvest_wave = action.wave
		if action.action == "fixture_front_loss":
			recovery.append({"lost_wave": action.wave, "actor": action.detail.actor, "replacement_wave": 0})
		if action.action == "place":
			for item in recovery:
				if item.replacement_wave == 0 and item.actor == action.detail.actor:
					item.replacement_wave = action.wave
	trace.crop_food = totals
	trace.first_post_opening_harvest_wave = first_harvest_wave
	trace.minimum_recorded_food = minimum
	trace.recovery = recovery
	trace.tool_uses = trace.tools.size()
	trace.facility_uses = trace.facilities.size()
	trace.shipped = last_model.state.battle.goal.get("shipped", {})

func write_evidence(path: String, complete: bool) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"stage": stage, "complete": complete, "assertions": assertions,
			"failures": failures, "fixtures": fixture_traces, "traces": traces}, "\t"))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	stage = "S7-2B crops"
	for arg in args:
		if arg == "--fixtures":
			saved_leafy_bonus()
			for variant in ["A", "B", "C"]:
				for id in ["G067", "G099"]:
					for wave in [2, 4]:
						emergency_fixture(id, wave, variant)
				for boosts in [[], ["harvest_yield"], ["harvest_bonus"], ["harvest_yield", "harvest_bonus"]]:
					harvest_fixture(variant, boosts)
		elif arg.begins_with("--case="):
			var fields := arg.trim_prefix("--case=").split(":")
			if fields.size() < 4:
				check(false, "expected --case=id,id:A,B,C:plan,plan:profile,profile[:front loss wave]")
				continue
			var loss: int = fields[4].to_int() if fields.size() > 4 else 0
			for id in fields[0].split(",", false):
				for variant in fields[1].split(",", false):
					for plan in fields[2].split(",", false):
						for profile in fields[3].split(",", false):
							trial(id, variant, plan, profile, "mixed_crops", loss)
	check(not traces.is_empty() or not fixture_traces.is_empty(), "at least one crop comparison was requested")
	write_evidence(args[0], true)
	quit(0 if failures.is_empty() else 1)
