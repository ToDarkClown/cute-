extends "res://tests/s7_g292_rhythm_probe.gd"
# Compare alternative branch layouts using the production model and LEGAL prices / farm.
# Draft bytes can borrow ONLY the currently allow-listed revision for in-memory testing.
# Official mode never injects a level or sets sluice_auto. No save / load / legacy checks.
var trial_dir := ""
var mode := "official"
var sigs:Dictionary = {}

func make(id:String,growth:String="",use_draft:bool=true):
	var m=Model.new()
	var pred:Array=m.campaign.predecessors(id)
	m.state.profile.cleared.assign(pred)
	m.install_campaign_recruits(m.state.profile)
	if not growth.is_empty():
		var info:Dictionary=Growth.install(m,growth,pred.size(),[])
		growth_info[id+"/"+growth]={"spent":info.spent,"ranks":info.ranks,"budget":info.budget,"opening":info.opening}
	var live:Dictionary=m.campaign.base_level(id)
	if live.is_empty():ck(false,id+" current source absent");return null
	if use_draft and mode!="official":
		var edited:Dictionary=m.normalize(draft[id].duplicate(true))
		ck(edited["id"]==id and int(edited.content_revision)==int(live.content_revision)+1,id+" draft is direct revision successor")
		edited.content_revision=live.content_revision
		m.campaign.cached_levels[id]=edited
	if not m.start_mission(false,id):ck(false,id+" could not enter: "+m.last_error);return null
	var b:Dictionary=m.state.battle
	ck(Gate.automatic(b) and Gate.valid_level(b.balance_level,b.balance_level.recipe.variants[0].paths),id+" real gate recognized, validated and installed at entry")
	return m

func stage(id:String,growth:String,scratch:bool):
	return make(id,growth,scratch)

func set_wave(m,b:Dictionary,wi:int)->void:
	b.wave=wi;b.grown_waves=[]
	for j in wi:b.grown_waves.append(j)
	var pads:Array=range(b.route.pads.size())
	pads.sort_custom(func(i,j):return m.pad_position(i).x>m.pad_position(j).x)
	# Do not consume arbitrary grain on locked exits. Use the last available legal station.
	for i in pads:
		if m.place("bigmouth",i):break
	m._remember_wave_start()


func travel(id:String, wi:int, use_draft:bool)->Dictionary:
	var m=make(id,"",use_draft)
	if m==null:return {}
	var b:Dictionary=m.state.battle
	set_wave(m,b,wi)
	if not m.start_wave():ck(false,id+" cannot start traffic wave");return {}
	var schedule:Dictionary=Gate.schedule(b)
	var switch_tick:int=schedule.switch_tick
	var carry:={};var seen:={};var after_ticks:=0;var wrong:=0;var origins:=[0,0]
	var visits:=[[0,0],[0,0]];var motion:=0.;var ledger:Array=[]
	for i in 1600:
		if b.phase!="battle":break
		var open:int=Gate.destination(b);m.tick()
		for e in b.enemies:
			var p:Vector2=m.enemy_position(e);var lane:int=e.lane
			if not seen.has(e.id):
				seen[e.id]=true;origins[lane%2]+=1
			if e.sluice_committed:
				if carry.has(e.id) and not carry[e.id][1]:
					var cross:int=int(b.tick)-1
					visits[0 if cross<switch_tick else 1][lane%2]+=1
					ledger.append([int(e.id),lane%2,floori(lane/2.0),cross])
					if floori(lane/2.0)!=open:wrong+=1
					motion=maxf(motion,p.distance_to(carry[e.id][0]))
				elif carry.has(e.id) and carry[e.id][1]:
					if lane!=carry[e.id][2]:wrong+=1
					if b.tick>switch_tick and floori(lane/2.0)==int(schedule.open):after_ticks+=1
			carry[e.id]=[p,e.sluice_committed,lane]
		if b.tick>=switch_tick+510:break
	ck(wrong==0 and motion>0 and motion<5.0,id+" no wrong branch, jump, or late teleport")
	ck(origins[0]>0 and origins[1]>0 and visits[0][0]+visits[0][1]>0 and visits[1][0]+visits[1][1]>0 and after_ticks>0,id+" both real origins and both real open branches seen; old traffic continues")
	return {"counts":visits,"origins":origins,"continued_pre_switch_steps":after_ticks,"largest_cross_step_px":motion,"wrong_or_jumped":wrong,"switch_tick":switch_tick,"wave":wi+1,"ledger":ledger}

