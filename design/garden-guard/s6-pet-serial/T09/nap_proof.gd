extends SceneTree
## Synthetic packets, manual clock, unscaled production typing view. No input worker.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const S := Vector2i(268,282)
const CENTER := Vector2(151,77)
var view: Control
var port: SubViewport
var out: String
var count := 0
var failures: Array[String] = []
var shots := {}
var sheet: Image
var previous_top := -1
var previous_center := -1.0
var previous_area := -1
var mouth_min := 1000
var palm_mask: Image
var grip_overlap := 0
var tested_palms := 0
var metrics := {}
var rows := []
var legs: PackedByteArray

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok and failures.size() < 30:
		failures.append(label)

func _initialize() -> void:
	root.unfocusable = true
	run.call_deferred()

func delta(dt: float) -> void:
	var n := maxi(1,ceili(dt * 30.0))
	for i in n:
		view.advance(dt/n,CENTER,view.reduced_motion)

func start(t := 27.2, low := false) -> void:
	view.reset()
	view.reduced_motion = low
	delta(t)

func key(scan: int) -> void:
	view.feed(PackedInt32Array([scan]))

func image() -> Image:
	await RenderingServer.frame_post_draw
	var im := port.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	return im

func on_palm(transform: Transform2D, pt: Vector2) -> bool:
	var pos := transform * pt
	var rect: Rect2 = view.art_layers.chicken_nap_wing.rect
	if not rect.has_point(pos):
		return false
	return palm_mask.get_pixelv(Vector2i((pos-rect.position)*3.0)).a > .48

func sample(label: String, slot: int, track := "") -> Image:
	var im := await image()
	var strip := im.get_region(Rect2i(42,199,200,43)).get_data()
	if legs.is_empty():
		legs = strip
	check(legs==strip, label+" fixed desk")
	check(view.body_sprites.body.visible and not view.body_sprites.expression.visible,label+" live bib")
	check(not view.art_layers.has("sleep") and not view.art_layers.has("standing_reference"),label+" no duplicate")
	var body: Transform2D = view.live_body_transform()
	var head: Transform2D = view.chicken_head_transform(body)
	var beak := Vector2i(head*Vector2(134,89))
	var golden:=0
	for y in range(beak.y-7,beak.y+7):
		for x in range(beak.x-9,beak.x+9):
			var px:=im.get_pixel(x,y)
			if px.r>.74 and px.g>.39 and px.r>px.g+.08 and px.g>px.b+.15 and px.a>.96:
				golden+=1
	mouth_min=mini(mouth_min,golden)
	check(golden>=32,label+" beak "+str(golden))
	if slot>=0:
		sheet.blit_rect(im,Rect2i(Vector2i.ZERO,S),Vector2i(slot % 4, floori(slot/4.0))*S)
	var top := 149
	var min_x := 268
	var max_x := 0
	var opaque := 0
	var sum_x := 0
	var min_core := 1.0
	for y in range(3,149):
		for x in range(52,216):
			var c := im.get_pixel(x,y)
			if c.a > .68:
				top = mini(top,y)
				min_x = mini(min_x,x)
				max_x = maxi(max_x,x)
				opaque += 1
				sum_x += x
			if y>=108 and y<118 and x>=122 and x<146:
				min_core = minf(min_core,c.a)
	var center := float(sum_x)/maxi(1,opaque)
	check(opaque > 5450 and top>=6 and top<=71,label+" silhouette")
	check(min_core > .90,label+" opaque shared center")
	var raw := HashingContext.new()
	raw.start(HashingContext.HASH_SHA256)
	raw.update(im.get_data())
	var poses := [view.chicken_wing_pose(0,body),view.chicken_wing_pose(1,body)]
	var spread: float = poses[1].tip.x-poses[0].tip.x
	check(spread>0 and poses[1].root.x-poses[0].root.x>55,label+" independent wings")
	if poses[0].layer=="chicken_nap_wing":
		tested_palms+=1
		var left: Transform2D=poses[0].transform.affine_inverse()
		var right: Transform2D=poses[1].transform.affine_inverse()
		var crossed:=0
		for x in range(117,153):
			for y in range(128,186):
				var dot:=Vector2(x+.5,y+.5)
				if on_palm(left,dot) and on_palm(right,dot):
					crossed+=1
		grip_overlap=maxi(grip_overlap,crossed)
		check(crossed==0,label+" palm overlap "+str(crossed))
	var record := {"t":snappedf(view.clock,.0001),"top":top,"mid":snappedf(center,.01),"width":max_x-min_x,
		"core":snappedf(min_core,.001),"area":opaque,"spread":snappedf(spread,.01),
		"fold":snappedf(view.chicken_nap,.0001),"palm":snappedf(view.chicken_cradle,.0001),
		"gold":golden,"mouth":[beak.x,beak.y],"openness":1.0-view.chicken_lids(),"wing":poses[0].layer,"sleep":snappedf(view.sleep_mix,.0001),
		"closed":view.chicken_blinking(),"rgba":raw.finish().hex_encode()}
	shots[label] = record
	if not track.is_empty():
		if not metrics.has(track):
			metrics[track]={"frames":0,"max_top":0,"max_mid":0.0,"max_area_change":0.0,"min_core":1.0}
		var part: Dictionary = metrics[track]
		if part.frames>0:
			var jump := absi(top-previous_top)
			var shift := absf(center-previous_center)
			part.max_top = maxi(part.max_top,jump)
			part.max_mid = maxf(part.max_mid,snappedf(shift,.01))
			var ratio:=absf(1.0-float(opaque)/float(previous_area))
			part.max_area_change=maxf(part.max_area_change,ratio)
			check(jump<=(3 if track=="landing" else 10) and shift<5.0,label+" trajectory")
			check(ratio<(.06 if track=="landing" else .14),label+" continuity "+str(ratio))
			if track=="landing":
				check(top>=previous_top-1,label+" descend")
			else:
				check(top<=previous_top+2,label+" rise")
		previous_area=opaque
		part.frames+=1
		part.min_core=minf(part.min_core,record.core)
		previous_top=top
		previous_center=center
	return im

