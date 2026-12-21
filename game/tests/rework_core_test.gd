extends "res://tests/treasure_baseline.gd"
const Rework = preload("res://tests/rework_campaign_model.gd")

func new_run(id:String,carry:bool=false):
	var m=Rework.new()
	prepare(m,id)
	check(m.configure_rework(true,{},true,carry),"isolated install "+id)
	if id=="G134":
		m.farm(0)
		m.farm(m.state.battle.route.fertile_plot)
	var pairs=[["bigmouth",10],["bigmouth",3],["healer",7]] if id=="G017" else [["bigmouth",4],["bigmouth",5],["mushroom",7],["healer",3]]
	for pair in pairs:check(m.place(pair[0],pair[1]),"natural deploy "+str(pair))
	if id=="G017":m.farm(1)
	return m

func wave(m,treasure_key:String="")->void:
	var b=m.state.battle
	if not m.start_wave():
		check(false,"legal start "+str([b.level,b.wave,b.phase]))
		return
	if treasure_key!="":m.command_box(b.id,b.wave,treasure_key)
	var ticks=0
	while b.phase=="battle" and ticks<5500:
		if b.level=="G134" and b.wave==1 and ticks==300:m.use_tool("whistle_focus",Vector2(396,424))
		m.tick()
		ticks+=1
	check(ticks<5500,"bounded wave")

func offered_actor(m,actor:String)->String:
	for id in m.current_route_options():
		if m.route_info(id).actor==actor:return id
	return ""

func select(m,rid:String)->bool:
	var b=m.state.battle
	if b.phase!="reward":return false
	var source=b.reward_queue[0].source
	if rid not in b.candidates:return false
	var history=m.selected_cards.duplicate(true)
	var before_grid=m.chosen_routes.duplicate()
	if m.choose_balance_upgrade(rid,source+"-stale"):return false
	if history!=m.selected_cards or before_grid!=m.chosen_routes:return false
	if not m.choose_upgrade(rid,source):return false
	return not m.choose_upgrade(rid,source)

func skip(m)->bool:
	var source=m.state.battle.reward_queue[0].source
	return m.decline_balance_reward(source) and not m.decline_balance_reward(source)

func harvest(m):
	for i in m.state.battle.plots.size():
		if m.mature(i):m.farm(i)

func split_pay(carry:bool)->void:
	var m=new_run("G017",carry)
	var b=m.state.battle
	wave(m)
	var mouth=offered_actor(m,"bigmouth")
	check(mouth!="" and select(m,mouth),"select one route for two instances")
	m._present()
	check(b.phase=="prep" and b.reward_queue.is_empty(),"repeated same-boundary delivery after choice cannot queue a second reward")
	check(m.capacity()==1 and m.route_for(1)==m.route_for(2) and m.available_routes().is_empty(),"class-wide base; 1 type")
	var stale=m.quote(1)
	harvest(m)
	var save=m.unit(2).duplicate(true)
	var food=b.food
	var pay=m.quote(2)
	check(not m.train(stale) and m.train(pay) and not m.train(pay),"ticket stale & idempotent")
	check(food-b.food==4 and m.is_trained(2) and not m.is_trained(1) and save==m.unit(2),"per-unit debit and no free heal or cooldown reset")
	wave(m)
	if b.phase=="reward":check(skip(m),"skip optional event")
	harvest(m)
	food=b.food
	check(m.train(m.quote(1)) and b.food==food-4 and m.trained.size()==2,"two mouths two debits")
	var here=m.unit(2).pad
	check(m.swap_guardian(2,m.unit(1).pad) and m.unit(1).pad==here and m.is_trained(2),"slot swap retains identity")
	food=b.food
	var refund=m.recall_refund(m.unit(1))
	check(m.recall(1) and b.food==food+refund,"recall does not refund training")
	check(m.recall(3) and m.place("bigmouth",here),"hire another")
	var fresh=b.guardians.back().id
	check(m.route_for(fresh)==mouth and m.is_trained(fresh)==carry,"new same actor gets base, paid inheritance is opt-in")
	traces.append({"test":"instance/replace","inherit":carry,"trained":m.trained.duplicate(true),"new_id":fresh})
	check(m.restart_campaign() and m.active() and m.trained.is_empty() and m.chosen_routes.is_empty(),"restart clears trial")

