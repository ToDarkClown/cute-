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

# Current authored queues are tested independently of the mechanics fixtures.
const SHELL_ROWS := {
	"G011":[[],[[90,1,6]],[],[]],
	"G032":[[],[[55,1,9]],[],[],[[75,1,9]]],
}
var checkpoints: Dictionary={}
var traces: Dictionary={}

func nearest_free(m: RefCounted,point: Vector2) -> int:
	var best:=-1
	var gap:=INF
	for i in m.map_data().pads.size():
		if not m.placement_error("healer",i).is_empty():continue
		var delta:float=m.pad_position(i).distance_to(point)
		if delta<gap:gap=delta;best=i
	return best

func far_guard(m: RefCounted,point: Vector2) -> Dictionary:
	var slot:=-1
	var gap:=-1.0
	m.state.battle.food=100
	for i in m.map_data().pads.size():
		if not m.placement_error("bigmouth",i).is_empty():continue
		var delta:float=m.pad_position(i).distance_to(point)
		if delta>gap:gap=delta;slot=i
	check(slot>=0 and gap>Balance.SHELL_THROW_RANGE,"living offensive guard deploys outside attack probe")
	return guard(m,"bigmouth",slot) if slot>=0 else {}

func campaign_throws() -> void:
	for id in SHELL_ROWS:
		var m=fresh(id)
		var b:Dictionary=m.state.battle
		var seed:int=b.seed
		var route:Dictionary=b.route.duplicate(true)
		check(b.balance_level.waves.size()==SHELL_ROWS[id].size(),"current authored wave count "+id)
		validate(m,"new sortie "+id)
		check(m.start_mission(false,id,"",false,true),"restart new sortie "+id)
		b=m.state.battle
		check(b.seed==seed and b.route==route,"retry retains route and seed "+id)
		for i in mini(b.balance_level.waves.size(),SHELL_ROWS[id].size()):
			b.wave=i
			var planned:Array=SHELL_ROWS[id][i]
			var rows:Array=m.wave_queue().filter(func(s):return s.enemy==Balance.SHELL_THROWER)
			check(rows.map(func(s):return [s.at_tick,s.lane,s.throw_damage])==planned,"authored shell slots %s/W%d"%[id,i+1])
			if planned.is_empty() or rows.is_empty():continue
			m=fresh(id);b=m.state.battle;b.wave=i
			var entry:Vector2=m.enemy_position({"lane":planned[0][1],"distance":0})
			b.food=100
			var pad_id:=nearest_free(m,entry)
			check(pad_id>=0,"legal deployment near shell entry")
			if pad_id<0:return
			var nurse:=guard(m,"healer",pad_id)
			far_guard(m,entry)
			check(m.start_wave(),"real campaign wave begins")
			var aim:=-1
			var source:=-1
			var hit:=-1
			for tick in range(planned[0][0]+200):
				if b.phase!="battle":break
				m.tick()
				for e in b.enemies:
					if source<0 and e.actor==Balance.SHELL_THROWER:
						source=e.id
						check(tick==planned[0][0],"actual shell spawns on authored tick")
					if e.id==source and aim<0 and e.get("throw_at",-1)>=0:
						aim=tick
						check(e.throw_target==nurse.id,"fixture guard receives the real lock")
				for ev in m.events:
					if ev.kind=="s5_throw_hit" and ev.from==source and ev.to==nurse.id:
						hit=tick
						check(ev.hp_lost==planned[0][2],"real shell deducts authored raw HP from unarmored healer")
				if hit>=0:break
			check(aim>=planned[0][0] and hit==aim+34,"actual impact 24 windup + 10 flight: %s/W%d" % [id,i+1])
			traces[id+"/W"+str(i+1)]={"source":source,"aim":aim,"hit":hit}
		checkpoints["queue/"+id]=true
	for mode in ["replay","interrupt","intercept","midfield","reload"]:shell_fixture(mode)
	# Use a fresh stage that actually carries armor; G100 no longer does.
	var armored=fresh("G091");armored.state.battle.wave=4
	guard(armored,"bigmouth")
	var rows:Array=armored.wave_queue().filter(func(s):return s.enemy==Balance.SHELL_THROWER and s.get("throw_armor",0)>0)
	check(rows.size()==1 and rows[0].throw_armor==10,"authored armored shell G091/W5")
	if not rows.is_empty():
		sandbox(armored);armored.combat.spawn(rows[0])
		var e:Dictionary=armored.state.battle.enemies.back()
		check(armored.enemy_armor(e)==10,"armored shell displays actual 10% resistance")
		check(armored.combat.apply_attack(armored.combat.action(500,e.id,10,"longneck","normal"),{})==9 and armored.combat.apply_attack(armored.combat.action(500,e.id,10,"fog","normal","arcane"),{})==10,"shell armor applies only once and only to physical damage")
	checkpoints["armor"]=true

