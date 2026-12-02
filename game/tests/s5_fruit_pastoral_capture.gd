extends SceneTree
## 田园机台美术取证：正常、下注、跑灯、普通中奖、大奖多个画面。
##
## Run: godot --path game --script res://tests/s5_fruit_pastoral_capture.gd -- <报告.json>
## 只读预览与真实草稿都可能用到，但都不开始新回合、不写钱包、不写历史。

const SlotView = preload("res://scripts/garden_guard/s5_slot_view.gd")
const Rules = preload("res://scripts/garden_guard/s5_slot_rules.gd")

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

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout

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
	manifest.append({"shot": label, "note": note})

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var report: String = args[0]
	folder = report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://fruit_pastoral_%d" % Time.get_ticks_usec()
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
	var vis: Vector2 = root.get_visible_rect().size
	var fit: float = minf(1.0, minf(vis.x / 790.0, vis.y / 740.0))
	view.scale = Vector2.ONE * fit
	view.position = (vis - Vector2(SlotView.CANVAS) * fit) * .5
	await frames(6)
	await shoot("00_idle", "待机")
	await draft_bets()
	await series("small_triple", [[1.6, "01_spin", "跑灯"], [5.0, "02_reveal", "揭晓"],
		[6.0, "03_normal_win", "普通中奖"]])
	await series("grand_slam", [[5.2, "04_grand_title", "大奖标题"], [6.6, "05_grand_awards", "大奖演出"],
		[9.4, "06_grand_late", "大奖后半"]])
	await series("train", [[5.0, "07_train_start", "开火车"], [7.4, "08_train_late", "开火车行进"]])
	await series("jackpot", [[4.6, "09_jackpot", "彩金"]])
	await series("lucky_lamp", [[2.2, "10_lucky_lamp", "幸运送灯"]])
	await overlays()
	_finish(report)

## 图鉴与记录：两本只读册子，确认换色后仍然可读。
func overlays() -> void:
	view.open_codex()
	await wait(.3)
	await shoot("11_codex", "图鉴")
	view.codex.close()
	view.open_ledger()
	await wait(.3)
	await shoot("12_ledger", "记录")
	view.ledger.close()
	await wait(.2)

## 八个角色各押一手，只改草稿，不开始回合。
func draft_bets() -> void:
	view.skip_fruit_win()
	view.fruit_preview.clear()
	var a: Dictionary = view.activity()
	a.repeat_bets = []
	for i in range(Rules.FRUIT_ACTORS.size()):
		a.repeat_bets.append(100 if i % 2 == 0 else 0)
	view.refresh()
	await frames(4)
	view.preview_enabled = false
	await shoot("00b_bets", "下注草稿")

## 按绝对时间拍一组：预览从 0 开始计时。
func series(award: String, moments: Array) -> void:
	if not view.preview_award(award):
		failures.append("preview " + award)
		return
	view.preview_enabled = false
	var clock := 0.0
	for moment in moments:
		var target: float = moment[0]
		if target > clock:
			await wait(target - clock)
			clock = target
		await shoot(str(moment[1]), str(moment[2]))
	view.skip_fruit_win()
	await wait(.4)

func _finish(path: String) -> void:
	var output := FileAccess.open(path, FileAccess.WRITE)
	output.store_string(JSON.stringify({"shots": shots, "failures": failures, "manifest": manifest}))
	output.close()
	print("fruit pastoral capture ", shots, " shots ", failures.size(), " failures")
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
