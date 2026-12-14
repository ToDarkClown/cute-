extends SceneTree
## Unmodified app scene. Inputs are synthetic; no desktop capture service.
const App := preload("res://scenes/garden_guard/app.tscn")
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const CENTER := Vector2(135,90)
const IDS := ["claude","fog","deepseek"]
const LEVEL := "typing_feedback_level"
const LEVELS := ["simple","standard","rich"]
var app: Node
var view: Control
var menu: RefCounted
var checks := 0
var errors := []
var traces := []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok and errors.size()<30:
		errors.append(label)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--test-user") or DisplayServer.get_name()!="headless" or not "S6-T15a-" in ProjectSettings.globalize_path("user://"):
		quit(2)
		return
	app=App.instantiate()
	root.add_child(app)
	while app.startup_restoring:
		await process_frame
	if app.store.blocked:
		push_error("Isolated fixture blocked: "+app.store.error)
		quit(1)
		return
	var mode: String=args[1]
	check(app.typing_input.worker==null and app.store.folder=="user://test_garden_guard_s5","isolated, no worker")
	if mode=="write":
		check(app.model.state.settings.get(LEVEL)=="standard","fresh standard")
		app.switch_mode("typing")
	else:
		check(app.typing_mode(),"restored mode")
	view=app.desktop_view.typing_view
	menu=app.s4_menu.pet_menu_ui()
	if mode=="write":
		check(view.feedback_level=="standard" and view.key_feedback,"fresh view")
		await settle()
		test_migration()
		await menu_path()
		await settle()
		check(not app.model.state.settings.typing_key_feedback,"anonymous remains off")
		app.close_modal()
		await settle()
		var original_actor: String=view.actor_id
		var profile: Dictionary=app.model.state.profile.duplicate(true)
		var camp: Dictionary=app.model.state.camp.duplicate(true)
		var old_save: int=app.model.state.save_sequence
		for actor in IDS:
			check(view.set_actor(app.art,actor),"test actor")
			for id in LEVELS:
				for exact in [false,true]:
					# Mirror the permission field for packet dispatch within
					# the fixture. Restore before any UI frame or save.
					app.model.state.settings.typing_key_feedback=exact
					view.set_key_feedback(exact)
					view.set_feedback_level(id)
					behavior(id,exact)
		app.model.state.settings.typing_key_feedback=false
		view.set_key_feedback(false)
		view.set_actor(app.art,original_actor)
		view.set_feedback_level("rich")
		check(app.model.state.camp==camp and app.model.state.profile==profile,"no companion or progression writes")
		check(app.pending_save.is_empty() and app.save_thread==null and app.model.state.save_sequence==old_save,"no effect saves")
		var disk=app.store.load_state()
		check(disk is Dictionary and disk.settings.get(LEVEL)=="rich" and not disk.settings.typing_key_feedback,"rich on disk")
	else:
		var expected: String=mode if mode!="legacy" else "standard"
		var config: Dictionary=app.model.state.settings
		check(config.get(LEVEL)==expected and is_instance_valid(view) and view.feedback_level==expected,"actual process restart "+mode)
		check(not config.typing_key_feedback and not view.key_feedback and config.typing_mute,"permission & mute independent")
		menu.settings()
		await process_frame
		verify_segments(expected)
		if mode=="rich":
			press_level("simple")
			await settle()
			var disk=app.store.load_state()
			check(disk.settings.get(LEVEL)=="simple" and not disk.settings.typing_key_feedback,"simple on disk")
		app.close_modal()
	await settle()
	check(not app.save_failure and not app.store.blocked and app.typing_input.worker==null,"clean exit")
	var f:=FileAccess.open(args[0].path_join("result.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":checks,"failures":errors,"phase":mode,"traces":traces},"\t"))
	f.close()
	print("T15a ",mode," ",checks," traces ",traces.size()," errors ",errors)
	quit(0 if errors.is_empty() else 1)

func settle() -> void:
	for i in 200:
		app.poll_save()
		if app.save_thread==null and app.pending_save.is_empty():
			break
		await create_timer(.01).timeout
	check(app.save_thread==null and app.pending_save.is_empty() and not app.save_failure,"save complete")

