extends RefCounted
## Controlled per-wave entrance trial only. No simulated positions or injected enemies.
## The player-economy wins/losses are produced separately by m45_battle.fight().
const Watch=preload("res://tests/m32_timing_recorder.gd")
const Homes=preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")
const Art=preload("res://tests/m32_directional_homes.gd")
const Term=preload("res://tests/m32_terminal_art.gd")
## Explicit selected-wave entrance fixture: initialize the real prior station,
## without altering HP, not claiming that previous stations were played.
static func selected_wave_boundary(m,wi:int)->void:
	var b:Dictionary=m.state.battle;b.wave=wi
	if b.goal.kind!="escort" or wi<=0:return
	var cfg:Dictionary=b.mechanics.escort
	var cart:Dictionary=b.goal.cart
	if cfg.get("schedule_mode","")=="seven_waves_four_segments" and cfg.has("wave_plan") and wi<cfg.wave_plan.size():
		var plan:Dictionary=cfg.wave_plan[wi]
		cart.stop_index=int(plan.station_index)+(1 if str(plan.mode)=="hold" else 0)
		cart.distance=m.path_length(int(cfg.lane))*float(plan.from_progress)
		cart.wait_left=0;cart.segment_done=true;cart.spawned=true;cart.arrived=false
		return
	cart.stop_index=wi
	cart.distance=m.path_length(int(cfg.lane))*float(cfg.stops[wi-1].progress)
	cart.wait_left=0;cart.segment_done=true;cart.spawned=true;cart.arrived=false

