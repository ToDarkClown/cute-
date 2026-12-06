extends SceneTree

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Deluxe = Arcade.Deluxe
const Rules = Deluxe.Breakout
const Data = Rules.Data
const Levels = preload("res://scripts/garden_guard/breakout_levels.gd")
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")
const Sound = preload("res://scripts/garden_guard/breakout_audio.gd")
var failures: Array[String] = []
var assertions := 0
var report := {}

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error(message)

func game(seed := 93, stage := 1) -> Dictionary:
	var a := Deluxe.new_game("play_ball", seed, false, stage)
	Deluxe.tick(a, .5)
	Deluxe.launch(a)
	return a

func model_basics() -> void:
	var a := game()
	check(a.shots == 1 and not a.await_launch, "First serve launches")
	check(Deluxe.valid(a), "New state accepted by the existing arcade validator")
	var hit := Rules.sweep_rect(Vector2(4, 35), Vector2(140, 0), Rect2(50, 26, 46, 18), 6)
	check(is_equal_approx(hit.z, 40.0 / 140.0) and hit.x == -1.0, "High-speed sweep hits the leading face")
	hit = Rules.sweep_rect(Vector2(40, 20.4), Vector2(6, 0), Rect2(50, 26, 46, 18), 6)
	check(hit.z == 2, "Rounded corner does not report an expanded-box false positive")
	var middle := Rules.paddle_vector(a, a.pet_x, 325.0)
	var left := Rules.paddle_vector(a, a.pet_x - Rules.half_width(a), 325.0)
	var right := Rules.paddle_vector(a, a.pet_x + Rules.half_width(a), 325.0)
	check(absf(middle.x) < 50 and left.x < -250 and right.x > 250, "Center and both edges produce distinct return angles")
	a.breakout.paddle_v = 640.0
	check(Rules.paddle_vector(a, a.pet_x, 325).x > middle.x, "Mouse sweep biases the outgoing direction")
	var copies := []
	for rate in [30, 60, 144]:
		var trial := game()
		for i in range(rate * 2):
			Deluxe.tick(trial, 1.0 / rate)
		copies.append(trial)
	check(copies[0].breakout.balls == copies[1].breakout.balls and copies[1].breakout.balls == copies[2].breakout.balls
		and copies[0].score == copies[2].score, "Same two seconds produce the same fixed-step trajectory at 30, 60 and 144 FPS")
	# Wood only appears from the second board on.
	a = game(93, 2)
	var b: Dictionary = a.breakout.bricks.filter(func(item): return item.type == "W")[0]
	Rules.damage_impact(a, b, Vector2.UP, 1)
	check(b.hp == 1 and a.score == 2, "Wood first contact scores a hit once")
	Rules.damage_impact(a, b, Vector2.UP, 1)
	Rules.damage_impact(a, b, Vector2.UP, 1)
	check(b.hp == 0 and a.score == 7, "Destroyed wood cannot score twice")
	var ball: Dictionary = a.breakout.balls[0]
	ball.x = 34.0
	ball.y = 319.0
	ball.vx = 19.0
	ball.vy = 522.0
	Deluxe.tick(a, .14)
	var elapsed: float = a.elapsed
	check(a.lives == 2 and a.await_launch, "One drain spends one life")
	Deluxe.tick(a, 1.0)
	check(a.lives == 2 and a.elapsed > elapsed, "Reserve serve doesn't stall the run clock")

