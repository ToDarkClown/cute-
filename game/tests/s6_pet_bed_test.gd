extends "res://tests/s6_pet_intent_test.gd"
## P07. Real app, temporary historical record and menu, never a player save.
## --visible optionally targets the test window using the P01 helper.
const OWNERS := ["claude", "bigmouth", "healer", "fog", "bell", "longneck", "deepseek", "mushroom"]
var facts := {}
var journeys := []
var prior := false

func furniture_button(name_cn: String) -> Button:
	for button_node in app.modal.find_children("*", "Button", true, false):
		for label in button_node.find_children("*", "Label", true, false):
			if label.text == name_cn:
				return button_node
	return null

func row_labels(row: Button) -> Array:
	var labels := []
	for label in row.find_children("*", "Label", true, false):
		labels.append(label.text)
	return labels

func menu_checks() -> void:
	var ui = app.s4_menu.pet_menu_ui()
	ui.furniture()
	var b := furniture_button("小床")
	check(b != null, "historical owner sees bed")
	if b == null:
		app.close_modal()
		return
	facts.menu = row_labels(b)
	facts.hint = b.tooltip_text
	check(facts.menu == ["小床","已摆放","收起"], "original name and action")
	check(b.tooltip_text == "桌面装饰" if prior else "小床" in b.tooltip_text and "单击" in b.tooltip_text, "accurate hint")
	b.pressed.emit()
	b = furniture_button("小床")
	check(b != null and row_labels(b) == ["小床","已拥有","摆放"] and not desk.placed("bed"), "stored via menu")
	if b != null:
		b.pressed.emit()
	check(desk.placed("bed") and "bed" in desk.windows and not app.modal_open, "placed via real menu")
	check("cushion" not in desk.windows, "no substitute")
	desk.store_piece("bed")
	camp.pet_life.furniture.erase("bed")
	var coins: int = app.model.state.profile.coins
	ui.furniture()
	facts.unowned_hidden = furniture_button("小床") == null
	check(facts.unowned_hidden and furniture_button("软垫") != null, "unowned bed hidden, cushion remains")
	app.close_modal()
	check(not app.model.camp_goals.buy_furniture("bed").is_empty() and coins == app.model.state.profile.coins, "retired not for sale")
	desk.place("bed")
	check("bed" not in desk.windows and "bed" not in camp.pet_life.furniture, "cannot grant by placement")
	camp.pet_life.furniture.append("bed")
	desk.place("bed")

func prep(dpi := 192) -> void:
	pet.interrupt()
	settings.pet_range = "nearby"
	settings.pet_locked = false
	settings.reduced_motion = false
	app.clear_notice()
	camp.sleep = false
	app.model.camp_goals.animate("idle")
	pet.rng.seed = 7441
	pet.cooldowns.clear()
	pet.facing = 1
	pet.offset = 0
	pet.ground_depth = 0
	desk.cooldowns.clear()
	desk.advance(.28)
	if DisplayServer.get_name() == "headless":
		desk.area = AREA
		desk._set_display_dpi(dpi)
		for id in desk.windows:
			desk.windows[id].size = Vector2i(Vector2(desk.ART[id][1]) * desk.factor)
	app.companion_window.position = desk.area.position + Vector2i(160,165)
	app.pet_anchor = app.desktop_foot()
	app.companion_window.position -= Vector2i(16,0)
	at("bed", desk.area.position + Vector2i(318,334 - roundi(desk.windows.bed.size.y * .9)))

func historical_click() -> void:
	prep()
	var start: Vector2 = app.desktop_foot()
	facts.window = desk.windows.bed.size
	facts.position = desk.windows.bed.position
	facts.start = start
	facts.manual = desk.available("bed", true)
	facts.auto = desk.available("bed", false)
	check(facts.manual != prior and not facts.auto and pet.preferred_desk_piece(true).is_empty(), "hand only")
	tap("bed")
	facts.result = pet.state
	check(pet.state == ("idle" if prior else "desk_travel"), "bed release")
	if prior:
		pet.advance(.1,false,false)
		check(start == app.desktop_foot() and pet.interaction_id.is_empty(), "baseline stayed still")
	else:
		check(until("desk_sleep") and pet.interaction_id == "bed", "bed gets its own visit")
		check(until("idle",1200), "wake and leave")

