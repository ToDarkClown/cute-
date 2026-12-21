extends "res://tests/treasure_baseline.gd"
## Independent integration trajectories: real authored enemies; legitimate budget,
## placement, wave commands, crops, selections and training. No damage/HP/range overrides.
const Rework=preload("res://tests/rework_campaign_model.gd")

func choose_pad(m,actor:String,preferred:String)->int:
	var b=m.state.battle
	var best=-1
	var high=-INF
	for i in m.map_data().pads.size():
		if not m.placement_error(actor,i).is_empty():continue
		var value=score_pad(m,actor,i)
		for g in b.guardians:
			if g.hp<=0:continue
			var gap=m.pad_position(i).distance_to(m.pad_position(g.pad))
			if g.actor==preferred:
				value+=14*maxf(0,1-gap/190.0)
			if actor=="healer" and gap<=m.stats(actor).radius:value+=8
		if value>high:
			high=value
			best=i
	return best

func crop_cycle(m):
	var b=m.state.battle
	for i in b.plots.size():
		if m.mature(i):m.farm(i)
		if b.plots[i]==-1:m.farm(i,false,"leafy" if m.battle_crop_open("leafy") else "daikon")

func try_pay(m,wanted:Array,stats:Dictionary):
	var b=m.state.battle
	for rid in wanted:
		for g in b.guardians:
			if g.hp<=0 or m.route_for(g.id)!=rid or m.is_trained(g.id) or b.food<Rework.PRICE:continue
			var ticket=m.quote(g.id)
			var before=g.duplicate(true)
			var before_food=b.food
			var ok=m.train(ticket)
			check(ok and not m.train(ticket) and b.food==before_food-Rework.PRICE and g==before,"one real transaction preserving fighter "+b.level)
			if ok:stats.training.append([b.wave,int(g.id),rid,before_food,int(b.food)])

func plan(m,team:Array,preferred:String):
	for actor in team:
		if m.state.battle.guardians.any(func(g):return g.hp>0 and g.actor==actor):continue
		if not m.can_recruit(actor):continue
		var p=choose_pad(m,actor,preferred)
		if p>=0:check(m.place(actor,p),"place "+actor)

func offer(m,targets:Array,stats:Dictionary):
	var b=m.state.battle
	for _limit in 6:
		if b.phase!="reward":return
		var source:String=b.reward_queue[0].source
		var opts=m.current_route_options()
		var roster=b.guardians.filter(func(g):return g.hp>0)
		var seen={}
		var off_board:=0
		for r in opts:
			var actor=m.route_info(r).actor
			var fielded=roster.any(func(g):return g.actor==actor)
			if not fielded:off_board+=1
			check(not seen.has(actor) and (fielded or m.recruitable_route_pad(r)>=0) and m.can_recruit(actor) and not m.chosen_routes.has(actor) and m.chosen_routes.size()<m.capacity(),"offer legal "+b.level+" "+r)
			seen[actor]=true
		check(opts.is_empty() or (b.candidates==opts and opts.size()<=3 and off_board<=1),"real distinct cards, no hidden cycle")
		var chosen:String=""
		for r in targets:
			if r in opts:
				chosen=r
				break
		if chosen=="" and not opts.is_empty():chosen=opts[0]
		if chosen=="":
			chosen="repair" if "repair" in b.candidates else ("field_rations" if "field_rations" in b.candidates else b.candidates[-1])
		var previous=m.chosen_routes.size()
		var is_route=chosen in opts
		var accepted=m.choose_upgrade(chosen,source)
		check(accepted and not m.choose_upgrade(chosen,source),"selected exactly once "+b.level+" "+chosen)
		if not accepted:return
		check(m.chosen_routes.size()==previous+int(is_route),"route count advances only for distinct route")
		stats.selection.append([b.wave,source,chosen,opts.duplicate(),b.phase])
	check(b.phase!="reward","bounded reward progress")

