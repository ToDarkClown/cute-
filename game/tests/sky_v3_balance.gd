extends SceneTree
# 固定驾驶策略、初始装备和航线；记正式结算到账，不以信用分冒充金币。
const Battle := preload("res://scripts/garden_guard/sky_battle.gd")
const Model := preload("res://scripts/garden_guard/model.gd")
const Progress := preload("res://scripts/garden_guard/sky_progress.gd")
const Driver := preload("res://tests/sky_driver.gd")
const SEED := 93410
var failures := []
var rows := []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)

# 稳健走位对照：原驾驶器只评估落点，敌方激光接近激活时不跨线追击。
# 仍然每 0.1 秒送一次指针输入，不写入战斗对象或额外启动脉冲。
func respect_lanes(b: Battle, desired: Vector2) -> Vector2:
	for line in b.lasers:
		if float(line.warmup) - float(line.age) > .14 or b.player.y <= line.top: continue
		var distance := b.player.x - float(line.x)
		var edge := float(line.width) * .5 + Battle.Tuning.HIT_RADIUS + 8 + absf(line.drift) * .11
		if distance > 0 and line.x + edge <= 373.0:
			desired.x = maxf(desired.x, line.x + edge)
		elif distance < 0 and line.x - edge >= 27.0:
			desired.x = minf(desired.x, line.x - edge)
	return desired

