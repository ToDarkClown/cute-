extends "res://tests/s5_balance_v2_test.gd"
const Clock=preload("res://scripts/garden_guard/battle_clock.gd")

func nearest(m: RefCounted,g: Dictionary,lane: int = 0) -> float:
	var best=INF;var result=0.0
	for distance in range(0,int(m.path_length(lane)),2):
		var delta=m.pad_position(g.pad).distance_to(m.enemy_position({"lane":lane,"distance":distance}))
		if delta<best:best=delta;result=distance
	return result

func adjacent_pad(m: RefCounted,pad: int) -> int:
	var selected=-1;var distance=INF
	for i in range(m.map_data().pads.size()):
		if i==pad or m.state.battle.guardians.any(func(g):return g.pad==i):continue
		var delta=m.pad_position(i).distance_to(m.pad_position(pad))
		if delta<distance:selected=i;distance=delta
	return selected

func run() -> void:
	# Longneck's fourth shot is one resistible hit, and survives wave boundaries.
	var m=fresh();var g=guard(m,"longneck");sandbox(m);var b=m.state.battle
	var target=unit(m,"herb_snail",nearest(m,g));var hits=[]
	for tick in range(55):
		m.tick()
		for event in m.events:
			if event.kind=="hit" and event.get("from")==g.id:hits.append(event.amount)
	check(hits==[8,8,8,12] and g.attack_count==4,"longneck actual four-shot sequence")
	var attacks=g.attack_count;var old_hp=g.hp-3;g.hp=old_hp
	b.phase="battle";m.finish_wave()
	check(g.attack_count==attacks and g.hp==old_hp,"wave end preserves injury and attack count")
	# Swaps and withdrawals cannot reset injuries/counters for free.
	while b.phase=="reward":m.choose_upgrade(b.candidates[0],b.reward_queue[0].source)
	var second=guard(m,"healer",adjacent_pad(m,g.pad));var first_pad=g.pad;var second_pad=second.pad;var food=b.food
	check(m.swap_guardian(g.id,second.pad) and g.pad==second_pad and second.pad==first_pad,"swap occupied pads atomically")
	check(g.hp==old_hp and g.attack_count==attacks and b.food==food,"swap preserves HP/count/food")
	var paid=g.paid;check(m.recall(g.id) and b.food==food+paid-1,"post-battle withdrawal charges one grain")
	# Primary target cannot be displaced by lower-ID secondary targets.
	m=fresh();g=guard(m,"mushroom");sandbox(m);b=m.state.battle
	var distance=nearest(m,g)
	for i in range(5):unit(m,"slime",distance+i*3)
	m.combat.rebuild_values();var shots=[];m.combat.guardians(shots,[])
	check(shots.size()==4 and shots[0].primary and shots[0].to==b.enemies[-1].id,"splash retains chosen primary")
	check(shots.map(func(s):return s.amount)==[10,7,7,7],"primary and secondary damage differ")
	for shot in shots:m.combat.apply_attack(shot,{})
	check(b.report.damage==31,"splash settles actual total31")
	# Fog takes the strongest modifier, caps elites and limits the aura targets.
	m=fresh();g=guard(m,"fog");sandbox(m);b=m.state.battle;distance=nearest(m,g)
	for i in range(8):unit(m,"shell_slime",distance+i,0,i==7)
	m.combat.rebuild_values();m.combat.fog_fields();m.combat.move_enemies()
	check(b.enemies.filter(func(e):return e.s5_slows.size()>0).size()==6,"aura at most six targets")
	check(b.enemies.filter(func(e):return e.slow==.4).size()<=4,"pulse at most four targets")
	var elite=b.enemies[-1];elite.s5_slows.append({"slow":.5,"until":40});elite.trap_slow=.35;elite.trap_until=40
	m.combat.move_enemies();check(is_equal_approx(elite.slow,.35),"elite slow cap35, not additive")
	check(g.skill_in==160,"fog skill has independent cooldown")
	# Tide only pushes eligible same-lane, unblocked targets on the next step.
	for form in ["","deepseek_fan","deepseek_pool"]:
		m=fresh();g=guard(m,"deepseek");b=m.state.battle;b.form=form;sandbox(m);distance=nearest(m,g)
		check(m.stats("deepseek").push==(0 if form=="deepseek_pool" else 32 if form=="deepseek_fan" else 48),"displayed push matches resolver "+form)
		for i in range(6):unit(m,"shell_slime",distance+i*2)
		m.tick();var pushed=b.enemies.filter(func(e):return e.push_at==1)
		check(pushed.size()==(0 if form=="deepseek_pool" else 5 if form=="deepseek_fan" else 3),"tide target cap "+form)
		check(g.skill_in==140,"tide seven-second cooldown "+form)
		if form!="deepseek_pool":
			var positions=pushed.map(func(e):return e.distance);m.tick()
			for i in range(pushed.size()):check(is_equal_approx(pushed[i].distance,maxf(0,positions[i]-(32 if form=="deepseek_fan" else 48))),"push transaction next step")
		else:check(b.zones.size()==1 and b.zones[0].radius==88 and b.zones[0].until==60,"pool replaces push")
	# Snail has a visible one-second telegraph, excludes itself/other lanes and
	# repeats on a four-second cycle rather than cooldown+telegraph (five seconds).
	m=fresh();g=guard(m,"longneck");sandbox(m);b=m.state.battle
	var snail=unit(m,"herb_snail",10);var ally=unit(m,"shell_slime",30);ally.hp-=20
	var other=unit(m,"shell_slime",30,1);other.hp-=20
	var before=ally.hp
	for tick in range(80):
		var heals=[];m.combat.snails(heals);m.combat.settle_heals(heals);b.tick+=1
		if tick==59:check(snail.heal_warning==20 and ally.hp==before,"snail telegraphs before heal")
	check(ally.hp==before+5 and other.hp==other.max_hp-20,"snail heals same lane only")
	for tick in range(80):
		var heals=[];m.combat.snails(heals);m.combat.settle_heals(heals);b.tick+=1
	check(ally.hp==before+10,"snail exact four-second repeat")
	# Burrow warning is interruptible by blocking; emergence is targetable.
	var mole=unit(m,"burrow_mole",m.path_length(0)*.35)
	check(m.combat.move_mole(mole) and mole.burrow_state=="warning","mole warning")
	for tick in range(20):m.combat.move_mole(mole)
	check(not m.targetable(mole) and mole.burrow_state=="underground","underground untargetable")
	var underground=0
	while mole.burrow_state=="underground" and underground<1000:m.combat.move_mole(mole);underground+=1
	check(mole.burrow_state=="emerging" and m.targetable(mole) and is_equal_approx(mole.distance,m.path_length(0)*.6),"mole exact emergence point")
	for tick in range(20):m.combat.move_mole(mole)
	check(mole.burrow_state=="ground" and mole.burrow_done,"mole only burrows once")
	# Enemy waits a full attack interval on first contact.
	m=fresh();g=guard(m,"bigmouth");sandbox(m);b=m.state.battle;distance=nearest(m,g)
	var enemy=unit(m,"slime",distance);before=g.hp
	for tick in range(26):m.tick()
	check(g.hp==before,"no instant contact hit")
	m.tick();check(g.hp==before-3,"first swing at26 ticks after15percent resist")
	# Emergency healing uses the lowest HP ratio and has its own cooldown.
	m=fresh();g=guard(m,"healer");var tank=guard(m,"bigmouth",adjacent_pad(m,g.pad));tank.hp=20;sandbox(m);b=m.state.battle
	unit(m,"slime",0,1);m.tick()
	check(tank.hp==28 and g.triage_in==100,"triage adds3 to heal5")
	validate(m,"skill clocks save")
	# Bell needs a formation; only normal attack/heal intervals benefit.
	m=fresh();g=guard(m,"bell",6);var ranged=guard(m,"longneck",4);sandbox(m);b=m.state.battle
	m.combat.rebuild_values();m.combat.bells()
	check(g.cooldown==0 and ranged.buff_until==0,"single ally does not consume tempo")
	b.phase="prep";var splash=guard(m,"mushroom",11);var medic=guard(m,"healer",10);b.phase="battle"
	m.combat.rebuild_values();m.combat.bells()
	check(g.cooldown==60 and ranged.buff_until==60 and splash.buff_until==60 and medic.buff_until==60,"tempo affects three eligible partners for three seconds")
	check(m.effective_interval(ranged)==14 and ranged.skill_in==0,"tempo changes ordinary interval only")
	b.form="bell_resonance";g.cooldown=0
	for other_guard in [ranged,splash,medic]:other_guard.buff_until=0
	m.combat.rebuild_values();m.combat.bells()
	check([ranged,splash,medic].filter(func(f):return f.buff_until==40 and is_equal_approx(f.buff_multiplier,.7)).size()==2,"resonance two targets for two seconds")
	b.form="bell_calm";g.cooldown=0
	for other_guard in [ranged,splash,medic]:other_guard.buff_until=0
	m.combat.rebuild_values();m.combat.grant_shield(ranged,7,"seal");m.combat.bells()
	check(g.cooldown==80 and ranged.shield==10 and splash.shield==4 and medic.shield==4,"calm grants4 shield with four-second interval and total10 cap")
	check(ranged.buff_until==0 and splash.buff_until==0 and medic.buff_until==0,"calm replaces acceleration")
	validate(m,"bell forms and shield pools save")
	# Preparation benefits must survive the parent's wave initialization.
	m=fresh();g=guard(m,"longneck");b=m.state.battle
	b.tree=["harvest_shield"];m.state.profile.tree=m.Progress.NODES.keys();b.upgrades=["harvest_guard"]
	check(m.mature(0),"initial harvest fixture is ripe");m.farm(0)
	check(g.shield==2 and g.harvest_recovery==10,"harvest grants pending shield and recovery")
	m.farm(0);check(g.harvest_recovery==10,"sowing does not stack harvest recovery")
	var awarded=b.report.shield_granted;sandbox(m)
	check(g.shield==2 and g.shield_pools.harvest.until==120 and b.report.shield_granted==awarded,"opening preserves harvest shield without duplicate award")
	validate(m,"pending preparation effects save")
	unit(m,"shell_slime",nearest(m,g));m.tick()
	check(g.cooldown==8 and g.harvest_recovery==0,"first real shot consumes ten ticks of pending recovery")
	m.combat.rebuild_values();check(m.combat.recovery_interval(g,18)==18,"recovery is consumed only once")
	g.harvest_recovery=10
	var recovered=Model.new();recovered.state=recovered.migrate(Model.normalize(JSON.parse_string(JSON.stringify(m.state))))
	check(recovered.state.battle.guardians[0].harvest_recovery==10,"pending recovery survives save roundtrip")
	b.tick=120;m.combat.expire_shield(g);check(g.shield==0,"harvest shield expires after six battle seconds")
	# Brace resolves after resistance; a shielded hit cannot trigger counter.
	m=fresh();g=guard(m,"bigmouth");g.hp=40;sandbox(m);b=m.state.battle;enemy=unit(m,"shell_slime",nearest(m,g))
	m.combat.rebuild_values();m.combat.block_enemies();m.combat.guardians([],[])
	check(g.skill_in==160 and g.brace_until==40,"injured blocking tank braces immediately")
	m.combat.apply_attack(m.combat.action(enemy.id,g.id,10,enemy.actor,"enemy"),{})
	check(g.hp==34,"brace30 percent follows15 percent resistance with integer rounding")
	b.form="bigmouth_counter";g.brace_until=0;g.counter_until=0;m.combat.grant_shield(g,10,"seal")
	m.combat.apply_attack(m.combat.action(enemy.id,g.id,4,enemy.actor,"enemy"),{})
	check(b.followups.is_empty(),"fully absorbed hit cannot trigger counter")
	m.combat.apply_attack(m.combat.action(enemy.id,g.id,20,enemy.actor,"enemy"),{})
	m.combat.apply_attack(m.combat.action(enemy.id,g.id,4,enemy.actor,"enemy"),{})
	check(b.followups.size()==1 and b.followups[0].at_tick==1,"counter confirms once and settles next step")
	b.tick=1;shots=[];m.combat.process_followups(shots)
	check(shots.size()==1 and shots[0].amount==5 and shots[0].kind=="counter","counter uses independent five-physical hit")
	# Actual heal/shield commands use the v2 scale; armor is evaluated once.
	m=fresh();g=guard(m,"longneck");sandbox(m);b=m.state.battle;enemy=unit(m,"shell_slime",100)
	before=enemy.hp;b.food=1;var charges=b.commands_left
	check(not m.use_tool("whistle_focus",Vector2.ZERO,enemy.id) and enemy.hp==before and b.food==1 and b.commands_left==charges,"unaffordable cast changes neither resources nor target")
	b.food=4
	check(m.use_tool("whistle_focus",Vector2.ZERO,enemy.id) and enemy.hp==before-24 and b.focus_until==b.tick+120,"whistle deals24 through60 physical resistance and focuses for six seconds")
	check(b.food==2 and b.commands_left==charges-1,"successful whistle spends two grain and one charge")
	g.hp=1;check(m.use_tool("radish_aid",Vector2.ZERO,g.id) and g.hp==33 and b.food==0,"aid heals32 HP and spends the remaining two grain")
	m=fresh();guard(m,"longneck");sandbox(m);b=m.state.battle;b.food=4;b.tools=["bean_bomb","radish_decoy"]
	for index in range(13):
		var heavy=unit(m,"shell_slime",100+index)
		heavy.hp=100
	var center: Vector2=m.enemy_position(b.enemies[0])
	check(m.use_tool("bean_bomb",center) and b.enemies.filter(func(e):return e.hp==86).size()==12,"bomb deals36 before resistance to the nearest twelve enemies")
	check(m.use_tool("radish_decoy",center) and b.enemies.filter(func(e):return e.control_until==b.tick+60).size()==6,"decoy stops six unblocked enemies for three seconds")
	check(b.food==0 and b.commands_left==0,"area skills each spend only two grain and one charge regardless of target count")
	# First shot/cooldown state stays exact at every supported speed and FPS.
	var expected={}
	for fps in [15,30,60]:
		for multiplier in [1.0,1.5,2.0,3.0]:
			m=fresh();g=guard(m,"longneck");sandbox(m);unit(m,"roller",50);var clock=Clock.new();var count=[0]
			for frame in range(5000):
				clock.advance(1.0/fps,multiplier,func():
					if count[0]>=180:return false
					m.tick();count[0]+=1;return true)
				if count[0]>=180:break
			var actual=Model.normalize(m.state.battle)
			if expected.is_empty():expected=actual
			check(actual==expected,"fixed-step identical "+str(fps)+" "+str(multiplier))
	var keys=Balance.config().talent_mapping.keys();keys.sort();var nodes=m.Progress.NODES.keys();nodes.sort()
	check(keys==nodes,"every named talent has exact mapping")
	var report={"complete":true,"assertions":assertions,"failures":failures,"method":"real skill action settlement, windups, timings, counters, partial refunds, swaps, controls, healing and 12 FPS/speed trajectories"}
	var file=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close()
	print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
