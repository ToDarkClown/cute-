extends "res://tests/m67_counterstrategy.gd"
## General-purpose supplementary tactical exploration under the real C budget.
## Routes, legal cells, active goal, actor stats and field condition are read
## from the same model the player uses, not from a handcrafted ideal map.
const Scout=preload("res://scripts/garden_guard/s7_frontline_outpost.gd")
const DIRECT=["mushroom","longneck","deepseek","claude"]
var active_policy:=""

func actual_field(m)->Array:
	var rows:Array=[]
	for g:Dictionary in m.state.battle.guardians:
		if g.hp<=0:continue
		var st:Dictionary=m.guardian_stats(g)
		rows.append({"id":g.id,"actor":g.actor,"pos":m.pad_position(g.pad),"radius":float(st.radius),
			"hp":g.hp,"max_hp":int(st.hp),"dps":float(st.damage)/maxf(1.0,float(st.get("interval_ticks",20))),"pad":g.pad})
	return rows

func weighted_routes(m,wi:int,policy:String,field:Array)->Array:
	var b:Dictionary=m.state.battle
	var kind:String=current_candidate.goal.kind
	var sp:Dictionary=current_candidate.goal.get("special",{})
	var out:Array=[]
	for lane:int in b.route.paths.size():
		var length_:float=m.path_length(lane)
		var count:=maxi(6,ceili(length_/28.0))
		var goal_pressure:=1.0
		if kind=="dual":
			goal_pressure+=float(6-int(b.goal.hp[lane]))*0.25
		if kind=="boss" and lane==int(sp.get("boss_lane",0)):
			goal_pressure*=2.6 if wi+1>=int(sp.get("boss_wave",m.level().waves.size())) else 1.15
		var points:Array=[]
		for i:int in range(1,count):
			var distance_:float=length_*float(i)/count
			var at:Vector2=m.enemy_position({"lane":lane,"distance":distance_})
			var pressure:float=goal_pressure*(0.65+1.25*float(i)/count)
			if kind=="outpost" and b.has("outpost") and b.outpost.hp>0 and lane==int(b.outpost.lane):
				var delta:float=float(b.outpost.at)-distance_
				if delta>=0.0 and delta<230.0:pressure*=1.75
			if kind=="escort" and lane==m.escort_lane():
				var cart:Dictionary=b.goal.get("cart",{})
				var delta:float=distance_-float(cart.get("distance",0.0))
				if delta>=0.0 and delta<330.0:pressure*=1.55
			if policy=="guard_screen" and float(i)/count<0.35:pressure*=1.25
			var coverage:=0.0
			var block:=0.0
			for g:Dictionary in field:
				var d:=at.distance_to(Vector2(g.pos))
				if d<=float(g.radius) and g.actor not in ["healer","bell","fog"]:
					coverage+=maxf(.25,float(g.dps))*2.0
				if g.actor=="bigmouth" and d<=float(g.radius)*.82:block+=1.0
			points.append({"p":at,"w":pressure*28.0/maxf(120,length_),"cov":coverage,"block":block,"lane":lane})
		out.append(points)
	return out

func weakest_coverage(routes:Array)->int:
	var least:=INF
	var index:=0
	for lane:int in routes.size():
		var total:=0.0
		for p:Dictionary in routes[lane]:total+=float(p.cov)*float(p.w)
		if total<least:least=total;index=lane
	return index

