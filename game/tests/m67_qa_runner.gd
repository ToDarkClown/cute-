extends SceneTree
## Serial signed jobs executed against the same M67 input and native Q-derived
## model used by the player entry. No grants or state edits in active strategies.
const Rosters=preload("res://tests/m45_roster_trial.gd")
const Qual=preload("res://tests/m67_qualification.gd")
const QInput=preload("res://tests/m45_input.gd")
const QCatalog=preload("res://tests/m45_catalog.gd")
const Raid=preload("res://scripts/garden_guard/s7_counterraid.gd")
const FarmPolicy=preload("res://tests/m32_test_policy.gd")
var M67:Script
var current_candidate:Dictionary={}
var current_effective:Dictionary={}
var current_job:Dictionary={}
var last_model
var model_opening:Dictionary={}
var report_path:String=""
var current_checks:Array=[]
var rows:Array=[]
var fatal:Array=[]
var manifest:Dictionary={}

func _initialize()->void:run.call_deferred()
func workspace_tmp()->String:
	return ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir()+"/tmp"
func verify(ok:bool,label:String)->void:
	current_checks.append({"ok":ok,"check":label})
	if not ok:print("M67 GATE FAIL ",current_job.get("tag","")," ",label)
func isolated()->bool:
	var root:=""
	for k:String in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=k:return false
		var base:=p.get_base_dir()
		if base.get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not base.get_file().begins_with("s5_m67_qa_runner_") or (root!="" and root!=base):return false
		root=base
	return true
func read_dict(p:String)->Dictionary:
	var x:Variant=JSON.parse_string(FileAccess.get_file_as_string(p))
	return QCatalog.integers(x) if x is Dictionary else {}
func model_for(_sample:String,_band:String):
	QInput.effective=current_effective
	M67.effective=current_effective
	var m=M67.model(current_candidate)
	if m==null:
		verify(false,"actual M67 input rejected the current signed packet");return null
	# Normal battle strategies exercise engine decisions, independent of the
	# player-visible teaching overlay. Actual tutorial UI has its own sequential fixture.
	m.state.settings.tutorial=false
	last_model=m
	var b:Dictionary=m.state.battle
	model_opening={"food":int(b.food),"warehouse":int(b.hp),"unlocked":m.state.profile.unlocked.duplicate(true),"coins":int(m.state.profile.coins),"ranks":m.state.profile.growth_ranks.duplicate(true),"cleared":m.state.profile.cleared.duplicate(true),"stats":{}}
	for actor:String in model_opening.unlocked:
		if m.can_recruit(actor):model_opening.stats[actor]=m.stats(actor).duplicate(true)
	return m
func load_job(job:Dictionary)->bool:
	var src:String=str(job.candidate_path).replace("\\","/").simplify_path()
	var ep:String=str(job.effective_path).replace("\\","/").simplify_path()
	var prefix:=workspace_tmp()+"/checks/m67-qa/"
	if not src.to_lower().begins_with(prefix.to_lower()) or src.get_base_dir()!=ep.get_base_dir():return false
	if FileAccess.get_sha256(src)!=str(job.candidate_sha) or FileAccess.get_sha256(ep)!=str(job.effective_sha):return false
	current_candidate=read_dict(src);current_effective=read_dict(ep)
	return not current_candidate.is_empty() and not current_effective.is_empty() and current_candidate.get("id")==job.level and current_effective.get("id",current_effective.get("level"))==job.level and current_effective.get("candidate_id")==current_candidate.get("candidate_id") and str(current_effective.get("effective_id","")).length()>0
func choose_profile(kind:String,level:int)->Dictionary:
	var p:Dictionary=Rosters.PROFILES[7 if kind=="dual" else 8 if kind=="boss" else 0].duplicate(true)
	p.name="normal_reference_"+str(p.name)
	p.budget_policy="hybrid";p.field_tools=true
	if level<=3:
		p.name="novice_bigmouth_medic";p.roster=["bigmouth","bigmouth","healer","bigmouth","bigmouth","healer"]
		p.budget_policy="army";p.opening_cap=3;p.field_tools=false
	elif level<=10:
		p.name="novice_mixed";p.roster=["longneck","bigmouth","bigmouth","healer","longneck","bigmouth","healer"]
	return p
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
		if b.phase=="defeat":
			var wi:int=b.wave;var can:bool=last_model.can_retry_wave()
			var did:bool=last_model.retry_wave() if can else false
			r["retry"]={"allowed":can,"applied":did,"failed_wave":wi+1,"actual_wave":last_model.state.battle.wave+1,"phase":last_model.state.battle.phase}
			verify(did and last_model.state.battle.wave==wi and last_model.state.battle.phase in ["prep","reward"],"actual failed wave retry restored")
	r["gate_failures"]=current_checks.slice(start_i).filter(func(q):return not q.ok).map(func(q):return q.check)
	return r
