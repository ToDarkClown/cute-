extends SceneTree
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")
var assertions = 0
var failures: Array = []
var traces: Array = []

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition: failures.append(message); push_error(message)

func _initialize() -> void:
	call_deferred("run")

func prepared() -> RefCounted:
	var m = Model.new(); m.start_mission(); m.farm(0)
	return m

func run() -> void:
	var m = prepared(); var b = m.state.battle
	check(b.food == 9,"initial mature crop yields 5")
	check(not m.place("bigmouth",5) and b.food==9,"invalid pad preserves food")
	check(m.place("healer",2) and not m.start_wave(),"healer alone cannot start")
	check(m.place("bigmouth",0),"guardian placement")
	var id = b.guardians[1].id
	check(not m.place("bigmouth",2,id),"occupied destination rejects movement")
	check(m.place("bigmouth",1,id) and b.guardians.size()==2 and b.food==4,"move keeps identity and food")
	check(m.recall(id) and b.food==7 and not m.recall(id),"recall refunds once")
	b.hp = 8
	check(m.repair() and b.hp==9 and b.food==5 and not m.repair(),"repair is limited per prep")
	m.farm(0); m.farm(1)
	check(b.plots == [0,0],"both main crops planted")
	var before = b.plots.duplicate(); m.finish_wave()
	check(before==b.plots,"unstarted wave cannot advance farm")
	# Replay multiple distinct legal formations through the real production model.
	for formation in [[0,1,2],[2,3,0],[0,2,3]]:
		m = prepared(); b = m.state.battle
		m.farm(0); m.farm(1)
		m.place("bigmouth",formation[0]); m.place("bigmouth",formation[1]); m.place("healer",formation[2])
		var snapshots = []
		for wave in range(3):
			check(m.start_wave(),"legal formation starts wave")
			var ticks = 0
			while b.phase == "battle" and ticks < 10000:
				m.tick(); ticks += 1
				if ticks%200==0: snapshots.append({"wave":wave+1,"tick":b.tick,"hp":b.hp,"enemies":b.enemies.size()})
				if ticks == 210:
					var restored = Model.new(); restored.state = Model.normalize(JSON.parse_string(JSON.stringify(m.state,"",true,true)))
					check(Store.new().valid(restored.state),"midwave JSON is valid")
					var original = m.state.duplicate(true)
					for i in range(100): m.tick(); restored.tick()
					check(JSON.stringify(Model.normalize(m.state),"",true,true)==JSON.stringify(Model.normalize(restored.state),"",true,true),"full model snapshot restores deterministically")
					m.state = original; b = m.state.battle
			check(ticks<10000,"wave terminates")
			if wave==0:
				check(b.phase=="reward" and b.plots==[1,1],"wave one grows crops once and offers upgrade")
				check(m.choose_upgrade("bite") and not m.choose_upgrade("bite"),"upgrade applies exactly once")
			elif wave==1:
				check(b.plots==[2,2],"two successful waves mature crops")
				m.farm(0); check(b.food==6,"harvest adds food once")
			if b.phase == "defeat": break
		traces.append({"formation":formation,"phase":b.phase,"hp":b.hp,"kills":b.kills,"leaks":b.leaks,"shield_used":false,"samples":snapshots})
		check(b.phase=="victory" and b.hp>0,"zero-supply legal clear")
		var supply = m.state.profile.supply
		check(not m.settle() and m.state.profile.supply==supply,"repeated settlement cannot duplicate reward")
	var solo_results=[]
	for pad in range(4):
		m=prepared(); m.place("bigmouth",pad); b=m.state.battle
		for wave in range(3):
			m.start_wave()
			for i in range(5000):
				if b.phase!="battle": break
				m.tick()
			if b.phase=="reward": m.choose_upgrade("herbs")
			if b.phase=="defeat": break
		solo_results.append({"pad":pad,"hp":b.hp,"phase":b.phase,"kills":b.kills,"leaks":b.leaks})
	print("Solo formation observations: ",JSON.stringify(solo_results))
	check(solo_results[1].phase=="defeat" and solo_results[1].hp==0,"legal one-lane formation can lose and retry")
	# Simultaneous damage: both sides land their committed events even on mutual retreat.
	m = prepared(); m.place("bigmouth",0); m.start_wave(); m.tick(); b=m.state.battle
	b.enemies[0].distance=400; b.enemies[0].hp=5; b.enemies[0].target=b.guardians[0].id; b.guardians[0].hp=2
	m.tick()
	check(b.enemies.is_empty() and b.guardians[0].hp==0,"mutual hit resolves both events")
	# Shield and failure are production model events, never presentation callbacks.
	m=prepared(); m.state.profile.supply=1; check(m.start_mission(true),"assisted mission created")
	check(m.state.profile.supply==0 and m.state.battle.shield==1 and not m.start_mission(true),"assist cannot overdraft supply")
	b=m.state.battle; b.phase="battle"; b.hp=1; b.spawn_cursor=2
	b.enemies=[{"id":1,"actor":"armadillo","lane":0,"distance":m.path_length(0),"hp":18,"cooldown":0,"target":-1,"pose":"move","pose_until":0}]; b.next_id=2
	m.tick(); check(b.hp==0 and b.shield==0 and b.phase=="defeat","two damage leaks consume one shield then fail")
	# Camp clock gating, long-dt discard, once-only harvest and one watering per crop.
	m=Model.new(); m.start_mission(); m.camp_farm(); var c=m.state.camp
	m.camp_tick(1); check(c.remaining==180,"main mode freezes desktop crop")
	m.state.mode="desktop"; m.camp_tick(1,false); m.camp_tick(3,true)
	check(c.remaining==180,"hidden and sleep gaps are discarded")
	check(m.water() and not m.water() and c.remaining==165,"watering is one transaction")
	for i in range(165): m.camp_tick(1)
	check(c.remaining==0 and c.raid_id==1,"real online clock matures crop and starts raid")
	check(m.camp_farm()=="+1 营地补给" and m.state.profile.supply==1,"harvest gives one supply")
	m.camp_farm(); check(m.state.profile.supply==1 and c.remaining==180,"repeat click plants, never duplicate harvest")
	m.state.profile.supply=3; c.remaining=0
	m.camp_farm(); check(c.crop and c.remaining==0,"full bag preserves mature crop")
	check(m.care("pet") and not m.care("feed"),"care cooldown prevents repeated full response")
	# Atomic persistence and corruption/future-schema preservation.
	var store=Store.new(); store.folder="user://s1_automated_tests"
	var baseline=prepared().state
	check(store.save(baseline),"atomic initial save")
	baseline.battle.food=8; check(store.save(baseline),"second save makes valid backup")
	var restored=store.load_state(); check(restored.battle.food==8,"primary restores")
	var file=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE); file.store_string("{broken"); file.close()
	restored=store.load_state(); check(restored!=null and restored.battle.food==9 and not store.error.is_empty(),"corrupt primary recovers backup")
	file=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE); file.store_string('{"schema_version":99}'); file.close()
	check(store.load_state()==null and store.blocked and not store.save(baseline),"future schema blocks overwrite")
	check(FileAccess.get_file_as_string(store.folder+"/save.json")== '{"schema_version":99}',"future bytes preserved")
	var broken=baseline.duplicate(true); broken.profile.supply=-1; check(not Store.new().valid(broken),"invalid ranges rejected")
	broken=baseline.duplicate(true); broken.battle.guardians=[{"id":1,"actor":"bigmouth","pad":0,"hp":30,"cooldown":0,"target":999,"pose":"idle","pose_until":0}]; broken.battle.next_id=2
	check(not Store.new().valid(broken),"dangling target rejected")
	for path in ["supply","volume","mission_counter"]:
		broken=baseline.duplicate(true)
		if path=="supply": broken.profile.supply="bad"
		elif path=="volume": broken.settings.volume="bad"
		else: broken.mission_counter="bad"
		check(not Store.new().valid(broken),"malformed numeric field rejects safely: "+path)
	broken=baseline.duplicate(true); broken.settings.main_window={"size":"bad","position":[0,0]}
	check(not Store.new().valid(broken),"malformed window geometry rejected")
	var report={"assertions":assertions,"failures":failures,"zero_supply_traces":traces,"solo_formation_observations":solo_results,"scope":"actual production GDScript model and SaveStore; no player-experience claim"}
	var args=OS.get_cmdline_user_args()
	if args.size()>0:
		file=FileAccess.open(args[0],FileAccess.WRITE); file.store_string(JSON.stringify(report,"\t")); file.close()
	print(JSON.stringify({"assertions":assertions,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
