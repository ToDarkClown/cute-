extends SceneTree
## Dev-only helper: stack two captures, or crop-zoom one capture.
## stack: --before a.png --after b.png --out c.png
## crop:  --crop a.png --rect x,y,w,h --out c.png

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--crop"):
		var src := args[args.find("--crop") + 1]
		var rect := Rect2i(0, 0, 200, 120)
		var out := args[args.find("--out") + 1]
		for i in range(args.size()):
			if args[i] == "--rect":
				var parts := args[i + 1].split(",")
				rect = Rect2i(int(parts[0]), int(parts[1]), int(parts[2]), int(parts[3]))
		var image := Image.load_from_file(src)
		var crop := image.get_region(rect)
		crop.resize(rect.size.x * 3, rect.size.y * 3, Image.INTERPOLATE_NEAREST)
		crop.save_png(out)
		quit(0)
		return
	var top := Image.load_from_file(args[0])
	var bottom := Image.load_from_file(args[1])
	if top == null or bottom == null:
		print("cannot read inputs")
		quit(1)
		return
	var gap := 10
	var sheet := Image.create_empty(maxi(top.get_width(), bottom.get_width()),
		top.get_height() + bottom.get_height() + gap, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("efe7d4"))
	sheet.blit_rect(top, Rect2i(Vector2i.ZERO, top.get_size()), Vector2i.ZERO)
	sheet.blit_rect(bottom, Rect2i(Vector2i.ZERO, bottom.get_size()),
		Vector2i(0, top.get_height() + gap))
	sheet.save_png(args[2])
	quit(0)
