extends "res://tests/rework_play.gd"
## Headless playthroughs: no currency grants, forced kills, HP edits or synthetic spawns.
const Policy=preload("res://tests/m32_test_policy.gd")
const R=preload("res://scripts/garden_guard/s5_routes.gd")
const Raid=preload("res://scripts/garden_guard/s7_counterraid.gd")
const Seals=preload("res://scripts/garden_guard/s7_grain_pads.gd")
var bay_receipts:Array=[]
var records:=[]
var build_rows:=[]
var path_:=""
var scenery_:="B1"

func model_for(sample:String,band:String):
	var script=load("res://tests/m32_session.gd")
	if script==null or not script.can_instantiate():return null
	var m=script.new()
	if not m.enable_trial_session() or not m.configure_m32(sample,band,"--old-timing" in OS.get_cmdline_user_args(),{},scenery_):return null
	var id:String=m.m3_level_id()
	for prior in m.campaign.predecessors(id):m.state.profile.cleared.append(prior);m.unlock_clear(prior)
	Growth.install(m,"C",m.state.profile.cleared.size())
	m.state.settings.tutorial=false
	return m if m.start_mission(false,id) and m.m1_active() else null

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args or "--preview" not in args or "--rework" not in args or DisplayServer.get_name()!="headless":quit(2);return
	var prefix:=workspace_tmp()+"/"
	var dir:=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var v:=OS.get_environment(k).replace("\\","/").simplify_path()
		if v.get_file().to_upper()!=k or not DirAccess.dir_exists_absolute(v) or not v.get_base_dir().to_lower().begins_with(prefix.to_lower()+"s5_m32_battle_") or (dir!="" and dir!=v.get_base_dir()):quit(2);return
		dir=v.get_base_dir()
	path_=args[0].replace("\\","/").simplify_path()
	if not path_.to_lower().begins_with(prefix.to_lower()+"checks/") or path_.get_file()!="m32_battle.json":quit(2);return
	var sample:="";var pass_:="natural"
	for x in args:
		if x.begins_with("--scenery="):scenery_=x.trim_prefix("--scenery=")
		if x.begins_with("--sample="):sample=x.trim_prefix("--sample=")
		if x.begins_with("--pass="):pass_=x.trim_prefix("--pass=")
	if not sample in ["P01","P02","P03","P04","P05","P06","P07","P08","P09","P10","P11","P12"]:quit(2);return
	for band:String in ["L","N","H"]:
		var m=model_for(sample,band)
		verify(m!=null,"configured "+sample+"/"+band)
		if m==null:save_(false);quit(1);return
		var lay:Dictionary=m.m1_layout()
		verify(lay.get("scenery","B1")==scenery_,"requested scenery loaded")
		var hold:int=m.state.battle.hp
		var prev:String=JSON.stringify(m.wave_queue()).sha256_text()
		var nfree:int=m.m3_free_cells()
		verify(nfree==lay.initial_free,"actual free grass matches inspected box, obstacle and seal ledger "+sample+"/"+band)
		var geom:Array=lay.paths.duplicate(true)
		var checks:Dictionary={"scenery":scenery_,"sample":sample,"band":band,"layout":lay.revision,"source":m.m3_level_id(),"initial_grain":m.state.battle.food,"initial_hp":hold,"free":nfree,"paths":geom,"counts":[],"waves":[],"wave_floor_active":bool(m.campaign.wave_floor),"actual_switches":args,"first_queue_sha256":prev}
		for wave:Dictionary in m.level().waves:
			checks.counts.append(wave.spawns.size());checks.waves.append(wave.spawns.duplicate(true))
		verify(m.restart_campaign(),"restart "+band)
		verify(m.state.battle.hp==hold and m.m3_free_cells()==nfree and m.m1_layout().paths==geom and prev==JSON.stringify(m.wave_queue()).sha256_text(),"same loaded mission, clean restart on "+band)
		build_rows.append(checks)
	save_(false)
	if "--bay-receipts" in args and scenery_=="B2":
		var fixture=preload("res://tests/m32_home_bay_checks.gd")
		bay_receipts=fixture.run(self,sample)
	if pass_!="build":
		for policy:String in (["spread","forward","unattended"] if sample in ["P01","P02","P05","P08","P09","P11"] else (["spread","dualposts","unattended"] if sample=="P10" else (["spread","sentry","unattended"] if sample=="P03" else ["spread","unattended"]))):
			var result:=fight(sample,policy);records.append(result);print("M32 ",sample," ",policy," ",result.get("phase","?")," hp ",result.get("hp",0)," verified waves ",result.get("waves",[]).size());save_(false);await process_frame
	save_(true);quit(0 if failures.is_empty() else 1)

func save_(done:bool):
	var f:=FileAccess.open(path_,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"complete":done,"scenery":scenery_,"builds":build_rows,"natural":records,"controlled_bay_receipts":bay_receipts,"steps":observations,"failures":failures,"kind":"actual isolated model, normal economy, no HP edits","actual_switches":OS.get_cmdline_user_args()}, "\t"));f.close()