func trajectory(id:String,team:Array,wanted:Array,preferred:String,preset:Array=[]):
	var m=Rework.new()
	prepare(m,id)
	var ledger={}
	check(m.configure_rework(true,ledger,true,false),"fresh trial "+id)
	var b=m.state.battle
	var row={"level":id,"capacity":m.capacity(),"seed":b.seed,"goal":b.goal.kind,"training":[],"selection":[],"waves":[],"event_counts":{},"samples":[],"max_routes":0}
	for step in m.level().waves.size()+2:
		if b.phase in ["defeat","victory"]:break
		if b.phase=="goal":m.complete_goal()
		if b.phase!="prep":break
		crop_cycle(m)
		
		if step==0:
			for pair in preset:check(m.place(pair[0],pair[1]),"legal natural cluster "+id+str(pair))
		try_pay(m,wanted,row)
		plan(m,team,preferred)
		var start_hp=b.hp
		var start_grain=b.food
		check(m.start_wave(),"launch "+id)
		var start_tick=b.tick
		var last_seq=0 if m.route_events.is_empty() else m.route_events[-1].seq
		var ticks=0
		while b.phase=="battle" and ticks<5300:
			if ticks==0 and m.hunt_active():
				for key in ["box","hay","vault"]:
					if m.command_box(b.id,b.wave,key):break
			m.tick()
			if m.route_events.size()>0 and int(m.route_events[-1].seq)>last_seq:
				var i=m.route_events.size()-1
				while i>=0 and int(m.route_events[i].seq)>last_seq:
					var ev=m.route_events[i]
					var k=str(ev.route)+"/"+str(ev.kind)
					row.event_counts[k]=row.event_counts.get(k,0)+1
					if row.samples.size()<130:row.samples.append([ev.wave,ev.tick,ev.id,ev.target,k,ev.amount])
					i-=1
				last_seq=int(m.route_events[-1].seq)
			ticks+=1
		check(ticks<5300 and b.phase!="battle","bounded authored wave "+id)
		row.waves.append([step+1,start_tick,ticks,start_grain,start_hp,b.food,b.hp,b.phase,b.guardians.map(func(g):return [g.id,g.actor,g.pad,g.hp])])
		if b.phase=="reward":offer(m,wanted,row)
		row.max_routes=maxi(row.max_routes,m.chosen_routes.size())
	if b.phase=="goal":m.complete_goal()
	check(b.phase in ["victory","defeat"],"real terminal "+id)
	row.goal_end=b.goal.duplicate(true)
	row.earned_healing=b.report.get("heal",0)
	row.actual_seal_grant=b.report.get("seal_shield",0)
	row.actual_seal_absorption=b.report.get("seal_absorbed",0)
	row.outcome=b.phase
	row.chosen=m.chosen_routes.duplicate()
	row.treasure=m.paid
	row.ledger=ledger.duplicate()
	row.hunt=m.hunt_active()
	row.options_used=row.selection.size()
	row.wave_actions=m.route_totals.duplicate(true)
	check(row.max_routes<=row.capacity and row.options_used>0,"bounded multi-choice "+id)
	traces.append(row)
	print("INDEPENDENT ",id," ",row.outcome," ",b.hp," ",row.chosen," ",row.event_counts)
	checkpoint()

func run():
	var args=OS.get_cmdline_user_args()
	if not "--test-user" in args or args.is_empty():quit(2);return
	var cases=[["G148",["bigmouth","healer","longneck","mushroom","claude"],["bigmouth_cover","longneck_snipe","healer_relay"],"bigmouth"],
		["G278",["bigmouth","claude","healer","longneck","mushroom"],["claude_fold","healer_relay","bigmouth_cover"],"bigmouth"],
		["G292",["longneck","bigmouth","mushroom","healer","deepseek"],["longneck_pierce","mushroom_burst","bigmouth_bump"],"bigmouth"]]
	var focused=[
		["G134",["bigmouth","healer","mushroom","longneck"],["healer_relay","mushroom_burst","bigmouth_bump"],"bigmouth",[["bigmouth",1],["bigmouth",9],["healer",3],["mushroom",7]]],
		["G278",["bigmouth","healer","longneck","claude"],["healer_relay","longneck_pierce","bigmouth_bump"],"bigmouth",[["bigmouth",1],["longneck",7],["healer",2],["bigmouth",4]]]]
	for spec in focused:trajectory(spec[0],spec[1],spec[2],spec[3],spec[4])
	for spec in cases:trajectory(spec[0],spec[1],spec[2],spec[3])
	var f=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"traces":traces,"complete":true,"method":"real authored trajectories; legal profile C and resources; no adjusted waves or health; scripted not human"}, "  "))
	f.close()
	quit(int(not failures.is_empty()))
