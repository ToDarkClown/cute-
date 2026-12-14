extends "res://tests/s7_regional_block_test.gd"
## These focused checks use the shipped G100 map and live rules. Only the
## queue and cast deadlines are forced; roster/kill evidence uses the full gate.

func ram_fixture(two := false) -> RefCounted:
	var m := Model.new()
	check(m.start_campaign_preview("G100",false,false,"F"),"G100 preview")
	var b: Dictionary = m.state.battle
	check(Balance.regional_boss_block_mode(b) == "breakthrough","new profile")
	var entrance := Objectives.boss_appearance(m.level())
	var lane: int = entrance.lane
	var sites := []
	for i in b.route.pads.size():
		var mark := nearest(m,i,lane)
		if mark.x >= 100 and mark.y < m.stats("bigmouth").radius - 10:
			sites.append([mark.x,i])
	sites.sort_custom(func(a,c):return a[0] < c[0])
	check(m.place("bigmouth",sites[0][1]), "legal first guard")
	if two:
		for site in sites:
			if site[0] - sites[0][0] >= 210:
				check(m.place("bigmouth",site[1]),"legal second line")
				break
		check(b.guardians.size()==2,"separate posts")
	b.wave = entrance.wave - 1
	check(m.start_wave(),"legal wave launch")
	var queue: Array = m.wave_queue()
	b.spawn_cursor = queue.size()
	m.combat.spawn(queue.filter(func(row):return row.get("boss",false))[0])
	var e: Dictionary = b.enemies[0]
	var g: Dictionary = b.guardians[0]
	check(e.max_hp == 610 and e.actor == "roller","G100 only 610 hp")
	e.distance = sites[0][0]
	while e.distance > 1 and m.enemy_position(e).distance_to(m.pad_position(g.pad)) < m.stats(g.actor).radius:
		e.distance -= 1
	e.distance += 3
	return m

func fire(m: RefCounted, phase: int) -> void:
	var b: Dictionary = m.state.battle
	var e: Dictionary = b.enemies[0]
	arm(e,phase)
	e.boss.warning_until = b.tick
	m.tick()

func timing(base: RefCounted) -> void:
	var samples := []
	for rate in [1.0,1.5,3.0]:
		var m := clone_of(base)
		var b: Dictionary = m.state.battle
		var e: Dictionary = b.enemies[0]
		var g: Dictionary = b.guardians[0]
		var hp: int = g.hp
		var start: float = e.distance
		var rows := []
		var clock := Clock.new()
		for frame in int(42.0/rate):
			clock.advance(.050001,rate,func():
				match b.tick:
					1: fire(m,1)
					4: fire(m,2)
					_: m.tick()
				rows.append([b.tick,e.distance,e.target,hp-g.hp,e.boss.break_ready,e.boss.piercing])
				return true)
		var resist: int = m.stats("bigmouth").physical_resist_pct
		var first := Balance.damage(15,resist)
		var second := Balance.damage(17,resist)
		check(rows[0][1] == start and rows[0][2]==g.id,"normal hold")
		check(rows[1] == [2,start,g.id,first,true,false],"first collision replaces melee")
		check(rows[4][2]==-1 and rows[4][1]>start and rows[4][3]==first+second and rows[4][5],"second collision releases immediately")
		check(rows[41][3]==first+second and not rows[41][4] and not rows[41][5],"only two hits, reset after breach")
		check(count_event(b,"boss_intercepted")==1 and count_event(b,"boss_breakthrough")==1,"one stop and one breach")
		check(absf(rows[35][1]-start-42*.05*32*1.8)<.05,"no teleport, exact 32 charge steps")
		samples.append([rows,b.report.mechanics.duplicate(true)])
	check(samples[0]==samples[1] and samples[1]==samples[2],"1x, 1.5x and 3x same tick state")
	evidence.clock = samples[0]

func interrupted(base: RefCounted) -> void:
	for cause in ["freeze","push","control","empty","expired","full"]:
		var m := clone_of(base)
		var b: Dictionary = m.state.battle
		var e: Dictionary = b.enemies[0]
		var g: Dictionary = b.guardians[0]
		fire(m,1)
		check(Objectives.boss_status(b,e)=="被拦截","actual first contact, no prediction")
		e.boss.warning_until = b.tick
		var hp: int = g.hp
		match cause:
			"freeze": e.freeze_until = b.tick+3
			"push": e.push_at=b.tick; e.push_distance=20.0
			"control": e.control_until=b.tick+4
			"empty": b.guardians.clear()
			"expired": e.boss.warning_until=-1; e.boss.active_until=b.tick
			"full":
				b.enemies.clear()
				var occupant := spawn(m,"slime",e.lane,e.distance)
				m.combat.block_enemies()
				e.target=-1
				b.enemies.append(e)
				check(occupant.target==g.id,"fixture fully occupied")
		m.tick()
		check(g.hp==hp and e.boss.break_ready and count_event(b,"boss_breakthrough")==0,"no fake breach: "+cause)
		if cause in ["control","freeze","push"]:
			check(Objectives.boss_status(b,e)=="被打断",cause+" current interruption")
		if cause in ["empty","full"]:
			check(Objectives.boss_status(b,e)=="冲锋中",cause+" active charge, no predicted breach")
		if cause=="full":
			check(b.enemies[0].target==g.id and e.target==-1,"no eviction")
			b.enemies[0].hp=0
			m.tick()
			check(g.hp<hp and not e.boss.break_ready and e.boss.piercing,"vacancy still valid in live charge")
			check(Objectives.boss_status(b,e)=="破阵","real breach only")

