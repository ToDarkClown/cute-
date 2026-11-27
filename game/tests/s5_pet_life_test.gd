extends SceneTree

var assertions := 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)

func run() -> void:
	var app: Node = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://pet_life_test"
	root.add_child(app)
	app.switch_mode("pet")
	await process_frame
	var pet: Node2D = app.desktop_view.pet_life
	check(pet != null and pet.actor == "bigmouth", "prototype enters pet mode")
	if pet != null:
		var x: float = pet.offset
		pet.target = 27.0
		pet.enter("walk", 4)
		for i in 45:
			pet.advance(.025, false, false)
		check(pet.offset > x + 12, "bigmouth moves horizontally")
		check(is_zero_approx(pet.motion.lift) and app.desktop_view.sprite.animation == &"walk", "walk does not stack a procedural hop")
		pet.released()
		for i in 30:
			pet.advance(.025, false, false)
		check(not pet.motion.falling and pet.motion.lift < .1, "drop settles")
		pet.stroked()
		var bond: int = pet.record.bond
		pet.stroked()
		check(bond > 0 and bond == pet.record.bond, "stroke growth respects cooldown")
		await check_actors(app)
		await check_interactions(app)
	finish(app)

func check_actors(app: Node) -> void:
	var view: Control = app.desktop_view
	var goals: RefCounted = app.model.camp_goals
	var camp: Dictionary = app.model.state.camp
	for id in app.model.s5.companions:
		if id not in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(id)
		check(goals.select_actor(id), id + " can be selected by the existing controller")
		view.refresh()
		var pet: Node2D = view.pet_life
		var frames: SpriteFrames = view.sprite.sprite_frames
		check(pet.has_clip(&"idle", pet.visual.idle) and view.sprite.frame == pet.visual.idle, id + " displays a clean source frame")
		check(pet.visual.blink < 0 or pet.has_clip(&"idle", pet.visual.blink), id + " validates blink availability")
		check(pet.visual.walk_fps <= 0 or (frames.has_animation(&"walk") and frames.get_frame_count(&"walk") >= 2), id + " validates travel availability")
		pet.record.bond = pet.Profiles.BOND_SPECIAL
		pet.special()
		pet.advance(.08, false, false)
		check("special" in pet.record.seen and pet.effect == pet.config.effect, id + " uses distinct special effect")
		check(pet.motion.deformation_root.scale.y > .9 and pet.motion.deformation_root.scale.y < 1.1, id + " stays within the deformation envelope")
	check(camp.pet_life.actors.size() == 8, "each actor has an independent record")
	goals.select_actor("bigmouth")
	view.refresh()
	await process_frame

