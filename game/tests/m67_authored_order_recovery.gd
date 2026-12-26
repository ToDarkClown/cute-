extends "res://tests/m67_generic_counterstrategy.gd"
## Order-policy witness for real authored crop IDs and genuine final-wave
## checkpoint restoration. Does not alter the generic QA or G035 receipt.
var order_reference:Dictionary={}
var omitted_crop:=""
var expected_order:Dictionary={}

func sorted_needs(m)->Array:
	var b:Dictionary=m.state.battle
	var ids:Array=b.mechanics.orders.keys()
	ids.sort_custom(func(a,z):return int(m.crop(a).main_waves)>int(m.crop(z).main_waves) if int(m.crop(a).main_waves)!=int(m.crop(z).main_waves) else str(a)<str(z))
	return ids

func correct_farm(m,wi:int,policy:String,actions:Array)->void:
	var b:Dictionary=m.state.battle
	var total:int=m.level().waves.size()
	var omit:String=omitted_crop if policy=="omitted_order" else ""
	# Make the real order explicit and ship from the actual ripe crop. When
	# initial grain is too tight to defend, the income-first strategy legally
	# postpones the order and plants a replacement; no free food is added.
	for i:int in b.plots.size():
		if not m.mature(i):continue
		var crop_id:String=b.plot_crops[i]
		var need:bool=crop_id!=omit and m.can_ship_order(i)
		var ship:bool=need and (b.phase=="goal" or wi>0 or policy!="orders_income_first" or int(b.food)>=16)
		if ship and b.phase=="prep" and wi+1<total and int(b.food)<2 and not m.can_start():ship=false
		if ship:
			var before:int=m.order_remaining(crop_id)
			var result:String=m.ship_order(i)
			var delivered:int=before-int(m.order_remaining(crop_id))
			verify(delivered==1,"actual one required crop shipped: "+crop_id)
			actions.append(["ship",i,crop_id,delivered,result])
		else:
			var before:int=b.food
			var result:String=m.farm(i)
			actions.append(["harvest",i,b.food-before,crop_id,result])
		if b.phase=="victory":return
	if b.phase!="prep":return
	var needs:=sorted_needs(m)
	for i:int in b.plots.size():
		if b.plots[i]>=0:continue
		var seed:=""
		for target:String in needs:
			if target==omit or m.order_remaining(target)<=0 or not m.battle_crop_open(target):continue
			if int(m.crop(target).main_waves)>total-wi:continue
			var planted:=0
			for j:int in b.plots.size():
				if b.plots[j]>=0 and b.plot_crops[j]==target:planted+=1
			if planted<m.order_remaining(target):seed=target;break
		if seed.is_empty():
			var fallback:Array=["leafy","daikon","edamame"]
			for target:String in fallback:
				if target!=omit and m.battle_crop_open(target) and int(m.crop(target).main_waves)<=total-wi:seed=target;break
		if seed.is_empty():continue
		var result:String=m.farm(i,false,seed)
		var actual:bool=int(b.plots[i])>=0 and b.plot_crops[i]==seed
		verify(actual,"real seed planted: "+seed)
		actions.append(["sow",i,seed,int(m.crop(seed).main_waves),result])

func reinforce(m,policy:String,wi:int,ledger:Dictionary)->void:
	if wi==0 and policy in ["orders_reference","omitted_order"] and not order_reference.get("opening",[]).is_empty():
		# Previously witnessed ordinary strategy kept the warehouse alive.
		# This only records its real first wave; later growth adapts to actual
		# harvests. All original purchases must be legal at the new budget.
		for row:Array in order_reference.opening:
			if int(row[0])!=1:continue
			var actor:String=row[1];var foot:int=row[2]
			var pad:int=int(m.m1_layout().cell_to_pad.get(foot,-1))
			if pad>=0 and m.m1_cell_state(foot)=="sealed" and m.state.battle.food>=int(m.definition(actor).cost)+2:
				var before:int=m.state.battle.food
				if Seals.buy(m,pad).is_empty():
					ledger.unseal+=before-int(m.state.battle.food)
					ledger.opened.append([foot,before-int(m.state.battle.food)])
			recruit_at(m,actor,foot,ledger)
		if m.can_start():return
	var mapping:Dictionary={"orders_reference":"evolution_bank","orders_income_first":"protected_anchor","orders_early_ship":"lane_clusters","omitted_order":"guard_screen"}
	super.reinforce(m,str(mapping.get(policy,"protected_anchor")),wi,ledger)

