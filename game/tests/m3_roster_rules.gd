extends "res://tests/rework_play.gd"
## Deliberately rich boundary harness; NEVER the economy or window-performance evidence.
const Trial=preload("res://tests/m3_session.gd")
const Switches={"density":true,"food":true,"escort":true,"hunt":true,"fx":true,"ui":true}
var scenarios:Dictionary={}
var checks_m3:=0
var ledger_book:Dictionary={}

func safe_args(args:PackedStringArray)->bool:
	if args.is_empty() or "--test-user" not in args or "--preview" not in args or "--rework" not in args or DisplayServer.get_name()!="headless":return false
	var parent:=""
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if p.get_file().to_upper()!=k or not DirAccess.dir_exists_absolute(p):return false
		if not parent.is_empty() and parent!=p.get_base_dir():return false
		parent=p.get_base_dir()
	report_path=args[0].replace("\\","/").simplify_path()
	return parent.get_base_dir().nocasecmp_to(workspace_tmp())==0 and parent.get_file().begins_with("s5_m3_roster_rules_") and report_path.get_file()=="m3_roster_rules.json" and report_path.to_lower().begins_with(workspace_tmp().to_lower().path_join("checks")+"/")

func ck(value:bool,why:String)->void:
	checks_m3+=1
	if not value:failures.append(why);printerr(why)

func run()->void:
	if not safe_args(OS.get_cmdline_user_args()):quit(2);return
	for sample:String in ["S0","S1","S2","S3","S3i"]:
		check_roster(sample)
		await process_frame
	check_scopes()
	for sample:String in ["TN","TS","TW","S3","S3i"]:
		check_goal(sample)
		await process_frame
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if not f:quit(2);return
	f.store_string(JSON.stringify({"complete":true,"checks":checks_m3,"failures":failures,"scenarios":scenarios,"method":"RICH model boundary only: treasury, missing HP, fixed selected direction, box chips and terminal phase are staged. Actual recruitment/training/refund/settlement transactions are used; no natural-battle or FPS conclusions."},"\t"));f.close()
	print("M3 roster rules ",checks_m3," failed=",failures.size());quit(0 if failures.is_empty() else 1)

func make(sample:String,free:bool=true):
	var m=Trial.new()
	m.session_configured=true
	if not m.configure_t10(true,true,true,"replace",13402,false,Switches) or not m.configure_m3(sample,free,"L","base","standard",ledger_book):
		ck(false,sample+" configure: "+m.last_error);return null
	var id:String=m.m3_level_id();var prior:Array=m.campaign.predecessors(id)
	for p in prior:m.state.profile.cleared.append(p);m.unlock_clear(p)
	Growth.install(m,"C",prior.size())
	if not m.start_mission(false,id) or not m.m1_active() or not m.hunt_active():ck(false,sample+" start: "+m.last_error);return null
	return m

