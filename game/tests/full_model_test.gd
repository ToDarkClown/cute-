extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
var assertions=0
var failures: Array=[]
var traces: Array=[]
func check(value: bool, text: String) -> void:
	assertions+=1
	if not value:failures.append(text);push_error(text)
func _initialize() -> void:call_deferred("run")
func choice(m: RefCounted) -> String:
	for id in ["thick_hide","bite","leaf_edge","herbs","double_block","quick_leaf","wide_heal","food_bonus","repair","harvest_bonus","wide_fog","thick_fog"]:
		if id in m.state.battle.candidates:return id
	return m.state.battle.candidates[0]
func grow_and_spend(m: RefCounted, ranged_first: bool) -> void:
	var b=m.state.battle
	var seed="leafy" if "leafy" in m.state.profile.crops else "daikon"
	for i in range(b.plots.size()):
		if m.mature(i):m.farm(i)
		if b.plots[i]==-1:m.farm(i,false,seed)
	var pads={"M01":[0,1,2,3],"M02":[1,2,3,0],"M03":[2,3,4,5]}[b.map]
	if b.guardians.is_empty():
		if ranged_first and "longneck" in m.state.profile.unlocked:
			m.place("longneck",pads[2]);m.place("longneck",pads[3])
		else:m.place("bigmouth",pads[0]);m.place("bigmouth",pads[1]);m.place("healer",pads[2])
	if b.guardians.size()==3 and b.food>=4 and "longneck" in m.state.profile.unlocked:m.place("longneck",pads[3])
	if ranged_first and b.guardians.size()==2 and b.food>=6:m.place("bigmouth",pads[0]);m.place("bigmouth",pads[1])
	if b.hp<10 and b.food>=2:m.repair()
func play(m: RefCounted, level_id: String, ranged_first: bool=false) -> Dictionary:
	check(m.start_mission(false,level_id),"legal level entry "+level_id)
	var b=m.state.battle;m.farm(0);grow_and_spend(m,ranged_first)
	var samples: Array=[]
	for wave in range(m.level().waves.size()):
		check(m.start_wave(),"wave starts "+level_id+"/"+str(wave+1))
		var ticks=0
		while b.phase=="battle" and ticks<10000:m.tick();ticks+=1
		check(ticks<10000,"wave terminates "+level_id)
		check(Store.new().valid(m.state),"saved model valid "+level_id+"/"+str(wave+1))
		samples.append({"wave":wave+1,"ticks":ticks,"hp":b.hp,"kills":b.kills,"leaks":b.leaks,"guards":b.guardians.duplicate(true),"food":b.food,"candidates":b.candidates.duplicate()})
		if b.phase=="defeat":break
		if b.phase=="reward":
			var id=choice(m);check(m.choose_upgrade(id) and not m.choose_upgrade(id),"upgrade once "+id)
		if b.phase=="prep":grow_and_spend(m,ranged_first)
	var t={"level":level_id,"strategy":"ranged_opening" if ranged_first else "two_lanes_healer","phase":b.phase,"hp":b.hp,"kills":b.kills,"leaks":b.leaks,"shield":b.assist_used,"samples":samples}
	traces.append(t);print("CLEAR ",level_id," ",t.strategy," ",b.phase," hp=",b.hp," leaks=",b.leaks)
	return t
