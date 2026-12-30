extends SceneTree

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Deluxe = Arcade.Deluxe
const Bubble = Deluxe.Bubble
const Grid = Bubble.Grid
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")
const BubbleView = preload("res://scripts/garden_guard/s5_bubble_view.gd")
var failures: Array[String] = []
var assertions := 0
var economy := {}
var performance := {}

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		push_error(message)

func fresh(seed_value: int = 71) -> Dictionary:
	var a := Deluxe.new_game("play_bubble", seed_value, false)
	a.ready_for = 0.0
	return a

func fixture(a: Dictionary, cells: Array) -> void:
	a.grid.clear()
	a.bubble.parity = 0
	a.bubble.revision += 1
	for cell: Array in cells:
		Bubble.add(a, Vector2i(cell[0], cell[1]), cell[2], cell.size() == 4)

func last(a: Dictionary, kind: String) -> Dictionary:
	for i in range(a.events.size() - 1, -1, -1):
		if a.events[i].kind == kind:
			return a.events[i]
	return {}

func jump(level: int, world: int) -> Dictionary:
	var a := Deluxe.new_game("play_bubble", 4242, false, level, true, world)
	a.ready_for = 0.0
	return a

func fingerprint(a: Dictionary) -> String:
	var cells: Array = a.grid.map(func(b): return [int(b.row), int(b.col), int(b.color)])
	cells.sort_custom(func(x: Array, y: Array) -> bool:
		return x[0] < y[0] if x[0] != y[0] else x[1] < y[1])
	return JSON.stringify(cells)

func anchored(a: Dictionary) -> bool:
	var board := Grid.indexed(a.grid)
	var roots := []
	for cell: Vector2i in board:
		if cell.y == 0:
			roots.append(cell)
	return Grid.connected(board, roots, 0).size() == board.size()

func generated_boards() -> void:
	# Levels 1-5 are handcrafted: same board for every player, every run.
	var first := jump(1, 4242)
	var second := jump(1, 777)
	expect(fingerprint(first) == fingerprint(second), "handcrafted opener ignores the run seed")
	expect(Bubble.colors(first).size() == 3, "level 1 uses three colours")
	var seen := {}
	for level in range(1, 6):
		var a := jump(level, 4242)
		expect(Deluxe.valid(a), "handcrafted level %d validates" % level)
		expect(a.grid.size() >= 24, "handcrafted level %d has enough bubbles" % level)
		expect(anchored(a), "handcrafted level %d hangs from the ceiling" % level)
		seen[fingerprint(a)] = true
	expect(seen.size() == 5, "all five handcrafted levels use a different layout")
	# Generated levels: legal, anchored, varied, and steeped in four colours+.
	var shapes := {}
	var layouts := {}
	for level in range(6, 46):
		var a := jump(level, 4242)
		shapes[a.bubble.template] = true
		layouts[fingerprint(a)] = true
		expect(Deluxe.valid(a), "generated level %d validates" % level)
		expect(Bubble.colors(a).size() >= 4, "generated level %d uses at least four colours" % level)
		expect(anchored(a), "generated level %d hangs from the ceiling" % level)
	expect(shapes.size() >= 4, "generated levels rotate through at least four shapes")
	expect(layouts.size() >= 38, "consecutive generated levels differ")
	# A reachable opening exists on every level a player can actually reach.
	var openings := 0
	for level in [6, 9, 14, 23, 41, 77]:
		var a := jump(level, 4242)
		var trial: Dictionary = a.duplicate(true)
		for x in [240.0, 180.0, 300.0, 110.0, 370.0]:
			if Deluxe.input(trial, Vector2(x, 154), true):
				Deluxe.tick(trial, 1.2)
				if trial.score > 0:
					openings += 1
					break
	expect(openings == 6, "every sampled generated level exposes a reachable match")
	# Same world and level reproduce exactly; a different world does not.
	expect(fingerprint(jump(37, 4242)) == fingerprint(jump(37, 4242)), "same world reproduces level 37")
	expect(fingerprint(jump(37, 4242)) != fingerprint(jump(37, 777)), "different worlds differ at level 37")
	# High numbers keep initialising instead of ending the run.
	for level in [100, 500, 1000, 10000]:
		var a := jump(level, 4242)
		expect(a.stage == level and a.grid.size() > 0 and Deluxe.valid(a), "level %d initialises" % level)
		expect(Bubble.colors(a).size() >= 4, "level %d keeps a real palette" % level)
	# The board never changes once it is dealt.
	var locked := jump(19, 4242)
	var stamp := fingerprint(locked)
	Deluxe.tick(locked, .5)
	expect(fingerprint(locked) == stamp, "level layout stays fixed while preparing")
