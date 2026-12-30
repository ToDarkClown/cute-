extends "res://tests/rework_play.gd"
## Batch-two entry. Kept separate from the original M1/M2 and all S launchers.
class MenuKey extends Node:
	var host
	func _input(e:InputEvent)->void:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F9:
			get_viewport().set_input_as_handled()
			host.opening.next_sample="MENU"
			host.write_report(true)
			host.quit(0)

func option_(prefix:String,default_:String)->String:
	for x in OS.get_cmdline_user_args():
		if x.begins_with(prefix):return x.trim_prefix(prefix)
	return default_

func safe_entry()->bool:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not ("--preview" in args and "--rework" in args and "--test-user" in args):return false
	var hostdir:=""
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(key).replace("\\","/").simplify_path()
		if not p.is_absolute_path() or not DirAccess.dir_exists_absolute(p) or p.get_file().to_upper()!=key:return false
		var base:=p.get_base_dir()
		if not base.get_file().begins_with("s5_m32_play_") or base.get_base_dir().nocasecmp_to(workspace_tmp())!=0:return false
		if hostdir!="" and hostdir!=base:return false
		hostdir=base
	report_path=args[0].replace("\\","/").simplify_path()
	return report_path.to_lower().begins_with(workspace_tmp().to_lower()+"/checks/") and report_path.get_file()=="m32_play.json"

func run()->void:
	if not safe_entry():push_error("请使用 python -B -X utf8 tools/play_m3_batch2.py --legacy-test 进入独立测试档");quit(2);return
	var args:=OS.get_cmdline_user_args()
	var sample:=option_("--sample=","")
	var band:=option_("--band=","N")
	var scenery:=option_("--scenery=","B1")
	var sz:=option_("--size=","1280x720").split("x")
	var script=load("res://tests/m32_session.gd")
	if not script or not script.can_instantiate():verify(false,"P 样板模型未加载");write_report(false);quit(2);return
	var m=script.new()
	if not m.enable_trial_session() or not m.configure_m32(sample,band,"--old-timing" in args,{},scenery):
		verify(false,"无法装入样板: "+sample+" "+str(m.last_error));write_report(false);quit(2);return
	var id:String=m.m3_level_id()
	var prev:Array=m.campaign.predecessors(id)
	for prior in prev:m.state.profile.cleared.append(prior);m.unlock_clear(prior)
	Growth.install(m,"C",prev.size())
	if not m.start_mission(false,id) or not m.active() or not m.m1_active() or m.m1_layout().get("sample","")!=sample:
		verify(false,"禁止回退到正式旧地图: "+sample+" "+str(m.last_error));write_report(false);quit(2);return
	var skin_demo:=option_("--home-skin=","")
	if not skin_demo.is_empty():
		var fit=preload("res://tests/m32_home_shop_check.gd")
		var err:String=fit.equip_sample(m,skin_demo)
		if not err.is_empty():verify(false,"指定仓皮未通过隔离商城购买: "+err);write_report(false);quit(2);return
	m.update_achievements()
	m.state.profile.achievement_tips.clear();m.state.settings.tutorial=false
	probe="--probe" in args
	app=AppScene.instantiate();app.model=m;app.boss_key=NoKeys.new();app.typing_input=NoTyping.new()
	root.add_child(app);TrialUI.install(app);app.focused=true;Engine.max_fps=60
	root.size=Vector2i(int(sz[0]),int(sz[1]))
	await frames(12)
	root.size=Vector2i(int(sz[0]),int(sz[1]))
	await frames(4)
	var b:Dictionary=m.state.battle;var layout:Dictionary=m.m1_layout()
	root.title="守住萝卜田 · %s %s · %s | F9 重新选图或布景 | 隔离试玩"%[sample,str(layout.name),scenery]
	var keyboard:=MenuKey.new();keyboard.host=self;root.add_child(keyboard)
	opening={"scenery":scenery,"sample":sample,"source":id,"revision":layout.revision,"profile":"C","native":DisplayServer.get_name()!="headless","band":band,
		"seed_input":int(option_("--seed=","13402")),"seed_actual":b.seed,"grain":b.food,"initial_free":m.m3_free_cells(),
		"waves":m.level().waves.map(func(w):return w.spawns.size()),"size":str(root.size),"stress":"--stress" in args,
		"clock":"original" if "--old-timing" in args else "per physical entry","isolation":OS.get_environment("APPDATA")}
	opening["m3c_art"]=app.main_view.m3c_enabled()
	opening["actual_switches"]=args;opening["wave_floor_active"]=bool(m.campaign.wave_floor)
	var first_queue:Array=m.wave_queue();opening["first_direct_count"]=first_queue.size();opening["first_queue_sha256"]=JSON.stringify(first_queue).sha256_text()
	opening["authored_wave_sha256"]=m.state.battle.balance_level.waves.map(func(w):return JSON.stringify(w.spawns).sha256_text())
	if opening.wave_floor_active:verify(first_queue.size()>=15,"current actual first wave at least 15")
	verify(bool(opening.m3c_art)==(scenery=="B2" and not "--no-m3c-art" in args),"M3-C art is isolated to B2, with honest old-art comparison")
	verify(layout.get("scenery","B1")==scenery,"requested scenic variant loaded")
	verify(b.phase=="prep" and b.wave==0 and b.guardians.is_empty() and id not in m.state.profile.cleared,"fresh natural starting state")
	verify(app.preview and not m.allow_campaign_defeat_rewards,"preview persistence fence")
	verify(m.m2_fixed_formation() and m.m3_free_army() and m.m3_free_cells()==layout.initial_free,"fixed feet, no independent army cap, initial occupancy")
	write_report(false)
	if not probe:return
	if failures.is_empty():
		var script_path:="res://tests/m32_home_shop_check.gd" if "--home-shop-qa" in args else "res://tests/m32_scenery_look.gd" if "--scene-look" in args else "res://tests/m32_gallery.gd"
		var probes:Dictionary={"guard-fx":"res://tests/m45_guard_fx_probe.gd","large-treasure":"res://tests/m45_large_treasure_probe.gd","outpost":"res://tests/m32_outpost_position_probe.gd","hunt":"res://tests/m3c_hunt_probe.gd","gate":"res://tests/m3c_gate_probe.gd","field":"res://tests/m3c_field_probe.gd","world":"res://tests/m3c_world_probe.gd"}
		for check:String in probes:
			if ("--m3c-"+check) in args:
				script_path=probes[check]
				break
		if "--m3c-postcards" in args:script_path="res://tests/m32_wave_postcards.gd"
		var fixture=load(script_path)
		verify(fixture!=null and fixture.can_instantiate(),"playable fixture loads: "+script_path)
		if fixture!=null and fixture.can_instantiate():await fixture.run(self)
	if app.main_view.has_method("m3c_enabled") and app.main_view.m3c_enabled():
		var ids:Array=preload("res://tests/m3c_art.gd").loaded_ids()
		for rid in app.main_view.get_meta("m3c_last_loaded",[]):
			if rid not in ids:ids.append(rid)
		ids.sort()
		opening["m3c_runtime_ids"]=ids
	write_report(true);quit(0 if failures.is_empty() else 1)
