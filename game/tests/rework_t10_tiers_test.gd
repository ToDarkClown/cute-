extends "res://tests/rework_route_test.gd"
## Exercise the real isolated resolvers. Straight-lane fixture is intentional;
## measurements here show what stages do, not how often actual levels trigger them.
var teams={
	"bigmouth_bump":["bigmouth","healer"],"bigmouth_cover":["bigmouth","healer"],
	"healer_relay":["healer","bigmouth","bigmouth","longneck"],"healer_leaf":["healer","bigmouth"],
	"longneck_pierce":["longneck"],"longneck_snipe":["longneck"],"fog_corridor":["fog"],"fog_runner":["fog"],
	"mushroom_burst":["mushroom","bigmouth"],"mushroom_mat":["mushroom"],
	"deepseek_rebound":["deepseek"],"deepseek_pool":["deepseek"],
	"claude_fold":["claude","bigmouth","healer"],"claude_trap":["claude","bigmouth"],
	"bell_duet":["bell","longneck","mushroom"],"bell_watch":["bell","bigmouth","longneck"]}
var minima={
	"bigmouth_bump":[0,32,48],"bigmouth_cover":[0,12,20],
	"healer_relay":[0,3,4],"healer_leaf":[0,4,6],
	"longneck_snipe":[0,1,2],"fog_corridor":[40,40,60],"fog_runner":[0,20,32],
	"mushroom_mat":[0,3,5],"deepseek_pool":[0,64,88],"claude_fold":[0,3,5],"claude_trap":[0,80,90],
	"bell_watch":[0,20,30]}

func bench(id:String,n:int)->Dictionary:
	var m=Bench.new()
	prepare(m,"G134")
	m.t10_growth=true
	check(m.configure_rework(true,{},false),"isolated "+id)
	var b=m.state.battle
	b.food=100
	var members:Array=[]
	for actor in teams[id]+[Book.ROUTES[id].actor]:
		var added=false
		for pad in m.map_data().pads.size():
			if not m.place(actor,pad):continue
			var g=b.guardians.back()
			m.coordinates[pad]=Vector2(330+members.size()*16,8)
			members.append(g)
			added=true
			break
		check(added,"fixture legal seat "+id)
	var twin=members.pop_back()
	m.coordinates[twin.pad]=Vector2(-1000,-1000)
	m.chosen_routes[Book.ROUTES[id].actor]=id
	var g:Dictionary=members[0]
	var q:Array=[]
	var money=b.food
	for stage in n:
		q=m.quote(g.id)
		check(q.size()==8 and q[6]==stage and q[7]==stage+1 and m.train(q) and not m.train(q),"one fresh payment per tier "+id)
	check(m.tier(twin.id)==0 and m.tier(g.id)==n and money-b.food==4*n,"same actor independent "+id)
	if n==2:check(m.quote(g.id).is_empty(),"capped without a third charge "+id)
	check(m.start_wave(),"start "+id)
	m.combat.rebuild_values()
	check(m.quote(twin.id).is_empty(),"not during combat")
	check(m.route_events.filter(func(e):return e.kind not in ["train","learn_route"]).is_empty(),"no effects merely from granting stage "+id)
	return {"m":m,"b":b,"c":m.combat,"g":g,"u":members,"twin":twin}

