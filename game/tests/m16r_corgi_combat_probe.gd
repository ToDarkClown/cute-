extends "res://tests/m8_support_probe.gd"
## Real resolver on a controlled lane. No producer, window, account or natural win.
const Codes=preload("res://tests/m16r_corgi_strikes.gd")

func field(path:String,stage:int)->Dictionary:
	var f:=support_fixture(path,stage)
	# A paid member and an independent unpaid twin. Both can reach the target.
	f.m.coordinates[f.twin.pad]=f.m.coordinates[f.g.pad]+Vector2(0,4)
	f.b.tick=100
	return f

func receipt_for(f:Dictionary,kind:String)->Dictionary:
	for i in range(f.m.route_events.size()-1,-1,-1):
		if f.m.route_events[i].kind==kind:return f.m.route_events[i]
	return {}

func contact_case(branch:String,stage:int)->void:
	var f:=field(branch,stage)
	var front:=foe(f,330)
	var second:=foe(f,345)
	var kind:String=("m16_charge_wave" if stage==2 else "m16_shoulder") if branch==Codes.Bump else ("m16_heavy_bash" if stage==2 else "m16_shield_bash")
	# No held target, help, formation, heal or damage to nearby allies is needed.
	f.c.held_by.clear()
	var hp:int=front.hp
	var one:=shot(f,f.g,front,10)
	var two:=shot(f,f.g,second,10)
	check(one>0 and two>0 and seen(f,kind)==0,"first two ordinary contacts")
	check(f.m.route_runtime_view(f.g.id).get("m16_contacts",0)==2,"armed on two hits even when target changes")
	var other:=foe(f,900)
	check(shot(f,f.g,other,10)==0 and other.hp==200,"no attack outside real reach")
	other.distance=330;other.hp=0
	check(shot(f,f.g,other,10)==0,"dead target is not a contact")
	var base_only:=shot(f,f.twin,front,10)
	check(base_only==one and not f.m.route_runtime_view(f.twin.id).has("m16_contacts"),"unpaid sibling does not inherit training")
	var prior:int=front.hp
	var hits_before:int=f.m.events.size()
	var third:=shot(f,f.g,front,10)
	check(third>one and prior-front.hp==third,"replacement amplified one real armor/HP transaction")
	var hits:int=0
	for ev in f.m.events.slice(hits_before):
		if ev.get("kind")=="hit" and ev.get("to")==front.id:hits+=1
	check(hits==1,"no normal-plus-special duplicate")
	var r:=receipt_for(f,kind)
	check(not r.is_empty() and r.amount==third and r.target==front.id and r.id==f.g.id,"single real primary receipt")
	check(f.m.route_runtime_view(f.g.id).get("m16_contacts",-1)==0,"one per three")
	# Second stands ahead of front: no false tail/area. Kill during impact still settles.
	check(r.get("m16_rear_hp",-1)==0 and seen(f,kind)==1,"lone front effect; no hidden AoE")
	for i in 2:shot(f,f.g,second,10)
	front.hp=1
	check(shot(f,f.g,front,10)==1 and seen(f,kind)==2,"overkill limited; lethal third still emits once")
	check(hp>front.hp,"genuine HP loss")
	if branch==Codes.Cover:
		var expected:int=5 if stage==2 else 3
		var until:int=f.b.tick+(22 if stage==2 else 14)
		check(f.g.shield_pools[Codes.Guard].amount==expected and f.g.shield_pools[Codes.Guard].until==until,"self shield refresh capped, correct expiry")
		var pre:int=f.g.hp
		arc(f,f.g,2)
		check(f.g.hp==pre and seen(f,"m16_guard_absorb")==1 and f.g.shield_pools[Codes.Guard].amount<expected,"own shield really consumed; no HP loss")
		check((f.g.brace_until>f.b.tick)==(stage==2),"heavy shield has independent short brace")
	else:check(not f.g.shield_pools.has(Codes.Guard),"offense does not borrow shield")
	shot(f,f.g,second,10)
	check(f.m.route_runtime_view(f.g.id).get("m16_contacts",0)==1,"primed before death")
	arc(f,f.g,500)
	check(f.g.hp<=0 and not f.m.route_runtime_view(f.g.id).has("m16_contacts"),"down clears standing contact counter")
	f.g.hp=f.m.stats(f.g.actor).hp
	shot(f,f.g,second,10)
	check(f.m.route_runtime_view(f.g.id).get("m16_contacts",0)==1,"revived guardian starts over")
	traces.append({"branch":branch,"tier":stage,"normal":one,"third":third,"actual":r.duplicate(true),"tick":f.b.tick})

