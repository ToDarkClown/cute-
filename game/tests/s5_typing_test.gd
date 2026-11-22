extends SceneTree

const App = preload("res://scenes/garden_guard/app.tscn")
var failures: Array[String] = []
var assertions := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)

func verify_native_keys(app: Node, view: Control) -> void:
	# Use an independent foreground application and send test keys only while its
	# own native window has focus.
	var scenario := """
import ctypes, time, tkinter
user32 = ctypes.windll.user32
user32.GetForegroundWindow.restype = ctypes.c_void_p
user32.GetAncestor.argtypes = [ctypes.c_void_p, ctypes.c_uint]
user32.GetAncestor.restype = ctypes.c_void_p
window = tkinter.Tk()
window.title('Garden Guard typing input test')
window.geometry('260x90+80+80')
field = tkinter.Entry(window)
field.pack(padx=14, pady=18)
window.update()
field.focus_force()
window.update()
hwnd = user32.GetAncestor(window.winfo_id(), 2)
user32.GetWindowThreadProcessId.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
user32.SetForegroundWindow.argtypes = [ctypes.c_void_p]
user32.BringWindowToTop.argtypes = [ctypes.c_void_p]
previous = user32.GetForegroundWindow()
if previous != hwnd:
    thread = ctypes.windll.kernel32.GetCurrentThreadId()
    old_thread = user32.GetWindowThreadProcessId(previous, None)
    attached = old_thread != 0 and old_thread != thread and user32.AttachThreadInput(thread, old_thread, True)
    try:
        user32.BringWindowToTop(hwnd)
        user32.SetForegroundWindow(hwnd)
    finally:
        if attached:
            user32.AttachThreadInput(thread, old_thread, False)
field.focus_force()
window.update()
if user32.GetForegroundWindow() != hwnd:
    raise SystemExit('Could not focus isolated input window')
# The foreground IME may transform key symbols. Count the input events.
seen = []
window.bind_all('<KeyPress>', lambda event: seen.append(event.keycode))
window.update()
keys = [(65, 0x1E), (0x77, 0x42)]
for vk, scan in keys:
    if user32.GetForegroundWindow() != hwnd:
        raise SystemExit('Isolated input window lost focus')
    user32.keybd_event(vk, scan, 0, 0)
window.update()
time.sleep(0.15)
for vk, scan in keys:
    user32.keybd_event(vk, scan, 2, 0)
window.update()
window.after(80, window.quit)
window.mainloop()
print(len(seen), flush=True)
window.destroy()
"""
	var run_script := "exec(__import__('base64').b64decode(__import__('sys').argv[1]))"
	var process := OS.execute_with_pipe("python", PackedStringArray(["-c", run_script, Marshalls.utf8_to_base64(scenario)]), false)
	var saw_both := false
	var deadline := Time.get_ticks_msec() + 3000
	while not process.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
		saw_both = saw_both or (view.held.has(0x1e) and view.held.has(0x42))
		if not OS.is_process_running(process.pid):
			break
	var received := ""
	if not process.is_empty():
		received = process.stdio.get_buffer(1024).get_string_from_utf8().strip_edges()
		var errors: String = process.stderr.get_buffer(1024).get_string_from_utf8().strip_edges()
		if not errors.is_empty():
			print(errors)
	check(received.is_valid_int() and received.to_int() >= 2, "foreground app still receives input during the two test keystrokes")
	check(saw_both, "background companion responds to both native keyboard lanes")
	check(not app.companion_window.has_focus(), "companion did not take keyboard focus")

