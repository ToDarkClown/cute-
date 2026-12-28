extends "res://tests/m67_generic_counterstrategy.gd"
## Independent, normal-budget support exploration; no angle/HP/food/enemy edits.
## A missed route, an untriggered purchase and a defeat are valid outcomes.
const SUPPORT_PLANS={
	"G227":{
		"fog_runner_cover":{"cards":["fog_runner"],"support":["fog"],"field":[["longneck",38],["mushroom",68],["bigmouth",82],["bigmouth",70],["fog",79],["healer",69]]},
		"fog_corridor_bend":{"cards":["fog_corridor"],"support":["fog"],"field":[["mushroom",38],["longneck",69],["bigmouth",40],["bigmouth",84],["fog",39],["healer",70]]},
		"duet_mycelium":{"cards":["mushroom_mat","bell_duet"],"support":["bell","mushroom"],"field":[["mushroom",38],["longneck",39],["bigmouth",68],["bell",69],["healer",70],["bigmouth",82]]},
	},
	"G291":{
		"healer_relay_cluster":{"cards":["healer_relay"],"support":["healer"],"field":[["longneck",69],["mushroom",65],["bigmouth",64],["bigmouth",66],["healer",35]]},
		"healer_leaf_crossing":{"cards":["healer_leaf"],"support":["healer"],"field":[["mushroom",69],["longneck",39],["bigmouth",68],["bigmouth",64],["healer",65]]},
		"bell_watch_line":{"cards":["bell_watch"],"support":["bell"],"field":[["mushroom",66],["longneck",69],["bigmouth",64],["bigmouth",68],["bell",65],["healer",35]]},
	}
}

func live_count(m,actors:Array)->int:
	var b:Dictionary=m.state.battle
	return b.guardians.filter(func(g):return g.hp>0 and g.actor in actors).size()

func reinforce_support(m,variant:String,wi:int,ledger:Dictionary)->void:
	var b:Dictionary=m.state.battle
	var plan:Dictionary=SUPPORT_PLANS[current_candidate.id][variant]
	if wi==0:
		# These are real free cells selected from the accepted frozen map, never
		# a grant or relocation. The offensive core is bought first.
		for foot:Array in plan.field:
			var placed:bool=recruit_at(m,str(foot[0]),int(foot[1]),ledger)
			if not placed:
				ledger.missed_opening.append({"actor":foot[0],"cell":foot[1],"food":b.food})
	else:
		# A surviving frontline takes priority over an extra support or upgrade.
		# Only buy an actual eligible route after minimum coverage is standing.
		var attackers:int=live_count(m,DIRECT)
		var screens:int=live_count(m,["bigmouth"])
		if attackers>=2 and screens>=1 and b.hp>4 and b.food>=6:
			var choices:Array=b.guardians.filter(func(g):return g.hp>0 and m.route_for(g.id) in plan.cards and m.eligible(g))
			choices.sort_custom(func(a,z):return m.tier(a.id)<m.tier(z.id) if m.tier(a.id)!=m.tier(z.id) else a.id<z.id)
			for g:Dictionary in choices:
				var q:Array=m.quote(g.id)
				if q.is_empty():continue
				var before:int=b.food
				if not m.train(q):continue
				var cost:int=before-int(b.food)
				var tier:int=m.tier(g.id)
				verify(cost==4 and int(b.food)>=0,"actual four-grain support evolution payment")
				ledger["E"+str(tier)]+=cost
				ledger.evolutions.append([g.actor,g.id,tier,cost])
				ledger.paid_routes.append(m.route_for(g.id))
				break
		# Replace a missing intended support by normal legal recruitment, not a
		# synthetic copy. Leave two grains for defense. Original seats are used
		# only if usable in the real current model.
		if live_count(m,DIRECT)>=2 and live_count(m,["bigmouth"])>=1 and b.hp>4:
			for actor:String in plan.support:
				if live_count(m,[actor])>0 or not m.can_recruit(actor) or b.food<int(m.definition(actor).cost)+2:continue
				for foot:Array in plan.field:
					if foot[0]==actor and recruit_at(m,actor,int(foot[1]),ledger):break
	# Existing real dynamic legal coverage policy fills the remaining budget,
	# without promising there will be food left for the requested evolution.
	super.reinforce(m,"protected_anchor" if wi%2==0 else "guard_screen",wi,ledger)

