extends SceneTree
## Short native-window capture. The fixture uses desktop coordinates and does not inject OS input.

var app: Node
var manager: RefCounted
var pet: Node2D
var area: Rect2i
var shots: Array[String] = []
var measurements := {}
var failures: Array[String] = []
var folder: String

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("This capture requires the native renderer.")
		quit(2)
		return
	folder = OS.get_cmdline_user_args()[0].get_base_dir()
	create_timer(18.0).timeout.connect(func():
		push_error("Native capture timed out")
		quit(2))
	root.unfocusable = true
	root.mode = Window.MODE_MINIMIZED
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	if app.model.state.mode != "pet":
		app.switch_mode("pet")
	pet = app.desktop_view.pet_life
	manager = app.desk_furniture
	area = manager.area
	var settings: Dictionary = app.model.state.settings
	settings.pet_range = "screen"
	var point := area.position + Vector2i(Vector2(area.size) * Vector2(.30, .59))
	app.companion_window.position = app.pet_position_for(Vector2(point))
	app.update_pet_home()
	await process_frame
	measurements.idle_empty = await sample(1.0)
	app.model.state.camp.pet_life.furniture = ["plant", "cushion", "bowl", "bell_ball"]
	var pad_width := roundi(float(manager.ART.cushion[1].x) * manager.factor)
	var pad_height := roundi(float(manager.ART.cushion[1].y) * manager.factor)
	for entry: Array in [["cushion", Vector2i(155, -55)], ["plant", Vector2i(188 + pad_width, -66)],
			["bowl", Vector2i(170, -20 + pad_height)], ["bell_ball", Vector2i(310, -20 + pad_height)]]:
		var id: String = entry[0]
		manager.place(id)
		var at := point + Vector2i(entry[1])
		manager.placements()[id].position = [at.x, at.y]
	manager.sync(true)
	await RenderingServer.frame_post_draw
	measurements.idle_four = await sample(1.0)
	settings.pet_low_power = false
	measurements.idle_four_full_rate = await sample(1.0)
	settings.pet_low_power = true
	await shot("01-desktop-furniture")
	pet.begin_desk_visit("cushion", true)
	if pet.state == "desk_travel":
		measurements.moving = await sample(.85)
	if seek("desk_sleep"):
		await shot("02-cushion-sleep")
	else:
		failures.append("cushion capture did not reach sleep")
	pet.remaining = .01
	seek("idle")
	pet.begin_desk_visit("bowl", true)
	if seek("desk_eat"):
		await shot("03-bowl-eating")
	else:
		failures.append("bowl capture did not reach eating")
	pet.interrupt()
	var ball_position: Vector2i = Vector2i(app.desktop_foot()) - Vector2i(205, 5)
	manager.placements().bell_ball.position = [ball_position.x, ball_position.y]
	manager.sync(true)
	pet.begin_desk_visit("bell_ball", true)
	if seek("desk_ball"):
		manager.advance(.28)
		await shot("04-ball-roll")
	else:
		failures.append("ball capture did not reach pushing")
	var before: float = pet.clock
	app.overlay_hidden = true
	app.minimized_to_tray = true
	app.apply_mode()
	measurements.hidden = await sample(.8)
	measurements.hidden_pet_clock_delta = pet.clock - before
	measurements.hidden_furniture = manager.windows.size()
	measurements.save_sequence = app.model.state.save_sequence
	# Windows PowerShell may compile the existing bridge after frame sampling.
	var bridge_deadline := Time.get_ticks_msec() + 9500
	while not app.boss_key.ready and Time.get_ticks_msec() < bridge_deadline:
		await process_frame
	measurements.bridge_ready = app.boss_key.ready
	measurements.screen_dpi = DisplayServer.screen_get_dpi(app.DeskSpace.screen_for(area.get_center()))
	measurements.work_area = [area.position.x, area.position.y, area.size.x, area.size.y]
	var report := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	var data := {"measurements": measurements, "shots": shots, "failures": failures}
	report.store_string(JSON.stringify(data, "\t"))
	report.close()
	print(JSON.stringify(data))
	quit(0 if failures.is_empty() else 1)

func seek(state: String) -> bool:
	for index in 340:
		if pet.state == state:
			return true
		pet.advance(.05, false, false)
		manager.advance(.05)
	return false

func sample(seconds: float) -> Dictionary:
	var started := Time.get_ticks_usec()
	var previous := started
	var frames: Array[float] = []
	while previous - started < seconds * 1000000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - previous) / 1000.0)
		previous = now
	frames.sort()
	return {"fps": snappedf(frames.size() * 1000000.0 / (previous - started), .1),
		"p95_ms": snappedf(frames[clampi(ceili(frames.size() * .95) - 1, 0, frames.size() - 1)], .01),
		"nodes": get_node_count(), "static_mib": snappedf(OS.get_static_memory_usage() / 1048576.0, .1)}

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var windows: Array[Window] = []
	for window: Window in manager.windows.values():
		windows.append(window)
	windows.append(app.companion_window)
	var bounds := Rect2i(windows[0].position, windows[0].size)
	for window in windows:
		bounds = bounds.merge(Rect2i(window.position, window.size))
	bounds = bounds.grow(12)
	var image := Image.create_empty(bounds.size.x, bounds.size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color("6e8177"))
	for window in windows:
		var view := window.get_texture().get_image()
		if view == null or view.is_empty():
			failures.append("empty rendering for " + String(window.name))
			continue
		view.convert(Image.FORMAT_RGBA8)
		image.blend_rect(view, Rect2i(Vector2i.ZERO, view.get_size()), window.position - bounds.position)
	if image.save_png(folder.path_join(name + ".png")) == OK:
		shots.append(name + ".png")
	else:
		failures.append("could not save " + name)
