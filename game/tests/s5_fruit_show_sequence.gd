extends SceneTree
## 十个重点奖项的连续关键帧。每个奖项抓 5 帧，按时间顺序落盘，
## 由 tools 里的拼图步骤合成一张横向接触表。
## Run: godot --path game --script res://tests/s5_fruit_show_sequence.gd -- <报告.json>

const SlotView = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")

const IDS := ["small_four", "double_cannon", "flower_shower", "train", "large_triple",
	"nine_lotus", "chain_award", "grand_slam", "chicken_super", "jackpot"]
const FRAMES := 5

var app: Node
var view: Control
var folder := ""
var failures: Array = []
var shots := 0

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 2) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String) -> void:
	for child in app.resource_badges.get_children():
		child.free()
	app.resource_badges.visible = false
	await frames(2)
	await RenderingServer.frame_post_draw
	await frames(1)
	var image := root.get_texture().get_image()
	if image == null:
		failures.append("capture " + label)
		return
	# 只要机台本身，别把 1600×900 的空白也存下来。
	var ratio: float = image.get_height() / 900.0
	var box := Rect2i(int(341 * ratio), int(16 * ratio), int(917 * ratio), int(868 * ratio))
	image = image.get_region(box)
	image.save_png(folder.path_join(label + ".png"))
	shots += 1

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var report: String = args[0]
	folder = report.get_base_dir().path_join("sequence")
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1280, 820)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://fruit_seq_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.main_view.hide()
	app.audio.stop_all()
	app.model.state.profile.coins = 58600
	if not app.model.camp_goals.start_activity(Rules.FRUIT):
		failures.append("start")
		_finish(report)
		return
	view = SlotView.new()
	app.root.add_child(view)
	view.setup(app, app.desktop_view)
	view.set_process_unhandled_key_input(false)
	view.preview_enabled = true
	var vis: Vector2 = root.get_visible_rect().size
	var fit: float = minf(1.0, minf(vis.x / 790.0, vis.y / 740.0))
	view.scale = Vector2.ONE * fit
	view.position = (vis - Vector2(SlotView.CANVAS) * fit) * .5
	app.resource_badges.position = Vector2(-4000, -4000)
	await frames(8)
	for id in IDS:
		view.skip_fruit_win()
		await frames(1)
		if not view.preview_award(id):
			failures.append("preview " + id)
			continue
		var start: float = view.awards_at + .04
		var end: float = view.award_times[-1].z if not view.award_times.is_empty() else view.direct_at
		for frame in range(FRAMES):
			var ratio := float(frame) / float(FRAMES - 1)
			view.elapsed = lerpf(start, end + .10, ratio)
			view._process(0.0)
			await frames(2)
			await shoot("%s_%d" % [id, frame])
	_finish(report)

func _finish(path: String) -> void:
	var output := FileAccess.open(path, FileAccess.WRITE)
	output.store_string(JSON.stringify({"failures": failures, "shots": shots}))
	output.close()
	print("FRUIT_SEQ ", shots, " ", JSON.stringify(failures))
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
