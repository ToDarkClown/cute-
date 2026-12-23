extends "res://tests/rework_play.gd"
## Independent, bounded real-model battles. No grant, direct damage, auto-HP or pad edit.
const Waves = preload("res://tests/m3_waves.gd")
const M2 = preload("res://tests/m1_g134_session.gd")
const M3 = preload("res://tests/m3_session.gd")
const FLAGS={"density":true,"food":true,"escort":true,"hunt":true,"fx":true,"ui":true}
const OPENINGS={
	"S0":[[72,100,71,42,56,73],[33,38,53,54,72,100]],
	"S1":[[83,82,70,81,68,85],[33,34,47,54,82,85]],
	"S2":[[62,77,47,78,61,35],[36,37,38,82,51,77]],
	"S3":[[68,82,81,53,54,51],[49,64,36,86,68,51]]}
const RECRUITS=["bigmouth","mushroom","healer","longneck","mushroom","bigmouth","longneck","healer","mushroom","mushroom","longneck","healer"]
const FRONTS=["longneck","bigmouth","mushroom","healer","mushroom","longneck","bigmouth","healer","mushroom","longneck","mushroom","healer"]
const HUNT=["box","hay","vault"]
var arms:Array=[]
var traces:Dictionary={}
var target_file:=""
var comparisons:Dictionary={}

func _safe(args:PackedStringArray)->bool:
	if args.size()<4 or "--test-user" not in args or "--preview" not in args or "--rework" not in args or DisplayServer.get_name()!="headless":return false
	var base:=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=k:return false
		if base!="" and base!=p.get_base_dir():return false
		base=p.get_base_dir()
	target_file=args[0].replace("\\","/").simplify_path()
	return base.get_base_dir().nocasecmp_to(workspace_tmp())==0 and base.get_file().begins_with("s5_m3_battle_matrix_") and target_file.get_file()=="m3_battle_matrix.json" and target_file.to_lower().begins_with(workspace_tmp().to_lower().path_join("checks")+"/")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not _safe(args):push_error("Run via the guarded M3 matrix runner; no player profiles");quit(2);return
	var jobs:Array=[["M2",false,"L","base",0],["S0",false,"L","base",0],["S0",true,"L","base",0],["S0",false,"N","base",0],["S0",true,"N","base",0]]
	for sample in ["S1","S2","S3","S3i"]:
		for band in ["L","N"]:
			for arm in 2:jobs.append([sample,true,band,"base",arm])
	for sample in ["S1","S3"]:
		for arm in [["H","base"],["N","shell"],["N","chestnut"],["N","mixed"]]:jobs.append([sample,true,arm[0],arm[1],0])
	for pattern in ["alternate","simultaneous"]:jobs.append(["S2",true,"N","base",0,pattern])
	for sample in ["S0","S1","S2","S3","S3i"]:jobs.append([sample,true,"N","base",0,"standard","first-offered"])
	for sample in ["S0","S1","S2","S3","S3i"]:jobs.append([sample,true,"N","base",0,"standard","mass-recruit"])
	var targeted:bool="--central-defense" in args
	if targeted:
		jobs=[]
		for map in ["S3","S3i"]:
			for starting_slot in 2:jobs.append([map,true,"N","base",starting_slot])
			jobs.append([map,true,"N","base",0,"standard","first-offered"])
			jobs.append([map,true,"N","base",0,"standard","mass-recruit"])
			for policy in ["defend-splash","defend-corridors","defend-leaf"]:
				jobs.append([map,true,"N","base",0,"standard",policy])
		for variant in ["shell","chestnut","mixed"]:jobs.append(["S3",true,"N",variant,0,"standard","defend-splash"])
		for bnd in ["L","N"]:
			jobs.append(["S0",false,bnd,"base",0,"standard","mass-recruit"])
			if bnd=="L":jobs.append(["S0",true,bnd,"base",0,"standard","mass-recruit"])
	for idx in jobs.size():
		var j:Array=jobs[idx]
		var o:Dictionary=fight(j);arms.append(o)
		print("M3 battle ",idx+1,"/",jobs.size()," ",o.label," ",o.get("phase","not started")," HP=",o.get("end_hp",-1))
		save(false);await process_frame
	if targeted:
		compare("internal_gate","S3-free-N-base-0-standard-priority","S3i-free-N-base-0-standard-priority")
		save(true);quit(0 if failures.is_empty() else 1);return
	compare("compat","M2-cap-L-base-0-standard-priority","S0-cap-L-base-0-standard-priority")
	compare("internal_gate","S3-free-N-base-0-standard-priority","S3i-free-N-base-0-standard-priority")
	verify(comparisons.get("compat",{}).get("equal",false),"S0 finite L and M2 C2 same six-wave tick-vs-tick model result")
	save(true);quit(0 if failures.is_empty() else 1)

