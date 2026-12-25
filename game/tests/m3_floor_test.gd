extends "res://tests/rework_play.gd"
## Isolated, actual campaign model queue contract. Does not assert normal-economy victories.
const S=preload("res://tests/m3_session.gd")
const P=preload("res://tests/m32_session.gd")
const FloorRules=preload("res://tests/m3_wave_floor.gd")
const PBuilder=preload("res://tests/m32_waves.gd")
const FLAGS={"density":true,"food":true,"escort":true,"hunt":true,"fx":true,"ui":true}
const SAMPLES=["S0","S1","S2","S3","S3i"]
var wave_rows:Array=[]
var checks:=0
var stress_records:Array=[]
var controls:Array=[]
var models:=0
func ck(ok:bool,id:String)->void:
	checks+=1
	if not ok:failures.append(id)

func make(id:String,band:String,mix:String,scene:String,on:bool,pattern:String="standard"):
	var m=P.new() if id.begins_with("P") else S.new()
	m.session_configured=true
	m.m3_requested_wave_floor=on
	if not m.configure_t10(true,true,true,"replace",13402,false,FLAGS):ck(false,id+" config T10");return null
	var conf:bool=m.configure_m32(id,band,false,{},scene) if id.begins_with("P") else m.configure_m3(id,true,band,mix,pattern)
	if not conf:ck(false,id+" "+band+" "+scene+" configure "+m.last_error);return null
	var level_id:String=m.m3_level_id()
	for prev in m.campaign.predecessors(level_id):
		m.state.profile.cleared.append(prev);m.unlock_clear(prev)
	Growth.install(m,"C",m.state.profile.cleared.size());m.state.settings.tutorial=false
	if not m.start_mission(false,level_id) or not m.m1_active():ck(false,id+" start "+m.last_error);return null
	models+=1
	return m

func payload(rows:Array,ignore_add:bool)->Array:
	var out:Array=[]
	for r:Dictionary in rows:
		if ignore_add and r.get("m3_floor_added",false):continue
		var rr:=r.duplicate(true);rr.erase("at_tick");out.append(JSON.stringify(rr))
	out.sort();return out

func equals_original(auth:Array,old:Array)->bool:
	return auth.filter(func(r):return not r.get("m3_floor_added",false))==old

func overlap(rows:Array,paths:Array)->int:
	var seen={};var collision:=0
	for r:Dictionary in rows:
		# Ambushes enter midroute at a fixed station, not through the lane mouth.
		if r.has("ambush_progress"):continue
		var lane:=int(r.lane)
		if lane<0 or lane>=paths.size() or paths[lane].is_empty():return -1
		var key:=str([paths[lane][0],int(r.at_tick)])
		if seen.has(key):collision+=1
		seen[key]=true
	return collision

func stage_snapshot(m)->Dictionary:
	return m.state.battle.balance_level

func essential(id:String,m,old)->void:
	var n:Dictionary=stage_snapshot(m);var o:Dictionary=stage_snapshot(old)
	for key in ["goal","mechanics","counterraid","frontline_outpost","recipe","granary_hp","initial_food"]:
		ck(n.get(key)==o.get(key),id+" keep "+key)
	var b:Dictionary=m.state.battle
	match id:
		"P06":ck(b.has("sluice_auto") and m.Sluice.valid_level(n,m.campaign.layout.paths),"P06 real sluice")
		"P08":ck(n.mechanics.get("orders")=={"leafy":2,"daikon":1},"P08 orders")
		"P10":ck(b.goal.hp==[6,6] and n.goal=="dual","P10 two independent end points")
		"P11":ck(n.mechanics.get("escort",{}).get("stops",[]).size()==7,"P11 seven escort stations")
		"P12":ck(n.mechanics.get("boss",{}).get("id","")=="lantern_warden","P12 actual boss")

