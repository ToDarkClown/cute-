extends SceneTree
## T10. Native Window KEEP / Canvas Items, real typing view; no native input worker.
const View = preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art = preload("res://scripts/garden_guard/art_library.gd")
const ACTORS := ["claude", "fog", "deepseek"]
const CENTER := Vector2(135, 135)
const SIZE := Vector2i(268, 282)
const CROP := Rect2i(35, 5, 198, 247)
const NAMES := ["pose", "state", "left", "right", "burst-a", "burst-b"]
const KEYS := [14, 1, 34] # mirrored keyboard, screen left to right then center
const FAST := [14, 1, 35, 34, 11, 30, 14, 1, 35, 34, 11, 30]
const RNG_SEED := 6101
const EXTRA := ["held", "same", "reduced", "pointer"]
var view: Control
var row := 0
var checks := 0
var failures: Array[String]=[]
var frames := {}
var snapshots := []
var folder: String
var factor := 1.0
var tex: Vector2i
var offset: Vector2i
var ratio: Vector2
var expected: Dictionary
var metrics := {"reads":0,"pixel_checks":0,"traces":0,"tip_worst":0.0,"shoulder_worst":0.0,
	"overlap_checks":0,"min_gap":500.0,"leg_slices":0,"shadow_hits":0}
var margin_strip: PackedByteArray
var old_poses := {}
var revisit := []
var diagnostics := []

func _initialize() -> void:
	root.unfocusable=true
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok and failures.size()<200:
		failures.append(label)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<4 or not args.has("--test-user") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	folder=args[0].get_base_dir()
	factor=float(args[1])*.01
	expected=JSON.parse_string(FileAccess.get_file_as_string(args[2]))
	root.position=Vector2i(-4096,-4096)
	root.borderless=true
	root.min_size=Vector2i.ZERO
	root.transparent=true
	root.transparent_bg=true
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size=SIZE
	root.size=Vector2i(Vector2(SIZE)*factor)
	Engine.max_fps=60
	await process_frame
	await RenderingServer.frame_post_draw
	view=View.new()
	root.add_child(view)
	var art:=Art.new()
	view.setup(art,true,false,ThemeDB.fallback_font)
	await RenderingServer.frame_post_draw
	# ViewportTexture.get_size() applies the viewport scale again on this backend.
	# Only the readback image and final transform describe actual device pixels.
	tex=root.get_texture().get_image().get_size()
	offset=Vector2i(root.get_final_transform().origin)
	ratio=Vector2(tex)/Vector2(SIZE)
	check(root.size==Vector2i(Vector2(SIZE)*factor),"physical size")
	check(tex+offset==root.size and offset.y==0 and offset.x in [0,1],"KEEP content")
	check(root.content_scale_size==SIZE and view.canvas==SIZE,"logical size")
	check(view.key_feedback and view.key_map.size()==64,"feedback scans")
	for page in NAMES+EXTRA:
		snapshots.append([])
	for index in ACTORS.size():
		row=index
		var id: String=ACTORS[index]
		check(view.set_actor(art,id) and view.actor_id==id,"switch "+id)
		check(not view.mouse_engaged() and view.held.is_empty() and view.bubbles.is_empty() and view.strikes==[{},{}],"no inherited state")
		frames[id]=[]
		frames[id].resize(60)
		await poses()
		await extra()
		check(frames[id].size()==60,"pose count "+id)
	# Deliberately switch away from a held key with active pointer feedback.
	for id in ["claude","deepseek","fog","claude"]:
		view.feed_mouse(1)
		down(35)
		step(.055)
		check(view.set_actor(art,id) and not view.mouse_engaged() and view.held.is_empty() and view.mouse_mix==0.0 and view.sleep_mix==0.0 and view.bubbles.is_empty(),"clean handoff "+id)
		start()
		var fresh:=await readback()
		var raw:=hash_image(fresh)
		var next:=await readback() # same pose and clock; keep both, never skip a bad first draw
		var second:=hash_image(next)
		check(raw==old_poses[id],"revisit "+id)
		check(second==raw,"stable revisit "+id)
		var key: String="return-"+str(revisit.size())+"-"+id
		fresh.save_png(folder.path_join(key+"-first.png"))
		next.save_png(folder.path_join(key+"-second.png"))
		revisit.append({"actor":id,"expected":old_poses[id],"first":raw,"second":second})
	check(metrics.traces==108 and metrics.pixel_checks==(108 if is_equal_approx(factor,1) else 0),"reference coverage")
	for i in snapshots.size():
		var atlas:=Image.create(root.size.x*6,root.size.y*3,false,Image.FORMAT_RGBA8)
		for item in snapshots[i]:
			var im:=Image.new()
			check(im.load_png_from_buffer(item.bytes)==OK and im.get_size()==tex,"native frame packet")
			atlas.blit_rect(im,Rect2i(Vector2i.ZERO,tex),item.cell*root.size+offset)
		check(snapshots[i].size()==18,"page coverage")
		check(atlas.save_png(folder.path_join((NAMES+EXTRA)[i]+".png"))==OK,"save page")
		snapshots[i].clear()
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":checks,"failures":failures,"engine":Engine.get_version_info().string,
		"adapter":RenderingServer.get_video_adapter_name(),"seed":RNG_SEED,"factor":factor,"logical":xy(SIZE),
		"physical":xy(root.size),"image":xy(tex),"offset":xy(offset),"metrics":metrics,"frames":frames,
		"diagnostics":diagnostics,"sheets":NAMES+EXTRA,"revisit":revisit},"\t"))
	file.close()
	print("T10 ",factor," ",checks," ",metrics," errors ",failures.slice(0,8))
	quit(0 if failures.is_empty() else 1)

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
	start()
	for i in 270:
		step(.09)
	check(view.sleep_mix == 0, "drowsy")
	await shot(8, "drowsy")
	for i in 30:
		step(.09)
	check(view.sleep_mix == 1, "sleep")
	await shot(9, "sleep")
	down(34)
	step(.0561)
	check(view.sleep_mix > 0 and view.sleep_mix < 1, "wake blend")
	await shot(10, "waking")
	up(34)
	step(.06)
	step(.06)
	check(view.sleep_mix == 0, "awake")
	await shot(11, "awake")