func trajectory() -> void:
	var a := fresh()
	fixture(a, [[5, 0, 3]])
	for x in [20.0, 460.0]:
		var start := a.duplicate(true)
		var aim := Vector2(x, 318)
		Deluxe.input(a, aim)
		var route := Bubble.preview(a)
		expect(route.points.size() >= 4, "shallow angle predicts multiple bounces")
		expect(is_equal_approx(route.points[1].x, Grid.LEFT if x < 100 else Grid.RIGHT), "correct first wall")
		expect(route.cell != Grid.INVALID, "reflected path has a legal destination")
		a.color = 1
		expect(Deluxe.input(a, aim, true), "shot accepted")
		expect(not Deluxe.input(a, aim, true) and not Deluxe.input(a, aim, false, true), "rapid fire and mid-flight swap rejected")
		expect(Deluxe.valid(Model.normalize(JSON.parse_string(JSON.stringify(a)))), "mid-flight path survives JSON")
		var corrupt := a.duplicate(true)
		corrupt.shot.points[1][0] = 240.0
		expect(not Deluxe.valid(corrupt), "modified bounce path fails validation")
		Deluxe.input(a, Vector2(240, 74))
		Deluxe.tick(a, 2.0)
		expect(a.shot.is_empty() and Grid.indexed(a.grid).has(route.cell), "committed flight reaches prediction despite a later aim change")
		expect(not last(a, "bounce").is_empty() and a.shots == 1, "bounce emitted exactly once per crossed wall")
		a = start
	a.color = 0
	a.next = 3
	expect(Deluxe.input(a, Grid.ORIGIN, false, true) and a.color == 3 and a.next == 0, "swap current and next")
	expect(Grid.direction(Vector2(460, 329)).angle_to(Vector2.UP) <= Grid.MAX_AIM + .0001, "aim angle limited to 75 degrees")
	var board := Grid.indexed(a.grid)
	var contact := Vector2i(5, 0)
	for adjacent in Grid.neighbors(contact, 0):
		if Grid.legal(adjacent, 0):
			board[adjacent] = {}
	expect(Grid.landing(board, 0, Grid.position(contact, 0) + Vector2(0, Grid.PITCH), contact) == Grid.INVALID, "surrounded hit cannot jump to another slot")

