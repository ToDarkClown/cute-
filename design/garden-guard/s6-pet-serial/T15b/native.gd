extends SceneTree
## T15b: capture only our scaled native typing window. The pointer and inputs are synthetic.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const ACTORS := ["claude","fog","deepseek"]
const CENTER := Vector2(135,81)
const PAGES := ["idle","left","right","mouse","reduced","sleep"]
const SIZE := Vector2i(268,282)
var checks := 0
var errors := []
const DESKS := ["wood","cloud","sport"]
var panel: Window
var view: Control
var row := 0
var folder: String
var samples := []
var pixels:=0
var bad_alpha:=0
var tip_error:=0.0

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
	var factors: Array=[100] if args[1]=="preview" else [100,50,75,150,200,300]
	for percent in factors:
		var ratio:=float(percent)*.01
		panel.size=Vector2i(Vector2(SIZE)*ratio)
		await process_frame
		await RenderingServer.frame_post_draw
		await process_frame
		var viewport:=panel.get_texture().get_image().get_size()
		var offset:=Vector2i(panel.get_final_transform().origin)
		check(panel.size==Vector2i(Vector2(SIZE)*ratio) and viewport+offset==panel.size,"KEEP "+str(percent))
		for page in PAGES.size():
			var sheet:=Image.create(viewport.x*3,viewport.y*3,false,Image.FORMAT_RGBA8)
			for i in 3:
				row=i
				check(view.set_actor(art,ACTORS[i]),"actor")
				await sample(sheet,page,percent,viewport)
			if percent==100 or page==0:
				check(sheet.save_png(folder.path_join(PAGES[page]+"-"+str(percent)+".png"))==OK,"save")
	check(samples.size()==54*factors.size(),"coverage")
	var out:=FileAccess.open(folder.path_join("result.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":checks,"failures":errors,"samples":samples,"pages":PAGES,"factors":factors,"alpha_compared":pixels,"alpha_changed":bad_alpha,"max_tip_error":tip_error},"\t"))
	out.close()
	print("T15b native ",checks," samples ",samples.size()," pixels ",pixels," alpha ",bad_alpha," worst ",tip_error," failures ",errors)
	quit(0 if errors.is_empty() else 1)

func tick(span: float,low:=false) -> void:
	var steps:=ceili(span/.01667)
	for i in steps:
		view.advance(span/steps,CENTER,low)

func digest(im: Image) -> String:
	var hash_context:=HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	hash_context.update(im.get_data())
	return hash_context.finish().hex_encode()

func sample(sheet: Image,page: int,percent: int,viewport: Vector2i) -> void:
	view.reset()
	view.set_feedback_level("standard")
	view.set_key_feedback(true)
	tick(.35,page==4)
	var hand: int=-1
	var scan: int=-1
	match page:
		1,2,4:
			scan=14 if page==1 else (1 if page==2 else 34)
			view.feed([scan])
			tick(.0561,page==4)
			hand=view.held[scan].hand
		3:
			view.feed_mouse(65)
			tick(.119)
		5:
			view.last_activity=view.clock-304.0
			tick(1.3)
	var stamp: float=view.clock
	var pose: PackedVector2Array=view.contacts.duplicate()
	var body: Transform2D=view.live_body_transform()
	var key_origins: Array=[]
	for key in view.keycaps.values():
		key_origins.append(key.rect)
	var wood: Image
	var wood_raw: PackedByteArray
	for index in 3:
		var id: String=DESKS[index]
		var key: String=str(percent)+"/"+ACTORS[row]+"/"+PAGES[page]+"/"+id
		view.set_desk_theme(id)
		check(view.desk_theme==id and view.clock==stamp and view.contacts==pose and view.live_body_transform()==body,"pose "+key)
		var current: Array=[]
		for cap in view.keycaps.values():
			current.append(cap.rect)
		check(current==key_origins and current.size()>50,"key layout "+key)
		if scan>=0:
			check(hand>=0 and view.held[scan].hand==hand,"hand "+key)
			if hand>=0:
				var dist: float=view.rendered_paw_tip(hand,body).distance_to(view.key_contact(view.key_map[scan],hand))
				tip_error=maxf(tip_error,dist)
				check(dist<1.6,"tip "+key+" "+str(dist))
		view.invalidate()
		await RenderingServer.frame_post_draw
		var im:=panel.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		check(panel.unfocusable and not panel.has_focus() and im.get_size()==viewport,"focus "+key)
		var rect:=im.get_used_rect()
		check(rect.position.x>0 and rect.position.y>0 and rect.end.x<viewport.x and rect.end.y<viewport.y,"bounds "+key)
		if index==0:
			wood=im
			wood_raw=wood.get_data()
		else:
			var raw:=im.get_data()
			var mismatch:=0
			for i in range(3,raw.size(),4):
				if raw[i]!=wood_raw[i]:
					mismatch+=1
			pixels+=raw.size()>>2
			bad_alpha+=mismatch
			check(mismatch==0,"alpha "+key+" "+str(mismatch))
			var top:=Rect2i(0,0,viewport.x,floori(viewport.y*147.0/282.0))
			var floor_y:=ceili(viewport.y*236.0/282.0)
			var ground:=Rect2i(0,floor_y,viewport.x,viewport.y-floor_y)
			check(wood.get_region(top).get_data()==im.get_region(top).get_data(),"head "+key)
			check(wood.get_region(ground).get_data()==im.get_region(ground).get_data(),"ground "+key)
			check(raw!=wood_raw,"finish "+key)
		sheet.blit_rect(im,Rect2i(Vector2i.ZERO,viewport),Vector2i(viewport.x*index,viewport.y*row))
		samples.append({"case":key,"size":str(viewport),"sha256":digest(im)})
