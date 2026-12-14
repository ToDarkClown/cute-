extends SceneTree
## Design proof only. No game entry, no listening, no saves.
const Art = preload("res://scripts/garden_guard/art_library.gd")
const S := Vector2i(268, 282)
const LABELS := ["idle", "left", "right", "mouse", "happy", "sleep"]
class DeskOnly extends "res://scripts/garden_guard/s5_typing_view.gd":
	func _draw() -> void:
		draw_ground()
		draw_desk_legs()
		draw_desk_surface()
		draw_board()
		draw_mouse()
	func draw_front_pass(_item: CanvasItem) -> void:
		pass
	func draw_bubble_pass(_item: CanvasItem) -> void:
		pass

func _initialize() -> void:
	root.unfocusable = true
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3 or not args.has("--test-user") or DisplayServer.get_name() == "headless":
		quit(2)
		return
	root.position = Vector2i(-4096,-4096)
	root.size = S
	Engine.max_fps = 60
	var output := args[0].get_base_dir()
	var sketch := Image.new()
	if sketch.load_svg_from_string(FileAccess.get_file_as_string(args[1]),4.0) != OK or sketch.get_size() != Vector2i(3216,2256):
		quit(2)
		return
	sketch.convert(Image.FORMAT_RGBA8)
	sketch.fix_alpha_edges()
	sketch.resize(804,564,Image.INTERPOLATE_LANCZOS)
	var surface := SubViewport.new()
	surface.size = S
	surface.transparent_bg = true
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(surface)
	var desk := DeskOnly.new()
	surface.add_child(desk)
	var art := Art.new()
	desk.setup(art,true,false,ThemeDB.fallback_font,"fog")
	if desk.actor_id != "fog" or desk.canvas != S:
		quit(2)
		return
	var proof := Image.create(804,564,false,Image.FORMAT_RGBA8)
	var crops := Image.create(594,494,false,Image.FORMAT_RGBA8)
	var checks := {}
	var failures := []
	for index in 6:
		desk.reset()
		var pose: String = LABELS[index]
		var target := Vector2.ZERO
		if index in [1,2]:
			var scan := 14 if index == 1 else 1
			desk.feed(PackedInt32Array([scan]))
			desk.advance(.0561,Vector2(135,135),false)
			target = desk.key_contact(desk.key_map[scan],index-1)
		if index == 3:
			desk.feed_mouse(1)
			for tick in 3:
				desk.advance(.06,Vector2(135,135),false)
			target = desk.mouse_contact()
		desk.invalidate()
		await RenderingServer.frame_post_draw
		var board := surface.get_texture().get_image()
		board.convert(Image.FORMAT_RGBA8)
		var cell := Vector2i(index % 3,floori(index / 3.0))
		var plate := sketch.get_region(Rect2i(cell*S,S))
		var solid := Rect2i()
		var bottom := 0
		var filled := 0
		var shadow := 0
		for y in S.y:
			for x in S.x:
				var a := plate.get_pixel(x,y).a
				if a > .55:
					solid = solid.merge(Rect2i(x,y,1,1)) if filled > 0 else Rect2i(x,y,1,1)
					if x >= 113 and x <= 155:
						bottom = y
					filled += 1
				if a > .01 and a < .49 and (y == 154 or y == 174):
					shadow += 1
		var hit := target == Vector2.ZERO or plate.get_pixel(roundi(target.x),roundi(target.y)).a > .5
		checks[pose] = {"bounds":[solid.position.x,solid.position.y,solid.size.x,solid.size.y],
			"body_last_y_at_center":bottom,"opaque_pixels":filled,"contact_covered":hit,
			"target":[target.x,target.y],"shadow_samples":shadow}
		if filled < 5100 or solid.position.y < 5 or solid.end.y > 191 or not hit:
			failures.append(pose + "-bounds/contact")
		if (index < 5 and bottom >= 148) or (index == 5 and (bottom < 159 or bottom > 184)):
			failures.append(pose + "-support")
		board.blend_rect(plate,Rect2i(Vector2i.ZERO,S),Vector2i.ZERO)
		proof.blit_rect(board,Rect2i(Vector2i.ZERO,S),cell*S)
		crops.blit_rect(board,Rect2i(35,5,198,247),cell*Vector2i(198,247))
	if proof.save_png(output.path_join("desk-1x.png")) != OK or crops.save_png(output.path_join("desk-crop.png")) != OK:
		failures.append("save")
	var f := FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"adapter":RenderingServer.get_video_adapter_name(),
		"canvas":[S.x,S.y],"poses":checks,"failures":failures},"\t"))
	f.close()
	print("T02 ",checks," failures ",failures)
	quit(0 if failures.is_empty() else 1)
