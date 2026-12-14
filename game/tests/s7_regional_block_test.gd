extends "res://tests/s7_3c_block_test.gd"
## Official S7-5B boss contact profiles. Only the setup and schedule are fixtures;
## occupation, skill release, damage, frost and persistence use production code.
const Ram := preload("res://scripts/garden_guard/s7_5a_frost_ram.gd")
const BalanceSave := preload("res://scripts/garden_guard/s5_balance_save.gd")
const KEY := "regional_boss_block_revision"
const MODES := {"G050":"hold", "G100":"charge", "G150":"pass", "G200":"hold", "G250":"charge", "G300":"pass"}

func fixture(id: String) -> RefCounted:
	var m := Model.new()
	check(m.start_campaign_preview(id, false, false, "F"), id + " official profile")
	var b: Dictionary = m.state.battle
	if id != "G050":
		# Preserve the S7-5B-1 fixture here, including its disk/rewind
		# checks. New encounters are covered by s7_regional_breakthrough_test.
		check(Balance.regional_boss_block_mode(b) == "breakthrough", id+" new expedition profile")
		b.balance_snapshot[KEY] = Balance.REGIONAL_BOSS_BLOCK
	check(Balance.regional_boss_block_mode(b) == MODES[id], id + " expected rules installed")
	var appearance := Objectives.boss_appearance(m.level())
	var lane: int = appearance.lane
	var pad := 0
	var point := Vector2(0, INF)
	for i in b.route.pads.size():
		var candidate := nearest(m, i, lane)
		if candidate.x >= 106 and candidate.y < point.y:
			point = candidate
			pad = i
	check(m.place("bigmouth", pad) and point.y < m.stats("bigmouth").radius - 10, id + " legal contact pad")
	b.wave = appearance.wave - 1
	check(m.start_wave(), id + " start official wave")
	var queue: Array = m.wave_queue()
	b.spawn_cursor = queue.size()
	var row: Dictionary = queue.filter(func(s): return s.get("boss", false))[0]
	m.combat.spawn(row)
	b.enemies[0].distance = point.x
	b.guardians[0].cooldown = 80
	return m

func clone_of(m: RefCounted) -> RefCounted:
	var copy := Model.new()
	copy.state = m.state.duplicate(true)
	return copy

func count_event(b: Dictionary, kind: String) -> int:
	return b.report.mechanics.filter(func(row): return row.kind == kind).size()

func arm(e: Dictionary, phase: int) -> void:
	if phase == 2: e.hp = floori(e.max_hp * .25)
	e.boss.warning_until = 0
	e.boss.phase = phase
	e.boss.skill_phase = phase
	# Also exercise a second cast without a hidden normal melee hit.
	e.first_contact = true
	e.cooldown = 0

