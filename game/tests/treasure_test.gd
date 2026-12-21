extends "res://tests/treasure_baseline.gd"
const Trial=preload("res://tests/treasure_model.gd")

func fresh_trial(ledger={}):
	var m=Trial.new()
	prepare(m,"G017")
	m.enable(ledger)
	return m

func deploy(m):
	m.farm(0)
	for pair in [["longneck",10],["longneck",3]]:
		check(m.place(pair[0],pair[1]),"deploy")

func click(m,key):
	var b=m.state.battle
	return m.command_box(b.id,b.wave,key)

func advance(m,n=5000):
	var b=m.state.battle
	for i in n:
		if b.phase!="battle":break
		m.tick()
	if n==5000:check(b.phase!="battle","bounded wave")

func choose(m):
	var b=m.state.battle
	for i in 8:
		if b.phase!="reward":return
		var pick="bigmouth_counter" if "bigmouth_counter" in b.candidates else b.candidates[0]
		if not m.choose_upgrade(pick,b.reward_queue[0].source):
			check(false,"choose")
			break

func win(ledger,all_boxes):
	var m=fresh_trial(ledger)
	var b=m.state.battle
	deploy(m)
	if all_boxes:
		m.farm(1)
		m.farm(2)
	var waves=[]
	for wave in 4:
		if not m.start_wave():
			check(false,"start "+str(wave))
			break
		if wave==0 and m.left.box>0:
			check(click(m,"box"),"box")
			advance(m,1)
			check(m.left.box==10 and b.guardians[0].cooldown>0 and b.guardians[1].cooldown>0,"together")
		if all_boxes and wave in [1,3] and m.left.hay>0:check(click(m,"hay"),"hay")
		if all_boxes and wave==2 and m.left.vault>0:check(click(m,"vault"),"vault")
		if wave==0 and all_boxes:
			while b.phase=="battle" and m.left.box>0 and b.tick<400:advance(m,1)
			if b.phase=="battle":check(click(m,"vault"),"start vault")
		if wave==3 and all_boxes and m.left.vault>0:
			while b.phase=="battle" and m.left.hay>0 and b.tick<1200:advance(m,1)
			if b.phase=="battle":check(click(m,"vault"),"finish vault")
		advance(m)
		waves.append([b.hp,b.food,b.leaks,m.left.duplicate()])
		choose(m)
		if all_boxes and b.phase=="prep":
			check(m.swap_guardian(b.guardians[1].id,[4,7,4][wave]),"switch coverage")
			if wave==2:check(m.swap_guardian(b.guardians[2].id,11),"cover hay")
			if wave==1:
				m.farm(1)
				m.farm(2)
				check(m.place("longneck",9),"extra range")
	m.settle_trial()
	print(b.phase,m.paid,waves)
	traces.append([b.phase,m.paid,waves,m.history,m.state.profile.coins])
	check(b.phase=="victory" and m.state.profile.coins==19300,"original payout")
	return m.paid

func lose_last_wave(m):
	m.recall(m.state.battle.guardians[1].id)
	m.farm(1)
	m.start_wave()
	click(m,"box")
	advance(m)
	choose(m)
	var b=m.state.battle
	m.farm(0)
	for g in b.guardians.duplicate():m.recall(g.id)
	m.place("longneck",4)
	for i in 2:
		if i==1 and b.phase=="prep" and not m.can_start():m.place("longneck",4)
		if b.phase!="prep" or not m.start_wave():break
		click(m,"hay")
		for step in 1500:
			if b.phase!="battle" or m.left.hay==0:break
			m.tick()
		if m.order=="hay":click(m,"hay")
		advance(m)
		choose(m)
		print("weak",b.phase,b.wave,b.hp)
	if b.phase=="prep":
		for g in b.guardians.duplicate():m.recall(g.id)
		m.farm(1)
		check(m.place("longneck",7),"last solo")
		m.start_wave()
		click(m,"box")
		advance(m,22)
		click(m,"vault")
		advance(m,1)
		click(m,"vault")
		advance(m)

