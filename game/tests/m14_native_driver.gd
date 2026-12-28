extends SceneTree
## External observer only. Runs the actual candidate as a normal Node tree. Not in the pack.
var app
var host
var opening:Dictionary={}
var observations:Array=[]
var failures:Array=[]
var report_path:String
var task:String
func verify(ok:bool,label:String)->void:
	observations.append({"ok":ok,"label":label})
	if not ok:failures.append(label)
func frames(n:int)->void:
	for i in n:await process_frame
func click_point(pos:Vector2,button:MouseButton=MOUSE_BUTTON_LEFT)->void:
	var move:=InputEventMouseMotion.new();move.position=pos;move.global_position=pos
	root.push_input(move,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=pos;e.global_position=pos;e.button_index=button;e.pressed=down
		root.push_input(e,true);await process_frame
	await frames(4)
func click_control(c:Control)->void:
	if not is_instance_valid(c):return
	var vp=c.get_viewport()
	var pos:Vector2=c.get_global_transform_with_canvas()*(c.size/2.0)
	if vp==root:await click_point(pos);return
	var move:=InputEventMouseMotion.new();move.position=pos;move.global_position=pos;vp.push_input(move,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		vp.push_input(e,true);await process_frame
	await frames(4)
func click(p,which:MouseButton=MOUSE_BUTTON_LEFT)->void:
	if p is Control:await click_control(p)
	else:await click_point(Vector2(p),which)
func shot(name_:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	verify(root.get_texture().get_image().save_png(report_path.get_base_dir().path_join(name_+".png"))==OK,"截图 "+name_)
func option_(prefix:String,fallback:String="")->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):return a.trim_prefix(prefix)
	return fallback
func write_report(ok:bool)->void:
	if report_path=="":return
	var f:=FileAccess.open(report_path,FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify({"schema":"m14.native-observer/1","scope":"scripted real candidate, not human QA","complete":ok,"task":task,"ready":opening,"failures":failures,"checks":observations}, "  "))
func save_checkpoint()->void:
	# Production host owns save I/O. No fixture writes to a profile mid-course.
	pass
func _initialize()->void:
	task=option_("--qa=")
	if "--test-user" not in OS.get_cmdline_user_args() or task not in ["pressure18","pressure24","course","resume","loss","assets","opening"]:
		quit(2);return
	var dir:=OS.get_environment("GG_M14_EVIDENCE")
	if not dir.is_absolute_path() or not DirAccess.dir_exists_absolute(dir):
		quit(2);return
	report_path=dir.path_join("native.json")
	call_deferred("run")
func player_menu_button()->Button:
	for btn in host.find_children("*","Button",true,false):
		if btn.visible and not btn.disabled and (btn.text.contains("继续游戏") or btn.text.contains("开始游戏") or btn.text.contains("开始守护萝卜田") or btn.name in ["PlayerContinue","PlayerStart","StartCampaign","ContinueCampaign"]):return btn
	return null
func run()->void:
	root.size=Vector2i(1280,720)
	var stress:=task.begins_with("pressure")
	var scene=load("res://tests/m14_developer_host.tscn" if stress else "res://scenes/garden_guard/m14_candidate.tscn")
	if not scene is PackedScene:verify(false,"M14真实候选场景加载");write_report(false);quit(1);return
	host=scene.instantiate();root.add_child(host);current_scene=host
	var started:=Time.get_ticks_msec()
	while (not is_instance_valid(host.app) or host.app.model==null or not is_instance_valid(host.app.main_view) or host.loading) and not host.blocked and Time.get_ticks_msec()-started<25000:
		var enter:=player_menu_button()
		if enter!=null:await click_control(enter)
		await frames(2)
	if host.blocked or host.loading or not is_instance_valid(host.app) or host.app.model==null or not is_instance_valid(host.app.main_view):
		verify(false,"候选主菜单进入实际主线");write_report(false);quit(1);return
	app=host.app;await frames(8)
	var keep:=player_menu_button()
	if keep!=null:await click_control(keep)
	var m=app.model
	opening={"id":m.m3_level_id(),"actual_user_dir":ProjectSettings.globalize_path("user://"),"initial_wallet":m.state.profile.coins,"cleared":m.state.profile.cleared.duplicate(),"engine":Engine.get_version_info(),"host":host.get_script().resource_path,"model":m.get_script().resource_path}
	if stress:
		verify(opening.id=="G143","同条件 G143 C档")
		var pr=load("res://tests/m14_pressure_probe.gd")
		if pr==null:verify(false,"M14性能探针加载")
		elif failures.is_empty():await pr.run(self,18 if task=="pressure18" else 24)
	elif task=="opening":
		await shot("opening");app.show_levels();await frames(6);await shot("levels")
		verify(app.modal_open and is_instance_valid(app.modal.find_child("CampaignLevel_G001",true,false)),"真实关卡选择")
	else:await observe_game()
	write_report(failures.is_empty());quit(0 if failures.is_empty() else 1)
func observe_game()->void:
	verify(false,"该专项需使用完整的实际业务驱动")
