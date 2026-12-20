extends "res://tests/s5_balance_v2_test.gd"
const Skills=preload("res://scripts/garden_guard/s5_campaign_skills.gd")
const Scope=preload("res://scripts/garden_guard/s7_sluice_road_scope.gd")
const AT:=Vector2(732,316)
const STRAW_AT:=Vector2(700,316) # Same shared strip, outside the new rear pad clearance.
var evidence:Dictionary={}

func stage(id:String, wave:int, spells:Array):
	var m=Model.new()
	m.state.profile.cleared.assign(m.campaign.predecessors(id))
	m.install_campaign_recruits(m.state.profile)
	check(m.start_mission(false,id),"official "+id)
	check(m.equip_tools(spells),"equip "+str(spells))
	var b:Dictionary=m.state.battle
	b.wave=wave
	return m

func on(m,actor:String,lane:int,point:Vector2):
	var foot:=Skills.lane_at(m,point,lane)
	check(foot.gap<.01,"fixture on actual trace "+str([lane,point]))
	return unit(m,actor,foot.distance,lane)

func live_g222()->void:
	var m=stage("G222",1,["radish_decoy","whistle_focus"])
	var b:Dictionary=m.state.battle
	check(b.has("sluice_auto") and m.Sluice.destination(b)==1,"official W2 opens short")
	guard(m,"bigmouth",6)
	check(m.start_wave(),"start G222 W2 actual spawn schedule")
	var steps:=0
	var victims:Array=[]
	while steps<2600 and b.phase=="battle":
		m.tick();steps+=1
		victims=b.enemies.filter(func(e):return e.lane in [2,3] and m.targetable(e) and m.enemy_position(e).distance_to(STRAW_AT)<135 and m.enemy_position(e).x>=630)
		if not victims.is_empty():break
	check(not victims.is_empty(),"real short-side wave reaches shared warehouse road")
	if victims.is_empty():return
	var before:Dictionary={}
	for e in b.enemies:before[e.id]=e.hp
	var receipt:=[b.food,b.commands_left]
	check(Skills.lane_at(m,AT).lane==0 and absf(Skills.lane_at(m,AT).gap-60.0)<.01,"6.3A original location: projects to internal 0, gap 60")
	check(m.pad_position(11).distance_to(AT)<29 and m.tool_preview("radish_decoy",AT).is_empty() and not m.use_tool("radish_decoy",AT),"original aim is now a blocked deployment spot, not a cross-lane targeting failure")
	check(b.food==receipt[0] and b.commands_left==receipt[1],"blocked pad is free")
	var cast_foot:=Skills.lane_at(m,STRAW_AT)
	check(cast_foot.lane==0 and absf(cast_foot.gap-60.0)<.01 and m.pad_position(11).distance_to(STRAW_AT)>29,"legal spot left of new rear pad preserves shared-road cast")
	check(not m.tool_preview("radish_decoy",STRAW_AT).is_empty() and m.use_tool("radish_decoy",STRAW_AT),"public target/charge/cast")
	check(b.food==receipt[0]-2 and b.commands_left==receipt[1]-1,"exactly one use and 2 food")
	var hit: Array=b.enemies.filter(func(e):return e.lane in [2,3] and e.hp<before[e.id])
	check(not hit.is_empty(),"real short-trace enemy loses HP instantly")
	if not hit.is_empty():evidence.actual={"old_click":[AT.x,AT.y],"cast_click":[STRAW_AT.x,STRAW_AT.y],"tick":b.tick,"lane":hit[0].lane,"actor":hit[0].actor,"enemy_id":hit[0].id,"before":before[hit[0].id],"after":hit[0].hp}

