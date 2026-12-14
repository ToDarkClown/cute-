extends SceneTree

const App := preload("res://scenes/garden_guard/app.tscn")
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Actors := View.Actors
const CENTER := Vector2(135, 135)
var assertions := 0
var failures: Array[String] = []
var app: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)

func run() -> void:
	app = App.instantiate()
	root.add_child(app)
	while app.startup_restoring:
		await process_frame
	var state: Dictionary = app.model.state
	var settings: Dictionary = state.settings
	app.switch_mode("typing")
	var view: Control = app.desktop_view.typing_view
	check(view.actor_id == Actors.DEFAULT, "fresh profile defaults to the typing cat")
	check(not app.select_typing_companion("deepseek"), "locked chicken cannot be equipped")
	check(not app.select_typing_companion("healer"), "unadapted actor cannot be equipped")
	var menu: RefCounted = app.s4_menu.pet_menu_ui()
	menu.typing_companions()
	# The typing picker uses the companion hint; guard_unlock_hint may add a
	# campaign gate for the same actor, so the card must be looked up with the
	# hint the card itself renders.
	var locked_card: Button = button_with_tooltip(menu.body,
		app.model.definition("deepseek").name + " · " + app.model.companion_unlock_hint("deepseek"))
	check(locked_card != null and locked_card.disabled, "locked card keeps its unlock hint and disables selection")
	app.close_modal()
	check(not app.art.textures.has("s6_typing_fog_body") and not app.art.textures.has("s6_typing_chicken_body"),
		"typing entry does not preload the other actors")
	var id := view.get_instance_id()
	state.profile.unlocked.append_array(["deepseek", "fog"])
	app.model.camp_goals.select_actor("deepseek")
	settings.typing_locked = true
	settings.camp_mute = true
	settings.topmost = true
	app.apply_mode()
	var window: Window = app.companion_window
	window.position = Vector2i(180, 130)
	var original_size := window.size
	menu.show_typing()
	check(menu._typing_choices().size() == 3, "picker contains only the three supported actors")
	menu.typing_companions()
	var fog: Button = button_with_tooltip(menu.body, app.model.definition("fog").name)
	check(fog != null, "picker creates an actionable fog card")
	if DisplayServer.get_name() == "headless":
		window.position = Vector2i(370, 80)
		app.place_companion_menu()
		var work := Rect2i(0, 0, 1280, 720)
		var popup := Rect2i(app.companion_menu.position, app.companion_menu.size)
		check(work.encloses(popup) and not popup.intersects(Rect2i(window.position, window.size)),
			"picker uses the available side without covering a centered large typing pet")
		window.position = Vector2i(180, 130)
	if fog != null:
		fog.pressed.emit()
	check(view.actor_id == "fog" and not app.modal_open, "click equips the fog and closes the menu")
	check(window.position == Vector2i(180, 130) and window.size == original_size, "switch preserves the window geometry")
	check(settings.typing_locked and settings.camp_mute and settings.topmost, "switch preserves settings")
	check(state.camp.selected_companion_id == "deepseek", "typing never overwrites the companion selection")
	check(view.get_instance_id() == id and is_instance_valid(view.head_sprite)
		and view.head_sprite.get_parent() == view, "the picker reuses the view and head node")
	await verify_idle_budget(view)
	verify_picker_recovery(menu, view)
	var texture_path: String = app.art.config.textures.s6_typing_chicken_body
	app.art.config.textures.s6_typing_chicken_body = "res://".path_join("missing.png")
	check(not view.set_actor(app.art, "deepseek") and view.actor_id == Actors.DEFAULT, "missing texture falls back to the cat")
	app.art.config.textures.s6_typing_chicken_body = texture_path
	for actor: String in Actors.roster:
		verify_animation(view, actor)
	verify_scale(view)
	for actor in ["fog", "deepseek", "claude", "deepseek", "fog"]:
		app.dispatch_typing_events(PackedInt32Array([30]))
		check(app.select_typing_companion(actor), "switch to " + actor + " during input")
		check(view.held.is_empty() and not view.mouse_engaged() and view.get_instance_id() == id,
			"only the current actor receives input")
	check(app.typing_listening and is_instance_valid(view.head_sprite), "one view and one active input subscription")
	# Headless DisplayServer has no tray or HWND. Drive the same visibility
	# transition that the tray adapter requests once it is available.
	app.minimized_to_tray = true
	app.apply_mode()
	await process_frame
	await process_frame
	check(not app.typing_listening, "hide stops the input subscription")
	var hidden_clock: float = view.clock
	for _i in 4:
		await process_frame
	check(view.clock == hidden_clock, "hidden actor does no animation work")
	app.restore_from_tray()
	check(app.typing_listening and app.desktop_view.typing_view.actor_id == "fog", "restore returns to the chosen actor")
	app.dispatch_typing_events(PackedInt32Array([30]))
	app.switch_mode("pet")
	var pet: Node2D = app.desktop_view.pet_life
	check(not app.typing_listening and pet.actor == "deepseek", "companionship restores its own chicken and suspends typing")
	verify_companion_chicken(pet)
	app.switch_mode("typing")
	check(app.desktop_view.typing_view.actor_id == "fog", "typing restores its own fog")
	settings.typing_actor = "deepseek"
	app.model.migrate_settings(settings)
	check(not settings.has("typing_actor") and settings[Actors.SAVE_KEY] == "fog", "legacy cleanup preserves the new picker field")
	var deadline := Time.get_ticks_msec() + 2000
	while not app.pending_save.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	check(app.pending_save.is_empty(), "last queued snapshot is submitted")
	check(app.flush_save(), "isolated save flushes")
	var saved: Variant = app.store.load_state()
	check(saved is Dictionary and saved.settings.get(Actors.SAVE_KEY) == "fog"
		and saved.camp.selected_companion_id == "deepseek", "disk round-trip preserves both choices")
	if saved is Dictionary:
		root.remove_child(app)
		app.free()
		app = App.instantiate()
		root.add_child(app)
		while app.startup_restoring:
			await process_frame
		check(app.desktop_view.typing_view != null and app.desktop_view.typing_view.actor_id == "fog",
			"new application instance restores the persisted typing actor")
	finish()

