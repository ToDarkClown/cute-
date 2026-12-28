extends SceneTree
## Actual M13 campaign host. No QA menu, scripted play, screenshot or completion automation.
const Factory=preload("res://scripts/garden_guard/m13/packet.gd")
const Carry=preload("res://scripts/garden_guard/m13/carry.gd")
const Catalog=preload("res://scripts/garden_guard/m13/generated/core/m45_catalog.gd")
const Witness=preload("res://scripts/garden_guard/m13/generated/core/m45_effective.gd")
const UI=preload("res://scripts/garden_guard/m13/generated/core/rework_ui.gd")
const ThemeM12=preload("res://scripts/garden_guard/m13/generated/core/m12_theme.gd")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding:Array,_window:Window)->void:pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported()->bool:return false
var app
var report_path:=""
var opening:Dictionary={}
var failures:Array=[]
var checkpoint_file:=""
var last_saved_signature:=""
var quitting:=false
func _initialize()->void:
	auto_accept_quit=false
	call_deferred("run")
func workspace_tmp()->String:
	return ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/").get_base_dir().path_join("tmp").simplify_path()
func option_(key:String,otherwise:String="")->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key):return a.trim_prefix(key)
	return otherwise
func transport()->Dictionary:
	var args:=OS.get_cmdline_user_args()
	for flag in ["--m13","--test-user","--m12","--m11","--m10","--m9","--m8","--m67","--preview","--rework"]:
		if flag not in args:return {}
	if args.is_empty():return {}
	var tmp:=workspace_tmp()
	var parent:=""
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var d:=OS.get_environment(key).replace("\\","/").simplify_path()
		var p:=d.get_base_dir()
		if not d.is_absolute_path() or not DirAccess.dir_exists_absolute(d) or d.get_file().nocasecmp_to(key)!=0 or not p.get_file().begins_with("s5_m13_play_") or p.get_base_dir().nocasecmp_to(tmp)!=0 or (parent!="" and parent!=p):return {}
		parent=p
	var report:=args[0].replace("\\","/").simplify_path()
	var base:=report.get_base_dir()
	if report.get_file()!="m13_play.json" or not base.get_file().begins_with("m13-live-") or base.get_base_dir().nocasecmp_to(tmp+"/checks")!=0:return {}
	report_path=report
	var f:=base+"/candidate.json"
	var cs:=option_("--candidate-sha=")
	if cs.length()!=64 or FileAccess.get_sha256(f)!=cs:return {}
	var c:Variant=JSON.parse_string(FileAccess.get_file_as_string(f))
	if not c is Dictionary or not Catalog.valid_id(str(c.get("id",""))) or c.id!=c.qid:return {}
	var packet:=Witness.read_snapshot(base,option_("--effective-sha="),c)
	if packet.is_empty():return {}
	var native_map:Dictionary=preload("res://scripts/garden_guard/m13/maps.gd").read_map(str(c.id),cs)
	if native_map.is_empty() or native_map.get("candidate_id")!=c.get("candidate_id"):return {}
	return {"c":Catalog.integers(native_map),"p":Catalog.integers(packet)}
func save_checkpoint()->void:
	if not is_instance_valid(app) or app.model==null or app.model.m67_quick or checkpoint_file=="":return
	var data:Dictionary=Carry.extend_snapshot(app.model,app.model.snapshot())
	var bytes:=JSON.stringify(data)
	var sig:=bytes.sha256_text()
	if sig==last_saved_signature:return
	var f:=FileAccess.open(checkpoint_file+".new",FileAccess.WRITE)
	if f==null:stop_problem("无法写入隔离进度");return
	f.store_string(bytes);f.close()
	if DirAccess.rename_absolute(checkpoint_file+".new",checkpoint_file)!=OK:stop_problem("无法替换隔离进度");return
	last_saved_signature=sig
func travel(gid:String)->void:
	if quitting or not is_instance_valid(app) or not app.model.available_level(gid):return
	opening.next_sample=gid
	finish()
func write_report(complete:bool)->void:
	if report_path.is_empty():return
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify({"complete":complete,"ready":opening,"failures":failures},"\t"));f.close()
func stop_problem(s:String)->void:
	if not failures.has(s):failures.append(s)
	push_error(s);write_report(false);quit(1)
func finish()->void:
	if quitting:return
	quitting=true
	save_checkpoint();write_report(failures.is_empty());quit(0 if failures.is_empty() else 1)
class Watch extends Node:
	var host
	var delay:=1.0
	func _process(dt:float)->void:
		delay-=dt
		if delay<=0:
			delay=1.0
			host.save_checkpoint()
	func _notification(n:int)->void:
		if n==NOTIFICATION_WM_CLOSE_REQUEST and host!=null:host.finish()
func run()->void:
	var pack:=transport()
	if pack.is_empty():stop_problem("M13拒绝：请从隔离试玩入口启动，目录、签名及关卡身份须匹配");return
	var c:Dictionary=pack.c
	var p:Dictionary=pack.p
	var m=Factory.model(c,p)
	if m==null:stop_problem("M13实际模型与候选签名不一致");return
	checkpoint_file=report_path.get_base_dir()+"/progress.json"
	opening={"id":c.id,"candidate_id":c.candidate_id,"effective_id":p.effective_id,"wave_counts":m.level().waves.map(func(w):return w.spawns.size()),"actual_actors":m.m67_actual_actors,"profile":p.m67.growth_profile,"coins":m.state.profile.coins,"food":m.state.battle.food,"mode":"m13-isolated"}
	if "--build" in OS.get_cmdline_user_args():write_report(true);quit(0);return
	app=preload("res://scripts/garden_guard/m13/generated/core/m67_app.gd").new()
	app.model=m;app.campaign_host=self;app.boss_key=NoKeys.new();app.typing_input=NoTyping.new()
	app.art=preload("res://tests/m12_corgi_library.gd").new()
	var plan:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m67_plan.json"))
	if not plan is Dictionary or not ThemeM12.apply_plan(plan.maps,c):stop_problem("地图目录与新版关卡不一致");return
	app.m67_plan=plan.maps
	root.add_child(app);UI.install(app);app.focused=true;Engine.max_fps=60
	app.art.install_wardrobe(app.cosmetic_visuals)
	if m.m1_layout().region=="region-02" and c.goal.kind=="sluice" and OS.get_environment("M67_FLOWER_BATCH")=="1":
		var paint:=Callable(preload("res://scripts/garden_guard/m13/generated/core/m12_perf_flowers.gd"),"paint")
		for layer in [app.main_view.summer_breeze,app.main_view.atmosphere_summer_life]:
			layer.flower_sequence_painter=paint;layer.queue_redraw()
	root.size=Vector2i(1280,720)
	for i in 12:await process_frame
	root.size=Vector2i(1280,720)
	for i in 4:await process_frame
	ThemeM12.first_prep(app);app.m12_project_copy()
	root.title="守住萝卜田 · "+ThemeM12.heading(c.id)+" · 候选试玩（独立进度）"
	app.audio.select_campaign_music(m)
	var stream:AudioStream=app.audio.main_story_music.stream
	if stream==null or stream.resource_path!=c.brief.bgm:stop_problem("区域背景音乐未按关卡装载");return
	opening.bgm=stream.resource_path
	var watcher:=Watch.new();watcher.host=self;root.add_child(watcher)
	save_checkpoint();write_report(false)
	await on_player_ready()
func on_player_ready()->void:pass
