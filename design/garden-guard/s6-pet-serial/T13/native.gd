extends SceneTree
## T13: capture only our 268x282 typing window. The pointer and inputs are synthetic.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const ACTORS := ["claude","fog","deepseek"]
const CENTER := Vector2(135,135)
const PAGES := ["enter","puzzle","save","wake","privacy"]
const SIZE := Vector2i(268,282)
var checks := 0
var errors := []
var accepted: Array
var baseline := false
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
	baseline=args.has("--baseline")
	if not baseline:
		accepted=JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	root.position=Vector2i(-4096,-4096)
	root.borderless=true
	root.min_size=Vector2i.ZERO
	root.transparent=true
	root.transparent_bg=true
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size=SIZE
	root.size=SIZE
	Engine.max_fps=60
	await process_frame
	await RenderingServer.frame_post_draw
	view=View.new()
	root.add_child(view)
	var art:=Art.new()
	view.setup(art,true,false,ThemeDB.fallback_font)
	for name in PAGES:
		sheets.append(Image.create(268*6,282*3,false,Image.FORMAT_RGBA8))
	for i in 3:
		row=i
		view.set_key_feedback(true)
		check(view.set_actor(art,ACTORS[i]),"actor")
		await sample()
	for i in PAGES.size():
		check(sheets[i].save_png(folder.path_join(PAGES[i]+".png"))==OK,"save")
	check(samples.size()==90,"coverage")
	var out:=FileAccess.open(folder.path_join("result.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":checks,"failures":errors,"samples":samples,"pages":PAGES},"\t"))
	out.close()
	print("T13 native ",checks," new ",samples.size()," errors ",errors)
	quit(0 if errors.is_empty() else 1)

func readback() -> Image:
	view.invalidate()
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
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

func pose(index: int, col: int, marked: bool) -> void:
	var im:=await readback()
	sheets[index].blit_rect(im,Rect2i(Vector2i.ZERO,SIZE),Vector2i(col*268,row*282))
	var top:=digest(im.get_region(Rect2i(0,0,268,123)))
	var cap:=digest(im.get_region(Rect2i(71,156,116,34)))
	var body: Transform2D=view.live_body_transform()
	var points:=[]
	for hand in 2:
		var at: Vector2=view.rendered_paw_tip(hand,body)
		points.append([at.x,at.y])
	view.bubble_layer.hide()
	var bare:=await readback()
	view.bubble_layer.show()
	var board:=digest(bare.get_region(Rect2i(0,156,268,126)))
	var item:={"id":str(view.actor_id)+":"+PAGES[index]+":"+str(col),"rgba":digest(im),"top":top,"table":board,"tips":points}
	if not baseline:
		var old: Dictionary=accepted[samples.size()]
		check(item.id==old.id and old.table==board,"same keyboard and paws "+item.id)
		for hand in 2:
			check(Vector2(points[hand][0],points[hand][1]).distance_to(Vector2(old.tips[hand][0],old.tips[hand][1]))<.001,"paw unchanged")
		if marked:
			check(cap==digest(bare.get_region(Rect2i(71,156,116,34))),"label clears keys "+item.id)
			if col==2 or col==3:
				check(top!=old.top,"readable gesture "+item.id)
		else:
			check(old.rgba==item.rgba,"rest or privacy "+item.id)
	samples.append(item)

func tick(span: float,low:=false) -> void:
	if span>0:
		var count:=ceili(span/.01667)
		for i in count:
			view.advance(span/count,CENTER,low)

func press(scan: int) -> void:
	view.feed(PackedInt32Array([scan]))

func release(scan: int) -> void:
	view.feed(PackedInt32Array([scan | View.RELEASE]))

func sample() -> void:
	var timings:=[
		[.026,.0561,.082,.146,.19,.45],
		[.0561,.096,.172,.274,.39,.64],
		[.0561,.098,.163,.204,.301,.53],
		[.04,.0561,.082,.146,.191,.51]]
	for index in 4:
		view.set_key_feedback(true)
		tick(.35)
		var code:=28
		if index==1:
			code=14
			for i in 2:
				press(code)
				tick(.064)
				release(code)
				tick(.071)
		if index==2:
			code=31
			press(157 if row==1 else 29)
			tick(.052)
		if index==3:
			view.last_activity=-297.0
			tick(4.0)
			check(view.sleep_mix==1.0,"sleep before first press")
		var start: float=view.clock
		press(code)
		for col in 6:
			tick(timings[index][col]-(view.clock-start))
			await pose(index,col,col!=5)
			if col==1:
				release(code)
				if index==2:
					release(157 if row==1 else 29)
	view.set_key_feedback(false)
	tick(.35)
	view.feed_rhythm(1)
	tick(.0561)
	await pose(4,0,false)
	# Direct calls are ignored when exact feedback is off.
	view.feed(PackedInt32Array([29,31,28,14,14|View.RELEASE,14]))
	tick(.145)
	await pose(4,1,false)
	tick(.35)
	await pose(4,2,false)
	view.set_key_feedback(true)
	tick(.35,true)
	press(28)
	tick(.0561,true)
	await pose(4,3,false)
	release(28)
	press(29)
	press(31)
	tick(.16,true)
	await pose(4,4,false)
	release(31)
	release(29)
	tick(.45,true)
	await pose(4,5,false)
