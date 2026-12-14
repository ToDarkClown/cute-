extends "../X01/observe.gd"

class ManualClock extends "res://scripts/garden_guard/s6_focus_session.gd":
	var at_ms:=100000
	var shown:=0
	var consumed:=0
	func now_ms()->int:
		return at_ms
	func take_due(enabled:bool)->bool:
		var was:=active()
		var once:=super.take_due(enabled)
		if once:shown+=1
		if was and not active():consumed+=1
		return once

var shared:=ManualClock.new()
var desk_view:Control
const CURSOR:=Vector2(156,97)
var source_ledger:Dictionary
func focus_ledger()->Dictionary:
	var values:=ledger()
	values["sleep"]=camp.sleep
	values["preference"]=camp.pet_life.mode
	values["chosen"]=camp.selected_companion_id
	return values

func switch_to(writing:bool)->void:
	check(app.typing_mode()!=writing,"actual change requested")
	var cutoff:=shared.deadline
	var paused_left:=shared.paused_ms
	menu_go(writing)
	if writing:
		subscribe()
	else:
		pet=desk_view.pet_life
		check(worker_closed(),"no worker after leaving")
	check(desk_view.focus_session==shared and shared.deadline==cutoff and shared.paused_ms==paused_left,"unchanged deadline / pause")
	check(focus_ledger()==source_ledger,"switch did not mutate mode, ownership, sleep or rewards")

func lock_motion()->void:
	pet=desk_view.pet_life
	pet.interrupt()
	pet.remaining=300.0
	pet.rng.seed=166
	for key in pet.scheduled:pet.scheduled[key]=INF
	pet.last_input=2.0
	pet.state="idle"
	pet.life.activity="natural"
	app.model.camp_goals.animate("idle")

func visual_step(count:int=1,low:bool=false)->void:
	for i in count:
		if app.typing_mode():
			desk_view.advance_typing_frame(1.0/60.0,CURSOR,low,settings.reduced_motion)
		else:
			pet.advance(1.0/60.0,false,false)

func current_cue()->float:
	return desk_view.typing_view.focus_done if app.typing_mode() else pet.focus_done

func action(key:String)->void:
	var previous:bool=app.typing_mode()
	if previous:menu_ui.show_typing()
	else:menu_ui.show_pet()
	var prefs:=component("桌宠设置")
	check(prefs!=null,"preferences available")
	if not prefs:return
	prefs.pressed.emit()
	var launch_button:=menu_ui.body.find_child("FocusOpen",true,false) as Button
	check(launch_button!=null and not launch_button.disabled,"timer entry")
	if not launch_button:return
	launch_button.pressed.emit()
	var control:=menu_ui.body.find_child(key,true,false) as Button
	check(control!=null and not control.disabled,"menu "+key)
	if control!=null and not control.disabled:control.pressed.emit()
	if app.modal_open:app.close_modal()
	if previous:
		app.sync_typing_input(true)
		subscribe()
	check(previous==app.typing_mode(),"timer menu never switches mode")
	check(focus_ledger()==source_ledger,"menu independent of sleep, property and mode")

func begin_from_menu(minutes:int)->void:
	check(not shared.active(),"no previous session pending")
	action("FocusStart"+str(minutes))
	check(shared.active() and shared.remaining_ms()==minutes*60000,"chooses "+str(minutes)+" minutes")
	check(not shared.start(1) and shared.remaining_ms()==minutes*60000,"no stacking or implicit restart")

func expire(low:bool=false)->void:
	var n:=shared.shown
	var endpoint:Object=fx.worker
	var worker_live:bool=app.typing_listening
	var start:Vector2i=app.companion_window.position
	var polygon=desk_view.input_polygon()
	shared.at_ms=shared.deadline-1
	visual_step(6,low)
	check(shared.shown==n and shared.active() and current_cue()==0,"no early finish")
	shared.at_ms+=1
	visual_step(6,low)
	check(shared.shown==n+1 and not shared.active() and current_cue()>0,"deadline consumed once")
	visual_step(39,low)
	check(shared.shown==n+1 and fx.worker==endpoint and app.typing_listening==worker_live and not app.modal_open,"same endpoint and no modal")
	check(app.companion_window.position==start and polygon==desk_view.input_polygon(),"same hit surface and position")
	check(focus_ledger()==source_ledger,"no state change at deadline")
	pairs.append({"tag":"finish","mode":app.model.state.mode,"motion":not settings.reduced_motion,"once":shared.shown,"low":low,"time":shared.at_ms})

func settle()->void:
	var n:=shared.shown
	visual_step(270)
	check(shared.shown==n and current_cue()==0 and not shared.active(),"no repeating notification or body motion")

