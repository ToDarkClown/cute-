extends SceneTree
## P03: feed the real furniture Window signal and advance the real companion.
## --visible is optional, Win10 only and opt-in. It posts to the test HWND
## without moving the system pointer. No desktop image or key capture.
const DT := .025
const AREA := Rect2i(0, 0, 3072, 1824)
var app: Node
var desk: RefCounted
var pet: Node2D
var settings: Dictionary
var camp: Dictionary
var failures := []
var assertions := 0
var trips := []
var notices := {}
var combinations := 0
var missing_gait := []
var native_samples := []
var pressed_at := 0
var released_at := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	assertions += 1
	if not value:
		failures.append(label)

func at(id: String, position: Vector2i) -> void:
	desk.windows[id].position = position
	desk.placements()[id].position = [position.x, position.y]

func setup(distance: int, policy := "nearby", dpi := 192) -> void:
	pet.interrupt()
	app.clear_notice()
	settings.pet_locked = false
	settings.reduced_motion = false
	settings.pet_range = policy
	camp.sleep = false
	app.model.camp_goals.animate("idle")
	pet.rng.seed = 65513
	pet.cooldowns.clear()
	pet.life.mode = "free"
	pet.focus_deadline = 0
	pet.focus_left = 0
	pet.life.activity = "natural"
	pet.offset = 0
	pet.ground_depth = 0
	pet.facing = 1
	desk.cooldowns.clear()
	if not desk.placed("cushion"):
		desk.place("cushion")
	if DisplayServer.get_name() == "headless":
		desk.area = AREA
		desk._set_display_dpi(dpi)
		for id in desk.windows:
			desk.windows[id].size = Vector2i(Vector2(desk.ART[id][1]) * desk.factor)
	app.companion_window.position = desk.area.position + Vector2i(160, 165)
	app.pet_anchor = app.desktop_foot()
	app.companion_window.position -= Vector2i(16, 0)
	var margin: float = (pet.fit.footprint * .5 + 5) * app.desktop_view.window_factor()
	var origin: Vector2 = app.pet_home() + Vector2(distance + margin, -desk.windows.cushion.size.y * .9)
	at("cushion", Vector2i(origin.round()))
	if "plant" in desk.windows:
		at("plant", Vector2i(24, 24))
	if "bowl" in desk.windows:
		at("bowl", Vector2i(160, 54))
	desk.advance(.25)

