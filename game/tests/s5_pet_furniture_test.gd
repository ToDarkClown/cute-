extends SceneTree

var failures: Array[String] = []
var assertions := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)

func advance_until(pet: Node2D, wanted: String, limit: float) -> bool:
	for step in ceili(limit / .02):
		pet.advance(.02, false, false)
		if pet.state == wanted:
			return true
	return false

func run() -> void:
	var app: Node = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://pet_furniture_test"
	root.add_child(app)
	var camp: Dictionary = app.model.state.camp
	camp.pet_life.furniture.assign(["cushion", "plant", "music_box", "bed"])
	camp.pet_life.placed = "cushion"
	camp.pet_life.furniture_x = .5
	app.switch_mode("pet")
	var view: Control = app.desktop_view
	for actor in app.model.s5.companions:
		if actor not in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(actor)
		app.model.camp_goals.select_actor(actor)
		view.refresh()
		var pet: Node2D = view.pet_life
		for at in [0.0, .5, 1.0]:
			pet.show_furniture("cushion", at, false)
			var pad: Control = pet.furniture
			var left: Vector2 = pad.entry_anchor(true, float(pet.fit.footprint) * .5 + 2.0)
			var right: Vector2 = pad.entry_anchor(false, float(pet.fit.footprint) * .5 + 2.0)
			var silhouette_margin: float = pet.fit.body.x * .5 + 4.0
			var starts := [left.x, right.x]
			var reachable_side := false
			for x in starts:
				if x < silhouette_margin or x > pet.CANVAS.x - silhouette_margin:
					continue
				reachable_side = true
				pet.interrupt()
				advance_until(pet, "idle", .25)
				pet.offset = x - pet.anchor.x
				pet.ground_depth = 0.0
				pet.begin_furniture(true)
				var label := "%s at %s, approach from %s" % [actor, at, x]
				check(advance_until(pet, "enter_furniture", 12.0), label + " reaches entry")
				check(absf(pet.foot().x - x) < .5 and absf(pet.seat_lift) < .1, label + " enters from ground")
				check(pet.motion.z_index > pad.front.z_index, label + " remains in front of the lip during preparation")
				var peak := 0.0
				var max_step := 0.0
				var last_y: float = pet.foot().y
				for step in 50:
					pet.advance(.02, false, false)
					peak = maxf(peak, -pet.seat_lift)
					max_step = maxf(max_step, absf(pet.foot().y - last_y))
					last_y = pet.foot().y
					if pet.state == "rest":
						break
				check(pet.state == "rest" and peak > -pet.seat_lift and max_step < 9.0, label + " arcs above the seat and lands continuously")
				check(pet.remaining >= 60.0 and pet.remaining <= 180.0, label + " uses a long rest")
				check(pad.furniture_state == pet.Prop.FurnitureState.OCCUPIED and pet.motion.z_index == pad.back.z_index + 1 and pet.motion.z_index < pad.front.z_index, label + " occupies between the cushion layers")
				check(pet.seat_lift < -8.0 and pet.motion.contact_alpha > .95 and not pet.motion.draw_shadow, label + " rests with a contact shadow")
				check(pet.foot().x - pet.fit.body.x * .5 >= 0 and pet.foot().x + pet.fit.body.x * .5 <= pet.CANVAS.x, label + " silhouette fits")
				pet.remaining = 0.0
				pet.advance(.02, false, false)
				check(pet.state == "leave_furniture" and advance_until(pet, "idle", 1.0), label + " exits through its entry")
				check(absf(pet.foot().x - x) < .5 and absf(pet.seat_lift) < .1 and pad.furniture_state == pet.Prop.FurnitureState.PLACED, label + " returns to the ground")
			if not reachable_side:
				pet.begin_furniture(true)
				check(advance_until(pet, "enter_furniture", 12.0) and pet.furniture_entry.y > pet.anchor.y and pet.motion.z_index > pad.front.z_index, actor + " uses a visible front entry when both side paths are clipped")
				check(advance_until(pet, "rest", 1.0), actor + " lands from the front entry")
				pet.remaining = 0.0
				check(advance_until(pet, "idle", 1.0), actor + " leaves the front entry")
			check(not pad.occupancy_area().is_equal_approx(pad.interaction_area()), actor + " solid footprint and mouse area differ")
		check_gesture(app, pet)
		await process_frame

	var closing_pet: Node2D = view.pet_life
	var closing_pad: Control = closing_pet.furniture
	var saved_x: float = closing_pet.life.furniture_x
	press_pad(closing_pad)
	closing_pad.move_furniture(closing_pad.center() + Vector2(20, 0))
	app.switch_mode("garden")
	check(not closing_pad.grabbed and camp.pet_life.furniture.has("bed") and camp.pet_life.placed == "cushion" and is_equal_approx(camp.pet_life.furniture_x, saved_x), "mode exit cancels capture and preserves furniture ownership and placement")
	app.switch_mode("pet")
	await check_prop_hints(app, view.pet_life)
	var report := {"assertions": assertions, "failures": failures}
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func check_prop_hints(app: Node, pet: Node2D) -> void:
	var large: bool = app.model.state.settings.large_text
	for large_text in [false, true]:
		app.model.state.settings.large_text = large_text
		pet.show_furniture("music_box", 0.0, false)
		pet.show_toy("feather", 1.0, false)
		for prop in [pet.furniture, pet.item]:
			prop.hover_delay.start(.01)
			await create_timer(.04).timeout
			var bounds: Rect2 = prop.hint_bounds()
			check(bounds.has_area() and bounds.size.x < 145 and bounds.size.y < 50
				and Rect2(Vector2.ZERO, Vector2(pet.CANVAS)).encloses(bounds), "悬浮提示紧凑且贴窗内显示")
			check(prop.hint.mouse_filter == Control.MOUSE_FILTER_IGNORE and prop.hint.get_child(0).get_child(0).get_child(0).text != "",
				"悬浮提示显示物件名称并让鼠标通过")
			if not large_text and DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				var output: String = OS.get_cmdline_user_args()[0].get_base_dir()
				app.companion_window.get_texture().get_image().save_png(output.path_join("pet_hint_%s.png" % prop.id))
			prop.mouse_exited.emit()
			check(not prop.hint.visible and prop.hover_delay.is_stopped(), "移开鼠标后提示关闭")
	app.model.state.settings.large_text = large

