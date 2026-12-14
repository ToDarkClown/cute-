extends SceneTree
## Real 1x typing view. All packets local to this test; no native worker.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const S := Vector2i(268,282)
const CENTER := Vector2(135,135)
var failures: Array[String] = []
var assertions := 0
var samples := []
var masks := {}
var scene: Control
var port: SubViewport
var sheet: Image
var overlaps := 0
var pair_samples := 0
var narrowest := 256.0
var active_presses := 0
var taps := 0
var exact_face := 0

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok and failures.size() < 40:
		failures.append(label)

func _initialize() -> void:
	root.unfocusable = true
	run.call_deferred()

func reset(reduced := false) -> void:
	scene.reset()
	for tick in 10:
		scene.advance(.02,CENTER,reduced)

func tick(dt: float) -> void:
	scene.advance(dt,CENTER,scene.reduced_motion)

func press(scan: int) -> void:
	scene.feed(PackedInt32Array([scan]))

func release(scan: int) -> void:
	scene.feed(PackedInt32Array([scan | View.RELEASE]))

func ink(pose: Dictionary, point: Vector2) -> bool:
	var rect: Rect2 = scene.art_layers[pose.layer].rect
	var relative: Vector2 = (point - pose.center).rotated(-pose.angle) / pose.scale
	if not rect.has_point(relative):
		return false
	var img: Image = masks[pose.layer]
	var uv := (relative-rect.position) / rect.size * Vector2(img.get_size())
	return img.get_pixel(int(uv.x),int(uv.y)).a > .45

func verify_pair(label: String) -> Array:
	var poses: Array = scene.cloud_hand_pair(scene.live_body_transform())
	var a: Dictionary = poses[0]
	var b: Dictionary = poses[1]
	pair_samples += 1
	narrowest = minf(narrowest,b.center.x-a.center.x)
	check(a.center.x < b.center.x, label+" no swap")
	for pose in poses:
		check(pose.center.y >= 124 and pose.center.y < 193 and pose.scale.x > .5 and pose.scale.x <= 1.1,label+" bounds")
	if b.center.x-a.center.x < 34 and absf(b.center.y-a.center.y) < 25.0:
		var shared := false
		for x in range(floori(b.center.x)-16,ceili(a.center.x)+17):
			for y in range(floori(a.center.y)-14,ceili(a.center.y)+15):
				var p := Vector2(x+.5,y+.5)
				if ink(a,p) and ink(b,p):
					shared = true
					break
			if shared:
				break
		if shared:
			overlaps += 1
		check(not shared,label+" alpha overlap")
	return poses

func contact(scan: int, poses: Array, label: String) -> void:
	var hand: int = scene.held[scan].hand
	check(hand >= 0,label+" assigned")
	if hand < 0:
		return
	var key: Dictionary = scene.key_map[scan]
	var point: Vector2 = scene.key_contact(key,hand)
	var pose: Dictionary = poses[hand]
	check(pose.tip.distance_to(point)<.05 and is_equal_approx(scene.cap_depth(key.id),View.KEY_TRAVEL),label+" strike/depth")
	check(pose.press>.95 and pose.scale.y<.86,label+" flattened")
	check(ink(pose,point),label+" visible point")