func test_pause()->void:
	begin_from_menu(25)
	shared.at_ms+=17445
	action("FocusPause")
	check(shared.deadline==0 and shared.paused_ms==1482555,"pause keeps exact fractional second")
	shared.at_ms+=7200000
	switch_to(true)
	app.companion_window.position=TYPING_AT
	app.commit("","",false)
	visual_step(12)
	check(shared.remaining_ms()==1482555 and shared.shown==0,"minutes pass without a reminder while paused")
	action("FocusPause")
	var target:=shared.at_ms+1482555
	check(shared.deadline==target and shared.paused_ms==0,"resumes at unrounded remainder")
	for i in 2:
		shared.at_ms+=236
		switch_to(false)
		switch_to(true)
		check(shared.deadline==target,"one common cutoff")
	app.paused=true
	visual_step(100)
	var view:Control=desk_view.typing_view
	var last:float=view.last_activity
	expire(true)
	check(view.focus_rest and view.sleep_mix>.95 and view.last_activity==last and view.quiet_time()<10.0,"temporary desk rest independent of five-minute idle")
	var old:int=view.strike_sequence
	app.dispatch_typing_events(PackedInt32Array([30,2049]))
	visual_step(1)
	check(view.strike_sequence>old and view.mouse_buttons>0 and not view.held.is_empty() and not view.focus_rest,"first real packet wins over gesture")
	app.dispatch_typing_events(PackedInt32Array([30|view.RELEASE,2050]))
	visual_step(35)
	check(view.held.is_empty() and view.mouse_buttons==0 and view.sleep_mix==0,"immediate normal recovery")
	switch_to(false)
	check(current_cue()==0 and shared.shown==1,"old notice not copied back")
	lock_motion()
	visual_step(6)
	check(shared.shown==1,"no replay after switch")
	app.paused=false

func test_hidden(writing:bool,reason:String)->void:
	if app.typing_mode()!=writing:switch_to(writing)
	begin_from_menu(15 if writing else 45)
	var n:=shared.shown
	if reason=="menu":
		menu_ui.settings()
	elif reason=="tray":
		app.minimized_to_tray=true
		app.apply_mode()
	else:
		app.overlay_hidden=true
		app.apply_mode()
	shared.at_ms=shared.deadline+3600000
	for i in 5:
		check(not desk_view.take_focus_notice(),"no hidden completion: "+reason)
	check(shared.shown==n and shared.active(),"hidden never consumes: "+reason)
	if reason=="menu":app.close_modal()
	elif reason=="tray":app.restore_from_tray()
	else:
		app.overlay_hidden=false
		app.apply_mode()
	if writing:
		app.sync_typing_input(true)
		subscribe()
	else:lock_motion()
	visual_step(4)
	check(shared.shown==n+1 and current_cue()>0 and not shared.active(),"one on return: "+reason)
	pairs.append({"tag":reason,"mode":app.model.state.mode,"one_after_show":shared.shown})
	app.minimized_to_tray=true
	app.apply_mode()
	app.restore_from_tray()
	if writing:subscribe()
	visual_step(5)
	check(shared.shown==n+1 and current_cue()==0,"second return has no cue: "+reason)

func test_actors()->void:
	for actor in ["claude","deepseek","fog"]:
		if actor not in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(actor)
		source_ledger=focus_ledger()
		check(app.select_typing_companion(actor),"valid isolated typing actor")
		var view:Control=desk_view.typing_view
		begin_from_menu(15)
		visual_step(90)
		expire()
		visual_step(61)
		check(view.actor_id==actor and (view.cloud_fold>.98 if actor=="fog" else view.chicken_nap>.98 if actor=="deepseek" else view.sleep_mix>.98),actor+" desk pose")
		settle()
		check(view.sleep_mix==0 and view.chicken_nap==0 and view.cloud_fold==0,"actor recovers: "+actor)
	# Anonymous action remains anonymous and never has to wait for the nap.
	app.set_typing_key_feedback(false)
	begin_from_menu(25)
	app.dispatch_typing_events(PackedInt32Array([30]))
	expire()
	check(not desk_view.typing_view.focus_rest and desk_view.typing_view.anonymous_held and not app.typing_rhythm_held.is_empty() and desk_view.typing_view.held.is_empty(),"active anonymous input controls the pose")
	app.dispatch_typing_events(PackedInt32Array([30|desk_view.typing_view.RELEASE]))
	settle()
	app.set_typing_key_feedback(true)
	app.select_typing_companion("claude")
	app.model.state.profile.unlocked.erase("fog")
	source_ledger=focus_ledger()