func retry_boundary()->void:
	var m=new_run("G017",true)
	var b=m.state.battle
	wave(m)
	check(select(m,offered_actor(m,"bigmouth")),"retry select")
	harvest(m)
	check(m.train(m.quote(1)),"retry buy")
	check(m.recall(2) and m.recall(3) and m.swap_guardian(1,4),"weak legal lineup")
	for n in 2:
		if b.phase=="reward":check(skip(m),"skip second boundary")
		if b.phase!="prep":break
		if not m.can_start():check(m.place("bigmouth",4),"new lead")
		wave(m)
	if b.phase!="reward":
		check(false,"reached third-wave selection, got "+b.phase)
		return
	var before=[m.chosen_routes.duplicate(),m.trained.duplicate(true),m.route_totals.duplicate(true),m.selected_cards.duplicate(true),b.food,m.left.duplicate(),b.candidates.duplicate()]
	check(skip(m),"skip before loss")
	for g in b.guardians.duplicate():m.recall(g.id)
	check(m.place("bigmouth",4),"weak retry seat")
	wave(m)
	check(b.phase=="defeat" and m.paid==0,"force real failure with legal deployment")
	if b.phase=="defeat":
		check(m.retry_wave(),"retry accepted")
		b=m.state.battle
		var after=[m.chosen_routes,m.trained,m.route_totals,m.selected_cards,b.food,m.left,b.candidates]
		check(b.phase=="reward" and before==after,"retry restores economy, picks, events, treasure and current offer")
		traces.append({"test":"retry","prior":before,"after":after})

func full_compare(mode:String,style:int=0,qualify:bool=true)->bool:
	var m=new_run("G134")
	var b=m.state.battle
	var row={"mode":mode,"style":style,"waves":[]}
	if style==2 or style==3:m.swap_guardian(3,3) # swap central medic and mushroom, not free reinforcements.
	if style==4:m.swap_guardian(1,3)
	if style==5:m.swap_guardian(2,3)
	for k in 4:
		if b.phase!="prep":break
		wave(m,"box" if k==0 and style==0 else "")
		row.waves.append({"n":k+1,"hp":b.hp,"food":b.food,"live":b.guardians.filter(func(g):return g.hp>0).map(func(g):return [g.id,g.actor,g.pad,g.hp]),"offered_routes":m.current_route_options(),"leaks":b.leaks,
			"routes":m.chosen_routes.duplicate(),"effects":m.route_totals.duplicate(true),"chests":m.left.duplicate()})
		if b.phase=="reward":
			if k==0 and mode!="no route":
				var rid=offered_actor(m,"healer" if style in [3,5] else "mushroom")
				if rid=="":rid=offered_actor(m,"bigmouth")
				if rid=="" and not m.current_route_options().is_empty():rid=m.current_route_options()[0]
				check(select(m,rid),"first core "+rid)
			elif k>0 and mode=="two routes" and m.chosen_routes.size()<2 and not m.current_route_options().is_empty():
				var available=m.current_route_options()
				var rid="mushroom_burst" if "mushroom_burst" in available else "bigmouth_bump" if "bigmouth_bump" in available else ("bigmouth_cover" if "bigmouth_cover" in available else (available[0] if not available.is_empty() else ""))
				check(not rid.is_empty() and select(m,rid),"second core using formal control")
			elif "repair" in b.candidates:check(select(m,"repair"),"ordinary choice")
			else:check(skip(m),"hold grain instead")
		if b.phase=="prep":
			harvest(m)
			if b.wave==2:
				var paid=m.quote(3)
				if mode!="no route" and b.food>=4 and not paid.is_empty():check(m.train(paid),"paid mushroom")
				var anchor=m.unit(3)
				if not anchor.is_empty() and b.food>=int(m.definition("healer").cost):
					var near:Array=[]
					for pad in m.map_data().pads.size():
						if m.placement_error("healer",pad).is_empty():near.append(pad)
					near.sort_custom(func(a,c):return m.pad_position(a).distance_to(m.pad_position(anchor.pad))<m.pad_position(c).distance_to(m.pad_position(anchor.pad)))
					if not near.is_empty():check(m.place("healer",near[0]),"recruit living support through ordinary stock")
	check(b.phase in ["victory","defeat"],"complete compare "+mode)
	var expected=2 if mode=="two routes" else (1 if mode=="one route" else 0)
	if qualify:check(m.chosen_routes.size()==expected,"distinct core count "+mode)
	var coins=m.state.profile.coins
	var reward=m.paid
	m.settle_trial()
	check(m.paid==reward and coins==m.state.profile.coins,"claims never duplicate")
	row.merge({"phase":b.phase,"hp":b.hp,"target_core_count":expected,"routes":m.chosen_routes.duplicate(),"trained":m.trained.duplicate(true),
		"effects":m.route_totals.duplicate(true),"treasure_gold":reward})
	traces.append(row)
	return m.chosen_routes.size()==expected

