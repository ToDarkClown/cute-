extends "res://tests/m45_v5_conditional_routes.gd"
## Only the controlled lane/health fixture is synthetic; receipts come from the
## actual guarded branches. Explicitly NOT ordinary progression or independent QA.
func run():
	if DisplayServer.get_name()!="headless" or "--m67-evolution-evidence" not in OS.get_cmdline_user_args():quit(2);return
	current=InputQ.read(self,"m67_evolution_bench")
	if current.is_empty():quit(2);return
	for route:String in teams:
		var cases:Array=[]
		for tier_case in 3:
			var f=bench(route,tier_case)
			if f.is_empty():continue
			var measured:int=metric(f,route)
			# The legacy bump metric inspects the scheduled order. Commit the
			# next actual movement too, so a scheduling cue is not proof of displacement.
			if route=="bigmouth_bump":
				f.b.tick+=1;f.c.move_enemies()
			var report:Dictionary=f.c.m67_contribution_report()
			check(report.has("effects") and report.get("violations",[1]).is_empty(),"ledger binds cleanly "+route+"/"+str(tier_case))
			if not report.has("effects"):continue
			var paid:Array=report.effects.values().filter(func(x):return x.is_paid_effect and x.quantity>0)
			check(paid.is_empty() if tier_case==0 else not paid.is_empty(),"branch-caused paid effects only "+route+"/"+str(tier_case))
			check(report.unclassified.is_empty(),"every observed cue classified "+route)
			if route=="bigmouth_bump" and tier_case>0:
				check(paid.any(func(x):return x.effect=="reflect_push_landed" and x.quantity>0),"confirmed move, not just order")
			cases.append({"tier":tier_case,"real_measure":measured,"receipts":report})
		traces.append({"route":route,"cases":cases})
	var file:=FileAccess.open(report_path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"complete":true,"map":current.id,"assertions":assertions,"failures":failures,"traces":traces,"scope":"16 route x 3 stages in controlled V5 resolver, artificial funding, not natural wins or occurrence rates"}));file.close()
	quit(int(not failures.is_empty()))
