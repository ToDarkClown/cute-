extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Frozen=preload("res://scripts/garden_guard/s2_frozen/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
var assertions=0
var failures: Array=[]
func check(value: bool, text: String) -> void:
	assertions+=1
	if not value:failures.append(text);push_error(text)
func _initialize() -> void:call_deferred("run")
func ready_model(level_id: String="L01") -> RefCounted:
	var m=Model.new()
	for l in m.data.levels:
		m.state.profile.cleared.append(l.id);m.unlock_clear(l.id)
	m.start_mission(false,level_id);m.state.battle.food=100
	return m
func visitor(m: RefCounted, id: int, distance: float, lane: int=0, actor: String="shell_slime") -> Dictionary:
	var b=m.state.battle
	return {"id":id,"actor":actor,"lane":lane,"distance":distance,"hp":int(ceil(m.definition(actor,false).hp*b.hp_multiplier)),"cooldown":0,"target":-1,"pose":"move","pose_until":0,"free_ticks":0,"charged":false,"slow":0.0,"trap_slow":0.0,"trap_until":0}
func no_spawns(m: RefCounted) -> void:
	m.start_wave();m.state.battle.spawn_cursor=m.level().waves[m.state.battle.wave].spawns.size()
func stable(value: Variant) -> String:return JSON.stringify(Model.normalize(value),"",true,true)
func write(path: String, value: Variant) -> void:
	var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify(value,"",true,true));f.close()
