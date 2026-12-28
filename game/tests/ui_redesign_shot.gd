extends SceneTree
## Dev-only capture harness for the main-screen and arcade-hub visual pass.
## Run: godot --path game --script res://tests/ui_redesign_shot.gd -- --out <dir>

const App = preload("res://scenes/garden_guard/app.tscn")

var app: Node
var out_dir := "user://ui_shots"
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func frames(count: int = 4) -> void:
	for i in range(count):
		await process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(out_dir.path_join(name + ".png"))

func click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
	await frames()

func tab(label: String) -> Button:
	for child in app.arcade_hub.find_children("*", "Button", true, false):
		if child.text == label:
			return child
	return null

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--out" and i + 1 < args.size():
			out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	app = App.instantiate()
	app.store.folder = "user://ui_redesign_shot_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(10)
	root.size = Vector2i(1280, 720)
	await frames(4)
	app.close_modal()
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	app.main_view.refresh()
	await frames(6)
	await shot("01_prep_1280x720")

	root.size = Vector2i(960, 540)
	await frames(8)
	await shot("02_prep_960x540")
	root.size = Vector2i(1600, 900)
	await frames(8)
	await shot("03_prep_1600x900")
	root.size = Vector2i(1280, 720)
	await frames(6)

	app.model.state.settings.large_text = true
	app.refresh_text_size()
	await frames(8)
	await shot("04_prep_large_text")
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	await frames(4)

	var all: Array = app.model.s5.companions.duplicate()
	for id in all:
		if not id in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(id)
	app.main_view.rebuild()
	await frames(8)
	app.main_view.refresh()
	await frames(4)
	await shot("05_roster_all_unlocked")

	var first: Button = app.main_view.guard_buttons[0]
	root.warp_mouse(first.get_global_rect().get_center())
	var motion := InputEventMouseMotion.new()
	motion.position = first.get_global_rect().get_center()
	root.push_input(motion, true)
	await frames(6)
	await shot("06_recruit_hover")
	await click(first)
	await frames(6)
	await shot("07_recruit_selected")
	app.main_view.cancel_drag()
	app.main_view.refresh()

	app.model.farm(0)
	app.model.farm(1)
	app.model.place("bigmouth", 0)
	app.model.place("longneck", 3)
	app.model.start_wave()
	app.paused = false
	for i in range(120):
		app.model.tick()
	app.main_view.refresh()
	app.main_view.sync_actors()
	await frames(8)
	await shot("08_battle_running")
	app.paused = true
	app.main_view.refresh()
	await frames(4)
	await shot("09_battle_paused")
	app.paused = false

	app.model.state.battle.phase = "victory"
	app.main_view.refresh()
	await frames(4)
	await shot("10_phase_victory_bar")
	app.play_battle_result()
	await create_timer(2.4).timeout
	await frames(4)
	await shot("10b_result_dialog")
	app.close_modal()
	app.model.state.battle.phase = "prep"
	await frames(4)

	app.open_arcade_hub()
	await frames(10)
	for badge in app.resource_badges.get_children():
		if badge.get_child_count() > 0:
			print("FLOAT ", badge.name, " '", badge.get_child(0).text, "' alpha=", badge.modulate.a, " pos=", badge.position)
	print("RESOURCE_BADGES visible=", app.resource_badges.visible, " count=", app.resource_badges.get_child_count())
	await shot("11_hub_all")
	var hover_card := app.arcade_hub.find_child("ArcadeCard_play_bubble", true, false) as Control
	if hover_card != null:
		var hit := hover_card.find_child("Arcade_play_bubble", true, false) as Button
		if hit != null:
			hit.mouse_entered.emit()
			await create_timer(.25).timeout
			await shot("11b_hub_hover")
			hit.mouse_exited.emit()
			await create_timer(.2).timeout
	await shot("12_hub_featured")
	for id in ["play_slots", "play_pack", "play_pea", "play_marble"]:
		var hit := app.arcade_hub.find_child("Arcade_" + id, true, false) as Button
		if hit == null:
			failures.append("missing card " + id)
			continue
		var hover_motion := InputEventMouseMotion.new()
		hover_motion.position = hit.get_global_rect().get_center()
		root.push_input(hover_motion, true)
		await create_timer(.4).timeout
		await shot("12_hub_hover_" + id)
	app.arcade_hub.scroll.scroll_vertical = 0
	await frames(4)
	await shot("13_hub_settled")
	app.close_arcade_hub()
	await frames(4)

	app.model.state.settings.large_text = true
	app.refresh_text_size()
	app.open_arcade_hub()
	await frames(8)
	await shot("14_hub_large_text")
	app.close_arcade_hub()
	app.model.state.settings.large_text = false
	app.refresh_text_size()
	await frames(4)

	var report := FileAccess.open(out_dir.path_join("shot_report.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify({"failures": failures}, "\t"))
	print("UI_SHOTS_DONE ", failures)
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
