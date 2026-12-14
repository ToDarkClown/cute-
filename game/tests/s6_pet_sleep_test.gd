extends "res://tests/s6_pet_intent_test.gd"
## P06. --visible takes only the two game viewport textures. It never reads
## desktop pixels or moves the system pointer. Headless drives state transitions.
const ACTORS := ["claude", "bigmouth", "healer", "fog", "bell", "longneck", "deepseek", "mushroom"]
var output := ""
var records := []
var frames := {}
var atlas: Image
var strip: Image

func use_actor(id: String) -> void:
	app.model.camp_goals.select_actor(id)
	app.desktop_view.refresh()
	pet = app.desktop_view.pet_life
	check(pet.actor == id, id + " selected")

func step(n: int) -> void:
	for tick in n:
		pet.advance(DT, false, false)
		app.desktop_view.update_pet_facing(DT)
		desk.advance(DT)

func capture(key: String, slot: int, sleeping := false) -> void:
	await RenderingServer.frame_post_draw
	var w: Window = desk.windows.cushion
	var view: Window = app.companion_window
	var core := w.position + w.size / 2
	var size := Vector2i(340, 216) if sleeping else Vector2i(540, 216)
	var base := core - Vector2i(170 if sleeping else 358, 137)
	var result := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	result.fill(Color("748679"))
	for win: Window in [w, view]:
		var im := win.get_texture().get_image()
		check(im != null and im.get_size() == win.size, key + " real window size")
		if im != null:
			im.convert(Image.FORMAT_RGBA8)
			result.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), win.position - base)
	var target := atlas if sleeping else strip
	target.blit_rect(result, Rect2i(Vector2i.ZERO, size), Vector2i(slot % 2, int(slot / 2.0)) * size)
	var body: AnimatedSprite2D = pet.motion.body
	frames[key] = {"actor":pet.actor, "window":view.size, "pad":w.size, "foot_vs_center":app.desktop_foot() - Vector2(core),
		"state":pet.state, "lip":pet.desk_lip.visible, "clip":body.animation, "index":body.frame,
		"flip_h":body.flip_h, "clock":pet.clock, "motion_y":pet.motion.motion_root.position.y}

func stills() -> void:
	atlas = Image.create_empty(680, 864, false, Image.FORMAT_RGBA8)
	strip = Image.create_empty(1080, 1080, false, Image.FORMAT_RGBA8)
	for index in ACTORS.size():
		use_actor(ACTORS[index])
		setup(38, "screen")
		tap()
		check(until("desk_board"), "native boarding")
		if index == 0:
			var t := 0
			for j in [0, 10, 20, 26, 36, 46]:
				step(j - t)
				t = j
				await capture("board_" + str(j), [0,10,20,26,36,46].find(j))
		check(until("desk_sleep"), "native seated")
		step(16)
		await capture(pet.actor, index, true)
		if index == 0:
			pet.remaining = .01
			check(until("desk_wake"), "native wake")
			var t := 0
			for j in [0, 16, 26, 42]:
				step(j - t)
				t = j
				await capture("wake_" + str(j), 6 + [0,16,26,42].find(j))
		pet.interrupt()
	check(atlas.save_png(output.path_join("sleep.png")) == OK, "sleep.png")
	check(strip.save_png(output.path_join("motion.png")) == OK, "motion.png")

func quiet_finish(label: String) -> void:
	clean(label)
	check(not pet.desk_napping() and pet.motion.motion_root.scale == Vector2.ONE, label + " pose reset")
	check(pet.motion.contact_alpha == 0 and pet.motion.draw_shadow, label + " no seat shadow")
	check("cushion" in desk.cooldowns, label + " single cooldown")
	var expiry: float = desk.cooldowns.get("cushion", -1.0)
	desk.advance(.4)
	pet.interrupt()
	pet.interrupt()
	check(desk.cooldowns.get("cushion", -2.0) == expiry, label + " no re-settlement")

