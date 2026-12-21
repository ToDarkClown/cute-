extends "res://tests/s5_campaign_test.gd"
const Growth = preload("res://scripts/garden_guard/s7_growth_profiles.gd")

func prepare(m, id):
	profile_for(m,id)
	var budget = Growth.install(m,"C",m.campaign.predecessors(id).size())
	check(m.start_mission(false,id),"start "+id)
	return budget

func save_report():
	var f = FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"failures":failures,"traces":traces},"\t"))
	f.close()
	quit(int(not failures.is_empty()))

func run():
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(2)
		return
	for plan in ["merge","spend","reserve"]:
		replay(Model.new(),plan)
	save_report()

func before_waves(_m):pass
func before_step(_m,_ticks):pass
func after_step(_m):pass

func replay(m,plan):
	var early = plan=="merge"
	var reserve = plan=="reserve"
	var id = "G017" if early else "G134"
	var growth = prepare(m,id)
	var b=m.state.battle
	var row={"id":id,"plan":plan,"growth":growth,"seed":b.seed,"version":FileAccess.get_sha256("res://data/campaign_s7/world.json"),
		"level_hash":JSON.stringify(m.level()).sha256_text(),"variant":b.route.variant,"tree":b.tree,"actors":b.campaign_recruits,"tools":b.tools,
		"opening":[b.food,b.plots.duplicate(),m.state.profile.coins],"waves":[],"spawns":[],"inputs":[]}
	traces.append(row)
	m.combat.spawn_observer=func(state,e):row.spawns.append([state.wave,state.tick,e.actor,e.lane])
	if not early:
		row.inputs.append([0,m.farm(0),b.food])
		if reserve:row.inputs.append([0,m.farm(b.route.fertile_plot),b.food])
	var team=[["bigmouth",10],["bigmouth",3],["healer",7]] if early else [["bigmouth",4],["bigmouth",5],["mushroom",7],["healer",3] if reserve else ["longneck",3]]
	for pair in team:
		check(m.place(pair[0],pair[1]),str(pair))
		row.inputs.append([0,pair,b.food])
	before_waves(m)
	while b.phase=="prep" and row.waves.size()<5:
		if not m.start_wave():
			check(false,"start wave")
			break
		var log_row={"start":[b.food,b.hp,b.commands_left],"first":{},"cards":[]}
		row.waves.append(log_row)
		var ticks=0
		while b.phase=="battle" and ticks<5000:
			if reserve and b.wave==1 and ticks==310:
				var fired=m.use_tool("whistle_focus",Vector2(396,424))
				check(fired,"cart")
				row.inputs.append([2,ticks,"cart",fired,b.food])
			before_step(m,ticks)
			m.tick()
			after_step(m)
			for g in b.guardians:
				if g.target>=0 and g.cooldown>0 and not log_row.first.has(g.id):log_row.first[g.id]=ticks+1
			ticks+=1
		check(ticks<5000,"timeout")
		log_row.end=[ticks,b.hp,b.food,b.leaks,b.commands_left,b.plots.duplicate(),b.guardians.map(func(g):return [g.actor,g.pad,g.hp])]
		while b.phase=="reward":
			var chosen=b.candidates[0]
			for card in (["mushroom_mycelium"] if plan=="spend" else ["bigmouth_counter","repair","route_heal","herbs"]):
				if card in b.candidates:
					chosen=card
					break
			if reserve and b.wave==1:check(chosen=="route_heal","healer upgrade")
			log_row.cards.append([b.candidates.duplicate(),chosen])
			if not m.choose_upgrade(chosen,b.reward_queue[0].source):
				check(false,"reward")
				return
		if b.phase=="prep":
			if early and b.wave==1:row.inputs.append([1,m.farm(0),b.food])
			if plan=="spend" and b.wave==1:row.inputs.append([1,m.farm(b.route.fertile_plot),b.food])
			if plan=="spend" and b.wave==2:
				for g in b.guardians:
					if g.hp>0:row.inputs.append([2,"move",g.id,7,m.swap_guardian(g.id,7)])
			if reserve and b.wave==2:
				row.inputs.append([2,m.farm(b.route.fertile_plot),b.food])
				row.inputs.append([2,"longneck",2,m.place("longneck",2),b.food])
	row.result=[b.phase,b.hp,b.food,m.state.profile.coins]
	print(plan,row.inputs,row.result)
