extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
var traces=[]
var failures=[]
var assertions=0
func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func _initialize() -> void:call_deferred("run")
func profile_for(m: RefCounted, level_id: String) -> void:
	if level_id.begins_with("G"):
		for number in range(1,level_id.substr(1).to_int()):
			var id="G%03d" % number
			if not id in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
		m.state.profile.supply=0;m.state.profile.talent_equipped=[];return
	var number=10 if level_id.begins_with("C") else int(level_id.substr(1))
	for l in m.data.levels:
		if l.id.begins_with("L") and int(l.id.substr(1))<number:m.state.profile.cleared.append(l.id);m.unlock_clear(l.id)
	m.state.profile.supply=0;m.state.profile.talent_equipped=[]
func upgrade(m: RefCounted) -> String:
	for id in ["leaf_edge","quick_leaf","s3_spore_power","s3_spore_area","harvest_bonus","food_bonus","repair","bite","thick_hide","field_rations","wide_fog","thick_fog","tidal_power","paper_range"]:
		if id in m.state.battle.candidates:return id
	return m.state.battle.candidates[0]
func score_pad(m: RefCounted, actor: String, pad: int) -> float:
	var b=m.state.battle;var d=m.stats(actor);var p=m.pad_position(pad);var scores=[]
	for path in m.map_data().paths:scores.append(0.0)
	if actor=="healer" or actor=="bell":
		var score=0.0
		for g in b.guardians:
			if p.distance_to(m.pad_position(g.pad))<=d.radius:score+=1.0
		return score
	for lane in range(m.map_data().paths.size()):
		var length=m.path_length(lane)
		for distance in range(0,int(length),24):
			var q=m.enemy_position({"lane":lane,"distance":distance})
			if p.distance_to(q)>d.radius:continue
			var covered=0.0
			for g in b.guardians:
				if m.stats(g.actor).get("damage",0)>0 and m.pad_position(g.pad).distance_to(q)<=m.stats(g.actor).radius:covered+=1
			scores[lane]+=(.7+float(distance)/length)/(1+covered*.9)
	var total=0.0
	for value in scores:total+=value
	return total+scores.min()*.8
func spend(m: RefCounted, strategy: int) -> void:
	var b=m.state.battle
	for i in range(b.plots.size()):
		if m.mature(i):m.farm(i)
		if b.plots[i]==-1:m.farm(i,false,"leafy" if "leafy" in m.state.profile.crops else "daikon")
	var roster=["longneck","longneck","mushroom","deepseek","longneck"]
	if strategy==1:roster=["longneck","mushroom","longneck","fog","bell"]
	if strategy==2:roster=["longneck","longneck","claude","mushroom","deepseek"]
	if strategy==3:roster=["bigmouth","bigmouth","healer","mushroom","longneck"]
	if not "longneck" in m.state.profile.unlocked:roster=["bigmouth","bigmouth","healer","bigmouth"]
	for index in range(m.team_cap()):
		if index<b.guardians.size():continue
		var actor=roster[index%roster.size()]
		if not actor in m.state.profile.unlocked:actor="longneck" if "longneck" in m.state.profile.unlocked else "bigmouth"
		var pads=[]
		for i in range(m.map_data().pads.size()):
			if b.guardians.filter(func(g):return g.pad==i).is_empty():pads.append({"pad":i,"score":score_pad(m,actor,i)})
		pads.sort_custom(func(a,c):return a.score>c.score if not is_equal_approx(a.score,c.score) else a.pad<c.pad)
		if pads.is_empty() or not m.place(actor,pads[0].pad):break
	if b.goal.kind=="dual":
		var basket=0 if b.goal.hp[0]<b.goal.hp[1] else 1
		if b.goal.hp[basket]<6:m.repair(basket)
	elif b.hp<10:m.repair()
func deploy_skill(_model: RefCounted, _strategy: int) -> void:
	pass

