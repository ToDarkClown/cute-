extends "res://tests/rework_route_test.gd"
## Controlled real-resolver edge cases. Not a natural run or a human visual verdict.
const FireRainModule=preload("res://tests/m8_fire_rain.gd")
const FireField=preload("res://tests/m8_fire_field.gd")
const RoadScope=preload("res://scripts/garden_guard/s7_sluice_road_scope.gd")

func stage(actor:String,rid:String,level:int,count:int=1)->Dictionary:
	var m=Bench.new()
	prepare(m,"G134")
	m.t10_growth=true;m.m8_trial=true;m.m8_enabled=true
	check(m.configure_rework(true,{},false),"install isolated real combat "+actor)
	var b:Dictionary=m.state.battle
	b.food=80 # controlled placement only; never cited as a normal-food victory
	var squad:Array=[]
	for u in count:
		for i in m.map_data().pads.size():
			if m.place(actor,i):
				squad.append(b.guardians.back());m.coordinates[i]=Vector2(330+u*2,8);break
	check(squad.size()==count,"legal native placements")
	if rid!="":
		m.chosen_routes[actor]=rid
		for g:Dictionary in squad:
			for j in level:check(m.train(m.quote(g.id)),"pay individual stage "+rid+" "+str(j+1))
	check(m.start_wave(),"enter native wave")
	m.combat.rebuild_values()
	return {"m":m,"b":b,"c":m.combat,"g":squad[0],"u":squad}

func advance(f:Dictionary,to:int)->void:
	while int(f.b.tick)<to:
		f.b.tick+=1;f.c.fog_fields()

func toss(f:Dictionary,g:Dictionary,e:Dictionary,raw:int=6)->void:
	var a:Dictionary=f.c.action(g.id,e.id,raw,g.actor,"normal","arcane")
	a.primary=true;a.x=f.c.pos(e).x;a.y=f.c.pos(e).y
	f.c.apply_attack(a,{})

func cloud(f:Dictionary)->Dictionary:
	return f.m.route_runtime_view(f.g.id).get("m8_cloud",{})

func strong(f:Dictionary,e:Dictionary)->bool:
	return e.s5_slows.any(func(s):return s.get("evo_source",-1)==f.g.id and s.slow>=.399 and s.until>f.b.tick)

func fire_cases()->void:
	for rid in ["","claude_fold","claude_trap"]:
		for tier in ([0] if rid=="" else [0,1,2]):
			var f:=stage("claude",rid,tier)
			var e:=foe(f,360)
			var side:=foe(f,300)
			var far:=foe(f,270)
			var other:=foe(f,360,"slime",1)
			var old:int=e.hp
			f.c.paper(f.g)
			check(f.b.seals.is_empty(),"M8 disables automatic paper shield")
			toss(f,f.g,e)
			advance(f,4)
			check(e.hp==old and f.m.route_runtime_view(f.g.id).has("m8_shot"),"flight does not hit early")
			advance(f,5)
			check(old-e.hp==FireField.net(f.c,f.g,e,4) and seen(f,"fire_impact")==1,"one real impact pays 2/3")
			advance(f,25)
			check(old-e.hp==FireField.net(f.c,f.g,e,6),"direct plus two ticks equals original raw budget even with ember")
			check((side.hp<200)==(rid=="claude_fold" and tier>=1),"upstream first extension is paid only")
			check((far.hp<200)==(rid=="claude_fold" and tier==2),"second pulse has late E2 tail only")
			check(other.hp==200,"no fire on parallel road")
			record(f,"controlled_"+rid+"_E"+str(tier))
	for tier in 3:
		var f:=stage("claude","claude_trap",tier)
		var host:=foe(f,360)
		var catch:=foe(f,490)
		var wrong:=foe(f,465,"slime",1)
		toss(f,f.g,host);advance(f,5)
		host.distance=460.
		advance(f,55)
		var expected:=6 if tier==0 else 7
		check(200-host.hp==FireField.net(f.c,f.g,host,expected),"carried ember only pays third tick after leaving E1/E2")
		check(200-catch.hp==(FireField.net(f.c,f.g,catch,2) if tier==2 else 0),"one E2 relay: nearest on same road")
		check(wrong.hp==200 and seen(f,"ember_spread")==int(tier==2),"no recursive or off-road transfer")
		record(f,"moving_ember_E"+str(tier))
	var triple:=stage("claude","",0,3)
	var tank:=foe(triple,360)
	for i in 3:
		advance(triple,i);toss(triple,triple.u[i],tank)
	advance(triple,28)
	var direct:=FireField.net(triple.c,triple.g,tank,4)
	var tail:=FireField.net(triple.c,triple.g,tank,6)-direct
	check(200-tank.hp==3*direct+2*tail,"three staggered direct hits but only two sustained sources")
	check(not triple.m.route_events.any(func(ev):return ev.kind=="fire_tick" and ev.id==triple.u[2].id),"stable tie chooses earlier two owners across staggered ticks")
	record(triple,"staggered_three_sources")

