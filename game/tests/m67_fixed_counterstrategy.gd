extends "res://tests/m67_generic_counterstrategy.gd"
## Read a signed immutable tactical draft per G identity. Every action is
## an actual legal normal-grain transaction; no generated data rewrites.
var tactical_plan:Dictionary={}
var active_variant:Dictionary={}

func living_at(m,cell:int)->bool:
	var pad:int=int(m.m1_layout().cell_to_pad.get(cell,-1))
	return m.state.battle.guardians.any(func(g):return g.pad==pad and g.hp>0)

func applies(m,row:Dictionary,wi:int,budget:int)->bool:
	var b:Dictionary=m.state.battle
	if int(row.get("from_wave",1))>wi+1 or int(row.get("until_wave",999))<wi+1:return false
	if int(row.get("max_hp",99))<int(b.hp) or int(row.get("min_hp",0))>int(b.hp):return false
	if budget<int(row.get("min_food",0)):return false
	for cell:int in row.get("alive_all",[]):
		if not living_at(m,cell):return false
	if not row.get("dead_any",[]).is_empty() and not row.dead_any.any(func(cell):return not living_at(m,int(cell))):return false
	return true

func pressure_reserve(b:Dictionary,wi:int,policy:String)->int:
	var ordinary:int=super.pressure_reserve(b,wi,policy)
	if wi+1>=int(active_variant.get("reserve_from_wave",3)) and "store_bolt" in b.tools and b.hp<=int(active_variant.get("reserve_health",4)):
		ordinary=maxi(ordinary,2)
	return ordinary

func choose_tools(m,policy:String)->void:
	var tools:Array=[]
	for id:String in active_variant.get("tools",["store_bolt","radish_aid"]):
		if tools.size()<2 and m.tool_open(id) and id not in tools:tools.append(id)
	while tools.size()<2:tools.append("")
	if not m.equip_tools(tools):verify(false,"real legal tactical tool selection")

func reinforce(m,variant:String,wi:int,ledger:Dictionary)->void:
	var b:Dictionary=m.state.battle
	var reserve:=pressure_reserve(b,wi,variant)
	var steps:Array=[]
	steps.append_array(active_variant.get("waves",{}).get(str(wi+1),[]))
	if wi>0:steps.append_array(active_variant.get("later",[]))
	ledger.plan_steps=[]
	for row:Dictionary in steps:
		var before:int=b.food
		if str(row.get("kind","recruit"))=="facility":
			var slot:int=row.slot;var fid:String=row.facility_id
			var required:bool=row.get("required",false)
			if not applies(m,row,wi,b.food-reserve):
				ledger.plan_steps.append(["facility",slot,fid,"condition_not_met"]);continue
			if b.facilities.any(func(f):return f.slot_id==slot and f.facility_id==fid):
				ledger.plan_steps.append(["facility",slot,fid,"already_installed"]);continue
			var quote:int=m.facility_quote(slot,fid)
			if not m.facilities_open() or quote>b.food-reserve:
				ledger.plan_steps.append(["facility",slot,fid,"unavailable",quote])
				if required:verify(false,"required actual facility unavailable")
				continue
			var ok:bool=m.equip_facility(slot,fid)
			if ok:
				var cost:int=before-int(b.food)
				verify(cost==quote,"actual facility debit agrees with native quote")
				ledger.facility_spend+=cost
				ledger.plan_steps.append(["facility",slot,fid,"paid",cost])
			elif required:verify(false,"actual facility transaction refused")
			continue
		var actor:String=row.actor;var foot:int=row.cell
		var required:bool=row.get("required",false)
		if not applies(m,row,wi,b.food-reserve):
			ledger.plan_steps.append([actor,foot,"condition_not_met"]);continue
		if living_at(m,foot):
			ledger.plan_steps.append([actor,foot,"occupied_by_live_guard"]);continue
		if b.food-reserve<int(m.definition(actor).cost):
			ledger.plan_steps.append([actor,foot,"insufficient_budget"])
			if required:verify(false,"required opening priced beyond actual food")
			continue
		var pad:int=int(m.m1_layout().cell_to_pad.get(foot,-1))
		# Only expressly authorized sealed feet can spend the extra two.
		if pad>=0 and m.m1_cell_state(foot)=="sealed" and bool(row.get("buy_seal",false)) and b.food-reserve>=int(m.definition(actor).cost)+2:
			var before_seal:int=b.food
			if Seals.buy(m,pad).is_empty():
				ledger.unseal+=before_seal-int(b.food)
				ledger.opened.append([foot,before_seal-int(b.food)])
		var ok:=recruit_at(m,actor,foot,ledger,required)
		ledger.plan_steps.append([actor,foot,"recruited" if ok else "unavailable",before-int(b.food)])
	if wi==0 and not bool(active_variant.get("fill_opening",false)):return
	if wi>0 and bool(active_variant.get("adaptive_fallback",true)):
		super.reinforce(m,str(active_variant.get("fallback","protected_anchor")),wi,ledger)

