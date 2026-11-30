extends SceneTree
## Runs the normal app entry points with a fresh test profile.

const Registry = preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")

class MeasuredApp extends "res://scripts/garden_guard/app.gd":
	var spans: Dictionary = {}

	func sample(key: String, started: int) -> void:
		if not spans.has(key):
			spans[key] = []
		spans[key].append(Time.get_ticks_usec() - started)

	func apply_mode(opening_position: Variant = null) -> void:
		var started := Time.get_ticks_usec()
		super.apply_mode(opening_position)
		sample("mode_apply", started)

	func persist_economy() -> bool:
		var started := Time.get_ticks_usec()
		var outcome := super.persist_economy()
		sample("economy_save", started)
		return outcome

	func request_save() -> void:
		var started := Time.get_ticks_usec()
		super.request_save()
		sample("snapshot_and_dispatch", started)

	func wait_for_feature_art(paths: Array) -> bool:
		var started := Time.get_ticks_usec()
		var outcome := await super.wait_for_feature_art(paths)
		sample("feature_art_wait", started)
		return outcome

var app: Node
var samples: Dictionary = {}
var failures: Array[String] = []
var report: String
var visible_run: bool
var capture: bool
var quick: bool
var components: Dictionary = {}
var steady_frames: Dictionary = {}

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		quit(2)
		return
	report = args[0]
	visible_run = DisplayServer.get_name() != "headless"
	capture = visible_run and "--capture" in args
	app = MeasuredApp.new()
	app.name = "GardenGuard"
	for arg in args:
		if arg.begins_with("--app-script="):
			app.set_script(load(arg.trim_prefix("--app-script=")))
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 20000
	while app.main_view.get_node_or_null("ArcadeMenuButton") == null and Time.get_ticks_msec() < deadline:
		await process_frame
	app.close_modal()
	if app.main_view.get_node_or_null("ArcadeMenuButton") == null:
		failures.append("Main view startup timeout")
		finish()
		return
	quick = "--quick" in args
	var rounds := 2 if quick else 31
	for pass_index in range(rounds):
		var temperature := "cold" if pass_index == 0 else "hot"
		await measure(temperature + "/main_to_hub", app.open_arcade_hub, func(): return app.arcade_hub.visible)
		if pass_index == 0 and capture:
			await screenshot("hub", root)
			steady_frames["hub"] = await idle_frames()
		for tab in app.arcade_hub.TAB_ORDER:
			await measure(temperature + "/filter", app.arcade_hub.select_filter.bind(tab), func(): return app.arcade_hub.filter == tab)
		app.arcade_hub.select_filter(app.arcade_hub.ALL)
		for game in Registry.entries():
			var id: String = game.id
			var pack := id == "play_pack"
			var button: Button = app.arcade_hub.find_child("Arcade_" + id, true, false)
			await measure(temperature + "/enter_" + id, func(): button.pressed.emit(), func():
				return is_instance_valid(app.card_opening) and app.card_stage if pack else app.companion_window.visible and app.desktop_view.activity_open())
			if pass_index == 0 and capture and id in ["play_slots", "play_pack", "play_pea"]:
				await screenshot(id, root if pack else app.companion_window)
				steady_frames[id] = await idle_frames()
			var close := Callable(app, "close_modal") if pack else Callable(app.desktop_view, "exit_activity")
			await measure(temperature + "/exit_" + id, close, func(): return app.arcade_hub.visible and not app.card_stage and not app.companion_window.visible)
		await measure(temperature + "/hub_to_main", app.close_arcade_hub, func(): return app.main_view.visible)
		await measure(temperature + "/main_to_garden", app.switch_mode.bind("garden"), func(): return app.companion_window.visible and app.model.state.mode == "garden")
		if pass_index == 0 and capture:
			await screenshot("garden", app.companion_window)
		await measure(temperature + "/garden_to_game", app.start_arcade_game.bind("play_pea"), func(): return app.desktop_view.activity_open())
		await measure(temperature + "/game_to_garden", app.desktop_view.exit_activity, func(): return not app.desktop_view.activity_open() and app.small_mode())
		await measure(temperature + "/garden_to_pet", app.switch_mode.bind("pet"), func(): return app.model.state.mode == "pet")
		await measure(temperature + "/pet_to_main", app.switch_mode.bind("main"), func(): return app.main_view.visible)
		write_report()
	if app is MeasuredApp:
		components = measure_components()
	app.flush_save()
	finish()

func measure(path: String, action: Callable, ready: Callable) -> void:
	await process_frame
	if "spans" in app:
		app.spans = {}
	var started := Time.get_ticks_usec()
	action.call()
	var returned := Time.get_ticks_usec()
	var previous := started
	var frames: Array[int] = []
	while not ready.call() and Time.get_ticks_usec() - started < 2000000:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append(now - previous)
		previous = now
	var response := Time.get_ticks_usec() - started
	if not ready.call():
		failures.append(path)
		print("Timeout: ", path)
	if quick:
		print(path, " ", response, " us")
	var drawn := 0
	if visible_run and ready.call():
		await RenderingServer.frame_post_draw
		drawn = Time.get_ticks_usec() - started
	for i in range(2):
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append(now - previous)
		previous = now
	if not samples.has(path):
		samples[path] = []
	samples[path].append({
		"call_us": returned - started, "ready_us": response, "drawn_us": drawn,
		"frame_us": frames, "nodes": get_node_count(),
		"memory": Performance.get_monitor(Performance.MEMORY_STATIC),
		"vram": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"tweens": get_processed_tweens().size(), "objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"components": app.spans if "spans" in app else {},
	})
	if "spans" in app:
		app.spans = {}

func idle_frames() -> Array[int]:
	var durations: Array[int] = []
	var previous := Time.get_ticks_usec()
	for i in range(60):
		await process_frame
		var now := Time.get_ticks_usec()
		durations.append(now - previous)
		previous = now
	return durations

func measure_components() -> Dictionary:
	var snapshots: Array[int] = []
	var copy: Dictionary
	for i in range(150):
		var started := Time.get_ticks_usec()
		copy = app.model.state.duplicate(true)
		snapshots.append(Time.get_ticks_usec() - started)
		assert(copy.has("profile"))
	var theme := Theme.new()
	theme.default_font = app.ui_theme.default_font
	var started := Time.get_ticks_usec()
	Kit.install(theme)
	var first := Time.get_ticks_usec() - started
	started = Time.get_ticks_usec()
	Kit.install(theme)
	var warm := Time.get_ticks_usec() - started
	started = Time.get_ticks_usec()
	Kit.install(theme, true)
	return {"snapshot_us": snapshots, "first_theme_us": first, "warm_theme_us": warm, "large_theme_us": Time.get_ticks_usec() - started}

func screenshot(label: String, window: Window) -> void:
	await RenderingServer.frame_post_draw
	var image := window.get_texture().get_image()
	if image != null and not image.is_empty():
		image.save_jpg(report.get_base_dir().path_join(label + ".jpg"), .90)

func finish() -> void:
	write_report()
	quit(0 if failures.is_empty() else 1)

func write_report() -> void:
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({
		"failures": failures, "paths": samples, "display": DisplayServer.get_name(),
		"engine": Engine.get_version_info().string, "cpu": OS.get_processor_name(),
		"gpu": RenderingServer.get_video_adapter_name(), "dpi": DisplayServer.screen_get_dpi(),
		"user_dir": OS.get_user_data_dir(), "screen_count": DisplayServer.get_screen_count(),
		"components": components, "steady_frames": steady_frames,
	}, "\t"))
