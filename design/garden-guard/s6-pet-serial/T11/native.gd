extends SceneTree
## T11 native visual fixture. No input reader: the only events are synthetic.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const ACTORS := ["claude","fog","deepseek"]
const PAGES := ["pace","coast","private","held","quiet"]
const SIZE := Vector2i(268,282)
const CURSOR := Vector2(135,135)
var view: Control
var row := 0
var folder: String
var pages := []
var checks := 0
var errors := []
var records := []
var before := false
var offset: Vector2i
var original: Dictionary
var reduced := false
var margin := PackedByteArray()

func _initialize() -> void:
	root.unfocusable=true
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks+=1
	if not ok and errors.size() < 20:
		errors.append(why)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--test-user") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var pct:=int(args[1])
	before=args[2]=="before"
	if not before and args[2]!="-":
		original=JSON.parse_string(FileAccess.get_file_as_string(args[2]))
	folder=args[0]
	root.position=Vector2i(-4096,-4096)
	root.borderless=true
	root.min_size=Vector2i.ZERO
	root.transparent=true
	root.transparent_bg=true
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size=SIZE
	root.size=Vector2i(Vector2(SIZE)*(.01*pct))
	Engine.max_fps=60
	await process_frame
	await RenderingServer.frame_post_draw
	view=View.new()
	root.add_child(view)
	var art:=Art.new()
	view.setup(art,true,false,ThemeDB.fallback_font)
	await RenderingServer.frame_post_draw
	offset=Vector2i(root.get_final_transform().origin)
	for name in PAGES:
		pages.append([])
	for i in 3:
		row=i
		check(view.set_actor(art,ACTORS[i]),"set actor")
		await sample()
	for i in PAGES.size():
		var atlas:=Image.create(root.size.x*6,root.size.y*3,false,Image.FORMAT_RGBA8)
		for pack in pages[i]:
			var im:=Image.new()
			check(im.load_png_from_buffer(pack.bytes)==OK,"packet")
			atlas.blit_rect(im,Rect2i(Vector2i.ZERO,im.get_size()),pack.cell*root.size+offset)
		check(pages[i].size()==18,"full sheet")
		check(atlas.save_png(folder.path_join(PAGES[i]+".png"))==OK,"sheet")
		pages[i].clear()
	var result:={"assertions":checks,"failures":errors,"percent":pct,"size":[root.size.x,root.size.y],
		"source_before":before,"records":records,"sheets":PAGES}
	var f:=FileAccess.open(folder.path_join("result.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(result,"\t"))
	f.close()
	print("T11 render ",pct," : ",checks," frames ",records.size()," errors ",errors)
	quit(0 if errors.is_empty() else 1)

func tick(span: float) -> void:
	var count:=maxi(1,ceili(span*60.0))
	for i in count:
		view.advance(span/count,CURSOR,reduced)

func start(precise:=true,low:=false) -> void:
	seed(6101)
	reduced=low
	view.set_key_feedback(precise)
	tick(.2)

func press(side: int) -> void:
	if view.key_feedback:
		var k:=14 if side==0 else 1
		view.feed(PackedInt32Array([k,k|view.RELEASE]))
	else:
		view.feed_rhythm(1)

func sample() -> void:
	start()
	await frame(0,"ready")
	press(0)
	tick(.0561)
	await frame(1,"light")
	tick(.5439)
	for i in 6:
		press(i%2)
		tick(.225)
	press(0)
	tick(.0561)
	await frame(2,"flow-left")
	tick(.1689)
	press(1)
	tick(.0561)
	await frame(3,"flow-right")
	tick(.1689)
	for i in 16:
		press(i%2)
		tick(.075)
	press(0)
	tick(.0561)
	await frame(4,"fast-left")
	tick(.0189)
	press(1)
	tick(.0561)
	await frame(5,"fast-right")
	for i in 6:
		tick([.035,.08,.12,.15,.24,.48][i])
		await frame(6+i,"coast"+str(i))
	start(false)
	for i in 21:
		press(i%2)
		tick(.087)
	for i in 4:
		press(i%2)
		tick(.0561)
		await frame(12+i,"anonymous"+str(i))
		tick(.0309)
	tick(.17)
	view.feed_mouse(1)
	tick(.19)
	for i in 10:
		press(0)
		tick(.12)
	press(0)
	tick(.0561)
	await frame(16,"mouse+anonymous")
	tick(.55)
	view.feed_mouse(2)
	tick(1.25)
	await frame(17,"private relaxed")
	start()
	view.feed(PackedInt32Array([14]))
	for i in 6:
		if i in [1,2,3]:
			for j in 8:
				view.feed(PackedInt32Array([14]))
				tick(.04)
		elif i==4:
			view.feed(PackedInt32Array([14|view.RELEASE]))
			tick(.036)
		else:
			tick(.0561 if i==0 else .52)
		await frame(18+i,"held"+str(i))
	start(false,true)
	await frame(24,"low idle")
	for i in 20:
		press(i%2)
		tick(.08)
	await frame(25,"low fast")
	tick(.8)
	await frame(26,"low release")
	start()
	for i in 17:
		press(i%2)
		tick(.093)
	tick(27.5)
	await frame(27,"sleep")
	press(1)
	tick(.0561)
	await frame(28,"first wake")
	tick(.8)
	await frame(29,"restored")

func frame(slot: int, label: String) -> void:
	view.invalidate()
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	var bounds:=im.get_used_rect()
	var size:=im.get_size()
	var note: String=view.actor_id+":"+label
	check(size+offset==root.size and bounds.position.x>0 and bounds.position.y>0 and bounds.end.x<size.x and bounds.end.y<size.y,"clipping "+note)
	var ratio:=Vector2(size)/Vector2(SIZE)
	var leg:=im.get_region(Rect2i(Vector2i(Vector2(208,199)*ratio),Vector2i(Vector2(14,43)*ratio))).get_data()
	if margin.is_empty():
		margin=leg
	check(margin==leg,"fixed desk "+note)
	var alpha:=im.get_pixelv(Vector2i(Vector2(140,243)*ratio)).a
	check(alpha>.04 and alpha<.5,"shadow "+note)
	var sha:=HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(im.get_data())
	var digest:=sha.finish().hex_encode()
	var body: Transform2D=view.live_body_transform()
	var a: Vector2=view.rendered_paw_tip(0,body)
	var b: Vector2=view.rendered_paw_tip(1,body)
	check(a.x<b.x,"hand order "+note)
	if not view.key_feedback:
		check(view.held.is_empty() and view.held_keycaps.is_empty() and view.bubbles.is_empty() and view.flashes.is_empty(),"anonymous "+note)
	if slot in [1,2,3,4,5,12,13,14,15,16,18,19,20,21]:
		var hand:=1 if slot in [3,5,12,14] else 0
		var tip:=b if hand==1 else a
		check(tip.distance_to(view.contacts[hand])<1.6,"contact "+note)
	if slot==16:
		check(b.distance_to(view.mouse_contact())<1.6,"mouse "+note)
	var rec:={"id":note,"rgba":digest,"clock":snappedf(view.clock,.0001),"a":[a.x,a.y],"b":[b.x,b.y]}
	if not before:
		var c=view.cadence
		rec["phase"]=c.phase
		rec["lean"]=c.lean
		rec["roll"]=c.roll
		rec["crest"]=c.crest.value
		if slot in [2,3]: check(c.phase==2 and c.lean>.15,"flow "+note)
		if slot in [4,5,12,13,14,15,16]: check(c.phase==3 and c.lean>.65,"fast "+note)
		if slot in [0,11,17,21,23,24,25,26,27,29]: check(c.phase==0 and c.lean==0.0 and c.roll==0.0,"idle "+note)
		if not original.is_empty():
			var old: Dictionary=original.records[records.size()]
			check(old.id==note and absf(old.clock-rec.clock)<.00015,"fixture "+note)
			rec["matches_before"]=old.rgba==digest
			if slot in [0,1,11] or slot>=17:
				check(old.rgba==digest,"protected "+note)
			elif slot in [2,3,4,5,12,13,14,15,16]:
				check(old.rgba!=digest,"visible "+note)
	records.append(rec)
	pages[floori(slot/6.0)].append({"cell":Vector2i(slot%6,row),"bytes":im.save_png_to_buffer()})
