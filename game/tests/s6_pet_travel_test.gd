extends "res://tests/s6_pet_intent_test.gd"
## P05: the earlier P01 evidence intentionally stops at 17.475 s.
## Observe each real Window dispatch for up to 240 s of simulated time.
var long_runs := []
var controls := []
var pauses := []
var probes := {}
var measured_steps := 0

func diagonal(dpi: int, policy: String, method: String, repeat: int) -> void:
	setup(26, policy, dpi)
	if dpi == 96:
		desk.area = Rect2i(0, 0, 1920, 1040)
	at("plant", Vector2i(8, 8))
	var entry := Vector2(desk.area.end - Vector2i(360, 215))
	var origin := entry + Vector2(29, -desk.windows.cushion.size.y * .9)
	at("cushion", Vector2i(origin.round()))
	var placed: Vector2i = desk.windows.cushion.position
	var home: Vector2 = app.pet_home()
	var foot: Vector2 = app.desktop_foot()
	if method == "direct":
		pet.begin_desk_visit("cushion", true)
	else:
		button("cushion", true)
		if method != "click":
			desk.mouse_start -= Vector2i(1 if method == "micro1" else 3, 0)
			desk.windows.cushion.window_input.emit(InputEventMouseMotion.new())
		button("cushion", false)
	var label := "%d/%s/%s/%d" % [dpi, policy, method, repeat]
	var budget: float = pet.remaining
	var distance: float = pet.desk_distance_left(foot)
	var cruise: float = pet.config.speed * app.desktop_view.window_factor()
	check(pet.desk_manual and pet.state == "desk_travel" and pet.desk_goal.distance_to(entry) < 1.0, label + " real request")
	check(cruise == 44.0 and budget > distance / cruise and distance / cruise > 16.0, label + " speed-dependent budget")
	check(foot == Vector2(247, 334) and home == Vector2(263, 334), label + " original comparison")
	var t16 := Vector2.INF
	var motion := 0.0
	var board := 0.0
	var sleep := 0.0
	var done := 0.0
	var max_step := 0.0
	var returning := false
	var enclosed := true
	for step in range(1, 9601):
		var t := step * DT
		var was_walking: bool = pet.state == "desk_travel"
		var before: Vector2 = app.desktop_foot()
		pet.advance(DT, false, false)
		desk.advance(DT)
		measured_steps += 1
		var actual: Vector2 = app.desktop_foot()
		if was_walking:
			max_step = maxf(max_step, before.distance_to(actual))
		if not desk.area.encloses(Rect2i(app.companion_window.position, app.companion_window.size)):
			enclosed = false
		if motion == 0.0 and actual != foot:
			motion = t
		if step == 640:
			t16 = actual
			check(pet.state == "desk_travel" and pet.remaining > 0.0, label + " still moving at 16")
		if pet.desk_returning:
			returning = true
		if pet.state == "desk_board" and board == 0.0:
			board = t
		if pet.state == "desk_sleep" and sleep == 0.0:
			check(pet.desk_lip.visible and not camp.sleep and actual.distance_to(pet.desk_seat()) <= 2.0, label + " on seat")
			sleep = t
			pet.remaining = .01 # isolate travel, not a long real sleep
		if pet.state == "idle":
			done = t
			break
	check(board >= distance / cruise - .1 and board < budget and sleep > board and done > sleep, label + " full route")
	check(returning == (policy == "nearby") and app.pet_can_reach(app.desktop_foot()), label + " correct endpoint")
	check(app.pet_home() == home and desk.windows.cushion.position == placed and not app.toast.visible, label + " preserved")
	check(enclosed and max_step <= cruise * DT + sqrt(2.0), label + " bounded movement")
	clean(label)
	long_runs.append({"dpi":dpi,"policy":policy,"method":method,"repeat":repeat,"piece":[placed.x,placed.y],
		"distance":distance,"cruise":cruise,"budget":budget,"motion_s":motion,"at16":[t16.x,t16.y],
		"board_s":board,"sleep_s":sleep,"idle_s":done,"max_walk_step":max_step,"returned":returning})