func metric(f,id:String)->int:
	var g=f.g
	var c=f.c
	match id:
		"bigmouth_bump":
			var a=foe(f,330)
			var z=foe(f,270)
			c.block_enemies()
			shot(f,g,a)
			check(z.hp==200 and z.push_at<0,"no bump before real heal")
			g.hp-=5
			c.settle_heals([{"from":f.u[1].id,"to":g.id,"snail":false,"amount":5}])
			shot(f,g,a)
			return roundi(z.push_distance) if z.push_at>=0 else 0
		"bigmouth_cover":
			var t=foe(f,200,"shell_thrower")
			var h=f.u[1].hp
			c.hit_throw(t.id,t.actor,6,f.u[1],{})
			check(g.brace_until<=f.b.tick and f.u[1].hp<h,"no contact, no redirect")
			foe(f,330)
			c.block_enemies()
			h=f.u[1].hp
			c.hit_throw(t.id,t.actor,6,f.u[1],{})
			check(h==f.u[1].hp and seen(f,"cover")==1,"real cover one recipient")
			return maxi(0,g.brace_until-f.b.tick)
		"healer_relay":
			var heal={"from":g.id,"to":f.u[1].id,"amount":10,"snail":false}
			c.settle_heals([heal])
			check(seen(f,"relay")==0,"full team never makes a relay")
			for o in f.u:
				if o.id!=g.id:o.hp-=12
			c.settle_heals([heal])
			var r=f.m.route_events.filter(func(e):return e.kind=="relay")
			return r[1].amount if r.size()==2 else 0
		"healer_leaf":
			var v=f.u[1]
			damage(f,v,4)
			check(seen(f,"shield")==0,"unarmed leaf does not protect")
			v.hp=f.m.stats(v.actor).hp
			for i in 40:
				c.guardians([],[])
				f.b.tick+=1
			v.hp=ceili(f.m.stats(v.actor).hp*.35)+1
			damage(f,v,15)
			var hits=f.m.route_events.filter(func(e):return e.kind=="shield")
			return 0 if hits.is_empty() else hits[0].amount
		"longneck_pierce":
			f.m.coordinates[g.pad]=Vector2(330,0)
			var a=foe(f,360)
			foe(f,410)
			var z=foe(f,495)
			var off=foe(f,385,"slime",1)
			shot(f,g,a,6,false)
			check(off.hp==200 and z.hp==200 and seen(f,"pierce")==0,"ordinary shot cannot pierce")
			shot(f,g,a,6,true)
			check(off.hp==200,"not cross-lane")
			return 200-z.hp
		"longneck_snipe":
			# The official wave producer passes throw_damage; spawn uses that to
			# initialize the complete throw state, including the idle (-1) value.
			c.spawn({"lane":0,"enemy":"shell_thrower","throw_damage":4})
			var z=f.b.enemies.back()
			z.distance=365;z.hp=200;z.max_hp=200
			shot(f,g,z,2,true)
			check(seen(f,"interrupt")==0,"cannot interrupt a released/idle throw")
			for i in 3:
				z.throw_at=40+f.b.tick
				shot(f,g,z,2,true)
				f.b.tick+=4
			return seen(f,"interrupt")
		"fog_corridor":
			foe(f,340);foe(f,320)
			c.fog_fields()
			check(not f.m.route_runtime(g.id).has("strip"),"two cannot cause triple mist")
			foe(f,330)
			c.fog_fields()
			var strip=f.m.route_runtime(g.id).strip
			var duration=strip.end-f.b.tick
			f.b.tick=strip.end
			var newfoe=foe(f,strip.lo+2)
			c.fog_fields()
			check(not newfoe.s5_slows.any(func(v):return v.get("evo_source")==g.id),"expired strip cleared")
			return duration
		"fog_runner":
			var a=foe(f,368)
			var z=foe(f,320)
			c.fog_fields()
			check(seen(f,"mist")==0,"no speed-up, no runner cast")
			a.move_up_until=90;z.move_up_until=90
			c.fog_fields()
			f.b.tick=f.m.route_runtime(g.id).end-20
			a.move_up_until=0
			c.fog_fields()
			var marks=z.s5_slows.filter(func(v):return v.get("evo_source")==g.id)
			return 0 if marks.is_empty() else marks[0].until-f.b.tick
		"mushroom_burst":
			var a=foe(f,350)
			var z=foe(f,240)
			shot(f,g,a);check(z.hp==200,"unblocked hit cannot echo")
			c.block_enemies()
			shot(f,g,a)
			var lost=200-z.hp
			shot(f,g,a);check(200-z.hp==lost,"spent echo cannot repeat")
			return lost
		"mushroom_mat":
			var a=foe(f,360)
			var z=foe(f,470)
			var crowd=[]
			for i in 5:crowd.append(foe(f,345+i))
			shot(f,g,a)
			var previous_hp=int(a.hp)
			check(seen(f,"echo")==0,"no previous mat")
			shot(f,g,z)
			return crowd.filter(func(e):return e.hp<200).size()+int(a.hp<previous_hp)
		"deepseek_rebound":
			c.tidal(g);check(seen(f,"push")==0,"empty skill cannot push")
			var a=foe(f,380)
			foe(f,370)
			c.tidal(g)
			f.b.tick+=1
			c.move_enemies()
			return 200-a.hp
		"deepseek_pool":
			var a=foe(f,355)
			c.tidal(g)
			var z=c.zone_for(g,"tide")
			var at=z.x
			f.b.tick+=1;c.move_enemies()
			check(z.x==at and a.push_at<0,"standing inside never advances mark")
			a.distance=450
			c.move_enemies()
			return roundi(z.x-at)
		"claude_fold":
			var friend=f.u[1]
			foe(f,346)
			c.paper(g)
			check(seen(f,"shield")==0,"unbroken shield does not relay")
			damage(f,friend,18)
			var hits=f.m.route_events.filter(func(e):return e.kind=="shield")
			return 0 if hits.is_empty() else hits[0].amount
		"claude_trap":
			foe(f,360)
			var z=foe(f,344)
			c.paper(g)
			var a=z.s5_slows.filter(func(s):return s.get("evo_source")==g.id)
			check(f.u[1].shield==0,"trap can't grant fold shield")
			return 0 if a.is_empty() else a[0].until-f.b.tick
		"bell_duet":
			var z=foe(f,366)
			c.bells()
			f.u[1].cooldown=100
			f.u[2].cooldown=100
			shot(f,f.u[1],z);shot(f,f.u[1],z)
			check(seen(f,"duet")==0,"one performer twice cannot pay out")
			shot(f,f.u[2],z)
			return 100-f.u[1].cooldown
		"bell_watch":
			c.bells()
			g.cooldown=100
			damage(f,f.u[1],10);damage(f,f.u[1],10)
			check(g.cooldown==100,"one wounded twice cannot advance beat")
			damage(f,f.u[2],10)
			return 100-g.cooldown
	return -1