func play(level_id: String, recipe_id: String, variant: String, strategy: int = 0, modifier: String = "", elite: bool = false) -> Dictionary:
	var started := Time.get_ticks_usec()
	var m=Model.new();profile_for(m,level_id)
	var opening_wallet: int = m.state.profile.coins
	if not modifier.is_empty() and not level_id in m.state.profile.cleared:m.state.profile.cleared.append(level_id);m.unlock_clear(level_id)
	if elite and not "L03" in m.state.profile.cleared:m.state.profile.cleared.append("L03");m.unlock_clear("L03")
	if not m.start_mission(false,level_id,modifier,elite):return {"level":level_id,"route":recipe_id,"variant":variant,"outcome":"invalid","error":"mission entry rejected"}
	var b=m.state.battle;b.route=Routes.resolve(m.level().recipe if level_id.begins_with("G") else m.lookup(m.s5.routes,recipe_id),variant,m.level().goal=="dual");b.report.route=recipe_id;b.report.variant=variant
	var samples=[];var visited=[];spend(m,strategy)
	while b.phase=="prep":
		if b.wave in visited:return {"level":level_id,"route":recipe_id,"variant":variant,"outcome":"invalid","error":"preparation wave repeated"}
		visited.append(b.wave)
		if not m.start_wave():break
		var ticks=0
		while b.phase=="battle" and ticks<10000:
			deploy_skill(m, strategy)
			m.tick()
			ticks+=1
		var v=Store.new()
		if not v.valid(m.state):return {"level":level_id,"route":recipe_id,"variant":variant,"outcome":"invalid","error":v.error}
		samples.append({"wave":b.wave,"ticks":ticks,"hp":b.hp,"food":b.food,"leaks":b.leaks,"guardians":b.guardians.map(func(g):return {"actor":g.actor,"pad":g.pad,"hp":g.hp,"max_hp":m.stats(g.actor).hp}),"goal":b.goal.duplicate(true),"damage":b.report.damage,"heal":b.report.heal,"snail_heal":b.report.snail_heal,"shield_absorbed":b.report.shield_absorbed,"skills":b.report.get("skills",{}).duplicate(true)})
		var reward_count=0
		while b.phase=="reward":
			reward_count+=1
			var id=upgrade(m)
			if reward_count>8 or not m.choose_upgrade(id,b.reward_queue[0].source):return {"level":level_id,"route":recipe_id,"variant":variant,"outcome":"invalid","error":"reward stuck "+id+" form="+b.form+" kind="+b.reward_kind}
		if b.phase=="goal":
			for i in range(b.plots.size()):
				if m.mature(i):m.farm(i)
			m.complete_goal()
		if b.phase=="prep":spend(m,strategy)
		if ticks>=10000:break
	return {"simulation_seconds":samples.reduce(func(total, wave):return total + wave.ticks, 0) * m.STEP,"compute_seconds":(Time.get_ticks_usec() - started) / 1000000.0,"coins_paid":m.state.profile.coins - opening_wallet,"food":b.food,"guardians":b.guardians.map(func(g):return {"actor":g.actor,"hp":g.hp,"max_hp":m.stats(g.actor).hp}),"skill_uses":b.get("tool_events", []).size(),"level":level_id,"route":recipe_id,"variant":variant,"strategy":strategy,"modifier":modifier,"elite":elite,"outcome":b.phase,"hp":b.hp,"leaks":b.leaks,"goal":b.goal,"supply_used":b.assist_used,"talents":b.talents,"tree":b.get("tree",[]),"balance_revision":b.balance_revision,"report":b.report.duplicate(true),"samples":samples}
func checkpoint() -> void:
	var args=OS.get_cmdline_user_args()
	if args.is_empty():return
	var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify({"complete":false,"assertions":assertions,"failures":failures,"traces":traces},"\t"));f.close()
func run() -> void:
	var source=Model.new();var combinations=0
	var selected:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level="):selected=arg.get_slice("=",1)
	var levels: Array=source.s5.levels.filter(func(l):return selected.is_empty() or l.id==selected)
	check(not levels.is_empty(),"requested classic level exists")
	for l in levels:
		for recipe_id in l.route_pool:
			for variant in ["A","B"]:
				var result={}
				for strategy in range(4):
					result=play(l.id,recipe_id,variant,strategy)
					if result.outcome=="victory":break
				combinations+=1;traces.append(result);print("BASE ",l.id," ",recipe_id,"/",variant," ",result.outcome," strategy=",result.get("strategy")," hp=",result.get("hp")," ",result.get("error",""));check(result.outcome=="victory","baseline "+l.id+recipe_id+variant);checkpoint()
	if selected.is_empty():check(combinations==82,"82 permitted combinations")
	for modifier in ["lean","rich","dual"]:
		for l in levels:
			var result=play(l.id,l.route_pool[0],"A",0,modifier);traces.append(result);print("MOD ",l.id," ",modifier," ",result.outcome," ",result.get("error",""));check(result.outcome=="victory","modifier "+l.id+modifier);checkpoint()
	for id in ["L03","L05","L06","L08","C01","C02","C03"]:
		if not selected.is_empty() and id!=selected:continue
		var l=source.lookup(source.s5.levels,id);var result=play(id,l.route_pool[0],"B",0,"",true);traces.append(result);check(result.outcome=="victory","elite "+id)
	if selected in ["","L06"]:
		for route_id in ["R05","R07"]:
			for strategy in range(3):
				var result=play("L06",route_id,"A",strategy);traces.append(result);check(result.outcome=="victory","representative lineup "+route_id+str(strategy))
	var args=OS.get_cmdline_user_args();var report={"complete":true,"assertions":assertions,"failures":failures,"combinations":combinations,"traces":traces,"method":"automated production-model trajectories; no desktop supplies or equipped talents; no manual play"}
	if not args.is_empty():var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
