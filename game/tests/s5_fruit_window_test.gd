extends SceneTree
## 机台窗口在几种缩放下的实际验证：不裁切、按钮可点、文字不越界。
## Run: godot --path game --script res://tests/s5_fruit_window_test.gd -- <report.json>

const SlotView = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")

const SCALES := [0.85, 1.05, 1.35]
const NAMES := ["small", "default", "large"]

var app: Node
var view: Control
var assertions := 0
var failures: Array = []
var folder := ""

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 3) -> void:
	for i in range(count):
		await process_frame

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)
		print("FAIL ", label)

func shoot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	await frames(2)
	var image: Image = app.companion_window.get_texture().get_image()
	if image == null:
		failures.append("capture " + label)
		return
	var end := image.get_size() - Vector2i.ONE
	for corner in [Vector2i(1, 1), Vector2i(end.x - 1, 1),
			Vector2i(1, end.y - 1), end - Vector2i.ONE]:
		check(image.get_pixelv(corner).a < .05, label + " has transparent rounded corners")
	check(image.get_pixel(floori(end.x * .5), 2).a > .95, label + " fills the top edge up to the rounded frame")
	image.save_png(folder.path_join(label + ".png"))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0].get_base_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://fruit_window_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.model.state.profile.coins = 40000
	app.switch_mode("pet")
	app.model.state.camp.activity = {}
	if not app.model.camp_goals.start_activity(Rules.FRUIT):
		failures.append("start fruit")
		_finish(args[0])
		return
	app.apply_mode()
	await frames(10)
	view = app.desktop_view.get_child(0) as Control
	if view == null or not view.has_method("lamp_rect"):
		failures.append("cabinet view missing")
		_finish(args[0])
		return
	check(view.size == Vector2(SlotView.FRUIT_BODY) and view.position.y == SlotView.FRUIT_HEADER,
		"the extended header preserves the original control layout")
	# 机台是普通窗口：玩的时候不能被钉在所有窗口上面。
	check(not app.companion_window.always_on_top, "an open cabinet is not pinned above other windows")

	for index in range(SCALES.size()):
		var extent := Vector2i((Vector2(SlotView.FRUIT_CANVAS) * SCALES[index]).round())
		app.companion_window.size = extent
		# 机台守卫 0.4 秒纠正一次画布锚点，等它稳定后再断言。
		await create_timer(.55).timeout
		await frames(3)
		var visible_rect: Vector2 = app.companion_window.get_visible_rect().size
		check(visible_rect.x >= SlotView.FRUIT_CANVAS.x - .5 and visible_rect.y >= SlotView.FRUIT_CANVAS.y - .5,
			"%s window keeps the full logical canvas" % NAMES[index])
		var cabinet := (view.get_node("FruitWindowFrame") as Control).get_global_rect()
		check(cabinet.position.x >= -.5 and cabinet.position.y >= -.5,
			"%s window does not clip the top or left edge" % NAMES[index])
		check(cabinet.end.x <= visible_rect.x + .5 and cabinet.end.y <= visible_rect.y + .5,
			"%s window does not clip the right or bottom edge" % NAMES[index])
		# 关键可点区域必须在画布内：开始键、八个下注键、图鉴与记录。
		var targets: Array[Rect2] = [ViewRect.start(), ViewRect.codex(), ViewRect.ledger(), ViewRect.rules()]
		for i in range(8):
			targets.append(Rect2(view.bet_position(i) + ViewRect.BET_KEY.position, ViewRect.BET_KEY.size))
		for rect: Rect2 in targets:
			check(ViewRect.canvas_rect().encloses(rect), "%s window keeps a control inside the cabinet" % NAMES[index])
		check(app.companion_window.size.x > 0 and app.companion_window.size.y > 0, "%s window has a real size" % NAMES[index])
		var ratio := float(SlotView.FRUIT_CANVAS.x) / SlotView.FRUIT_CANVAS.y
		check(absf(app.companion_window.size.x - app.companion_window.size.y * ratio) <= 1.2,
			"%s window uses the new locked aspect ratio" % NAMES[index])
		await shoot("fruit_window_" + NAMES[index])
	app.companion_window.size += Vector2i(15, 0)
	app.guard_arcade_geometry(.4)
	var repaired: Vector2i = app.companion_window.size
	check(absf(repaired.x - repaired.y * float(SlotView.FRUIT_CANVAS.x) / SlotView.FRUIT_CANVAS.y) <= 1.2,
		"an out-of-ratio resize returns to the fixed canvas proportions")
	# 退出机台回到桌宠：置顶设置重新生效，窗口恢复成小院/桌宠该有的层叠。
	app.model.camp_goals.stop_activity()
	app.apply_mode()
	await frames(8)
	check(app.companion_window.always_on_top == bool(app.model.state.settings.topmost),
		"the companion window returns to the topmost setting after the cabinet")
	_finish(args[0])

## 只在这里复制的常量，避免测试依赖视图实例。
class ViewRect:
	static func canvas_rect() -> Rect2:
		return Rect2(Vector2.ZERO, Vector2(SlotView.FRUIT_BODY))
	static func start() -> Rect2:
		return Rect2(287.7, 488.2, 189.5, 65.6)
	static func codex() -> Rect2:
		return Rect2(191.6, 501.4, 90.8, 42.5)
	static func ledger() -> Rect2:
		return Rect2(508.7, 501.4, 117.1, 42.5)
	static func rules() -> Rect2:
		return Rect2(99.2, 501.4, 89.2, 42.5)
	const BET_KEY := Rect2(0, 26.0, 69.8, 60.0)

func _finish(path: String) -> void:
	var output := FileAccess.open(path, FileAccess.WRITE)
	output.store_string(JSON.stringify({"assertions": assertions, "failures": failures}))
	output.close()
	print("fruit window ", assertions, " assertions ", failures.size(), " failures")
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
