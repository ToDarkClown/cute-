extends SceneTree

const Space = preload("res://scripts/garden_guard/s6_desktop_space.gd")
const TEST_AREA := Rect2i(-1440, -900, 1440, 864)
var failures: Array[String] = []
var assertions := 0
var app: Node
var desk: RefCounted

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)

func run() -> void:
	var offset := Vector2i(-880, -540)
	var local := Vector2(103, 169)
	for scale_factor: float in [1.0, 1.25, 1.5, 2.0]:
		var desktop := Space.to_desktop(local, offset, scale_factor)
		check(Space.to_local(desktop, offset, scale_factor).is_equal_approx(local), "negative monitor and scale %s" % scale_factor)
	check(Space.clamp_window(Vector2i(-1600, -20), Vector2i(150, 84), TEST_AREA) == Vector2i(-1440, -120), "clamp to the negative work area")
	check(Space.clamp_window(Vector2i(999, 650), Vector2i(264, 89), Rect2i(48, 28, 850, 520)) == Vector2i(634, 459), "clamp around offset taskbar")
	check(Space.read_point(["invalid", 9], offset) == offset, "invalid desktop coordinates fall back")
	check(Space.migration_point(.5, offset, 2.0, Vector2i(80, 40)) == Vector2i(-684, -238), "legacy normalized x becomes a desktop pixel location")
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var camp: Dictionary = app.model.state.camp
	var settings: Dictionary = app.model.state.settings
	camp.pet_life.furniture = ["plant", "cushion", "bowl", "bell_ball"]
	camp.pet_life.placed = "plant"
	camp.pet_life.furniture_x = .62
	app.switch_mode("pet")
	await process_frame
	desk = app.desk_furniture
	desk.area = TEST_AREA
	var pet: Node2D = app.desktop_view.pet_life
	check(desk.placed("plant") and camp.pet_life.placed.is_empty(), "legacy placement is migrated into the desktop map")
	var legacy: Dictionary = desk.placements().duplicate(true)
	desk.install(Vector2i(-2300, 750), 3.0)
	check(legacy == desk.placements(), "migration is idempotent")
	app.companion_window.position = Vector2i(-1300, -800)
	app.pet_anchor = app.desktop_foot()
	var pet_at: Vector2i = app.companion_window.position
	desk.grabbed = "plant"
	desk.drag_start = desk.windows.plant.position
	desk.mouse_start = desk.drag_start
	desk.drag_to(Vector2i(-370, -250))
	desk.finish_drag()
	var plant_at: Vector2i = desk.windows.plant.position
	check(plant_at == Vector2i(-370, -250) and app.companion_window.position == pet_at, "desktop drag exceeds the old canvas and leaves the pet still")
	check(desk.placements().plant.position == [-370, -250], "release persists desktop coordinates")
	desk.store_piece("plant")
	check(not desk.placed("plant") and "plant" not in desk.windows, "storing a plant releases its window")
	desk.place("plant")
	check(desk.windows.plant.position == plant_at, "stored plant retains its placement")
	desk.area = TEST_AREA
	desk.place("bowl")
	desk.area = TEST_AREA
	desk.windows.bowl.position = Vector2i(-1000, -460)
	desk.placements().bowl.position = [-1000, -460]
	settings.pet_range = "nearby"
	check(not pet.desk_entry("plant").is_finite(), "nearby range excludes distant furniture")
	settings.pet_range = "screen"
	check(pet.desk_entry("plant").is_finite(), "screen range makes distant points eligible")
	check(world_walk_and_interrupt(pet), "a desktop visit walks and removing its target interrupts it")
	check(desk.windows.plant.position == plant_at, "pet travel leaves furniture alone")
	verify_bowl(pet)
	verify_cushion(pet)
	verify_ball(pet)
	verify_rest_and_routing(pet)
	verify_actor_profiles()
	settings.pet_locked = true
	pet = app.desktop_view.pet_life
	pet.start_desk_walk(app.desktop_foot() + Vector2(35, 0))
	pet.advance(.09, false, false)
	check(app.position_locked() and not pet.state.begins_with("desk_"), "lock cancels autonomous travel")
	var unlocked_pet_at: Vector2i = app.companion_window.position
	app.desktop_view.pressed = true
	app.desktop_view.down = unlocked_pet_at
	app.desktop_view.window_down = unlocked_pet_at
	app.desktop_view.move_character(unlocked_pet_at + Vector2i(100, 0))
	check(app.companion_window.position == unlocked_pet_at, "lock blocks player drag")
	app.desktop_view.cancel_character_gesture()
	app.flush_save()
	app.commit("", "")
	check(app.flush_save(), "new desktop state persists")
	var saved: Dictionary = app.store.load_state()
	check(saved.camp.pet_life.desktop_furniture == desk.placements() and saved.settings.pet_locked, "desktop positions and lock round-trip through the save store")
	var bad_legacy := saved.duplicate(true)
	bad_legacy.camp.pet_life.erase("desktop_furniture")
	bad_legacy.camp.pet_life.placed = "plant"
	bad_legacy.camp.pet_life.furniture_x = "invalid"
	check(app.store.valid(bad_legacy) and app.model.migrate(bad_legacy).camp.pet_life.furniture_x == .86,
		"invalid old furniture position recovers without rejecting the profile")
	var typing_locked: bool = app.model.state.settings.get("typing_locked", false)
	var pet_saved_position: Vector2i = Space.read_point(settings.pet_window.position, Vector2i.ZERO)
	var typing_saved_position := Vector2i(-755, -643)
	settings.typing_window = {"position": Space.write_point(typing_saved_position)}
	app.switch_mode("typing")
	check(desk.windows.is_empty() and app.position_locked() == typing_locked, "typing has a separate lock and no furniture windows")
	check(app.companion_window.position == typing_saved_position, "switching directly to typing uses the typing position")
	app.switch_mode("pet")
	check(app.companion_window.position == pet_saved_position, "switching directly back to pet restores its own position")
	check(settings.typing_window.position == Space.write_point(typing_saved_position), "switching modes does not overwrite the typing position")
	app.switch_mode("garden")
	check(desk.windows.is_empty(), "garden has no furniture windows")
	app.switch_mode("main")
	check(desk.windows.is_empty(), "main has no furniture windows")
	app.switch_mode("pet")
	await process_frame
	check(desk.placed("plant") and desk.windows.plant.position == plant_at, "return to pet rebuilds the planted furniture")
	verify_fullscreen()
	var result := {"assertions": assertions, "failures": failures}
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	output.store_string(JSON.stringify(result, "\t"))
	output.close()
	print(JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)