func check_interactions(app: Node) -> void:
	var view: Control = app.desktop_view
	var pet: Node2D = view.pet_life
	var camp: Dictionary = app.model.state.camp
	var goals: RefCounted = app.model.camp_goals
	var profile: Dictionary = app.model.state.profile
	camp.materials.root = 2
	view.toggle_quick_bar()
	check(view.quick_crop.food_id == "daikon" and not view.quick_crop.disabled, "quickbar exposes crop from garden stock")
	var drop := {"food": "daikon"}
	check(view.character._can_drop_data(Vector2(70, 85), drop), "body accepts available crop drop")
	view.character._drop_data(Vector2(86, 110), drop)
	check(camp.materials.root == 2 and not pet.food.is_empty(), "drop reserves a visual without charging")
	pet.interrupt()
	check(camp.materials.root == 2 and pet.food.is_empty(), "interrupting feed keeps inventory")
	view.character._drop_data(Vector2(86, 110), drop)
	for i in 180:
		pet.advance(.025, false, false)
	check(camp.materials.root == 1 and camp.life_clip == "eat", "arriving consumes one crop and enters eating")
	pet.finish_food()
	check(camp.materials.root == 1 and "favorite" in pet.record.seen, "feeding saves the preference and cannot settle again")

	profile.coins = 1000
	goals.animate("idle")
	for id in goals.TOYS:
		var cost: int = goals.TOYS[id].price
		var before: int = profile.coins
		check(goals.buy_toy(id).is_empty() and profile.coins == before - cost, id + " purchase uses shared wallet")
		check(not goals.buy_toy(id).is_empty() and profile.coins == before - cost, id + " cannot be charged twice")
		view.start_leaf_play(id)
		check(is_instance_valid(pet.item) and pet.item.id == id, id + " is an independent desktop prop")
		var at: Vector2 = pet.item.position
		pet.item.activate()
		pet.item.advance(.11, false)
		match id:
			"bell_ball", "yarn": check(at != pet.item.position and pet.item.velocity.length() > 0, id + " moves using velocity")
			"pinwheel": check(pet.item.art.angle != 0, "pinwheel rotates")
			"bubbles": check(pet.item.bubbles.size() == 4 and pet.item.pop_nearest(), "bubbles float and pop")
			"music_box": check(pet.melody_index == 0, "music box queues its melody")
			"feather":
				pet.item.grab_offset = pet.item.size * .5
				pet.item.drag_to(Vector2(170, 140))
				check(pet.state == "approach_toy" and pet.item.center().x == 170, "feather follows the pointer and attracts the guardian")
		pet.begin_toy()
		for i in 180:
			pet.advance(.025, false, false)
	check("toy" in pet.record.seen, "the pet independently engages placed toys")
	pet.remove_prop(false)
	check(pet.item == null and pet.life.toy.is_empty(), "recovery clears the placed toy")
	for obsolete in ["bed", "basket", "tea", "chair"]:
		var balance: int = profile.coins
		check(not goals.buy_furniture(obsolete).is_empty() and profile.coins == balance, "retired furniture is absent from purchase")
		pet.life.furniture.append(obsolete)
	pet.life.placed = "bed"
	pet.show_furniture("bed", .86, false)
	check(pet.furniture == null and pet.life.placed == "bed", "an old placement stays in the save without showing placeholder art")
	for id in pet.Profiles.FURNITURE_ART:
		check(goals.buy_furniture(id).is_empty(), id + " can be purchased")
		pet.show_furniture(id)
		if id == "plant":
			pet.show_furniture("plant", .63)
			var start: float = pet.offset
			pet.offset = pet.furniture.center().x - pet.anchor.x
			pet.begin_furniture(true)
			check(pet.target < pet.offset - 45.0, "an overlapping pot uses the reachable side")
			pet.offset = start
		pet.begin_furniture()
		var entered := false
		for i in 250:
			pet.advance(.025, false, false)
			if pet.state == pet.Profiles.FURNITURE[id].action:
				entered = true
				break
		check(is_instance_valid(pet.furniture) and is_equal_approx(pet.furniture.position.y + pet.furniture.size.y * pet.furniture.ground.y, pet.anchor.y), id + " shares the floor line")
		if id == "cushion":
			for j in 60:
				pet.advance(.025, false, false)
			check(pet.seat_lift < -6 and pet.furniture.front != null and not pet.motion.draw_shadow, "pads support the feet with a foreground lip")
		if id == "music_box":
			pet.toggle_furniture_music()
			pet.advance(.025, false, false)
			check(pet.furniture_music and pet.furniture_note == 1, "click begins playback")
			pet.toggle_furniture_music()
			check(not pet.furniture_music and pet.furniture.music_note == 0, "click stops playback and notes")
		check(entered, id + " enables its associated activity")
		pet.interrupt()
		check(pet.interaction_id.is_empty(), id + " releases ownership of the interaction on interruption")
	check("furniture:cushion" in pet.record.seen, "the journal records cushion use")
	pet.set_activity("quiet")
	for kind in pet.scheduled:
		pet.scheduled[kind] = 0
	pet.choose()
	check(pet.state in ["idle", "rest"], "quiet activity suppresses exploration in free mode")
	pet.set_activity("natural")
	pet.rng.seed = 531
	pet.schedule("walk")
	var natural_wait: float = pet.scheduled.walk - pet.clock
	pet.set_activity("lively")
	pet.rng.seed = 531
	pet.schedule("walk")
	check(is_equal_approx(pet.scheduled.walk - pet.clock, natural_wait * .66), "lively activity shortens future walk intervals")
	pet.set_mode("quiet")
	for i in 30:
		pet.remaining = 0
		pet.choose()
		check(pet.state not in ["walk", "special", "approach_toy"], "quiet mode avoids active autonomous choices")
	pet.start_focus(1)
	check(pet.life.mode == "focus" and pet.focus_left > 0, "focus starts a timer")
	pet.focus_deadline = Time.get_ticks_msec() - 1
	pet.advance(.016, false, false)
	check(pet.focus_done > 0 and pet.focus_left == 0, "focus ends with soft visual reminder")
	pet.set_activity("lively")
	pet.set_mode("quiet")
	pet.show_toy("yarn")
	pet.show_furniture("plant")
	app.flush_save()
	app.commit("", "")
	check(app.flush_save(), "new pet state writes through existing save store")
	var saved: Dictionary = app.store.load_state()
	check(saved.camp.pet_life.mode == "quiet" and saved.camp.pet_life.activity == "lively" and saved.camp.pet_life.placed == "plant" and saved.camp.pet_life.toy == "yarn", "mode and props round-trip")
	check(saved.camp.pet_life.actors.bigmouth.seen == pet.record.seen, "discoveries round-trip")
	var legacy := saved.duplicate(true)
	legacy.camp.pet_life.erase("activity")
	check(app.store.valid(legacy) and app.model.migrate(legacy).camp.pet_life.activity == "natural", "V2.0 saves gain the natural activity default")
	legacy.camp.erase("pet_life")
	check(app.store.valid(legacy), "older S5 save without pet life still validates")
	var invalid := saved.duplicate(true)
	invalid.camp.pet_life.actors.bigmouth.energy = -1
	check(not app.store.valid(invalid), "out-of-range pet stats are rejected")
	app.switch_mode("garden")
	check(view.pet_life == null, "garden runs without desktop life nodes")
	app.switch_mode("pet")
	check(view.pet_life.life.mode == "quiet" and view.pet_life.item.id == "yarn", "re-entering mode restores placed props")
	if DisplayServer.get_name() != "headless":
		await check_prop_input(app)
		await check_prop_hint(app)
		view.toggle_quick_bar()
		await capture(app, "desktop")
		for entry in [["journal", app.s4_menu.pet_journal.bind("bigmouth")], ["furniture", app.s4_menu.pet_furniture], ["modes", app.s4_menu.pet_modes]]:
			entry[1].call()
			for i in 3:
				await process_frame
			check(app.companion_menu.visible, entry[0] + " opens in native companion window")
			await capture(app, entry[0])
			app.close_modal()
	await process_frame