func intentional_failure()->Dictionary:
	var m=model_for("","N")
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
		if b.phase in ["defeat","victory"]:break
	var b:Dictionary=m.state.battle
	var r:Dictionary={"category":"intentional-withdrawn-defense","outcome":b.phase,"wave":b.wave+1,"hp":b.hp,"goal":b.goal.duplicate(true)}
	if b.phase=="defeat":
		var wi:int=b.wave;var before:int=m.state.profile.coins
		var ok:bool=m.can_retry_wave() and m.retry_wave()
		r["retry"]={"restored":ok,"wave":m.state.battle.wave+1,"food":m.state.battle.food,"coins_unchanged":m.state.profile.coins==before}
		verify(ok and m.state.battle.wave==wi,"deliberate real defeat, retry")
	return r
func save_receipt(done:bool)->void:
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"schema":"m67.qa-engine/1","complete":done,"failures":fatal,"jobs_total":manifest.get("jobs",[]).size(),"jobs_done":rows.size(),"results":rows},"\t"));f.close()
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()!="headless" or "--m67" not in args or "--m45-v5" not in args or "--test-user" not in args or not isolated():
		quit(2);return
	report_path=args[0].replace("\\","/").simplify_path()
	if not report_path.to_lower().begins_with((workspace_tmp()+"/checks/m67-qa/").to_lower()) or report_path.get_file()!="m67_qa_runner.json":quit(2);return
	var mp:=""
	for arg:String in args:
		if arg.begins_with("--manifest="):mp=arg.trim_prefix("--manifest=").replace("\\","/").simplify_path()
	if mp.get_base_dir()!=report_path.get_base_dir():quit(2);return
	manifest=read_dict(mp)
	M67=load("res://tests/m67_input.gd")
	if M67==null or manifest.get("jobs",[]).is_empty():quit(2);return
	for job:Dictionary in manifest.jobs:
		var stamp:=Time.get_ticks_msec()
		current_checks=[];current_job=job;last_model=null
		var e:Dictionary={"level":job.level,"tag":job.tag,"growth_profile":job.growth_profile,"growth_id":job.growth_id,"rules_sha":job.rules_sha,"waves_sha":job.waves_sha,"candidate_id":job.candidate_id,"effective_id":job.effective_id}
		if not load_job(job):
			verify(false,"signed job rejected before load")
		else:
			var probe=model_for("","N")
			if probe!=null:
				e["opening"]=model_opening.duplicate(true)
				e["source_level"]=str(probe.state.battle.level)
				e["goal_kind"]=str(probe.state.battle.goal.kind)
				e["layout_id"]=str(probe.m1_layout().get("revision",""))
				e["region"]=probe.m1_layout().get("region")
				e["native_wave_count"]=probe.level().waves.size()
				e["loaded"]=true
				if not job.qualify and not job.combat and not job.intentional:
					var signed:Array=current_effective.native.wave_spawns
					var counts:Array=[]
					for wi in signed.size():
						preload("res://tests/m45_qualification.gd").selected_wave_boundary(probe,wi)
						var queue:Array=probe.wave_queue()
						verify(queue==signed[wi] and (job.level in ["G001","G002","G003"] or queue.size()>=15),"actual queue "+str(wi+1))
						counts.append(queue.size())
					e.queue_counts=counts
				if bool(job.get("qualify",false)):e["qualification"]=Qual.run(self,current_candidate,current_effective)
				if bool(job.get("combat",true)):
					var number:=str(job.level).trim_prefix("G").to_int()
					var kind:String=current_candidate.goal.kind
					var p:=choose_profile(kind,number)
					var attempts:Array=[normal_attempt(p)]
					# One comparable reference per A/C/D; legal alternative strategy
					# only if C hasn't proven a win. Retain original failure.
					if job.growth_profile=="C" and not attempts.any(func(r):return r.get("outcome")=="victory"):
						var alt:Dictionary=Rosters.PROFILES[1].duplicate(true)
						alt.name="supplement_forward_army";alt.budget_policy="army";alt.field_tools=true;alt.opening_cap=5
						attempts.append(normal_attempt(alt))
					if job.growth_profile=="C" and not attempts.any(func(r):return r.get("outcome")=="victory") and number>3:
						var second:Dictionary=Rosters.PROFILES[7 if kind=="dual" else 8].duplicate(true)
						second.name="supplement_paid_hybrid";second.style="dual_react" if kind=="dual" else "lane_triangle" if kind!="boss" else "boss_focus"
						second.budget_policy="hybrid";second.field_tools=true;second.opening_cap=5
						attempts.append(normal_attempt(second))
					e["runs"]=attempts
				if bool(job.get("intentional",false)):e["intentional"]=intentional_failure()
		e["assertion_count"]=current_checks.size()
		e["gate_failures"]=current_checks.filter(func(r):return not r.ok).map(func(r):return r.check)
		e["technical_pass"]=e.get("loaded",false) and e.gate_failures.is_empty()
		rows.append(e);save_receipt(false)
		print("M67 ",rows.size(),"/",manifest.jobs.size()," ",job.tag," loaded=",e.get("loaded",false)," gates=",e.gate_failures.size()," (",Time.get_ticks_msec()-stamp,"ms)")
		await process_frame
	save_receipt(true);quit(0)
