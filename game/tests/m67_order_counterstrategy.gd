extends "res://tests/m67_generic_counterstrategy.gd"
## G035 orders economy: ordinary C win strategies and a separate witnessed
## resource-lock recovery path. Paid water is NOT a normal-grain victory.
const Water=preload("res://scripts/garden_guard/s7_harvest_water.gd")

func tend_orders(m,wi:int,policy:String,actions:Array)->void:
	var b:Dictionary=m.state.battle
	var total:int=m.level().waves.size()
	# First two waves invest in food and living firepower. Mature required
	# crops can legally be harvested rather than shipped; order quotas still
	# have to be fulfilled using actual later harvests.
	for i:int in b.plots.size():
		if not m.mature(i):continue
		var crop_id:String=b.plot_crops[i]
		var alive:bool=m.can_start()
		var need:bool=m.can_ship_order(i)
		var ship:bool=need and (b.phase=="goal" or wi>=3 or (wi>=2 and crop_id=="daikon"))
		if policy=="order_splash" and wi==2 and b.food<2 and not alive:ship=false
		if ship and b.phase=="prep" and not alive and b.food<2:ship=false
		if ship:
			var result:String=m.ship_order(i)
			actions.append(["ship",i,result])
		else:
			var before:int=b.food
			var result:String=m.farm(i)
			actions.append(["harvest",i,b.food-before,result])
		if b.phase=="victory":return
	if b.phase!="prep":return
	for i:int in b.plots.size():
		if b.plots[i]>=0:continue
		var seed:String="leafy" if m.battle_crop_open("leafy") else "daikon"
		# Sow enough real slow crops to meet the still-unfulfilled order.
		# Avoid spending the only short-cycle plot on crops that cannot ripen.
		var have:=0
		for j:int in b.plots.size():
			if b.plots[j]>=0 and b.plot_crops[j]=="daikon":have+=1
		if m.order_remaining("daikon")>have and int(m.crop("daikon").main_waves)<=total-wi:
			seed="daikon"
		m.farm(i,false,seed)
		actions.append(["sow",i,seed])

func reinforce(m,variant:String,wi:int,ledger:Dictionary)->void:
	if wi==0:
		var exact:Array=[["longneck",87],["bigmouth",100],["bigmouth",57],["healer",88]]
		if variant=="order_splash":exact=[["mushroom",87],["bigmouth",100],["healer",88]]
		if variant=="order_fortify":exact=[["longneck",56],["bigmouth",87],["bigmouth",100],["healer",88]]
		if variant=="order_screen":exact=[["longneck",87],["bigmouth",100],["bigmouth",57],["bigmouth",88]]
		for foot:Array in exact:recruit_at(m,foot[0],int(foot[1]),ledger,true)
		return
	var method:Dictionary={"order_crossfire":"protected_anchor","order_splash":"lane_clusters","order_fortify":"evolution_bank","order_screen":"guard_screen"}
	super.reinforce(m,str(method[variant]),wi,ledger)

func resource_state(m)->Dictionary:
	var b:Dictionary=m.state.battle
	var crops:Array=[]
	for i:int in b.plots.size():
		crops.append({"plot":i,"growth":b.plots[i],"crop":b.plot_crops[i],"mature":m.mature(i)})
	return {"phase":b.phase,"wave":b.wave+1,"hp":b.hp,"food":b.food,"alive":snapshot_units(m),"guardian_count":b.guardians.size(),"can_start":m.can_start(),
		"can_retry_wave":m.can_retry_wave(),"coins":m.state.profile.coins,"shipped":b.goal.get("shipped",{}).duplicate(true),"crops":crops}

