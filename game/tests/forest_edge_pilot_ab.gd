extends SceneTree
const AppScene := preload("res://scenes/garden_guard/app.tscn")
const SceneTheme := preload("res://scripts/garden_guard/s5_scene_theme.gd")
var app: Node
var assertions := 0
var failures: Array[String] = []
var measurements := {}
var path := ""

func _initialize() -> void: run.call_deferred()

func check(ok: bool, why: String) -> void:
	assertions += 1
	if not ok:
		failures.append(why)
		push_error(why)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func enter(id: String) -> bool:
	app.close_modal()
	var level_plaque: Button = app.main_view.find_child("LevelPlaque",true,false)
	level_plaque.pressed.emit()
	await frames(3)
	if not preload("res://tests/s7_range_picker_driver.gd").select_for(app,id):
		return false
	await frames(3)
	var card := app.modal.find_child("CampaignLevel_"+id,true,false) as Button
	if card == null or card.disabled:
		return false
	card.pressed.emit()
	await frames(3)
	for i in 3:
		if app.model.state.battle.level == id:
			break
		var yes := app.modal.find_child("RestartConfirm",true,false) as Button
		if yes == null:
			for raw in app.modal_actions.find_children("*","Button",true,false):
				if raw.text in ["进入布阵","确认","继续出征"]:
					yes = raw
		if yes == null:
			break
		yes.pressed.emit()
		await frames(3)
	app.close_modal()
	await frames(4)
	return app.model.state.battle.level == id

func shot(name: String, material: ShaderMaterial, use_new: bool) -> Image:
	material.set_shader_parameter("localized_torchlight",use_new)
	await frames(3)
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	check(rendered.save_png(path.path_join(name+".png"))==OK,name+" capture")
	return rendered

func a_b(pilot, phase_name: String) -> void:
	var mat: ShaderMaterial = pilot.night_material
	var lights: PackedVector4Array = mat.get_shader_parameter("lamps")
	var terrain: Texture2D = mat.get_shader_parameter("readability")
	var places: PackedVector2Array = pilot.torches.duplicate()
	var before := await shot(phase_name+"_before",mat,false)
	var after := await shot(phase_name+"_after",mat,true)
	var now: PackedVector4Array = mat.get_shader_parameter("lamps")
	check(lights==now and places==pilot.torches and places.size()==7,phase_name+" same 7 torches and static reduced-motion light")
	check(mat.get_shader_parameter("readability")==terrain,phase_name+" same road/pad/goal visibility mask")
	check(before.get_data()!=after.get_data(),phase_name+" design actually changes rendered image")
	var view=app.main_view
	var rect: Rect2 = view.board.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,view.board.size)
	var nodes := {"lights":places.size(),"board":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"frame":[after.get_width(),after.get_height()]}
	var positions := []
	for p in places:
		positions.append([p.x,p.y])
	nodes.positions=positions
	measurements[phase_name]=nodes

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args or DisplayServer.get_name()=="headless":
		quit(1)
		return
	path = args[0].get_base_dir()
	app = AppScene.instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec()+15000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<deadline:
		await process_frame
	app.close_modal()
	app.model.state.settings.reduced_motion=true
	for i in range(1,290):
		var id := "G%03d" % i
		if not id in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(id)
			app.model.unlock_clear(id)
		if i%30==0:
			await process_frame
	if not await enter("G290"):
		check(false,"G290 enters through main campaign UI")
		finish()
		return
	check(true,"G290 enters through main campaign UI")
	var view = app.main_view
	var pilot = view.atmosphere_pilot
	check(pilot.mode=="forest" and pilot.night_material.get_shader_parameter("localized_torchlight")==true,"G290 correctly selects localized torchlight")
	pilot.advance(0.0,false,true,false)
	await a_b(pilot,"prep")
	var static_lights: PackedVector4Array = pilot.night_material.get_shader_parameter("lamps")
	pilot.advance(.24,true,true,false)
	check(pilot.night_material.get_shader_parameter("lamps")==static_lights,"reduced motion holds even with elapsed time")
	pilot.advance(.24,true,false,false)
	var dynamic_lights: PackedVector4Array = pilot.night_material.get_shader_parameter("lamps")
	check(dynamic_lights!=static_lights,"normal mode still flickers gently")
	pilot.advance(0.0,false,true,false)
	check(app.model.place("bigmouth",3),"place real guard on game pad")
	view.refresh()
	view.start.pressed.emit()
	app.paused=true
	for i in 50:
		if app.model.state.battle.phase=="battle":
			app.model.tick()
	view.refresh()
	await frames(4)
	check(app.model.state.battle.phase=="battle" and not app.model.state.battle.enemies.is_empty(),"real enemy spawns from normal start")
	await a_b(view.atmosphere_pilot,"combat")
	check(await enter("G289"),"adjacent forest G289 enters through campaign UI")
	view=app.main_view
	pilot=view.atmosphere_pilot
	pilot.advance(0.0,false,true,false)
	check(pilot.mode=="forest" and pilot.night_material.get_shader_parameter("localized_torchlight")==false,"neighbor selects unchanged shader mode")
	var actual := await shot("G289_natural",pilot.night_material,false)
	var explicit_original := await shot("G289_original",pilot.night_material,false)
	# HUD animations are not part of the comparison. Sample the actual terrain.
	var board: Rect2 = view.board.get_global_transform_with_canvas() * Rect2(Vector2(10,70),Vector2(920,430))
	var src := Rect2i(board)
	check(actual.get_region(src).get_data()==explicit_original.get_region(src).get_data(),"neighbor unchanged field pixels")
	finish()

func finish() -> void:
	var report := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"measurements":measurements},"  "))
	report.close()
	print("Forest lamp pilot ",assertions," checks. ",failures)
	quit(0 if failures.is_empty() else 1)
