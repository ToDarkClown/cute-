extends "res://tests/rework_t10_tiers_test.gd"
## Controlled native resolver, not a natural farm, draft, window, or player win.
## Only geometry, incoming hits, team placement and starting funds are fixture data.
const Chestnut=preload("res://scripts/garden_guard/s7_chestnut_slinger.gd")
const SUPPORT=["bigmouth_bump","bigmouth_cover","healer_relay","healer_leaf","bell_duet","bell_watch"]

func support_fixture(id:String,stage:int)->Dictionary:
	var f=bench(id,maxi(stage,0))
	f.m.m8_enabled=true
	if stage<0:f.m.chosen_routes.erase(Book.ROUTES[id].actor)
	f.c.rebuild_values()
	return f

func heal_primary(f,n:int=10)->void:
	f.c.settle_heals([{"from":f.g.id,"to":f.u[1].id,"amount":n,"snail":false}])

func arc(f,g,raw:int)->int:
	return f.c.apply_attack(f.c.action(9001,g.id,raw,"slime","enemy","arcane"),{})

func receipt(f,stage:int,id:String)->void:
	traces.append({"route":id,"tier":stage,"hp":f.b.guardians.map(func(g):return [g.id,g.hp,g.shield,g.cooldown]),"route_events":f.m.route_events.duplicate(true)})

func bump_case(f,stage:int)->void:
	var front=foe(f,330)
	var rear=foe(f,270)
	f.m.coordinates[f.u[1].pad]=Vector2(-1000,-1000)
	f.c.block_enemies()
	var count:int=3 if stage>0 else 4
	for j in count-1:shot(f,f.g,front)
	check(rear.hp==200,"no early free bump")
	shot(f,f.g,front)
	check((rear.hp<200)==(stage>=0),"same-lane real backline damage")
	check((rear.push_at>=0)==(stage>0),"only a paid protector schedules a push")
	if stage>0:
		var before:float=rear.distance
		f.b.tick=rear.push_at
		f.c.move_enemies()
		var moved:float=before-rear.distance
		check(absf(moved-(48 if stage==2 else 32))<2,"resolver committed "+str(moved)+"px")
		# Re-arm after proper interval; distinct backliner avoids immunity.
		f.b.tick+=70
		foe(f,300)
		for j in 3:shot(f,f.g,front)
		check(seen(f,"push")==(2 if stage==2 else 1),"E2 second push only after recharge")
	var pre:int=seen(f,"bump")
	f.c.held_by.clear()
	for j in 5:shot(f,f.g,front)
	check(seen(f,"bump")==pre,"cannot charge from false block")

func cover_case(f,stage:int)->void:
	var intended:Dictionary=f.u[1]
	var slinger=foe(f,210,"shell_thrower")
	var hp:int=intended.hp
	f.c.hit_throw(slinger.id,slinger.actor,8,intended,{})
	check(intended.hp<hp and seen(f,"cover")==0,"no false intercept before true block")
	foe(f,330)
	f.c.block_enemies()
	hp=intended.hp
	var ghp:int=f.g.hp
	f.b.seed_projectiles=[{"from":slinger.id,"to":intended.id,"damage":8,"land":f.b.tick,"origin":[210,0]}]
	f.c.settle_seed_projectiles({})
	check((intended.hp==hp)==(stage>=0),"shell belongs to original or protector exactly once")
	check((f.g.hp<ghp)==(stage>=0),"redirect is real protector damage, not savings")
	var brace:int=maxi(0,f.g.brace_until-f.b.tick)
	check(brace==([0,12,20][stage] if stage>=0 else 0),"brace tier")
	var first:int=seen(f,"cover")
	f.c.hit_throw(slinger.id,slinger.actor,4,intended,{})
	check(seen(f,"cover")==first,"recipient shared re-protect gap")
	f.b.tick+=85
	f.c.hit_throw(slinger.id,slinger.actor,4,intended,{})
	check(seen(f,"cover")==first+(1 if stage==2 else 0),"only E2 can cover another shell")