func rollback():
	var m=fresh_trial()
	deploy(m)
	lose_last_wave(m)
	var b=m.state.battle
	print("rollback",b.phase,b.wave,b.hp,m.left,m.retry_wave_number())
	traces.append([b.phase,b.hp,m.history.duplicate(true),m.left])
	check(b.phase=="defeat" and m.pending()==30 and m.left.vault==39 and m.paid==0 and m.claimed.is_empty(),"failed with partial")
	check(m.retry_wave() and m.left=={"box":1,"hay":0,"vault":40} and m.pending()==20,"retry")
	check(m.restart_campaign() and m.left==m.LIFE and m.pending()==0,"reset")

func timing():
	var m=fresh_trial()
	deploy(m)
	m.start_wave()
	var b=m.state.battle
	for i in 700:
		if b.guardians.any(func(g):return m.occupied(g)):break
		advance(m,1)
	check(click(m,"box"),"queue under pressure")
	advance(m)
	check(m.history.any(func(e):return e.size()>2 and e[2]=="defend"),"auto defend")
	check(m.history.any(func(e):return e.size()>2 and e[2]=="resume"),"resume")
	check(m.order=="","wave end")
	traces.append(m.history)

func edge_cases():
	var m=fresh_trial()
	var b=m.state.battle
	check(m.place("longneck",10),"sentinel")
	check(not click(m,"box") and m.start_wave(),"preview")
	check(not click(m,"hay") and not click(m,"unknown") and not m.command_box(b.id,1,"box"),"unreachable or stale")
	var g=b.guardians[0]
	check(click(m,"vault"),"first order")
	g.freeze_until=3
	advance(m,3)
	check(m.left.vault==40,"frozen")
	advance(m,1)
	check(m.left.vault==39 and g.attack_count==0,"thawed without power shot")
	var cd=g.cooldown
	check(click(m,"box") and click(m,"box") and m.order=="" and m.left.vault==39 and g.cooldown==cd,"switch and cancel")
	check(click(m,"vault"),"continue")
	var saved=m.state.duplicate(true)
	var trial=[m.left.duplicate(),m.order]
	advance(m,1)
	m.state=saved
	m.left=trial[0]
	m.order=trial[1]
	advance(m,1)
	check(m.left.vault==39 and saved.battle.guardians[0].cooldown==cd-1,"memory snapshot")
	check(m.restart_campaign() and m.left==m.LIFE and m.order=="","abandon")
	m=fresh_trial()
	m.place("fog",10)
	m.place("bigmouth",3)
	m.start_wave()
	b=m.state.battle
	check(not click(m,"box"),"fog and bigmouth excluded")
	advance(m,1)
	check(m.left.box==12 and b.guardians[1].cooldown==0,"no melee mining")
	m=fresh_trial()
	deploy(m)
	m.start_wave()
	b=m.state.battle
	m.left.box=2 # Last two points, opposite guardian array order.
	b.guardians.reverse()
	b.guardians.back().freeze_until=1
	click(m,"box")
	advance(m,1)
	b.guardians[0].cooldown=0
	advance(m,1)
	check(m.left.box==0 and b.guardians.back().cooldown>0 and b.guardians[0].cooldown==0,"stable final hit")
	traces.append(m.history)
	var reach={}
	for key in m.points:
		var p=m.points[key]
		check(m.road_nearest(p).distance_to(p)>40,"road clearance")
		reach[key]={}
		for actor in ["bigmouth","longneck","fog"]:
			var pads=[]
			for i in m.map_data().pads.size():
				if i!=2 and m.pad_position(i).distance_to(p)<=m.stats(actor).radius:pads.append(i)
			reach[key][actor]=pads
	print(reach)
	traces.append(reach)

func run():
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var ledger={}
	check(win(ledger,false)==10,"first")
	check(win(ledger,true)==50,"difference")
	check(win(ledger,false)==0,"repeat")
	check(win({},true)==60,"full")
	edge_cases()
	timing()
	rollback()
	save_report()
