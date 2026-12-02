extends SceneTree

const GuardMotion = preload("res://scripts/garden_guard/s5_guard_animation.gd")
const Surface = preload("res://scripts/garden_guard/s5_route_surface.gd")
const Model = preload("res://scripts/garden_guard/s5_model.gd")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")
var failures: Array[String] = []
var assertions := 0
var app: Node
var events: Array[Dictionary] = []
var actions := {}
var asset_frames := {}
var motion_records := {}
var folder: String

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	assertions += 1
	if not condition:
		failures.append(description)

func test_machine() -> void:
	for actor in GuardMotion.PROFILES:
		var machine := GuardMotion.new(actor)
		machine.windup(&"attack", .10)
		check(machine.state == &"attack_windup", actor + " visible windup")
		check(machine.release(&"attack", 1, 12), actor + " confirmed release")
		machine.advance(.04, 1.0, true, false)
		var age := machine.age
		check(not machine.release(&"attack", 1, 12) and machine.age == age, actor + " duplicate event preserves pose")
		machine.windup(&"attack", -1)
		check(machine.state == &"attack_release", actor + " idle hint preserves release")
		for tick in range(13, 100):
			machine.hurt_left = GuardMotion.HURT_SECONDS
			machine.release(&"attack", 1, tick)
		check(machine.last_actions.size() == 1 and machine.age == age, actor + " sustained burst stays bounded")
		machine.advance(1.0, 0.0, false, false)
		check(machine.age == age, actor + " paused action preserves pose")
		machine.advance(.10, 3.0, true, true)
		check(machine.state == &"attack_recovery", actor + " reduced motion keeps recovery")
		machine.advance(.5, 3.0, true, false)
		check(machine.state == &"idle" and machine.hurt_left == 0.0, actor + " hurt expires independently")
		check(machine.release(&"attack", 2, 0), actor + " next wave resets tick ordering")
		machine.finish(&"death")
		check(not machine.release(&"heal", 2, 1) and machine.state == &"death", actor + " death wins")

func test_geometry() -> void:
	var a := Surface.ActorRoute.new(PackedVector2Array([Vector2(0, 0), Vector2(56, 0), Vector2(56, 56), Vector2(112, 56)]))
	var b := Surface.ActorRoute.new(PackedVector2Array([Vector2(0, 56), Vector2(56, 56), Vector2(112, 56)]))
	check(a.point_at(56.0).distance_to(Vector2(56, 0)) < 10.0 and a.point_at(56.0).y > 0, "smoothed turn follows the shared quadratic")
	check(a.point_at(0.0) == Vector2.ZERO and a.point_at(1000.0) == Vector2(112, 56), "route endpoints stay exact")
	check(a.point_at(150.0).is_equal_approx(b.point_at(94.0)), "common lane segment gives the same point")
	for sample in range(1, 168):
		check(a.point_at(sample).distance_to(a.point_at(sample - 1)) <= 1.01, "continuous path sample %d" % sample)

func test_store() -> void:
	var model := Model.new()
	model.start_mission(false, "G001")
	var store := Store.new()
	store.folder = "user://s5_battle_animation_store"
	check(store.lock_profile(), "first process locks its isolated profile")
	var peer_output: Array = []
	var peer_exit := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/s5_battle_animation_test.gd", "--", "--check-profile-lock"], peer_output, true)
	check(peer_exit == 0 and "second profile process blocked" in str(peer_output), "second process cannot lock the same profile")
	check(model.state.profile.coins == 6000 and store.save(model.state), "opening wallet and first save")
	var old := model.state.duplicate(true)
	model.add_coins(77)
	model.state.battle.food = 17
	check(store.save(model.state), "newer wallet and battle write as one snapshot")
	var obsolete := Thread.new()
	check(obsolete.start(store.save.bind(old)) == OK, "obsolete snapshot started asynchronously")
	check(not obsolete.wait_to_finish() and old.save_sequence == 1, "stale worker refuses to promote its sequence")
	var saved = store.load_state()
	check(saved.profile.coins == 6077 and saved.battle.food == 17 and saved.save_sequence == 2, "live wallet and battle survive an out-of-order write")
	var sequence: int = model.state.save_sequence
	check(DirAccess.make_dir_absolute(store.folder + "/save.tmp.json") == OK, "create isolated write failure fixture")
	model.state.battle.food = 24
	check(not store.save(model.state) and model.state.save_sequence == sequence, "failed write leaves in-memory disk sequence unchanged")
	check(store.load_state().battle.food == 17, "failed write preserves previous disk snapshot")
	DirAccess.remove_absolute(store.folder + "/save.tmp.json")
	var before_reset := model.state.duplicate(true)
	model.state = model.fresh()
	model.start_mission(false, "G001")
	check(model.state.save_sequence == sequence and store.save(model.state), "new live profile inherits last committed sequence")
	check(not store.save(before_reset) and store.load_state().profile.coins == 6000, "old profile cannot overwrite replacement")

