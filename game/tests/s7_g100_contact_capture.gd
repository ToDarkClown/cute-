extends "res://tests/s7_5b_live_capture.gd"
## Isolated G100 AppScene: jump to the boss wave and bring the sole ram
## to a legal front-line disc. Both warnings, casts and hits then use the
## actual player clock. This demonstration is NOT evidence of clearing G100.
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var pressure_checks := false
var reference_events: Array = []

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
	app.store.folder = "user://g100_contact_%s" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(15)
	check(app.boss_key.runner.is_empty() and app.typing_input.worker == null and not app.store.blocked,"isolated, input bridges off")
	setup_profile_c()
	await set_window_extent(Vector2i(1280,720))
	await set_accessibility(false, false)
	pressure_checks = "--pressure" in args
	if "--pressure-fast" in args:
		pressure_checks = true
		await capture_pair(3)
	else:
		if pressure_checks: await capture_pair(0)
		for speed_index in [1, 3]:
			await capture_pair(speed_index)
		if pressure_checks:
			await set_accessibility(true,true)
			await capture_pair(3,true)
	check(app.boss_key.runner.is_empty() and app.typing_input.worker == null, "input bridges remained off")
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "live": live, "screenshots": screenshots},"  "))
	output.close()
	print("G100 CONTACT ",assertions," checks; ",failures)
	app.audio.stop_all()
	quit(int(not failures.is_empty()))

