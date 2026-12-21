extends "res://tests/treasure_baseline.gd"
const Trial=preload("res://tests/t3_model.gd")

func setup(stage,original=false):
	var m=Trial.new()
	prepare(m,Trial.LEVELS[stage])
	if not original:m.enable_partner(stage)
	var team=[["bigmouth",10],["bigmouth",3],["healer",7]]
	if stage=="T3b":
		m.farm(0)
		m.farm(m.state.battle.route.fertile_plot)
		team=[["bigmouth",4],["bigmouth",5],["mushroom",7],["healer",3]]
	for pair in team:check(m.place(pair[0],pair[1]),"place "+str(pair))
	m.combat.observation={}
	return m

func wave(m):
	var b=m.state.battle
	if not m.start_wave():
		check(false,"start wave")
		return
	for i in 5000:
		if b.phase!="battle":return
		if b.level=="G134" and b.wave==1 and i==310:check(m.use_tool("whistle_focus",Vector2(396,424)),"cart")
		m.tick()
	check(false,"wave bound")

func pick(m,id):
	var b=m.state.battle
	var source=b.reward_queue[0].source
	if id=="skip":return m.decline_balance_reward(source)
	return m.choose_upgrade(id,source)

func prep(m):
	var b=m.state.battle
	if b.wave==1 and b.level=="G017":m.farm(0)
	if b.wave==2 and b.level=="G134":
		m.farm(b.route.fertile_plot)
		m.place("longneck",2)

func seek(m,stage):
	wave(m)
	if stage=="T3a":
		check(pick(m,"bigmouth_counter"),"counter")
		prep(m)
		wave(m)
		wave(m)
	check(m.state.battle.phase=="reward","reward")

func sample(stage,first,last,original=false,swap=false):
	var m=setup(stage,original)
	var b=m.state.battle
	var row={"stage":stage,"first":first,"last":last,"original":original,"move":swap,"waves":[],"seed":b.seed,"tree":b.tree}
	for i in 4:
		if b.phase!="prep":break
		wave(m)
		var w={"hp":b.hp,"food":b.food,"leaks":b.leaks,"units":b.guardians.map(func(g):return [g.actor,g.id,g.pad,g.hp]),"damage":b.report.damage,"heal":b.report.heal,"offers":b.candidates.duplicate()}
		row.waves.append(w)
		if b.phase=="reward":
			var id=first if i==0 else last
			if id=="auto":id="repair" if "repair" in b.candidates else b.candidates[0]
			if not pick(m,id):
				check(false,"failed pick "+id+" "+str(w.offers))
				break
			w.chosen=id
			w.stats=[m.stats("bigmouth").damage,m.stats("bigmouth").hp,m.stats("healer").heal]
		if b.phase=="prep":
			prep(m)
			if i==0 and swap:check(m.swap_guardian(3,3),"swap")
	row.merge({"phase":b.phase,"coins":m.state.profile.coins,"count":m.count,"events":m.log_rows,"shots":m.comparisons,"observation":m.combat.observation,"owner":m.owner})
	if first==Trial.PAIR:
		check(m.count>0 and b.form=="","real trigger")
		if stage=="T3b":
			check(m.comparisons.any(func(x):return x.target!=x.old and x.damage>0),"changed shot lands")
		else:
			check(m.log_rows.all(func(x):return x[0]!="bump" or (x[3]==1 and x[6]>0 and x[6]<=88)),"leader and lane distance")
	if stage=="T3a" and not original:
		check(row.waves[2].offers==["bite","thick_hide","herbs"],"fixed final offer")
		check(row.waves[2].stats=={"bite":[10,90,8],"thick_hide":[9,106,8],"herbs":[9,90,10]}[last],"actual stats")
	traces.append(row)
	print(stage,first,last,swap,b.phase,b.hp,m.count,m.comparisons.filter(func(x):return x.old!=x.target).size(),row.waves.map(func(w):return w.offers))
	return row

func add_enemy(m,dist,actor="slime"):
	m.combat.spawn({"enemy":actor,"lane":0,"distance":dist})
	var e=m.state.battle.enemies.back()
	e.distance=dist
	return e

