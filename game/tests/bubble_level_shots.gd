extends SceneTree
## Development capture: renders the handcrafted levels and a high generated one
## so the layouts can be inspected as images, not just as numbers.

var app: Node

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 6) -> void:
	for i in range(count):
		await process_frame

func run() -> void:
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames(10)
	app.switch_mode("pet")
	app.model.state.settings.volume = 0.0
	for level in [2, 3, 4, 5, 6, 137]:
		app.model.camp_goals.stop_activity()
		if not app.model.camp_goals.start_activity("play_bubble", false, level):
			print("skip ", level)
			continue
		app.resize_companion()
		await frames(8)
		var a: Dictionary = app.model.state.camp.activity
		a.ready_for = 0.0
		await frames(4)
		await RenderingServer.frame_post_draw
		var image: Image = app.companion_window.get_texture().get_image()
		var path: String = OS.get_cmdline_user_args()[0].get_base_dir() + "/level_%d.png" % level
		image.save_png(path)
		print("shot ", level, " cells=", a.grid.size(), " stage=", a.stage)
	app.model.camp_goals.stop_activity()
	app.queue_free()
	await frames(2)
	quit(0)
