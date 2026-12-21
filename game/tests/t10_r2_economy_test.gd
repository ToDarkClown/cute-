extends "res://tests/t10_food_accounts_test.gd"
## Full native resolver, isolated sample profiles only. Fixed hand uses ONLY a normally
## drawable card, then pays on prescribed preparation boundaries. Natural runs never override a hand.
const Waves=preload("res://tests/t10_wave_overlay.gd")
class OneSpecies extends "res://tests/t10_wave_overlay.gd":
	var species:=""
	var level_id:="G134"
	var built:={}
	func level(id:String)->Dictionary:
		var l:Dictionary=super.level(id)
		if species=="" or id!=level_id or not wave_trial:return l
		if built.has(id):return built[id]
		var original:Dictionary=preload("res://scripts/garden_guard/s5_campaign_catalog.gd").new().level(id)
		var before:Dictionary=build(original,true,"base")
		var after:Dictionary=build(original,true,"add")
		var out:=l.duplicate(true)
		for i in out.waves.size():
			var old:Array=before.waves[i].spawns.duplicate(true)
			for at in after.waves[i].spawns:
				if at in old:
					old.erase(at)
				elif at.enemy==species:
					out.waves[i].spawns.append(at.duplicate(true))
			out.waves[i].spawns.sort_custom(func(a,b):return a.at_tick<b.at_tick)
			out.waves[i].erase("resolved_threat")
		built[id]=out
		return out

class Measured extends "res://tests/rework_trial_session.gd":
	var fixed_direction:=""
	var hands:=[]
	var hp_lost:=0
	var dead:={}
	var last_health:={}
	var casts:={}
	var archive_food:=[]
	func archive_report()->void:
		archive_food.append(int(state.battle.food))
		super.archive_report()
	func _draft(ids:Array,w:int)->Array:
		var original_seed:=_draft_seed
		var drawn:=super._draft(ids,w)
		if fixed_direction=="" or w!=1:return drawn
		# No injection or change to player code/eligibility. Enumerate actual draft seeds
		# solely in this lab fixture to match a legal displayed hand. No combat RNG changes.
		var offset:=0
		if fixed_direction in ids:
			while fixed_direction not in drawn and offset<256:
				offset+=1
				_draft_seed=original_seed+offset
				drawn=super._draft(ids,w)
		_draft_seed=original_seed
		hands.append({"wave":w,"eligible":ids.duplicate(),"displayed":drawn.duplicate(),"draft_seed_offset":offset})
		return drawn
	func tick()->void:
		var b:Dictionary=state.battle
		for g in b.guardians:
			last_health[g.id]=maxi(0,int(g.hp))
		events.clear()
		super.tick()
		for g in b.guardians:
			if last_health.has(g.id):hp_lost+=maxi(0,int(last_health[g.id])-maxi(0,int(g.hp)))
			if g.hp<=0:dead[g.id]=true
		for ev in events:
			if ev.kind=="enemy_skill_cue" and ev.get("phase","")=="cast":
				var actor:String=ev.get("actor","")
				casts[actor]=1+int(casts.get(actor,0))
var rflags:={}
var use_species:=""
var fixed_id:="G134"
var fix:=""
var latest
var rows:=[]
var manifests:={}
var old_arms:={}
var all_quotations:=0

func build(id:String,pressure:String,profile:String,waves:bool,growth:bool):
	var m=Measured.new()
	if not m.enable_trial_session() or not m.configure_t10(growth,waves,false,pressure,13402,false,rflags):return null
	if use_species!="":
		var lab=OneSpecies.new()
		lab.level_id=id;lab.wave_trial=waves;lab.r2_density=rflags.get("density",false);lab.species=use_species
		lab.install(m)
		m.campaign=lab
	m.fixed_direction=fix
	var key:=id+profile
	if not prepared.has(key):
		m.state.profile=history_profile(m,id)
		var receipt=Profiles.install(m,profile,m.campaign.predecessors(id).size())
		prepared[key]={"p":m.state.profile.duplicate(true),"receipt":receipt}
	else:m.state.profile=prepared[key].p.duplicate(true)
	if not m.start_mission(false,id) or not m.active():return null
	latest=m
	return [m,prepared[key].receipt]

func crop_real(m,row):
	var b:Dictionary=m.state.battle
	for i in b.plots.size():
		var before:int=b.food
		if m.mature(i):
			var preview:int=m.plot_harvest_food(i)
			var msg:String=m.farm(i)
			var posted:int=b.food-before
			row.harvest+=posted
			check(posted==preview,"displayed harvest actually credited "+str([b.level,b.wave,i,preview,posted,msg]))
			all_quotations+=1
		if b.plots[i]==-1:
			before=b.food;m.farm(i,false,"leafy" if m.battle_crop_open("leafy") else "daikon")
			row.sow+=before-int(b.food)

func roster_before(m)->Array:
	var out:=[]
	for g in m.state.battle.guardians:out.append([g.id,g.actor,g.pad,m.tier(g.id)])
	return out

