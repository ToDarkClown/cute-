extends "res://tests/rework_core_test.gd"
## One full real defeat/retry. Preloaded trial supplies are a control for observing
## debit/rollback, not evidence of the natural harvest rate. Never touches formal storage.
func run():
	if "--test-user" not in OS.get_cmdline_user_args():quit(2);return
	var m=Rework.new()
	prepare(m,"G017")
	m.t10_growth=true
	check(m.configure_rework(true,{},true,false),"growth-only trial install")
	m._draft_seed=21017
	var b=m.state.battle
	b.food+=12
	for p in [["bigmouth",10],["bigmouth",3],["healer",7]]:check(m.place(p[0],p[1]),"deploy "+str(p))
	m.farm(1)
	wave(m)
	check(select(m,offered_actor(m,"bigmouth")),"one free direction")
	harvest(m)
	check(m.train(m.quote(1)) and m.tier(1)==1,"buy I")
	# Keep the original unit alive for the next boundary. Two healthy reserves
	# keep early waves viable; move to a weak pad only when deliberately losing.
	var b0id=b.id
	for ordinal in [2,3]:
		if b.phase=="reward":check(skip(m),"skip non-evolution choice")
		if b.phase!="prep":break
		wave(m)
	if b.phase!="reward" or m.tier(1)!=1:
		check(false,"wave four checkpoint not available "+str([b.phase,m.tier(1)]))
		save_report()
		return
	var before=[b.food,m.trained.duplicate(true),m.training_receipts.duplicate(true),m.chosen_routes.duplicate(),b.candidates.duplicate(),m.left.duplicate(),b.plots.duplicate(),b.commands_left]
	check(skip(m),"skip wave-four supply")
	var q=m.quote(1)
	check(m.train(q) and m.tier(1)==2 and before[0]-b.food==4,"II charged after saved boundary")
	# Reduce the live objective only after the real saved boundary. Put the only
	# remaining defender away from the route, then let an actual simulated enemy leak.
	b.hp=1
	for g in b.guardians.duplicate():
		if g.id!=1:check(m.recall(g.id),"release reserve")
	if m.unit(1).pad!=4:check(m.swap_guardian(1,4),"leave a weak finishing defense")
	wave(m)
	check(b.phase=="defeat" and m.paid==0,"actual wave loss, no payout")
	if b.phase=="defeat":
		check(m.retry_wave(),"formal checkpoint accepts")
		b=m.state.battle
		var after=[b.food,m.trained,m.training_receipts,m.chosen_routes,b.candidates,m.left,b.plots,b.commands_left]
		check(before==after and m.tier(1)==1 and b.id==b0id,"stage and grain roll back together")
		check(not m.train(q) and m.training_receipts.size()==1,"cannot replay old ticket after rollback")
		if b.phase=="reward":check(skip(m),"same offer can be resolved once after retry")
		var newq=m.quote(1)
		check(newq!=q and m.train(newq) and not m.train(newq) and m.tier(1)==2 and b.food==before[0]-4,"retry permits new II payment exactly once")
		traces.append({"id":"G017","seed":21017,"before":before,"after_retry":after.duplicate(true),"after_new_II":b.food,"ledger":m.training_receipts.duplicate(true)})
	print("T10 native checkpoint / tier retry: ",assertions," assertions; failures=",failures)
	save_report()
