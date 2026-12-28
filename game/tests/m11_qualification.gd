extends RefCounted
## Independent M11-only actual-engine candidate gate; historical M9 is unchanged. Selected-wave prep is a diagnostic,
## never a campaign victory. Actual model owns costs, attacks, HP and spawns.
const Cad=preload("res://tests/m10_cadence_recorder.gd")
const QBoundary=preload("res://tests/m45_qualification.gd")
const Art=preload("res://tests/m32_directional_homes.gd")
const Term=preload("res://tests/m32_terminal_art.gd")
const Homes=preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")
const Raid=preload("res://scripts/garden_guard/s7_counterraid.gd")
const Seal=preload("res://scripts/garden_guard/s7_grain_pads.gd")
const Actors=["bigmouth","healer","longneck","mushroom","fog","bell","deepseek","claude"]

static func ranged(row:Dictionary)->bool:return row.get("enemy",row.get("actor","")) in ["shell_thrower","chestnut_slinger"]

static func check_raid(t,m,expected:Array)->Dictionary:
	var b:Dictionary=m.state.battle
	var wi:int=Raid.wave_index(b)
	b.wave=wi
	var full:Array=m.wave_queue()
	t.verify(wi>=0 and wi<expected.size() and full==expected[wi],"real unchosen raid matches signed full W%d" % (wi+1))
	var captured:Dictionary={}
	for side:String in Raid.SIDES:
		var cm=t.model_for("","N")
		if cm==null:t.verify(false,"raid branch fresh model");continue
		cm.state.battle.wave=wi
		var initial:Array=cm.wave_queue()
		var after_expected:Array=initial.filter(func(row):return row.get("counterraid_group","")!=side)
		var target:Dictionary=Raid.target(cm.state.battle,side)
		var old_food:int=cm.state.battle.food
		var old_coins:int=cm.state.profile.coins
		var legal:bool=Raid.awaiting(cm.state.battle) and Raid.choose(cm,side)
		t.verify(legal and not Raid.choose(cm,Raid.other(side)) and not cm.start_wave(),"raid exclusive pending decision")
		var arrived:bool=Raid.arrive(cm)
		var after:Array=cm.wave_queue()
		t.verify(arrived and after==after_expected and after.size()>=15 and initial.size()-after.size()==int(target.get("count",-1)),"raid actual branch decreases exact target, no refill")
		t.verify(not Raid.arrive(cm) and cm.state.battle.food==old_food and cm.state.profile.coins==old_coins,"raid one settlement; no duplicate or money injection")
		var all_ranged:int=0
		for i:int in expected.size():
			all_ranged+=int((after if i==wi else expected[i]).filter(ranged).size())
		t.verify(all_ranged>0,"M11 actual post-demolition whole-level ranged "+side)
		captured[side]={"wave":wi+1,"target":target,"before":initial.size(),"after":after.size(),"pending_seen":legal,"level_ranged_remaining":all_ranged}
	return captured

