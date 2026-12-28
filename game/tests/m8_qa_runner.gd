extends "res://tests/m67_qa_runner.gd"
## M8 signed native comparison. This is model play, not human or art QA.
## Existing v5 roster policy performs real legal prep, purchases and wave ticks.
func isolated()->bool:
	var env_root:=""
	for k:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=k:return false
		var base:=p.get_base_dir()
		if base.get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not base.get_file().begins_with("s5_m8_qa_runner_") or (env_root!="" and env_root!=base):return false
		env_root=base
	return true

func save_receipt(done:bool)->void:
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"schema":"m8.qa-engine/1","complete":done,"failures":fatal,"jobs_total":manifest.get("jobs",[]).size(),"jobs_done":rows.size(),"results":rows,"scope":"isolated native legal budget and engine observations, not human play"},"\t"))
		f.close()

func compare_profile(job:Dictionary)->Dictionary:
	var n:=str(job.level).trim_prefix("G").to_int()
	var kind:String=current_candidate.goal.kind
	var p:Dictionary=choose_profile(kind,n)
	var policy:String=str(job.get("policy","early"))
	p.name=policy+"_"+str(job.get("roster","reference"))
	if n>80 and str(job.get("roster",""))=="fire_rain":
		p=Rosters.PROFILES[5].duplicate(true)
		p.name=policy+"_fire_rain";p.roster=["claude","fog","bigmouth","healer","mushroom","longneck","claude","fog"]
		p.routes=["claude_fold","fog_corridor","claude_trap","fog_runner","mushroom_mat"]
		p.field_tools=true
	elif n>80 and str(job.get("roster",""))=="support":
		p=Rosters.PROFILES[3].duplicate(true)
		p.name=policy+"_support";p.roster=["bigmouth","healer","bell","longneck","bigmouth","mushroom","healer","bell"]
		p.routes=["healer_leaf","bell_watch","healer_relay","bell_duet","bigmouth_bump"]
		p.field_tools=true
	elif n>80 and str(job.get("roster",""))=="sniper":
		p=Rosters.PROFILES[1].duplicate(true)
		p.name=policy+"_sniper";p.field_tools=true
		p.roster=["longneck","bigmouth","mushroom","healer","deepseek","fog","longneck","mushroom"]
		p.routes=["longneck_snipe","mushroom_mat","deepseek_pool","mushroom_burst","longneck_pierce"]
	# hybrid = historical alternating buy. early = legal buy from W2 each prep.
	p.budget_policy=policy if policy in ["army","hybrid"] else "each_wave"
	if policy=="reserve":
		p.evo_reserve=4
	return p

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()!="headless" or "--m8" not in args or "--m67" not in args or "--m45-v5" not in args or "--test-user" not in args or not isolated():
		quit(2);return
	report_path=args[0].replace("\\","/").simplify_path()
	if not report_path.to_lower().begins_with((workspace_tmp()+"/checks/m67-qa/").to_lower()) or report_path.get_file()!="m8_qa_runner.json":quit(2);return
	var mp:=""
	for arg:String in args:
		if arg.begins_with("--manifest="):mp=arg.trim_prefix("--manifest=").replace("\\","/").simplify_path()
	if mp.get_base_dir()!=report_path.get_base_dir():quit(2);return
	manifest=read_dict(mp)
	M67=load("res://tests/m67_input.gd")
	if M67==null or manifest.get("jobs",[]).is_empty():quit(2);return
	for job:Dictionary in manifest.jobs:
		current_checks=[];current_job=job;last_model=null
		var e:Dictionary=job.duplicate(true)
		e.erase("candidate_path");e.erase("effective_path")
		if not load_job(job):
			verify(false,"signed job rejected before load")
		else:
			var probe=model_for("","N")
			if probe!=null:
				e.loaded=true
				e.runtime_flags={"skills":probe.m8_enabled,"cards":probe.m8_cards,"fx":probe.m8_fx,"trial":probe.m8_trial,"mat_limit":probe.m8_mat_limit}
				var mode:String=job.rules
				verify(probe.m8_enabled==(mode in ["full","skills-only"]),"signed skills flag")
				verify(probe.m8_cards==(mode in ["full","cards-only"]),"signed card flag")
				verify(probe.m8_trial,"signed trial identity")
				verify(int(probe.m8_mat_limit)==int(job.mat_limit),"signed mat limit")
				e.opening=model_opening.duplicate(true)
				e.wave_count=probe.level().waves.size()
				if job.get("load_only",false):
					var total:int=probe.level().waves.size()
					var actual:Array=[]
					for w:int in range(1,total+1):
						if probe._evolution_wave(w,total):
							actual.append(w)
							if probe._m8_ordinary_intermission():
								probe._claimed_sources["m8:offered_slots"]=actual.size()
							else:probe._consume_slot()
					probe._claimed_sources.clear()
					var table:Dictionary={2:[[1],[1],[1]],3:[[1],[1,2],[1,2]],4:[[1],[1,2],[1,2,3]],5:[[1],[1,2],[1,2,3]],6:[[1],[1,3],[1,2,4]],7:[[1],[1,3],[1,3,5]]}
					if probe._m8_ordinary_intermission() and table.has(total):
						verify(actual==table[total][probe.capacity()-1],"ordinary native choice table")
					verify(actual.size()<=probe.capacity() and actual.all(func(w):return w<total),"capacity and no post-finale choice")
					e["choice_waves"]=actual
					var expected:Array=current_effective.native.wave_spawns
					var counts:Array=[]
					for w:int in expected.size():
						preload("res://tests/m45_qualification.gd").selected_wave_boundary(probe,w)
						var queue:Array=probe.wave_queue()
						verify(queue==expected[w] and (job.level in ["G001","G002","G003"] or queue.size()>=15),"signed native wave queue "+str(w+1))
						counts.append(queue.size())
					e["queue_counts"]=counts
				elif job.get("qualify",false):e.qualification=Qual.run(self,current_candidate,current_effective)
				elif job.get("intentional",false):e.intentional=intentional_failure()
				else:
					var p:Dictionary=compare_profile(job)
					var result:Dictionary=normal_attempt(p)
					e.result=result
					e.e2_battle_waves_left=0 if int(result.get("e2_first_wave",-1))<0 else maxi(0, int(result.get("waves_cleared",0))-int(result.e2_first_wave)+1)
					e.e1_battle_waves_left=0 if int(result.get("e1_first_wave",-1))<0 else maxi(0, int(result.get("waves_cleared",0))-int(result.e1_first_wave)+1)
					for x: Array in result.get("evolutions",[]):verify(int(x[4])==4,"real evolution debit four grain")
		e.assertion_count=current_checks.size()
		e.gate_failures=current_checks.filter(func(q):return not q.ok).map(func(q):return q.check)
		e.technical_pass=e.get("loaded",false) and e.gate_failures.is_empty()
		rows.append(e);save_receipt(false)
		print("M8 ",rows.size(),"/",manifest.jobs.size()," ",job.tag," loaded=",e.get("loaded",false)," gates=",e.gate_failures.size()," result=",e.get("result",{}).get("outcome","-"))
		await process_frame
	save_receipt(true)
	quit(0)

