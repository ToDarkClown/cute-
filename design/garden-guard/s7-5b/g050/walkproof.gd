extends "res://tests/s7_4a_battle_capture.gd"
## Real player app and official waves. Stand-alone isolation probe, not a progression run.
const Visual = preload("res://scripts/garden_guard/s7_5b_regional_boss.gd")
const Legs = preload("res://scripts/garden_guard/s7_5b_walk_spring_summer.gd")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var native := DisplayServer.get_name() != "headless"
	if not "--test-user" in args or not "S75B-paws-" in ProjectSettings.globalize_path("user://") or (native and not OS.get_environment("S6_PRIVATE_DESKTOP").begins_with("S6_X03_")):
		quit(2)
		return
	var before := "--before" in args
	var quiet := "--quiet" in args
	Visual.legacy_walk_for_test = before
	evidence_dir = args[0].get_base_dir()
	root.unfocusable = true
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(16)
	setup_profile_c()
	await set_window_extent(Vector2i(1280,720))
	await set_accessibility(false,quiet)
	check(app.store.folder=="user://test_garden_guard_s5" and app.boss_key.runner.is_empty() and app.typing_input.worker==null, "isolated profile, no keys")
	var report := {"native":native,"before":before,"quiet":quiet}
	for level in ["G050","G100"]:
		report[level] = await record(level, native, before, quiet)
		if not failures.is_empty(): break
	app.audio.stop_all()
	app.poll_arcade_covers(true)
	app.queue_free()
	await frames(5)
	report.assertions = assertions
	report.failures = failures
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()
	print("PAWS ", assertions, " checks: ", failures)
	quit(int(not failures.is_empty()))

func record(level: String, native: bool, before: bool, quiet: bool) -> Dictionary:
	var b := await enter_official(level,"paws")
	var m = app.model
	var stone := level == "G050"
	var appearance := MechanismUI.boss_appearance(m.level())
	check(b.level == level and not appearance.is_empty(), level+" official route")
	b.wave = appearance.wave - 1
	b.food = 80
	check(m.place("bigmouth", 0), "one attacker away from boss")
	app.start_or_resume()
	app.paused = true
	var q: Array = m.wave_queue()
	var bosses := q.filter(func(row): return row.get("boss",false))
	check(b.phase == "battle" and bosses.size()==1 and b.guardians.size()==1,"one official boss")
	if not failures.is_empty(): return {}
	b.spawn_cursor = q.size()
	m.combat.spawn(bosses[0])
	var e: Dictionary = b.enemies.back()
	e.distance = 386.0 if stone else 302.0
	check(e.boss.id == ("iron_shell" if stone else "furrow_ram") and e.lane == (0 if stone else 1), level+" lane and ID")
	m.state.settings.main_speed_index = 1 if native else (3 if quiet else 0)
	app.accumulator = 0.0
	app.clear_notice()
	app.dismiss_resource_floats()
	sync_view_now()
	await frames(3)
	var view = app.main_view.nodes[e.id]
	check(view is Visual and view.sprite.flip_h,"correct actor, initial right-facing")
	var samples: Array = []
	var ticks: Array = []
	var segments := {}
	var planted := [0,0]
	var supports := {"idle":[0,0,0],"open":[0,0,0,0]}
	var seen := {"skill":0,"warn":0,"walk":0,"wrong":0}
	var previous := Vector2.INF
	var shifts := PackedVector2Array()
	var start := Time.get_ticks_usec()
	var target := start
	var count := 0
	var limit := 228 if stone else 192
	var last := -1
	app.paused = false
	check(app.main_view.battle_presentation_awake(), "presentation awake")
	while b.phase=="battle" and b.tick < limit and Time.get_ticks_usec()-start < 16000000:
		if native:
			await RenderingServer.frame_post_draw
		else:
			for step in (3 if quiet else 1): m.tick()
			app.main_view.sync_actors()
		var stamp := Time.get_ticks_usec() - start
		var pt: Vector2 = view.position
		if b.tick != last:
			ticks.append([b.tick,e.distance,e.hp,e.target,e.boss.phase,e.boss.warning_until,e.boss.active_until,e.pose,pt.x,pt.y])
			last = b.tick
		if native and start + stamp < target: continue
		var global_px: Vector2 = view.get_global_transform_with_canvas().origin
		var visible: bool = view.regional_walk_visible
		var row: Array = [stamp,b.tick,e.distance,pt.x,pt.y,global_px.x,global_px.y,view.sprite.flip_h,view.warning,view.active,visible,view.regional_walk_distance]
		if view.active: seen.skill += 1
		if view.warning: seen.warn += 1
		if visible: seen.walk += 1
		if visible and (before or quiet or (not stone and (view.active or view.warning))): seen.wrong += 1
		if visible:
			var offsets := Legs.foot_offsets(level,view.regional_walk_distance,view.regional_walk_axis(),view.exposed)
			for pos in offsets: row.append([pos.x,pos.y])
			if shifts.size()==offsets.size() and previous.is_finite():
				var delta := pt - previous
				var vertical := absf(delta.x)<.001
				if (vertical or absf(delta.y)<.001) and delta.length()>.1 and delta.length()<4.5:
					var hold := false
					for i in offsets.size():
						var move := offsets[i] - shifts[i]
						if (delta + Vector2(-move.x,move.y)).length() < .15:
							supports["open" if view.exposed else "idle"][i] += 1
							hold = true
					if hold: planted[int(vertical)] += 1
			shifts = offsets
		else:
			shifts = PackedVector2Array()
		previous = pt
		samples.append(row)
		segments[app.main_view.route_surface.actor_routes[e.lane].segment(e.distance)] = true
		if native:
			var image := root.get_texture().get_image()
			check(image != null and image.save_jpg(evidence_dir.path_join("%s-%04d.jpg"%[level,count]),.96)==OK, "own viewport")
			target = start + int(stamp/40000.0+1.0)*40000
		count += 1
	app.paused = true
	check(b.tick >= limit and segments.size() >= (3 if stone else 2), level+" real corners")
	check(ticks.all(func(r): return r[3]==-1 and r[2]==e.max_hp), "no block or damage")
	check(samples.all(func(r): return r[7]), "never faces backwards")
	check(absf(samples[-1][3]-samples[0][3])>140 and absf(samples[-1][4]-samples[0][4])>68, "moves on both axes")
	check(seen.skill>8 and seen.warn>8 and seen.wrong==0, "actual skill and windup, no inappropriate stepping")
	if not before and not quiet:
		check(seen.walk>30 and supports.idle.min()>=4 and planted.min()>=4, "all visible toes plant; two-axis travel")
		if stone: check(supports.open.min()>=4, "all four exposed paws plant")
		var d: float = view.regional_walk_distance
		view.sample(b,e)
		check(d==view.regional_walk_distance, "stationary repetition")
	else:
		check(seen.walk==0, "static feet in low motion / legacy")
	print(level,": ",count," frames, ",seen," ",planted," ",supports," segments ",segments)
	return {"samples":samples, "ticks":ticks, "events":b.report.mechanics.duplicate(true), "support":supports, "planted":planted, "seen":seen, "speed":app.speed, "lane":e.lane}
