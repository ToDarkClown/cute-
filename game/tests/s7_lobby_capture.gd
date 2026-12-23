extends SceneTree
## S7 游乐园大厅视觉证据。全部画面来自正式渲染：真实视图、真实存档字段、
## 真实悬停信号。Run:
## godot --path game --script res://tests/s7_lobby_capture.gd -- <report.json> --test-user

var app: Node
var folder := ""
var failures: Array[String] = []
var frames_shot := 0

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 4) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		failures.append("capture " + label)
		return
	if image.save_png(folder.path_join(label + ".png")) != OK:
		failures.append("save capture " + label)
		return
	frames_shot += 1

func hover(id: String, on: bool) -> void:
	var hit := app.arcade_hub.find_child("Arcade_" + id, true, false) as Button
	if hit == null:
		failures.append("missing card " + id)
		return
	var motion := InputEventMouseMotion.new()
	motion.position = hit.get_global_rect().get_center() if on else Vector2(2, 2)
	root.push_input(motion, true)
	await create_timer(.5).timeout
	if app.has_method("tooltip_style"):
		app.tooltip_style.dismiss()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args:
		quit(2)
		return
	var report := args[0]
	folder = report.get_base_dir().path_join("s7-lobby")
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1280, 720)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://s7_lobby_capture_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	root.size = Vector2i(1280, 720)
	await frames(6)
	for id in app.model.campaign.levels:
		if id not in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(id)
			app.model.unlock_clear(id)
	app.model.state.profile.coins = 24680
	# 真实存档字段：主推荐显示关卡与最高分，弹球消砖显示可续玩检查点。
	app.model.state.camp.bubble_best = 12840
	app.model.state.camp.bubble_stage = {"reached": 7, "cleared": 6}
	app.model.state.camp.arcade_best = {"play_pea": 3200, "play_marble": 8800,
		"play_ball": 4100, "play_pinball": 1500}
	app.model.state.camp.breakout_checkpoint = 4

	app.open_arcade_hub()
	await frames(12)
	if "--closeout" in args:
		await hover("play_pea", true)
	await shoot("01_lobby_1280x720")

	if "--closeout" in args:
		await finish(report)
		return

	# 三种悬停反馈：主推荐泡泡、水果机灯珠、空战云层。
	await hover("play_bubble", true)
	await shoot("02_hover_hero")
	await hover("play_bubble", false)
	await hover("play_fruit", true)
	await shoot("03_hover_fruit")
	await hover("play_fruit", false)
	await hover("play_sky", true)
	await shoot("04_hover_sky")
	await hover("play_sky", false)
	await hover("play_slots", true)
	await shoot("05_hover_slots")
	await hover("play_slots", false)
	await hover("play_pack", true)
	await shoot("06_hover_pack")
	await hover("play_pack", false)

	# 最近游玩：直接用大厅自己的记录接口，不伪造活动状态。
	app.arcade_hub._remember("play_bubble")
	app.arcade_hub._update_recent()
	await frames(4)
	await shoot("07_recent_chip")

	# 挑战与专属收藏弹窗。
	app.model.state.camp.sky_progress = {"cleared": 3, "best_score": 6800}
	app.model.state.camp.slot_stats = {"spins": 12, "wins": 5, "best_lines": 3}
	app.model.update_achievements()
	app.arcade_hub._update_collection_chip()
	app.arcade_hub.open_collection()
	await frames(6)
	await shoot("11_collection_modal")
	app.arcade_hub.close_collection()
	await frames(4)

	# 不同窗口比例：只改原生窗口，大厅始终是 1280×720 逻辑画布。
	for size in [Vector2i(960, 540), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(960, 720)]:
		root.size = size
		await frames(10)
		await shoot("08_window_%dx%d" % [size.x, size.y])
	root.size = Vector2i(1280, 720)
	await frames(8)

	# 大字号。
	app.close_arcade_hub()
	app.model.state.settings.large_text = true
	app.refresh_text_size()
	app.open_arcade_hub()
	await frames(10)
	await shoot("09_large_text")
	app.close_arcade_hub()
	app.model.state.settings.large_text = false
	app.refresh_text_size()

	# 无存档：主推荐与普通位都不出现编造的进度。
	app.model.state.camp.erase("bubble_best")
	app.model.state.camp.erase("bubble_stage")
	app.model.state.camp.erase("arcade_best")
	app.model.state.camp.erase("breakout_checkpoint")
	app.open_arcade_hub()
	await frames(10)
	await shoot("10_no_progress")
	app.close_arcade_hub()

	await finish(report)

func finish(report: String) -> void:
	var out := FileAccess.open(report, FileAccess.WRITE)
	out.store_string(JSON.stringify({"failures": failures, "frames": frames_shot}, "\t"))
	out.close()
	print("S7_CAPTURE ", frames_shot, " frames, failures ", failures)
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
