extends SceneTree
## Player entry and a bounded smoke path using the same AppScene, scene input and code.
const AppScene = preload("res://scenes/garden_guard/app.tscn")
const Original = preload("res://scripts/garden_guard/model.gd")
const Session = preload("res://tests/rework_trial_session.gd")
const TrialUI = preload("res://tests/rework_ui.gd")
const Growth = preload("res://scripts/garden_guard/s7_growth_profiles.gd")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var app
var report_path := ""
var failures := []
var observations := []
var opening := {}
var probe := false
var original := false

func _initialize() -> void:
	call_deferred("run")

func workspace_tmp() -> String:
	var game_root:=ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/")
	return game_root.get_base_dir().path_join("tmp").simplify_path()

func isolated() -> bool:
	var trial_parent := ""
	for key in ["APPDATA", "LOCALAPPDATA", "TEMP", "TMP"]:
		var path := OS.get_environment(key).replace("\\","/").simplify_path()
		if not path.is_absolute_path() or path.get_file().to_lower()!=key.to_lower():
			return false
		var parent := path.get_base_dir()
		if not parent.get_file().begins_with("s5_rework_play_") or not DirAccess.dir_exists_absolute(path):
			return false
		if trial_parent!="" and parent!=trial_parent:return false
		trial_parent=parent
	return trial_parent.get_base_dir().nocasecmp_to(workspace_tmp())==0

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args or "--preview" not in args or "--rework" not in args or not isolated():
		push_error("请用 tools/play_rework 启动：需要明确开关和四个独立的临时目录。")
		quit(2)
		return
	report_path=args[0].replace("\\","/").simplify_path()
	var evidence_root := workspace_tmp().path_join("checks")+"/"
	if not report_path.to_lower().begins_with(evidence_root.to_lower()) or report_path.get_file()!="rework_play.json":
		push_error("隔离证据路径不合法。")
		quit(2)
		return
	probe="--probe" in args
	original="--original" in args
	var id := "G001"
	for arg in args:
		if arg.begins_with("--rework-level="):id=arg.trim_prefix("--rework-level=")
	var profile:="C"
	var fixed:=-1
	for arg in args:
		if arg.begins_with("--growth-profile="):profile=arg.trim_prefix("--growth-profile=")
		if arg.begins_with("--seed="):fixed=int(arg.trim_prefix("--seed="))
	var m1_mode:=""
	for arg in args:
		if arg.begins_with("--m1="):m1_mode=arg.trim_prefix("--m1=")
	if not m1_mode.is_empty() and (id!="G134" or original or m1_mode not in ["original-road","new-road"]):
		push_error("M1 只接受 G134 的原道路或新道路隔离样板");quit(2);return
	var m=Original.new() if original else (load("res://tests/m1_g134_session.gd").new() if m1_mode!="" else Session.new())
	if m1_mode!="":
		m.m1_mode=m1_mode
		m.m2_enabled="--m2" in args
	if not m.campaign.entries.has(id) or (not original and not m.enable_trial_session()):
		push_error("未找到正式主线关卡或缺少试验开关："+id)
		quit(2)
		return
	# A representative preview grants only prior clears and purchases from the existing C profile.
	# Never set growth_preview or mark the requested stage cleared: both alter genuine retry behavior.
	if original and fixed>=0:m.state.mission_counter=fixed
	if id!="G001":
		var predecessors: Array=m.campaign.predecessors(id)
		for prior in predecessors:
			m.state.profile.cleared.append(prior)
			m.unlock_clear(prior)
		Growth.install(m,profile,predecessors.size())
	if not m.start_mission(false,id) or (not original and not m.active()):
		push_error("无法开始："+id)
		quit(2)
		return
	if id!="G001":m.state.settings.tutorial=false
	Engine.max_fps=60
	app=AppScene.instantiate()
	app.model=m
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	root.add_child(app)
	if not original:TrialUI.install(app)
	await frames(18)
	root.title="守住萝卜田 · %s · 隔离试玩（关窗不保存）" % ["原版对照" if original else "进化主线"]
	app.focused=true
	var b=m.state.battle
	opening={"level":id,"original":original,"prior_clears":m.state.profile.cleared.size(),"phase":b.phase,"waves":m.level().waves.size(),
		"t10_flags":Array(args).filter(func(k):return k.begins_with("--t10-") or k.begins_with("--ranged=")),
		"r2_flags":Array(args).filter(func(k):return k.begins_with("--r2-")),
		"fixed_input":fixed,"seed":b.seed,"growth_profile":profile,"capacity":0 if original else m.capacity(),"treasure_count":0 if original else m.points.size(),"recruits":b.campaign_recruits.duplicate(),
		"wallet":"session only","isolated_path":OS.get_environment("APPDATA"),"mode":"viewport input with accelerated model ticks" if probe else "manual"}
	if m1_mode!="":
		opening.m1_mode=m1_mode
		opening.m2_enabled=m.m2_enabled
		opening.layout_revision=m.m1_layout().get("revision","")
		verify(m.m1_active(),"M1 runtime geometry installed")
	verify(b.phase=="prep" and b.wave==0 and b.guardians.is_empty() and b.level==id,"fresh prebattle empty formation")
	verify(id not in m.state.profile.cleared,"requested mission not marked complete")
	verify(app.preview and m.allow_campaign_defeat_rewards==false,"preview persistence fence")
	write_report(false)
	if not probe:return
	if "--m2-life" in args:
		await load("res://tests/m2_g134_lifecycle.gd").run(self)
	elif "--m2-gallery" in args:
		await load("res://tests/m2_g134_gallery.gd").run(self)
	elif "--m1-gallery" in args:
		await load("res://tests/m1_g134_gallery.gd").run(self)
	elif "--r2-chest-gallery" in args:
		app.set_process(false);root.size=Vector2i(1280,720)
		await load("res://tests/rework_r2_treasure_gallery.gd").run(self)
	elif "--r2-impact-gallery" in args:await load("res://tests/t10_fx_gallery.gd").run_weight(self)
	elif "--pressure-gallery" in args:await load("res://tests/t10_pressure_gallery.gd").run(self)
	elif "--r2-contact-test" in args:await load("res://tests/rework_r2_contacts_test.gd").run(self)
	elif "--fx-edges" in args:await load("res://tests/t10_fx_edge_gallery.gd").run(self)
	elif "--fx-gallery" in args or "--five-fx-gallery" in args:
		if "--fx-gallery" in args:
			await load("res://tests/t10_fx_gallery.gd").run(self)
			await load("res://tests/t10_fx_route_gallery.gd").run(self)
		if ResourceLoader.exists("res://tests/t10_fx_gallery_more.gd"):await load("res://tests/t10_fx_gallery_more.gd").run(self)
	else:await verify_view(id)
	write_report(true)
	quit(0 if failures.is_empty() else 1)

