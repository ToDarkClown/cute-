extends SceneTree
const Bubble = preload("res://scripts/garden_guard/s5_bubble_rules.gd")
const Grid = Bubble.Grid
## Inject real AppScene events, then advance deterministic model/view frame deltas.
## These are requests at the bubble audio boundary, not sounds played on the user's PC.
const AppScene = preload("res://scenes/garden_guard/app.tscn")
class Tap extends "res://scripts/garden_guard/s5_bubble_audio.gd":
	var calls := {}
	func cue(key: String, value: int) -> void:
		if not muted and CUES.has(key):
			calls[key] = int(calls.get(key, 0)) + 1
		super.cue(key, value)

var app: Node
var arena: Control
var view: Control
var tap: Tap
var a: Dictionary
var evidence: Array = []
var failures: Array = []
var assertions := 0

func _initialize() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():
		quit(2)
		return
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)
		print("FAIL ", label)

func frames(n := 3) -> void:
	for i in n:
		await process_frame

func open() -> void:
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(10)
	app.close_modal()
	app.main_view.get_node("ArcadeMenuButton").pressed.emit()
	await frames()
	app.arcade_hub.cta.pressed.emit()
	await frames()
	app.set_process(false)
	attach_probe()

func attach_probe() -> void:
	arena = app.desktop_view.get_child(0)
	arena.set_process(false)
	view = arena.garden_bubble_view
	tap = Tap.new()
	tap.service = app.audio
	arena.add_child(tap)
	arena.garden_bubble_audio = tap
	a = app.model.state.camp.activity
	check(a.kind=="play_bubble" and app.arcade_source=="hub", "app entry")

func shoot(count: int, whole_board := false) -> void:
	a.ready_for = 0.0
	check(a.shot.is_empty(), "no forced flight cancellation")
	a.bubble.parity = 0
	a.bubble.press = 0.0
	a.bubble.revision += 1
	a.grid.clear()
	if not whole_board:
		Bubble.add(a, Vector2i(0, 0), 0)
	for i in count-1:
		var col := 5 + ceili((i % 7) / 2.0) * (-1 if i % 2 else 1)
		Bubble.add(a, Vector2i(col, floori(i / 7.0)), 1)
	a.color = 1
	a.aim = [240.0, 110.0]
	var before: int = a.shots
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_SPACE
		ev.pressed = down
		app.companion_window.push_input(ev, true)
	check(a.shots == before+1, "space fired")

func tick(dt: float) -> void:
	app.model.camp_goals.activity_tick(dt)
	arena._process(dt)

func finish() -> void:
	app.audio.stop_all()
	app.free()
	await frames()
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions, "failures":failures, "evidence":evidence}, "\t"))
	f.close()
	print("BUBBLE_COIN ", assertions, " checks; failures ", failures)
	quit(int(not failures.is_empty()))

func quote() -> int:
	return app.model.camp_goals.Registry.preview(a)

func wallet() -> int:
	return int(app.model.state.profile.coins)

func bells() -> int:
	return int(tap.calls.get("coin", 0)) + int(tap.calls.get("reward", 0)) + int(tap.calls.get("combo", 0))

func live() -> int:
	return view.coins.filter(func(c):return c.life > 0.0).size()

func visible_coins() -> int:
	return view.coins.filter(func(c): return c.life > 0.0 and c.age >= c.delay).size()

func click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	var host := button.get_window()
	if host.is_embedded():
		host.position = Vector2i(16, 16)
		point = Vector2(host.position) + host.get_final_transform() * point
		host = root
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	move.relative = Vector2.ONE
	host.push_input(move, true)
	check(button.is_hovered(), "replay hit")
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		host.push_input(event, true)