func examine(id:String,band:String,mix:String="base",scene:String="B2",active:bool=true,pattern:String="standard")->void:
	var old=make(id,band,mix,scene,false,pattern);var m=make(id,band,mix,scene,true,pattern)
	var label:="%s/%s/%s/%s/%s"%[id,scene,band,mix,pattern]
	if m==null or old==null:return
	var st:Dictionary=stage_snapshot(m);var so:Dictionary=stage_snapshot(old)
	essential(id,m,old)
	ck(st.waves.size()==so.waves.size(),label+" same number of waves")
	if st.waves.size()!=so.waves.size():return
	var actual_boss_total:=0
	for wi in st.waves.size():
		m.state.battle.wave=wi;old.state.battle.wave=wi
		var orig:Array=so.waves[wi].spawns;var authored:Array=st.waves[wi].spawns
		var ctx:="%s/W%d"%[label,wi+1]
		var raid:bool=id=="P04" and wi==int(st.counterraid.wave)-1
		var reserve:=0
		if raid:
			for side in ["north","south"]:
				var qn:=0
				for r:Dictionary in orig:
					if r.get("counterraid_group","")==side:qn+=1
				reserve=maxi(reserve,qn)
		var count:=authored.size()-orig.size()
		ck(equals_original(authored,orig),ctx+" original authored actors, payloads, lanes, times and order")
		var eligible={}
		for r:Dictionary in orig:
			if not r.has("ambush_progress"):eligible[int(r.lane)]=true
		for r:Dictionary in authored:
			if not r.get("m3_floor_added",false):continue
			ck(r.enemy in ["slime","shell_slime","armadillo"] and eligible.has(int(r.lane)) and not r.get("boss",false) and not r.get("elite",false) and not r.has("counterraid_group") and not r.has("ambush_progress") and not r.has("throw_damage"),ctx+" added ordinary at live mouth")
		if active:ck(count==maxi(0,15+reserve-orig.size()),ctx+" only fill missing ordinary count")
		else:ck(authored==orig,ctx+" opt-out authored byte-equivalent")
		var full:Array=m.wave_queue()
		if id=="P12":
			var boss_rows:=full.filter(func(r):return r.get("boss",false))
			var old_boss:Array=old.wave_queue().filter(func(r):return r.get("boss",false))
			ck(payload(boss_rows,false)==payload(old_boss,false),ctx+" boss IDs, quantities and actual wave match original")
			actual_boss_total+=boss_rows.size()
		for side in (["","north","south"] if raid else [""]):
			if raid:m.state.battle.counterraid_choice=side;old.state.battle.counterraid_choice=side
			var current:Array=m.wave_queue();var oldq:Array=old.wave_queue()
			var collide:=overlap(current,m.campaign.layout.paths)
			ck(not current.is_empty() and collide>=0,ctx+" real physical entrance")
			ck(payload(current,true)==payload(oldq,false),ctx+" original actual queue payloads "+side)
			if active:
				ck(current.size()>=15,ctx+" actual minimum "+side)
				# Existing S waves with no additions retain their historic time sequence, even when crowded.
				if count>0 or id.begins_with("P"):ck(collide==0,ctx+" no same-mouth same-tick "+side)
				if count==0:ck(current==oldq,ctx+" sufficient actual wave unchanged "+side)
			else:ck(current==oldq,ctx+" historic opt-out actual unchanged "+side)
			if raid and side!="":
				var removed_group:=full.filter(func(r):return r.get("counterraid_group","")==side)
				var expected:=full.filter(func(r):return r.get("counterraid_group","")!=side)
				ck(removed_group.size()==2 and current==expected and current.size()==full.size()-2,ctx+" destroys only named nest reinforcements and does not secretly refill "+side)
			wave_rows.append({"id":id,"scenery":scene,"band":band,"mix":mix,"pattern":pattern,"wave":wi+1,"nest":side,"floor_active":active,"before":oldq.size(),"actual":current.size(),"queue_sha256":JSON.stringify(current).sha256_text(),"old_queue_sha256":JSON.stringify(oldq).sha256_text(),"revision":m.campaign.layout.revision,"floor_effective":bool(m.campaign.wave_floor),"added":count,"same_mouth_same_tick":collide,"tail":current[-1].at_tick if not current.is_empty() else -1})
		if raid:m.state.battle.counterraid_choice="";old.state.battle.counterraid_choice=""

	if id=="P12":ck(actual_boss_total==1,label+" exactly one boss across all waves")