func actual_trapped_opening(m)->Dictionary:
	var b:Dictionary=m.state.battle
	var ledger:Dictionary={"food":int(b.food),"actions":[],"recruit":0,"placements":[]}
	FarmPolicy.tend(m,0,"forward",ledger.actions)
	var pad:int=m.m1_layout().cell_to_pad[85]
	var before:int=b.food
	if not Seals.buy(m,pad).is_empty():verify(false,"real pad purchase to reproduce forward");return {}
	ledger.seal_cost=before-int(b.food)
	for foot:Array in [["longneck",87],["bigmouth",85],["bigmouth",47]]:
		if not recruit_at(m,foot[0],int(foot[1]),ledger,true):return {}
	if m.tool_open("store_bolt") and m.tool_open("whistle_focus"):m.equip_tools(["whistle_focus","store_bolt"])
	elif m.tool_open("whistle_focus") and m.tool_open("radish_aid"):m.equip_tools(["whistle_focus","radish_aid"])
	if not m.start_wave():verify(false,"real forward W1 start");return {}
	var ticks:=0
	while b.phase=="battle" and ticks<8000:
		if m.order=="" and ticks%35==0:
			for box:String in ["box","hay","vault"]:
				if m.left.get(box,0)>0 and m.command_box(b.id,b.wave,box):break
		m.events.clear();m.tick();ticks+=1
	if b.phase=="reward" and "repair" in b.candidates:
		var source:String=b.reward_queue[0].source
		verify(m.choose_upgrade("repair",source),"original actual repair reward")
	else:verify(false,"actual forward first-wave reward did not match");return {}
	b=m.state.battle
	var before_ship:Dictionary=resource_state(m)
	var w2_actions:Array=[]
	FarmPolicy.tend(m,1,"forward",w2_actions)
	var stalled:Dictionary=resource_state(m)
	var start_result:bool=m.start_wave()
	# This is a genuine preparation-resource stall, NOT a simulated defeat.
	var exact:bool=b.phase=="prep" and b.wave==1 and b.hp>0 and b.food==0 and not m.can_start() and not start_result and snapshot_units(m).is_empty()
	verify(exact,"reproduce resource-stalled W2 without inventing defeat")
	return {"w1":ledger,"ticks":ticks,"before_ship":before_ship,"w2_actions":w2_actions,"after_ship":stalled,"start_wave_return":start_result,"resource_stall":exact}

func rescue_probe(water:bool)->Dictionary:
	var m=model_for("","N")
	if m==null:return {}
	var proof:=actual_trapped_opening(m)
	if not proof.get("resource_stall",false):return proof
	var old_coin:int=m.state.profile.coins
	if not water:
		var ok:bool=m.restart_campaign()
		var after:=resource_state(m)
		var recovered:bool=ok and after.phase=="prep" and int(after.wave)==1 and int(after.food)==7 and int(after.coins)==old_coin
		verify(recovered,"whole-level restart restores legal original opening without changing wallet")
		proof.recovery={"kind":"whole-level restart","success":recovered,"after":after}
		return proof
	# Existing, explicitly paid consumable. This run is separate from every
	# ordinary-grain attempt; never count recovery as a normal C win.
	var b:Dictionary=m.state.battle
	var plot:=-1
	for i:int in b.plots.size():
		if b.plots[i]>=0 and not m.mature(i) and int(m.crop(b.plot_crops[i]).main_waves)-int(b.plots[i])==1:
			plot=i;break
	if plot<0:
		for i:int in b.plots.size():
			if b.plots[i]<0 and m.battle_crop_open("leafy") and int(m.crop("leafy").main_waves)==1:
				m.farm(i,false,"leafy");plot=i;break
	if plot<0:verify(false,"actual rescue crop absent");return proof
	var existing_stock:int=Water.stock(m.state.profile)
	var buy_err:String=Water.buy(m)
	var paid:int=old_coin-int(m.state.profile.coins)
	var use_err:String=Water.use(m,plot) if buy_err.is_empty() else "purchase failed"
	var matured:bool=m.mature(plot)
	var prior_food:int=b.food
	if matured:m.farm(plot)
	var collected:int=b.food-prior_food
	var pad2:=FarmPolicy.score_pad(m,"bigmouth","spread",1)
	var recruited:bool=pad2>=0 and m.placement_error("bigmouth",pad2).is_empty() and m.place("bigmouth",pad2)
	var started:bool=m.start_wave() if recruited else false
	var recovered:bool=buy_err.is_empty() and use_err.is_empty() and paid==6000 and matured and collected>=2 and recruited and started and b.phase=="battle"
	verify(recovered,"actual paid water + harvest + recruit and start restores play")
	proof.recovery={"kind":"paid shop water; not normal food proof","success":recovered,"buy_error":buy_err,"use_error":use_err,"paid":paid,"stock_before":existing_stock,"stock_after":Water.stock(m.state.profile),"plot":plot,"mature":matured,"harvest":collected,"recruited":recruited,"start_wave_return":started,"after":resource_state(m)}
	return proof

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
		tend_orders(m,wi,variant,ledger.farm_actions)
		for op:Array in ledger.farm_actions:
			if op[0]=="harvest":ledger.harvest+=int(op[2])
		reinforce(m,variant,wi,ledger)
		ledger.field=snapshot_units(m)
		if not m.start_wave():
			ledger.stopped_prep=resource_state(m)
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
			tend_orders(m,wi,variant,late_actions)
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
		"profile":"supplement_"+variant,"growth_profile":"C","growth_id":proof_stamp.get("growth_id",""),"category":"specialized-legal-C-model",
		"opening":open,"special_goal":{"kind":current_candidate.goal.kind,"dual_hp":b.goal.hp.duplicate() if b.goal.kind=="dual" else []},
		"waves":wave_rows,"spawn_hp_bins":bins,"settlement":{"coins":m.state.profile.coins,"cleared":current_candidate.id in m.state.profile.cleared,"paid_treasure":m.paid}}
	if current_candidate.goal.kind=="boss":r.special_goal.boss=boss_record
	if b.goal.kind=="escort":r.special_goal.cart=b.goal.cart.duplicate(true)
	if b.has("outpost"):r.special_goal.outpost=m.outpost_reward_status()
	if m.combat.has_method("m67_contribution_report"):
		r.evolution_contributions=m.combat.m67_contribution_report()
		verify(r.evolution_contributions.get("violations",[]).is_empty(),"real evolution contribution proof")
	if b.phase=="defeat":
		var wave_:int=b.wave
		var coins:int=m.state.profile.coins
		var can:bool=m.can_retry_wave()
		var ok:bool=m.retry_wave() if can else false
		r.retry={"allowed":can,"applied":ok,"failed_wave":wave_+1,"actual_wave":m.state.battle.wave+1,"phase":m.state.battle.phase,"coins_unchanged":coins==int(m.state.profile.coins)}
		verify(ok and wave_==m.state.battle.wave and r.retry.coins_unchanged,"genuine defeat reattempt restores wave without coins")
	elif b.phase=="victory":
		var coins:int=m.state.profile.coins
		verify(not m.settle() and int(m.state.profile.coins)==coins,"victory duplicate income refused")
	elif b.phase=="prep" and not m.can_start() and b.food<int(m.definition("bigmouth").cost):
		r.outcome="resource_stalled"
		r.actual_phase="prep"
		r.resource_state=resource_state(m)
	else:verify(false,"supplement did not reach terminal")
	r.gate_failures=current_checks.slice(start_checks).filter(func(q):return not q.ok).map(func(q):return q.check)
	return r

