extends SceneTree
const Model=preload("res://scripts/garden_guard/s5_model.gd")
const Store=preload("res://scripts/garden_guard/s5_save_store.gd")
const Gate=preload("res://scripts/garden_guard/s7_sluice.gd")
const SceneTheme=preload("res://scripts/garden_guard/s5_scene_theme.gd")
var checks:=0
var errors:Array=[]
var evidence:Dictionary={}
var battles:Array=[]
func _initialize()->void:run.call_deferred()
func ck(ok:bool,msg:String)->void:
	checks+=1
	if not ok:errors.append(msg);push_error(msg)
func stage(id:String="G101"):
	var m=Model.new()
	m.state.profile.cleared.assign(m.campaign.predecessors(id))
	m.install_campaign_recruits(m.state.profile)
	ck(m.start_mission(false,id),"start "+id+" "+m.last_error)
	return m
func play(style:String,plan:Array)->void:
	var m=stage()
	var b:Dictionary=m.state.battle
	var steps:=0;var safe:=0;var casts:=0;var placed:=[]
	while b.phase not in ["victory","defeat"] and steps<7000 and safe<7100:
		safe+=1
		match b.phase:
			"prep":
				for j in b.plots.size():
					if m.mature(j):m.farm(j)
					if b.plots[j]<0:m.farm(j)
				for pair in plan:
					if m.place(pair[0],pair[1]):placed.append(pair)
				if not m.start_wave():break
			"reward":
				if not m.choose_upgrade(b.candidates[0],b.reward_queue[0].source):break
			"battle":
				m.tick();steps+=1
				for ev in m.events:
					if ev.get("kind")=="mushroom_attack":casts+=1
			_:break
	ck(b.phase=="victory","complete ordinary zero-growth route: "+style)
	var ordinary_quote:Dictionary=b.get("economy_quote",{})
	if b.phase=="victory":
		ck(ordinary_quote.get("base",0)==4000 and b.id in m.state.profile.settled and not m.settle(),"standard 4000 first clear automatically posts once "+style)
	battles.append({"style":style,"phase":b.phase,"hp":b.hp,"ticks":steps,"casts":casts,"actors":b.report.actors,"placed":placed,"quote":ordinary_quote})
