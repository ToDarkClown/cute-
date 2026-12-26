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
	if c.is_empty():push_error("使用 tools/play_m67.cmd · 隔离工作区签名");quit(2);return
	var m=MInput.model(c)
	if m==null:verify(false,"M67 model refused");write_report(false);quit(1);return
	checkpoint_file=report_path.get_base_dir()+"/progress.json"
	opening={"id":c.id,"candidate_id":c.candidate_id,"effective_id":MInput.effective.effective_id,"region":m.m1_layout().region,"growth":m.m67_growth_receipt,"growth_hash":MInput.effective.m67.growth_hash,
		"actual_actor_stats":m.m67_actual_actors,"initial_food":m.state.battle.food,"waves":m.level().waves.map(func(w):return w.spawns.size()),"scope":"isolated real model"}
	verify(m.m67_active() and m.m3_free_army() and m.m2_fixed_formation(),"M67 actual free army and fixed placement")
	verify(m.state.battle.level==c.id and m.level().region_id==m.m1_layout().region,"G identity and real visual region")
	if "--build" in OS.get_cmdline_user_args():write_report(true);quit(0 if failures.is_empty() else 1);return
	app=preload("res://tests/m67_app.gd").new()
	app.model=m;app.campaign_host=self;app.boss_key=NoKeys.new();app.typing_input=NoTyping.new()
	var plan:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_plan.json"))
	if plan is Dictionary:app.m67_plan=plan.maps
	root.add_child(app);TrialUI.install(app);app.focused=true;Engine.max_fps=60
	# Only the isolated summer sluice arm; restores legacy painter by leaving the option unset.
	if m.m67_active() and m.m1_layout().region=="region-02" and c.goal.kind=="sluice" and OS.get_environment("M67_FLOWER_BATCH")=="1":
		var flower_paint:=Callable(preload("res://tests/m67_flower_batch.gd"),"paint")
		for layer in [app.main_view.summer_breeze,app.main_view.atmosphere_summer_life]:
			layer.flower_sequence_painter=flower_paint;layer.queue_redraw()
	root.size=Vector2i(1280,720);await frames(12);root.size=Vector2i(1280,720);await frames(4)
	root.title="守住萝卜田 · M6/M7 · "+str(c.id)+" | F9 返回主线菜单 | 独立模拟档"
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
		var tests:Dictionary={"teaching":"m67_guide_probe","world":"m3c_world_probe","guard-size":"m45_v5_guard_size_probe","tour":"m67_ui_tour"}
		if fixture in ["pressure18","pressure24"]:
			await preload("res://tests/m45_pressure_probe.gd").run(self,18 if fixture=="pressure18" else 24)
		elif tests.has(fixture):await load("res://tests/"+str(tests[fixture])+".gd").run(self)
		else:verify(false,"M67 unsupported window probe")
		write_report(true);quit(0 if failures.is_empty() else 1)