func draft_contract()->void:
	var m=new_run("G017")
	var b=m.state.battle
	var first_seed=m._draft_seed
	wave(m)
	var ids:Array=m.current_route_options()
	var native_rng=b.reward_rng
	var before=b.duplicate(true)
	var directions=m.available_routes()
	var unique={}
	var away=[]
	for id in ids:
		var actor=m.route_info(id).actor
		check(not unique.has(actor),"draft: three different guardians")
		unique[actor]=true
		if not m._present_actor(actor):away.append(id)
	check(b.phase=="reward" and ids==b.candidates and ids.size() in [1,2,3] and b.reward_queue.size()==1,"exclusive single panel, no filler, no hidden routes")
	check(away.size()<=1 and unique.size()>away.size(),"at least one immediate pick; at most one recruit")
	m._present()
	check(b==before and ids==m.current_route_options() and b.reward_rng==native_rng,"reopen is pure; native reward RNG untouched")
	# Exercise both directions and changing hands over controlled independent seeds,
	# using the same actual placement and enemy queue, without rerolling this offer.
	var hands={}
	for i in 32:
		m._draft_seed=i
		var picked:Array=m._draft(directions,1)
		hands[JSON.stringify(picked)]=true
		check(picked==m._draft(directions,1),"same seed, same hand "+str(i))
	m._draft_seed=first_seed
	check(hands.size()>1 and b.reward_rng==native_rng,"attempt seed varies cards, not combat RNG")
	check(skip(m) and b.phase=="prep","skip bypasses evolution; no ordinary modal queued")
	m._present()
	check(b.phase=="prep" and b.reward_queue.is_empty(),"repeated same-boundary delivery after skip cannot create a new source")
	# Force a checkpoint restore, not a natural defeat trajectory; the separate
	# retry_boundary test below actually plays its losing fight to terminal state.
	b.phase="defeat"
	check(m.retry_wave(),"controlled W2 checkpoint restore")
	b=m.state.battle
	check(b.phase=="reward" and m.current_route_options()==ids and b.candidates==ids,"actual W1 draft restored byte-for-byte")
	check(skip(m),"resolve restored choice exactly once")
	# Budget boundary with real free pads and formal placement eligibility.
	var absent="longneck_pierce"
	if m.can_recruit("longneck"):
		var saved_food=b.food
		b.food=m.definition("longneck").cost-1
		check(m.recruitable_route_pad(absent)==-1 and absent not in m.available_routes(),"no route requiring future unguaranteed grain")
		b.food=m.definition("longneck").cost
		var legal_pad=m.recruitable_route_pad(absent)
		check(legal_pad>=0 and m.placement_error("longneck",legal_pad).is_empty(),"absent prospect matches a real affordable prep pad")
		var old_cfg=b.campaign_recruits.duplicate()
		b.campaign_recruits.erase("longneck")
		check(m.recruitable_route_pad(absent)==-1,"locked actor never appears")
		b.campaign_recruits=old_cfg
		var snap=b.guardians.duplicate(true)
		for k in range(b.guardians.size(),m.team_cap()):
			b.guardians.append({"id":10000+k,"actor":"bigmouth","pad":snap[0].pad,"hp":1})
		check(m.recruitable_route_pad(absent)==-1,"full roster does not promise absent recruit")
		b.guardians=snap
		b.food=saved_food
	wave(m)
	check(b.phase=="reward" and m.current_route_options().is_empty() and b.candidates.size()>0 and m.PANTRY in b.candidates,"non-evolution intermission retains tactics and food")
	if b.phase=="reward" and m.PANTRY in b.candidates:
		var food=b.food
		check(select(m,m.PANTRY) and b.phase=="prep" and b.food==food+2,"single economic choice actually credits grain")
	check(m.restart_campaign() and m._draft_seed!=first_seed,"new full attempt gets a new private seed")
	traces.append({"test":"evolution draft","cards":ids,"legal_directions":directions,"sampled_hands":hands.size(),"offstage":away})

func run():
	if "--test-user" not in OS.get_cmdline_user_args():quit(2);return
	if "--off" in OS.get_cmdline_user_args():
		for plan in ["merge","spend","reserve"]:replay(Rework.new(),plan)
	elif "--probe" in OS.get_cmdline_user_args():
		for style in range(6):full_compare("two routes",style,false)
	else:
		draft_contract()
		split_pay(false)
		split_pay(true)
		retry_boundary()
		for mode in ["no route","one route","two routes"]:full_compare(mode)
	save_report()
