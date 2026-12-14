extends "../P11/observe.gd"
## P12a: actual trial scene. No polling of keys, global input or the user's desktop.
var stage := OS.get_environment("P12_STAGE")
var controls_out := {}
var mood_rows := []
var roles := []
var choices := []
var protected_rows := []
var exercise := ["baseline","respect","tempo","cat","fog","complete"]

func due(what: Array) -> void:
	for key in pet.scheduled:
		pet.scheduled[key] = 0.0 if key in what else INF
	pet.remaining=0.0
	pet.activity_seconds.quiet=100.0
	pet.activity_seconds.explore=0.0
	pet.activity_seconds.active=0.0

func place_extra(id: String, shift: Vector2i) -> void:
	desk.place(id)
	desk.area=BOX
	desk._set_display_dpi(96)
	for key in desk.windows:
		desk.windows[key].size=Vector2i(Vector2(desk.ART[key][1])*desk.factor)
	at(id,Vector2i(app.pet_home())+shift)

func mood(mode: String, activity: String, low: bool) -> void:
	prepare_piece("cushion","claude","screen",1,32)
	settings.pet_low_power=low
	pet.life.mode=mode
	pet.life.activity=activity
	var old: Vector2 = app.desktop_foot()
	due(["walk","furniture"])
	for j in (30 if low else 60):
		tick(.05 if low else DT)
	var peak: float = app.desktop_foot().distance_to(old)
	mood_rows.append({"mode":mode,"activity":activity,"low":low,"moved":peak,"state":pet.state})
	if mode=="free" and activity!="quiet":
		check(peak>2,"free has a real outing")
	elif stage!="baseline":
		check(peak==0 and not pet.state.begins_with("desk_travel"),"no unsolicited trip "+mode+"/"+activity)

func priorities() -> void:
	for low in [false,true]:
		for mode in ["free","quiet","focus","rest"]:
			mood(mode,"natural",low)
		for activity in ["quiet","lively"]:
			mood("free",activity,low)
	reset_case("claude","nearby","natural",false)
	due(["walk"])
	for j in 11:
		tick(DT)
	check(pet.state=="desk_travel","nearby moving")
	var start: Vector2 = app.desktop_foot()
	pet.set_activity("quiet")
	tick(DT)
	controls_out.quiet_after=pet.state
	for j in 80:
		tick(DT)
	controls_out.quiet_drift=start.distance_to(app.desktop_foot())
	prepare_piece("plant")
	place_extra("bowl",Vector2i(-183,-34))
	button("bowl",true)
	due(["furniture"])
	for j in 25:
		pet.advance(DT,false,false)
	controls_out.grabbed_started=pet.interaction_id
	desk.cancel_drag()
	prepare_piece("plant")
	tap("plant")
	check(pet.state=="desk_travel","player command accepted")
	pet.set_activity("quiet")
	check(until("desk_observe"),"quiet never blocks manual request")
	var remain: float=pet.remaining
	pet.advance(.08,true,false)
	check(is_equal_approx(pet.remaining,remain),"modal preserves timer")
	pet.advance(0.0,false,true)
	check(pet.state=="idle" and pet.suspended,"hidden releases attention")
	prepare_piece("cushion")
	tap()
	var point: Vector2=app.desktop_foot()
	remain=pet.remaining
	pet.advance(50.0,false,true)
	check(is_equal_approx(pet.remaining,remain) and point==app.desktop_foot(),"hidden travel pause")
	settings.pet_locked=true
	tick(DT)
	check(pet.state=="idle" and point==app.desktop_foot(),"hard safety before resumption")
	prepare_piece(BALL)
	due(["furniture"])
	tick(DT)
	check(until("desk_ball_push"),"windup before suppression")
	settings.reduced_motion=true
	tick(DT)
	check(pet.state=="idle" and desk.rolled.is_empty(),"safety beats launch")
	prepare_piece("plant")
	tap("plant")
	check(until("desk_observe"),"manual observer")
	for key in pet.scheduled:
		pet.scheduled[key]=0
	for j in 30:
		tick(DT)
	check(pet.state=="desk_observe" and pet.desk_manual,"finish before next autonomous decision")
	prepare_piece(BALL)
	tick(DT)
	check(until("desk_ball_push"),"override target")
	place_extra("plant",Vector2i(-178,-46))
	tap("plant")
	check(pet.state=="desk_travel" and pet.desk_manual and pet.interaction_id=="plant" and until("desk_observe"),"new manual overrides autonomous")
	check(desk.rolled.is_empty(),"no phantom launch")
	if stage!="baseline":
		check(controls_out.quiet_drift==0 and controls_out.quiet_after=="idle","quiet stops nearby outing")
		check(controls_out.grabbed_started=="","grab wins")

