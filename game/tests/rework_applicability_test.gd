extends "res://tests/s5_campaign_test.gd"
## Exhaustive opening/geometry compatibility, not a battle/difficulty/playability run.
## Natural recruit gates from preceding clears; no purchase of attack/radius talents.
const Lab=preload("res://tests/rework_campaign_model.gd")

func run()->void:
	var args=OS.get_cmdline_user_args()
	if "--test-user" not in args:quit(2);return
	var m=Lab.new()
	var rows=[]
	var off=[]
	var low=[]
	for n in range(1,301):
		var id="G%03d"%n
		profile_for(m,id)
		if not m.start_mission(false,id) or not m.configure_rework(true,{},true,false):
			check(false,id+" entry or explicit binding refused")
			continue
		var b=m.state.battle
		var ranged=m.RouteUpgrades.RANGED.filter(func(a):return m.can_recruit(a))
		var all=m.data.guardians.map(func(s):return s.id).filter(func(a):return m.can_recruit(a))
		var sites=[]
		var open=m.hunt_active()
		for key in m.points:
			var pads=[]
			var firing_types={}
			for i in m.map_data().pads.size():
				if m.GrainPads.blocked(b,i):continue
				for actor in ranged:
					if m.covers({"hp":1,"actor":actor,"pad":i},key):
						if i not in pads:pads.append(i)
						firing_types[actor]=true
			check(not pads.is_empty(),id+"/"+key+" reachable from naturally unlocked ordinary ranged pad")
			if pads.size()<2:low.append(id+"/"+key)
			var p:Vector2=m.points[key]
			sites.append({"id":key,"xy":[p.x,p.y],"unlocked_pads":pads,"ranged":firing_types.keys()})
		if not open:off.append(id)
		var cap=m.capacity()
		check(cap==(1 if n<100 else (2 if n<200 else 3)),id+" trial direction cap")
		check(open==(not m.points.is_empty()) and m.chosen_routes.is_empty() and m.trained.is_empty() and m.training_receipts.is_empty(),id+" clean opening")
		var waves=m.level().waves.size()
		var farm_opps=[]
		for i in b.plots.size():
			var stage=int(b.plots[i])
			var crop_id=b.plot_crops[i]
			var to_mature=int(m.crop(crop_id).main_waves)-maxi(0,stage)
			farm_opps.append({"crop":crop_id,"planted":stage>=0,"interwave_maturity_possible":to_mature<waves})
		var exceptions=[]
		if id in ["G001","G002"]:exceptions.append("retain introductory reward sequence")
		if not open:exceptions.append("no natural ranged recruit" if ranged.is_empty() else "insufficient clear space for three sites")
		if waves-1<cap:exceptions.append("fewer intermissions than capacity")
		rows.append({"id":id,"revision":m.level().get("content_revision",0),"goal":b.goal.kind,
			"mechanics":b.get("mechanics",{}).keys(),"outpost":b.has("outpost"),"auto_gate":b.has("sluice_auto"),
			"counterraid":b.has("counterraid_choice"),"wave_count":waves,"route_capacity":cap,
			"max_route_selections":0 if id in ["G001","G002"] else mini(cap,waves-1),
			"opening_grain":b.food,"crops":farm_opps,"unlocked_guards":all,"treasures":sites,
			"exceptions":exceptions,"combat_status":"not played by this audit"})
	check(rows.size()==300,"all authored stages opened")
	var f=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"stages":rows,"treasure_disabled":off,"sites_with_one_free_pad":low,
		"scope":"real entry, first preparation, geometrically reachable; no waves fought, no growth purchases, no persistent file, no balance claim"},"\t"))
	f.close()
	quit(int(not failures.is_empty()))
