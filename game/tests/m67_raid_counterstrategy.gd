extends "res://tests/m67_generic_counterstrategy.gd"
## Independent normal-C follow-up after the historical generic raid probe
## held a stale battle dict through the real transactional nest dispatch.
## No model, frozen row, resource or historical receipt is overwritten.

func draft(variant:String)->Dictionary:
	if current_candidate.id=="G086":
		match variant:
			"replay_south_dispatch":
				# Same first-wave generic policy that reached the dispatch,
				# now actually simulate its next wave instead of old dict.
				return {"side":"south","legacy_opening":true,"fallback":"lane_clusters"}
			"double_screen_north":
				return {"side":"north","open":[["bigmouth",17],["bigmouth",47],["bigmouth",77],["bigmouth",111],["bigmouth",86],["bigmouth",73],["bigmouth",53],["healer",62],["healer",98]],"second":[["healer",54],["deepseek",58]],"fallback":"guard_screen"}
			"protected_arcane_south":
				return {"side":"south","open":[["deepseek",47],["deepseek",58],["bigmouth",17],["bigmouth",77],["bigmouth",73],["bigmouth",38],["healer",62]],"second":[["healer",54],["deepseek",86]],"fallback":"protected_anchor"}
	if current_candidate.id=="G104":
		match variant:
			"common_wall_south":
				return {"side":"south","open":[["bigmouth",97],["bigmouth",112],["bigmouth",84],["bigmouth",67],["bigmouth",66],["healer",68],["healer",96]],"second":[["mushroom",74]],"fallback":"guard_screen"}
			"rear_splash_north":
				return {"side":"north","open":[["mushroom",97],["bigmouth",84],["bigmouth",67],["bigmouth",74],["healer",96]],"second":[["healer",68],["deepseek",112]],"fallback":"protected_anchor"}
			"arcane_tail_south":
				return {"side":"south","open":[["deepseek",97],["deepseek",84],["bigmouth",112],["bigmouth",68],["bigmouth",67]],"second":[["healer",96],["healer",66],["bigmouth",74]],"fallback":"lane_clusters"}
	return {}

func raid_reinforce(m,policy:Dictionary,wi:int,ledger:Dictionary)->void:
	if policy.get("legacy_opening",false):
		super.reinforce(m,str(policy.fallback),wi,ledger)
		return
	if wi==0:
		for row:Array in policy.open:
			recruit_at(m,str(row[0]),int(row[1]),ledger,true)
		return
	if wi==1:
		for row:Array in policy.get("second",[]):
			if m.state.battle.food-pressure_reserve(m.state.battle,wi,str(policy.fallback))<int(m.definition(row[0]).cost):continue
			recruit_at(m,str(row[0]),int(row[1]),ledger)
	# Replace actual dead screens, paid at their original foot; do not
	# replace a living guard, move anyone or waive a legal placement gate.
	if wi<=2:
		for row:Array in policy.get("open",[]):
			if row[0]!="bigmouth":continue
			if m.state.battle.food-pressure_reserve(m.state.battle,wi,str(policy.fallback))<2:break
			recruit_at(m,"bigmouth",int(row[1]),ledger)
	super.reinforce(m,str(policy.fallback),wi,ledger)

func choose_tools(m,variant:String)->void:
	if variant=="replay_south_dispatch":
		super.choose_tools(m,"lane_clusters")
		return
	var selected:Array=[]
	for id:String in ["store_bolt","radish_aid"]:
		if m.tool_open(id):selected.append(id)
	while selected.size()<2:selected.append("")
	verify(m.equip_tools(selected),"legal planned rescue tools")

func dispatch(m,side:String,ledger:Dictionary)->bool:
	var before:Dictionary=m.state.battle
	var wi:int=int(before.wave)
	var raw:Array=before.balance_level.waves[wi].spawns.duplicate(true)
	var selected:Dictionary=Raid.impact(before,side)
	var remaining:Dictionary=Raid.impact(before,Raid.other(side))
	var choose:bool=Raid.choose(m,side)
	# Raid.choose and Raid.arrive each commit a copied state + battle. Read
	# again after each call; do not carry old state through real actions.
	var chosen:Dictionary=m.state.battle
	var order_ok:bool=chosen.get("counterraid_order","")==side
	var arrive:bool=Raid.arrive(m) if choose and order_ok else false
	var current:Dictionary=m.state.battle
	var q:Array=m.wave_queue()
	var removed:int=raw.size()-q.size()
	var cancelled:Array=q.filter(func(row):return row.get("counterraid_group","")==side)
	var other:Array=q.filter(func(row):return row.get("counterraid_group","")==Raid.other(side))
	var actual_other:Dictionary={}
	for row:Dictionary in other:
		actual_other[row.enemy]=int(actual_other.get(row.enemy,0))+1
	var ok:bool=choose and order_ok and arrive and current.get("counterraid_choice","")==side and not current.has("counterraid_order")
	ok=ok and selected.count==2 and removed==int(selected.count) and cancelled.is_empty() and other.size()==int(remaining.count) and remaining.kinds==actual_other and q.size()>=15
	ledger.counterraid=side
	ledger.dispatch={"selected":side,"actual_choice":current.get("counterraid_choice",""),"raw":raw.size(),"direct_after":q.size(),"removed":removed,"removed_kinds":selected.kinds.duplicate(true),"retained_kinds":actual_other,"cancelled_remaining":cancelled.size(),"other_remaining":other.size(),"passed":ok}
	verify(ok,"real dispatch commits & removes selected two, retains other two, leaves >=15")
	return ok

