extends "../P09/observe.gd"
## Isolate one toy or furniture selection without changing action timing or rewards.
const BALL := "bell_ball"
var baseline := OS.get_environment("P11_OLD_BASELINE")=="1"
var chains := []
var stops := []

func prepare_piece(id: String, actor := "claude", policy := "screen", side := 1, gap := 81, size := 1.0, dpi := 96) -> void:
	app.companion_window.size = Vector2i(236,200)
	reset_case(actor,policy,"natural",false)
	desk.place(id)
	if DisplayServer.get_name()=="headless":
		desk.area = BOX
		desk._set_display_dpi(dpi)
		desk.windows[id].size = Vector2i(Vector2(desk.ART[id][1])*desk.factor)
		app.companion_window.size = Vector2i(Vector2(236,200)*size)
		app.pet_anchor = app.desktop_foot()
	var w: Window = desk.windows[id]
	var margin: float = (float(pet.fit.footprint)*.5+5.0)*size
	var target := Vector2((gap*size+margin)*side, -w.size.y*.9)
	if side<0:
		target.x -= w.size.x
	at(id, Vector2i((app.pet_home()+target).round()))
	desk.clock = 0.0
	desk.cooldowns.clear()
	pet.stop_furniture_music()
	desk.animate(id,0.0,id=="bowl")
	check(w.visible and desk.area.encloses(Rect2i(w.position,w.size)),"visible isolated "+id)
	check(desk.windows.size()==1,"one target only")
	set_due()

func set_due() -> void:
	for id in pet.scheduled:
		pet.scheduled[id] = 0.0 if id=="furniture" else INF
	pet.remaining = 0.0
	pet.activity_seconds.explore = 0.0

func balance() -> Dictionary:
	return {"coins":app.model.state.profile.coins,"stock":camp.materials.duplicate(true),
		"care":camp.companion_affection.duplicate(true),"actor":pet.record.duplicate(true),
		"rewards":pet.reward_cooldowns.duplicate(true),"inventory":camp.pet_life.furniture.duplicate()}

func inspect_input() -> Dictionary:
	prepare_piece(BALL)
	tick(DT)
	for i in 35:
		tick(DT)
	var phase: String = pet.state
	var current: Vector2 = app.desktop_foot()
	tap(BALL)
	var row := {"at_click":phase,"after":pet.state,"target":pet.interaction_id,"roll":desk.rolled,"advance":0.0}
	for i in 100:
		tick(DT)
	row.advance = current.distance_to(app.desktop_foot())
	return row

func full_chain(actor: String, policy: String, side: int, size := 1.0, dpi := 96, gap := 73) -> void:
	prepare_piece(BALL,actor,policy,side,gap,size,dpi)
	var label := "%s/%s/%d/%.1f/%d/%d" % [actor,policy,side,size,dpi,gap]
	var home: Vector2 = app.desktop_foot()
	var old: Vector2i = desk.windows[BALL].position
	var before := balance()
	var lead := 0.0
	var push := 0.0
	var follow := 0.0
	var impulses := 0
	var moves := 0
	var peak := 0.0
	var radius := true
	var watches := true
	var phases := []
	var transitions := []
	var rolling := false
	var chase := 0
	var chase_steps := 0
	for i in 1200:
		var pos: Vector2 = app.desktop_foot()
		tick(DT)
		if phases.is_empty() or phases[-1]!=pet.state:
			phases.append(pet.state)
			transitions.append({"t":snappedf(pet.clock,.001),"foot":app.desktop_foot(),"ball":desk.windows[BALL].position})
			if pet.state=="desk_travel" and pet.ball_followed:
				chase+=1
		if desk.rolled==BALL and not rolling:
			impulses+=1
		rolling = desk.rolled==BALL
		if pos!=app.desktop_foot():
			moves+=1
			if pet.ball_followed:
				chase_steps+=1
		peak = maxf(peak,home.distance_to(app.desktop_foot()))
		radius = radius and app.pet_can_reach(app.desktop_foot())
		if pet.state=="desk_ball_notice":
			lead=maxf(lead,pet.motion.deformation_root.rotation*side)
			watches=watches and pos==home and pet.facing==side
		if pet.state=="desk_ball_push":
			push=maxf(push,pet.motion.deformation_root.position.x*side)
			watches=watches and not rolling and pet.facing==side
		if pet.state=="desk_ball":
			watches=watches and pet.facing==side and pos==app.desktop_foot()
			if not rolling:
				follow=maxf(follow,pet.motion.deformation_root.rotation*side)
		if pet.state=="idle":
			break
	var dx: int = desk.windows[BALL].position.x-old.x
	chains.append({"label":label,"stages":phases,"positions":transitions,"impulses":impulses,"rolled":dx,
		"moving_steps":moves,"range":peak,"follow_steps":chase_steps,"look":lead,"push":push,"track":follow})
	check(phases.slice(0,4)==["desk_ball_notice","desk_travel","desk_ball_push","desk_ball"],label+" purpose")
	check(lead>.05 and push>2.0 and follow>.01 and watches,label+" facing and visible poses")
	check(impulses==1 and not rolling and dx*side>8 and absf(dx)<39*desk.factor,label+" one short push")
	check(radius and moves>4 and chase<=1 and ((chase_steps>0)==(chase==1)),label+" reachable and limited")
	check((chase==1 or policy=="nearby") and phases.size()==5+chase,label+" no loop")
	clean(label)
	check(pet.motion.deformation_root.position==Vector2.ZERO and is_zero_approx(pet.motion.deformation_root.rotation),label+" reset")
	check(is_equal_approx(float(desk.cooldowns.get(BALL,0))-desk.clock,70.0) and not desk.available(BALL,false),label+" cooldown")
	check(balance()==before and app.pet_home()==home,label+" no progression/home change")
	set_due()
	tick(DT)
	check(pet.state=="idle",label+" cooling down")

