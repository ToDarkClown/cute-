extends SceneTree
## Isolated visible visual & UI regression test for 连珠小径 V2 (Direction C · 古园青苔石雕).

const AppScene := preload("res://scenes/garden_guard/app.tscn")
const Arcade := preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules := Arcade.Deluxe
const Marble := Rules.Marble

var app: Node
var assertions := 0
var failures: Array[String] = []
var shots: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, msg: String) -> void:
	assertions += 1
	if not ok:
		failures.append(msg)
		push_error(msg)

func frames(n: int = 5) -> void:
	for i in range(n):
		await process_frame

func capture(tag: String, out_dir: String) -> Image:
	await RenderingServer.frame_post_draw
	var win: Window = app.companion_window
	var img: Image = win.get_texture().get_image()
	var path := out_dir.path_join("marble_v2_" + tag + ".png")
	check(img != null and img.save_png(path) == OK, "save screenshot " + tag)
	shots.append(path)
	return img

func check_corners_clear(img: Image, tag: String) -> void:
	var far := img.get_size() - Vector2i(3, 3)
	for corner in [Vector2i(2, 2), Vector2i(far.x, 2), Vector2i(2, far.y), far]:
		check(img.get_pixelv(corner).a == 0.0, tag + " transparent corner at " + str(corner))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var report_path := String(args[0])
	var out_dir := report_path.get_base_dir()
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(8)
	app.switch_mode("pet")
	app.model.state.settings.arcade_scale = 2.0
	app.model.camp_goals.stop_activity()
	check(app.model.camp_goals.start_activity("play_marble"), "start play_marble")
	app.resize_companion()
	await frames(8)

	var active: Dictionary = app.model.state.camp.activity
	active.ready_for = 0.0
	var view: Control = app.desktop_view.get_child(0)
	var mv: Control = view.marble_view
	check(mv != null, "marble_view mounted")

	# Verify Scheme A HUD layout: frameless header, ? popover, top-right watch-crown toolbar, bottom dual dock
	check(view.get_node_or_null("ArcadeGuide") == null, "Scheme A removes static ArcadeGuide box")
	check(view.status.get_rect().end.x < 160.0 and view.detail.position.x > 294.0,
		"top header labels clear central octagonal crest")
	var help_btn := view.get_node("MarbleHelp") as Button
	check(help_btn != null and help_btn.visible, "MarbleHelp button visible")
	check(help_btn.size.x <= 18.0 and help_btn.size.y <= 18.0 and help_btn.get_rect().end.y <= view.status.position.y + 1.0,
		"MarbleHelp stays a crisp 17x17 circle above subtitle")
	check(mv.hud_orb.multimesh.visible_instance_count == 1, "bottom swap dock renders live 3D Next Orb")
	help_btn.pressed.emit()
	await frames(2)
	check(view.marble_help_open and view.marble_help_panel.visible, "MarbleHelp opens popover")
	view.close_marble_help()
	await frames(2)
	check(not view.marble_help_open and not view.marble_help_panel.visible, "MarbleHelp closes popover cleanly")
	Rules.feedback(active, "测试局内反馈")
	view.refresh_hud(active)
	check(mv.hud_whisper == active.feedback and mv.hud_whisper_loud, "loud feedback routes to bottom stone whisper")
	active.feedback_for = 0.0
	view.refresh_hud(active)

	# Verify top-right watch-crown toolbar & bottom dual control dock
	var bar := view.get_node("ArcadeToolbar") as HBoxContainer
	check(bar.position.y < 50.0, "watch-crown toolbar sits cleanly inside top lintel")
	var prev_x := -1.0
	for icon_name in ["Pause", "Minimize", "Volume", "Exit"]:
		var btn := bar.get_node(icon_name) as Button
		var r := btn.get_global_rect()
		check(btn.visible and r.size.x >= 24.0 and r.size.y >= 22.0 and r.position.x > prev_x,
			icon_name + " visible, >=24x22, strictly separated")
		check(r.end.x <= 468.0 and r.end.y <= 54.0, icon_name + " clears right drag edge and bottom resize grip")
		prev_x = r.end.x
	check(view.action.position.y == mv.FOOTER_Y and view.marble_swap.position.y == mv.FOOTER_Y,
		"swap and fire pills share bottom dual dock")
	var vol_btn := bar.get_node("Volume") as Button
	check(vol_btn.get_theme_stylebox("normal").get_script() != null, "watch-crown toolbar uses scripted ObsidianPill skin")
	# Verify both header drag edges (2,24) and (478,24) still trigger WindowDragHandle cleanly
	for drag_pt in [Vector2(2, 24), Vector2(478, 24)]:
		var md := InputEventMouseButton.new()
		md.position = drag_pt
		md.button_index = MOUSE_BUTTON_LEFT
		md.pressed = true
		app.companion_window.push_input(md, true)
		check(is_instance_valid(app.window_drag_handle), "header drag works at " + str(drag_pt))
		var mu := InputEventMouseButton.new()
		mu.position = drag_pt
		mu.button_index = MOUSE_BUTTON_LEFT
		mu.pressed = false
		app.companion_window.push_input(mu, true)
		check(app.window_drag_handle == null, "header drag releases at " + str(drag_pt))

	# Level 1 (Spring courtyard): pump entry so beads fill the track, aim & capture
	for i in range(95):
		Marble.tick(active, 1.0 / 60.0)
	Marble.input(active, Vector2(360, 140), false)
	for i in range(10):
		Marble.tick(active, 1.0 / 60.0)
	await frames(4)
	var img1 := await capture("L1_spring", out_dir)
	check_corners_clear(img1, "L1_spring")

	# Fire a real shot & verify shot count
	Marble.input(active, Vector2(360, 140), true)
	check(active.shots == 1, "marble shot fired")
	for i in range(4):
		Marble.tick(active, 1.0 / 60.0)
	await frames(3)
	await capture("L1_shot", out_dir)

	# Level 3 (Deep Moss spiral + freeze glaze)
	active.level = 3
	Marble.build_level(active)
	active.ready_for = 0.0
	for i in range(110):
		Marble.tick(active, 1.0 / 60.0)
	active.marble.freeze = 2.0
	Marble.input(active, Vector2(120, 260), false)
	for i in range(8):
		Marble.tick(active, 1.0 / 60.0)
	await frames(4)
	await capture("L3_moss_freeze", out_dir)

	# Level 6 (Autumn orchard + high danger warning near end idol)
	active.level = 6
	Marble.build_level(active)
	active.ready_for = 0.0
	for i in range(105):
		Marble.tick(active, 1.0 / 60.0)
	var shift := float(active.marble.length) * 0.87 - float(active.marble.beads[0].s)
	for b in active.marble.beads:
		b.s = maxf(4.0, float(b.s) + shift)
	Marble.tick(active, 1.0 / 60.0)
	Marble.input(active, Vector2(240, 310), false)
	for i in range(8):
		Marble.tick(active, 1.0 / 60.0)
	await frames(4)
	await capture("L6_autumn_danger", out_dir)

	# Level 10 (Lantern Festival Night double spiral + wild rainbow orb loaded!)
	active.level = 10
	Marble.build_level(active)
	active.ready_for = 0.0
	for i in range(120):
		Marble.tick(active, 1.0 / 60.0)
	active.marble.wild_loaded = true
	Marble.input(active, Vector2(240, 90), false)
	for i in range(8):
		Marble.tick(active, 1.0 / 60.0)
	await frames(4)
	await capture("L10_dusk_rainbow", out_dir)

	app.audio.stop_all()
	var report := {"assertions": assertions, "failures": failures, "shots": shots}
	var f := FileAccess.open(report_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "\t"))
	f.close()
	print("Marble V2 visual: ", assertions, " checks, ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)