func outcomes() -> void:
	var a := fresh()
	fixture(a, [[2, 0, 0], [2, 1, 1], [3, 1, 1], [3, 2, 2]])
	a.color = 1
	a.next = 2
	Bubble.resolve(a, Vector2i(1, 1), Vector2i(2, 1), 1, Vector2.ZERO)
	expect(a.score == 50 and a.grid.size() == 1 and a.bubble.max_pop == 3 and a.bubble.max_fall == 1, "triple and disconnected piece settle immediately")
	expect(a.color == 0 and a.next == 0 and Bubble.colors(a) == [0], "extinct colors removed from both ammo slots")
	fixture(a, [[0, 0, 2], [1, 0, 2], [2, 0, 2], [3, 0, 2], [4, 0, 2], [5, 0, 2]])
	a.bubble.energy = 6
	Bubble.resolve(a, Vector2i(4, 1), Vector2i(4, 0), Bubble.RAINBOW, Vector2.ZERO)
	expect(a.bubble.max_pop == 7 and a.best_combo == 2 and a.score == 206, "rainbow seven-match and combo multiplier")
	expect(a.bubble.energy == Bubble.ENERGY_TARGET and not last(a, "rainbow").is_empty(), "rainbow gives a distinct event and charges energy")
	expect(a.stage_wait > 0.0 and not a.ended, "clear enters transition")
	Deluxe.tick(a, 1.0)
	expect(a.stage == 2 and not a.grid.is_empty() and a.next == Bubble.BOMB and a.bubble.energy == 0,
		"new board loads the special earned by the final match")
	a = fresh()
	var cells := [[2, 0, 0], [2, 1, 1], [3, 1, 1, true]]
	for item in [[3,2],[4,2],[5,2],[6,2],[3,3],[4,3],[5,3],[6,3],[4,4],[5,4],[6,4]]:
		cells.append([item[0], item[1], 2])
	fixture(a, cells)
	Bubble.resolve(a, Vector2i(1, 1), Vector2i(2, 1), 1, Vector2.ZERO)
	expect(a.bubble.max_fall == 11 and last(a, "fall").balls.size() == 11 and a.grid.size() == 1, "eleven suspended bubbles detached")
	expect(a.bubble.credit == 290 and last(a, "gold").value == 1 and last(a, "reward").value == 1, "gold bubble contributes once to existing reward tiers")
	a = fresh()
	fixture(a, [[2, 0, 0], [3, 0, 0], [2, 1, 1], [3, 1, 2], [2, 2, 3]])
	a.bubble.energy = 7
	Bubble.resolve(a, Vector2i(3, 2), Vector2i(2, 1), Bubble.BOMB, Vector2.ZERO)
	expect(not last(a, "bomb").is_empty() and a.bubble.max_pop == 4, "bomb hits its immediate hex neighbors")
	expect(a.next == Bubble.BOMB and a.bubble.energy == 0, "energy creates guaranteed special ammo")
	a = fresh()
	fixture(a, [[4, 0, 0], [5, 0, 0]])
	a.misses = 4
	Bubble.resolve(a, Vector2i(4, 1), Vector2i(4, 0), 0, Vector2.ZERO)
	expect(a.stage_wait > 0.0 and a.bubble.press == 0.0 and not a.ended, "clear resolves before potential descent or failure")

func pressure() -> void:
	var a := fresh()
	var column_cells := []
	for r in range(Grid.DANGER_ROW - 1):
		column_cells.append([0, r, r % 4])
	fixture(a, column_cells)
	a.misses = 4
	Bubble.resolve(a, Vector2i(0, Grid.DANGER_ROW - 1), Vector2i(0, Grid.DANGER_ROW - 2), 2, Vector2.ZERO)
	expect(not last(a, "warn").is_empty() and not Bubble.can_play(a), "fifth miss starts warning with input locked")
	expect(Deluxe.valid(a), "warning can be saved")
	var old := {}
	for item in a.grid:
		old[item.id] = Grid.position(Vector2i(item.col, item.row), 0)
	Deluxe.tick(a, Bubble.WARNING_TIME + .01)
	expect(a.bubble.parity == 1 and not a.ended, "parity changes before final failure check")
	for item in a.grid:
		if old.has(item.id):
			var p := Grid.position(Vector2i(item.col, item.row), 1)
			expect(p.is_equal_approx(Vector2(old[item.id]) + Vector2(0, Grid.ROW_HEIGHT)), "descent preserves horizontal position")
	Deluxe.tick(a, Bubble.PRESS_TIME)
	expect(a.ended and a.feedback.contains("警戒线"), "danger line ends round only after descent")
	expect(a.get("end_cause", "") == "line", "line failure is tagged for its own exit animation")
	a = fresh()
	a.elapsed = 119.98
	Deluxe.tick(a, .1)
	expect(not a.ended and a.elapsed > 120.0, "new bubble rounds continue after 120 seconds")
	expect(a.get("end_cause", "").is_empty(), "idle time is not a failure event")
	var fixed_aim := Vector2(240, 120)
	a = fresh(7717)
	for step in range(3600):
		if a.ended:
			break
		Deluxe.input(a, fixed_aim, true)
		Deluxe.tick(a, 1.0 / 30.0)
	expect(a.ended and a.get("end_cause") == "line" and a.shots > 5,
		"repeated shots with one aim eventually fail at the real line")

