extends "res://tests/s75_campaign_promise_test.gd"
## New isolated AppScene only. Phase-boundary fixtures use the current official G004.
const Water = preload("res://scripts/garden_guard/s7_harvest_water.gd")

func ledger(m: RefCounted) -> Array:
	var b: Dictionary = m.state.battle
	return [b.plots.duplicate(), Water.stock(m.state.profile), b.get("field_water_used", 0), m.state.profile.coins, b.food]

func cases() -> void:
	var m = app.model
	m.state.settings.tutorial = false
	m.state.profile.cleared = ["G001", "G002", "G003"]
	m.install_campaign_recruits(m.state.profile)
	app.new_mission(false, "G004")
	app.close_modal()
	app.clear_notice()
	var b: Dictionary = m.state.battle
	check(b.level == "G004" and b.phase == "prep", "fresh official G004, opening prep")
	if b.level != "G004":return
	var v: Control = app.main_view
	var plot: Button = v.plot_buttons[0]
	var crop_id := "daikon"
	var duration := int(m.crop(crop_id).main_waves)
	for candidate in m.state.profile.crops:
		if m.crop(candidate).main_waves > duration:
			crop_id = candidate
			duration = m.crop(candidate).main_waves
	check(duration >= 2, "a real multi-wave crop is available")
	b.plot_crops[0] = crop_id
	b.plots[0] = 0
	var stock_empty := ledger(m)
	plot.pressed.emit()
	check(ledger(m) == stock_empty, "no stock does not advance crops or purchase automatically")
	var notice := v.board.get_node_or_null("BattleFailureFloat/Value") as Label
	check(notice != null and "商城" in notice.text, "prep missing-stock explanation via central field notice")
	var wallet: int = m.state.profile.coins
	check(Water.buy(m) == "" and m.state.profile.coins == wallet - 6000, "real 6000-coin purchase succeeds")
	plot.pressed.emit()
	check(b.plots[0] == 1 and Water.stock(m.state.profile) == 0 and b.field_water_used == 1, "opening prep >1 to maturity: exactly one item and growth")
	# Seed owned stock only in this new profile, without changing production economics.
	m.state.profile.field_water_stock = 4
	m.state.profile.field_water_bought = 5
	var wave_count: int = m.level().waves.size()
	check(wave_count >= 3, "G004 includes the second-to-third-wave boundary")
	b.wave = 2
	b.plots[0] = duration - 1
	var before := ledger(m)
	app.wave_outro_battle = b
	app.wave_outro_index = b.wave
	app.wave_outro_phase = b.phase
	plot.pressed.emit()
	check(ledger(m) == before, "wave-end presentation does not accept queued crop press")
	app.clear_wave_outro()
	app.modal_open = true
	plot.pressed.emit()
	check(ledger(m) == before, "active modal does not accept queued crop press")
	app.modal_open = false
	plot.pressed.emit()
	check(b.plots[0] == duration and m.mature(0) and Water.stock(m.state.profile) == 3, "between waves 2 and 3: one wave left is valid")
	plot.pressed.emit()
	check(b.plots[0] == -1 and b.food > int(before[4]), "ripened crop can be harvested immediately")
	b.wave = wave_count - 1
	b.plots[0] = duration - 1
	check(Water.use(m, 0) == "" and m.mature(0) and Water.stock(m.state.profile) == 2, "final-wave prep is not confused with final-wave combat")
	b.plots[0] = 0
	check(m.place("bigmouth", 0) and m.start_wave(), "enter live final-wave combat before checking rejection")
	if b.phase != "battle":return
	for pause_flag in [false, true]:
		app.paused = pause_flag
		for progress in [0, duration - 1]:
			b.plots[0] = progress
			before = ledger(m)
			v.refresh_farm(b)
			check(not plot.disabled and plot.get_node("SeedHint").text == "备战可浇水" and Water.PREP_ONLY in plot.tooltip_text, "combat UI offers an explanation, not an item purchase or watering action")
			plot.pressed.emit()
			check(ledger(m) == before, "pressed farm button in combat does not change ledger or crop; paused="+str(pause_flag))
			notice = v.board.get_node_or_null("BattleFailureFloat/Value") as Label
			check(notice != null and notice.text == Water.PREP_ONLY, "center notice explains preparation-only restriction")
			check(Water.use(m, 0) == Water.PREP_ONLY and ledger(m) == before, "direct API blocks combat even at one wave remaining")
	for phase in ["reward","goal","victory","defeat","unknown"]:
		b.phase = phase
		before = ledger(m)
		check(Water.use(m, 0) == Water.PREP_ONLY and ledger(m) == before, "no consumption in "+phase)
	b.phase = "prep"
	for invalid in [-1, b.plots.size()]:
		before = ledger(m)
		check(not Water.use(m, invalid).is_empty() and ledger(m) == before, "invalid tile not chargeable")
	for growth in [-1,duration]:
		b.plots[0] = growth
		before = ledger(m)
		check(not Water.use(m, 0).is_empty() and ledger(m) == before, "empty or ripe tile not chargeable")
	evidence.append({"level":b.level,"waves":wave_count,"crop":crop_id,"growth_steps":duration,"after_last_valid_prep_stock":Water.stock(m.state.profile),"confirmed_block_reason":Water.PREP_ONLY})

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<2 or "--test-user" not in args:quit(2);return
	app = Scene.instantiate()
	app.store.folder = "user://watering_prep_only_new"
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(12)
	app.set_process(false)
	app.close_modal()
	cases()
	var report := FileAccess.open(args[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"observations":evidence},"\t"))
	report.close()
	print("Watering prep-only: ", assertions, " assertions, failures ", failures)
	app.queue_free()
	await frames()
	quit(0 if failures.is_empty() else 1)
