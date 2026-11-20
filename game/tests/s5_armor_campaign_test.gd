extends "res://tests/s5_campaign_test.gd"
func run() -> void:
	var source=Model.new()
	for id in ["G003","G010","G031","G060","G100","C01","C02","C03"]:
		var level: Dictionary=source.level(id)
		var result={}
		for strategy in range(4):
			result=play(id,level.route_pool[0],"A",strategy)
			if result.outcome=="victory":break
		traces.append(result)
		check(result.outcome=="victory","armored mission remains winnable "+id+" "+result.get("error",""))
		checkpoint()
	var report={"complete":true,"assertions":assertions,"failures":failures,"traces":traces,"method":"production model, progressive armor, no desktop supplies or equipped talents"}
	var file=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"));file.close()
	print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