func tails_and_controls()->void:
	var f:=field(Codes.Bump,2)
	var front:=foe(f,330)
	var a:=foe(f,312)
	var b:=foe(f,278)
	var extra:=foe(f,260)
	var wrong:=foe(f,307,"slime",1)
	var far:=foe(f,100)
	for i in 3:shot(f,f.g,front,10)
	var r:=receipt_for(f,"m16_charge_wave")
	check(a.hp<200 and b.hp<200 and extra.hp==200 and wrong.hp==200 and far.hp==200,"two nearest same-lane bounded targets only")
	check(r.get("m16_rear_hp",0)==400-a.hp-b.hp and r.get("m16_rear_points",[]).size()==2,"actual secondaries reconciled")
	var path:Array=r.get("m16_path",[])
	check(path.size()>2 and path[0]==f.c.pos(front) and path.back().x<path.front().x,"wave follows incoming lane")
	check(a.push_at==f.b.tick+1 and b.push_at<0 and seen(f,"push")==1,"one real control reservation")
	var prior:float=a.distance
	f.b.tick+=1
	f.c.move_enemies()
	check(prior-a.distance>44.0,"actual post-tick push, not a hint")
	for i in 6:shot(f,f.g,front,6)
	check(seen(f,"m16_charge_wave")==3 and seen(f,"push")==1,"offense repeats independently of control cooldown")
	b.elite=true
	check(not Codes.may_push(f.c,b),"elite immune even at low control history")
	b.elite=false;b.boss={"id":"test_immune"}
	check(not Codes.may_push(f.c,b),"boss immunity preserved")
	traces.append({"kind":"local_wave","cue":r.duplicate(true),"actual_push":prior-a.distance})

func lifecycle_case()->void:
	var m=Bench.new()
	prepare(m,"G134");m.t10_growth=true
	check(m.configure_rework(true,{},false),"join actual campaign")
	m.m8_enabled=true
	var b=m.state.battle
	b.food=48
	var first:Dictionary={}
	var second:Dictionary={}
	for i in m.map_data().pads.size():
		if not m.place("bigmouth",i):continue
		var g:Dictionary=b.guardians.back()
		m.coordinates[g.pad]=Vector2(330,8)
		if first.is_empty():first=g
		else:second=g;break
	m.chosen_routes.bigmouth=Codes.Bump
	var food:int=b.food
	check(not first.is_empty() and not second.is_empty(),"separate legal hires")
	check(m.train(m.quote(first.id)) and m.train(m.quote(second.id)) and b.food==food-8,"two separate actual payments")
	check(m.start_wave(),"real wave begin")
	m.combat.rebuild_values()
	var f={"m":m,"g":first,"b":b,"c":m.combat}
	var e:=foe(f,330)
	e.hp=400;e.max_hp=400
	shot(f,first,e);shot(f,second,e);shot(f,first,e)
	check(m.route_runtime_view(first.id).get("m16_contacts",0)==2 and m.route_runtime_view(second.id).get("m16_contacts",0)==1,"concurrent trained instances do not share charge")
	shot(f,second,e);shot(f,first,e)
	check(seen(f,"m16_shoulder")==1 and m.route_runtime_view(second.id).get("m16_contacts",0)==2,"first guardian's release does not consume second's")
	shot(f,second,e)
	check(seen(f,"m16_shoulder")==2,"second guardian releases independently")
	var remote:Dictionary=foe(f,340)
	remote.burrow_state="underground"
	var shield_hits:int=seen(f,"m16_shoulder")
	check(shot(f,first,remote)==0 and m.route_runtime_view(first.id).get("m16_contacts",0)==0,"underground target cannot prime cycle")
	var derived:Dictionary=m.combat.action(first.id,e.id,3,"bigmouth","route_extra");derived.primary=true
	m.combat.apply_attack(derived,{})
	check(m.route_runtime_view(first.id).get("m16_contacts",0)==0 and seen(f,"m16_shoulder")==shield_hits,"derived settlement never primes a strike")
	shot(f,first,e);shot(f,first,e)
	check(m.restart_campaign(),"real whole-level restart")
	check(m.route_runtime_view(first.id).get("m16_contacts",0)==0 and m.chosen_routes.is_empty(),"restart clears receipts/cycle")

func abi_control()->void:
	Engine.remove_meta("garden_guard_player")
	var legacy:=support_fixture(Codes.Bump,1)
	var old:=foe(legacy,330)
	for i in 6:shot(legacy,legacy.g,old)
	check(seen(legacy,"m16_shoulder")==0 and old.hp==176,"old comparison model unchanged")
	Engine.set_meta("garden_guard_player",true)
	for path in [Codes.Bump,Codes.Cover]:
		var f:=field(path,0)
		var e:=foe(f,330)
		for i in 6:shot(f,f.g,e,4)
		check(not f.m.route_runtime_view(f.g.id).has("m16_contacts") and seen(f,"m16_shoulder")==0 and seen(f,"m16_shield_bash")==0,"free route never impersonates paid "+path)
	var cover:=field(Codes.Cover,2)
	cover_case(cover,2)
	var free_bump:=field(Codes.Bump,0)
	bump_case(free_bump,0)
	var chest:=field(Codes.Cover,2)
	chestnut_case(chest,2)

func run():
	var args=OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" or "--test-user" not in args or "--m16r-combat" not in args or args.size()<3:quit(2);return
	var home=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=k or (home!="" and p.get_base_dir()!=home):quit(2);return
		home=p.get_base_dir()
	abi_control()
	for path in [Codes.Bump,Codes.Cover]:
		for tier in [1,2]:contact_case(path,tier)
	tails_and_controls()
	lifecycle_case()
	Engine.remove_meta("garden_guard_player")
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	if out==null:quit(3);return
	out.store_string(JSON.stringify({"schema":"m16r.corgi-resolver/1","assertions":assertions,"failures":failures,"traces":traces,"source":"isolated paid real resolver, controlled straight lane; not a natural victory, native window or human QA"},"\t"))
	out.close()
	print("M16r corgi resolver: ",assertions," assertions, failures=",failures)
	quit(int(not failures.is_empty()))
