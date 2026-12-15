extends "res://tests/s7_regional_block_test.gd"
## Official paired levels. Only spawn position/deadlines and the explicitly
## documented survival/occupancy fixtures are injected; releases, movement,
## cooldowns, attack settlement, enrollment and disk saves use the live model.
const Plate := preload("res://scripts/garden_guard/s7_boss_plate.gd")
const NEW := ["G150","G156","G200","G250","G266","G300"]
const TRIALS := ["G156","G266"]

func setup(id: String) -> RefCounted:
	var m := Model.new()
	check(m.start_campaign_preview(id,false,false,"F"),id+" official data")
	var b: Dictionary = m.state.battle
	var entry := Objectives.boss_appearance(m.level())
	var lane: int = entry.lane
	var pads := []
	var radius: float = m.stats("bigmouth").radius
	for i in b.route.pads.size():
		var d := nearest(m,i,lane)
		if d.x >= 70 and d.y <= radius-3: pads.append([d.x,i])
	pads.sort_custom(func(a,c):return a[0]<c[0])
	b.food = 80
	check(pads.size() >= 2 and m.place("bigmouth",pads[0][1]),id+" legal front guard")
	for p in pads:
		if p[0]-pads[0][0] > radius*2+16:
			check(m.place("bigmouth",p[1]),id+" independent second line")
			break
	check(b.guardians.size()==2,id+" two distinct contact discs")
	b.wave = entry.wave-1
	check(m.start_wave(),id+" start main wave")
	var queue: Array = m.wave_queue()
	b.spawn_cursor = queue.size()
	m.combat.spawn(queue.filter(func(row):return row.get("boss",false))[0])
	var e: Dictionary = b.enemies[0]
	var g: Dictionary = b.guardians[0]
	e.distance = pads[0][0]
	while e.distance>1 and m.enemy_position(e).distance_to(m.pad_position(g.pad)) < radius-2:
		e.distance -= 1
	check(m.enemy_position(e).distance_to(m.pad_position(g.pad))<=radius,id+" contact in reach")
	check(Balance.regional_boss_block_mode(b)==("hold" if id=="G050" else "breakthrough"),id+" current rules")
	check(e.boss.has("break_ready")== (id!="G050"),id+" opt-in state")
	var spec := Objectives.Mechanics.boss_spec(b.mechanics.boss,Balance.regional_boss_block_mode(b),id)
	if id=="G156":
		check(e.max_hp==660 and spec.damage==12 and spec.speed==2.25 and spec.duration==44 and not spec.has("attack_bonus"),id+" original ram tuning")
	if id=="G266":
		check(e.max_hp==1080 and spec.budget==8 and spec.interval==130 and spec.batches[0]==["slime","slime"],id+" original bramble tuning")
	return m

func force_release(m: RefCounted, phase: int = 1) -> void:
	var b: Dictionary = m.state.battle
	var e: Dictionary = b.enemies[0]
	e.boss.warning_until = b.tick
	if b.mechanics.boss.has("tactics_revision"): e.boss.skill_phase = phase
	e.boss.phase = phase
	if phase==2: e.hp = floori(e.max_hp*.25)
	m.tick()