func small_run(name: String, distance: int, factor: float, detour := false) -> void:
	setup(distance, "screen", 96)
	app.companion_window.size = Vector2i(Vector2(app.companion_window.content_scale_size) * factor)
	var margin: float = (pet.fit.footprint * .5 + 5.0) * factor
	var foot: Vector2 = app.desktop_foot()
	app.pet_anchor = foot
	at("cushion", Vector2i((foot + Vector2(distance + margin, -desk.windows.cushion.size.y * .9)).round()))
	if detour:
		blocked_foot(foot + Vector2(57, 0))
	tap()
	var cruise: float = pet.config.speed * app.desktop_view.window_factor()
	var budget: float = pet.remaining
	var length: float = pet.desk_distance_left(foot)
	var turns: int = pet.desk_route_points.size()
	var farthest := 0.0
	var initial: float = foot.distance_to(pet.desk_goal)
	var time := 0.0
	while time < 120.0 and pet.state == "desk_travel":
		pet.advance(DT, false, false)
		farthest = maxf(farthest, app.desktop_foot().distance_to(pet.desk_goal))
		time += DT
	check(pet.state == "desk_board" and time < budget and time >= length / cruise - .25, name + " real speed bounds")
	if detour:
		check(turns >= 1 and farthest > initial + .5, name + " correct progress while temporarily farther away")
	check(until("desk_sleep", 100), name + " arrived")
	controls.append({"name":name,"actor":pet.actor,"cruise":cruise,"length":length,"budget":budget,"corners":turns,
		"Euclidean_increase":farthest - initial,"arrival_s":time})
	pet.interrupt()
	app.companion_window.size = app.companion_window.content_scale_size

func blocked_foot(foot: Vector2) -> void:
	at("plant", Vector2i((foot - Vector2(desk.windows.plant.size) * Vector2(.5, .9)).round()))

func blockers() -> void:
	setup(320)
	blocked_foot(pet.desk_seat())
	tap()
	clean("initial obstruction")
	check(app.toast.visible and "挡住" in app.toast.text, "blocked before acceptance")
	setup(320)
	tap()
	for n in 20:
		pet.advance(DT, false, false)
	var before: Vector2 = app.desktop_foot()
	blocked_foot(pet.desk_seat())
	desk.layout_revision += 1
	pet.advance(DT, false, false)
	clean("new obstruction")
	check(app.toast.visible and app.desktop_foot() == before, "new blockage before motion")
	setup(320)
	tap()
	var budget: float = pet.remaining
	var pinned: Vector2i = app.companion_window.position
	var elapsed := 0.0
	while elapsed < 10.0 and pet.state == "desk_travel":
		# Simulate a window manager refusing a move: the intended position may
		# advance but the real window is always back at its previous coordinate.
		app.companion_window.position = pinned
		pet.advance(DT, false, false)
		elapsed += DT
	clean("window refused movement")
	check(elapsed >= 2.4 and elapsed <= 2.6 and elapsed < budget and "走不动" in app.toast.text, "finite actual-foot stall")
	probes.stall = {"budget":budget,"exit_after":elapsed,"notice":app.toast.text}
	setup(320)
	tap()
	for n in pet.DESK_REPLAN_LIMIT:
		at("cushion", desk.windows.cushion.position + Vector2i(14, 0))
		pet.advance(DT, false, false)
		check(pet.desk_replans == n + 1 and pet.state == "desk_travel", "bounded replan %d" % n)
	at("cushion", desk.windows.cushion.position + Vector2i(14, 0))
	pet.advance(DT, false, false)
	clean("limit")
	check("摆好" in app.toast.text and pet.desk_replans == 0, "no endless routing")
	probes.limit = {"replanned":pet.DESK_REPLAN_LIMIT, "notice":app.toast.text}
	tap()
	check(pet.state == "desk_travel" and pet.desk_replans == 0 and not app.toast.visible, "fresh command recovers")
	check(until("desk_sleep"), "retry after blockage succeeds")