func intervene(stage: String, kind: String) -> void:
	prepare_piece(BALL)
	var label := stage+"/"+kind
	tick(DT)
	if stage=="chase":
		check(until("desk_ball") and until("desk_travel") and pet.ball_followed,label+" reached")
	else:
		check(until(stage),label+" reached")
	var position_before: Vector2 = app.desktop_foot()
	var origin: Vector2i = desk.windows[BALL].position
	var count := 0
	match kind:
		"click":
			tap(BALL,true)
			check(desk.rolled==BALL and desk.roll_speed<0,label+" player roll towards center")
		"store":
			desk.store_piece(BALL)
			check(not desk.windows.has(BALL) and desk.rolled.is_empty(),label+" removed")
		"drag":
			button(BALL,true)
			desk.drag_to(desk.mouse_start+Vector2i(40,3))
			desk.finish_drag()
			check(desk.windows[BALL].position==origin+Vector2i(40,3) and desk.rolled.is_empty(),label+" moved without rolling")
		"plant":
			desk.place("plant")
			desk.area=BOX
			at("plant",Vector2i(545,488))
			tap("plant")
			check(pet.interaction_id=="plant" and pet.desk_manual and pet.state=="desk_travel",label+" command wins")
			tap(BALL)
			check(pet.interaction_id=="plant" and until("desk_observe",900),label+" unrelated click keeps valid command")
			stops.append({"case":label,"result":pet.state})
			return
		"reduced":
			settings.reduced_motion=true
			tick(DT)
		"lock":
			settings.pet_locked=true
			tick(DT)
		"fixed":
			settings.pet_range="fixed"
			tick(DT)
	clean(label)
	check(pet.motion.deformation_root.position==Vector2.ZERO and is_zero_approx(pet.motion.deformation_root.rotation),label+" pose reset")
	var rolling: bool = desk.rolled==BALL
	for i in 200:
		tick(DT)
		if not rolling and desk.rolled==BALL:
			count+=1
		rolling=desk.rolled==BALL
	check(count==0 and not rolling and position_before==app.desktop_foot(),label+" no later impulse/chase")
	if kind=="click":
		var dist: int = desk.windows[BALL].position.x-origin.x
		check(dist<0 and absf(dist)<39*desk.factor,label+" only original click movement")
	stops.append({"case":label,"result":pet.state,"extra_impulses":count})