func xy(p: Vector2) -> Array:
	return [snappedf(p.x, .0001), snappedf(p.y, .0001)]

func extra() -> void:
	start()
	down(56)
	step(.0561)
	await shot(36,"near")
	up(56)
	step(.075)
	down(14)
	for i in 12:
		step(.08)
	check(view.held.size()==1,"sustained hold")
	await shot(37,"hold960")
	up(14)
	step(.06)
	await shot(38,"released")
	start()
	down(14)
	down(1)
	step(.0561)
	check(view.held[14].hand==0 and view.held[1].hand==1,"both sides")
	await shot(39,"pair")
	for i in 2:
		start()
		view.feed_mouse(64 if i==0 else 128)
		for tick in 3:
			step(.06)
		check(view.wheel_until>view.clock and view.wheel_direction==(1.0 if i==0 else -1.0),"wheel")
		await shot(40+i,"up" if i==0 else "down")
	start()
	for i in 6:
		var scan: int=[14,11,35,14,11,35][i]
		down(scan)
		up(scan)
		step(.036)
		await shot(42+i,"same-"+str(i))
	check(view.strike_sequence==6 and view.held.is_empty() and view.bubbles.size()<=4,"same-side taps")
	view.reset()
	view.advance(.02,CENTER,true)
	await shot(48,"low")
	for i in 304:
		view.advance(.09,CENTER,true)
	await shot(49,"low-quiet")
	check(view.sleep_mix==0.0 and view.look==Vector2.ZERO,"low stable")
	down(14)
	view.advance(.001,CENTER,true)
	await shot(50,"low-hit")
	up(14)
	view.advance(.08,CENTER,true)
	view.advance(.08,CENTER,true)
	view.feed_mouse(1)
	view.advance(.001,CENTER,true)
	await shot(51,"low-grip")
	down(35)
	view.advance(.001,CENTER,true)
	await shot(52,"low-combo")
	view.feed_mouse(2)
	up(35)
	view.advance(.08,CENTER,true)
	view.advance(.08,CENTER,true)
	await shot(53,"low-release")
	for i in 2:
		view.reset()
		for tick in 8:
			view.advance(.045,Vector2(12 if i==0 else 256,77),false)
		await shot(54+i,"gaze-"+str(i))
	start()
	var blink := 3.54 if row==1 else 3.80
	for i in 50:
		step((blink-.20)/50)
	await shot(56,"eyes")
	start()
	view.advance(.04,Vector2(172,113),false)
	await shot(57,"pointer")
	start()
	view.feed_mouse(4)
	for i in 3:
		step(.06)
	await shot(58,"right-mouse")
	start()
	await shot(59,"back")
	var result: Array=frames[view.actor_id]
	check(result[59].rgba256==old_poses[view.actor_id],"return idle")
	check(result[48].rgba256==result[49].rgba256,"low still "+view.actor_id)
	check(result[54].rgba256!=result[55].rgba256 and result[56].rgba256!=result[0].rgba256,"gaze and blink")
	check(result[40].rgba256!=result[41].rgba256,"wheel opposite feedback")
	check(result[8].rgba256!=result[9].rgba256 and result[9].rgba256!=result[10].rgba256,"sleep and wake")

