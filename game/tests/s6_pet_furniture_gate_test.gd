extends "res://tests/s6_pet_intent_test.gd"
## P08: physical desktop windows, simulated window signals and direct calls are
## three separate paths. The opt-in native helper can address this PID only.
const ITEMS := ["cushion","bowl","plant","music_box","bell_ball"]
const GOAL := {"cushion":"desk_sleep","bowl":"desk_eat","plant":"desk_observe","music_box":"desk_observe"}
const SAMPLE := {"near":39,"mid":225,"far":960}
var evidence := {}
var folder := ""
var live := false
var samples := 0
var slowest := 0.0

func tick(n: int = 1) -> void:
	for i in n:
		desk.advance(DT)
		pet.advance(DT, false, false)
		app.desktop_view.update_pet_facing(DT)

func prep_item(id: String, distance: int, dpi := 192) -> void:
	setup(distance,"nearby",dpi)
	# Clear, independent placements. Other real windows remain present.
	var x := 24
	for other: String in ITEMS:
		if other != id:
			at(other,desk.area.position+Vector2i(x,18))
			x += desk.windows[other].size.x + 16
	var margin: float = (pet.fit.footprint * .5 + 5) * app.desktop_view.window_factor()
	var spot: Vector2 = app.pet_home() + Vector2(distance + margin, -desk.windows[id].size.y * .9)
	at(id, Vector2i(spot.round()))
	check(desk.area.encloses(Rect2i(desk.bounds(id))) and desk.windows[id].visible, id+" available")
	pet.stop_furniture_music()
	app.update_audio_mix()

func balance() -> Dictionary:
	return {"coins":app.model.state.profile.coins, "materials":camp.materials.duplicate(true),
		"care":camp.companion_affection.duplicate(true), "actor":pet.record.duplicate(true),
		"rewards":pet.reward_cooldowns.duplicate(true), "inventory":camp.pet_life.furniture.duplicate()}

func sample_run(id: String, direct: bool, distance: int) -> void:
	prep_item(id,distance)
	var before := balance()
	var start: Vector2 = app.desktop_foot()
	var label := ("direct/" if direct else "signal/") + id + "/" + str(distance)
	if direct:
		pet.begin_desk_visit(id,true)
	else:
		tap(id)
	check(pet.state=="desk_travel" and pet.interaction_id==id and pet.desk_manual, label+" dispatch")
	var goal: Vector2 = pet.desk_goal
	var elapsed := 0
	var transitions := {}
	var refeed := false
	var retrigger := false
	var seen_plant := false
	var piece: Control = desk.windows[id].get_child(0)
	while elapsed < 12500:
		var stage: String = pet.state
		if stage not in transitions:
			transitions[stage] = elapsed * DT
		if stage == "idle":
			break
		if stage=="desk_eat" and piece.filled:
			refeed = true
		if stage=="desk_observe" and piece.effect>0:
			seen_plant = true
		if not direct and stage == GOAL[id] and not retrigger and id != "music_box":
			var remaining: float = pet.remaining
			for i in 3:
				tap(id)
			check(is_equal_approx(remaining,pet.remaining),label+" same command not restarted")
			retrigger = true
		tick()
		elapsed += 1
	check(GOAL[id] in transitions and "idle" in transitions,label+" full trip "+str(transitions))
	if id=="cushion":
		check(transitions.keys().slice(0,5)==["desk_travel","desk_board","desk_settle","desk_sleep","desk_wake"],label+" five phases")
	elif id=="bowl":
		check("desk_bowl_look" in transitions and not refeed and not piece.filled,label+" snack remains consumed")
		desk.advance(14.1)
		check(piece.filled and desk.bowl_refill_at==0,label+" free refill")
	else:
		check(seen_plant and piece.effect==0.0,label+" single gentle sway")
		if id=="music_box":
			check(not pet.furniture_music and not pet.furniture_player.playing,label+" melody stops")
	check(before==balance() and not camp.sleep,label+" no debit or prize")
	check(not app.toast.visible and app.pet_can_reach(app.desktop_foot()),label+" return legal "+app.toast.text)
	clean(label)
	trips.append({"label":label,"start":start,"entry":goal,"end":app.desktop_foot(),"states":transitions})

