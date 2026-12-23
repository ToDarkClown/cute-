extends "res://tests/m32_mechanics_test.gd"
## Cross-scenery regression. Real isolated models and stable logical tiles.
## Not a screenshot, a visual collision check or a claim of natural victory.
const MAPS=preload("res://tests/m32_layout.gd")
var evidence:Array=[]

func model_(sample:String,version:String,book:Dictionary):
	var m=Trial.new()
	if not m.enable_trial_session() or not m.configure_t10(true,true,true,"replace",13402,false,FLAGS) or not m.configure_m32(sample,"N",false,book,version):
		verify(false,sample+"/"+version+" config: "+str(m.last_error));return null
	var id:String=m.m3_level_id()
	for prior in m.campaign.predecessors(id):m.state.profile.cleared.append(prior);m.unlock_clear(prior)
	Growth.install(m,"C",m.state.profile.cleared.size())
	m.state.settings.tutorial=false
	if not m.start_mission(false,id) or not m.m1_active():
		verify(false,sample+"/"+version+" start: "+str(m.last_error));return null
	return m

func sites(m)->Array:
	var lay:Dictionary=m.m1_layout()
	var report:Array=[]
	for key:String in lay.boxes:
		var target:Vector2=m.points[key]
		var can_fire:=false
		var best:=INF
		for tile:int in lay.pad_to_cell:
			if m.m1_cell_state(tile)!="free":continue
			var pad:int=lay.cell_to_pad[tile]
			var d:float=m.pad_position(pad).distance_to(target)
			best=minf(best,d)
			for actor in ["longneck","mushroom","deepseek","claude"]:
				if not m.can_recruit(actor) or actor not in m.state.profile.unlocked or not m.placement_error(actor,pad).is_empty():continue
				# Baseline physical radius only (no invented talent/highground bonus).
				if float(m.stats(actor).radius)>=d:can_fire=true;break
			if can_fire:break
		report.append({"id":key,"tile":lay.boxes[key],"can_fire":can_fire,"distance":snappedf(best,.1)})
	return report