func take(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(label + ".png")) == OK, "capture " + label)

func near_route(origin: Vector2) -> Dictionary:
	var result := {"lane":0, "distance":0.0}
	var best := INF
	for lane in range(app.model.map_data().paths.size()):
		for distance in range(0, int(app.model.path_length(lane)), 4):
			var point: Vector2 = app.model.enemy_position({"lane":lane, "distance":distance})
			if point.distance_squared_to(origin) < best:
				best = point.distance_squared_to(origin)
				result = {"lane":lane, "distance":distance}
	return result

func scan_frames(frames: SpriteFrames) -> Dictionary:
	var result := {}
	for clip in frames.get_animation_names():
		var bounds := []
		for index in range(frames.get_frame_count(clip)):
			var texture := frames.get_frame_texture(clip, index)
			var image := texture.get_image()
			if image == null or image.is_empty():
				bounds.append({})
				continue
			var alpha := image.get_used_rect()
			bounds.append({"canvas":[image.get_width(), image.get_height()],
				"alpha":[alpha.position.x, alpha.position.y, alpha.size.x, alpha.size.y],
				"foot_from_center":alpha.end.y - image.get_height() * .5})
		result[clip] = {"fps":frames.get_animation_speed(clip), "frames":bounds}
	return result

func test_view() -> void:
	var m = app.model
	var view = app.main_view
	view.battle_presented.connect(func(event):events.append(event))
	for id in m.campaign.levels:
		m.state.profile.cleared.append(id)
		m.unlock_clear(id)
	m.state.profile.unlocked.assign(GuardMotion.PROFILES.keys())
	for actor in GuardMotion.PROFILES:
		events.clear()
		app.close_modal()
		app.paused = false
		app.accumulator = 0.0
		check(m.start_mission(false, "G098"), "open complex map for " + actor)
		var battle: Dictionary = m.state.battle
		battle.food = 30
		view.rebuild()
		# This fixture inspects the authored landing clip after its assets are resident.
		app.art.life_frames(actor)
		var slot: int = battle.route.highground_pad if battle.route.highground_pad >= 0 else 0
		view.drop_actor(actor, slot)
		check(battle.guardians.size() == 1, "real placement " + actor)
		var guard: Dictionary = battle.guardians[0]
		var node = view.nodes[guard.id]
		check(node.guard_animation.state == &"spawn" and is_instance_valid(node.landing), actor + " enters through land clip")
		if not is_instance_valid(node.landing):
			continue
		asset_frames[actor] = {"battle":scan_frames(node.sprite.sprite_frames), "land":scan_frames(node.landing.sprite_frames).get("land", {})}
		await take(actor + "_landing")
		var nearby_pads := []
		for pad in range(battle.route.pads.size()):
			if pad != slot:
				nearby_pads.append(pad)
		nearby_pads.sort_custom(func(a, b):return m.pad_position(slot).distance_to(m.pad_position(a)) < m.pad_position(slot).distance_to(m.pad_position(b)))
		check(m.place("bigmouth" if actor != "bigmouth" else "healer", nearby_pads[0]), "fixture ally for " + actor)
		if actor == "bell":
			check(m.place("longneck", nearby_pads[1]), "Bell has two eligible allies")
		battle.guardians[1].hp = 2
		view.sync_actors()
		await create_timer(.72).timeout
		check(node.sprite.visible and not is_instance_valid(node.landing), actor + " bounded landing cleanup")
		check(absf(node.sprite.position.y + node.current_foot_offset * node.sprite.scale.y - node.ground_y) < .02, actor + " planted foot pivot")
		await take(actor + "_idle")
		var route := near_route(m.pad_position(slot))
		app.start_or_resume()
		check(battle.phase == "battle", "real wave for " + actor)
		for enemy in range(3):
			m.combat.spawn({"enemy":"slime", "lane":route.lane, "distance":maxf(0, route.distance - enemy * 12),
				"resolved_factor":3.0, "at_tick":0})
		view.sync_actors()
		for step in range(34):
			app.combat_step()
			view.sync_actors()
			if node.guard_animation.last_tick >= 0:
				break
		actions[actor] = node.guard_animation.clip
		check(node.guard_animation.last_tick >= 0, actor + " receives a combat-produced action")
		await take(actor + "_release")
		var age: float = node.guard_animation.age
		app.paused = true
		view.sync_actors()
		await process_frame
		await process_frame
		check(node.guard_animation.age == age, actor + " active animation freezes during explicit pause")
		await take(actor + "_paused")
		app.paused = false
		var id_count := {}
		for event in events:
			id_count[event.presentation_id] = true
		check(id_count.size() == events.size(), actor + " presentation dispatch IDs are unique")
		var captured_nodes: Array = view.nodes.values()
		view.rebuild()
		view.sync_actors()
		await process_frame
		check(view.nodes.size() == battle.guardians.size() + battle.enemies.size()
			and not is_instance_valid(captured_nodes[0]), actor + " rebuild disposes old actors and callbacks")
		if actor == "bigmouth":
			var recovered_view = view.nodes[guard.id]
			var original: SpriteFrames = recovered_view.sprite.sprite_frames
			recovered_view.sprite.sprite_frames = SpriteFrames.new()
			recovered_view.release_guard_action(&"attack", battle.wave, battle.tick + 1)
			recovered_view._process(1.0)
			recovered_view._process(1.0)
			check(recovered_view.guard_animation.state == &"idle", "empty frame resource still completes the action")
			recovered_view.sprite.sprite_frames = original
			battle.guardians[0].freeze_until = battle.tick + 100
			battle.guardians[0].hp = 0
			view.sync_actors()
			await create_timer(.36).timeout
			check(recovered_view.guard_animation.progress() == 1.0, "frozen unit can complete its death presentation")
			view.rebuild()
			view.sync_actors()
			view.sync_actors()
			check(not view.nodes[guard.id].visible, "a saved dead guardian never plays its death again")
			battle.guardians[0].hp = 2
			battle.guardians[0].erase("freeze_until")
			view.sync_actors()
			check(view.nodes[guard.id].guard_animation.state == &"idle", "legacy wave healing revives the existing presentation")
		if actor == "longneck":
			var current = view.nodes[guard.id]
			current.release_guard_action(&"attack", battle.wave, battle.tick + 1)
			m.state.mode = "garden"
			view.freeze_hidden_actors()
			var hidden_age: float = current.guard_animation.age
			await create_timer(.10).timeout
			check(current.guard_animation.age == hidden_age, "hidden main field keeps its visual action frozen")
			m.tick()
			m.state.mode = "main"
			view.sync_actors()
			check(current.guard_animation.state != &"attack_release", "returning after a background tick discards the stale release")
			m.state.settings.reduced_motion = true
			var ambient: float = view.ambient_clock
			await create_timer(.10).timeout
			check(view.ambient_clock == ambient, "reduced motion stops ambient drift")
			await take("reduced_motion")
			m.state.settings.reduced_motion = false
			await create_timer(.10).timeout
			check(view.ambient_clock > ambient, "normal motion resumes ambient drift")
			await take("normal_motion")
		if actor == "healer":
			var confirmed_heal := 0
			for event in events:
				if event.kind == "heal" and event.from == guard.id:
					confirmed_heal += int(event.amount)
			check(confirmed_heal > 0 and confirmed_heal == battle.report.heal, "healing feedback carries the settled number")

