extends "res://tests/s7_5b_regional_boss_test.gd"
## Actual player App clock, native frames at approximately 20 fps with timestamps.
var movie := false
var variant := ""
var index_speed := 1
var live := {}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		quit(2)
		return
	baseline = "--before" in args
	RegionalBoss.disabled_for_test = baseline
	movie = DisplayServer.get_name() != "headless" and not "--no-movie" in args
	evidence_dir = args[0].get_base_dir()
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(15)
	setup_profile_c()
	app.model.state.profile.cleared = app.model.campaign.ids().slice(0,299)
	await set_window_extent(Vector2i(1280,720))
	if "--visual-full" in args:
		variant = "full"
		await record_level("G100",false)
	elif "--edges" in args:
		for scenario_name in ["triple","full","interrupt","quiet"]:
			variant = scenario_name
			index_speed = 1 if variant == "quiet" else 3
			await record_level("G100",variant == "quiet")
	else:
		index_speed = 0 if "--one" in args else (3 if "--fast" in args else 1)
		var pick: Array = Array(args).filter(func(arg): return str(arg).begins_with("--level="))
		for id in TARGETS:
			if not pick.is_empty() and not "--level="+id in pick: continue
			await record_level(id,"--reduced" in args)
	var f := FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"live":live},"\t"))
	f.close()
	app.audio.stop_all()
	quit(int(not failures.is_empty()))

func contact_site(m: RefCounted, b: Dictionary, lane: int) -> Vector2i:
	var best := INF
	var site := Vector2i(0,180)
	for pad_i in b.route.pads.size():
		var pad: Vector2 = m.pad_position(pad_i)
		for d in range(96, mini(395,int(m.path_length(lane))-90), 4):
			var anchor: Vector2 = m.enemy_position({"lane":lane,"distance":d})
			var gap := anchor.distance_to(pad)
			if gap < best:
				best = gap
				site = Vector2i(pad_i,d)
	return site

