extends RefCounted
## Development-only. Resolve the real C-profile through the normal growth ledger
## and durable wallet. Both dedicated developer scenes use this; players do not.
const GrowthLedger=preload("res://scripts/garden_guard/s7_3_growth_ledger.gd")

static func apply(host, model, gid:String)->bool:
	var table:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_growth.json"))
	if not table is Dictionary or not table.get("maps",{}).has(gid):
		return false
	var prev:Array=model.campaign.predecessors(gid)
	# M14 refuses economic changes before attaching a real store. This is an independent
	# developer comparison slot, so historical revenues/purchases replay through that same
	# wallet and *real durable* candidate transaction path; no dummy success callback.
	var previous:Callable=model.economy_persist
	model.economy_persist=host.store.commit_model.bind(model,"G001")
	var result:Dictionary=GrowthLedger.apply(model,"C",table.payouts,prev.size(),[],prev)
	model.economy_persist=previous
	var row:Dictionary=table.maps[gid].levels.C
	var actual_ranks:Dictionary=result.get("ranks",{})
	var same_ranks:bool=actual_ranks.size()==row.ranks.size() and actual_ranks.keys().all(func(k):return row.ranks.has(k) and int(actual_ranks[k])==int(row.ranks[k]))
	var exact:bool=int(result.get("spent",-1))==int(row.spent) and int(model.state.profile.coins)==int(row.remaining) and same_ranks
	host._record({"fixture":"separate-C","gid":gid,"predecessors":prev.size(),"expected_spent":row.spent,"actual_spent":result.get("spent",-1),"expected_balance":row.remaining,"actual_balance":model.state.profile.coins,"actual_ranks":result.get("ranks",{}),"expected_ranks":row.ranks,"available":model.available_level(gid),"store_revision":host.store.revision,"store_error":host.store.error,"model_error":model.last_error,"exact":exact})
	if not exact:
		return false
	model.m67_growth_receipt=result
	# Match the approved quick-C fixture only; the natural M14 player keeps its lessons.
	model.state.settings.tutorial=gid in ["G001","G002","G003"]
	return model.available_level(gid)
