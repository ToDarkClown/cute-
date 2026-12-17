extends "res://tests/s5_sky_v3_integration_test.gd"
## Exercise the actual warning/emission path, not just the generated skill list.
const NATIVE_STAGE := 29
const NATIVE_SEED := 93410
const STEP := Battle.STEP

func prepare(b: Battle) -> void:
	b.next_flight = b.flights.size()
	b.pending.clear()
	b.enemies.clear()
	b.friendly.clear()
	b.hostile.clear()
	b.lasers.clear()
	b.change_phase("entry")
	for i in range(300):
		b.phase_time += STEP
		b.step_boss(STEP)
		if b.phase == "boss": break
	check(b.phase == "boss" and b.boss_phase == 1 and b.boss_hp == b.boss_max, "normal boss entry")

func select_phase(b: Battle, stage_of_boss: int) -> void:
	if stage_of_boss == 1: return
	var ratios := Battle.Tuning.boss_thresholds(b.config.major)
	var target: float = b.boss_max * float(ratios[stage_of_boss - 2]) - 1.0
	b.hit_boss(b.boss_hp - target)
	check(b.boss_phase == stage_of_boss and b.boss_index == 0 and b.boss_lock == Battle.Tuning.BOSS_PHASE_LOCK
		and b.pending_skill == -1 and b.burst_count == 0, "HP threshold starts fresh locked phase %d" % stage_of_boss)
	b.step_boss(STEP)
	check(b.pending_skill == -1 and b.boss_index == 0, "phase lock permits no early cast")

func sequence(b: Battle, prefix: Array, tag: String, capture := false) -> Dictionary:
	var ids: Array[int] = []
	var ticks: Array[int] = []
	var payloads: Array[int] = []
	var guard_ok := true
	var held_for_clear := 0
	var expected_cast := -1
	var timing_ok := true
	var emit_ok := true
	var waiting := false
	for tick in range(12000):
		b.phase_time += STEP
		b.sounds.clear()
		b.step_enemies(STEP)
		var before := b.pending_skill
		var bullets := b.hostile.live.size()
		var beams := b.lasers.size()
		var spawns := b.body_serial
		var index := b.boss_index
		b.step_boss(STEP)
		if before == -1 and b.pending_skill == -1 and b.boss_delay <= 0 and b.boss_lock == 0 and b.burst_count == 0 and b.boss_index == index:
			held_for_clear += 1
		if before == -1 and b.pending_skill >= 0:
			waiting = true
			guard_ok = guard_ok and (b.pending_skill != 5 or b.lasers.is_empty())
			guard_ok = guard_ok and (b.pending_skill not in [3, 13] or b.enemies.live.is_empty())
			expected_cast = tick + ceili(b.warning / STEP - .0001)
			var tell := .86 if b.pending_skill in [3, 13] else .66
			var cadence := maxf(1.02, Battle.Tuning.BOSS_CADENCE[b.boss_phase - 1] - .03 * mini(20, int(b.config.number)))
			timing_ok = timing_ok and is_equal_approx(b.warning, tell) and is_equal_approx(b.boss_delay, cadence)
			timing_ok = timing_ok and b.sounds.has("tell")
			if capture and ids.size() == 2:
				view.queue_redraw()
				await snap("fifth_warning")
		if before >= 0 and b.pending_skill == -1:
			ids.append(before)
			ticks.append(tick)
			timing_ok = timing_ok and waiting and absi(tick - expected_cast) <= 1
			if before in [0, 3, 13]:
				timing_ok = timing_ok and is_equal_approx(b.boss_delay, 2.22)
			waiting = false
			if before in [3, 13]:
				payloads.append(b.lasers.size() - beams)
				emit_ok = emit_ok and payloads.back() > 0
			elif before == 5:
				payloads.append(b.body_serial - spawns)
				emit_ok = emit_ok and payloads.back() == (2 if b.boss_phase == 1 else 4)
			else:
				payloads.append(b.hostile.live.size() - bullets)
				emit_ok = emit_ok and payloads.back() > 0
			if capture and ids.size() == 3:
				view.queue_redraw()
				await snap("fifth_cast")
		b.step_shots(STEP)
		b.step_lasers(STEP)
		if ids.size() >= prefix.size(): break
		if capture and tick % 120 == 119:
			view.queue_redraw()
			await frames(1)
	check(ids == prefix, "%s phase %d: expected %s, cast %s" % [tag, b.boss_phase, prefix, ids])
	check(timing_ok and not waiting, "%s phase %d: warnings and original cooldowns" % [tag, b.boss_phase])
	check(emit_ok, "%s phase %d: each cast emits a real projectile / laser / escort" % [tag, b.boss_phase])
	check(guard_ok, "%s phase %d: no simultaneous escort and new boss laser" % [tag, b.boss_phase])
	return {"ids": ids, "ticks": ticks, "payloads": payloads, "held_ticks": held_for_clear}

