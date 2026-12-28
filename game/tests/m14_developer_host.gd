extends "res://scripts/garden_guard/m14/player.gd"
## Developer-only C-profile comparison. Never referenced from or packaged in the player.
const GrowthLedger=preload("res://scripts/garden_guard/s7_3_growth_ledger.gd")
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
	var table:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_growth.json"))
	if not table is Dictionary or not table.get("maps",{}).has(gid):
		return false
	var prev:Array=model.campaign.predecessors(gid)
	# M14 refuses economic changes before attaching a real store. This is an independent
	# developer comparison slot, so historical revenues/purchases replay through that same
	# wallet and *real durable* candidate transaction path; no dummy success callback.
	var previous:Callable=model.economy_persist
	model.economy_persist=store.commit_model.bind(model,"G001")
	var result:Dictionary=GrowthLedger.apply(model,"C",table.payouts,prev.size(),[],prev)
	model.economy_persist=previous
	var row:Dictionary=table.maps[gid].levels.C
	var actual_ranks:Dictionary=result.get("ranks",{})
	var same_ranks:bool=actual_ranks.size()==row.ranks.size() and actual_ranks.keys().all(func(k):return row.ranks.has(k) and int(actual_ranks[k])==int(row.ranks[k]))
	var exact:bool=int(result.get("spent",-1))==int(row.spent) and int(model.state.profile.coins)==int(row.remaining) and same_ranks
	_record({"fixture":"separate-C","gid":gid,"predecessors":prev.size(),"expected_spent":row.spent,"actual_spent":result.get("spent",-1),"expected_balance":row.remaining,"actual_balance":model.state.profile.coins,"actual_ranks":result.get("ranks",{}),"expected_ranks":row.ranks,"available":model.available_level(gid),"store_revision":store.revision,"store_error":store.error,"model_error":model.last_error,"exact":exact})
	if not exact:
		return false
	model.m67_growth_receipt=result
	# Match the approved quick-C fixture only; the natural M14 player keeps its lessons.
	model.state.settings.tutorial=gid in ["G001","G002","G003"]
	return model.available_level(gid)
