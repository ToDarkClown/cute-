extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var app: Node = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	while app.main_view.get_node_or_null("ArcadeMenuButton") == null:
		await process_frame
	app.close_modal()
	root.size = Vector2i(1600, 900)
	for i in range(12):
		await process_frame
	var visits: Array[Dictionary] = []
	var steady: Array[float] = []
	var failures: Array[String] = []
	for visit in range(31):
		await process_frame
		var start := Time.get_ticks_usec()
		app.open_arcade_hub()
		var called := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var drawn := Time.get_ticks_usec()
		var ready := 0
		for card in app.arcade_hub.stalls.values():
			if card.cover != null:
				ready += 1
		if ready != 9:
			failures.append("First draw missing covers on visit %s: %s/9" % [visit, ready])
		visits.append({
			"call_ms": (called - start) / 1000.0,
			"first_draw_ms": (drawn - start) / 1000.0,
			"covers": ready,
			"nodes": get_node_count(),
			"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
			"tweens": get_processed_tweens().size(),
			"memory": OS.get_static_memory_usage(),
		})
		if visit == 0:
			var previous := drawn
			for i in range(60):
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				steady.append((now - previous) / 1000.0)
				previous = now
		app.close_arcade_hub()
		await RenderingServer.frame_post_draw
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({
		"failures": failures, "visits": visits, "steady_ms": steady,
		"window": str(root.size), "dpi": DisplayServer.screen_get_dpi(root.current_screen),
		"adapter": RenderingServer.get_video_adapter_name(),
	}, "\t"))
	output.close()
	app.queue_free()
	await process_frame
	quit()
