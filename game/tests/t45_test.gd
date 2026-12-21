extends "res://tests/t3_test.gd"
const Full=preload("res://tests/t45_model.gd")

func make(route,mode,carry=false,empty=false):
	var m=Full.new()
	prepare(m,Trial.LEVELS[route])
	m.configure(route,mode,carry)
	if empty:return m
	check(m.deploy_trial(route),"deploy")
	return m

func harvest(m):
	for i in m.state.battle.plots.size():
		if m.mature(i):m.farm(i)

func play_all(route,mode,buy=true):
	var m=make(route,mode)
	var b=m.state.battle
	var row={"route":route,"mode":mode,"buy":buy,"waves":[]}
	var id=3 if route=="T3b" else 1
	for n in 4:
		if b.phase!="prep":break
		if n>0:
			harvest(m)
			if buy and mode in ["B","D","E"] and m.trained.is_empty() and b.food>=4:
				var ticket=m.quote(id)
				var before=m.unit(id).duplicate(true)
				var food=b.food
				check(m.train(ticket) and not m.train(ticket) and b.food==food-4 and m.unit(id)==before,"one payment "+route+mode)
			if n==2 and b.food>=m.definition("longneck").cost and m.can_recruit("longneck"):m.place("longneck",2)
			if not buy and n==1 and b.level=="G017":check(m.place("bigmouth",4),"reinforce")
		if not m.can_start():break
		check(m.start_wave(),"launch")
		if mode=="E":
			for key in ["box","hay","vault"]:
				if m.command_box(b.id,b.wave,key):break
		for i in 5000:
			if b.phase!="battle":break
			if route=="T3b" and n==1 and i==310:m.use_tool("whistle_focus",Vector2(396,424))
			m.tick()
		row.waves.append([b.phase,b.food,b.hp,m.trained.keys(),m.count,m.effects.size(),m.left.duplicate()])
		if b.phase=="reward":
			var choice=Trial.PAIR if Trial.PAIR in b.candidates else ("repair" if "repair" in b.candidates else b.candidates[0])
			check(pick(m,choice),"pick "+choice)
	check(b.phase in ["victory","defeat"],"terminal "+route+mode)
	if buy and mode in ["B","D","E"]:
		check(not m.trained.is_empty() and not m.effects.is_empty(),"paid effect "+route+mode)
		var used=[]
		for event in m.effects:
			check(event[0] not in used,"one trigger per wave")
			used.append(event[0])
	check(m.hunt_active()==(mode=="E"),"hunt toggle")
	if mode=="E":
		var paid=m.paid
		m.settle_trial()
		check(m.paid==paid and (b.phase=="victory" or paid==0),"wallet")
	row.merge({"effects":m.effects,"paid":m.paid,"count":m.count,"phase":b.phase})
	traces.append(row)
	print(route,mode,buy,row.waves,m.effects,m.paid)

func transfer_test(carry):
	var m=make("T3c","E",carry)
	seek(m,"T3c")
	check(pick(m,Trial.PAIR),"select")
	var b=m.state.battle
	var old=m.quote(1)
	check(not m.train(old) and not m.train(m.quote(2)),"poor or wrong")
	harvest(m)
	check(not m.train(old) and m.train(m.quote(1)),"stale")
	var refund=m.recall_refund(m.unit(1))
	var food=b.food
	check(m.recall(1) and b.food==food+refund,"no refund")
	check(m.recall(2) and m.place("bigmouth",10),"replace")
	var replacement=b.guardians.back().id
	check(m.route_member(replacement) and m.trained.has(replacement)==carry,"carry")
	if carry:
		check(m.recall(3) and m.recall(replacement) and m.place("bigmouth",10) and not m.trained.has(b.guardians.back().id),"only once")
	check(m.restart_campaign() and m.trained.is_empty() and m.transfers.is_empty() and m.owner==-1 and m.hunt_active(),"restart")