func verify(ok: bool, label: String) -> void:
	observations.append({"check":label,"ok":ok})
	if not ok:failures.append(label);push_error(label)

func write_report(complete: bool) -> void:
	var f := FileAccess.open(report_path,FileAccess.WRITE)
	if not f:
		push_error("无法写入试玩证据");quit(2);return
	f.store_string(JSON.stringify({"complete":complete,"ready":opening,"steps":observations,"failures":failures},"\t"))
	f.close()

func frames(n: int) -> void:
	for _i in n:await process_frame

func click_point(pos: Vector2, button: MouseButton=MOUSE_BUTTON_LEFT) -> void:
	var motion:=InputEventMouseMotion.new()
	motion.position=pos;motion.global_position=pos
	root.push_input(motion,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=pos;e.global_position=pos;e.button_index=button;e.pressed=down
		root.push_input(e,true)
		await process_frame
	await frames(4)

func click_control(c: Control) -> void:
	if is_instance_valid(c):
		await click_point(c.get_global_transform_with_canvas()*(c.size/2.0))

func shot(name_: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	verify(root.get_texture().get_image().save_png(report_path.get_base_dir().path_join(name_+".png"))==OK,"screenshot "+name_)

func verify_view(id: String) -> void:
	var m=app.model
	var b=m.state.battle
	await shot("01-opening")
	var plaque=app.main_view.find_child("LevelPlaque",true,false)
	await click_control(plaque)
	var card=app.content_body.find_child("CampaignLevel_"+id,true,false) if is_instance_valid(app.content_body) else null
	verify(app.modal_open and is_instance_valid(card),"open native level picker on current stage")
	if not is_instance_valid(card):return
	await shot("02-picker")
	await click_control(card)
	verify(not app.modal_open and is_same(b,m.state.battle),"choose current stage keeps the same attempt")
	if id=="G201" and not original and m.t10_r2_escort and DisplayServer.get_name()!="headless":
		const EscortGalleryPath = "res://tests/t10_r2_escort_gallery.gd"
		if ResourceLoader.exists(EscortGalleryPath):
			await load(EscortGalleryPath).run(self)
			return
	if id=="G134" and not original and (m.t10_growth or not (m.t10_waves or m.t10_fx or m.t10_ranged!="base")):
		await load("res://tests/rework_ui_journey.gd").exercise(self,id)
		return
	if id!="G001":return
	# G001 has an intentionally short two-wave tutorial, no pre-unlocked successors or routes.
	for i in b.plots.size():
		if not m.mature(i):continue
		var old_food:int=b.food
		await click_control(app.main_view.plot_buttons[i])
		verify(b.food>old_food and b.plots[i]==-1,"harvest via field control")
		await click_control(app.main_view.plot_buttons[i])
		verify(b.plots[i]>=0,"plant via same field control")
		break
	for actor in ["bigmouth","bigmouth","healer"]:
		var idx: int=m.map_data().pads.size()-1
		var pick: int=-1
		while idx>=0:
			if m.placement_error(actor,idx).is_empty():pick=idx;break
			idx-=1
		if pick<0:continue
		for button in app.main_view.guard_buttons:
			if button.actor_id!=actor:continue
			await click_control(button)
			break
		var count: int=b.guardians.size()
		await click_point(app.main_view.board.get_global_transform_with_canvas()*m.pad_position(pick))
		verify(b.guardians.size()==count+1,"recruit via roster and grass pad "+actor)
		if b.guardians.size()==count:return
	verify(not b.guardians.is_empty(),"field roster")
	for wave in m.level().waves.size():
		await click_control(app.main_view.start)
		verify(b.phase=="battle","start wave "+str(wave+1))
		if b.phase!="battle":return
		app.paused=true
		for tick_ in 5000:
			if b.phase!="battle":break
			m.tick()
		observations.append({"wave":wave+1,"phase":b.phase,"hp":b.hp,"food":b.food})
		m.events.clear()
		app.main_view.rebuild()
		if b.phase=="defeat":break
		if b.phase=="prep":await frames(4)
	verify(b.phase=="victory","G001 real wave simulation won")
	if b.phase!="victory":return
	app.show_result()
	await frames(8)
	await shot("03-victory")
	var next=app.modal_actions.find_child("ResultContinue",true,false)
	verify(is_instance_valid(next),"result has next stage")
	if not is_instance_valid(next):return
	await click_control(next)
	if app.modal_open:
		var enter=app.modal_actions.find_child("S72BeginDeployment",true,false)
		if is_instance_valid(enter):await click_control(enter)
	verify(m.state.battle.level=="G002" and m.state.battle.phase=="prep","next via player result button, G002 prep")
	if not original:
		verify(m.active() and m.rework_level=="G002" and m.chosen_routes.is_empty(),"new mission rebind without route carry")
	verify("G001" in m.state.profile.cleared and "G002" not in m.state.profile.cleared,"only the genuinely won stage marked clear")
	await shot("04-next")

