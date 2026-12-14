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
var id := "lobby"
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

func open_popup() -> void:
	if not panel.visible:
		click(at(button))
	check(panel.is_visible_in_tree(), "volume icon opens")

func adjust(index: int) -> void:
	open_popup()
	click(at(panel, Vector2(6, 7)))
	check(panel.visible, "panel padding is inside")
	var first := at(slider, Vector2(46, 12))
	var out := at(slider, Vector2(131, -58 if panel.position.y > 100 else 58))
	motion(first)
	press(first, true)
	var gain1 := slider.value
	motion(out, true)
	press(out, false)
	check(panel.visible and gain1 < .4 and slider.value > .62, "drag out, release outside without dismissal")
	click(at(slider, Vector2(46 + index * 10, 12)))
	check(panel.visible and slider.value > .1 and slider.value < .85 and is_equal_approx(app.arcade_volume(id), slider.value), "live slider")
	gains[id] = slider.value
	samples[id] = {"gain":slider.value, "logical":str(win.content_scale_size), "extent":str(win.size),
		"panel":str(at(panel)), "button":str(at(button)), "host":str(at(host, Vector2.ZERO))}
	click(at(button))
	check(not panel.visible, "icon still toggles closed")
	open_popup()
	click(Vector2(4,4))
	check(not panel.visible and win.gui_get_focus_owner() != slider, "blank closes and releases focus")
	if panel.visible: click(at(button))

func action_check() -> void:
	var activity: Dictionary = app.model.state.camp.activity
	if activity.has("ready_for"): activity.ready_for = 0.0
	if activity.has("paused"): activity.paused = false
	if activity.has("breakout"): activity.breakout.serve_in = 0.0
	var target := host
	var point := at(host, Vector2(193, 175))
	if id == "play_pack":
		target = app.card_opening.find_child("PackOdds_normal", true, false)
		point = at(target)
	elif id in ["play_slots", "play_fruit"]:
		point = at(host, host.BET_ORIGIN + host.BET_KEY.get_center()) if id == "play_fruit" else at(host.get_node("ReelWager"))
		motion(point)
		target = win.gui_get_hovered_control()
	elif id == "play_sky":
		click(at(host.find_child("SkyLaunch", true, false)))
		target = host.pause_button
		if target != null: point = at(target)
	else:
		motion(point)
		target = win.gui_get_hovered_control()
	check(target != null, "click target exists")
	if target == null: return
	var events := []
	target.gui_input.connect(func(event):
		if event is InputEventMouseButton:
			events.append(event.pressed))
	open_popup()
	motion(point)
	var snap := activity.duplicate(true)
	var money: int = app.model.state.profile.coins
	press(point, true)
	var stopped: bool = activity == snap and app.model.state.profile.coins == money
	press(point, false)
	var no_leak: bool = events.is_empty() and stopped and activity == snap and app.model.state.profile.coins == money
	check(no_leak, "no gameplay action from dismissal press or release")
	check(not panel.visible, "outside on active control closes")
	samples[id].merge({"target":str(target.name), "pos":str(point), "delivered":events.duplicate(), "state_unchanged":no_leak})
	if not no_leak or panel.visible:
		return
	click(point)
	check(events == [true,false], "next press and release reach same control")
	samples[id]["positive"] = events.duplicate()
	match id:
		"play_pack":
			check(app.card_opening.close_pack_odds(), "next click opens pack details")
		"play_bubble", "play_marble":
			check(not activity.shot.is_empty(), "next click really fires")
		"play_pea":
			check(activity.color != snap.color, "next click switches seed basket")
		"play_ball", "play_pinball":
			check(not activity.await_launch, "next click launches")
		"play_fruit", "play_slots":
			check(activity != snap and not host.start_button.disabled, "next click adjusts wager")
			var start: Button = host.start_button
			var down := []
			start.button_down.connect(func():down.append(true))
			open_popup()
			click(at(start))
			check(not panel.visible and down.is_empty() and app.model.state.profile.coins == money, "first click on start does not play or charge")
			motion(at(start))
			press(at(start), true)
			check(down == [true], "next press reaches start button")
			motion(Vector2(5,5), true)
			press(Vector2(5,5), false)
		"play_sky":
			check(activity.paused, "next click pauses flight")
			click(point)
			var run = app.model.camp_goals.sky_run
			run.energy = 100
			var sky_pos := at(host,Vector2(160,238))
			open_popup()
			click(at(panel, Vector2(35,20)),MOUSE_BUTTON_RIGHT)
			check(panel.visible and run.energy == 100, "right click inside does not fire a pulse")
			click(sky_pos,MOUSE_BUTTON_RIGHT)
			check(not panel.visible and run.energy == 100, "outside right click closes without a pulse")
			click(sky_pos,MOUSE_BUTTON_RIGHT)
			check(run.energy == 0, "next right click fires a pulse")

