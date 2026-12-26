extends "res://tests/m67_chain.gd"
## A real G015 order against the same warehouse and enemy sequence, once shipped
## and once kept for grain. Never change a crop, a wave result or the treasury.
func run()->void:
	M67=load("res://tests/m67_input.gd")
	current_candidate=M67.read(self,"m67_order_follow")
	current_effective=M67.effective
	if current_candidate.is_empty() or current_candidate.id!="G015" or DisplayServer.get_name()!="headless":quit(2);return
	current_job={"level":"G015","tag":"G015-C"};var matches:Array=[]
	var has_win:=false
	for style:String in ["forward","spaced_melee","spread","unattended"]:
		var deliver:=style!="unattended"
		if deliver and has_win:continue
		var pr:Dictionary=choose_profile("harvest",15)
		pr.style=style
		if style=="forward":
			pr=Rosters.PROFILES[1].duplicate(true);pr.budget_policy="army";pr.field_tools=true;pr.opening_cap=5
		elif style=="spaced_melee":
			pr.style="spread";pr.roster=["bigmouth","longneck","healer","bigmouth","longneck","bigmouth"];pr.budget_policy="army";pr.opening_cap=5
		var record:Dictionary=Rosters.run_profile(self,current_candidate,pr)
		var m=last_model;var b:Dictionary=m.state.battle
		var deficit:Dictionary={}
		for crop:String in b.mechanics.orders:deficit[crop]=m.order_remaining(crop)
		var paid_again:bool=m.settle()
		var snap:Dictionary={"deliver_orders":deliver,"style":style,"resolved":b.phase,"goal":b.goal.duplicate(true),"starting_order":b.mechanics.orders.duplicate(true),"missing":deficit,"warehouse_hp":b.hp,"current_wave":b.wave+1,"duplicate_settle":paid_again,"coins":m.state.profile.coins,"budget":record.get("waves",[]),"retry":false}
		verify(not paid_again,"no second reward for the same order mission")
		if deliver:
			if b.phase=="victory" and m.orders_complete():has_win=true
		else:
			verify(b.phase=="defeat" and int(b.hp)>0 and b.goal.get("result")=="failed_harvest" and not m.orders_complete(),"remaining home HP cannot bypass an unshipped order")
			if b.phase=="defeat":
				var last_wave:int=m.level().waves.size();var promised:int=m.retry_wave_number();snap.promised_retry=promised
				snap.retry=m.can_retry_wave() and m.retry_wave();snap.restored_wave=m.state.battle.wave+1
				snap.restore_state=str(m.state.battle.phase)
				if m.state.battle.phase=="reward":
					Rosters._choose_cards_v4(self,m,["longneck_pierce","bigmouth_bump"],["longneck","bigmouth","healer"],true)
				snap.after_picking=str(m.state.battle.phase)
				snap.last_wave_playable=m.state.battle.phase=="prep" and m.start_wave()
				if snap.last_wave_playable:
					for t in 200:
						if not m.state.battle.enemies.is_empty() or m.state.battle.phase!="battle":break
						m.tick()
				snap.live_after_retry=m.state.battle.enemies.size()
				verify(snap.retry and promised==last_wave and snap.restored_wave==promised and snap.last_wave_playable and int(snap.live_after_retry)>0,"promised final active wave can actually restart after any pending real card choice")
		matches.append(snap)
	verify(has_win,"signed food order and actual warehouse survival in a legal candidate strategy")
	var result:Dictionary={"complete":true,"level":"G015","candidate_id":current_candidate.candidate_id,"effective_id":current_effective.effective_id,"records":matches,"checks":current_checks,"failures":current_checks.filter(func(z):return not z.ok)}
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(result,"\t"));f.close()
	quit(0 if result.failures.is_empty() else 1)