func button_with_tooltip(node: Node, title: String) -> Button:
	if node is Button and node.tooltip_text == title:
		return node
	for child in node.get_children():
		var found := button_with_tooltip(child, title)
		if found != null:
			return found
	return null

func verify_picker_recovery(menu: RefCounted, view: Control) -> void:
	# A present import sidecar can pass ResourceLoader.exists even after sync
	# leaves load() returning null. Simulate that exact cache, never remove files.
	var prefs: Dictionary = app.model.state.settings
	var old_size: Vector2i = app.companion_window.size
	var before: Texture2D = view.art_layers.body.texture
	var alias := "s6_typing_chicken_eye"
	var original: String = app.art.config.textures[alias]
	check(view.actor_id == "fog" and prefs[Actors.SAVE_KEY] == "fog", "visible non-default prior actor")
	for broken in ["missing_entry", "cold_load"]:
		app.clear_notice()
		menu.typing_companions()
		var card := button_with_tooltip(menu.body, app.model.definition("deepseek").name)
		check(card != null and not card.disabled, "chicken card operable before " + broken)
		if card == null:
			app.close_modal()
			return
		if broken == "missing_entry":
			app.art.config.textures.erase(alias)
		else:
			app.art.textures[alias] = null
		card.pressed.emit()
		check(view.actor_id == "fog" and view.requested_actor == "fog" and view.art_layers.body.texture == before,
			broken + ": failed click keeps the active fog and its visual rig")
		check(app.modal_open and app.toast.visible and "失败" in app.toast.text, broken + ": menu remains open and explains failure")
		check(prefs[Actors.SAVE_KEY] == "fog" and app.companion_window.size == old_size,
			broken + ": preference and size unchanged")
		app.art.config.textures[alias] = original
		if broken == "cold_load":
			check(not app.art.textures.has(alias), "null cache evicted, no poisoned retry")
		card.pressed.emit()
		check(not app.modal_open and view.actor_id == "deepseek" and prefs[Actors.SAVE_KEY] == "deepseek",
			broken + ": retry the same card after restoration")
		if app.modal_open:
			app.close_modal()
		app.art.textures.erase(alias)
		check(app.select_typing_companion("fog"), "return to fog")
	app.clear_notice()
	app.flush_save()
	# A refusal from the existing save gate must not silently equip a role
	# that cannot survive a restart. Never alter or open an external profile.
	var prior_pause: bool = app.paused
	var prior_notice: bool = app.autosave_error
	app.autosave_error = true
	app.save_failure = true
	var accepted: bool = app.select_typing_companion("deepseek")
	app.save_failure = false
	app.autosave_error = prior_notice
	app.paused = prior_pause
	check(not accepted and view.actor_id == "fog" and prefs[Actors.SAVE_KEY] == "fog",
		"existing save refusal keeps the current actor and preference")
	check(app.select_typing_companion("fog"), "normal selection still available")

