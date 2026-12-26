extends RefCounted
const Trial=preload("res://tests/m32_session.gd")
const Cad=preload("res://tests/m32_spawn_cadence.gd")
static func scene_()->String:
	return "B2" if "--scenery=B2" in OS.get_cmdline_user_args() else "B1"
const FLAGS={"density":true,"food":true,"escort":true,"hunt":true,"fx":true,"ui":true}
static func source_copy(rows:Array)->Array:
	var out:Array=[]
	for r:Dictionary in rows:
		var v:=r.duplicate(true);v.erase("at_tick");out.append(JSON.stringify(v))
	out.sort();return out
static func run(t)->Dictionary:
	var all:Array=[];var rejected:Array=[];var hard:Array=[];var planned_constraints:Array=[]
	for i in range(1,13):
		var sample:="P%02d"%i
		for band in ["L","N","H"]:
			var m=Trial.new();m.session_configured=true
			if not m.configure_t10(true,true,true,"replace",13402,false,FLAGS) or not m.configure_m32(sample,band,false,{},scene_()):
				rejected.append([sample,band,"configure",m.last_error]);continue
			var id:String=m.m3_level_id()
			for p in m.campaign.predecessors(id):m.state.profile.cleared.append(p);m.unlock_clear(p)
			t.Growth.install(m,"C",m.state.profile.cleared.size());m.state.settings.tutorial=false
			if not m.start_mission(false,id) or not m.m1_active():
				rejected.append([sample,band,"start",m.last_error]);continue
			var b:Dictionary=m.state.battle;var paths:Array=m.campaign.layout.paths
			for wi in b.balance_level.waves.size():
				b.wave=wi
				m.m32_old_timing=true;var old:Array=m.wave_queue();m.m32_old_timing=false
				var rows:Array=m.wave_queue();var fail:Array=[];var seen:Dictionary={};var same:=0;var simultaneous:=0;var ticks:Dictionary={}
				if old.is_empty() or rows.is_empty():hard.append([sample,band,wi+1,"empty"]);continue
				if source_copy(rows)!=source_copy(old):fail.append("composition")
				if rows[-1].at_tick>old[-1].at_tick:fail.append("tail")
				for row:Dictionary in rows:
					if row.has("ambush_progress"):continue
					var gate:=Cad.physical(paths,row.lane)
					var key:=str([gate,row.at_tick]);var token:String=str(row.at_tick)
					if seen.has(key):same+=int(seen[key])
					seen[key]=int(seen.get(key,0))+1
					if ticks.has(token) and ticks[token]!=gate:simultaneous+=1
					ticks[token]=gate
				if same>0:fail.append("same_gate_spawn")
				if m.campaign.wave_floor and rows.size()<15:fail.append("floor")
				if not m.m32_last_plan.get("constraints",[]).is_empty():planned_constraints.append([sample,band,wi+1,m.m32_last_plan.constraints])
				if not fail.is_empty():hard.append([sample,band,wi+1,fail])
				all.append({"sample":sample,"band":band,"wave":wi+1,"n":rows.size(),"wave_floor_active":bool(m.campaign.wave_floor),"scenery":scene_(),"revision":m.campaign.layout.revision,"queue_sha256":JSON.stringify(rows).sha256_text(),"old_queue_sha256":JSON.stringify(old).sha256_text(),"old_tail":old[-1].at_tick,"tail":rows[-1].at_tick,"same_gate":same,"simultaneous_gates":simultaneous,"issues":fail})
	return {"scope":"structural actual wave_queue preview, injected wave index and untouched resources; not playthrough","rows":all,"config_rejected":rejected,"hard_errors":hard,"compressed_windows":planned_constraints}



# Only for windows already flagged in the structural pass. Starts with a single
# legally recruited defender as far from the first entrance as possible. The
# selected wave index is injected; this proves enemy overlap, not campaign balance.
static func real_front(t)->Dictionary:
	var cases:=[]
	for band in ["L","N","H"]:
		for i in ([2,3,4,5] if band=="L" else [0,2,3,4,5]):cases.append(["P05",band,i])
		for i in [0,3]:cases.append(["P11",band,i])
	cases.append(["P09","H",0])
	var reports:Array=[];var errors:Array=[]
	for arm in cases:
		for old in [true,false]:
			var m=Trial.new();m.session_configured=true
			var sample:String=arm[0];var band:String=arm[1];var wi:int=arm[2]
			if not m.configure_t10(true,true,true,"replace",13402,false,FLAGS) or not m.configure_m32(sample,band,old,{},scene_()):
				errors.append([arm,old,"configure",m.last_error]);continue
			var id:String=m.m3_level_id()
			for p in m.campaign.predecessors(id):m.state.profile.cleared.append(p);m.unlock_clear(p)
			t.Growth.install(m,"C",m.state.profile.cleared.size());m.state.settings.tutorial=false
			if not m.start_mission(false,id):errors.append([arm,old,"start"]);continue
			var b:Dictionary=m.state.battle;b.wave=wi
			var origin:Vector2=m.enemy_position({"lane":0,"distance":0.0})
			var best:=-1;var max_d:=-1.0
			for j in m.m1_layout().pad_to_cell.size():
				if m.placement_error("bigmouth",j)!="":continue
				var dist:float=origin.distance_squared_to(m.pad_position(j))
				if dist>max_d:max_d=dist;best=j
			if best<0 or not m.place("bigmouth",best) or not m.start_wave():
				errors.append([arm,old,"place/start",m.last_error]);continue
			var rec=preload("res://tests/m32_timing_recorder.gd").new()
			var bound:int=int(m.wave_queue()[-1].at_tick)+90
			for step in mini(1000,bound):
				if b.phase!="battle":break
				var stamp:int=b.tick;rec.before(m);m.tick();rec.after(m,b,wi,stamp)
			var w:Dictionary=rec.collected().get(wi,{})
			if w.is_empty():errors.append([arm,old,"missing"]);continue
			# The initial 21 problematic cases are a fixed regression suite even
			# if a corrected queue now passes. Certify the original affected mouth.
			var proof:Array=[]
			if not old:
				var authored:Array=b.balance_level.waves[wi].spawns
				var info:Dictionary=m.m32_last_plan.duplicate()
				info.constraints=[{"gate":Cad.physical(m.campaign.layout.paths,0),"from":0,"to":authored[-1].at_tick}]
				proof=Cad.certificate(m,authored,m.campaign.layout.paths,info)
			reports.append({"sample":sample,"band":band,"wave":wi+1,"old":old,"peak":w.peak,
				"spawns":w.spawn.size(),"scenery":scene_(),"wave_floor_active":bool(m.campaign.wave_floor),"revision":m.campaign.layout.revision,"queue_sha256":JSON.stringify(w.resolved_queue).sha256_text(),"same_mouth":w.same_mouth,"unforced_pairs":w.severe_pairs.size(),
				"unforced_frames":w.overlap_frames,"controlled_frames":w.external_frames,"p10":w.gap_p10,
				"queue":w.resolved_queue,"details":w.severe_pairs,"certificate":proof})
	return {"scope":"selected-wave pressure fixture, injected wave index, genuine ordinary enemies/skills and one legal distant guard; not a normal win","cases":reports,"errors":errors}