func check_prop_input(app: Node) -> void:
	var pet: Node2D = app.desktop_view.pet_life
	var win: Window = app.companion_window
	pet.show_toy("leaf")
	pet.item.position = Vector2(pet.foot().x - pet.item.size.x * .5, pet.item.ground_top() - 6.0)
	var start: Vector2 = pet.item.center()
	var target := start + Vector2(45, 4)
	var press := InputEventMouseButton.new()
	press.position = start
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	win.push_input(press, true)
	check(pet.item.grabbed and not app.desktop_view.pressed, "the toy receives the press where its hit area overlaps the pet")
	var drag := InputEventMouseMotion.new()
	drag.position = target
	drag.relative = target - start
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	win.push_input(drag, true)
	press.position = target
	press.pressed = false
	win.push_input(press, true)
	check(pet.item.center().distance_to(target) <= 2.0 and pet.state == "approach_toy", "native drag moves the toy and leaves the pet window in place")
	var recover := InputEventMouseButton.new()
	recover.position = pet.item.center()
	recover.button_index = MOUSE_BUTTON_RIGHT
	recover.pressed = true
	win.push_input(recover, true)
	await process_frame
	check(pet.item == null and not app.modal_open, "the placed toy receives the right-click recovery gesture")
	pet.show_toy("yarn")

func check_prop_hint(app: Node) -> void:
	for large in [false, true]:
		app.model.state.settings.large_text = large
		for at in [0.0, 1.0]:
			var pet: Node2D = app.desktop_view.pet_life
			pet.show_furniture("plant", at)
			var furniture: Control = pet.furniture
			furniture.mouse_entered.emit()
			check(not furniture.hover_delay.is_stopped(), "furniture hover starts its hint delay")
			furniture.hover_delay.stop()
			furniture.hover_delay.timeout.emit()
			await process_frame
			var bounds: Rect2 = furniture.hint_bounds()
			var canvas := Rect2(Vector2.ZERO, Vector2(pet.CANVAS))
			var label := furniture.hint.get_child(0) as Label
			check(bounds.has_area() and canvas.encloses(bounds), "furniture hint fits at the desktop edge")
			check(label.get_visible_line_count() == 2 and label.size.x >= label.get_minimum_size().x, "both lines are fully visible at the selected text size")
			var polygon: PackedVector2Array = app.desktop_view.input_polygon()
			check(Geometry2D.is_point_in_polygon((bounds.position + Vector2.ONE) * app.desktop_view.window_factor(), polygon), "the native window region includes the hint")
			if large and at == 1.0:
				await capture(app, "furniture_hint")
			furniture.mouse_exited.emit()
			check(not furniture.hint.visible, "leaving the prop hides the hint")
	app.model.state.settings.large_text = false

func capture(app: Node, name: String) -> void:
	await RenderingServer.frame_post_draw
	var window: Window = app.companion_menu if app.companion_menu.visible else app.companion_window
	var path: String = OS.get_cmdline_user_args()[0].get_base_dir()
	window.get_texture().get_image().save_png(path.path_join("pet_life_" + name + ".png"))

func finish(app: Node) -> void:
	app.audio.stop_all()
	var report := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions": assertions, "failures": failures}))
	report.close()
	print(JSON.stringify({"assertions": assertions, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