# Fork only THIS run's newly created state in memory. No fixture files, profile
# reads, or old-save migration. The stricter entire-enemy replay stays exact.
var worst_distance_drift:=0.0

func reload_fresh(m: RefCounted, _label: String) -> RefCounted:
	var copy=Model.new()
	copy.state=m.state.duplicate(true)
	return copy

func replay_difference(original: Array, restored: Array) -> String:
	if original.size()!=restored.size():return "different enemy count"
	for i in original.size():
		var a:Dictionary=original[i].duplicate(true)
		var b:Dictionary=restored[i].duplicate(true)
		var delta:float=absf(float(a.distance)-float(b.distance))
		worst_distance_drift=maxf(worst_distance_drift,delta)
		if delta!=0.0:return "id %d, distance delta %.16f" % [a.id,delta]
		a.erase("distance");b.erase("distance")
		if a!=b:return "id %d, non-position enemy state differs" % a.id
	return ""

func shell_fixture(mode: String) -> void:
	var m=fresh("G011")
	var b:Dictionary=m.state.battle
	b.wave=1;b.food=100
	var rows:Array=m.wave_queue().filter(func(s):return s.enemy==Balance.SHELL_THROWER)
	check(rows.size()==1,mode+": authored shell present")
	if rows.size()!=1:return
	var row:Dictionary=rows[0].duplicate(true)
	var lane:int=row.lane
	var entry:Vector2=m.enemy_position({"lane":lane,"distance":0})
	var slot:=nearest_free(m,entry if mode!="midfield" else m.enemy_position({"lane":lane,"distance":m.path_length(lane)*.55}))
	check(slot>=0,mode+": legal guard")
	if slot<0:return
	var g:=guard(m,"bigmouth" if mode=="intercept" else "healer",slot)
	if mode!="intercept":far_guard(m,m.pad_position(slot))
	if mode=="interrupt":check(m.equip_tools(["quiet_whistle",""]),"equip current interrupt skill in preparation")
	sandbox(m)
	var spawn_dist:=0.0
	if mode=="intercept":
		spawn_dist=nearest(m,g,lane)
		g.cooldown=260 # Prevent the tank killing this test target during its windup/flight.
	elif mode=="midfield":spawn_dist=nearest(m,g,lane)
	row.distance=spawn_dist
	m.combat.spawn(row)
	var e:Dictionary=b.enemies.back()
	check(e.actor==Balance.SHELL_THROWER and e.has("throw_target") and e.has("throw_ready"),mode+": correctly initialized shell, not a slime")
	if not e.has("throw_target") or not e.has("throw_ready"):return
	var hp:int=g.hp
	var damage:int=row.throw_damage
	var impacts:Array=[]
	var copy:RefCounted
	var moved:=false
	var first_distance:=spawn_dist
	var limit:int=163 if mode in ["reload","midfield"] else 148 if mode=="interrupt" else 41
	for tick in limit:
		m.tick()
		if copy!=null:
			copy.tick()
			var delta:=replay_difference(Model.normalize(b.enemies),Model.normalize(copy.state.battle.enemies))
			check(m.events==copy.events and delta.is_empty(),mode+" exact actions/events and replay tick "+str(tick)+": "+delta)
		if tick==0:
			check(e.throw_target==g.id and e.throw_at==24 and e.pose=="windup",mode+": real 24-tick telegraph to live guard")
			if mode=="midfield":check(e.distance>Balance.THROW_SEGMENT,"shell can acquire beyond the old entry segment")
			if mode=="intercept":check(e.target==g.id,"bigmouth holds the caster while it aims")
			if mode=="interrupt":
				check(m.use_tool("quiet_whistle",m.enemy_position(e)) and e.throw_at==Balance.THROW_INTERRUPTED and e.quiet_until>b.tick,"silence cancels the pending windup")
			if mode=="replay":validate(m,"fresh mid-windup")
		if tick==24 and mode!="interrupt":
			check(is_equal_approx(e.distance,first_distance) and e.pose=="attack" and g.hp==hp and b.seed_projectiles.size()==1,"release before impact: "+mode)
			if mode=="replay":
				validate(m,"fresh in-flight")
				copy=reload_fresh(m,mode)
		if tick==34 and mode=="interrupt":check(g.hp==hp and b.get("seed_projectiles",[]).is_empty(),"canceled projectile never hits")
		if tick==48 and mode=="reload":
			check(e.throw_ready==64 and e.throw_at==-2,"40-tick reload before second aim")
			moved=e.distance>first_distance
			validate(m,"fresh reload")
			copy=reload_fresh(m,mode)
		for ev in m.events:
			if ev.kind=="s5_throw_hit" and ev.from==e.id and ev.to==g.id:
				impacts.append(tick)
				check(ev.hp_lost==(Balance.damage(damage,m.stats(g.actor).physical_resist_pct)),"real per-hit HP "+mode)
				if mode=="intercept":check(e.target==g.id and is_equal_approx(e.distance,first_distance),"held caster hits without moving")
	if mode in ["midfield","reload"]:check(impacts==[34,98,162],mode+": three actual attacks, one per 64 ticks")
	elif mode=="interrupt":check(impacts.size()==1 and impacts[0]>34,"canceled cast cannot hit; surviving shell can fire after silence")
	else:check(impacts==[34] and g.hp<hp,mode+": exactly one landed projectile")
	if mode=="reload":check(moved,"moves between throws")
	if mode in ["reload","replay"]:
		check(copy!=null and Model.normalize(b.guardians)==Model.normalize(copy.state.battle.guardians),"replayed defender HP equals original")
	traces[mode]={"hit_ticks":impacts,"pad":slot,"lane":lane}
	checkpoints[mode]=true