func store_report(path:String)->void:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:
		push_error("cannot write evidence "+path);return
	f.store_string(JSON.stringify({"mode":mode,"scope":"new-game only, no old saves, no grant of active skills or grain, current project; draft borrows allow-listed revision solely to test geometry through normal installation", "checks":checks,"failures":failures,"cases":data,"growth":growth_info,"candidate_sha":sigs},"  "));f.close()

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args or args.size()<5:quit(2);return
	var ids:PackedStringArray=String(args[1]).split(",")
	trial_dir=String(args[2]);mode=String(args[3])
	if mode not in ["draft","official","traffic-pair","formations"]:quit(2);return
	for id in ids:
		var candpath:=trial_dir.path_join(id+"-candidate.json")
		if not FileAccess.file_exists(candpath):ck(false,id+" missing candidate/source witness");continue
		var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(candpath))
		if not raw is Dictionary:ck(false,id+" malformed candidate");continue
		draft[id]=raw
		sigs[id]=FileAccess.get_sha256(candpath)
		var m=make(id)
		if m==null:continue
		var b:Dictionary=m.state.battle
		var ref:Dictionary=m.normalize(raw)
		var checked_fields:=0
		for k in ref:
			if k=="content_revision" and mode!="official":continue
			ck(b.balance_level.get(k)==ref[k],id+" running input "+str(k))
			checked_fields+=1
		var report:={"candidate_source_sha":sigs[id],"checked_source_fields":checked_fields,"revision":b.balance_level.content_revision,"flights":[],"candidate":[],"baseline":[],"needs_review":[]}
		data[id]=report
		for wi in b.balance_level.sluice_waves.size():
			if b.balance_level.sluice_waves[wi].has("switch_tick"):
				var actual:=travel(id,wi,true)
				report.flights.append(actual)
				if mode!="official":
					var before:=travel(id,wi,false)
					report["baseline_flight"]=before
					ck(actual.switch_tick==before.switch_tick,id+" unchanged authored switch")
					for side in 2:
						for origin in 2:
							if before.counts[side][origin]>0:
								ck(actual.counts[side][origin]>0,id+" preserves live traffic in every previously occupied origin/bank bucket")

		ck(report.flights.size()==1,id+" real switched wave witnessed")
		if mode=="formations":
			for alt in [2,3]:
				report.baseline.append(run_match(id,alt,"C",false))
				report.candidate.append(run_match(id,alt,"C",true))
			print("ALT ",id," candidate=",report.candidate.map(func(x):return [x.phase,x.warehouse_hp,x.guard_losses])," baseline=",report.baseline.map(func(x):return [x.phase,x.warehouse_hp,x.guard_losses]))
			store_report(args[0]);continue
		if mode=="traffic-pair":
			store_report(args[0]);continue
		for style in [0,1]:
			if mode!="official":report.baseline.append(run_match(id,style,"C",false))
			report.candidate.append(run_match(id,style,"C",true))
		if not report.candidate.any(func(x):return x.get("phase")=="victory"):
			# Same budget, a different legal two-bank recruitment order. Never lend gold/HP.
			for style in [2,3]:
				report.candidate.append(run_match(id,style,"C",true))
				if report.candidate[-1].get("phase")=="victory":break
		ck(report.candidate.any(func(x):return x.get("phase")=="victory"),id+" legal two-bank normal-growth solution")
		if mode!="official":
			for n in 2:
				var old:Dictionary=report.baseline[n]
				var new:Dictionary=report.candidate[n]
				if old.get("phase")=="victory" and (new.get("phase")!="victory" or int(old.warehouse_hp)-int(new.warehouse_hp)>=4):
					report.needs_review.append("formation "+str(n)+": check difficulty rise")
				if new.get("phase")=="victory" and (old.get("phase")!="victory" or int(new.warehouse_hp)-int(old.warehouse_hp)>=4):
					report.needs_review.append("formation "+str(n)+": check difficulty drop")
		print("STAGE ",id," ",mode," candidate=",report.candidate.map(func(x):return [x.phase,x.warehouse_hp,x.guard_losses])," baseline=",report.baseline.map(func(x):return [x.phase,x.warehouse_hp,x.guard_losses])," flags=",report.needs_review)
		store_report(args[0])
	store_report(args[0])
	quit(0 if failures.is_empty() else 1)