func chestnut_case(f,stage:int)->void:
	var front=foe(f,330)
	f.c.block_enemies()
	var who:Dictionary=f.u[1]
	var src=foe(f,280,Chestnut.ID)
	# Keep native caster busy so it does not manufacture a new shot in this fixture.
	var hp:int=who.hp
	var ph:int=f.g.hp
	f.b.ember_shots=[{"from":src.id,"to":who.id,"land":f.b.tick,"xy":[280,0]}]
	f.c.settle_seed_projectiles({})
	Chestnut.settle(f.c,f.b,{})
	var recipient:Dictionary=f.g if stage>0 else who
	check(recipient.get("ember_source",-1)==src.id,"new burn binds actual recipient")
	check(who.hp==hp and f.g.hp==ph,"no invented impact damage")
	f.b.tick+=Chestnut.PERIOD
	Chestnut.settle(f.c,f.b,{})
	check(f.g.hp<ph and who.hp==hp if stage>0 else who.hp<hp and f.g.hp==ph,"same-source real burn; already burning ally not rescued")
	check(front.hp>0 and seen(f,"cover")==int(stage>0),"one cover receipt per actual burn projectile")

func relay_case(f,stage:int)->void:
	heal_primary(f)
	check(seen(f,"relay")==0,"no fake heal on full friends")
	var p:Vector2=f.c.pad(f.g)
	var radius:float=f.c.values(f.g).radius
	f.m.coordinates[f.u[1].pad]=p+Vector2(radius-10,0)
	f.m.coordinates[f.u[2].pad]=p+Vector2(radius+60,0)
	f.m.coordinates[f.u[3].pad]=p+Vector2(radius+120,0)
	for o in f.u.slice(1):o.hp-=20
	var h:int=f.u[2].hp
	var h3:int=f.u[3].hp
	heal_primary(f)
	check(f.u[2].hp-h==(7 if stage>0 else 0),"paid crosses from first patient, 65% of ten")
	check(f.u[3].hp-h3==(4 if stage==2 else 0),"E2 distinct third patient")
	var n:int=seen(f,"relay")
	f.u[1].hp-=10
	heal_primary(f)
	check(seen(f,"relay")-n==int(stage>0),"third leg has cooldown; no recursion")
	if stage==0:
		f.m.coordinates[f.u[2].pad]=p+Vector2(radius-60,0)
		f.u[1].hp-=10
		h=f.u[2].hp
		heal_primary(f)
		check(f.u[2].hp-h==4,"E0 inside double range, 40%")
	if stage==2:
		f.b.tick+=120
		for o in f.u.slice(1):o.hp-=8
		h3=f.u[3].hp
		heal_primary(f)
		check(f.u[3].hp-h3==4,"second legal third-hop after 120 ticks")

func leaf_case(f,stage:int)->void:
	var victim:Dictionary=f.u[1]
	var r:Dictionary=f.c.rt(f.g)
	for j in 2:
		victim.hp-=5
		heal_primary(f,2)
	check(bool(r.get("leaf",false))==(stage>0),"only paid real heals prepare without full-health downtime")
	if stage<=0:
		victim.hp=f.m.stats(victim.actor).hp
		for j in 40:
			f.c.guardians([],[])
			f.b.tick+=1
		check(bool(r.get("leaf",false))==(stage==0),"unselected has no leaf, E0 charges when team full")
	victim.hp=4
	f.c.grant_shield(victim,2,"basket")
	arc(f,victim,1)
	check(seen(f,"m8_leaf_saved")==0 and (stage<0 or r.get("leaf",false)),"full absorption before leaf: zero net risk")
	arc(f,victim,6)
	check((victim.hp>0)==(stage>0),"paid shield can prevent real down when patient already critical")
	check(seen(f,"m8_leaf_saved")==int(stage>0),"one immediate lethal-prevention receipt, never revives")
	if stage>0:
		var shield_cues:Array=f.m.route_events.filter(func(e):return e.kind=="shield" and e.get("effect")=="leaf_guard")
		check(shield_cues.size()==1 and int(shield_cues[0].amount)==(6 if stage==2 else 4),"paid shield receipt")
		for j in 2:
			victim.hp=3
			heal_primary(f,2)
		f.b.tick+=120
		f.c.expire_shield(victim)
		victim.hp=4
		arc(f,victim,6)
		check((victim.hp>0)==(stage==2),"E2 recharged second real rescue; E1 not repeat")

