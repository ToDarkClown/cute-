extends RefCounted
## Actual natural-grain Q25 playthroughs. These are scripted player decisions,
## not a model tuning patch or a promise of perfect reward on every formation.
const Policy=preload("res://tests/m32_test_policy.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const OPENINGS:Dictionary={
	"Q25-A":[[["longneck",19],["longneck",98]],[["longneck",19],["longneck",50]],[["longneck",19],["longneck",62]],[["longneck",19],["bigmouth",49],["bigmouth",62]]],
	"Q25-B":[[["longneck",38],["bigmouth",20],["bigmouth",72]]],
	"Q25-C":[[["longneck",31],["longneck",26]],[["longneck",31],["longneck",80]],[["longneck",80],["bigmouth",1],["bigmouth",31]],[["longneck",31],["bigmouth",1],["bigmouth",80]],[["longneck",26],["bigmouth",1],["bigmouth",31],["bigmouth",80]],[["longneck",31],["bigmouth",1],["bigmouth",80],["bigmouth",41]],[["longneck",80],["bigmouth",1],["bigmouth",31],["bigmouth",41]],[["bigmouth",1],["bigmouth",31],["bigmouth",80],["bigmouth",41],["bigmouth",70]]]
}
const FOLLOW:Dictionary={
	"Q25-A":[["longneck",98],["longneck",51],["longneck",18],["bigmouth",49],["longneck",50],["bigmouth",62],["healer",79]],
	"Q25-B":[["longneck",64],["longneck",22],["healer",38],["bigmouth",24],["bigmouth",63]],
	"Q25-C":[["longneck",26],["longneck",80],["longneck",31],["bigmouth",1],["longneck",107],["bigmouth",46],["healer",2],["longneck",87]]
}
static func plan_place(m,actor:String,foot:int,w:Dictionary)->bool:
	var b:Dictionary=m.state.battle
	var pid:int=m.m1_layout().pad_to_cell.find(foot)
	var before:int=b.food
	if pid<0 or not m.can_recruit(actor) or not m.placement_error(actor,pid).is_empty():return false
	if not m.place(actor,pid):return false
	w.actions.append(["recruit",actor,foot,b.food,before-b.food])
	return true