func settle_replay() -> void:
	var quoted := quote()
	var before := wallet()
	var last_id: int = a.id
	Bubble.add(a, Vector2i(5, Grid.DANGER_ROW), 0)
	Bubble.check_line(a)
	arena._process(.01)
	check(a.ended and view.coin_flight == 0.0 and live() == 0, "no stale coin trail on failure")
	a.end_for = 0.0
	app._process(.01)
	app.desktop_view.refresh()
	await frames()
	var result: Dictionary = app.model.state.camp.activity_result
	check(result.get("coins") == quoted and wallet() == before + quoted, "wallet credited the exact displayed estimate once")
	evidence.back().earned = result.get("coins")
	var panel := app.desktop_view.find_child("ArcadeResultPanel", true, false) as Control
	if not panel:
		check(false, "missing shared result panel")
		return
	panel.finish_animations()
	check(panel.count_total == quoted, "receipt matches payout")
	click(panel.action_buttons[0])
	await frames()
	attach_probe()
	check(a.get("id") == last_id + 1 and wallet() == before + quoted, "replay starts a new round without repaying")
	check(view.coin_flight == 0.0 and view.coin_delta == 0 and live() == 0 and bells() == 0, "new board clean")

func single(count: int, fps: int, quiet: bool) -> void:
	app.model.state.settings.reduced_motion = quiet
	a.economy_ms = 1000.0
	var before := wallet()
	shoot(count)
	var gain := 0
	var start := -1
	var last := -1
	var hud := -1
	var peak := 0
	var last_visible := -1
	var gap := 0
	var moving_peak := 0
	var stale := 0
	var updates := 0
	for i in fps * 16:
		var old := quote()
		tick(1.0 / fps)
		if start < 0 and a.bubble.credit > 0:
			start = i
			gain = quote() - old
		if quote() != old:
			updates += 1
		if roundi(view.shown_reward) != quote() or view.reward_target != quote():
			stale += 1
		if view.coin_flight > 0.0:
			hud = i
		var visible := live()
		peak = maxi(visible, peak)
		if visible > 0:
			last = i
		var moving := visible_coins()
		moving_peak = maxi(moving_peak, moving)
		if moving > 0:
			if last_visible >= 0:
				gap = maxi(gap, i - last_visible - 1)
			last_visible = i
	var flight := 0.0 if last < 0 else float(last-start+1) / fps
	var label := float(hud-start+1) / fps
	check(start >= 0 and a.bubble.max_pop == count, "real shot pop count")
	check(stale == 0 and updates > 5 and quote() == count * 15, "every estimate update reaches the HUD")
	check(before == wallet(), "animation does not pay")
	var expected := 0.0 if quiet else (.63 if count == 3 else 3.15)
	check(absf(flight - expected) <= 1.0 / fps + .001, "flight length matches real-play target")
	check(label > 0.0 and label <= 1.0 and bells() == 1, "short purse notice, single chime")
	check(gap == 0 and last_visible == last and (quiet or count < 12 or moving_peak >= 2), "overlapping coins in motion, no gaps")
	check((peak == 0 and view.coin_index == 0) if quiet else (peak > 0 and view.coin_index <= 6), "bounded coin pool and quiet mode")
	evidence.append({"pop":count, "fps":fps, "reduced":quiet, "first_delta":gain, "updates":updates, "score":a.score, "credit":a.bubble.credit, "quote":quote(), "emissions":view.coin_index, "peak":peak, "moving_peak":moving_peak, "gap_frames":gap, "audio":tap.calls.duplicate(), "flight":flight, "hud":label})

func limited() -> void:
	# Already at the current time ceiling. The next two shots add credit,
	# but no extra coin at the instant of contact. Simulate the held clock.
	a.economy_ms = 1000.0
	a.bubble.credit = 50
	tick(.001)
	var old := quote()
	for size in [3, 14]:
		shoot(size)
		for i in 32:
			a.economy_ms = 1000.0
			tick(1.0 / 60.0)
		check(a.shot.is_empty() and quote() == old and a.bubble.max_pop == size, "time capped match")
	for i in 90:
		tick(1.0 / 60.0)
	check(quote() > old and view.coin_index == 0 and bells() == 0 and view.coin_flight == 0.0, "no money FX for capped scores or delayed releases")
	evidence.append({"capped_at":old, "later":quote(), "credit":a.bubble.credit, "audio":tap.calls.duplicate()})