func readback() -> Image:
	view.invalidate()
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	metrics.reads+=1
	return im

func hash_image(im: Image) -> String:
	var sha:=HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(im.get_data())
	return sha.finish().hex_encode()

func near_change(im: Image, other: Image, pt: Vector2) -> float:
	var q:=pt*ratio
	var best:=100.0
	var radius:=ceili(11.0*factor)
	for y in range(int(q.y)-radius,int(q.y)+radius+1):
		for x in range(int(q.x)-radius,int(q.x)+radius+1):
			if im.get_pixel(x,y)!=other.get_pixel(x,y):
				best=minf(best,q.distance_to(Vector2(x+.5,y+.5)))
	return best

# Differential proof at the same clock: suppress the relevant image only
# in this in-memory test instance, measure the closest painted pixel, restore.
func tip_pixels(im: Image, hand: int, label: String, tip: Vector2, origin: Vector2) -> void:
	var layer: Dictionary={}
	var original: Texture2D
	if row==0:
		view.front_layer.hide()
	else:
		var body: Transform2D=view.live_body_transform()
		var pose: Dictionary=view.cloud_hand_pair(body)[hand] if row==1 else view.chicken_wing_pose(hand,body)
		layer=view.art_layers[pose.layer]
		original=layer.texture
		layer.texture=ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	var muted:=await readback()
	if row==0:
		view.front_layer.show()
	else:
		layer.texture=original
	view.invalidate()
	var near_tip:=near_change(im,muted,tip)
	var near_root:=-1.0 if row==1 else near_change(im,muted,origin)
	var note: String=view.actor_id+" "+label+" hand "+str(hand)
	check(near_tip<1.75,note+" pixel "+str(near_tip))
	if row!=1:
		check(near_root<3.5*factor+1.0,note+" shoulder "+str(near_root))
	metrics.tip_worst=maxf(metrics.tip_worst,near_tip)
	metrics.shoulder_worst=maxf(metrics.shoulder_worst,near_root)
	diagnostics.append({"name":note,"near_tip":near_tip,"near_attached_shoulder":near_root})