func select_pet(id: String) -> void:
	app.model.camp_goals.select_actor(id)
	app.desktop_view.refresh()
	pet = app.desktop_view.pet_life
	check(pet.actor == id, id + " selected")

func spacing(ticks: int) -> void:
	for n in ticks:
		pet.advance(DT, false, false)
		app.desktop_view.update_pet_facing(DT)
		desk.advance(DT)

func bed_shot(image: Image, size: Vector2i, row: int, left: int) -> void:
	await RenderingServer.frame_post_draw
	var pos := Vector2i(row % 2, row / 2) * size
	var start: Vector2i = desk.windows.bed.position - Vector2i(left, 40)
	var frame := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	frame.fill(Color("748679"))
	for w: Window in [desk.windows.bed,app.companion_window]:
		var im := w.get_texture().get_image()
		check(im != null and im.get_size() == w.size, "native viewport extent")
		if im != null:
			im.convert(Image.FORMAT_RGBA8)
			frame.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), w.position - start)
	image.blit_rect(frame,Rect2i(Vector2i.ZERO,size),pos)

func native_bed(folder: String) -> void:
	var helper := native_click_helper()
	var python := OS.get_environment("P01_PYTHON")
	check(OS.get_name()=="Windows" and not python.is_empty() and not helper.is_empty(), "test process helper")
	if not failures.is_empty():
		return
	prep()
	var w: Window = desk.windows.bed
	w.window_input.connect(receipt)
	var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,w.get_window_id())
	await process_frame
	var log := []
	var ok := OS.execute(python,["-B",helper,str(OS.get_process_id()),str(handle)],log,true,false)
	for n in 12:
		await RenderingServer.frame_post_draw
		if released_at > 0:
			break
	check(ok == 0 and pressed_at > 0 and released_at >= pressed_at, "Win32 targeted press/release")
	facts.result = pet.state
	facts.position = w.position
	facts.start = app.desktop_foot()
	facts.window = w.size
	check(pet.state == ("idle" if prior else "desk_travel"), "native launch")
	if not failures.is_empty():
		return
	var atlas := Image.create_empty(760,540,false,Image.FORMAT_RGBA8)
	var tick := 0
	for t in [0,64,88,140,505,696]:
		spacing(t - tick)
		tick = t
		await bed_shot(atlas, Vector2i(380,180), journeys.size(), 127)
		journeys.append([tick*DT, pet.state, pet.interaction_id, app.desktop_foot(), pet.motion.body.animation])
	check(atlas.save_png(folder.path_join("visit.png")) == OK, "save Win32 sequence")
	if prior:
		return
	check(pet.state == "idle" and journeys[3][1] == "desk_sleep" and journeys[4][1] == "desk_wake", "natural sleep, wake and leave")
	var poses := Image.create_empty(520,720,false,Image.FORMAT_RGBA8)
	for k in OWNERS.size():
		select_pet(OWNERS[k])
		prep()
		tap("bed")
		check(until("desk_sleep") and pet.interaction_id == "bed", "native owner pose")
		spacing(16)
		await bed_shot(poses, Vector2i(260,180), k, 12)
		pet.interrupt()
	check(poses.save_png(folder.path_join("owners.png")) == OK, "save native poses")

