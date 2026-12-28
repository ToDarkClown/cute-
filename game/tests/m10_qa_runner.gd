extends "res://tests/m9_qa_runner.gd"
## Independent M10 signed serial runner. Active normal-grain outcomes are model
## outcomes only; strategic defeats never become technical failures.
const RetryWitness=preload("res://tests/m10_retry_witness.gd")
const M10Qual=preload("res://tests/m10_qualification.gd")

func isolated()->bool:
	var root:=""
	for k:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=k:return false
		var base:=p.get_base_dir()
		if base.get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not base.get_file().begins_with("s5_m10_qa_runner_") or (root!="" and root!=base):return false
		root=base
	return true

func save_receipt(done:bool)->void:
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"schema":"m10.qa-engine/1","complete":done,"failures":fatal,"jobs_total":manifest.get("jobs",[]).size(),"jobs_done":rows.size(),"results":rows,"scope":"legal native engine, not human play; strategic defeat is not technical failure"},"\t"))
		f.close()

func normal_attempt(p:Dictionary)->Dictionary:
	var start_i:=current_checks.size()
	var r:Dictionary=Rosters.run_profile(self,current_candidate,p)
	r["growth_profile"]=current_job.growth_profile
	r["growth_id"]=current_job.growth_id
	r["category"]="normal-grain-model"
	r["opening"]=model_opening.duplicate(true)
	if last_model!=null:
		var b:Dictionary=last_model.state.battle
		r["outcome"]=str(r.get("phase","not_loaded"))
		if last_model.combat.has_method("m67_contribution_report"):
			var proof:Dictionary=last_model.combat.m67_contribution_report()
			r["evolution_contributions"]=proof
			verify(proof.get("violations",[]).is_empty(),"real conditional evolution measurements keep proof boundaries")
		r["patterns"]=last_model.pattern_log.duplicate(true)
		r["settlement"]={"coins":int(last_model.state.profile.coins),"cleared":current_job.level in last_model.state.profile.cleared,"quoted":b.get("economy_quote",{}).duplicate(true),"paid_treasure":last_model.paid}
		if b.goal.kind=="orders" or b.get("mechanics",{}).has("orders"):r["orders"]=b.goal.duplicate(true)
		if r.outcome in ["victory","defeat"]:
			for bin:Dictionary in r.get("spawn_hp_bins",{}).values():
				verify(bin.get("mismatches",0)==0,"actual birth hp rule "+str(r.profile))
		else:verify(false,"active strategy did not reach actual win/defeat")
		if last_model.combat.has_method("m10_metrics_report"):
			r["m10_metrics"]=last_model.combat.m10_metrics_report()
		if "--m10-spacing-probe" in OS.get_cmdline_user_args() and last_model.combat.has_method("m10_spacing_report"):
			r["m10_spacing"]=last_model.combat.m10_spacing_report()
		if b.phase=="defeat":
			var attempted:Array=r.get("waves",[])
			var observed:Dictionary=attempted.back() if not attempted.is_empty() else {}
			r["retry"]=RetryWitness.capture(last_model,observed)
			verify(r.retry.valid_terminal and r.retry.checkpoint_bound and r.retry.expected_native,"actual failed attempted wave and native checkpoint agree")
			verify(r.retry.exact_boundary and r.retry.same_snapshot and r.retry.profile_safe,"actual failed wave retry restored exact checkpoint, no extra permanent settlement")
			verify(r.retry.pass,"M10 actual failed wave retry restored")
	r["gate_failures"]=current_checks.slice(start_i).filter(func(q):return not q.ok).map(func(q):return q.check)
	return r
func intentional_failure()->Dictionary:
	var m=model_for("","N")
	var attempted:Dictionary={}
	if m==null:return {"phase":"not_loaded","intentional":true}
	for wi in m.level().waves.size():
		var b:Dictionary=m.state.battle
		if b.phase!="prep":break
		if Raid.awaiting(b):Raid.choose(m,"north");Raid.arrive(m)
		if b.guardians.is_empty():
			var start:Vector2=m.enemy_position({"lane":0,"distance":0.0})
			var pad:=-1;var far:=-1.0
			for p in m.m1_layout().pad_to_cell.size():
				if m.placement_error("bigmouth",p)!="":continue
				var d:float=m.pad_position(p).distance_squared_to(start)
				if d>far:pad=p;far=d
			if pad>=0:m.place("bigmouth",pad)
		if not m.start_wave():break
		var ticks:=0
		while b.phase=="battle" and ticks<8000:m.tick();ticks+=1
		Rosters._choose_cards_v4(self,m,[],["bigmouth"],true)
		if b.phase=="goal":m.complete_goal()
		attempted={"wave":wi+1,"ticks":ticks,"phase":b.phase}
		if b.phase in ["defeat","victory"]:break
	var b:Dictionary=m.state.battle
	var r:Dictionary={"category":"intentional-withdrawn-defense","outcome":b.phase,"wave":b.wave+1,"hp":b.hp,"goal":b.goal.duplicate(true)}
	if b.phase=="defeat":
		r["rejected_corrupt"]=RetryWitness.negative_cases(m)
		verify(r.rejected_corrupt.pass,"intentional defeat rejects corrupted checkpoint and wrong cursor")
		r["retry"]=RetryWitness.capture(m,attempted)
		verify(r.retry.pass,"deliberate real defeat exact failed-wave retry")
	return r
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()!="headless" or "--m10" not in args or "--m9" not in args or "--m8" not in args or "--m67" not in args or "--m45-v5" not in args or "--test-user" not in args or not isolated():
		quit(2);return
	report_path=args[0].replace("\\","/").simplify_path()
	if not report_path.to_lower().begins_with((workspace_tmp()+"/checks/m67-qa/").to_lower()) or report_path.get_file()!="m10_qa_runner.json":quit(2);return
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
				verify(probe.m10_active() and probe.m9_active(),"signed M10 independent mode")
				verify(probe.m10_spacing_enabled()==(not bool(job.get("old_spacing",false))),"signed spacing comparison arm")
				e.m10=current_effective.m10.duplicate(true)
				if job.get("qualify",false):
					e.qualification=M10Qual.run(self,current_candidate,current_effective)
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
		print("M10 ",rows.size(),"/",manifest.jobs.size()," ",job.tag," loaded=",e.get("loaded",false)," gates=",e.gate_failures.size()," result=",e.get("result",{}).get("outcome","-"))
		await process_frame
	save_receipt(true);quit(0)

