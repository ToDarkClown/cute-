extends "res://tests/s7_3_campaign_gate.gd"
## One isolated process and preflight validation for all requested A/B studies.
## Uses actual movement, buy/plant/attack/settlement methods, not calculated wins.
var current:Dictionary={}
var cohort:Dictionary={}
var is_candidate:=false
var checked_pairs:Array=[]

func observe_tick(m: RefCounted, _before: Dictionary) -> void:
	if not is_candidate or current.mode!="pair":return
	var b:Dictionary=m.state.battle
	var row:Dictionary=current.note
	if b.wave+1!=int(row.wave):return
	for e in b.enemies:
		if e.lane!=int(row.lane):continue
		if e.actor=="burrow_mole" and b.tick==int(row.mole_tick)+1:cohort.mole=e.id
		if e.actor=="shell_thrower" and b.tick==int(row.throw_tick)+1:cohort.thrower=e.id
		if e.id==cohort.mole and e.burrow_state!="ground" and e.burrow_state not in cohort.phases:
			cohort.phases.append(e.burrow_state)
			cohort.transitions.append({"tick": b.tick, "stage": e.burrow_state})
	for ev in m.events:
		if ev.kind=="s5_throw_hit" and ev.get("from",-2)==cohort.thrower:
			cohort.shots+=1
			cohort.hits.append({"tick": b.tick, "target": ev.to, "hp": ev.hp_lost, "shield": ev.shield_lost})
		if ev.kind=="burrow_interrupt" and ev.get("id",-2)==cohort.mole:
			cohort.interrupted+=1
			cohort.transitions.append({"tick": b.tick, "stage":"interrupted"})
		if ev.kind=="s5_block" and ev.get("to",-2)==cohort.mole:
			cohort.intercepts.append({"tick": b.tick, "guard": ev.from, "after_emergence": "emerging" in cohort.phases})

func snapshot(row:Dictionary)->Dictionary:
	var waves:Array=[]
	for w in row.get("waves",[]):
		waves.append({"wave":w.wave,"seconds":w.seconds,"peak":w.peak_enemies,"late_pressure":w.peak_late_hp,
			"leaks":w.leaks,"grain_before":w.food_start,"hp_before":w.hp_start,"hp_after":w.hp_end,
			"guards":w.guardians_start,"ripe":w.matured})
	return {"outcome":row.outcome,"hp":row.get("hp",-1),"leaks":row.get("leaks",-1),
		"dead":row.get("deaths",{}).size(),"waves":waves,"cohort":cohort.duplicate(true),
		"seed":row.get("opening",{}).get("seed",-1),"error":row.get("error",""),
		"moves":row.get("actions",[]).filter(func(a):return a.action=="move").size(),
		"tool_casts":row.get("actions",[]).filter(func(a):return a.action=="tool").size()}

func store(path:String, complete:bool)->void:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":assertions,"failures":failures,"complete":complete,"pairs":checked_pairs},"  "))
	file.close()

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	var payload:Dictionary=Model.Campaign.read_json(OS.get_environment("GARDEN_ORDINARY_BATCH"))
	var list:Variant=payload.get("entries")
	if not list is Array:quit(2);return
	var subset := OS.get_environment("GARDEN_ORDINARY_FILTER")
	for item in list:
		if not subset.is_empty() and item.id not in subset.split(","):continue
		if item.has("source_sha256"):
			check(FileAccess.get_sha256(item.source)==item.source_sha256,"locked actual current source bytes "+str(item.id))
		var old_issue:=Model.Campaign.validate(item.before)
		var new_issue:=Model.Campaign.validate(item.after)
		check(old_issue.is_empty() and new_issue.is_empty(),"preflight "+str(item.id)+" | "+old_issue+" | "+new_issue)
	if not failures.is_empty():store(args[0],false);quit(1);return

	natural_seed=true
	stage="S7 ordinary second phase"
	var low_only := OS.get_environment("GARDEN_ORDINARY_LOW_ONLY")=="1"
	var soft_limit := int(OS.get_environment("GARDEN_ORDINARY_SOFT_MSEC"))
	var clock:=Time.get_ticks_msec()
	for item in list:
		var id:String=item.id
		if not subset.is_empty() and id not in subset.split(","):continue
		current=Model.Campaign.norm(item)
		var picks:Array=[["A","mixed_healing"],["A","mixed_ranged"],["C","mixed_rebalance"]]
		if item.mode=="rotation":picks=[["A","mixed_healing"],["A","mixed_rebalance"],["C","mixed_rebalance"]]
		if item.mode=="pair":picks=[["A","mixed_healing"],["A","mixed_ranged"],["C","mixed_rebalance"]]
		if low_only:
			picks=picks.filter(func(pair):return pair[0]=="A")
		for pick in picks:
			growth_id=pick[0];active_policy=pick[1];prior_by_id[id]=0
			var pair:Dictionary={"id":id,"mode":item.mode,"profile":pick[0],"policy":pick[1]}
			for variant in ["before","after"]:
				is_candidate=variant=="after"
				var data:Dictionary=current[variant]
				# Reusing an unchanged control entry preserves the exact same trajectory under the same seed.
				if is_candidate and data==current.before:
					pair.after=pair.before.duplicate(true)
					continue
				candidates[id]=data
				cohort={"mole":-1,"thrower":-1,"phases":[],"shots":0,"interrupted":0,"hits":[],"transitions":[],"intercepts":[]}
				var z:=simulate_policy(id,pick[1])
				pair[variant]=snapshot(z)
				if not failures.is_empty():
					checked_pairs.append(pair);store(args[0],false);quit(1);return
			check(pair.before.seed==pair.after.seed,"same natural seed "+id+"/"+pick[0]+"/"+pick[1])
			checked_pairs.append(pair)
			store(args[0],false)
			print("A/B ",id," ",pick[0]," ",pick[1]," ",pair.before.outcome,"→",pair.after.outcome," HP ",pair.before.hp,"→",pair.after.hp," elapsed ms=",Time.get_ticks_msec()-clock)
			if soft_limit>0 and Time.get_ticks_msec()-clock>=soft_limit:
				print("Planned soft checkpoint after complete pair; remaining candidates not tested.")
				store(args[0],false)
				quit(0)
				return
	store(args[0],true)
	quit(0 if failures.is_empty() else 1)
