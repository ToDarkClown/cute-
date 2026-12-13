extends SceneTree

const AppScene := preload("res://scenes/garden_guard/app.tscn")
const Growth := preload("res://scripts/garden_guard/s7_growth_profiles.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var headless := DisplayServer.get_name() == "headless"
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args or (headless and not "--trace" in args):
		quit(2)
		return
	if headless:
		Engine.max_fps = 60
	var app = AppScene.instantiate()
	root.add_child(app)
	for j in 12:
		await process_frame
	app.preview = true # Cycling speed must not commit the synthetic wave to storage.
	Growth.install(app.model,"C",299)
	app.model.state.profile.cleared = app.model.campaign.ids().duplicate()
	var pace := 2.0 if "--double" in args else 1.0
	var level := "G067" if "--bend" in args else "G008"
	app.paused = true
	app.close_modal()
	app.new_mission(false,level)
	app.close_modal()
	app.clear_notice()
	app.dismiss_resource_floats()
	if "--dusk" in args:
		app.model.cosmetic_shop.install(app.model.state.profile)
		app.model.state.profile.cosmetics.equipped["wind_hare"] = {"skin":"wind_hare_twilight"}
	var model = app.model
	var b: Dictionary = model.state.battle
	if not model.place("bigmouth",0) or not model.start_wave():
		quit(3)
		return
	b.spawn_cursor = model.wave_queue().size()
	if "--bend" in args:
		b.guardians.clear() # Leave the isolated test route unobstructed.
		print("HARE_ROUTE ", model.map_data().paths[0])
	model.combat.spawn({"enemy":"wind_hare","lane":0,"distance":(255.0 if "--bend" in args else 220.0)})
	var eid = b.enemies.back().id
	for i in 4:
		if is_equal_approx(app.speed, pace):
			break
		app.cycle_speed()
	app.paused = false
	app.focused = true
	var folder := OS.get_environment("S74_ATMO_EVIDENCE")
	var rows := PackedStringArray(["seconds,tick,phase,frame,x,y,ground_x,ground_y,air,pose,sprite_x,sprite_y,scale_x,scale_y,flip,fps"])
	var start := Time.get_ticks_msec()
	var prior := -1
	var stamp := 0
	var wraps := 0
	var frames_seen := {}
	var expected := "wind_hare_twilight_move.png" if "--dusk" in args else "wind_hare_move.png"
	var last_phase := 0.0
	var lo_y := INF
	var hi_y := -INF
	for j in 170:
		if headless:
			await process_frame
			# Headless windows do not schedule a viewport refresh. Drive the
			# same production actor sync explicitly for the render trace.
			app.main_view.sync_actors()
		else:
			await RenderingServer.frame_post_draw
		var view = app.main_view.nodes.get(eid)
		if not is_instance_valid(view):
			continue
		var elapsed := Time.get_ticks_msec() - start
		var wp: Vector2 = view.get_global_transform_with_canvas().origin
		if view.current_pose == "move":
			if frames_seen.is_empty():
				var cell := view.sprite.sprite_frames.get_frame_texture(&"move",0) as AtlasTexture
				print("HARE_MOVE_ATLAS ",cell.atlas.resource_path)
				if not cell.atlas.resource_path.ends_with(expected):
					quit(5)
					return
			frames_seen[view.sprite.frame] = true
			wraps += int(last_phase - view.hare_travel > 15)
			last_phase = view.hare_travel
			lo_y = minf(lo_y, wp.y)
			hi_y = maxf(hi_y, wp.y)
		var g: Vector2 = view.get_global_transform_with_canvas() * view.hare_ground_shift
		var sprite_point: Vector2 = view.sprite.get_global_transform_with_canvas().origin
		var sprite_scale: Vector2 = view.sprite.global_scale
		rows.append("%.3f,%d,%.4f,%d,%.3f,%.3f,%.3f,%.3f,%.4f,%s,%.3f,%.3f,%.4f,%.4f,%d,%.1f" % [elapsed/1000.0,b.tick,view.hare_travel,view.sprite.frame,wp.x,wp.y,g.x,g.y,view.hare_air,view.current_pose,sprite_point.x,sprite_point.y,sprite_scale.x,sprite_scale.y,int(view.sprite.flip_h),Engine.get_frames_per_second()])
		if not headless and elapsed - prior >= 36 and stamp < 60 and view.current_pose == "move":
			var screen := root.get_texture().get_image()
			if screen != null:
				var pixel_scale := Vector2(screen.get_size()) / root.get_visible_rect().size
				var center := Vector2i(g * pixel_scale)
				if stamp == 0:
					print("HARE_VIEWPORT ", screen.get_size(), " vs ", root.get_visible_rect().size, " at ", center)
				var rect := Rect2i(center - Vector2i(83,90), Vector2i(166,118))
				var pic := screen.get_region(rect)
				pic.save_png(folder.path_join("hare_%03d.png" % stamp))
				stamp += 1
				prior = elapsed
		if elapsed > 2300:
			break
	var output := FileAccess.open(folder.path_join("stride.csv"),FileAccess.WRITE)
	output.store_string("\n".join(rows))
	print("HARE_CONTEXT ",b.phase," pause=",app.paused," focus=",app.focused)
	print("HARE_LIVE_CAPTURE ",stamp," samples ",rows.size()," frames, tick ",b.tick," level ",level," speed ",app.speed)
	print("HARE_LIVE_VERIFIED distinct_poses=", frames_seen.size(), " cycles=", wraps, " route_y_span=", snappedf(hi_y-lo_y,0.01))
	quit(0 if (headless or stamp >= 12) and rows.size() >= 40 and frames_seen.size() >= 10 and wraps >= 2 and (not "--bend" in args or hi_y-lo_y >= 15.0) and is_equal_approx(app.speed, pace) else 4)