func visits() -> void:
	var inventory: Dictionary = app.model.state.profile.duplicate(true)
	for id in OWNERS:
		select_pet(id)
		var bond: int = pet.record.bond
		for dpi in [96,192]:
			for side in 3:
				prep(dpi)
				var label := "%s/%s/%s" % [id,dpi,side]
				var scale_factor := [1.0,.5,2.0][side] as float
				app.companion_window.size = Vector2i(Vector2(app.companion_window.content_scale_size) * scale_factor)
				at("bed",Vector2i(970,640))
				var entry: Vector2 = pet.desk_entries("bed")[side]
				var from: Vector2 = entry + [Vector2(-80,0),Vector2(80,0),Vector2(0,80)][side]
				app.companion_window.position = app.pet_position_for(from)
				app.pet_anchor = app.desktop_foot()
				var pad: Rect2 = desk.bounds("bed")
				var seat: Vector2 = pad.position + pad.size * Vector2(.5,35.0/64.0) + pet.fit.rest * scale_factor
				button("bed",true)
				desk.mouse_start -= Vector2i(side+1,0)
				desk.windows.bed.window_input.emit(InputEventMouseMotion.new())
				button("bed", false)
				check(pet.desk_manual and pet.desk_goal == entry and desk.bounds("bed") == pad, label + " micro click not placement")
				check(until("desk_board",600) and pet.interaction_id == "bed", label + " reach")
				check(until("desk_settle",50) and pet.motion.body.animation == &"sleep_start", label + " settle")
				check(until("desk_sleep",50) and pet.motion.body.animation == &"sleep_loop", label + " sleep")
				var foot: Vector2 = app.desktop_foot()
				var err := foot.distance_to(seat)
				check(err < 1 and not pet.desk_lip.visible and pet.motion.contact_alpha == 1.0, label + " mat, not cotton cushion")
				check(pet.remaining == 10.0, label + " old bed timing")
				for n in 3:
					tap("bed",true)
				check(is_equal_approx(pet.remaining,10-3*DT) and pet.state=="desk_sleep",label + " no rewind")
				spacing(80)
				check(foot == app.desktop_foot() and absf(pet.motion.lift) < .001,label + " supported")
				check(until("desk_wake",330) and pet.motion.body.animation == &"wake", label + " wake")
				check(until("desk_travel",60) and pet.leaving_cushion and pet.desk_goal == entry, label + " leaves via chosen door")
				check(until("idle",1600), label + " ends")
				var expected: Vector2 = app.pet_home() if not app.pet_can_reach(entry) else entry
				var gap: float = app.desktop_foot().distance_to(expected)
				check(gap < 2.1, label + " exit route: " + str([gap,app.desktop_foot(),expected,entry,app.pet_home(),app.toast.text]))
				check(not app.toast.visible,label + " exit clear")
				clean(label)
				check(bond == pet.record.bond and not camp.sleep and desk.cooldowns.is_empty(),label + " no rewards or cushion cooldown")
				journeys.append({"id":id,"dpi":dpi,"scale":scale_factor,"side":side,"err":err,"seat":foot,"gap":gap,"at":app.desktop_foot(),"entry":entry,"home":app.pet_home()})
	check(inventory == app.model.state.profile and camp.pet_life.furniture==["bed"],"lifecycle does not change profile or ownership")
	check(journeys.size()==48, "complete matrix")
	app.companion_window.size = app.companion_window.content_scale_size
	select_pet("claude")