func check_g101(m)->void:
	var b:Dictionary=m.state.battle
	if not Gate.automatic(b):ck(false,"no G101 automatic runtime");return
	ck(b.campaign_snapshot.level.content_revision==3 and b.balance_level.waves.size()==3 and not b.has("sluice_lane") and not Gate.choose(m,1),"three waves, fixed gates")
	var old:Dictionary=m.campaign.base_level("G101",2)
	for field in ["goal","initial_food","team_cap","granary_hp","economy","campaign_rules","stat_revision","farm_revision","unlock_after","first_clear_unlocks","hp_multiplier"]:
		ck(old[field]==b.campaign_snapshot.level[field],"base level contract "+field)
	var roster:=0
	var differences:Array=[]
	for wi in 3:
		var wave:Array=b.campaign_snapshot.level.waves[wi].spawns
		roster+=wave.size()
		var lanes:=wave.map(func(s):return s.lane)
		ck(0 in lanes and 1 in lanes and wave.size()==old.waves[wi].spawns.size(),"both entrance rosters W%d" % (wi+1))
		for i in wave.size():
			var base:Dictionary=old.waves[wi].spawns[i].duplicate();base.erase("lane");base.erase("at_tick")
			var current:Dictionary=wave[i].duplicate();current.erase("lane");current.erase("at_tick")
			if current!=base:differences.append([wi+1,i,base.enemy,current.enemy])
	ck(roster==21 and differences==[[3,1,"burrow_mole","wind_hare"],[3,5,"burrow_mole","frost_moth"]],"unchanged badges and statistics except two approved replacements")
	evidence.identities={"sz":roster,"changes":differences,"region":SceneTheme.region_for_level(m.campaign,"G101"),"path_delta":m.path_length(0)-m.path_length(2)}
	ck(evidence.identities.region=="region-03","autumn identity preserved")
	var before100=[]
	for i in range(1,101):
		var id: String="G%03d"%i
		if m.campaign.level(id).get("sluice_revision",0)!=0:before100.append(id)
	ck(before100.is_empty() and not m.campaign.level("G100").get("mechanics",{}).get("boss",{}).is_empty(),"first official sluice is 101, G100 boss retained")
	ck(Gate.destination(b)==0 and Gate.schedule(b).open==0,"first wave long")
	b.wave=1
	ck(Gate.destination(b)==1,"second wave short")
	b.wave=2;b.grown_waves=[0,1]
	ck(Gate.destination(b)==0 and Gate.schedule(b).switch_tick==295,"third wave starts long and switches once")
	ck(m.place("bigmouth",9),"end guard qualifies ordinary start")
	m._remember_wave_start()
	ck(m.start_wave(),"start shipped wave")
	var prev:={}
	var ledger:Array=[]
	var steps:=0
	var step_max:=0.0
	var saved_after:=false
	var store=Store.new();store.folder="user://g101-live"
	for i in 560:
		if b.phase!="battle":break
		var branch:=Gate.destination(b)
		if b.tick==235:ck(Gate.upcoming(b),"3-second warning before program changes")
		if b.tick==295:ck(branch==1 and not Gate.upcoming(b),"authoritative switch time")
		m.tick()
		var after:={}
		for e in b.enemies:
			var pos:Vector2=m.enemy_position(e)
			if prev.has(e.id):
				if e.sluice_committed and not prev[e.id][1]:
					ledger.append({"id":e.id,"lane":e.lane,"tick":int(b.tick)-1})
					step_max=maxf(step_max,pos.distance_to(prev[e.id][0]))
					ck(int(e.lane)/2==branch,"route decided when each enemy reaches dam")
				if e.sluice_committed and prev[e.id][1]:
					ck(e.lane==prev[e.id][2],"committed route never changes")
					if b.tick>=295 and int(e.lane)<2:steps+=1
			after[e.id]=[pos,e.sluice_committed,e.lane]
		prev=after
		if not saved_after and b.tick>=400:
			saved_after=true
			ck(store.save(m.state),"official save during altered path: "+store.error)
			var s=store.load_state()
			if s is Dictionary:
				var restored=Model.new();restored.state=restored.migrate(s)
				ck(Gate.destination(restored.state.battle)==1 and restored.state.battle.enemies.map(func(e):return [e.lane,e.sluice_committed])==b.enemies.map(func(e):return [e.lane,e.sluice_committed]),"actual disk reload preserves each branch")
			else:ck(false,"actual disk reload failed")
	ck(saved_after and ledger.any(func(e):return e.lane>=2) and steps>0 and step_max<5.0,"both sides active and physical crossing no jump")
	evidence.branch={"ledger":ledger,"precommitted_north_steps":steps,"max_step_px":step_max}
	if b.phase=="battle":b.hp=0;m.tick()
	ck(m.can_retry_wave() and m.retry_wave() and Gate.destination(m.state.battle)==0 and Gate.schedule(m.state.battle).switch_tick==295,"failure restores identical schedule")
func old38()->void:
	var m=stage("G038")
	ck(not Gate.automatic(m.state.battle) and m.state.battle.campaign_snapshot.level.content_revision==6,"fresh ordinary G038 is no longer an automatic gate level")
	var b:Dictionary=m.state.battle
	var old:Dictionary=m.campaign.base_level("G038",5)
	ck(not old.is_empty() and Gate.valid_level(old,old.recipe.variants[0].paths),"historical r5 declaration is legal")
	b.campaign_snapshot.level=old;b.balance_level=old;b.sluice_auto=2;b.route=m.Routes.resolve(old.recipe,"A")
	b.erase("wave_checkpoint")
	ck(m.place("bigmouth",9) and m.start_wave(),"historical G038 active play")
	for j in 44:m.tick()
	var store=Store.new();store.folder="user://historic-g038"
	ck(store.save(m.state),"historical live G038 save "+store.error)
	var disk=store.load_state()
	if disk is Dictionary:
		m.state=m.migrate(disk)
		ck(Gate.automatic(m.state.battle) and m.state.battle.tick==44,"historical auto r5 retained on load")
		ck(m.start_mission(false,"G038","",false,true) and Gate.automatic(m.state.battle),"historical auto r5 retained on retry")
	ck(m.start_campaign_preview("G038",false,false,"",{"sluice_prototype":true}) and Gate.automatic(m.state.battle) and m.state.battle.get("growth_preview",false),"explicit --preview --test-user prototype still accessible")
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not ("--test-user" in args and "--preview" in args):quit(2);return
	check_g101(stage());old38()
	play("北岸长颈",[["longneck",3],["longneck",4],["bigmouth",9],["mushroom",7],["healer",5]])
	play("池边蘑菇",[["mushroom",7],["bigmouth",9],["longneck",4],["bigmouth",10],["healer",8]])
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":errors,"evidence":evidence,"battles":battles},"  "));f.close()
	print("G101 SLUICE ",checks," ",errors);quit(0 if errors.is_empty() else 1)
