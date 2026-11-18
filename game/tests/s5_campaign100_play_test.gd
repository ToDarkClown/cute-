extends "res://tests/s5_campaign_test.gd"
func run() -> void:
	var source=Model.new()
	for id in source.campaign.levels:
		var recipe=source.campaign.levels[id].recipe.id;var result={}
		for strategy in range(4):
			result=play(id,recipe,"A",strategy)
			if result.outcome=="victory":break
		traces.append(result);check(result.outcome=="victory","campaign100 "+id+" "+result.get("error",""));checkpoint()
		print(id," ",result.outcome," strategy=",result.get("strategy")," hp=",result.get("hp"))
	var report={"complete":true,"assertions":assertions,"failures":failures,"levels":traces.size(),"traces":traces,"method":"production-model full battles; zero desktop supplies and zero equipped talents; no manual play"}
	var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print(JSON.stringify({"levels":traces.size(),"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