func verify_idle_budget(view: Control) -> void:
	view.reset()
	for _i in 8:
		view.advance(.09, CENTER, false)
	app.update_garden_presentation()
	check(Engine.max_fps == 30, "quiet typing uses the 30 FPS low-power cap")
	app.dispatch_typing_events(PackedInt32Array([30]))
	app.update_garden_presentation()
	check(Engine.max_fps == 60, "a key promptly requests the active frame cap")
	view.reset()
	app.flush_save()
	var sequence: int = app.model.state.save_sequence
	app.save_timer = 5.0
	await process_frame
	await process_frame
	check(app.save_timer < 5.0 and app.pending_save.is_empty() and app.save_thread == null
		and app.model.state.save_sequence == sequence, "quiet typing skips unchanged autosaves")

func verify_animation(view: Control, actor: String) -> void:
	check(app.select_typing_companion(actor), "load " + actor)
	view.reset()
	for entry in [[11, 0], [30, 1]]:
		var scan: int = entry[0]
		var hand: int = entry[1]
		view.feed(PackedInt32Array([scan]))
		view.advance(.074, CENTER, false)
		var actual: Vector2 = view.rendered_paw_tip(hand, view.live_body_transform())
		var target: Vector2 = view.key_contact(view.key_map[scan], hand)
		check(actual.distance_to(target) < 1.5, "%s hand %s lands on cap (%s vs %s)" % [actor, hand, actual, target])
		view.reset()
	if actor != Actors.DEFAULT:
		verify_key_range(view, actor)
	view.advance(.06, CENTER, false)
	view.advance(.06, CENTER + Vector2(30, 24), false)
	check(view.mouse_engaged() and view.mouse_motion.length() <= 2.4, actor + " bounded pointer movement")
	view.feed_mouse(5)
	view.feed(PackedInt32Array([11]))
	view.advance(.074, CENTER + Vector2(30, 24), false)
	check(view.mouse_buttons == 3 and view.mouse_mix > .8 and view.held[11].hand == 0,
		actor + " holds both mouse buttons and types on the other channel")
	view.feed_mouse(10)
	view.feed(PackedInt32Array([11 | View.RELEASE]))
	for i in 600:
		var scan := 11 if i % 2 == 0 else 30
		view.feed(PackedInt32Array([scan, scan | View.RELEASE]))
		view.advance(.003, CENTER, false)
	check(view.held.is_empty() and view.bubbles.size() <= 4 and view.strikes.size() == 2,
		actor + " bounds fast input without retaining key packets")
	for _i in 300:
		view.advance(.09, CENTER, false)
	check(view.sleep_mix == 0.0 and view.idle_stage() == View.Idle.SCREEN, actor + " still awake after the old timeout")
	for _i in ceili((View.SLEEP_AFTER + 1.0) / .09) - 300:
		view.advance(.09, CENTER, false)
	check(view.sleep_mix == 1.0 and view.strikes[0].is_empty() and view.strikes[1].is_empty(), actor + " goes quiet")
	view.feed(PackedInt32Array([30]))
	view.advance(.08, CENTER, false)
	check(view.sleep_mix < .6 and not view.held.is_empty(), actor + " wakes on the next key")