func bell_pads(m: RefCounted) -> Array:
	var radius:float=m.stats("bell").radius
	for i in m.map_data().pads.size():
		var group: Array=[i]
		if not m.placement_error("bell",i).is_empty():continue
		for j in m.map_data().pads.size():
			if i!=j and m.placement_error("healer",j).is_empty() and m.pad_position(i).distance_to(m.pad_position(j))<=radius:group.append(j)
			if group.size()==4:return group
	return []

func shell_front_priority() -> void:
	for back_in_range in [false,true]:
		var m=fresh("G006")
		var b:Dictionary=m.state.battle
		b.wave=1
		var rows:Array=m.wave_queue().filter(func(s):return s.enemy==Balance.SHELL_THROWER)
		check(not rows.is_empty(),"G006 shell authored")
		if rows.is_empty():return
		var lane:int=rows[0].lane
		var entry:Vector2=m.enemy_position({"lane":lane,"distance":0})
		b.food=100
		var probe_distance:=0
		if back_in_range:
			# This current entrance has just one close pad. Find a real overlapping stretch
			# for the targeted priority case instead of labelling a 286px guard "in range".
			var found:=false
			for d in range(0,int(m.path_length(lane)),4):
				var pt:Vector2=m.enemy_position({"lane":lane,"distance":d})
				var possible:int=0
				for pad_id in m.map_data().pads.size():
					if m.placement_error("healer",pad_id).is_empty() and m.pad_position(pad_id).distance_to(pt)<=Balance.SHELL_THROW_RANGE-2:possible+=1
				if possible>=2:
					found=true;entry=pt;probe_distance=d;break
			check(found,"sampled real road with two reachable legal launch targets")
			if not found:return
		var close:=nearest_free(m,entry)
		var tank:=guard(m,"bigmouth",close)
		var nurse_slot:=-1
		var best:float=INF if back_in_range else -1.0
		for pad_id in m.map_data().pads.size():
			if not m.placement_error("healer",pad_id).is_empty():continue
			var gap:float=m.pad_position(pad_id).distance_to(entry)
			if (back_in_range and gap<best) or (not back_in_range and gap>best):best=gap;nurse_slot=pad_id
		check(nurse_slot>=0 and ((best<=Balance.SHELL_THROW_RANGE)==back_in_range),"G006 fixture proves rear is inside/outside actual radius")
		if nurse_slot<0:return
		var nurse:=guard(m,"healer",nurse_slot)
		var expected:int=nurse.id if back_in_range else tank.id
		check(m.start_wave(),"G006/W2 actual two-guard formation")
		if back_in_range:
			b.spawn_cursor=m.wave_queue().size()
			var row:Dictionary=rows[0].duplicate(true);row.distance=probe_distance
			m.combat.spawn(row)
		var src:=-1
		var aim:=-1
		var hit:=-1
		for tick in 730:
			if b.phase!="battle":break
			m.tick()
			for e in b.enemies:
				if src<0 and e.actor==Balance.SHELL_THROWER and e.get("throw_at",-1)>=0:
					src=e.id;aim=e.throw_target
			for ev in m.events:
				if ev.kind=="s5_throw_hit" and ev.from==src and ev.hp_lost>0:hit=ev.to
			if hit>=0:break
		traces["front_priority/"+str(back_in_range)]={"aim":aim,"hit":hit,"want":expected,"tank_pad":tank.pad,"nurse_pad":nurse.pad,"nurse_distance":best,"sampled_road_distance":probe_distance}
		check(aim==expected and hit==expected,"shoot front immediately if rear is out of range; prefer rear only if reachable: "+str(back_in_range))
	checkpoints["front_priority"]=true
