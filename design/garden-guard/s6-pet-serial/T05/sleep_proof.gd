extends SceneTree
## Synthetic packets, manual clock, unscaled production typing view. No input worker.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const S := Vector2i(268,282)
const CENTER := Vector2(135,135)
var view: Control
var port: SubViewport
var out: String
var count := 0
var failures: Array[String] = []
var shots := {}
var sheet: Image
var previous_top := -1
var previous_center := -1.0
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

func sample(label: String, slot: int, track := "") -> Image:
	var im := await image()
	var strip := im.get_region(Rect2i(42,199,200,43)).get_data()
	if legs.is_empty():
		legs = strip
	check(legs==strip, label+" fixed desk")
	check(not view.body_sprites.body.visible and not view.body_sprites.expression.visible,label+" no clipped double")
	if slot>=0:
		sheet.blit_rect(im,Rect2i(Vector2i.ZERO,S),Vector2i(slot % 4, floori(slot/4.0))*S)
	var top := 149
	var min_x := 268
	var max_x := 0
	var opaque := 0
	var sum_x := 0
	var min_core := 1.0
	for y in range(28,148):
		for x in range(52,216):
			var c := im.get_pixel(x,y)
			if c.a > .68:
				top = mini(top,y)
				min_x = mini(min_x,x)
				max_x = maxi(max_x,x)
				opaque += 1
				sum_x += x
			if y>=124 and y<129 and x>=117 and x<151:
				min_core = minf(min_core,c.a)
	var center := float(sum_x)/maxi(1,opaque)
	check(opaque > 2800 and top<=115,label+" silhouette")
	check(min_core > .90,label+" opaque shared center")
	var raw := HashingContext.new()
	raw.start(HashingContext.HASH_SHA256)
	raw.update(im.get_data())
	var poses: Array = view.cloud_hand_pair(view.live_body_transform())
	var spread: float = poses[1].center.x-poses[0].center.x
	var record := {"t":snappedf(view.clock,.0001),"top":top,"mid":snappedf(center,.01),"width":max_x-min_x,
		"core":snappedf(min_core,.001),"area":opaque,"spread":snappedf(spread,.01),
		"fold":snappedf(view.cloud_fold,.0001),"sleep":snappedf(view.sleep_mix,.0001),
		"closed":view.cloud_blinking(),"rgba":raw.finish().hex_encode()}
	shots[label] = record
	if not track.is_empty():
		if not metrics.has(track):
			metrics[track]={"frames":0,"max_top":0,"max_mid":0.0,"min_core":1.0}
		var part: Dictionary = metrics[track]
		if part.frames>0:
			var jump := absi(top-previous_top)
			var shift := absf(center-previous_center)
			part.max_top = maxi(part.max_top,jump)
			part.max_mid = maxf(part.max_mid,snappedf(shift,.01))
			check(jump<=(6 if track=="landing" else 14) and shift<4.0,label+" trajectory")
			if track=="landing":
				check(top>=previous_top-1,label+" descend")
			else:
				check(top<=previous_top+1,label+" rise")
		part.frames+=1
		part.min_core=minf(part.min_core,record.core)
		previous_top=top
		previous_center=center
	return im

func save(name: String) -> void:
	check(sheet.save_png(out.path_join(name+"-1x.png"))==OK,"save "+name)
	sheet = Image.create(S.x*4,S.y*4,false,Image.FORMAT_RGBA8)

