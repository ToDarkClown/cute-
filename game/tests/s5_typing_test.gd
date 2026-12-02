extends SceneTree

const App = preload("res://scenes/garden_guard/app.tscn")
var failures: Array[String] = []
var assertions := 0
var warm_entry_ms := -1
var cold_entry_ms := -1
var _finished := false

func _initialize() -> void:
	if "--simulation-only" in OS.get_cmdline_user_args():
		run_simulation.call_deferred()
		_watchdog()
		return
	# 需要桌宠窗口真的显示出来才能验证键盘/手部/原生键位；无头模式下会一直等不到窗口。
	if DisplayServer.get_name() == "headless":
		print("S5_TYPING SKIP: 需要真实窗口，请去掉 --headless 运行")
		quit(0)
		return
	run.call_deferred()
	_watchdog()

func run_simulation() -> void:
	var app := App.instantiate()
	root.add_child(app)
	await process_frame
	app.switch_mode("typing")
	var view: Control = app.desktop_view.typing_view
	check(view != null, "typing view loads without a native input window")
	if view != null:
		verify_gestures(app, view)
		verify_mouse_and_sleep(app, view)
	finish()

## 这条测试会最小化/恢复窗口、等帧绘制，任何一步被系统卡住就会永久挂。
## 用一个硬超时兜底：到点输出已有断言并退出，至少能看到跑到哪一步。
func _watchdog() -> void:
	await create_timer(75.0).timeout
	if _finished:
		return
	_finished = true
	failures.append("超时：75 秒未跑完（窗口/渲染/外部进程被阻塞）")
	print("S5_TYPING TIMEOUT ", assertions, " assertions ", failures)
	quit(1)

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)

func wait_for_typing_window(app: Node) -> bool:
	var deadline := Time.get_ticks_msec() + 10000
	while not (app.companion_window.visible and app.typing_input.ready) and Time.get_ticks_msec() < deadline:
		await process_frame
	return app.companion_window.visible and app.typing_input.ready

func save_typing_state(app: Node) -> bool:
	app.request_save()
	var deadline := Time.get_ticks_msec() + 2000
	while not app.pending_save.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	return app.pending_save.is_empty() and app.flush_save()

