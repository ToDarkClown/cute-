extends SceneTree
const Model=preload("res://scripts/garden_guard/s5_model.gd")
const Store=preload("res://scripts/garden_guard/s5_save_store.gd")
const Gate=preload("res://scripts/garden_guard/s7_sluice.gd")
const ARCHIVES := {
	3: "res://data/campaign_s7/history/special-native-20261219/g038-r3.json",
	4: "res://data/campaign_s7/history/special-native-20261219/g038-r4.json",
}
var checks:=0
var errors:Array=[]
var record:Dictionary={}
var natural:Array=[]
func _initialize()->void:run.call_deferred()
func ck(ok: bool,msg: String)->void:
	checks+=1
	if not ok:errors.append(msg);push_error(msg)
func stage(id:String="G038"):
	var m=Model.new()
	m.state.profile.cleared.assign(m.campaign.predecessors(id))
	m.install_campaign_recruits(m.state.profile)
	if id=="G038":m.preview_sluice_prototype=true
	ck(m.start_mission(false,id),"start "+id+" "+m.last_error)
	return m
func contract(m)->void:
	var b:Dictionary=m.state.battle
	if not b.has("sluice_auto"):ck(false,"G038-r5 missing");return
	ck(b.campaign_snapshot.level.content_revision==5 and not b.has("sluice_lane") and not Gate.choose(m,1),"r5 has no manual gate")
	ck(b.route.lanes[0][0] != b.route.lanes[1][0] and b.route.lanes[0][0]==b.route.lanes[2][0] and b.route.lanes[1][0]==b.route.lanes[3][0],"exactly two true entrances")
	var lengths=[]
	for i in 4:lengths.append(m.path_length(i))
	ck(lengths[0]>lengths[2]+180.0 and lengths[1]>lengths[3]+180.0,"northern levee path genuinely longer")
	record.lengths=lengths
	var old:Dictionary=m.normalize(JSON.parse_string(FileAccess.get_file_as_string(ARCHIVES[4])))
	var design_now:Dictionary=m.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign_s7/s7_3/region-01/g038.json")))
	var seeds:Array=[]
	for wi in b.balance_level.waves.size():
		var a:Array=design_now.waves[wi].spawns;var z:Array=old.waves[wi].spawns
		var src:Array=a.map(func(s):return s.lane)
		ck(a.size()==z.size() and 0 in src and 1 in src,"both entrances, same number of enemies in W%d" % (wi+1))
		for j in a.size():
			var x:Dictionary=a[j].duplicate();x.erase("lane");x.erase("at_tick")
			var y:Dictionary=z[j].duplicate();y.erase("lane");y.erase("at_tick")
			ck(x==y,"enemy properties intact")
		seeds.append(src)
	record.sources=seeds
	for st in ["G037","G039","G032"]:ck(not stage(st).state.battle.has("sluice_auto"),"ordinary neighbor unchanged: "+st)
	var store=Store.new();store.folder="user://auto-sluice"
	ck(store.save(m.state),"normal prep save "+store.error)
	# Natural W4, no guards: watch both arrivals and verify constant real coordinate motion.
	b.wave=3;b.grown_waves=[0,1,2];ck(m.place("bigmouth",9),"backline defender qualifies normal wave start");m._remember_wave_start()
	ck(m.start_wave(),"start authored W4 "+m.last_error)
	var before:={};var ledger:=[];var checked_steps:=0;var largest_switch:=0.0;var old_ids:={}
	var did_save:=false;var compared:=false
	for _i in range(720):
		if b.phase!="battle":break
		var next_before:={}
		var current:=Gate.destination(b)
		if b.tick==430:ck(current==1 and not Gate.upcoming(b),"switch tick branch")
		if b.tick==370:ck(current==0 and Gate.upcoming(b),"prewarning while north gate still open")
		m.tick()
		for e in b.enemies:
			var point:Vector2=m.enemy_position(e)
			var committed:bool=e.sluice_committed
			if before.has(e.id):
				var prev:Array=before[e.id]
				if committed and not prev[1]:
					ledger.append({"tick":b.tick-1,"lane":e.lane,"id":e.id})
					ck(int(e.lane)/2==current,"chooses when reaches dam, on current branch")
					var step:float=point.distance_to(prev[0])
					largest_switch=maxf(largest_switch,step)
					ck(step<5.0,"physical crossing no teleport")
					if current==0:old_ids[e.id]=int(e.lane)
				elif committed and prev[1]:
					if old_ids.has(e.id) and b.tick>430:checked_steps+=1
					if int(e.lane)!=prev[2]:ck(false,"committed creature changed lane")
			next_before[e.id]=[point,committed,int(e.lane)]
		before=next_before
		if not did_save and b.tick>=435:
			did_save=true
			ck(store.save(m.state),"write on real switched wave: "+store.error)
			var saved=store.load_state()
			if saved is Dictionary:
				var restored=Model.new();restored.state=restored.migrate(saved)
				ck(Gate.destination(restored.state.battle)==1 and restored.state.battle.enemies.map(func(e):return [e.lane,e.sluice_committed])==b.enemies.map(func(e):return [e.lane,e.sluice_committed]),"restore sticky and current gate")
				var invariant=restored.state.battle.enemies.duplicate(true)
				restored.tick()
				compared=restored.state.battle.tick==b.tick+1 and not invariant.is_empty()
	var paths:=ledger.map(func(x):return int(x.lane))
	ck(0 in paths and 1 in paths and 2 in paths and 3 in paths,"both entrances use both branches around one timed change")
	ck(checked_steps>0,"already committed north stays north after change")
	ck(did_save and compared,"switched save drove engine after load")
	record.crossings=ledger;record.biggest_switch_step=largest_switch;record.sticky_old_steps=checked_steps
	if b.phase=="battle":b.hp=0;m.tick()
	ck(m.can_retry_wave() and m.retry_wave() and Gate.destination(m.state.battle)==0 and m.state.battle.wave==3,"retry deterministic same opening and W4")
	var fresh=m.state.battle
	ck(Gate.schedule(fresh).switch_tick==430,"retry retains authored event with no random roll")