func role(actor: String) -> void:
	prepare_piece(BALL,actor,"screen",1,67)
	var home: Vector2=app.desktop_foot()
	var before:=balance()
	var row:={"actor":actor,"move":pet.config.move,"speed":pet.config.speed,"fav":pet.personality.prop,
		"blink":pet.visual.blink,"special":pet.visual.get("auto_special",false),"gait":pet.walk_clip(),
		"frames":pet.motion.body.sprite_frames.get_frame_count(pet.walk_clip()) if pet.has_clip(pet.walk_clip()) else 0,
		"steps":0,"walk_frames":0,"max_speed":0.0,"lift_min":999.0,"lift_max":0.0,"arc":0.0,"settle":0.0,"stages":[],
		"launch":0,"chase":0,"lean":0.0,"path":0.0,"times":[]}
	var previous:=home
	var stopped := -1.0
	var rolling:=false
	for i in 1200:
		tick(DT)
		var foot: Vector2=app.desktop_foot()
		if row.stages.is_empty() or row.stages[-1]!=pet.state:
			row.stages.append(pet.state)
			row.times.append(snappedf(pet.clock,.001))
			if pet.state=="desk_travel" and pet.ball_followed:
				row.chase+=1
		if not rolling and desk.rolled==BALL:
			row.launch+=1
		rolling=desk.rolled==BALL
		if pet.state=="desk_ball_notice":
			row.lean=maxf(row.lean,absf(pet.motion.deformation_root.rotation))
		if pet.state=="desk_travel" and not pet.ball_followed:
			row.arc=maxf(row.arc,-pet.motion.deformation_root.position.y)
		if foot!=previous:
			row.steps+=1
			if pet.motion.body.animation==pet.walk_clip() and pet.motion.body.is_playing():
				row.walk_frames+=1
			row.path+=foot.distance_to(previous)
			row.max_speed=maxf(row.max_speed,absf(pet.speed))
			row.lift_min=minf(row.lift_min,-pet.motion.motion_root.position.y)
			row.lift_max=maxf(row.lift_max,-pet.motion.motion_root.position.y)
		previous=foot
		if pet.state=="idle":
			if stopped<0:
				stopped=pet.clock
			row.settle=maxf(row.settle,absf(pet.motion.deformation_root.rotation))
			if pet.clock-stopped>1:
				break
	check(row.steps>10 and row.path>40 and row.max_speed<=row.speed+.001 and row.launch==1 and row.chase==1 and stopped>0,actor+" real outcome")
	check(row.lean>.04 and balance()==before and is_zero_approx(pet.motion.deformation_root.rotation) and pet.motion.deformation_root.position==Vector2.ZERO,actor+" clean finish")
	if actor=="fog":
		check(row.lift_max-row.lift_min>1.6 and pet.walk_rate()==0 and row.walk_frames==0,"fog uses lift not a walk")
	if actor=="claude" and exercise.find(stage)>=3:
		check(row.arc>2.0,"cat approach arc")
	else:
		check(row.arc==0,"no borrowed pounce "+actor)
	if actor=="deepseek" and stage=="complete":
		check(row.settle>.03,"chicken cleanup")
	else:
		check(row.settle==0,"no borrowed recovery "+actor)
	roles.append(row)
	if actor=="claude" and exercise.find(stage)>=3:
		prepare_piece(BALL)
		tick(DT)
		var lifted:=false
		for j in 260:
			tick(DT)
			if pet.motion.deformation_root.position.y< -2.0 and pet.state=="desk_travel":
				lifted=true
				break
		check(lifted and pet.motion.body.animation==&"walk","cat still has its real gait")
		tap(BALL)
		check(pet.state=="idle" and pet.motion.deformation_root.position==Vector2.ZERO and desk.rolled==BALL,"interrupted pounce unwinds")