func geometry(id: String, dpi: int, factor: float, right: bool) -> void:
	setup(38, "screen", dpi)
	app.companion_window.size = Vector2i(Vector2(app.companion_window.content_scale_size) * factor)
	at("cushion", Vector2i(920, 520))
	var pad: Rect2 = desk.bounds("cushion")
	var desired: Vector2 = pad.position + pad.size * Vector2(.5,.56) + pet.fit.seat * factor
	var entry: Vector2 = pet.desk_entries("cushion")[1 if right else 0]
	app.companion_window.position = app.pet_position_for(entry + Vector2(72 if right else -72, 0))
	app.pet_anchor = app.desktop_foot()
	var label := "%s/%d/%.1f/%s" % [id, dpi, factor, right]
	var before: Dictionary = app.model.state.profile.duplicate(true)
	var inventory: Dictionary = camp.materials.duplicate(true)
	var bond: int = pet.record.bond
	tap()
	var peak := 0.0
	var last := 0.0
	for k in 600:
		if pet.state != "desk_travel":
			break
		last = pet.desk_speed
		peak = maxf(peak, last)
		step(1)
	check(pet.state == "desk_board" and app.desktop_foot().distance_to(entry) < 2, label + " real entrance")
	check(pet.facing == (-1.0 if right else 1.0) and pet.motion.body.flip_h == (right if id == "claude" else not right), label + " facing")
	check(peak > last and pet.speed == 0.0 and pet.desk_speed == 0.0, label + " approach brakes")
	var foot: Vector2 = app.desktop_foot()
	step(3)
	check(foot == app.desktop_foot(), label + " brief anticipation")
	step(10)
	check(not pet.desk_lip.visible and pet.state == "desk_board", label + " no mid-air clipping")
	check(id == "fog" or pet.motion.body.animation == pet.walk_clip(), label + " reaching paws")
	check(until("desk_settle",40) and pet.motion.body.animation == &"sleep_start" and pet.motion.body.frame == 0, label + " recline")
	step(12)
	check(pet.motion.body.frame == 1 and pet.motion.body.animation == &"sleep_start", label + " tuck in")
	check(until("desk_sleep",32), label + " asleep")
	var on_seat: Vector2 = app.desktop_foot()
	var err := on_seat.distance_to(desired)
	check(err < 1.0 and pet.motion.body.animation == &"sleep_loop", label + " anchored pose")
	check(pet.desk_lip.visible and pet.desk_lip.z_index > pet.motion.z_index and pet.motion.contact_alpha == 1, label + " supported")
	var lip: Polygon2D = pet.desk_lip
	var uv_error := 0.0
	var bounded := true
	var shape: PackedVector2Array = app.desktop_view.input_polygon()
	for i in lip.polygon.size():
		var point := Vector2(app.companion_window.position) + lip.polygon[i] * factor
		var uv := pad.position + lip.uv[i] / lip.texture.get_size() * pad.size
		uv_error = maxf(uv_error, point.distance_to(uv))
		bounded = bounded and pad.has_point(point) and Geometry2D.is_point_in_polygon(lip.polygon[i] * factor, shape)
	check(uv_error < .01 and bounded and lip.polygons.size() == 16, label + " lip mapped without extra input region")
	var depth: float = pet.foot().y - lip.polygon[13].y
	check(depth > .2 and depth < 2 and lip.vertex_colors[12].a < lip.vertex_colors[13].a, label + " shallow feathered edge")
	var low := INF
	var high := 0.0
	var drift := 0.0
	var duration: float = pet.remaining
	for k in 240:
		step(1)
		var y: float = pet.motion.motion_root.scale.y
		low = minf(low, y)
		high = maxf(high, y)
		drift = maxf(drift, app.desktop_foot().distance_to(on_seat) + absf(pet.motion.motion_root.position.y))
	check(high - low > .014 and high < 1.03 and drift < .001, label + " breathing, no floating")
	repeat_current("desk_sleep", 5)
	check(is_equal_approx(pet.remaining, duration - 6.0 - 5 * DT), label + " stable sleep")
	# One unshortened natural timed sleep for each actor; all others use a boundary fixture.
	if dpi == 192 and is_equal_approx(factor, 1.0):
		for k in 2600:
			if pet.state != "desk_sleep":
				break
			pet.advance(.1, false, false)
			desk.advance(.1)
	else:
		pet.remaining = .01
		step(1)
	check(pet.state == "desk_wake" and pet.desk_lip.visible, label + " wakes on cushion")
	var wake_frames := {}
	for k in 40:
		if pet.state != "desk_wake":
			break
		if pet.motion.body.animation == &"wake":
			wake_frames[pet.motion.body.frame] = true
		step(1)
	check(wake_frames.size() == (3 if id == "deepseek" else 4), label + " stretch poses")
	check(pet.state == "desk_travel" and pet.leaving_cushion and not pet.desk_lip.visible, label + " walk off")
	check(until("idle", 1800) and app.desktop_foot().distance_to(entry) <= 2, label + " returned to doorway")
	quiet_finish(label)
	check(not camp.sleep and app.model.state.profile == before and inventory == camp.materials and pet.record.bond == bond, label + " no care/reward")
	records.append({"id":id,"dpi":dpi,"scale":factor,"right":right,"physical_error":err,"max_uv_error":uv_error,"lip_depth":depth,
		"breath":high-low,"drift":drift,"duration":duration,"wake_frames":wake_frames.keys(),"braking":[peak,last]})