func verify_native_keys(app: Node) -> void:
	# Send test keys and clicks only to a dedicated foreground application.
	var scenario := """
import ctypes, sys, time, tkinter
user32 = ctypes.windll.user32
user32.SetProcessDPIAware()
user32.GetForegroundWindow.restype = ctypes.c_void_p
user32.GetAncestor.argtypes = [ctypes.c_void_p, ctypes.c_uint]
user32.GetAncestor.restype = ctypes.c_void_p
window = tkinter.Tk()
window.title('Garden Guard typing input test')
window.geometry('260x90+80+300')
window.attributes('-topmost', True)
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
clicks = []
window.bind_all('<KeyPress>', lambda event: seen.append(event.keycode))
window.bind_all('<ButtonPress-1>', lambda event: clicks.append(event.num))
window.bind_all('<ButtonPress-3>', lambda event: clicks.append(event.num))
window.update()
print('ready', flush=True)
if not sys.stdin.buffer.read(1):
    raise SystemExit('Companion never became ready')
keys = [(65, 0x1E), (0x30, 0x0B)]
for vk, scan in keys:
    if user32.GetForegroundWindow() != hwnd:
        raise SystemExit('Isolated input window lost focus')
    user32.keybd_event(vk, scan, 0, 0)
window.update()
time.sleep(0.15)
for vk, scan in keys:
    user32.keybd_event(vk, scan, 2, 0)
window.update()

class Point(ctypes.Structure):
    _fields_ = [('x', ctypes.c_long), ('y', ctypes.c_long)]
class Rect(ctypes.Structure):
    _fields_ = [(name, ctypes.c_long) for name in ('left', 'top', 'right', 'bottom')]
user32.WindowFromPoint.argtypes = [Point]
user32.WindowFromPoint.restype = ctypes.c_void_p
user32.GetWindowRect.argtypes = [ctypes.c_void_p, ctypes.POINTER(Rect)]
user32.SetWindowPos.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int, ctypes.c_int,
                              ctypes.c_int, ctypes.c_int, ctypes.c_uint]
window.lift()
user32.SetWindowPos(hwnd, ctypes.c_void_p(-1), 0, 0, 0, 0, 0x0013)
field.focus_force()
window.update()
original = Point()
user32.GetCursorPos(ctypes.byref(original))
field_bounds = Rect()
if not user32.GetWindowRect(field.winfo_id(), ctypes.byref(field_bounds)):
    raise SystemExit('Cannot locate the isolated input field')
target = Point((field_bounds.left + field_bounds.right) // 2, (field_bounds.top + field_bounds.bottom) // 2)
under_pointer = user32.WindowFromPoint(target)
if user32.GetForegroundWindow() != hwnd or user32.GetAncestor(under_pointer, 2) != hwnd:
    raise SystemExit('Isolated mouse target refused: focused=%s root_matches=%s' %
                     (user32.GetForegroundWindow() == hwnd, user32.GetAncestor(under_pointer, 2) == hwnd))
user32.SetCursorPos(target.x, target.y)
try:
    window.update()
    current = Point()
    user32.GetCursorPos(ctypes.byref(current))
    if (current.x, current.y) != (target.x, target.y) or user32.GetForegroundWindow() != hwnd:
        raise SystemExit('Isolated input window lost its mouse target')
    user32.mouse_event(0x0002, 0, 0, 0, 0)
    user32.mouse_event(0x0008, 0, 0, 0, 0)
    try:
        user32.mouse_event(0x0800, 0, 0, 120, 0)
        window.update()
        time.sleep(0.16)
    finally:
        user32.mouse_event(0x0010, 0, 0, 0, 0)
        user32.mouse_event(0x0004, 0, 0, 0, 0)
    window.update()
finally:
    current = Point()
    user32.GetCursorPos(ctypes.byref(current))
    if (current.x, current.y) == (target.x, target.y):
        user32.SetCursorPos(original.x, original.y)
window.after(80, window.quit)
window.mainloop()
print(len(seen), len(clicks), flush=True)
window.destroy()
"""
	var worker_pid: int = app.typing_input.process_id
	app.minimize_to_tray()
	var deadline := Time.get_ticks_msec() + 1500
	while app.typing_input.commands_pending > 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	check(not app.typing_input.ready and not app.typing_input.requested
		and app.typing_input.commands_pending == 0, "hiding unregisters raw keyboard and mouse input")
	var run_script := "exec(__import__('base64').b64decode(__import__('sys').argv[1]))"
	var process := OS.execute_with_pipe("python", PackedStringArray(["-c", run_script, Marshalls.utf8_to_base64(scenario)]), false)
	var saw_both := false
	var saw_native_mouse := false
	deadline = Time.get_ticks_msec() + 6000
	var prepared := ""
	while not process.is_empty() and Time.get_ticks_msec() < deadline:
		prepared += process.stdio.get_buffer(64).get_string_from_utf8()
		if prepared.contains("ready") or not OS.is_process_running(process.pid):
			break
		await process_frame
	if not prepared.contains("ready"):
		var error := ""
		if not process.is_empty():
			if OS.is_process_running(process.pid):
				OS.kill(process.pid)
			error = process.stderr.get_buffer(1024).get_string_from_utf8().strip_edges()
		check(false, "could not start the isolated foreground input window: " + error)
		app.tray_action("typing")
		await wait_for_typing_window(app)
		return
	check(prepared.contains("ready"), "isolated foreground window has focus before opening the companion")
	var start := Time.get_ticks_msec()
	app.tray_action("typing")
	var visible := await wait_for_typing_window(app)
	warm_entry_ms = Time.get_ticks_msec() - start
	check(visible and app.typing_input.ready, "first visible frame is already accepting raw input")
	check(warm_entry_ms < 300 and app.typing_input.process_id == worker_pid,
		"warm entry reuses the waiting native worker")
	var view: Control = app.desktop_view.typing_view
	if prepared.contains("ready"):
		process.stdio.store_8(1)
	deadline = Time.get_ticks_msec() + 3000
	while not process.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
		saw_both = saw_both or (view.held.has(0x1e) and view.held.has(0x0b))
		saw_native_mouse = saw_native_mouse or (view.mouse_buttons == 3 and view.wheel_direction > 0.0)
		if not OS.is_process_running(process.pid):
			break

	var received := ""
	if not process.is_empty():
		if OS.is_process_running(process.pid):
			OS.kill(process.pid)
		received = process.stdio.get_buffer(1024).get_string_from_utf8().strip_edges()
		var errors: String = process.stderr.get_buffer(1024).get_string_from_utf8().strip_edges()
		if not errors.is_empty():
			print(errors)
	var counts := received.split(" ", false)
	check(counts.size() == 2 and counts[0].to_int() >= 2 and counts[1].to_int() >= 2,
		"isolated foreground app still receives both native keystrokes and clicks: " + received)
	check(saw_both, "background companion responds to native keys")
	check(saw_native_mouse, "background companion receives native left, right and wheel together")
	check(not app.companion_window.has_focus(), "companion did not take keyboard focus")

