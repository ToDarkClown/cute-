extends "res://tests/m67_authored_order_recovery.gd"
## Replay one previously documented genuine missing-order combat strategy.
## Independent of the normal-order victory package; old proven source hashes
## remain intact. Original waves, resource decisions and cards are replayed.
func run()->void:
	M67=load("res://tests/m67_input.gd")
	current_candidate=M67.read(self,"m67_order_retry_replay")
	current_effective=M67.effective
	if current_candidate.is_empty() or DisplayServer.get_name()!="headless" or current_effective.m67.growth_profile not in ["A","C","D"]:quit(2);return
	proof_stamp=read_dict(report_path.get_base_dir()+"/identity.json")
	current_job={"tag":str(current_candidate.id)+"-"+str(current_effective.m67.growth_profile),"level":str(current_candidate.id),"growth_profile":str(current_effective.m67.growth_profile)}
	var path:=report_path.get_base_dir()+"/replay.json"
	var sha:String=str(proof_stamp.get("replay_sha",""))
	var flag:=""
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--replay-sha="):flag=arg.trim_prefix("--replay-sha=")
	if flag!=sha or sha.length()!=64 or FileAccess.get_sha256(path)!=sha:quit(2);return
	var source:Dictionary=read_dict(path)
	if source.get("candidate_id")!=current_candidate.candidate_id or source.get("effective_id")!=current_effective.effective_id or source.get("growth_profile")!=current_effective.m67.growth_profile:quit(2);return
	# Reconstruct the unchanged ordinary policy exactly. No open-loop state
	# or recorded enemy outcome is injected into the game.
	var name:String=source.profile
	var kind:String=current_candidate.goal.kind
	var n:int=int(str(current_candidate.id).substr(1))
	var policy:Dictionary={}
	if name=="supplement_forward_army":
		policy=Rosters.PROFILES[1].duplicate(true)
		policy.name=name;policy.budget_policy="army";policy.field_tools=true;policy.opening_cap=5
	elif name=="supplement_paid_hybrid":
		policy=Rosters.PROFILES[7 if kind=="dual" else 8].duplicate(true)
		policy.name=name;policy.style="dual_react" if kind=="dual" else "lane_triangle" if kind!="boss" else "boss_focus"
		policy.budget_policy="hybrid";policy.field_tools=true;policy.opening_cap=5
	else:
		policy=choose_profile(kind,n)
		if policy.name!=name:quit(2);return
	var raw:Dictionary=Rosters.run_profile(self,current_candidate,policy)
	var m=last_model
	var replayed:bool=m!=null and m.state.battle.phase=="defeat" and m.state.battle.goal.get("result")=="failed_harvest" and int(m.state.battle.hp)>0 and raw.get("placements",[])==source.get("placements",[])
	verify(replayed,"same documented ordinary policy, identical real paid placements, warehouse alive and true order failure")
	var retry:Dictionary={}
	if replayed:retry=exact_retry_after_order_fail(m,raw)
	var fail:Array=current_checks.filter(func(q):return not q.ok)
	var receipt:Dictionary=proof_stamp.duplicate(true)
	receipt.complete=true;receipt.loaded=m!=null
	receipt.technical_pass=receipt.loaded and fail.is_empty() and bool(retry.get("pass",false))
	receipt.gate_failures=fail.map(func(q):return q.check)
	receipt.assertion_count=current_checks.size()
	receipt.scope="retry-only exact prior ordinary resource policy; same signed growth/candidate; no new ordinary victory claim"
	receipt.goal_kind=kind;receipt.runs=[];receipt.normal_attempts_not_run=true
	receipt.replay_source=source.origin
	receipt.omission_runs=[raw]
	receipt.missing_order_retry=retry
	receipt.missing_order_retry_pass=bool(retry.get("pass",false))
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(receipt,"\t"));f.close()
	quit(0 if receipt.technical_pass else 1)
