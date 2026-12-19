extends SceneTree
const Model=preload("res://scripts/garden_guard/s5_model.gd")
const Store=preload("res://scripts/garden_guard/s5_save_store.gd")
const S=preload("res://scripts/garden_guard/s7_sluice.gd")
var n:=0
var bad:Array=[]
var runs:Array=[]
func _initialize() -> void: run.call_deferred()
func ck(ok:bool,msg:String) -> void:
	n+=1
	if not ok:bad.append(msg);push_error(msg)
func stage(id:String="G038"):
	var m=Model.new()
	m.state.profile.cleared.assign(m.campaign.predecessors(id))
	m.install_campaign_recruits(m.state.profile)
	ck(m.start_mission(false,id),"start "+id+" "+m.last_error)
	if id=="G038":capture_manual_revision(m)
	return m
func capture_manual_revision(m) -> void:
	var b:Dictionary=m.state.battle
	var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign_s7/history/special-native-20261219/g038-r4.json"))
	b.campaign_snapshot.level=old
	b.balance_level=old
	b.route=m.Routes.resolve(old.recipe,"A")
	b.erase("wave_checkpoint");b.erase("sluice_auto")
	b.sluice_lane=0
	m._remember_wave_start()

func plan(lane:int)->Array:
	return [["longneck",4],["longneck",3],["bigmouth",8],["longneck",7],["healer",2]] if lane==0 else [["mushroom",9],["bigmouth",5],["longneck",4],["mushroom",10],["bigmouth",6]]
func setup(m,lineup:Array) -> void:
	for i in range(m.state.battle.plots.size()):
		if m.mature(i):m.farm(i)
		if m.state.battle.plots[i]<0:m.farm(i)
	for pair in lineup:m.place(pair[0],pair[1])
func natural(lane:int,formation:int):
	var m=stage()
	ck(m.can_recruit("mushroom") and m.can_recruit("longneck"),"real G037 completion owns relevant guards")
	ck(S.choose(m,lane),"prep selects "+str(lane))
	var b:Dictionary=m.state.battle
	var gaps:Array=[];var hit_samples:Dictionary={};var tick_count:=0;var min_gap:=100000;var tally:=0;var observed:={}
	while b.phase not in ["victory","defeat"] and tick_count<50000 and tally<50050:
		tally+=1
		match b.phase:
			"prep":
				var rows:Array=m.wave_queue();var raw:Array=b.balance_level.waves[b.wave].spawns
				ck(rows.size()==raw.size() and rows.all(func(s):return s.lane==lane),"queue uses chosen route without adding enemies "+str(b.wave))
				for i in rows.size():
					if rows[i].enemy!=raw[i].enemy:bad.append("changed roster")
					if i>0:min_gap=mini(min_gap,rows[i].at_tick-rows[i-1].at_tick)
				if b.wave==0:gaps=rows.map(func(s):return s.at_tick)
				setup(m,plan(formation))
				if not m.start_wave():break
			"reward":
				if not m.choose_upgrade(b.candidates[0],b.reward_queue[0].source):break
			"battle":
				m.tick();tick_count+=1
				for e in b.enemies:observed[e.lane]=true
				for ev in m.events:
					var kind=str(ev.get("kind",ev.get("type","")))
					if kind!="":hit_samples[kind]=int(hit_samples.get(kind,0))+1
			_:break
	var lineup=b.guardians.map(func(g):return [g.actor,g.pad])
	runs.append({"lane":lane,"formation":formation,"ticks":tick_count,"phase":b.phase,"granary":b.hp,"deployed":lineup,"opening_ticks":gaps,"observed_lanes":observed,"events":hit_samples,"report":b.report})
	ck(observed.keys()==[lane],"actual enemies follow only selected branch")
	if lane==formation:ck(b.phase=="victory","five waves cleared using recommended defense "+str(lane))
func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args:quit(2);return
	var m=stage();var b:Dictionary=m.state.battle
	if not b.has("sluice_lane"):ck(false,"missing stage marker");finish();return
	for id in ["G037","G039","G032"]:ck(not stage(id).state.battle.has("sluice_lane"),"only G038: "+id)
	var north=m.wave_queue();var route:Array=b.route.lanes;var len:=[]
	for line in route:
		var d:=0.0
		for i in range(1,line.size()):d+=Vector2(line[i-1][0],line[i-1][1]).distance_to(Vector2(line[i][0],line[i][1]))
		len.append(d)
	ck(route[0][0]==route[1][0] and route[0][-1]==route[1][-1] and len[0]>len[1]+200,"same inlet and granary, real longer north "+str(len))
	ck(north[1].at_tick==42 and north[1].lane==0,"no action defaults to original pacing on long route")
	m.economy_persist=func():return false
	ck(not S.choose(m,1) and m.state.battle.sluice_lane==0,"failure to save gate leaves old route")
	m.economy_persist=Callable()
	ck(S.choose(m,1),"choose south")
	b=m.state.battle
	ck(m.wave_queue()[1].at_tick==4 and north[1].at_tick==42 and b.balance_level.waves[0].spawns[1].at_tick==42,"cluster real times; raw authored schedule untouched")
	setup(m,plan(1));ck(m.start_wave(),"wave begins with selected gate")
	for i in 15:m.tick()
	ck(not S.choose(m,0) and b.sluice_lane==1,"battle locks gate choice")
	var store=Store.new();store.folder="user://sluice-check"
	ck(store.save(m.state),"production save: "+store.error)
	var saved=store.load_state()
	if saved!=null:
		var restored=Model.new();restored.state=restored.migrate(saved)
		ck(restored.state.battle.sluice_lane==1 and restored.state.battle.tick==m.state.battle.tick and restored.wave_queue()==m.wave_queue(),"resume restores route, cursor and real queue")
		for i in 25:m.tick();restored.tick()
		ck(restored.state.battle.spawn_cursor==b.spawn_cursor and restored.state.battle.enemies.size()==b.enemies.size(),"resume continues same spawns")
	b.hp=0;m.tick()
	ck(m.can_retry_wave() and m.retry_wave() and m.state.battle.phase=="prep" and S.choose(m,0),"retry reopens unlocked choice at wave boundary")
	# Replay latest default; preserve old, signed and previously dispatched battle revisions untouched.
	var old=stage();var legacy:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign_s7/history/special-native-20261219/g038-r3.json"))
	var oldb:Dictionary=old.state.battle
	oldb.campaign_snapshot.level=legacy;oldb.balance_level=legacy;oldb.erase("sluice_lane")
	oldb.route=old.Routes.resolve(legacy.recipe,"A");oldb.erase("wave_checkpoint")
	ck(store.valid(old.state),"previous r3 still valid: "+store.error)
	ck(old.start_mission(false,"G038","",false,true) and not old.state.battle.has("sluice_lane") and old.wave_queue()[0].lane==1,"r3 retry retains historical two spawns + geometry")
	natural(0,0);natural(1,1);natural(0,1);natural(1,0);finish()
func finish() -> void:
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":n,"failures":bad,"runs":runs},"  "));f.close()
	print("SLUICE_MODEL ",n," ",bad);quit(0 if bad.is_empty() else 1)