func verify_legacy_saves(app: Node) -> void:
	var old_store = app.store.get_script().new()
	old_store.folder = "user://typing_legacy_fixtures"
	DirAccess.make_dir_recursive_absolute(old_store.folder)
	var saved = app.store.load_state()
	check(saved is Dictionary and saved.mode == "typing", "live window creates a valid typing save for migration fixtures")
	if not saved is Dictionary:
		return
	var state: Dictionary = saved
	state.settings.erase("typing_key_feedback")
	state.settings.erase("typing_actor")
	for actor in ["", "deepseek", "claude"]:
		if not actor.is_empty():
			state.settings.typing_actor = actor
		var file := FileAccess.open(old_store.folder + "/save.json", FileAccess.WRITE)
		check(file != null, "historical fixture can be written: " + actor)
		if file == null:
			continue
		file.store_string(JSON.stringify(state, "\t", true, true))
		file.close()
		var parsed = old_store.read_file(old_store.folder + "/save.json")
		check(old_store.valid(parsed), "historical fixture validation: " + old_store.error)
		var loaded = old_store.load_state()
		check(loaded is Dictionary and loaded.mode == "typing"
			and not loaded.settings.has("typing_actor") and loaded.settings.typing_key_feedback,
			"historical save restores typing with key feedback enabled: %s %s" % [actor, old_store.error])
	state.settings.typing_key_feedback = "true"
	check(not app.store.valid(state), "invalid feedback values are rejected")