func run()->void:
	M67=load("res://tests/m67_input.gd")
	current_candidate=M67.read(self,"m67_order_counterstrategy")
	current_effective=M67.effective
	if current_candidate.is_empty() or DisplayServer.get_name()!="headless" or current_effective.m67.growth_profile!="C":quit(2);return
	proof_stamp=read_dict(report_path.get_base_dir()+"/identity.json")
	current_job={"tag":str(current_candidate.id)+"-C","level":str(current_candidate.id),"growth_profile":"C"}
	if proof_stamp.get("candidate_id","")!=current_candidate.candidate_id or proof_stamp.get("effective_id","")!=current_effective.effective_id:quit(2);return
	var runs:Array=[]
	if current_candidate.id!="G035":quit(2);return
	var variants:Array=["order_crossfire","order_splash","order_fortify","order_screen"]
	for variant:String in variants:
		runs.append(one_attempt(variant))
		print("M67 specialization ",current_candidate.id," ",variant," ",runs.back().get("outcome","?")," folds=",runs.back().get("special_goal",{}))
		await process_frame
	var recovery:Array=[rescue_probe(false),rescue_probe(true)]
	var failed:Array=current_checks.filter(func(q):return not q.ok)
	var receipt:Dictionary=proof_stamp.duplicate(true)
	receipt.loaded=last_model!=null;receipt.goal_kind=current_candidate.goal.kind
	receipt.technical_pass=receipt.loaded and failed.is_empty()
	receipt.gate_failures=failed.map(func(q):return q.check);receipt.assertion_count=current_checks.size()
	receipt.scope="normal C-budget supplement; not routine, not human play"
	receipt.runs=runs;receipt.recovery=recovery;receipt.complete=true
	var output:=FileAccess.open(report_path,FileAccess.WRITE)
	if output:output.store_string(JSON.stringify(receipt,"\t"));output.close()
	quit(0 if receipt.technical_pass else 1)