func record_level(id: String, quiet: bool) -> void:
	var key := id + ("" if variant.is_empty() else "_"+variant)
	await set_accessibility(quiet,quiet)
	var b := await enter_official(id,key)
	var m = app.model
	var appearance := MechanismUI.boss_appearance(m.level())
	check(b.level == id and not appearance.is_empty(),key+" official fixture")
	if b.level != id or appearance.is_empty(): return
	b.wave = appearance.wave-1
	var boss_spawns: Array = m.wave_queue().filter(func(row): return row.get("boss", false))
	if boss_spawns.size() != 1:
		check(false,key+" unique boss spawn")
		return
	var spawn: Dictionary = boss_spawns[0]
	var expect_contact := id in ["G100","G200"]
	var site := contact_site(m,b,spawn.lane) if expect_contact else Vector2i(b.route.pads.size()-1,91)
	b.food = 80
	check(m.place("bigmouth",site.x),key+" place blocking guard")
	app.start_or_resume()
	app.paused = true
	check(b.phase == "battle",key+" open actual battle")
	if b.phase != "battle": return
	b.spawn_cursor = m.wave_queue().size()
	if variant == "full":
		var guard: Dictionary = b.guardians[0]
		var capacity: int = int(m.guardian_stats(guard).block)
		for i in maxi(1,capacity):
			m.combat.spawn({"enemy":"shell_slime","lane":spawn.lane,"distance":site.y+8.0+i*2.0,"elite":true})
			b.enemies.back().hp = 600
			b.enemies.back().max_hp = 600
		m.combat.block_enemies()
	m.combat.spawn(spawn)
	var e: Dictionary = b.enemies.back()
	e.distance = float(site.y)
	var spec := MechanismUI.Mechanics.boss_spec(b.mechanics.boss)
	e.hp = maxi(1,floori(e.max_hp*spec.threshold*.01))
	while e.boss.warning_until < 0 and b.tick < 95 and b.phase == "battle":
		m.tick()
	check(e.boss.phase == 2 and e.boss.warning_until >= b.tick,key+" phase two warning reached by model")
	if e.boss.warning_until < b.tick: return
	var ground: Node2D = app.main_view.road_arrow_layer
	var target_tick: int = e.boss.warning_until
	if id == "G200":
		check(e.target == b.guardians[0].id,key+" shell can remain blocked during warning")
	if id == "G100":
		if e.boss.has("break_ready") and variant != "full":
			check(e.target == b.guardians[0].id,key+" updated G100 stays held during warning")
		else:
			check(e.target == -1,key+" old or saturated guard cannot hold during warning")
	if variant == "full":
		check(e.target == -1,key+" full guard cannot hold the ram")
	app.clear_notice()
	app.dismiss_resource_floats()
	m.state.settings.main_speed_index = index_speed
	var expected := [1.0,1.5,2.0,3.0][index_speed] as float
	check(app.speed == expected,key+" actual app speed")
	app.accumulator = 0
	sync_view_now()
	await frames(3)
	var guard: Dictionary = b.guardians[0]
	var start := Time.get_ticks_usec()
	var next_shot := start
	var start_tick: int = b.tick
	var shots := 0
	var samples := []
	var positive := 0
	var impact_start := -1
	var impact_end := -1
	var last_seen := -1
	var mark_max := 0
	var mark_specs := []
	var contact_applied := false
	var mark_snapshot := false
	app.paused = false
	while b.tick < target_tick+34 and b.phase == "battle" and Time.get_ticks_usec()-start < 9200000:
		if movie:
			await RenderingServer.frame_post_draw
		else:
			await process_frame
			if DisplayServer.get_name() == "headless":
				app.main_view.sync_actors()
		if variant == "interrupt" and b.tick >= target_tick-12 and not contact_applied:
			e.control_until = b.tick+40
			contact_applied = true
		var stamp := Time.get_ticks_usec()
		var view = app.main_view.nodes.get(e.id)
		if is_instance_valid(view) and view is RegionalBoss and (view.pulse("boss_intercepted") > 0 or view.pulse("boss_shell_burst") > 0):
			var hit_tick: int = view.shown_events.get("boss_intercepted",view.shown_events.get("boss_shell_burst",-1))
			if hit_tick != last_seen:
				positive += 1
				last_seen = hit_tick
				impact_start = stamp
		elif impact_start >= 0 and impact_end < 0:
			impact_end = stamp
		var active_marks := 0
		if not baseline and id in ["G150","G300"]:
			for child in ground.get_children():
				if child is RegionalBoss.SpawnMark:
					active_marks += 1
					if not mark_snapshot:
						mark_specs.append({"actor":child.actor,"point":[child.position.x,child.position.y]})
			if active_marks > 0: mark_snapshot = true
			mark_max = maxi(mark_max,active_marks)
		if stamp >= next_shot:
			samples.append([stamp-start,b.tick,e.distance,e.target,guard.hp])
			if movie:
				var image := root.get_texture().get_image()
				var dst := evidence_dir.path_join("%s_%04d.jpg" % [key,shots])
				check(image != null and image.save_jpg(dst,.87) == OK,key+" native frame")
			shots += 1
			next_shot = start + roundi((stamp-start)/50000.0+1.0)*50000
	app.paused = true
	var events: Array = b.report.mechanics.filter(func(r): return r.tick >= start_tick and r.get("boss","") == e.boss.id)
	var casts: Array = events.filter(func(r): return r.kind == "boss_cast")
	var impacts: Array = events.filter(func(r): return r.kind == "boss_intercepted" or r.kind == "boss_shell_burst")
	if id == "G200" and e.boss.has("break_ready") and variant != "interrupt":
		var counter: Array = impacts.filter(func(r): return r.kind == "boss_shell_burst")
		impacts = impacts.filter(func(r): return r.kind == "boss_intercepted")
		check(counter.size()==1 and impacts.size()==1 and counter[0].guard==impacts[0].guard and counter[0].tick==impacts[0].tick,
			key+" counter and interception are one contact, same tick and guard")
	var summons: Array = events.filter(func(r): return r.kind == "boss_summon")
	check(not samples.is_empty() and b.tick >= target_tick+19,key+" genuine app-clock interval")
	if variant != "interrupt":
		check(casts.size() == 1,key+" exactly one real cast")
	if expect_contact and variant not in ["full","interrupt"]:
		check(impacts.size() == 1,key+" true contact on the actual guard")
		if id == "G100" and casts.size() == 1 and impacts.size() == 1:
			check(impacts[0].tick == casts[0].tick,key+" cast and hit same simulation step")
			if e.boss.has("break_ready"):
				check(e.target == guard.id and e.boss.break_ready and not e.boss.piercing and is_equal_approx(e.distance,samples[0][2]),key+" first stop stays held")
			else:
				check(e.target == -1 and e.distance > samples[0][2],key+" moves on after charge contact")
		if not baseline:
			check(positive == 1,key+" one visual impact")
			check(impact_end-impact_start >= 240000 and impact_end-impact_start <= 525000,key+" readable wall-time impact")
	elif variant in ["full","interrupt"]:
		check(impacts.is_empty() and positive == 0,key+" no false impact")
		if variant == "interrupt": check(events.any(func(r): return r.kind == "boss_interrupt"),key+" real interruption")
		if variant == "full": check(e.distance > site.y + 90.0,key+" continued past saturated guard")
	if id in ["G150","G300"] and not baseline:
		check(summons.size() > 0 and mark_max == summons.size(),key+" one marker per actual reinforcement")
		var types: Array = summons.map(func(r): return r.enemy)
		var rendered_types: Array = mark_specs.map(func(r): return r.actor)
		check(rendered_types == types,key+" only actual reinforcement types get a marker")
	live[key] = {"speed":expected,"events":events,"samples":samples,"frames":shots,"target_tick":target_tick,"impacts_drawn":positive,"impact_seconds":maxi(0,impact_end-impact_start)*.000001,"spawn_marks":mark_specs}
	print("S7-5B LIVE ",key," frames=",shots," tick=",b.tick," contacts=",impacts.size()," marks=",mark_max)