func diversity(activity: String) -> void:
	prepare_piece("plant","bell","screen",1,128)
	var origin: Vector2i=app.companion_window.position
	pet.life.activity=activity
	var kinds:=[]
	var unique:=[]
	var repeat:=0
	var aba:=0
	var speed:=0.0
	for j in 12:
		app.companion_window.position=origin
		desk.cooldowns.clear()
		due(["walk","furniture","rest","special"])
		tick(DT)
		var kind: String=pet.autonomous_kind
		if not kind.is_empty() and not kind in unique:
			unique.append(kind)
		if kinds.size()>0 and kinds[-1]==kind:
			repeat+=1
		if kinds.size()>1 and kinds[-2]==kind:
			aba+=1
		kinds.append(kind)
		# One decision opportunity per fixture. Timings are checked separately.
		for k in 28:
			tick(DT)
			speed=maxf(speed,absf(pet.speed))
		pet.interrupt()
	choices.append({"activity":activity,"kinds":kinds,"distinct":unique.size(),"repeat":repeat,"aba":aba,"speed":speed})
	check(speed<=pet.config.speed+.001,"same speed cap")

func fog_rest() -> void:
	# Same RNG draws and two real alternatives. No cloned walking frames.
	var waits:={}
	for actor in ["claude","fog"]:
		prepare_piece("cushion",actor,"screen",1,45)
		var old_seed: int=pet.rng.state
		pet.rng.seed=KEY
		pet.reset_schedule()
		var walk_wait: float=pet.scheduled.walk
		var rest_wait: float=pet.scheduled.rest
		pet.rng.state=old_seed
		set_due()
		tick(DT)
		check(until("desk_sleep",1300),"daydream on cushion "+actor)
		var nap: float=pet.remaining
		for i in 50:
			tick(DT)
		check(absf(pet.motion.motion_root.position.y)<.01 and pet.desk_lip.visible,"rest grounded "+actor)
		pet.wake_desk_nap()
		check(until("idle",1100),"walk off cushion "+actor)
		waits[actor]={"walk":walk_wait,"rest":rest_wait,"nap":nap}
	check(waits.fog.walk>waits.claude.walk and waits.fog.rest<waits.claude.rest and waits.fog.nap>waits.claude.nap,"fog rests earlier and longer")
	controls_out.fog=waits
	prepare_piece(BALL,"fog")
	tick(DT)
	check(until("desk_travel"),"floating approach")
	for j in 30:
		tick(DT)
	check(pet.motion.motion_root.position.y<-.1,"moving cloud floats")
	settings.reduced_motion=true
	tick(DT)
	check(pet.state=="idle" and pet.motion.motion_root.position.y==0,"no vertical drift after reduced motion")
	settings.reduced_motion=false

func chicken_priority() -> void:
	for reason in ["click","minimize","lock","reduce"]:
		prepare_piece(BALL,"deepseek")
		tick(DT)
		check(until("desk_ball") and until("idle"),"chicken finishes chase")
		var pos: Vector2=app.desktop_foot()
		for i in 9:
			tick(DT)
		check(absf(pet.motion.deformation_root.rotation)>.03,"real cleanup "+reason)
		match reason:
			"click": tap(BALL)
			"minimize": pet.advance(.0,false,true)
			"lock": settings.pet_locked=true
			"reduce": settings.reduced_motion=true
		tick(DT)
		check(pet.chicken_settle_until==0 and is_zero_approx(pet.motion.deformation_root.rotation) and pos==app.desktop_foot(),"no stale posture "+reason)

func preferences(actor: String) -> void:
	var row: Dictionary=roles[-1]
	prepare_piece(row.fav,actor,"screen",1,54)
	var other := "bowl" if row.fav=="plant" else "plant"
	place_extra(other,Vector2i(-175,-55))
	var counts:={row.fav:0,other:0,"":0}
	pet.rng.seed=7333
	for i in 120:
		var id: String=pet.preferred_desk_piece(true)
		counts[id]+=1
	row.available=counts
	check(counts[""]==0 and counts[row.fav]>counts[other]*2 and counts[other]>0,actor+" weighted choice from real options")
	pet.rng.seed=KEY
	pet.reset_schedule()
	row.walk_wait=pet.scheduled.walk
	row.rest_wait=pet.scheduled.rest

