extends "../P09/observe.gd"
## P10: keep P09 fixtures and historical files intact.
var variants := []
var safety := {}
var poses := []

func trial_box(box: Rect2i, size: Vector2i, key: int, actor := "claude") -> void:
	reset_case(actor, "screen", "natural", false, key)
	var w: Window = app.companion_window
	w.size = size
	desk.area = box
	w.position = box.get_center() - size / 2
	app.pet_anchor = app.desktop_foot()
	var start_home: Vector2 = app.pet_home()
	var available := box.size.x - w.size.x
	var row := {"actor":actor, "seed":key, "box":box, "window":size, "width":available,
		"attempts":0, "arrived":0, "zones":[zone()], "misses":[], "steps":[], "long":0, "best":0.0}
	var inside := true
	while row.attempts < 14 and row.arrived < 10:
		var start: Vector2 = app.desktop_foot()
		row.attempts += 1
		eligible_probe()
		if pet.state != "desk_travel":
			row.misses.append([row.attempts, "no start", pet.state])
			continue
		var goal: Vector2 = pet.desk_goal
		var limit: float = pet.remaining
		var peak := 0.0
		for i in 2400:
			tick(STEP)
			peak = maxf(peak, start.distance_to(app.desktop_foot()))
			inside = inside and box.encloses(Rect2i(w.position, w.size))
			if zone() not in row.zones:
				row.zones.append(zone())
			if pet.state != "desk_travel":
				break
		var foot: Vector2 = app.desktop_foot()
		var dx := absf(foot.x - start.x)
		if pet.state != "idle" or peak < 2.0 or foot.distance_to(goal) > 2.1:
			row.misses.append([row.attempts, pet.state, peak, foot.distance_to(goal)])
			break
		row.arrived += 1
		row.best = maxf(dx, row.best)
		if dx > available / 3.0:
			row.long += 1
		row.steps.append([start, goal, foot, dx, limit])
	check(inside and app.pet_home()==start_home,"safe bounds & home "+str(box))
	check(row.arrived==10 and row.zones.size()>=3 and row.long>=1 and row.long<6,"mixed routes "+str(key))
	variants.append(row)
	w.size = Vector2i(236,200)
	desk.area = BOX

func pose(actor: String) -> void:
	reset_case(actor,"screen","natural",false)
	var initial: Vector2 = app.desktop_foot()
	eligible_probe()
	check(pet.state=="desk_travel" and pet.stroll_start==initial,actor+" real start")
	var dest: Vector2 = pet.desk_goal
	var speed_peak := 0.0
	var lift := Vector2(INF,-INF)
	var accel := false
	var cruise_time := 0.0
	var brake := false
	var first_move := -1.0
	var glance := 0.0
	var faced := false
	var last_speed := 0.0
	var largest_step := 0.0
	var prev := initial
	for i in 3200:
		tick(DT)
		var current: Vector2 = app.desktop_foot()
		largest_step = maxf(largest_step,current.distance_to(prev))
		var v := absf(float(pet.speed))
		if current != initial and first_move<0:
			first_move = i * DT
		if pet.clock < .27:
			glance = maxf(glance, absf(pet.motion.deformation_root.rotation))
			faced = faced or (signf(dest.x-initial.x)==pet.facing and pet.motion.body.flip_h==(dest.x < initial.x if actor=="claude" else dest.x>initial.x))
		if v>last_speed and last_speed>0 and v<pet.config.speed:
			accel = true
		if v >= pet.config.speed-.01:
			cruise_time += DT
		if v<last_speed-.01 and v>0:
			brake = true
		last_speed = v
		speed_peak = maxf(speed_peak,v)
		lift.x = minf(lift.x,pet.motion.lift)
		lift.y = maxf(lift.y,pet.motion.lift)
		prev = current
		if pet.state!="desk_travel":
			break
	var still: Vector2 = app.desktop_foot()
	var settle := 0.0
	for i in 42:
		tick(DT)
		settle = maxf(settle,absf(pet.motion.deformation_root.rotation))
	check(glance>.025 and faced and first_move>=.22 and first_move<.65,actor+" face & look before displacement")
	check(accel and cruise_time>1.0 and brake and speed_peak<=pet.config.speed+.001, actor+" start cruise stop")
	check(settle>.02 and is_zero_approx(pet.motion.deformation_root.rotation) and still==app.desktop_foot() and still.distance_to(dest)<2.1,actor+" end look & no slide")
	check(largest_step<=pet.config.speed*DT+1.42,actor+" no teleport")
	check(lift.y-lift.x>.15 if actor=="fog" else lift.y<.01,actor+" no procedural hop except floating")
	poses.append({"actor":actor,"start":initial,"end":still,"target":dest,"first_step":first_move,"peak":speed_peak,"cruise_s":cruise_time,
		"start_tilt":glance,"end_tilt":settle,"lift":lift,"max_step":largest_step})

