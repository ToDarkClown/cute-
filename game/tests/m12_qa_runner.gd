extends "res://tests/m10_qa_runner.gd"
## Independent M10 signed serial runner. Active normal-grain outcomes are model
## outcomes only; strategic defeats never become technical failures.
const M11Qual=preload("res://tests/m11_qualification.gd")

func isolated()->bool:
	var root:=""
	for k:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=k:return false
		var base:=p.get_base_dir()
		if base.get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not base.get_file().begins_with("s5_m12_qa_runner_") or (root!="" and root!=base):return false
		root=base
	return true

func save_receipt(done:bool)->void:
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"schema":"m12.qa-engine/1","complete":done,"failures":fatal,"jobs_total":manifest.get("jobs",[]).size(),"jobs_done":rows.size(),"results":rows,"scope":"legal native engine, not human play; strategic defeat is not technical failure"},"\t"))
		f.close()

func compare_profile(job:Dictionary)->Dictionary:
	var p:Dictionary=super.compare_profile(job)
	var role:String=job.get("roster","reference")
	if role in ["with_longneck","without_longneck","one_medic","two_medic","pierce","leaf","rain_chase","pool","ember"]:
		p=Rosters.PROFILES[1].duplicate(true)
		p.name=str(job.get("policy","early"))+"_"+role
		p.budget_policy="each_wave" if job.get("policy")=="early" else str(job.get("policy","hybrid"))
		p.field_tools=true
		var base:Array=["bigmouth","longneck","healer","bigmouth","deepseek","mushroom","bigmouth","fog"]
		p.roster=base.duplicate()
		p.routes=["longneck_snipe","healer_relay","mushroom_burst","bigmouth_bump"]
		match role:
			"without_longneck":
				p.roster=["bigmouth","deepseek","healer","bigmouth","deepseek","mushroom","bigmouth","fog"]
				p.routes=["deepseek_rebound","healer_relay","mushroom_burst","bigmouth_bump"]
			"one_medic":
				p.roster=["bigmouth","longneck","healer","bigmouth","deepseek","mushroom","bigmouth","fog"]
			"two_medic":
				p.roster=["bigmouth","longneck","healer","healer","deepseek","mushroom","bigmouth","fog"]
			"pierce":p.routes=["longneck_pierce","healer_relay","mushroom_burst","bigmouth_bump"]
			"leaf":
				p.roster=["bigmouth","healer","healer","bell","longneck","bigmouth","mushroom","fog"]
				p.routes=["healer_leaf","bell_watch","bigmouth_cover"]
			"rain_chase":
				p.roster=["fog","bigmouth","longneck","healer","mushroom","fog","claude","bigmouth"]
				p.routes=["fog_runner","fog_corridor","mushroom_mat","claude_trap"]
			"pool":
				p.roster=["deepseek","bigmouth","healer","longneck","deepseek","mushroom","fog","bigmouth"]
				p.routes=["deepseek_pool","healer_leaf","longneck_snipe"]
			"ember":
				p.roster=["claude","fog","bigmouth","healer","claude","mushroom","longneck","bigmouth"]
				p.routes=["claude_trap","claude_fold","fog_corridor"]
	return p

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()!="headless" or "--m12" not in args or "--m11" not in args or "--m10" not in args or "--m9" not in args or "--m8" not in args or "--m67" not in args or "--m45-v5" not in args or "--test-user" not in args or not isolated():
		quit(2);return
	report_path=args[0].replace("\\","/").simplify_path()
	if not report_path.to_lower().begins_with((workspace_tmp()+"/checks/m67-qa/").to_lower()) or report_path.get_file()!="m12_qa_runner.json":quit(2);return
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
				e.opening=model_opening.duplicate(true)
				e.merge(load_qualification(probe,job),true)
				verify(probe.m12_active() and probe.m11_active() and probe.m10_active() and probe.m9_active(),"signed M12 independent mode")
				verify(int(probe.definition("longneck").cost)==4,"actual M11 longneck cost")
				verify(probe.m10_spacing_enabled()==(not bool(job.get("old_spacing",false))),"signed spacing comparison arm")
				e.m10=current_effective.m10.duplicate(true)
				e.m11=current_effective.m11.duplicate(true)
				e.m12=current_effective.m12.duplicate(true)
				var theme=load("res://tests/m12_theme.gd")
				var title:String=theme.heading(str(current_candidate.id),str(current_candidate.candidate_id))
				verify(not title.is_empty() and str(probe.level().name)==title and str(probe.campaign.entries[current_candidate.id].name)==title,"M12 actual G name and candidate identity")
				for wi:int in probe.level().waves.size():
					var w:Dictionary=probe.level().waves[wi]
					# Escort uses the signed, real station-event label. The raw enemy
					# composition title is not the event title on the player screen.
					var expected:String=theme.actual_label(current_candidate.wave.waves[wi],current_candidate.route.mouths,current_candidate.brief.region)
					if current_candidate.goal.kind=="escort":
						var plan:Array=current_candidate.goal.special.wave_plan
						verify(plan.size()==probe.level().waves.size() and int(plan[wi].wave)==wi+1,"signed escort wave event contract %d"%(wi+1))
						expected=str(plan[wi].label)
					verify(not expected.is_empty() and str(w.name)==expected,"M12 actual player wave title %d"%(wi+1))
				e.m12_display={"title":title,"wave_names":probe.level().waves.map(func(w):return w.name),"candidate":current_candidate.candidate_id}

				if job.get("qualify",false):
					e.qualification=M11Qual.run(self,current_candidate,current_effective)
				elif job.get("order_retry",false):e.order_retry=preload("res://tests/m10_order_retry_probe.gd").run(self,current_candidate,current_effective)
				elif job.get("intentional",false):
					e.intentional=intentional_failure()
				elif not job.get("load_only",false):
					var p:Dictionary=compare_profile(job)
					var result:Dictionary=normal_attempt(p)
					e.result=result
					var survived:=0
					for w:Dictionary in result.get("waves",[]):
						if int(result.get("e2_first_wave",-1))>0 and int(w.wave)>=int(result.e2_first_wave) and w.get("phase","")!="defeat" and int(w.get("ticks",0))>0:survived+=1
					e.e2_completed_battle_waves=survived
					for x:Array in result.get("evolutions",[]):verify(int(x[4])==4,"real evolution debit four grain")
		e.assertion_count=current_checks.size()
		e.gate_failures=current_checks.filter(func(q):return not q.ok).map(func(q):return q.check)
		e.technical_pass=e.get("loaded",false) and e.gate_failures.is_empty()
		rows.append(e);save_receipt(false)
		print("M12 ",rows.size(),"/",manifest.jobs.size()," ",job.tag," loaded=",e.get("loaded",false)," gates=",e.gate_failures.size()," result=",e.get("result",{}).get("outcome","-"))
		await process_frame
	save_receipt(true);quit(0)