func save(done:bool)->void:
	var f:=FileAccess.open(target_file,FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"complete":done,"failures":failures,"seed":13402,"profile":"C independent per arm; only lawful harvest, recruit, election and evolution; no player save, no free grain","comparisons":comparisons,"arms":arms},"\t"))
		f.close()

func compare(key:String,a:String,b:String)->void:
	if not traces.has(a) or not traces.has(b):
		comparisons[key]={"equal":false,"missing_trace":true};return
	var left:Array=traces[a];var right:Array=traces[b]
	var at:int=-1
	for t in mini(left.size(),right.size()):
		if left[t]!=right[t]:at=t;break
	if at<0 and left.size()!=right.size():at=mini(left.size(),right.size())
	comparisons[key]={"equal":at<0,"records":[left.size(),right.size()],"first_difference_global_step":at,
		"left":left[at] if at>=0 and at<left.size() else null,"right":right[at] if at>=0 and at<right.size() else null}

func make(sample:String,free:bool,band:String,mix:String,pattern:String):
	var m=M2.new() if sample=="M2" else M3.new()
	m.session_configured=true
	if not m.configure_t10(true,true,true,"replace",13402,false,FLAGS):return null
	if sample=="M2":m.m1_mode="new-road";m.m2_enabled=true
	elif not m.configure_m3(sample,free,band,mix,pattern):return null
	var id:String="G105" if sample=="S1" else "G134"
	for prior in m.campaign.predecessors(id):m.state.profile.cleared.append(prior);m.unlock_clear(prior)
	Growth.install(m,"C",m.state.profile.cleared.size())
	m.state.settings.tutorial=false
	if not m.start_mission(false,id) or not m.m1_active():return null
	return m

func best_pad(m,actor:String,cell:int)->int:
	var center:Vector2=Vector2(60+56*(cell%15),88+56*floori(float(cell)/15))
	var pad:=-1;var d:=INF
	for i in m.map_data().pads.size():
		if not m.placement_error(actor,i).is_empty():continue
		var cost:float=center.distance_squared_to(m.pad_position(i))
		if d>cost:d=cost;pad=i
	return pad

func cards(m,b:Dictionary,mode:String)->Array:
	var picks:Array=[]
	for _n in 8:
		if b.phase!="reward":break
		var src:String=b.reward_queue[0].source
		var options:Array=m.current_route_options();var choice:=""
		if mode=="priority" or mode.begins_with("defend-"):
			for actor in (["mushroom","longneck","bigmouth","healer"] if mode.begins_with("defend-") else ["mushroom","bigmouth","longneck","healer"]):
				for id in options:
					if m.route_info(id).actor==actor:choice=id;break
				if choice!="":break
			if choice=="":
				for ordinary in ["field_rations","repair","herbs"]:
					if ordinary in b.candidates:choice=ordinary;break
		if choice=="" and not b.candidates.is_empty():choice=b.candidates[0]
		var offered:Array=b.candidates.duplicate()
		var ok:bool=m.choose_upgrade(choice,src) if choice!="" else m.decline_balance_reward(src)
		verify(ok,"legal reward choice "+src)
		picks.append({"source":src,"offered":offered,"choice":choice,"accepted":ok})
		if not ok:break
	return picks

func receipt(m,b:Dictionary,wi:int)->Array:
	var allies:Array=[];var foes:Array=[]
	for g:Dictionary in b.guardians:allies.append([g.id,g.actor,g.hp,g.pad,g.get("cooldown",0),m.tier(g.id)])
	for e:Dictionary in b.enemies:
		var p:Vector2=m.enemy_position(e)
		foes.append([e.id,e.actor,e.hp,e.lane,snappedf(p.x,.01),snappedf(p.y,.01)])
	return [wi,b.tick,b.phase,b.hp,b.food,allies,foes,m.left.hash()]