func modern_commands() -> void:
	var m=fresh("G026")
	check(m.equip_tools(["whistle_focus","radish_aid"]),"equip cart/soup in preparation")
	var g=guard(m,"longneck")
	sandbox(m)
	var b:Dictionary=m.state.battle
	var aim:Vector2=m.enemy_position({"lane":0,"distance":92.0})
	var enemies:Array=[]
	for i in 4:enemies.append(unit(m,"shell_slime",100.0+i*16.0))
	var initial: Array=enemies.map(func(e):return e.hp)
	b.food=1
	var charges:int=b.commands_left
	check(not m.use_tool("whistle_focus",aim) and b.food==1 and b.commands_left==charges and enemies.map(func(e):return e.hp)==initial,"unaffordable cast changes no HP, grain or charge")
	b.food=4
	check(m.use_tool("whistle_focus",aim) and b.focus_id==-1,"cart hits forward on the road, without old focus flag")
	var armor:int=m.enemy_armor(enemies[0])
	for i in 4:
		var packet:int=[28,19,13,0][i]
		check(enemies[i].hp==initial[i]-(Balance.damage(packet,armor) if packet>0 else 0),"cart packets fall off, armor once, fourth enemy untouched: "+str(i))
	check(b.food==2 and b.commands_left==charges-1,"cart debited once for all targets")
	g.hp=1
	check(m.use_tool("radish_aid",m.pad_position(g.pad),g.id) and g.hp==24 and g.soup_left==3 and b.food==0 and b.commands_left==charges-2,"soup upfront heals one guard for 23; spends once")
	for k in 3:
		b.tick+=20;m.CampaignSkills.tick_effects(m.combat)
		check(g.hp==27+k*3,"soup pulse "+str(k+1)+": +3")
	m=fresh("G026");check(m.equip_tools(["bean_bomb","radish_decoy"]),"equip drum/straw")
	g=guard(m,"longneck")
	var medic=guard(m,"healer",adjacent_pad(m,g.pad))
	sandbox(m);b=m.state.battle;b.food=4
	var enemy:=unit(m,"slime",nearest(m,g))
	var before:int=enemy.hp
	var count:int=g.attack_count
	check(m.use_tool("bean_bomb",m.pad_position(g.pad)) and enemy.hp<before and g.drum_until==b.tick+90 and not medic.has("drum_until") and count==g.attack_count,"drum boosts eligible guard and fires one free shot without advancing power counter")
	var p:=Vector2.ZERO
	for y in range(110,480,12):
		for x in range(215,720,12):
			var candidate:=Vector2(x,y)
			if not m.tool_preview("radish_decoy",candidate).is_empty():p=candidate;break
		if p!=Vector2.ZERO:break
	check(p!=Vector2.ZERO,"legal straw site exists")
	if p!=Vector2.ZERO:
		var lane:Dictionary=m.CampaignSkills.lane_at(m,p)
		var target:=unit(m,"slime",lane.distance,lane.lane)
		var old:int=target.hp
		check(m.use_tool("radish_decoy",p) and b.skill_straw.lane==lane.lane and b.skill_straw.until==b.tick+146 and target.hp<old,"straw fires on its selected road and persists for its timed life")
		check(b.food==0 and b.commands_left==0 and b.guardians.size()==2,"drum/straw each spend one charge, two food, no permanent guard slot")
	checkpoints["modern_commands"]=true