func previews() -> void:
	# The guide must be an exact, side-effect-free forecast of the real blast.
	var compared := 0
	for seed_value in range(1, 26):
		for color in [Bubble.BOMB, Bubble.RAINBOW]:
			var a := fresh(seed_value * 7717)
			a.color = color
			a.next = 0
			for aim in [Vector2(120, 180), Vector2(200, 120), Vector2(300, 150), Vector2(390, 210)]:
				var trial: Dictionary = a.duplicate(true)
				trial.aim = [aim.x, aim.y]
				trial.shot = {}
				trial.bubble.press = 0.0
				var stamp := JSON.stringify([trial.grid, trial.score, trial.bubble, trial.rng,
					trial.events.size(), trial.misses, trial.combo])
				var prediction := Bubble.preview_outcome(trial)
				expect(JSON.stringify([trial.grid, trial.score, trial.bubble, trial.rng,
					trial.events.size(), trial.misses, trial.combo]) == stamp,
					"preview never mutates score, grid, energy or random state")
				expect(trial.grid.size() == a.grid.size(), "preview leaves the board intact")
				if color == Bubble.RAINBOW and prediction.is_empty():
					continue
				if prediction.is_empty():
					continue
				var route := Bubble.preview(trial)
				expect(prediction.cell == route.cell, "preview uses the committed landing slot")
				var expected := {}
				for cell in prediction.direct:
					if cell != prediction.cell:
						expected[cell] = true
				for cell in prediction.loose:
					expected[cell] = true
				var before := Grid.indexed(trial.grid)
				var real: Dictionary = trial.duplicate(true)
				Bubble.resolve(real, route.cell, route.contact, color, Vector2.ZERO)
				var after := Grid.indexed(real.grid)
				var removed := {}
				for cell: Vector2i in before:
					if not after.has(cell):
						removed[cell] = true
				expect(removed.size() == expected.size() and removed.keys().all(func(cell): return expected.has(cell)),
					"preview matches the resolved blast at seed %d" % seed_value)
				compared += 1
	expect(compared >= 60, "specials were forecast across many boards")
	# Ordinary ammo never draws a clear preview.
	var plain := fresh(31)
	plain.color = 1
	expect(Bubble.preview_outcome(plain).is_empty(), "normal bubbles keep the plain aim guide")
	# A rainbow over an empty area must not promise a clear.
	var lonely := fresh(32)
	lonely.color = Bubble.RAINBOW
	lonely.grid.clear()
	Bubble.add(lonely, Vector2i(0, 0), 0)
	lonely.aim = [240.0, 120.0]
	var guess := Bubble.preview_outcome(lonely)
	expect(guess.is_empty() or guess.direct.is_empty(), "rainbow without neighbours shows no fake clear")
	# While a shot is airborne the guide is gone.
	var flying := fresh(33)
	flying.color = Bubble.BOMB
	flying.aim = [240.0, 120.0]
	expect(Deluxe.input(flying, Vector2(240, 120), true), "bomb shot accepted")
	expect(Bubble.preview_outcome(flying).is_empty(), "no preview while the bubble is in flight")