func fixture(stage: int, seed_value: int) -> Dictionary:
	var b := Battle.new(stage, seed_value)
	b.invincible = 1000.0
	prepare(b)
	var skills: Array = b.config.skills
	var phases := 3 if stage % 5 == 0 else 2
	var rows := []
	for p in range(phases):
		select_phase(b, p + 1)
		var pair: Array = [skills[p * 2], skills[p * 2 + 1]]
		if phases == 2 and p == 1 and skills.size() == 5:
			pair.append(skills[4])
		var expect := pair + pair + [pair[0]]
		rows.append(await sequence(b, expect, "%d/%d" % [stage, seed_value]))
	b.hit_boss(b.boss_hp)
	check(b.phase == "death" and b.boss_phase == phases and b.economy_credit == (160 if phases == 3 else 120),
		"unchanged %d phases and settlement %d/%d" % [phases, stage, seed_value])
	return {"configured": skills, "phases": rows, "boss_credit": b.economy_credit}

func run_matrix() -> void:
	for stage in [1, 2, 3, 4, 5, 6, 10, 28, 29, 30, 48, 50, 101, 1000]:
		for seed_value in [2, 93410, 566932]:
			evidence["%d/%d" % [stage, seed_value]] = await fixture(stage, seed_value)
	var found := {}
	for seed_value in range(400):
		var skill: int = Battle.Routes.stage(29, seed_value).skills[4]
		if not found.has(skill): found[skill] = seed_value
		if found.size() == Battle.Routes.SKILLS.size(): break
	check(found.size() == Battle.Routes.SKILLS.size(), "cover every possible fifth move")
	evidence["all_fifth"] = {}
	for skill in found:
		evidence.all_fifth[skill] = await fixture(29, int(found[skill]))
	check(int(evidence["48/93410"].phases[1].held_ticks) > 0, "fifth-slot laser waits for fourth-slot escort to leave")
	check(evidence["29/93410"] == await fixture(29, 93410), "same seed and input reproduce the entire cast timeline")

func before_launch() -> void:
	app.model.state.camp.sky_progress = {"cleared": NATIVE_STAGE - 1, "best_score": 0}
	app.model.state.camp.arcade_seed = NATIVE_SEED
	view.choose(NATIVE_STAGE)
	await frames()

func run_live() -> void:
	if not await enter(): return
	var b: Battle = app.model.camp_goals.sky_run
	check(b != null and b.cards != null and b.config.number == NATIVE_STAGE and b.route_seed == NATIVE_SEED,
		"actual stage 29 and V3 through native lobby and launch button")
	if b == null or b.cards == null or b.config.number != NATIVE_STAGE: return
	await snap("native_briefing")
	var active: Dictionary = view.activity()
	var coins: int = app.model.state.profile.coins
	if active.paused: view.toggle_pause()
	if not await pick(b, 0, "boss29_briefing"): return
	b.invincible = 1000.0 # isolated observation, not a real difficulty / survivability test
	b.advance(.025, Vector2.ZERO, Vector2.INF)
	check(b.clock > 0, "live sortie advanced before fixture")
	prepare(b)
	var skills: Array = b.config.skills
	await sequence(b, [skills[0], skills[1]], "native")
	select_phase(b, 2)
	var row := await sequence(b, [skills[2], skills[3], skills[4]], "native", true)
	evidence["native_stage"] = {"number": NATIVE_STAGE, "seed": NATIVE_SEED, "configured": skills,
		"phase2": row, "size": str(win.size)}
	check(app.model.state.profile.coins == coins and active.phase == "flight",
		"no settlement during the sample")
	if click(view.get_node_or_null("ArcadeToolbar/Exit")):
		await frames(6)
		check(app.model.camp_goals.sky_run == null and app.model.state.profile.coins == coins,
			"native exit releases run without credit")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var path := OS.get_user_data_dir().replace("\\", "/").to_lower()
	if args.size() < 2 or "--test-user" not in args or "/s5_s5_sky_boss_rotation_test_" not in path:
		quit(2)
		return
	report = args[0]
	native = DisplayServer.get_name() != "headless"
	if native: await run_live()
	else: await run_matrix()
	if is_instance_valid(app):
		app.audio.stop_all()
		app.queue_free()
		await frames()
	var out := FileAccess.open(report, FileAccess.WRITE)
	if out == null:
		quit(3)
		return
	out.store_string(JSON.stringify({"assertions": checks, "failures": failures, "native": native, "cases": evidence}, "\t"))
	out.close()
	print("SKY_BOSS_ROTATION ", checks, " checks, ", failures.size(), " failures")
	quit(int(not failures.is_empty()))
