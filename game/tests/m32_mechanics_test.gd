extends "res://tests/m3_battle_matrix.gd"
## Focused branch fixtures, deliberately separate from the normal-economy
## full-stage battles. Selected waves, contact distance and almost-dead states
## are injected explicitly; movement, hit, claim and end transactions are real.
const Trial=preload("res://tests/m32_session.gd")
var records:Array=[]

func make_p(sample:String):
	var m=Trial.new()
	var skin:="B1"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scenery="):skin=arg.trim_prefix("--scenery=").to_upper()
	if not m.enable_trial_session() or not m.configure_t10(true,true,true,"replace",13402,false,FLAGS) or not m.configure_m32(sample,"N",false,{},skin):
		verify(false,sample+" config "+m.last_error);return null
	var id=m.m3_level_id()
	for p in m.campaign.predecessors(id):m.state.profile.cleared.append(p);m.unlock_clear(p)
	Growth.install(m,"C",m.state.profile.cleared.size());m.state.settings.tutorial=false
	if not m.start_mission(false,id) or not m.m1_active():verify(false,sample+" start "+m.last_error);return null
	return m

func start_test_wave(m,wi:int)->bool:
	var b:Dictionary=m.state.battle
	b.wave=wi
	var pad:=best_pad(m,"bigmouth",0)
	if pad<0 or not m.place("bigmouth",pad) or not m.start_wave():
		verify(false,m.m3_sample+" real guard and start");return false
	return true

func p03()->void:
	var m=make_p("P03")
	if not m:return
	var b:Dictionary=m.state.battle
	verify(b.has("outpost"),"P03 native outpost installed")
	if not b.has("outpost"):return
	var expected:=Vector2(424,368) if m.m1_layout().has("trial_outpost_progress") else (Vector2(704,368) if m.m32_scenery=="B2" else Vector2(788,368))
	verify(b.outpost.hp==42 and b.outpost.lane==0 and m.S5Combat.Outpost.point(m).is_equal_approx(expected),"P03 current midpoint / historical elbow on its actual lane")
	if not start_test_wave(m,0):return
	var s:Dictionary=b.outpost
	m.combat.spawn({"enemy":"armadillo","lane":0,"distance":s.at-10.0})
	var e:Dictionary=b.enemies.back();e.control_until=-1
	var attacks:Array=[];m.combat.rebuild_values()
	for tick in 12:m.combat.Outpost.step(m.combat,b,attacks)
	verify(e.has("outpost_held") and s.landed>0 and not attacks.is_empty(),"P03 native held and hit-frame")
	s.hp=1;e.outpost_swing=s.clock
	m.combat.Outpost.receive(m.combat,b)
	verify(s.hp==0 and b.hp>0 and b.phase=="battle" and not e.has("outpost_held"),"P03 scout loss releases block without losing warehouse")
	records.append({"p":"P03","scope":"contact fixture","at":s.at,"landed":s.landed,"lost":s.hp==0,"warehouse":b.hp})

func p04()->void:
	for side in ["north","south"]:
		var m=make_p("P04")
		if not m:return
		var b:Dictionary=m.state.battle;b.wave=1
		verify(b.has("counterraid_choice") and m.CounterRaid.awaiting(b),"P04 native nest decision "+side)
		if not b.has("counterraid_choice"):return
		var raw:Array=m.wave_queue()
		verify(raw.size()==15 and not m.start_wave(),"P04 no choice shows full 15 and blocks launch (shipped rule)")
		var expected:Array=raw.filter(func(s):return s.get("counterraid_group","")!=side)
		var earned:int=m.session_coins()
		var cho:bool=m.CounterRaid.choose(m,side)
		var land:bool=m.CounterRaid.arrive(m)
		verify(cho and land and m.wave_queue()==expected and expected.size()==13,"P04 removes exactly "+side+" pair without retiming other 13 rows")
		verify(not m.CounterRaid.choose(m,side) and not m.CounterRaid.arrive(m) and m.session_coins()==earned,"P04 cannot choose/reward twice")
		records.append({"p":"P04","side":side,"before":raw,"after":m.wave_queue(),"impact":m.CounterRaid.impact(m.state.battle,side)})

