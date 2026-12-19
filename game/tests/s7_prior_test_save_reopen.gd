extends SceneTree
## Read only prior isolated test fixtures (project tmp/), never live player data.
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")
const Model = preload("res://scripts/garden_guard/s5_model.gd")
var checks := 0
var failures := []
var rows := []
func ck(ok: bool, text: String) -> void:
	checks += 1
	if not ok: failures.append(text)
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var args = OS.get_cmdline_user_args()
	if args.size()<5 or args[1]!="--fixture-root" or not "--test-user" in args: quit(2); return
	var root_path: String=str(args[2]).replace("\\","/").simplify_path().trim_suffix("/")
	var appdata:=OS.get_environment("APPDATA").replace("\\","/").simplify_path()
	var runtime_dir:=appdata.get_base_dir()
	var user_dir:=ProjectSettings.globalize_path("user://").replace("\\","/").simplify_path().trim_suffix("/")
	if root_path.get_file()!="tmp" or runtime_dir.get_base_dir()!=root_path or not runtime_dir.get_file().begins_with("s5_s7_prior_test_save_reopen_") or user_dir!=appdata.path_join("GardenGuardS1"): quit(3); return
	for k in range(3,args.size()):
		if args[k]=="--test-user": continue
		var path: String = str(args[k]).replace("\\","/").simplify_path()
		var rel:=path.trim_prefix(root_path+"/").split("/")
		if not path.begins_with(root_path+"/") or rel.size()!=5 or not str(rel[0]).begins_with("s5_") or rel[0]==runtime_dir.get_file() or rel[1]!="appdata" or rel[2]!="GardenGuardS1" or rel[4]!="save.json": quit(3); return
		var original := FileAccess.get_sha256(path)
		var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if old is not Dictionary or original.is_empty(): quit(4); return
		old=Model.normalize(old)
		var st:=Store.new(); st.folder="user://legacy_reader_"+str(k)
		var destination: String=st.folder+"/save.json"
		ck(DirAccess.make_dir_recursive_absolute(st.folder)==OK,"isolate "+str(k))
		ck(DirAccess.copy_absolute(path,destination)==OK,"copy old isolated fixture "+str(k))
		ck(FileAccess.get_sha256(destination)==original,"bitwise same isolated copy "+str(k))
		var accepted:=st.valid(old)
		var level: String=old.battle.level
		ck(accepted,level+" prior-file validation: "+st.error)
		var state: Variant=st.load_state()
		ck(state is Dictionary and not st.blocked and st.error.is_empty(),level+" real primary read, no fallback: "+st.error)
		var info={"file":path.get_base_dir().get_file(),"sha256":original,"level":level,"prior_phase":old.battle.phase,"prior_tick":old.battle.tick,"prior_revision":old.battle.campaign_snapshot.level.content_revision}
		if state is Dictionary:
			var m:=Model.new();m.state=m.migrate(state)
			var b: Dictionary=m.state.battle
			ck(b.level==level and b.wave==int(old.battle.wave) and b.tick==int(old.battle.tick) and b.phase==old.battle.phase,level+" unchanged progress")
			ck(m.state.profile.coins==int(old.profile.coins) and b.food==int(old.battle.food),level+" unchanged balances")
			ck(b.campaign_snapshot.level.content_revision==int(old.battle.campaign_snapshot.level.content_revision),level+" unchanged content revision")
			ck(not old.battle.has("wave_checkpoint") or b.has("wave_checkpoint"),level+" no checkpoint dropped")
			if b.phase=="battle":
				m.tick();ck(b.tick>int(old.battle.tick) or b.phase!="battle",level+" resumed through one live tick")
			ck(st.save(m.state),level+" isolated save after resume: "+st.error)
			var reread: Variant=st.load_state()
			ck(reread is Dictionary and reread.battle.level==level and reread.battle.tick==b.tick,level+" reopened after resume: "+st.error)
			info["resumed_tick"]=b.tick
		ck(FileAccess.get_sha256(path)==original,level+" original fixture untouched")
		rows.append(info)
	var report=FileAccess.open(args[0],FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks":checks,"failures":failures,"rows":rows},"\t"));report.close()
	quit(0 if failures.is_empty() else 1)
