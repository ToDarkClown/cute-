extends "res://scripts/garden_guard/campaign.gd"
## Dedicated isolated level preview. Never referenced by the player or preset.
var dev_gid:=""

func _ready()->void:
	if "--test-user" not in OS.get_cmdline_user_args():
		fail_closed("指定关卡只能在独立测试环境中运行。");return
	super._ready()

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
