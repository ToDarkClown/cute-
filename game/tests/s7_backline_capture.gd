extends "res://tests/s7_g100_contact_capture.gd"
## A native, isolated real-clock visual fixture. The full-run tests use s7_backline_pressure.
func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	evidence_dir = args[0].get_base_dir()
	movie = DisplayServer.get_name() != "headless"
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.store.folder = "user://thrower_capture_%s" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(15)
	check(app.boss_key.runner.is_empty() and app.typing_input.worker == null and not app.store.blocked,"isolated profile")
	setup_profile_c()
	app.model.state.profile.cleared = app.model.campaign.ids().slice(0,299)
	await set_window_extent(Vector2i(1280,720))
	await set_accessibility(false,false)
	for id in ["G112","G281"]:
		if args.size()>2 and args[1]!="--test-user":
			var candidate: Dictionary = app.model.Campaign.read_json(args[1].path_join(id+".json"))
			check(candidate.get("id","")==id, "candidate identity "+id)
			app.model.campaign.cached_levels[id] = candidate
			app.model.trial_level = id
		await contact_fixture(id)
	var out := FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"live":live,"screenshots":screenshots},"  "))
	out.close()
	print(assertions, " native checks ", failures)
	app.audio.stop_all()
	quit(int(not failures.is_empty()))

func contact_fixture(id: String) -> void:
	var b := await enter_official(id,id)
	var m: RefCounted = app.model
	check(b.level==id, "App mission "+id)
	if b.level!=id:return
	b.wave = 2 if id=="G112" else 1
	var queue:Array = m.wave_queue()
	var shots:Array=queue.filter(func(s):return s.enemy=="shell_thrower")
	check(shots.size()==1, id+" has one thrower")
	if shots.size()!=1:return
	var spawn:Dictionary=shots[0]
	check(m.place("bigmouth",5 if id=="G112" else 8) and m.place("healer",2 if id=="G112" else 1),"legal guard placements "+id)
	app.main_view.refresh()
	app.start_or_resume()
	app.paused = true
	check(b.phase=="battle", "battle start "+id)
	if b.phase!="battle":return
	app.clear_notice()
	app.dismiss_resource_floats()
	m.state.settings.main_speed_index = 0
	app.accumulator=0.0
	check(app.speed==1.0,"1x clock")
	while b.tick<spawn.at_tick-4 and b.phase=="battle":
		m.tick()
	sync_view_now()
	await frames(4)
	app.paused=false
	var start := Time.get_ticks_msec()
	var marks := {}
	while b.phase=="battle" and Time.get_ticks_msec()-start<14500:
		await RenderingServer.frame_post_draw
		var found:Array=b.enemies.filter(func(e):return e.actor=="shell_thrower")
		if found.is_empty():continue
		var e:Dictionary=found[0]
		var kind:=""
		if not marks.has("entry"):kind="entry"
		elif e.throw_at>b.tick and not marks.has("warning"):kind="warning"
		elif e.throw_at>b.tick and e.throw_at<=b.tick+5 and not marks.has("aim"):kind="aim"
		elif not b.get("seed_projectiles",[]).is_empty():kind="flight"
		if kind.is_empty():continue
		var label:=id+"-"+kind+".png"
		var image:=root.get_texture().get_image()
		check(image.save_png(evidence_dir.path_join(label))==OK,"save "+label)
		screenshots.append(label)
		marks[kind]={"tick":b.tick,"elapsed_ms":Time.get_ticks_msec()-start,"due":e.throw_at,"target":e.throw_target,"lane":e.lane}
		if kind=="flight":break
	app.paused=true
	live[id]=marks
	check(marks.has("entry") and marks.has("warning") and marks.has("flight"), "entry, visible warning and throw "+id)