func sequence_bowl() -> void:
	prep_item("bowl",39)
	var amount := balance()
	tap("bowl")
	check(until("desk_eat") and until("idle"),"first free bite")
	var piece: Control = desk.windows.bowl.get_child(0)
	check(not piece.filled and desk.bowl_refill_at > desk.clock,"empty bowl timer")
	desk.advance(10.0)
	tap("bowl")
	check(until("desk_eat"),"another free snack after ten seconds")
	# The timer of the FIRST snack would now fire in the middle of the second.
	tick(120)
	check(pet.state=="desk_eat" and not piece.filled,"old refill must not restore food mid-meal")
	check(until("idle") and not piece.filled,"second meal leaves bowl empty")
	desk.advance(14.1)
	check(balance()==amount and piece.filled,"two meals still free without bond or rewards")

func tiny_returns() -> void:
	var bad := []
	for actor: String in app.model.s5.companions:
		app.model.camp_goals.select_actor(actor)
		app.desktop_view.refresh()
		pet = app.desktop_view.pet_life
		check(pet.actor==actor, actor+" selected")
		for dpi in [96,192]:
			for id: String in ["cushion","bowl","plant","music_box"]:
				prep_item(id,80,dpi)
				app.companion_window.size = Vector2i(Vector2(app.companion_window.content_scale_size) * .5)
				at(id,Vector2i(970,640))
				var entry: Vector2 = pet.desk_entries(id)[1]
				app.companion_window.position = app.pet_position_for(entry + Vector2(80,0))
				app.pet_anchor = app.desktop_foot()
				var label := "%s/%d/%s" % [actor,dpi,id]
				tap(id)
				check(until(GOAL[id],1200),label+" tiny reach")
				if id=="cushion":
					pet.wake_desk_nap()
				var ok := until("idle",1800)
				if not ok or app.toast.visible or not app.pet_can_reach(app.desktop_foot()):
					bad.append([label,entry,app.desktop_foot(),app.toast.text])
				check(ok and not app.toast.visible and app.pet_can_reach(app.desktop_foot()),label+" tiny return")
	evidence.half_scale_failed = bad
	app.companion_window.size = app.companion_window.content_scale_size
	app.model.camp_goals.select_actor("claude")
	app.desktop_view.refresh()
	pet = app.desktop_view.pet_life

func ball_and_music() -> void:
	for dpi in [96,192]:
		for side in [1,-1]:
			prep_item("bell_ball",39,dpi)
			var w: Window = desk.windows.bell_ball
			if side == -1:
				at("bell_ball",Vector2i(desk.area.end.x-w.size.x-5,500))
			var pos := w.position
			var angle: float = w.get_child(0).ball.angle
			tap("bell_ball")
			check(desk.rolled=="bell_ball" and pet.state=="idle","one directed roll, no visit")
			tick(42)
			var delta: int = (w.position.x-pos.x)*side
			check(delta > 0 and delta < 40 * desk.factor and w.position.y==pos.y and w.get_child(0).ball.angle!=angle,"visible bounded motion")
			check(desk.rolled=="" and desk.placements().bell_ball.position==[w.position.x,w.position.y],"save at rest only")
			pos = w.position
			desk.advance(2.0)
			check(w.position == pos, "no second player roll")
	prep_item("bell_ball",39)
	tap("bell_ball")
	desk.advance(DT)
	var stop_pos: Vector2i = desk.windows.bell_ball.position
	settings.reduced_motion = true
	desk.advance(DT)
	check(desk.rolled=="" and desk.windows.bell_ball.position==stop_pos,"motion preference stops an active roll")
	tap("bell_ball")
	check(desk.rolled=="" and app.toast.visible and "减少动作" in app.toast.text,"reduced motion explains no roll")
	prep_item("music_box",39)
	for n in 10:
		tap("music_box")
		tick()
		check(pet.furniture_music==(n%2==0) and not pet.furniture_player.playing, "one toggle per click while muted")
	tap("music_box")
	tick(160)
	check(not pet.furniture_music and pet.furniture_note==pet.MELODY.size(),"one melody then automatic stop")
	tap("music_box")
	check(pet.furniture_music,"restart")
	desk.store_piece("music_box")
	check(not pet.furniture_music and pet.state=="idle","storage stops melody")
	desk.place("music_box")

