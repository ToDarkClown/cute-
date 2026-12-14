extends "observe.gd"
## P11b-e: one interaction at a time, only one item present.
const ORDER := ["plant","bowl","cushion","music_box"]
var report := []
var single := OS.get_environment("P11_PIECE")
var before_pose := OS.get_environment("P11_COMPARE")=="1"

func test_purpose(id: String, actor: String, mode: String) -> void:
	var manual := mode=="tap"
	var policy := "nearby" if mode=="nearby" else "screen"
	var label := id+"/"+actor+"/"+mode
	prepare_piece(id,actor,policy,-1 if manual else 1,30)
	var home: Vector2 = app.pet_home()
	var before := balance()
	var art: Control = desk.windows[id].get_child(0)
	if manual:
		tap(id)
	else:
		tick(DT)
	check(pet.state=="desk_travel" and pet.interaction_id==id and pet.desk_manual==manual,label+" first dispatch")
	var phases := []
	var times := []
	var clips := []
	var advancing := 0
	var motion := 0.0
	var awake := true
	var lip := false
	var peak := 0.0
	var rock := 0.0
	var low := 0.0
	var high := 0.0
	var front := 0
	var notes := []
	var filled := true
	var near := true
	var home_grounded := true
	var wrong_audio := false
	var moving_pose := 0
	var looking := 0
	for j in 11500:
		var phase: String = pet.state
		if phases.is_empty() or phases[-1]!=phase:
			phases.append(phase)
			times.append(snappedf(pet.clock,.001))
		if phase=="idle":
			break
		var anim: String = str(pet.motion.body.animation)
		if phase=="desk_eat" or phase in ["desk_settle","desk_sleep","desk_wake"]:
			if not anim in clips:
				clips.append(anim)
		if phase=="desk_observe":
			if art.effect>0:
				front+=1
			var tilt: float = pet.motion.deformation_root.rotation*pet.facing
			low=minf(low,tilt)
			high=maxf(high,tilt)
			rock=maxf(rock,art.effect)
			if absf(tilt)>.02:
				moving_pose+=1
			if pet.facing==(-1 if manual else 1):
				looking+=1
		if phase=="desk_sleep":
			lip=lip or pet.desk_lip.visible
		if phase=="desk_bowl_look":
			filled=filled and art.filled
		if phase=="desk_eat":
			filled=filled and not art.filled
		if pet.furniture_music and pet.furniture_note>0 and pet.furniture_note not in notes:
			notes.append(int(pet.furniture_note))
		wrong_audio=wrong_audio or pet.furniture_player.playing
		awake=awake and not camp.sleep
		var from: Vector2 = app.desktop_foot()
		tick(DT)
		var point: Vector2 = app.desktop_foot()
		if phase=="desk_travel" and point!=from:
			advancing+=1
			motion+=from.distance_to(point)
		if phase=="desk_observe":
			home_grounded = home_grounded and point==from
		peak=maxf(peak,home.distance_to(point))
		near=near and app.pet_can_reach(point)
	report.append({"piece":id,"actor":actor,"input":mode,"phases":phases,"times":times,
		"clips":clips,"steps":advancing,"walk":motion,"peak":peak,"sway":rock,"look_ticks":looking,
		"tilted_ticks":moving_pose,"low":low,"high":high,"notes":notes,"lip":lip})
	check(advancing>3 and motion>8 and near and home==app.pet_home(),label+" real legal movement")
	check(awake and balance()==before,label+" no camp sleep, spending or rewards")
	check(is_equal_approx(float(desk.cooldowns.get(id,0))-desk.clock,float(desk.USE[id].cooldown)),label+" original cooldown")
	check(not wrong_audio and not pet.furniture_music,label+" silent, music ends")
	match id:
		"plant","music_box":
			check(phases==["desk_travel","desk_observe","idle"] and front>0 and looking>=front and home_grounded,label+" stopped to observe")
			check(rock>1.8 and art.effect==0,label+" furniture has a response")
			check(notes==([1,2,3,4,5,6] if id=="music_box" and manual else []),label+" only one requested melody")
			if not before_pose:
				check(high>.04 and moving_pose>12,label+" visible attention")
				if id=="music_box" and manual:
					check(low<-.01,label+" pulse with active notes")
				check(is_zero_approx(pet.motion.deformation_root.rotation),label+" pose reset")
		"bowl":
			check(phases==["desk_travel","desk_bowl_look","desk_eat","idle"] and filled,label+" full snack only before eating")
			check("eat" in clips or "eat_no_ball" in clips,label+" eating animation")
			desk.advance(13.9)
			check(not art.filled,label+" no early refill")
			desk.advance(.2)
			check(art.filled and desk.bowl_refill_at==0,label+" one free refill")
		"cushion":
			check(phases==["desk_travel","desk_board","desk_settle","desk_sleep","desk_wake","desk_travel","idle"],label+" full natural nap")
			check(lip and "sleep_loop" in clips and "wake" in clips,label+" sleep and wake animation on cushion")
	clean(label)

