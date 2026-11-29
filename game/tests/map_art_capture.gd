extends SceneTree
## Captures representative main-map screenshots for visual review only.

var app: Node
var folder := ""
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 4) -> void:
	for i in range(count):
		await process_frame

func shoot(name: String, viewport: Viewport) -> void:
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image == null:
		failures.append("no image " + name)
		return
	image.save_png(folder + "/" + name + ".png")

func open_level(id: String) -> void:
	app.model.start_mission(false, id)
	app.main_view.rebuild()
	app.main_view.refresh()
	await frames(6)

func hover(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = app.main_view.board.get_global_transform_with_canvas() * point
	root.push_input(motion, true)
	await frames(4)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var report := args[0]
	folder = report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames(6)
	for l in app.model.data.levels:
		if not l.id in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(l.id)
			app.model.unlock_clear(l.id)
	await open_level("G001")
	await shoot("after_g001_prep", root)
	await hover(app.model.facility_position(0))
	await create_timer(.3).timeout
	await shoot("after_g001_facility_hover", root)
	var roster: Array = ["bigmouth", "longneck", "healer", "fog", "mushroom"]
	for i in range(mini(roster.size(), app.model.map_data().pads.size())):
		app.model.place(roster[i], i)
	app.main_view.refresh()
	await frames(4)
	await shoot("after_g001_guards", root)
	app.start_or_resume()
	await create_timer(8.0).timeout
	await frames(4)
	await shoot("after_g001_battle", root)
	await open_level("G098")
	await hover(app.model.facility_position(1))
	await shoot("after_g098_prep", root)
	await open_level("G050")
	await shoot("after_g050_prep", root)
	var f = FileAccess.open(report, FileAccess.WRITE)
	f.store_string(JSON.stringify({"failures": failures, "folder": folder}))
	f.close()
	print(JSON.stringify({"failures": failures}))
	quit(0 if failures.is_empty() else 1)