func guards() -> void:
	prepare_piece(BALL)
	tick(DT)
	check(until("desk_ball_push"),"hold reached")
	button(BALL,true)
	var frozen: float = pet.remaining
	for i in 60:
		pet.advance(DT,false,false)
	check(pet.remaining==frozen and desk.rolled.is_empty(),"pending click cannot release a push")
	button(BALL,false)
	check(desk.rolled==BALL and pet.state=="idle","only player roll on release")
	set_due()
	tick(DT)
	check(pet.interaction_id.is_empty(),"autonomy cannot claim a rolling ball")
	prepare_piece(BALL)
	tick(DT)
	check(until("desk_ball_push"),"windup reached")
	at(BALL,desk.windows[BALL].position+Vector2i(4,0))
	tick(DT)
	check(pet.state=="idle" and desk.rolled.is_empty(),"moved surface rejected")
	for flag in ["reduced","locked","fixed","quiet","focus","rest"]:
		prepare_piece(BALL)
		match flag:
			"reduced": settings.reduced_motion=true
			"locked": settings.pet_locked=true
			"fixed": settings.pet_range="fixed"
			"quiet": pet.life.activity="quiet"
			_: pet.life.mode=flag
		tick(DT)
		check(pet.interaction_id=="" and desk.rolled.is_empty(),"no new autonomy: "+flag)

func simulate() -> void:
	var row := inspect_input()
	if baseline:
		check(row.at_click=="desk_travel" and row.roll==BALL,"pre-change observation")
	else:
		check(row.at_click=="desk_travel" and row.after=="idle" and row.advance==0.0 and row.roll==BALL,"player owns roll immediately")
	if not baseline:
		for actor in ACTORS:
			for policy in ["nearby","screen"]:
				for side in [-1,1]:
					full_chain(actor,policy,side)
			await process_frame
		for scale in [.5,1.0,2.0]:
			for dpi in [96,192]:
				full_chain("claude","screen",1,scale,dpi)
		full_chain("claude","nearby",1,1.0,192,132)
		await process_frame
		for stage in ["desk_ball_notice","desk_travel","desk_ball_push","desk_ball","chase"]:
			for event in ["click","store","drag","plant","reduced","lock","fixed"]:
				intervene(stage,event)
			await process_frame
		guards()
	result={"input":row,"baseline":baseline,"chains":chains,"interrupts":stops}
	await process_frame

func intersection(art: Image, ball: Image, offset: Vector2i) -> int:
	var count := 0
	for y in ball.get_height():
		for x in ball.get_width():
			var point := Vector2i(x,y)+offset
			if point.x<0 or point.y<0 or point.x>=art.get_width() or point.y>=art.get_height():
				continue
			if ball.get_pixel(x,y).a>.55 and art.get_pixelv(point).a>.55:
				count+=1
	return count

func record_native() -> void:
	prepare_piece(BALL)
	await process_frame
	await RenderingServer.frame_post_draw
	var w: Window = app.companion_window
	var obj: Window = desk.windows[BALL]
	var start: Vector2 = app.desktop_foot()
	var old := obj.position
	var canvas := Rect2i(w.position-Vector2i(48,24),w.size+Vector2i(354,48))
	var frames := []
	var records := []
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
		if t>14.0 or (end>=0.0 and t-end>=.75):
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
		records.append({"s":t,"state":pet.state,"foot":app.desktop_foot(),"ball":obj.position,"shift":obj.position-old,
			"roll":desk.rolled,"speed":desk.roll_speed,"facing":pet.facing,"tilt":pet.motion.deformation_root.rotation,
			"overlap":overlap,"frame":pet.motion.body.frame,"animation":pet.motion.body.animation})
		frames.append(shot.save_png_to_buffer())
	app.set_process(false)
	app.desktop_view.set_process(false)
	check(end>launch and launch>moving and moving>=0 and desk.rolled=="" and obj.position!=old,"real native action")
	if not baseline:
		check(first_contact>=0 and records[first_contact].s<=launch,"visible contact by launch")
	for i in frames.size():
		var f := FileAccess.open(output.path_join("frame%04d.png"%i),FileAccess.WRITE)
		check(f!=null and f.store_buffer(frames[i]),"write viewport")
		f.close()
	result={"frames":records,"moved":moving,"launch":launch,"end":end,"contact_frame":first_contact,
		"ball_size":obj.size,"start":start,"finish":app.desktop_foot(),"rolled":obj.position-old,"baseline":baseline}