func place_for_test(id: String) -> void:
	# place() syncs the real display, which has empty geometry headless.
	var area: Rect2i = desk.area
	desk.place(id)
	desk.area = area
	desk._set_display_dpi(96)
	desk.windows[id].size = Vector2i(Vector2(desk.ART[id][1])*desk.factor)

func barriers() -> void:
	reset_case("claude","screen","lively",false)
	var origin: Vector2 = app.desktop_foot()
	var seed_state: int = pet.rng.state
	var first: Dictionary = pet.screen_stroll(origin)
	pet.rng.state = seed_state
	place_for_test("bowl")
	var bowl: Window = desk.windows.bowl
	at("bowl", Vector2i(first.point - Vector2(bowl.size) * Vector2(.5,.88)))
	check(pet.desk_obstacle("bowl").has_point(first.point) and pet.desktop_path(origin,first.point).is_empty(),"blocked first choice")
	var replacement: Dictionary = pet.screen_stroll(origin)
	check(not replacement.is_empty() and not replacement.route.is_empty() and replacement.point!=first.point,"safe alternative selected")
	safety.alternate = [first.point,replacement.get("point")]
	reset_case("claude","screen","natural",false)
	var w: Window = app.companion_window
	desk.area = Rect2i(w.position-Vector2i(4,3),w.size+Vector2i(8,6))
	eligible_probe()
	check(pet.state=="idle" and pet.scheduled.walk==0.0 and app.desktop_foot()==origin and pet.stroll_recent.is_empty(),"tiny space no false start/cooldown")
	desk.area = Rect2i(w.position-Vector2i(16,12),w.size+Vector2i(32,24))
	place_for_test("plant")
	at("plant",Vector2i(origin-Vector2(desk.windows.plant.size)*Vector2(.5,.88)))
	eligible_probe()
	check(pet.state=="idle" and app.desktop_foot()==origin and pet.scheduled.walk==0.0,"all targets blocked safely")
	desk.area = BOX
	reset_case("claude","screen","natural",false)
	eligible_probe()
	var original: Vector2 = pet.desk_goal
	for i in 40:
		tick(DT)
	place_for_test("bowl")
	at("bowl",Vector2i(origin.lerp(original,.5) - Vector2(desk.windows.bowl.size)*Vector2(.5,.88)))
	tick(DT)
	check(pet.state=="desk_travel" and pet.desk_replans==1 and not pet.desk_route_points.is_empty(),"layout change replans along corners")
	var clear := true
	var legs: Array = [pet.desk_route]+pet.desk_route_points
	for i in 2000:
		tick(DT)
		clear = clear and not pet.desk_obstacle("bowl").has_point(app.desktop_foot())
		if pet.state!="desk_travel":
			break
	check(clear and original.distance_to(app.desktop_foot())<2.1,"actual feet avoid obstruction")
	safety.replan = legs
	reset_case("claude","screen","natural",false)
	eligible_probe()
	desk.area = Rect2i(w.position - Vector2i(20,15),w.size+Vector2i(40,30))
	tick(DT)
	check(pet.state=="idle" and not pet.stroll_start.is_finite() and app.desktop_foot()==origin,"area shrink cancels")
	desk.area = BOX

func intervention() -> void:
	for command in ["early","late","fixed","lock","reduced","quiet","nearby","pause","drag"]:
		reset_case("claude","screen","natural",false)
		if command in ["early","late"]:
			place_for_test("plant")
			at("plant",Vector2i(385,425))
		eligible_probe()
		var old: Vector2 = pet.desk_goal
		for i in (2 if command=="early" else 42):
			tick(DT)
		var foot: Vector2 = app.desktop_foot()
		var left: float = pet.remaining
		match command:
			"early","late":
				tap("plant")
				check(pet.desk_manual and pet.interaction_id=="plant" and pet.desk_goal!=old and not pet.stroll_start.is_finite(),command+" manual replaces")
				check(until("desk_observe",2400),command+" manual reaches actual object")
				check(until("idle",1000) and pet.stroll_recent.is_empty(),command+" no stale resume")
				continue
			"fixed": settings.pet_range = "fixed"
			"lock": settings.pet_locked = true
			"reduced": settings.reduced_motion = true
			"quiet": pet.life.activity = "quiet"
			"nearby": settings.pet_range = "nearby"
			"drag": pet.interrupt()
			"pause":
				pet.advance(120.0,false,true)
				pet.advance(120.0,true,false)
				check(pet.remaining==left and foot==app.desktop_foot(),"hide / motion lock do not consume route")
				check(until("idle",1800) and old.distance_to(app.desktop_foot())<2.1,"resume original walk")
				continue
		tick(DT)
		check(pet.state=="idle" and not pet.stroll_start.is_finite() and pet.stroll_recent.is_empty() and app.desktop_foot()==foot,command+" cancellation")

