extends "res://tests/m67_counterstrategy.gd"
## Separate G200 supplemental route/paid-skill strategy.
func reinforce(m,variant:String,wi:int,ledger:Dictionary)->void:
	var b:Dictionary=m.state.battle
	if wi==0 and current_candidate.id=="G200":
		# All opening prices fit 14 natural initial + 5 real harvest.
		var exact:Array=[["mushroom",47],["longneck",100],["bigmouth",45],["bigmouth",85],["healer",63],["healer",55]]
		if variant=="boss_high_sniper":exact=[["longneck",47],["mushroom",100],["bigmouth",62],["bigmouth",85],["healer",63],["healer",55]]
		if variant=="boss_double_splash":exact=[["mushroom",47],["mushroom",100],["bigmouth",85],["healer",63],["healer",55]]
		verify(b.food>=19,"normal G200 14 plus actual first harvest 5")
		for foot:Array in exact:recruit_at(m,foot[0],int(foot[1]),ledger,true)
		return
	var boss_wave:int=int(current_candidate.goal.special.boss_wave)-1
	var reserve:=2 if wi==boss_wave and ("whistle_focus" in b.tools or "bean_bomb" in b.tools) else 0
	# Healer/close guard replacements preferred before another costly ranged unit.
	var lay:Dictionary=m.m1_layout()
	if current_candidate.id=="G200" and wi>=1:
		var anchors:Array=[["healer",63],["healer",55],["bigmouth",45],["bigmouth",85]]
		if variant=="boss_high_sniper":anchors[2]=["bigmouth",62]
		var fire:Array=[["mushroom",47],["longneck",100]] if variant=="boss_crossfire" else [["longneck",47],["mushroom",100]] if variant=="boss_high_sniper" else [["mushroom",47],["mushroom",100]]
		# Do not replace every damaged live guard. Real occupancy locks are authoritative.
		for anchor:Array in anchors:
			var pad:int=lay.cell_to_pad.get(int(anchor[1]),-1)
			var live:bool=b.guardians.any(func(g):return g.pad==pad and g.hp>0)
			if not live and b.food-reserve>=int(m.definition(anchor[0]).cost):recruit_at(m,anchor[0],int(anchor[1]),ledger)
		for anchor:Array in fire:
			var pad:int=lay.cell_to_pad.get(int(anchor[1]),-1)
			if not b.guardians.any(func(g):return g.pad==pad and g.hp>0) and b.food-reserve>=int(m.definition(anchor[0]).cost):recruit_at(m,anchor[0],int(anchor[1]),ledger)
	# Pay evolutions of actual ranged guards, and prefer tier II if they survived.
	if wi>=2 and b.food-reserve>=4:
		var legal:Array=b.guardians.filter(func(g):return g.hp>0 and g.actor in ["mushroom","longneck","deepseek"] and m.eligible(g))
		legal.sort_custom(func(a,z):return m.tier(a.id)>m.tier(z.id))
		for g:Dictionary in legal:
			var q:Array=m.quote(g.id)
			if q.is_empty():continue
			var before:int=b.food
			if m.train(q):
				var tier:int=m.tier(g.id)
				ledger["E"+str(tier)]+=before-int(b.food)
				ledger.evolutions.append([g.actor,g.id,tier,before-int(b.food)])
				break
	for count:int in 12:
		if b.food-reserve<2:break
		var alive:Array=b.guardians.filter(func(g):return g.hp>0)
		var attackers:Array=alive.filter(func(g):return g.actor in ["mushroom","longneck","deepseek"])
		var actors:Array=["longneck","mushroom","deepseek","bigmouth"]
		if attackers.size()>2 and alive.filter(func(g):return g.actor=="healer").size()*4<alive.size():actors.append("healer")
		var best:Dictionary={}
		for actor:String in actors:
			var choice:=score_offer(m,actor,reserve)
			if choice.is_empty():continue
			if actor=="healer":choice.score*=0.3
			if actor=="bigmouth":choice.score*=0.65
			if actor=="longneck":choice.score*=1.8
			if actor=="mushroom" and variant=="boss_double_splash":choice.score*=1.6
			if actor=="deepseek":choice.score*=1.2
			if best.is_empty() or float(choice.score)>float(best.score):best=choice
		if best.is_empty() or float(best.score)<=0.0 or not recruit_at(m,best.actor,int(best.cell),ledger):break

