extends "res://tests/m67_qa_runner.gd"
## Supplementary real C-budget strategies; never counted as a routine policy.
## No direct writes to battle food, HP, enemies, actor ownership, or growth.
const Skills=preload("res://scripts/garden_guard/s5_campaign_skills.gd")
const SpawnProof=preload("res://tests/m45_v5_spawn_observation.gd")
const Seals=preload("res://scripts/garden_guard/s7_grain_pads.gd")
var proof_stamp:Dictionary={}

func snapshot_units(m)->Array:
	var out:Array=[]
	for g:Dictionary in m.state.battle.guardians:
		if g.hp<=0:continue
		out.append({"actor":g.actor,"cell":m.m1_layout().pad_to_cell[g.pad],"id":g.id,"hp":g.hp,"tier":m.tier(g.id)})
	return out

func recruit_at(m,actor:String,cell:int,ledger:Dictionary,required:bool=false)->bool:
	var lay:Dictionary=m.m1_layout()
	var pad:int=int(lay.cell_to_pad.get(cell,-1))
	if pad<0 or not m.can_recruit(actor) or m.placement_error(actor,pad)!="":
		if required:verify(false,"illegal opening placement %s at %d"%[actor,cell])
		return false
	var b:Dictionary=m.state.battle
	var before:int=b.food
	if not m.place(actor,pad):
		if required:verify(false,"real opening placement rejected")
		return false
	var cost:=before-int(b.food)
	verify(cost>=0 and b.food>=0,"actual recruit transaction nonnegative")
	ledger.recruit+=cost
	ledger.placements.append([actor,cell,pad,cost,b.food])
	return true

func weak_lane(b:Dictionary)->int:
	if b.goal.kind!="dual":return 0
	return 1 if int(b.goal.hp[1])<=int(b.goal.hp[0]) else 0

func samples(m,lane:int)->Array:
	var length_:float=m.path_length(lane)
	var count:=maxi(8,ceili(length_/28.0))
	var result:Array=[]
	for i:int in range(1,count):
		result.append(m.enemy_position({"lane":lane,"distance":length_*float(i)/count}))
	return result

func score_offer(m,actor:String,reserve:int)->Dictionary:
	var b:Dictionary=m.state.battle
	if not m.can_recruit(actor) or int(m.definition(actor).cost)>int(b.food)-reserve:return {}
	var weak:=weak_lane(b)
	var lay:Dictionary=m.m1_layout()
	var lane_points:Array=[]
	for lane:int in b.route.paths.size():lane_points.append(samples(m,lane))
	var live:Array=b.guardians.filter(func(g):return g.hp>0)
	var stat:Dictionary=m.stats(actor)
	var high_radius:float=m.guardian_stats({"actor":actor,"id":-1,"pad":int(b.route.get("highground_pad",-1))}).radius
	var detail:Dictionary={}
	var cover:Array=[]
	for g:Dictionary in live:
		var gs:Dictionary=m.guardian_stats(g)
		detail[g.id]={"point":m.pad_position(g.pad),"max_hp":int(gs.hp),"radius":float(gs.radius)}
		if g.actor not in ["healer","bell","fog"]:cover.append(detail[g.id])
	var lane_counts:Array=[]
	for lane:int in lane_points.size():
		var counts:Array=[]
		for at:Vector2 in lane_points[lane]:
			var n:=0
			for c:Dictionary in cover:
				if at.distance_to(c.point)<=float(c.radius):n+=1
			counts.append(n)
		lane_counts.append(counts)
	var best:Dictionary={}
	for pid:int in lay.pad_to_cell.size():
		if m.placement_error(actor,pid)!="":continue
		var radius:float=float(stat.radius)
		if pid==int(b.route.get("highground_pad",-1)):
			radius=high_radius
		var point:Vector2=m.pad_position(pid)
		var score:=0.0
		if actor=="healer":
			for g:Dictionary in live:
				if str(g.actor) in ["healer","bell"]:continue
				if point.distance_to(detail[g.id].point)>radius:continue
				var deficit:float=maxf(0.0,1.0-float(g.hp)/float(maxi(1,int(detail[g.id].max_hp))))
				score+=0.8+2.0*deficit
				for ally:Dictionary in live:
					if ally.actor=="healer" and Vector2(detail[ally.id].point).distance_to(detail[g.id].point)<float(detail[ally.id].radius):score-=0.6
		else:
			for lane:int in lane_points.size():
				var pts:Array=lane_points[lane]
				for i:int in pts.size():
					var p:Vector2=pts[i]
					var dist:=p.distance_to(point)
					if dist>radius:continue
					var weight:float=(1.0+1.9*float(i)/maxi(1,pts.size()-1))*(1.8 if lane==weak else 1.0)
					var coverage:int=lane_counts[lane][i]
					score+=weight/(0.75+float(coverage))*28.0/maxi(100,pts.size()*28)
			if actor=="bigmouth":score*=0.72
		if best.is_empty() or score>float(best.score):best={"cell":int(lay.pad_to_cell[pid]),"score":score,"actor":actor}
	return best