static func protect(t,m,opening:Array,follow:Array,n:int,key:String)->Dictionary:
	var b:Dictionary=m.state.battle
	var result:Dictionary={"sample":key,"policy":"outpost-protect-%d"%n,"start_food":b.food,"waves":[],"opening":opening}
	var used:Dictionary={}
	# The second slot remains a normal choice; use the unlocked damage skill if
	# needed. No commands are manufactured during combat and all costs are paid.
	var equip:bool=m.equip_tools(["whistle_focus","radish_aid"]) if m.tool_open("whistle_focus") and m.tool_open("radish_aid") else false
	result.equipped=equip
	for wi:int in m.level().waves.size():
		b=m.state.battle
		if b.phase!="prep":break
		var w:Dictionary={"wave":wi+1,"hp0":b.hp,"grain0":b.food,"actions":[],"outpost_hp0":b.outpost.hp,"min_outpost_hp":b.outpost.hp,"leaks":[]}
		Policy.tend(m,wi,"forward",w.actions)
		if wi==0:
			for pair:Array in opening:
				if plan_place(m,pair[0],pair[1],w):used[pair[1]]=true
				else:w.actions.append(["opening_blocked",pair])
		else:
			for pair:Array in follow:
				if used.has(pair[1]):continue
				if int(m.definition(pair[0]).cost)>b.food:break
				if plan_place(m,pair[0],pair[1],w):used[pair[1]]=true
				elif m.m1_layout().pad_to_cell.find(pair[1])>=0 and pair[1] in m.m1_layout().get("seal_cells",[]):continue
			# If all named follow-up feet are already used, reinforcements follow
			# real free-pad scoring. Save unaffordable grain instead of injecting it.
			if not w.actions.any(func(a):return a[0]=="recruit") and b.food>=int(m.definition("longneck").cost):
				var pid:int=Policy.score_pad(m,"longneck","forward",wi)
				if pid>=0:plan_place(m,"longneck",m.m1_layout().pad_to_cell[pid],w)
		w.guards=b.guardians.map(func(g):return [g.id,g.actor,g.pad,m.tier(g.id)])
		w.prepared_food=b.food
		w.preview=m.wave_queue().duplicate(true);w.direct_count=w.preview.size()
		t.verify(w.direct_count>=15,"outpost policy uses actual queue "+key+"/W"+str(wi+1))
		if not m.start_wave():
			t.verify(false,"outpost policy cannot start "+key);break
		var ticks:=0
		var last_skill:=-10000
		while b.phase=="battle" and ticks<8000:
			# Pay normal active-skill grain only if post-bound enemies are now
			# approaching and a real cast is available; target their actual point.
			if b.outpost.hp>0 and "whistle_focus" in b.tools and b.food>=m.ACTIVE_SKILL_FOOD_COST and b.commands_left>0 and ticks-last_skill>=35:
				var threats:Array=b.enemies.filter(func(e):return e.lane==b.outpost.lane and e.hp>0 and e.distance>=b.outpost.at-120 and e.distance<=b.outpost.at+6)
				threats.sort_custom(func(a,z):return a.distance<z.distance)
				if not threats.is_empty() and (threats.size()>=2 or b.outpost.hp<=20 or (threats[0].distance>=b.outpost.at-50 and threats[0].hp>=20)):
					var enemy:Dictionary=threats[0];var before:int=b.food
					if m.use_tool("whistle_focus",m.enemy_position(enemy),enemy.id):
						last_skill=ticks
						w.actions.append(["cast","whistle_focus",ticks,enemy.id,enemy.distance,b.food,before-b.food])
			if m.order=="" and ticks%40==0:
				for target:String in ["box","hay","vault"]:
					if m.left.get(target,0)>0 and m.command_box(b.id,b.wave,target):break
			var near_goal:Dictionary={}
			for e:Dictionary in b.enemies:
				if float(e.distance)>=m.path_length(e.lane)-16.0:
					near_goal[e.id]={"actor":e.actor,"hp_before_final_tick":e.hp,"distance_before_final_tick":e.distance}
			var n_leaks:int=b.report.leaks.size()
			m.tick();ticks+=1
			for ev:Dictionary in m.events:
				if ev.kind!="leak":continue
				var detail:Dictionary=near_goal.get(ev.get("enemy_id",-1),{}).duplicate(true)
				detail.merge({"tick":ticks,"lane":ev.lane,"lost":ev.amount,"enemy_id":ev.get("enemy_id",-1)},true)
				w.leaks.append(detail)
			# The formal report also records exact actors and lane, including
			# any edge case without a final-tick pre-sample.
			if b.report.leaks.size()!=n_leaks:w["formal_leaks"]=b.report.leaks.filter(func(e):return e.wave==wi).duplicate(true)
			w.min_outpost_hp=mini(w.min_outpost_hp,int(b.outpost.hp))
		t.verify(ticks<8000,"bounded natural outpost policy "+key+"/W"+str(wi+1))
		w.ticks=ticks;w.rewards=Policy.cards(t,m,"forward");b=m.state.battle
		w.outpost=b.outpost.duplicate(true);w.hp1=b.hp;w.grain1=b.food;w.phase=b.phase;w.goal=b.goal.duplicate(true);result.waves.append(w)
		# A fallen post can never be revived. Complete the remaining waves to
		# retain ordinary victory evidence, but do not call it a protected win.
	m.settle_trial()
	result.phase=b.phase;result.hp=b.hp;result.grain=b.food;result.paid=m.paid
	result.protected_win=b.phase=="victory" and b.outpost.hp>0
	result.outpost_hp=b.outpost.hp
	result.outpost_receipt=m.outpost_reward_status()
	if result.protected_win:
		t.verify(result.outpost_receipt.claimed and int(result.outpost_receipt.settled_award)==int(result.outpost_receipt.reward),"protected natural win pays real quoted reward "+key)
	else:
		t.verify(int(result.outpost_receipt.settled_award)==0,"no protected win, no extra payout "+key)
	result.guard_impact=m.q_impact.duplicate(true);result.first_real_guard_hits=m.q_contacts.duplicate(true);result.real_chest_breaks=m.q_recoveries.duplicate(true)
	t.verify(b.phase in ["victory","defeat"],"actual outcome "+key+"/"+result.policy)
	if b.phase=="defeat":
		t.verify(m.restart_campaign() and m.state.battle.phase=="prep" and m.state.battle.guardians.is_empty(),"retry "+key+"/"+result.policy)
		result.retry={"phase":m.state.battle.phase,"wave":m.state.battle.wave,"hp":m.state.battle.hp}
	return result

static func run(t,c:Dictionary)->Array:
	var key:String=c.id
	var attempts:Array=[]
	if key not in OPENINGS:return attempts
	# Q25-C second pass starts with the distinct new front/back combinations;
	# the first four complete historical attempts remain separate evidence.
	var i:=4 if key=="Q25-C" else 0
	var choices:Array=OPENINGS[key].slice(i)
	for opening:Array in choices:
		i+=1
		var m=t.model_for(c.qid,"N")
		if m==null:
			t.verify(false,"outpost policy refused real model");break
		var result:=protect(t,m,opening,FOLLOW[key],i,key)
		attempts.append(result)
		if result.protected_win:break
	return attempts