func boundaries():
	var m=setup("T3c")
	seek(m,"T3c")
	var b=m.state.battle
	var source=b.reward_queue[0].source
	check(not m.choose_upgrade(Trial.PAIR,"stale"),"reject stale")
	check(pick(m,Trial.PAIR) and not m.choose_upgrade(Trial.PAIR,source),"one choice")
	check(b.form=="" and m.owner==1 and m.start_wave(),"instance")
	var g=b.guardians[0]
	var c=m.combat
	c.rebuild_values()
	var heal={"to":g.id,"from":3,"amount":6,"snail":false}
	g.hp=m.stats("bigmouth").hp
	c.settle_heals([heal])
	check(not m.leaf,"overheal")
	g.hp-=2
	var front=add_enemy(m,728.0)
	var tail=add_enemy(m,640.0,"shell_slime")
	var equal=add_enemy(m,640.0)
	var excluded=add_enemy(m,720.0)
	excluded.elite=true
	b.enemies.reverse()
	c.block_enemies()
	check(c.held.get(front.id)==g.id and c.behind(front).id==tail.id,"true block, nearest and ID")
	var expected=m.Balance.damage(roundi(m.stats("bigmouth").damage*.5),m.enemy_armor(tail),0)
	var hp=tail.hp
	c.settle_heals([heal,heal])
	check(m.leaf,"actual heal")
	var a=c.action(g.id,front.id,1,g.actor)
	a.primary=true
	c.apply_attack(a,{})
	check(not m.leaf and m.count==1 and hp-tail.hp==expected and tail.distance==640.0,"same step armor once")
	c.apply_attack(a,{})
	check(m.count==1 and b.followups.is_empty(),"no recursion")
	tail.distance=639.9
	equal.lane=1
	check(c.behind(front).is_empty(),"range and lane")
	g.hp-=2
	c.settle_heals([heal])
	c.apply_attack(a,{})
	check(m.leaf and m.count==1,"retain leaf")
	equal.lane=0
	equal.distance=728.0
	tail.burrow_state="underground"
	check(c.behind(front).is_empty(),"zero gap and hidden")
	tail.burrow_state="ground"
	tail.distance=685.0
	front.distance=300.0
	front.target=g.id
	c.block_enemies()
	check(not c.held.has(front.id),"stale target not held")
	traces.append({"boundary":m.log_rows,"expected":expected})
	m=setup("T3b")
	seek(m,"T3b")
	check(pick(m,Trial.PAIR) and m.start_wave(),"mushroom")
	b=m.state.battle
	c=m.combat
	c.rebuild_values()
	var blocked=add_enemy(m,532.0)
	var fast=add_enemy(m,724.0)
	c.block_enemies()
	c.resolving=true
	check(c.valid_enemies(b.guardians[2])[0].id==blocked.id,"prefer held")
	b.focus_id=fast.id
	check(c.valid_enemies(b.guardians[2])[0].id==fast.id,"manual focus")
	c.resolving=false
	m=setup("T3c")
	seek(m,"T3c")
	m.choice_index=1
	check(pick(m,Trial.PAIR) and m.owner==2 and m.swap_guardian(2,10),"alternate leader follows")
	m.farm(0)
	check(m.recall(2) and m.place("bigmouth",10) and m.unit(m.owner).is_empty(),"no inheritance")
	check(m.restart_campaign() and m.owner==-1,"restart")
	m=setup("T3c")
	check(m.recall(3),"remove helper")
	seek(m,"T3c")
	check(Trial.PAIR not in m.state.battle.candidates and pick(m,"route_health"),"legal fallback")

func retry_case():
	var m=setup("T3c")
	seek(m,"T3c")
	check(pick(m,Trial.PAIR),"bind")
	prep(m)
	var b=m.state.battle
	# Leave the selected guard on the north side and withdraw support.
	check(m.recall(2) and m.recall(3) and m.swap_guardian(1,4),"weak solo")
	for n in 2:
		if b.phase!="prep":break
		if not m.can_start():check(m.place("bigmouth",4),"replace fallen")
		wave(m)
	if b.phase=="reward":
		check(pick(m,"skip"),"post wave skip")
		for g in b.guardians.duplicate():m.recall(g.id)
		check(m.place("bigmouth",4),"final solo")
		wave(m)
	check(b.phase=="defeat","lose for retry")
	if b.phase=="defeat":
		check(m.retry_wave() and m.owner==1 and not m.leaf and m.state.battle.phase=="reward","restore pre-choice route")
		traces.append({"retry":m.state.battle.wave,"owner":m.owner,"cards":m.state.battle.candidates})

func run():
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(2)
		return
	sample("T3a","bigmouth_counter","herbs",true)
	for id in ["bite","thick_hide","herbs"]:sample("T3a","bigmouth_counter",id)
	for stage in ["T3b","T3c"]:
		var last="auto" if stage=="T3b" else "herbs"
		sample(stage,"route_heal" if stage=="T3b" else "bigmouth_counter",last,true)
		sample(stage,"skip",last,true)
		sample(stage,"route_attack",last)
		sample(stage,Trial.PAIR,last)
	sample("T3b",Trial.PAIR,"auto",false,true)
	boundaries()
	retry_case()
	save_report()
