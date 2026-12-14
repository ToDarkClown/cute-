extends "../X01/observe.gd"
# Both the pre-change reproduction and its comparison use this same script.
func probe_only() -> void:
	fixture_base()
	menu_ui.settings()
	check(menu_ui.body.find_child("FocusOpen",true,false)!=null,"pet user timer entry")
	app.close_modal()
	pet.start_focus(25)
	var deadline:int=pet.focus_deadline
	check(deadline>Time.get_ticks_msec(),"existing timer is active")
	to_typing("pending focus")
	menu_ui.settings()
	check(menu_ui.body.find_child("FocusOpen",true,false)!=null,"typing user timer entry")
	app.close_modal()
	app.sync_typing_input(true)
	subscribe()
	menu_go(false)
	pet=app.desktop_view.pet_life
	check(pet.focus_deadline==deadline,"deadline survives both menu switches")
	pairs.append({"running_before":deadline>0,"running_after":pet.focus_deadline>0,"same":pet.focus_deadline==deadline})

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args or args.size()<3 or not "S6-X02-" in ProjectSettings.globalize_path("user://"):
		quit(2)
		return
	output = args[0].get_base_dir()
	phase_name=args[1]
	if phase_name=="matrix":
		verify_legacy_matrix(args[0])
		return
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
	if phase_name=="probe":
		probe_only()
	else:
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
	menu_ui=null
	app.queue_free()
	await process_frame
	await process_frame
	if phase_name.begins_with("native"):
		await create_timer(.25).timeout
	check(not is_instance_valid(app) and fx.worker==null and fx.commands_pending==0 and not fx.ready and fx.stops==fx.starts,"normal exit disposes last endpoint")
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"mode":phase_name,"starts":fx.starts,"stops":fx.stops,
			"pairs":pairs,"labels":labels,"app_before_close":live_before_quit,"worker_live":fx.worker!=null,"capture":"closed_loop_only"},"\t"))
	f.close()
	print("X02 ",phase_name," ",assertions," checks; starts ",fx.starts," stops ",fx.stops," pairs ",pairs.size()," errors ",failures.slice(0,12))
	quit(0 if failures.is_empty() else 1)

