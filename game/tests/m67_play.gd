extends "res://tests/m32_play.gd"
const MInput=preload("res://tests/m67_input.gd")
var last_saved_signature:=""
var checkpoint_file:=""
var travel_to:=""

func save_checkpoint()->void:
	if app==null or not is_instance_valid(app):return
	var m=app.model
	if m==null or not m.m67_active() or m.m67_quick:return
	var payload:Dictionary=m.snapshot()
	var bytes:=JSON.stringify(payload)
	var signature:=bytes.sha256_text()
	if signature==last_saved_signature:return
	var file:=checkpoint_file+".new"
	var f:=FileAccess.open(file,FileAccess.WRITE)
	if f==null:return
	f.store_string(bytes);f.close()
	if DirAccess.rename_absolute(file,checkpoint_file)==OK:last_saved_signature=signature

func travel(level_id:String)->void:
	if app.model.m67_quick:
		opening.next_sample=level_id
	else:
		save_checkpoint()
		opening.next_sample=level_id
		opening.current_checkpoint=checkpoint_file
	write_report(true)
	quit(0)

class MainlineWatcher extends Node:
	var host
	var checkpoint_in:=1.0
	func _process(dt:float)->void:
		checkpoint_in-=dt
		if checkpoint_in<=0.0:
			checkpoint_in=1.0
			if host.app!=null:host.save_checkpoint()
	func _notification(what:int)->void:
		if what==NOTIFICATION_WM_CLOSE_REQUEST and host!=null:host.save_checkpoint()
	func _input(e:InputEvent)->void:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F9:
			get_viewport().set_input_as_handled()
			host.save_checkpoint()
			host.opening.next_sample="MENU"
			host.write_report(true);host.quit(0)

