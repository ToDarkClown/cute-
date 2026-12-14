extends SceneTree
## T14: capture only our 268x282 typing window. The pointer and inputs are synthetic.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const ACTORS := ["claude","fog","deepseek"]
const CENTER := Vector2(135,81)
const PAGES := ["tap","stretch","interrupt"]
const SIZE := Vector2i(268,282)
var checks := 0
var errors := []
var grids := []
var margins := []
var handle: Control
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
	for xy in JSON.parse_string(FileAccess.get_file_as_string(get_script().resource_path.get_base_dir().path_join("outline.json"))):
		outline.append(Vector2(xy[0],xy[1]))
	panel.mouse_passthrough_polygon=outline
	handle=Control.new()
	handle.position=Vector2(12,10)
	handle.size=Vector2(244,228)
	handle.mouse_filter=Control.MOUSE_FILTER_STOP
	panel.add_child(handle)
	handle.gui_input.connect(func(ev):view.head_pointer(ev,handle.position,1.0))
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
		if row==2:
			for pointer in [CENTER,Vector2(10,25),Vector2(254,115)]:
				view.reset()
				for warmup in 20:
					view.advance(.02,pointer,false)
				click()
				check(view.tap_started>=0,"tilted head hit")
				var top:=282
				for frame_index in 39:
					view.advance(.02,pointer,false)
					var im:=await readback()
					top=mini(top,im.get_used_rect().position.y)
					check(not panel.has_focus() and im.get_used_rect().position.y>=10,"crest limit "+str(frame_index))
				margins.append(top)
	for i in PAGES.size():
		check(sheets[i].save_png(folder.path_join(PAGES[i]+".png"))==OK,"save")
	check(samples.size()==54,"coverage")
	var out:=FileAccess.open(folder.path_join("result.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":checks,"failures":errors,"samples":samples,"pages":PAGES,"grids":grids,"margins":margins},"\t"))
	out.close()
	print("T14 native ",checks," new ",samples.size()," errors ",errors)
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

func inject(at: Vector2, down: bool) -> void:
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.position=at
	ev.global_position=at
	ev.pressed=down
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	panel.push_input(ev,true)

func click(at:=CENTER) -> void:
	inject(at,true)
	inject(at,false)

func tick(span: float,low:=false) -> void:
	if span>0:
		var count:=ceili(span/.01667)
		for i in count:
			view.advance(span/count,CENTER,low)

func silhouette(im: Image) -> void:
	# Only the head lives in this band. Skip antialiased boundary samples.
	var opaque:=0
	var clear:=0
	for x in range(68,205,7):
		for y in range(18,88,7):
			var low:=1.0
			var high:=0.0
			for i in range(x-1,x+2):
				for j in range(y-1,y+2):
					low=minf(low,im.get_pixel(i,j).a)
					high=maxf(high,im.get_pixel(i,j).a)
			if low>.97 or high<.02:
				var hit: bool=view.head_at(Vector2(x+.5,y+.5))
				if low>.97:
					opaque+=1
					check(hit,"missed opaque head "+str(Vector2i(x,y)))
				else:
					clear+=1
					check(not hit,"transparent false positive "+str(Vector2i(x,y)))
	check(opaque>15 and clear>30,"head band")
	grids.append({"actor":view.actor_id,"solid":opaque,"clear":clear})

func shot(page: int,col: int) -> void:
	var im:=await readback()
	var body: Transform2D=view.live_body_transform()
	var tips:=[view.rendered_paw_tip(0,body),view.rendered_paw_tip(1,body)]
	sheets[page].blit_rect(im,Rect2i(Vector2i.ZERO,SIZE),Vector2i(col*268,row*282))
	var raw:=digest(im)
	check(not panel.has_focus(),"no focus throughout")
	check(im.get_used_rect().position.y>=10,"top margin "+str(page)+":"+str(col))
	var packet:={"top":im.get_used_rect().position.y,"actor":view.actor_id,"page":PAGES[page],"column":col,"rgba":raw,"tap":view.tap_amount(),"stretch":view.stretch_amount()}
	if page==0 and col in [0,2]:
		silhouette(im)
	# Same-frame visual control: remove only the tap or stretch channel,
	# preserving cursor, breathing, springs, key state and exact clock.
	var old_start: float=view.tap_started
	var old_activity: float=view.last_activity
	view.tap_started=-1
	if page==1:
		view.last_activity-=5.0
	var plain:=await readback()
	view.tap_started=old_start
	view.last_activity=old_activity
	check(digest(im.get_region(Rect2i(0,156,268,126)))==digest(plain.get_region(Rect2i(0,156,268,126))),"desk unchanged")
	var b: Transform2D=view.live_body_transform()
	for hand in 2:
		check(view.rendered_paw_tip(hand,b)==tips[hand],"paw fixed")
	var expected: bool=page in [0,1] and col in [1,2,3,4] or page==2 and col==0
	if expected:
		check(raw!=digest(plain),"gesture visible "+str(page)+":"+str(col))
	else:
		check(raw==digest(plain),"plain frame "+str(page)+":"+str(col))
	packet["control"]=digest(plain)
	samples.append(packet)

func sample() -> void:
	view.reset()
	tick(.35)
	await shot(0,0)
	click(Vector2(135,173))
	check(view.tap_started<0,"keyboard not head")
	click(Vector2(87,22))
	check(view.tap_started<0,"transparent point")
	click()
	check(view.tap_started>=0,"real handle route")
	var start: float=view.clock
	for i in 5:
		tick([.12,.25,.405,.56,.84][i]-(view.clock-start))
		await shot(0,i+1)
	view.reset()
	view.last_activity=-View.STRETCH_AFTER+.09
	for i in 6:
		tick([.03,.35,.52,.68,.92,1.36][i]-view.clock)
		await shot(1,i)
	view.reset()
	tick(.36)
	click()
	tick(.12)
	await shot(2,0)
	view.feed(PackedInt32Array([14,14|View.RELEASE]))
	tick(.0561)
	check(view.tap_started<0 and view.contacts[0].y>155,"first key")
	await shot(2,1)
	tick(.4)
	click()
	tick(.11)
	view.feed_mouse(1)
	tick(.19)
	check(view.tap_started<0 and view.mouse_mix>.9,"mouse interrupt")
	await shot(2,2)
	view.set_key_feedback(false)
	tick(.36)
	click()
	tick(.11)
	view.feed_rhythm(1)
	tick(.0561)
	check(view.tap_started<0 and view.contacts[0].y>155,"anonymous interrupt")
	await shot(2,3)
	view.reset()
	tick(.45,true)
	click()
	tick(.15,true)
	check(view.tap_started<0,"no motion")
	await shot(2,4)
	tick(.6,true)
	await shot(2,5)