func run() -> void:
	var m=Model.new();check(not m.start_mission(false,"L09"),"locked level rejected")
	for l in m.data.levels:
		var t=play(m,l.id)
		check(t.phase=="victory" and t.hp>0,"zero-supply clear "+l.id)
		if t.phase!="victory":break
	check(m.state.profile.cleared.size()==9,"all nine levels cleared through progression")
	check(m.state.profile.unlocked.size()==4 and m.state.profile.crops.size()==3 and m.state.profile.third_plot and m.state.profile.decor.size()==8,"all unlocks earned")
	var args=OS.get_cmdline_user_args()
	if args.size()>1:
		var campaign_file=FileAccess.open(args[1],FileAccess.WRITE);campaign_file.store_string(JSON.stringify(m.state,"\t",true,true));campaign_file.close()
	var supply=m.state.profile.supply
	check(not m.settle() and m.state.profile.supply==supply,"final reward not duplicated")
	if m.state.profile.cleared.size()==9:
		for id in ["L01","L04","L09"]:
			var t=play(m,id,true);check(t.phase=="victory","alternative legal lineup "+id)
	# Armor is applied to every hit; two same-step attacks are independently reduced.
	m=Model.new();m.start_mission();m.state.profile.unlocked.append("longneck");m.farm(0);m.place("longneck",2);m.place("longneck",3);m.start_wave()
	var b=m.state.battle;b.enemies=[{"id":3,"actor":"shell_slime","lane":0,"distance":700.0,"hp":24,"cooldown":0,"target":-1,"pose":"move","pose_until":0,"free_ticks":0,"charged":false,"slow":0.0}];b.next_id=4;b.spawn_cursor=2
	m.tick();check(b.enemies[0].hp==18,"armor subtracts one independently from each 4-point hit")
	# Charge resets on blocking, slow sources take maximum, never stack additively.
	m=Model.new();m.state.profile.unlocked.append("fog");m.start_mission();m.farm(0);m.place("fog",2);m.place("fog",3);m.start_wave();b=m.state.battle
	b.enemies=[{"id":3,"actor":"roller","lane":0,"distance":700.0,"hp":16,"cooldown":0,"target":-1,"pose":"move","pose_until":0,"free_ticks":59,"charged":false,"slow":0.0}];b.next_id=4;b.spawn_cursor=2
	m.tick();check(b.enemies[0].charged and is_equal_approx(b.enemies[0].slow,.3),"roller charges and overlapping fog takes maximum")
	check(is_equal_approx(b.enemies[0].distance-700,64*.7*.05),"charge and slow multiply")
	# All twelve upgrade effects are exercised on the same production stats.
	m=Model.new();m.state.profile.unlocked=["bigmouth","healer","longneck","fog"];m.state.profile.crops=["daikon","leafy","edamame"];m.start_mission();m.farm(0);m.place("bigmouth",0)
	b=m.state.battle;b.hp=5
	for u in m.data.upgrades:
		b.phase="reward";b.candidates=[u.id]
		check(m.choose_upgrade(u.id),"apply upgrade "+u.id)
	check(m.stats("bigmouth").damage==6 and m.stats("bigmouth").block==2 and m.stats("bigmouth").hp==38 and b.guardians[0].hp==38,"all bigmouth upgrades")
	check(m.stats("healer").heal==3 and m.stats("healer").radius==280,"all healer upgrades")
	check(m.stats("longneck").damage==5 and m.stats("longneck").interval_ticks==20,"all longneck upgrades")
	check(is_equal_approx(m.stats("fog").slow,.4) and m.stats("fog").radius==205,"all fog upgrades")
	check(b.hp==7 and b.food==8,"repair and instant food apply once")
	m.farm(0,false,"leafy");b.plots[0]=1;m.farm(0);check(b.food==11,"harvest bonus adds one per plot")
	# Restore an S1 file, including an active session; backfill once without supply.
	var old=Model.new().fresh();old.schema_version=1;old.content_version="S1.0.1";old.profile={"supply":1,"cleared":["L01"],"settled":["mission_1"]};old.camp.erase("crop_id");old.camp.erase("guardian");old.camp.erase("decor")
	var migrated=m.migrate(old);m.state=migrated
	check(migrated.profile.supply==1 and "longneck" in migrated.profile.unlocked and "leafy" in migrated.profile.crops,"S1 unlocks backfilled without supply duplication")
	check(m.migrate(migrated)==migrated and migrated.profile.unlock_events.size()==1,"migration idempotent")
	check(Store.new().valid(migrated),"migrated save passes full validation")
	var v1=Model.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://tests/s1_active_save.json")))
	var store=Store.new();store.folder="user://full_migration_test"
	DirAccess.make_dir_recursive_absolute(store.folder)
	var file=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE);file.store_string(JSON.stringify(v1,"",true,true));file.close()
	check(store.valid(v1),"real S1 active fixture valid")
	var upgraded=store.load_state();check(upgraded!=null and upgraded.schema_version==2,"real S1 active save migrates")
	check(upgraded.battle.tick==v1.battle.tick and upgraded.battle.guardians==v1.battle.guardians and upgraded.profile.supply==v1.profile.supply,"migration preserves live tick, allies and supply")
	for i in range(v1.battle.enemies.size()):check(is_equal_approx(upgraded.battle.enemies[i].distance,v1.battle.enemies[i].distance) and upgraded.battle.enemies[i].target==v1.battle.enemies[i].target,"migration preserves visitor positions and targets")
	check(store.save(upgraded) and FileAccess.file_exists(store.folder+"/save.s1-original.json"),"first full save retains original S1 file")
	check(Model.normalize(JSON.parse_string(FileAccess.get_file_as_string(store.folder+"/save.s1-original.json"))).schema_version==1,"retained original remains S1")
	var roundtrip=store.load_state();check(roundtrip.profile.unlock_events==upgraded.profile.unlock_events and roundtrip.profile.supply==upgraded.profile.supply,"second load does not duplicate migration rewards")
	var stable=Model.new();stable.state=upgraded.duplicate(true);var restored=Model.new();restored.state=roundtrip
	for i in range(100):stable.tick();restored.tick()
	check(JSON.stringify(Model.normalize(stable.state.battle),"",true,true)==JSON.stringify(Model.normalize(restored.state.battle),"",true,true),"migrated active combat resumes deterministically")
	# Exercise all 4096 no-repeat upgrade subsets against invariant limits.
	m=Model.new();m.start_mission();var bounded=true
	for mask in range(4096):
		m.state.battle.upgrades=[]
		for i in range(m.data.upgrades.size()):
			if mask&(1<<i):m.state.battle.upgrades.append(m.data.upgrades[i].id)
		for actor in ["bigmouth","healer","longneck","fog"]:
			var stat=m.stats(actor)
			bounded=bounded and stat.hp>0 and stat.interval_ticks>=1 and stat.interval_ticks==round(stat.interval_ticks) and stat.radius>0 and stat.get("block",0)<=2 and stat.get("slow",0)<=.5
	check(bounded,"all 4096 upgrade subsets respect hp, cooldown, radius, block and slow limits")
	# Candidate identity and full S2 session survive a real disk round trip.
	m=Model.new();m.start_mission();m.farm(0);m.place("bigmouth",0);m.start_wave()
	for i in range(80):m.tick()
	var malformed=m.state.duplicate(true);malformed.battle.enemies[0].charged="yes"
	check(not Store.new().valid(malformed),"malformed S2 charge state rejected")
	m.state.battle.phase="reward";m.state.battle.wave=1;m.state.battle.enemies=[];m.state.battle.guardians[0].target=-1
	m.state.battle.candidates=m.reward_candidates()
	var candidates=m.state.battle.candidates.duplicate()
	check(candidates.size()==3 and candidates==m.reward_candidates(),"candidate seed deterministic and three distinct choices")
	for id in candidates:
		check(not id in ["repair","leaf_edge","quick_leaf","thick_fog","wide_fog"],"full-health and locked-role candidates excluded "+id)
	store=Store.new();store.folder="user://full_atomic_test"
	check(store.save(m.state),"S2 reward state saved")
	var persisted=store.load_state();check(persisted.battle==Model.normalize(m.state.battle),"full S2 reward and active entity state round trip")
	m.state=persisted;check(m.choose_upgrade(candidates[0]) and store.save(m.state),"S2 chosen upgrade atomically saved")
	persisted=store.load_state();check(persisted.battle.upgrades==[candidates[0]] and persisted.battle.candidates.is_empty(),"chosen upgrade persists without candidate redraw")
	file=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE);file.store_string("{broken");file.close()
	persisted=store.load_state();check(persisted!=null and persisted.battle.candidates==candidates and not store.error.is_empty(),"corrupt S2 main recovers valid previous transaction")
	var future=m.state.duplicate(true);future.schema_version=3
	file=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE);file.store_string(JSON.stringify(future));file.close()
	var original_future=FileAccess.get_file_as_string(store.folder+"/save.json")
	check(store.load_state()==null and store.blocked and not store.save(m.state),"unknown future schema blocks writes")
	check(FileAccess.get_file_as_string(store.folder+"/save.json")==original_future,"unknown S2 future file retained unchanged")
	# Camp keeps one plot for all crops and preserves full bag mature crops.
	for id in ["leafy","daikon","edamame"]:
		m.state.profile.crops=["leafy","daikon","edamame"];m.state.profile.supply=0;m.state.camp.crop=false;m.state.mode="desktop";m.camp_farm(id)
		check(m.state.camp.remaining==m.crop(id).desktop_seconds,"desktop crop duration "+id)
		check(m.water() and not m.water(),"once-only water "+id)
		for i in range(m.crop(id).desktop_seconds):m.camp_tick(1)
		m.camp_farm();check(m.state.profile.supply==1,"desktop harvest "+id)
	var report={"assertions":assertions,"failures":failures,"campaign_traces":traces,"scope":"actual S2 production model; zero shield, legitimate progression and inputs"}
	if args.size()>0:
		file=FileAccess.open(args[0],FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close()
	print(JSON.stringify({"assertions":assertions,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