func candidate_for(m,actor:String,policy:String,routes:Array,field:Array,reserve:int,preferred_lane:int=-1)->Dictionary:
	var b:Dictionary=m.state.battle
	if not m.can_recruit(actor) or b.food-reserve<int(m.definition(actor).cost):return {}
	var lay:Dictionary=m.m1_layout()
	var normal:Dictionary=m.stats(actor)
	var best:Dictionary={}
	for pid:int in lay.pad_to_cell.size():
		var cell:int=lay.pad_to_cell[pid]
		var locked:bool=m.m1_cell_state(cell)=="sealed"
		if locked:
			if b.food-reserve<int(m.definition(actor).cost)+2 or not Seals.purchase_error(b,pid).is_empty():continue
		elif not m.placement_error(actor,pid).is_empty():continue
		var stats_:Dictionary=m.guardian_stats({"actor":actor,"id":-1,"pad":pid}) if pid==int(b.route.get("highground_pad",-1)) else normal
		var pos:Vector2=m.pad_position(pid)
		var radius:float=stats_.radius
		var score:=0.0
		if actor=="healer":
			for g:Dictionary in field:
				if g.actor not in DIRECT and g.actor!="bigmouth":continue
				if pos.distance_to(Vector2(g.pos))>radius:continue
				var covered:=false
				for h:Dictionary in field:
					if h.actor=="healer" and Vector2(h.pos).distance_to(Vector2(g.pos))<=float(h.radius):covered=true;break
				var injury:float=1.0-float(g.hp)/maxf(1.0,float(g.max_hp))
				var importance:float=2.0 if g.actor in DIRECT else 1.0
				score+=importance*(1.0+maxf(0.0,injury)*1.6)*(0.15 if covered else 1.0)
		else:
			var healing:=false
			for g:Dictionary in field:
				if g.actor=="healer" and pos.distance_to(Vector2(g.pos))<=float(g.radius):healing=true;break
			for path:Array in routes:
				for seg:Dictionary in path:
					var d:=pos.distance_to(Vector2(seg.p))
					if d>radius:continue
					var weight:float=float(seg.w)/(0.8+float(seg.cov)*0.85)
					if preferred_lane>=0:weight*=2.25 if int(seg.lane)==preferred_lane else 0.55
					if actor=="bigmouth":
						# A real melee seat should intercept in existing fire, not
						# stand alone near a route's entrance with no fire support.
						weight*=maxf(0.05,1.15-d/maxf(1.0,radius))*(1.0+minf(1.0,float(seg.cov)))/(1.0+float(seg.block))
					else:
						weight*=1.0+minf(0.55,float(seg.block)*0.3)
					score+=weight
			var dps:float=float(stats_.damage)/maxf(1.0,float(stats_.get("interval_ticks",20)))
			score*=maxf(.35,dps)*(1.40 if healing else 1.0)
			if actor=="mushroom":score*=1.55
			if actor=="longneck" and current_candidate.goal.kind=="boss":score*=1.2
			if actor=="bigmouth":score*=0.95
		if locked:score*=0.60
		if best.is_empty() or score>float(best.score):
			best={"actor":actor,"pad":pid,"cell":cell,"score":score,"unlock":locked}
	return best

func choose_role(m,actors:Array,routes:Array,field:Array,policy:String,reserve:int,lane:int=-1)->Dictionary:
	var best:Dictionary={}
	for actor:String in actors:
		var row:=candidate_for(m,actor,policy,routes,field,reserve,lane)
		if row.is_empty():continue
		# This ordering changes composition, not stats. DPS uses genuine attack
		# intervals, not today's displayed attack as if it were a flat rating.
		if actor=="mushroom" and policy=="protected_anchor":row.score*=1.3
		if actor=="longneck" and policy=="evolution_bank":row.score*=1.3
		if actor=="deepseek" and policy=="lane_clusters":row.score*=1.2
		if actor=="bigmouth" and policy=="guard_screen":row.score*=1.25
		if actor=="healer" and actors.size()>1:row.score*=0.40
		if best.is_empty() or float(row.score)>float(best.score):best=row
	return {} if best.is_empty() or float(best.score)<=0.0 else best

func pressure_reserve(b:Dictionary,wi:int,policy:String)->int:
	var kind:String=current_candidate.goal.kind
	var sp:Dictionary=current_candidate.goal.get("special",{})
	if wi==0:return 0
	if kind=="boss" and wi+1==int(sp.get("boss_wave",0)) and ("whistle_focus" in b.tools or "bean_bomb" in b.tools):return 2
	if "store_bolt" in b.tools:
		if b.goal.kind=="dual" and int(b.goal.hp.min())<=2:return 2
		if b.goal.kind=="escort" and int(b.goal.cart.hp)<=3:return 2
		if b.hp<=3:return 2
	if "radish_aid" in b.tools and policy=="guard_screen" and b.guardians.any(func(g):return g.hp>0 and g.actor in DIRECT and int(g.hp)<14):return 2
	return 0