func one_attempt(variant:String)->Dictionary:
	var start_checks:int=current_checks.size()
	var m=model_for("","N")
	if m==null:return {"variant":variant,"outcome":"not_loaded"}
	var b:Dictionary=m.state.battle
	var open:Dictionary=model_opening.duplicate(true)
	var boss_wave:int=int(current_candidate.goal.special.boss_wave)-1
	var equipped:Array=["whistle_focus" if m.tool_open("whistle_focus") else "","bean_bomb" if m.tool_open("bean_bomb") else ""]
	m.equip_tools(equipped)
	var boss_record:Dictionary={"seen":false,"min_hp":-1,"max_px":0.0,"first_tick":-1,"kill_tick":-1,"boss_defeated":false}
	var boss_id:=-999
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
			if wi==boss_wave:
				for e:Dictionary in b.enemies:
					if not e.has("boss"):continue
					if not boss_record.seen:
						boss_record.seen=true;boss_record.first_tick=ticks
						boss_record.min_hp=int(e.hp);boss_id=int(e.id)
					boss_record.min_hp=mini(int(boss_record.min_hp),int(e.hp))
					boss_record.max_px=maxf(float(boss_record.max_px),float(e.distance))
			if wi==boss_wave and ticks%8==0 and b.commands_left>0 and b.food>=m.ACTIVE_SKILL_FOOD_COST:
				for e:Dictionary in b.enemies:
					if not e.has("boss"):continue
					var target:Vector2=m.enemy_position(e)
					var before:int=b.food
					var who:=""
					# Drum beats are valuable only with several actual firing guardians.
					if "bean_bomb" in b.tools:
						var at_best:=Vector2.INF;var count_best:=1
						for g:Dictionary in b.guardians:
							if g.hp<=0 or g.actor in ["healer","bell","fog"]:continue
							var pos:Vector2=m.pad_position(g.pad)
							var units:Array=m.tool_preview("bean_bomb",pos)
							var n:int=units.filter(func(u):return u.hp>0 and u.actor in ["mushroom","longneck","deepseek","bigmouth"] and m.pad_position(u.pad).distance_to(target)<=float(m.guardian_stats(u).radius)).size()
							if n>count_best:count_best=n;at_best=pos
						if at_best!=Vector2.INF and m.use_tool("bean_bomb",at_best):who="bean_bomb"
					if who=="" and "whistle_focus" in b.tools and m.tool_preview("whistle_focus",target,e.id).any(func(u):return u.id==e.id):
						# Prefer killing damage late or first damage of the actual boss.
						if int(e.hp)<=120 or float(e.distance)>0.72*m.path_length(e.lane):
							if m.use_tool("whistle_focus",target,e.id):who="whistle_focus"
					if who!="":
						ledger.tools+=before-int(b.food)
						ledger.casts.append([ticks,who,int(e.id),before-int(b.food),int(e.hp)])
						break
			m.events.clear()
			m.tick();ticks+=1
			if wi==boss_wave and boss_record.seen:
				if b.goal.get("boss_defeated",false) and boss_record.kill_tick<0:boss_record.kill_tick=ticks;boss_record.boss_defeated=true;boss_record.min_hp=0

		verify(ticks<8000,"finite real battle")
		var cards:=Rosters._choose_cards_v4(self,m,[],["longneck","mushroom","deepseek","bigmouth","healer"])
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
	r.special_goal.boss=boss_record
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
	current_candidate=M67.read(self,"m67_boss_counterstrategy")
	current_effective=M67.effective
	if current_candidate.is_empty() or DisplayServer.get_name()!="headless" or current_effective.m67.growth_profile!="C":quit(2);return
	proof_stamp=read_dict(report_path.get_base_dir()+"/identity.json")
	current_job={"tag":str(current_candidate.id)+"-C","level":str(current_candidate.id),"growth_profile":"C"}
	if proof_stamp.get("candidate_id","")!=current_candidate.candidate_id or proof_stamp.get("effective_id","")!=current_effective.effective_id:quit(2);return
	var runs:Array=[]
	if current_candidate.goal.kind!="boss":quit(2);return
	var variants:Array=["boss_crossfire","boss_high_sniper","boss_double_splash"]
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
