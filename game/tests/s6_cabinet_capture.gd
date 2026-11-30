extends SceneTree
## S6 evidence for the two cabinets. The companion window cannot be opened in
## this session, so the shipped views are mounted directly in the main window
## with the real app, model and art. Nothing here changes gameplay.
## Run: godot --path game --script res://tests/s6_cabinet_capture.gd -- <report.json>

const SlotView = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")

var app: Node
var folder := ""
var failures: Array[String] = []
var frames_done := 0

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 4) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null:
		failures.append("capture " + label)
		return
	image.save_png(folder.path_join(label + ".png"))
	frames_done += 1

func open_cabinet(kind: String) -> Control:
	app.model.state.camp.activity = {}
	app.model.state.camp.activity_result = {}
	if not app.model.camp_goals.start_activity(kind):
		failures.append("start " + kind)
		return null
	var view: Control = SlotView.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	view.position = Vector2((1280.0 - SlotView.CANVAS.x) * .5, (720.0 - SlotView.CANVAS.y) * .5)
	return view

func close_cabinet(view: Control) -> void:
	if is_instance_valid(view):
		view.queue_free()
	app.model.state.camp.activity = {}
	app.model.state.camp.activity_result = {}
	await frames(4)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var report: String = args[0]
	folder = report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1280, 720)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://s6_cabinet_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.main_view.hide()

	# 1. Reels: idle, spinning, settled.
	var reels := open_cabinet(Rules.REELS)
	if reels != null:
		await frames(8)
		await shoot("reels_idle")
		reels.start()
		await create_timer(.55).timeout
		await shoot("reels_spinning")
		await create_timer(3.2).timeout
		await frames(6)
		await shoot("reels_settled")
		reels.refresh()
		await frames(4)
		await shoot("reels_settled_settle")
		await close_cabinet(reels)

	# 2. Fruit: idle, running lamps, settled.
	var fruit := open_cabinet(Rules.FRUIT)
	if fruit != null:
		await frames(8)
		# Select wagers for two roles through the live controls.
		fruit.adjust_bet(0, 1)
		fruit.adjust_bet(0, 1)
		fruit.adjust_bet(2, 1)
		await frames(4)
		await shoot("fruit_idle")
		fruit.start()
		await create_timer(1.1).timeout
		await shoot("fruit_running")
		await create_timer(7.0).timeout
		await frames(6)
		await shoot("fruit_settled")
		await close_cabinet(fruit)

	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"failures": failures, "frames": frames_done}))
	output.close()
	print("S6_CABINET ", frames_done, " frames ", JSON.stringify(failures))
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
