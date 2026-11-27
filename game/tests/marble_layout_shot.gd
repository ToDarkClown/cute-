extends SceneTree
## Dev-only layout preview for the 连珠小径 track.
## Run: godot --path game --script res://tests/marble_layout_shot.gd -- --out <file>

const Track = preload("res://scripts/garden_guard/s5_marble_track.gd")

const CONTROL := [
	Vector2(56, 272), Vector2(42, 228), Vector2(46, 148), Vector2(78, 96),
	Vector2(142, 68), Vector2(240, 62), Vector2(338, 68), Vector2(402, 96),
	Vector2(434, 148), Vector2(436, 224), Vector2(424, 262), Vector2(392, 282),
	Vector2(358, 274), Vector2(342, 240), Vector2(336, 196), Vector2(330, 182),
	Vector2(300, 152), Vector2(240, 146), Vector2(180, 152), Vector2(152, 186),
	Vector2(154, 226), Vector2(180, 252), Vector2(214, 258)
]

var out_path := "user://marble_layout.png"
var layer: Node2D
var track: Dictionary

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--out" and i + 1 < args.size():
			out_path = args[i + 1]
	root.size = Vector2i(480, 400)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = Vector2i(480, 400)
	track = Track.build(CONTROL, "preview")
	layer = Node2D.new()
	root.add_child(layer)
	layer.draw.connect(_draw_all)
	await process_frame
	await process_frame
	layer.queue_redraw()
	await process_frame
	await process_frame
	var image := root.get_texture().get_image()
	image.save_png(out_path)
	print("length=", track.length, " beads=", int(track.length / 30.0), " -> ", out_path)
	quit(0)

func _draw_all() -> void:
	layer.draw_rect(Rect2(0, 0, 480, 400), Color("2c3a2c"))
	layer.draw_rect(Rect2(12, 55, 456, 284), Color("8fae6a"))
	var points: PackedVector2Array = track.points
	layer.draw_polyline(points, Color("5c4b33"), 34, true)
	layer.draw_polyline(points, Color("b99b6a"), 28, true)
	layer.draw_polyline(points, Color("d9c193"), 16, true)
	# Bead seats every 30 px, entrance is the bright end.
	var count := int(track.length / 30.0)
	for i in range(count):
		var d: float = track.length - float(i) * 30.0
		var p := Track.point_at(track, d)
		var tint := Color.from_hsv(fmod(i * 0.11, 1.0), 0.45, 0.92)
		layer.draw_circle(p, 13.0, tint, true, -1, true)
		layer.draw_arc(p, 13.0, 0, TAU, 20, Color("3b2f22"), 1.2, true)
		if i > 0 and i % 6 == 0:
			layer.draw_circle(p, 2.0, Color("33291c"), true, -1, true)
	var entrance := Track.point_at(track, 0.0)
	var exit := Track.point_at(track, track.length)
	layer.draw_circle(entrance, 20.0, Color("463a2a"), true, -1, true)
	layer.draw_circle(exit, 20.0, Color("2a2018"), true, -1, true)
	layer.draw_circle(Vector2(240, 322), 6.0, Color("fff2c0"), true, -1, true)
	layer.draw_arc(Vector2(240, 322), 66.0, deg_to_rad(-118), deg_to_rad(-62), 24, Color(1, 1, 0.8, .55), 1.5, true)
	for i in range(CONTROL.size()):
		var p: Vector2 = CONTROL[i]
		layer.draw_circle(p, 2.2, Color(1, 0.3, 0.2, .85), true, -1, true)