func verify_gestures(app: Node, view: Control) -> void:
	var center := Vector2(view.GUARD_X, 99)
	check(view.art_layers.size() == 5 and view.art_layers.head.texture.get_size() == view.art_layers.blink.texture.get_size(),
		"slender poses and aligned blink are loaded")
	for layer in view.art_layers:
		var texture: Texture2D = view.art_layers[layer].texture
		var layer_image: Image
		if DisplayServer.get_name() == "headless":
			layer_image = Image.new()
			layer_image.load_png_from_buffer(FileAccess.get_file_as_bytes(texture.resource_path))
		else:
			layer_image = texture.get_image()
		check(layer_image != null and layer_image.get_used_rect().has_area(), "layer contains visible artwork: " + layer)
	check(view.keycaps.size() == 62 and view.key_map.size() == 64, "62 caps and 64 physical scan codes")
	check(view.key_map[0x2a].id != view.key_map[0x36].id, "left and right Shift are distinct")
	check(view.key_map[0x0e].row == 0 and view.key_map[0xcd].row == 4, "typing uses all five rows")
	check(view.keycaps.space.rect.end.y < view.keycaps.esc.rect.position.y
		and view.keycaps.bs.rect.end.x < view.keycaps.esc.rect.position.x,
		"keyboard faces the cat with the spacebar nearest its paws and Escape on the camera's right")
	check(view.key_feedback and app.model.state.settings.typing_key_feedback, "new saves enable key feedback")
	app.set_typing_key_feedback(false)
	app.dispatch_typing_events(PackedInt32Array([0x1e, 0x1e]))
	view.advance(.065, center, false)
	check(view.contacts[0].is_equal_approx(view.PAW_BEAT[0])
		and view.contacts[1] == view.rest_hands[1], "repeat does not restart rhythm or select a second paw")
	check(view.held.is_empty() and view.flashes.is_empty() and view.bubbles.is_empty(), "rhythm reveals no actual key")
	app.dispatch_typing_events(PackedInt32Array([0x1e | view.RELEASE, 0x1e]))
	view.advance(.065, center, false)
	check(view.contacts[1].is_equal_approx(view.PAW_BEAT[1]), "rhythm alternates independent paws")
	app.set_typing_key_feedback(true)
	for scan: int in view.key_map:
		view.reset()
		view.feed(PackedInt32Array([scan]))
		view.feed(PackedInt32Array([scan | view.RELEASE]))
		view.advance(.07, center, false)
		var key: Dictionary = view.key_map[scan]
		var hand := 0 if key.id == "space" or key.rect.get_center().x < view.GUARD_X else 1
		var face: Rect2 = key.rect
		face.position.y += view.cap_depth(key.id)
		var visible_tip: Vector2 = view.rendered_paw_tip(hand, view.live_body_transform())
		check(face.has_point(visible_tip) and visible_tip.distance_to(view.key_contact(key, hand)) < 1.25,
			"visible paw reaches the cap at contact: %s, %s vs %s" % [key.id, visible_tip, face.get_center()])
	view.reset()
	view.feed(PackedInt32Array([0x1e, 0x0b, 0x10]))
	view.advance(.07, center, false)
	check(view.held[0x10].hand == -1 and view.held_keycaps.has("q"), "third input lights its cap only")
	check(view.contacts[1].is_equal_approx(view.key_contact(view.key_map[0x1e], 1))
		and view.contacts[0].is_equal_approx(view.key_contact(view.key_map[0x0b], 0)), "both paws land together")
	var order: int = view.strike_sequence
	view.feed(PackedInt32Array([0x1e, 0x0b]))
	view.advance(.08, center, false)
	check(view.strike_sequence == order and view.held_keycaps.a == 1, "OS repeats preserve the held cap")
	view.feed(PackedInt32Array([0x1e | view.RELEASE]))
	view.advance(.02, center, false)
	check(view.cap_depth("a") > 0.0 and view.cap_depth("a") < view.KEY_TRAVEL
		and is_equal_approx(view.cap_depth("0"), view.KEY_TRAVEL), "released cap rebounds independently")
	view.advance(.06, center, false)
	view.advance(.04, center, false)
	check(view.contacts[1].distance_to(view.rest_hands[1]) < 3.0
		and view.contacts[0].is_equal_approx(view.key_contact(view.key_map[0x0b], 0)), "release returns only its own paw")
	view.reset()
	view.feed(PackedInt32Array([0x1e]))
	view.advance(.08, center, false)
	view.advance(.07, center, false)
	view.feed(PackedInt32Array([0x1f]))
	view.advance(.07, center, false)
	view.feed(PackedInt32Array([0x1f | view.RELEASE]))
	view.advance(.06, center, false)
	check(view.contacts[1].is_equal_approx(view.key_contact(view.key_map[0x1e], 1)), "release returns to an older held key")
	view.reset()
	view.feed(PackedInt32Array([0x1d, 0x9d]))
	check(view.held_keycaps.lctrl == 2, "both physical Ctrl keys share one cap")
	view.feed(PackedInt32Array([0x1d | view.RELEASE]))
	check(view.held_keycaps.lctrl == 1, "first Ctrl release keeps cap lit")
	view.feed(PackedInt32Array([0x9d | view.RELEASE]))
	check(not view.held_keycaps.has("lctrl"), "last Ctrl release clears hold")
	view.reset()
	view.feed(PackedInt32Array([0x39]))
	check(view.held[0x39].hand == 0, "first space uses left paw")
	view.feed(PackedInt32Array([0x39 | view.RELEASE]))
	view.advance(.08, center, false)
	view.advance(.08, center, false)
	view.feed(PackedInt32Array([0x39]))
	check(view.held[0x39].hand == 1, "next space uses right paw")
	view.reset()
	view.feed(PackedInt32Array([0x3b, 0x4f, 0x9c, 0xd3]))
	check(view.held.is_empty() and view.flashes.is_empty(), "F1, keypad digits, keypad Enter and Delete do not alias")
	view.advance(.06, Vector2(399, 30), false)
	check(view.look.x > 0.0 and view.look.y < 0.0 and view.look.length() <= 1.0, "gaze is damped and bounded")
	view.advance(.02, Vector2(399, 30), true)
	view.feed(PackedInt32Array([0x1c]))
	view.advance(.02, center, true)
	check(view.look == Vector2.ZERO and view.bubbles.is_empty() and view.held_keycaps.has("enter"), "reduced motion keeps basic feedback")
	view.reset()