func sortie(n: int, route: Array, retry := 0, carry := false, careful := false, controlled := false, fixed := false, event_pilot := false) -> void:
	var flight_seed := SEED + 7717 * retry
	var m := Model.new()
	m.state = m.fresh()
	m.start_mission()
	m.state.camp.sky_progress = {"cleared": n - 1, "best_score": 0}
	m.state.camp.arcade_seed = flight_seed
	check(m.camp_goals.start_activity(Progress.KIND), "open")
	var a: Dictionary = m.state.camp.activity
	var gear := {"power": 1 if n == 1 else (5 if n == 2 else 6), "weapons": [], "energy": 0}
	if carry:
		gear.weapons = Battle.WEAPONS.duplicate()
	check(Progress.select_stage(a, n, Progress.next_stage(m.state.camp), gear), "select")
	var b := Battle.new(n, flight_seed, gear)
	m.camp_goals.sky_run = b
	if not route.is_empty():
		b.begin_cards(a.id, a.economy_attempt, n == 1, true)
	Driver.salt = float(n) + 7.3 * retry
	var pos := Battle.HOME
	var menu_frames := 0
	var changed := 0
	var frames := 0
	var choices := []
	var extra := {}
	var t := Time.get_ticks_usec()
	var rate := 120 if fixed else 60
	var simulation_dt := 1.0 / rate
	for frame in 170 * rate:
		if b.cards != null and not b.cards.offer.is_empty():
			var turn := b.cards.picks.size() + 1
			var preferred: String = route[turn - 1]
			var genuine := preferred in b.cards.offer
			choices.append({"flight": b.next_flight, "clock": b.clock, "options": b.cards.offer.duplicate(), "preferred": preferred,
				"naturally_offered": genuine, "briefing": b.cards.briefing})
			if controlled and not genuine: b.cards.offer = [preferred]
			var id: String = preferred if preferred in b.cards.offer else b.cards.offer[0]
			for i in 90: b.advance(1.0 / 60.0, Vector2.ZERO, pos)
			menu_frames += 90
			if not b.choose_card(a.id, a.economy_attempt, turn, id):
				check(false, "rejected %s" % id)
				break
			for i in 36: b.cards.preview(1.0 / 60.0)
			menu_frames += 36
		if frame % (12 if fixed else 6) == 0:
			pos = Driver.careful(b, pos) if careful else Driver.choose(b, pos)
			if careful:
				var target := respect_lanes(b, pos)
				if target != pos: changed += 1
				pos = target
			if event_pilot and b.cards != null and b.cards.event_state == "active" and b.cards.event_kind == "elite":
				for enemy in b.enemies.live:
					if not b.cards.marked(enemy) or not enemy.armed: continue
					pos = respect_lanes(b, Vector2(clampf(float(enemy.p.x),40,360), 455))
					break
		if b.phase == "boss" or (event_pilot and b.cards != null and b.cards.event_kind == "elite" and b.cards.deadline > b.clock):
			b.use_super()
		b.advance(simulation_dt, Vector2.ZERO, pos)
		frames += 1
		b.sounds.clear()
		if b.phase in ["death", "lost", "won"]:
			break
	if b.cards != null:
		if controlled: check(b.cards.picks == route or b.phase == "lost", "missed controlled choice")
		check(b.cards.picks.size() == 2 or b.phase == "lost", "missed offer")
		extra = {"event": b.cards.event_state, "event_kind": b.cards.event_kind, "blocks": b.cards.blocks, "contact_hits": b.contact_hits, "picks": b.cards.picks,
			"report": b.cards.report_line(b), "misses": [b.enemies.missed, b.friendly.missed, b.hostile.missed, b.effects.missed]}
	var won := b.phase in ["death", "won"]
	check(won or b.phase == "lost", "timeout %d/%s" % [n, route])
	var wallet := int(m.state.profile.coins)
	var games := int(m.state.profile.arcade_completed)
	var seconds := b.economy_seconds
	check(Progress.settle(m, won, b.score, b.loadout(), b.economy_credit, int(seconds * 1000.0)), "pay")
	var coins := int(m.state.profile.coins) - wallet
	check(m.state.profile.arcade_completed == games + 1 and coins == int(a.coins), "wallet")
	check(not Progress.settle(m, won, b.score, b.loadout(), b.economy_credit, int(seconds * 1000.0))
		and int(m.state.profile.coins) == wallet + coins and m.state.profile.arcade_completed == games + 1, "duplicate")
	var gross := frames / float(rate) + menu_frames / 60.0
	rows.append({"stage": n, "seed": flight_seed, "retry": retry, "lane_guard": careful, "controlled": controlled, "simulation_hz": rate, "event_pilot": event_pilot, "adjustments": changed, "gear": gear, "route": route, "phase": b.phase,
		"boss_seconds": b.boss_seconds, "boss_phase": b.boss_phase, "collisions": b.hits, "hull": b.hull, "pulses": b.pulse_serial,
		"active_seconds": seconds, "elapsed_simulated_s": gross, "menu_s": menu_frames / 60.0,
		"offscreen_benchmark_ms": (Time.get_ticks_usec() - t) / 1000.0, "damage": b.damage_by,
		"score": b.score, "credit": b.economy_credit, "coins": coins, "coins_active_min": coins * 60.0 / seconds,
		"coins_total_min": coins * 60.0 / gross, "choices": choices, "detail": extra, "loadout": a.next_loadout})
	m.camp_goals.sky_run = null
	print(n, " ", route, " ", b.phase, " ", coins)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name() != "headless":
		quit(2)
		return
	if "routes" in args or "routes_tail" in args:
		var sectors := [4,5] if "routes_tail" in args else [1,2,3]
		for n in sectors:
			for path in [[], ["fan", "fan_pair"], ["beam", "beam_pair"], ["guard", "guard_pair"],
					["rocket","rocket_pair"], ["arc","arc_pair"], ["fan","guard"], ["beam","rocket"]]:
				sortie(n, path, 0, false, true, true, true)
	elif "tactical" in args:
		for retry in [0,1]:
			for path in [[], ["beam","rocket"]]:
				sortie(2, path, retry, false, true, true, true)
		for n in [3, 5]:
			sortie(n, ["rocket","rocket_pair"], 0, false, true, true, true, true)
	elif "strict" in args:
		for n in [1,2,5]:
			sortie(n, [])
	elif "generated_b" in args:
		for n in [6,10,20,50,100]:
			for path in [[], ["beam","beam_pair"], ["arc","arc_pair"], ["rocket","rocket_pair"]]:
				sortie(n, path, 0, false, true, false, true)
		for retry in [0, 1]:
			for path in [["fan","beam"], ["beam","beam_pair"], ["guard","guard_pair"]]:
				sortie(50, path, retry, true, true, true, true)
	elif "lanes" in args:
		for path in [[], ["fan", "beam"], ["beam", "beam_pair"]]:
			sortie(6, path, 0, false, true)
			sortie(50, path, 0, false, true)
			sortie(50, path, 1, false, true)
			sortie(50, path, 0, true, true)
	elif "retest" in args:
		for n in [6,50]:
			for path in [[], ["fan", "beam"], ["beam", "beam_pair"]]:
				if path.is_empty(): sortie(n, path)
				sortie(n, path, 1)
				sortie(n, path, 0, true)
	elif "generated" in args:
		for n in [6, 10, 20, 50, 100]:
			for path in [["fan", "beam"], ["beam", "beam_pair"]]:
				sortie(n, path)
	else:
		for stage in [1, 2, 5]:
			for path in [[], ["fan", "fan_pair"], ["beam", "beam_pair"], ["guard", "guard_pair"],
					["fan", "guard"], ["beam", "fan"]]:
				sortie(stage, path)
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(JSON.stringify({"rows": rows, "failures": failures}, "\t"))
	f.close()
	print("Sorties: ", rows.size(), " errors: ", failures)
	quit(0 if failures.is_empty() else 1)