func high()->void:
	for n in [57,81,101]:
		var m=make("P02","N","base","B2",true)
		if m==null:return
		var st:Dictionary=stage_snapshot(m).duplicate(true);var rows:Array=[]
		for i in n:rows.append({"enemy":"slime","lane":0,"at_tick":i*16})
		st.waves=[{"name":"isolated stress","spawns":rows.duplicate(true)}]
		var spec:={"N":[n],"quota":[[n]]}
		var good:=PBuilder.apply(st,"P02","N",spec,true)
		ck(good.error=="","stress real P wave compiler "+str(n)+": "+str(good.error))
		if good.error!="":continue
		var result:=FloorRules.apply(st,m.campaign.layout.paths)
		ck(result.error=="" and st.waves[0].spawns==rows,"stress lower-bound rule leaves every row untouched "+str(n))
		# Fresh session; change wave fixture, not population after wave_queue. The actual model still schedules it.
		var injected:Dictionary=stage_snapshot(m).duplicate(true)
		injected.waves.append(st.waves[0].duplicate(true))
		m.state.battle.balance_level=injected;m.state.battle.wave=injected.waves.size()-1
		var q:Array=m.wave_queue()
		ck(q.size()==n and payload(q,false)==payload(rows,false) and overlap(q,m.campaign.layout.paths)==0,"no upper clamp, real queue "+str(n))
		var old_stage:Dictionary=st.duplicate(true)
		var legacy:=PBuilder.apply(old_stage,"P02","N",spec,false)
		ck(not str(legacy.error).is_empty(),"historic P compiler still enforces former baseline "+str(n))
		var ss=make("S1","N","base","B2",true)
		if ss==null:return
		var sl:Dictionary=stage_snapshot(ss).duplicate(true)
		sl.waves[1].spawns=rows.duplicate(true)
		var cert:String=ss.campaign.check_wave_overlay(sl)
		ck(cert=="","S native catalog validator accepts "+str(n)+": "+cert)
		ss.state.battle.balance_level=sl;ss.state.battle.wave=1
		var sq:Array=ss.wave_queue()
		ck(sq.size()==n and payload(sq,false)==payload(rows,false),"S native queue has no former cap "+str(n))
		stress_records.append({"fixture":true,"floor_only_not_a_natural_wave":true,"requested":n,"P_compiler":good.error,"P_actual":q.size(),"S_validator":cert,"S_actual":sq.size(),"legacy_rejection":legacy.error})

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" or "--test-user" not in args or "--preview" not in args or "--rework" not in args or args.is_empty():quit(2);return
	var base:=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not p.is_absolute_path() or p.get_file().to_upper()!=k or not DirAccess.dir_exists_absolute(p) or not p.get_base_dir().get_file().begins_with("s5_m3_floor_test_") or p.get_base_dir().get_base_dir().nocasecmp_to(workspace_tmp())!=0:quit(2);return
		if base=="" :base=p.get_base_dir()
		elif p.get_base_dir()!=base:quit(2);return
	var out:=str(args[0]).replace("\\","/").simplify_path()
	if out.get_file()!="m3_floor_test.json" or not out.to_lower().begins_with(workspace_tmp().to_lower()+"/checks/"):quit(2);return
	var part:=""
	for a in args:
		if a.begins_with("--floor-part="):part=a.get_slice("=",1)
	match part:
		"s":
			for id in SAMPLES:
				for band in ["L","N","H"]:examine(id,band)
				for mix in ["shell","chestnut","mixed"]:examine(id,"N",mix)
			for pat in ["alternate","simultaneous"]:examine("S2","N","base","B2",true,pat)
		"p":
			for i in range(1,13):
				for band in ["L","N","H"]:examine("P%02d"%i,band)
		"control":
			for i in range(1,13):
				for band in ["L","N","H"]:examine("P%02d"%i,band,"base","B1",false)
			for id in ["TN","TS","TW"]:examine(id,"L","base","B2",false)
		"stress":high()
		_:quit(2);return
	var f:=FileAccess.open(out,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"scope":"Native models and actual wave_queue; selected wave index fixture, not a full battle or natural-economy win. High counts are isolated stress.","part":part,"models":models,"assertions":checks,"rows":wave_rows,"stress":stress_records,"failures":failures}));f.close()
	print("M3 wave floor ",part," ",wave_rows.size()," actual queue comparisons ",checks," assertions; errors: ",failures)
	quit(0 if failures.is_empty() else 1)