static func run(t,c:Dictionary)->Dictionary:
	var first=t.model_for("","N");var lay:Dictionary=first.m1_layout()
	var direction:Dictionary=Term.directions(lay,0);var faces:Array=[]
	var eff:Dictionary=preload("res://tests/m45_catalog.gd").integers(JSON.parse_string(FileAccess.get_file_as_string(t.report_path.get_base_dir()+"/effective.json")))
	var native:Dictionary=eff.get("native",{})
	var kind:String=c.goal.kind
	var range_ok:bool=(str(eff.get("range_mode",""))==first.range_mode) if eff.has("range_mode") else (bool(eff.get("original_range"))==first.original_range)
	t.verify(eff.get("candidate_id","")==c.candidate_id and range_ok and not native.is_empty(),"effective input identity, range profile and engine fixture agree")
	var actual_free:Array=[]
	for k in 120:
		if first.m1_cell_state(k)=="free":actual_free.append(k)
	t.verify(actual_free==native.get("free_cells",[]),"all 120 positions agree on actual initial free cells")
	var reward_boundary:Dictionary={}
	if kind=="outpost":reward_boundary=preload("res://tests/m45_v5_reward_probe.gd").run(t,c)
	var initial_loot:Dictionary={}
	for key:String in lay.boxes:
		var cells:Array=first.m1_box_feet(key);var hp:int=first.left[key];var coins:int=first.treasure_coin(key)
		t.verify(cells.size() in [1,4] and hp==(maxi(50,2*int(first.LIFE[key])) if cells.size()==4 else int(first.LIFE[key])) and coins>=(100 if first.v5_reward_active() else 200) and coins<=9999 and cells.all(func(k):return first.m1_cell_state(k)=="treasure"),"actual one-UID footprint, durability and trial prize: "+key)
		initial_loot[key]={"cells":cells,"hp":hp,"coins":coins}
	for k in native.get("seals",c.goal.seals):t.verify(first.m1_cell_state(k)=="sealed","actual sealed position "+str(k))
	var st:Dictionary=first.state.battle;var high:int=st.route.get("highground_pad",-1);var ordinary:int=0 if high!=0 else 1;var ranges:Dictionary={}
	for a:String in ["bigmouth","longneck","healer","mushroom","deepseek","claude","fog","bell"]:
		var eligible:bool=first.can_recruit(a)
		var spec:Dictionary=native.get("actors",{}).get(a,{})
		t.verify(not spec.is_empty() and eligible==bool(spec.get("unlocked",false)),"real unlocked actor "+a)
		if not eligible:continue
		var g:Dictionary={"actor":a,"hp":1,"id":-1,"pad":ordinary};var r:float=first.guardian_stats(g).radius;g.pad=high
		var hr:float=first.guardian_stats(g).radius if high>=0 else r
		t.verify(r==float(spec.radius) and hr==float(spec.high_radius if high>=0 else spec.radius) and int(first.definition(a).cost)==int(spec.cost),"原生普通/高地射程及费用 "+a);ranges[a]=[r,hr,int(spec.cost)]
	if kind=="outpost":
		var outpost:Dictionary=st.outpost;var w:=Vector2(c.goal.outpost.point[0],c.goal.outpost.point[1])
		var pos:Vector2=first.enemy_position({"lane":outpost.lane,"distance":outpost.at})
		t.verify(pos.distance_to(w)<1.5 and outpost.face==c.goal.outpost.face and outpost.hp==42,"原生前哨立足与面对怪口，未加血")
	if st.goal.kind=="dual":
		t.verify(lay.goal_cells.size()==2 and st.goal.hp==[6,6] and lay.lane_meta[0].goal_index==0 and lay.lane_meta[1].goal_index==1 and lay.goal_cells[0]!=lay.goal_cells[1],"Two native basket goals, separate health and true lane assignment; warehouse skins not applicable")
		faces.append({"kind":"dual","targets":lay.goal_cells.map(func(p):return [p.x,p.y]),"health":st.goal.hp})
	for row:Dictionary in (Homes.region_skins(lay.region) if st.goal.kind!="dual" else []):
		var opt:Dictionary=Art.fit(lay,0,row)
		var ok:=Art.valid(opt,lay,direction.face)
		faces.append({"sku":row.skin_id,"face":opt.get("native_face",""),"valid":ok,"cap":opt.get("cap_visible",-1),"feet":opt.get("covered_foot_fringe",-1),"other_road":opt.get("other_road_centers_covered",-1),"chest":opt.get("treasure_conflicts",-1),"body":str(opt.get("body",Rect2()))})
		t.verify(ok and opt.get("native_face","")==c.route.home_facing,"真实仓 "+row.skin_id+" 无露尾、压脚、穿箱；面向来路")
	var midfield:Array=[]
	if c.goal.get("outpost",{}).get("policy","")=="route-middle-v1":
		for setting:bool in [true,false]:midfield.append(compare_outpost(t,c,setting))
		if not midfield[0].is_empty() and not midfield[1].is_empty():
			t.verify(midfield[0].cost==midfield[1].cost and midfield[0].seed==midfield[1].seed and midfield[0].upstream_hits>0,"same natural food/seed; forward defender damages incoming enemies before the scout")
	var rows:Array=[];var first_frame:Dictionary={}
	for wi in c.wave.waves.size():
		var m=t.model_for("","N");selected_wave_boundary(m,wi);var b:Dictionary=m.state.battle
		if b.has("counterraid_choice"):
			var mark:int=m.CounterRaid.wave_index(b)
			if wi==mark:
				t.verify(m.CounterRaid.choose(m,"north") and m.CounterRaid.arrive(m),"Actual native demolition before isolated entrance run")
				b=m.state.battle
			elif wi>mark:b.counterraid_choice="north"
		var origin:Vector2=m.enemy_position({"lane":0,"distance":0.0});var best:=-1;var far:=-1.0
		for pad:int in lay.pad_to_cell.size():
			if m.placement_error("bigmouth",pad)!="":continue
			var d:float=origin.distance_squared_to(m.pad_position(pad))
			if d>far:far=d;best=pad
		var ok:bool=best>=0 and m.place("bigmouth",best) and m.start_wave()
		t.verify(ok,"真实入口时序夹具开始W"+str(wi+1))
		if not ok:continue
		var rec:=Watch.new();var real:Array=m.wave_queue();var end:int=real[-1].at_tick
		var max_guard_contacts:=0;var first_swing:int=-1
		for k in range(end+190):
			if b.phase!="battle":break
			var stamp:int=b.tick
			rec.before(m);m.tick();rec.after(m,b,wi,stamp)
			if b.has("outpost") and b.outpost.swings>0 and first_swing<0:first_swing=stamp
		var w:Dictionary=rec.collected().get(wi,{})
		if w.is_empty():t.verify(false,"缺真实入场收据");continue
		var real_spawn:Array=w.spawn.filter(func(e):return e.source=="queue")
		var datum:={"wave":wi+1,"actual":real_spawn.size(),"queue":real.size(),"same_tick":w.same_mouth,"unforced_pairs":w.severe_pairs,"unforced_frames":w.overlap_frames,"external_frames":w.external_frames,"min":w.gap_min,"p10":w.gap_p10,"first_contact":w.first_contact,"selected_wave_cart_boundary":wi if kind=="escort" else null,"last_spawn":w.last_spawn,"peak":w.peak,"events":w.events,"real_outpost_swing":first_swing}
		rows.append(datum)
		t.verify(real_spawn.size()==real.size() and w.same_mouth==0 and w.severe_pairs.is_empty() and w.last_spawn==end,"实测所有直接入场、同口不齐生、1.5格无外力持续超叠 W"+str(wi+1))
	var special_checks:Dictionary={}
	if kind=="counterraid":
		var q4:Script=load("res://tests/m45_q04_probe.gd")
		if q4!=null:special_checks["raid"]=q4.model(t)
	if kind=="sluice":
		var q5:Script=load("res://tests/m45_q05_gate.gd")
		if q5!=null:special_checks["single_seat"]=q5.single_seat_qa(t,c)
	if kind=="dual" and str(c.id).ends_with("-A"):
		var q6:Script=load("res://tests/m45_q06_probe.gd")
		if q6!=null:special_checks["dual"]=q6.compare(t,c)
	return {"effective_id":eff.get("effective_id"),"initial_free":actual_free,"treasure":initial_loot,"outpost_reward_boundary":reward_boundary,"special_checks":special_checks,"technical_notes":"真模型、远端一只合法大嘴、按波单独选取；不计自然经济通关或玩家本人试玩","home":faces,"entries":rows,"real_guard_stats":ranges,"outpost_first_wave_comparison":midfield}