func choose_support_cards(m,variant:String,ledger:Dictionary)->Array:
	var b:Dictionary=m.state.battle
	var targets:Array=SUPPORT_PLANS[current_candidate.id][variant].cards
	var payouts:Array=[]
	for _i:int in range(12):
		if b.phase!="reward":break
		var source:String=str(b.reward_queue[0].source)
		var routes:Array=m.current_route_options()
		var candidates:Array=b.candidates.duplicate()
		var chosen:String=""
		# Recovery wins over a targeted route if the actual warehouse is already
		# low and repair is offered. Otherwise prefer a legitimate offered route.
		if b.hp<=3 and "repair" in candidates:chosen="repair"
		for want:String in targets:
			if chosen=="": 
				if want in routes:chosen=want
		if chosen=="":
			for ordinary:String in ["field_rations","repair","herbs","wide_heal","thick_hide","leaf_edge","bite","tidal_power"]:
				if ordinary in candidates and ordinary not in routes:
					chosen=ordinary
					break
		if chosen=="":
			for ordinary in candidates:
				if ordinary not in routes:chosen=str(ordinary);break
		var ok:bool=m.choose_upgrade(chosen,source) if chosen!="" else m.decline_balance_reward(source)
		ledger.card_offers.append({"source":source,"route_options":routes.duplicate(),"candidates":candidates,"desired":targets.duplicate(),"decision":chosen if chosen!="" else "PASS","applied":ok})
		payouts.append([source,chosen,ok])
		verify(ok,"legal offered card or normal pass "+source)
		if not ok:break
		if b.phase!="reward":break
	return payouts

func one_attempt(variant:String)->Dictionary:
	var start_checks:int=current_checks.size()
	var m=model_for("","N")
	if m==null:return {"variant":variant,"outcome":"not_loaded"}
	var b:Dictionary=m.state.battle
	var open:Dictionary=model_opening.duplicate(true)
	var plan:Dictionary=SUPPORT_PLANS[current_candidate.id][variant]
	choose_tools(m,variant)
	var wave_rows:Array=[]
	var bins:Dictionary={}
	var seen:Dictionary={}
	for wi:int in range(m.level().waves.size()):
		b=m.state.battle
		if b.phase!="prep":break
		var ledger:Dictionary={"opening":int(b.food),"hp_before":[int(b.hp)],"wave":wi+1,"harvest":0,"recruit":0,"unseal":0,"opened":[],"tools":0,"E1":0,"E2":0,"placements":[],"evolutions":[],"paid_routes":[],"farm_actions":[],"casts":[],"missed_opening":[],"card_offers":[]}
		FarmPolicy.tend(m,wi,"spread",ledger.farm_actions)
		for op:Array in ledger.farm_actions:
			if op[0]=="harvest":ledger.harvest+=int(op[2])
		reinforce_support(m,variant,wi,ledger)
		ledger.field=snapshot_units(m)
		# The player starts with exactly the native C packet's current resources.
		if not m.start_wave():
			verify(false,"real start W%d: %s"%[wi+1,m.last_error])
			break
		ledger.direct_queue_count=m.wave_queue().size()
		verify(ledger.direct_queue_count>=15,"actual direct queue minimum")
		var ticks:int=0
		while b.phase=="battle" and ticks<8000:
			for e:Dictionary in b.enemies:
				if not seen.has(e.id):
					SpawnProof.observe(m,b,e,bins)
					seen[e.id]=true
			cast_if_needed(m,wi,ticks,ledger)
			m.events.clear()
			m.tick()
			ticks+=1
		verify(ticks<8000,"finite actual battle")
		var cards:Array=choose_support_cards(m,variant,ledger)
		b=m.state.battle
		if b.phase=="goal":
			var late_actions:Array=[]
			FarmPolicy.tend(m,wi,"spread",late_actions)
			for op:Array in late_actions:
				if op[0]=="harvest":ledger.harvest+=int(op[2])
			ledger.farm_actions.append_array(late_actions)
			m.complete_goal()
		ledger.rewards=cards
		ledger.closing=int(b.food)
		ledger.ticks=ticks
		ledger.hp_after=[int(b.hp)]
		ledger.other_net=ledger.closing-ledger.opening-ledger.harvest+ledger.recruit+ledger.unseal+ledger.tools+ledger.E1+ledger.E2
		ledger.phase=b.phase
		ledger.after_field=snapshot_units(m)
		verify(ledger.closing>=0,"nonnegative real food after wave")
		wave_rows.append(ledger)
		if b.phase in ["defeat","victory"]:break
	m.settle_trial()
	for bin:Dictionary in bins.values():verify(int(bin.mismatches)==0,"actual direct birth HP rule")
	var r:Dictionary={"variant":variant,"profile":"support_"+variant,"growth_profile":"C","growth_id":proof_stamp.get("growth_id",""),
		"category":"specialized-legal-C-model","outcome":b.phase,"phase":b.phase,"hp":b.hp,"goal":b.goal.duplicate(true),
		"opening":open,"special_goal":{"kind":current_candidate.goal.kind},"targeted_routes":plan.cards.duplicate(),
		"waves":wave_rows,"spawn_hp_bins":bins,"settlement":{"coins":m.state.profile.coins,"cleared":current_candidate.id in m.state.profile.cleared,"paid_treasure":m.paid}}
	if m.combat.has_method("m67_contribution_report"):
		r.evolution_contributions=m.combat.m67_contribution_report()
		var expected_schema:String="m8.evolution-evidence/1" if m.m8_enabled else "m67.evolution-evidence/1"
		verify(r.evolution_contributions.get("schema","")==expected_schema and r.evolution_contributions.get("violations",[]).is_empty(),"actual evolution receipt valid")
	if b.phase=="defeat":
		var failed_wave:int=b.wave
		var coins:int=m.state.profile.coins
		var allowed:bool=m.can_retry_wave()
		var retried:bool=m.retry_wave() if allowed else false
		r.retry={"allowed":allowed,"applied":retried,"failed_wave":failed_wave+1,"actual_wave":m.state.battle.wave+1,"phase":m.state.battle.phase,"coins_unchanged":coins==int(m.state.profile.coins)}
		verify(retried and failed_wave==m.state.battle.wave and r.retry.coins_unchanged,"actual defeat retry without coins")
	elif b.phase=="victory":
		var coins:int=m.state.profile.coins
		verify(not m.settle() and int(m.state.profile.coins)==coins,"duplicate victory income refused")
	else:verify(false,"support strategy did not reach terminal")
	r.gate_failures=current_checks.slice(start_checks).filter(func(q):return not q.ok).map(func(q):return q.check)
	return r