func world_walk_and_interrupt(pet: Node2D) -> bool:
	app.model.state.camp.sleep = false
	var initial: Vector2 = app.desktop_foot()
	pet.begin_desk_visit("bowl", true)
	for frame in 80:
		pet.advance(.05, false, false)
	var walked: bool = app.desktop_foot().distance_to(initial) > 25.0
	var targeted: bool = pet.interaction_id == "bowl"
	desk.store_piece("bowl")
	return walked and targeted and pet.state == "idle" and pet.interaction_id.is_empty()

func place_at(id: String, at: Vector2i) -> void:
	desk.place(id)
	desk.area = TEST_AREA
	desk.windows[id].position = at
	desk.placements()[id].position = Space.write_point(at)

func advance_to(pet: Node2D, state: String, steps: int = 360) -> bool:
	for frame in steps:
		if pet.state == state:
			return true
		pet.advance(.05, false, false)
	return pet.state == state

func verify_bowl(pet: Node2D) -> void:
	place_at("bowl", Vector2i(-850, -380))
	var coins: int = app.model.state.profile.coins
	var materials: Dictionary = app.model.state.camp.materials.duplicate()
	var bond: int = pet.record.bond
	pet.begin_desk_visit("bowl", true)
	check(advance_to(pet, "desk_eat"), "food bowl triggers a distinct eating state")
	check(not desk.windows.bowl.get_child(0).filled, "food bowl visually empties during eating")
	check(advance_to(pet, "idle") and not desk.windows.bowl.get_child(0).filled, "empty bowl remains after the visit")
	desk.advance(14.0)
	check(desk.windows.bowl.get_child(0).filled, "the next free snack appears on its own")
	check(app.model.state.profile.coins == coins and app.model.state.camp.materials == materials and pet.record.bond == bond, "autonomous eating leaves player resources and bond alone")
	desk.store_piece("bowl")

func verify_cushion(pet: Node2D) -> void:
	place_at("cushion", Vector2i(-765, -330))
	pet.begin_desk_visit("cushion", true)
	check(advance_to(pet, "desk_sleep") and pet.desk_lip.visible, "cushion has a seated sleep pose and front lip")
	pet.remaining = .01
	check(advance_to(pet, "desk_wake"), "sleep naturally transitions to wake")
	check(advance_to(pet, "idle") and not pet.desk_lip.visible, "waking leaves the cushion and clears layering")
	pet.begin_desk_visit("cushion", true)
	advance_to(pet, "desk_sleep")
	desk.store_piece("cushion")
	check(pet.state == "idle" and pet.interaction_id.is_empty() and not pet.desk_lip.visible, "storing an occupied cushion interrupts sleep")