func verify_mouse_and_sleep(app: Node, view: Control) -> void:
	var center := Vector2(view.GUARD_X + 17.0, 77)
	view.reset()
	app.set_typing_key_feedback(false)
	app.dispatch_typing_events(PackedInt32Array([app.TypingInput.MOUSE_PACKET | 0x45, 0x1e]))
	for _step in 4:
		view.advance(.055, center, false)
	check(view.mouse_buttons == 3 and view.wheel_direction > 0.0, "mouse works independently of key feedback")
	check(view.held.is_empty() and view.flashes.is_empty(), "mixed rhythm shows no keyboard identity")
	check(view.contacts[1].distance_to(view.mouse_contact()) < .1, "right paw settles on the mouse")
	app.set_typing_key_feedback(true)
	view.feed_mouse(0x05)
	view.feed(PackedInt32Array([0x1e]))
	view.advance(.07, center, false)
	check(view.held[0x1e].hand == 0 and view.contacts[0].distance_to(view.key_contact(view.key_map[0x1e], 0)) < .1,
		"left paw strikes a key while right paw holds the mouse")
	check(view.mouse_button_strength(0) == 1.0 and view.mouse_button_strength(1) == 1.0,
		"both held mouse buttons are independently active")
	view.feed_mouse(0x02)
	view.advance(.08, center, false)
	view.advance(.08, center, false)
	check(view.mouse_button_strength(0) == 0.0 and view.mouse_button_strength(1) == 1.0,
		"releasing one mouse button preserves the other")
	view.feed_mouse(0x88)
	check(view.mouse_buttons == 0 and view.wheel_direction < 0.0, "wheel direction is independent of button release")
	view.reset()
	view.advance(.05, center, false)
	view.advance(.05, center + Vector2(14, 4), false)
	check(view.mouse_engaged(), "pointer motion takes hold of the mouse")
	for _step in 4:
		view.advance(.05, center + Vector2(14, 4), false)
	var basis: Transform2D = view.live_body_transform()
	var grip: Vector2 = view.rendered_paw_tip(1, basis)
	check(grip.distance_to(view.mouse_contact()) < 1.0 and grip.y < view.FLOOR_Y - 55.0,
		"actual mouse grip is on the desk well above the feet")
	var tucked: Vector2 = view.rendered_paw_tip(0, basis)
	check(tucked.distance_to(basis * view.rest_hands[0]) < .01 and tucked.y + 8.0 < view.BOARD.position.y,
		"pointer motion leaves the entire other paw clear of the keyboard")
	view.reset()
	view.advance(.03, center, false)
	view.feed(PackedInt32Array([0x1c]))
	view.advance(.07, center + Vector2(14, -7), false)
	basis = view.live_body_transform()
	check(not view.mouse_engaged() and view.reach_mix.y == 0.0, "cursor drift during a single key does not lower the other paw")
	tucked = view.rendered_paw_tip(1, basis)
	check(tucked.distance_to(basis * view.rest_hands[1]) < .01 and tucked.y + 8.0 < view.BOARD.position.y,
		"unused paw stays above the keyboard even when the body leans")
	check(view.look.x > 0.0, "the same cursor drift still updates eyes")
	view.reset()
	view.advance(.05, center, false)
	view.feed(PackedInt32Array([0x1e]))
	view.advance(.07, center, false)
	basis = view.live_body_transform()
	check(view.rendered_paw_tip(0, basis).distance_to(basis * view.rest_hands[0]) < .01,
		"right-paw-only typing likewise leaves the left paw tucked")
	view.reset()
	view.last_activity = -view.SLEEP_AFTER
	for _step in 7:
		view.advance(.075, center, false)
	check(view.sleep_mix == 1.0, "quiet cat settles into the low sleeping pose")
	view.feed_mouse(0x01)
	for _step in 4:
		view.advance(.06, center, false)
	check(view.sleep_mix == 0.0 and view.mouse_buttons == 1, "mouse input wakes the cat and preserves the click")
	view.reset()
	view.last_activity = -view.SLEEP_AFTER
	view.advance(.08, center, true)
	check(view.sleep_mix == 0.0, "reduced motion keeps the resting pose")
	view.reset()

