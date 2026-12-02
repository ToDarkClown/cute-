extends SceneTree
## V4.2 取证：中央金额的自适应字号，以及 9,900 的单注上限。
##
## Run: godot --path game --script res://tests/s5_fruit_amount_capture.gd -- <报告.json>
## 金额样本只写进预览快照（`fruit_preview`），不扣款、不入账、不写历史。
## 下注台那张图用的是真实草稿：八项各押 9,900，只改草稿、不开始。

const SlotView = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")

const AMOUNTS := [0, 300, 9900, 120000, 2400000, 20000000]

var app: Node
var view: Control
var folder := ""
var failures: Array = []
var shots := 0
var manifest: Array = []

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 2) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String, note: String = "") -> void:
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
	image.save_png(folder.path_join(label + ".png"))
	shots += 1
	manifest.append({"shot": label, "note": note, "amount": view.total_label.text if view.total_label.visible else "",
		"points": view.total_label.get_theme_font_size("font_size") if view.total_label.visible
			else view.fruit_win.payout_label.get_theme_font_size("font_size"),
		"label": str(view.total_label.size)})

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var report: String = args[0]
	folder = report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://fruit_amount_%d" % Time.get_ticks_usec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.main_view.hide()
	app.audio.stop_all()
	app.model.state.profile.coins = 200000000
	app.model.state.settings.reduced_motion = false
	if not app.model.camp_goals.start_activity(Rules.FRUIT):
		failures.append("start fruit")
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
	await frames(4)
	await bet_cap()
	await amount_scale()
	_finish(report)

## 单注上限：八项各押 9,900，数码窗与「满」标记都要读得出来。
func bet_cap() -> void:
	view.skip_fruit_win()
	view.fruit_preview.clear()
	var a: Dictionary = view.activity()
	a.repeat_bets = []
	for i in range(Rules.FRUIT_ACTORS.size()):
		a.repeat_bets.append(Rules.FRUIT_BET_MAX)
	view.refresh()
	await frames(4)
	await shoot("bets_max", "cap")

## 自适应：同一块金额区，位数越多字号越小。
func amount_scale() -> void:
	if not view.preview_award("chicken_super"):
		failures.append("preview chicken_super")
		return
	view.set_process(false)
	view.motion = ""
	view.fruit_win.active = false
	for amount in AMOUNTS:
		view.fruit_preview.paid = amount
		view.fruit_preview.gift_amounts = [amount]
		view.fruit_preview.gifts = [0]
		view.queue_redraw()
		await frames(3)
		await shoot("award_%d" % amount, "award")
	# 单次派彩状态：同一个金额区，另一条标题行。
	view.fruit_preview.special = ""
	view.fruit_preview.events = []
	view.fruit_preview.gifts = []
	for amount in [300, 120000, 20000000]:
		view.fruit_preview.paid = amount
		view.queue_redraw()
		await frames(3)
		await shoot("result_%d" % amount, "result")

func _finish(path: String) -> void:
	var output := FileAccess.open(path, FileAccess.WRITE)
	output.store_string(JSON.stringify({"shots": shots, "failures": failures, "manifest": manifest}))
	output.close()
	print("fruit amount capture ", shots, " shots ", failures.size(), " failures")
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
