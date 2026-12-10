extends SceneTree

const AppScene := preload("res://scenes/garden_guard/app.tscn")
const Growth := preload("res://scripts/garden_guard/s7_growth_profiles.gd")
const Cues := preload("res://scripts/garden_guard/s7_2_battle_ui.gd")
var app: Node
var checked := 0
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	checked += 1
	if not ok:
		failures += 1
		push_error("S74_TELEGRAPH " + what)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	var folder := OS.get_environment("S74_ATMO_EVIDENCE")
	if DisplayServer.get_name() == "headless" or folder.is_empty():
		return
	await frames(3)
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	check(pic != null and pic.save_png(folder.path_join(name + ".png")) == OK,"capture " + name)


func launch(id: String) -> Dictionary:
	app.paused = true
	app.close_modal()
	app.new_mission(false,id)
	app.close_modal()
	app.clear_notice()
	app.dismiss_resource_floats()
	check(app.model.state.battle.level == id,id + " used the official level")
	return app.model.state.battle


func test_ambush() -> void:
	var b := launch("G067")
	await frames(4)
	var m: RefCounted = app.model
	var row: Dictionary = {}
	for spawn in m.level().waves[0].spawns:
		if spawn.has("ambush_progress"):
			row = spawn
			break
	check(not row.is_empty(),"G067 has a real ambush")
	if row.is_empty():
		return
	check(Cues.escort_ambushes(m,b).text.contains("伏击"),"prep still identifies the spawn")
	var view: Node = app.main_view
	check(view.road_arrow_layer.get_parent() == view.actor_layer.get_parent() and view.road_arrow_layer.z_index <= view.actor_layer.z_index
		and view.road_arrow_layer.get_index() < view.actor_layer.get_index() and view.escort_cart.get_parent() == view.actor_layer,
		"route and ambush arrows render under the cart")
	check(view.escort_road_mark_layer.get_index() < view.actor_layer.get_index()
		and view.mechanism_cues.z_index > view.actor_layer.z_index,
		"ground words stay under actors but live countdown remains above them")
	check(m.place("bigmouth",0) and m.start_wave(),"G067 enters wave")
	b.tick = maxi(row.at_tick - 61,0)
	check(not Cues.escort_ambushes(m,b).urgent,"no early combat countdown")
	b.tick = row.at_tick - 42
	check(Cues.escort_ambushes(m,b).urgent and Cues.escort_ambushes(m,b).text.contains("2.1"),"same live 2.1-second countdown")
	app.main_view.sync_actors()
	check(view.live_escort_ambush_marks().size() == 1 and view.live_escort_ambush_marks()[0].caption.contains("2.1"),
		"ground and upper countdown use the same timed cue")
	view.road_arrow_layer.queue_redraw()
	app.main_view.mechanism_cues.queue_redraw()
	await shot("G067_ambush_2_1_and_pond")
	b.tick = row.at_tick
	check(not Cues.escort_ambushes(m,b).urgent,"countdown stops at spawn tick")


func test_hare() -> void:
	var b := launch("G008")
	await frames(4)
	var m: RefCounted = app.model
	check(m.place("bigmouth",0) and m.start_wave(),"G008 enters wave")
	b.spawn_cursor = m.wave_queue().size()
	# Stage two normal actors within the hare's real support radius. The
	# production update, not a synthetic effect call, starts the cast.
	m.combat.spawn({"enemy":"wind_hare","lane":0,"distance":268.0})
	m.combat.spawn({"enemy":"slime","lane":0,"distance":311.0})
	check(b.enemies.size() >= 2,"actual hare and ally spawned")
	if b.enemies.size() < 2:
		return
	var hare: Dictionary = b.enemies[0]
	app.main_view.sync_actors()
	verify_hare_atlas(hare.id, "wind_hare")
	var ally: Dictionary = b.enemies[1]
	var warn: Dictionary = {}
	for i in range(30):
		m.tick()
		for row in m.events:
			if row.kind == "s5_support_warning" and row.from == hare.id:
				warn = row
				break
		if not warn.is_empty():
			break
	check(not warn.is_empty() and warn.get("effect") == "move_up" and warn.get("duration") == 14,"real hare windup unchanged")
	if warn.is_empty():
		return
	app.main_view.sync_actors()
	app.main_view.present_battle_fx(warn)
	var fx: Node = app.main_view.battle_fx
	check(fx.has_warning(hare.id),"the combat draw layer accepts the hare telegraph")
	await shot("G008_hare_windup")
	var release: Dictionary = {}
	for i in range(28):
		m.tick()
		for row in m.events:
			if row.kind == "s5_support_cast" and row.from == hare.id:
				release = row
				break
		if not release.is_empty():
			break
	check(not release.is_empty() and ally.get("move_up_until",0) > b.tick,"windup still reaches real ally speed-up")
	if not release.is_empty():
		app.main_view.present_battle_fx(release)
		check(not fx.has_warning(hare.id),"release retires the telegraph on the same cast event")
		await shot("G008_hare_release")

	var profile: Dictionary = m.state.profile
	m.cosmetic_shop.install(profile)
	profile.cosmetics.equipped["wind_hare"] = {"skin": "wind_hare_twilight"}
	app.main_view.sync_actors()
	verify_hare_atlas(hare.id, "wind_hare_twilight")
	profile.cosmetics.equipped.erase("wind_hare")
	app.main_view.sync_actors()
	verify_hare_atlas(hare.id, "wind_hare")


func verify_hare_atlas(entity_id: int, actor: String) -> void:
	var view = app.main_view.nodes.get(entity_id)
	check(view != null and view.actor == "wind_hare",actor + " creates the original hare battle view")
	if view == null:
		return
	var clip: SpriteFrames = view.sprite.sprite_frames
	var pose_atlas := clip.get_frame_texture(&"move",0) as AtlasTexture
	check(clip.resource_path.ends_with("/" + actor + ".tres") and pose_atlas != null
		and pose_atlas.atlas.resource_path.ends_with("/" + actor + "_move.png"),
		actor + " keeps the original movement atlas after battle wardrobe initialization")
	check(clip.has_animation(&"support_windup") and clip.has_animation(&"support_cast"),actor + " retains original support animations")


func run() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():
		quit(2)
		return
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(12)
	Growth.install(app.model,"C",299)
	app.model.state.profile.cleared = app.model.campaign.ids().duplicate()
	if DisplayServer.get_name() != "headless":
		app.main_size = Vector2i(1280,720)
		app.last_main_window_size = app.main_size
		root.size = app.main_size
	await test_ambush()
	await test_hare()
	print("S74_TELEGRAPH_RESULT ",checked," checks ",failures," failures")
	app.queue_free()
	await frames(3)
	quit(int(failures > 0))
