extends SceneTree
## Isolated genuine main -> arcade -> garden bubble window.  Never load a player profile.
const AppScene = preload("res://scenes/garden_guard/app.tscn")
const Bubble = preload("res://scripts/garden_guard/s5_bubble_rules.gd")
var app: Node
var arena: Control
var view: Control
var a: Dictionary
var folder: String
var failures: Array[String] = []
var images := {}
var assertions := 0

func _initialize() -> void:
	if not "--test-user" in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	run.call_deferred()

func frames(n := 3) -> void:
	for i in n:
		await process_frame

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)
		print("FAIL ", label)

func capture(label: String) -> void:
	view.queue_all_layers()
	await frames(2)
	await RenderingServer.frame_post_draw
	var win: Window = app.current_window()
	var img: Image = win.get_texture().get_image()
	var origin: Vector2 = view.get_global_transform_with_canvas() * Bubble.Grid.ORIGIN
	var proj: Transform2D = view.get_viewport().get_final_transform()
	var phys: Vector2 = proj * origin
	check(img != null and not img.is_empty(), label + " image")
	if img == null or img.is_empty():
		return
	check(img.save_png(folder.path_join(label + ".png")) == OK, label + " saved")
	images[label] = {"center": [phys.x,phys.y], "scale": [proj.x.length(), view.get_global_transform_with_canvas().x.length()], "pixels":[img.get_width(),img.get_height()]}

func key(code: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		app.companion_window.push_input(e, true)

func run() -> void:
	var report := OS.get_cmdline_user_args()[0]
	folder = report.get_base_dir().path_join("native")
	DirAccess.make_dir_recursive_absolute(folder)
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(10)
	app.close_modal()
	app.main_view.get_node("ArcadeMenuButton").pressed.emit()
	await frames()
	app.arcade_hub.cta.pressed.emit()
	await frames(8)
	app.dismiss_resource_floats()
	app.set_process(false)
	arena = app.desktop_view.get_child(0)
	arena.set_process(false)
	view = arena.garden_bubble_view
	a = app.model.state.camp.activity
	check(a.kind == "play_bubble" and app.arcade_source == "hub" and view.use_v2_balls(), "lobby -> actual bubble scene and illustrated balls")
	a.ready_for = 0.0
	a.next = 2
	for angle in [["center",240.0],["left",65.0],["right",415.0]]:
		a.aim = [angle[1],115.0]
		for col in 6:
			a.color = col
			view.frame(a,0.0,false,0,arena.garden_bubble_audio)
			await capture("%s_%d" % [angle[0],col])
	a.color = 1
	a.next = 3
	a.aim = [240.0,115.0]
	var before := int(a.shots)
	var swap: Button = arena.get_node("BubbleNextSwap")
	swap.pressed.emit()
	check(a.color == 3 and a.next == 1 and a.shots == before, "swap button swaps current/next without firing")
	view.frame(a,0.20,false,0,arena.garden_bubble_audio)
	key(KEY_SPACE)
	check(not a.shot.is_empty() and a.shots == before + 1, "space fires once")
	if not a.shot.is_empty():
		check(a.shot.color == 3 and Vector2(a.shot.x,a.shot.y).is_equal_approx(Bubble.Grid.ORIGIN), "fired color and rules origin")
		view.frame(a,0.0,false,0,arena.garden_bubble_audio)
		await capture("windup")
		for i in 150:
			app.model.camp_goals.activity_tick(1.0/60)
			view.frame(a,1.0/60,false,0,arena.garden_bubble_audio)
			if a.shot.is_empty():
				break
		check(a.shot.is_empty(), "shot resolved on normal trajectory")
		for i in 16:
			view.frame(a,1.0/60,false,0,arena.garden_bubble_audio)
		await capture("reloaded")
	app.audio.stop_all()
	app.free()
	await frames()
	var f := FileAccess.open(report, FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"images":images},"\t"))
	f.close()
	print("BUBBLE_READY_BALL ", assertions, " failures=", failures)
	quit(int(not failures.is_empty()))
