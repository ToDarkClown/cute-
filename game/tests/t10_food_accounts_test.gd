extends "res://tests/s7_campaign_curve_audit.gd"
## Isolated T10 food/treasure accounting. Only documented player commands; no HP, cooldown, food or eligibility grants.
const Trial = preload("res://tests/rework_trial_session.gd")

func build(id:String, pressure:String, profile:String, waves:bool, growth:bool):
	var m=Trial.new()
	if not m.enable_trial_session() or not m.configure_t10(growth,waves,false,pressure,13402):return null
	var pred:Array=m.campaign.predecessors(id)
	m.state.profile=history_profile(m,id)
	var receipt=Profiles.install(m,profile,pred.size())
	if not m.start_mission(false,id) or not m.active():return null
	return [m,receipt]

func recruit_real(m,actor:String,row:Dictionary)->int:
	var b:Dictionary=m.state.battle
	if not m.can_recruit(actor) or b.food<int(m.definition(actor).cost):return -1
	var best:=-1
	var score:=-INF
	for i in m.map_data().pads.size():
		if m.placement_error(actor,i)!="":continue
		var v:float=score_pad(m,actor,i)
		if v>score:
			score=v
			best=i
	if best<0:return -1
	var before:int=b.food
	if not m.place(actor,best):return -1
	row.recruit+=before-int(b.food)
	return int(b.guardians.back().id)

func crop_real(m,row):
	var b=m.state.battle
	for i in b.plots.size():
		var before:int=b.food
		if m.mature(i):
			m.farm(i)
			row.harvest+=int(b.food)-before
		if b.plots[i]==-1:
			before=b.food
			m.farm(i,false,"leafy" if m.battle_crop_open("leafy") else "daikon")
			row.sow+=before-int(b.food)

func buy_real(m,id:int,row):
	var from_tier:int=m.tier(id)
	var before:int=m.state.battle.food
	var quote_now=m.quote(id)
	if not m.train(quote_now):return false
	var cost=before-int(m.state.battle.food)
	check(cost==4 and m.tier(id)==from_tier+1 and not m.train(quote_now),"fresh quote, one charge, next tier")
	row['pay_I' if from_tier==0 else 'pay_II']+=cost
	row.purchases.append([id,m.route_for(id),from_tier+1])
	return true

func do_offer(m,desired:String,row):
	var b:Dictionary=m.state.battle
	for i in 8:
		if b.phase!="reward":return
		var opts:Array=m.current_route_options()
		var source:String=b.reward_queue[0].source
		var pick=""
		for actor in [desired,"bigmouth","mushroom","longneck","healer"]:
			for rid in opts:
				if m.route_info(rid).actor==actor:
					pick=rid
					break
			if pick!="":break
		if pick=="":
			for ordinary in ["repair","field_rations","herbs"]:
				if ordinary in b.candidates:
					pick=ordinary
					break
		if pick=="" and not b.candidates.is_empty():pick=b.candidates[0]
		var before:int=b.food
		var ok:bool=m.choose_upgrade(pick,source) if pick!="" else m.decline_balance_reward(source)
		check(ok,"legitimate wave selection "+b.level)
		if not ok:return
		row.other+=int(b.food)-before
		row.selections.append(pick)

