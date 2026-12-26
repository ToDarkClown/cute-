extends "res://tests/m3_floor_test.gd"
## Read-only snapshots of accepted P/B2/N natural-profile model, floor ON.
const CAD=preload("res://tests/m32_spawn_cadence.gd")
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not ("--test-user" in args and "--preview" in args and "--rework" in args) or DisplayServer.get_name()!="headless":quit(2);return
	var base:=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var path:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not path.is_absolute_path() or path.get_file().to_upper()!=k or not DirAccess.dir_exists_absolute(path) or (base!="" and base!=path.get_base_dir()):quit(2);return
		base=path.get_base_dir()
	var out:=str(args[0]).replace("\\","/").simplify_path()
	if base.get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not base.get_file().begins_with("s5_m45_reference_test_") or not out.to_lower().begins_with(workspace_tmp().to_lower()+"/checks/") or out.get_file()!="m45_reference_test.json":quit(2);return
	var results:Dictionary={}
	var batch2:bool="--batch2" in args
	var pairs:Array=[["Q04","P04","G051"],["Q05","P06","G124"],["Q06","P10","G278"],["Q07","P11","G201"],["Q08","P12","G200"]] if batch2 else [["Q01","P01","G105"],["Q02","P03","G010"],["Q03","P09","G134"]]
	for pair in pairs:
		var m=make(pair[1],"N","base","B2",true)
		if m==null:continue
		var b:Dictionary=m.state.battle
		var w:Array=[];var enemies:Dictionary={};var actors:Dictionary={}
		var high:int=int(b.route.get("highground_pad",-1))
		var ordinary:int=0 if high!=0 else 1
		for actor in ["bigmouth","longneck","healer","mushroom","deepseek","claude","fog","bell"]:
			var guard={"actor":actor,"id":-1,"hp":1,"pad":ordinary}
			var st:Dictionary=m.guardian_stats(guard)
			guard.pad=high
			var hi:Dictionary=m.guardian_stats(guard) if high>=0 else st
			actors[actor]={"radius":st.get("radius",0),"high_radius":hi.get("radius",0),"cost":m.definition(actor).get("cost",0),"unlocked":m.can_recruit(actor),"stats":st}
		for wi in b.balance_level.waves.size():
			b.wave=wi
			var q:Array=m.wave_queue().duplicate(true)
			var start:=2147483647;var tail:=-1
			for r:Dictionary in q:
				start=mini(start,int(r.at_tick));tail=maxi(tail,int(r.at_tick))
				var a:String=r.enemy
				if not enemies.has(a):
					var d:Dictionary=m.definition(a,false)
					enemies[a]={"speed":d.get("speed",0),"width":CAD.WIDTH.get(a,35.0),"spec":d}
			ck(q.size()>=15,"%s W%d real >=15"%[pair[1],wi+1])
			var record:Dictionary={"wave":wi+1,"spawns":q,"start_tick":start,"effective_tail_tick":tail}
			if pair[0]=="Q04" and wi==m.CounterRaid.wave_index(b):
				record.branches={}
				for side in ["north","south"]:
					b.counterraid_choice=side
					record.branches[side]=m.wave_queue().duplicate(true)
					ck(record.branches[side].size()==q.size()-2 and record.branches[side].size()>=15,"actual nest branch "+side)
				b.counterraid_choice=""
			w.append(record)
		ck(str(b.level)==pair[2],pair[1]+" source="+str(b.level))
		results[pair[0]]={"id":pair[0],"sample":pair[1],"source":b.level,"band":"N","scenery":"B2","floor":true,"step":m.STEP,"seed":13402,"food":b.food,"waves":w,"actors":actors,"enemies":enemies,"scope":"Actual floor-enabled wave_queue and guardian_stats, C growth; no combat outcome."}
		if batch2:
			var snapshot:Dictionary=b.balance_level.duplicate(true);snapshot.erase("waves")
			results[pair[0]].mechanic_spec=snapshot
			results[pair[0]].original_paths=m.m1_layout().paths
			results[pair[0]].original_goal=b.goal.duplicate(true)
	var f:=FileAccess.open(out,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"references":results,"assertions":checks,"failures":failures},"\t"));f.close()
	print("M45 baseline snapshots ",results.size(),"; errors=",failures)
	quit(0 if results.size()==pairs.size() and failures.is_empty() else 1)