func handle_pet(button_index: MouseButton) -> void:
	var down := InputEventMouseButton.new()
	down.pressed = true
	down.button_index = button_index
	down.position = Vector2(72,108)
	check(app.desktop_view.character._has_point(down.position), "pet hit target")
	app.desktop_view.character.gui_input.emit(down)

func menu_wake() -> void:
	setup(225)
	tap()
	check(until("desk_sleep"), "menu sleep")
	var home: Vector2 = app.pet_home()
	var before: Dictionary = app.model.state.profile.duplicate(true)
	var left: float = pet.remaining
	for n in 3:
		var stage: String = pet.state
		handle_pet(MOUSE_BUTTON_RIGHT)
		await process_frame
		await process_frame
		await process_frame
		check(app.modal_open and pet.state == stage and pet.desk_lip.visible, "right click preserves " + stage)
		pet.advance(.1, true, false)
		check(is_equal_approx(pet.remaining, left), "menu pause")
		var wake: Button
		for btn in app.modal.find_children("*", "Button", true, false):
			if btn.tooltip_text == "唤醒":
				wake = btn
		check(wake != null and wake.is_visible_in_tree(), "real wake button")
		if n == 0 or wake == null:
			app.close_modal()
			continue
		wake.pressed.emit()
		check(not app.modal_open and pet.state == "desk_wake" and not camp.sleep, "wake never toggles camp")
		var expected: float = pet.DESK_WAKE if n == 1 else left
		check(is_equal_approx(pet.remaining, expected), "second wake ignored")
		step(3)
		left = pet.remaining
	check(until("idle", 1400) and app.desktop_foot().distance_to(home) <= 2, "menu wake returns home")
	check(before == app.model.state.profile and not camp.sleep and pet.life.mode == "free", "menu leaves profile and mode alone")
	quiet_finish("menu")
	setup(38)
	tap()
	check(until("desk_sleep"), "stale menu sleep")
	handle_pet(MOUSE_BUTTON_RIGHT)
	await process_frame
	await process_frame
	await process_frame
	var stale: Button
	for btn in app.modal.find_children("*", "Button", true, false):
		if btn.tooltip_text == "唤醒":
			stale = btn
	check(stale != null, "wake tile before storage")
	desk.store_piece("cushion")
	if stale != null:
		stale.pressed.emit()
	else:
		app.close_modal()
	check(not camp.sleep and pet.state == "idle" and pet.motion.body.animation == &"idle", "stale menu cannot toggle camp")