func advanced() -> void:
	var stages := [1, 2, 3, 4, 5, 6, 10, 12, 15, 30, 100, 1000]
	for stage in stages:
		var trial := Deluxe.new_game("play_ball", 93, false, stage)
		check(Deluxe.valid(trial), "Stage %d has valid authored data" % stage)
		check(trial.breakout.bricks.any(func(b): return b.type == "L"), "Stage %d guarantees a power drop" % stage)
		check(trial.breakout.bricks.all(func(b): return Rules.FIELD.encloses(
			Rect2(Rules.center(b) - Rules.BRICK_SIZE * .5, Rules.BRICK_SIZE))), "Stage %d bricks sit inside the rails" % stage)
		check(physical_opening(stage), "Stage %d can be opened by a real serve and collision" % stage)
	var a := game(93, 4)
	var explosive: Dictionary = a.breakout.bricks.filter(func(b): return b.type == "X")[1]
	Rules.damage_impact(a, explosive, Vector2.UP, 1)
	check(a.breakout.events.filter(func(e): return e.kind == "burst").size() >= 3, "Explosion reaches neighboring explosives")
	check(a.breakout.left == a.breakout.bricks.filter(func(b): return b.hp > 0).size(),
		"Chain results remain consistent with remaining brick count")
	a = game()
	var point := Rules.serve_point(a)
	for power in Data.POWERS:
		Rules.apply_power(a, power, point)
	check(a.breakout.balls.size() == Data.MAX_BALLS, "Split and storm respect ball cap")
	check(a.breakout.powers.size() == 8 and Rules.half_width(a) > 55, "Eight timed effects coexist")
	check(a.breakout.net == 2, "Guard mesh starts with two charges")
	Deluxe.tick(a, .2)
	check(not a.breakout.bolts.is_empty(), "Automatic fire creates actual projectiles")
	check(Deluxe.valid(a), "Fully stacked state survives validation")
	var restored: Dictionary = Model.normalize(JSON.parse_string(JSON.stringify(a, "", true, true)))
	check(Deluxe.valid(restored), "Active multiball snapshot round-trips through JSON")
	Deluxe.tick(restored, .3)
	check(Deluxe.valid(restored), "Restored state advances through physics")
	a = game()
	var lucky: Dictionary = a.breakout.bricks.filter(func(b): return b.type == "L")[0]
	Rules.damage_impact(a, lucky, Vector2.UP, 1)
	check(a.breakout.drops.size() == 1 and a.breakout.drops[0].type == "triple", "First lucky crate guarantees a triple pickup")
	Deluxe.input(a, Vector2(206, 305))
	a.breakout.drops[0].x = a.pet_x
	a.breakout.drops[0].y = 300.0
	Deluxe.tick(a, .025)
	check(a.breakout.balls.size() == 3 and a.breakout.drops.is_empty(), "Catching a falling reward activates triple")
	a = game()
	var p := Rules.serve_point(a)
	Rules.apply_power(a, "net", p)
	var ball: Dictionary = a.breakout.balls[0]
	ball.x = 39.0
	ball.y = 318.0
	ball.vx = 35.0
	ball.vy = 340.0
	Deluxe.tick(a, .025)
	check(ball.vy < 0 and a.lives == 3 and a.breakout.net == 1, "Net reflects the ball and spends just one charge")
	Rules.apply_power(a, "magnet", p)
	ball.x = a.pet_x
	ball.y = 299.0
	ball.vy = 350.0
	Deluxe.tick(a, .025)
	check(ball.hold > 0.0 and not Deluxe.launch(a), "Magnetic catch has a short release delay")
	Deluxe.tick(a, .15)
	check(Deluxe.launch(a) and ball.hold == 0.0 and ball.vy < 0.0, "Magnetic release works while the normal game is active")
	Rules.apply_power(a, "slow", p)
	Deluxe.tick(a, .2)
	Rules.apply_power(a, "slow", p)
	check(a.breakout.powers.slow == Data.POWERS.slow[1], "Repeat pickup refreshes its configured duration")
	a = game(93, 2)
	var target: Dictionary = a.breakout.bricks.filter(func(b): return b.type == "W")[0]
	var target_center := Rules.center(target)
	Rules.apply_power(a, "fire", target_center)
	Rules.apply_power(a, "gold", target_center)
	ball = a.breakout.balls[0]
	ball.x = target_center.x
	ball.y = target_center.y + 17.0
	ball.vx = 9.0
	ball.vy = -410.0
	Deluxe.tick(a, .025)
	check(target.hp == 0 and ball.vy < 0 and a.score == 10, "Fire passes through a physical collision and gold doubles the destruction score")

