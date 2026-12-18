extends "res://tests/s7_2_mechanics_test.gd"
## Real catalog load of every current stage and its archived schedule, plus active-battle reloads.
const PRESSURE_TAG := "ranged_guard_pressure_v1"
const PRESSURE_ACTORS := ["shell_thrower","chestnut_slinger"]

func run() -> void:
	run_pressure_schedule_catalog()

# Strict deep equality except JSON has just one number type. Record every such change
# separately; no epsilon, ignored guardian keys, defaults or key deletion allowed.
func compare_saved(a: Variant,b: Variant,path: String,errors: Array,types: Array) -> void:
	var at:=typeof(a)
	var bt:=typeof(b)
	if at in [TYPE_INT,TYPE_FLOAT] and bt in [TYPE_INT,TYPE_FLOAT]:
		if a!=b:errors.append([path,str(a),str(b)])
		elif at!=bt:types.append([path,type_string(at),type_string(bt),str(a)])
		return
	if at!=bt:
		errors.append([path,type_string(at),type_string(bt)])
		return
	if a is Dictionary:
		for k in a:
			if not b.has(k):errors.append([path+"."+str(k),"missing"])
			else:compare_saved(a[k],b[k],path+"."+str(k),errors,types)
		for k in b:
			if not a.has(k):errors.append([path+"."+str(k),"extra"])
	elif a is Array:
		if a.size()!=b.size():errors.append([path+".size",a.size(),b.size()])
		for i in mini(a.size(),b.size()):compare_saved(a[i],b[i],path+"["+str(i)+"]",errors,types)
	elif a!=b:errors.append([path,str(a),str(b)])