func p06()->void:
	var m=make_p("P06")
	if not m:return
	var b:Dictionary=m.state.battle
	verify(b.has("sluice_auto") and m.Sluice.valid_level(b.balance_level,m.m1_layout().paths),"P06 native allowed revision and geometry")
	if not b.has("sluice_auto") or not start_test_wave(m,2):return
	var assigned:Dictionary={};var crossings:Array=[];var changed:=false
	var first_tick:int=m.Sluice.schedule(b).switch_tick
	for i in 1300:
		if b.phase!="battle":break
		var tick:int=b.tick
		m.tick()
		for e:Dictionary in b.enemies:
			if not e.get("sluice_committed",false):continue
			if not assigned.has(e.id):
				assigned[e.id]=e.lane
				crossings.append({"id":e.id,"lane":e.lane,"tick":tick})
			elif assigned[e.id]!=e.lane:changed=true
	var before:=crossings.any(func(r):return r.tick<first_tick and int(r.lane)<2)
	var after:=crossings.any(func(r):return r.tick>=first_tick and int(r.lane)>=2)
	verify(before and after and not changed,"P06 real W3 crossings on both banks; advanced enemies never teleport")
	records.append({"p":"P06","switch_tick":first_tick,"crossings":crossings,"ever_switched_after_crossing":changed})

func p08()->void:
	var m=make_p("P08")
	if not m:return
	var b:Dictionary=m.state.battle
	verify(not m.orders_complete() and b.goal.shipped.is_empty(),"P08 empty order account")
	for item in ["leafy","daikon","leafy"]:
		var n:int=m.order_remaining(item)
		b.plots[0]=int(m.crop(item).main_waves);b.plot_crops[0]=item
		verify(m.can_ship_order(0) and m.ship_order(0).begins_with("已交货") and b.plots[0]==-1 and m.order_remaining(item)==n-1,"P08 real shipment "+item)
		verify(not m.can_ship_order(0) and not m.ship_order(0).begins_with("已交货") and m.order_remaining(item)==n-1,"P08 duplicate shipment refused")
	verify(m.orders_complete() and b.goal.shipped=={"leafy":2,"daikon":1},"P08 full exact ledger")
	var shipped:Dictionary=b.goal.shipped.duplicate()
	verify(m.start_mission(false,"G015","",false,true) and m.state.battle.goal.shipped.is_empty(),"P08 retry clears partial accounts")
	records.append({"p":"P08","scope":"ripe crop transaction fixture","shipped":shipped,"retry":m.state.battle.goal.shipped})

func p10()->void:
	for lane in 2:
		var m=make_p("P10")
		if not m or not start_test_wave(m,0):return
		var b:Dictionary=m.state.battle
		var starts:Array=b.goal.hp.duplicate()
		b.goal.hp[lane]=1;b.shield=0
		m.combat.spawn({"enemy":"slime","lane":lane,"distance":0})
		var e:Dictionary=b.enemies.back();e.distance=m.path_length(lane)
		var dest:Vector2=m.enemy_position(e)
		m.tick()
		verify(starts==[6,6] and b.goal.hp[lane]==0 and b.goal.hp[1-lane]==6 and b.goal.result=="basket_lost" and b.phase=="defeat","P10 independent "+str(lane)+" endpoint loss")
		var want:=Vector2(564,200) if lane==0 else Vector2(284,368)
		verify(dest.is_equal_approx(want),"P10 reach actual "+str(lane)+" target")
		var result:Array=b.goal.hp.duplicate()
		verify(m.start_mission(false,"G278","",false,true) and m.state.battle.goal.hp==[6,6],"P10 retry fully restores both baskets")
		records.append({"p":"P10","lane":lane,"dest":str(dest),"lost":result,"retry":m.state.battle.goal.hp})