func previous(rev:int)->void:
	var m=stage();var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(ARCHIVES[rev]))
	var b:Dictionary=m.state.battle
	b.campaign_snapshot.level=old;b.balance_level=old;b.erase("sluice_auto")
	b.route=m.Routes.resolve(old.recipe,"A");b.erase("wave_checkpoint")
	if rev==4:b.sluice_lane=0
	var store=Store.new();store.folder="user://auto-sluice-r"+str(rev)
	ck(not Gate.automatic(b) and Gate.choose(m,1)==(rev==4),"historical behavior usable %d" % rev)
	if rev==4:ck(m.wave_queue()[0].lane==1,"old manual chooses short physical path")
	ck(m.place("bigmouth",9) and m.start_wave(),"historical live battle %d" % rev)
	for _i in 17:m.tick()
	ck(store.save(m.state),"store actual in-progress historical revision %d: %s" % [rev,store.error])
	var saved=store.load_state()
	if saved is Dictionary:m.state=m.migrate(saved)
	ck(not Gate.automatic(m.state.battle) and m.state.battle.phase=="battle" and m.state.battle.tick==17,"load live battle clock %d" % rev)
	ck(m.start_mission(false,"G038","",false,true) and not Gate.automatic(m.state.battle) and m.state.battle.campaign_snapshot.level.content_revision==rev,"retry original route revision %d" % rev)
func play(style:String,lineup:Array)->void:
	var m=stage();var b:Dictionary=m.state.battle
	var steps:=0;var safe:=0;var hits:=0;var placements:=[]
	while b.phase not in ["victory","defeat"] and steps<9000 and safe<9050:
		safe+=1
		match b.phase:
			"prep":
				for j in b.plots.size():
					if m.mature(j):m.farm(j)
					if b.plots[j]<0:m.farm(j)
				for pair in lineup:
					if m.place(pair[0],pair[1]):placements.append(pair)
				if not m.start_wave():break
			"reward":
				if not m.choose_upgrade(b.candidates[0],b.reward_queue[0].source):break
			"battle":
				m.tick();steps+=1
				for ev in m.events:
					if ev.get("kind")=="mushroom_attack":hits+=1
			_:break
	ck(b.phase=="victory","natural complete zero-growth style "+style)
	natural.append({"lineup":lineup,"style":style,"phase":b.phase,"hp":b.hp,"ticks":steps,"mushroom_casts":hits,"actors":b.report.actors,"placements":placements})
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args:quit(2);return
	contract(stage());previous(3);previous(4)
	play("coverage",[["longneck",3],["bigmouth",9],["mushroom",7],["longneck",2],["healer",5]])
	play("pond",[["mushroom",7],["bigmouth",9],["longneck",4],["bigmouth",10],["healer",8]])
	play("crossroads",[["longneck",10],["bigmouth",9],["mushroom",6],["longneck",5],["healer",4]])
	play("grit",[["bigmouth",9],["longneck",3],["mushroom",8],["healer",5],["longneck",7]])
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":errors,"evidence":record,"runs":natural},"  "));f.close()
	print("AUTO SLUICE ",checks," ",errors);quit(0 if errors.is_empty() else 1)