func test_controls()->void:
	if not app.typing_mode():switch_to(true)
	var n:=shared.shown
	begin_from_menu(45)
	action("FocusCancel")
	shared.at_ms+=3000000
	visual_step(10)
	check(not shared.active() and shared.shown==n and current_cue()==0,"cancel no wake")
	begin_from_menu(25)
	action("FocusReminder")
	check(not settings.focus_reminder and shared.active(),"muting notice doesn't cancel timer")
	shared.at_ms=shared.deadline
	visual_step(10)
	check(not shared.active() and shared.shown==n and current_cue()==0,"silent finish")
	begin_from_menu(15)
	shared.at_ms=shared.deadline+1
	action("FocusReminder")
	visual_step(5)
	check(settings.focus_reminder and not shared.active() and shared.shown==n,"never announce expired muted session")
	for writing:bool in [true,false]:
		if app.typing_mode()!=writing:switch_to(writing)
		settings.reduced_motion=true
		begin_from_menu(15)
		if not writing:lock_motion()
		visual_step(60)
		expire()
		if writing:check(desk_view.typing_view.sleep_mix==0 and not desk_view.typing_view.focus_rest,"static typing cue")
		else:check(pet.motion.motion_root.scale==Vector2.ONE and not pet.focus_stretch,"static companion cue")
		settle()
		settings.reduced_motion=false
	begin_from_menu(25)
	shared.at_ms+=15000
	var expected:=shared.deadline
	desk_view.rebuild()
	pet=desk_view.pet_life
	check(shared.deadline==expected and pet.focus_deadline==expected,"actor rebuild keeps cutoff")
	lock_motion()
	expire()
	check(pet.motion.motion_root.scale.y>1.1 and pet.state=="idle","planted stretch")
	settle()
	check(pet.motion.motion_root.scale==Vector2.ONE,"planted stretch resets")
	# Do not start a gesture while a player is placing furniture. No real mouse.
	begin_from_menu(15)
	lock_motion()
	app.desk_furniture.grabbed="cushion"
	expire()
	check(not pet.focus_stretch and pet.motion.motion_root.scale==Vector2.ONE and app.desk_furniture.grabbed=="cushion","furniture drag takes priority")
	app.desk_furniture.grabbed=""
	settle()
	# If an active stretch is interrupted, one frame must return the body.
	begin_from_menu(25)
	lock_motion()
	expire()
	pet.advance(1.0/60.0,true,false)
	check(not pet.focus_stretch and pet.motion.motion_root.scale==Vector2.ONE and current_cue()>0,"dragging interrupts gesture without adding a prompt")
	settle()
	for target in ["garden","main"]:
		begin_from_menu(25)
		app.switch_mode(target)
		check(not shared.active(),"cancel on leaving desktop: "+target)
		app.switch_mode("pet")
		pet=desk_view.pet_life
		check(shared.remaining_ms()==0 and current_cue()==0,"no reminder after return: "+target)

