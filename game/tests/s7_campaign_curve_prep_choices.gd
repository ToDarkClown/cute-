extends "res://tests/s7_3_campaign_gate.gd"
## Formal campaign, isolated new profiles, no injected equipment, wallet, or ally.
var prepared:Dictionary={}
var current_variant:=0
var source_sha:=""
var extra_dir:=""
func coverage_scores(m: RefCounted, actor: String, roads: Array)->Array:
	var result:=super.coverage_scores(m,actor,roads)
	return result.filter(func(v):return not m.GrainPads.blocked(m.state.battle,v.pad))

func road_samples(m:RefCounted)->Array:
	var roads:=super.road_samples(m)
	var b:Dictionary=m.state.battle
	var weights:Dictionary={}
	if m.Sluice.automatic(b):
		var current:int=m.Sluice.destination(b)
		for lane in roads.size(): weights[lane]=1.65 if (lane>=2)==(current==1) else .65
	if b.has("outpost") and b.outpost.hp>0:
		var lane:int=b.outpost.lane
		var center:Vector2=m.enemy_position({"lane":lane,"distance":int(b.outpost.at)})
		for v in roads[lane]:
			if v.position.distance_to(center)<150:v.weight*=1.65
	for lane in weights:
		for v in roads[lane]:v.weight*=weights[lane]
	return roads

var prefix_model
var prefix_index:=0
var prefix_states:Dictionary={}
func history_profile(m,id:String)->Dictionary:
	if prefix_states.has(id):return prefix_states[id].duplicate(true)
	if prefix_model==null or prefix_index>m.campaign.predecessors(id).size():
		prefix_model=Model.new()
		prefix_index=0
	var predecessors:Array=m.campaign.predecessors(id)
	while prefix_index<predecessors.size():
		var prev:String=predecessors[prefix_index]
		if prev not in prefix_model.state.profile.cleared:
			prefix_model.state.profile.cleared.append(prev)
			prefix_model.unlock_clear(prev)
		prefix_index+=1
	# No battles, purchases or payouts are fed to this profile. The receipt below
	# quotes exact per-stage first clears and pays them once into an independent copy.
	var snap:Dictionary=prefix_model.state.profile.duplicate(true)
	prefix_states.clear()
	prefix_states[id]=snap
	return snap.duplicate(true)

func build_model(id:String,profile:String):
	var m=Model.new()
	var pred:Array=m.campaign.predecessors(id)
	if not prepared.has(id+profile):
		m.state.profile=history_profile(m,id)
		var receipt:Dictionary=Profiles.install(m,profile,pred.size(),["talents","partners"] if pred.size()<2 else [])
		prepared[id+profile]={"profile":m.state.profile.duplicate(true),"receipt":receipt}
	else:m.state.profile=prepared[id+profile].profile.duplicate(true)
	growth_receipt=prepared[id+profile].receipt
	var path:String=m.campaign.entries[id].path
	source_sha=FileAccess.get_sha256(path)
	# A candidate OVERLAY is a separate temporary complete project path/well-formed
	# world. Never set overrides/cached_levels: either silently disables special modes.
	m.state.mission_counter=pred.size()
	if not m.start_mission(false,id):return null
	return m

func cast_curve(m,acts:Array,lengths:Array)->void:
	var b:Dictionary=m.state.battle
	if b.commands_left<=0 or b.food<2:return
	if "radish_aid" in b.tools:
		for g in b.guardians:
			if g.hp>0 and g.hp<=.42*float(m.stats(g.actor).hp):
				var f:int=b.food
				if m.use_tool("radish_aid",m.pad_position(g.pad),g.id):
					log_action(b,acts,"tool",{"tool":"radish_aid","target":g.id},f);return
	if "whistle_focus" in b.tools:
		var best:Dictionary={}
		var urgency:=-1.0
		for e in b.enemies:
			if e.hp<=0 or not m.targetable(e):continue
			var ratio:float=e.distance/maxf(1.0,lengths[e.lane])
			if ratio<.55 and not (e.actor in ["shell_thrower","chestnut_slinger"] or e.get("boss",false)):continue
			if ratio>urgency:urgency=ratio;best=e
		if not best.is_empty():
			var f:int=b.food
			if m.use_tool("whistle_focus",m.enemy_position(best),best.id):
				log_action(b,acts,"tool",{"tool":"whistle_focus","target":best.id},f)

