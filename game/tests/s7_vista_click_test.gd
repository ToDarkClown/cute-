extends SceneTree
## Real main view and viewport mouse events. Isolated through run_s5_runtime.py.
## --capture: visible only; record G006 plate and G112 wheat in four exact poses.
## --all: also dispatch a center press to every generated landform in the campaign.
const AppScene = preload("res://scenes/garden_guard/app.tscn")
const Touch = preload("res://scripts/garden_guard/s7_vista_touch.gd")
const LANDS := ["G006", "G067", "G125", "G162", "G221", "G261"]
const PATCHES := {"G001":[Vector2(126,72)], "G112":[Vector2(118,73),Vector2(129,486)],
	"G252":[Vector2(517,487),Vector2(288,154)]}

var app: Node
var output := ""
var capture := false
var checks := 0
var failures: Array[String] = []
var clicks := []
var pictures: Array[String] = []
var land_total := 0
var land_levels := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures.append(why)
		if failures.size() < 12:
			push_error(why)

func enter(id: String) -> void:
	app.close_modal()
	app.new_mission(false, id)
	app.paused = true
	app.close_modal()
	app.clear_notice()
	app.dismiss_resource_floats()
	await process_frame
	await process_frame
	check(app.model.state.battle.level == id and app.model.state.battle.phase == "prep", id + " official prep")
	app.main_view.set_process(false) # step the normal feedback clock deterministically

func press(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var screen: Vector2 = app.main_view.board.get_global_transform_with_canvas() * point
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = screen
		event.global_position = screen
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)