func run_arm(id:String,style:String,hunt:String,pressure:String,profile:String="C",waves:bool=true,growth:bool=true):
	var run_data=build(id,pressure,profile,waves,growth)
	if run_data==null:
		check(false,"launch "+id)
		return {}
	var m=run_data[0]
	var b=m.state.battle
	var preferred:String="bigmouth" if id=="G017" else ("longneck" if id=="G201" else "mushroom")
	var result:={"id":id,"style":style,"hunt":hunt,"pressure":pressure,"profile":profile,"seed":b.seed,"draft_seed":13402,"growth_cost":run_data[1],"wave_count":m.level().waves.size(),"waves":[],"first_II_before":0,"cleared_at_II":0,"session":true}
	var invested=[]
	for n in m.level().waves.size():
		if b.phase=="goal":m.complete_goal()
		if b.phase!="prep":break
		var row={"wave":n+1,"opening":b.food,"recruit":0,"sow":0,"harvest":0,"skill":0,"pay_I":0,"pay_II":0,"other":0,"purchases":[],"selections":[],"actors":[],"incoming_plots":b.plots.duplicate(),"commands_to_box":0}
		crop_real(m,row)
		if n==0:
			for a in ([preferred,preferred,"healer","longneck"] if id=="G017" else ([preferred,"bigmouth","healer",preferred] if id=="G134" else [preferred,"bigmouth",preferred,"healer"])):
				recruit_real(m,a,row)
		var actor=preferred
		if not m.chosen_routes.has(actor) and not m.chosen_routes.is_empty():actor=m.chosen_routes.keys()[0]
		if m.chosen_routes.has(actor):
			var alive=b.guardians.filter(func(g):return g.actor==actor and g.hp>0)
			if alive.is_empty() or (style=="spread" and alive.size()==1):
				recruit_real(m,actor,row)
				alive=b.guardians.filter(func(g):return g.actor==actor and g.hp>0)
			for g in alive:
				if style=="focus" and not invested.is_empty() and g.id not in invested:continue
				if style=="spread" and (m.tier(g.id)>0 or invested.size()>=2):continue
				if style=="none":break
				for attempt in (2 if style=="focus" else 1):
					if b.food<4 or not buy_real(m,g.id,row):break
					if g.id not in invested:invested.append(g.id)
					if m.tier(g.id)==2 and result.first_II_before==0:result.first_II_before=n+1
				if style=="focus":break
		# Save eight grain, then compete normally for extra deployment. Do not freeze a frontline slot for free.
		if (style=="none" or (style=="focus" and result.first_II_before>0) or (style=="spread" and invested.size()>=2)) and n>0:
			for a in ["longneck","mushroom","bigmouth","healer","claude"]:
				if b.food<3:break
				recruit_real(m,a,row)
		row.actors=b.guardians.map(func(g):return [g.id,g.actor,g.hp,m.tier(g.id)])
		row.prepared=b.food
		if not m.start_wave():
			check(false,"legal wave start "+id)
			break
		var ticks:=0
		var had_II=not b.guardians.filter(func(g):return g.hp>0 and m.tier(g.id)==2).is_empty()
		var before_fight:int=b.food
		while b.phase=="battle" and ticks<6500:
			if ticks%20==0 and hunt!="none" and m.order=="" and m.hunt_active():
				for k in (["box"] if hunt=="near" else ["box","hay","vault"]):
					if m.left.get(k,0)>0 and m.command_box(b.id,b.wave,k):
						row.commands_to_box+=1
						break
			if ticks%60==0 and b.food>=2 and b.commands_left>0 and "whistle_focus" in b.tools:
				for e in b.enemies:
					if m.targetable(e) and e.distance>=0.68*m.path_length(e.lane):
						var pre:int=b.food
						if m.use_tool("whistle_focus",m.enemy_position(e),e.id):row.skill+=pre-int(b.food)
						break
			m.tick()
			ticks+=1
		check(ticks<6500,"finish wave within bound")
		row.other+=int(b.food)-before_fight+row.skill
		if b.phase=="reward":do_offer(m,preferred,row)
		if b.phase=="goal":m.complete_goal()
		if had_II and b.phase!="defeat":result.cleared_at_II+=1
		row.end_phase=b.phase
		row.ticks=ticks
		row.hp=b.hp
		row.closing=b.food
		row.box_hp=m.left.duplicate()
		row.remaining_combat_waves=m.level().waves.size()-n-1 if b.phase!="defeat" else 0
		check(row.opening+row.harvest-row.sow-row.recruit-row.skill-row.pay_I-row.pay_II+row.other==row.closing,"food account reconciles "+id+" W"+str(n+1))
		result.waves.append(row)
	m.settle_trial()
	result.outcome=b.phase
	result.hp=b.hp
	result.box_coin=m.paid
	result.opened=m.LIFE.keys().filter(func(k):return m.left.has(k) and m.left[k]==0)
	result.claimed=m.claimed.duplicate()
	result.duration_ticks=0
	for row in result.waves:result.duration_ticks+=row.ticks
	check(b.phase in ["victory","defeat"],"real terminal "+id)
	check(b.phase=="victory" or m.paid==0,"no defeat treasure")
	check(result.box_coin==m.session_coins(),"per-ID receipt reconciles")
	return result

func run():
	var args=OS.get_cmdline_user_args()
	if "--test-user" not in args or "--rework" not in args or "--preview" not in args:quit(2);return
	var cases:Array=[]
	for id in ["G017","G134","G201"]:
		for style in ["focus","spread"]:cases.append([id,style,"near","base"])
	for hunt in ["none","all"]:cases.append(["G134","focus",hunt,"base"])
	for pressure in ["replace","add"]:cases.append(["G134","focus","near",pressure])
	for c in cases:
		var row=run_arm(c[0],c[1],c[2],c[3])
		traces.append(row)
	var contract=preload("res://tests/t10_wallet_contract.gd").new().test(str(args[0]).get_base_dir().path_join("sample-wallet-reopen.json"))
	check(contract.failures.is_empty(),"candidate receipt "+str(contract.failures))
	var f=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"method":"Real isolated fresh sample sessions; recovered lawful predecessor unlocks; deterministic C budget/inputs/draft. Hypotheses, not human play.","failures":failures,"assertions":assertions,"arms":traces,"wallet_contract":contract}, "  "))
	f.close()
	quit(int(not failures.is_empty()))