func crossing() -> void:
	var m := ram_fixture(true)
	var b: Dictionary = m.state.battle
	var e: Dictionary = b.enemies[0]
	var first: Dictionary = b.guardians[0]
	var later: Dictionary = b.guardians[1]
	fire(m,1)
	var disk := checkpoint(m,"g100-primed")
	if not disk.is_empty():
		check(disk.battle.enemies[0].boss.break_ready,"primed save survives")
	fire(m,2)
	var on_hit := checkpoint(m,"g100-through")
	if not on_hit.is_empty():
		m.state = on_hit
		b = m.state.battle
		e = b.enemies[0]
		first = b.guardians[0]
		later = b.guardians[1]
		check(e.target==-1 and e.boss.piercing and not e.boss.passed_pads.is_empty(),"resume through, no repeated collision")
	var damaged: int = first.hp
	e.push_at=b.tick
	e.push_distance=32
	m.tick()
	check(not e.boss.piercing and e.boss.active_until == -1,"pushback interrupts after breach")
	var before: int = e.hp
	for step in range(220):
		m.tick()
		if e.target>=0: break
	check(e.target==later.id and first.hp==damaged,"pushback past entrance cannot re-lock; next line can catch")
	check(e.hp < before,"boss remains vulnerable")
	check(e.boss.passed_pads.is_empty(),"front exit clears old disc")
	evidence.pushback=b.report.mechanics.duplicate(true)
	var bad: Dictionary = b.duplicate(true)
	bad.enemies[0].boss.passed_pads=[[9999,0]]
	check(not BalanceSave.validate(m,bad).is_empty(),"corrupt contact rejected")

func last_step_contact(base: RefCounted) -> void:
	# Touch only after the last movement step. A breach must consume that
	# remaining step exactly once, not grant a brand-new charge or a teleport.
	var m := clone_of(base)
	var b: Dictionary = m.state.battle
	var e: Dictionary = b.enemies[0]
	var g: Dictionary = b.guardians[0]
	fire(m,1)
	var hp: int = g.hp
	e.distance -= 4
	e.target = -1
	e.last_blocker = -1
	e.boss.active_until = b.tick + 1
	var start: float = e.distance
	check(m.enemy_position(e).distance_to(m.pad_position(g.pad)) > m.stats("bigmouth").radius,"initially outside disc")
	m.tick()
	check(e.target == -1 and e.boss.piercing and g.hp < hp and not e.boss.break_ready,"last step contact resolves once")
	check(is_equal_approx(e.distance-start,42*.05*1.8) and e.boss.active_until == b.tick,"no fresh range")
	var after: float = e.distance
	var on_exit := checkpoint(m,"g100-last-step")
	if not on_exit.is_empty():
		m.state = on_exit
		b = m.state.battle
		e = b.enemies[0]
	var bad: Dictionary = b.duplicate(true)
	bad.enemies[0].lane = b.route.paths.size()
	check(not BalanceSave.validate(m,bad).is_empty(),"invalid saved lane rejected before length lookup")
	m.tick()
	check(e.target == -1 and not e.boss.piercing and is_equal_approx(e.distance-after,42*.05),"ordinary speed and no instant re-lock after reload")
	check(count_event(b,"boss_breakthrough") == 1,"post-move impact not replayed")

func separate_guards() -> void:
	var m := ram_fixture(true)
	var b: Dictionary = m.state.battle
	var e: Dictionary = b.enemies[0]
	var first: Dictionary = b.guardians[0]
	var later: Dictionary = b.guardians[1]
	fire(m,1)
	var first_hp: int = first.hp
	var later_hp: int = later.hp
	e.distance=nearest(m,later.pad,e.lane).x
	fire(m,2)
	check(e.boss.piercing and not e.boss.break_ready and first.hp==first_hp and later.hp<later_hp,"second guard inherits count across phases")
	for i in range(2):m.tick()
	check(count_event(b,"boss_breakthrough")==1 and count_event(b,"boss_intercepted")==1,"not double counted")

func other_levels() -> void:
	var m := Model.new()
	check(m.start_campaign_preview("G156",false,false,"F"),"G156 official entry")
	var b: Dictionary = m.state.battle
	check(Balance.regional_boss_block_mode(b)=="breakthrough" and b.mechanics.boss.id=="furrow_ram","G156 opts into contacts without G100 balance")
	var seen := Objectives.boss_appearance(m.level())
	b.wave=seen.wave-1
	m.combat.spawn({"enemy":"roller","lane":seen.lane,"boss":true})
	check(b.enemies[0].hp==660 and b.enemies[0].boss.has("break_ready"),"G156 original hp with new contact")
	b.balance_snapshot.erase(KEY)
	b.enemies.clear()
	m.combat.spawn({"enemy":"roller","lane":seen.lane,"boss":true})
	check(b.enemies[0].hp==660 and not b.enemies[0].boss.has("break_ready"),"G156 old snapshot retains original hp and rules")
	for source in ["cached_levels","overrides"]:
		var editor := Model.new()
		editor.campaign.get(source)["G100"]=editor.campaign.shipped_level("G100").duplicate(true)
		check(editor.start_campaign_preview("G100",false,false,"F") and Balance.regional_boss_block_mode(editor.state.battle)=="","editor unaffected "+source)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	var m := ram_fixture()
	timing(m)
	interrupted(m)
	crossing()
	last_step_contact(m)
	separate_guards()
	other_levels()
	var output := FileAccess.open(args[0],FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"evidence":evidence},"  "))
	output.close()
	print("G100 BREAKTHROUGH ",assertions," checks; ",failures)
	quit(0 if failures.is_empty() else 1)