func capture_pair(speed_index: int, reduced := false) -> void:
	var key := "G100_10" if speed_index == 0 else ("G100_15" if speed_index == 1 else "G100_30")
	if reduced: key += "_quiet"
	var b := await enter_official("G100",key)
	var m: RefCounted = app.model
	var appearance := MechanismUI.boss_appearance(m.level())
	check(b.level == "G100" and not appearance.is_empty(),key+" real entry")
	if b.level != "G100" or appearance.is_empty(): return
	b.wave = appearance.wave - 1
	var queue: Array = m.wave_queue()
	var spawn: Dictionary = queue.filter(func(row): return row.get("boss",false))[0]
	b.food = 80
	check(m.place("bigmouth",5) and m.place("healer",4),key+" deploy front and rear support")
	app.start_or_resume()
	app.paused = true
	check(b.phase == "battle" and b.guardians.size() == 2,key+" wave started")
	if b.phase != "battle" or b.guardians.size() != 2: return
	b.spawn_cursor = queue.size()
	m.combat.spawn(spawn)
	var e: Dictionary = b.enemies.back()
	var g: Dictionary = b.guardians[0]
	var radius: float = m.guardian_stats(g).radius
	var anchor: Vector2 = m.pad_position(g.pad)
	while e.distance < m.path_length(e.lane) - 6 and m.enemy_position(e).distance_to(anchor) > radius - 4:
		e.distance += 1
	check(m.enemy_position(e).distance_to(anchor) < radius and e.boss.has("break_ready"),key+" actual contact site")
	if not e.boss.has("break_ready") or m.enemy_position(e).distance_to(anchor) >= radius: return
	var entry: float = e.distance
	e.hp = floori(e.max_hp * .5)
	while e.boss.warning_until < 0 and b.tick < 95 and b.phase == "battle":
		m.tick()
	check(e.target == g.id and e.boss.warning_until > b.tick,key+" warning while held")
	app.clear_notice()
	app.dismiss_resource_floats()
	m.state.settings.main_speed_index = speed_index
	var rate := 1.0 if speed_index == 0 else (1.5 if speed_index == 1 else 3.0)
	check(app.speed == rate,key+" player clock")
	app.accumulator = 0
	sync_view_now()
	await frames(4)
	var seen := {}
	var windows := {}
	var start_hp: int = e.hp
	var first_tick: int = b.tick
	var arm_samples := []
	var misaligned := false
	var pressure: Node2D
	if pressure_checks:
		pressure = app.main_view.nodes[e.id].ram_press
		check(is_instance_valid(pressure) and pressure.held and pressure.still == reduced, key+" pressure adapter")
		if not is_instance_valid(pressure): return
		var paused_pose: Vector2 = pressure.warp(86,146)
		await frames(3)
		check(b.tick == first_tick and paused_pose == pressure.warp(86,146),key+" pause freezes pressure")
	var start := Time.get_ticks_usec()
	app.paused = false
	while b.phase == "battle" and b.tick - first_tick < 290 and Time.get_ticks_usec() - start < 17000000:
		if movie:
			await RenderingServer.frame_post_draw
		else:
			await process_frame
			app.main_view.sync_actors()
		var view = app.main_view.nodes.get(e.id)
		if not is_instance_valid(view) or not view is RegionalBoss: continue
		var text := MechanismUI.BossPlate.state(b,e)
		var warning := MechanismUI.BossPlate.telegraph(b,e)
		var tag := ""
		if warning.begins_with("冲锋蓄力") and e.boss.warning_until - b.tick <= 32:
			tag = "warning2" if e.boss.break_ready else "warning"
		elif text == "被拦截" and view.pulse("boss_intercepted") > 0 and b.tick - view.shown_events.get("boss_intercepted",b.tick) >= 3:
			tag = "hold"
		elif text == "破阵" and view.pulse("boss_breakthrough") > 0 and b.tick - view.shown_events.get("boss_breakthrough",b.tick) >= 3:
			tag = "break"
		if pressure_checks:
			var elapsed := Time.get_ticks_usec() - start
			for signal_id in ["boss_intercepted","boss_breakthrough"]:
				if view.pulse(signal_id) > 0.0:
					if not windows.has(signal_id):
						windows[signal_id] = {"first":elapsed, "last":-1, "frames":0}
					windows[signal_id].frames += 1
					if not pressure.contact_world.is_finite() or pressure.contact_world.distance_to(anchor+Vector2(0,-19)) > 37:
						misaligned = true
				elif windows.has(signal_id) and windows[signal_id].last < 0:
					windows[signal_id].last = elapsed
			if tag.is_empty() or seen.has(tag):
				if pressure.flare > .42 and pressure.held and e.hp < start_hp and pressure.stop <= 0 and not seen.has("hurt"):
					tag = "hurt"
				elif pressure.held and e.boss.break_ready and pressure.stop <= 0 and not view.warning:
					var tip: Vector2 = pressure.warp(67,161)
					var back: Vector2 = pressure.warp(324,183)
					var sole: Vector2 = pressure.warp(231,352)
					arm_samples.append([b.tick,tip.x,tip.y,back.x,back.y,sole.length(),pressure.clench])
					if pressure.flare < .15:
						if pressure.clench < .29: tag = "gather"
						if pressure.clench > .76: tag = "drive"
		if not tag.is_empty() and not seen.has(tag):
			seen[tag] = {"tick":b.tick,"caption":text,"warning":warning,"position":e.distance,"target":e.target,"guard_hp":g.hp,"piercing":e.boss.piercing}
			if pressure_checks:
				seen[tag].hp = e.hp
				seen[tag].contact = str(pressure.contact_world)
				seen[tag].head = str(pressure.advance_head)
				seen[tag].sash = str(pressure.streamer)
			if movie:
				var image := root.get_texture().get_image()
				var filename := "%s_%s.png" % [key,tag]
				check(image != null and not image.is_empty() and image.save_png(evidence_dir.path_join(filename)) == OK, filename)
				screenshots.append(filename)
		if seen.has("break") and b.tick >= seen["break"].tick + 6 and (not pressure_checks or view.pulse("boss_breakthrough") <= 0):
			break
	app.paused = true
	var events: Array = b.report.mechanics.filter(func(row): return row.get("boss","") == "furrow_ram")
	check(seen.has_all(["warning","hold","warning2","break"]),key+" captions plus both visible hit cues")
	check(events.filter(func(row): return row.kind == "boss_intercepted").size() == 1 and events.filter(func(row): return row.kind == "boss_breakthrough").size() == 1,key+" two separate impacts")
	if seen.has("warning") and seen.has("warning2"):
		for alert in ["warning","warning2"]:
			check(seen[alert].caption == "被拦截" and seen[alert].warning.begins_with("冲锋蓄力") and "秒" in seen[alert].warning,key+" separate held state and timed warning "+alert)
	if seen.has("hold") and seen.has("break"):
		check(seen.hold.caption == "被拦截" and seen["break"].caption == "破阵" and seen["break"].warning.is_empty(),key+" no predictions")
		check(seen.hold.target == g.id and is_equal_approx(seen.hold.position,entry),key+" first holds")
		check(seen["break"].target == -1 and seen["break"].position > entry and seen["break"].piercing,key+" second passes")
	live[key] = {"speed":rate,"events":events,"seen":seen,"elapsed_usec":Time.get_ticks_usec()-start}
	if not pressure_checks: return
	live[key].windows = windows
	live[key].samples = arm_samples
	live[key].hurt_count = pressure.hurt_count
	check(not misaligned,key+" actual defender contact")
	check(seen.has("hurt") and pressure.hurt_count > 0,key+" real HP loss shown")
	check(not arm_samples.is_empty() and arm_samples.all(func(sample):return sample[5]<.001),key+" planted sole throughout hold")
	if reduced:
		check(not seen.has("drive") and arm_samples.all(func(sample):return sample[1]==arm_samples[0][1] and sample[2]==arm_samples[0][2]),key+" still pose without repetitive thrusts")
	else:
		check(seen.has("drive") and seen.has("gather") and seen.drive.head != seen.gather.head and seen.drive.sash != seen.gather.sash,key+" loaded and extended poses")
	for signal_id in ["boss_intercepted","boss_breakthrough"]:
		var record: Dictionary = windows.get(signal_id,{})
		check(not record.is_empty() and record.frames >= 3 and record.last - record.first > 240000 and record.last - record.first < 800000,key+" readable independent wall-clock effect: "+signal_id)
	if reference_events.is_empty(): reference_events = events.duplicate(true)
	check(reference_events == events,key+" event parity")