func bell_formation() -> void:
	# Bell needs a formation; only normal attack/heal intervals benefit.
	var m=fresh("G032");m.state.battle.food=100;var cluster:=bell_pads(m);check(cluster.size()==4,"valid four-pad bell formation");
	if cluster.size()!=4:return
	var g=guard(m,"bell",cluster[0]);var ranged=guard(m,"longneck",cluster[1]);sandbox(m);var b=m.state.battle
	m.combat.rebuild_values();m.combat.bells()
	check(g.cooldown==0 and ranged.buff_until==0,"single ally does not consume tempo")
	b.phase="prep";var splash=guard(m,"mushroom",cluster[2]);var medic=guard(m,"healer",cluster[3]);b.phase="battle"
	m.combat.rebuild_values();m.combat.bells()
	check(g.cooldown==60 and ranged.buff_until==60 and splash.buff_until==60 and medic.buff_until==60,"tempo affects three eligible partners for three seconds")
	check(m.effective_interval(ranged)==roundi(22*.8) and ranged.skill_in==0,"tempo changes ordinary interval only")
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
	checkpoints["bell"]=true

func run() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():quit(2);return
	campaign_throws()
	shell_front_priority()
	# Longneck's fourth shot is one resistible hit, and survives wave boundaries.
	var m=fresh();var g=guard(m,"longneck");sandbox(m);var b=m.state.battle
	var target=unit(m,"herb_snail",nearest(m,g));var hits=[]
	for tick in range(67):
		m.tick()
		for event in m.events:
			if event.kind=="hit" and event.get("from")==g.id:hits.append(event.amount)
	check(hits==[8,8,8,11] and g.attack_count==4,"longneck actual four-shot sequence")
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
	check(shots.map(func(s):return s.amount)==[8,6,6,6],"primary and secondary damage differ")
	for shot in shots:m.combat.apply_attack(shot,{})
	check(b.report.damage==26,"splash settles primary 8 plus three 6-damage packets")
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
	m=fresh("G006");g=guard(m,"longneck");sandbox(m);b=m.state.battle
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
	# No new dive at an arbitrary fraction. A pre-update save already
	# playing that old warning can still finish the original burrow.
	var mole=unit(m,"burrow_mole",m.path_length(0)*.35)
	check(not m.combat.move_mole(mole) and mole.burrow_state=="ground","no fixed trigger without a blocker")
	mole.burrow_state="warning"
	mole.stage_ticks=20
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
	unit(m,"slime",0,0);g.hp=1;m.tick()
	check(tank.hp==29 and g.hp==1 and g.triage_in==100,"triage adds three to the six-point heal")
	validate(m,"skill clocks save")
	bell_formation()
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
	check(g.cooldown==12 and g.harvest_recovery==0,"first real shot consumes ten ticks of pending recovery")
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
	modern_commands()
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
	check(checkpoints.size()==11,"all eleven independent sections reached their final assertion")
	var report={"complete":checkpoints.size()==11,"sections":checkpoints,"max_fresh_replay_distance_drift_px":worst_distance_drift,"traces":traces,"assertions":assertions,"failures":failures,"method":"real skill action settlement, windups, timings, counters, partial refunds, swaps, controls, healing and 12 FPS/speed trajectories"}
	var file=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close()
	print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