func check_roster(sample:String)->void:
	var m=make(sample)
	if m==null:return
	var b:Dictionary=m.state.battle;var lay:Dictionary=m.m1_layout();var ids:Dictionary={}
	ck(m.capacity()==2 and m.m2_fixed_formation(),sample+" two directions, fixed feet")
	var free0:int=m.m3_free_cells()
	var first:int=lay.pad_to_cell.filter(func(c):return m.m1_cell_state(c)=="free").front()
	var p:int=lay.cell_to_pad[first]
	b.food=0
	ck(not m.place("bigmouth",p) and b.food==0 and b.guardians.is_empty(),sample+" insufficient grain unchanged")
	b.food=900
	for c:int in lay.pad_to_cell:
		if m.m1_cell_state(c)!="free":continue
		var old:int=b.guardians.size();var grain:int=b.food;var after_pad:int=lay.cell_to_pad[c]
		var ok:bool=m.place("bigmouth",after_pad)
		ck(ok and b.guardians.size()==old+1 and b.food==grain-int(m.definition("bigmouth").cost),sample+" placement exactly once @"+str(c))
		if not ok:return
		var g:Dictionary=b.guardians.back()
		ck(not ids.has(g.id) and m.m3_free_cells()==free0-old-1,sample+" unique instance and empty counter @"+str(c));ids[g.id]=true
	ck(free0==lay.initial_free and m.m3_free_cells()==0 and b.guardians.size()>=24 and m.guard_capacity_error()=="没有空地",sample+" last ordinary square accepted")
	ck(not m.place("bigmouth",p) and not m.swap_guardian(b.guardians[0].id,b.guardians[1].pad),sample+" full grass denies duplicate and swapping")
	var source:Dictionary=b.guardians[0];var peer:Dictionary=b.guardians[1]
	m.chosen_routes["bigmouth"]="bigmouth_bump"
	var life:int=source.hp;source.cooldown=13;var grain:int=b.food
	ck(m.train(m.quote(source.id)) and m.train(m.quote(source.id)) and not m.train(m.quote(source.id)) and b.food==grain-8 and m.tier(source.id)==2 and m.tier(peer.id)==0 and source.hp==life and source.cooldown==13,sample+" 4+4 independent with HP/CD retained")
	peer.hp=0;grain=b.food
	ck(m.place("healer",peer.pad) and m.m3_free_cells()==0 and b.guardians.size()==free0 and b.food==grain-int(m.definition("healer").cost) and b.guardians.back().id!=peer.id,sample+" full land allows one fallen replacement")
	var refund:int=m.recall_refund(source);grain=b.food
	ck(m.recall(source.id) and b.food==grain+refund and m.m3_free_cells()==1,sample+" recall refunds only native amount")
	ck(m.place("bigmouth",p) and m.tier(b.guardians.back().id)==0 and b.guardians.back().id!=source.id,sample+" new recruit does not inherit paid stages")
	var opener:Dictionary=b.guardians.back()
	for k in lay.boxes:
		var pre:int=m.m3_free_cells()
		for i in int(m.LIFE[k]):m.chip(k,opener,"test-only",m.points[k])
		ck(m.m3_free_cells()==pre+1 and m.place("bigmouth",lay.cell_to_pad[lay.boxes[k]]),sample+" box frees one genuine spot "+k)
	for c:int in lay.seals:
		grain=b.food
		ck(m.GrainPads.buy(m,lay.cell_to_pad[c]).is_empty() and b.food==grain-2 and m.place("bigmouth",lay.cell_to_pad[c]),sample+" 2-grain seal and genuine occupant "+str(c))
	ck(m.m3_free_cells()==0 and b.guardians.size()==lay.pad_to_cell.size(),sample+" every potentially legal foot filled")
	scenarios[sample]={"initial_free":free0,"physical_capacity":lay.pad_to_cell.size(),"peak":b.guardians.size(),"tiers":"I+II for one with peer untrained"}
	if sample!="S0":return
	var cap=make(sample,false)
	if cap==null:return
	var cb:Dictionary=cap.state.battle;cb.food=900
	for c:int in cap.m1_layout().pad_to_cell:
		if cap.m1_cell_state(c)=="free":cap.place("bigmouth",cap.m1_layout().cell_to_pad[c])
	ck(cb.guardians.size()==9 and cap.roster_limit_reached(),"S0 finite group still stops at 9")

func check_goal(sample:String)->void:
	# Natural enemy motion against one isolated, legal defender. The first leak
	# must come from the named final route cell, never an adjacent switchback.
	var m=make(sample)
	if m==null:return
	var b:Dictionary=m.state.battle;var lay:Dictionary=m.m1_layout()
	var choices:Array=lay.pad_to_cell.filter(func(c):return m.m1_cell_state(c)=="free")
	var pad:int=lay.cell_to_pad[choices.back()]
	if not m.place("bigmouth",pad) or not m.start_wave():ck(false,sample+" technical first wave could not start");return
	var leaks:Dictionary={};var hp:int=b.hp;var loss:=0;var first_leak:Dictionary={}
	for _i in 2500:
		if b.phase!="battle":break
		m.events.clear();m.tick()
		for ev:Dictionary in m.events:
			if ev.get("kind","")!="leak":continue
			var xy:Array=ev.position;var goal:Vector2=m.enemy_position({"lane":ev.lane,"distance":m.path_length(ev.lane)})
			ck(Vector2(xy[0],xy[1]).distance_to(goal)<1.0,sample+" warehouse hit at real endpoint")
			ck(not leaks.has(ev.enemy_id) and not b.enemies.any(func(e):return e.id==ev.enemy_id),sample+" leaked instance removed once")
			leaks[ev.enemy_id]=true;loss+=int(ev.amount)
			if first_leak.is_empty():first_leak={"tick":b.tick,"lane":ev.lane,"point":xy,"amount":ev.amount}
		if not first_leak.is_empty() and b.tick>int(first_leak.tick)+20:break
	ck(not leaks.is_empty() and hp-loss==b.hp,sample+" actual goal loss reconciles")
	scenarios[sample+"-goal"]={"first":first_leak,"unique_leaks":leaks.size(),"hp_before":hp,"hp_after":b.hp}

func check_scopes()->void:
	var m=make("S2")
	if m==null:return
	var b:Dictionary=m.state.battle
	m.left.box=0;b.phase="victory";m.settle_trial();m.settle_trial()
	ck(m.paid==m.GOLD.box and m.session_coins()==m.GOLD.box,"one settled staged S2 chest, duplicate callback ignored")
	var again=make("S2");var other=make("S3")
	if again==null or other==null:return
	ck(again.session_coins()==m.GOLD.box and again.left.box==again.LIFE.box and other.session_coins()==0,"shared test ledger: same layout remembers, other layout isolated")
	again.left.box=0;again.state.battle.phase="victory";again.settle_trial()
	ck(again.paid==0,"same logical chest cannot receive reward twice")
	var snapshot:String=JSON.stringify(other.state.battle)
	ck(not other.start_mission(false,"G105") and JSON.stringify(other.state.battle)==snapshot,"foreign level rejected without altering current run")