func choose_tools(m,policy:String)->void:
	super.choose_tools(m,"protected_anchor")

func exact_retry_after_order_fail(m,original:Dictionary)->Dictionary:
	var b:Dictionary=m.state.battle
	var original_coins:int=m.state.profile.coins
	var wave_count:int=m.level().waves.size()
	var expected:int=m.retry_wave_number()
	var result:Dictionary={"terminal_phase":b.phase,"terminal_goal":str(b.goal.get("result","")),"warehouse":b.hp,
		"terminal_cursor":int(b.wave),"terminal_display_number":int(b.wave)+1,"native_wave_count":wave_count,"expected_retry_wave":expected,
		"required":b.mechanics.orders.duplicate(true),"shipped":b.goal.shipped.duplicate(true),"before_coins":original_coins,
		"source_strategy":str(original.get("profile",""))}
	var missing:Array=[]
	for crop_id:String in result.required:
		if int(result.shipped.get(crop_id,0))<int(result.required[crop_id]):missing.append(crop_id)
	result.missing=missing
	var true_failure:bool=b.phase=="defeat" and b.goal.result=="failed_harvest" and b.hp>0 and not missing.is_empty() and expected==wave_count
	verify(true_failure,"deliberate missing-order real terminal failure; warehouse alive and expected native last wave")
	if not true_failure:return result
	var allowed:bool=m.can_retry_wave()
	var recovered:bool=allowed and m.retry_wave()
	b=m.state.battle
	var restored_phase:String=b.phase
	var same:bool=int(b.wave)+1==expected and m.state.profile.coins==original_coins
	result.retry={"allowed":allowed,"applied":recovered,"expected_wave":expected,"actual_wave":int(b.wave)+1,"restored_phase":restored_phase,"coins_unchanged":m.state.profile.coins==original_coins}
	verify(recovered and same and restored_phase in ["prep","reward"],"actual final-wave checkpoint restored to correct native boundary")
	if not recovered or not same:return result
	var cards:=Rosters._choose_cards_v4(self,m,[],["mushroom","deepseek","longneck","bigmouth","healer"])
	b=m.state.battle
	var prep_ok:bool=b.phase=="prep" and int(b.wave)+1==expected
	verify(prep_ok,"actual restored reward selected, next state is real last-wave prep")
	result.retry.cards=cards
	result.retry.prep_phase=b.phase
	if not prep_ok:return result
	# If the restored snapshot still requires normal deployment, only use
	# actual earned resources. Never artificially advance a wave or spawn.
	if not m.can_start():
		var actions:Array=[]
		correct_farm(m,int(b.wave),"omitted_order",actions)
		var budget:Dictionary={"recruit":0,"unseal":0,"opened":[],"placements":[],"E1":0,"E2":0,"evolutions":[]}
		reinforce(m,"omitted_order",int(b.wave),budget)
		result.retry.recovery_actions={"farm":actions,"budget":budget}
	var started:bool=m.start_wave()
	result.retry.started=started
	verify(started and b.phase=="battle","real last wave actually starts again")
	if not started:return result
	var queue:Array=m.wave_queue().duplicate(true)
	var direct:int=queue.size()
	var native_count:int=m.level().waves[expected-1].spawns.size()
	verify(direct==native_count and direct>0,"restored actual final-wave queue matches native map wave")
	var ticks:=0
	var first:Dictionary={}
	while b.phase=="battle" and ticks<2000:
		m.events.clear();m.tick();ticks+=1
		for e:Dictionary in b.enemies:
			if e.hp<=0:continue
			first={"actor":str(e.actor),"lane":int(e.lane),"id":int(e.id),"tick":int(b.tick),"spawn_cursor":int(b.spawn_cursor)}
			break
		if not first.is_empty():break
	var expected_actor:String=str(queue[0].get("actor",queue[0].get("enemy",""))) if not queue.is_empty() else ""
	var expected_lane:int=int(queue[0].get("lane",0)) if not queue.is_empty() else -1
	# The first real enemy is compared with the actual restored queue record,
	# not fabricated from a decorative marker or planned metadata.
	var actual:bool=not first.is_empty() and int(first.spawn_cursor)>0 and int(b.wave)+1==expected and (expected_actor.is_empty() or first.actor==expected_actor) and int(first.lane)==expected_lane
	result.retry.queue_count=direct;result.retry.native_count=native_count
	result.retry.first_enemy=first;result.retry.first_expected={"actor":expected_actor,"lane":expected_lane}
	result.retry.actual_enemy_seen=actual
	result.retry.actual_enemy_wave=int(b.wave)+1
	result.retry.wallet_unchanged=m.state.profile.coins==original_coins
	verify(actual and result.retry.wallet_unchanged,"observed actual same final-wave incoming enemy, wallet unchanged")
	result.pass=actual and result.retry.wallet_unchanged and recovered and same and prep_ok and started and direct==native_count
	return result

