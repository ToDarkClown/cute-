extends SceneTree
const Model=preload("res://scripts/garden_guard/s2_frozen/model.gd")
const Store=preload("res://scripts/garden_guard/s2_frozen/save_store.gd")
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
	var m=Model.new()
	for l in m.data.levels:
		var t=play(m,l.id)
		check(t.phase=="victory","fixture legitimate progression "+l.id)
	check(m.start_mission(false,"L04"),"fixture starts replay")
	m.farm(0);grow_and_spend(m,false);m.start_wave()
	for i in range(220):m.tick()
	m.state.camp.guardian="fog";m.state.camp.decor="camp_decor_02";m.state.mode="desktop";m.camp_farm("leafy");m.camp_tick(1.0);m.water();m.state.mode="main"
	check(m.state.battle.phase=="battle" and Store.new().valid(m.state),"real frozen S2 active fixture valid")
	var args=OS.get_cmdline_user_args()
	var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(m.state,"\t",true,true));f.close()
	print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
