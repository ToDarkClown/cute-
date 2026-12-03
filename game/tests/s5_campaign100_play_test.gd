extends "res://tests/s5_campaign_test.gd"
func run() -> void:
	var source=Model.new()
	var ids: Array = source.campaign.ids()
	for argument in OS.get_cmdline_user_args():
		if not argument.begins_with("--resume-from="):
			continue
		var previous: Dictionary = Model.Campaign.read_json(argument.trim_prefix("--resume-from="))
		var saved: Array = previous.get("traces", [])
		var saved_ids := saved.map(func(result): return result.level)
		if previous.is_empty() or previous.get("complete") or saved_ids != ids.slice(0, saved.size()):
			push_error("Resume report does not match this campaign prefix")
			quit(2)
			return
		traces = saved
		assertions = previous.assertions
		failures = previous.failures
	for id in ids.slice(traces.size()):
		var recipe=source.campaign.level(id).recipe.id;var result={}
		for strategy in range(4):
			result=play(id,recipe,"A",strategy)
			if result.outcome=="victory":break
		traces.append(result);check(result.outcome=="victory","campaign100 "+id+" "+result.get("error",""));checkpoint()
		print(id," ",result.outcome," strategy=",result.get("strategy")," hp=",result.get("hp"))
	var report={"complete":true,"assertions":assertions,"failures":failures,"levels":traces.size(),"traces":traces,"method":"production-model full battles; zero desktop supplies and zero equipped talents; no manual play"}
	var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print(JSON.stringify({"levels":traces.size(),"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
