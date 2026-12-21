extends "res://tests/treasure_baseline.gd"
## Deterministic resolver-edge fixtures. Geometry is a straight marked lane, not
## evidence that every campaign map/battle organically triggers each effect.
const Trial=preload("res://tests/rework_campaign_model.gd")
const Book=preload("res://tests/rework_route_catalog.gd")
class Bench extends Trial:
	var coordinates={}
	func pad_position(index:int)->Vector2:
		return coordinates.get(index,super.pad_position(index))
	func enemy_position(e:Dictionary)->Vector2:
		return Vector2(e.distance,56*e.lane)

func fixture(id:String,team:Array)->Dictionary:
	var m=Bench.new()
	prepare(m,"G134")
	check(m.configure_rework(true,{},false),"isolate "+id)
	var b=m.state.battle
	b.food=100
	var made=[]
	for actor in team:
		var success=false
		for index in m.map_data().pads.size():
			if not m.place(actor,index):continue
			var g:Dictionary=b.guardians.back()
			m.coordinates[index]=Vector2(330+made.size()*16,8)
			made.append(g)
			success=true
			break
		check(success,"place "+actor)
	var actor=Book.ROUTES[id].actor
	m.chosen_routes[actor]=id
	check(m.train(m.quote(made[0].id)),"runtime train edge setup "+id)
	check(m.start_wave(),"start "+id)
	m.combat.rebuild_values()
	return {"m":m,"b":b,"c":m.combat,"g":made[0],"u":made}

func foe(f,d:float,actor:String="slime",lane:int=0)->Dictionary:
	f.c.spawn({"lane":lane,"enemy":actor})
	var e:Dictionary=f.b.enemies.back()
	e.distance=d
	e.hp=200
	e.max_hp=200
	return e

func shot(f,from,to,raw=4,strong=false)->int:
	var a=f.c.action(from.id,to.id,raw,from.actor)
	a.primary=true
	a.x=f.c.pos(to).x
	a.y=f.c.pos(to).y
	if strong:a.visual="power_shot"
	return f.c.apply_attack(a,{})

func damage(f,o,raw=5)->void:
	f.c.apply_attack(f.c.action(5555,o.id,raw,"slime","enemy"),{})

func seen(f,key)->int:
	return f.m.route_events.filter(func(ev):return ev.kind==key).size()

func record(f,key)->void:
	traces.append({"route":key,"events":f.m.route_events.duplicate(true)})

func guards_and_medic()->void:
	var f=fixture("bigmouth_bump",["bigmouth","healer"])
	var front=foe(f,330)
	var tail=foe(f,270)
	f.c.block_enemies()
	f.g.hp-=5
	f.c.settle_heals([{"from":f.u[1].id,"to":f.g.id,"snail":false,"amount":5}])
	shot(f,f.g,front)
	check(tail.hp<200 and tail.push_distance==32 and seen(f,"push")==1 and seen(f,"bump")==1,"bump: real heal, held target, back damage and paid push")
	shot(f,f.g,front)
	check(seen(f,"bump")==1,"no recursion or free second leaf")
	record(f,"bigmouth_bump")
	f=fixture("bigmouth_cover",["bigmouth","healer"])
	front=foe(f,330)
	var slinger=foe(f,220,"shell_thrower")
	f.c.block_enemies()
	var hp=f.u[1].hp
	var old=f.g.hp
	f.b.seed_projectiles=[{"from":slinger.id,"to":f.u[1].id,"damage":10,"land":f.b.tick,"origin":[220,0]}]
	f.c.settle_seed_projectiles({})
	var cues=f.m.events.filter(func(ev):return ev.get("kind")=="enemy_skill_cue" and ev.get("phase")=="cast" and ev.get("effect")=="throw")
	check(not cues.is_empty() and cues[0].get("intercepted_by",-1)==f.g.id and cues[0].hp_lost==0 and cues[0].redirected_hp_lost>0,"keep original impact marker but report correct health recipient")
	check(f.u[1].hp==hp and f.g.hp<old and seen(f,"brace")==1 and seen(f,"cover")==1,"cover: one recipient, trained brace")
	f.c.hit_throw(slinger.id,slinger.actor,10,f.u[1],{})
	check(f.u[1].hp<hp and seen(f,"cover")==1,"cover once")
	record(f,"bigmouth_cover")
	f=fixture("healer_relay",["healer","bigmouth","bigmouth","longneck"])
	for friend in f.u:
		if friend.id!=f.g.id:friend.hp-=10
	var h={"from":f.g.id,"to":f.u[1].id,"amount":5,"snail":false}
	f.c.settle_heals([h])
	check(seen(f,"relay")==2 and f.m.route_runtime(f.g.id).spent,"medic relay distinct second and paid third")
	f.c.settle_heals([h])
	check(seen(f,"relay")==3,"third hop once")
	f.m.coordinates[f.u[1].pad]=Vector2(340,8)
	f.m.coordinates[f.u[2].pad]=Vector2(466,8)
	f.u[2].hp-=2
	check(f.c.wounded(f.g,f.u[1],[f.u[1].id,f.u[3].id],false).get("id")==f.u[2].id,"relay includes exactly 126px")
	f.m.coordinates[f.u[2].pad]=Vector2(466.2,8)
	check(f.c.wounded(f.g,f.u[1],[f.u[1].id,f.u[3].id],false).is_empty(),"relay rejects >126px")
	record(f,"healer_relay")
	f=fixture("healer_leaf",["healer","bigmouth"])
	for i in 40:
		f.c.guardians([],[])
		f.b.tick+=1
	check(seen(f,"charge")==1,"idle charge over 40 real steps")
	var patient=f.u[1]
	var maxhp=f.m.stats(patient.actor).hp
	patient.hp=ceili(maxhp*.35)+1
	damage(f,patient,15)
	check(seen(f,"rescue")==1 and seen(f,"shield")==1 and patient.hp>0,"trained leaf shield then legal emergency heal")
	record(f,"healer_leaf")

