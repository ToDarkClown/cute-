extends SceneTree
## Dev-only crop: enlarge a region of a screenshot for inspection.
## Run: -- --src <png> --out <png> --rect x,y,w,h

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 6:
		push_error("usage: --src <png> --out <png> --rect x,y,w,h")
		quit(2)
		return
	var image := Image.load_from_file(args[1])
	var parts := args[5].split(",")
	var rect := Rect2i(int(parts[0]), int(parts[1]), int(parts[2]), int(parts[3]))
	image = image.get_region(rect)
	image.resize(rect.size.x * 3, rect.size.y * 3, Image.INTERPOLATE_NEAREST)
	image.save_png(args[3])
	print("cropped ", rect, " -> ", args[3])
	quit(0)