func shot(slot: int,label: String) -> void:
	var im:=await readback()
	var note: String=view.actor_id+" "+label
	var bounds:=im.get_used_rect()
	check(im.get_size()==tex and bounds.position.x>0 and bounds.position.y>0 and bounds.end.x<tex.x and bounds.end.y<tex.y,note+" clipping")
	check(im.get_pixel(0,0).a==0.0 and im.get_pixelv(Vector2i(Vector2(64,177)*ratio)).a>.96,note+" desk")
	var zone:=Rect2i(Vector2i(Vector2(60,199)*ratio),Vector2i(Vector2(160,43)*ratio))
	# The cat's moving tail reaches into the inside edge of the left
	# leg. Test its outside edge and the whole unobstructed right leg.
	var leg1:=im.get_region(Rect2i(zone.position,Vector2i(maxi(1,int(6*ratio.x)),maxi(1,int(13*ratio.y))))).get_data()
	var leg2:=im.get_region(Rect2i(Vector2i(208*ratio.x,zone.position.y),Vector2i(maxi(1,int(14*ratio.x)),zone.size.y))).get_data()
	leg1.append_array(leg2)
	if margin_strip.is_empty():
		margin_strip=leg1
	check(leg1==margin_strip,note+" fixed desk legs")
	metrics.leg_slices+=1
	var shadow:=im.get_pixelv(Vector2i(Vector2(140,243)*ratio)).a
	if shadow>.04 and shadow<.5:
		metrics.shadow_hits+=1
	check(shadow>.04 and shadow<.5,note+" shadow "+str(shadow))
	var checksum:=hash_image(im)
	if slot==0: old_poses[view.actor_id]=checksum
	var body: Transform2D=view.live_body_transform()
	var hands: Array=[]
	var shoulder: Array=[]
	for hand in 2:
		var tip: Vector2=view.rendered_paw_tip(hand,body)
		var anchor: Vector2=body*view.shoulders[hand]
		if row==2:
			anchor=view.chicken_wing_pose(hand,body).root
		hands.append(tip)
		shoulder.append(anchor)
		check(Rect2(Vector2.ZERO,Vector2(SIZE)).has_point(tip),note+" in bounds")
	if slot in [2,3,4,5,6,36,37,39,40,41,50,51,52,58]:
		var selected: Array=[]
		if slot in [6,39,52]:
			selected=[0,1]
		elif slot in [2,37,50]:
			selected=[0]
		else:
			selected=[1]
		for hand: int in selected:
			check(hands[hand].distance_to(view.contacts[hand])<1.6,note+" tip vs input "+str(hand))
			await tip_pixels(im,hand,label,hands[hand],shoulder[hand])
		var gap: float=hands[1].x-hands[0].x
		metrics.min_gap=minf(metrics.min_gap,gap)
		metrics.overlap_checks+=1
		check(gap>0,note+" wrist order")
	if slot<36:
		var expected_slot: Dictionary=expected[view.actor_id][slot]
		check(expected_slot.pose==label and absf(expected_slot.clock-view.clock)<.00015,note+" timing")
		for hand in 2:
			var prev: Array=expected_slot.tips[hand]
			check(hands[hand].distance_to(Vector2(prev[0],prev[1]))<.001,note+" trace")
		metrics.traces+=1
		if is_equal_approx(factor,1.0):
			metrics.pixel_checks+=1
			check(checksum==expected_slot.rgba256,note+" 1x RGBA")
	var page:=floori(slot/6.0)
	snapshots[page].append({"cell":Vector2i(slot%6,row),"bytes":im.save_png_to_buffer()})
	frames[view.actor_id][slot]={"pose":label,"clock":snappedf(view.clock,.0001),"rgba256":checksum,
		"tips":[xy(hands[0]),xy(hands[1])],"roots":[xy(shoulder[0]),xy(shoulder[1])] if row!=1 else [],
		"bounds":[bounds.position.x,bounds.position.y,bounds.end.x,bounds.end.y],"shadow":shadow}