func clock_case(base: RefCounted, id: String) -> void:
	var samples := []
	var spec := Objectives.Mechanics.boss_spec(base.state.battle.mechanics.boss,Balance.regional_boss_block_mode(base.state.battle),id)
	var first_tick: int = spec.get("first_ready",32)+spec.windup
	var second_tick: int = first_tick+spec.interval+spec.windup
	for rate in [1.0,1.5,3.0]:
		var play := clone_of(base)
		var b: Dictionary = play.state.battle
		var e: Dictionary = b.enemies[0]
		var g: Dictionary = b.guardians[0]
		var start: float = e.distance
		var rows := []
		var clock := Clock.new()
		# Hold the defender alive through two full, unmodified skill clocks;
		# don't let the spawned squad finish a test battle before the second cast.
		for frame in int(360.0/rate):
			clock.advance(.050001,rate,func():
				g.hp = play.stats(g.actor).hp
				play.tick()
				rows.append([b.tick,e.distance,e.target,e.boss.get("break_ready",false),g.hp,g.get("freeze_until",0)])
				if b.tick == first_tick or b.tick == second_tick:
					check(Plate.state(b,e)=="被拦截" and "破阵" not in Plate.telegraph(b,e),id+" real pre-release hold")
				if b.tick == second_tick+1:
					check(Plate.state(b,e)==("破阵" if id!="G050" else "被拦截"),id+" outcome on release")
				b.enemies = b.enemies.filter(func(unit):return unit.has("boss"))
				return true)
		var casts: Array = b.report.mechanics.filter(func(row):return row.kind=="boss_cast")
		check(rows.size()==360 and casts.size()>=2 and casts[0].tick==first_tick and casts[1].tick==second_tick,id+" natural release cadence")
		check(rows[0][2]==g.id and rows[first_tick][1]==start and rows[first_tick][2]==g.id,id+" first stays")
		check(rows[second_tick-1][1]==start,id+" no movement before second release")
		if id=="G050":
			check(rows.back()[1]==start and rows.back()[2]==g.id and count_event(b,"boss_breakthrough")==0,id+" never pierces")
		else:
			check(rows[first_tick][3] and not rows[second_tick][3],id+" one contact per cast")
			check(rows[second_tick][2]==-1 and rows[second_tick][1]>start,id+" second passes")
			check(count_event(b,"boss_intercepted")==1 and count_event(b,"boss_breakthrough")==1,id+" real pair")
		samples.append([rows,b.report.mechanics.duplicate(true)])
	check(samples[0]==samples[1] and samples[1]==samples[2],id+" 1/1.5/3x identical")
	evidence[id] = {"clock":[samples[0][0][first_tick],samples[0][0][second_tick]],"events":samples[0][1]}

func no_mouth(base: RefCounted,id: String) -> void:
	var both := []
	for legacy in [true,false]:
		var play := clone_of(base)
		var b: Dictionary = play.state.battle
		var e: Dictionary = b.enemies[0]
		b.guardians.clear()
		if legacy:
			if id in TRIALS: b.balance_snapshot.erase(KEY)
			else: b.balance_snapshot[KEY] = Balance.REGIONAL_BOSS_BLOCK
			for key in ["break_ready","piercing","passed_pads"]: e.boss.erase(key)
		var rows := []
		for i in 220:
			if b.phase!="battle": break
			play.tick()
			rows.append([e.distance,e.hp,e.target,e.boss.active_until,e.boss.summoned])
		check(count_event(b,"boss_cast")>0 and count_event(b,"boss_breakthrough")==0,id+" no empty breakthrough")
		both.append([rows,b.report.mechanics.duplicate(true)])
	check(both[0]==both[1],id+" no blocker: skills, movement and order unchanged")

