extends SceneTree
## 边框结构验收截图（开发期）：在同一绘制路径下关闭 HUD，只看画框与场景的接缝。
## godot --path game --script res://tests/seed_frame_shot.gd -- --out=<dir>

const Paint = preload("res://scripts/garden_guard/s5_seed_paint.gd")

var out_dir := "user://seed_frame"

class FrameOnly extends Control:
	const P = preload("res://scripts/garden_guard/s5_seed_paint.gd")
	var back: Texture2D

	func _draw() -> void:
		draw_texture_rect(back, Rect2(0, 0, 480, 400), false)
		var at := Vector2(240, 292)
		P.basket_shadow(self, at, 1.0, 0.0)
		P.basket_back(self, at, 1.0, 0.0)
		P.cloth_well(self, at, 1.0, 0.0, 0)
		P.basket_front(self, at, 1.0, 0.0)
		P.cloth_drape(self, at, 1.0, 0.0, 0)
		P.rim_light(self, at, 1.0, P.RED, 0.35)
		P.game_frame(self, 0.0, 0.0, true)


func _initialize() -> void:
	call_deferred("_run")


func frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(960, 800)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = Vector2i(480, 400)
	await frames(2)
	var view := FrameOnly.new()
	view.size = Vector2(480, 400)
	view.back = load("res://assets/garden_guard_s5_seed_v2/backdrop.png")
	root.add_child(view)
	await frames(4)
	var image: Image = root.get_texture().get_image()
	image.save_png(out_dir + "/frame_full_2x.png")
	# 四角 40x40 逻辑像素 -> 2x 下 80px，放大 4 倍
	for name in ["tl", "tr", "bl", "br"]:
		var x := 0 if name.ends_with("l") or name == "tl" or name == "bl" else 800
		var y := 0 if name.begins_with("t") else 640
		var crop := image.get_region(Rect2i(x, y, 160, 160))
		crop.resize(480, 480, Image.INTERPOLATE_LANCZOS)
		crop.save_png(out_dir + "/frame_corner_" + name + ".png")
	quit(0)