func ranged_and_fog()->void:
	var f=fixture("longneck_pierce",["longneck"])
	f.m.coordinates[f.g.pad]=Vector2(330,0) # on axis
	var front=foe(f,360)
	var first=foe(f,410)
	var second=foe(f,495)
	var wrong=foe(f,380,"slime",1)
	shot(f,f.g,front,6,true)
	check(first.hp<200 and second.hp<200 and wrong.hp==200 and seen(f,"pierce")==2,"straight fourth shot pierces two reachable targets, never other lane")
	var second_hp=second.hp
	f.m.coordinates[f.g.pad]=Vector2(330,8)
	shot(f,f.g,front,6,true)
	check(second.hp==second_hp,"angled ray does not bend down the road")
	record(f,"longneck_pierce")
	f=fixture("longneck_snipe",["longneck"])
	front=foe(f,398)
	var caster=foe(f,365,"shell_thrower")
	caster.throw_at=40
	f.g.attack_count=3
	f.c.choosing_attack=true
	check(f.c.valid_enemies(f.g)[0].id==caster.id,"fourth shot points at windup")
	f.b.focus_id=front.id
	check(f.c.valid_enemies(f.g)[0].id==front.id,"manual focus wins")
	f.b.focus_id=-1
	f.c.choosing_attack=false
	shot(f,f.g,caster,6,true)
	check(caster.throw_at<0 and seen(f,"interrupt")==1,"real interrupt")
	record(f,"longneck_snipe")
	f=fixture("fog_corridor",["fog"])
	front=foe(f,340)
	first=foe(f,320)
	second=foe(f,330)
	f.c.fog_fields()
	var strip=f.m.route_runtime(f.g.id).get("strip",{})
	check(not strip.is_empty() and strip.hi-strip.lo==176,"trained corridor spans extra upstream distance")
	var arriving=foe(f,strip.lo+2)
	f.c.fog_fields()
	check(arriving.s5_slows.any(func(row):return row.get("evo_source")==f.g.id),"corridor affects later arrivals")
	record(f,"fog_corridor")
	f=fixture("fog_runner",["fog"])
	front=foe(f,368)
	first=foe(f,320)
	second=foe(f,329)
	front.move_up_until=42
	first.move_up_until=42
	f.c.fog_fields()
	check(f.m.route_runtime(f.g.id).get("runner",-1)==front.id and not second.s5_slows.any(func(row):return row.slow>.39),"replace group pulse, prioritize actual accelerated front")
	front.move_up_until=0
	f.b.tick+=1
	f.c.fog_fields()
	check(f.m.route_runtime(f.g.id).runner==first.id and seen(f,"slow")==1,"transfer remaining strong mist")
	record(f,"fog_runner")