# Replace just one puff with a transparent test texture, then compare against
# the untouched frame at the same clock. This tests occlusion, not just IK.
func visible(im: Image, hand: int, label: String) -> void:
	var pose: Dictionary = view.cloud_hand_pair(view.live_body_transform())[hand]
	var art: Dictionary = view.art_layers[pose.layer]
	var original: Texture2D = art.texture
	art.texture = ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	view.invalidate()
	var hidden := await image()
	art.texture = original
	view.invalidate()
	var changed := 0
	var nearest := 50.0
	for y in range(126,199):
		for x in range(52,228):
			if im.get_pixel(x,y)!=hidden.get_pixel(x,y):
				changed+=1
				nearest=minf(nearest,Vector2(x+.5,y+.5).distance_to(pose.tip))
	rows.append({"label":label,"hand":hand,"pixels":changed,"near_tip":snappedf(nearest,.01),
		"press":pose.press,"grip":pose.grip,"layer":pose.layer})
	check(changed>95 and nearest<2.0,label+" visible "+str(changed)+" "+str(nearest))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not args.has("--test-user") or DisplayServer.get_name()=="headless":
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
	view.setup(art,true,false,ThemeDB.fallback_font,"fog")
	check(view.actor_id=="fog" and view.canvas==S,"native canvas")
	check(View.DROWSY_AFTER==21.0 and View.SLEEP_AFTER==26.0,"unchanged clock")
	sheet=Image.create(S.x*4,S.y*4,false,Image.FORMAT_RGBA8)
	var stops := [20.96,22.3,23.55,24.6,25.25,25.5,25.70,25.93,26.02,26.13,26.23,26.37,27.2,28.1,29.,29.9]
	for i in stops.size():
		start(stops[i])
		await sample("rest"+str(i),i)
		if stops[i]<26.0: check(view.sleep_mix==0.0,"not asleep early")
	check(shots.rest0.fold==0.0 and shots.rest3.closed and shots.rest3.top>shots.rest0.top+8,"drowsy")
	check(shots.rest7.spread < shots.rest0.spread-29 and shots.rest12.spread<65,"paws tuck")
	check(shots.rest12.top>shots.rest0.top+55 and shots.rest12.sleep==1.0,"loaf")
	check(shots.rest15.top-shots.rest13.top in [2,3,4] and shots.rest13.rgba!=shots.rest15.rgba,"quiet breath")
	save("rest")
	start(25.20)
	for j in 44:
		await sample("landing"+str(j),-1,"landing")
		delta(1.0/30)
	start()
	key(34)
	var elapsed:=0.0
	var times:=[0.,.00833,.01666,.025,.03333,.04166,.05,.0561,.06667,.075,.08333,.09167,.10,.11667,.150,.201]
	for j in times.size():
		delta(times[j]-elapsed)
		elapsed=times[j]
		var im:=await sample("wake"+str(j),j,"wake")
		if j==7:
			check(view.cap_depth(view.key_map[34].id)>.79 and not view.cloud_blinking(),"first wake press and eyes open")
			await visible(im,view.held[34].hand,"wake G")
			key(34|View.RELEASE)
	check(view.cloud_fold==0.0 and view.sleep_mix==0.0 and view.held.is_empty(),"awake")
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
		await visible(await sample("tap"+str(scan),i),hand,"tap "+str(scan))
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
	key(1)
	delta(.0561)
	var chord:=await sample("chord",8)
	await visible(chord,0,"mouse + Esc left")
	await visible(chord,1,"mouse + Esc right")
	view.set_key_feedback(false)
	delta(27.2)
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
		check(view.cloud_fold==0 and view.sleep_mix==0,"no stale sleep")
	start(28.1,true)
	var still:=await sample("low",13)
	delta(2.2)
	var later:=await image()
	check(still.get_data()==later.get_data() and view.cloud_fold==0 and view.sleep_mix==0,"still reduced")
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
			var pair: Array=view.cloud_hand_pair(view.live_body_transform())
			check(pair[1].center.x>pair[0].center.x and view.held.is_empty(),"burst order")
		check(view.strike_sequence==12 and view.sleep_mix==0 and view.cloud_fold==0,"burst complete")
		delta(26.7)
		check(view.cloud_fold==1.0 and view.sleep_mix==1.0,"second sleep")
	await sample("second",13)
	view.advance(.02,Vector2(165,115),false)
	check(view.mouse_engaged() and view.cloud_fold<1.0,"mouse move")
	await sample("motion",14)
	view.advance(.02,Vector2(165,115),true)
	check(view.cloud_fold==0.0 and view.sleep_mix==0.0,"reduced toggle")
	await sample("toggle",15)
	save("burst")
	# First awake frames at 30 -> 60 Hz; keyboard, mouse tap and combined.
	for lane in 4:
		start(28.1)
		if lane>0:
			view.feed_mouse(1)
			view.feed_mouse(2)
		if lane!=1:
			key(34 if lane==0 else 1)
		for j in 4:
			delta(1.0/30.0 if j==0 or lane==3 else 1.0/60.0)
			var im:=await sample("cadence"+str(lane)+"_"+str(j),4*lane+j)
			if j==2 or (j==1 and lane==3):
				if lane>0: await visible(im,1,"cadence grip "+str(lane))
				if lane!=1:
					var scan:=34 if lane==0 else 1
					check(view.cap_depth(view.key_map[scan].id)>.79 and not view.cloud_blinking(),"on-time contact")
					await visible(im,view.held[scan].hand,"cadence strike "+str(lane))
	save("cadence")
	start()
	check(view.set_actor(art,"claude") and view.cloud_fold==0,"switch out")
	check(view.set_actor(art,"fog") and view.cloud_fold==0 and view.sleep_mix==0,"switch in")
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":count,"failures":failures,"shots":shots,"metrics":metrics,
		"contacts":rows,"engine":Engine.get_version_info().string,"gpu":RenderingServer.get_video_adapter_name()},"\t"))
	file.close()
	print("T05 ",count," checks ",metrics," errors ",failures)
	quit(0 if failures.is_empty() else 1)