func grab(label: String) -> void:
	var poses := verify_pair(label)
	scene.invalidate()
	await RenderingServer.frame_post_draw
	var im := port.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	var idx := samples.size()
	sheet.blit_rect(im,Rect2i(Vector2i.ZERO,S),Vector2i(idx%5,floori(idx/5.0))*S)
	var caps := {}
	for e in scene.held.values():
		caps[e.id] = scene.cap_depth(e.id)
	samples.append({"name":label,"clock":snappedf(scene.clock,.0001),"reduced":scene.reduced_motion,
		"caps":caps,"hands":poses})

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<3 or not args.has("--test-user") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	root.position = Vector2i(-4096,-4096)
	root.size = S
	Engine.max_fps = 60
	seed(6101)
	port = SubViewport.new()
	port.size=S
	port.transparent_bg=true
	port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	scene=View.new()
	port.add_child(scene)
	sheet=Image.create(5*S.x,4*S.y,false,Image.FORMAT_RGBA8)
	var art:=Art.new()
	scene.setup(art,true,false,ThemeDB.fallback_font,"fog")
	check(scene.actor_id=="fog" and scene.canvas==S,"fog")
	for layer in ["cloud_hand_left","cloud_hand_right","cloud_grip"]:
		masks[layer]=scene.art_layers[layer].texture.get_image()
		check(masks[layer].get_size()==Vector2i(scene.art_layers[layer].rect.size)*3,layer+" scale")
	var ref := Image.load_from_file(args[1])
	ref.convert(Image.FORMAT_RGBA8)
	var times := [.2,.2,.2,3.54,.75,2.25,12.3,27.2,.2,3.54,12.3,27.2]
	for i in 12:
		scene.reset()
		var gaze:=Vector2(8,78) if i in [1,9] else (Vector2(260,78) if i in [2,10] else CENTER)
		var steps:=ceili(times[i]/.05)
		for tick_idx in steps:
			scene.advance(times[i]/steps,gaze,i>=8)
		await RenderingServer.frame_post_draw
		var im:=port.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		var face := Rect2i(55,20,160,98)
		var prior := Rect2i(face.position+Vector2i(i%4,floori(i/4.0))*S,face.size)
		var same := im.get_region(face).get_data()==ref.get_region(prior).get_data()
		check(same,"T03 face slot "+str(i))
		if same:
			exact_face += 1
	for reduced in [false,true]:
		for scan: int in scene.key_map:
			reset(reduced)
			press(scan)
			if not reduced:
				tick(.0559)
				check(scene.cap_depth(scene.key_map[scan].id)==0.0,"in flight "+str(scan))
				tick(.0002)
			else:
				tick(.0001)
			contact(scan,verify_pair("key "+str(scan)),str(scan))
			release(scan)
			tick(.066)
			tick(.06)
			var settled := verify_pair("rest "+str(scan))
			check(settled[0].press==0 and settled[1].press==0,"release "+str(scan))
		for chord in [[35,34],[14,1],[57,34],[9,7],[15,11]]:
			reset(reduced)
			press(chord[0])
			press(chord[1])
			tick(.0561)
			var pair:=verify_pair("chord "+str(chord))
			contact(chord[0],pair,"A "+str(chord))
			contact(chord[1],pair,"B "+str(chord))
		# Tab and A are both on the screen-right side of the mirrored board.
		# There is a single hand there; the second key lights without a fake strike.
		reset(reduced)
		press(15)
		press(30)
		tick(.0561)
		var same_side := verify_pair("same-side chord")
		contact(15,same_side,"tab")
		check(scene.held[30].hand==-1 and scene.held_keycaps.has("a") and scene.cap_depth("a")==0.0, "A lit, no phantom strike")
		for scan in [14,1,35,34,29,57]:
			reset(reduced)
			scene.feed_mouse(1)
			for j in 3:
				tick(.06)
			press(scan)
			tick(.0561)
			var pair:=verify_pair("mouse "+str(scan))
			contact(scan,pair,"mouse "+str(scan))
			check(pair[1].layer=="cloud_grip" and ink(pair[1],scene.mouse_contact()),"grip "+str(scan))
		reset(reduced)
		scene.feed_mouse(1)
		for i in 3:
			tick(.06)
		press(1)
		tick(.0561)
		scene.feed_mouse(2)
		for i in 9:
			tick(.06)
		press(34)
		tick(.0561)
		var handoff:=verify_pair("mouse release + held far key")
		contact(1,handoff,"held far")
		check(scene.held[34].hand==-1,"no sweep back through held far key")
		release(1)
		release(34)
		for n in 10:
			tick(.02)
			verify_pair("held key return")
		for order in [[14,1,35,34,11,30],[14,14,14,14,14,14],[35,34,35,34,35,34],[1,29,1,29,1,29]]:
			reset(reduced)
			for n in 30:
				var scan: int = order[n%order.size()]
				press(scan)
				taps += 1
				if scene.held[scan].hand>=0:
					active_presses+=1
				release(scan)
				for j in 3:
					tick(.01)
					verify_pair("burst "+str(n))
			check(scene.strike_sequence==30 and scene.held.is_empty(),"no stale input")
	reset()
	await grab("idle")
	press(14)
	tick(.028)
	await grab("left 28")
	tick(.0279)
	await grab("left 55.9")
	tick(.0002)
	await grab("left 56.1")
	release(14)
	tick(.0494)
	await grab("rebound 105.5")
	reset()
	press(1)
	tick(.028)
	await grab("right 28")
	tick(.0281)
	await grab("right 56.1")
	reset()
	press(34)
	tick(.0561)
	await grab("center")
	press(35)
	tick(.0561)
	await grab("center chord")
	reset()
	press(14)
	press(1)
	tick(.0561)
	await grab("far chord")
	for scan in [0,14,1,34,29]:
		reset()
		scene.feed_mouse(1)
		for j in 3:
			tick(.06)
		if scan>0:
			press(scan)
			tick(.0561)
		await grab("grip "+str(scan))
	for scan in [0,14,1,34,29]:
		reset(true)
		if scan==29:
			scene.feed_mouse(1)
			tick(.05)
		if scan>0:
			press(scan)
			tick(.001)
		await grab("low "+str(scan))
	var out:=args[0].get_base_dir()
	check(sheet.save_png(out.path_join("hands-1x.png"))==OK,"sheet")
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"scans":scene.key_map.size(),
		"T03_face_exact":exact_face,"pairs":pair_samples,"overlaps":overlaps,"narrowest_centers":narrowest,
		"taps":taps,"physical":active_presses,"shots":samples,"engine":Engine.get_version_info().string,
		"gpu":RenderingServer.get_video_adapter_name()},"\t"))
	f.close()
	print("T04 ",assertions," pairs ",pair_samples," overlaps ",overlaps," failure ",failures)
	quit(0 if failures.is_empty() else 1)