func input_guard(policy: String, manual: bool, busy: bool) -> void:
	prepare_piece("plant","claude",policy,1,119)
	var start: Vector2=app.desktop_foot()
	if busy:
		due(["furniture"])
		tick(DT)
		check(pet.state=="desk_travel" and pet.autonomous_kind=="furniture","already walking")
		for j in 12:
			tick(DT)
	place_extra("bowl",Vector2i(43,-65))
	var point: Vector2=desk.bounds("bowl").get_center()
	button("bowl",true)
	desk.cancel_drag()
	desk.store_piece("bowl")
	if manual:
		tap("plant")
	elif not busy:
		due(["furniture"])
	var episodes:=0
	var inside:=false
	var approaching:=false
	var occupied:=0
	var path:=0.0
	var before: Vector2=app.desktop_foot()
	for i in 188:
		tick(DT)
		var foot: Vector2=app.desktop_foot()
		path+=before.distance_to(foot)
		before=foot
		var box:=Rect2(foot-Vector2(42,84),Vector2(84,84))
		if box.has_point(point):
			if not inside:
				episodes+=1
			occupied+=1
		inside=box.has_point(point)
		approaching=approaching or pet.state=="desk_observe"
	var row:={"range":policy,"manual":manual,"busy":busy,"episodes":episodes,"ticks":occupied,"path":path,"reached":approaching,
		"start":start,"end":app.desktop_foot(),"point":point}
	protected_rows.append(row)
	if manual:
		check(approaching and episodes>0,"valid player intent wins")
	elif stage!="baseline":
		check(episodes==0 and not approaching,"autonomous path avoids recent point")
		for key in pet.scheduled:
			pet.scheduled[key]=INF
		for j in 400:
			tick(DT)
		check(pet.recent_until==0 and pet.recent_area==Rect2(),"transient rect expires")
		desk.cooldowns.clear()
		due(["furniture"])
		tick(DT)
		check(pet.interaction_id=="plant" and until("desk_observe"),"no permanent no-go area "+policy+str(busy)+"/"+pet.state)

func priority_boundaries() -> void:
	reset_case("claude","screen","natural",false)
	check(pet.may_greet(),"free and unoccupied")
	for mode in ["quiet","focus","rest"]:
		pet.life.mode=mode
		check(not pet.may_greet(),"no greeting "+mode)
	pet.life.mode="free"
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=app.desktop_view.foot_position()-Vector2(0,35)
	event.pressed=true
	app.desktop_view._input(event)
	check(not pet.may_greet() and pet.recent_area.has_point(app.desktop_foot()),"owned companion window")
	var here: Vector2=app.desktop_foot()
	due(["walk"])
	tick(DT)
	check(pet.state=="idle" and here==app.desktop_foot(),"no pursuit at current position")
	pet.advance(0.0,false,true)
	check(pet.recent_until==0 and pet.recent_area==Rect2(),"hidden clears temporary area")
	prepare_piece("plant")
	tap("plant")
	check(pet.desk_manual and not pet.may_greet(),"manual before ambient")
	pet.advance(0.0,false,true)
	check(pet.suspended and pet.recent_until==0,"hidden pauses travel only")
	pet.advance(DT,false,false)
	check(until("desk_observe"),"return after hidden without losing explicit request")
	prepare_piece(BALL)
	tick(DT)
	check(until("desk_ball_push"),"arrive before pending grab")
	button(BALL,true)
	var holding: float = pet.remaining
	for i in 60:
		pet.advance(DT,false,false)
	check(pet.state=="desk_ball_push" and pet.remaining==holding and desk.rolled.is_empty(),"pending grab freezes; recent area cannot pre-empt it")
	button(BALL,false)
	check(pet.state=="idle" and desk.rolled==BALL,"only player takes over")
	prepare_piece(BALL)
	tick(DT)
	check(until("desk_ball"),"push precedes quiet")
	pet.set_activity("quiet")
	for i in 60:
		tick(DT)
	check(pet.state=="idle" and desk.rolled.is_empty() and not pet.ball_followed,"finish push, no new chase")
	prepare_piece("cushion","claude","nearby",1,24)
	pet.set_mode("rest")
	check(pet.desk_manual and until("desk_sleep"),"explicit nap retained")
	pet.interrupt()
	pet.set_mode("free")