func run()->void:
	var c:=MInput.read(self,"m67_play")
	if c.is_empty():push_error("使用 python -B -X utf8 tools/play_m67.py --legacy-test · 隔离工作区签名");quit(2);return
	var m=MInput.model(c)
	if m==null:verify(false,"M67 model refused");write_report(false);quit(1);return
	checkpoint_file=report_path.get_base_dir()+"/progress.json"
	opening={"id":c.id,"candidate_id":c.candidate_id,"effective_id":MInput.effective.effective_id,"region":m.m1_layout().region,"growth":m.m67_growth_receipt,"growth_hash":MInput.effective.m67.growth_hash,
		"actual_actor_stats":m.m67_actual_actors,"initial_food":m.state.battle.food,"waves":m.level().waves.map(func(w):return w.spawns.size()),"scope":"isolated real model"}
	if m.m8_trial:
		opening["m8"]={"mode":MInput.effective.m8.mode,"cards":m.m8_cards,"skills":m.m8_enabled,"fx":m.m8_fx,"mat_limit":m.m8_mat_limit,"base_effective_id":MInput.effective.m8.base_effective_id}
	if m.m9_active():
		opening["m9"]=MInput.effective.m9.duplicate(true)
	if m.m10_active():
		opening["m10"]=MInput.effective.m10.duplicate(true)
	if m.m11_active():opening["m11"]=MInput.effective.m11.duplicate(true)
	if m.m12_active():opening["m12"]=MInput.effective.m12.duplicate(true)
	verify(m.m67_active() and m.m3_free_army() and m.m2_fixed_formation(),"M67 actual free army and fixed placement")
	verify(m.state.battle.level==c.id and m.level().region_id==m.m1_layout().region,"G identity and real visual region")
	if "--build" in OS.get_cmdline_user_args():write_report(true);quit(0 if failures.is_empty() else 1);return
	app=preload("res://tests/m67_app.gd").new()
	app.model=m;app.campaign_host=self;app.boss_key=NoKeys.new();app.typing_input=NoTyping.new()
	if m.m12_active():app.art=load("res://tests/m12_corgi_library.gd").new()
	var plan:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_plan.json"))
	if plan is Dictionary:
		if m.m12_active() and not load("res://tests/m12_theme.gd").apply_plan(plan.maps,c):
			verify(false,"M12 display plan identity");write_report(false);quit(1);return
		app.m67_plan=plan.maps
	root.add_child(app);TrialUI.install(app);app.focused=true;Engine.max_fps=60
	if m.m12_active():app.art.install_wardrobe(app.cosmetic_visuals)
	# Only the isolated summer sluice arm; restores legacy painter by leaving the option unset.
	if m.m67_active() and m.m1_layout().region=="region-02" and c.goal.kind=="sluice" and OS.get_environment("M67_FLOWER_BATCH")=="1":
		var flower_paint:=Callable(load("res://tests/m12_perf_flowers.gd") if m.m12_perf_enabled() else preload("res://tests/m67_flower_batch.gd"),"paint")
		for layer in [app.main_view.summer_breeze,app.main_view.atmosphere_summer_life]:
			layer.flower_sequence_painter=flower_paint;layer.queue_redraw()
	root.size=Vector2i(1280,720);await frames(12);root.size=Vector2i(1280,720);await frames(4)
	if m.m12_active():
		load("res://tests/m12_theme.gd").first_prep(app)
		app.m12_project_copy()
	root.title=("守住萝卜田 · M12 角色与主线 · " if m.m12_active() else "守住萝卜田 · M11 战斗体验 · " if m.m11_active() else "守住萝卜田 · M10 战斗体验 · " if m.m10_active() else "守住萝卜田 · M9 成长与进化 · " if m.m9_active() else "守住萝卜田 · M8 八守卫 · " if m.m8_trial else "守住萝卜田 · M6/M7 · ")+str(c.id)+" | F9 返回主线菜单 | 独立模拟档"
	app.audio.select_campaign_music(m)
	var track:AudioStream=app.audio.main_story_music.stream
	opening.bgm={"region":m.m32_scene_region(),"required":c.brief.bgm,"loaded":track.resource_path if track!=null else "","playing":app.audio.main_story_music.playing}
	verify(track!=null and track.resource_path==c.brief.bgm,"native region selects its own BGM stream")
	# Compare the real loaded stream; whether a user can hear it is not inferred.
	var watcher:=MainlineWatcher.new();watcher.host=self;root.add_child(watcher)
	write_report(false)
	save_checkpoint()
	if "--probe" in OS.get_cmdline_user_args():
		var fixture:=option_("--check=","world")
		var tests:Dictionary={"teaching":"m67_guide_probe","world":"m3c_world_probe","guard-size":"m45_v5_guard_size_probe","leak":"m67_leak_probe","spacing":"m67_spacing_probe","tour":"m67_ui_tour","m9-teaching":"m9_guide_probe","m9-card":"m9_card_probe","m9-fire":"m9_fire_native","m9-evolution":"m9_evolution_probe","m10-teaching":"m10_guide_probe","m10-card":"m10_evolution_ui_probe","m10-fire":"m10_fire_native","m10-marks":"m10_badge_probe","m10-spacing":"m10_spacing_probe","m12-corgi":"m12_corgi_probe","m12-corgi-live":"m12_corgi_live","m12-theme":"m12_theme_probe","m12-forms-a":"m12_forms_native","m12-forms-b":"m12_forms_native","m12-v2-live-a":"m12_v2_live_probe","m12-v2-live-b":"m12_v2_live_probe"}
		if fixture=="m11-unlock":await load("res://tests/m11_unlock_probe.gd").run(self);write_report(true);quit(0 if failures.is_empty() else 1);return
		if fixture=="m11-talent":await load("res://tests/m11_talent_native_probe.gd").run(self);write_report(true);quit(0 if failures.is_empty() else 1);return
		if fixture=="m11-skills":await load("res://tests/m11_skill_native_probe.gd").run(self);write_report(true);quit(0 if failures.is_empty() else 1);return
		if fixture=="m11-codex":
			var codex_report:Dictionary=await load("res://tests/campaign_codex/m11_probe.gd").run(app,report_path.get_base_dir())
			opening.m11_codex=codex_report
			verify(codex_report.get("errors",[]).is_empty(),"M11 actual codex interaction")
			write_report(true);quit(0 if failures.is_empty() else 1);return
		if fixture=="teaching" and m.m10_active():fixture="m10-teaching"
		elif fixture=="teaching" and m.m9_active():fixture="m9-teaching"
		if fixture in ["pressure18","pressure24"]:
			await preload("res://tests/m45_pressure_probe.gd").run(self,18 if fixture=="pressure18" else 24)
		elif tests.has(fixture) and fixture.begins_with("m12-"):
			var m12_probe:Script=load("res://tests/"+str(tests[fixture])+".gd")
			if m12_probe==null or not m12_probe.can_instantiate():verify(false,"M12 probe script invalid")
			else:await m12_probe.run(self)
		elif tests.has(fixture):await load("res://tests/"+str(tests[fixture])+".gd").run(self)
		else:verify(false,"M67 unsupported window probe")
		write_report(true);quit(0 if failures.is_empty() else 1)