func one_attempt(variant:String)->Dictionary:
	var start_checks:int=current_checks.size()
	var m=model_for("","N")
	if m==null:return {"variant":variant,"outcome":"not_loaded"}
	var b:Dictionary=m.state.battle
	var open:Dictionary=model_opening.duplicate(true)
	var boss_wave:int=int(current_candidate.goal.get("special",{}).get("boss_wave",0))-1
	choose_tools(m,variant)
	var boss_record:Dictionary={"seen":false,"min_hp":-1,"max_px":0.0,"first_tick":-1,"kill_tick":-1,"boss_defeated":false}
	var boss_id:=-999
	var wave_rows:Array=[]
	var bins:Dictionary={}
	var seen:Dictionary={}
	for wi:int in m.level().waves.size():
		b=m.state.battle
		if b.phase!="prep":break
		var ledger:Dictionary={"opening":int(b.food),"hp_before":b.goal.hp.duplicate() if b.goal.kind=="dual" else [int(b.hp)],"wave":wi+1,"harvest":0,"recruit":0,"unseal":0,"opened":[],"tools":0,"E1":0,"E2":0,"placements":[],"evolutions":[],"farm_actions":[],"casts":[]}
		if Raid.awaiting(b):
			var side:String="south" if variant in ["lane_clusters","guard_screen"] else "north"
			var ok:bool=Raid.choose(m,side)
			Raid.arrive(m)
			verify(ok,"actual counterraid target choice")
			ledger.counterraid=side
		correct_farm(m,wi,variant,ledger.farm_actions)
		for op:Array in ledger.farm_actions:
			if op[0]=="harvest":ledger.harvest+=int(op[2])
		reinforce(m,variant,wi,ledger)
		ledger.field=snapshot_units(m)
		if not m.start_wave():
			ledger.phase=b.phase;ledger.closing=int(b.food);ledger.hp_after=[int(b.hp)]
			wave_rows.append(ledger)
			if b.phase!="prep" or m.can_start() or b.food>=int(m.definition("bigmouth").cost):verify(false,"unexpected start failure "+str(m.last_error))
			break
		ledger.direct_queue_count=m.wave_queue().size()
		var mech_start:int=b.report.get("mechanics",[]).size()
		var ticks:=0
		while b.phase=="battle" and ticks<8000:
			for e:Dictionary in b.enemies:
				if not seen.has(e.id):
					SpawnProof.observe(m,b,e,bins)
					seen[e.id]=true
			if wi==boss_wave:
				for e:Dictionary in b.enemies:
					if not e.has("boss"):continue
					if not boss_record.seen:
						boss_record.seen=true;boss_record.first_tick=ticks
						boss_record.min_hp=int(e.hp);boss_id=int(e.id)
					boss_record.min_hp=mini(int(boss_record.min_hp),int(e.hp))
					boss_record.max_px=maxf(float(boss_record.max_px),float(e.distance))
			cast_if_needed(m,wi,ticks,ledger)
			m.events.clear()
			m.tick();ticks+=1
			if wi==boss_wave and boss_record.seen:
				if b.goal.get("boss_defeated",false) and boss_record.kill_tick<0:boss_record.kill_tick=ticks;boss_record.boss_defeated=true;boss_record.min_hp=0

		verify(ticks<8000,"finite real battle")
		var priority:Array=["longneck","mushroom","deepseek","claude","bigmouth","healer"] if variant=="evolution_bank" else ["mushroom","deepseek","bigmouth","longneck","healer","claude"]
		var cards:=Rosters._choose_cards_v4(self,m,[],priority)
		b=m.state.battle
		if b.phase=="goal":
			var late_actions:Array=[]
			correct_farm(m,wi,variant,late_actions)
			for op:Array in late_actions:
				if op[0]=="harvest":ledger.harvest+=int(op[2])
			ledger.farm_actions.append_array(late_actions)
			m.complete_goal()
		ledger.rewards=cards;ledger.closing=int(b.food);ledger.ticks=ticks
		ledger.hp_after=b.goal.hp.duplicate() if b.goal.kind=="dual" else [int(b.hp)]
		ledger.other_net=ledger.closing-ledger.opening-ledger.harvest+ledger.recruit+ledger.unseal+ledger.tools+ledger.E1+ledger.E2
		ledger.phase=b.phase;ledger.after_field=snapshot_units(m)
		ledger.mechanism_events=b.report.get("mechanics",[]).slice(mech_start)
		if b.goal.kind=="escort":ledger.cart=b.goal.cart.duplicate(true)
		wave_rows.append(ledger)
		if b.phase in ["defeat","victory"]:break
	m.settle_trial()
	for bin:Dictionary in bins.values():verify(int(bin.mismatches)==0,"actual direct birth HP rule")
	var r:Dictionary={"variant":variant,"outcome":b.phase,"phase":b.phase,"hp":b.hp,"goal":b.goal.duplicate(true),
		"profile":"supplement_"+variant,"growth_profile":str(current_effective.m67.growth_profile),"growth_id":proof_stamp.get("growth_id",""),"category":"specialized-legal-C-model",
		"opening":open,"special_goal":{"kind":current_candidate.goal.kind,"dual_hp":b.goal.hp.duplicate() if b.goal.kind=="dual" else []},
		"waves":wave_rows,"spawn_hp_bins":bins,"settlement":{"coins":m.state.profile.coins,"cleared":current_candidate.id in m.state.profile.cleared,"paid_treasure":m.paid}}
	if current_candidate.goal.kind=="boss":r.special_goal.boss=boss_record
	if b.goal.kind=="escort":r.special_goal.cart=b.goal.cart.duplicate(true)
	if b.has("outpost"):r.special_goal.outpost=m.outpost_reward_status()
	if m.combat.has_method("m67_contribution_report"):
		r.evolution_contributions=m.combat.m67_contribution_report()
		verify(r.evolution_contributions.get("violations",[]).is_empty(),"real evolution contribution proof")
	if b.phase=="defeat" and variant!="omitted_order":
		var expected:int=m.retry_wave_number()
		var coins:int=m.state.profile.coins
		var can:bool=m.can_retry_wave()
		var ok:bool=m.retry_wave() if can else false
		r.retry={"allowed":can,"applied":ok,"expected_wave":expected,"actual_wave":m.state.battle.wave+1,"phase":m.state.battle.phase,"coins_unchanged":coins==int(m.state.profile.coins)}
		verify(ok and expected==m.state.battle.wave+1 and r.retry.coins_unchanged,"genuine ordinary order defeat reattempt restores native wave without coins")
	elif b.phase=="defeat" and variant=="omitted_order":
		r.omission_witness=true
	elif b.phase=="victory":
		var exact_quotas:bool=expected_order.keys().all(func(crop):return int(b.goal.shipped.get(crop,0))>=int(expected_order[crop]))
		r.orders_fulfilled=exact_quotas
		verify(exact_quotas,"normal victory really fulfilled all native required crop counts")
		var coins:int=m.state.profile.coins
		verify(not m.settle() and int(m.state.profile.coins)==coins,"victory duplicate income refused")
	elif b.phase=="prep" and not m.can_start() and b.food<int(m.definition("bigmouth").cost):
		r.outcome="resource_stalled";r.actual_phase="prep"
	else:verify(false,"supplement did not reach terminal")
	r.gate_failures=current_checks.slice(start_checks).filter(func(q):return not q.ok).map(func(q):return q.check)
	return r

