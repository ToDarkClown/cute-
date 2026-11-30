extends SceneTree
## S6 first-phase visual evidence. Every frame is the shipped renderer driven
## through the real views. Groups keep a single run short enough to iterate on.
## Run: godot --path game --script res://tests/s6_capture.gd -- <report.json> <group>

var app: Node
var folder := ""
var group := "all"
var failures: Array[String] = []
var manifest := {"frames": [], "map_ids": {}}

const ROSTER := ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell"]

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 4) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null:
		failures.append("capture " + label)
		return
	image.save_png(folder.path_join(label + ".png"))
	manifest.frames.append(label)

func open_level(id: String, roster: Array = []) -> void:
	var m = app.model
	if not m.start_mission(false, id):
		failures.append("open " + id)
		return
	app.paused = true
	app.accumulator = 0.0
	m.state.battle.food = 160
	app.main_view.rebuild()
	var capacity: int = mini(m.map_data().pads.size(), m.team_cap())
	for index in range(mini(roster.size(), capacity)):
		m.place(roster[index], index)
	app.main_view.sync_actors()
	app.main_view.refresh()

func hover_board(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = app.main_view.board.get_global_transform_with_canvas() * point
	root.push_input(motion, true)
	await frames(6)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var report: String = args[0]
	if args.size() > 1:
		group = args[1]
	folder = report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1280, 720)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://s6_capture_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	for id in app.model.campaign.levels:
		if id not in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(id)
			app.model.unlock_clear(id)
	app.model.state.profile.unlocked.assign(ROSTER)

	if group in ["all", "map"]:
		for id in ["G001", "G002", "G003", "G050", "G070", "G098"]:
			await open_level(id, ROSTER)
			await frames(10)
			manifest.map_ids[id] = str(app.model.state.battle.get("map", ""))
			await shoot("map_" + id)
		await open_level("G001", [])
		await frames(8)
		await shoot("pad_idle")
		await hover_board(app.model.pad_position(1))
		await shoot("pad_hover")
		app.main_view.selected = "bigmouth"
		app.main_view.selected_guard_id = -1
		app.main_view.refresh()
		await frames(6)
		await shoot("pad_preview")
		app.main_view.cancel_drag()
		await open_level("G001", ROSTER)
		await frames(8)
		await shoot("pad_occupied")

	if group in ["all", "hub"]:
		app.open_arcade_hub()
		await frames(10)
		await shoot("hub_full")
		var card := app.arcade_hub.find_child("ArcadeCard_play_bubble", true, false) as Control
		if card != null:
			var hit := card.find_child("Arcade_play_bubble", true, false) as Button
			if hit != null:
				hit.mouse_entered.emit()
				await create_timer(.30).timeout
				await shoot("hub_hover")
				hit.mouse_exited.emit()
				await frames(4)
				await shoot("hub_unhover")
		app.close_arcade_hub()
		await frames(6)

	if group in ["all", "tooltip"]:
		await open_level("G001", ROSTER)
		await frames(6)
		var motion := InputEventMouseMotion.new()
		motion.position = app.main_view.get_global_transform_with_canvas() * Vector2(511, 38)
		root.push_input(motion, true)
		await create_timer(1.4).timeout
		await frames(3)
		await shoot("tooltip_coin")
		var motion2 := InputEventMouseMotion.new()
		motion2.position = app.main_view.get_global_transform_with_canvas() * Vector2(1100, 100)
		root.push_input(motion2, true)
		await create_timer(.9).timeout
		await frames(3)
		await shoot("tooltip_guard")

	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"failures": failures, "frames": manifest.frames.size(), "manifest": manifest}, "\t"))
	output.close()
	print("S6_CAPTURE ", manifest.frames.size(), " frames ", JSON.stringify(manifest.map_ids))
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