func p11()->void:
	var m=make_p("P11")
	if not m or not start_test_wave(m,1):return
	var b:Dictionary=m.state.battle;var cart:Dictionary=b.goal.cart
	var a:Array=m.wave_queue().filter(func(r):return r.has("ambush_progress"))
	verify(cart.spawned and cart.hp==14 and not a.is_empty(),"P11 actual cart and ambush rows")
	for i in 4:m.tick()
	var warnings:Array=b.report.mechanics.filter(func(r):return r.kind=="ambush_warning")
	verify(not warnings.is_empty(),"P11 native 60-tick warning before ambush")
	cart.distance=3*56.0;cart.wait_left=15;cart.hp=1
	m.combat.spawn({"enemy":"armadillo","lane":0,"distance":cart.distance,"cart_hunter":true})
	var e:Dictionary=b.enemies.back();e.distance=cart.distance;e.cooldown=0
	m.combat.tick_cart(b,b.mechanics.escort)
	verify(cart.hp==0 and b.goal.result=="cart_lost" and b.hp==0,"P11 stopped cart can be hit and destroyed")
	m.tick()
	verify(b.phase=="defeat" and m.start_mission(false,"G201","",false,true) and m.state.battle.goal.cart.hp==14,"P11 loss & clean retry")
	records.append({"p":"P11","scope":"late-stop low HP fixture","warnings":warnings,"loss":b.goal.result})

func p12()->void:
	var m=make_p("P12")
	if not m or not start_test_wave(m,5):return
	var b:Dictionary=m.state.battle
	var bosses:Array=m.wave_queue().filter(func(r):return r.get("boss",false))
	verify(bosses.size()==1 and "low_fog" in b.mechanics.rules,"P12 W6 one boss and low fog")
	if bosses.size()!=1:return
	m.combat.spawn(bosses[0])
	var e:Dictionary=b.enemies.back()
	# Boundary setup only: phase-2 contact and a legal control window at impact.
	# Telegraph, active window, interruption and damage emission use native code.
	e.hp=maxi(1,floori(float(e.max_hp)*.4));e.target=b.guardians[0].id;e.boss.ready=b.tick
	var attacks:Array=[]
	m.combat.tick_bosses(b,attacks)
	verify(e.boss.phase==2 and int(e.boss.warning_until)>b.tick,"P12 second phase announces burst before hit")
	if int(e.boss.warning_until)>b.tick:
		b.tick=e.boss.warning_until;e.control_until=b.tick+8
		m.combat.tick_bosses(b,attacks)
		verify(attacks.is_empty() and b.report.mechanics.any(func(r):return r.kind=="boss_interrupt"),"P12 actual counter interrupted in control window")
	e.hp=0
	m.combat.departures()
	verify(b.goal.boss_defeated and b.phase=="battle","P12 native boss departure does not skip finale")
	var receipt:Array=b.report.mechanics.filter(func(r):return r.kind=="boss_defeated")
	m.combat.departures()
	verify(receipt.size()==1 and b.report.mechanics.filter(func(r):return r.kind=="boss_defeated").size()==1,"P12 exactly one boss receipt")
	records.append({"p":"P12","scope":"W6 native death path; not damage-balance evidence","w6":bosses,"receipt":receipt})

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not ("--test-user" in args and "--preview" in args and "--rework" in args) or DisplayServer.get_name()!="headless":quit(2);return
	var base:=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var path:=OS.get_environment(k).replace("\\","/").simplify_path()
		if path.get_file().to_upper()!=k or not DirAccess.dir_exists_absolute(path) or (base!="" and base!=path.get_base_dir()):quit(2);return
		base=path.get_base_dir()
	target_file=args[0].replace("\\","/").simplify_path()
	if base.get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not base.get_file().begins_with("s5_m32_mechanics_test_") or not target_file.to_lower().begins_with(workspace_tmp().to_lower()+"/checks/") or target_file.get_file()!="m32_mechanics_test.json":quit(2);return
	p03();p04();p06();p08();p10();p11();p12()
	var f:=FileAccess.open(target_file,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"complete":true,"checks":observations,"failures":failures,"records":records,"scope":"Controlled transition fixtures; not natural-economy wins."},"\t"));f.close()
	print("M32 special branches: ",observations.size()," checks; failures = ",failures)
	quit(0 if failures.is_empty() else 1)
