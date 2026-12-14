extends SceneTree
## Actual S5 typing layers and synthesized packets only. No native input worker.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const S := Vector2i(268,282)
const CENTER := Vector2(151,77)
var failures: Array[String] = []
var assertions := 0
var masks := {}
var scene: Control
var port: SubViewport
var atlas: Image
var shots := []
var metrics := {"pairs":0, "overlaps":0, "max_overlap":0, "contacts":0, "max_miss":0.0,
	"max_shoulder_step_60Hz":0.0, "projection_min":2.0, "projection_max":0.0,
	"real_tip_pixels":0, "keycaps_only_with_mouse":0}
var layers := {}

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok and failures.size()<48:
		failures.append(label)

func _initialize() -> void:
	root.unfocusable=true
	run.call_deferred()

func reset(reduced := false) -> void:
	scene.reset()
	for tick_index in 4:
		scene.advance(.05,CENTER,reduced)

func tick(dt: float) -> void:
	scene.advance(dt,CENTER,scene.reduced_motion)

func press(scan: int) -> void:
	scene.feed(PackedInt32Array([scan]))

func release(scan: int) -> void:
	scene.feed(PackedInt32Array([scan|View.RELEASE]))

func alpha_at(layer: String, pos: Vector2) -> float:
	var rect: Rect2 = scene.art_layers[layer].rect
	if not rect.has_point(pos):
		return 0.0
	var pixel := Vector2i((pos-rect.position)*3.0)
	return masks[layer].get_pixelv(pixel).a

func verify_pair(label: String) -> Array:
	var body: Transform2D = scene.live_body_transform()
	var pair: Array = [scene.chicken_wing_pose(0,body),scene.chicken_wing_pose(1,body)]
	metrics.pairs += 1
	for hand in 2:
		var p: Dictionary = pair[hand]
		var local := body.affine_inverse() * Vector2(p.root)
		check(local.distance_to(Vector2(102+64*hand,133))<.01,label+" shoulder locked")
		check(alpha_at(p.layer,Vector2.ZERO)>.95 and alpha_at("body",local)>.95,label+" painted at root")
		check(alpha_at(p.layer,p.marker)>.8,label+" tip ink "+str(p.marker))
		check(p.projection>=.73 and p.projection<=1.31,label+" span")
		metrics.projection_min=minf(metrics.projection_min,p.projection)
		metrics.projection_max=maxf(metrics.projection_max,p.projection)
	check(pair[0].tip.x < pair[1].tip.x,label+" side order")
	if pair[1].tip.x-pair[0].tip.x<56.0:
		var l: Transform2D = pair[0].transform.affine_inverse()
		var r: Transform2D = pair[1].transform.affine_inverse()
		var crossed := 0
		for x in range(91,175):
			for y in range(112,198):
				var xy := Vector2(x+.5,y+.5)
				if alpha_at(pair[0].layer,l*xy)>.48 and alpha_at(pair[1].layer,r*xy)>.48:
					crossed+=1
		if crossed>0:
			metrics.overlaps+=1
			metrics.max_overlap=maxi(metrics.max_overlap,crossed)
		check(crossed==0,label+" overlapping pixels "+str(crossed))
	return pair

func contact(scan: int, pair: Array, label: String) -> void:
	var hand: int = scene.held[scan].hand
	check(hand>=0,label+" hand")
	if hand<0:
		return
	var key: Dictionary = scene.key_map[scan]
	var point: Vector2 = scene.key_contact(key,hand)
	var pose: Dictionary = pair[hand]
	var miss: float = pose.tip.distance_to(point)
	metrics.contacts+=1
	metrics.max_miss=maxf(metrics.max_miss,miss)
	check(miss<.06,label+" landing "+str(miss))
	check(is_equal_approx(scene.cap_depth(key.id),View.KEY_TRAVEL),label+" cap down")
	check(alpha_at(pose.layer,pose.transform.affine_inverse()*point)>.8,label+" on ink")

