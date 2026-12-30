extends "res://scripts/garden_guard/campaign.gd"
## Dedicated isolated level preview. Never referenced by the player or preset.
var dev_gid:=""

func _ready()->void:
	if "--test-user" not in OS.get_cmdline_user_args():
		fail_closed("指定关卡只能在独立测试环境中运行。");return
	campaign_ready.connect(_m20_identify)
	super._ready()

func _m20_identify(_gid:String)->void:
	var which:="controlled-workbench" if scene_file_path=="res://tests/campaign_workbench_host.tscn" else "controlled-level"
	var r:Dictionary=preload("res://tests/m20_formal_source.gd").inspect(self,app,which)
	var folder:=OS.get_environment("APPDATA").get_base_dir()
	if not r.ok:
		push_error("M20 isolated source mismatch: "+str(r.issues));get_tree().quit(2);return
	var f:=FileAccess.open(folder.path_join("m20-source.json"),FileAccess.WRITE)
	if f==null:
		push_error("M20 isolated receipt unavailable");get_tree().quit(2);return
	f.store_string(JSON.stringify(r,"  "));f.close()

func _initial_gid(snapshot:Dictionary)->String:
	var id:=OS.get_environment("GG_M15_DEV_LEVEL")
	if not snapshot.is_empty() or not store._gid(id):return super._initial_gid(snapshot)
	dev_gid=id
	return id

func _restore_or_seed(model,snapshot:Dictionary,gid:String)->bool:
	if dev_gid.is_empty() or not snapshot.is_empty() or dev_gid!=gid:return super._restore_or_seed(model,snapshot,gid)
	return preload("res://tests/campaign_level_fixture.gd").apply(self,model,gid)

func _record(row:Dictionary)->void:
	var roots:Dictionary=store.Paths.roots(true)
	if roots.has("error"):return
	var out:=FileAccess.open(str(roots.path).path_join("qualification.json"),FileAccess.WRITE)
	if out:out.store_string(JSON.stringify(row,"  "))

func allows_timed_comparison()->bool:return true