func fight(sample:String,policy:String)->Dictionary:
	var m=model_for(sample,"N");var b:Dictionary=m.state.battle
	var result:={"sample":sample,"policy":policy,"trial_seed":m.t10_seed,"seed":b.seed,"start_food":b.food,"waves":[]}
	for wi in m.level().waves.size():
		b=m.state.battle
		if b.phase!="prep":break
		var w:={"wave":wi+1,"hp0":b.hp,"grain0":b.food,"actions":[],"kills":0,"leaks":0,"first_hit":-1,"last_hit":-1,"max_enemies":0,"ranged_phases":{},"event_kinds":{}}
		if Raid.awaiting(b):Raid.choose(m,"south" if policy=="forward" else "north");Raid.arrive(m);b=m.state.battle
		Policy.tend(m,wi,policy,w.actions)
		if policy=="forward" and wi==0 and not Seals.sealed(b).is_empty():
			w.actions.append(["open",Seals.buy(m,Seals.sealed(b)[0])])
		var units:Array=["mushroom","longneck","bigmouth","longneck","mushroom","healer","longneck","bigmouth","mushroom","longneck","healer","mushroom","longneck","bigmouth","mushroom","longneck"]
		if policy=="forward":units=["longneck","bigmouth","longneck","mushroom","healer","bigmouth","mushroom","longneck","mushroom","healer","longneck"]
		if policy=="dualposts":units=["mushroom","longneck","longneck","bigmouth","mushroom","mushroom","longneck","longneck","healer","bigmouth","mushroom","longneck"]
		if policy=="sentry":units=["longneck","bigmouth","bigmouth","bigmouth","healer","longneck","longneck","bigmouth","longneck","healer","longneck"]
		var desired:int=1 if policy=="unattended" else (4 if policy in ["dualposts","sentry"] else 3)+2*wi
		for nn in range(b.guardians.filter(func(g):return g.hp>0).size(),desired):
			var who:String="bigmouth" if policy=="unattended" else units[nn%units.size()]
			var pad:=-1
			for alt:String in [who,"longneck","mushroom","bigmouth","healer"]:
				if not m.can_recruit(alt) or alt not in m.state.profile.unlocked or int(m.definition(alt).cost)>b.food:continue
				pad=Policy.score_pad(m,alt,policy,wi)
				if pad>=0:who=alt;break
			if pad<0:break
			if m.place(who,pad):w.actions.append(["recruit",who,m.m1_layout().pad_to_cell[pad],b.food])
		if policy!="unattended" and wi>0:
			for g:Dictionary in b.guardians:
				if g.hp>0 and m.eligible(g) and m.train(m.quote(g.id)):w.actions.append(["evolve",g.actor,g.id,m.tier(g.id),b.food]);break
		w.guards=b.guardians.map(func(g):return [g.id,g.actor,g.pad,m.tier(g.id)])
		w.preview=m.wave_queue().duplicate(true);w.prepared_food=b.food;w.direct_count=w.preview.size();w.queue_sha256=JSON.stringify(w.preview).sha256_text()
		if m.campaign.wave_floor:verify(w.direct_count>=15,"actual minimum wave "+sample+"/W"+str(wi+1))
		if not m.start_wave():verify(false,sample+" cannot start W"+str(wi+1)+" "+str(m.last_error));break
		var ticks:=0
		while b.phase=="battle" and ticks<8000:
			if policy!="unattended" and m.order=="" and ticks%40==0:
				for key in ["box","hay","vault"]:
					if m.left.get(key,0)>0 and m.command_box(b.id,b.wave,key):break
			m.tick();ticks+=1
			w.max_enemies=maxi(w.max_enemies,b.enemies.size())
			for e:Dictionary in m.events:
				var k:String=e.kind;w.event_kinds[k]=int(w.event_kinds.get(k,0))+1
				if k=="leak":w.leaks+=1
				if k=="kill" or (k=="retreat" and str(e.get("actor","")) not in ["bigmouth","longneck","mushroom","healer","deepseek","claude","fog","bell"]):w.kills+=1
				if k in ["hit","s5_block","s5_throw_hit","ember_impact","mushroom_attack"]:
					if w.first_hit<0:w.first_hit=ticks
					w.last_hit=ticks
				if k=="enemy_skill_cue":
					var tag:String=str(e.get("actor",""))+"/"+str(e.get("phase",""));w.ranged_phases[tag]=int(w.ranged_phases.get(tag,0))+1
		verify(ticks<8000,"bounded wave "+sample+"/"+str(wi+1))
		w.ticks=ticks;w.rewards=Policy.cards(self,m,policy);b=m.state.battle
		if b.phase=="goal":Policy.tend(m,wi,policy,w.actions);m.complete_goal()
		if b.has("outpost"):w.outpost=b.outpost.duplicate(true)
		if b.has("sluice_history"):w.sluice=b.sluice_history.duplicate(true)
		w.mechanic_evidence=b.get("report",{}).get("mechanics",{}).duplicate(true)
		w.hp1=b.hp;w.grain1=b.food;w.phase=b.phase;w.goal=b.goal.duplicate(true);w.treasure=m.left.duplicate(true);result.waves.append(w)
	m.settle_trial();result.phase=b.phase;result.hp=b.hp;result.grain=b.food;result.paid=m.paid
	verify(b.phase in ["victory","defeat"],"reached actual outcome "+sample+"/"+policy)
	if b.phase=="defeat":
		verify(m.restart_campaign() and m.state.battle.phase=="prep" and m.state.battle.wave==0 and m.state.battle.guardians.is_empty(),"retry after real defeat "+sample+"/"+policy)
		result.retry={"phase":m.state.battle.phase,"wave":m.state.battle.wave,"grain":m.state.battle.food,"guards":m.state.battle.guardians.size(),"hp":m.state.battle.hp}
	return result