func test_result_parity() -> void:
	var m = app.model
	var view = app.main_view
	app.close_modal()
	app.paused = false
	check(m.start_mission(false, "G001"), "open parity fixture")
	m.state.battle.food = 40
	check(m.place("bigmouth", 0) and m.place("longneck", 1), "place deterministic parity formation")
	check(m.start_wave(), "start deterministic parity wave")
	var twin := Model.new()
	twin.state = m.state.duplicate(true)
	twin.state.settings.reduced_motion = true
	view.rebuild()
	view.sync_actors()
	for step in range(180):
		if m.state.battle.phase != "battle":
			break
		app.combat_step()
		view.sync_actors()
		twin.tick()
	check(m.state.battle == twin.state.battle and m.state.profile == twin.state.profile,
		"visible dispatch and reduced-motion silent simulation give identical battle and wallet state")

func record_speed(index: int) -> void:
	var m = app.model
	var view = app.main_view
	app.close_modal()
	app.paused = false
	m.start_mission(false, "G098")
	m.state.settings.main_speed_index = index
	m.state.battle.food = 100
	var roster := ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]
	for i in range(roster.size()):
		m.place(roster[i], i)
	view.rebuild()
	app.start_or_resume()
	var b: Dictionary = m.state.battle
	for lane in range(b.route.lanes.size()):
		var points: Array = b.route.lanes[lane]
		var distance := 0.0
		for segment in range(1, points.size() - 1):
			var here := Vector2(points[segment][0], points[segment][1])
			var before := Vector2(points[segment - 1][0], points[segment - 1][1])
			var after := Vector2(points[segment + 1][0], points[segment + 1][1])
			distance += before.distance_to(here)
			if absf((here - before).normalized().dot((after - here).normalized())) < .99:
				break
		for enemy in range(3):
			m.combat.spawn({"enemy":"slime", "lane":lane, "distance":maxf(0.0,distance-12.0-enemy*20.0), "resolved_factor":2.0})
	var name := "motion_%sx" % str(app.speed)
	var target := folder.path_join(name)
	DirAccess.make_dir_recursive_absolute(target)
	var images: Array[Image] = []
	var times: Array[float] = []
	app.set_process(true)
	var began := Time.get_ticks_usec()
	for i in range(32):
		await create_timer(.026).timeout
		await RenderingServer.frame_post_draw
		images.append(root.get_texture().get_image())
		times.append((Time.get_ticks_usec() - began) / 1000000.0)
	app.set_process(false)
	for i in range(images.size()):
		check(images[i].save_png(target.path_join("frame_%03d.png" % i)) == OK, "motion frame %s %d" % [name,i])
	motion_records[name] = {"ticks":b.tick, "timestamps":times}

func run() -> void:
	if "--check-profile-lock" in OS.get_cmdline_user_args():
		var peer := Store.new()
		peer.folder = "user://s5_battle_animation_store"
		var locked := peer.lock_profile()
		if not locked:
			print("second profile process blocked")
		quit(1 if locked else 0)
		return
	var path := OS.get_cmdline_user_args()[0]
	folder = path.get_base_dir()
	test_machine()
	test_geometry()
	test_store()
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://s5_battle_animation_view"
	root.add_child(app)
	for frame in range(10):
		await process_frame
	app.preview = true
	app.set_process(false)
	await test_view()
	test_result_parity()
	if "--capture-motion" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await record_speed(0)
		await record_speed(3)
	var file := FileAccess.open(path, FileAccess.WRITE)
	var result := {"assertions":assertions, "failures":failures, "actions":actions, "asset_frames":asset_frames,
		"motion_records":motion_records}
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	print(JSON.stringify({"assertions":assertions, "failures":failures, "actions":actions}))
	app.audio.stop_all()
	quit(0 if failures.is_empty() else 1)