func disturbances() -> void:
	for stage in ["desk_settle", "desk_sleep", "desk_wake"]:
		for kind in ["tap_pet", "move_pet", "store", "move_pad", "external", "reduced", "camp", "hide", "hidden_window", "typing"]:
			var label: String = stage + "/" + kind
			setup(38)
			tap()
			if stage == "desk_wake":
				check(until("desk_sleep"), label)
				pet.remaining = .01
			check(until(stage), label + " fixture")
			step(3)
			var at_rest: Vector2 = app.desktop_foot()
			var prev: float = pet.remaining
			var bond: int = pet.record.bond
			match kind:
				"tap_pet":
					handle_pet(MOUSE_BUTTON_LEFT)
					app.desktop_view.release_character()
					check(pet.state == "desk_wake" and (stage != "desk_wake" or prev == pet.remaining), label + " tap wakes once")
					check(until("idle",720), label + " completed")
				"move_pet":
					handle_pet(MOUSE_BUTTON_LEFT)
					app.desktop_view.move_character(app.desktop_view.down + Vector2i(78, 10))
					check(app.desktop_view.dragging and not pet.desk_lip.visible, label + " pickup clears foreground")
					app.desktop_view.release_character()
					check(app.pet_home() == at_rest + Vector2(78,10), label + " release sets new home")
				"store":
					desk.windows.cushion.close_requested.emit()
					check(not desk.placed("cushion") and "cushion" not in desk.windows, label + " stored")
				"move_pad":
					button("cushion",true)
					desk.mouse_start -= Vector2i(38,0)
					desk.windows.cushion.window_input.emit(InputEventMouseMotion.new())
					button("cushion",false)
					check(app.desktop_foot() == at_rest, label + " no follow")
				"external":
					at("cushion", desk.windows.cushion.position + Vector2i(20,0))
					step(1)
					check(app.desktop_foot() == at_rest and app.toast.visible, label + " no snap")
				"reduced":
					settings.reduced_motion = true
					step(1)
				"camp":
					camp.sleep = true
					step(1)
					check(camp.sleep, label + " external sleep not cleared")
				"hide":
					app.minimized_to_tray = true
					app.apply_mode()
					check(desk.windows.is_empty() and pet.suspended and not pet.desk_lip.visible, label + " hidden")
					pet.advance(60.0, false, true)
					app.restore_from_tray()
					desk.area = AREA
					pet.advance(0.0, false, false)
					check(not pet.suspended and pet.motion.body.animation == &"idle", label + " restored")
				"hidden_window":
					app.companion_window.hide()
					app.desktop_view._process(.02)
					check(pet.suspended and not pet.desk_lip.visible and pet.motion.body.animation == &"idle", label + " no residual sleep pose")
					app.companion_window.show()
					pet.advance(0.0, false, false)
				"typing":
					var prior: Polygon2D = pet.desk_lip
					app.switch_mode("typing")
					check(not is_instance_valid(app.desktop_view.pet_life) and desk.windows.is_empty(), label + " typing alone")
					check(not is_instance_valid(prior) or not prior.visible, label + " old layer gone")
					app.switch_mode("pet")
					pet = app.desktop_view.pet_life
					check(pet.motion.body.animation == &"idle" and "cushion" in desk.windows, label + " fresh pet")
			quiet_finish(label)
			check(camp.sleep == (kind == "camp") and pet.record.bond == bond, label + " sleep and bond")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size() < 2:
		quit(2)
		return
	output = args[0].get_base_dir()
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
	settings.pet_locked = false
	settings.pet_fullscreen_hide = false
	settings.reduced_motion = false
	for id in ACTORS:
		if id not in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(id)
	app.model.camp_goals.select_actor("claude")
	camp.pet_life.furniture.assign(["cushion"])
	app.switch_mode("pet")
	await process_frame
	await process_frame
	app.set_process(false)
	app.desktop_view.set_process(false)
	desk = app.desk_furniture
	pet = app.desktop_view.pet_life
	desk.place("cushion")
	if visible:
		await stills()
	else:
		for id in ACTORS:
			use_actor(id)
			for params in [[96,1.0,false],[192,1.0,true],[96,2.0,true],[192,.5,false]]:
				geometry(id, params[0], params[1], params[2])
		use_actor("claude")
		app.companion_window.size = app.companion_window.content_scale_size
		await menu_wake()
		disturbances()
	app.audio.stop_all()
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions, "failures":failures, "records":records, "frames":frames}, "\t"))
	f.close()
	print("P06 ", assertions, " checks; failures: ", failures.slice(0,20))
	quit(0 if failures.is_empty() else 1)