func normal_and_full(m: RefCounted, id: String) -> void:
	var play := clone_of(m)
	var b: Dictionary = play.state.battle
	var e: Dictionary = b.enemies[0]
	var g: Dictionary = b.guardians[0]
	var initial: float = e.distance
	var hold: bool = MODES[id] == "hold"
	var hp_before: int = e.hp
	g.cooldown = 0
	play.tick()
	check(g.target == e.id and e.hp < hp_before, id + " guard can still attack even a non-blockable boss")
	check((e.target == g.id if hold else e.target == -1) and (e.distance == initial if hold else e.distance > initial),
		id + " ordinary movement / hard hold")
	var normal_target: int = e.target
	var normal_distance: float = e.distance
	check(count_event(b, "boss_intercepted") == 0, id + " no ordinary impact")
	if MODES[id] == "charge":
		e.boss.warning_until = b.tick + 2
		play.tick()
		check(e.target == -1 and e.distance == normal_distance and count_event(b,"boss_intercepted") == 0,
			id + " windup stops by itself, not by occupying a slot")
		var free_foe := spawn(play,"slime",e.lane,e.distance)
		play.tick()
		check(free_foe.target == g.id and e.target == -1, id + " slot free during windup")
	if MODES[id] == "pass":
		e.boss.warning_until = b.tick
		play.tick()
		check(count_event(b, "boss_summon") == 2 and e.target == -1 and e.distance > normal_distance, id + " summon and move")
		check(b.enemies.any(func(unit): return not unit.has("boss") and unit.target == g.id),
			id + " actual spawned reinforcements can be held")
	if id == "G200":
		e.boss.warning_until = b.tick
		e.boss.skill_phase = 2
		e.hp = floori(e.max_hp*.4)
		var hp: int = g.hp
		play.tick()
		check(e.target == g.id and count_event(b,"boss_shell_burst") == 1 and g.hp < hp
			and count_event(b,"boss_intercepted") == 0, "G200 phase 2 retained its arcane counter")
	play = clone_of(m)
	b = play.state.battle
	e = b.enemies[0]
	g = b.guardians[0]
	var actor: String = e.actor
	b.enemies.clear()
	var occupant := spawn(play, actor, e.lane, initial, true)
	play.combat.block_enemies()
	check(occupant.target == g.id, id + " ordinary elite of same species still held")
	b.enemies.append(e)
	if MODES[id] == "charge":
		arm(e, 2)
		if id == "G250": check(Ram.forecast(play,b,e).size() > 1, "G250 full guard forecast continues")
	play.tick()
	check(occupant.target == g.id and e.target == -1 and e.distance > initial and count_event(b,"boss_intercepted") == 0,
		id + " no eviction or false contact at full guard")
	if MODES[id] == "charge":
		check(e.boss.active_until > b.tick and g.get("freeze_until",0) == 0, id + " passes with charge intact")
		var strike: Dictionary = play.combat.action(g.id,occupant.id,occupant.hp*5,"bigmouth","normal")
		play.combat.apply_attack(strike,{})
		var at_release: float = e.distance
		var hp: int = g.hp
		play.tick()
		check(e.target == g.id and e.distance == at_release and g.hp < hp and count_event(b,"boss_intercepted") == 1,
			id + " fresh vacancy intercepted before movement, damage survived second block pass")
		var next := spawn(play,"slime",e.lane,at_release)
		play.tick()
		check(e.target == -1 and e.distance > at_release and next.target == g.id and count_event(b,"boss_intercepted") == 1,
			id + " next tick slot immediately available to a regular enemy")
	evidence[id] = {"mode": MODES[id], "normal_target": normal_target,
		"start": initial, "after_one_tick": normal_distance, "full_then_release": b.report.mechanics.duplicate(true)}

func timed_charge(m: RefCounted, id: String, phase: int) -> void:
	var traces := []
	for rate in [1.0,1.5,3.0]:
		var play := clone_of(m)
		var b: Dictionary = play.state.battle
		var e: Dictionary = b.enemies[0]
		var g: Dictionary = b.guardians[0]
		arm(e, phase)
		if id == "G250": check(Ram.forecast(play,b,e).size() == 1, "G250 intercept forecast stops at origin")
		var start: float = e.distance
		var hp: int = g.hp
		var amount: int = (15 if id == "G100" else 17) + ((2 if id == "G100" else 4) if phase == 2 else 0)
		var expected := Balance.damage(amount,play.stats("bigmouth").get("physical_resist_pct",0))
		var rows := []
		var clock := Clock.new()
		for i in int(6.0 / rate):
			clock.advance(.050001,rate,func():
				play.tick()
				rows.append([b.tick,e.distance,e.target,hp-g.hp,g.get("freeze_until",0),e.boss.active_until])
				return true)
		var frost := id == "G250" and phase == 2
		check(rows.size() == 6 and rows[0] == [1,start,g.id,expected,22 if frost else 0,-1],
			id + " one exact impact on release: " + str(rows[0]))
		check(rows[1][1] > start and rows[1][2] == -1 and rows[5][3] == expected, id + " released, no extra attack")
		check(count_event(b,"boss_intercepted") == 1 and count_event(b,"boss_cast") == 1
			and count_event(b,"boss_frost_hit") == int(frost), id + " same-tick hit / freeze event counts")
		traces.append([rows,b.report.mechanics.duplicate(true)])
	check(traces[0] == traces[1] and traces[1] == traces[2], id + " 1x/1.5x/3x tick parity phase " + str(phase))
	evidence[id]["phase_" + str(phase)] = traces[0]

func non_contacts(m: RefCounted, id: String) -> void:
	for cause in ["control","freeze","push","expiry"]:
		var play := clone_of(m)
		var b: Dictionary = play.state.battle
		var e: Dictionary = b.enemies[0]
		var g: Dictionary = b.guardians[0]
		e.boss.active_until = 24
		var hp: int = g.hp
		match cause:
			"control": e.control_until = 8
			"freeze": e.freeze_until = 8
			"push": e.push_at = 0; e.push_distance = 20.0
			"expiry": e.boss.active_until = 0
		play.tick()
		check(e.target == -1 and g.hp == hp and count_event(b,"boss_intercepted") == 0
			and count_event(b,"boss_frost_hit") == 0 and count_event(b,"boss_interrupt") == int(cause != "expiry"),
			id + " no false contact: " + cause)