func reinforce(m,variant:String,wi:int,ledger:Dictionary)->void:
	var b:Dictionary=m.state.battle
	var reserve:=0
	if b.goal.kind=="dual" and "store_bolt" in b.tools and int(b.goal.hp.min())<=2:reserve=2
	if current_candidate.id=="G278":
		if wi==0:
			# 13 opening + 5 real harvest = 18; five distinct free footprints.
			var exact:Array=[["mushroom",54],["deepseek",34],["deepseek",85],["bigmouth",33],["bigmouth",86]]
			match variant:
				"protected_south":exact=[["mushroom",54],["deepseek",34],["deepseek",85],["healer",67],["bigmouth",86]]
				"protected_mid":exact=[["mushroom",54],["deepseek",85],["bigmouth",33],["bigmouth",35],["bigmouth",86],["healer",67]]
				"protected_two":exact=[["deepseek",34],["deepseek",85],["bigmouth",33],["bigmouth",86],["healer",51],["healer",67],["bigmouth",54]]
				"protected_mushroom_dual":exact=[["mushroom",54],["deepseek",85],["healer",51],["healer",67],["bigmouth",33],["bigmouth",86]]
			verify(b.food>=18,"normal C opening harvested enough for agreed draft")
			for foot:Array in exact:recruit_at(m,foot[0],int(foot[1]),ledger,true)
			return
		if wi==1:
			var second:Array=[["bigmouth",81],["healer",67],["bigmouth",35]] if variant=="lane_bastions" else [["deepseek",81],["healer",53 if variant=="repair_reserve" else 67]]
			match variant:
				"protected_south":second=[["bigmouth",33],["healer",51],["bigmouth",81]]
				"protected_mid":second=[["deepseek",34],["healer",51]]
				"protected_two":second=[] # real weakest-lane selection and support need
				"protected_mushroom_dual":second=[["deepseek",34],["bigmouth",35]]
			for foot:Array in second:
				if b.food-int(m.definition(foot[0]).cost)>=reserve:recruit_at(m,foot[0],int(foot[1]),ledger)
			# Use actual priority after the second-wave handcrafted buys.
	# Legal paid evolution in one strategy, no direct tier/stat changes.
	if wi>=2 and variant in ["evolution_hybrid","protected_mushroom_dual"] and b.food-reserve>=4:
		var guards:Array=b.guardians.filter(func(g):return g.hp>0 and m.eligible(g))
		guards.sort_custom(func(a,z):return m.tier(a.id)>m.tier(z.id))
		for g:Dictionary in guards:
			if g.actor in ["mushroom","deepseek","longneck","bigmouth"] and not m.quote(g.id).is_empty():
				var before:int=b.food
				if m.train(m.quote(g.id)):
					var tier:int=m.tier(g.id)
					ledger["E"+str(tier)]+=before-int(b.food)
					ledger.evolutions.append([g.actor,g.id,tier,before-int(b.food)])
					break
	# Supplemental ordinary defense on weakest lane. Choose only actual legal free cells;
	# no field relocation. Protect support first/late according to chosen policy.
	for count:int in 12:
		if b.food-reserve<2:break
		var actors:Array=["deepseek","mushroom","longneck","bigmouth"]
		var healer_n:int=b.guardians.filter(func(g):return g.hp>0 and g.actor=="healer").size()
		var alive_n:int=b.guardians.filter(func(g):return g.hp>0).size()
		if healer_n*5<alive_n and wi>0:actors.append("healer")
		var best:Dictionary={}
		for actor:String in actors:
			var choice:=score_offer(m,actor,reserve)
			if choice.is_empty():continue
			if actor=="healer":choice.score*=0.8 if variant=="lane_bastions" else 1.2
			if actor=="deepseek" and variant=="repair_reserve":choice.score*=1.25
			if actor=="mushroom" and variant=="evolution_hybrid":choice.score*=1.2
			if actor=="bigmouth" and variant=="lane_bastions":choice.score*=1.25
			if best.is_empty() or float(choice.score)>float(best.score):best=choice
		if best.is_empty() or float(best.score)<=0.0 or not recruit_at(m,best.actor,int(best.cell),ledger):break