func rain_cases()->void:
	for rid in ["","fog_corridor","fog_runner"]:
		for tier in ([0] if rid=="" else [0,1,2]):
			var f:=stage("fog",rid,tier)
			var first:=foe(f,360)
			var foot:Vector2=f.c.pad(f.g)
			var pad:int=f.g.pad
			f.g.skill_in=0;f.c.fog_fields()
			check(cloud(f).get("phase")=="lift" and f.g.skill_in==0,"takeoff does not begin cooldown")
			advance(f,4);check(cloud(f).get("phase")=="travel","actual travelling phase")
			advance(f,10)
			check(cloud(f).get("phase")=="rain" and f.g.skill_in==160 and strong(f,first),"rain lands and applies real movement marker")
			var side:=foe(f,290)
			var deep:=foe(f,248)
			var wrong:=foe(f,360,"slime",1)
			advance(f,11)
			check(strong(f,side)==(rid=="fog_corridor" and tier>=1),"only paid corridor reaches 70px behind")
			check(not strong(f,deep) and not strong(f,wrong),"before E2 extension, no late tail or parallel-road rain")
			var speed:float=f.c.speed(first)
			var at:float=first.distance
			f.c.move_enemies()
			check(first.slow>=.399 and first.distance>at and first.distance-at<=speed*f.m.STEP+.01,"native movement consumes rain without rooting unit")
			advance(f,30)
			check(strong(f,deep)==(rid=="fog_corridor" and tier==2),"E2 rain expands at t20 of actual rainfall")
			check(f.g.pad==pad and f.c.pad(f.g)==foot,"weather never moves deployment or new origin")
			if rid=="fog_runner":
				first.move_up_until=300
				var next:=foe(f,350)
				next.move_up_until=300
				var end:int=cloud(f).until
				advance(f,end-5)
				first.target=f.g.id
				advance(f,end-4)
				if tier==0:check(cloud(f).get("phase")=="return" and not strong(f,next),"unpaid chase cannot transfer")
				else:
					check(cloud(f).get("target",-1)==next.id and strong(f,next),"paid chase attaches another moving target")
					check(int(cloud(f).until)-int(f.b.tick)==(20 if tier==2 else 4),"E2 minimum remainder 20, E1 original deadline")
					next.target=f.g.id;advance(f,end-3)
					check(cloud(f).get("phase")=="return" and seen(f,"rain_relay")==1,"second transfer forbidden")
			else:
				advance(f,int(cloud(f).until));check(cloud(f).get("phase")=="return","rain returns on time")
			record(f,"controlled_"+rid+"_E"+str(tier))
	var ff:=stage("fog","fog_runner",1)
	var blocked:=foe(ff,343)
	blocked.target=ff.g.id
	ff.g.skill_in=0;ff.c.fog_fields()
	check(cloud(ff).is_empty() and ff.g.skill_in==0,"blocked ordinary target cannot consume cloud cooldown")
	blocked.target=-1;ff.c.fog_fields()
	blocked.distance=1600;advance(ff,1)
	check(cloud(ff).get("phase")=="return" and ff.g.skill_in==0,"prelanding loss returns without cooldown")
	record(ff,"rain_failed_departure")