func pack_drag_phase() -> void:
	id = "play_pack"
	if not await launch(): return
	var opening: Control = app.card_opening
	var pack := opening.find_child("PackCard_normal", true, false) as Control
	var before: int = app.model.state.profile.coins
	open_popup()
	click(at(pack))
	check(not panel.visible and app.model.state.profile.coins == before and opening._pack == null, "dismissal over a real pack cannot buy it")
	if opening._pack == null: click(at(pack))
	await create_timer(.52).timeout
	var chosen = opening._pack
	check(chosen != null and chosen.input_enabled and app.model.state.profile.coins < before, "next click selects a synthetic pack")
	if chosen == null: return
	var paid: int = app.model.state.profile.coins
	var tears := []
	chosen.tear_started.connect(func():tears.append(true))
	open_popup()
	check(tears.is_empty(), "volume button does not start a tear")
	if not panel.visible:
		button.pressed.emit() # Diagnostic only; the missed mouse press already failed the test.
	var start := at(slider, Vector2(22,12))
	var end := at(slider, Vector2(126,12))
	motion(start)
	press(start,true)
	motion(end,true)
	press(end,false)
	check(panel.visible and slider.value > .61 and tears.is_empty() and not chosen.is_dragging, "slider wins over full-surface tear")
	var point := Vector2(128,118)
	motion(point)
	press(point,true)
	press(point + Vector2(180,12),false)
	check(not panel.visible and tears.is_empty() and chosen.input_enabled and not chosen.is_dragging and app.model.state.profile.coins == paid, "dismissal consumes a would-be full tear")
	if not chosen.input_enabled or panel.visible: return
	motion(point)
	press(point,true)
	check(chosen.is_dragging, "next press starts the gesture")
	press(point + Vector2(180,12),false)
	check(chosen.is_completed and not chosen.is_dragging and tears.size() == 1, "next full gesture tears the pack once")
	opening.skip_to_results()
	check(not app.model.state.profile.has("card_pack_pending"), "synthetic cards settle normally")
	samples[id]["tears"] = tears.size()
	await leave()

