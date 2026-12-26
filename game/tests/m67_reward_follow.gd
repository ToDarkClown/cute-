extends "res://tests/m67_chain.gd"
## Real repeat of the same unlocked level from an isolated snapshot. No forced
## phase, hit, gold, treasure life, level completion or guardian placements.
func run()->void:
	M67=load("res://tests/m67_input.gd")
	current_candidate=M67.read(self,"m67_reward_follow")
	current_effective=M67.effective
	if current_candidate.is_empty() or DisplayServer.get_name()!="headless":quit(2);return
	var gid:String=current_candidate.id
	current_job={"level":gid,"tag":gid}
	var rec:Dictionary={"level":gid,"candidate_id":current_candidate.candidate_id,"effective_id":current_effective.effective_id}
	if gid=="G010":
		rec.outpost=Rosters.run_outpost_audit(self,current_candidate)
		var protect:Dictionary=rec.outpost.protect_run
		var lost:Dictionary=rec.outpost.giveup_run
		verify(int(protect.get("initial",{}).get("reward",0))==1000,"real sentinel advertises 1000")
		verify(protect.get("phase")=="victory" and protect.get("after_settle",{}).get("claimed",false),"survivor won and claimed once")
		verify(rec.outpost.duplicate_claim_check.get("no_duplicate_claim",false),"no second sentinel claim after real restart")
		verify(not lost.get("status",{}).get("claimed",false) and int(lost.get("status",{}).get("award_now",-1))==0,"abandoned scout cannot pay survival reward")
	elif gid=="G005":
		var prev:Dictionary=current_effective.m67.progress
		var prior:Dictionary=prev.get("treasure_book",{}).get(gid,{}).duplicate(true)
		var strategy:Dictionary=choose_profile("normal",5)
		var raw:Dictionary=Rosters.run_profile(self,current_candidate,strategy)
		var m=last_model
		var b:Dictionary=m.state.battle
		verify(b.phase=="victory" and not raw.get("treasures_broken",[]).is_empty(),"ordinary attack broke treasure and reached actual victory")
		if b.phase=="victory" and b.id not in m.state.profile.settled:verify(m.settle(),"real settlement")
		var now_coins:int=m.state.profile.coins
		verify(not m.settle() and m.state.profile.coins==now_coins,"same mission settlement cannot be paid twice")
		var snap:Dictionary=m.snapshot();var book:Dictionary=snap.treasure_book.get(gid,{})
		var expected:=0
		for a:Array in raw.get("treasures_broken",[]):
			var uid:=gid+"/"+str(a[1])
			if not prior.has(uid):expected+=int(a[2])
			verify(book.has(uid),"actually broken UID persisted "+uid)
		verify(m.paid==expected,"only genuinely new treasure UIDs enter simulated purse")
		if not prior.is_empty():verify(book==prior and expected==0,"replaying same vault was physically possible without a second treasure payout")
		rec.opening_coins=int(prev.profile.coins);rec.paid=m.paid;rec.closing_coins=now_coins;rec.preexisting=prior;rec.ledger=book
		rec.broken=raw.treasures_broken;rec.outcome=b.phase;rec.settlement=b.get("economy_quote",{});rec.hp=b.hp
		var save:=FileAccess.open(report_path.get_base_dir()+"/progress.json",FileAccess.WRITE)
		if save:save.store_string(JSON.stringify(snap));save.close()
		else:verify(false,"fresh private replay checkpoint write")
	else:verify(false,"unauthorized sample")
	rec.checks=current_checks;rec.failures=current_checks.filter(func(x):return not x.ok);rec.complete=true
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(rec,"\t"));f.close()
	quit(0 if rec.failures.is_empty() else 1)