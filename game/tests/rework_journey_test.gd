extends "res://tests/s7_campaign_curve_audit.gd"
## Production policy driver + the exact session adapter used by the opt-in launcher.
const Session=preload("res://tests/rework_trial_session.gd")
var last_session

func build_model(id:String,profile:String):
	var m=Session.new()
	if not m.enable_trial_session():return null
	var pred:Array=m.campaign.predecessors(id)
	m.state.profile=history_profile(m,id)
	growth_receipt=Profiles.install(m,profile,pred.size(),["talents","partners"] if pred.size()<2 else [])
	source_sha=FileAccess.get_sha256(m.campaign.entries[id].path)
	if not m.start_mission(false,id) or not m.active():return null
	last_session=m
	return m

func upgrade(m:RefCounted)->String:
	var b=m.state.battle
	if m.current_route_options().size()>0:return b.candidates[0]
	return super.upgrade(m)

func collect_run(m,all_boxes:bool)->Dictionary:
	var b=m.state.battle
	m.farm(0)
	for pos in [10,3]:
		check(m.place("longneck",pos),"legal G017 natural ranger placement")
	if all_boxes:
		m.farm(1);m.farm(2)
	var rows=[]
	for wave in m.level().waves.size():
		if b.phase!="prep" or not m.start_wave():break
		var first="box" if wave==0 else "hay" if wave in [1,3] else "vault"
		var attempted=false
		if m.left[first]>0 and (all_boxes or wave==0):
			attempted=m.command_box(b.id,b.wave,first)
		var switched=false
		for t in 4800:
			if b.phase!="battle":break
			if all_boxes and not switched and wave in [0,3] and m.left[first]<=0 and m.left.vault>0:
				switched=m.command_box(b.id,b.wave,"vault")
			m.tick()
		rows.append([b.phase,b.hp,m.left.duplicate(),attempted,switched])
		for k in 8:
			if b.phase!="reward":break
			var source=b.reward_queue[0].source
			if not m.choose_upgrade("skip",source) and not m.choose_upgrade(b.candidates[0],source):break
		if all_boxes and b.phase=="prep" and wave<3:
			check(m.swap_guardian(b.guardians[1].id,[4,7,4][wave]),"move for second treasure "+str(wave))
			if wave==1:
				m.farm(1);m.farm(2)
				check(m.place("longneck",9),"recruit for 3rd site")
			elif wave==2:check(m.swap_guardian(b.guardians[2].id,11),"return to second site")
	m.settle_trial()
	return {"end":b.phase,"paid":m.paid,"total":m.session_coins(),"collected":m.claimed.duplicate(),"waves":rows}

func run()->void:
	var a=OS.get_cmdline_user_args()
	if not ("--test-user" in a and "--preview" in a and "--rework" in a):
		quit(2);return
	var cases=[]
	for id in ["G003","G015","G037","G100"]:
		var row=audit(id,"C",0)
		check(row.get("error","")=="",id+" valid play trajectory: "+str(row.get("error","")))
		check(row.get("phase","") in ["victory","defeat"],id+" legitimate outcome")
		var m=last_session
		if m!=null:
			row["routes"]=m.chosen_routes.duplicate()
			row["treasures"]=m.points.size()
			row["route_events"]=m.route_totals.duplicate(true)
			row["capacity"]=m.capacity()
		cases.append(row)
	var collect=[]
	var x=build_model("G017","C")
	if x:
		collect.append(collect_run(x,false))
		if collect[0].end=="victory":
			check(x.restart_campaign(),"real restart same session")
			collect.append(collect_run(x,true))
		if collect.size()==2 and collect[1].end=="victory":
			check(x.restart_campaign(),"second replay")
			collect.append(collect_run(x,false))
		check(collect.size()==3 and collect[0].paid==10 and collect[1].paid==50 and collect[2].paid==0,"first 10, supplemental 50, no duplicate")
		check(x.session_coins()==60,"joint session total 60")
		var gold:int=x.session_coins()
		check(x.start_mission(false,"G018") and x.active() and x.rework_level=="G018" and x.session_coins()==gold and x.paid==0,"next G018 keeps only ledger")
	else:check(false,"construct G017 runtime")
	var f=FileAccess.open(a[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"failures":failures,"assertions":assertions,"representatives":cases,"ledger_replays":collect},"\t"))
	f.close()
	quit(0 if failures.is_empty() else 1)