func physical_opening(stage: int) -> bool:
	var trial := Deluxe.new_game("play_ball", 93, false, stage)
	Deluxe.tick(trial, .55)
	var launch_x := 240.0
	var best_time := 2.0
	for x in range(64, 417, 8):
		Deluxe.input(trial, Vector2(x, Rules.PADDLE_Y))
		var p := Rules.serve_point(trial)
		var d := Rules.serve_direction(trial) * 310.0
		var contact := 2.0
		var target := ""
		for b in trial.breakout.bricks:
			var rect := Rect2(Rules.center(b) - Rules.BRICK_SIZE * .5, Rules.BRICK_SIZE)
			var hit := Rules.sweep_rect(p, d, rect, Rules.RADIUS)
			if hit.z < contact:
				target = b.type
				contact = hit.z
		if target != "#" and contact < best_time:
			best_time = contact
			launch_x = float(x)
	Deluxe.input(trial, Vector2(launch_x, Rules.PADDLE_Y), true)
	Deluxe.tick(trial, .92)
	return Deluxe.valid(trial) and trial.score > 0

func progression() -> void:
	var m := Model.new()
	m.start_mission()
	m.state.mode = "garden"
	var store := Store.new()
	store.folder = "user://breakout_validation"
	m.economy_persist = func():return store.save(m.state)
	check(not m.camp_goals.start_activity("play_ball", false, 3), "Unreached boards cannot be used to start an activity")
	check(m.camp_goals.start_activity("play_ball"), "Start in the real companion model")
	var a: Dictionary = m.state.camp.activity
	Deluxe.tick(a, .8)
	Deluxe.launch(a)
	# Eight boards in a row: the first five authored, then generated ones.
	for stage in range(1, 9):
		var lucky: Dictionary = a.breakout.bricks.filter(func(b): return b.type == "L")[-1]
		for b in a.breakout.bricks:
			if b.id != lucky.id:
				while b.hp > 0:
					Rules.damage_impact(a, b, Vector2.UP, 1)
		while lucky.hp > 0:
			Rules.damage_impact(a, lucky, Vector2.UP, 1)
		Deluxe.tick(a, .01)
		a.economy_ms = stage * 60_000.0
		var before: int = m.state.profile.coins
		check(m.camp_goals.checkpoint_activity() and m.state.profile.coins > before,
			"Stage %d settles before board transition: %s" % [stage, store.error])
		var applied: int = m.state.profile.coins
		check(m.camp_goals.checkpoint_activity() and m.state.profile.coins == applied,
			"Stage %d checkpoint does not pay twice" % stage)
		Deluxe.tick(a, .7)
		check(not a.ended, "Stage %d clear never ends the run" % stage)
		check(a.stage == stage + 1 and a.await_launch, "Stage %d advances into a playable board" % stage)
		check(a.breakout.drops.any(func(d): return d.type == Levels.config_for(stage, a.level_seed).drop),
			"Guaranteed drop from a cleared board survives the transition")
		Deluxe.tick(a, .25)
		# A leftover pickup can still be caught on the new board and, for a ball
		# split, serve itself; either way the board must be playable.
		var seeded: bool = a.await_launch
		var playable: bool = Deluxe.launch(a) if seeded else not a.breakout.balls.is_empty()
		check(playable, "Stage %d can serve after its transition" % (stage + 1))
	check(a.stage == 9 and a.lives == 3, "Eight cleared boards cost no lives")
	check(a.score > Data.TIERS[1], "Clearing boards passes the coin tiers")
	var balance: int = m.state.profile.coins
	var cumulative: int = a.economy_checkpoint.paid
	Rules.finish(a, false)
	check(store.save(m.state), "Final active state can be persisted before settlement: " + store.error)
	var loaded: Variant = store.load_state()
	check(loaded != null and loaded.camp.activity.ended and loaded.camp.activity.stage == 9,
		"Pending settlement survives a disk round trip")
	var expected: int = 0
	m.camp_goals.activity_tick(1.2)
	check(m.state.profile.coins == balance + expected and m.state.camp.activity_result.coins == cumulative,
		"Effective score pays through the V3 profile")
	check(m.state.camp.activity_result.breakout.best_stage == 9, "Reached board is recorded")
	m.camp_goals.finish_activity()
	check(m.state.profile.coins == balance + expected, "Repeated settlement does not credit twice")
	check(store.save(m.state) and store.load_state().camp.breakout_checkpoint == 9, "Unlocked board persists to disk")
	check(m.state.camp.breakout_best.stage == 9 and m.state.camp.breakout_best.combo >= 0,
		"Best board lives in the optional camp record")
	check(m.camp_goals.start_activity("play_ball", false, 8) and m.state.camp.activity.stage == 8,
		"Continue can begin on an unlocked board")
	check(not m.camp_goals.start_activity("play_ball", false, 11), "Locked boards stay locked")
	m.state.profile.coins = 999999999
	a = m.state.camp.activity
	a.score = 60
	a.economy_ms = 10000.0
	Rules.finish(a, false)
	m.camp_goals.activity_tick(1.2)
	check(m.state.camp.activity_result.coins == 1 and store.save(m.state)
		and store.load_state().camp.activity_result.coins == 1, "Wallet cap records the actual one-coin credit")

	m.economy_persist = Callable()