func check_gesture(app: Node, pet: Node2D) -> void:
	pet.show_furniture("cushion", .68, false)
	var pad: Control = pet.furniture
	pet.offset = 0.0
	pet.begin_furniture(true)
	check(advance_until(pet, "rest", 12.0), pet.actor + " occupies before drag")
	var before: Vector2 = pet.foot()
	var origin: Vector2 = pad.position
	press_pad(pad)
	pad.move_furniture(pad.center() - Vector2(32, 0))
	check(pad.grabbed and pad.furniture_state == pet.Prop.FurnitureState.DRAGGING and pet.interaction_id.is_empty(), pet.actor + " drag releases seat ownership")
	pet.begin_furniture(true)
	pet.show_furniture("plant")
	pet.remove_prop(true)
	for i in 20:
		pet.advance(.02, false, false)
	check(pet.furniture == pad and pet.interaction_id.is_empty() and is_zero_approx(pet.seat_lift) and absf(pet.foot().x - before.x) <= 13.0, pet.actor + " drops nearby and ignores furniture while captured")
	pad.finish_furniture_gesture(false)
	check(not pad.grabbed and pad.furniture_state == pet.Prop.FurnitureState.PLACED and pad.position != origin, pet.actor + " settles in the new spot")
	var cooldown: float = pet.furniture_ready_at - pet.clock
	check(cooldown >= 8.0 and cooldown <= 15.0 and not pet.can_use_furniture() and pet.can_use_furniture(true), pet.actor + " cooldown gates autonomy")
	origin = pad.position
	press_pad(pad)
	pad.move_furniture(pad.center() + Vector2(21, 0))
	app.companion_window.focus_exited.emit()
	check(not pad.grabbed and pad.position.is_equal_approx(origin) and pad.furniture_state == pet.Prop.FurnitureState.PLACED, "%s focus loss restores the last placement (%s, %s, %s, %s)" % [pet.actor, origin, pad.position, pad.grabbed, pad.furniture_state])

func press_pad(pad: Control) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = pad.size * .5
	pad.furniture_input(event)
