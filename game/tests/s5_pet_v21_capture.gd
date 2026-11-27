extends SceneTree

var app: Node
var view: Control
var win: Window
var pet: Node2D
var output: String
var recordings := {}
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var report_path := OS.get_cmdline_user_args()[0]
	output = report_path.get_base_dir().path_join("pet_v21_recording")
	DirAccess.make_dir_recursive_absolute(output)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://pet_v21_recording"
	root.add_child(app)
	var camp: Dictionary = app.model.state.camp
	for actor in app.model.s5.companions:
		if actor not in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(actor)
	app.model.camp_goals.select_actor("claude")
	app.switch_mode("pet")
	view = app.desktop_view
	win = app.companion_window
	win.gui_disable_input = true
	var area := DisplayServer.screen_get_usable_rect(win.current_screen)
	win.position = area.position + Vector2i(70, 90)
	pet = view.pet_life
	pet.life.activity = "quiet"
	pet.scheduled.blink = pet.clock + .65
	await take("idle", 42)
	pet.offset = -24.0
	pet.target = 34.0
	pet.enter("walk", 5.0)
	await take("walk", 54)
	if absf(pet.offset - 34.0) > 1.0 or pet.state != "idle":
		failures.append("walk did not arrive and settle")
	view.interact("pet")
	await take("stroke", 49)
	view.feed_selected("snack")
	if camp.life_clip != "eat" or view.sprite.animation != &"eat":
		failures.append("feeding did not begin on the audited eating clip")
	await take("eat", 42)
	if camp.life_clip != "idle":
		failures.append("eating did not return to idle")
	var start := win.position
	view.pressed = true
	view.dragging = true
	view.window_down = start
	app.model.camp_goals.animate("held")
	await take("drag", 30, func(index: int):
		var displacement := Vector2i(index * 3, -mini(index, 14))
		view.down = DisplayServer.mouse_get_position() - displacement
	)
	if win.position.distance_to(start) < 65:
		failures.append("drag failed to move the native window")
	view.cancel_character_gesture()
	await take("land", 36)
	if pet.motion.falling or absf(pet.motion.lift) > .1:
		failures.append("drop never settles")

	camp.pet_life.furniture.assign(["cushion", "plant", "music_box"])
	for actor in app.model.s5.companions:
		var previous: WeakRef = weakref(view.pet_life)
		var previous_actor: String = view.pet_life.actor
		app.model.camp_goals.select_actor(actor)
		view.refresh()
		await process_frame
		await process_frame
		pet = view.pet_life
		if previous_actor != actor and previous.get_ref() != null:
			failures.append("old pet node survived switching to " + actor)
		pet.life.activity = "quiet"
		for id in ["cushion", "plant", "music_box"]:
			app.model.camp_goals.animate("idle")
			pet.offset = 0.0
			pet.show_furniture(id)
			pet.begin_furniture(true)
			var expected: String = pet.Profiles.FURNITURE[id].action
			for i in 160:
				pet.advance(.04, false, false)
				if pet.state == expected:
					break
			if pet.state != expected or pet.furniture.id != id:
				failures.append(actor + " did not complete approach to " + id)
			for i in 16:
				pet.advance(.04, false, false)
			if id == "cushion" and (pet.seat_lift > -6.0 or pet.motion.draw_shadow):
				failures.append(actor + " is not grounded on the cushion")
			await RenderingServer.frame_post_draw
			win.get_texture().get_image().save_png(output.path_join(actor + "_" + id + ".png"))
		pet.remove_prop(true)
	var out := FileAccess.open(report_path, FileAccess.WRITE)
	out.store_string(JSON.stringify({"failures":failures, "recordings":recordings}))
	out.close()
	print(JSON.stringify({"failures":failures, "recordings":recordings.size()}))
	quit(0 if failures.is_empty() else 1)

func take(name: String, count: int, step: Callable = Callable()) -> void:
	var folder := output.path_join(name)
	DirAccess.make_dir_recursive_absolute(folder)
	var origin := win.position
	var positions := []
	for index in count:
		if step.is_valid():
			step.call(index)
		await create_timer(1.0 / 24.0).timeout
		await RenderingServer.frame_post_draw
		win.get_texture().get_image().save_png(folder.path_join("%04d.png" % index))
		var at := win.position - origin
		positions.append([at.x, at.y])
	recordings[name] = positions