func saves() -> void:
	var model := Model.new()
	var store := Store.new()
	var c: Dictionary = model.state.camp
	expect(model.camp_goals.start_activity("play_bubble"), "normal camp entry creates bubble cabinet")
	var a: Dictionary = c.activity
	a.ready_for = 0
	Deluxe.input(a, Vector2(240, 110), true)
	Deluxe.tick(a, .14)
	expect(store.save(model.state), "in-flight save accepted: " + store.error)
	var loaded: Variant = store.load_state()
	expect(loaded is Dictionary and loaded.camp.activity.shot == Model.normalize(a.shot), "in-flight save reloads exact launch")
	var wallet: int = model.state.profile.coins
	model.camp_goals.stop_activity()
	expect(model.state.profile.coins == wallet and c.activity_result.is_empty(), "mid-round exit pays nothing")
	model.camp_goals.start_activity("play_bubble")
	a = c.activity
	a.score = 750
	a.bubble.credit = Bubble.COIN_GOALS[-1]
	a.economy_ms = 60000.0
	Bubble.finish(a, "泡泡触及警戒线", "line")
	model.camp_goals.finish_activity()
	model.camp_goals.finish_activity()
	var expected: int = model.camp_goals.Registry.quote("play_bubble", Bubble.COIN_GOALS[-1], 60000)
	expect(model.state.profile.coins == wallet + expected and c.activity_result.coins == expected, "wallet settles once")
	expect(c.activity_result.bubble.record and c.bubble_best == 750, "record flagged and persisted separately from legacy score")
	expect(store.save(model.state), "new result accepted: " + store.error)
	loaded = store.load_state()
	expect(loaded is Dictionary and loaded.camp.activity_result == Model.normalize(c.activity_result), "new result restores")
	model.camp_goals.stop_activity()
	var old := Deluxe.new_game("play_bubble", 7, false, 1, false)
	expect(Deluxe.valid(old) and Arcade.valid(Arcade.legacy_new_game("play_bubble", 1, false)), "old version 3 and version 4 activities remain readable")
	model.camp_goals.start_activity("play_bubble")
	model.state.profile.coins = 999999999
	c.activity.bubble.credit = 12
	c.activity.economy_ms = 4000.0
	model.camp_goals.finish_activity()
	expect(c.activity_result.coins == 1 and store.valid(model.state), "wallet cap reports the actual deposit")

func simulate(seed_value: int, modern: bool, careful: bool) -> Dictionary:
	var a := Deluxe.new_game("play_bubble", seed_value, false, 1, modern)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var wall_time := 1.5
	Deluxe.tick(a, 1.5)
	while not a.ended and a.shots < 40 and wall_time < 150.0:
		if a.stage_wait > 0.0:
			wall_time += a.stage_wait
			Deluxe.tick(a, a.stage_wait)
			continue
		var wait := 3.1
		var directions: Array[Vector2] = [Vector2(rng.randf_range(40, 440), rng.randf_range(140, 318))]
		if careful:
			for x in range(65, 421, 35):
				directions.append(Vector2(x, 185))
		var best: Dictionary = {}
		var merit := -INF
		var best_delay := 0.0
		for swapped in ([false, true] if careful else [false]):
			for at in directions:
				var next := a.duplicate(true)
				if swapped:
					Deluxe.input(next, at, false, true)
				if not Deluxe.input(next, at, true):
					continue
				var delay := 0.0
				while delay < wait and not next.ended and (not next.shot.is_empty() or (modern and next.bubble.press > 0)):
					var step := minf(.05, wait - delay)
					Deluxe.tick(next, step)
					delay += step
				var gain := float(next.score - a.score) - (350.0 if next.ended else 0.0)
				if gain > merit:
					best = next
					best_delay = delay
					merit = gain
		if best.is_empty():
			Deluxe.tick(a, wait)
			wall_time += wait
			continue
		if not best.ended and best.stage_wait <= 0:
			Deluxe.tick(best, wait - best_delay)
			best_delay = wait
		wall_time += best_delay
		a = best
	var credit: int = a.bubble.credit if modern else a.score
	var quote := Model.Companion.Registry.quote("play_bubble", credit, int(a.elapsed * 1000))
	return {"seconds": wall_time + 1.1, "coins": quote, "stage": a.stage, "score": a.score}

func economy_check() -> void:
	for careful in [false, true]:
		var summary := {}
		for modern in [false, true]:
			var seconds := 0.0
			var coins := 0
			var stages := 0
			var runs := 12 if careful else 40
			var rounds := []
			for i in range(1, runs + 1):
				var round_result := simulate(i * 11887, modern, careful)
				seconds += round_result.seconds
				coins += round_result.coins
				stages += round_result.stage
				rounds.append(round_result)
			summary["new" if modern else "old"] = {"runs": runs, "seconds": seconds, "coins": coins,
				"coins_per_minute": coins * 60.0 / seconds, "avg_stage": stages / float(runs), "rounds": rounds}
		economy["aimed" if careful else "random"] = summary

