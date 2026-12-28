extends "res://tests/m8_qa_runner.gd"
## Independent M9 signed serial runner. Active normal-grain outcomes are model
## outcomes only; strategic defeats never become technical failures.
const M9Qual=preload("res://tests/m9_qualification.gd")

func isolated()->bool:
	var root:=""
	for k:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=k:return false
		var base:=p.get_base_dir()
		if base.get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not base.get_file().begins_with("s5_m9_qa_runner_") or (root!="" and root!=base):return false
		root=base
	return true

func save_receipt(done:bool)->void:
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"schema":"m9.qa-engine/1","complete":done,"failures":fatal,"jobs_total":manifest.get("jobs",[]).size(),"jobs_done":rows.size(),"results":rows,"scope":"legal native engine, not human play; strategic defeat is not technical failure"},"\t"))
		f.close()

func load_qualification(m,job:Dictionary)->Dictionary:
	var signed:Array=current_effective.native.wave_spawns
	var nine:Dictionary=current_effective.get("m9",{})
	var total:int=m.level().waves.size()
	verify(m.m9_active() and bool(m.m8_enabled) and bool(m.m8_cards),"actual M9 full rules")
	verify(total==signed.size(),"actual total wave count")
	verify(m.capacity()==int(nine.get("route_capacity",-1)),"real route capacity")
	verify(int(m.definition("claude").cost)==5,"actual cat price")
	var choice:Array=[]
	for w:int in range(1,total+1):
		if m._evolution_wave(w,total):
			choice.append(w)
			# M9 uses the same offered-slot counter on all expanded levels.
			m._claimed_sources["m8:offered_slots"]=choice.size()
	m._claimed_sources.clear()
	verify(choice==nine.get("offer_waves",[]),"actual choice opportunities match packet")
	verify(choice.size()<=m.capacity() and choice.all(func(w):return w<total),"no last-wave or excess offer")
	var counts:Array=[]
	var boss_count:=0
	var boss_wave:=0
	var b:Dictionary=m.state.battle
	for wi:int in signed.size():
		preload("res://tests/m45_qualification.gd").selected_wave_boundary(m,wi)
		var queue:Array=m.wave_queue()
		verify(queue==signed[wi],"actual signed queue W"+str(wi+1))
		verify(job.level in ["G001","G002","G003"] or queue.size()>=15,"direct spawn floor")
		if b.has("counterraid_choice") and wi==Raid.wave_index(b):
			for side:String in Raid.SIDES:
				verify(queue.filter(func(q):return q.get("counterraid_group","")!=side).size()>=15,"post-demolition floor W"+str(wi+1)+" "+side)
		for q:Dictionary in queue:
			if q.has("boss") and q.boss:
				boss_count+=1;boss_wave=wi+1
		counts.append(queue.size())
	# A boss flag is also present in the signed native queue; special metadata 
	# checks use the actual runtime mechanics, never static labels as wins.
	if b.get("mechanics",{}).has("boss"):
		verify(boss_count==1 and boss_wave==total-1,"exactly one boss at penultimate wave")
		var bo:Dictionary=current_candidate.goal.get("special",{})
		verify(int(bo.get("boss_wave",-1))==boss_wave and int(bo.get("cleanup_wave",-1))==total,"signed boss preview and cleanup agree")
	if b.goal.kind=="escort":
		var cfg:Dictionary=b.mechanics.escort
		var plan:Array=cfg.get("wave_plan",[])
		var drives:Array=plan.filter(func(x):return x.mode=="drive")
		verify(plan.size()==total and drives.size()==4,"escort keeps exactly four drives")
		verify(not drives.is_empty() and is_equal_approx(float(drives[-1].to_progress),1.0),"escort reaches real end")
		for i:int in range(1,plan.size()):
			verify(is_equal_approx(float(plan[i].from_progress),float(plan[i-1].to_progress)),"escort continuous segments")
	return {"choice_waves":choice,"queue_counts":counts,"wave_count":total,"boss_count":boss_count,"boss_wave":boss_wave,"goal_kind":current_candidate.goal.kind}

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()!="headless" or "--m9" not in args or "--m8" not in args or "--m67" not in args or "--m45-v5" not in args or "--test-user" not in args or not isolated():
		quit(2);return
	report_path=args[0].replace("\\","/").simplify_path()
	if not report_path.to_lower().begins_with((workspace_tmp()+"/checks/m67-qa/").to_lower()) or report_path.get_file()!="m9_qa_runner.json":quit(2);return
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
				if job.get("qualify",false):
					e.qualification=M9Qual.run(self,current_candidate,current_effective)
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
		print("M9 ",rows.size(),"/",manifest.jobs.size()," ",job.tag," loaded=",e.get("loaded",false)," gates=",e.gate_failures.size()," result=",e.get("result",{}).get("outcome","-"))
		await process_frame
	save_receipt(true);quit(0)

