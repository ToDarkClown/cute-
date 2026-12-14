extends "res://tests/s7_4a_battle_capture.gd"
## Real app clock, wall-time presentation timestamps, no speed correction.
var results := {}
var baseline := false
var visible_run := false

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		quit(2)
		return
	baseline = "--before" in args
	visible_run = DisplayServer.get_name() != "headless"
	evidence_dir = args[0].get_base_dir()
	print("init impact test")
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(16)
	print("app ready")
	setup_profile_c()
	await set_window_extent(Vector2i(1280,720))
	for key in ["held","plain","frost","repeat","one","triple","instant","first_step","low","full","interrupt","immune","end"]:
		await scenario(key)
		if baseline and key == "frost":
			break
	var f := FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"results":results},"\t"))
	f.close()
	app.audio.stop_all()
	quit(int(not failures.is_empty()))

func scenario(key: String) -> void:
	print("prepare ",key)
	await set_accessibility(false,key == "low")
	app.atmosphere_weather._last_by_level.clear()
	app.atmosphere_weather._rng.seed = 250118
	var b := await enter_official("G250",key)
	var m = app.model
	var appearance := MechanismUI.boss_appearance(m.level())
	b.wave = appearance.wave-1
	if key == "repeat":
		# A pre-revision S7-3C save can still have a ram held for two casts.
		b.balance_snapshot.erase("regional_boss_block_revision")
	b.food = 80
	check(m.place("longneck" if key == "end" else "bigmouth",1),key+" placement")
	app.start_or_resume()
	app.paused = true
	var fast := key in ["triple","instant","first_step"]
	m.state.settings.main_speed_index = 3 if fast else 0 if key == "one" else 1
	check(app.speed == (3.0 if fast else 1.0 if key == "one" else 1.5),key+" effective speed")
	app.accumulator = 0.0
	app.clear_notice()
	app.dismiss_resource_floats()
	var queue: Array = m.wave_queue()
	b.spawn_cursor = queue.size()
	var spawn: Dictionary = queue.filter(func(row):return row.get("boss",false))[0]
	if key == "full":
		m.combat.spawn({"enemy":"shell_slime","lane":spawn.lane,"distance":224.0,"elite":true})
		m.combat.block_enemies()
	m.combat.spawn(spawn)
	var e: Dictionary = b.enemies.back()
	var guard: Dictionary = b.guardians.front()
	var held := key in ["held","plain","one","instant","low","immune"]
	if held:
		e.distance = 145.0
	if key == "first_step":
		e.distance = 68.0
	if key == "immune":
		guard.freeze_ready = 180
	if key != "plain":
		e.hp = floori(e.max_hp*MechanismUI.Mechanics.boss_spec(b.mechanics.boss).threshold/100.0)
	for i in 64:
		m.tick()
	var initial_tick := 64
	if key == "repeat":
		for i in 188:
			m.tick()
		initial_tick = 252
		check(e.target == guard.id and e.boss.warning_until >= b.tick and b.report.mechanics.any(
			func(row):return row.kind == "boss_intercepted"),"previous cast intercepted; still held")
	if key == "first_step":
		check(e.target == -1,"not engaged before release")
	if held:
		check(e.target == guard.id and is_equal_approx(e.distance,145.0) and e.boss.warning_until >= b.tick and not e.boss.break_ready,
			key+" normal hold through windup; no impact until release")
	check(b.tick == initial_tick,key+" fixture advance")
	print(key," ready ",b.tick)
	m.events.clear()
	sync_view_now()
	await frames(6)
	app.dismiss_resource_floats()
	app.clear_notice()
	var actor = app.main_view.nodes[e.id]
	var samples := []
	var starts := 0
	var last_frame := -1
	var first := -1
	var ended := -1
	var icy := false
	var start := Time.get_ticks_usec()
	var stop := initial_tick + (102 if fast or key in ["end","full"] else 79)
	app.paused = false
	while b.tick < stop and Time.get_ticks_usec()-start < 8000000:
		if visible_run:
			await RenderingServer.frame_post_draw
		else:
			await process_frame
			# The application skips view sync when the native window is invisible.
			if actor.last_tick != b.tick:
				app.main_view.sync_actors()
		var stamp := Time.get_ticks_usec()-start
		if key == "interrupt" and b.tick >= 97 and e.control_until == 0:
			e.control_until = b.tick+15
		var row := [stamp,b.tick,e.distance,e.target,guard.hp]
		if not baseline:
			row.append(actor.get("impact_left"))
			if actor.impact_frame != last_frame:
				starts += 1
				last_frame = actor.impact_frame
				first = stamp
				icy = actor.impact_ice
				check(actor.impact_guard == m.pad_position(guard.pad),key+" actual guard anchor")
				actor.sample(b,e)
			if first >= 0 and ended < 0 and actor.impact_left == 0:
				ended = stamp
		samples.append(row)
		if visible_run:
			var img := root.get_texture().get_image()
			check(img.save_jpg(evidence_dir.path_join("%s_%04d.jpg" % [key,samples.size()]),.96)==OK,"frame")
	app.paused = true
	var captured: Array = b.report.mechanics.filter(func(r):return r.tick >= initial_tick)
	var hits: Array = captured.filter(func(r):return r.kind == "boss_intercepted")
	var ice: Array = captured.filter(func(r):return r.kind == "boss_frost_hit")
	var casts: Array = captured.filter(func(r):return r.kind == "boss_cast")
	var expected := 0 if key in ["full","interrupt","end"] else 1
	check(b.tick >= stop and casts.size()==1,key+" live cast")
	check(hits.size() == expected,key+" interception")
	check(ice.size() == (0 if key in ["plain","immune"] else expected),key+" ice")
	if held or key in ["repeat","first_step"]:
		check(not hits.is_empty() and hits[0].tick == casts[0].tick,"same tick")
	if key == "interrupt":
		check(b.report.mechanics.any(func(r):return r.kind == "boss_interrupt"),"control interrupt")
	if key == "full":
		check(b.enemies.front().target == guard.id and e.target == -1,"occupied")
	if not baseline:
		check(starts == hits.size(),key+" exactly once per interception")
		check(icy == (not ice.is_empty()),key+" ice matches event")
		if expected == 1:
			check(ended-first >= 290000 and ended-first <= 460000,key+" normal time playback "+str(ended-first))
			# Simulate rebuilding the view from a save containing an old interception.
			var restored = actor.get_script().new()
			restored.setup(app.art,actor.actor,1.02,false)
			restored.sample(b.duplicate(true),e)
			check(restored.impact_left == 0,key+" no replay on restore")
			restored.sample(b,e)
			check(restored.impact_left == 0,key+" no replay on replacement")
			restored.free()
	results[key] = {"events":b.report.mechanics.duplicate(true),"samples":samples,"speed":app.speed,
		"starts":starts,"ice":icy,"duration_usec":ended-first}
	print(key," ",samples.size()," frames ",hits," ",ice)