func fixed_replay(arm:String,profile:String="C")->Dictionary:
	rflags={"density":arm!="sparse","food":arm=="diet","hunt":true}
	fix="mushroom_burst";use_species="shell_thrower" if arm=="shell" else ("chestnut_slinger" if arm=="ember" else "")
	var launch=build(fixed_id,"base",profile,true,true)
	if launch==null:check(false,"fixed boot "+arm);return {}
	var m=launch[0];var b:Dictionary=m.state.battle;var result={"group":"fixed","arm":arm,"profile":profile,"seed":b.seed,"waves":[]}
	var manifest:=[]
	for w in m.level().waves:
		var spec:=[]
		for e in w.spawns:spec.append([e.enemy,e.at_tick,e.lane])
		manifest.append(spec)
	manifests[arm]=manifest
	var actions:=[]
	for wi in range(1,m.level().waves.size()+1):
		if b.phase!="prep":break
		var row={"wave":wi,"opening":b.food,"recruit":0,"harvest":0,"sow":0,"pay_I":0,"pay_II":0,"skill":0,"other":0,"purchases":[],"selections":[]}
		crop_real(m,row)
		if wi==1:
			for a in (["mushroom","bigmouth","healer","longneck","bigmouth"] if fixed_id=="G278" else ["mushroom","bigmouth","healer"]):check(recruit_real(m,a,row)>=0,"identical opening "+a)
		if wi in [3,4]:
			check(buy_real(m,1,row),"fixed paid training on same wave "+arm+"/"+str(wi))
		row.lineup=roster_before(m)
		actions.append([wi,row.lineup.duplicate(true),row.pay_I,row.pay_II])
		check(m.start_wave(),"start real combat")
		var t:=0
		var f:int=b.food
		while b.phase=="battle" and t<6500:
			m.tick();t+=1
		check(t<6500,"fixed wave bounded")
		row.other=int(b.food)-f
		for k in 4:
			if b.phase!="reward":break
			var src:String=b.reward_queue[0].source
			if wi==1 and not m.chosen_routes.has("mushroom"):
				check(fix in m.current_route_options() and m.choose_upgrade(fix,src),"fix actual legal route "+arm)
				row.selections.append(fix)
			else:
				check(m.decline_balance_reward(src),"decline other cards uniformly")
		if b.phase=="goal":m.complete_goal()
		row.closing=b.food;row.hp=b.hp;row.ticks=t;row.end_phase=b.phase
		check(row.closing==row.opening+row.harvest-row.sow-row.recruit-row.pay_I-row.pay_II+row.other,"fixed account agrees")
		result.waves.append(row)
	result.hands=m.hands;result.actions=actions;result.hp=b.hp;result.goal=objective(b);result.phase=b.phase;result.ticks=0
	for row in result.waves:result.ticks+=row.ticks
	result.food=b.food;result.guard_hp_lost=m.hp_lost;result.deaths=m.dead.keys();result.casts=m.casts;result.route=m.chosen_routes.duplicate();result.profile_spend=launch[1]
	check(b.phase in ["victory","defeat"],"fixed terminal")
	return result

func natural(id:String,style:String,mode:String,hunt:String,food:bool,profile:String="C",flags2:bool=true)->void:
	fix="";use_species=""
	rflags={"food":food,"density":flags2,"escort":flags2,"hunt":flags2}
	var result=run_arm(id,style,hunt,mode,profile)
	if result.is_empty():return
	result.group="natural";result.r2=rflags.duplicate(true)
	result.goal=objective(latest.state.battle);result.casts=latest.casts;result.guard_hp_lost=latest.hp_lost;result.deaths=latest.dead.keys()
	result.hunt_work=latest.history.duplicate(true).filter(func(v):return v is Array and v.size()>6 and str(v[2])=="hit").size()
	result.hunt_cooldown_work=0
	for hit in latest.history:
		if hit.size()>6 and str(hit[2])=="hit":result.hunt_cooldown_work+=int(hit[6])
	result.receipts=latest.training_receipts.duplicate(true);rows.append(result)

func delta(a:Array,b:Array)->Array:
	var remaining:=a.duplicate(true);var plus:=[]
	for i in b:
		if i in remaining:remaining.erase(i)
		else:plus.append(i)
	return [remaining,plus]

func run():
	var args=OS.get_cmdline_user_args()
	if not ("--test-user" in args and "--preview" in args and "--rework" in args):quit(2);return
	var controls:={}
	for arm in ["sparse","ordinary","shell","ember","diet"]:
		var v=fixed_replay(arm)
		if v.is_empty():continue
		controls[arm]=v
		if arm=="sparse":continue
		var reference="sparse" if arm=="ordinary" else "ordinary"
		var r:Dictionary=controls[reference]
		var n:int=mini(r.actions.size(),v.actions.size())
		check(r.actions.slice(0,n)==v.actions.slice(0,n) and r.seed==v.seed and r.route==v.route,"fixed matched actions through shared timeline "+arm)
		var changed:=0
		for i in manifests[reference].size():
			var d:=delta(manifests[reference][i],manifests[arm][i])
			for t in d[1]:
				check((t[0] in ["slime","armadillo"] if arm=="ordinary" else t[0]==("shell_thrower" if arm=="shell" else "chestnut_slinger")),"independently varied enemy type")
			check(d[0].is_empty(),"no removal, no moved timestamp/lane")
			changed+=d[1].size()
		check(changed==0 if arm=="diet" else changed>0,"isolated count difference "+arm)
	# Natural policy retains real random directions/candidates and one shared legal seed.
	for id in ["G017","G134","G201","G278"]:
		for style in ["focus","spread","none"]:natural(id,style,"replace","near",true)
		natural(id,"focus","replace","near",false)
	for hunt in ["none","all"]:natural("G134","focus","replace",hunt,true)
	for prof in ["A","D"]:
		for cut in [false,true]:natural("G201","focus","replace","near",cut,prof)
	for arm in ["base","add"]:natural("G134","focus",arm,"near",true)
	var f=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"checked_crop_quotes":all_quotations,"fixed":controls,"fixed_manifest":manifests,"natural":rows},"  "));f.close()
	quit(int(not failures.is_empty()))