func scope_fixtures()->void:
	var m=stage("G222",3,["whistle_focus","radish_decoy"])
	var b:Dictionary=m.state.battle
	var g:=guard(m,"deepseek",7)
	sandbox(m)
	# After W4 switches, previously committed short and later long traces coexist.
	b.tick=int(m.Sluice.schedule(b).switch_tick)+1
	check(m.Sluice.destination(b)==0,"gate now long")
	var c=m.combat
	var a=on(m,"slime",0,Vector2(700,256))
	var e=on(m,"slime",3,Vector2(734,256))
	var z=on(m,"slime",2,Vector2(752,256))
	var far=on(m,"slime",2,Vector2(844,256))
	var separate=on(m,"slime",2,Vector2(564,292)) # Still on the exclusive south arm, 36px before merge.
	check(e.sluice_committed and z.sluice_committed,"committed short traces survive switch")
	check(absf(Scope.delta(b,a.lane,a.distance,e.lane,e.distance)-34)<.01,"different origin lengths remap to +34")
	# The authoritative cell array is stable across battle ticks. Repeated
	# effects reuse the exact same spans rather than rebuilding any grid path.
	var cached:Array=Scope._common(b.route.cells,0,3)
	for iteration in 16:
		Scope.delta(b,a.lane,a.distance,e.lane,e.distance)
	check(is_same(cached,Scope._common(b.route.cells,0,3)) and Scope._spans.size()<=12,"lazy single-layout / up to 12 pair cache reused by identity")
	check(not is_finite(Scope.delta(b,a.lane,a.distance,separate.lane,separate.distance)),"no cross-branch reach before confluence")
	var planned:=Skills.plan(c,"whistle_focus",Vector2(663,256),-1)
	check(not planned.is_empty() and planned.units.map(func(x):return x.id)==[a.id,e.id,z.id],"cart first three by physical travel distance including both entrances; no far target")
	if not planned.is_empty():
		var hs:=[a.hp,e.hp,z.hp,far.hp,separate.hp]
		check(m.use_tool("whistle_focus",Vector2(663,256)),"actual mixed trace cart cast")
		check(a.hp<hs[0] and e.hp<hs[1] and z.hp<hs[2] and far.hp==hs[3] and separate.hp==hs[4],"cart damages three actual targets only")
	b.enemies.clear()
	# The cart turns the last corner onto the shared road: a hit 66px
	# along its visible path, but none on a short branch it never traverses.
	var emerged=on(m,"slime",3,Vector2(590,256))
	var approaching=on(m,"slime",2,Vector2(564,270))
	var origin:=Vector2(564,216)
	var aim:=Skills.lane_at(m,origin)
	check(is_finite(Scope.swept_delta(b,aim.lane,aim.distance,emerged.lane,emerged.distance)) and absf(Scope.swept_delta(b,aim.lane,aim.distance,emerged.lane,emerged.distance)-66)<.01,"cart crosses merge 66px along visible stroke")
	check(not is_finite(Scope.delta(b,aim.lane,aim.distance,emerged.lane,emerged.distance)),"stationary rules not loosened by moving cart")
	check(origin.distance_to(m.enemy_position(approaching))<Skills.CART_LENGTH and m.enemy_position(approaching).distance_to(m.enemy_position(emerged))<48.0,"wrong branch inside nominal cart reach and next to hit; reject by road, not radius")
	var hp_before:=[emerged.hp,approaching.hp]
	var crossing:=Skills.plan(c,"whistle_focus",origin,-1)
	check(not crossing.is_empty() and crossing.units.map(func(x):return x.id)==[emerged.id],"pre-merge cast hits only target on its visible path")
	check(Skills.cast(c,"whistle_focus",origin,-1) and emerged.hp<hp_before[0] and approaching.hp==hp_before[1],"cart actually damages merged target, not future merge")
	b.enemies.clear()
	var hare=on(m,"wind_hare",0,Vector2(650,256))
	var patient=on(m,"slime",3,Vector2(666,256))
	var outside=on(m,"slime",2,Vector2(844,256))
	var pre=on(m,"slime",2,Vector2(564,274))
	var heals:Array=[]
	b.tick+=100
	c.support_casts(heals)
	check(patient.id in hare.cast_targets and not pre.id in hare.cast_targets and not outside.id in hare.cast_targets,"hare locks shared-strip ally only")
	b.tick+=60;c.support_casts(heals)
	check(patient.get("move_up_until",0)>b.tick and pre.get("move_up_until",0)<=b.tick,"hare actually accelerates shared-strip ally")
	b.enemies.erase(hare)
	var medic=on(m,"clover_medic",0,Vector2(650,256))
	patient.hp-=12;pre.hp-=12;outside.hp-=12
	b.tick+=100;c.support_casts(heals);b.tick+=60;c.support_casts(heals)
	check(heals.any(func(h):return h.to==patient.id) and not heals.any(func(h):return h.to in [pre.id,outside.id]),"normal clover lands a heal on shared trace, not divergent road")
	check(c.snail_target(medic,patient) and not c.snail_target(medic,pre) and not c.snail_target(medic,outside),"snail 100px along shared strip; no leap to adjacent road")
	# Main-target and second target are in range of the real tide guardian's pad.
	b.enemies.clear();b.focus_id=-1
	var p0=on(m,"slime",0,Vector2(566,256))
	var p1=on(m,"slime",3,Vector2(585,256))
	var other=on(m,"slime",2,Vector2(564,280))
	b.focus_id=p0.id;c.tidal(g)
	check(p0.push_at==b.tick+1 and p1.push_at==b.tick+1 and other.push_at<0,"tide hits two merged origins, not adjacent incoming short road")
	# Perpendicular crossing with no shared edge, parallel one-cell strips, and a
	# single shared edge interrupted by a split are deliberately not conflated.
	var synthetic={"sluice_auto":2,"route":{"cells":[[[0,1],[1,1],[2,1]],[[1,0],[1,1],[1,2]],[[0,2],[1,2],[2,2]],[[2,1],[1,1],[0,1]]]}}
	for i in [1,2,3]:
		check(not is_finite(Scope.delta(synthetic,0,56,i,56)),"no false common strip fixture "+str(i))
	var normal=stage("G026",0,["radish_decoy","whistle_focus"])
	check(not is_finite(Scope.delta(normal.state.battle,0,5,1,5)) and Scope.delta(normal.state.battle,0,5,0,12)==7,"ordinary strict lane contract")
	guard(normal,"bigmouth",0);sandbox(normal)
	var good=on(normal,"slime",0,Vector2(720,144))
	var wrong=on(normal,"slime",1,Vector2(730,144))
	var ogood:int=good.hp
	var owrong:int=wrong.hp
	check(normal.use_tool("radish_decoy",Vector2(729,187)),"ordinary shared-stroke cast")
	check(good.hp<ogood and wrong.hp==owrong,"G026 real decoy: only original internal lane receives first shot")
	var nb:Dictionary=normal.state.battle
	nb.enemies.erase(good);nb.tick=nb.skill_straw.next
	Skills.hit_straw(normal.combat)
	check(wrong.hp==owrong,"G026 other internal lane remains ineligible even with no same-lane target")
	evidence.support={"hare_ally":patient.id,"heal_count":heals.size(),"tide_targets":[p0.push_at,p1.push_at,other.push_at]}

func run()->void:
	live_g222()
	scope_fixtures()
	var report:={"assertions":assertions,"failures":failures,"evidence":evidence,"method":"Fresh isolated official campaign level, natural G222 W2; explicit cross-branch controls"}
	var out:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	out.store_string(JSON.stringify(report,"  "));out.close();print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