func txn()->void:
	var m=Bench.new()
	prepare(m,"G134")
	m.t10_growth=true
	check(m.configure_rework(true,{},false),"txn install")
	var b=m.state.battle
	check(m.place("bigmouth",4) and m.place("bigmouth",5),"two distinct hires")
	m.chosen_routes.bigmouth="bigmouth_bump"
	var a=b.guardians[0]
	var id=a.id
	b.food=8
	a.cooldown=11;a.hp-=4
	m.route_runtime(id)["spent"]=true
	var funded=m.quote(id)
	b.food=3
	check(not m.train(funded) and not m.train(m.quote(id)) and b.food==3,"reject stale balance/shortfall")
	b.food=8
	var original=a.duplicate(true)
	check(m.train(m.quote(id)) and b.food==4 and not m.train(funded),"4 grain I, no replay")
	var second=m.quote(id)
	check(m.swap_guardian(id,5) and not m.train(second),"move invalidates old ticket")
	original.pad=5
	check(m.train(m.quote(id)) and b.food==0 and m.tier(id)==2 and original==m.unit(id) and m.route_runtime(id).spent,"buy II without changing HP, recovery, target, spent counters")
	var stored=m.trained[id].duplicate()
	m.trained[id].erase("tier")
	check(m.tier(id)==1,"legacy paid trial record reads as I")
	m.trained[id]=stored
	var refund=m.recall_refund(a)
	check(m.recall(id) and b.food==refund and m.tier(id)==0,"recall returns hire only")
	b.food+=m.definition("bigmouth").cost
	check(m.place("bigmouth",5) and m.tier(b.guardians.back().id)==0,"replacement begins unpaid, route retained")
	check(m.restart_campaign() and m.chosen_routes.is_empty() and m.training_receipts.is_empty() and m.trained.is_empty(),"whole level clears tiers, receipts and directions")

func run():
	if "--test-user" not in OS.get_cmdline_user_args():quit(2);return
	txn()
	for id in teams:
		var values=[]
		var reset=true
		for n in 3:
			var f=bench(id,n)
			values.append(metric(f,id))
			# Drive the production wave completion/offer boundary, with a controlled empty queue.
			f.b.enemies.clear()
			f.m.route_runtime(f.g.id)["t10_boundary_marker"]=true
			f.m.finish_wave()
			reset=reset and f.b.wave==1 and f.m.tier(f.g.id)==n and not f.m.route_runtime_view(f.g.id).has("t10_boundary_marker")
		check(reset,"per-wave charges reset, paid tiers persist "+id)
		if minima.has(id):check(values==minima[id],id+" measured "+str(values)+" expected "+str(minima[id]))
		else:check(values[1]>values[0] and values[2]>values[1],id+" strictly increasing measured outputs "+str(values))
		traces.append({"route":id,"stages_0_I_II":values,"wave_reset":reset})
	var file=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"traces":traces},"\t"))
	file.close()
	print("T10 paid stages: ",assertions," assertions, ",failures.size()," failures")
	quit(int(not failures.is_empty()))