func capture_frame(app: Node, view: Control, report: String) -> void:
	app.desktop_view.set_process(false)
	view.reset()
	view.advance(.01, Vector2(view.GUARD_X, 88), false)
	await process_frame
	await RenderingServer.frame_post_draw
	var frame: Image = app.companion_window.get_texture().get_image()
	frame.save_png(report.get_basename() + "_radish_cat.png")
	var factor: Vector2 = Vector2(frame.get_size()) / Vector2(view.CANVAS)
	check(frame.get_pixelv(Vector2i(Vector2(3, 3) * factor)).a < .05, "window corner is transparent")
	check(frame.get_pixelv(Vector2i(Vector2(139, 80) * factor)).a > .95, "cat head renders opaque")
	for scan in [0x01, 0x0e, 0x39, 0x1c, 0xcd]:
		view.reset()
		view.feed(PackedInt32Array([scan]))
		view.advance(.07, Vector2(view.GUARD_X, 99), false)
		await process_frame
		await RenderingServer.frame_post_draw
		var reached: Image = app.companion_window.get_texture().get_image()
		reached.save_png(report.get_basename() + "_contact_%02x.png" % scan)
		var hand: int = view.held[scan].hand
		var tip := Vector2i(view.contacts[hand] * factor)
		check(reached.get_pixelv(tip).a > .95, "rendered paw reaches visible cap: %02x" % scan)
	view.reset()
	var cursor := Vector2(view.GUARD_X + 17.0, 77)
	view.advance(.04, cursor, false)
	for i in 5:
		view.advance(.045, cursor + Vector2(12.0 * (i + 1), -4.0), false)
	await process_frame
	await RenderingServer.frame_post_draw
	var pointer_only: Image = app.companion_window.get_texture().get_image()
	pointer_only.save_png(report.get_basename() + "_pointer_only.png")
	view.reset()
	view.feed_mouse(0x45)
	view.feed(PackedInt32Array([0x1e]))
	for _step in 4:
		view.advance(.055, Vector2(view.GUARD_X, 88), false)
	await process_frame
	await RenderingServer.frame_post_draw
	var mousing: Image = app.companion_window.get_texture().get_image()
	mousing.save_png(report.get_basename() + "_mouse.png")
	view.reset()
	view.last_activity = -view.SLEEP_AFTER
	for _step in 7:
		view.advance(.075, Vector2(view.GUARD_X, 88), false)
	await process_frame
	await RenderingServer.frame_post_draw
	var sleeping: Image = app.companion_window.get_texture().get_image()
	sleeping.save_png(report.get_basename() + "_sleep.png")
	check(sleeping.get_pixelv(Vector2i(Vector2(139, 80) * factor)).a < .1, "sleep lowers the cat's silhouette")
	if not report.get_basename().ends_with("_small"):
		await verify_rendered_gaze(app, view, report, factor)
	view.reset()
	app.desktop_view.set_process(true)

func verify_rendered_gaze(app: Node, view: Control, report: String, factor: Vector2) -> void:
	var glint_positions := PackedFloat32Array()
	var poses := PackedVector2Array()
	for sign in [-1.0, 1.0]:
		view.reset()
		view.advance(.087, Vector2(view.GUARD_X + sign * 475.0, 77.0), false)
		# Hold the head still so a moving catchlight proves independent eye motion.
		view.head_spring.reset()
		await process_frame
		await RenderingServer.frame_post_draw
		var frame: Image = app.companion_window.get_texture().get_image()
		var transform: Transform2D = view.head_sprite.transform
		poses.append(transform.origin)
		var eye := Vector2i((transform * Vector2(167.4, 209.2)) * factor)
		var sum_x := 0.0
		var count := 0
		var rx := maxi(2, roundi(5 * factor.x))
		var ry := maxi(2, roundi(5 * factor.y))
		for y in range(eye.y - ry, eye.y + ry + 1):
			for x in range(eye.x - rx, eye.x + rx + 1):
				var pixel := frame.get_pixel(x, y)
				if pixel.r > .94 and pixel.g > .90 and pixel.b > .79:
					sum_x += x
					count += 1
		check(count > 0, "independent gaze has a visible catchlight")
		glint_positions.append(sum_x / maxi(1, count))
		frame.save_png(report.get_basename() + ("_gaze_left.png" if sign < 0.0 else "_gaze_right.png"))
	check(poses[0].is_equal_approx(poses[1]) and glint_positions[1] - glint_positions[0] > factor.x * 2.4,
		"rendered eyes move toward the cursor while the head is still: " + str(glint_positions))

func verify_window_drag(app: Node, outline: PackedVector2Array) -> void:
	var window: Window = app.companion_window
	check(window.mouse_passthrough_polygon == outline, "native window receives the scaled input region")
	var handle := app.desktop_view.find_child("WindowDragHandle", false, false) as Control
	check(handle != null and handle.get_rect().has_point(Vector2(134, 173)), "keyboard surface offers window dragging")
	if handle == null:
		return
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	handle.gui_input.emit(click)
	check(app.window_drag_handle == handle, "left press starts drag on the typing window")
	var destination := window.position + Vector2i(18, 12)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	# Exercise the drag path without moving the user's physical pointer.
	app.window_drag_mouse_offset = DisplayServer.mouse_get_position() - destination
	handle.gui_input.emit(motion)
	check(window.position.distance_to(destination) < 6.0, "drag moves the native typing window")
	click.pressed = false
	handle.gui_input.emit(click)
	check(app.window_drag_handle == null, "release ends drag")