## Equal-grain, no injected enemy, no added healing. Not a promise of flawless protection.
static func compare_outpost(t,c:Dictionary,forward:bool)->Dictionary:
	var m=t.model_for("","N");var b:Dictionary=m.state.battle;var o:Dictionary=b.outpost
	var lay:Dictionary=m.m1_layout();var spec:Dictionary=c.goal.outpost
	var at:=float(o.at);var lane:=int(o.lane);var total:float=m.path_length(lane)
	var post_side:=false;var approach_side:=false
	for key in spec.guard_feet:
		if m.m1_cell_state(int(key))=="free":post_side=true
	for key in spec.approach_feet:
		if m.m1_cell_state(int(key))=="free":approach_side=true
	t.verify(post_side and approach_side and at/total>=.399 and at/total<=.601,"real free side-support and pre-contact interception spaces on full-length route")
	var best:=-1;var best_score:=-1.0e30;var usable:=0
	for pad in lay.pad_to_cell.size():
		if m.placement_error("longneck",pad)!="":continue
		if forward and int(lay.pad_to_cell[pad]) not in spec.approach_feet:continue
		var center:Vector2=m.pad_position(pad)
		var radius:float=m.guardian_stats({"actor":"longneck","id":-1,"pad":pad,"hp":1}).radius
		var earlier:=0;var later:=0;var earliest:=total
		for d in range(0,ceili(total)+1,14):
			var pos:Vector2=m.enemy_position({"lane":lane,"distance":d})
			if center.distance_squared_to(pos)>radius*radius:continue
			if d<at-27:earlier+=1;earliest=minf(earliest,d)
			if d>at+27:later+=1
		if forward and earlier==0:continue
		var score:float=(earlier*3.0-earliest/1000.0) if forward else (later-4.0*earlier)
		if score>best_score:best_score=score;best=pad
		usable+=1
	if best<0:
		t.verify(false,"no affordable legal longneck in outpost placement comparison");return {}
	var food:int=b.food
	if not m.place("longneck",best) or not m.start_wave():
		t.verify(false,"native purchase or first wave failed in outpost comparison");return {}
	var hits:=0;var damage:=0;var first_hit:=-1;var first_contact:=-1;var before_id:Dictionary={};var min_hp:=int(o.hp)
	var spent:int=food-int(b.food)
	var guardian_id:int=b.guardians[0].id
	for step in 3000:
		if b.phase!="battle":break
		before_id.clear()
		for e:Dictionary in b.enemies:
			if int(e.lane)==lane:before_id[e.id]=float(e.distance)
		m.events.clear();m.tick()
		min_hp=mini(min_hp,int(o.hp))
		if first_contact<0 and o.swings>0:first_contact=step
		for event:Dictionary in m.events:
			if event.kind!="hit" or int(event.get("from",-1))!=guardian_id or int(event.get("amount",0))<=0:continue
			var target:int=int(event.get("to",-1))
			if before_id.has(target) and float(before_id[target])<at-27:
				hits+=1;damage+=int(event.amount)
				if first_hit<0:first_hit=step
	t.verify(b.phase!="battle","native first wave resolved within safety limit")
	return {"deployment":"before" if forward else "rear","seed":b.seed,"cell":lay.pad_to_cell[best],"candidate_seats":usable,"cost":spent,"guard":"longneck","upstream_hits":hits,"upstream_damage":damage,"first_upstream_hit":first_hit,"first_scout_swing":first_contact,"scout_min_hp":min_hp,"scout_after":o.hp,"warehouse":b.hp,"terminal":b.phase}