func net_delay_receipt()->void:
	var f:=stage("fog","fog_corridor",1)
	var e:=foe(f,340)
	f.g.skill_in=0;f.c.fog_fields();advance(f,10)
	# The isolated bench does not enable the signed natural evidence ledger.
	# Seed only its observation request; both rain and native movement are real.
	e.m8_delay_marks={f.g.id:0}
	FireRainModule.capture_delay(f.c)
	f.c.move_enemies()
	var result:Array=FireRainModule.resolve_delay(f.c)
	check(result.size()==1 and result[0].net_px>0 and result[0].net_px<2,"records net real movement vs passive fog, not whole delay or state grant")
	advance(f,11);e.trap_until=100;e.trap_slow=.49;e.m8_delay_marks={f.g.id:0}
	FireRainModule.capture_delay(f.c);f.c.move_enemies()
	check(FireRainModule.resolve_delay(f.c).is_empty(),"stronger trap receives the delay, not rain")
	advance(f,12);e.trap_until=0;e.m8_delay_marks={f.g.id:0,9999:0}
	FireRainModule.capture_delay(f.c);f.c.move_enemies()
	check(FireRainModule.resolve_delay(f.c).is_empty(),"simultaneous equivalent rain does not double credit")
	advance(f,13);e.push_at=f.b.tick;e.push_distance=12;e.m8_delay_marks={f.g.id:0}
	FireRainModule.capture_delay(f.c);f.c.move_enemies()
	check(FireRainModule.resolve_delay(f.c).is_empty(),"knockback does not become rain distance")
	traces.append({"route":"net_delay","clean_native_step":result})

func boundaries()->void:
	var b:Dictionary={"sluice_auto":2,"route":{"cells":[[[0,0],[1,0],[2,0],[3,0]],[[0,0],[1,0],[1,1],[1,2]]]}}
	var strip:Dictionary={"at":30.,"lane":0,"lo":0.,"hi":80.}
	var neighbor:Dictionary={"distance":48.,"lane":1}
	check(FireField.inside(b,strip,neighbor),"two logical gate paths can share a continuous physical edge")
	neighbor.distance=65.
	check(not FireField.inside(b,strip,neighbor),"after gate split no jump even if physical sprites touch")
	b.sluice_lane=1
	check(not FireField.inside(b,strip,neighbor) and not is_finite(RoadScope.delta(b,0,60,1,65)),"switching active lane leaves committed old enemies on their own road")
	var f:=stage("claude","claude_trap",2)
	var enemy:=foe(f,360)
	var next:=foe(f,380)
	toss(f,f.g,enemy);advance(f,5)
	# Use the actual native kill/removal path, not a fake despawn or a static marker.
	f.c.extra(f.g,enemy,999,{},"controlled_lethal");f.c.departures()
	advance(f,6);check(seen(f,"ember_spread")==1,"confirmed host death after removal can transfer")
	var hasfire:bool=f.m.route_runtime_view(f.g.id).has("m8_fire")
	f.g.hp=0;f.c.departures();advance(f,7)
	check(hasfire and not f.m._instance_state.get(f.g.id,{}).has("m8_fire") and not f.m._instance_state.get(f.g.id,{}).has("m8_embers"),"downed source removes field and carry state")
	for i in 12:foe(f,f.m.path_length(0)+5)
	f.m.tick()
	check(f.b.phase=="defeat" and f.m.can_retry_wave(),"native warehouse failure is retryable")
	check(f.m.retry_wave() and f.m._instance_state.is_empty(),"retry restores pre-wave boundary with no carried fire/cloud")
	var rb:Dictionary=f.m.state.battle
	rb.food=80
	var replaced:=false
	for i in f.m.map_data().pads.size():
		if f.m.place("claude",i):replaced=true;break
	check(replaced and f.m.tier(rb.guardians.back().id)==0 and f.m.route_runtime_view(rb.guardians.back().id).is_empty(),"fresh replacement is not given previous source's state")
	record(f,"native_cleanup")

func run():
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or "--m8" not in args or DisplayServer.get_name()!="headless" or args.is_empty():quit(2);return
	var safe:=ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir().path_join("tmp").replace("\\","/").simplify_path().to_lower()+"/"
	var out:=args[0].replace("\\","/").simplify_path().to_lower()
	if not out.begins_with(safe+"checks/"):quit(2);return
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		if not OS.get_environment(key).replace("\\","/").simplify_path().to_lower().begins_with(safe):quit(2);return
	fire_cases();rain_cases();net_delay_receipt();boundaries()
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	if file==null:quit(2);return
	file.store_string(JSON.stringify({"scope":"controlled-real-resolver; explicit food and positions; not live win or human QA","assertions":assertions,"failures":failures,"traces":traces},"\t"))
	file.close();quit(int(not failures.is_empty()))