func pair_(sample:String)->void:
	var shared:Dictionary={}
	var x=model_(sample,"B1",shared);var y=model_(sample,"B2",shared)
	if x==null or y==null:return
	var a:Dictionary=x.m1_layout();var b:Dictionary=y.m1_layout()
	var old:Dictionary=x.state.battle;var now:Dictionary=y.state.battle
	var prefix:=sample+" · "
	verify(a.scenery=="B1" and b.scenery=="B2" and a.revision!=b.revision and a.reward_namespace!=b.reward_namespace,prefix+"different revision and ledger scope")
	verify(shared.size()==2 and not is_same(x.session_ledger,y.session_ledger),prefix+"shared book contains two distinct live ledgers")
	verify(a.goal_cells==b.goal_cells and a.facility_cells==b.facility_cells and a.paths.size()==b.paths.size(),prefix+"unchanged protection target, lane count and facilities")
	var spur_expected:bool=sample in ["P04","P07","P08","P12"]
	verify(b.home_spur==spur_expected and not a.home_spur,prefix+"only classified B2 homes have a terminal spur")
	for idx in a.paths.size():
		var old_line:Array=a.paths[idx];var new_line:Array=b.paths[idx]
		var old_meta:Dictionary=a.lane_meta[idx];var new_meta:Dictionary=b.lane_meta[idx]
		if not spur_expected:
			verify(old_line==new_line and old_meta==new_meta,prefix+"unchanged entire lane "+str(idx))
		else:
			var want:Array=old_line.duplicate(true)
			var target:Vector2i=a.goal_cells[0];want.append([target.x,target.y])
			verify(new_line==want and new_meta.end_cell==target and new_meta.length==old_meta.length+1 and new_meta.last_dir==MAPS.HOME_SPURS[sample],prefix+"same full original route plus one physical end tile "+str(idx))
			var old_keys:Dictionary=old_meta.duplicate()
			for k:String in ["last_dir","length","end_cell","exit"]:old_keys[k]=new_meta[k]
			verify(old_keys==new_meta,prefix+"entry, exit objective, identity, facility and all non-terminal lane metadata preserved "+str(idx))
	verify(a.boxes==b.boxes and a.seals==b.seals and a.highground_cell==b.highground_cell and a.top==b.top and a.hard==b.hard,prefix+"box, seal, elevation and protected strong points unchanged")
	verify(old.hp==now.hp and old.food==now.food and old.goal==now.goal and old.get("mechanics",{})==now.get("mechanics",{}) and old.get("outpost",{})==now.get("outpost",{}),prefix+"initial economy and native special objective state identical")
	verify(x.m3_free_cells()==a.initial_free and y.m3_free_cells()==b.initial_free,prefix+"free counts derived from each physical map, not borrowed")
	verify(y.level().waves==x.level().waves and y.campaign.population_audit==x.campaign.population_audit,prefix+"level rows/actor counts and quota audit identical")
	var n:int=x.level().waves.size();var preview=[]
	for i in n:
		old.wave=i;now.wave=i
		var q1:Array=x.wave_queue();var q2:Array=y.wave_queue()
		verify(q1==q2,prefix+"W"+str(i+1)+" effective timed queue unchanged")
		preview.append(q1.size())
	old.wave=0;now.wave=0
	var site_report:=sites(y)
	verify(site_report.size()==3 and site_report.all(func(s):return s.can_fire),prefix+"each treasure has a recruitable free firing pad")
	var seals:Array=y.GrainPads.sealed(now)
	if not b.seals.is_empty():
		var idx:int=b.cell_to_pad[b.seals[0]]
		var food:int=now.food
		verify(idx in seals and y.GrainPads.buy(y,idx)=="" and now.food==food-2 and y.m1_cell_state(b.seals[0])=="free",prefix+"actual B2 2-grain seal transaction")
		verify(not y.GrainPads.buy(y,idx).is_empty() and now.food==food-2,prefix+"second purchase costs zero")
		verify(x.m1_cell_state(a.seals[0])=="sealed" and old.food==food,prefix+"opening B2 never unlocks B1")
	var protected_ok:=true
	for cell:Vector2i in b.goal_cells:
		var tile:=cell.y*15+cell.x
		protected_ok=protected_ok and y.m1_cell_state(tile)=="goal"
	for path:Array in now.route.cells:
		for ix in path.size():
			var c:Array=path[ix];var tile:=int(c[1])*15+int(c[0])
			var is_sill:bool=spur_expected and ix==path.size()-1
			if is_sill:
				protected_ok=protected_ok and Vector2i(c[0],c[1])==b.goal_cells[0] and y.m1_cell_state(tile)=="goal"
			else:protected_ok=protected_ok and y.m1_cell_state(tile)=="road"
			protected_ok=protected_ok and not b.cell_to_pad.has(tile)
	verify(protected_ok,prefix+"all true travel cells incl. specials and all depots remain unoccupied")
	var common:=-1
	for cell:int in a.pad_to_cell:
		if not b.cell_to_pad.has(cell) or x.m1_cell_state(cell)!="free" or y.m1_cell_state(cell)!="free":continue
		if x.placement_error("bigmouth",a.cell_to_pad[cell])=="" and y.placement_error("bigmouth",b.cell_to_pad[cell])=="":common=cell;break
	verify(common>=0,prefix+"common deployable grass exists")
	if common>=0:
		var ra:bool=x.place("bigmouth",a.cell_to_pad[common])
		var rb:bool=y.place("bigmouth",b.cell_to_pad[common])
		verify(ra and rb and x.pad_position(a.cell_to_pad[common])==y.pad_position(b.cell_to_pad[common]),prefix+"real deploy on identical tile in each adapter")
		if ra and rb:
			verify(x.guardian_stats(old.guardians[-1]).radius==y.guardian_stats(now.guardians[-1]).radius,prefix+"native per-instance range unchanged")
	var footprint:Array=b.pad_to_cell.duplicate()
	verify(y.restart_campaign() and y.m1_layout().scenery=="B2" and y.m1_layout().pad_to_cell==footprint and y.m3_free_cells()==b.initial_free and y.state.battle.guardians.is_empty(),prefix+"native restart preserves selected scene and clears local transactions")
	evidence.append({"sample":sample,"source":x.m3_level_id(),"versions":[a.revision,b.revision],"free":[a.initial_free,b.initial_free],"queues":preview,"boxes":site_report,"common_placement_tile":common})

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or "--preview" not in args or "--test-user" not in args or "--rework" not in args or DisplayServer.get_name()!="headless":quit(2);return
	var base:=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if p.get_file().to_upper()!=k or not DirAccess.dir_exists_absolute(p) or (base!="" and base!=p.get_base_dir()):quit(2);return
		base=p.get_base_dir()
	target_file=args[0].replace("\\","/").simplify_path()
	if base.get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not base.get_file().begins_with("s5_m32_scenery_mechanics_") or not target_file.to_lower().begins_with(workspace_tmp().to_lower()+"/checks/") or target_file.get_file()!="m32_scenery_mechanics.json":quit(2);return
	for sample:String in MAPS.Samples:
		pair_(sample)
		await process_frame
	var f:=FileAccess.open(target_file,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"complete":true,"evidence":evidence,"checks":observations,"failures":failures,"scope":"same machine native model; no renderer or playability claim"},"\t"));f.close()
	print("M32 B1/B2 parity: ",evidence.size()," pairs, ",observations.size()," checks; failures=",failures)
	quit(0 if failures.is_empty() else 1)
