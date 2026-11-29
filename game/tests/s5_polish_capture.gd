extends SceneTree
## Visible evidence capture for the fifth-phase battle polish. Every frame here
## is the real renderer: guards, mist, projectiles and the granary are driven
## through the shipped views, and the manifest records what was forced.

var app: Node
var folder := ""
var manifest := {"frames": [], "notes": []}
var failures: Array[String] = []
const ROSTER := ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 3) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String, group: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null:
		failures.append("capture " + label)
		return
	image.save_png(folder.path_join(label + ".png"))
	manifest.frames.append({"file": label + ".png", "group": group})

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
	var placed: Array[String] = []
	for index in range(mini(roster.size(), capacity)):
		if m.place(roster[index], index):
			placed.append(roster[index])
	manifest.notes.append("%s: placed %s" % [id, str(placed)])
	app.main_view.sync_actors()
	app.main_view.refresh()

func guard_view(actor: String) -> Node:
	for guard in app.model.state.battle.guardians:
		if guard.actor == actor:
			return app.main_view.nodes.get(guard.id)
	return null

func run() -> void:
	var report := OS.get_cmdline_user_args()[0]
	folder = report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1600, 900)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://polish_capture"
	root.add_child(app)
	await frames(10)
	app.close_modal()
	app.preview = true
	for id in app.model.campaign.levels:
		if id not in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(id)
			app.model.unlock_clear(id)
	app.model.state.profile.unlocked.assign(ROSTER)

	# 1. Eight guardians standing and breathing.
	await open_level("G098", ROSTER)
	app.main_view.ambient_clock = 1.7
	await frames(8)
	await shoot("01_g001_eight_guardians", "idle")

	# 2. Attack strips driven through the shipped state machine, one beat per frame.
	for actor in ["bigmouth", "longneck", "mushroom", "bell", "deepseek", "claude"]:
		var view = guard_view(actor)
		if view == null:
			failures.append("no view for " + actor)
			continue
		view.guard_animation.enter(&"idle", &"idle", 0.0)
		await frames(2)
		var action := StringName("attack")
		view.release_guard_action(action, app.model.state.battle.wave, app.model.state.battle.tick)
		for step in range(6):
			await shoot("02_%s_attack_%02d" % [actor, step], "attack_" + actor)
			view.guard_animation.advance(.055, 1.0, true, false)
			view.render_guard()
			await frames(1)

	# 3. Healer casting and the real heal feedback on a second guardian.
	var healer = guard_view("healer")
	if healer != null:
		healer.release_guard_action(&"heal", app.model.state.battle.wave, app.model.state.battle.tick)
		await shoot("03_healer_cast_00", "heal")
		app.main_view.present({"kind": "heal", "from": healer.actor == "healer" and 0 or 0, "to": 1, "amount": 2,
			"position": [app.model.pad_position(1).x, app.model.pad_position(1).y]})
		await frames(4)
		await shoot("03_healer_cast_01", "heal")

	# 4. Fog: the quiet field first, then the thick-mist pulse.
	var fog = guard_view("fog")
	if fog != null:
		await frames(14)
		await shoot("04_fog_field", "fog")
		app.main_view.start_mist_burst(app.model.pad_position(3))
		app.main_view.present({"kind": "s5_skill", "from": 4, "skill": "thick_mist",
			"position": [app.model.pad_position(3).x, app.model.pad_position(3).y]})
		await frames(6)
		await shoot("04_fog_thick_mist", "fog")
		app.model.state.settings.reduced_motion = true
		app.main_view.mist_signature = ""
		await frames(6)
		await shoot("04_fog_reduced_motion", "fog")
		app.model.state.settings.reduced_motion = false
		app.main_view.mist_signature = ""

	# 5. Projectiles and per-guard impacts, launched through the battle effect layer.
	var shots := [["leaf", 2], ["water", 6], ["paper", 7], ["spore", 4], ["mend", 1]]
	for entry in shots:
		var view = guard_view(ROSTER[entry[1]])
		if view == null:
			continue
		var from: Vector2 = view.position + Vector2(0, -27)
		var to := from + Vector2(150, -18)
		app.main_view.battle_fx.launch(String(entry[0]), from, to, .42)
		await frames(2)
		await shoot("05_shot_%s" % entry[0], "shot")
		app.main_view.battle_fx.shots.clear()
		app.main_view.battle_fx.cast(String({"leaf": "leaf_hit", "water": "splash", "paper": "seal_hit",
			"spore": "spore", "mend": "mend"}[entry[0]]), to, 20.0, [], .42)
		await frames(2)
		await shoot("05_impact_%s" % entry[0], "impact")
		app.main_view.battle_fx.bursts.clear()

	# 6. Granary damage ladder, leak dust and the victory dressing.
	var battle: Dictionary = app.model.state.battle
	for hp in [10, 7, 4, 2]:
		battle.hp = hp
		app.main_view.refresh()
		await frames(3)
		await shoot("06_granary_hp_%02d" % hp, "granary")
	app.main_view.present({"kind": "leak", "lane": 0, "amount": 2, "absorbed": 0,
		"position": [app.model.enemy_position({"lane": 0, "distance": app.model.path_length(0)}).x,
			app.model.enemy_position({"lane": 0, "distance": app.model.path_length(0)}).y]})
	await frames(2)
	await shoot("06_granary_leak", "granary")
	battle.phase = "victory"
	await frames(24)
	await shoot("06_granary_victory", "granary")
	battle.phase = "prep"
	app.main_view.refresh()
	await frames(4)

	# 7. Themes and the dense multi-lane map.
	for id in ["G050", "G066", "G098"]:
		await open_level(id, ROSTER)
		app.main_view.ambient_clock = 0.9
		await frames(8)
		await shoot("07_%s_prep" % id, "theme")

	# 8. Real battle hits: capture as soon as the battle layer reports live
	#    projectiles or impact bursts, so the evidence comes from model events.
	await open_level("G098", ROSTER)
	app.model.state.settings.main_speed_index = 1
	app.paused = false
	app.accumulator = 0.0
	app.start_or_resume()
	app.paused = false
	var live := 0
	for attempt in range(900):
		await process_frame
		if app.main_view.battle_fx.shots.size() > 0 or app.main_view.battle_fx.bursts.size() > 0:
			live += 1
			if live <= 10:
				await shoot("10_live_%02d" % live, "live")
		if live >= 10:
			break
	manifest.notes.append("live combat frames captured: %d" % live)
	app.paused = true

	# 9. Real battle at 1x and 3x for motion review.
	for speed_index in [0, 3]:
		await open_level("G098", ROSTER)
		app.model.state.settings.main_speed_index = speed_index
		app.paused = false
		app.accumulator = 0.0
		app.start_or_resume()
		app.paused = false
		await frames(30)
		var tag := "1x" if speed_index == 0 else "3x"
		for step in range(24):
			await shoot("08_battle_%s_%02d" % [tag, step], "motion_" + tag)
			await frames(2)
		app.paused = true

	# 10. Paused, then reduced motion, on the same field.
	await open_level("G001", ROSTER)
	app.model.state.settings.reduced_motion = true
	app.main_view.refresh()
	await frames(8)
	await shoot("09_reduced_motion", "accessibility")
	app.model.state.settings.reduced_motion = false
	app.paused = true
	await frames(6)
	await shoot("09_paused", "accessibility")

	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"failures": failures, "viewport": str(root.size),
		"renderer": RenderingServer.get_current_rendering_method(),
		"frames": manifest.frames.size(), "manifest": manifest}, "\t"))
	output.close()
	quit(0 if failures.is_empty() else 1)