func combo() -> void:
	a.economy_ms = 60000.0
	var before := wallet()
	for i in 4:
		shoot(14)
		for frame in 30:
			tick(1.0/60.0)
		check(a.combo == i+1 and a.shot.is_empty(), "successive real shots")
	var hits := bells()
	for i in 240:
		tick(1.0/60.0)
		if i == 60:
			check(view.coin_flight == 0.0 and visible_coins() > 0, "last burst continues without a prolonged purse notice")
		if i == 191:
			check(live() == 0, "no queued tail beyond the single visual window")
	check(hits == 2 and bells() == hits and view.coin_index <= 12, "four clears merged into two fixed windows; no queue")
	check(quote() == 840 and wallet() == before, "chain score not lost")
	evidence.append({"chain":4, "score":a.score, "credit":a.bubble.credit, "quote":quote(), "emissions":view.coin_index, "audio":tap.calls.duplicate()})

func falling() -> void:
	a.ready_for = 0.0
	a.economy_ms = 60000.0
	a.grid.clear()
	a.bubble.parity = 0
	a.bubble.revision += 1
	for cell in [[2, 0, 0], [2, 1, 1], [3, 1, 1], [3, 2, 2], [4, 2, 2], [5, 2, 2], [6, 2, 2], [3, 3, 2], [4, 3, 2], [5, 3, 2], [6, 3, 2], [4, 4, 2], [5, 4, 2], [6, 4, 2]]:
		Bubble.add(a, Vector2i(cell[0], cell[1]), cell[2])
	Bubble.resolve(a, Vector2i(1, 1), Vector2i(2, 1), 1, Vector2.ZERO)
	for i in 200:
		tick(1.0/60.0)
	check(a.bubble.max_pop == 3 and a.bubble.max_fall == 11, "suspended group detached")
	check(bells() == 1 and int(tap.calls.get("drop_land", 0)) == 1 and live() == 0, "one bell and one landing rustle")
	evidence.append({"fall":11, "score":a.score, "quote":quote(), "audio":tap.calls.duplicate()})

func run() -> void:
	await open()
	for setup in [[3, 60, false], [12, 60, false], [14, 60, false], [14, 15, false], [14, 60, true]]:
		single(setup[0], setup[1], setup[2])
		await settle_replay()
		if not failures.is_empty():
			await finish()
			return
	app.model.state.settings.reduced_motion = false
	limited()
	await settle_replay()
	combo()
	await settle_replay()
	falling()
	await settle_replay()
	a.economy_ms = 1000.0
	shoot(14)
	for i in 30:
		tick(1.0/60.0)
	check(live() > 0 and bells() == 1, "active burst before interruption")
	a.paused = true
	var hold: float = view.coin_flight
	for i in 30:
		tick(1.0/60.0)
	check(hold == view.coin_flight and bells() == 1, "pause neither advances nor duplicates")
	a.paused = false
	app.model.state.settings.reduced_motion = true
	tick(.02)
	check(view.coin_pulse == 0.0 and live() == 0, "switch to reduced removes current trails")
	app.model.state.settings.reduced_motion = false
	app.desktop_view.layout_key = ""
	app.desktop_view.refresh()
	attach_probe()
	for i in 90:
		tick(1.0/60.0)
	check(bells() == 0 and live() == 0 and view.coin_index == 0 and roundi(view.shown_reward) == quote(), "rebuilding a live board does not replay the previous burst")
	evidence.append({"resumed":true, "quote":quote(), "audio":tap.calls.duplicate()})
	await settle_replay()
	shoot(14, true)
	for i in 100:
		tick(1.0/60.0)
	check(a.stage == 2 and bells() == 1 and live() == 0 and view.coin_flight == 0.0, "cleared stage leaves no trails")
	var checkpoint := wallet()
	check(quote() == int(a.economy_checkpoint.paid), "clear checkpoint matches visible estimate")
	evidence.append({"stage":a.stage, "paid":a.economy_checkpoint.paid, "audio":tap.calls.duplicate()})
	app.desktop_view.exit_activity()
	await frames()
	check(app.arcade_hub.visible and wallet() == checkpoint, "exit cannot pay an already-cleared stage again")
	await finish()