func save(name: String) -> void:
	check(sheet.save_png(out.path_join(name+"-1x.png"))==OK,"save "+name)
	sheet = Image.create(S.x*4,S.y*4,false,Image.FORMAT_RGBA8)

# Replace the active wing part with a transparent test texture, then compare against
# the untouched frame at the same clock. This tests occlusion, not just IK.
func visible(im: Image, hand: int, label: String) -> void:
	var pose: Dictionary = view.chicken_wing_pose(hand,view.live_body_transform())
	var art: Dictionary = view.art_layers[pose.layer]
	var original: Texture2D = art.texture
	art.texture = ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	view.invalidate()
	var hidden := await image()
	art.texture = original
	view.invalidate()
	var changed := 0
	var nearest := 50.0
	var mouse_gap:=50.0
	for y in range(126,199):
		for x in range(52,228):
			if im.get_pixel(x,y)!=hidden.get_pixel(x,y):
				changed+=1
				mouse_gap=minf(mouse_gap,Vector2(x+.5,y+.5).distance_to(view.mouse_contact()))
				nearest=minf(nearest,Vector2(x+.5,y+.5).distance_to(pose.tip))
	rows.append({"label":label,"hand":hand,"pixels":changed,"near_tip":snappedf(nearest,.01),
		"wing":pose.layer,"tip":[pose.tip.x,pose.tip.y]})
	check(changed>200 and nearest<2.0,label+" visible "+str(changed)+" "+str(nearest))
	check(pose.layer!="chicken_nap_wing",label+" freed grip")
	if pose.layer=="chicken_wing_mouse":
		rows.back().mouse_gap=mouse_gap
		check(mouse_gap<1.5,label+" mouse contact "+str(mouse_gap))
	var hit: Dictionary = view.strikes[hand]
	if not hit.is_empty() and not hit.key.is_empty():
		var point: Vector2=view.key_contact(hit.key,hand)
		check(pose.tip.distance_to(point)<.08,label+" first strike misses "+str(pose.tip.distance_to(point)))