func grab(label: String, at_key := -1, on_mouse := false) -> void:
	var pair := verify_pair(label)
	if at_key>0:
		contact(at_key,pair,label)
	scene.invalidate()
	await RenderingServer.frame_post_draw
	var im := port.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	var idx := shots.size()
	atlas.blit_rect(im,Rect2i(Vector2i.ZERO,S),Vector2i(idx%5,floori(idx/5.0))*S)
	var trace := []
	for hand in 2:
		var pose: Dictionary = pair[hand]
		if (at_key>0 and hand==scene.held[at_key].hand) or (on_mouse and hand==1):
			var xy := Vector2i(pose.tip)
			var drawn := im.get_pixelv(xy)
			var ink: Vector2 = pose.transform.affine_inverse()*(Vector2(xy)+Vector2(.5,.5))
			var at := Vector2i((ink-Vector2(scene.art_layers[pose.layer].rect.position))*3.0)
			var art: Color = masks[pose.layer].get_pixelv(at)
			var delta := Vector3(art.r-drawn.r,art.g-drawn.g,art.b-drawn.b).length()
			check(drawn.a>.95 and art.a>.8 and delta<.25,label+" visible tip pixel "+str(delta))
			metrics.real_tip_pixels+=1
		trace.append({"layer":pose.layer,"root":[pose.root.x,pose.root.y],"tip":[pose.tip.x,pose.tip.y],
			"projection":pose.projection,"angle":pose.angle})
	if on_mouse:
		check(pair[1].layer=="chicken_wing_mouse","grip state")
		check(pair[1].tip.distance_to(scene.mouse_contact())<.2,"covers mouse")
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(im.get_data())
	shots.append({"name":label,"clock":snappedf(scene.clock,.0001),"low":scene.reduced_motion,
		"lean":[scene.chicken_lean.x,scene.chicken_lean.y],"wings":trace,"rgba":digest.finish().hex_encode()})

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or not args.has("--test-user") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	root.position=Vector2i(-4096,-4096)
	root.size=S
	Engine.max_fps=60
	port=SubViewport.new()
	port.size=S
	port.transparent_bg=true
	port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	scene=View.new()
	port.add_child(scene)
	scene.setup(Art.new(),true,false,ThemeDB.fallback_font,"deepseek")
	atlas=Image.create(5*S.x,5*S.y,false,Image.FORMAT_RGBA8)
	check(scene.actor_id=="deepseek" and scene.canvas==S,"chicken")
	for layer in ["body","chicken_wing_fold","chicken_wing_reach","chicken_wing_mouse"]:
		var im: Image=scene.art_layers[layer].texture.get_image()
		masks[layer]=im
		check(im.get_size()==Vector2i(scene.art_layers[layer].rect.size)*3,layer+" import")
		var bounds:=im.get_used_rect()
		var margin:=mini(mini(bounds.position.x,bounds.position.y),mini(im.get_width()-bounds.end.x,im.get_height()-bounds.end.y))
		check(margin>0,layer+" margin")
		layers[layer]={"size":[im.get_width(),im.get_height()],"margin":margin}
	reset()
	await grab("rest")
	press(14)
	tick(.016)
	await grab("lean16")
	check(scene.chicken_lean.x<-.20 and shots[-1].wings[0].layer=="chicken_wing_fold","lean before opening")
	tick(.019)
	await grab("descending35")
	tick(.0211)
	await grab("left56",14)
	release(14)
	tick(.051)
	await grab("return107")
	for scan in [56,1,34,7,57]:
		reset()
		press(scan)
		tick(.0561)
		await grab("key"+str(scan),scan)
	reset()
	scene.feed_mouse(1)
	for i in 3:
		tick(.06)
	await grab("mouse", -1,true)
	press(35)
	tick(.0561)
	await grab("mouse+H",35,true)
	for chord in [[14,1],[35,34],[8,7]]:
		reset()
		press(chord[0])
		press(chord[1])
		tick(.0561)
		await grab("chord "+str(chord),chord[0])
		contact(chord[1],verify_pair("paired"),"second")
	reset()
	for scan in [14,1,35,34,11]:
		press(scan)
		tick(.021)
		release(scan)
		tick(.0351)
		await grab("burst "+str(scan))
	for scan in [14,1,35]:
		reset(true)
		press(scan)
		tick(.0001)
		await grab("low "+str(scan),scan)
		check(scene.chicken_lean==Vector2.ZERO,"low quiet")
	reset(true)
	scene.feed_mouse(5)
	tick(.001)
	press(35)
	tick(.001)
	await grab("low mouse+H",35,true)
	reset()
	await grab("reset")
	check(shots[0].rgba==shots[-1].rgba,"clean reset")
	for low in [false,true]:
		for scan: int in scene.key_map:
			reset(low)
			press(scan)
			if not low:
				tick(.0559)
				check(scene.cap_depth(scene.key_map[scan].id)==0.0,"before "+str(scan))
				tick(.0002)
			else:
				tick(.0001)
			var desc := str(low)+" key "+str(scan)
			contact(scan,verify_pair(desc),desc)
			release(scan)
			tick(.068)
			var cleared:=verify_pair("return "+desc)
			check(cleared[0].layer=="chicken_wing_fold" and cleared[1].layer=="chicken_wing_fold","folded "+desc)
		for chord in [[14,1],[35,34],[8,7],[21,20],[49,48],[57,34],[9,7],[15,11]]:
			reset(low)
			press(chord[0])
			press(chord[1])
			tick(.0561)
			var desc := str(low)+" chord "+str(chord)
			var pair:=verify_pair(desc)
			contact(chord[0],pair,desc)
			contact(chord[1],pair,desc)
		for scan in [14,35,34,1,29,57]:
			reset(low)
			scene.feed_mouse(1)
			for j in 3:
				tick(.06)
			press(scan)
			tick(.0561)
			var desc:=str(low)+" mouse+"+str(scan)
			var pair:=verify_pair(desc)
			if scene.held[scan].hand==0:
				contact(scan,pair,desc)
			else:
				metrics.keycaps_only_with_mouse+=1
				check(scene.held[scan].hand==-1 and scene.held_keycaps.has(scene.key_map[scan].id),"no third wing")
			check(pair[1].layer=="chicken_wing_mouse" and pair[1].tip.distance_to(scene.mouse_contact())<.2,"grip "+desc)
		reset(low)
		scene.feed_mouse(1)
		for step in 3:
			tick(.06)
		press(34)
		tick(.0561)
		contact(34,verify_pair("mouse G held"),"mouse G")
		scene.feed_mouse(2)
		for step in 12:
			tick(.06)
			verify_pair("point off G "+str(step))
		press(48)
		tick(.0561)
		check(scene.held[48].hand==-1 and scene.held_keycaps.has("b"),"no crossing after pointer")
		contact(34,verify_pair("hold G"),"hold G")
		reset(low)
		scene.feed_mouse(4)
		for step in 12:
			tick(1.0/60.0)
			var pair:=verify_pair("right button "+str(step))
			if step==11:
				check(pair[1].tip.distance_to(scene.mouse_contact())<.2,"right button")
		scene.feed_mouse(8)
		for step in 40:
			tick(1.0/60.0)
			verify_pair("release button "+str(step))
		for order in [[14,1,14,1,35,34,11,30],[35,34,35,34,8,7,21,20]]:
			reset(low)
			var prev:=verify_pair("burst start")
			for i in 72:
				var scan: int=order[floori(i/3.0)%order.size()]
				if i%3==0:
					press(scan)
				elif i%3==1:
					release(scan)
				tick(1.0/60.0)
				var pair:=verify_pair("burst "+str(low)+" "+str(scan)+" "+str(i))
				for hand in 2:
					var step: float=pair[hand].root.distance_to(prev[hand].root)
					metrics.max_shoulder_step_60Hz=maxf(metrics.max_shoulder_step_60Hz,step)
					check(step<5.2 and (not low or step<.001),"shoulder continuity "+str(step))
				prev=pair
	var folder:=args[0].get_base_dir()
	check(atlas.save_png(folder.path_join("wings-1x.png"))==OK,"wings proof")
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"shots":shots,
		"layers":layers,"metrics":metrics,"engine":Engine.get_version_info().string},"\t"))
	file.close()
	print("T08 ",assertions," ",metrics," failures ",failures.slice(0,6))
	quit(0 if failures.is_empty() else 1)
