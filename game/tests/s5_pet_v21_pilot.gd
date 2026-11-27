extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var app: Node = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://pet_v21_pilot"
	root.add_child(app)
	app.model.state.profile.unlocked.append("claude")
	app.model.camp_goals.select_actor("claude")
	app.switch_mode("pet")
	var view: Control = app.desktop_view
	var pet: Node2D = view.pet_life
	var out: String = OS.get_cmdline_user_args()[0]
	var start := Time.get_ticks_msec()
	var found := {}
	var failures := []
	while Time.get_ticks_msec() - start < 12_000:
		await process_frame
		var body: AnimatedSprite2D = view.sprite
		found["%s/%d" % [body.animation, body.frame]] = true
		if body.animation != &"idle" or body.frame not in [1, 2] or pet.foot() != pet.anchor:
			failures.append("unclean or moving baseline")
			break
	if not found.has("idle/1") or not found.has("idle/2"):
		failures.append("baseline or blink missing")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		app.companion_window.get_texture().get_image().save_png(out.get_base_dir().path_join("pet_v21_pilot.png"))
	pet.target = 30.0
	pet.enter("walk", 5.0)
	for i in range(70):
		pet.advance(.016, false, false)
	if pet.offset < 8.0 or view.sprite.animation != &"walk":
		failures.append("walk unavailable")
	pet.stroked()
	if pet.speed != 0 or pet.autonomous_kind != "":
		failures.append("walk not interrupted by stroke")
	pet.released()
	for i in range(40):
		pet.advance(.016, false, false)
	if pet.motion.falling or pet.motion.lift > .1:
		failures.append("landing did not settle")
	var report := FileAccess.open(out, FileAccess.WRITE)
	report.store_string(JSON.stringify({"failures": failures, "idle_frames": found.keys(), "seconds":pet.activity_snapshot()}))
	report.close()
	print(failures)
	quit(0 if failures.is_empty() else 1)
