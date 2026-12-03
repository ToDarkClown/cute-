extends SceneTree

const Registry = preload("res://scripts/garden_guard/s5_arcade_registry.gd")

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in range(count):
		await process_frame

func run() -> void:
	var report := OS.get_cmdline_user_args()[0]
	var folder := report.get_base_dir()
	var app: Node = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames(45)
	app.close_modal()
	root.size = Vector2i(1280, 720)
	app.open_arcade_hub()
	await frames(16)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join("lobby.png"))
	var failures: Array[String] = []
	for entry in Registry.entries():
		app.start_arcade_game(entry.id)
		for i in range(180):
			if app.card_stage or app.companion_window.visible:
				break
			await process_frame
		await frames(18)
		var window: Window = app.current_window()
		await RenderingServer.frame_post_draw
		var shot := window.get_texture().get_image()
		if shot == null or shot.is_empty():
			failures.append(entry.id)
		else:
			shot.save_png(folder.path_join(entry.id + ".png"))
		if app.card_stage:
			app.close_modal()
		elif app.companion_window.visible:
			app.desktop_view.exit_activity()
		await frames(12)
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"failures": failures}))
	output.close()
	app.queue_free()
	await frames(3)
	quit(0 if failures.is_empty() else 1)
