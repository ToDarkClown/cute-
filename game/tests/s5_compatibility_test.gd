extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
const Old=preload("res://scripts/garden_guard/s4_frozen/model.gd")
const Old2=preload("res://scripts/garden_guard/s2_frozen/model.gd")
const Old3=preload("res://scripts/garden_guard/s3_frozen/model.gd")
var assertions=0
var failures=[]
var cases=[]
func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func _initialize() -> void:call_deferred("run")
func old_session() -> RefCounted:
	var old=Old.new();old.start_mission();old.farm(0);old.place("bigmouth",0);old.place("bigmouth",1);old.place("healer",2);return old
func compare(old: RefCounted, phase: String) -> void:
	var modern=Model.new();modern.state=modern.migrate(old.state)
	check(modern.state.battle==Model.normalize(old.state.battle),phase+" exact migration")
	var store=Store.new();check(store.valid(modern.state),phase+" strict save "+store.error)
	modern.state.mode="pet";modern.camp_tick(1);modern.state.mode="main"
	for i in range(300):
		if old.state.battle.phase=="battle":old.tick();modern.tick();check(Model.normalize(old.state.battle)==Model.normalize(modern.state.battle),phase+" frozen logic tick "+str(i))
		elif old.state.battle.phase=="reward":
			check(modern.state.battle.candidates==old.state.battle.candidates,phase+" frozen candidates")
			var id=old.state.battle.candidates[0];old.choose_upgrade(id,old.state.battle.reward_queue[0].source);modern.choose_upgrade(id,modern.state.battle.reward_queue[0].source)
		else:break
	cases.append({"phase":phase,"ruleset":modern.state.battle.ruleset,"passed":true})
func run() -> void:
	for original in [Model.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://tests/s1_active_save.json"))),Old2.new().state,Old3.new().state]:
		var legacy=Model.new();legacy.state=legacy.migrate(original);var validation=Store.new();check(validation.valid(legacy.state),"legacy schema"+str(original.schema_version)+" migration "+validation.error)
		if not legacy.state.battle.is_empty():legacy.tick();check(legacy.state.battle.ruleset in ["S1","S2","S3"],"old stage rules remain frozen")
	var old=old_session();compare(old,"prep");old.start_wave()
	for i in range(90):old.tick()
	compare(old,"battle")
	old=old_session();old.start_wave()
	while old.state.battle.phase=="battle":old.tick()
	check(old.state.battle.phase=="reward","actual S4 pending reward fixture")
	compare(old,"reward")
	while old.state.battle.phase=="reward":old.choose_upgrade(old.state.battle.candidates[0],old.state.battle.reward_queue[0].source)
	compare(old,"next_preparation")
	var finished=old_session()
	while finished.state.battle.phase=="prep":
		finished.start_wave()
		while finished.state.battle.phase=="battle":finished.tick()
		while finished.state.battle.phase=="reward":finished.choose_upgrade(finished.state.battle.candidates[0],finished.state.battle.reward_queue[0].source)
	check(finished.state.battle.phase=="victory","actual S4 settlement fixture");compare(finished,"victory")
	var store=Store.new();store.folder="user://s5_original_backup";var original=JSON.stringify(old.state,"\t",true,true)
	DirAccess.make_dir_recursive_absolute(store.folder);var f=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE);f.store_string(original);f.close()
	var migrated=store.load_state();check(migrated!=null,"load actual S4 file");check(store.save(migrated),"save migrated file "+store.error)
	check(FileAccess.get_file_as_string(store.folder+"/save.s4-original.json")==original,"S4 original bytes retained")
	var model=Model.new();model.state=migrated;model.start_mission();check(model.is_s5(),"next new mission enters S5")
	var bad=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE);bad.store_string("broken");bad.close();check(store.load_state()!=null,"corrupt main recovers valid backup")
	var future=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE);future.store_string('{"schema_version":6}');future.close();check(store.load_state()==null and store.blocked,"schema6 blocks overwrite despite older backup")
	var fixture=Old.new();fixture.start_mission();fixture.farm(0);fixture.place("bigmouth",0);fixture.start_wave()
	for i in range(137):fixture.tick()
	var args=OS.get_cmdline_user_args();var report={"assertions":assertions,"failures":failures,"cases":cases}
	if not args.is_empty():
		var out=FileAccess.open(args[0],FileAccess.WRITE);out.store_string(JSON.stringify(report,"\t"));out.close()
		var save=FileAccess.open(args[0].get_base_dir()+"/s4_migration_fixture.json",FileAccess.WRITE);save.store_string(JSON.stringify(fixture.state,"\t",true,true));save.close()
	print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