func run() -> void:
	var m=Model.new();var store=Store.new()
	check(store.valid(m.state),"schema3 fresh validates")
	check(m.data.guardians.size()==6 and m.data.levels.size()==12 and m.data.upgrades.size()==16,"complete S3 content")
	var waves=0
	for l in m.data.levels:waves+=l.waves.size()
	check(waves==57,"57 waves including 12 challenge waves")
	for pair in [["L01",6,4],["L04",8,5],["L07",10,5],["C03",10,4]]:
		m=ready_model(pair[0]);check(m.map_data().pads.size()==pair[1] and m.team_cap()==pair[2],"pads and cap "+pair[0])
		for i in range(pair[2]):check(m.place("bigmouth",i),"duplicate guardian legal within cap")
		check(not m.place("bigmouth",pair[2]),"cap rejects extra recruit")
		m.state.battle.guardians[0].hp=0
		check(not m.place("healer",pair[2]),"retreated guardian retains slot")
		check(m.recall(m.state.battle.guardians[0].id) and m.place("healer",pair[2]),"recall releases slot")
	# S3 unlocks are independent and never pay another first-clear reward.
	m=Model.new();m.state.profile.cleared=["L02","L04"];var supply=m.state.profile.supply
	m.grant_s3();m.grant_s3()
	check(m.state.profile.s3_events.size()==2 and "mushroom" in m.state.profile.unlocked and "bell" in m.state.profile.unlocked and m.state.profile.supply==supply,"unlock backfill once without income")
	m=ready_model();m.place("bell",0);check(not m.can_start(),"bell alone cannot start")
	m.equip_facility(0,"pod_trap");check(not m.can_start(),"bell and pod cannot start")
	# Atomic facilities, replacement failure, exact refund, wave ownership.
	m=ready_model();var b=m.state.battle;b.food=3
	check(m.equip_facility(0,"root_trap") and b.food==1,"root purchase exactly once")
	check(not m.equip_facility(0,"root_trap") and b.food==1,"same facility no repeated payment")
	check(m.equip_facility(0,"pod_trap") and b.food==0,"replacement uses old refund atomically")
	check(not m.equip_facility(1,"root_trap") and b.facilities[0].facility_id=="pod_trap","failed transaction preserves installed pod")
	check(m.equip_facility(0,"") and b.food==3 and not m.equip_facility(0,""),"full refund cannot repeat")
	# Independent armor per AoE target; nearby secondary may lie outside throw radius.
	m=ready_model();m.place("mushroom",3);b=m.state.battle;no_spawns(m)
	b.enemies=[visitor(m,2,560),visitor(m,3,510)];b.next_id=4
	check(m.enemy_position(b.enemies[1]).distance_to(m.pad_position(3))>240,"secondary starts outside attacker range")
	m.tick();check(b.enemies[0].hp==21 and b.enemies[1].hp==21,"splash hits primary and outside-range secondary once with armor")
	check(b.guardians[0].pose_until==15,"six-frame attack retained for 15 ticks")
	var hits=0
	for e in m.events:
		if e.kind=="hit":hits+=1
	check(hits==2,"two victims have exactly two confirmed hit events")
	# Capped selection and ID tiebreak are deterministic under array reordering.
	var a=ready_model();a.place("mushroom",3);no_spawns(a);a.state.battle.enemies=[]
	for i in range(2,8):a.state.battle.enemies.append(visitor(a,i,560))
	a.state.battle.next_id=8
	var c=Model.new();c.state=a.state.duplicate(true);c.state.battle.enemies.reverse();a.tick();c.tick()
	var hit_ids: Array=[];var reverse_ids: Array=[]
	for e in a.events:
		if e.kind=="hit":hit_ids.append(e.to)
	for e in c.events:
		if e.kind=="hit":reverse_ids.append(e.to)
	check(hit_ids==[2,3,4,5] and hit_ids==reverse_ids,"splash limit includes primary and stable nearest IDs")
	# Bell pulse first tick, no stacking or cooldown reset, one rounding after products.
	m=ready_model();m.place("longneck",2);m.place("bell",3);m.place("bell",0);b=m.state.battle;no_spawns(m)
	b.enemies=[visitor(m,4,780)];b.next_id=5;b.guardians[0].cooldown=10
	m.tick();check(b.guardians[0].cooldown==9,"pulse does not reset running attack cooldown")
	check(b.guardians[0].buff_until==60 and is_equal_approx(b.guardians[0].buff_multiplier,.8),"overlapping bells take .8 and latest expiry")
	b.upgrades=["quick_leaf"];check(m.effective_interval(b.guardians[0])==16,"22*.9*.8 rounds once to 16")
	b.tick=60;check(m.effective_interval(b.guardians[0])==20,"buff expires at exclusive tick60")
	b.guardians[1].cooldown=0;b.guardians[2].cooldown=0;m.pulse_bells()
	check(m.effective_interval(b.guardians[0])==16 and b.guardians[0].buff_until==120,"same-tick pulse refresh has no gap")
	b.guardians[1].hp=0;b.guardians[2].hp=0;b.tick=119
	check(m.effective_interval(b.guardians[0])==16,"emitted buff survives bell retreat")
	b.tick=120;check(m.effective_interval(b.guardians[0])==20,"retreated bell cannot extend buff")
	# Bell selects direct attackers only, nearest distance then stable ID.
	m=ready_model("L04");b=m.state.battle
	for pair in [["bell",3],["longneck",1],["healer",2],["longneck",4],["bigmouth",6]]:m.place(pair[0],pair[1])
	no_spawns(m);m.pulse_bells();var buffed: Array=[]
	for g in b.guardians:
		if g.buff_until>0:buffed.append(g.actor)
	check(not "bell" in buffed and not "healer" in buffed,"only direct attackers receive bell benefit")
	# Root timing: detection happens after movement, active for t+1 through t+60.
	m=ready_model();m.place("longneck",3);m.equip_facility(0,"root_trap");b=m.state.battle;no_spawns(m)
	b.enemies=[visitor(m,2,m.path_length(0)*.6),visitor(m,3,m.path_length(0)*.6+1)];b.next_id=4;b.guardians[0].cooldown=999
	var start=b.enemies[0].distance;m.tick()
	check(b.facilities[0].state=="used" and b.enemies[0].trap_until==61,"root commits used and exclusive expiry61")
	check(is_equal_approx(b.enemies[0].distance-start,m.definition("shell_slime",false).speed*.05),"root does not retroactively alter trigger-tick movement")
	start=b.enemies[0].distance;m.tick()
	check(is_equal_approx(b.enemies[0].distance-start,m.definition("shell_slime",false).speed*.65*.05),"root affects next movement tick")
	check(not m.equip_facility(0,"") and store.valid(m.state),"used root cannot refund and serializes")
	var trigger=b.facilities[0].trigger_event
	for i in range(59):m.tick()
	check(b.tick==61 and b.facilities[0].trigger_event==trigger,"root duration advances without repeat trigger")
	start=b.enemies[0].distance;m.tick()
	check(is_equal_approx(b.enemies[0].distance-start,m.definition("shell_slime",false).speed*.05),"root expired at tick61")
	# Pod and mushroom in one step independently subtract armor before summing.
	m=ready_model();m.place("mushroom",2);m.equip_facility(0,"pod_trap");b=m.state.battle;no_spawns(m)
	b.enemies=[visitor(m,2,m.path_length(0)*.6)];b.next_id=3;m.tick()
	check(b.enemies[0].hp==14,"pod7 plus mushroom3 against armor1 are separate")
	var hp=b.enemies[0].hp;m.tick();check(b.enemies[0].hp==hp,"used pod cannot deal second damage")
	# Successful wave consumes even an untriggered facility, with no repeated growth.
	var clean=ready_model();clean.place("longneck",2);clean.equip_facility(1,"pod_trap");clean.start_wave();clean.finish_wave()
	check(clean.state.battle.facilities.is_empty() and clean.state.battle.wave==1,"unused facility consumed on success")
	clean.finish_wave();check(clean.state.battle.wave==1,"wave cannot settle twice")
	# Root and fog take the strongest source, retaining the existing 50% ceiling.
	clean=ready_model();clean.place("fog",2);clean.place("longneck",3);clean.equip_facility(0,"root_trap");no_spawns(clean)
	clean.state.battle.enemies=[visitor(clean,3,clean.path_length(0)*.6)];clean.state.battle.next_id=4
	for g in clean.state.battle.guardians:g.cooldown=999
	clean.tick();clean.tick();check(is_equal_approx(clean.state.battle.enemies[0].slow,.35),"root and fog do not add")
	clean.state.battle.upgrades=["thick_fog"];clean.tick();check(is_equal_approx(clean.state.battle.enemies[0].slow,.4),"upgraded fog supersedes root")
	# Persist and resume across facility, pulse and pending result boundaries.
	store=Store.new();store.folder="user://s3_atomic"
	check(store.save(m.state),"S3 facility state disk save")
	var loaded=store.load_state();check(loaded!=null and stable(loaded.battle)==stable(m.state.battle),"S3 exact combat roundtrip")
	a=Model.new();a.state=m.state.duplicate(true);c=Model.new();c.state=loaded
	for i in range(80):a.tick();c.tick()
	check(stable(a.state.battle)==stable(c.state.battle),"restored used trap and combat deterministic")
	# All 65536 upgrade subsets, six actors, effective interval and caps.
	m=ready_model();var bounded=true
	for mask in range(65536):
		m.state.battle.upgrades=[]
		for i in range(16):
			if mask&(1<<i):m.state.battle.upgrades.append(m.data.upgrades[i].id)
		for actor in m.data.guardians:
			var d=m.stats(actor.id)
			bounded=bounded and d.hp>0 and d.interval_ticks>=1 and d.get("block",0)<=2 and d.get("slow",0)<=.5 and d.get("max_targets",0)<=4
	check(bounded,"65536 upgrade subsets bounded for all six guardians")
	# Legacy in-flight state uses the frozen S2 loop, map and candidate pool.
	var legacy=Frozen.new();legacy.state.profile.cleared=["L02","L04"]
	legacy.state.profile.unlocked=["bigmouth","healer","longneck","fog"];legacy.start_mission();legacy.farm(0);legacy.place("bigmouth",0);legacy.place("bigmouth",1);legacy.place("healer",2);legacy.start_wave()
	for i in range(220):legacy.tick()
	var original=legacy.state.duplicate(true);m=Model.new();m.state=m.migrate(original)
	check(m.state.schema_version==3 and m.state.battle.ruleset=="S2" and m.map_data().pads.size()==4 and m.team_cap()==4,"legacy active battle stays frozen S2")
	check(stable(m.state.battle)==stable(original.battle),"migration preserves every battle field and float")
	check(not m.place("mushroom",3),"legacy prep cannot acquire a new guardian")
	for i in range(1000):legacy.tick();m.tick()
	check(stable(m.state.battle)==stable(legacy.state.battle),"1000 ticks identical to independently frozen S2 model")
	check(store.valid(m.state),"legacy scene plus S3 profile validates")
	for i in range(10000):
		if legacy.state.battle.phase!="battle":break
		legacy.tick()
	var pending=m.migrate(legacy.state)
	check(stable(pending.battle)==stable(legacy.state.battle),"real S2 pending reward candidates preserved")
	m.state=pending
	check(m.reward_candidates()==legacy.reward_candidates(),"old reward pool excludes new S3 upgrades")
	for phase in ["prep","reward","victory","defeat"]:
		var old=original.duplicate(true);old.battle.phase=phase
		var migrated=m.migrate(old);check(stable(migrated.battle)==stable(old.battle),"legacy "+phase+" preserves field-for-field")
	# Raw S2 file retained before first schema3 replacement.
	store=Store.new();store.folder="user://s3_migration";DirAccess.make_dir_recursive_absolute(store.folder);write(store.folder+"/save.json",original)
	loaded=store.load_state();check(loaded!=null and store.save(loaded),"raw S2 save migrates and commits")
	check(FileAccess.get_file_as_string(store.folder+"/save.s2-original.json")==JSON.stringify(original,"",true,true),"original S2 bytes preserved")
	var s1=Model.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://tests/s1_active_save.json")))
	check(store.valid(s1) and m.migrate(s1).schema_version==3,"schema1 through schema2 to schema3")
	var s1store=Store.new();s1store.folder="user://s3_s1_migration";DirAccess.make_dir_recursive_absolute(s1store.folder);write(s1store.folder+"/save.json",s1)
	var s1loaded=s1store.load_state()
	check(s1loaded!=null and s1store.save(s1loaded) and FileAccess.file_exists(s1store.folder+"/save.s1-original.json"),"real S1 original retained on first schema3 write")
	check(s1loaded.profile.supply==s1.profile.supply and s1loaded.camp.remaining==s1.camp.remaining,"S1 migration preserves supply and remaining crop time")
	var future=loaded.duplicate(true);future.schema_version=4;write(store.folder+"/save.json",future)
	var future_bytes=FileAccess.get_file_as_string(store.folder+"/save.json")
	check(store.load_state()==null and store.blocked and not store.save(loaded),"unknown schema4 refuses load and write")
	check(FileAccess.get_file_as_string(store.folder+"/save.json")==future_bytes,"future original unchanged")
	# Three decor slots move items atomically and retain timer/crop preferences.
	m=ready_model();var slots=m.state.camp.decor_slots
	for pair in [["A","camp_decor_01"],["B","camp_decor_02"],["C","camp_decor_03"]]:check(m.set_decor(pair[0],pair[1]),"decorate "+pair[0])
	check(m.set_decor("C","camp_decor_01") and m.state.camp.decor_slots.A=="" and m.state.camp.decor_slots.C=="camp_decor_01","moving decoration clears original slot")
	check(m.set_decor("B","") and m.state.camp.decor_slots.B=="","empty slot supported")
	check(store.valid(m.state),"three decor transaction validates")
	var invalid=m.state.duplicate(true);invalid.camp.decor_slots.B=invalid.camp.decor_slots.C
	check(not Store.new().valid(invalid),"duplicate decor rejected")
	invalid=m.state.duplicate(true);invalid.battle.team_cap=6;check(not Store.new().valid(invalid),"modified team cap rejected")
	invalid=m.state.duplicate(true);invalid.battle.facilities=[{"slot_id":0,"facility_id":"pod_trap","wave_id":0,"state":"used","trigger_event":"wrong"}];check(not Store.new().valid(invalid),"forged used event rejected")
	# Persist candidate identities and recover the previous transaction after corruption.
	m=ready_model();m.state.battle.phase="reward";m.state.battle.wave=1;m.state.battle.candidates=m.reward_candidates()
	store=Store.new();store.folder="user://s3_candidates"
	check(store.save(m.state),"S3 reward candidates save")
	loaded=store.load_state();var candidates=loaded.battle.candidates.duplicate()
	check(candidates==m.state.battle.candidates,"S3 candidate IDs unchanged on reload")
	m.state=loaded;check(m.choose_upgrade(candidates[0]) and store.save(m.state),"candidate applied once and saved")
	var broken=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE);broken.store_string("{broken");broken.close()
	loaded=store.load_state();check(loaded!=null and loaded.battle.candidates==candidates and not store.error.is_empty(),"corrupt schema3 recovers valid backup transaction")
	var args=OS.get_cmdline_user_args();var report={"assertions":assertions,"failures":failures,"scope":"production S3 model and save store; isolated synthetic boundary fixtures plus frozen legacy comparison"}
	if args.size()>0:write(args[0],report)
	print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