func show_stage(label:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	var win:Window=app.companion_window
	var image:=win.get_texture().get_image()
	check(win.unfocusable and not win.has_focus() and not app.companion_menu.visible and not app.modal_open,"unfocused "+label)
	check(image.get_used_rect().has_area() and image.save_png(output.path_join(label+".png"))==OK,"own viewport "+label)
	pairs.append({"tag":label,"bounds":image.get_used_rect(),"hint":current_cue()>0,"mode":app.model.state.mode})

func native_pose()->void:
	var writing:bool=app.typing_mode()
	check(writing==(phase_name=="native_typing"),"saved mode")
	begin_from_menu(25)
	switch_to(not writing)
	switch_to(writing)
	if not writing:lock_motion()
	visual_step(90)
	await show_stage("before")
	expire()
	if writing:check(desk_view.typing_view.sleep_mix>.95,"cat lays down")
	else:check(pet.motion.motion_root.scale.y>1.1,"chicken stretches")
	await show_stage("due")
	settle()
	await show_stage("after")
	settings.reduced_motion=true
	begin_from_menu(15)
	if not writing:lock_motion()
	visual_step(90)
	expire(true)
	await show_stage("still")
	if writing:check(desk_view.typing_view.sleep_mix==0 and not desk_view.typing_view.focus_rest,"cat still")
	else:check(pet.motion.motion_root.scale==Vector2.ONE,"chicken still")
	settings.reduced_motion=false
	settle()
	switch_to(not writing)

func series() -> void:
	desk_view=app.desktop_view
	check(not desk_view.focus_session.active(),"no restored timer or notification")
	desk_view.focus_session=shared
	if phase_name=="write":
		fixture_base()
	elif app.typing_mode():subscribe()
	source_ledger=focus_ledger()
	if phase_name=="write":
		check(not settings.has("focus_reminder"),"migration-free default")
		test_pause()
		for writing:bool in [false,true]:
			for where in ["menu","tray","fullscreen"]:test_hidden(writing,where)
		test_actors()
		test_controls()
		check(settings.focus_reminder and focus_ledger()==source_ledger,"enabled notice; no account changes")
		begin_from_menu(45)
		check(shared.active(),"quit while running")
	elif phase_name=="reboot":
		check(settings.focus_reminder and not app.typing_mode(),"enabled toggled preference survives actual restart")
		for test_value in ["on",1,null]:
			var invalid:Dictionary=app.model.state.duplicate(true)
			invalid.settings.focus_reminder=test_value
			check(not app.store.valid(invalid),"invalid explicit flag rejected")
		var prior:Dictionary=app.model.state.duplicate(true)
		prior.settings.erase("focus_reminder")
		check(app.store.valid(prior),"old settings compatible")
		switch_to(true)
		begin_from_menu(15)
		action("FocusReminder")
		action("FocusPause")
		check(shared.paused_ms>0 and not settings.focus_reminder,"exit paused with notice muted")
	elif phase_name=="reminder_off":
		check(not settings.focus_reminder and app.typing_mode(),"mute restores independently")
		switch_to(false)
		begin_from_menu(25)
		shared.at_ms=shared.deadline+1
		visual_step(7)
		check(not shared.active() and shared.shown==0 and current_cue()==0,"silent in either mode after disk restart")
	elif phase_name.begins_with("native"):
		await native_pose()
	check(focus_ledger()==source_ledger,"final ownership, garden, sleep and awards")
	app.commit("","",false)
	await synced()
	var disk:Dictionary=app.store.load_state()
	check(not app.store.blocked and app.store.error.is_empty() and disk.settings.get("focus_reminder",true)==settings.get("focus_reminder",true),"preference written and re-read")
	for key in ["focus_left","focus_deadline","paused_ms","focus_done","focus_session","focus_count","focus_history"]:
		check(not disk.settings.has(key) and not disk.camp.pet_life.has(key),"no resume or tracking state: "+key)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args or args.size()<3 or not "S6-X02-" in ProjectSettings.globalize_path("user://"):
		quit(2)
		return
	output = args[0].get_base_dir()
	phase_name=args[1]
	if DisplayServer.get_name()!="headless":
		root.unfocusable=true
		root.mode=Window.MODE_MINIMIZED
	app=load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key=NoKeys.new()
	fx=ClosedLoop.new()
	app.typing_input=fx
	root.add_child(app)
	# No outside cursor or evolving farm time. The real App startup runs,
	# then drive only the app's own worker poll, scene and save operations.
	app.set_process(false)
	app.desktop_view.set_process(false)
	while app.startup_restoring:
		await process_frame
	if app.store.blocked:
		push_error(app.store.error)
		quit(1)
		return
	camp=app.model.state.camp
	settings=app.model.state.settings
	desk=app.desk_furniture
	pet=app.desktop_view.pet_life
	menu_ui=app.s4_menu.pet_menu_ui()
	check(app.store.folder=="user://test_garden_guard_s5" and app.boss_key.runner.is_empty() and fx.process_id==0,"isolated profile, no real input process")
	await series()
	await synced()
	if phase_name.begins_with("native"):
		# _process is suspended to exclude user inputs and farming. Let the
		# pre-existing async cover loads and menu animations settle as well.
		app.poll_arcade_covers(true)
		app.audio.stop_all()
		await create_timer(.65).timeout
		check(app.arcade_cover_requests.is_empty() and not app.companion_menu.visible and not app.companion_window.has_focus(),"no trailing activation or undecoded request")
	var live_before_quit:=fx.worker!=null
	var prior:=shared.shown
	menu_ui=null
	app.queue_free()
	await process_frame
	await process_frame
	if phase_name.begins_with("native"):
		await create_timer(.25).timeout
	check(not is_instance_valid(app) and fx.worker==null and fx.commands_pending==0 and not fx.ready and fx.stops==fx.starts,"normal exit disposes last endpoint")
	shared.at_ms+=86400000
	check(not shared.active() and not shared.take_due(true) and shared.shown==prior,"shutdown leaves no pending notice")
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"mode":phase_name,"starts":fx.starts,"stops":fx.stops,
			"shown":shared.shown,"consumed":shared.consumed,"pairs":pairs,"labels":labels,"app_before_close":live_before_quit,"worker_live":fx.worker!=null,"capture":"closed_loop_only"},"\t"))
	f.close()
	print("X02 ",phase_name," ",assertions," checks; starts ",fx.starts," stops ",fx.stops," pairs ",pairs.size()," errors ",failures.slice(0,12))
	quit(0 if failures.is_empty() else 1)