func contact_and_resume(base: RefCounted,id: String) -> void:
	var m := clone_of(base)
	var b: Dictionary = m.state.battle
	var e: Dictionary = b.enemies[0]
	var a: Dictionary = b.guardians[0]
	var start: float = e.distance
	var hp: int = a.hp
	if id=="G250":
		e.boss.warning_until=b.tick
		check(Ram.forecast(m,b,e).size()==1,id+" first forecast stops")
	force_release(m)
	check(e.boss.break_ready and e.target==a.id and e.distance==start,id+" real first stop")
	if id not in ["G156","G250"]: check(a.hp==hp,id+" no fake first damage")
	var saved := checkpoint(m,id+"-primed")
	if saved.is_empty(): return
	m.state=saved
	b=m.state.battle
	e=b.enemies[0]
	a=b.guardians[0]
	hp=a.hp
	var rear: Dictionary = b.guardians[1]
	var rear_hp: int = rear.hp
	var start_ready: bool = e.boss.break_ready
	if id=="G250":
		e.boss.warning_until=b.tick
		var forecast := Ram.forecast(m,b,e)
		check(forecast.size()>1 and Plate.state(b,e)=="被拦截",id+" future path is not a fake breach")
	force_release(m,2)
	var advance: float = m.combat.speed(e)*m.STEP
	check(start_ready and not e.boss.break_ready and e.target==-1 and not e.boss.passed_pads.is_empty(),id+" loaded count, phase change, release")
	check(is_equal_approx(e.distance-start,advance) and Plate.state(b,e)=="破阵",id+" normal step not a teleport")
	if id=="G250":
		check(hp-a.hp==Balance.damage(21,m.stats("bigmouth").physical_resist_pct) and a.freeze_until==23,id+" one real frost hit")
	elif id=="G156":
		check(hp-a.hp==Balance.damage(12,m.stats("bigmouth").physical_resist_pct) and e.boss.active_until==45,id+" original charge damage and duration")
	elif id=="G200":
		check(hp-a.hp==Balance.damage(17,m.stats("bigmouth").get("arcane_resist_pct",0)) and count_event(b,"boss_shell_burst")==1,id+" one unmodified shell burst")
	else:
		check(hp==a.hp and e.boss.summoned==5 and count_event(b,"boss_summon")==5,id+" original squad batches, no extra damage")
	b.enemies=b.enemies.filter(func(unit):return unit.has("boss"))
	var crossing := checkpoint(m,id+"-passing")
	if crossing.is_empty(): return
	m.state=crossing
	b=m.state.battle
	e=b.enemies[0]
	a=b.guardians[0]
	rear=b.guardians[1]
	hp=a.hp
	e.control_until=b.tick+2
	var held: float = e.distance
	m.tick()
	check(e.distance==held and e.target==-1,id+" control honored mid-crossing")
	for i in 750:
		m.tick()
		b.enemies = b.enemies.filter(func(unit):return unit.has("boss"))
		if e.target>=0 or b.phase!="battle": break
	check(e.target==rear.id and rear.hp<=rear_hp and a.hp==hp,id+" caught on independent back line")
	check(count_event(b,"boss_breakthrough")==1 and e.boss.passed_pads.is_empty(),id+" no replay or stale front lock")
	evidence[id]["rear"]=[e.target,rear.id,b.tick]