func check_attention_exit(id: String) -> void:
	for event in ["reduced","store","lock","mode","cancel"]:
		prepare_piece(id)
		tick(DT)
		check(until("desk_observe"),"arrival before "+event)
		for j in 23:
			tick(DT)
		check(absf(pet.motion.deformation_root.rotation)>.02,"attention before "+event)
		match event:
			"reduced": settings.reduced_motion=true
			"store": desk.store_piece(id)
			"lock": settings.pet_locked=true
			"mode": pet.set_mode("focus")
			"cancel": pet.interrupt()
		tick(DT)
		check(pet.state!="desk_observe" and pet.interaction_id=="" and is_zero_approx(pet.motion.deformation_root.rotation),id+" release "+event)
		pet.set_mode("free")

func simulate() -> void:
	check(single.is_empty() or single in ORDER,"piece specified")
	for id in ORDER:
		if not single.is_empty() and id!=single:
			continue
		for actor in ACTORS:
			for mode in ["nearby","screen","tap"]:
				test_purpose(id,actor,mode)
			await process_frame
		if not before_pose and id in ["plant","music_box"]:
			check_attention_exit(id)
		print("P11 ",id,": ",report.size()," checked; errors ",failures.size())
	result={"purposes":report,"before":before_pose}

func record_native() -> void:
	var records := []
	var segments := []
	for id in ORDER:
		prepare_piece(id,"claude","screen",1,36)
		await process_frame
		await RenderingServer.frame_post_draw
		var w: Window = app.companion_window
		var obj: Window = desk.windows[id]
		var canvas := Rect2i(w.position-Vector2i(32,56),w.size+Vector2i(320,120))
		var frames := []
		var first := records.size()
		var transition := []
		var last := ""
		var next := 0.0
		var start: Vector2 = app.desktop_foot()
		var began := false
		var sleep_at := -1.0
		var wake_request := -1.0
		var end := -1.0
		var peak := 0.0
		var tilt_max := 0.0
		var tilt_min := 0.0
		if id=="music_box":
			tap(id)
		var t0 := Time.get_ticks_usec()
		app.set_process(true)
		app.desktop_view.set_process(true)
		while true:
			await RenderingServer.frame_post_draw
			var t := (Time.get_ticks_usec()-t0)/1000000.0
			if t>17.0 or (end>=0.0 and t-end>=.45):
				break
			if pet.state!="idle":
				began=true
			elif began and end<0:
				end=t
			if t<next and pet.state==last:
				continue
			next=t+.045
			if pet.state!=last:
				last=pet.state
				transition.append(last)
			if last=="desk_sleep" and sleep_at<0:
				sleep_at=t
			var body := w.get_texture().get_image()
			var prop := obj.get_texture().get_image()
			if body==null or prop==null or body.get_size()!=w.size or prop.get_size()!=obj.size:
				check(false,"invalid viewport "+id)
				break
			body.convert(Image.FORMAT_RGBA8)
			prop.convert(Image.FORMAT_RGBA8)
			var image := Image.create_empty(canvas.size.x,canvas.size.y,false,Image.FORMAT_RGBA8)
			image.fill(Color("758a80"))
			image.blend_rect(prop,Rect2i(Vector2i.ZERO,obj.size),obj.position-canvas.position)
			image.blend_rect(body,Rect2i(Vector2i.ZERO,w.size),w.position-canvas.position)
			peak=maxf(peak,start.distance_to(app.desktop_foot()))
			var tilt: float = pet.motion.deformation_root.rotation
			if last=="desk_observe":
				tilt_max=maxf(tilt_max,tilt)
				tilt_min=minf(tilt_min,tilt)
			records.append({"s":t,"piece":id,"state":pet.state,"foot":app.desktop_foot(),"tilt":tilt,
				"music":pet.furniture_music,"note":pet.furniture_note,"sway":obj.get_child(0).effect,
				"filled":obj.get_child(0).filled,"frame":pet.motion.body.frame,"clip":pet.motion.body.animation})
			frames.append(image.save_png_to_buffer())
			if last=="desk_sleep" and wake_request<0 and t-sleep_at>1.6:
				wake_request=t
				pet.wake_desk_nap()
		app.set_process(false)
		app.desktop_view.set_process(false)
		check(peak>12 and end>0 and transition.has("desk_travel"),"real movement and return "+id)
		match id:
			"plant": check(tilt_max>.04 and transition.has("desk_observe"),"leaf response")
			"bowl": check(transition.has("desk_eat") and not obj.get_child(0).filled,"snack")
			"cushion": check(wake_request>0 and transition.has("desk_wake"),"sleep and wake")
			"music_box": check(tilt_max>.04 and tilt_min<-.01 and not pet.furniture_music,"one muted melody")
		for i in frames.size():
			var file := FileAccess.open(output.path_join("frame%04d.png"%(first+i)),FileAccess.WRITE)
			check(file!=null and file.store_buffer(frames[i]),"store own viewport")
			file.close()
		segments.append({"piece":id,"first":first,"last":records.size(),"states":transition,
			"peak":peak,"end":end,"wake_request":wake_request,"min":tilt_min,"max":tilt_max})
		print("P11 ",id,": ",transition," errors ",failures.size())
	result={"frames":records,"segments":segments}