func run() -> void:
	var app := App.instantiate()
	app.store.folder = "user://typing_regression"
	root.add_child(app)
	var main_entry := app.main_view.get_node_or_null("TypingModeButton") as Button
	check(main_entry != null and main_entry.is_visible_in_tree(), "main toolbar exposes typing")
	var start := Time.get_ticks_msec()
	if main_entry != null:
		main_entry.pressed.emit()
	else:
		app.switch_mode("typing")
	var visible := await wait_for_typing_window(app)
	cold_entry_ms = Time.get_ticks_msec() - start
	var input_deadline := Time.get_ticks_msec() + 4000
	while visible and not app.typing_input.ready and Time.get_ticks_msec() < input_deadline:
		await process_frame
	check(visible and app.typing_mode() and app.typing_input.ready, "main entry opens the window and enables capture")
	if not visible:
		finish()
		return
	var view: Control = app.desktop_view.typing_view
	check(app.companion_window.unfocusable and app.companion_window.content_scale_size == view.CANVAS,
		"typing uses a no-focus companion with 268 × 282 canvas")
	check(app.audio.desktop_mute and "claude" not in app.model.state.profile.unlocked,
		"typing is silent and independent of the tower-defense unlock")
	check(app.boss_binding() == [KEY_Q, 2] and not app.typing_keeps_plain_keys(),
		"default Alt+Q remains the boss binding in typing mode")
	app.model.state.settings.boss_key = [KEY_A, 0]
	check(app.typing_keeps_plain_keys(), "bare letters remain available for typing")
	app.model.state.settings.erase("boss_key")
	var playback_state: Dictionary = app.model.state.camp.duplicate(true)
	app.remember_window()
	check(await save_typing_state(app), "settled typing window saves before the legacy fixture test")
	verify_legacy_saves(app)
	app.clear_typing_feedback()
	verify_gestures(app, view)
	verify_mouse_and_sleep(app, view)
	check(app.model.state.camp == playback_state, "typing leaves companion simulation untouched")

	var right := InputEventMouseButton.new()
	right.position = Vector2(134, 100)
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	view.feed(PackedInt32Array([0x1e]))
	app.companion_window.push_input(right, true)
	await process_frame
	await process_frame
	check(app.companion_menu.visible and not app.typing_listening and view.held.is_empty(), "right-click menu stops capture and clears input")
	var slider := app.modal.find_child("typing_scale_slider", true, false) as HSlider
	check(slider != null and app.modal.find_children("*_scale_slider", "HSlider", true, false).size() == 1,
		"typing menu directly shows just its own size slider")
	check(app.modal_actions.get_child_count() == 0 and app.companion_menu.size.x <= 520,
		"typing menu has no separate footer; every action lives in the compact grid")
	await RenderingServer.frame_post_draw
	var menu_screenshot := OS.get_cmdline_user_args()[0].get_base_dir().path_join("s5_typing_menu.png")
	app.companion_menu.get_texture().get_image().save_png(menu_screenshot)
	var settings_entry: Button
	for button in app.companion_menu.find_children("*", "Button", true, false):
		if button.text == "桌宠设置":
			settings_entry = button
			break
	check(is_instance_valid(settings_entry), "typing menu opens the shared pet settings")
	if is_instance_valid(settings_entry):
		settings_entry.pressed.emit()
		await process_frame
		await process_frame
		var feedback: Button
		for button in app.companion_menu.find_children("*", "Button", true, false):
			if button.text == "键位反馈":
				feedback = button
				break
		check(feedback != null and app.model.state.settings.typing_key_feedback,
			"typing settings keeps the persisted feedback preference")
		if feedback != null:
			feedback.pressed.emit()
			await process_frame
			check(not view.key_feedback, "turning off feedback clears the view")
			check(await save_typing_state(app), "disabled feedback preference saves")
			var disabled = app.store.load_state()
			check(disabled is Dictionary and not disabled.settings.typing_key_feedback,
				"explicitly disabled feedback survives migration and reload")
			# The settings page rebuilds after every change, so re-find the row.
			for button in app.companion_menu.find_children("*", "Button", true, false):
				if button.text == "键位反馈":
					feedback = button
					break
			feedback.pressed.emit()
			await process_frame
			check(app.model.state.settings.typing_key_feedback and view.key_feedback,
				"turning feedback back on restores key labels")
	app.close_modal()
	check(await save_typing_state(app), "typing mode saves")
	var saved = app.store.load_state()
	check(saved is Dictionary and saved.mode == "typing" and saved.settings.typing_key_feedback
		and not saved.settings.has("typing_actor"), "disk round trip persists only the feedback preference")
	var deadline := Time.get_ticks_msec() + 3000
	while not app.typing_input.ready and Time.get_ticks_msec() < deadline:
		await process_frame
	check(app.typing_input.ready, "closing menu re-subscribes")
	if app.typing_input.ready:
		await verify_native_keys(app)
	view = app.desktop_view.typing_view
	var report := OS.get_cmdline_user_args()[0]
	await capture_frame(app, view, report)
	var pet_scale: float = app.companion_scale("pet")
	app.s4_menu.typing_menu()
	await app.fit_companion_menu(app.companion_menu_body)
	for i in range(4):
		await process_frame
	var typing_slider := app.modal.find_child("typing_scale_slider", true, false) as HSlider
	var point := typing_slider.get_global_rect().position + Vector2(2, typing_slider.size.y*.5)
	var old_scale: float = app.companion_scale("typing")
	var motion := InputEventMouseMotion.new()
	motion.position = point
	app.companion_menu.push_input(motion, true)
	var press := InputEventMouseButton.new()
	press.position = point
	press.button_index = MOUSE_BUTTON_LEFT
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.pressed = true
	app.companion_menu.push_input(press, true)
	await process_frame
	check(typing_slider.value == .5 and app.companion_scale("typing") == old_scale,
		"the size control updates while held without moving the menu (slider %s, window %s)" % [typing_slider.value, app.companion_scale("typing")])
	var release := InputEventMouseButton.new()
	release.position = point
	release.button_index = MOUSE_BUTTON_LEFT
	app.companion_menu.push_input(release, true)
	await process_frame
	app.close_modal()
	check(is_equal_approx(app.companion_scale("typing"), .5) and is_equal_approx(app.companion_scale("pet"), pet_scale),
		"typing slider changes only the typing size")
	check(await wait_for_typing_window(app), "resized typing window is ready")
	await process_frame
	await process_frame
	var outline: PackedVector2Array = app.desktop_view.input_polygon()
	var scale: float = app.desktop_view.window_factor()
	check(Geometry2D.is_point_in_polygon(Vector2(134, 173) * scale, outline)
		and not Geometry2D.is_point_in_polygon(Vector2(2, 3) * scale, outline)
		and not Geometry2D.is_point_in_polygon(Vector2(35, 25) * scale, outline),
		"compact window preserves board input and passes through the transparent space above the cat")
	verify_window_drag(app, outline)
	await capture_frame(app, view, report.get_basename() + "_small.json")

	view.feed(PackedInt32Array([0x1e]))
	view.feed_mouse(0x01)
	app.minimize_to_tray()
	check(not app.typing_listening and not app.typing_input.ready and view.held.is_empty()
		and view.mouse_buttons == 0, "hide clears keyboard and mouse feedback and stops capture")
	app.tray_action("typing")
	check(await wait_for_typing_window(app) and app.typing_listening, "tray restores typing")
	app.s4_menu.typing_menu()
	var destinations := {}
	for button in app.companion_menu.find_children("*", "Button", true, false):
		destinations[button.text] = button
	check(destinations.has("返回游戏") and destinations.has("切换陪伴模式"),
		"typing menu keeps the two mode exits")
	destinations["切换陪伴模式"].pressed.emit()
	await process_frame
	check(app.model.state.mode == "pet" and app.desktop_view.sprite != null and not app.typing_listening,
		"switching to companion mode closes typing input")
	app.s4_menu.pet_menu()
	var entry: Button
	for button in app.companion_menu.find_children("*", "Button", true, false):
		if button.text == "切换打字模式":
			entry = button
			break
	check(entry != null, "pet menu offers typing")
	if entry != null:
		entry.pressed.emit()
	else:
		app.switch_mode("typing")
	check(await wait_for_typing_window(app) and app.typing_mode(), "pet menu opens typing")
	check(is_equal_approx(app.desktop_view.window_factor(), .5), "re-entering typing keeps the chosen size")
	app.s4_menu.typing_menu()
	for button in app.companion_menu.find_children("*", "Button", true, false):
		if button.text == "返回游戏":
			button.pressed.emit()
			break
	await process_frame
	check(app.model.state.mode == "main" and not app.typing_listening, "main mode stops capture")
	finish()

func finish() -> void:
	var report := OS.get_cmdline_user_args()[0]
	var file := FileAccess.open(report, FileAccess.WRITE)
	var result := {"assertions": assertions, "failures": failures, "warm_entry_ms": warm_entry_ms, "cold_entry_ms": cold_entry_ms}
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	print(JSON.stringify(result))
	_finished = true
	quit(0 if failures.is_empty() else 1)
