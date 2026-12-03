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
	var last_cap:=0
	# This historical regression checks the original 100 authored files.
	# The S7 core suite exercises the current production manifest instead.
	for id in m.campaign.original_ids:
		var entry: Dictionary = m.campaign.entries[id]
		entry.path = "res://data/campaign100/" + id.to_lower() + ".json"
		entry.revision = 1
		entry.erase("theme")
	check(m.campaign.shipped.is_empty() and m.campaign.ids().size()==100,"startup loads only the campaign index")
	check(m.level("G055").id=="G055" and m.campaign.shipped.size()==1,"looking up one map loads only that map")
	var original_levels: Dictionary = m.campaign.levels
	check(original_levels.size()==100,"100 authored levels")
	for id in original_levels:
		var l=original_levels[id];var issue=m.Campaign.validate(l)
		check(issue.is_empty(),id+" "+issue)
		var key=JSON.stringify(l.recipe.variants[0].paths);check(not key in seen,"distinct geometry "+id);seen.append(key)
		if l.unlock_after!=null and not l.unlock_after in m.state.profile.cleared:m.state.profile.cleared.append(l.unlock_after);m.unlock_clear(l.unlock_after)
		check(m.start_mission(false,id),"start "+id)
		var b=m.state.battle
		check(m.team_cap()==l.team_cap and m.team_cap()>=last_cap and m.team_cap()<=b.route.pads.size(),id+" progressive cap matches deployment and map")
		last_cap=m.team_cap()
		check(b.balance_level.waves==l.waves,id+" preview and runtime use the same queue")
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
	check(m.start_mission(false,"G100"),"start endgame deployment")
	for pad in range(12):check(m.place("bigmouth",pad),"G100 deploys guard %d" % (pad+1))
	check(store.valid(m.state),"full 12-guard endgame formation saves "+store.error)
	var shipped_g100: Dictionary=Model.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign100/g100.json")))
	var saved_route: Dictionary=m.state.battle.route.duplicate(true)
	m.state.battle.campaign_snapshot.level=shipped_g100
	m.state.battle.balance_level=shipped_g100.duplicate(true)
	m.state.battle.balance_snapshot=m.Balance.config().duplicate(true)
	m.state.battle.team_cap=8
	check(m.start_mission(false,"G100","",false,true),"retry old G100 snapshot")
	check(m.team_cap()==12 and m.state.battle.food==36 and m.state.battle.route==saved_route,"retry applies new cap and food to old G100 layout")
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
		var malformed: Dictionary=original_levels.G001.duplicate(true)
		malformed.first_clear_unlocks=[invalid]
		check(m.Campaign.validate(malformed)=="未知首通奖励","invalid reward rejects cleanly: "+str(invalid))
		var bad: Dictionary=m.state.duplicate(true)
		bad.battle.campaign_snapshot.level=malformed
		check(not store.valid(bad),"malformed snapshot reward cannot enter save: "+str(invalid))
	for valid_unlock in m.Campaign.CLEAR_UNLOCKS:
		var edited: Dictionary=original_levels.G001.duplicate(true)
		edited.first_clear_unlocks=[valid_unlock]
		check(m.Campaign.validate(edited).is_empty(),"supported reward remains editable: "+valid_unlock)
	for invalid_name in [null,123,{},[],""," ","路".repeat(49)]:
		var malformed: Dictionary=original_levels.G001.duplicate(true)
		malformed.recipe.name=invalid_name
		check(m.Campaign.validate(malformed)=="道路名称需要1至48个字符","invalid road name rejects before menus use it")
	var missing_name: Dictionary=original_levels.G001.duplicate(true)
	missing_name.recipe.erase("name")
	check(not m.Campaign.validate(missing_name).is_empty(),"missing road name is rejected")
	var report={"assertions":assertions,"failures":failures}
	var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