func shot(id: String, file: String) -> void:
	await RenderingServer.frame_post_draw
	var w: Window = desk.windows[id]
	var pet_window: Window = app.companion_window
	var canvas := Rect2i(w.position,w.size).merge(Rect2i(pet_window.position,pet_window.size)).grow(8)
	var image := Image.create_empty(canvas.size.x,canvas.size.y,false,Image.FORMAT_RGBA8)
	image.fill(Color("748679"))
	var layers: Array[Window] = [w,pet_window]
	if file=="restriction-blocked":
		layers.insert(1,desk.windows.plant)
	for layer: Window in layers:
		var texture := layer.get_texture().get_image()
		check(texture!=null and texture.get_size()==layer.size,"own viewport exists "+file)
		if texture==null:
			return
		texture.convert(Image.FORMAT_RGBA8)
		image.blend_rect(texture,Rect2i(Vector2i.ZERO,layer.size),layer.position-canvas.position)
	check(image.save_png(folder.path_join(file+".png"))==OK,"own viewport composite "+file)

func send_click(id: String, label: String, valid := true) -> bool:
	var w: Window = desk.windows[id]
	var helper := native_click_helper()
	var python := OS.get_environment("P01_PYTHON")
	var hwnd := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,w.get_window_id())
	if OS.get_name()!="Windows" or python.is_empty() or helper.is_empty() or hwnd==0:
		check(false,"Win32 helper or native handle missing")
		return false
	await process_frame
	await RenderingServer.frame_post_draw
	var before := w.get_texture().get_image()
	var pos := w.position
	if not w.window_input.is_connected(receipt):
		w.window_input.connect(receipt)
	pressed_at = 0
	released_at = 0
	var log := []
	var code := OS.execute(python,["-B",helper,str(OS.get_process_id()),str(hwnd)],log,true,false)
	for frame in 12:
		await RenderingServer.frame_post_draw
		if released_at>0:
			break
	if id=="bell_ball" and valid:
		# The first visible response is the fresh ball position, not a flash.
		desk.advance(DT)
		await RenderingServer.frame_post_draw
	var end := Time.get_ticks_usec()
	var received: bool = code==0 and pressed_at>0 and released_at>=pressed_at and desk.grabbed==""
	check(received,label+" directed native press+release")
	if not received:
		return false
	var row := {"id":id,"label":label,"valid":valid,"state":pet.state,
		"press_ms":(end-pressed_at)/1000.0,"release_ms":(end-released_at)/1000.0,
		"position":pos,"window":w.size,"notice":app.toast.text}
	if valid:
		var changed := 0
		var after := w.get_texture().get_image()
		for y in before.get_height():
			for x in before.get_width():
				if before.get_pixel(x,y)!=after.get_pixel(x,y):
					changed+=1
		row.changed_pixels = changed
		row.moved = pos!=w.position
		var responded: bool = (row.moved and desk.rolled==id) if id=="bell_ball" else (
			changed>100 and w.get_child(0).flash_left>0 and pet.desk_manual and pet.interaction_id==id)
		check(responded,label+" visibly responded")
		if responded:
			samples += 1
			slowest = maxf(slowest,row.release_ms)
	native_samples.append(row)
	return true