func run() -> void:
	var app := App.instantiate()
	app.store.folder = "user://typing_regression"
	root.add_child(app)
	app.switch_mode("pet")
	app.s4_menu.pet_menu()
	await process_frame
	check(app.companion_menu.visible, "normal pet has its native context menu")
	var entry: Button
	for button in app.companion_menu.find_children("*", "Button", true, false):
		if button.text == "打字模式":
			entry = button
			break
	check(entry != null, "typing has an entry in the pet's right-click menu")
	if entry != null:
		entry.pressed.emit()
	else:
		app.tray_action("typing")
	await process_frame
	var view: Control = app.desktop_view.typing_view
	check(app.model.state.mode == "typing" and is_instance_valid(view), "tray action opens typing mode")
	check(app.companion_window.unfocusable and app.companion_window.content_scale_size == view.CANVAS, "typing uses the no-focus companion window and its own canvas")
	check(view.get_node("TypingArtwork").texture.get_size() == Vector2(1774, 887), "integrated duet sheet loaded")
	check(app.desktop_view.input_polygon().size() == 6, "separate native hit region")
	check(app.audio.desktop_mute, "typing mode mutes desktop audio")
	app.request_save()
	check(app.flush_save(), "typing mode saves successfully")
	var saved = app.store.load_state()
	check(saved is Dictionary and saved.get("mode") == "typing", "typing mode restores from disk")
	check(view.actor_id == "deepseek" and view.get_child_count() == 2, "only one guard is rendered")
	check(view.key_map.size() == 87 and view.key_map[0x11].label == "W" and view.key_map[0x20].label == "D", "87-key tenkeyless board has physical labels")
	check(view.key_map[0x39].rect.position.y < view.key_map[0x01].rect.position.y and view.key_map[0x01].rect.position.x > view.key_map[0x1e].rect.position.x, "both keyboard axes face the guard")
	check(not view.key_map.has(0x4f), "numeric keypad is absent")
	view.advance(.2, Vector2(360, 65), false)
	check(view.look.x > 0.0 and view.look.y < 0.0 and view.look.length() <= 1.0, "gaze follows a distant pointer with a bounded vector")
	view.feed(PackedInt32Array([0x11, 0x19]))
	view.advance(.08, Vector2(164, 135), false)
	check(view.held.has(0x11) and view.held.has(0x19), "W and P are held independently")
	check(view.hand_depth.x > 0.0 and view.hand_depth.y > 0.0, "opposite hands reach their keys")
	var target: Vector2 = view.key_map[0x11].rect.get_center()
	check(view.hands[1].distance_to(target) < 2.0, "right screen hand contacts W rather than a generic key")
	check(view.floating_keys[0].text == "W" and view.floating_keys[1].text == "P", "floating glyphs match physical keys")
	view.feed(PackedInt32Array([0x11 | 512, 0x19 | 512]))
	for i in 8:
		view.advance(.09, Vector2(164, 135), false)
	check(view.hand_depth == Vector2.ZERO and view.held.is_empty() and view.floating_keys.is_empty(), "break clears held state and effects expire")
	view.reset()
	for id in [0x1e, 0x1f, 0x20, 0x21, 0x22, 0x23, 0x24, 0x25]:
		view.feed(PackedInt32Array([id, id | 512]))
	check(not view.smoke.is_empty(), "eight separate taps within the burst window trigger smoke")
	view.reset()
	for i in 12:
		view.feed(PackedInt32Array([0x11]))
		view.advance(.075, Vector2(164, 135), false)
	check(view.smoke.is_empty(), "one held key cannot trigger the fast typing smoke")
	view.reset()
	var right := InputEventMouseButton.new()
	right.position = Vector2(90, 100)
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	app.companion_window.push_input(right, true)
	await process_frame
	await process_frame
	check(app.companion_menu.visible, "right click opens the typing mode menu")
	var switch_button: Button
	for button in app.companion_menu.find_children("*", "Button", true, false):
		if button.text == "克劳德":
			switch_button = button
			break
	check(switch_button != null, "both guards are available from the typing menu")
	if switch_button != null:
		switch_button.pressed.emit()
	check(view.actor_id == "claude" and view.rig.get_shader_parameter("orange"), "switch chooses Claude on the same single artwork node")
	app.request_save()
	check(app.flush_save() and app.store.load_state().settings.get("typing_actor") == "claude", "typing guard choice persists separately")
	app.close_modal()
	var report := OS.get_cmdline_user_args()[0]
	if DisplayServer.get_name() != "headless":
		for i in 100:
			if app.typing_input.ready:
				break
			await create_timer(.05).timeout
		check(app.typing_input.ready, "Windows Raw Input helper registers its background window")
		await verify_native_keys(app, view)
		app.desktop_view.set_process(false)
		view.select_actor("deepseek")
		view.advance(.1, Vector2(-250, 122), false)
		await process_frame
		await RenderingServer.frame_post_draw
		var neutral: Image = app.companion_window.get_texture().get_image()
		neutral.save_png(report.get_basename() + ".png")
		view.select_actor("claude")
		for id in [0x1e, 0x1f, 0x20, 0x21, 0x22, 0x23, 0x24, 0x25, 0x11, 0x19]:
			view.feed(PackedInt32Array([id, id | 512]))
			view.advance(.038, Vector2(500, 135), false)
		view.advance(.040, Vector2(500, 135), false)
		await process_frame
		await RenderingServer.frame_post_draw
		var pressed: Image = app.companion_window.get_texture().get_image()
		pressed.save_png(report.get_basename() + "_pressed.png")
		check(neutral.get_data() != pressed.get_data(), "actor and keyboard effects change rendered pixels")
		app.desktop_view.set_process(true)
	app.minimize_to_tray()
	await process_frame
	check(not app.typing_listening and app.typing_input.runner.is_empty() and view.hand_depth == Vector2.ZERO, "hide stops the native helper and clears the hands")
	app.tray_action("typing")
	await process_frame
	check(app.typing_listening and app.companion_window.visible, "tray restores typing mode")
	app.switch_mode("pet")
	await process_frame
	check(app.model.state.mode == "pet" and app.desktop_view.sprite != null and not app.typing_listening, "return restores the ordinary pet")
	var file := FileAccess.open(report, FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions": assertions, "failures": failures}, "\t"))
	file.close()
	print(JSON.stringify({"assertions": assertions, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

