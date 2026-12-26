extends "res://tests/m67_qa_runner.gd"
## A real persisted career, not ten independent predecessor grants. CLI creates
## a fresh OS sandbox per G and signs the preceding actual settlement snapshot.
func model_for(_sample:String,_band:String):
	last_model=M67.model(current_candidate)
	if last_model==null:verify(false,"unable to start actual live snapshot")
	return last_model

func run()->void:
	M67=load("res://tests/m67_input.gd")
	current_candidate=M67.read(self,"m67_chain")
	current_effective=M67.effective
	if current_candidate.is_empty() or current_effective.m67.growth_profile!="live" or DisplayServer.get_name()!="headless":quit(2);return
	var gid:String=current_candidate.id
	current_job={"level":gid,"tag":gid}
	var n:=int(gid.substr(1))
	var p:=choose_profile(current_candidate.goal.kind,n)
	var raw:Dictionary=Rosters.run_profile(self,current_candidate,p)
	var prev:Variant=current_effective.m67.progress
	var source_coins:=6000 if prev==null else int(prev.profile.coins)
	var record:Dictionary={"stage":gid,"scope":"native model + signed cross-process isolated career; not human play","candidate_id":current_candidate.candidate_id,"growth_hash":current_effective.m67.growth_hash,"policy":p.name,"previous_coins":source_coins}
	if last_model!=null:
		var m=last_model
		var b:Dictionary=m.state.battle
		record.outcome=b.phase;record.hp=b.hp;record.history=b.wave
		if b.phase=="victory":
			if b.id not in m.state.profile.settled:verify(m.settle(),"normal victory settlement")
			verify(gid in m.state.profile.cleared and b.id in m.state.profile.settled,"registered actual clear/claim")
			var prior:=int(m.state.profile.coins)
			verify(not m.settle() and int(m.state.profile.coins)==prior,"no duplicate settlement")
			if n==3:
				for node:String in m.Growth.items():
					var stock:Dictionary=m.growth_offer(node)
					if stock.get("ready",false) and m.Growth.items()[node].kind=="talents" and m.buy_growth(node,int(stock.rank)+1):record.purchased_talent=node;break
			record.coins=int(m.state.profile.coins);record.recruits=m.state.profile.campaign_recruits.duplicate()
			record.next="G%03d"%(n+1) if n<300 else ""
			verify(n==300 or m.available_level(record.next),"next G actually unlocked")
			var saved:=FileAccess.open(report_path.get_base_dir()+"/progress.json",FileAccess.WRITE)
			if saved:saved.store_string(JSON.stringify(m.snapshot()));saved.close()
			else:verify(false,"cannot write isolated persistence")
		else:verify(false,"natural strategy failed: "+str(b.phase))
	record.checks=current_checks;record.failures=current_checks.filter(func(v):return not v.ok)
	record.complete=true
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(record,"\t"));f.close()
	quit(0 if record.failures.is_empty() else 1)