func moving_contact(m: RefCounted, id: String) -> void:
	var play := clone_of(m)
	var b: Dictionary = play.state.battle
	var e: Dictionary = b.enemies[0]
	var g: Dictionary = b.guardians[0]
	var pad: Vector2 = play.pad_position(g.pad)
	while e.distance > 0 and play.enemy_position(e).distance_to(pad) <= play.stats("bigmouth").radius:
		e.distance -= 1.0
	var before: float = e.distance
	arm(e,2)
	play.tick()
	check(e.distance > before and e.target == g.id and count_event(b,"boss_intercepted") == 1,
		id + " post-move pickup on first charge step")
	var touch: float = e.distance
	var disk := checkpoint(play,"impact-"+id)
	if disk.is_empty(): return
	var copy := Model.new()
	copy.state = disk
	play.tick()
	copy.tick()
	var resumed: Dictionary = copy.state.battle
	check(e.target == -1 and e.distance > touch and resumed.enemies[0].target == -1
		and is_equal_approx(resumed.enemies[0].distance,e.distance) and count_event(resumed,"boss_intercepted") == 1
		and resumed.guardians[0].hp == g.hp, id + " save on hit cannot lock or replay damage")

func versions(m: RefCounted, id: String) -> void:
	var tampered: Dictionary = m.state.battle.duplicate(true)
	tampered.balance_snapshot[KEY] = "unknown"
	check(not BalanceSave.validate(m,tampered).is_empty(), id + " unsupported revision rejected")
	check(Balance.regional_boss_block_mode_for_level(id, "unrelated").is_empty(), id + " unrelated ID ignored")
	for legacy in [true,false]:
		var play := clone_of(m)
		var b: Dictionary = play.state.battle
		if legacy: b.balance_snapshot.erase(KEY)
		var saved := checkpoint(play,"regional-"+id+str(legacy))
		if saved.is_empty(): return
		play.state = saved
		b = play.state.battle
		var mode: String = "" if legacy else MODES[id]
		check(Balance.regional_boss_block_mode(b) == mode, id + " disk revision preserved")
		play.tick()
		check((b.enemies[0].target == b.guardians[0].id) == (legacy or mode == "hold"), id + " disk contact rules")
		check(play.start_mission(false,id,"",false,true) and Balance.regional_boss_block_mode(play.state.battle) == mode,
			id + " retry inherits disk revision")
		check(play.start_mission(false,id) and Balance.regional_boss_block_mode(play.state.battle) == ("hold" if id == "G050" else "breakthrough"),
			id + " fresh expedition selects current revision")

func isolation() -> void:
	var m := Model.new()
	check(m.start_campaign_preview("G099",false,false,"F") and not m.state.battle.balance_snapshot.has(KEY),
		"ordinary level does not opt in")
	check(Balance.regional_boss_block_mode_for_level("G099","root_caller").is_empty(),
		"no rule leak if a chapter elite reuses a boss type")
	for which in ["cached_levels","overrides"]:
		var probe := Model.new()
		probe.campaign.get(which)["G150"] = probe.campaign.shipped_level("G150").duplicate(true)
		check(probe.start_campaign_preview("G150",false,false,"F") and not probe.state.battle.balance_snapshot.has(KEY),
			"custom source excluded: " + which)
	var old := Model.new()
	check(old.start_campaign_preview("G250",false,false,"F",{"block_rules":Balance.MULTI_BLOCK})
		and not old.state.battle.balance_snapshot.has(KEY), "S7-3B unchanged")
	var sample := Model.new()
	check(sample.start_campaign_sample("S7M11") and not sample.state.battle.balance_snapshot.has(KEY), "sample with furrow ram unchanged")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	for id in MODES:
		var m := fixture(id)
		normal_and_full(m,id)
		if MODES[id] == "charge":
			timed_charge(m,id,1)
			timed_charge(m,id,2)
			non_contacts(m,id)
			moving_contact(m,id)
		versions(m,id)
	isolation()
	var report := FileAccess.open(args[0],FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"evidence":evidence},"\t"))
	report.close()
	print("S7 REGIONAL BLOCK: ",assertions," checks, ",failures.size()," failed")
	quit(int(not failures.is_empty()))
