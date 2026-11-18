extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
var assertions=0
var failures: Array=[]
var traces: Array=[]
var strategy_name="original"
var modifier=""
var elite=false
func check(value: bool, text: String) -> void:
	assertions+=1
	if not value:failures.append(text);push_error(text)
func _initialize() -> void:call_deferred("run")
func choice(m: RefCounted) -> String:
	for id in ["field_rations","thick_hide","bite","leaf_edge","herbs","double_block","quick_leaf","wide_heal","food_bonus","repair","harvest_bonus","wide_fog","thick_fog"]:
		if id in m.state.battle.candidates:return id
	return m.state.battle.candidates[0]
func grow_and_spend(m: RefCounted, ranged_first: bool) -> void:
	var b=m.state.battle
	if strategy_name in ["mushroom","bell"] or b.level in ["C01","C02","C03"]:
		spend_new(m,"mushroom" if b.level in ["C01","C02","C03"] and strategy_name=="original" else strategy_name)
		return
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
	if b.guardians.size()==4 and m.team_cap()==5 and b.food>=4:m.place("longneck",6 if b.map=="M02" else 8)
	if b.hp<10 and b.food>=2:m.repair()
func spend_new(m: RefCounted, strategy: String) -> void:
	var b=m.state.battle
	for i in range(b.plots.size()):
		if m.mature(i):m.farm(i)
		if b.plots[i]==-1:m.farm(i,false,"leafy" if "leafy" in m.state.profile.crops else "daikon")
	var positions={"M01":[2,3,0,1,4],"M02":[3,6,1,2,0],"M03":[2,3,4,5,8]}[b.map]
	var actors=["longneck","longneck","mushroom","bigmouth","bell"] if strategy=="mushroom" else ["longneck","longneck","bell","mushroom","fog"]
	for i in range(mini(actors.size(),m.team_cap())):
		var exists=false
		for g in b.guardians:
			if g.pad==positions[i]:exists=true
		if not exists:m.place(actors[i],positions[i])
	if b.hp<10 and b.food>=2:m.repair()
func play(m: RefCounted, level_id: String, ranged_first: bool=false) -> Dictionary:
	check(m.start_mission(false,level_id,modifier,elite),"legal level entry "+level_id)
	var b=m.state.battle;m.farm(0);grow_and_spend(m,ranged_first)
	var samples: Array=[]
	for wave in range(m.level().waves.size()):
		check(m.start_wave(),"wave starts "+level_id+"/"+str(wave+1))
		var ticks=0
		while b.phase=="battle" and ticks<10000:m.tick();ticks+=1
		check(ticks<10000,"wave terminates "+level_id)
		var validation=Store.new();var valid=validation.valid(m.state);check(valid,"saved model valid "+level_id+"/"+str(wave+1)+" "+Store.new().error+" "+validation.error)
		samples.append({"wave":wave+1,"ticks":ticks,"hp":b.hp,"kills":b.kills,"leaks":b.leaks,"guards":b.guardians.duplicate(true),"food":b.food,"candidates":b.candidates.duplicate()})
		if b.phase=="defeat":break
		while b.phase=="reward":
			var id=choice(m);var source=b.reward_queue[0].source;check(m.choose_upgrade(id,source) and not m.choose_upgrade(id,source),"upgrade once "+id)
		if b.phase=="prep":grow_and_spend(m,ranged_first)
	var strategy="mushroom" if strategy_name=="original" and level_id in ["C02","C03"] else strategy_name if strategy_name!="original" else "ranged_opening" if ranged_first else "two_lanes_healer"
	var t={"level":level_id,"modifier":modifier,"elite":elite,"strategy":strategy,"phase":b.phase,"hp":b.hp,"kills":b.kills,"leaks":b.leaks,"shield":b.assist_used,"samples":samples}
	traces.append(t);print("CLEAR ",level_id," ",t.strategy," ",b.phase," hp=",b.hp," leaks=",b.leaks)
	return t
func run() -> void:
	var m=Model.new()
	for l in m.data.levels:
		var t=play(m,l.id)
		check(t.phase=="victory","zero-supply/talent/command clear "+l.id)
		if t.phase!="victory":break
	for variant in ["lean","rich","dual"]:
		modifier=variant
		for l in m.data.levels:
			var t=play(m,l.id)
			check(t.phase=="victory","modifier clear "+l.id+" "+variant)
	modifier="";elite=true
	for id in ["L03","L06","L09","C01","C02","C03"]:
		var t=play(m,id);check(t.phase=="victory","elite clear "+id)
	var args=OS.get_cmdline_user_args()
	var report={"assertions":assertions,"failures":failures,"campaign_traces":traces}
	if args.size()>0:
		var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print(JSON.stringify({"assertions":assertions,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