func one_attempt(variant:String)->Dictionary:
	var start_checks:int=current_checks.size()
	var m=model_for("","N")
	if m==null:return {"variant":variant,"outcome":"not_loaded"}
	var policy:Dictionary=draft(variant)
	if policy.is_empty():verify(false,"known authored policy");return {"variant":variant,"outcome":"not_loaded"}
	var open:Dictionary=model_opening.duplicate(true)
	choose_tools(m,variant)
	var wave_rows:Array=[]
	var bins:Dictionary={}
	var seen:Dictionary={}
	for wi:int in m.level().waves.size():
		var b:Dictionary=m.state.battle
		if b.phase!="prep":break
		var ledger:Dictionary={"opening":int(b.food),"hp_before":[int(b.hp)],"wave":wi+1,"harvest":0,"recruit":0,"unseal":0,"opened":[],"tools":0,"E1":0,"E2":0,"placements":[],"evolutions":[],"farm_actions":[],"casts":[]}
		if Raid.awaiting(b):
			if not dispatch(m,str(policy.side),ledger):break
			b=m.state.battle
		FarmPolicy.tend(m,wi,"spread",ledger.farm_actions)
		b=m.state.battle
		for op:Array in ledger.farm_actions:
			if op[0]=="harvest":ledger.harvest+=int(op[2])
		raid_reinforce(m,policy,wi,ledger)
		b=m.state.battle
		ledger.field=snapshot_units(m)
		var queue:Array=m.wave_queue()
		ledger.direct_queue_count=queue.size()
		verify(queue.size()>=15,"signed actual direct queue >=15 W%d"%[wi+1])
		if ledger.has("dispatch"):
			verify(queue.size()==int(ledger.dispatch.direct_after),"post resource and formation physical queue still cancelled")
		var started:bool=m.start_wave()
		b=m.state.battle # critical: acquire actual committed battle after start
		if not started:
			ledger.phase=b.phase;ledger.closing=int(b.food);ledger.hp_after=[int(b.hp)];ledger.ticks=0
			wave_rows.append(ledger)
			if b.phase!="prep" or m.can_start() or b.food>=int(m.definition("bigmouth").cost):verify(false,"unexpected real starting restriction "+str(m.last_error))
			break
		verify(b.phase=="battle","actual started state")
		var mech_start:int=b.report.get("mechanics",[]).size()
		var ticks:=0
		var direct_cursor:=0
		var first_birth:Dictionary={}
		while m.state.battle.phase=="battle" and ticks<8000:
			b=m.state.battle # do not keep stale aliases across native commits
			direct_cursor=maxi(direct_cursor,int(b.get("spawn_cursor",0)))
			for e:Dictionary in b.enemies:
				if not seen.has(e.id):
					SpawnProof.observe(m,b,e,bins)
					seen[e.id]=true
					if first_birth.is_empty():first_birth={"actor":e.actor,"lane":int(e.lane),"tick":ticks}
			cast_if_needed(m,wi,ticks,ledger)
			m.events.clear()
			m.tick();ticks+=1
			b=m.state.battle
			direct_cursor=maxi(direct_cursor,int(b.get("spawn_cursor",0)))
		b=m.state.battle
		verify(ticks>0 and ticks<8000 and b.phase!="battle","native wave truly progressed to next phase or defeat")
		verify(not first_birth.is_empty(),"real direct actor observed in executed wave")
		verify(direct_cursor<=queue.size(),"no dynamically added direct rows after choosing raid")
		if b.phase!="defeat":verify(direct_cursor==queue.size(),"all direct rows entered continuing wave")
		ledger.direct_cursor_max=direct_cursor;ledger.first_birth=first_birth
		var cards:=Rosters._choose_cards_v4(self,m,[],["mushroom","deepseek","bigmouth","longneck","healer","claude"])
		b=m.state.battle
		if b.phase=="goal":
			var late:Array=[]
			FarmPolicy.tend(m,wi,"spread",late)
			for op:Array in late:
				if op[0]=="harvest":ledger.harvest+=int(op[2])
			ledger.farm_actions.append_array(late)
			m.complete_goal()
			b=m.state.battle
		ledger.rewards=cards;ledger.closing=int(b.food);ledger.ticks=ticks
		ledger.hp_after=[int(b.hp)];ledger.phase=b.phase;ledger.after_field=snapshot_units(m)
		ledger.other_net=ledger.closing-ledger.opening-ledger.harvest+ledger.recruit+ledger.unseal+ledger.tools+ledger.E1+ledger.E2
		ledger.mechanism_events=b.report.get("mechanics",[]).slice(mech_start)
		wave_rows.append(ledger)
		if b.phase in ["defeat","victory"]:break
	m.settle_trial()
	var final_b:Dictionary=m.state.battle
	for bin:Dictionary in bins.values():verify(int(bin.mismatches)==0,"actual direct birth HP rule")
	var r:Dictionary={"variant":variant,"outcome":final_b.phase,"phase":final_b.phase,"hp":final_b.hp,"goal":final_b.goal.duplicate(true),"profile":"supplement_"+variant,"growth_profile":"C","growth_id":proof_stamp.get("growth_id",""),"category":"specialized-legal-C-model","opening":open,
		"special_goal":{"kind":"counterraid","choice":final_b.get("counterraid_choice",""),"executed_dispatches":wave_rows.filter(func(w):return w.has("dispatch")).map(func(w):return w.dispatch)},
		"waves":wave_rows,"spawn_hp_bins":bins,"settlement":{"coins":m.state.profile.coins,"cleared":current_candidate.id in m.state.profile.cleared,"paid_treasure":m.paid}}
	if m.combat.has_method("m67_contribution_report"):
		r.evolution_contributions=m.combat.m67_contribution_report()
		verify(r.evolution_contributions.get("violations",[]).is_empty(),"real evolution contribution proof")
	if final_b.phase=="defeat":
		var wi:int=int(final_b.wave)
		var coins:int=m.state.profile.coins
		var can:bool=m.can_retry_wave()
		var ok:bool=m.retry_wave() if can else false
		r.retry={"allowed":can,"applied":ok,"failed_wave":wi+1,"actual_wave":m.state.battle.wave+1,"phase":m.state.battle.phase,"coins_unchanged":coins==int(m.state.profile.coins)}
		verify(ok and wi==m.state.battle.wave and r.retry.coins_unchanged,"genuine defeat reattempt restores wave without coins")
	elif final_b.phase=="victory":
		var coins:int=m.state.profile.coins
		verify(not m.settle() and int(m.state.profile.coins)==coins,"victory duplicate income refused")
	elif final_b.phase=="prep" and not m.can_start() and final_b.food<int(m.definition("bigmouth").cost):
		r.outcome="resource_stalled";r.actual_phase="prep"
	else:verify(false,"supplement did not reach terminal")
	r.gate_failures=current_checks.slice(start_checks).filter(func(q):return not q.ok).map(func(q):return q.check)
	return r

