extends SceneTree
## 结算面板截图（走真实 app 流程）。godot --path game --script res://tests/seed_result_shot.gd

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe

var out_dir := "user://seed_shots"
var app: Node

func _initialize() -> void:
	call_deferred("_run")

func frames(count: int = 2) -> void:
	for i in range(count):
		await process_frame

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(480, 400)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = Vector2i(480, 400)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames(4)
	app.switch_mode("pet")
	await frames(2)
	app.model.camp_goals.start_activity("play_pea")
	app.resize_companion()
	await frames(3)
	var a: Dictionary = app.model.state.camp.activity
	a.ready_for = 0.0
	a.score = 268
	a.catches = 163
	a.goldens = 6
	a.harvests = 5
	a.best_combo = 41
	a.stage = 8
	a.elapsed = 118.0
	print("valid=", Rules.valid(a), " before coins=", app.model.state.profile.coins)
	await _shot("seed_play")
	Rules.end(a, true)
	a.end_for = 0.0
	app._process(0.02)
	await frames(3)
	print("result=", app.model.state.camp.activity_result, " coins=", app.model.state.profile.coins)
	var dv: Control = app.desktop_view
	print("desktop pos=", dv.position, " size=", dv.size, " scale=", dv.scale)
	for child in dv.get_children():
		print("  child ", child.name, " ", child.get_class(), " pos=", (child as Control).position if child is Control else "-", " size=", (child as Control).size if child is Control else "-")
	var panel_view: Control = dv.get_child(dv.get_child_count() - 4) if dv.get_child_count() > 4 else null
	for node in dv.find_children("*", "Label", true, false):
		print("    label ", node.name, " text=", node.text.substr(0, 12), " pos=", node.position, " size=", node.size)
	await _shot("seed_result")
	for i in range(40):
		await process_frame
	await _shot("seed_result_settled")
	quit(0)

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var image: Image = app.companion_window.get_texture().get_image()
	image.save_png(out_dir + "/" + name + ".png")
