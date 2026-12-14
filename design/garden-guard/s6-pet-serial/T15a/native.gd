extends SceneTree
## T15a: capture only our 268x282 typing window. The pointer and inputs are synthetic.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const ACTORS := ["claude","fog","deepseek"]
const CENTER := Vector2(135,81)
const PAGES := ["press","rhythm","burst","quiet"]
const SIZE := Vector2i(268,282)
var checks := 0
var errors := []
const LEVELS := ["simple","standard","rich"]
var panel: Window
var view: Control
var row := 0
var folder: String
var samples := []
var sheets := []
var leg := PackedByteArray()

func _initialize() -> void:
	root.unfocusable=true
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok and errors.size()<20:
		errors.append(str(view.actor_id)+":"+label)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--test-user") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	folder=args[0]
	root.unfocusable=true
	root.position=Vector2i(-4096,-4096)
	root.mode=Window.MODE_MINIMIZED
	panel=Window.new()
	panel.visible=false
	panel.force_native=true
	panel.unfocusable=true
	panel.transient=false
	root.add_child(panel)
	panel.position=Vector2i(-4096,-4096)
	panel.borderless=true
	panel.min_size=Vector2i.ZERO
	panel.transparent=true
	panel.transparent_bg=true
	panel.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	panel.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	panel.content_scale_size=SIZE
	panel.size=SIZE
	panel.unfocusable=true
	panel.visible=true
	Engine.max_fps=60
	await process_frame
	await RenderingServer.frame_post_draw
	view=View.new()
	panel.add_child(view)
	var art:=Art.new()
	view.setup(art,true,false,ThemeDB.fallback_font)
	var outline:=PackedVector2Array()
	for xy in JSON.parse_string(FileAccess.get_file_as_string(get_script().resource_path.get_base_dir().path_join("../T14/outline.json"))):
		outline.append(Vector2(xy[0],xy[1]))
	panel.mouse_passthrough_polygon=outline
	await process_frame
	check(panel.unfocusable,"companion unfocusable")
	check(not panel.has_focus(),"no foreground")
	check(panel.mouse_passthrough_polygon==outline,"original outline")
	print("native guard: no-focus ", panel.unfocusable, " focused ",panel.has_focus()," polygon ",panel.mouse_passthrough_polygon.size())
	if not panel.unfocusable or panel.has_focus():
		quit(1)
		return
	check(not Geometry2D.is_point_in_polygon(Vector2(24,31),outline),"outside")
	for name in PAGES:
		sheets.append(Image.create(268*6,282*3,false,Image.FORMAT_RGBA8))
	for i in 3:
		row=i
		view.set_key_feedback(true)
		check(view.set_actor(art,ACTORS[i]),"actor")
		await sample()
	for i in PAGES.size():
		check(sheets[i].save_png(folder.path_join(PAGES[i]+".png"))==OK,"save")
	check(samples.size()==72,"coverage")
	var out:=FileAccess.open(folder.path_join("result.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":checks,"failures":errors,"samples":samples,"pages":PAGES},"\t"))
	out.close()
	print("T15a native ",checks," new ",samples.size()," errors ",errors)
	quit(0 if errors.is_empty() else 1)

func readback() -> Image:
	view.invalidate()
	await RenderingServer.frame_post_draw
	var im:=panel.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	check(im.get_size()==SIZE,"physical")
	var rect:=im.get_used_rect()
	check(rect.position.x>0 and rect.position.y>0 and rect.end.x<268 and rect.end.y<282,"bounds")
	var pixels:=im.get_region(Rect2i(208,199,14,43)).get_data()
	if leg.is_empty():
		leg=pixels
	check(leg==pixels,"fixed desk")
	return im

func digest(im: Image) -> String:
	var hash_context:=HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	hash_context.update(im.get_data())
	return hash_context.finish().hex_encode()

func tick(span: float,low:=false) -> void:
	if span>0:
		var count:=ceili(span/.01667)
		for i in count:
			view.advance(span/count,CENTER,low)

func sample() -> void:
	for page in PAGES.size():
		for slot in 2:
			var standard: Image
			var simple: Image
			for index in 3:
				var col: int=slot*3+index
				view.reset()
				view.set_key_feedback(page!=1)
				view.set_feedback_level(LEVELS[index])
				tick(.35,page==3 and slot==0)
				if page==0:
					if slot==0:
						view.feed([28])
						tick(.085)
					else:
						view.feed([29])
						tick(.065)
						view.feed([31])
						tick(.156)
				elif page==1:
					if slot==0:
						view.feed_rhythm(1)
					else:
						view.feed_mouse(64)
					tick(.092)
				elif page==2:
					if slot==0:
						for i in 16:
							var k:=14 if i%2==0 else 1
							view.feed([k,k|View.RELEASE])
							tick(.075)
					else:
						view.last_activity=view.clock-112.45
						tick(.05)
				elif slot==0:
					view.feed([28])
					tick(.0561,true)
				else:
					for i in 96:
						view.feed_mouse(64 if i%2==0 else 128)
						tick(.005)
					tick(.9)
				var im:=await readback()
				var lit: bool=view.accent_at>=0 and view.clock-view.accent_at<View.ACCENT_TIME
				var expected: bool=index==2 and (page<2 or (page==2 and slot==0))
				var key: String=PAGES[page]+"/"+str(col)
				check(not panel.has_focus(),"no focus")
				check(lit==expected,"accent budget "+key)
				if index==0:
					simple=im
				elif index==1:
					standard=im
					if page==0 or page==2:
						check(digest(im)!=digest(simple),"visible quieter "+key)
					if page==3:
						check(digest(im)==digest(simple),"quiet simple "+key)
				else:
					check((digest(im)!=digest(standard))==expected,"comparison "+key)
					if lit:
						var was: float=view.accent_at
						view.accent_at=-1
						var blank:=await readback()
						view.accent_at=was
						check(digest(blank)==digest(standard),"same unlit "+key)
						for area in [Rect2i(0,0,268,95),Rect2i(0,141,268,141),Rect2i(70,95,128,46)]:
							check(digest(im.get_region(area))==digest(standard.get_region(area)),"not on face/keys "+key)
				sheets[page].blit_rect(im,Rect2i(Vector2i.ZERO,SIZE),Vector2i(268*col,282*row))
				samples.append({"actor":view.actor_id,"case":key,"level":view.feedback_level,"lit":lit,"labels":view.bubbles.size(),"sha256":digest(im)})
