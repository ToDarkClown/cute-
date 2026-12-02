extends SceneTree
## Renders the live companion-window cabinet with deterministic, isolated samples.
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const View = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Dial = preload("res://scripts/garden_guard/s5_slot_panel.gd")

var app: Node
var view: Control
var folder: String
var failures: Array[String] = []
var shots: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

func capture(id: String, crop := Rect2i()) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	var image := app.companion_window.get_texture().get_image() as Image
	if image == null or image.is_empty():
		failures.append("readback " + id)
		return
	if crop.has_area():
		var factor: Vector2 = Vector2(image.get_size()) / app.companion_window.get_visible_rect().size
		var origin := view.get_global_rect().position
		image = image.get_region(Rect2i((Vector2(crop.position) + origin) * factor, Vector2(crop.size) * factor))
		image.resize(image.get_width() * 2, image.get_height() * 2, Image.INTERPOLATE_LANCZOS)
	if image.save_png(folder.path_join(id + ".png")) != OK:
		failures.append("save " + id)
	else:
		shots.append(id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		push_error("Pass an absolute report path and --test-user with fresh APPDATA, LOCALAPPDATA and TEMP.")
		quit(1)
		return
	var report := args[0]
	folder = report.get_base_dir()
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.switch_mode("pet")
	app.model.state.profile.coins = 200000000
	app.model.state.settings.reduced_motion = false
	app.model.state.camp.activity = {}
	if not app.model.camp_goals.start_activity(Rules.FRUIT):
		failures.append("start fruit")
		await finish(report)
		return
	app.apply_mode()
	await frames(12)
	view = app.desktop_view.get_child(0) as Control
	app.companion_window.size = Vector2i(Vector2(View.FRUIT_CANVAS) * 1.25)
	await create_timer(.6).timeout
	await capture("01-idle")
	view.activity().repeat_bets = [100, 0, 900, 0, 0, 100, 0, Rules.FRUIT_BET_MAX]
	view.refresh()
	await capture("02-mixed-bets")
	await capture("03-lamps", Rect2i(99, 86, 560, 105))
	await capture("04-console", Rect2i(95, 368, 570, 190))
	await capture("05-window-frame", Rect2i(0, 0, 229, 100))

	if view.preview_award("grand_slam", Rules.Fruit.EMPTY_BETS, 1):
		view.set_process(false)
		view.elapsed = view.awards_at + 1.35
		view._process(0.0)
		await capture("06-award-effects")
		view.skip_fruit_win()
	else:
		failures.append("preview grand slam")

	if view.preview_award("chicken_super", Rules.Fruit.EMPTY_BETS, 1):
		view.set_process(false)
		view.motion = ""
		view.fruit_win.active = false
		for amount: int in [0, 300, 120000, 20000000]:
			view.fruit_preview.paid = amount
			view.queue_redraw()
			await capture("07-award-%d" % amount, Rect2i(Dial.PANEL.grow(8)))
		view.fruit_preview.special = ""
		view.fruit_preview.gifts = []
		for amount: int in [300, 20000000]:
			view.fruit_preview.paid = amount
			view.queue_redraw()
			await capture("08-result-%d" % amount, Rect2i(Dial.PANEL.grow(8)))
	else:
		failures.append("preview super prize")
	await capture_result_hold()
	await finish(report)

func capture_result_hold() -> void:
	view.skip_fruit_win()
	var bets: Array = Rules.Fruit.EMPTY_BETS.duplicate()
	bets.fill(Rules.FRUIT_BET_MAX)
	var pot: int = app.model.camp_goals.fruit_jackpot()
	var seed_value := 0
	for candidate in range(1, 20000):
		var result := Rules.Fruit.roll({"rng": candidate}, bets, pot)
		if result.paid >= 300000 and not result.events.is_empty():
			seed_value = candidate
			break
	if seed_value == 0:
		failures.append("find celebration seed")
		return
	view.activity().repeat_bets = bets
	view.activity().rng = seed_value
	view.start()
	view.elapsed = view.duration
	view._process(0.01)
	for index in range(40):
		if not view.fruit_win.active:
			break
		view._process(.12)
	if not view.hold_live() or not view.celebration_rim.visible:
		failures.append("enter lit result hold")
		return
	# The wallet badge uses real time, independent from the advanced cabinet clock.
	await create_timer(.5).timeout
	view._process(.23)
	await capture("09-celebration-frame")
	view._process(view.celebration_length())
	if not view.hold_live() or not view.celebration_rim.visible:
		failures.append("keep frame lit after celebration")
	await capture("10-result-hold")
	view._process(View.HOLD_BULB_PERIOD * .5)
	await capture("11-result-hold-next-phase")

func finish(report: String) -> void:
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"shots": shots, "failures": failures,
		"window": str(app.companion_window.size), "dpi": DisplayServer.screen_get_dpi()}))
	output.close()
	print("fruit depth capture ", shots.size(), " shots, ", failures.size(), " failures")
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
