extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
const S2=preload("res://scripts/garden_guard/s2_frozen/model.gd")
const S3=preload("res://scripts/garden_guard/s3_frozen/model.gd")
var assertions=0
var failures=[]
func check(value: bool, message: String) -> void:
	assertions+=1
	if not value:failures.append(message);push_error(message)
func migration(old: Dictionary, name: String) -> void:
	var store=Store.new();check(store.valid(old),name+" original validates")
	var model=Model.new();var migrated=model.migrate(old);model.state=migrated
	check(migrated.schema_version==4 and migrated.content_version=="GG1.2.0-s4",name+" schema4")
	check(store.valid(migrated),name+" upgraded validates "+store.error)
	for key in ["wave","tick","food","hp","phase","id"]:check(migrated.battle[key]==old.battle[key],name+" retained "+key)
	check(migrated.profile.supply==old.profile.supply and migrated.camp.remaining==old.camp.remaining,name+" resources retained")
	check(migrated.camp.materials=={"leaf":0,"root":0,"bean":0} and not migrated.camp.auto_care,name+" no new rewards/autoplay")
	if old.schema_version==3:check(Model.normalize(migrated.battle)==Model.normalize(old.battle),name+" entire S3 encounter unchanged")
func _initialize() -> void:
	var one=Model.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://tests/s1_active_save.json")));migration(one,"actual S1 active fixture")
	var two=S2.new();two.start_mission();two.farm(0);two.place("bigmouth",0);two.place("bigmouth",1);two.place("healer",2);two.start_wave()
	for i in range(110):two.tick()
	migration(two.state,"actual frozen S2 active fixture")
	var three=S3.new();three.start_mission();migration(three.state,"S3 preparation");three.farm(0);three.place("bigmouth",0);three.place("bigmouth",1);three.place("healer",2);three.start_wave()
	for i in range(110):three.tick()
	migration(three.state,"S3 battle")
	var steps=0;var checked_reward=false
	while three.state.battle.phase!="victory" and steps<20000:
		steps+=1
		if three.state.battle.phase=="battle":three.tick()
		elif three.state.battle.phase=="reward":
			if not checked_reward:migration(three.state,"S3 reward");checked_reward=true
			three.choose_upgrade(three.state.battle.candidates[0])
		elif three.state.battle.phase=="prep":three.start_wave()
		else:break
	check(three.state.battle.phase=="victory","frozen S3 real settlement reached")
	migration(three.state,"S3 settlement")
	var args=OS.get_cmdline_user_args();var file=FileAccess.open(args[0],FileAccess.WRITE);file.store_string(JSON.stringify({"assertions":assertions,"failures":failures},"\t"));file.close();print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