func fight(job:Array)->Dictionary:
	var sample:String=job[0];var free:bool=job[1];var band:String=job[2];var mix:String=job[3];var arm:int=job[4]
	var pattern:String=job[5] if job.size()>5 else "standard";var mode:String=job[6] if job.size()>6 else "priority"
	var tag:="%s-%s-%s-%s-%d-%s-%s"%[sample,"free" if free else "cap",band,mix,arm,pattern,mode]
	var o:={"label":tag,"sample":sample,"free":free,"band":band,"mix":mix,"opening":arm,"pattern":pattern,"choice_policy":mode,"schedule":[],"waves":[],"max_guardians":0,"first_II_wave":-1}
	var m=make(sample,free,band,mix,pattern)
	verify(m!=null,"built actual isolated session "+tag)
	if m==null:return o
	var b:Dictionary=m.state.battle;var l:Dictionary=m.level()
	var lanes:int=l.recipe.variants[0].paths.size()
	var is_trace:bool=(tag in ["M2-cap-L-base-0-standard-priority","S0-cap-L-base-0-standard-priority","S3-free-N-base-0-standard-priority","S3i-free-N-base-0-standard-priority"])
	var trace:Array=[]
	var mapkey:String="S0" if sample=="M2" else sample.trim_suffix("i")
	var spots:Array=OPENINGS[mapkey][arm];var roster:Array=RECRUITS if arm==0 else FRONTS
	if mode=="defend-splash":
		spots=[81,53,49,84,79,35,55,78,80,50,58,82];roster=["mushroom","mushroom","bigmouth","longneck","mushroom","bigmouth","healer","longneck","mushroom","bigmouth","mushroom","healer"]
	elif mode=="defend-corridors":
		spots=[49,81,53,84,79,35,55,78,80,50,58,82];roster=["longneck","mushroom","longneck","longneck","bigmouth","mushroom","healer","longneck","mushroom","longneck","mushroom","healer"]
	elif mode=="defend-leaf":
		spots=[81,53,49,84,79,35,55,78,80,50,58,82];roster=["longneck","longneck","longneck","longneck","mushroom","longneck","longneck","healer","mushroom","longneck","mushroom","healer"]
	var expected:Array=Waves.targets(mapkey,band)
	var wave_errors:Array=[]
	for i in l.waves.size():
		var rows:Array=l.waves[i].spawns;var typed:Dictionary={};var prev:=-1;var elite:=0
		for s:Dictionary in rows:
			typed[s.enemy]=1+int(typed.get(s.enemy,0))
			if s.at_tick<prev or s.at_tick<0 or s.at_tick>3600 or s.lane<0 or s.lane>=lanes:wave_errors.append([i,"time/lane",s])
			if s.enemy=="shell_thrower" and not Waves.Balance.valid_throw_spawn(l,i+1,s):wave_errors.append([i,"throw",s])
			prev=s.at_tick;elite+=int(s.get("elite",false))
		if rows[0].at_tick!=0 or rows.size()>80 or rows.size()+2*int(typed.get("sprout_slime",0))>56 or elite>1 or rows.size()!=expected[i]:wave_errors.append([i,"count/first/cap",rows.size()])
		o.schedule.append({"wave":i+1,"queue":rows.size(),"lanes":Waves.lane_counts(rows,lanes),"types":typed,"last_spawn":prev,"elite":elite,"spawns":rows.duplicate(true)})
	verify(wave_errors.is_empty(),"schedule validity "+tag+str(wave_errors))
	o.seed=b.seed;o.first_food=b.food;o.geometry=m.m1_layout().revision
	var cycle:=0
	for wi in l.waves.size():
		if b.phase=="goal":m.complete_goal()
		if b.phase!="prep":break
		var w:={"wave":wi+1,"initial_grain":b.food,"initial_hp":b.hp,"harvest_gain":0,"recruit_spend":0,"evolve_spend":0,"actions":[],"peak_enemies":0,"first_contact":-1,"first_leak":-1,"last_combat":-1,"leaks_by_lane":{},"retreats":[],"attack_count":0,"ranged":[],"warning_to_release_ticks":[],"peak_alive":0,"max_idle_streak":0,"longest_idle_after_first_contact":0}
		for i in b.plots.size():
			if m.mature(i):
				var before:int=b.food;m.farm(i);w.harvest_gain+=b.food-before
			if b.plots[i]<0:m.farm(i,false,"leafy" if m.battle_crop_open("leafy") else "daikon")
		var full:int=b.guardians.filter(func(g):return g.hp>0).size()
		# Two distinct legal opening orders/positions, not synthetic initial rosters.
		var desired:int=m.m1_layout().pad_to_cell.size() if mode=="mass-recruit" else mini(roster.size(),3+wi)
		for n in range(full,desired):
			if mode=="mass-recruit" and b.food<2:break
			var actor:String=(["bigmouth","healer","bigmouth","bigmouth"][n%4] if mode=="mass-recruit" else roster[n]);var pad:=best_pad(m,actor,spots[n%spots.size()])
			var before:int=b.food
			if pad>=0 and m.place(actor,pad):
				w.recruit_spend+=before-b.food;w.actions.append(["recruit",actor,m.m1_layout().pad_to_cell[pad]])
		if mode!="mass-recruit" and wi>=1 and b.food>=4:
			for g:Dictionary in b.guardians:
				var before:int=b.food
				if g.hp>0 and m.eligible(g) and m.train(m.quote(g.id)):
					w.evolve_spend+=before-b.food;w.actions.append(["evolve",g.actor,g.id,m.tier(g.id)])
					if m.tier(g.id)>=2 and o.first_II_wave<0:o.first_II_wave=wi+1
					break
		o.max_guardians=maxi(o.max_guardians,b.guardians.size())
		w.food_after_prep=b.food
		if not m.start_wave():verify(false,"start real wave "+tag+" "+str(wi));break
		var ticks:=0;var counts:Dictionary={};var warns:Dictionary={};var idle:=0
		var previous_hit:Dictionary={};w.same_guard_successive_hits=[]
		for g:Dictionary in b.guardians:counts[g.id]=g.get("attack_count",0)
		while b.phase=="battle" and ticks<6500:
			if not mode.begins_with("defend-") and m.order=="" and ticks%30==0:
				for k in HUNT:
					if m.left.get(k,0)>0 and m.command_box(b.id,b.wave,k):break
			m.tick();ticks+=1;cycle+=1
			var active_tick:=false
			w.peak_enemies=maxi(w.peak_enemies,b.enemies.size())
			for event:Dictionary in m.events:
				var kind:String=event.kind
				if kind in ["hit","s5_block","s5_throw_hit","ember_impact","heal","mushroom_attack"]:
					active_tick=true;w.last_combat=ticks
					if w.first_contact<0 and kind in ["hit","s5_block","s5_throw_hit","ember_impact"]:w.first_contact=ticks
				if kind=="leak":
					if w.first_leak<0:w.first_leak=ticks
					var ln:int=event.get("lane",-1);w.leaks_by_lane[ln]=int(w.leaks_by_lane.get(ln,0))+1
				if kind=="retreat" and event.get("actor","") in RECRUITS+["fog","bell","chicken","radish_cat"]:w.retreats.append([ticks,event.actor,event.id])
				if kind=="enemy_skill_cue" and event.get("effect","") in ["throw","burn"]:
					var phase:String=event.phase;var src:int=event.source_id
					var tgt:int=-1 if event.target_ids.is_empty() else int(event.target_ids[0])
					w.ranged.append([ticks,event.actor,phase,src,tgt])
					if phase=="warn":warns[src]=ticks
					if phase=="flight" and warns.has(src):w.warning_to_release_ticks.append(ticks-int(warns[src]))
					if phase=="cast" and tgt>=0:
						if previous_hit.has(tgt):w.same_guard_successive_hits.append([tgt,ticks-int(previous_hit[tgt]),event.actor])
						previous_hit[tgt]=ticks
			idle=0 if active_tick else idle+1;w.max_idle_streak=maxi(w.max_idle_streak,idle)
			if w.first_contact>=0:w.longest_idle_after_first_contact=maxi(w.longest_idle_after_first_contact,idle)
			for g:Dictionary in b.guardians:
				var hits:int=g.get("attack_count",0);w.attack_count+=maxi(0,hits-int(counts.get(g.id,0)));counts[g.id]=hits
			w.peak_alive=maxi(w.peak_alive,b.guardians.filter(func(g):return g.hp>0).size())
			if is_trace:trace.append(receipt(m,b,wi))
		verify(ticks<6500,"bounded wave "+tag)
		w.ticks=ticks;w.idle_tail=ticks-maxi(0,w.last_combat);w.picks=cards(m,b,mode)
		w.final_grain=b.food;w.final_hp=b.hp;w.phase=b.phase;w.chest_left=m.left.duplicate()
		o.waves.append(w)
	if is_trace:traces[tag]=trace
	m.settle_trial()
	o.end_hp=b.hp;o.phase=b.phase;o.end_food=b.food;o.paid_gold=m.paid;o.chest_left=m.left.duplicate()
	o.boxes_broken=m.left.values().count(0);o.total_ticks=cycle
	o.waves_after_first_II=l.waves.size()-int(o.first_II_wave)+1 if o.first_II_wave>0 else null
	verify(b.phase in ["victory","defeat"],"real outcome "+tag)
	return o