func one_attempt(variant:String)->Dictionary:
	var start_checks:int=current_checks.size()
	var m=model_for("","N")
	if m==null:return {"variant":variant,"outcome":"not_loaded"}
	var b:Dictionary=m.state.battle
	var open:Dictionary=model_opening.duplicate(true)
	var can_tool:bool=m.tool_open("store_bolt")
	if can_tool:m.equip_tools(["","store_bolt"])
	var wave_rows:Array=[]
	var bins:Dictionary={}
	var seen:Dictionary={}
	for wi:int in m.level().waves.size():
		b=m.state.battle
		if b.phase!="prep":break
		var ledger:Dictionary={"opening":int(b.food),"hp_before":b.goal.hp.duplicate() if b.goal.kind=="dual" else [int(b.hp)],"wave":wi+1,"harvest":0,"recruit":0,"tools":0,"E1":0,"E2":0,"placements":[],"evolutions":[],"farm_actions":[],"casts":[]}
		if Raid.awaiting(b):
			Raid.choose(m,"north");Raid.arrive(m)
		FarmPolicy.tend(m,wi,"spread",ledger.farm_actions)
		for op:Array in ledger.farm_actions:
			if op[0]=="harvest":ledger.harvest+=int(op[2])
		reinforce(m,variant,wi,ledger)
		ledger.field=snapshot_units(m)
		if not m.start_wave():
			verify(false,"real start W%d: %s"%[wi+1,m.last_error]);break
		var ticks:=0
		while b.phase=="battle" and ticks<8000:
			for e:Dictionary in b.enemies:
				if not seen.has(e.id):
					SpawnProof.observe(m,b,e,bins)
					seen[e.id]=true
			# Full first-wave investment in defense, never spends six on focus.
			if wi>0 and ticks%12==0 and "store_bolt" in b.tools and b.commands_left>0 and b.food>=m.ACTIVE_SKILL_FOOD_COST:
				var k:=weak_lane(b)
				var hp:int=int(b.goal.hp[k]) if b.goal.kind=="dual" else int(b.hp)
				if hp<=2:
					var before:int=b.food
					if m.use_tool("store_bolt",Skills.objective_feedback(m,k)):
						ledger.tools+=before-int(b.food)
						ledger.casts.append([ticks,"store_bolt",k,before-int(b.food),hp])
			m.events.clear()
			m.tick();ticks+=1
		verify(ticks<8000,"finite real battle")
		var cards:=Rosters._choose_cards_v4(self,m,[],["mushroom","deepseek","bigmouth","longneck","healer"])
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
		ledger.other_net=ledger.closing-ledger.opening-ledger.harvest+ledger.recruit+ledger.tools+ledger.E1+ledger.E2
		ledger.phase=b.phase;ledger.after_field=snapshot_units(m)
		wave_rows.append(ledger)
		if b.phase in ["defeat","victory"]:break
	m.settle_trial()
	for bin:Dictionary in bins.values():verify(int(bin.mismatches)==0,"actual direct birth HP rule")
	var r:Dictionary={"variant":variant,"outcome":b.phase,"phase":b.phase,"hp":b.hp,"goal":b.goal.duplicate(true),
		"profile":"supplement_"+variant,"growth_profile":"C","growth_id":proof_stamp.get("growth_id",""),"category":"specialized-legal-C-model",
		"opening":open,"special_goal":{"kind":current_candidate.goal.kind,"dual_hp":b.goal.hp.duplicate() if b.goal.kind=="dual" else []},
		"waves":wave_rows,"spawn_hp_bins":bins,"settlement":{"coins":m.state.profile.coins,"cleared":current_candidate.id in m.state.profile.cleared,"paid_treasure":m.paid}}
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
	else:verify(false,"supplement did not reach terminal")
	r.gate_failures=current_checks.slice(start_checks).filter(func(q):return not q.ok).map(func(q):return q.check)
	return r

func run()->void:
	M67=load("res://tests/m67_input.gd")
	current_candidate=M67.read(self,"m67_counterstrategy")
	current_effective=M67.effective
	if current_candidate.is_empty() or DisplayServer.get_name()!="headless" or current_effective.m67.growth_profile!="C":quit(2);return
	proof_stamp=read_dict(report_path.get_base_dir()+"/identity.json")
	current_job={"tag":str(current_candidate.id)+"-C","level":str(current_candidate.id),"growth_profile":"C"}
	if proof_stamp.get("candidate_id","")!=current_candidate.candidate_id or proof_stamp.get("effective_id","")!=current_effective.effective_id:quit(2);return
	var runs:Array=[]
	var group:String=str(proof_stamp.get("group","exact"))
	if group not in ["exact","protected"]:quit(2);return
	var variants:Array=["protected_south","protected_mid","protected_two","protected_mushroom_dual"] if group=="protected" else ["lane_bastions","repair_reserve","evolution_hybrid"]
	for variant:String in variants:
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