func retry_training():
	var m=make("T3c","E",true)
	seek(m,"T3c")
	check(pick(m,Trial.PAIR),"retry pair")
	harvest(m)
	check(m.train(m.quote(1)),"retry buy")
	var b=m.state.battle
	check(m.recall(2) and m.recall(3) and m.swap_guardian(1,4),"weak")
	for n in 2:
		if b.phase!="prep":break
		if not m.can_start():check(m.place("bigmouth",4),"new lead")
		wave(m)
	var saved=[m.trained.duplicate(),m.transfers.duplicate(),m.effects.size(),b.food,m.left.duplicate()]
	if b.phase=="reward":
		check(pick(m,"skip"),"skip")
		for g in b.guardians.duplicate():m.recall(g.id)
		check(m.place("bigmouth",4),"replacement")
		wave(m)
	check(b.phase=="defeat" and m.paid==0,"defeat")
	if b.phase=="defeat":
		check(m.retry_wave(),"restore")
		b=m.state.battle
		var restored=[m.trained.duplicate(),m.transfers.duplicate(),m.effects.size(),b.food,m.left]
		check(b.phase=="reward" and m.trained.has(1) and m.spent.is_empty() and saved==restored,"restore cost and owner")
		traces.append({"saved":saved,"restored":restored})

func control_limits():
	var m=make("T3c","D")
	seek(m,"T3c")
	check(pick(m,Trial.PAIR),"control pair")
	harvest(m)
	var ticket=m.quote(1)
	check(m.train(ticket) and m.start_wave() and not m.train(ticket),"control paid")
	var c=m.combat
	var b=m.state.battle
	var enemy=add_enemy(m,150.0)
	enemy.push_ready=b.tick+10
	c.after_bump(1,enemy)
	check(m.spent.is_empty(),"immune")
	enemy.push_ready=0
	c.after_bump(1,enemy)
	c.after_bump(1,add_enemy(m,120.0))
	check(m.spent.has(1) and m.effects.size()==1 and enemy.push_at==b.tick+1,"once")
	m.tick()
	m.tick()
	check(b.report.push_distance==32.0,"real movement")

func separate_training():
	var m=make("T3c","E")
	var b=m.state.battle
	m.farm(1)
	seek(m,"T3c")
	check(pick(m,Trial.PAIR),"all bigmouths")
	harvest(m)
	check(m.quote(3).is_empty() and m.eligible(m.unit(1)) and m.eligible(m.unit(2)),"any matching guardian")
	var balance=b.food
	check(m.train(m.quote(2)) and b.food==balance-4 and m.trained.keys()==[2] and not m.train(m.quote(2)),"second first")
	wave(m)
	harvest(m)
	balance=b.food
	check(m.train(m.quote(1)) and b.food==balance-4 and m.trained.size()==2,"separate payments")
	check(m.start_wave(),"two trained")
	var c=m.combat
	c.rebuild_values()
	var heals=[]
	for id in [1,2]:
		var g=m.unit(id)
		g.hp-=2
		heals.append({"from":3,"to":id,"snail":false,"amount":1})
	c.settle_heals(heals)
	check(m.has_leaf(1) and m.has_leaf(2),"independent healing")
	m.mark_leaf(1,false)
	check(m.has_leaf(2),"independent charge")
	for id in [2,1]:c.after_bump(id,add_enemy(m,130.0+id))
	check(m.spent.size()==2,"separate once per wave")
	traces.append({"upgrades":m.trained,"used":m.spent,"effects":m.effects})

func run():
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(2)
		return
	if "--off" in OS.get_cmdline_user_args():
		for plan in ["merge","spend","reserve"]:replay(Full.new(),plan)
		save_report()
		return
	for route in ["T3c","T3b"]:
		for mode in ["A","B","C","D","E"]:play_all(route,mode)
		play_all(route,"D",false)
	transfer_test(false)
	transfer_test(true)
	retry_training()
	control_limits()
	separate_training()
	save_report()
