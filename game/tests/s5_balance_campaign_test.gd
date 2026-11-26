extends "res://tests/s5_campaign_test.gd"
## Production-model lineups. Optional tree replay buys ordinary talents before
## the mission. No combat-state shortcuts during a trajectory.
const CAMPAIGN_TREE=["roots","watch","reach","strike","nurture","pantry","harvest_yield","front_guard","harvest_shield"]

func profile_for(m: RefCounted, level_id: String) -> void:
	super.profile_for(m,level_id)
	var args:=OS.get_cmdline_user_args()
	if "--before-support" in args or "--before-tuning" in args:
		var old_level: Dictionary=m.campaign.base_level(level_id)
		if "--before-tuning" in args:m.Balance.install_support_enemies(old_level)
		m.campaign.overrides[level_id]=old_level
	if not "--campaign-tree" in OS.get_cmdline_user_args():return
	# The fixture grants earlier stage clears without playing those stages.
	m.add_coins(m.state.profile.cleared.filter(func(id):return id.begins_with("G")).size()*m.Progress.CLEAR_COINS)
	for id in CAMPAIGN_TREE:check(m.buy_tree_talent(id),"buy campaign talent "+id)

func spend(m: RefCounted,strategy: int) -> void:
	var b=m.state.battle
	for index in range(b.plots.size()):
		if m.mature(index):m.farm(index)
		if b.plots[index]==-1:m.farm(index,false,"leafy" if "leafy" in m.state.profile.crops else "daikon")
	for g in b.guardians.duplicate():
		if g.hp<=0:m.recall(g.id)
	var roster=["bigmouth","longneck","healer","mushroom","longneck","mushroom","fog","longneck"] if strategy==0 else ["longneck","mushroom","longneck","fog","mushroom","longneck","bell","longneck"]
	if strategy==2:roster=["longneck","healer","longneck","mushroom","fog","healer","mushroom","longneck","bigmouth","longneck","mushroom","longneck"]
	if strategy==3:roster=["longneck","mushroom","healer","fog","fog","longneck","mushroom","longneck","healer","mushroom","longneck","longneck"]
	if not "longneck" in m.state.profile.unlocked:roster=["bigmouth","bigmouth","healer","bigmouth"]
	var remaining={}
	for existing in b.guardians:remaining[existing.actor]=remaining.get(existing.actor,0)+1
	var missing=[]
	for index in range(m.team_cap()):
		var wanted=roster[index%roster.size()]
		if not wanted in m.state.profile.unlocked:wanted="longneck" if "longneck" in m.state.profile.unlocked else "bigmouth"
		if remaining.get(wanted,0)>0:remaining[wanted]-=1
		else:missing.append(wanted)
	for actor in missing:
		var pads=[]
		for pad in range(m.map_data().pads.size()):
			if not b.guardians.any(func(g):return g.pad==pad):pads.append({"pad":pad,"score":score_pad(m,actor,pad)})
		pads.sort_custom(func(a,c):return a.score>c.score if not is_equal_approx(a.score,c.score) else a.pad<c.pad)
		if pads.is_empty() or not m.place(actor,pads[0].pad):break
	if b.goal.kind=="dual":
		var basket=0 if b.goal.hp[0]<b.goal.hp[1] else 1
		if b.goal.hp[basket]<6:m.repair(basket)
	elif b.hp<10:m.repair()
	# Full teams can invest ordinary earned grain in the visible road sockets.
	# This is a regular player action, not extra food or invisible combat power.
	if b.guardians.size()==m.team_cap():
		var pressure=[]
		for lane in range(b.route.paths.size()):pressure.append({"lane":lane,"count":m.wave_queue().filter(func(s):return s.lane==lane).size()})
		pressure.sort_custom(func(a,c):return a.count>c.count if a.count!=c.count else a.lane<c.lane)
		for road in pressure:
			if b.food>=3:m.equip_facility(road.lane,"pod_trap")

func run() -> void:
	var source=Model.new();var quick="--quick" in OS.get_cmdline_user_args()
	var expected_tree: Array=CAMPAIGN_TREE if "--campaign-tree" in OS.get_cmdline_user_args() else []
	var ids=["G001","G005","G011","G020","G031","G041","G046","G060","G070","G071","G082","G090","G100"] if quick else source.campaign.levels.keys()
	var strategies=[0,1]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level="):ids=[arg.get_slice("=",1)]
		if arg.begins_with("--levels="):ids=arg.get_slice("=",1).split(",",false)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--strategy="):strategies=[arg.get_slice("=",1).to_int()]
	for id in ids:
		for strategy in strategies:
			var level=source.campaign.levels[id]
			var result=play(id,level.recipe.id,"A",strategy)
			traces.append(result)
			check(result.outcome=="victory","v2 campaign "+id+" strategy="+str(strategy)+" "+result.get("error",""))
			check(not result.get("supply_used",true) and result.get("talents",[])==[] and result.get("tree",["missing"])==expected_tree,"expected supply and talent setup "+id)
			print("V2 ",id," strategy=",strategy," ",result.outcome," hp=",result.get("hp")," leaks=",result.get("leaks")," ",result.get("error",""))
			checkpoint()
	var report={"complete":true,"assertions":assertions,"failures":failures,"traces":traces,"levels":ids.size(),"strategies":strategies,"method":"production v2 model; strategy 0 frontline/healing, 1 ranged/group-control, 2 dual-healer, 3 healer/double-fog; ordinary facilities from earned grain; no supply, equipped talents, or manual play; optional campaign tree"}
	var file=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close()
	print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