func artillery()->void:
	var f=fixture("mushroom_burst",["mushroom","bigmouth"])
	var front=foe(f,350)
	var tail=foe(f,240)
	var side=foe(f,230)
	f.c.block_enemies()
	shot(f,f.g,front)
	check(tail.hp<200 and side.hp<200 and seen(f,"echo")==1,"true block echo hits outside first blast only")
	shot(f,f.g,front)
	check(seen(f,"echo")==1,"echo never chains into itself")
	record(f,"mushroom_burst")
	f=fixture("mushroom_mat",["mushroom"])
	front=foe(f,360)
	tail=foe(f,470)
	shot(f,f.g,front)
	var last=front.hp
	shot(f,f.g,tail)
	check(front.hp<last and f.b.zones.size()==1 and f.b.zones[0].x==470 and seen(f,"echo")==1,"old mat bursts once only on relocation, one live mat")
	record(f,"mushroom_mat")
	f=fixture("deepseek_rebound",["deepseek"])
	front=foe(f,380)
	tail=foe(f,370)
	f.c.tidal(f.g)
	f.b.tick+=1
	f.c.move_enemies()
	check(front.distance<380 and tail.distance<370 and seen(f,"rebound")==1 and tail.hp<200,"two actual pushes, one landing impact")
	record(f,"deepseek_rebound")
	f=fixture("deepseek_pool",["deepseek"])
	front=foe(f,355)
	f.c.tidal(f.g)
	var z=f.c.zone_for(f.g,"tide")
	var end=z.until
	f.b.tick+=1
	f.c.move_enemies()
	front.distance=450
	f.c.move_enemies()
	check(z.x==419 and z.until==end and seen(f,"pool")==2 and front.push_at<0,"mark follows downstream without resetting lifetime or pushing")
	record(f,"deepseek_pool")

func cat_and_bell()->void:
	var f=fixture("claude_fold",["claude","bigmouth","healer"])
	var friend=f.u[1]
	var foe1=foe(f,346)
	f.c.paper(f.g)
	check(friend.shield>0 and f.u[2].shield==0 and f.g.shield==0,"fold protects one near center")
	damage(f,friend,18)
	check(seen(f,"shield")==1 and f.b.guardians.any(func(g):return g.id!=friend.id and g.shield>0),"depleted paper sends separate shield to second guardian")
	record(f,"claude_fold")
	f=fixture("claude_trap",["claude","bigmouth"])
	foe1=foe(f,360)
	var back=foe(f,344)
	f.c.paper(f.g)
	check(back.s5_slows.any(func(s):return s.until==80) and not foe1.s5_slows.any(func(s):return s.until==80) and f.u[1].shield==0,"trap slows followers for another second, no shield")
	record(f,"claude_trap")
	f=fixture("bell_duet",["bell","longneck","mushroom"])
	foe1=foe(f,366)
	f.c.bells()
	f.u[1].cooldown=25
	f.u[2].cooldown=25
	shot(f,f.u[1],foe1)
	shot(f,f.u[1],foe1)
	check(seen(f,"duet")==0,"one performer cannot complete duet")
	shot(f,f.u[2],foe1)
	check(seen(f,"duet")==1 and f.u[1].cooldown<25 and f.u[2].cooldown<25,"two independent real attacks reduce only ordinary cooldown")
	record(f,"bell_duet")
	f=fixture("bell_watch",["bell","bigmouth","longneck"])
	f.c.bells()
	var cd=f.g.cooldown
	damage(f,f.u[1],10)
	damage(f,f.u[2],10)
	check(f.g.cooldown==maxi(1,cd-20) and seen(f,"watch")==1 and f.u[1].buff_until<=0,"two different wounded prompt next shield beat")
	record(f,"bell_watch")

func shield_boundaries()->void:
	var f=fixture("claude_fold",["claude","claude","healer"])
	var recipient=f.u[2]
	f.c.paper_caster=f.g
	check(f.c.grant_shield(recipient,4,"seal")==4,"first cat contribution")
	f.c.paper_caster=f.u[1]
	check(f.c.grant_shield(recipient,4,"seal")==0,"refresh contributes nothing")
	f.c.grant_shield(recipient,7,"seal")
	f.c.paper_caster={}
	damage(f,recipient,4)
	check(seen(f,"shield")==1 and recipient.shield==3,"first layer depleted, second remains")
	f.b.tick+=121
	f.c.expire_shield(recipient)
	check(recipient.shield==0 and seen(f,"shield")==1,"no shield pass on expiry")
	f.c.grant_shield(recipient,3,"seal")
	damage(f,recipient,3)
	check(seen(f,"shield")==1,"unowned shield cannot duplicate a paid trigger")

func run():
	if "--test-user" not in OS.get_cmdline_user_args():
		quit(2)
		return
	guards_and_medic()
	ranged_and_fog()
	artillery()
	cat_and_bell()
	shield_boundaries()
	check(traces.size()==16 and Book.ROUTES.size()==16,"16 route fixtures completed")
	print("T7 resolver edge fixtures: ",traces.size()," routes, failures=",failures)
	save_report()