func simulate() -> void:
	await super.simulate()
	for row in matrix:
		check(row.zone_violations==0 and (row.range!="screen" or row.rejected.is_empty()),"real range and unblocked screen")
	for row in spatial:
		check(row.goal_met if row.range=="screen" else (row.zones.size()==1 and row.arrivals==10),"10 trips "+row.actor+" "+row.range)
	for actor in ACTORS:
		pose(actor)
	for key in [13,94,991,2121,67238,491]:
		trial_box(BOX,Vector2i(236,200),key)
	trial_box(Rect2i(-1890,-90,1850,1030),Vector2i(118,100),77,"fog")
	trial_box(Rect2i(40,60,2992,1764),Vector2i(472,400),222,"bigmouth")
	trial_box(Rect2i(-1050,0,1010,1820),Vector2i(236,200),321,"claude")
	trial_box(Rect2i(0,0,3840,2118),Vector2i(236,200),404,"longneck")
	barriers()
	intervention()
	result.variants = variants
	result.poses = poses
	result.safety = safety

# Normal wall time. Store only this test window, never screen pixels.
func record_native() -> void:
	reset_case("claude","screen","lively",false)
	var w: Window = app.companion_window
	var initial: Vector2i = w.position
	var origin: Vector2 = app.desktop_foot()
	var due: float = pet.scheduled.walk
	var t0 := Time.get_ticks_usec()
	var next_sample := 0.0
	var started := -1.0
	var stopped := -1.0
	var moved := -1.0
	var peak := 0.0
	var records := []
	var frames := []
	var frame_ids := []
	var gait_frames := []
	var first := -1
	var extents := Rect2i(Vector2i.ZERO, w.size)
	app.set_process(true)
	app.desktop_view.set_process(true)
	while true:
		await RenderingServer.frame_post_draw
		var s := (Time.get_ticks_usec()-t0)/1000000.0
		if s>93.0 or (stopped>=0.0 and s-stopped>=2.4):
			break
		if s<next_sample:
			continue
		next_sample = s+.065
		var delta := w.position-initial
		peak = maxf(peak,Vector2(delta).length())
		if started<0 and pet.state=="desk_travel":
			started = s
		if moved<0 and delta!=Vector2i.ZERO:
			moved = s
		if started>=0 and stopped<0 and pet.state=="idle":
			stopped = s
		var body: AnimatedSprite2D = pet.motion.body
		if body.animation==pet.walk_clip() and body.frame not in gait_frames:
			gait_frames.append(body.frame)
		var sample := records.size()
		records.append({"s":s,"state":pet.state,"delta":delta,"animation":body.animation,
			"frame":body.frame,"goal":pet.desk_goal,"flip":body.flip_h,"speed":pet.speed,
			"tilt":pet.motion.deformation_root.rotation})
		if s < due-2.0:
			continue
		if first<0:
			first = sample
		var image := w.get_texture().get_image()
		if image==null or image.get_size()!=w.size:
			check(false,"invalid native viewport")
			break
		image.convert(Image.FORMAT_RGBA8)
		extents = extents.merge(Rect2i(delta,w.size))
		frames.append(image.save_png_to_buffer())
		frame_ids.append(sample)
	app.set_process(false)
	app.desktop_view.set_process(false)
	check(peak>200 and stopped>moved and moved>started and started>due and gait_frames.size()>1,"native unforced stroll")
	extents = extents.grow(12)
	for i in frames.size():
		var index: int = frame_ids[i]
		if records[index].s < started-2.0:
			continue
		var screenshot := Image.create_empty(extents.size.x,extents.size.y,false,Image.FORMAT_RGBA8)
		screenshot.fill(Color("758a80"))
		var image := Image.new()
		check(image.load_png_from_buffer(frames[i])==OK,"decode native frame")
		screenshot.blend_rect(image,Rect2i(Vector2i.ZERO,w.size),records[index].delta-extents.position)
		check(screenshot.save_png(output.path_join("frame%04d.png"%index))==OK,"archive native frame")
		if i%12==0:
			await process_frame
	result={"start":started,"first_movement":moved,"stop":stopped,"peak":peak,"seed":KEY,"first_due":due,
		"origin":origin,"window":w.size,"work_area":desk.area,"frames":records,"walk_frames":gait_frames,"crop":extents}