func run()->void:
	M67=load("res://tests/m67_input.gd")
	current_candidate=M67.read(self,"m67_support_counterstrategy")
	current_effective=M67.effective
	if current_candidate.is_empty() or DisplayServer.get_name()!="headless" or current_effective.m67.growth_profile!="C":quit(2);return
	proof_stamp=read_dict(report_path.get_base_dir()+"/identity.json")
	current_job={"tag":str(current_candidate.id)+"-C","level":str(current_candidate.id),"growth_profile":"C"}
	if proof_stamp.get("candidate_id","")!=current_candidate.candidate_id or proof_stamp.get("effective_id","")!=current_effective.effective_id or not SUPPORT_PLANS.has(current_candidate.id):quit(2);return
	var variants:Array=proof_stamp.get("variants",[])
	if variants.is_empty() or variants.size()>3:quit(2);return
	var seen_variants:Array=[]
	for variant:String in variants:
		if not SUPPORT_PLANS[current_candidate.id].has(variant) or variant in seen_variants:quit(2);return
		seen_variants.append(variant)
	var runs:Array=[]
	for variant:String in variants:
		runs.append(one_attempt(variant))
		print("M67 support ",current_candidate.id," ",variant," ",runs.back().get("outcome","?")," hp=",runs.back().get("hp",-1))
		await process_frame
	var failed:Array=current_checks.filter(func(q):return not q.ok)
	var receipt:Dictionary=proof_stamp.duplicate(true)
	receipt.loaded=last_model!=null
	receipt.goal_kind=current_candidate.goal.kind
	receipt.technical_pass=receipt.loaded and failed.is_empty()
	receipt.gate_failures=failed.map(func(q):return q.check)
	receipt.assertion_count=current_checks.size()
	receipt.scope="normal C-budget support supplement, not routine or human play; missed choice or untriggered effect is not an engine failure"
	receipt.runs=runs
	receipt.complete=true
	var output:=FileAccess.open(report_path,FileAccess.WRITE)
	if output:output.store_string(JSON.stringify(receipt,"\t"));output.close()
	quit(0 if receipt.technical_pass else 1)
