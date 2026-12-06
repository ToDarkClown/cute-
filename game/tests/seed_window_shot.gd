extends SceneTree
## 窗口尺寸验收：同一局在不同街机缩放下截图，确认 HUD / 状态条 / 篮子都不破版。
## godot --path game --script res://tests/seed_window_shot.gd -- --out=<dir>

var out_dir := "user://seed_shots"
var app: Node

func _initialize() -> void:
	call_deferred("_run")

func frames(count: int) -> void:
	for i in range(count):
		app._process(1.0 / 60.0)
		await process_frame

func shot(name: String) -> void:
	await process_frame
	await process_frame
	var image: Image = app.companion_window.get_texture().get_image()
	image.save_png(out_dir + "/" + name + ".png")
	print(name, " ", image.get_size())

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(480, 400)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	app.switch_mode("pet")
	await frames(2)
	app.model.camp_goals.stop_activity()
	app.model.camp_goals.start_activity("play_pea")
	for scale in [0.75, 1.0, 1.5, 2.0]:
		app.model.state.settings.arcade_scale = scale
		app.model.state.settings.arcade_window_sizes = {}
		app.apply_mode()
		app.resize_companion()
		await frames(4)
		var a: Dictionary = app.model.state.camp.activity
		if a.is_empty():
			break
		a.ready_for = 0.0
		a.color = 0
		await frames(2)
		await shot("seed_window_%02d" % int(round(scale * 100)))
	quit(0)