static func run(t,c:Dictionary,eff:Dictionary)->Dictionary:
	var first=t.model_for("","N")
	if first==null:t.verify(false,"independent fresh model refused");return {}
	var lay:Dictionary=first.m1_layout();var b:Dictionary=first.state.battle
	var n:Dictionary=eff.get("native",{});var signed:Array=n.get("wave_spawns",[])
	var level_count:=str(c.id).trim_prefix("G").to_int()
	t.verify(level_count>=1 and level_count<=300 and b.level==c.id,"global identity matches actual model")
	var floor_count:=2 if level_count==1 else 5 if level_count==2 else 8 if level_count==3 else 15
	var cells:Array=[]
	for k in 120:
		if first.m1_cell_state(k)=="free":cells.append(k)
	t.verify(cells==n.get("free_cells",[]),"all actual 120 cells match the signed initial free set")
	t.verify(lay.get("scenery","B2")=="B2","native scenery requested B2")
	var ranges:Dictionary={}
	for actor:String in Actors:
		var allowed:bool=first.can_recruit(actor)
		var expected:Dictionary=first.m67_actual_actors.get(actor,{})
		t.verify(not expected.is_empty() and bool(expected.get("unlocked",false))==allowed,"legal global unlock "+actor)
		if not allowed:continue
		var high:int=b.route.get("highground_pad",-1)
		var ordinary:int=0 if high!=0 else 1
		var e0:Dictionary=first.guardian_stats({"actor":actor,"pad":ordinary,"hp":1,"id":-1})
		var actual_high:Dictionary=first.guardian_stats({"actor":actor,"pad":high,"hp":1,"id":-1}) if high>=0 else e0
		t.verify(float(expected.get("radius",-1))==float(e0.radius) and int(expected.get("cost",-1))==int(first.definition(actor).cost),"real radius, cost "+actor)
		if high>=0:t.verify(float(expected.get("high_radius",-1))==float(actual_high.radius),"real high ground radius "+actor)
		ranges[actor]={"radius":e0.radius,"high":actual_high.radius,"cost":first.definition(actor).cost}
	var homes:Array=[]
	if b.goal.kind=="dual":
		t.verify(lay.goal_cells.size()==2 and lay.goal_cells[0]!=lay.goal_cells[1] and b.goal.hp.size()==2 and lay.lane_meta.any(func(row):return row.goal_index==0) and lay.lane_meta.any(func(row):return row.goal_index==1),"distinct physical baskets and actual lane bindings")
		homes.append({"kind":"dual","targets":lay.goal_cells.map(func(p):return [p.x,p.y]),"hp":b.goal.hp})
	else:
		var direction:Dictionary=Term.directions(lay,0)
		for skin:Dictionary in Homes.region_skins(lay.region):
			var fit:Dictionary=Art.fit(lay,0,skin);var ok:bool=Art.valid(fit,lay,direction.face)
			t.verify(ok and fit.get("native_face","")==c.route.get("home_facing",""),"real default/shop home geometry "+skin.skin_id)
			homes.append({"sku":skin.skin_id,"valid":ok,"face":fit.get("native_face"),"cap":fit.get("cap_visible"),"feet":fit.get("covered_foot_fringe"),"other_road":fit.get("other_road_centers_covered"),"treasure":fit.get("treasure_conflicts")})
	var treasure:Dictionary={}
	for key:String in lay.get("boxes",{}):
		var feet:Array=first.m1_box_feet(key);var hp:int=first.left.get(key,0);var coins:int=first.treasure_coin(key)
		t.verify(feet.size() in [1,4] and hp==(maxi(50,int(first.LIFE[key])*2) if feet.size()==4 else int(first.LIFE[key])) and coins>=100 and coins<=9999 and feet.all(func(k):return first.m1_cell_state(k)=="treasure"),"real unique treasure "+key)
		treasure[key]={"footprint":feet,"hp":hp,"coins":coins}
	for cell:int in n.get("seals",[]):
		t.verify(first.m1_cell_state(cell)=="sealed","actual sealed cell "+str(cell))
	var raid:Dictionary={}
	if b.has("counterraid_choice"):raid=check_raid(t,t.model_for("","N"),signed)
	var rows:Array=[];var boss:Dictionary={};var special:Dictionary={}
	var bound:Dictionary={"outpost":b.has("outpost"),"counterraid":b.has("counterraid_choice"),"sluice":first.Sluice.automatic(b),"dual":b.goal.kind=="dual","escort":b.goal.kind=="escort","harvest":b.goal.kind=="harvest","boss":b.get("mechanics",{}).has("boss")}
	for name:String in bound:t.verify(bool(bound[name])==(str(c.goal.kind)==name),"actual target installed if and only if declared: "+name)
	special["kind_matrix"]=bound
	var sluice_switch_wave_count:=0
	if b.has("outpost"):
		var o:Dictionary=b.outpost
		var percent:float=float(o.at)/first.path_length(int(o.lane))
		t.verify(percent>=0.39 and percent<=0.61 and first.outpost_reward_status().reward==1000,"mid route scout and correct success bonus")
		special.outpost={"progress":percent,"face":o.face,"hp":o.hp,"reward":first.outpost_reward_status().reward}
	if b.goal.kind=="escort":
		var cfg:Dictionary=b.mechanics.escort
		var steps:float=first.path_length(int(cfg.lane))/56.0
		var plan:Array=cfg.get("wave_plan",[])
		var drives:Array=plan.filter(func(row):return row.mode=="drive")
		t.verify(steps>=32 and steps<=40 and cfg.get("schedule_mode","")=="seven_waves_four_segments" and cfg.get("m9_extended_escort",false) and plan.size()==first.level().waves.size() and drives.size()==4,"M9 long four-segment escort in expanded waves")
		for wi:int in plan.size():
			var row:Dictionary=plan[wi]
			t.verify(row.mode in ["drive","hold"] and (row.mode!="hold" or is_equal_approx(float(row.from_progress),float(row.to_progress))),"M9 drive/hold role W"+str(wi+1))
			if wi>0:t.verify(is_equal_approx(float(row.from_progress),float(plan[wi-1].to_progress)),"continuous escort progress")
		t.verify(not drives.is_empty() and is_equal_approx(float(drives[-1].to_progress),1.0),"real escort final arrival")
		special.escort={"steps":steps,"schedule":cfg.get("wave_plan",[])}
	if b.get("mechanics",{}).has("boss"):
		var bo:Dictionary=b.mechanics.boss
		boss={"config":bo.duplicate(true),"spawn_observations":[]}
	if b.get("mechanics",{}).has("orders"):special.orders=b.mechanics.orders.duplicate(true)
	t.verify(signed.size()==first.level().waves.size(),"wave count native equals signed")
	for wi in signed.size():
		var m=t.model_for("","N")
		if m==null:t.verify(false,"fresh W%d model" % (wi+1));continue
		QBoundary.selected_wave_boundary(m,wi)
		var battle:Dictionary=m.state.battle
		var expect:Array=signed[wi]
		if battle.has("counterraid_choice"):
			var mark:int=Raid.wave_index(battle)
			if wi==mark:
				t.verify(Raid.choose(m,"north") and Raid.arrive(m),"real selected demolition at W%d" % (wi+1))
				expect=expect.filter(func(row):return row.get("counterraid_group","")!="north")
				battle=m.state.battle
			elif wi>mark:battle.counterraid_choice="north"
		var legal:Array=m.wave_queue()
		# Signed actual data and queue compare permits legitimate changed side by transaction, not extra monsters.
		t.verify(legal.size()>=floor_count and legal==expect,"signed queue & allowed minimum W%d" % (wi+1))
		if legal.is_empty():continue
		var origin:Vector2=m.enemy_position({"lane":0,"distance":0.0})
		var best:=-1;var far:=-1.0
		for pid in m.m1_layout().pad_to_cell.size():
			if m.placement_error("bigmouth",pid)!="":continue
			var dis:float=m.pad_position(pid).distance_squared_to(origin)
			if dis>far:far=dis;best=pid
		if best<0 or not m.place("bigmouth",best) or not m.start_wave():
			t.verify(false,"bounded selected-wave entry W%d rejected" % (wi+1));continue
		var timer:=Cad.new();var last:int=legal[-1].at_tick;var seen_boss:Dictionary={}
		var initial_outlet:int=m.Sluice.destination(battle) if bound.sluice else -1
		var committed:Dictionary={};var jumps:=0;var warned:=0;var seen_switch:=false;var active_outlets:Dictionary={}
		var switch_plan:Dictionary=m.Sluice.schedule(battle) if bound.sluice else {}
		var ranged_cues:Array=[]
		var launch_peak:=0
		for n_tick in range(maxi(last+190,int(switch_plan.get("switch_tick",0))+50)):
			if battle.phase!="battle":break
			var tick:int=battle.tick
			timer.before(m);m.tick();timer.after(m,battle,wi,tick)
			var launched:Dictionary={}
			for event:Dictionary in m.events:
				if event.get("kind")!="enemy_skill_cue" or event.get("actor","") not in ["shell_thrower","chestnut_slinger"]:continue
				var phase:String=event.get("phase","")
				var targets:Array=event.get("target_ids",[])
				ranged_cues.append({"tick":tick,"actor":event.actor,"phase":phase,"source":event.get("source_id",-1),"targets":targets.duplicate(),"hp_lost":int(event.get("hp_lost",0))})
				if phase=="flight":
					for id in targets:
						launched[id]=int(launched.get(id,0))+1
						launch_peak=maxi(launch_peak,int(launched[id]))
			if bound.sluice and battle.phase=="battle":
				var gate:int=m.Sluice.destination(battle)
				if m.Sluice.upcoming(battle):warned+=1
				if gate!=initial_outlet:seen_switch=true
				for en:Dictionary in battle.enemies:
					if not bool(en.get("sluice_committed",false)):continue
					var uid:int=en.id;var lane:int=en.lane
					if committed.has(uid) and int(committed[uid])!=lane:jumps+=1
					committed[uid]=lane;active_outlets[lane/2]=true
			for e:Dictionary in battle.enemies:
				if e.has("boss") and seen_boss.is_empty():
					seen_boss={"actor":e.actor,"id":e.boss.get("id",""),"wave":wi+1,"tick":tick,"hp":int(e.max_hp),"lane":e.lane,"steps":m.path_length(int(e.lane))/56.0,"speed_scale":float(m.trial_boss_speed_scale)}
		var w:Dictionary=timer.collected().get(wi,{})
		if w.is_empty():t.verify(false,"missing real W%d entry observer" % (wi+1));continue
		var direct:Array=w.spawn.filter(func(e):return e.source=="queue")
		var ordinals:Array=direct.map(func(e):return int(e.ordinal))
		ordinals.sort()
		var keyed_ok:bool=direct.size()==legal.size() and ordinals==range(legal.size())
		var max_delay:=0
		var delayed:=0
		var actual_tail:=-1
		for birth:Dictionary in direct:
			var oi:int=birth.ordinal
			if oi<0 or oi>=legal.size():keyed_ok=false;continue
			var original:Dictionary=legal[oi]
			var delay:int=birth.delay_ticks
			var priority:bool=original.get("boss",false) or original.has("counterraid_group") or original.get("cart_hunter",false) or original.has("ambush_progress") or original.has("distance") or original.enemy in ["shell_thrower","chestnut_slinger","burrow_mole"]
			keyed_ok=keyed_ok and bool(birth.actual_payload_match) and birth.row==original and int(birth.scheduled_tick)==int(original.at_tick) and delay>=0 and delay<=15 and (not priority or delay==0)
			max_delay=maxi(max_delay,delay)
			delayed+=int(delay>0)
			actual_tail=maxi(actual_tail,int(birth.tick))
		t.verify(keyed_ok and w.same_mouth==0 and w.severe_pairs.is_empty() and not direct.is_empty() and actual_tail>=last and actual_tail<=last+15,"M10 actual W%d exact ordinal/payload/direct count, priority tick, bounded tail, same mouth & first 84px" % (wi+1))
		var wave_row:Dictionary={"wave":wi+1,"actual":direct.size(),"queue":legal.size(),"first_tick":direct[0].tick if not direct.is_empty() else -1,"last_tick":w.last_spawn,
			"planned_direct_tail":last,"actual_direct_tail":actual_tail,"max_entry_delay":max_delay,"delayed_direct":delayed,"exact_signed_ordinals":keyed_ok,
			"pending_births":w.spawn.size()-direct.size(),"actual_warning_events":w.events,
			"minimum_gap":w.gap_min,"same_mouth":w.same_mouth,"unforced_severe_pairs":w.severe_pairs,"unforced_frames":w.overlap_frames,"external_frames":w.external_frames,"actual_entrance_spawn":direct,"peak":w.peak,"ranged_actual":direct.filter(ranged).size(),"ranged_cues":ranged_cues,"same_target_launch_peak":launch_peak}
		if bound.sluice:
			wave_row.sluice={"schedule":switch_plan,"starting_outlet":initial_outlet,"switch_seen":seen_switch,"warned_ticks":warned,"committed":committed.size(),"active_outlets":active_outlets.keys(),"jumped_after_commit":jumps}
			t.verify(jumps==0 and (not seen_switch or warned>0),"sluice prewarning and committed lane W%d" % (wi+1))
			if seen_switch:sluice_switch_wave_count+=1
		rows.append(wave_row)
		if not seen_boss.is_empty():
			t.verify(seen_boss.steps>=33 and seen_boss.steps<=37,"actual boss entrance to target length")
			boss.spawn_observations.append(seen_boss)
	if level_count>=6:t.verify(rows.any(func(r):return int(r.get("ranged_actual",0))>0),"M11 all levels from G006 have actual ranged births")
	if bound.sluice:t.verify(sluice_switch_wave_count>0,"at least one actual gate switch at this level")
	if not boss.is_empty():
		t.verify(boss.spawn_observations.size()==1,"exactly one configured real boss arrives")
	# Real paid recruitment and full stage restart; independent fresh scene.
	var r=t.model_for("","N");var reset:Dictionary={}
	if r!=null:
		var money:int=r.state.battle.food;var bought:=false
		for pad in r.m1_layout().pad_to_cell.size():
			if r.placement_error("bigmouth",pad)=="" and r.place("bigmouth",pad):bought=true;break
		var restarted:bool=bought and r.restart_campaign()
		var live:Dictionary=r.state.battle;var ok:bool=restarted and live.phase=="prep" and live.wave==0 and live.food==money and live.guardians.is_empty()
		t.verify(ok,"actual full restart restores opening")
		reset={"bought":bought,"restored":ok,"food":live.food}
	return {"cells":cells,"home":homes,"treasure":treasure,"ranges":ranges,"waves":rows,"boss":boss,"special":special,"raid":raid,"restart":reset,"scope":"controlled selected wave prep and real direct model spawns; not a win; exact M10 direct ordinal contract, ordinary delay bounded; scripted arrivals strict"}