func render_capture(window: Window, name: String) -> Image:
	await RenderingServer.frame_post_draw
	var frame := window.get_texture().get_image()
	frame.save_png(OS.get_cmdline_user_args()[0].get_base_dir() + "/breakout_" + name + ".png")
	return frame

func key(window: Window, code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = down
	window.push_input(ev, true)

func visible_run() -> void:
	var app: Node = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.switch_mode("garden")
	check(app.model.camp_goals.start_activity("play_ball"), "Native activity window opened")
	app.resize_companion()
	await process_frame
	var window: Window = app.companion_window
	var a: Dictionary = app.model.state.camp.activity
	var arena: Control = app.desktop_view.get_child(0)
	Deluxe.tick(a, .65)
	await process_frame
	check(not arena.action.disabled, "Launch control is available after the intro")
	check(arena.guide == null or not arena.guide.visible, "No instruction banner hangs over the felt")
	await render_capture(window, "ready")
	key(window, KEY_ENTER, true)
	key(window, KEY_ENTER, false)
	check(a.shots == 1 and not a.await_launch, "Enter launches in the native window")
	# Held keys are driven through the cabinet itself so the check never depends
	# on which window owns OS focus in the test harness.
	var press := InputEventKey.new()
	press.keycode = KEY_D
	press.pressed = true
	arena._input(press)
	arena._physics_process(1.0 / 60.0)
	arena._physics_process(1.0 / 60.0)
	var release := InputEventKey.new()
	release.keycode = KEY_D
	arena._input(release)
	check(a.pet_x > 250.0, "Held D moves the responsive paddle")
	a.stage = 10
	Rules.board(a)
	Deluxe.tick(a, .65)
	Deluxe.launch(a)
	await process_frame
	await render_capture(window, "brick_types")
	for power in Data.POWERS:
		Rules.apply_power(a, power, Rules.serve_point(a))
	var bomb: Dictionary = a.breakout.bricks.filter(func(b): return b.type == "X")[0]
	Rules.damage_impact(a, bomb, Vector2.UP, a.breakout.balls[0].id)
	await process_frame
	await process_frame
	var view: Control = arena.breakout_view
	check(view.effects.any(func(fx): return fx.kind == "burst" and fx.until > view.clock),
		"Visible impact receives explosion feedback from committed gameplay")
	check(view.notes.is_empty() or view.notes.size() <= 3, "Pickup notes stay stacked and bounded")
	check(view.effects.size() == view.FX_CAP and view.particle_budget >= 0, "Effect pool and draw budget remain bounded")
	check(arena.breakout_audio.players.size() == arena.breakout_audio.MAX_VOICES
		and arena.breakout_audio.clips.size() == Sound.VOICES.size(), "Original sound bank is loaded into a bounded voice pool")
	await render_capture(window, "chain")
	# Completion and hand-off: capture both halves of the transition.
	for b in a.breakout.bricks:
		while b.hp > 0:
			Rules.damage_impact(a, b, Vector2.UP, 1)
	Deluxe.tick(a, .2)
	await process_frame
	await process_frame
	await render_capture(window, "clear")
	check(a.breakout.left == 0 and a.stage_wait > 0.0, "Cleared board holds a short hand-off")
	Deluxe.tick(a, .55)
	await process_frame
	await process_frame
	await create_timer(.18).timeout
	await render_capture(window, "stage_card")
	check(a.stage == 11 and a.await_launch, "Next board opens on the same life count")
	check(view.stage_card > 0.0 and view.stage_name.length() > 0, "Stage card names the new board")
	# Pause is a real state, not a hidden timer.
	arena.toggle_breakout_pause()
	await process_frame
	await process_frame
	check(a.paused and arena.action.text == "继续", "Pause swaps the launch control for resume")
	await render_capture(window, "pause")
	arena.toggle_breakout_pause()
	check(not a.paused, "Pause toggles back")
	# A reward board, five stages after the last one.
	a.stage = 15
	Rules.board(a)
	Deluxe.tick(a, .7)
	await process_frame
	await create_timer(.18).timeout
	await render_capture(window, "special")
	check(view.stage_special == "multiball", "Special boards are flagged for the card")
	# Sampling runs on a clean board so it measures the cabinet, not a stage fade.
	Deluxe.tick(a, .6)
	Deluxe.launch(a)
	var frame_times: Array[float] = []
	var previous := Time.get_ticks_usec()
	for i in range(120):
		if a.ended:
			break
		if a.await_launch:
			Deluxe.tick(a, .3)
			Deluxe.launch(a)
		var balls: Array = a.breakout.balls
		if not balls.is_empty():
			Deluxe.input(a, Vector2(balls[0].x, Rules.PADDLE_Y))
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frame_times.append((now - previous) / 1000.0)
		previous = now
	frame_times.sort()
	check(frame_times.size() >= 30, "Visual stress sampling ran on the active cabinet")
	if not frame_times.is_empty():
		report.frame_ms = {"samples": frame_times.size(), "median": frame_times[frame_times.size() / 2],
			"p95": frame_times[mini(frame_times.size() - 1, int(frame_times.size() * .95))]}
	# Test a compact native window as well as the default 1.5× window.
	window.size = Vector2i(480, 400)
	await process_frame
	var small := await render_capture(window, "compact")
	check(small.get_width() <= 525 and small.get_height() <= 445, "Compact window still renders without resizing logical gameplay")
	app.model.state.settings.reduced_motion = true
	await process_frame
	await process_frame
	check(view.reduced and view.tracks.is_empty(), "Reduced motion removes ball trails")
	app.model.state.settings.reduced_motion = false
	a.score = 60
	var checkpoint: Dictionary = a.get("economy_checkpoint", {})
	a.economy_ms = maxf(float(a.get("economy_ms", 0.0)), float(checkpoint.get("elapsed_ms", 0.0))) + 60000.0
	a.economy_credit = maxi(int(a.get("economy_credit", 0)), int(checkpoint.get("credit", 0))) + 60
	var payout: int = app.model.camp_goals.Registry.preview(a)
	var balance: int = app.model.state.profile.coins
	var paid_before: int = checkpoint.get("paid", 0)
	Rules.finish(a, false)
	a.end_for = 0
	app._process(.01)
	app.desktop_view.refresh()
	await create_timer(1.0).timeout
	var receipt: Label = app.desktop_view.find_child("ArcadeCoinResult", true, false)
	check(payout > paid_before and receipt.text == "+" + app.model.Economy.format(payout)
		and app.model.state.profile.coins == balance + payout - paid_before,
		"Visible result foregrounds actual V3 deposits")
	await render_capture(window, "settlement")
	check(not is_instance_valid(arena), "Ending the round frees the cabinet, audio voices and input handlers")

func run() -> void:
	model_basics()
	var args := OS.get_cmdline_user_args()
	if "--p0" not in args:
		advanced()
	if "--p0" not in args and "--p1" not in args:
		progression()
		if DisplayServer.get_name() != "headless":
			await visible_run()
	var report_path: String = args[0]
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	report.assertions = assertions
	report.failures = failures
	file.store_string(JSON.stringify(report, "  "))
	print(JSON.stringify(report))
	quit(int(not failures.is_empty()))