# T08's unmodified crop includes the 14 awake T07 checks and two poses
# deliberately replaced here. Keep the old reference and probe unchanged.
func awake_grid(path: String) -> void:
	var ref:=Image.load_from_file(path)
	ref.convert(Image.FORMAT_RGBA8)
	var cases:=[
		[.2,CENTER,false,0],[.38,Vector2(6,77),false,0],[.38,Vector2(265,77),false,0],[3.8,CENTER,false,0],
		[3.74,CENTER,false,0],[3.91,CENTER,false,0],[.24,Vector2(151,0),false,0],[.24,Vector2(151,260),false,0],
		[.2,CENTER,false,14],[.2,CENTER,false,1],[.2,CENTER,false,34],[.2,CENTER,false,-1],
		[.2,Vector2(6,77),true,0],[3.8,Vector2(257,77),true,0],[25.4,CENTER,false,0],[27.2,CENTER,false,0]]
	var matched:=0
	for idx in cases.size():
		var current: Array = cases[idx]
		view.reset()
		var steps:=ceili(current[0]/.05)
		for step in steps:
			view.advance(current[0]/steps,current[1],current[2])
		if current[3]>0:
			key(current[3])
			view.advance(.0561,CENTER,false)
		elif current[3]<0:
			view.feed_mouse(1)
			for tick in 3:
				view.advance(.06,CENTER,false)
		var im:=await sample("grid"+str(idx),idx)
		var crop:=Rect2i(35,5,198,247)
		var cell:=Rect2i(Vector2i(idx%4,floori(idx/4.0))*crop.size,crop.size)
		var identical:=im.get_region(crop).get_data()==ref.get_region(cell).get_data()
		if identical: matched+=1
		check(identical==(idx<14),"awake baseline "+str(idx))
	metrics["T08_exact_awake_crops"]=matched
	save("grid")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3 or not args.has("--test-user") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	out = args[0].get_base_dir()
	Engine.max_fps=60
	root.size=S
	root.position=Vector2i(-4096,-4096)
	port=SubViewport.new()
	port.size=S
	port.transparent_bg=true
	port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	view = View.new()
	port.add_child(view)
	var art := Art.new()
	view.setup(art,true,false,ThemeDB.fallback_font,"deepseek")
	palm_mask=view.art_layers.chicken_nap_wing.texture.get_image()
	for part in ["chicken_nap_wing","chicken_nap_shade"]:
		var texture: Image = view.art_layers[part].texture.get_image()
		var rect:=texture.get_used_rect()
		check(rect.position.x>0 and rect.position.y>0 and rect.end.x<texture.get_width() and rect.end.y<texture.get_height(),part+" margin")
		check(texture.get_size()==Vector2i(view.art_layers[part].rect.size)*3,part+" import")
	check(view.actor_id=="deepseek" and view.canvas==S,"native canvas")
	check(View.DROWSY_AFTER==21.0 and View.SLEEP_AFTER==26.0,"unchanged clock")
	sheet=Image.create(S.x*4,S.y*4,false,Image.FORMAT_RGBA8)
	await awake_grid(args[1])
	var stops := [20.96,22.2,22.75,23.15,23.70,24.15,24.60,25.0,25.55,25.95,26.19,26.41,27.2,27.35,28.3,29.25]
	for i in stops.size():
		start(stops[i])
		await sample("rest"+str(i),i)
		if stops[i]<26.0: check(view.sleep_mix==0.0,"not asleep early")
	check(shots.rest0.fold==0.0 and shots.rest3.closed and shots.rest3.top>shots.rest0.top+10,"drowsy")
	check(shots.rest1.openness>.1 and shots.rest1.openness<.95,"half lids")
	check(shots.rest8.palm>.95 and shots.rest12.spread<26.0,"wings under cheeks")
	check(shots.rest12.top>shots.rest0.top+45 and shots.rest12.sleep==1.0,"nap")
	check(shots.rest15.top-shots.rest13.top in [1,2,3] and shots.rest13.rgba!=shots.rest15.rgba,"quiet breath")
	save("rest")
	start(23.75)
	for j in 84:
		await sample("landing"+str(j),-1,"landing")
		delta(1.0/30)
	start()
	key(34)
	var elapsed:=0.0
	var times:=[0.,.00833,.01666,.025,.03333,.04166,.05,.0561,.06667,.08333,.10,.133,.166,.211,.295,.415]
	for j in times.size():
		delta(times[j]-elapsed)
		elapsed=times[j]
		var im:=await sample("wake"+str(j),j,"wake")
		if j==7:
			check(view.cap_depth(view.key_map[34].id)>.79 and not view.chicken_blinking(),"first wake press and eyes open")
			await visible(im,view.held[34].hand,"wake G")
			key(34|View.RELEASE)
	check(view.chicken_nap==0.0 and view.sleep_mix==0.0 and view.held.is_empty() and view.chicken_recover<0,"awake")
	check(shots.wake15.top<=14 and shots.wake15.palm==0.0,"reset after re-centering")
	save("wake")
	for i in 4:
		var scan: int=[14,1,29,57][i]
		start()
		key(scan)
		var hand: int=view.held[scan].hand
		key(scan|View.RELEASE)
		delta(.0559)
		check(view.cap_depth(view.key_map[scan].id)==0.0,"not early "+str(scan))
		delta(.0002)
		check(view.cap_depth(view.key_map[scan].id)>.79,"tap not swallowed "+str(scan))
		var first:=await sample("tap"+str(scan),i)
		await visible(first,hand,"tap "+str(scan))
		if scan==57:
			view.bubble_layer.hide()
			var clear := await image()
			view.bubble_layer.show()
			check(first.get_region(Rect2i(116,111,34,29)).get_data()==clear.get_region(Rect2i(116,111,34,29)).get_data(),"chin clear of first label")
	for i in 4:
		var flag: int=[1,4,16,64][i]
		start()
		view.feed_mouse(flag)
		if i<3: view.feed_mouse(flag<<1)
		delta(.0561)
		check(view.mouse_mix>.70 and view.mouse_engaged(),"wake mouse")
		check(view.mouse_button_strength(i)>.8 if i<3 else view.wheel_until>view.clock,"pulse")
		await visible(await sample("mouse"+str(flag),4+i),1,"mouse "+str(flag))
	start()
	view.feed_mouse(1)
	key(35)
	delta(.0561)
	var chord:=await sample("chord",8)
	await visible(chord,0,"mouse + H left")
	await visible(chord,1,"mouse + H right")
	view.set_key_feedback(false)
	start()
	view.feed_rhythm(2)
	delta(.0561)
	check(view.held.is_empty() and view.bubbles.is_empty() and view.flashes.is_empty(),"no key names")
	var beat:=await sample("beat",9)
	await visible(beat,0,"rhythm left")
	await visible(beat,1,"rhythm right")
	view.set_key_feedback(true)
	for i in 3:
		start([24.8,25.91,26.17][i])
		key(34)
		delta(.0561)
		await visible(await sample("resume"+str(i),10+i),view.held[34].hand,"interrupt "+str(i))
		key(34|View.RELEASE)
		delta(.23)
		check(view.chicken_nap==0 and view.sleep_mix==0,"no stale sleep")
	start(28.1,true)
	var still:=await sample("low",13)
	delta(2.2)
	var later:=await image()
	check(still.get_data()==later.get_data() and view.chicken_nap==0 and view.sleep_mix==0,"still reduced")
	key(14)
	delta(.001)
	await visible(await sample("low_tap",14),0,"low immediate")
	start(27.2,true)
	view.feed_mouse(1)
	delta(.001)
	await visible(await sample("low_mouse",15),1,"low grip")
	save("interrupt")
	start()
	await sample("burst_start",0)
	for stamp in [25.5,26.25,27.2]:
		start(stamp)
		for j in 12:
			var scan: int=[14,1,35,34,11,30][j%6]
			key(scan)
			key(scan|View.RELEASE)
			delta(.03)

			if stamp>27:
				await sample("burst"+str(j),j+1)
			var body: Transform2D=view.live_body_transform()
			var pair: Array=[view.chicken_wing_pose(0,body),view.chicken_wing_pose(1,body)]
			check(pair[1].tip.x>pair[0].tip.x and view.held.is_empty(),"burst order")
		check(view.strike_sequence==12 and view.sleep_mix==0 and view.chicken_nap==0,"burst complete")
		delta(26.7)
		check(view.chicken_nap==1.0 and view.sleep_mix==1.0,"second sleep")
	await sample("second",13)
	view.advance(.02,Vector2(165,115),false)
	check(view.mouse_engaged() and view.chicken_nap<1.0,"mouse move")
	await sample("motion",14)
	view.advance(.02,Vector2(165,115),true)
	check(view.chicken_nap==0.0 and view.sleep_mix==0.0,"reduced toggle")
	await sample("toggle",15)
	save("burst")
	# First awake frames at 30 -> 60 Hz; keyboard, mouse tap and combined.
	for lane in 4:
		start(28.1)
		if lane>0:
			view.feed_mouse(1)
			view.feed_mouse(2)
		if lane!=1:
			key(34 if lane==0 else 35)
		for j in 4:
			delta(1.0/30.0 if j==0 or lane==3 else 1.0/60.0)
			var im:=await sample("cadence"+str(lane)+"_"+str(j),4*lane+j)
			if j==2 or (j==1 and lane==3):
				if lane>0: await visible(im,1,"cadence grip "+str(lane))
				if lane!=1:
					var scan:=34 if lane==0 else 35
					check(view.cap_depth(view.key_map[scan].id)>.79 and not view.chicken_blinking(),"on-time contact")
					await visible(im,view.held[scan].hand,"cadence strike "+str(lane))
	save("cadence")
	start()
	check(view.set_actor(art,"claude") and view.chicken_nap==0,"switch out")
	check(view.set_actor(art,"fog") and view.chicken_nap==0 and view.sleep_mix==0,"switch in")
	check(view.set_actor(art,"deepseek") and view.chicken_nap==0 and view.chicken_cradle==0,"restore bird")
	for scan: int in view.key_map:
		start()
		key(scan)
		delta(.0561)
		var hand: int = view.held[scan].hand
		var pose: Dictionary = view.chicken_wing_pose(hand,view.live_body_transform())
		var cap: Vector2 = view.key_contact(view.key_map[scan],hand)
		check(pose.tip.distance_to(cap)<.08 and not view.chicken_blinking(),"full keyboard wake "+str(scan)+" "+str(pose.tip.distance_to(cap)))
	metrics["minimum_beak_pixels"]=mouth_min
	metrics["palm_checks"]=tested_palms
	metrics["palm_overlap"]=grip_overlap
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":count,"failures":failures,"shots":shots,"metrics":metrics,
		"contacts":rows,"engine":Engine.get_version_info().string,"gpu":RenderingServer.get_video_adapter_name()},"\t"))
	file.close()
	print("T09 ",count," checks ",metrics," errors ",failures.slice(0,8))
	quit(0 if failures.is_empty() else 1)
