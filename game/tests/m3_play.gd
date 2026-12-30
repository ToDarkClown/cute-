extends "res://tests/rework_play.gd"
## Deliberately a separate entry. No production autoload, persisted flags or saves.
func isolated_m3() -> bool:
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or not ("--preview" in args and "--test-user" in args and "--rework" in args):return false
	var parent:=""
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var val:=OS.get_environment(key).replace("\\","/").simplify_path()
		var folder:=val.get_base_dir()
		if val.get_file().to_lower()!=key.to_lower() or not DirAccess.dir_exists_absolute(val):return false
		if folder.get_base_dir().nocasecmp_to(workspace_tmp())!=0 or not folder.get_file().begins_with("s5_m3_play_"):return false
		if parent!="" and parent!=folder:return false
		parent=folder
	return true

func option(prefix:String,fallback:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):return a.trim_prefix(prefix)
	return fallback

func abort_m3(reason:String)->void:
	verify(false,reason)
	write_report(false)
	quit(2)

func run()->void:
	if not isolated_m3():
		push_error("请通过 python -B -X utf8 tools/play_m3.py --legacy-test 打开隔离试玩。");quit(2);return
	var args:=OS.get_cmdline_user_args()
	report_path=args[0].replace("\\","/").simplify_path()
	if report_path.get_file()!="m3_play.json" or not report_path.to_lower().begins_with(workspace_tmp().to_lower()+"/checks/"):
		push_error("M3 report destination rejected");quit(2);return
	var sample:=option("--m3=","")
	var band:=option("--m3-band=","N")
	var mix:=option("--m3-mix=","base")
	var pattern:=option("--m3-pattern=","standard")
	var tech:bool="--m3-technical" in args and "--probe" in args and band=="L" and sample in ["TN","TS","TW"]
	if not tech and sample not in ["S0","S1","S2","S3","S3i"]:abort_m3("Unsupported sample "+sample);return
	var session=load("res://tests/m3_session.gd")
	if not session or not session.can_instantiate():abort_m3("M3 session missing or invalid");return
	var m=session.new()
	var free:=not "--m3-finite" in args
	if not m.enable_trial_session() or not m.configure_m3(sample,free,band,mix,pattern):
		abort_m3("M3 configuration rejected: "+sample+"/"+band+"/"+mix);return
	var id:String=m.m3_level_id()
	var prev:Array=m.campaign.predecessors(id)
	for prior in prev:
		m.state.profile.cleared.append(prior);m.unlock_clear(prior)
	Growth.install(m,"C",prev.size())
	if not m.start_mission(false,id) or not m.active() or not m.m1_active() or m.m1_layout().get("sample","")!=sample:
		abort_m3("M3 start rejected (never falling back): "+sample+" "+str(m.last_error));return
	# Seeded historical clears describe the borrowed C profile. Their old popups
	# are not rewards earned in this new battle; leave all future achievements live.
	m.update_achievements()
	m.state.profile.achievement_tips.clear()
	m.state.settings.tutorial=false
	Engine.max_fps=60
	app=AppScene.instantiate()
	app.model=m;app.boss_key=NoKeys.new();app.typing_input=NoTyping.new()
	root.add_child(app);TrialUI.install(app)
	root.size=Vector2i(1280,720)
	await frames(12)
	var lay:Dictionary=m.m1_layout()
	var b:Dictionary=m.state.battle
	root.title="守住萝卜田 · M3 "+sample+" "+str(lay.name)+"（隔离试玩 · 关窗不保存）"
	app.focused=true
	probe="--probe" in args
	opening={"sample":sample,"source_stage":id,"revision":lay.revision,"paths":lay.paths,"lanes":lay.lane_meta,
		"seed_requested":int(option("--seed=","13402")),"seed_battle":b.seed,"native":DisplayServer.get_name()!="headless",
		"free_army":m.m3_free_army(),"band":band,"mix":mix,"pattern":pattern,"layout_free_cells":lay.initial_free,
		"actual_free_cells":m.m3_free_cells(),"wave_counts":m.level().waves.map(func(w):return w.spawns.size()),
		"initial_food":b.food,"profile":"C","stress":option("--stress=",""),"data_path":OS.get_environment("APPDATA")}
	opening["actual_switches"]=args;opening["wave_floor_active"]=bool(m.campaign.wave_floor)
	var preview_queue:Array=m.wave_queue();opening["first_direct_count"]=preview_queue.size();opening["first_queue_sha256"]=JSON.stringify(preview_queue).sha256_text()
	opening["authored_wave_sha256"]=m.state.battle.balance_level.waves.map(func(w):return JSON.stringify(w.spawns).sha256_text())
	if opening.wave_floor_active:verify(preview_queue.size()>=15,"current first wave at least 15")
	if "--m3c-bench" in args:
		verify(app.main_view.has_method("m3c_enabled") and app.main_view.m3c_enabled(),"S3 benchmark uses the M3-C isolated paint only")
		var c_art:Dictionary=preload("res://tests/m3c_art.gd").stats()
		opening["m3c_paint"]=c_art
		verify(int(c_art.loads)>0 and int(c_art.errors)==0,"M3-C benchmark is drawing real assets, never an unpainted A/B")
	verify(b.phase=="prep" and b.wave==0 and b.guardians.is_empty() and id not in m.state.profile.cleared,"clean actual mission")
	verify(app.preview and not m.allow_campaign_defeat_rewards,"preview persistence fence")
	verify(m.m2_enabled and m.m2_fixed_formation() and m.m3_free_army()==free,"active deployment flags")
	verify(m.m3_free_cells()==lay.initial_free,"unoccupied cells match layout")
	verify(app.main_view.has_method("m3_preview"),"real M3 board view installed")
	write_report(false)
	if not probe:return
	if failures.is_empty():
		if option("--m32-footage=","") in ["normal","fast","slow-render"]:
			await load("res://tests/m32_timing_footage.gd").run(self)
			write_report(true);quit(0 if failures.is_empty() else 1);return
		if "--range-click-qa" in args:
			await load("res://tests/m3_range_click_qa.gd").run(self)
			write_report(true);quit(0 if failures.is_empty() else 1);return
		var gallery=load("res://tests/m3_play_gallery.gd")
		if gallery and gallery.can_instantiate():await gallery.run(self,option("--stress=",""))
		else:verify(false,"M3 gallery loads")
	write_report(true);quit(0 if failures.is_empty() else 1)
