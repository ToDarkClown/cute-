extends SceneTree

var app: Node
var report: Dictionary = {}
var output: String
var phase_file: String

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in count:
		await process_frame

func write_report() -> void:
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  "))

func phase(label: String) -> void:
	var file := FileAccess.open(phase_file, FileAccess.WRITE)
	file.store_string(label)

func sample(label: String, seconds: float) -> void:
	phase(label)
	var start := Time.get_ticks_usec()
	var last := start
	var durations := PackedFloat32Array()
	var count := 0
	var total_us := 0
	var slow := 0
	var checkpoints: Array = []
	var next_sample := start
	while float(last - start) < seconds * 1000000:
		await process_frame
		var now := Time.get_ticks_usec()
		var elapsed := now - last
		durations.append(elapsed / 1000.0)
		count += 1
		total_us += elapsed
		if elapsed > 50000:
			slow += 1
		last = now
		if last >= next_sample:
			checkpoints.append({"elapsed": (last - start) / 1000000.0, "static_bytes": Performance.get_monitor(Performance.MEMORY_STATIC), "nodes": get_node_count(), "coins": app.model.state.profile.coins, "online": app.model.state.camp.online, "harvests": app.model.state.profile.garden_harvests, "draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)})
			next_sample = last + (60000000 if seconds >= 60 else 1000000)
	durations.sort()
	report[label] = {"seconds": (last - start) / 1000000.0, "fps": count * 1000000.0 / total_us, "p95_ms": durations[ceili(count * .95) - 1], "p99_ms": durations[ceili(count * .99) - 1], "frames_over_50ms": slow, "max_ms": durations[-1], "checkpoints": checkpoints}
	write_report()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0]
	phase_file = output.get_basename() + ".phase"
	var pid_file := FileAccess.open(output.get_basename() + ".pid", FileAccess.WRITE)
	pid_file.store_string(str(OS.get_process_id()))
	pid_file.close()
	phase("startup")
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://s6b_probe_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(30)
	app.close_modal()
	app.model.state.profile.coins = 2000000
	for id in app.model.campaign.levels:
		if id not in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(id)
	app.switch_mode("garden")
	for i in 3:
		app.model.camp_goals.buy_plot()
	app.model.state.camp.auto_care = true
	for plot in app.model.camp_goals.production_plots():
		plot.auto = true
	app.desktop_view.refresh()
	report["environment"] = {"engine": Engine.get_version_info().string, "display": DisplayServer.get_name(), "dpi": DisplayServer.screen_get_dpi(), "screens": DisplayServer.get_screen_count(), "gpu": RenderingServer.get_video_adapter_name(), "processors": OS.get_processor_count(), "pid": OS.get_process_id()}
	if "--desktop-check" in args:
		await desktop_check()
		quit()
		return
	if "--soak-only" in args:
		await run_soak()
		return
	var default_scale: float = app.companion_scale("garden")
	app.set_companion_scale("garden", .75)
	await frames(30)
	await sample("minimum", 9)
	app.set_companion_scale("garden", default_scale)
	await create_timer(3.0).timeout
	await sample("default_four_plots", 10)
	var start := Time.get_ticks_usec()
	app.open_manage_center("overview")
	await RenderingServer.frame_post_draw
	report["manage_open_ms"] = (Time.get_ticks_usec() - start) / 1000.0
	await sample("management", 9)
	start = Time.get_ticks_usec()
	app.manage_center.open_page("shop")
	await RenderingServer.frame_post_draw
	report["shop_first_draw_ms"] = (Time.get_ticks_usec() - start) / 1000.0
	var deadline := Time.get_ticks_msec() + 8000
	while not is_instance_valid(app.manage_center.shop_host) and Time.get_ticks_msec() < deadline:
		await process_frame
	report["shop_ready_ms"] = (Time.get_ticks_usec() - start) / 1000.0
	await sample("shop", 9)
	app.minimize_to_tray()
	await sample("tray", 9)
	app.restore_from_tray()
	phase("switches")
	var switches: Array[Dictionary] = []
	for i in 3:
		for mode in ["pet", "garden", "typing", "garden", "main", "garden"]:
			start = Time.get_ticks_usec()
			app.switch_mode(mode)
			await RenderingServer.frame_post_draw
			switches.append({"mode": mode, "ms": (Time.get_ticks_usec() - start) / 1000.0})
			await frames(6)
	report["switches"] = switches
	if app.has_method("set_garden_fps"):
		app.set_garden_fps(60)
		await create_timer(3.0).timeout
		await sample("smooth_four_plots", 10)
		app.set_garden_fps(30)
	finish()

func run_soak() -> void:
	phase("warmup")
	await create_timer(4.0).timeout
	var before: int = app.model.state.profile.garden_harvests
	await sample("soak", 1800)
	report["soak"]["harvests"] = app.model.state.profile.garden_harvests - before
	report["soak"]["plot_cycles"] = app.model.camp_goals.production_plots().map(func(plot): return plot.cycle)
	finish()

func finish() -> void:
	phase("shutdown")
	write_report()
	app.flush_save()
	quit()

func desktop_check() -> void:
	app.companion_window.title = "S6 B · 小院原生输入验收"
	app.companion_window.position = Vector2i(100, 120)
	app.model.state.settings.topmost = true
	app.apply_mode()
	var last: Dictionary = {}
	var events: Array[Dictionary] = []
	var end := Time.get_ticks_msec() + 75000
	while Time.get_ticks_msec() < end:
		var center: bool = app.manage_open()
		var page: String = app.manage_center.page_id if center else ""
		var active := {
			"page": page,
			"plot": -1,
			"positions": [str(app.companion_window.position), str(app.companion_window.size)],
			"visible": app.garden_surface_visible(),
			"paused_to_tray": app.minimized_to_tray,
			"quick": app.desktop_view.garden_quick_bar.visible if is_instance_valid(app.desktop_view.garden_quick_bar) else false,
			"mode": app.model.state.mode,
			"partner_clip": app.model.state.camp.life_clip,
			"tooltip_native": false,
		}
		if center and page == "planting":
			for entry in app.manage_center.pages.plot_widgets:
				if entry.surface.has_meta("selected_plot"):
					active.plot = entry.surface.get_meta("selected_plot")
		for entry in app.tooltip_style._active.values():
			var panel: PopupPanel = entry.panel
			if is_instance_valid(panel) and panel.visible and not panel.is_embedded():
				active.tooltip_native = true
		if active != last:
			last = active
			events.append(active.merged({"ms": Time.get_ticks_msec()}))
			report["native_events"] = events
			write_report()
		await create_timer(.15).timeout
