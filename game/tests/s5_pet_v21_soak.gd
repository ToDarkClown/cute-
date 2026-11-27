extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var duration := int(args[1]) if args.size() > 1 else 300
	var app: Node = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://pet_v21_soak"
	root.add_child(app)
	var camp: Dictionary = app.model.state.camp
	app.model.state.profile.unlocked.append("claude")
	app.model.camp_goals.select_actor("claude")
	camp.pet_life.furniture.append("plant")
	camp.pet_life.placed = "plant"
	app.switch_mode("pet")
	app.companion_window.gui_disable_input = true
	var view: Control = app.desktop_view
	var pet: Node2D = view.pet_life
	await create_timer(2.0).timeout
	pet.activity_counts.clear()
	for group in pet.activity_seconds:
		pet.activity_seconds[group] = 0.0
	pet.rng.seed = 28171
	pet.reset_schedule()
	var timings: Array[float] = []
	var poses := {}
	var start := Time.get_ticks_usec()
	var previous := start
	var prev_x: float = pet.foot().x
	var max_step := 0.0
	var min_fps := INF
	var frames_this_second := 0
	var previous_second := 0
	var slow_frames := []
	while previous - start < duration * 1_000_000:
		await process_frame
		var now := Time.get_ticks_usec()
		var frame_ms := (now - previous) / 1000.0
		timings.append(frame_ms)
		if frame_ms > 40.0:
			slow_frames.append({"at_seconds": (now - start) / 1_000_000.0, "ms": frame_ms, "state": pet.state})
		previous = now
		frames_this_second += 1
		var second := floori((now - start) / 1_000_000.0)
		if second > previous_second:
			min_fps = minf(min_fps, frames_this_second)
			frames_this_second = 0
			previous_second = second
		var body: AnimatedSprite2D = view.sprite
		poses["%s/%d" % [body.animation, body.frame]] = true
		var x: float = pet.foot().x
		max_step = maxf(max_step, absf(x - prev_x))
		prev_x = x
		if body.animation not in [&"idle", &"walk"] or (body.animation == &"idle" and body.frame not in [1, 2]):
			failures.append("unapproved body frame entered desktop autonomy")
			break
		if not is_instance_valid(pet.furniture) or pet.furniture.id != "plant":
			failures.append("placed plant disappeared: stored=%s, actor=%s, state=%s" % [camp.pet_life.placed, camp.selected_companion_id, pet.state])
			break
	var real_seconds := (previous - start) / 1_000_000.0
	timings.sort()
	var snapshot: Dictionary = pet.activity_snapshot()
	var observed := 0.0
	for value in snapshot.seconds.values():
		observed += float(value)
	var ratios := {}
	for key in snapshot.seconds:
		ratios[key] = float(snapshot.seconds[key]) / maxf(.01, observed)
	var fps := timings.size() / maxf(.01, real_seconds)
	if real_seconds < duration or fps < 30.0 or min_fps < 30.0 or ratios.quiet < .70 or max_step > 6.0:
		failures.append("duration, FPS, quiet time or movement step outside acceptance envelope")
	if duration >= 300 and (snapshot.counts.get("blink", 0) == 0 or snapshot.counts.get("walk", 0) == 0 or snapshot.counts.get("furniture", 0) == 0):
		failures.append("the five-minute scenario did not exercise blink, walk and furniture")
	var out := FileAccess.open(args[0], FileAccess.WRITE)
	var report := {"failures": failures, "wall_seconds":real_seconds, "measured_seconds":observed, "ratios":ratios, "activity":snapshot,
		"average_fps":fps, "minimum_one_second_fps":min_fps, "p95_frame_ms":timings[int(timings.size() * .95)],
		"p99_frame_ms":timings[int(timings.size() * .99)], "worst_frame_ms":timings.back(), "max_horizontal_step_px":max_step, "poses":poses.keys(), "slow_frames":slow_frames}
	out.store_string(JSON.stringify(report, "\t"))
	out.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