func verify_key_range(view: Control, actor: String) -> void:
	for scan: int in view.key_map:
		view.reset()
		var key: Dictionary = view.key_map[scan]
		var cap: Rect2 = key.rect
		var hand := 0 if key.id == "space" or cap.get_center().x < view.GUARD_X else 1
		view.feed(PackedInt32Array([scan]))
		view.advance(.074, CENTER, false)
		cap.position.y += view.cap_depth(key.id)
		var actual: Vector2 = view.rendered_paw_tip(hand, view.live_body_transform())
		check(cap.has_point(actual), "%s reaches the %s cap with its own rig" % [actor, key.id])
	view.reset()

func verify_scale(view: Control) -> void:
	for actor: String in Actors.roster:
		app.select_typing_companion(actor)
		for factor in [.5, 1.25, 2.0, 3.0]:
			app.set_companion_scale("typing", factor)
			var extent: Vector2 = app.companion_window.size
			var fitting: bool = app.companion_window.content_scale_size == view.canvas
			for point: Vector2 in app.desktop_view.input_polygon():
				fitting = fitting and Rect2(Vector2.ZERO, extent).has_point(point)
			check(fitting, "outline fits at %s for %s" % [factor, actor])

func verify_companion_chicken(pet: Node2D) -> void:
	check(pet.can_walk() and pet.has_clip(&"walk_no_ball", 5), "six no-ball steps available in companion mode")
	check(pet.has_clip(&"walk", 5) and pet.has_clip(&"eat", 5) and pet.has_clip(&"eat_no_ball", 4),
		"new clips coexist with the original basketball clips")
	var library: SpriteFrames = pet.motion.body.sprite_frames
	check(library.get_animation_loop(&"walk_no_ball") and not library.get_animation_loop(&"eat_no_ball"),
		"only the walk loops")
	for i in 6:
		var frame: AtlasTexture = library.get_frame_texture(&"walk_no_ball", i)
		check(frame.region == Rect2(i * 512, 0, 512, 512) and frame.atlas.get_size() == Vector2(3072, 512),
			"walk frame %s is correctly sliced" % i)
	pet.speed = 15.0
	pet.sync_body()
	check(pet.motion.body.animation == &"walk_no_ball", "ordinary travel uses no-ball steps")
	pet.interrupt()
	var settings: Dictionary = app.model.state.settings
	settings.pet_range = "screen"
	var desk: RefCounted = app.desk_furniture
	app.model.state.camp.pet_life.furniture.append("bowl")
	window_position_for_visit()
	desk.place("bowl")
	desk.area = Rect2i(0, 0, 1280, 720)
	var initial: Vector2 = app.desktop_foot()
	var bowl_position := Vector2i(initial + Vector2(225, -35))
	desk.windows.bowl.position = bowl_position
	desk.placements().bowl.position = [bowl_position.x, bowl_position.y]
	pet.begin_desk_visit("bowl", true)
	check(pet.state == "desk_travel", "a distant food bowl now starts a chicken visit")
	for _i in 360:
		if pet.state == "desk_eat":
			break
		pet.advance(.05, false, false)
	check(pet.state == "desk_eat" and app.desktop_foot().distance_to(initial) > 100.0, "chicken reaches the distant bowl")
	check(pet.motion.body.animation == &"eat_no_ball", "bowl visits use no-ball eating")
	pet.sync_chicken_art({"skin": "test"})
	check(not pet.can_walk(), "unadapted outfit uses the safe companionship poses")

func window_position_for_visit() -> void:
	app.companion_window.position = Vector2i(120, 100)
	app.overlay_work_area = Rect2i(0, 0, 1280, 720)
	app.update_pet_home()

func finish() -> void:
	var report := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions": assertions, "failures": failures}, "  "))
	print("S6 TYPING ", assertions, " assertions, failures ", failures)
	quit(0 if failures.is_empty() else 1)