func simulate() -> void:
	priorities()
	for policy in ["nearby","screen"]:
		input_guard(policy,false,false)
		input_guard(policy,true,false)
		if stage!="baseline":
			input_guard(policy,false,true)
	if stage!="baseline":
		priority_boundaries()
	await process_frame
	for mood_id in ["natural","lively"]:
		diversity(mood_id)
	if exercise.find(stage)>=2:
		check(choices[1].aba<choices[0].aba and choices[1].repeat==0 and choices[1].distinct>=choices[0].distinct,"variety not faster movement")
		check(is_equal_approx(choices[0].speed,choices[1].speed),"no speed change")
	for actor in ACTORS:
		role(actor)
		preferences(actor)
		await process_frame
	if exercise.find(stage)>=4:
		fog_rest()
	if stage=="complete":
		chicken_priority()
	result={"stage":stage,"control":controls_out,"modes":mood_rows,"roles":roles,"choices":choices,"avoidance":protected_rows}

var records := []
var segments := []

func record_native() -> void:
	for actor in ["claude","fog","deepseek"]:
		await native_role(actor)
	result={"stage":stage,"segments":segments,"frames":records}

func native_role(actor: String) -> void:
	prepare_piece(BALL,actor,"screen",1,47)
	var first := records.size()
	await process_frame
	await RenderingServer.frame_post_draw
	var w: Window = app.companion_window
	var obj: Window = desk.windows[BALL]
	var start: Vector2 = app.desktop_foot()
	var old := obj.position
	var canvas := Rect2i(w.position-Vector2i(48,24),w.size+Vector2i(354,48))
	var frames := []
	var next_sample := 0.0
	var playing := false
	var end := -1.0
	var last_state := ""
	var launch := -1.0
	var moving := -1.0
	var first_contact := -1
	var t0 := Time.get_ticks_usec()
	app.set_process(true)
	app.desktop_view.set_process(true)
	while true:
		await RenderingServer.frame_post_draw
		var t := (Time.get_ticks_usec()-t0)/1000000.0
		if t>21.0 or (end>=0.0 and t-end>=1.2):
			break
		if pet.state!="idle":
			playing = true
		elif playing and end<0:
			end = t
		if launch<0 and desk.rolled==BALL:
			launch = t
		if moving<0 and start!=app.desktop_foot():
			moving = t
		if t<next_sample and pet.state==last_state and not (launch==t):
			continue
		last_state = pet.state
		next_sample = t+.033
		var body := w.get_texture().get_image()
		var toy := obj.get_texture().get_image()
		if body==null or toy==null or body.get_size()!=w.size or toy.get_size()!=obj.size:
			check(false,"invalid own viewport")
			break
		body.convert(Image.FORMAT_RGBA8)
		toy.convert(Image.FORMAT_RGBA8)
		var shot := Image.create_empty(canvas.size.x,canvas.size.y,false,Image.FORMAT_RGBA8)
		shot.fill(Color("758a80"))
		shot.blend_rect(toy,Rect2i(Vector2i.ZERO,obj.size),obj.position-canvas.position)
		shot.blend_rect(body,Rect2i(Vector2i.ZERO,w.size),w.position-canvas.position)
		var overlap := -1
		if pet.state in ["desk_ball_push","desk_ball"] and (launch<0 or t-launch<.12):
			overlap = intersection(body,toy,obj.position-w.position)
			if overlap>0 and first_contact<0:
				first_contact = records.size()
		records.append({"actor":actor,"lift":-pet.motion.motion_root.position.y,"pose":pet.motion.deformation_root.position,"s":t,"state":pet.state,"foot":app.desktop_foot(),"ball":obj.position,"shift":obj.position-old,
			"roll":desk.rolled,"speed":desk.roll_speed,"facing":pet.facing,"tilt":pet.motion.deformation_root.rotation,
			"overlap":overlap,"frame":pet.motion.body.frame,"animation":pet.motion.body.animation})
		frames.append(shot.save_png_to_buffer())
	app.set_process(false)
	app.desktop_view.set_process(false)
	check(end>launch and launch>moving and moving>=0 and desk.rolled=="" and obj.position!=old,"real native action")
	if not baseline:
		check(first_contact>=0 and records[first_contact].s<=launch,"visible contact by launch")
	for i in frames.size():
		var f := FileAccess.open(output.path_join("frame%04d.png"%(first+i)),FileAccess.WRITE)
		check(f!=null and f.store_buffer(frames[i]),"write viewport")
		f.close()
	segments.append({"actor":actor,"first":first,"last":records.size(),"moved":moving,"launch":launch,"end":end,"contact_frame":first_contact,
		"ball_size":obj.size,"start":start,"finish":app.desktop_foot(),"rolled":obj.position-old,"stage":stage})