func verify_ball(pet: Node2D) -> void:
	place_at("bell_ball", Vector2i(-560, -335))
	var before: Vector2i = desk.windows.bell_ball.position
	pet.begin_desk_visit("bell_ball", true)
	check(advance_to(pet, "desk_ball"), "a ball visit reaches the push state")
	for frame in 240:
		desk.advance(.05)
		pet.advance(.05, false, false)
	check(desk.rolled.is_empty() and desk.windows.bell_ball.position != before, "ball rolls a bounded distance and settles")
	check(pet.state == "idle", "ball has at most one chase per visit")
	desk.store_piece("bell_ball")

func verify_actor_profiles() -> void:
	var personas := {}
	for id: String in app.model.s5.companions:
		if id not in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(id)
		app.model.camp_goals.select_actor(id)
		app.desktop_view.refresh()
		var pet: Node2D = app.desktop_view.pet_life
		check(pet.actor == id and pet.has_clip(&"idle", pet.visual.idle), "%s initializes with an authored idle" % id)
		personas[pet.personality.idle] = true
		pet.rng.seed = 213
		pet.life.activity = "natural"
		pet.schedule("walk")
		var natural: float = pet.scheduled.walk - pet.clock
		pet.rng.seed = 213
		pet.life.activity = "lively"
		pet.schedule("walk")
		check(pet.scheduled.walk - pet.clock < natural, "%s lively cadence increases frequency" % id)
		pet.life.activity = "natural"
	check(personas.size() == 8, "all eight companions have their own idle timing")

func verify_rest_and_routing(pet: Node2D) -> void:
	var previous_plant: Array = desk.placements().plant.position.duplicate()
	place_at("plant", Vector2i(-980, -515))
	place_at("bowl", Vector2i(-794, -468))
	desk.cooldowns.clear()
	app.companion_window.position = Vector2i(-1200, -630)
	app.pet_anchor = app.desktop_foot()
	var counts := {"plant": 0, "bowl": 0, "": 0}
	pet.rng.seed = 92216
	for attempt in 120:
		var choice: String = pet.preferred_desk_piece(true)
		counts[choice] += 1
	check(counts.bowl > counts.plant * 2 and counts.plant > 0, "food preference beats a reachable second option")
	var obstacle: Rect2 = desk.bounds("plant")
	var floor_y := obstacle.end.y - obstacle.size.y * .12
	var origin := Vector2(obstacle.position.x - 90, floor_y)
	var destination := Vector2(obstacle.end.x + 88, floor_y)
	# At the default 2x zoom the enlarged bowl covers the old destination.
	# Verify the refusal, then keep the destination clear for the detour.
	var bowl_at: Vector2i = desk.windows.bowl.position
	if pet.desk_obstacle("bowl").has_point(destination):
		check(pet.desktop_path(origin, destination).is_empty(), "cannot land inside the scaled bowl")
		place_at("bowl", bowl_at - Vector2i(0, 220))
	var path: Array[Vector2] = pet.desktop_path(origin, destination)
	place_at("bowl", bowl_at)
	check(path.size() > 1, "desktop navigation can route around existing furniture")
	pet.interrupt()
	pet.rng.seed = 571
	pet.reset_schedule()
	var before: Dictionary = pet.activity_snapshot().seconds
	for frame in 3600:
		pet.advance(.1, false, false)
		desk.advance(.1)
	var quiet_seconds: float = pet.activity_seconds.quiet - before.quiet
	check(quiet_seconds > 360.0 * .65, "six simulated minutes retain a majority of calm time")
	check(not pet.state.begins_with("desk_") or (pet.remaining > 0.0 and pet.remaining < 260.0), "the simulated scheduler remains in a bounded state")
	desk.store_piece("bowl")
	desk.placements().plant.position = previous_plant
	desk.sync(true)
	desk.area = TEST_AREA

func verify_fullscreen() -> void:
	app.model.state.settings.pet_fullscreen_hide = true
	app.boss_key.ready = true
	app.boss_key.fullscreen_sample = 1
	app.poll_overlay_fullscreen()
	check(not app.overlay_hidden, "one fullscreen sample does not hide")
	app.boss_key.fullscreen_sample = 1
	app.poll_overlay_fullscreen()
	check(app.overlay_hidden and not app.companion_window.visible and desk.windows.is_empty(), "two fullscreen samples hide both surfaces")
	app.minimized_to_tray = true
	app.boss_key.fullscreen_sample = 0
	app.poll_overlay_fullscreen()
	check(app.overlay_hidden and not app.companion_window.visible, "manual tray hide wins over fullscreen recovery")
	app.minimized_to_tray = false
	app.boss_key.fullscreen_sample = 0
	app.poll_overlay_fullscreen()
	app.boss_key.fullscreen_sample = 0
	app.poll_overlay_fullscreen()
	check(not app.overlay_hidden and app.companion_window.visible and desk.placed("plant"), "fullscreen exit restores overlays and placement")
	app.boss_key.ready = false