func pause_checks() -> void:
	for kind in ["modal", "hidden", "pressed_piece", "tray_restore"]:
		setup(320, "nearby", 96)
		app.remember_window()
		tap()
		for n in 64:
			pet.advance(DT, false, false)
		var left: float = pet.remaining
		var stopped: float = pet.desk_still
		var foot: Vector2 = app.desktop_foot()
		var goal: Vector2 = pet.desk_goal
		check(left > 0.0 and foot != app.pet_home(), kind + " in progress")
		if kind == "pressed_piece":
			button("cushion", true)
		if kind == "tray_restore":
			# Exercise app's hide/restore paths, without registering an OS tray icon.
			for cycle in 5:
				app.minimized_to_tray = true
				app.apply_mode()
				check(desk.windows.is_empty() and pet.suspended, "hidden releases windows")
				pet.advance(60.0, false, true)
				app.restore_from_tray()
				desk.area = AREA # headless does not expose a real work area
				pet.advance(0.0, false, false)
				check(pet.desk_replans == 0 and pet.remaining == left, "recreating identical windows is not a replan")
		else:
			for n in 1200:
				pet.advance(.05, kind == "modal", kind == "hidden")
		if kind == "pressed_piece":
			button("cushion", false)
		check(pet.remaining == left and pet.desk_still == stopped and pet.desk_goal == goal, kind + " no budget/time loss")
		check(app.desktop_foot() == foot and pet.state == "desk_travel", kind + " no snap")
		check(until("desk_sleep", 600), kind + " resumes")
		pauses.append({"mode":kind,"pause_s":300 if kind == "tray_restore" else 60,"remaining_preserved":left})
	setup(320)
	tap()
	pet.advance(60, false, true)
	desk.store_piece("cushion")
	pet.advance(.01, false, false)
	clean("stored while suspended")
	setup(320)
	tap()
	var old: Vector2 = pet.desk_goal
	pet.advance(60, false, true)
	at("cushion", desk.windows.cushion.position + Vector2i(25, 0))
	pet.advance(DT, false, false)
	check(pet.desk_replans == 1 and pet.desk_goal != old and until("desk_sleep"), "moved while suspended")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size() < 2 or DisplayServer.get_name() != "headless":
		quit(2)
		return
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	camp = app.model.state.camp
	settings = app.model.state.settings
	settings.pet_scale = 1.0
	settings.pet_locked = false
	settings.pet_fullscreen_hide = false
	settings.reduced_motion = false
	for id in ["claude", "mushroom"]:
		if id not in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(id)
	app.model.camp_goals.select_actor("claude")
	camp.pet_life.furniture.assign(["cushion", "plant"])
	app.switch_mode("pet")
	await process_frame
	await process_frame
	app.set_process(false)
	app.desktop_view.set_process(false)
	desk = app.desk_furniture
	pet = app.desktop_view.pet_life
	desk.place("cushion")
	desk.place("plant")
	for dpi in [96, 192]:
		for policy in ["nearby", "screen"]:
			for method in ["direct", "click", "micro1", "micro3"]:
				for n in range(1, 4):
					diagonal(dpi, policy, method, n)
	check(long_runs.size() == 48, "old diagonal comparison complete")
	small_run("short", 42, 1.0)
	small_run("turn", 305, 1.0, true)
	small_run("half", 460, .5)
	small_run("double", 460, 2.0)
	check(controls[0].budget < 16 and controls[2].budget > controls[3].budget, "short and scaled budgets")
	blockers()
	pause_checks()
	app.model.camp_goals.select_actor("mushroom")
	app.desktop_view.refresh()
	pet = app.desktop_view.pet_life
	small_run("slow_actor", 460, 1.0)
	check(pet.actor == "mushroom" and controls[-1].cruise == 15.0 and controls[-1].arrival_s > 16.0, "authored slow speed")
	app.audio.stop_all()
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"diagonals":long_runs,"steps":measured_steps,
		"controls":controls,"pauses":pauses,"probes":probes}, "\t"))
	f.close()
	print("P05 ", assertions, " checks; ", measured_steps, " steps; ", controls, " failures: ", failures.slice(0,20))
	quit(0 if failures.is_empty() else 1)
