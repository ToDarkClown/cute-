extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
var assertions=0
var failures=[]
func check(ok: bool,message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var m=Model.new();var store=Store.new();var seen=[]
	check(m.campaign.levels.size()==100,"100 authored levels")
	for id in m.campaign.levels:
		var l=m.campaign.levels[id];var issue=m.Campaign.validate(l)
		check(issue.is_empty(),id+" "+issue)
		var key=JSON.stringify(l.recipe.variants[0].paths);check(not key in seen,"distinct geometry "+id);seen.append(key)
		if l.unlock_after!=null and not l.unlock_after in m.state.profile.cleared:m.state.profile.cleared.append(l.unlock_after);m.unlock_clear(l.unlock_after)
		check(m.start_mission(false,id),"start "+id)
		var b=m.state.battle
		var sockets: Array[Vector2]=[]
		for lane in range(b.route.paths.size()):
			var cell: Array=l.recipe.facility_cells[lane]
			var position: Vector2=m.facility_position(lane)
			check(position==Vector2(60+56*cell[0],88+56*cell[1]) and cell in b.route.cells[lane],id+" authored socket on lane "+str(lane))
			check(sockets.all(func(other):return position.distance_to(other)>=168.0),id+" separated sockets")
			check(b.route.pads.any(func(pad):return position.distance_to(Vector2(pad[0],pad[1]))<=104.0),id+" defenders support socket")
			sockets.append(position)
		check(store.valid(m.state),"valid prep "+id+" "+store.error)
		m.farm(0);check(m.place("bigmouth",0),"place "+id);check(m.start_wave(),"start wave "+id);m.tick()
		for lane in range(b.route.paths.size()):
			var expected=m.wave_queue().any(func(s):return s.lane==lane and s.at_tick==0)
			check(b.enemies.any(func(e):return e.lane==lane)==expected,"authored entrance time "+id+str(lane))
		check(store.valid(m.state),"valid active "+id+" "+store.error)
	check(m.start_mission(false,"G001"),"start compatibility fixture")
	# This block exercises old snapshots that predate explicit facility cells.
	for key in ["balance_snapshot","balance_level","schedule_revision"]:m.state.battle.erase(key)
	m.state.battle.balance_revision="S5-1";m.state.battle.lane_rules="simultaneous_v1";m.state.battle.armor_revision=1
	var old_level: Dictionary=m.state.battle.campaign_snapshot.level
	old_level.recipe.erase("facility_cells")
	check(m.facility_position(0)==m.enemy_position({"lane":0,"distance":m.path_length(0)*.4}),"older snapshots keep original facility position")
	check(store.valid(m.state),"older snapshot still validates")
	old_level.waves[0].spawns=[{"enemy":"slime","lane":1,"at_tick":0},{"enemy":"slime","lane":1,"at_tick":20}]
	check(store.valid(m.state),"custom wave may use a single entrance")
	check(m.wave_queue().all(func(spawn):return spawn.lane==1),"planned single entrance matches production spawn queue")
	for invalid in [123,null,{},[],"camp_decor_unknown","camp_decor_09",""]:
		var malformed: Dictionary=m.campaign.levels.G001.duplicate(true)
		malformed.first_clear_unlocks=[invalid]
		check(m.Campaign.validate(malformed)=="未知首通奖励","invalid reward rejects cleanly: "+str(invalid))
		var bad: Dictionary=m.state.duplicate(true)
		bad.battle.campaign_snapshot.level=malformed
		check(not store.valid(bad),"malformed snapshot reward cannot enter save: "+str(invalid))
	for valid_unlock in m.Campaign.CLEAR_UNLOCKS:
		var edited: Dictionary=m.campaign.levels.G001.duplicate(true)
		edited.first_clear_unlocks=[valid_unlock]
		check(m.Campaign.validate(edited).is_empty(),"supported reward remains editable: "+valid_unlock)
	for invalid_name in [null,123,{},[],""," ","路".repeat(49)]:
		var malformed: Dictionary=m.campaign.levels.G001.duplicate(true)
		malformed.recipe.name=invalid_name
		check(m.Campaign.validate(malformed)=="道路名称需要1至48个字符","invalid road name rejects before menus use it")
	var missing_name: Dictionary=m.campaign.levels.G001.duplicate(true)
	missing_name.recipe.erase("name")
	check(not m.Campaign.validate(missing_name).is_empty(),"missing road name is rejected")
	var report={"assertions":assertions,"failures":failures}
	var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