func run_pressure_schedule_catalog() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<2 or "--test-user" not in args:
		quit(2)
		return
	var model := Model.new()
	var c := model.campaign
	var region_counts: Array = [0,0,0,0,0,0]
	var histogram := {}
	var records := []
	var resume_cases := []
	var waves := 0
	var first_chest := []
	var deployed := 0
	var archived := 0
	var previous_ids := []
	for id in c.ids():
		var n: int = str(id).substr(1).to_int()
		var d: Dictionary = c.level(id)
		var valid := Model.Campaign.validate(d)
		check(valid.is_empty(),str(id)+" current catalog: "+valid)
		var qty := 0
		for w in d.waves:
			waves += 1
			for s in w.spawns:
				if s.enemy in PRESSURE_ACTORS:
					qty += 1
					if s.enemy == "chestnut_slinger" and first_chest.is_empty():first_chest=[id,w.wave]
		check((qty>0)==(n!=1),str(id)+" practical ranged coverage")
		if qty>0:region_counts[(n-1)/50]+=1
		histogram[qty]=histogram.get(qty,0)+1
		if d.get("ranged_schedule_revision","")==PRESSURE_TAG:
			# Compare the ranged revision with its own predecessor, not a later presentation/formation pilot.
			var ranged: Dictionary=d
			var old: Dictionary=c.base_level(id,int(ranged.content_revision)-1)
			while not old.is_empty() and old.get("ranged_schedule_revision","")==PRESSURE_TAG:
				ranged=old
				old=c.base_level(id,int(ranged.content_revision)-1)
			check(old.get("id") == id and old.get("content_revision")==ranged.content_revision-1,str(id)+" archived id/revision")
			if not old.is_empty():
				var old_valid := Model.Campaign.validate(old)
				check(old_valid.is_empty(),str(id)+" valid prior schema: "+old_valid)
				check(old.recipe==ranged.recipe and old.goal==ranged.goal and old.get("mechanics",{})==ranged.get("mechanics",{}) and old.get("economy",{})==ranged.get("economy",{}),str(id)+" route/objective/reward unchanged")
				for i in ranged.waves.size():
					if old.waves[i].get("formation")=="boss" or old.waves[i].get("profile")=="recovery":
						check(old.waves[i]==ranged.waves[i],str(id)+" rest or actual boss wave unchanged")
				archived+=1
		model.state=model.fresh()
		model.state.profile.cleared=previous_ids.duplicate()
		model.state.mission_counter=previous_ids.size()
		var ok: bool=model.start_mission(false,id) and model.place("bigmouth",0) and model.start_wave()
		check(ok,str(id)+" original mission/deploy/start-wave entry")
		if ok:
			model.tick()
			var b: Dictionary=model.state.battle
			check(b.campaign_snapshot.level.content_revision==d.content_revision and b.balance_level.waves==d.waves,str(id)+" running schedule and revision")
			deployed+=1
		records.append({"id":id,"count":qty,"revision":d.content_revision})
		previous_ids.append(id)
	check(deployed==300 and region_counts==[49,50,50,50,50,50],"all mission entrances and six-region coverage")
	if c.level("G021").get("ranged_schedule_revision","")==PRESSURE_TAG:
		check(first_chest==["G021",2],"first chestnut is authored in G021 W2")
	else:
		check(first_chest.is_empty(),"no unpublished chestnut in ordinary-only release")
	check(histogram.has(1) and histogram.has(2) and histogram.has(3) and histogram.has(4),"quiet, mixed, and peak stages")
	# Seed cleared stages only, then take the actual save/load/reset route on a battle that used the old schedule.
	for id in ["G002","G005","G021","G067","G100","G212","G300"]:
		var m:=Model.new()
		var d:Dictionary=m.campaign.level(id)
		if d.get("ranged_schedule_revision","")!=PRESSURE_TAG:continue
		var rev:int=d.content_revision-1
		m.campaign.overrides[id]=m.campaign.base_level(id,rev)
		for prev in m.campaign.ids().slice(0,m.campaign.ids().find(id)):
			m.state.profile.cleared.append(prev)
			m.unlock_clear(prev)
		var started:bool=m.start_mission(false,id) and m.place("bigmouth",0) and m.start_wave()
		check(started,id+" historic deployment")
		if not started:continue
		for tick in 24:m.tick()
		var b:Dictionary=m.state.battle
		var schedule:Array=b.balance_level.waves.duplicate(true)
		check(b.campaign_snapshot.level.content_revision==rev,id+" old snapshot anchored")
		var io:=Store.new()
		io.folder="user://ranged_save_"+id
		var saved:bool=io.save(m.state)
		check(saved,id+" archive save with real guards: "+io.error)
		if not saved:continue
		var loaded_state:Variant=io.load_state()
		check(loaded_state is Dictionary,id+" load persisted old defense: "+io.error)
		if loaded_state is not Dictionary:continue
		var loaded:=Model.new()
		loaded.state=loaded_state
		var lb:Dictionary=loaded.state.battle
		var errors := []
		var types := []
		for field in ["tick","seed","wave","phase","food","guardian_limit","guardians","spawn_cursor","kills","leaks","goal"]:
			compare_saved(b.get(field),lb.get(field),field,errors,types)
		compare_saved(b.balance_level.waves,lb.balance_level.waves,"schedule",errors,types)
		check(lb.campaign_snapshot.level.content_revision==rev,id+" persisted revision")
		check(errors.is_empty(),id+" live battle fields: "+str(errors))
		var advance := []
		for tick in 12:
			m.tick()
			loaded.tick()
		for field in ["tick","seed","wave","phase","food","guardians","spawn_cursor","kills","leaks","goal"]:
			compare_saved(m.state.battle.get(field),loaded.state.battle.get(field),field,advance,[])
		for slot in mini(m.state.battle.enemies.size(),loaded.state.battle.enemies.size()):
			for field in ["id","actor","hp","target","lane","distance"]:
				compare_saved(m.state.battle.enemies[slot].get(field),loaded.state.battle.enemies[slot].get(field),"enemy"+str(slot)+"."+field,advance,[])
		check(m.state.battle.enemies.size()==loaded.state.battle.enemies.size() and advance.is_empty(),id+" joined playback on next 12 ticks: "+str(advance))
		resume_cases.append({"level":id,"revision":rev,"tick":lb.tick,"field_diffs":errors,"numeric_types":types,"next_12_ticks_diff":advance})
		check(loaded.start_mission(false,id,"",false,true) and loaded.state.battle.balance_level.waves==schedule,id+" retry keeps old revision")
		check(loaded.start_mission(false,id) and loaded.state.battle.campaign_snapshot.level.content_revision==d.content_revision,id+" new trip gets new revision")
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"levels":records,"active_save_cases":resume_cases,"archived":archived,"deployed":deployed,"waves":waves,"regions":region_counts,"histogram":histogram,"assertions":assertions,"failures":failures},"  "))
	out.close()
	print("Ranged campaign catalog ",deployed,"/",archived," failures=",failures.size())
	quit(int(not failures.is_empty()))

