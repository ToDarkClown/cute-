extends SceneTree
## Offscreen renderer. This fixture never starts the native input worker.

const View = preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art = preload("res://scripts/garden_guard/art_library.gd")
const CENTER := Vector2(135, 135)
var surface: SubViewport
var view: Control
var folder: String
var frames := 0

func _initialize() -> void:
	root.unfocusable = true
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	var report_path := OS.get_cmdline_user_args()[0]
	folder = report_path.get_base_dir()
	surface = SubViewport.new()
	surface.size = View.CANVAS * 2
	surface.transparent_bg = true
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(surface)
	surface.canvas_transform = Transform2D(0.0, Vector2(2, 2), 0.0, Vector2.ZERO)
	view = View.new()
	surface.add_child(view)
	var art := Art.new()
	view.setup(art, true, false, ThemeDB.fallback_font)
	Engine.max_fps = 60
	var stats := {}
	for id in View.Actors.roster:
		var started := Time.get_ticks_usec()
		if not view.set_actor(art, id):
			quit(2)
			return
		var load_ms := (Time.get_ticks_usec() - started) / 1000.0
		stats[id] = {"load_ms": load_ms, "nodes": view.get_child_count() + 1}
		stats[id].idle = await sample(false)
		await shot(id + "-scene")
		stats[id].input = await sample(true)
		view.reset()
		for entry in [["left", 11], ["right", 30]]:
			view.feed(PackedInt32Array([entry[1]]))
			view.advance(.074, CENTER, false)
			await shot(id + "-" + entry[0])
			view.reset()
		view.advance(.04, CENTER, false)
		view.advance(.06, CENTER + Vector2(19, -25), false)
		view.feed_mouse(5)
		view.advance(.09, CENTER + Vector2(24, -28), false)
		view.advance(.06, CENTER + Vector2(24, -28), false)
		await shot(id + "-mouse")
		view.reset()
		for _i in 300:
			view.advance(.09, CENTER, false)
		await shot(id + "-rest")
		if id != View.Actors.DEFAULT:
			view.reset()
			for i in 18:
				if i in [1, 8, 12]:
					var scan := 11 if i == 1 else 30
					view.feed(PackedInt32Array([scan, scan | View.RELEASE]))
				if i == 8:
					view.feed_mouse(1)
				if i == 13:
					view.feed_mouse(2)
				view.advance(.03, CENTER + Vector2(i * 2, 0), false)
				await shot("%s-motion-%02d" % [id, i])
		started = Time.get_ticks_usec()
		view.set_actor(art, id)
		stats[id].warm_reload_ms = (Time.get_ticks_usec() - started) / 1000.0
	var output := FileAccess.open(report_path, FileAccess.WRITE)
	output.store_string(JSON.stringify({"actors": stats, "screenshots": frames}, "  "))
	quit()

func sample(active: bool) -> Dictionary:
	var times: Array[float] = []
	var update_times: Array[float] = []
	var draw_wait_times: Array[float] = []
	for i in 65:
		var before := Time.get_ticks_usec()
		if active:
			var scan := 30 if i % 2 == 0 else 38
			view.feed(PackedInt32Array([scan, scan | View.RELEASE]))
		view.advance(1.0 / 60.0, CENTER, false)
		var submitted := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		if i >= 5:
			var drawn := Time.get_ticks_usec()
			times.append((drawn - before) / 1000.0)
			update_times.append((submitted - before) / 1000.0)
			draw_wait_times.append((drawn - submitted) / 1000.0)
	times.sort()
	update_times.sort()
	draw_wait_times.sort()
	return {"p50_ms": times[29], "p95_ms": times[56],
		"update_p95_ms": update_times[56], "draw_wait_p95_ms": draw_wait_times[56],
		"mean_ms": times.reduce(func(a, b): return a + b, 0.0) / times.size()}

func shot(name: String) -> void:
	view.queue_redraw()
	await RenderingServer.frame_post_draw
	if surface.get_texture().get_image().save_png(folder.path_join(name + ".png")) != OK:
		push_error("Failed to save " + name)
	else:
		frames += 1
