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
		saw_both = saw_both or (view.hand_depth.x > 0.0 and view.hand_depth.y > 0.0)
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
	check(app.model.state.mode == "typing" and is_instance_valid(view), "tray action opens the typing duet")
	check(app.companion_window.unfocusable and app.companion_window.content_scale_size == view.CANVAS, "duet uses the no-focus companion window and its own canvas")
	check(view.get_node("TypingArtwork").texture.get_size() == Vector2(1774, 887), "integrated duet sheet loaded")
	check(app.desktop_view.input_polygon().size() == 6, "separate native hit region")
	check(app.audio.desktop_mute, "typing mode mutes desktop audio")
	app.request_save()
	check(app.flush_save(), "typing mode saves successfully")
	var saved = app.store.load_state()
	check(saved is Dictionary and saved.get("mode") == "typing", "typing mode restores from disk")
	view.advance(.2, Vector2(136, 45), false)
	check(view.look[0].x > 0 and view.look[1].x < 0, "each character calculates the direction from its own position")
	view.feed(PackedByteArray([1, 3, 4, 5]))
	check(view.hand_depth.x > 0.0 and view.hand_depth.y > view.hand_depth.x, "overlapping lanes and heavier Enter")
	check(view.rig.get_shader_parameter("blue_hands") == view.rig.get_shader_parameter("orange_hands"), "a shared key beat deforms both arms together")
	view.reset()
	view.feed(PackedByteArray([9]))
	check(view.rig.get_shader_parameter("blue_hands") == Vector2(0, 1) and view.rig.get_shader_parameter("orange_hands") == Vector2(1, 0), "space uses the two inner hands")
	view.advance(.4, Vector2(136, 45), false)
	check(view.hand_depth == Vector2.ZERO, "hands release after a quick press or missed break")
	var right := InputEventMouseButton.new()
	right.position = Vector2(90, 100)
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	app.companion_window.push_input(right, true)
	await process_frame
	await process_frame
	check(app.companion_menu.visible, "right click opens the typing mode menu")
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
		view.reset()
		await process_frame
		await RenderingServer.frame_post_draw
		var neutral: Image = app.companion_window.get_texture().get_image()
		neutral.save_png(report.get_basename() + ".png")
		view.feed(PackedByteArray([1, 3]))
		await process_frame
		await RenderingServer.frame_post_draw
		var pressed: Image = app.companion_window.get_texture().get_image()
		pressed.save_png(report.get_basename() + "_pressed.png")
		check(neutral.get_data() != pressed.get_data(), "hand parameters change rendered pixels")
		app.desktop_view.set_process(true)
	app.minimize_to_tray()
	await process_frame
	check(not app.typing_listening and app.typing_input.runner.is_empty() and view.hand_depth == Vector2.ZERO, "hide stops the native helper and clears the hands")
	app.tray_action("typing")
	await process_frame
	check(app.typing_listening and app.companion_window.visible, "tray restores the duet")
	app.switch_mode("pet")
	await process_frame
	check(app.model.state.mode == "pet" and app.desktop_view.sprite != null and not app.typing_listening, "return restores the ordinary pet")
	var file := FileAccess.open(report, FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions": assertions, "failures": failures}, "\t"))
	file.close()
	print(JSON.stringify({"assertions": assertions, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