func objective(b:Dictionary)->Array:
	if b.goal.kind=="dual":return b.goal.hp.duplicate()
	if b.goal.kind=="escort":return [int(b.goal.cart.get("hp",0))]
	return [int(b.hp)]


## Independent, player-choice-only tests. The generated core below is the frozen production audit loop
## with one real "Skip this improvement" reward menu operation inserted. No resources/actors are injected or removed.
var choice_arm:=0
var crops_seen:Array=[]
var improvements:Array=[]
func farm_phase(m:RefCounted,policy:String,history:Array,sow:bool)->void:
	var b:Dictionary=m.state.battle
	var first:bool=b.wave==0 and b.phase=="prep" and sow
	var ready:Array=[];var prev:int=b.food
	if first:
		for i in b.plots.size():
			if m.mature(i):ready.append([i,b.plot_crops[i]])
	if first and choice_arm in [1,3]:
		# These four predeclared no-order matches all use the inherited base mixed crop choices.
		# Existing mature plots are deliberately untouched; previously empty plots may still be sown.
		for i in b.plots.size():
			if b.plots[i]!=-1:continue
			var remaining:int=m.level().waves.size()-1
			var choices:Array=["leafy","daikon"] if i<2 else ["edamame","daikon","leafy"]
			for crop in choices:
				if not m.battle_crop_open(crop) or m.crop(crop).main_waves>remaining:continue
				var prior:int=b.food
				m.farm(i,false,crop)
				if b.plots[i]>=0:log_action(b,history,"plant",{"plot":i,"crop":crop},prior)
				break
	else:super.farm_phase(m,policy,history,sow)
	if first:crops_seen.append({"wave":1,"food_before":prev,"food_after_collect_and_sow":b.food,"before_buying_guards":true,"already_mature":ready,"delayed":choice_arm in [1,3]})
func reward_action(m,b:Dictionary,id:String,source:String)->bool:
	var item:Dictionary=b.reward_queue[0]
	var name:String=id
	var kind:String=item.get("kind","ordinary")
	var wave_when_offered:int=b.wave
	if kind=="form" and m.RouteUpgrades.CARDS.has(id):name=m.RouteUpgrades.display(m,id).title
	else:name=m.lookup(m.rules.forms if kind=="form" else m.data.upgrades,id).get("name",id)
	var skip:=choice_arm in [2,3]
	var ok:bool=m.decline_balance_reward(source) if skip else m.choose_upgrade(id,source)
	improvements.append({"wave":int(item.get("wave",wave_when_offered)),"kind":item.get("kind","ordinary"),"source":source,"offered_choice_id":id,"display_name":name,"action":"decline" if skip else "take","accepted":ok})
	return ok
func audit(id:String,profile:String,variant:int)->Dictionary:
	choice_arm=variant;crops_seen=[];improvements=[]
	var r:=run_fixed_arm(id,profile,0)
	r.style=variant
	r["prep_choice"]={"policy":["normal","only_first_harvest_delayed","only_between_wave_upgrade_declined","first_harvest_delayed_and_upgrade_declined"][variant],"initial_crop":crops_seen.duplicate(true),"upgrades":improvements.duplicate(true),"normal_casting_and_roster_policy":true}
	return r