func reinforce(m,policy:String,wi:int,ledger:Dictionary)->void:
	var b:Dictionary=m.state.battle
	var reserve:=pressure_reserve(b,wi,policy)
	if wi>=1 and policy=="evolution_bank" and b.food-reserve>=4:
		var candidates:Array=b.guardians.filter(func(g):return g.hp>0 and m.eligible(g) and g.actor in DIRECT)
		candidates.sort_custom(func(a,z):return m.tier(a.id)>m.tier(z.id) if m.tier(a.id)!=m.tier(z.id) else a.hp>z.hp)
		for g:Dictionary in candidates:
			var q:Array=m.quote(g.id)
			if q.is_empty():continue
			var before:int=b.food
			if m.train(q):
				var tier:int=m.tier(g.id)
				ledger["E"+str(tier)]+=before-int(b.food)
				ledger.evolutions.append([g.actor,g.id,tier,before-int(b.food)])
				break
	var kind:String=current_candidate.goal.kind
	# The bounded loop depends on actual food and free legal cells, not a game team cap.
	for step_:int in range(int(b.food/2)+1):
		if b.food-reserve<2:break
		var field:=actual_field(m)
		var routes:=weighted_routes(m,wi,policy,field)
		var lane:=weakest_coverage(routes) if kind in ["dual","sluice","multilane"] or b.route.paths.size()>1 else -1
		var attacker_count:int=field.filter(func(g):return g.actor in DIRECT).size()
		var mouth_count:int=field.filter(func(g):return g.actor=="bigmouth").size()
		var healer_count:int=field.filter(func(g):return g.actor=="healer").size()
		var uncovered:=0
		for g:Dictionary in field:
			if g.actor not in DIRECT:continue
			if not field.any(func(h):return h.actor=="healer" and Vector2(h.pos).distance_to(Vector2(g.pos))<=float(h.radius)):uncovered+=1
		var best:Dictionary={}
		if policy=="guard_screen" and mouth_count==0:
			best=choose_role(m,["bigmouth"],routes,field,policy,reserve,lane)
		if best.is_empty() and attacker_count==0:
			best=choose_role(m,DIRECT,routes,field,policy,reserve,lane)
		if best.is_empty() and policy=="lane_clusters" and attacker_count<mini(2,b.route.paths.size()):
			best=choose_role(m,DIRECT,routes,field,policy,reserve,lane)
		if best.is_empty() and (uncovered>=1 and healer_count==0 or uncovered>=2 and healer_count*4<field.size()):
			best=choose_role(m,["healer"],routes,field,policy,reserve)
		if best.is_empty() and mouth_count<maxi(1,mini(3,attacker_count)):
			best=choose_role(m,["bigmouth"],routes,field,policy,reserve,lane)
		if best.is_empty():
			best=choose_role(m,DIRECT+["bigmouth"],routes,field,policy,reserve,lane)
		# Zero is not useful support; a healer without a target is never chosen.
		if best.is_empty() or float(best.score)<=0.0:break
		if bool(best.get("unlock",false)):
			var before:int=b.food
			if not Seals.buy(m,int(best.pad)).is_empty():break
			ledger.unseal+=before-int(b.food);ledger.opened.append([best.cell,before-int(b.food)])
		if not recruit_at(m,best.actor,int(best.cell),ledger):break
		
func choose_tools(m,policy:String)->void:
	var kind:String=current_candidate.goal.kind
	var prefs:Array=["whistle_focus","radish_aid"]
	if kind=="boss":prefs=["bean_bomb","whistle_focus"] if policy!="guard_screen" else ["whistle_focus","radish_aid"]
	elif kind in ["dual","escort"]:prefs=["store_bolt","radish_aid"] if policy!="protected_anchor" else ["store_bolt","bean_bomb"]
	var tools:Array=[]
	for id:String in prefs:
		if m.tool_open(id):tools.append(id)
	for id:String in ["radish_aid","whistle_focus","store_bolt"]:
		if tools.size()<2 and id not in tools and m.tool_open(id):tools.append(id)
	while tools.size()<2:tools.append("")
	m.equip_tools(tools)