func run()->void:
	M67=load("res://tests/m67_input.gd")
	current_candidate=M67.read(self,"m67_authored_order_recovery")
	current_effective=M67.effective
	if current_candidate.is_empty() or DisplayServer.get_name()!="headless" or current_effective.m67.growth_profile not in ["A","C","D"]:quit(2);return
	proof_stamp=read_dict(report_path.get_base_dir()+"/identity.json")
	current_job={"tag":str(current_candidate.id)+"-"+str(current_effective.m67.growth_profile),"level":str(current_candidate.id),"growth_profile":str(current_effective.m67.growth_profile)}
	if proof_stamp.get("candidate_id","")!=current_candidate.candidate_id or proof_stamp.get("effective_id","")!=current_effective.effective_id:quit(2);return
	var path:=report_path.get_base_dir()+"/order_reference.json"
	var sha:String=str(proof_stamp.get("reference_sha",""))
	var flag:=""
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--reference-sha="):flag=arg.trim_prefix("--reference-sha=")
	if flag!=sha or sha.length()!=64 or FileAccess.get_sha256(path)!=sha:quit(2);return
	order_reference=read_dict(path)
	if order_reference.get("candidate_id")!=current_candidate.candidate_id or order_reference.get("effective_id")!=current_effective.effective_id:quit(2);return
	var probe=model_for("","N")
	if probe==null or not probe.state.battle.get("mechanics",{}).has("orders"):quit(2);return
	expected_order=probe.state.battle.mechanics.orders.duplicate(true)
	var ids:=sorted_needs(probe)
	if ids.is_empty():quit(2);return
	for crop:String in ids:verify(probe.battle_crop_open(crop),"all authored required plants actually unlocked: "+crop)
	omitted_crop=str(ids[0])
	var runs:Array=[]
	for variant:String in ["orders_reference","orders_early_ship","orders_income_first"]:
		runs.append(one_attempt(variant))
		print("M67 specialization ",current_candidate.id," ",variant," ",runs.back().get("outcome","?")," folds=",runs.back().get("special_goal",{}))
		await process_frame
	# Reproduce the exact old missing-order combat in maps where the
	# hardcoded previous crop policy omitted edamame altogether. Otherwise
	# deliberately omit the slowest required crop using the real new planner.
	var omission:Dictionary={}
	var omission_alternatives:Array=[]
	if omitted_crop not in ["leafy","daikon"]:
		var p:=choose_profile(str(current_candidate.goal.kind),int(str(current_candidate.id).substr(1)))
		omission=Rosters.run_profile(self,current_candidate,p)
		omission_alternatives.append(omission)
	if last_model==null or last_model.state.battle.phase!="defeat" or last_model.state.battle.goal.get("result")!="failed_harvest" or int(last_model.state.battle.hp)<=0:
		omission=one_attempt("omitted_order")
		omission_alternatives.append(omission)
	var retry:Dictionary=exact_retry_after_order_fail(last_model,omission) if last_model!=null else {}
	var failed:Array=current_checks.filter(func(q):return not q.ok)
	var receipt:Dictionary=proof_stamp.duplicate(true)
	receipt.loaded=last_model!=null;receipt.goal_kind=current_candidate.goal.kind
	receipt.technical_pass=receipt.loaded and failed.is_empty()
	receipt.gate_failures=failed.map(func(q):return q.check);receipt.assertion_count=current_checks.size()
	receipt.scope="real "+str(current_effective.m67.growth_profile)+"-budget order supplement; not routine, not human play"
	receipt.runs=runs
	receipt.required_orders=expected_order
	receipt.normal_success=runs.any(func(r):return r.get("outcome")=="victory" and r.get("goal",{}).get("result")=="success" and r.get("orders_fulfilled",false))
	receipt.omitted_crop=omitted_crop
	receipt.omission_runs=omission_alternatives
	receipt.missing_order_retry=retry
	receipt.missing_order_retry_pass=bool(retry.get("pass",false))
	receipt.complete=true
	var output:=FileAccess.open(report_path,FileAccess.WRITE)
	if output:output.store_string(JSON.stringify(receipt,"\t"));output.close()
	quit(0 if receipt.technical_pass else 1)