func button(id: String, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = Vector2(desk.windows[id].content_scale_size) * .5
	desk.windows[id].window_input.emit(event)

func tap(id := "cushion", hold := false) -> void:
	button(id, true)
	check(desk.grabbed == id, "window owns down " + id)
	if hold:
		pet.advance(DT, false, false)
	button(id, false)
	check(desk.grabbed.is_empty(), "window released " + id)

func until(target: String, max_steps := 720, returning := false) -> bool:
	for n in max_steps:
		if pet.state == target and pet.desk_returning == returning:
			return true
		pet.advance(DT, false, false)
		desk.advance(DT)
	return false

func clean(label: String) -> void:
	check(pet.state == "idle" and pet.interaction_id == "" and not pet.desk_manual, label + " / idle")
	check(not pet.desk_home.is_finite() and not pet.desk_returning and not pet.leaving_cushion, label + " / no bypass")
	check(pet.desk_route_points.is_empty() and not pet.desk_lip.visible, label + " / route and lip cleared")

func repeat_current(stage: String, count: int) -> void:
	var left: float = pet.remaining
	var goal: Vector2 = pet.desk_goal
	for n in count:
		tap("cushion", true)
		check(pet.state == stage and pet.interaction_id == "cushion" and pet.desk_goal == goal, stage + " remains in flight")
		var expected := left if stage == "desk_travel" else left - (n + 1) * DT
		check(is_equal_approx(pet.remaining, expected), stage + " no reset")

func round_trip(distance: int, policy: String, dpi: int, mode: String, obstacle := false) -> void:
	setup(distance, policy, dpi)
	if mode == "focus":
		pet.start_focus(12)
	else:
		pet.life.mode = mode
	var timer: int = pet.focus_deadline
	var home: Vector2 = app.pet_home()
	var start: Vector2 = app.desktop_foot()
	var seat: Vector2 = pet.desk_seat()
	var label := "%d/%s/%d/%s/%s" % [distance, policy, dpi, mode, obstacle]
	if obstacle:
		at("plant", Vector2i(home + Vector2(170, -desk.windows.plant.size.y * .9)))
	if policy == "nearby":
		check(not app.pet_can_reach(seat), label + " seat outside circle")
		if distance > 155:
			check(not pet.desk_entry("cushion").is_finite(), label + " auto entry rejected")
			pet.begin_desk_visit("cushion")
			clean(label + " autonomous refusal")
			check(not app.toast.visible, label + " no automatic warning")
	if policy == "screen" and distance > 280:
		check(pet.preferred_desk_piece(true) != "cushion", label + " auto 280 cap")
	desk.cooldowns.cushion = desk.clock + 120.0
	var before: Dictionary = desk.placements().duplicate(true)
	var t := Time.get_ticks_usec()
	tap()
	var usec := Time.get_ticks_usec() - t
	var piece: Control = desk.windows.cushion.get_child(0)
	check(pet.state == "desk_travel" and pet.desk_manual, label + " manual accepted despite cooldown")
	check(piece.flash_left > 0 and piece.self_modulate != Color.WHITE, label + " feedback before motion")
	check(app.desktop_foot() == start, label + " no teleport")
	var entry: Vector2 = pet.desk_goal
	var detour := false
	for waypoint in [pet.desk_route] + pet.desk_route_points:
		if waypoint != pet.desk_goal and not app.pet_can_reach(waypoint):
			detour = true
	if obstacle:
		check(detour, label + " off-circle waypoint")
	repeat_current("desk_travel", 3)
	check(until("desk_board"), label + " at cushion")
	check(piece.flash_left == 0 and piece.self_modulate == Color.WHITE, label + " single flash expired")
	repeat_current("desk_board", 2)
	check(until("desk_sleep") and pet.desk_lip.visible and app.desktop_foot().distance_to(seat) < 2.0, label + " asleep")
	repeat_current("desk_sleep", 5)
	check(not camp.sleep and app.pet_home() == home and settings.pet_range == policy, label + " sleep stays local")
	if policy == "nearby":
		check(not app.pet_can_reach(seat), label + " no global bypass during visit")
	pet.remaining = .01
	check(until("desk_wake"), label + " wake")
	repeat_current("desk_wake", 2)
	check(until("desk_travel") and pet.leaving_cushion and not pet.desk_lip.visible, label + " step off")
	var returning := policy == "nearby" and distance > 155
	if returning:
		check(until("desk_travel", 720, true) and pet.desk_goal == home, label + " returning")
		repeat_current("desk_travel", 2)
	check(until("idle"), label + " finished")
	clean(label)
	var finish: Vector2 = app.desktop_foot()
	check(finish.distance_to(home if returning else entry) <= 2.0, label + " endpoint")
	check(app.pet_can_reach(finish) and home == app.pet_home() and policy == app.position_range(), label + " autonomous range restored")
	check(not camp.sleep and pet.life.mode == mode and pet.focus_deadline == timer and not app.toast.visible, label + " no clock or camp changes")
	check(desk.placements() == before, label + " no furniture writes")
	trips.append({"case":label, "entry":home.distance_to(entry), "seat":home.distance_to(seat), "foot_after":home.distance_to(finish), "return_leg":returning, "off_circle_corner":detour, "dispatch_us":usec})

func blocked() -> void:
	for kind: String in ["locked", "fixed", "reduced", "sleep", "edge", "blocked", "no_gait"]:
		setup(225)
		var before: Vector2 = app.desktop_foot()
		var fps: float = pet.visual.walk_fps
		var expected := ""
		match kind:
			"locked":
				settings.pet_locked = true
				expected = "锁定"
			"fixed":
				settings.pet_range = "fixed"
				expected = "固定"
			"reduced":
				settings.reduced_motion = true
				expected = "减少动作"
			"sleep":
				camp.sleep = true
				expected = "唤醒"
			"edge":
				at("cushion", Vector2i(480, desk.area.end.y - desk.windows.cushion.size.y))
				expected = "往里挪"
			"blocked":
				# Blocking just one entrance now leaves a legal detour.
				at("plant", Vector2i(pet.desk_seat() - Vector2(desk.windows.plant.size) * Vector2(.5, .9)))
				expected = "挡住"
			"no_gait":
				pet.visual.walk_fps = 0.0
				expected = "没有行走"
		tap()
		clean(kind)
		check(app.toast.visible and expected in app.toast.text and not app.modal_open, kind + " nonmodal feedback")
		check(desk.windows.cushion.get_child(0).flash_left == 0.0, kind + " not acknowledged")
		check(app.desktop_foot() == before and camp.sleep == (kind == "sleep"), kind + " untouched")
		notices[kind] = app.toast.text
		pet.visual.walk_fps = fps
	setup(225)
	app.notify("保存失败")
	settings.pet_locked = true
	tap()
	check(app.toast.text == "保存失败", "save notice retained")
	app.clear_notice()

func replace_request() -> void:
	setup(320)
	var home: Vector2 = app.pet_home()
	var target: Vector2 = pet.desk_seat() # Block all entrances, not just the nearest.
	at("plant", Vector2i(target - Vector2(desk.windows.plant.size) * Vector2(.5, .9)))
	at("bowl", Vector2i(home + Vector2(80, 145)))
	tap("bowl")
	var original: Vector2 = pet.desk_goal
	tap("cushion", true)
	check(pet.interaction_id == "bowl" and pet.desk_goal == original and not desk.cooldowns.has("bowl"), "blocked request preserves earlier valid choice")
	at("plant", Vector2i(30, 30))
	tap()
	check(pet.interaction_id == "cushion" and pet.desk_home == home and not app.toast.visible, "valid request replaces and clears own hint")
	check(until("desk_sleep"), "current request reaches cushion")
	tap("bowl")
	check(pet.interaction_id == "bowl" and not pet.desk_lip.visible and not camp.sleep, "valid request replaces occupied cushion")
	check(until("desk_eat") and until("idle"), "replacement completes snack and return")
	clean("replacement")
	check(app.pet_can_reach(app.desktop_foot()) and app.pet_home() == home, "replacement ends in circle")
	setup(320)
	at("plant", Vector2i(home + Vector2(335, 70)))
	tap("plant")
	check(until("desk_observe") and until("idle"), "observation returns")
	check(app.pet_can_reach(app.desktop_foot()), "plant in circle")
	clean("plant")

func cancellation() -> void:
	for kind: String in ["store", "hide", "drag_piece", "sleep_store", "mode", "home", "range", "lock", "camp", "drag_pet", "return_store", "timeout"]:
		setup(225)
		tap()
		if kind in ["drag_pet", "return_store", "sleep_store"]:
			check(until("desk_sleep"), kind + " sleeping")
			if kind != "sleep_store":
				pet.remaining = .01
				check(until("desk_travel", 500, true), kind + " returning")
		var before: Vector2 = app.desktop_foot()
		match kind:
			"store", "sleep_store", "return_store":
				desk.windows.cushion.close_requested.emit()
			"hide":
				var budget: float = pet.remaining
				pet.advance(DT, false, true)
				check(pet.suspended and pet.desk_manual and pet.remaining == budget, "hidden travel is suspended")
				pet.advance(0.0, false, false)
				check(not pet.suspended and pet.state == "desk_travel", "unhidden travel resumes")
				desk.windows.cushion.close_requested.emit()
			"drag_piece":
				button("cushion", true)
				desk.mouse_start -= Vector2i(36, 0)
				desk.windows.cushion.window_input.emit(InputEventMouseMotion.new())
				button("cushion", false)
			"mode":
				pet.set_mode("quiet")
			"home":
				app.pet_anchor += Vector2(74, 0)
				pet.advance(DT, false, false)
			"range":
				settings.pet_range = "screen"
				pet.advance(DT, false, false)
			"lock":
				settings.pet_locked = true
				pet.advance(DT, false, false)
			"camp":
				camp.sleep = true
				pet.advance(DT, false, false)
				check(camp.sleep, "camp sleep retained")
			"drag_pet":
				var view = app.desktop_view
				var down := InputEventMouseButton.new()
				down.pressed = true
				down.button_index = MOUSE_BUTTON_LEFT
				view.character_input(down)
				view.move_character(view.down + Vector2i(75, 0))
				view.release_character()
				pet.advance(.1, false, false)
				check(app.pet_home() == before + Vector2(75, 0) and app.desktop_foot() == app.pet_home(), "player drag wins on return")
			"timeout":
				pet.remaining = .001
				pet.advance(DT, false, false)
				check(app.toast.visible and "远" in app.toast.text, "expired travel budget has feedback")
		clean(kind)
		if kind != "drag_pet":
			check(app.desktop_foot() == before, kind + " no snap")

func disk_and_switch() -> void:
	setup(225)
	app.remember_window()
	var window_before: Dictionary = settings.pet_window.duplicate(true)
	var origin: Array = window_before.position
	var profile: Dictionary = app.model.state.profile.duplicate(true)
	var materials: Dictionary = camp.materials.duplicate(true)
	var life: Dictionary = camp.pet_life.duplicate(true)
	tap()
	check(until("desk_sleep"), "save during active visit")
	app.remember_window()
	check(settings.pet_window == window_before and profile == app.model.state.profile and life == camp.pet_life and materials == camp.materials, "home position, inventory, bond, preferences unchanged")
	check(app.flush_save() and app.store.save(app.model.state), "isolated disk write")
	var restored: Dictionary = app.store.load_state()
	check(restored.settings.pet_window.position == origin, "saved original home")
	check(restored.settings.pet_range == "nearby" and not restored.camp.sleep, "saved range and camp sleep")
	# Save/load JSON normalizes numeric types and actor records.
	var normalized: Dictionary = JSON.parse_string(JSON.stringify(life))
	if JSON.parse_string(JSON.stringify(restored.camp.pet_life)) != normalized:
		print("isolated life before/after: ", life, restored.camp.pet_life)
		failures.append("saved life unexpectedly changed")
	check(restored.camp.pet_life.desktop_furniture == life.desktop_furniture, "saved placements only")
	app.switch_mode("typing")
	check(desk.windows.is_empty() and not is_instance_valid(app.desktop_view.pet_life), "typing releases pet and windows")
	app.switch_mode("pet")
	pet = app.desktop_view.pet_life
	check(app.companion_window.position == Vector2i(origin[0], origin[1]), "switch restores home not occupied seat")
	clean("restored")

func verify_furniture_zoom() -> void:
	pet.interrupt()
	for id in desk.USE:
		if id not in camp.pet_life.furniture:
			camp.pet_life.furniture.append(id)
		desk.place(id)
	desk.sync(true)
	var anchor := Vector2i(600, 400)
	for id in desk.USE:
		var extent: Vector2i = desk.windows[id].size
		at(id, anchor - Vector2i(extent.x >> 1, extent.y))
	for zoom in [.5, 1.0, 1.5, 2.0, 3.0, 1.0]:
		app.companion_window.size = Vector2i(Vector2(app.companion_window.content_scale_size) * zoom)
		desk.sync(true)
		for id in desk.USE:
			var w: Window = desk.windows[id]
			var expected := Vector2i(Vector2(desk.ART[id][1]) * desk.ART_SCALE * app.desktop_view.window_factor())
			check(w.size == expected, "%s follows zoom %s" % [id, zoom])
			check(w.position + Vector2i(w.size.x >> 1, w.size.y) == anchor, id + " keeps floor anchor")

func verify_body_actions(id: String) -> void:
	pet.interrupt()
	var sprite: AnimatedSprite2D = pet.motion.body
	for clip in ["sleep_loop", "held", "land", "pet_loop", "celebrate", "play", "drowsy"]:
		app.model.camp_goals.animate(clip)
		var seen := {}
		for sample in 25:
			camp.life_elapsed = sample * (.23 if clip == "sleep_loop" else .065)
			pet.sync_body()
			seen[sprite.frame] = true
			if clip == "play" and id == "claude":
				check(sprite.animation == &"celebrate" or (sprite.animation == &"play" and sprite.frame == 2), "cat reaches without props")
			else:
				check(sprite.animation == ("celebrate" if clip == "play" and id == "deepseek" else clip), id + " " + clip)
		check(seen.size() >= (4 if clip == "sleep_loop" else 2), id + " advances " + clip)
	app.model.camp_goals.animate("idle")

func gait_matrix() -> void:
	var shop = app.model.cosmetic_shop
	var profile: Dictionary = app.model.state.profile
	profile.coins = 2000000
	for id in app.model.s5.companions:
		if id not in profile.unlocked:
			profile.unlocked.append(id)
		app.model.camp_goals.select_actor(id)
		var outfits: Array = [{}]
		for item in shop.items:
			if id in item.get("targets", []) and item.get("slot", "") in ["skin", "head", "color", "aura"]:
				if item.id not in profile.cosmetics.owned:
					profile.cosmetics.owned.append(item.id)
				outfits.append({item.slot: item.id})
		if id == "deepseek":
			for skin in ["deepseek_gamini", "deepseek_gqt"]:
				for piece in outfits.duplicate():
					if piece.has("head"):
						outfits.append({"skin":skin, "head":piece.head, "aura":"dew_charms"})
		for outfit: Dictionary in outfits:
			if not shop.apply_outfit(profile, id, outfit).is_empty():
				continue
			app.desktop_view.refresh()
			pet = app.desktop_view.pet_life
			combinations += 1
			check(pet.actor == id, "gait actor " + id)
			if outfit.is_empty():
				verify_body_actions(id)
			if id == "deepseek":
				var sprite: AnimatedSprite2D = pet.motion.body
				check(pet.has_clip("eat_no_ball", 4) and pet.has_clip("walk_no_ball", 5), "no-ball clips " + str(outfit))
				pet.speed = 32.0
				pet.sync_body()
				check(sprite.animation == &"walk_no_ball" and sprite.is_playing(), "walking " + str(outfit))
				pet.speed = 0.0
				if outfit.has("head"):
					var rig = sprite.get_meta("cosmetic_rig")
					for clip in ["walk_no_ball", "eat_no_ball"]:
						for index in sprite.sprite_frames.get_frame_count(clip):
							pet.still(clip, index)
							check(rig.missing.is_empty() and rig.head.visible, "anchored " + str(outfit))
				pet.sync_body()
			if not pet.can_walk():
				missing_gait.append([id, outfit])
				setup(38)
				tap()
				check("行走" in app.toast.text and shop.outfit(profile, id) == outfit, id + " decline keeps outfit")
		shop.apply_outfit(profile, id, {})
	check(combinations >= 128 and missing_gait.is_empty(), "all single items and mixed chicken outfits can walk")

# The P01 Python fixture is not a game resource. Only the opt-in Windows
# capture harness supplies it. Pin the reviewed source across LF/CRLF checkouts.
func native_click_helper() -> String:
	var helper := OS.get_environment("P01_POST_HELPER")
	if not helper.is_absolute_path() or helper.get_file() != "post_p01.py" or not FileAccess.file_exists(helper):
		return ""
	var source := FileAccess.get_file_as_string(helper).replace("\r\n", "\n")
	if source.sha256_text() != "dd8027b0fc7936d384cb4935c8f92f4cdafa47ee7f0298e7167c75b021c6bcbd":
		return ""
	return helper

func receipt(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pressed_at = Time.get_ticks_usec()
		else:
			released_at = Time.get_ticks_usec()

func native(folder: String) -> void:
	# Only the isolated test child's own HWND; no system pointer movement.
	setup(39)
	var w: Window = desk.windows.cushion
	var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, w.get_window_id())
	var helper := native_click_helper()
	var python := OS.get_environment("P01_PYTHON")
	check(OS.get_name() == "Windows" and not python.is_empty() and not helper.is_empty(), "Win32 helper explicitly configured")
	if not failures.is_empty():
		return
	w.window_input.connect(receipt)
	for n in 4:
		var locked := n == 3
		setup(39 if n == 0 else 225)
		settings.pet_locked = locked
		await process_frame
		await RenderingServer.frame_post_draw
		var before := w.get_texture().get_image()
		if n == 0:
			before.save_png(folder.path_join("cushion.png"))
		pressed_at = 0
		released_at = 0
		var log := []
		var code := OS.execute(python, ["-B", helper, str(OS.get_process_id()), str(handle)], log, true, false)
		for frame in 10:
			await RenderingServer.frame_post_draw
			if released_at > 0:
				break
		var end := Time.get_ticks_usec()
		check(code == 0 and pressed_at > 0 and released_at >= pressed_at, "directed HWND click received")
		if not failures.is_empty():
			return
		var row := {"locked":locked, "press_to_frame_ms":(end - pressed_at) / 1000.0, "release_to_frame_ms":(end - released_at) / 1000.0,
			"surface":[w.size.x, w.size.y], "factor":desk.factor, "seat":app.pet_home().distance_to(pet.desk_seat())}
		if locked:
			var notice: Image = app.companion_window.get_texture().get_image()
			notice.save_png(folder.path_join("locked.png"))
			check(app.toast.visible and not app.modal_open and not pet.desk_manual, "native rejection")
			row.notice = app.toast.text
		else:
			var after := w.get_texture().get_image()
			row.changed = 0
			for y in before.get_height():
				for x in before.get_width():
					if after.get_pixel(x,y) != before.get_pixel(x,y):
						row.changed += 1
			if n == 0:
				after.save_png(folder.path_join("acknowledged.png"))
			check(pet.desk_manual and row.changed > 1000, "rendered furniture feedback")
			var foot_before: Vector2 = app.desktop_foot()
			for step in 6:
				pet.advance(DT, false, false)
			check(app.desktop_foot() != foot_before, "physical window starts walking after Win32 receipt")
		native_samples.append(row)
		if not failures.is_empty():
			return

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size() < 2:
		quit(2)
		return
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	camp = app.model.state.camp
	settings = app.model.state.settings
	settings.pet_scale = 1.0
	settings.pet_locked = false
	settings.pet_fullscreen_hide = false
	settings.reduced_motion = false
	if "claude" not in app.model.state.profile.unlocked:
		app.model.state.profile.unlocked.append("claude")
	app.model.camp_goals.select_actor("claude")
	camp.pet_life.furniture.assign(["cushion", "plant", "bowl"])
	app.switch_mode("pet")
	await process_frame
	await process_frame
	app.set_process(false)
	app.desktop_view.set_process(false)
	desk = app.desk_furniture
	pet = app.desktop_view.pet_life
	desk.place("cushion")
	if DisplayServer.get_name() != "headless":
		await native(args[0].get_base_dir())
	else:
		desk.place("plant")
		desk.place("bowl")
		for dpi in [96, 192]:
			round_trip(150, "nearby", dpi, "free")
			round_trip(160, "nearby", dpi, "quiet")
			round_trip(320, "nearby", dpi, "focus", true)
			round_trip(320, "screen", dpi, "free")
		round_trip(39, "nearby", 192, "quiet")
		blocked()
		replace_request()
		cancellation()
		disk_and_switch()
		gait_matrix()
		verify_furniture_zoom()
	var result := {"assertions":assertions, "failures":failures, "trips":trips, "notices":notices,
		"native":native_samples, "outfit_count":combinations, "gait_unavailable":missing_gait}
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(result, "\t"))
	f.close()
	print("P03 ", assertions, " failures: ", failures.slice(0, 12), " native:", native_samples, " outfits:", combinations)
	quit(0 if failures.is_empty() else 1)