func defect_shots(baseline: bool) -> void:
	prep_item("bowl",39)
	if not await send_click("bowl","bite_1"):
		return
	check(until("desk_eat") and until("idle"),"first meal ends")
	desk.advance(10)
	if not await send_click("bowl","bite_2"):
		return
	check(until("desk_eat"),"second meal starts")
	tick(120)
	var full: bool = desk.windows.bowl.get_child(0).filled
	check(pet.state=="desk_eat" and full==baseline,"mid-bite timer")
	evidence.refill_during_meal = full
	await shot("bowl","repeated-meal")
	check(until("idle"),"second meal ends")
	desk.advance(14.1)
	prep_item("bell_ball",39)
	settings.reduced_motion = true
	if not await send_click("bell_ball","no_motion",false):
		return
	evidence.ball_message = app.toast.text
	check(desk.rolled=="" and ("减少动作" in app.toast.text)!=baseline,"motion restriction")
	await shot("bell_ball","reduced-ball")
	settings.reduced_motion = false
	app.model.camp_goals.select_actor("fog")
	app.desktop_view.refresh()
	pet = app.desktop_view.pet_life
	prep_item("cushion",80)
	app.companion_window.size = Vector2i(Vector2(app.companion_window.content_scale_size)*.5)
	at("cushion",desk.area.position+Vector2i(542,412))
	var entry: Vector2 = pet.desk_entries("cushion")[1]
	app.companion_window.position = app.pet_position_for(entry+Vector2(80,0))
	app.pet_anchor = app.desktop_foot()
	if not await send_click("cushion","fog_right"):
		return
	check(until("desk_sleep",1200),"fog sleeps before exit")
	pet.wake_desk_nap()
	check(until("idle",1800),"fog exit")
	evidence.fog_exit = {"toast":app.toast.text,"end":app.desktop_foot(),"home":app.pet_home(),"scale":app.desktop_view.window_factor(),"entry":entry}
	if not baseline:
		check(not app.toast.visible and app.pet_can_reach(app.desktop_foot()),"small right exit")
	await shot("cushion","right-exit")

func realtime_sleep(label: String) -> void:
	prep_item("cushion",SAMPLE[label])
	if not await send_click("cushion",label):
		return
	var row := {"label":label,"foot":app.desktop_foot(),"entry":pet.desk_goal,"seat":pet.desk_seat()}
	var start := released_at
	app.set_process(true)
	app.desktop_view.set_process(true)
	while Time.get_ticks_usec()-start < 36_000_000:
		await process_frame
		if pet.state not in row:
			row[pet.state] = (Time.get_ticks_usec()-start)/1000000.0
		if pet.state=="desk_sleep" or pet.state=="idle":
			break
	app.set_process(false)
	app.desktop_view.set_process(false)
	var asleep: bool = pet.state=="desk_sleep" and pet.desk_lip.visible and pet.motion.body.animation==&"sleep_loop"
	check(asleep and row.has("desk_board") and row.has("desk_settle"),label+" live trip, no acceleration")
	row.sleep_foot = app.desktop_foot()
	if not asleep:
		trips.append(row)
		await shot("cushion",label+"-error")
		return
	await shot("cushion",label+"-sleep")
	if label=="far":
		var remaining: float = pet.remaining
		var burst := Time.get_ticks_usec()
		app.set_process(true)
		app.desktop_view.set_process(true)
		for n in 10:
			# Wait out a single .24 s highlight to compare genuinely redrawn pixels.
			await create_timer(.29).timeout
			if not await send_click("cushion","repeat_"+str(n+1)):
				app.set_process(false)
				app.desktop_view.set_process(false)
				return
			check(pet.state=="desk_sleep" and pet.remaining<remaining,"tap keeps running sleep clock")
			remaining = pet.remaining
		app.set_process(false)
		app.desktop_view.set_process(false)
		evidence.burst_seconds = (Time.get_ticks_usec()-burst)/1000000.0
	pet.wake_desk_nap()
	row.depart_at = pet.clock
	check(until("idle",2600) and app.pet_can_reach(app.desktop_foot()) and not app.toast.visible,label+" scripted departure")
	row.depart_seconds = pet.clock - row.depart_at
	row.erase("depart_at")
	row.finish = pet.state
	row.end = app.desktop_foot()
	trips.append(row)