func view_orphan_check() -> void:
	var before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for i in range(4):
		var view := BubbleView.new()
		view.configure(Deluxe.new_game("play_bubble", 42 + i, false), ThemeDB.fallback_font, 0)
		root.add_child(view)
		await process_frame
		view.queue_free()
		await process_frame
		await process_frame
	var after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	expect(after == before, "repeated bubble view lifecycles leak zero orphan nodes (%d -> %d)" % [before, after])

func run() -> void:
	generated_boards()
	trajectory()
	outcomes()
	pressure()
	previews()
	saves()
	await view_orphan_check()
	if "--economy" in OS.get_cmdline_user_args():
		economy_check()
	if DisplayServer.get_name() != "headless":
		await visual()
	var report := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions": assertions, "failures": failures, "economy": economy, "performance": performance}, "\t"))
	report.close()
	print("S5 bubble: ", assertions, " checks, ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)

func frames(count: int = 4) -> void:
	for i in range(count):
		await process_frame

func key(window: Window, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	window.push_input(event, true)
	event = InputEventKey.new()
	event.keycode = keycode
	window.push_input(event, true)

func click(window: Window, at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		window.push_input(event, true)

func capture(window: Window, name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := window.get_texture().get_image()
	var path := OS.get_cmdline_user_args()[0].get_base_dir() + "/bubble_" + name + ".png"
	expect(image.save_png(path) == OK, "capture " + name)

func timings(view: Control, audio: Node, a: Dictionary, light: bool, ammo: int = -1) -> Dictionary:
	view.light_fx = light
	if ammo >= 0:
		a.color = ammo
	var frame_ms: Array[float] = []
	var work_ms: Array[float] = []
	var previous := Time.get_ticks_usec()
	for i in range(120):
		var before := Time.get_ticks_usec()
		# Sustain bursts and changing aim so the shader, pool and guide are exercised.
		if i % 12 == 0:
			view.receive({"kind": "pop", "x": 240.0, "y": 173.0, "color": 1, "value": 22,
				"balls": Bubble.snapshot(Grid.indexed(a.grid), Grid.indexed(a.grid), 0).slice(0, 22)}, audio)
		a.aim = [140.0 + i * 1.75, 165.0]
		view.frame(a, 1.0 / 60.0, false, 4, audio)
		work_ms.append((Time.get_ticks_usec() - before) / 1000.0)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frame_ms.append((now - previous) / 1000.0)
		previous = now
	frame_ms.sort()
	work_ms.sort()
	return {"p50_ms": frame_ms[60], "p95_ms": frame_ms[113], "logic_p95_ms": work_ms[113]}

func visual() -> void:
	var app: Node = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames(8)
	app.switch_mode("pet")
	app.model.state.settings.large_text = true
	app.model.state.settings.volume = 0.0
	app.model.camp_goals.stop_activity()
	app.model.camp_goals.start_activity("play_bubble")
	app.resize_companion()
	await frames()
	var window: Window = app.companion_window
	var a: Dictionary = app.model.state.camp.activity
	a.ready_for = 0.0
	var arena: Control = app.desktop_view.get_child(0)
	var cabinet: Control = arena.garden_bubble_view
	expect(window.content_scale_size == Vector2i(480, 400), "uses existing logical cabinet size")
	expect(is_instance_valid(cabinet), "modern cabinet is active")
	await capture(window, "board")
	var old: Vector2i = window.size
	window.size = Vector2i(384, 320)
	await frames()
	app.resize_companion()
	await frames()
	expect(window.size == Vector2i(384, 320), "small size keeps original aspect ratio")
	await capture(window, "small")
	window.size = Vector2i(552, 460)
	await frames()
	app.resize_companion()
	await frames()
	expect(window.size == Vector2i(552, 460), "large size keeps original aspect ratio")
	await capture(window, "large")
	window.size = old
	await frames()
	var pressed: Array = [a.color, a.next]
	if pressed[0] == pressed[1]:
		a.next = (a.next + 1) % 4
		pressed[1] = a.next
	await frames()
	click(window, arena.bubble_swap.get_rect().get_center())
	expect([a.color, a.next] == [pressed[1], pressed[0]] and a.shots == 0, "clicking next swaps only")
	key(window, KEY_X)
	expect([a.color, a.next] == pressed and a.shots == 0, "X swaps only")
	# Comfort settings moved behind one gear in the top bar; the toggles must never fire.
	var gear: Control = arena.get_node("ArcadeToolbar/Settings")
	click(window, gear.get_global_rect().get_center())
	await frames()
	expect(arena.settings_open, "gear opens the settings panel")
	var symbol_at: Vector2 = arena.symbol_toggle.get_global_rect().get_center()
	var light_at: Vector2 = arena.light_toggle.get_global_rect().get_center()
	click(window, symbol_at)
	expect(cabinet.symbols and a.shots == 0, "symbol control cannot fire")
	click(window, light_at)
	expect(cabinet.light_fx and a.shots == 0, "light effect control cannot fire")
	await capture(window, "symbols")
	click(window, Vector2(241, 150))
	await frames()
	expect(not arena.settings_open and a.shots == 0, "field click closes settings without firing")
	# Top bar window controls must never fire a shot either.
	var volume_button: Control = arena.get_node("ArcadeToolbar/Volume")
	var volume_panel: Control = arena.get_node("ArcadeVolumeSettings")
	click(window, volume_button.get_global_rect().get_center())
	await frames()
	expect(volume_panel.visible and a.shots == 0, "volume control opens its panel without firing")
	click(window, volume_button.get_global_rect().get_center())
	await frames()
	expect(not volume_panel.visible and a.shots == 0, "volume control closes again without firing")
	var minimize_button: Control = arena.get_node("ArcadeToolbar/Minimize")
	expect(minimize_button.get_global_rect().get_center().x < volume_button.get_global_rect().get_center().x, "window controls keep their order")
	click(window, Vector2(25, 38))
	expect(a.shots == 0, "header click cannot fire")
	key(window, KEY_SPACE)
	key(window, KEY_SPACE)
	expect(a.shots == 1, "Space fires once while a shot is in progress")
	Deluxe.tick(a, 2.0)
	if a.stage_wait > 0:
		Deluxe.tick(a, 2.0)
	click(window, Vector2(241, 150))
	expect(a.shots == 2, "playfield click shoots")
	Deluxe.tick(a, 2.0)
	# Build deterministic pop/drop and coin flight for visual inspection.
	a.shot = {}
	a.ended = false
	a.stage_wait = 0
	a.bubble.press = 0
	a.bubble.credit = Bubble.COIN_GOALS[0] - 5
	a.economy_ms = 60000.0
	var wallet_before_burst: int = app.model.state.profile.coins
	a.score = 0
	a.combo = 1
	fixture(a, [[2, 0, 0], [2, 1, 1], [3, 1, 1], [3, 2, 2, true], [4, 2, 3], [4, 3, 3]])
	Bubble.resolve(a, Vector2i(1, 1), Vector2i(2, 1), 1, Vector2.ZERO)
	await frames(12)
	await capture(window, "burst")
	expect(a.score == 108 and cabinet.reward_target == Model.Companion.Registry.preview(a) and app.model.state.profile.coins == wallet_before_burst, "visual effects never settle score or coins")
	await frames(24)
	await capture(window, "drops")
	# Keep the full app rendering while measuring both FX budgets.
	Bubble.prepare(a)
	arena.set_process(false)
	performance["full"] = await timings(cabinet, arena.garden_bubble_audio, a, false)
	performance["light"] = await timings(cabinet, arena.garden_bubble_audio, a, true)
	performance["special"] = await timings(cabinet, arena.garden_bubble_audio, a, false, Bubble.BOMB)
	performance["renderer"] = RenderingServer.get_video_adapter_name()
	performance["window"] = [window.size.x, window.size.y]
	arena.set_process(true)
	var coins: int = app.model.state.profile.coins
	var payout := Model.Companion.Registry.preview(a)
	var ending_score: int = a.score
	var ending_credit: int = a.bubble.credit
	var ending_energy: int = a.bubble.energy
	Bubble.add(a, Vector2i(5, Grid.DANGER_ROW), 0)
	Bubble.check_line(a)
	expect(a.ended and a.end_cause == "line", "the failure line ends a visible round")
	await create_timer(.68).timeout
	await capture(window, "failure_line")
	expect(cabinet.banner_time == 0.0, "failure clears a previous celebration banner")
	expect(a.score == ending_score and a.bubble.credit == ending_credit and a.bubble.energy == ending_energy,
		"failure retreat never changes score, credit or energy")
	a.end_for = 0.0
	app._process(.01)
	await frames(16)
	var result: Dictionary = app.model.state.camp.activity_result
	expect(result.get("coins", 0) == payout and app.model.state.profile.coins == coins + payout, "visible round settles once")
	expect(app.desktop_view.find_child("ArcadeCoinResult", true, false) != null, "settlement foregrounds coin count")
	await capture(window, "result")
	click(window, Vector2(98, 356))
	click(window, Vector2(98, 356))
	await frames()
	expect(app.model.state.camp.activity_counter == result.id + 1 and app.model.state.profile.coins == coins + payout, "repeated replay clicks do not duplicate settlement")
	var first_arena: Control = app.desktop_view.get_child(0)
	# Compare cabinet counts, then verify the first tree was released.
	var node_baseline := get_node_count()
	var orphan_baseline := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var memory_before := OS.get_static_memory_usage()
	for i in range(4):
		app.desktop_view.exit_activity()
		await frames()
		app.model.camp_goals.start_activity("play_bubble")
		app.resize_companion()
		await frames()
	expect(not is_instance_valid(first_arena), "closing the cabinet frees its effect and audio children")
	expect(get_node_count() <= node_baseline + 2, "repeated opens do not grow the scene tree")
	var orphan_after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	expect(orphan_after <= orphan_baseline, "repeated opens do not leak orphan nodes (%d -> %d)" % [orphan_baseline, orphan_after])
	performance.reopen = {"cycles": 4, "nodes_before": node_baseline, "nodes_after": get_node_count(),
		"orphans_before": orphan_baseline, "orphans_after": orphan_after,
		"tracked_memory_before": memory_before, "tracked_memory_after": OS.get_static_memory_usage()}
	expect(app.model.state.profile.coins == coins + payout, "repeated mid-round exits leave the wallet unchanged")
	app.desktop_view.exit_activity()
	app.model.camp_goals.start_activity("play_bubble", false, 10000)
	app.resize_companion()
	await frames()
	var high: Dictionary = app.model.state.camp.activity
	high.ready_for = 0.0
	high.grid.clear()
	Bubble.mark_cleared(high)
	high.stage_wait = Bubble.CLEAR_TIME
	var transition_started := Time.get_ticks_usec()
	Deluxe.tick(high, Bubble.CLEAR_TIME + .01)
	performance.high_stage_transition_ms = (Time.get_ticks_usec() - transition_started) / 1000.0
	high.score = 123456789
	high.best_combo = 123456789
	window.size = Vector2i(384, 320)
	await frames()
	await capture(window, "high_level_small")
	expect(window.size == Vector2i(384, 320) and high.stage == 10001, "five-digit stage at the compact window size")
	high.bubble.credit = 90000000
	high.economy_ms = 90000000000.0
	Bubble.add(high, Vector2i(5, Grid.DANGER_ROW), 0)
	Bubble.check_line(high)
	high.end_for = 0.0
	app._process(.01)
	await frames(12)
	var high_result: Dictionary = app.model.state.camp.activity_result
	expect(high_result.get("stage") == 10001 and high_result.get("score") == 123456789
		and high_result.get("coins", 0) >= 10000000, "large score and actual wallet payout survive settlement")
	await create_timer(.88).timeout
	var receipt := app.desktop_view.find_child("ArcadeCoinResult", true, false) as Label
	expect(receipt != null and receipt.text == "+" + app.model.Economy.format(high_result.get("coins", 0)),
		"compact result finishes at the actual payout")
	await capture(window, "high_level_result")
	app.desktop_view.exit_activity()
	app.flush_save()
	app.queue_free()
	await frames()