func select_variant(name:String)->void:
	for entry:Dictionary in tactical_plan.variants:
		if entry.name==name:active_variant=entry;return
	active_variant={}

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
		var ledger:Dictionary={"opening":int(b.food),"hp_before":b.goal.hp.duplicate() if b.goal.kind=="dual" else [int(b.hp)],"wave":wi+1,"harvest":0,"recruit":0,"unseal":0,"opened":[],"tools":0,"facility_spend":0,"facility_hits":[],"E1":0,"E2":0,"placements":[],"evolutions":[],"farm_actions":[],"casts":[]}
		if Raid.awaiting(b):
			var side:String="south" if variant in ["lane_clusters","guard_screen"] else "north"
			var ok:bool=Raid.choose(m,side)
			Raid.arrive(m)
			verify(ok,"actual counterraid target choice")
			ledger.counterraid=side
		FarmPolicy.tend(m,wi,"spread",ledger.farm_actions)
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
		var facility_start:int=b.report.get("facility_events",[]).size()
		ledger.facilities_before=b.facilities.duplicate(true)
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
			for ev:Dictionary in m.events:
				if ev.kind=="hit" and int(ev.get("from",0)) in [-2,-3,-4,-5,-6]:
					ledger.facility_hits.append({"tick":ticks,"source":int(ev.from),"to":int(ev.get("to",-1)),"actual_damage":int(ev.get("amount",0))})
			if wi==boss_wave and boss_record.seen:
				if b.goal.get("boss_defeated",false) and boss_record.kill_tick<0:boss_record.kill_tick=ticks;boss_record.boss_defeated=true;boss_record.min_hp=0

		verify(ticks<8000,"finite real battle")
		var priority:Array=["longneck","mushroom","deepseek","claude","bigmouth","healer"] if variant=="evolution_bank" else ["mushroom","deepseek","bigmouth","longneck","healer","claude"]
		var cards:=Rosters._choose_cards_v4(self,m,[],priority)
		b=m.state.battle
		if b.phase=="goal":
			var late_actions:Array=[]
			FarmPolicy.tend(m,wi,"spread",late_actions)
			for op:Array in late_actions:
				if op[0]=="harvest":ledger.harvest+=int(op[2])
			ledger.farm_actions.append_array(late_actions)
			m.complete_goal()
		ledger.rewards=cards;ledger.closing=int(b.food);ledger.ticks=ticks
		ledger.hp_after=b.goal.hp.duplicate() if b.goal.kind=="dual" else [int(b.hp)]
		ledger.other_net=ledger.closing-ledger.opening-ledger.harvest+ledger.recruit+ledger.unseal+ledger.tools+ledger.facility_spend+ledger.E1+ledger.E2
		ledger.phase=b.phase;ledger.after_field=snapshot_units(m)
		ledger.mechanism_events=b.report.get("mechanics",[]).slice(mech_start)
		ledger.facility_events=b.report.get("facility_events",[]).slice(facility_start)
		ledger.facilities_after=b.facilities.duplicate(true)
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
		r.outcome="resource_stalled";r.actual_phase="prep"
	else:verify(false,"supplement did not reach terminal")
	r.gate_failures=current_checks.slice(start_checks).filter(func(q):return not q.ok).map(func(q):return q.check)
	return r

func run()->void:
	M67=load("res://tests/m67_input.gd")
	current_candidate=M67.read(self,"m67_fixed_counterstrategy")
	current_effective=M67.effective
	if current_candidate.is_empty() or DisplayServer.get_name()!="headless" or current_effective.m67.growth_profile!="C":quit(2);return
	proof_stamp=read_dict(report_path.get_base_dir()+"/identity.json")
	current_job={"tag":str(current_candidate.id)+"-C","level":str(current_candidate.id),"growth_profile":"C"}
	if proof_stamp.get("candidate_id","")!=current_candidate.candidate_id or proof_stamp.get("effective_id","")!=current_effective.effective_id:quit(2);return
	var runs:Array=[]
	var path:=report_path.get_base_dir()+"/strategy.json"
	var sha:String=str(proof_stamp.get("plan_sha",""))
	if sha.length()!=64 or FileAccess.get_sha256(path)!=sha:quit(2);return
	tactical_plan=read_dict(path)
	if tactical_plan.get("schema")!="m67.tactical-plan/1" or tactical_plan.get("candidate_id")!=current_candidate.candidate_id or tactical_plan.get("effective_id")!=current_effective.effective_id:quit(2);return
	var input_sha:=""
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--strategy-sha="):input_sha=arg.trim_prefix("--strategy-sha=")
	if input_sha!=sha or tactical_plan.get("variants",[]).size()<2 or tactical_plan.variants.size()>4:quit(2);return
	for entry:Dictionary in tactical_plan.variants:
		var variant:String=entry.name
		select_variant(variant)
		runs.append(one_attempt(variant))
		print("M67 specialization ",current_candidate.id," ",variant," ",runs.back().get("outcome","?")," folds=",runs.back().get("special_goal",{}))
		await process_frame
	var failed:Array=current_checks.filter(func(q):return not q.ok)
	var receipt:Dictionary=proof_stamp.duplicate(true)
	receipt.loaded=last_model!=null;receipt.goal_kind=current_candidate.goal.kind
	receipt.technical_pass=receipt.loaded and failed.is_empty()
	receipt.gate_failures=failed.map(func(q):return q.check);receipt.assertion_count=current_checks.size()
	receipt.scope="normal C-budget supplement; not routine, not human play"
	receipt.runs=runs;receipt.complete=true
	var output:=FileAccess.open(report_path,FileAccess.WRITE)
	if output:output.store_string(JSON.stringify(receipt,"\t"));output.close()
	quit(0 if receipt.technical_pass else 1)