func run()->void:
	M67=load("res://tests/m67_input.gd")
	current_candidate=M67.read(self,"m67_raid_counterstrategy")
	current_effective=M67.effective
	if current_candidate.is_empty() or DisplayServer.get_name()!="headless" or current_effective.m67.growth_profile!="C":quit(2);return
	proof_stamp=read_dict(report_path.get_base_dir()+"/identity.json")
	current_job={"tag":str(current_candidate.id)+"-C","level":str(current_candidate.id),"growth_profile":"C"}
	if proof_stamp.get("candidate_id","")!=current_candidate.candidate_id or proof_stamp.get("effective_id","")!=current_effective.effective_id or current_candidate.goal.kind!="counterraid":quit(2);return
	var variants:Array=[]
	match str(current_candidate.id):
		"G086":variants=["replay_south_dispatch","double_screen_north","protected_arcane_south"]
		"G104":variants=["common_wall_south","rear_splash_north","arcane_tail_south"]
	if variants.is_empty():quit(2);return
	var runs:Array=[]
	for variant:String in variants:
		runs.append(one_attempt(variant))
		print("M67 raid supplement ",current_candidate.id," ",variant," ",runs.back().get("outcome","?"))
		await process_frame
	var failed:Array=current_checks.filter(func(q):return not q.ok)
	var receipt:Dictionary=proof_stamp.duplicate(true)
	receipt.loaded=last_model!=null;receipt.goal_kind=current_candidate.goal.kind
	receipt.technical_pass=receipt.loaded and failed.is_empty()
	receipt.gate_failures=failed.map(func(q):return q.check);receipt.assertion_count=current_checks.size()
	receipt.scope="normal C-budget counterraid follow-up, real independently committed state; not routine or human play"
	receipt.runs=runs;receipt.complete=true
	var output:=FileAccess.open(report_path,FileAccess.WRITE)
	if output:output.store_string(JSON.stringify(receipt,"\t"));output.close()
	quit(0 if receipt.technical_pass else 1)
