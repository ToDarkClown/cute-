extends SceneTree

const AppScene := preload("res://scenes/garden_guard/app.tscn")
const Growth := preload("res://scripts/garden_guard/s7_growth_profiles.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		quit(2)
		return
	Engine.max_fps = 60
	var app = AppScene.instantiate()
	root.add_child(app)
	for j in 12:
		await process_frame
	app.preview = true
	Growth.install(app.model, "C", 299)
	app.model.state.profile.cleared = app.model.campaign.ids().duplicate()
	app.paused = true
	app.close_modal()
	app.new_mission(false, "G008")
	app.close_modal()
	app.clear_notice()
	app.dismiss_resource_floats()
	var model = app.model
	var b: Dictionary = model.state.battle
	b.food = 100
	for actor in ["bigmouth", "longneck", "healer", "fog"]:
		if not model.place(actor, b.guardians.size()):
			quit(3)
			return
	if not model.start_wave():
		quit(4)
		return
	app.paused = true
	app.focused = true
	b.spawn_cursor = model.wave_queue().size()
	var view = app.main_view
	var failures := []
	for item in [["slime",100],["armadillo",212],["wind_hare",325],["clover_medic",440]]:
		model.combat.spawn({"enemy":item[0],"lane":0,"distance":float(item[1])})
	view.sync_actors()
	view.refresh()
	for j in 5: await process_frame
	app.dismiss_resource_floats()
	for e in b.guardians + b.enemies:
		var actor = view.nodes[e.id]
		if (actor.sprite.material != null) != (e.actor not in ["wind_hare","clover_medic"]):
			failures.append("live material " + e.actor)
	await capture("battle")
	var gallery := CanvasLayer.new()
	gallery.layer = 80
	root.add_child(gallery)
	var backdrop := ColorRect.new()
	backdrop.color = Color("e2e7cf")
	backdrop.size = Vector2(2400,1500)
	gallery.add_child(backdrop)
	var size := root.get_visible_rect().size
	var actors := []
	var roster := ["bigmouth","longneck","healer","fog","bell","mushroom","slime","armadillo"]
	const Actor = preload("res://scripts/garden_guard/actor_view.gd")
	for i in roster.size():
		var actor := Actor.new()
		gallery.add_child(actor)
		var id: String = roster[i]
		actor.setup(app.art,id,1.0,i < 6)
		actor.position = Vector2((i % 4 + .5) * size.x / 4,(floori(i / 4.0) + .83) * size.y / 2)
		actor.scale = Vector2.ONE * minf(size.x / 565,size.y / 540)
		actor.show_bar = false
		actor.presentation_awake = false
		actor.sprite.pause()
		actor.sprite.frame = 0
		actor.set_process(false)
		if i < 6:
			actor.grounded = true
			actor.enable_guard_animation()
			actor.render_guard()
		actors.append(actor)
	await capture("original")
	for actor in actors:
		var frames = actor.sprite.sprite_frames
		actor.finish_battle_sprite({})
		var finish = actor.sprite.material
		if finish == null or frames != actor.sprite.sprite_frames: failures.append(actor.actor)
		actor.finish_battle_sprite({"skin":"alternate"})
		if actor.sprite.material != null: failures.append("skin " + actor.actor)
		var dye := ShaderMaterial.new()
		actor.sprite.material = dye
		actor.finish_battle_sprite({"color":"palette"})
		if actor.sprite.material != dye: failures.append("dye " + actor.actor)
		actor.sprite.material = null
		actor.finish_battle_sprite({})
		if actor.sprite.material != finish: failures.append("reuse " + actor.actor)
	await capture("finish")
	for actor in actors:
		if actor.grounded:
			var machine = actor.guard_animation
			machine.enter(&"idle_special",&"idle",.55)
			for step in 12:
				machine.age = .05 * step
				actor.render_guard()
				if absf(actor.sprite.position.y + actor.current_foot_offset * actor.sprite.scale.y - actor.ground_y) > .001:
					failures.append("foot " + actor.actor)
			actor.reduced_motion = true
			machine.age = .21
			actor.render_guard()
			if actor.sprite.scale != Vector2.ONE: failures.append("reduced " + actor.actor)
			actor.reduced_motion = false
			machine.enter(&"attack_release",&"attack",.2)
			actor.render_guard()
		else:
			actor.set_pose("move")
			actor.sprite.pause()
			actor.sprite.flip_h = true
	await capture("action")
	var report := FileAccess.open(args[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"failures":failures,"actors":roster}))
	report.close()
	gallery.queue_free()
	app.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))

func capture(id: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var path := OS.get_cmdline_user_args()[0].get_base_dir().path_join(id + ".png")
	if root.get_texture().get_image().save_png(path) != OK: quit(6)
