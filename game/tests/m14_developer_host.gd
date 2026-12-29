extends "res://scripts/garden_guard/m14/player.gd"
## Developer-only C-profile comparison. Never referenced from or packaged in the player.
var dev_gid: String
func _record(what:Dictionary)->void:
	var where:=OS.get_environment("GG_M14_EVIDENCE")
	if not where.is_empty() and DirAccess.dir_exists_absolute(where):
		var f:=FileAccess.open(where.path_join("dev-C-qualification.json"),FileAccess.WRITE)
		if f:f.store_string(JSON.stringify(what,"  "))


func _initial_gid(snapshot: Dictionary) -> String:
	var v := OS.get_environment("GG_M14_DEV_LEVEL")
	if "--test-user" not in OS.get_cmdline_user_args() or not snapshot.is_empty():
		return super._initial_gid(snapshot)
	if v.length()!=4 or not v.begins_with("G") or not v.substr(1).is_valid_int() or int(v.substr(1))<1 or int(v.substr(1))>300:
		return super._initial_gid(snapshot)
	dev_gid=v
	return v

func _restore_or_seed(model, snapshot:Dictionary, gid:String)->bool:
	if dev_gid.is_empty() or not snapshot.is_empty() or gid!=dev_gid:
		return super._restore_or_seed(model,snapshot,gid)
	return preload("res://tests/campaign_level_fixture.gd").apply(self,model,gid)
