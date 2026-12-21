extends "res://tests/s7_campaign_curve_escort_station.gd"
## Native combat, fixed-seed legal profile, counted only committed wave ticks.
const CatalogR2=preload("res://tests/t10_wave_overlay.gd")
const SessionR2=preload("res://tests/rework_trial_session.gd")
var layout := {}
var outcomes := []
var draft_log := []
var r2_arm := true

func build_model(id:String,profile:String):
	var m=SessionR2.new()
	if not m.enable_trial_session() or not m.configure_t10(true,true,false,"replace",13402):return null
	m.campaign.r2_density=r2_arm
	m.campaign.r2_escort_map=r2_arm
	m.t10_r2_food=false # Keep supply fixed in both arms; the separate economic audit enables it.
	var pred:Array=m.campaign.predecessors(id)
	if not prepared.has(id+profile):
		m.state.profile=history_profile(m,id)
		var receipt:Dictionary=Profiles.install(m,profile,pred.size(),["talents","partners"] if pred.size()<2 else [])
		prepared[id+profile]={"profile":m.state.profile.duplicate(true),"receipt":receipt}
	else:m.state.profile=prepared[id+profile].profile.duplicate(true)
	growth_receipt=prepared[id+profile].receipt
	source_sha=FileAccess.get_sha256(m.campaign.entries[id].path)
	if not m.start_mission(false,id):return null
	cur=m
	return m

func upgrade(m:RefCounted)->String:
	var options:Array=m.current_route_options()
	if not options.is_empty():
		draft_log.append([m.state.battle.wave,options[0]])
		return options[0]
	return super.upgrade(m)

func scan(c:RefCounted,id:String)->void:
	var original:Dictionary=c.shipped_level(id)
	var immutable:=JSON.stringify(original)
	for triplet in [[false,false,false],[true,false,false],[false,true,true],[true,true,false],[true,false,true],[true,true,true]]:
		c.wave_trial=triplet[0];c.r2_density=triplet[1];c.r2_escort_map=triplet[2]
		c.pressure="replace" if triplet[0] else "base"
		var l:Dictionary=c.level(id)
		var issue:String=c.validate(l)
		check(issue.is_empty(),"%s %s: %s" % [id,triplet,issue])
		check(immutable==JSON.stringify(original),id+" original level graph unchanged")
		if triplet==[false,false,false]:check(l==original,id+" original off")
		if id not in CatalogR2.IDS:
			check(l==original,id+" tutorial/non-representative unchanged")
			continue
		var count:=0
		for wave in l.waves:
			for s in wave.spawns:
				if s.get("boss",false):count+=1
			if triplet[1]:check(wave.spawns.size()>=8,id+" no undersized wave")
		check(count==int(original.get("mechanics",{}).has("boss")),id+" exactly original boss count")
		if triplet!=[true,true,true]:continue
		var levels:Array=[]
		for w in l.waves:
			var species:={};var times:=[];var intervals:=[];var lanes:={};var ambushes:=[]
			for s in w.spawns:
				species[s.enemy]=int(species.get(s.enemy,0))+1
				lanes[str(s.lane)]=int(lanes.get(str(s.lane),0))+1
				if not times.is_empty():intervals.append(int(s.at_tick)-int(times[-1]))
				times.append(s.at_tick)
				if s.has("ambush_progress"):ambushes.append([s.enemy,s.at_tick,s.ambush_progress])
			levels.append({"wave":w.wave,"name":w.name,"count":w.spawns.size(),"species":species,"lanes":lanes,
				"spawn_ticks":times,"interval_ticks":intervals,"ambushes":ambushes})
		layout[id]={"source_sha":FileAccess.get_sha256(c.entries[id].path),"queues":levels}
		if id=="G201":
			var paths:Array=l.recipe.variants[0].paths
			var e:Dictionary=l.mechanics.escort
			check(paths.size()==2 and c.Routes.expand(paths[0]).size()-1>=25,"G201 long escort road, actual independent entrance")
			check(l.recipe.pad_cells.size()>=12 and e.stops.size()==7,"G201 distinct staging and seven stops")
			check(levels[4].lanes.size()==2 and levels[6].lanes.size()==2,"late fork is genuinely used")
			layout[id].stops=e.stops
			layout[id].map={"paths":paths,"pads":l.recipe.pad_cells,"cart_speed":e.speed,"hp":e.hp}

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" not in args or "--rework" not in args:quit(2);return
	var c:=CatalogR2.new()
	for id in ["G001","G002","G003","G004"]+CatalogR2.IDS:scan(c,id)
	var ids:Array=CatalogR2.IDS
	for arg in args:
		if arg.begins_with("--ids="):ids=Array(arg.trim_prefix("--ids=").split(",",false))
	for id in ids:
		for arm in (["old","new","respond"] if id=="G201" else ["new"]):
			r2_arm=arm!="old"
			draft_log=[]
			var row:=audit(id,"C",1 if arm=="respond" else 0)
			row["arm"]=arm;row["draft"]=draft_log.duplicate(true)
			outcomes.append(row)
			check(row.get("error","").is_empty() and row.get("phase","") in ["victory","defeat"],"%s/%s natural terminal: %s"%[id,arm,row.get("error","")])
			print("R2 wave ",id,"/",arm," ",row.get("phase","invalid")," cart/goal ",row.get("goal_hp",[])," ",row.get("combat_ticks",0))
		prepared.clear()
		_save(args[0],false)
	_save(args[0],true)
	quit(0 if failures.is_empty() else 1)

func _save(path:String,done:bool)->void:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify({"done":done,"assertions":assertions,"failures":failures,"tick_seconds":0.05,
		"scope":"7 isolated levels only; simulated controller, natural legal first card, no manual play; response arm uses public ambush + legal move and whistle; not full-line balance",
		"layouts":layout,"battles":outcomes},"\t"))