func interventions() -> void:
	for kind in ["drag","store","move","wake","typing","locked","blocked","other","removed"]:
		if not desk.placed("bed"):
			desk.place("bed")
		prep()
		if kind in ["blocked","other"]:
			camp.pet_life.furniture.append("cushion")
			desk.place("cushion")
			prep()
			var point: Vector2 = pet.desk_seat("bed")
			if kind == "blocked":
				at("cushion",Vector2i(point - Vector2(desk.windows.cushion.size) * Vector2(.5,.86)))
			else:
				at("cushion", Vector2i(740,220))
		settings.pet_locked = kind == "locked"
		tap("bed")
		if kind in ["locked","blocked"]:
			check(app.toast.visible and pet.state == "idle", kind+" refusal")
		else:
			check(until("desk_sleep"),kind+" asleep")
			var seat: Vector2 = app.desktop_foot()
			match kind:
				"drag":
					button("bed",true)
					desk.mouse_start -= Vector2i(30,0)
					desk.windows.bed.window_input.emit(InputEventMouseMotion.new())
					button("bed",false)
					check(seat == app.desktop_foot(), "drag cancels")
				"store":
					desk.windows.bed.close_requested.emit()
					check(not desk.placed("bed") and "bed" in camp.pet_life.furniture, "stored and still owned")
				"move":
					at("bed",desk.windows.bed.position + Vector2i(42,0))
					spacing(1)
					check(seat == app.desktop_foot() and "小床" in app.toast.text, "moved bed not cushion")
				"wake":
					var ui = app.s4_menu.pet_menu_ui()
					ui.show_pet()
					var b := furniture_button("唤醒")
					check(b != null, "bed wake tile")
					if b != null:
						b.pressed.emit()
					check(not app.modal_open and pet.state=="desk_wake" and until("idle",650), "wake visit only")
				"typing":
					app.switch_mode("typing")
					check(desk.windows.is_empty(), "typing alone")
					app.switch_mode("pet")
					pet = app.desktop_view.pet_life
				"other":
					tap("cushion")
					check(until("desk_sleep",1100) and pet.desk_lip.visible and pet.interaction_id=="cushion", "bed to cushion")
					tap("bed")
					check(until("desk_sleep",1100) and not pet.desk_lip.visible and pet.interaction_id=="bed", "cushion to bed")
					pet.interrupt()
				"removed":
					camp.pet_life.furniture.erase("bed")
					spacing(1)
					check(not desk.available("bed",true),"stale window cannot visit")
					camp.pet_life.furniture.append("bed")
		clean(kind)
		check(not camp.sleep and pet.motion.contact_alpha==0.0,kind+" no residue")
		if kind in ["blocked","other"]:
			desk.store_piece("cushion")
			camp.pet_life.furniture.erase("cushion")
			camp.pet_life.desktop_furniture.erase("cushion")
	prep()
	check(app.flush_save() and app.store.save(app.model.state),"write migrated state")
	var saved: Dictionary = app.store.load_state()
	var saved_life: Dictionary = saved.camp.pet_life
	check(saved_life.furniture==["bed"] and saved_life.placed.is_empty() and saved_life.desktop_furniture.keys()==["bed"], "no alias substitution or new shop item")
	check(saved_life.desktop_furniture.bed == desk.placements().bed and not saved.camp.sleep,"saved bed position and awake camp")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size() < 2:
		quit(2)
		return
	prior = OS.get_environment("P07_RECORD_BASELINE") == "1"
	var visible := DisplayServer.get_name() != "headless"
	if visible:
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
	settings.reduced_motion = false
	settings.pet_range = "nearby"
	for id in OWNERS:
		if id not in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(id)
	app.model.camp_goals.select_actor("claude")
	camp.pet_life.furniture.assign(["bed"])
	camp.pet_life.mode = "free"
	camp.pet_life.activity = "natural"
	camp.pet_life.erase("desktop_furniture")
	camp.pet_life.placed = "bed"
	camp.pet_life.furniture_x = .75
	check(app.store.valid(app.model.state) and app.flush_save() and app.store.save(app.model.state), "legacy write")
	var restored: Dictionary = app.store.load_state()
	check(restored.camp.pet_life.placed == "bed" and restored.camp.pet_life.furniture == ["bed"], "legacy read")
	app.model.state = restored
	camp = restored.camp
	settings = restored.settings
	app.switch_mode("pet", Vector2i(160,165))
	await process_frame
	await process_frame
	app.set_process(false)
	app.desktop_view.set_process(false)
	desk = app.desk_furniture
	pet = app.desktop_view.pet_life
	facts.migrated = desk.placed("bed") and camp.pet_life.placed.is_empty()
	check(facts.migrated and desk.windows.keys() == ["bed"], "migration only bed")
	check(pet.Profiles.FURNITURE.bed.price == 35 and desk.ART.bed[0] == "rest_mat" and desk.ART.bed[1] == Vector2i(82,45), "unchanged inventory specification")
	if visible:
		await native_bed(args[0].get_base_dir())
	else:
		if not prior:
			# No preparatory move: check the exact migrated position first.
			desk.area = AREA
			var origin: Vector2i = app.companion_window.position
			var migrated: Vector2i = desk.windows.bed.position
			facts.initial_offset = migrated - origin
			check(facts.initial_offset == Vector2i(136,128), "historical .75 anchor, initial window geometry")
			tap("bed")
			check(until("desk_sleep") and pet.interaction_id == "bed", "original migration already usable")
			check(until("idle",1200) and desk.windows.bed.position == migrated, "migration position unchanged")
		menu_checks()
		historical_click()
		if not prior:
			visits()
			interventions()
	app.audio.stop_all()
	var report := FileAccess.open(args[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"history":facts,"journeys":journeys}, "\t"))
	report.close()
	print("P07 ", assertions, " checks; failures: ", failures.slice(0, 12), " history: ", facts)
	quit(0 if failures.is_empty() else 1)
