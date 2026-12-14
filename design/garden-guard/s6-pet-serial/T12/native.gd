extends SceneTree
## T12: capture only our 268x282 typing window. The pointer and inputs are synthetic.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const ACTORS := ["claude","fog","deepseek"]
const CENTER := Vector2(135,135)
const RNG_SEED := 6101
const KEYS := [14,1,34]
const FAST := [14,1,35,34,11,30,14,1,35,34,11,30]
const PAGES := ["idle","settle","wake","mouse","reduced"]
const SIZE := Vector2i(268,282)
var checks := 0
var errors := []
var accepted: Dictionary
var view: Control
var row := 0
var folder: String
var controls := []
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
		await poses()
		await sample()
	for i in PAGES.size():
		check(sheets[i].save_png(folder.path_join(PAGES[i]+".png"))==OK,"save")
	check(controls.size()==96 and samples.size()==90,"coverage")
	var out:=FileAccess.open(folder.path_join("result.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":checks,"failures":errors,"original":controls,"samples":samples,"pages":PAGES},"\t"))
	out.close()
	print("T12 native ",checks," unchanged ",controls.size()," new ",samples.size()," errors ",errors)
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

func shot(slot: int, label: String) -> void:
	var im:=await readback()
	var raw:=digest(im)
	var reference: Dictionary=accepted[view.actor_id][slot]
	check(reference.pose==label and absf(view.clock-reference.clock)<.00015,"time "+label)
	check(raw==reference.rgba256,"RGBA "+label)
	var body: Transform2D=view.live_body_transform()
	for i in 2:
		var tip: Vector2=view.rendered_paw_tip(i,body)
		var old: Array=reference.tips[i]
		check(tip.distance_to(Vector2(old[0],old[1]))<.001,"tip "+label)
	controls.append({"actor":view.actor_id,"pose":label,"rgba":raw})

func tick(span: float,low:=false) -> void:
	var steps:=maxi(1,ceili(span/(.085 if span>4.0 else .01667)))
	for i in steps:
		view.advance(span/steps,CENTER,low)

func frame(slot: int, label: String) -> String:
	var im:=await readback()
	var raw:=digest(im)
	var stage: int=view.idle_stage()
	var col:=slot%6
	var page:=floori(slot/6.0)
	sheets[page].blit_rect(im,Rect2i(Vector2i.ZERO,SIZE),Vector2i(col*268,row*282))
	var entry:={"id":str(view.actor_id)+":"+label,"rgba":raw,"stage":stage,"clock":snappedf(view.clock,.0001),
		"age":view.quiet_time(),"lift":view.idle_lift,"nod":view.idle_nod,"asleep":view.sleep_mix,
		"fog":view.cloud_fold,"chicken":view.chicken_nap,"visible":str(im.get_used_rect())}
	samples.append(entry)
	if slot<6:
		check(stage==slot,"display phase")
	if slot in [5,11,12]:
		check(view.sleep_mix==1.0 and (row!=1 or view.cloud_fold>.99) and (row!=2 or view.chicken_nap>.99),"fully asleep")
	if slot in [14,23]:
		var hand:=1 if slot==14 else 0
		var tip: Vector2=view.rendered_paw_tip(hand,view.live_body_transform())
		var goal: Vector2=view.key_contact(view.key_map[34],1) if slot==14 else view.rhythm_targets[0]
		check(view.contacts[hand].distance_to(goal)<.01,"logical wake")
		check(tip.distance_to(goal)<1.60,"visible wake "+label+" "+str(tip.distance_to(goal)))
	if slot in [18,19,20,21,22]:
		var grip: Vector2=view.rendered_paw_tip(1,view.live_body_transform())
		check(grip.distance_to(view.mouse_contact())<1.60,"grip "+label+" "+str(grip.distance_to(view.mouse_contact())))
	if slot in [20,21]:
		check(view.wheel_until>view.clock,"wheel")
	return raw

func asleep() -> void:
	view.reset()
	view.last_activity=-297.0
	tick(4.0)