func native_suite() -> void:
	evidence.screen = desk.area
	evidence.factor = desk.factor
	if OS.get_environment("P08_RECORD_BASELINE")=="1":
		await defect_shots(true)
		return
	for label in SAMPLE:
		await realtime_sleep(label)
		if not failures.is_empty():
			return
	var amount := balance()
	for id: String in ["bowl","plant","music_box","bell_ball"]:
		prep_item(id,39)
		var start: Vector2i = desk.windows[id].position
		if not await send_click(id,id):
			return
		match id:
			"bowl":
				check(until("desk_eat") and not desk.windows.bowl.get_child(0).filled,"real free bite")
				await shot(id,"eat")
			"plant":
				check(until("desk_observe") and desk.windows.plant.get_child(0).effect>0,"notice plant")
				tick(10)
				await shot(id,"observe")
			"music_box":
				tick(12)
				check(pet.furniture_music and pet.furniture_note==1 and not pet.furniture_player.playing,"on, with mute preserved")
				if not await send_click(id,"off"):
					return
				check(not pet.furniture_music and not pet.furniture_player.playing,"off, one tap")
				check(until("desk_observe"),"box observation")
				await shot(id,"listen")
			"bell_ball":
				tick(14)
				await shot(id,"rolling")
				tick(32)
				var delta: float = Vector2(desk.windows[id].position-start).length()
				check(delta>0 and delta<40*desk.factor and desk.rolled=="" and pet.state=="idle","finite roll, no player chase")
				evidence.roll_px = delta
		check(until("idle") and not app.toast.visible,id+" ends")
		native_samples.back().final = pet.state
		if id=="bowl":
			desk.advance(14.1)
	check(amount==balance(),"free snack and observations do not issue prizes")
	for mode in ["locked","fixed","reduced","sleep","blocked"]:
		prep_item("cushion",225)
		match mode:
			"locked": settings.pet_locked = true
			"fixed": settings.pet_range = "fixed"
			"reduced": settings.reduced_motion = true
			"sleep": camp.sleep = true
			"blocked": at("plant",Vector2i(pet.desk_seat()-Vector2(desk.windows.plant.size)*Vector2(.5,.9)))
		if not await send_click("cushion",mode,false):
			return
		var reason: String = {"locked":"锁定","fixed":"固定","reduced":"减少动作","sleep":"唤醒","blocked":"挡住"}[mode]
		check(app.toast.visible and reason in app.toast.text and not pet.desk_manual and not app.modal_open,mode+" reason")
		notices[mode] = app.toast.text
		await shot("cushion","restriction-"+mode)
	await defect_shots(false)
	check(samples==21,"native 3 approaches + 10 repeat taps + 5 item taps + 3 defect controls")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size() < 2:
		quit(2)
		return
	folder = args[0].get_base_dir()
	live = DisplayServer.get_name()!="headless"
	if live:
		root.unfocusable = true
		root.mode = Window.MODE_MINIMIZED
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	camp = app.model.state.camp
	settings = app.model.state.settings
	settings.pet_scale = 1.0
	settings.pet_fullscreen_hide = false
	settings.pet_locked = false
	settings.pet_mute = true
	settings.global_mute = true
	settings.reduced_motion = false
	settings.pet_range = "nearby"
	for actor in app.model.s5.companions:
		if actor not in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(actor)
	app.model.camp_goals.select_actor("claude")
	camp.pet_life.furniture.assign(ITEMS)
	if "bell_ball" not in camp.companion_affection.toys:
		camp.companion_affection.toys.append("bell_ball")
	camp.pet_life.mode = "free"
	camp.pet_life.activity = "natural"
	app.switch_mode("pet",Vector2i(160,165))
	await process_frame
	await process_frame
	app.set_process(false)
	app.desktop_view.set_process(false)
	desk = app.desk_furniture
	pet = app.desktop_view.pet_life
	for id in ITEMS:
		desk.place(id)
	if live:
		await native_suite()
	else:
		for direct in [true,false]:
			for d in SAMPLE.values():
				for item in GOAL:
					sample_run(item,direct,d)
		sequence_bowl()
		ball_and_music()
		blocked()
		tiny_returns()
	app.audio.stop_all()
	var report := FileAccess.open(args[0],FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"details":evidence,
		"trips":trips,"rejections":notices,"native":native_samples,"valid_native":samples,"worst_ms":slowest},"\t"))
	report.close()
	print("P08 ",assertions," checks; failures ",failures.slice(0,16)," native valid ",samples," worst ",slowest)
	quit(0 if failures.is_empty() else 1)
