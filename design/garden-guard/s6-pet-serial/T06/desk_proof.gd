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
	var layers := {}
	for part in ["rear","front","wings","heads"]:
		var sketch := Image.new()
		var text := FileAccess.get_file_as_string(output.path_join(part+".svg"))
		if sketch.load_svg_from_string(text, 3.0)!=OK or sketch.get_size()!=Vector2i(2412,1692):
			quit(2)
			return
		sketch.convert(Image.FORMAT_RGBA8)
		sketch.fix_alpha_edges()
		sketch.resize(804,564,Image.INTERPOLATE_LANCZOS)
		layers[part]=sketch
	var surface := SubViewport.new()
	surface.size = S
	surface.transparent_bg = true
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(surface)
	var desk := DeskOnly.new()
	surface.add_child(desk)
	var art := Art.new()
	desk.setup(art,true,false,ThemeDB.fallback_font,"deepseek")
	if desk.actor_id != "deepseek" or desk.canvas != S:
		quit(2)
		return
	var proof := Image.create(804,564,false,Image.FORMAT_RGBA8)
	var crops := Image.create(594,494,false,Image.FORMAT_RGBA8)
	var layers_page := Image.create(804,564,false,Image.FORMAT_RGBA8)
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
		var area:=Rect2i(cell*S,S)
		var rear: Image = layers.rear.get_region(area)
		var front: Image = layers.front.get_region(area)
		var wings: Image = layers.wings.get_region(area)
		var head: Image = layers.heads.get_region(area)
		var plate:=rear.duplicate() as Image
		plate.blend_rect(board,Rect2i(Vector2i.ZERO,S),Vector2i.ZERO)
		plate.blend_rect(front,Rect2i(Vector2i.ZERO,S),Vector2i.ZERO)
		# A static exploded view: torso without wings, then head and actual wing masks.
		if index==0 or index==5:
			var row:=0 if index==0 else S.y
			layers_page.blit_rect(rear,Rect2i(Vector2i.ZERO,S),Vector2i(0,row))
			layers_page.blit_rect(head,Rect2i(Vector2i.ZERO,S),Vector2i(S.x,row))
			layers_page.blit_rect(wings,Rect2i(Vector2i.ZERO,S),Vector2i(S.x*2,row))
		var tip:=Vector2i(roundi(target.x),roundi(target.y))
		var wing_hit:=target==Vector2.ZERO or (wings.get_pixelv(tip).a>.8 and head.get_pixelv(tip).a<.1)
		var head_box:=Rect2i()
		var wing_box:=Rect2i()
		var feet:=0
		var support:=0
		var connected:=0
		for y in S.y:
			for x in S.x:
				var pixel:=Rect2i(x,y,1,1)
				if head.get_pixel(x,y).a>.65:
					head_box=head_box.merge(pixel) if head_box.has_area() else pixel
				if wings.get_pixel(x,y).a>.65:
					wing_box=wing_box.merge(pixel) if wing_box.has_area() else pixel
					if rear.get_pixel(x,y).a>.65:
						connected+=1
				if y>=193 and y<=237 and x>=78 and x<=189:
					var c:=plate.get_pixel(x,y)
					if c.a>.75:
						support+=1
						if c.r>.75 and c.b<.5 and y>=220: feet+=1
		var anchors: Array = [[102,133,166,133],[101,142,161,132],[106,132,160,142],
			[108,132,176,137],[102,130,166,130],[99,148,167,148]][index]
		var roots:=0
		for j in 2:
			var joint:=Vector2i(anchors[j*2],anchors[j*2+1])
			if wings.get_pixelv(joint).a>.70 and rear.get_pixelv(joint).a>.70:
				roots+=1
		if not wing_hit or wing_box.position.x<36 or wing_box.end.x>232 or wing_box.end.y>191:
			failures.append(pose+"-tip")
		if head_box.position.y<5 or head_box.size.x<92 or head_box.end.y>162:
			failures.append(pose+"-head")
		if roots!=2 or support<1550 or feet<255 or connected<150:
			failures.append(pose+"-support")
		checks[pose]={"head_bounds":[head_box.position.x,head_box.position.y,head_box.size.x,head_box.size.y],
			"wing_bounds":[wing_box.position.x,wing_box.position.y,wing_box.size.x,wing_box.size.y],
			"shoulders":anchors,"target":[target.x,target.y],"tip_covered":wing_hit,
			"supported_roots":roots,"feather_overlap_seat":connected,"visible_under_desk":support,"toe_color":feet}
		proof.blit_rect(plate,Rect2i(Vector2i.ZERO,S),cell*S)
		crops.blit_rect(plate,Rect2i(35,5,198,247),cell*Vector2i(198,247))
	if layers_page.save_png(output.path_join("layers-1x.png"))!=OK:
		failures.append("layers")
	if proof.save_png(output.path_join("desk-1x.png")) != OK or crops.save_png(output.path_join("desk-crop.png")) != OK:
		failures.append("save")
	var f := FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"adapter":RenderingServer.get_video_adapter_name(),
		"canvas":[S.x,S.y],"poses":checks,"failures":failures},"\t"))
	f.close()
	print("T06 ",checks," failures ",failures)
	quit(0 if failures.is_empty() else 1)
