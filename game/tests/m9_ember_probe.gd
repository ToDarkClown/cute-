extends "res://tests/m8_fire_rain_probe.gd"
## Real native damage resolver in a deliberately controlled geometry/resource fixture.
## Records actual HP and committed receipts. Not a normal-grain victory or native-window review.
func setup_ember(tier:int,owners:int=1,new_rules:bool=true)->Dictionary:
	var f:=stage("claude","claude_trap",tier,owners)
	check("m9_enabled" in f.m,"M9 isolated game model exposes an explicit switch")
	f.m.set("m9_enabled",new_rules)
	return f

func burns(f:Dictionary,who:int=-1,legs:String="fire_afterburn")->Array:
	var rows:Array=[]
	for e:Dictionary in f.m.route_events:
		if e.kind!="fire_tick" or e.get("m8_leg","")!=legs or float(e.amount)<=0:continue
		if who<0 or e.target==who:rows.append([int(e.tick),int(e.id),int(e.target),int(e.amount)])
	return rows

func scene(label_:String,f:Dictionary,body:Dictionary)->void:
	traces.append({"case":label_,"hp":int(body.hp),"through_tick":int(f.b.tick),
		"afterburn_receipts":burns(f,body.id),"carry_receipts":burns(f,body.id,"fire_ember"),
		"real_jump_ticks":burns(f,-1,"fire_spark"),"transfers":seen(f,"ember_spread")})

func cases()->void:
	for new_rules in [false,true]:
		var f:=setup_ember(1,1,new_rules);var tank:=foe(f,360.)
		toss(f,f.g,tank);advance(f,30);var before:int=tank.hp;advance(f,40)
		var realized:=burns(f,tank.id)
		check((not realized.is_empty())!=new_rules,"stationary E1, field expires t31, t35 bonus: V8 yes V9 no")
		check(tank.hp==(before if new_rules else before-FireField.net(f.c,f.g,tank,1)),"stationary actual HP change (not effect count only)")
		scene("stationary_M9" if new_rules else "stationary_M8_reproduction",f,tank)
	for movement in ["exit","reentry_before","reentry_after_expiry","leave_after_expiry","exit_return_exit"]:
		var f:=setup_ember(1);var host:=foe(f,360.);toss(f,f.g,host);advance(f,8)
		if movement=="leave_after_expiry":
			advance(f,32);host.distance=480.
		else:
			host.distance=480.;advance(f,11)
			if movement in ["reentry_before","exit_return_exit"]:host.distance=360.;advance(f,18)
			if movement=="exit_return_exit":host.distance=482.;advance(f,26)
			if movement=="reentry_after_expiry":advance(f,32);host.distance=360.
		advance(f,34);var before:int=host.hp;advance(f,40)
		var should_spend:bool=movement in ["exit","exit_return_exit"]
		check(burns(f,host.id).size()==int(should_spend) and ((host.hp<before)==should_spend),"real movement: "+movement)
		scene(movement,f,host)
	var refreshed:=setup_ember(1)
	var stationary:=foe(refreshed,360.)
	var distant:=foe(refreshed,470.)
	toss(refreshed,refreshed.g,stationary);advance(refreshed,9)
	toss(refreshed,refreshed.g,distant);advance(refreshed,46)
	check(burns(refreshed).is_empty(),"same owner replaces field at distant spot: no real departure")
	scene("same_owner_replacement",refreshed,stationary)
	for tier in [1,2]:
		var f:=setup_ember(tier);var host:=foe(f,360.);var runner:=foe(f,400.);var parallel:=foe(f,360.,"slime",1)
		toss(f,f.g,host);advance(f,6)
		f.c.extra(f.g,host,999,{},"controlled_lethal");f.c.departures();advance(f,41)
		check(burns(f,host.id).is_empty() and seen(f,"ember_spread")==int(tier==2),"confirmed death: no host bonus, E2 transfers only once")
		check((runner.hp<200)==(tier==2) and parallel.hp==200,"real E2 carried burn reaches only nearest legal same-road victim")
		scene("actual_body_death_E%d"%tier,f,runner)
	var stacked:=setup_ember(1,3);var target:=foe(stacked,360.)
	for i in 3:
		toss(stacked,stacked.u[i],target)
	advance(stacked,8);target.distance=475.;advance(stacked,42)
	var paid:=burns(stacked,target.id)
	check(paid.size()==2,"3 independent throws: only 2 eligible strongest afterburns")
	var valid:bool=paid.size()==2
	for r:Array in paid:
		if r[1] not in [stacked.u[0].id,stacked.u[1].id]:valid=false
	check(valid,"third owner does not steal or double-pay a stronger owner's carry")
	scene("three_independent_sources",stacked,target)

func run():
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args or "--m9" not in args or DisplayServer.get_name()!="headless":quit(2);return
	var base:=ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir().path_join("tmp").simplify_path().to_lower()+"/"
	if not str(args[0]).replace("\\","/").simplify_path().to_lower().begins_with(base+"checks/"):quit(2);return
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		if not OS.get_environment(key).replace("\\","/").simplify_path().to_lower().begins_with(base):quit(2);return
	cases()
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"scope":"controlled-real-combat, isolated, not normal food or a window test","assertions":assertions,"failures":failures,"traces":traces},"\t"))
	f.close();quit(int(not failures.is_empty()))