func test_migration() -> void:
	var old=app.store.get_script().new()
	old.folder="user://t15a_generated_legacy"
	DirAccess.make_dir_recursive_absolute(old.folder)
	var original: Dictionary=app.model.state.duplicate(true)
	original.settings.typing_key_feedback=false
	original.settings.typing_locked=true
	original.settings.typing_mute=false
	original.settings.typing_volume=.43
	original.settings.pet_range="fixed"
	original.settings.pet_low_power=true
	original.settings.typing_companion_id="claude"
	for mode in ["main","pet","garden","typing"]:
		var sample: Dictionary=original.duplicate(true)
		sample.mode=mode
		sample.settings.erase(LEVEL)
		var file:=FileAccess.open(old.folder+"/save.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(sample,"\t",true,true))
		file.close()
		var before: Dictionary=old.read_file(old.folder+"/save.json")
		check(old.valid(before),"legacy valid before migration "+mode)
		var loaded=old.load_state()
		check(loaded is Dictionary and loaded.settings.get(LEVEL)=="standard","legacy default "+mode)
		if loaded is Dictionary:
			var expected: Dictionary=before.duplicate(true)
			expected.settings[LEVEL]="standard"
			check(loaded==app.model.migrate(expected),"only new preference "+mode)
			check(not loaded.settings.typing_key_feedback and loaded.settings.typing_locked and not loaded.settings.typing_mute and loaded.settings.pet_range=="fixed","legacy preferences")
		check(not old.read_file(old.folder+"/save.json").settings.has(LEVEL),"read-only fixture")
	for invalid in ["","RICH","other",false,1,[],{},null]:
		original.settings[LEVEL]=invalid
		check(not old.valid(original),"invalid level rejected")
	for good in LEVELS:
		original.settings[LEVEL]=good
		check(old.valid(original),"allowed level")
	original.settings.erase(LEVEL)
	original.settings.erase("typing_key_feedback")
	check(old.valid(original) and app.model.migrate(original).settings[LEVEL]=="standard" and app.model.migrate(original).settings.typing_key_feedback,"prior to both options")

func press_level(id: String) -> void:
	var node: Button=menu.body.find_child("Feedback_"+id,true,false)
	check(node!=null,"segment exists "+id)
	if node!=null:
		node.pressed.emit()

func verify_segments(id: String) -> void:
	for name in LEVELS:
		var b: Button=menu.body.find_child("Feedback_"+name,true,false)
		check(b!=null and b.accessibility_name.ends_with("已选")== (name==id),"selected "+name)
	check(app.model.state.settings.get(LEVEL)==id and view.feedback_level==id,"live preference "+id)

func menu_path() -> void:
	menu.show_typing()
	await process_frame
	var entry: Button
	for button in menu.body.find_children("*","Button",true,false):
		if button.text=="桌宠设置":
			entry=button
	check(entry!=null,"typing context entry")
	if entry==null:
		return
	entry.pressed.emit()
	await process_frame
	verify_segments("standard")
	app.remember_window()
	var before: Dictionary=app.model.state.settings.duplicate(true)
	var camp: Dictionary=app.model.state.camp.duplicate(true)
	var profile: Dictionary=app.model.state.profile.duplicate(true)
	for id in ["simple","rich","standard","simple"]:
		press_level(id)
		verify_segments(id)
		var expected: Dictionary=before.duplicate(true)
		expected[LEVEL]=id
		check(app.model.state.settings==expected,"no permissions/audio drift")
	check(app.model.state.profile==profile and app.model.state.camp==camp,"no life or wallet change")
	await settle()
	var seq: int=app.model.state.save_sequence
	press_level("simple")
	check(not app.set_typing_feedback_level("other") and app.model.state.save_sequence==seq and app.save_thread==null and app.pending_save.is_empty(),"no save on repeated or invalid")
	var key: Button
	for b in menu.body.find_children("*","Button",true,false):
		if b.text=="键位反馈":
			key=b
	check(key!=null,"existing permission control")
	if key!=null:
		key.pressed.emit()
	check(not view.key_feedback and view.feedback_level=="simple","independent permission")
	press_level("rich")
	verify_segments("rich")
	check(not view.key_feedback,"cannot re-enable")
	app.close_modal()
	app.switch_mode("pet")
	menu.settings()
	check(menu.body.find_child("TypingFeedbackLevel",true,false)==null and not app.set_typing_feedback_level("simple"),"not in pet")
	app.close_modal()
	app.switch_mode("typing")
	view=app.desktop_view.typing_view
	check(view.feedback_level=="rich" and not view.key_feedback,"mode re-entry")
	menu.settings()
	await process_frame
	verify_segments("rich")

func tick(span: float,low:=false) -> void:
	var n:=maxi(1,ceili(span/.02))
	for i in n:
		view.advance(span/n,CENTER,low)

func packet(seq: Array) -> void:
	app.dispatch_typing_events(PackedInt32Array(seq))

func behavior(level: String,exact: bool) -> void:
	view.reset()
	var simple:=level=="simple"
	var rich:=level=="rich"
	tick(.16)
	packet([28])
	check(view.held_keycaps.has("enter")==exact and view.bubbles.size()==(1 if exact and not simple else 0),"cap labels "+level)
	check((view.key_cue.kind!=0)==(exact and not simple),"precise gesture")
	tick(.03)
	check(view.accent_at<0,"wait until contact")
	tick(.0261)
	check((view.accent_at>=0)==rich,"single accent")
	var target: Vector2=view.key_contact(view.key_map[28],0) if exact else view.rhythm_targets[0]
	check(view.rendered_paw_tip(0,view.live_body_transform()).distance_to(target)<1.6,"visible contact")
	for i in 18:
		packet([28])
		tick(.05)
		check((view.strike_sequence==1 and view.held.size()==1) if exact else (view.strike_sequence==0 and view.next_rhythm_hand==1 and view.anonymous_held and view.strikes[1].is_empty()),"held key no extra strike")
	check(view.accent_at<0 and view.accent_side==-1,"hold no lingering light")
	packet([28|View.RELEASE])
	tick(.75)
	view.reset()
	var peak:=0
	var accents:=0
	var last: float=-1.0
	for i in 40:
		var k:=14 if i%2==0 else 1
		packet([k,k|View.RELEASE])
		tick(.075)
		peak=maxi(peak,view.bubbles.size())
		check(view.strikes.size()==2 and view.bubbles.size()<=4,"limited burst")
		if view.accent_at>=0 and view.accent_at!=last:
			check(last<0 or view.accent_at-last>=.35999,"cooldown")
			last=view.accent_at
			accents+=1
		if not exact:
			check(view.held.is_empty() and view.held_keycaps.is_empty() and view.bubbles.is_empty() and view.key_cue.kind==0,"anonymous")
	check((accents>=5 and accents<=9) if rich else accents==0,"bounded glints")
	check(peak==(4 if exact and not simple else 0),"label budget")
	check(view.cadence.lean==0 if simple else view.cadence.lean>.8,"lean")
	var row: Dictionary={"actor":view.actor_id,"level":level,"precise":exact,"labels":peak,"glints":accents,"lean":view.cadence.lean}
	tick(.9)
	check(view.accent_side==-1 and view.strikes==[{},{}] and view.bubbles.is_empty(),"no backlog")
	view.last_activity=view.clock-112.5
	check((view.stretch_amount()>.9)==(not simple),"stretch")
	var wheel: int=app.TypingInput.MOUSE_PACKET|64
	view.reset()
	for i in 96:
		packet([wheel])
	check((view.accent_side==1)==rich and view.wheel_direction==1,"wheel batch")
	tick(.48)
	check(view.accent_side==-1 and view.wheel_until<view.clock,"wheel drains")
	var pulses:=0
	last=-1.0
	for i in 240:
		packet([wheel if i%2==0 else app.TypingInput.MOUSE_PACKET|128])
		tick(.005)
		if view.accent_at>=0 and view.accent_at!=last:
			pulses+=1
			last=view.accent_at
	check(pulses==(4 if rich else 0),"wheel cadence")
	row["wheel"]=pulses
	traces.append(row)
	tick(.7)
	check(view.accent_at<0 and view.mouse_buttons==0,"wheel no backlog")
	view.reset()
	tick(.1,true)
	packet([28,28|View.RELEASE,wheel])
	tick(.0561,true)
	check(view.accent_side<0 and view.key_cue.kind==0 and view.bubbles.is_empty() and view.cadence.lean==0,"reduced override")
	tick(.47,true)
	view.reset()
	app.typing_rhythm_held.clear()
	app.desktop_view.overlay_visual_elapsed=0.0
	app.desktop_view.typing_cursor=CENTER
	for i in 900:
		app.desktop_view.advance_typing_frame(.0333333333,CENTER,true,false)
	check(view.idle_stage()==View.Idle.SCREEN and view.accent_side<0 and view.bubbles.is_empty(),"low power idle")