func take(id: String, stage: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var file := "click_" + id + "_" + stage + ".png"
	var ok := img != null and not img.is_empty() and img.save_png(output.get_base_dir().path_join(file)) == OK
	check(ok, file)
	if ok:
		pictures.append(file)

func test_click(id: String, point: Vector2, land: Sprite2D, record: bool) -> void:
	var view: Node = app.main_view
	var fb = view.scenery_feedback
	var fx = view.route_surface.vista_touch
	var screen: Vector2 = view.board.get_global_transform_with_canvas() * point
	var before: Dictionary = app.model.state.battle.duplicate(true)
	var base := land.transform if land != null else Transform2D.IDENTITY
	var tint := land.self_modulate if land != null else Color.WHITE
	var label := id + " " + str(point)
	var trace := {"level":id, "board":[point.x,point.y], "screen":[screen.x,screen.y],
		"target":land.get_meta("alias") if land != null else view.route_surface.theme.ground.terrain}
	clicks.append(trace)
	if record:
		await take(id, "0_idle")
		# Input coordinates above are logical viewport pixels. Native PNGs
		# may be larger when the window is stretched (e.g. 1600x900).
		var pixel: Vector2 = root.get_stretch_transform() * screen
		trace["capture_px"] = [pixel.x, pixel.y]
	press(point)
	var pool: Dictionary = fb._sprites if land != null else fb._flat
	var key: Variant = land.get_instance_id() if land != null else Touch.KEY
	check(pool.has(key) and fb._sprites.size() + fb._flat.size() == 1, label + " viewport chooses intended subject")
	if not pool.has(key):
		fb.clear()
		return
	view._process(0.078)
	check(pool.has(key) and is_equal_approx(float(pool[key].time), 0.078), label + " prep advances")
	if land != null:
		var center := land.get_rect().get_center()
		check(land.scale.y < base.get_scale().y and (land.transform * center).is_equal_approx(base * center), label + " grounded compression")
		check((base * land.get_rect()).grow(0.01).encloses(land.transform * land.get_rect()), label + " stays in footprint")
	else:
		check(fx.focus == point and fb.flat_scale(Touch.KEY).y < 0.90, label + " local compression")
	press(point)
	check(pool.has(key) and is_equal_approx(float(pool[key].time), 0.078) and fb._sprites.size() + fb._flat.size() == 1,
		label + " immediate repeat does not restart or stack")
	if record:
		await take(id, "1_squash")
		if land == null:
			check(fx.mesh != null, label + " patch enters actual draw path")
			if fx.mesh != null:
				var arr: Array = fx.mesh.surface_get_arrays(0)
				var moved := 0
				var leaked := 0
				for i in range(arr[Mesh.ARRAY_TEX_UV].size()):
					var p: Vector2 = arr[Mesh.ARRAY_TEX_UV][i] * view.board.size
					var at := Vector2(arr[Mesh.ARRAY_VERTEX][i].x, arr[Mesh.ARRAY_VERTEX][i].y)
					if p.distance_to(at) > 0.05:
						moved += 1
						if ((p - point) / Touch.RADIUS).length() > 1.001:
							leaked += 1
				check(moved > 15 and leaked == 0, label + " bends only near the actual hit")
				trace["moved_vertices"] = moved
				trace["outside_vertices"] = leaked
	view._process(0.094)
	check(land.scale.x < base.get_scale().x if land != null else fb.flat_scale(Touch.KEY).y > 1.10, label + " rebound")
	if record:
		await take(id, "2_rebound")
	for i in range(3):
		view._process(0.085)
	check(fb._sprites.is_empty() and fb._flat.is_empty(), label + " completed")
	if land != null:
		check(land.transform == base and land.self_modulate == tint, label + " exact reset")
	if record:
		await take(id, "3_rest")
		check(fx.mesh == null, label + " returns to cached static plate")
	app.model.state.settings.reduced_motion = true
	press(point)
	view._process(0.079)
	if land != null:
		check(land.transform == base and land.self_modulate.r > tint.r, label + " reduced tint only")
	else:
		check(fb.flat_scale(Touch.KEY) == Vector2.ONE and fb.flat_brightness(Touch.KEY) > 1.1, label + " reduced glow only")
	view._process(0.085)
	view._process(0.085)
	app.model.state.settings.reduced_motion = false
	check(fb._sprites.is_empty() and fb._flat.is_empty() and (land == null or land.self_modulate == tint), label + " reduced reset")
	check(app.model.state.battle == before, label + " no changes to gameplay")

func controls() -> void:
	var view: Node = app.main_view
	var fb = view.scenery_feedback
	press(Vector2(118, 73), MOUSE_BUTTON_RIGHT)
	press(Vector2(469, 317))
	press(app.model.pad_position(0))
	check(fb._sprites.is_empty() and fb._flat.is_empty(), "right click, bare ground and pad stay inert")
	check(not view._scenery_click(Vector2(-1, 48)), "outside board stays inert")
	press(Vector2(220, 167))
	check(fb._sprites.size() == 1 and fb._flat.is_empty(), "manual straw prop still picked")
	for i in range(5):
		view._process(0.09)
	press(view.facility_visual_position(0))
	check(app.modal_open and fb._flat.is_empty() and fb._sprites.is_empty(), "facility wins")
	press(Vector2(118, 73))
	check(fb._flat.is_empty() and fb._sprites.is_empty(), "modal blocks wheat")
	app.close_modal()
	var model = app.model
	var battle: Dictionary = model.state.battle
	battle.food = 100
	check(view.select_recruit("bigmouth"), "start deployment")
	press(Vector2(118,73))
	check(fb._flat.is_empty() and view.selected == "bigmouth" and battle.guardians.is_empty(), "deployment wins over wheat")
	press(model.pad_position(0))
	check(battle.guardians.size() == 1 and fb._sprites.is_empty(), "pad deploys the selected guard")
	if not "bean_bomb" in model.state.profile.tools:
		model.state.profile.tools.append("bean_bomb")
	check(model.equip_tools(["bean_bomb","radish_aid"]) and model.start_wave(), "start official wave with targeted tool")
	press(model.pad_position(0))
	check(view.selected_guard_id >= 0, "guard can be selected during battle")
	press(Vector2(118,73))
	check(view.selected_guard_id < 0 and fb._flat.is_empty(), "cancel inspection without also triggering wheat")
	app.use_tool_slot(0)
	check(app.aim_tool == "bean_bomb", "enter targeting from normal tool slot")
	var food: int = battle.food
	var charges: int = battle.commands_left
	press(Vector2(118,73))
	check(app.aim_tool == "bean_bomb" and fb._flat.is_empty() and battle.food == food and battle.commands_left == charges,
		"armed tool takes the click, no wheat feedback or charges spent on empty targets")
	press(Vector2(118,73), MOUSE_BUTTON_RIGHT)
	check(app.aim_tool.is_empty() and fb._flat.is_empty(), "right click cancels tool, no feedback")
	press(Vector2(118,73))
	check(fb.flat_active(Touch.KEY), "wheat active in battle before switching")

func audit() -> void:
	var view: Node = app.main_view
	for id in app.model.campaign.ids():
		check(app.model.start_mission(false, id), id + " campaign")
		view.sync_scene()
		if not view.vista_ground_nodes.is_empty():
			land_levels += 1
		for land: Sprite2D in view.vista_ground_nodes:
			var point: Vector2 = land.get_meta("board_rect").get_center()
			press(point)
			check(view.scenery_feedback._sprites.has(land.get_instance_id()), id + " land center " + str(point))
			land_total += 1
			for i in range(5):
				view.scenery_feedback.advance(0.09)
		if int(str(id).substr(1)) % 25 == 0:
			await process_frame
	check(land_levels > 0 and land_total >= land_levels, "active landforms audited")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or "--test-user" not in args or args[0].begins_with("--"):
		quit(2)
		return
	output = args[0]
	capture = "--capture" in args and DisplayServer.get_name() != "headless"
	check("--capture" not in args or capture, "capture requires visible rendering")
	var start := Time.get_ticks_msec()
	app = AppScene.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	app.model.state.profile.cleared = app.model.campaign.ids().duplicate()
	app.model.state.profile.campaign_recruits = ["bigmouth","healer","longneck","fog","mushroom","bell","deepseek","claude"]
	app.model.state.settings.reduced_motion = false
	for id in LANDS:
		await enter(id)
		var view: Node = app.main_view
		check(not view.vista_ground_nodes.is_empty(), id + " rendered landform")
		for land: Sprite2D in view.vista_ground_nodes:
			var rect: Rect2 = land.get_meta("board_rect")
			var corner: Vector2 = view.board.get_global_transform() * (rect.position + rect.size * 0.01)
			check(view.scenery_feedback.pick_ground(view.vista_ground_nodes, corner) == null, id + " transparent corner")
			await test_click(id, rect.get_center(), land, capture and id == "G006")
		view.set_process(true)
	for id in PATCHES:
		await enter(id)
		var view: Node = app.main_view
		check(view.scenery_feedback._flat.is_empty() and view.route_surface.vista_touch.feedback == null, id + " fresh surface")
		for point in PATCHES[id]:
			await test_click(id, point, null, capture and id == "G112" and point == PATCHES[id][0])
		if id == "G112":
			controls()
		view.set_process(true)
	if "--all" in args:
		await audit()
	app.audio.stop_all()
	check(app.flush_save(), "isolated save worker completed")
	var result := {"assertions":checks,"failures":failures,"clicks":clicks,"pictures":pictures,
		"audit_land_levels":land_levels,"audit_lands":land_total,"elapsed_ms":Time.get_ticks_msec()-start}
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify(result,"\t"))
	file.close()
	print("VISTA_CLICK checks=",checks," failures=",failures.size()," land levels=",land_levels," landforms=",land_total," ms=",result.elapsed_ms)
	quit(0 if failures.is_empty() else 1)