func contacts(base: RefCounted,id: String) -> void:
	for cause in ["full","empty","control","freeze","push","swap"]:
		var play := clone_of(base)
		var b: Dictionary=play.state.battle
		var e: Dictionary=b.enemies[0]
		var g: Dictionary=b.guardians[0]
		force_release(play)
		b.enemies=[e]
		var before: int=g.hp
		var occupant: Dictionary={}
		match cause:
			"control": e.control_until=b.tick+6
			"freeze": e.freeze_until=b.tick+6
			"push": e.push_at=b.tick; e.push_distance=15.0
			"full":
				e.target=-1
				occupant=spawn(play,"slime",e.lane,e.distance)
				occupant.target=g.id
			"empty": b.guardians.clear()
			"swap":
				var swapped: Dictionary=b.guardians[1]
				e.distance=nearest(play,swapped.pad,e.lane).x
		force_release(play,2)
		if cause=="swap":
			var log_rows: Array=b.report.mechanics.filter(func(row):return row.kind=="boss_breakthrough")
			check(log_rows.size()==1 and log_rows[0].guard==b.guardians[1].id and not e.boss.break_ready and g.hp==before,id+" guard swap keeps count")
			continue
		check(count_event(b,"boss_breakthrough")==0 and e.boss.break_ready,id+" no second contact: "+cause)
		if cause=="full":
			check(occupant.target==g.id and e.target==-1,id+" preserves occupant")
		if cause in ["control","freeze","push"]:
			check(count_event(b,"boss_shell_burst")==0 and count_event(b,"boss_frost_hit")==0,id+" no control hit: "+cause)
	if id not in ["G150","G266","G300"]: return
	var m:=clone_of(base)
	var battle: Dictionary=m.state.battle
	var unit: Dictionary=battle.enemies[0]
	var rule:=Objectives.Mechanics.boss_spec(battle.mechanics.boss)
	unit.boss.summoned=rule.budget
	unit.boss.ready=0
	m.tick()
	check(unit.boss.warning_until==rule.windup and ("踏根" if id=="G300" else "拨篱") in Plate.telegraph(battle,unit),id+" genuine fallback timer, no fake summon")
	var held:=clone_of(m)
	held.state.battle.guardians.clear()
	held.tick()
	check(held.state.battle.enemies[0].boss.warning_until==-1 and not held.state.battle.enemies[0].boss.break_ready,id+" no target cancels contact-only windup")
	var stopped:=clone_of(m)
	stopped.state.battle.enemies[0].control_until=18
	stopped.tick()
	check(Plate.state(stopped.state.battle,stopped.state.battle.enemies[0])=="被打断" and not stopped.state.battle.enemies[0].boss.break_ready,id+" control cancels contact-only windup")
	for step in range(rule.windup*2+rule.interval):
		battle.guardians[0].hp=m.stats("bigmouth").hp
		m.tick()
	check(unit.boss.summoned==rule.budget and count_event(battle,"boss_summon")==0 and count_event(battle,"boss_intercepted")==1 and count_event(battle,"boss_breakthrough")==1,id+" two pressure casts after budget spent")

func versions_live(id: String) -> void:
	var m:=Model.new()
	for prior in m.campaign.predecessors(id):
		if prior not in m.state.profile.cleared:
			m.state.profile.cleared.append(prior)
			m.unlock_clear(prior)
	check(m.start_mission(false,id),id+" regular campaign entry")
	var b: Dictionary=m.state.battle
	check(b.balance_snapshot.get(KEY)==Balance.REGIONAL_BREAKTHROUGH,id+" new snapshot")
	b.balance_snapshot[KEY]=Balance.REGIONAL_BOSS_BLOCK
	if id in TRIALS:
		check(not BalanceSave.validate(m,b).is_empty(),id+" impossible old revision rejected")
		b.balance_snapshot.erase(KEY)
	check(m.place("bigmouth",0) and m.start_wave(),id+" legacy wave launch")
	b.hp=0
	m.tick()
	var disk:=checkpoint(m,id+"-legacy")
	if not disk.is_empty(): m.state=disk
	check(m.retry_wave() and Balance.regional_boss_block_mode(m.state.battle)==MODES.get(id,""),id+" wave retry keeps previous rules")
	check(m.restart_campaign() and Balance.regional_boss_block_mode(m.state.battle)=="breakthrough",id+" whole-level restart upgrades")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	for id in MODES.keys()+TRIALS:
		var m:=setup(id)
		var tips := {"G100":"长颈哨兵", "G156":"冲锋预警", "G266":"召唤预警"}
		if tips.has(id):
			var note: String = m.level().mechanics.briefing
			var visible := Objectives.Mechanics.player_briefing(note)
			check(tips[id] in visible and "复核" not in visible, id+" actionable boss hint")
			check(visible == preload("res://scripts/garden_guard/s7_campaign_discovery.gd").public_note(note), id+" preview matches deployment")
		if m.state.battle.guardians.size()<2: continue
		clock_case(m,id)
		if id not in NEW: continue
		no_mouth(m,id)
		contact_and_resume(m,id)
		contacts(m,id)
		versions_live(id)
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"evidence":evidence},"  "))
	out.close()
	print("REGIONAL BREAKTHROUGH ",assertions,": ",failures)
	quit(int(not failures.is_empty()))