func duet_case(f,stage:int)->void:
	var e=foe(f,365)
	f.c.bells()
	if stage>=0:
		check(f.c.rt(f.g).concert.end-f.b.tick==(50 if stage>0 else 40)+f.m.growth_bonus("bell_ticks"),"paid useful concert lasts 50")
	var a:Dictionary=f.u[1]
	var b:Dictionary=f.u[2]
	a.cooldown=100
	b.cooldown=100
	shot(f,a,e);shot(f,a,e)
	check(seen(f,"duet")==0,"one repeated singer cannot trigger")
	shot(f,b,e)
	var advance:int=100-a.cooldown
	check(advance==(int(f.c.values(a).interval_ticks*(.7 if stage==2 else .5)) if stage>0 else 0),"real normal cooldown moved not free attack")
	check(seen(f,"m8_duet_return")==0,"scheduled isn't a confirmed attack")
	f.b.tick+=1
	shot(f,a,e)
	check(seen(f,"m8_duet_return")==int(stage>0),"cue only after real receiver action")
	f.b.tick+=121
	f.g.cooldown=0
	f.c.bells()
	for o in [a,b]:
		o.cooldown=100
		shot(f,o,e)
	check(seen(f,"duet")==([0,1,2][stage] if stage>=0 else 0),"two passages only on E2")

func watch_case(f,stage:int)->void:
	f.c.bells()
	f.g.cooldown=100
	var first:Dictionary=f.u[1]
	var second:Dictionary=f.u[2]
	var h:int=first.hp
	arc(f,first,1)
	arc(f,first,1)
	check(f.g.cooldown==100,"same ally twice not a two-person hazard")
	if stage>=0:check(first.hp==h,"first recipient paid in a shield, not HP")
	f.b.tick+=26
	arc(f,second,2)
	check(100-f.g.cooldown==([0,20,30][stage] if stage>=0 else 0),"new 30t window and 2 actual allied hits")
	check(seen(f,"m8_watch_absorb")==(3 if stage>=0 else 0),"real own-shield receipts")
	f.g.cooldown=0
	f.c.bells()
	var top:int=maxi(first.shield,second.shield)
	check(top==(6 if stage==2 else (4 if stage>=0 else 0)),"next normal cast reinforces just one, no extra pulse")

func run():
	var args=OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" or "--test-user" not in args or "--m8-support-probe" not in args or args.size()<3:
		quit(2);return
	var root=""
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var path:String=OS.get_environment(key).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(path) or path.get_file().to_upper()!=key or (root!="" and root!=path.get_base_dir()):
			quit(2);return
		root=path.get_base_dir()
	for id in SUPPORT:
		for stage in [-1,0,1,2]:
			var f:=support_fixture(id,stage)
			match id:
				"bigmouth_bump":bump_case(f,stage)
				"bigmouth_cover":
					cover_case(f,stage)
					var e:=support_fixture(id,stage)
					chestnut_case(e,stage)
					receipt(e,stage,"incoming_chestnut")
				"healer_relay":relay_case(f,stage)
				"healer_leaf":leaf_case(f,stage)
				"bell_duet":duet_case(f,stage)
				"bell_watch":watch_case(f,stage)
			receipt(f,stage,id)
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	if file==null:quit(3);return
	file.store_string(JSON.stringify({"schema":"m8.support-probe/1","complete":true,"source":"native route resolver; artificial funded straight-lane setups; not natural C wins or independent QA","assertions":assertions,"failures":failures,"traces":traces},"\t"))
	file.close()
	print("M8 support: ",assertions," checks, ",failures.size()," failed")
	quit(int(not failures.is_empty()))

