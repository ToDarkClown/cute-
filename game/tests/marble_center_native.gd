extends SceneTree
## Real app, per-window synthetic mouse events only. Run through tools/run_s5_runtime.py.
const AppScene := preload("res://scenes/garden_guard/app.tscn")
const Registry := preload("res://scripts/garden_guard/s5_arcade_registry.gd")

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var app: Node
var failures: Array[String] = []
var checks := 0
var gains := {}
var samples := {}
var id := "play_marble"
var win: Window
var host: Control
var panel: Panel
var button: Button
var slider: HSlider

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(id + ": " + label)

func frames(n := 3) -> void:
	for i in n:
		await process_frame

func at(node: Control, local := Vector2.INF) -> Vector2:
	return node.get_global_transform_with_canvas() * (node.size * .5 if local == Vector2.INF else local)

func route_mouse(event: InputEventMouse, point: Vector2) -> void:
	var viewport := win
	if win.is_embedded():
		# The embedding viewport owns hover and capture in a headless run.
		point = Vector2(win.position) + win.get_final_transform() * point
		viewport = root
	event.position = point
	event.global_position = point
	viewport.push_input(event, true)

func motion(point: Vector2, dragging := false) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = Vector2.ONE
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if dragging else 0
	route_mouse(event, point)

func press(point: Vector2, down: bool, key := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = key
	event.pressed = down
	event.button_mask = (1 << (key - 1)) if down else 0
	route_mouse(event, point)

func click(point: Vector2, key := MOUSE_BUTTON_LEFT) -> void:
	motion(point)
	press(point, true, key)
	press(point, false, key)

func launch() -> bool:
	win = root
	var entry := app.arcade_hub.find_child("Arcade_" + id, true, false) as Button
	check(entry != null and entry.is_visible_in_tree() and not entry.disabled, "lobby control enabled")
	if entry == null or entry.disabled:
		return false
	click(at(entry))
	var deadline := Time.get_ticks_msec() + 12000
	while app.card_cabinet_loading and Time.get_ticks_msec() < deadline:
		await process_frame
	await frames()
	var area: Control = app.modal if id == "play_pack" else app.desktop_view
	win = root if id == "play_pack" else app.companion_window
	if win.is_embedded(): win.position = Vector2i(16,16)
	panel = area.find_child("ArcadeVolumeSettings", true, false) as Panel
	check(app.arcade_audio_kind() == id and panel != null and panel.get_window() == win, "actual game and correct window")
	if panel == null or app.arcade_audio_kind() != id:
		return false
	host = panel.get_parent()
	button = host.get_node("ArcadeToolbar/Volume")
	slider = panel.get_node("ArcadeVolumeSlider")
	check(not panel.visible and button.is_visible_in_tree(), "fresh toolbar closed")
	return true

func leave() -> void:
	if id == "play_pack":
		app.card_opening.close_opening()
	else:
		app.desktop_view.exit_activity()
	await frames(4)
	check(app.arcade_hub.is_visible_in_tree() and not app.card_stage and not app.small_mode(), "clean return to lobby")
	check(not is_instance_valid(panel) and not is_instance_valid(slider), "old panel and slider freed")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or not "/s5_marble_center_native_" in OS.get_user_data_dir().replace("\\", "/").to_lower():
		quit(2)
		return
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.model.state.settings.arcade_scale = 1.0
	win = root
	click(at(app.main_view.get_node("ArcadeMenuButton")))
	await frames()
	check(app.arcade_hub.is_visible_in_tree(), "main HUD to arcade")
	var outdir := str(args[0]).get_base_dir()
	for level in range(1,11):
		var progress = preload("res://scripts/garden_guard/s5_procedural_levels.gd")
		if level>1: progress.note(app.model.state.camp,"play_marble",level-1,true)
		if not await launch(): break
		var a: Dictionary = app.model.state.camp.activity
		check(a.level == level and a.marble_cfg.gen == 2, "fresh actual cabinet "+str(level))
		var m = preload("res://scripts/garden_guard/s5_marble.gd")
		var limit := Time.get_ticks_msec() + 5500
		while (float(a.ready_for)>0 or float(a.elapsed)<1.7) and Time.get_ticks_msec()<limit: await process_frame
		var pivot := m.launcher(a)
		var old_shots := int(a.shots)
		var offset := Vector2(50 if level%2 else -50,75 if level%3 else -75)
		var where := at(host,pivot+offset)
		motion(where)
		await frames(3)
		click(where)
		check(a.shots == old_shots+1, "window input fires "+str(level))
		check(absf(angle_difference(a.aim_angle, offset.angle())) < 0.03, "cursor and projectile agree "+str(level))
		var old_color := int(a.color)
		var old_next := int(a.next)
		click(where,MOUSE_BUTTON_RIGHT)
		check(a.color == old_next and a.next == old_color, "right-click swaps "+str(level))
		await frames(3)
		await RenderingServer.frame_post_draw
		var image := win.get_texture().get_image()
		var file := outdir + "/native_%02d.png" % level
		check(image != null and image.save_png(file)==OK,"saved "+file)
		await leave()
	var out := FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":checks,"failures":failures},"\t"))
	out.close()
	print("centered native: ",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