func cast_if_needed(m,wi:int,ticks:int,ledger:Dictionary)->void:
	var b:Dictionary=m.state.battle
	if ticks%10!=0 or b.commands_left<=0 or b.food<m.ACTIVE_SKILL_FOOD_COST:return
	var before:int=b.food
	var who:="";var where:=-1
	# Repair only an actual damaged objective; reserves cannot buy resources.
	if wi>0 and "store_bolt" in b.tools:
		var target_kind:=-99
		if b.goal.kind=="dual" and int(b.goal.hp.min())<=2:target_kind=weak_lane(b)
		elif b.goal.kind=="escort" and b.goal.cart.spawned and not b.goal.cart.arrived and int(b.goal.cart.hp)<=2:target_kind=-1
		elif b.hp<=2:target_kind=0
		if target_kind!=-99 and m.use_tool("store_bolt",Skills.objective_feedback(m,target_kind)):
			who="store_bolt";where=target_kind
	if wi>0 and who=="" and "radish_aid" in b.tools:
		for g:Dictionary in b.guardians:
			if g.actor not in DIRECT or g.hp<=0 or float(g.hp)>float(m.guardian_stats(g).hp)*0.25:continue
			if m.use_tool("radish_aid",m.pad_position(g.pad),g.id):who="radish_aid";where=g.id;break
	# Reserve boss skill for the real boss; do not waste it on empty ground,
	# and verify at least two actual firing guards for a drum cast.
	var kind:String=current_candidate.goal.kind
	var boss_wi:int=int(current_candidate.goal.get("special",{}).get("boss_wave",0))-1
	if who=="" and kind=="boss" and wi==boss_wi:
		for e:Dictionary in b.enemies:
			if not e.has("boss"):continue
			var target:Vector2=m.enemy_position(e)
			if "bean_bomb" in b.tools:
				var best:=Vector2.INF;var n_best:=1
				for g:Dictionary in b.guardians:
					if g.hp<=0 or g.actor not in DIRECT:continue
					var pos:Vector2=m.pad_position(g.pad)
					var units:Array=m.tool_preview("bean_bomb",pos)
					var n:int=units.filter(func(u):return u.hp>0 and u.actor in DIRECT and m.pad_position(u.pad).distance_to(target)<=float(m.guardian_stats(u).radius)).size()
					if n>n_best:n_best=n;best=pos
				if best!=Vector2.INF and m.use_tool("bean_bomb",best):who="bean_bomb";where=e.id
			if who=="" and "whistle_focus" in b.tools and (int(e.hp)<=140 or float(e.distance)>0.72*m.path_length(e.lane)):
				if m.tool_preview("whistle_focus",target,e.id).any(func(u):return u.id==e.id) and m.use_tool("whistle_focus",target,e.id):who="whistle_focus";where=e.id
			if who!="":break
	if who!="":
		ledger.tools+=before-int(b.food)
		ledger.casts.append([ticks,who,where,before-int(b.food)])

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
		FarmPolicy.tend(m,wi,"spread",ledger.farm_actions)
		for op:Array in ledger.farm_actions:
			if op[0]=="harvest":ledger.harvest+=int(op[2])
		reinforce(m,variant,wi,ledger)
		ledger.field=snapshot_units(m)
		if not m.start_wave():
			verify(false,"real start W%d: %s"%[wi+1,m.last_error]);break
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
			FarmPolicy.tend(m,wi,"spread",late_actions)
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
	else:verify(false,"supplement did not reach terminal")
	r.gate_failures=current_checks.slice(start_checks).filter(func(q):return not q.ok).map(func(q):return q.check)
	return r

func run()->void:
	M67=load("res://tests/m67_input.gd")
	current_candidate=M67.read(self,"m67_generic_counterstrategy")
	current_effective=M67.effective
	if current_candidate.is_empty() or DisplayServer.get_name()!="headless" or current_effective.m67.growth_profile!="C":quit(2);return
	proof_stamp=read_dict(report_path.get_base_dir()+"/identity.json")
	current_job={"tag":str(current_candidate.id)+"-C","level":str(current_candidate.id),"growth_profile":"C"}
	if proof_stamp.get("candidate_id","")!=current_candidate.candidate_id or proof_stamp.get("effective_id","")!=current_effective.effective_id:quit(2);return
	var runs:Array=[]
	var variants:Array=["protected_anchor","lane_clusters","evolution_bank","guard_screen"]
	var requested:int=int(proof_stamp.get("attempts",4))
	if requested<2 or requested>4:quit(2);return
	variants=variants.slice(0,requested)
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