func sample() -> void:
	view.reset()
	var ages:=[1.15,12.0,32.0,95.0,184.85,301.5]
	for i in ages.size():
		tick(ages[i]-view.clock)
		await frame(i,"phase"+str(i))
	view.reset()
	view.last_activity=-297.0
	var land:=[298.0,299.55,299.99,300.13,300.4,301.0]
	for i in land.size():
		tick(land[i]-view.quiet_time())
		await frame(i+6,"settle"+str(i))
	await frame(12,"sleep")
	down(34)
	step(.028)
	await frame(13,"press28")
	step(.0281)
	await frame(14,"contact56")
	step(.0348)
	await frame(15,"hold91")
	up(34)
	step(.0292)
	await frame(16,"rebound120")
	tick(.32)
	await frame(17,"awake")
	for i in 4:
		asleep()
		view.feed_mouse([1,4,64,128][i])
		tick(.198)
		await frame(18+i,"pointer"+str(i))
	asleep()
	view.feed_mouse(1)
	down(14)
	tick(.198)
	await frame(22,"mixed")
	view.set_key_feedback(false)
	asleep()
	view.feed_rhythm(1)
	step(.0561)
	await frame(23,"anonymous")
	check(view.held.is_empty() and view.bubbles.is_empty(),"no identity")
	view.reset()
	tick(.1,true)
	var still:=await frame(24,"static")
	for i in 3:
		tick([30.0,184.85,301.0][i]-view.clock,true)
		var held:=await frame(25+i,"static"+str(i))
		check(held==still and view.sleep_mix==0.0,"stable reduced")
	view.feed_rhythm(1)
	tick(.012,true)
	await frame(28,"static beat")
	tick(.45,true)
	var reset_frame:=await frame(29,"static back")
	check(reset_frame==still,"still restored")

# The original T01 prefix is checked verbatim by proof.py. Only its old
# four timed sleep slots are retired; the other 32 per actor stay exact.
func start() -> void:
	seed(RNG_SEED)
	view.reset()
	for i in 10:
		step(.02)

func step(dt: float) -> void:
	view.advance(dt, CENTER, false)

func down(scan: int) -> void:
	view.feed(PackedInt32Array([scan]))

func up(scan: int) -> void:
	view.feed(PackedInt32Array([scan | View.RELEASE]))

func poses() -> void:
	start()
	await shot(0, "idle")
	for i in 45:
		step(.08)
	await shot(1, "blink-3.80")
	if row == 0:
		check(view.head_sprite.texture == view.art_layers.blink.texture, "cat blink")
	for i in 3:
		start()
		var scan: int = KEYS[i]
		down(scan)
		var hand: int = view.held[scan].hand
		var key: Dictionary = view.key_map[scan]
		check(hand == (0 if i == 0 else 1), "hand " + str(scan))
		step(.028)
		if i < 2:
			await shot(12 + 6 * i, key.id + "-028")
		step(.0279)
		check(view.contacts[hand] != view.key_contact(key, hand), "before contact " + key.id)
		if i < 2:
			await shot(13 + 6 * i, key.id + "-055.9")
		step(.0002)
		check(view.contacts[hand] == view.key_contact(key, hand), "contact " + key.id)
		await shot(2 + i, key.id + "-hit")
		if i < 2:
			await shot(14 + 6 * i, key.id + "-056.1")
		step(.0348)
		check(view.contacts[hand] == view.key_contact(key, hand), "hold " + key.id)
		if i < 2:
			await shot(15 + 6 * i, key.id + "-090.9")
		up(scan)
		step(.0146)
		check(not view.strikes[hand].is_empty() and view.contacts[hand] != view.key_contact(key, hand), "rebound " + key.id)
		if i < 2:
			await shot(16 + 6 * i, key.id + "-105.5")
		step(.0146)
		check(view.strikes[hand].is_empty() and view.contacts[hand] == view.rest_hands[hand], "rest " + key.id)
		if i < 2:
			await shot(17 + 6 * i, key.id + "-120.1")
	start()
	view.feed_mouse(1)
	for i in 3:
		step(.06)
	check(view.mouse_mix == 1.0 and view.mouse_buttons == 1, "mouse settled")
	await shot(5, "mouse-held")
	down(35)
	step(.0561)
	check(view.held[35].hand == 0 and view.mouse_engaged(), "keyboard + mouse")
	await shot(6, "mouse-and-h")
	up(35)
	view.feed_mouse(2)
	start()
	for i in FAST.size():
		down(FAST[i])
		up(FAST[i])
		step(.03)
		await shot(24 + i, "burst-%02d" % (i + 1))
		if i == 5:
			await shot(7, "fast")
	check(view.strike_sequence == FAST.size() and view.held.is_empty(), "complete burst")