func run_fixed_arm(id:String,profile:String,variant:int)->Dictionary:
	current_variant=variant
	var started:=Time.get_ticks_usec()
	var m=build_model(id,profile)
	if m==null:return {"error":"formal start_mission rejected","level":id,"profile":profile,"style":variant}
	var b:Dictionary=m.state.battle
	var level:Dictionary=m.level()
	active_policy="mixed_rebalance" if variant==1 else ("mixed_boss" if level.get("mechanics",{}).has("boss") else "mixed_escort" if b.goal.kind=="escort" else "mixed_lanes" if b.goal.kind=="dual" else "mixed")
	var policy:=active_policy
	var roster:=policy_roster(m,id,policy)
	var acts:Array=[]
	var opening:int=b.hp
	var goal0:=objective(b)
	var grow:Dictionary=growth_receipt.duplicate(true)
	var row:={"level":id,"profile":profile,"style":variant,"policy":policy,"level_sha":source_sha,"rev":int(level.content_revision),"seed":int(b.seed),"goal":str(b.goal.kind),"hp_max":opening,"goal_hp_max":goal0,"team_cap":m.team_cap(),"legal_roster":roster,"growth":grow,"initial_food":b.food,"waves":[],"error":"","repairs":0,"crops":0,"skill_casts":0,"guard_hp_lost":0,"peak_progress":0.0,"peak_live":0,"danger_ticks":0,"combat_ticks":0,"wave_total":level.waves.size(),"auto_sluice":m.Sluice.automatic(b),"counterraid_present":b.has("counterraid_choice"),"counterraid_choice":"","assist":b.assist_used}
	var lengths:Array=[]
	for lane in b.route.paths.size():lengths.append(m.path_length(lane))
	var skills:Array=["",""]
	if "G002" in m.state.profile.cleared and m.tool_open("whistle_focus") and "whistle_focus" in m.state.profile.tools:skills[0]="whistle_focus"
	if "G003" in m.state.profile.cleared and m.tool_open("radish_aid") and "radish_aid" in m.state.profile.tools:skills[1]="radish_aid"
	if not m.equip_tools(skills):row.error="legal equipment rejected";return row
	b=m.state.battle
	row["equipped"]=b.tools.duplicate()
	row["crops_owned"]=m.state.profile.crops.duplicate();row["crops_open"]=["daikon","leafy","edamame"].filter(m.battle_crop_open);row["facility_open"]=m.facilities_open();row["tools_owned"]=m.state.profile.tools.duplicate()
	var dead:Dictionary={}
	var start_health:Dictionary={}
	var guard_dirty:Dictionary={}
	var elapsed:=0
	while b.phase=="prep" and row.waves.size()<12:
		var w:int=b.wave
		if m.CounterRaid.awaiting(b):
			var side:="north" if variant==0 else "south"
			if not m.CounterRaid.choose(m,side) or not m.CounterRaid.arrive(m):
				row.error="counterraid action refused";break
			b=m.state.battle;row.counterraid_choice=side
		farm_phase(m,policy,acts,true)
		b=m.state.battle
		# Only buy a sealed premium placement if opening funds support a useful guard.
		if b.food>=8 and not m.GrainPads.sealed(b).is_empty() and b.guardians.size()<m.team_cap():
			var best:Dictionary={}
			var roads:=road_samples(m)
			var actor:String="longneck" if "longneck" in roster else "bigmouth"
			var all_pads:=super.coverage_scores(m,actor,roads)
			var best_open:=0.0
			for c in all_pads:
				if m.GrainPads.blocked(b,c.pad):
					if best.is_empty() or c.value>best.value:best=c
				else:best_open=maxf(best_open,c.value)
			if not best.is_empty() and float(best.value)>best_open*1.16:
				var prior:int=b.food
				if m.GrainPads.buy(m,best.pad).is_empty():log_action(b,acts,"unlock_pad",{"pad":best.pad},prior)
		setup_guards(m,roster,policy,acts,true)
		support_phase(m,acts,true)
		b=m.state.battle
		var lineup:Array=[]
		for g in b.guardians:
			lineup.append([g.actor,g.pad])
			start_health[g.id]=int(g.hp)
		var wr:={"wave":w+1,"food":int(b.food),"lineup":lineup,"hp_open":int(b.hp),"objective_open":objective(b),"pre_leaks":b.leaks,"ticks":0,"peak_progress":0.0,"danger_ticks":0,"prev_dead":dead.size()}
		if not m.start_wave():
			row.error="wave start rejected: "+m.last_error;break
		b=m.state.battle
		while b.phase=="battle" and wr.ticks<4200:
			if b.tick%12==0:cast_curve(m,acts,lengths)
			m.tick()
			b=m.state.battle
			wr.ticks+=1;elapsed+=1
			for g in b.guardians:
				var best_hp:int=start_health.get(g.id,g.hp)
				if g.hp<best_hp:row.guard_hp_lost+=best_hp-int(g.hp)
				start_health[g.id]=int(g.hp)
				if g.hp<=0:dead[g.id]=true
			if wr.ticks%4==0 or b.phase!="battle":
				row.peak_live=maxi(int(row.peak_live),b.enemies.size())
				var p:=0.0
				for e in b.enemies:
					if e.hp>0:p=maxf(p,float(e.distance)/maxf(1,float(lengths[e.lane])))
				wr.peak_progress=maxf(float(wr.peak_progress),p)
				if p>=.75:wr.danger_ticks+=4
		if b.phase=="battle":row.error="wave timeout";break
		wr["leaks"]=b.leaks-wr.pre_leaks;wr["hp_end"]=b.hp;wr["objective_end"]=objective(b);wr["deaths"]=dead.size()-int(wr.prev_dead)
		row.danger_ticks+=int(wr.danger_ticks);row.peak_progress=maxf(float(row.peak_progress),float(wr.peak_progress));row.waves.append(wr)
		for k in 8:
			if b.phase!="reward":break
			if not reward_action(m,b,upgrade(m),b.reward_queue[0].source):
				row.error="reward rejected";break
			b=m.state.battle
		if b.phase=="goal":
			farm_phase(m,policy,acts,false);m.complete_goal();b=m.state.battle
		if not str(row.error).is_empty():break
	row["phase"]=b.phase;row["goal_result"]=b.goal.result;row["hp"]=b.hp;row["goal_hp"]=objective(b);row["leaks"]=b.leaks
	row["leak_damage"]=b.report.leaks.reduce(func(acc,e):return acc+int(e.amount),0)
	row["guard_deaths"]=dead.size();row["end_food"]=b.food;row["combat_ticks"]=elapsed
	row["outpost"]=b.get("outpost",{}).duplicate(true);row["harvest_shipped"]=b.goal.get("shipped",{})
	row["operations"]={}
	for a in acts:
		row.operations[a.action]=int(row.operations.get(a.action,0))+1
	row.skill_casts=row.operations.get("tool",0);row.repairs=row.operations.get("repair",0);row.crops=row.operations.get("harvest",0)
	row["compute_ms"]=roundi((Time.get_ticks_usec()-started)/1000.0)
	if b.phase not in ["victory","defeat"] and str(row.error).is_empty():row.error="nonterminal "+str(b.phase)
	return row


func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size()<5:quit(2);return
	var issues:Array=[]
	var count:=0
	for id in args[1].split(",",false):
		for prof in args[2].split(",",false):
			for variant in args[4].split(",",false):
				var out:String=args[3].path_join("%s-%s-%s.json"%[id,prof,variant])
				var row:=audit(id,prof,int(variant))
				var f:=FileAccess.open(out,FileAccess.WRITE)
				if f==null:quit(3);return
				f.store_string(JSON.stringify(row));f.close();count+=1
				if not str(row.get("error","")).is_empty():issues.append([id,prof,variant,row.error])
				print("curve ",id," ",prof,"/",variant," ",row.get("phase","invalid")," hp=",row.get("hp",-1)," ticks=",row.get("combat_ticks",0))
		prepared.clear()
	var dest:=FileAccess.open(args[0],FileAccess.WRITE)
	dest.store_string(JSON.stringify({"checks":count,"failures":issues}));dest.close()
	quit(0 if issues.is_empty() else 1)
