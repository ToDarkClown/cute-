extends "res://tests/m3_battle_matrix.gd"
const Trace=preload("res://tests/m32_timing_trace.gd")
var new_schedule:=false
var observed
func make(sample:String,free:bool,band:String,mix:String,pattern:String):
	var m=Trace.new();m.session_configured=true;m.m3_timing_enabled=new_schedule
	if not m.configure_t10(true,true,true,"replace",13402,false,FLAGS) or not m.configure_m3(sample,free,band,mix,pattern):return null
	var id:String=m.m3_level_id()
	for prior in m.campaign.predecessors(id):m.state.profile.cleared.append(prior);m.unlock_clear(prior)
	Growth.install(m,"C",m.state.profile.cleared.size());m.state.settings.tutorial=false
	if not m.start_mission(false,id) or not m.m1_active():return null
	observed=m;return m

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" or args.size()<4 or "--test-user" not in args or "--preview" not in args or "--rework" not in args:quit(2);return
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var path:=OS.get_environment(k).replace("\\","/").simplify_path()
		if not DirAccess.dir_exists_absolute(path) or path.get_file().to_upper()!=k or path.get_base_dir().get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not path.get_base_dir().get_file().begins_with("s5_m32_timing_test_"):quit(2);return
	var outfile:String=args[0].replace("\\","/").simplify_path()
	if outfile.get_file()!="m32_timing_test.json" or not outfile.to_lower().begins_with(workspace_tmp().to_lower()+"/checks/"):quit(2);return
	if "--p-matrix-only" in args or "--p-real-only" in args:
		var q=load("res://tests/m32_queue_matrix.gd")
		if q==null or not q.can_instantiate():quit(2);return
		if "--p-real-only" in args:
			var actual:Dictionary=q.real_front(self)
			var fx:=FileAccess.open(outfile,FileAccess.WRITE)
			if fx:fx.store_string(JSON.stringify({"actual_front":actual,"failures":failures,"actual_switches":args}));fx.close()
			print("M32 real tight-window fixtures ",actual.cases.size()," issues ",actual.errors)
			quit(0 if actual.errors.is_empty() else 1);return
		var matrix:Dictionary=q.run(self)
		var fo:=FileAccess.open(outfile,FileAccess.WRITE)
		if fo:fo.store_string(JSON.stringify({"p_matrix":matrix,"failures":failures,"actual_switches":args}));fo.close()
		print("M32 schedule matrix ",matrix.rows.size()," wave queues; ",matrix.hard_errors,"; rejected ",matrix.config_rejected)
		quit(0 if matrix.hard_errors.is_empty() and matrix.config_rejected.is_empty() else 1);return
	var receipts:Array=[];var exceptions:Array=[]
	for j in [["S3",true,"N","base",0,"standard","priority"],["S1",true,"N","mixed",0,"standard","priority"],["S2",true,"N","base",0,"simultaneous","priority"],["S3",true,"H","base",0,"standard","priority"],["S3i",true,"N","base",0,"standard","priority"]]:
		for arm in [false,true]:
			new_schedule=arm
			var result:=fight(j)
			if observed==null:quit(2);return
			var obs:Dictionary=observed.collected()
			var masked:Array=[]
			for k in obs:
				var w:Dictionary=obs[k]
				var a:Array=w.resolved_queue.duplicate(true);var b:Array=w.mapped_wave.duplicate(true)
				for rows:Array in [a,b]:
					for r:Dictionary in rows:r.erase("at_tick")
				var ka:Array=a.map(func(r):return JSON.stringify(r));ka.sort()
				var kb:Array=b.map(func(r):return JSON.stringify(r));kb.sort()
				verify(ka==kb and int(w.resolved_queue[-1].at_tick)<=int(w.mapped_wave[-1].at_tick),"identity/tail "+str([j[0],arm,k]))
				if arm:
					verify(w.same_mouth==0,"no simultaneous same-gate birth "+str([j[0],j[2],k,w.same_mouth]))
					if not w.severe_pairs.is_empty():exceptions.append([j[0],j[2],int(k)+1,w.severe_pairs.size()])
				masked.append([k,w.same_mouth,w.cross_mouth,w.severe_pairs.size(),w.peak,w.gap_p10])
			var source=preload("res://scripts/garden_guard/s5_campaign_catalog.gd").new()
			var r2=preload("res://tests/t10_wave_overlay.gd").new()
			r2.wave_trial=true;r2.pressure="replace";r2.r2_density=true;r2.r2_escort_map=true
			receipts.append({"sample":j[0],"band":j[2],"retimed":arm,"source":source.level(observed.m3_level_id()).waves.map(func(w):return w.spawns),"r2":r2.level(observed.m3_level_id()).waves.map(func(w):return w.spawns),"waves":obs,"result":result.phase,"total_ticks":result.total_ticks,"summary":masked})
			print("M32 TIMING ",j[0],"/",j[2]," ",arm," ",masked)
			observed=null;await process_frame
	# Independent H/W5 start: an earlier natural defeat cannot censor this gate.
	# Wave index is injected explicitly. Never counted as a natural win.
	for arm in [false,true]:
		new_schedule=arm
		var m=make("S3",true,"H","base","standard")
		if m==null:quit(2);return
		var b:Dictionary=m.state.battle
		b.wave=4
		var pad:=best_pad(m,"bigmouth",81)
		if pad<0 or not m.place("bigmouth",pad) or not m.start_wave():verify(false,"H W5 dedicated entry");quit(2);return
		for i in 230:
			if b.phase!="battle":break
			m.tick()
		var extracts:Dictionary=m.collected();var w:Dictionary=extracts[4]
		verify(w.spawn.size()==24 and (not arm or w.same_mouth==0),"H W5 dedicated full 24 real births")
		receipts.append({"sample":"S3","band":"H-W5-injected","retimed":arm,"fixture":"explicitly entered W5, normal single legal deployment, first 230 ticks only","waves":extracts})
		if arm and not w.severe_pairs.is_empty():exceptions.append(["S3","H-W5-injected",5,w.severe_pairs.size()])
		observed=null;await process_frame
	var f:=FileAccess.open(outfile,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"failures":failures,"seed":13402,"serious_overlap_exceptions":exceptions,"simulation":"real 20 Hz model with natural formation; no rendered frames in this file","arms":receipts,"actual_switches":args}));f.close()
	quit(0 if failures.is_empty() else 1)

