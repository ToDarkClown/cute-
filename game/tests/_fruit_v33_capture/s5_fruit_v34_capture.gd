extends SceneTree
## Movie Maker records the running cabinet and its mixed audio at the same fixed rate.
## Run with --write-movie <out.avi> --fixed-fps 60 --resolution 1280x720
## --script res://tests/s5_fruit_v34_capture.gd -- <report.json> --preview --slot-effects-debug

const SlotView = preload("res://tests/_fruit_v33_capture/s5_slot_view.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const SAMPLES := {
	"random-big": 6, "train-04": 8, "train-12": 9, "train-24": 14,
	"small-triple": 10, "large-triple": 11, "super": 12,
}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(1280, 720)
	var app: Node = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://fruit_v34_capture_%d" % Time.get_ticks_usec()
	root.add_child(app)
	for i in range(12):
		await process_frame
	app.close_modal()
	app.main_view.hide()
	app.audio.stop_all()
	app.model.state.settings.volume = .75
	app.audio.volume = .75
	app.model.state.camp.activity = {}
	if not app.model.camp_goals.start_activity(Rules.FRUIT):
		quit(1)
		return
	var view := SlotView.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	view.global_position = (Vector2(1280, 720) - Vector2(SlotView.CANVAS)) * .5
	view.set_process_unhandled_key_input(false)
	var selected := ""
	for arg in args:
		if arg.begins_with("--sample="):
			selected = arg.trim_prefix("--sample=")
	if not selected.is_empty() and not SAMPLES.has(selected):
		push_error("Unknown recording sample: " + selected)
		quit(1)
		return
	SlotView.SlotVoice.cache = {}
	for kind in SlotView.SlotVoice.CLIPS:
		SlotView.SlotVoice.cache[kind] = null
	var evidence := {}
	for slug: String in SAMPLES:
		if not selected.is_empty() and slug != selected:
			continue
		for i in range(24):
			await process_frame
		var index: int = SAMPLES[slug]
		var round := view.sample_round(index)
		var start := Engine.get_process_frames()
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_F1 + index % 8
		key.shift_pressed = index >= 8
		view._unhandled_key_input(key)
		if not Rules.valid(round) or view.motion != "spin":
			push_error("Fixed sample did not run: " + slug)
			quit(1)
			return
		var landings: Array[float] = []
		for timing in view.award_times:
			landings.append(timing.z)
		evidence[slug] = {"frame": start, "duration": view.duration, "landings": landings,
			"paid": round.paid, "gifts": round.gifts, "awards": view.fruit_awards,
			"stake": Rules.bet_total(round.staked)}
		var deadline := start + 2700
		while (not view.motion.is_empty() or view.fruit_win.active) and Engine.get_process_frames() < deadline:
			await process_frame
		if not view.motion.is_empty() or view.fruit_win.active or view.elapsed < view.duration:
			push_error("Recording interrupted before settlement: " + slug)
			quit(1)
			return
		for i in range(86):
			await process_frame
		evidence[slug]["end"] = Engine.get_process_frames()
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify(evidence, "\t"))
	output.close()
	quit()
