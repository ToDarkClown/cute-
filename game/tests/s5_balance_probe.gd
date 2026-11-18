extends "res://tests/s5_campaign_test.gd"
func run() -> void:
	for variant in ["A","B"]:
		for modifier in ["","lean","rich","dual"]:
			var result=play("C03","R09",variant,0,modifier);traces.append(result);check(result.outcome=="victory","C03 "+variant+modifier)
	var result=play("C03","R09","B",0,"",true);traces.append(result);check(result.outcome=="victory","C03 elite")
	var report={"assertions":assertions,"failures":failures,"traces":traces};var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close();print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