func garden_result() -> void:
	id = "play_pea"
	app.close_arcade_hub()
	app.switch_mode("garden")
	await frames()
	app.s4_menu.play_menu()
	var tabs: Node = app.modal.find_child("ArcadeTabs",true,false)
	if tabs != null:
		for tab in tabs.get_children():
			if tab is Button and tab.text == Registry.CHALLENGE:
				tab.pressed.emit()
				break
	var menu := app.modal.find_child("Arcade_" + id, true, false) as Button
	if menu != null: menu.pressed.emit()
	await frames()
	check(app.arcade_source == "garden" and app.arcade_audio_kind() == id, "compact garden entry")
	if app.arcade_source != "garden": return
	var active: Dictionary = app.model.state.camp.activity
	Registry.Arcade.Deluxe.end(active,true)
	active.end_for = 0.0
	app._process(.01)
	app.desktop_view.refresh()
	await frames()
	win = app.companion_window
	if win.is_embedded(): win.position = Vector2i(16,16)
	panel = app.desktop_view.find_child("ArcadeVolumeSettings",true,false)
	var result: Control = app.desktop_view.find_child("ArcadeResultPanel",true,false)
	check(result != null and panel != null, "shared results toolbar")
	if result != null and panel != null:
		result.finish_animations()
		button = panel.get_parent().get_node("ArcadeToolbar/Volume")
		var replay: Button
		for child in result.find_children("*","Button",true,false):
			if child.text == "再玩一局": replay = child
		check(replay != null, "replay available")
		if replay != null:
			open_popup()
			click(at(replay))
			check(not panel.visible and app.model.state.camp.activity.is_empty(), "no replay on first click")
			click(at(replay))
			await frames(5)
			check(not app.model.state.camp.activity.is_empty(), "second click really replays")
	app.desktop_view.exit_activity()
	await frames()
	app.switch_mode("main")
	await frames()
	app.open_arcade_hub()
	await frames()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name() != "headless" or not "/s5_s75_arcade_volume_test_" in OS.get_user_data_dir().replace("\\", "/").to_lower():
		quit(2)
		return
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.model.state.settings.arcade_scale = .75
	win = root
	click(at(app.main_view.get_node("ArcadeMenuButton")))
	await frames()
	check(app.arcade_hub.is_visible_in_tree() and app.arcade_hub.stalls.size() == 9, "enter from main menu")
	if "--extra-only" in args:
		samples.play_pack = {}
		await extras()
		return
	var index := 0
	for game in Registry.entries():
		id = game.id
		index += 1
		if not await launch(): break
		adjust(index)
		action_check()
		await leave()
		if not app.arcade_hub.is_visible_in_tree(): break
		if not await launch(): break
		if id != "play_pack":
			var old: Vector2i = win.size
			app.adjust_arcade_scale(.15 if index % 2 else -.15)
			await frames()
			if win.is_embedded(): win.position = Vector2i(16,16)
			samples[id]["resized"] = str(win.size)
			check(old != win.size, "real resize path changes viewport extent")
		open_popup()
		check(is_equal_approx(slider.value, gains[id]), "re-entry preserves own value")
		click(at(slider,Vector2(slider.size.x*.50,12)))
		check(panel.visible and absf(slider.value-.5)<.03, "resized slider midpoint")
		click(at(slider,Vector2(33 + index * 12, 12)))
		gains[id] = slider.value
		click(Vector2(8,8))
		check(not panel.visible, "resized viewport dismissal")
		open_popup()
		await leave()
	id = "persistence"
	check(gains.size()==9, "all nine gains sampled")
	var deadline := Time.get_ticks_msec()+7000
	while (app.save_thread != null or not app.pending_save.is_empty()) and Time.get_ticks_msec()<deadline:
		await process_frame
	var saved: Variant = app.store.load_state()
	check(saved is Dictionary and not app.store.blocked and not app.save_failure, "isolated autosaved file readable")
	if saved is Dictionary:
		for kind in gains:
			check(is_equal_approx(saved.settings.arcade_volumes.get(kind,-1.0), gains[kind]), kind + " persisted")
		check(is_equal_approx(saved.settings.volume,.65), "main gain unchanged")
	await extras()

func extras() -> void:
	await pack_drag_phase()
	if app.card_stage:
		app.card_opening.skip_to_results()
		await leave()
	await garden_result()
	var args := OS.get_cmdline_user_args()
	var result := {"assertions":checks,"failures":failures,"samples":samples,"saved_gains":gains}
	var out := FileAccess.open(args[0], FileAccess.WRITE)
	out.store_string(JSON.stringify(result,"\t"))
	out.close()
	print("Volume popup: ", checks," / ",failures)
	quit(0 if failures.is_empty() else 1)
