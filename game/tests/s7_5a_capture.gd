extends "res://tests/s7_4a_battle_capture.gd"

const Clock = preload("res://scripts/garden_guard/battle_clock.gd")
const Ram = preload("res://scripts/garden_guard/s7_5a_frost_ram.gd")
var traces := {}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args:
		quit(2)
		return
	evidence_dir = args[0].get_base_dir()
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(16)
	setup_profile_c()
	await set_window_extent(Vector2i(1280,720))
	app.set_process(false)
	for scenario in ["wave", "full", "free", "ordinary", "fast", "reduced", "bend", "control"]:
		await exercise(scenario)
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"traces":traces}, "\t"))
	file.close()
	app.audio.stop_all()
	quit(int(not failures.is_empty()))

func exercise(key: String) -> void:
	await set_accessibility(false, key == "reduced")
	var level := "G200" if key == "control" else "G250"
	# Fresh weather session with a reproducible natural heavy draw.
	var rng := RandomNumberGenerator.new()
	for n in range(100):
		rng.seed = n
		if rng.randi_range(0,2) == 2:
			app.atmosphere_weather._last_by_level.clear()
			app.atmosphere_weather._rng.seed = n
			break
	var b := await enter_official(level, key)
	if level == "G250":
		check(app.main_view.atmosphere_snow_tier == 2,key+" heavy snow")
	var m = app.model
	var appearance := MechanismUI.boss_appearance(m.level())
	b.wave = appearance.wave - 1
	b.food = 80
	var slots := {1:"longneck" if key == "ordinary" else "bigmouth"}
	if key == "wave":
		slots = {1:"bigmouth",3:"healer",4:"longneck",5:"mushroom",6:"deepseek",7:"claude"}
	for pad in slots:
		check(m.place(slots[pad],pad),key+" placement")
	app.start_or_resume()
	app.speed = 3.0 if key == "fast" else 1.0
	app.paused = false
	app.clear_notice()
	var guard: Dictionary = b.guardians[0]
	if key != "wave":
		var queue: Array = m.wave_queue()
		b.spawn_cursor = queue.size()
		var spawn: Dictionary = queue.filter(func(s):return s.get("boss",false))[0]
		if key in ["full","fast","reduced"]:
			m.combat.spawn({"enemy":"shell_slime","lane":spawn.lane,"distance":224.0,"elite":true})
			m.combat.block_enemies()
		m.combat.spawn(spawn)
		if key == "bend":
			b.enemies.back().distance = 470.0
	var trace := []
	var prediction := PackedVector2Array()
	var clock := Clock.new()
	var frame := 0
	while b.phase == "battle" and b.tick < (220 if key == "wave" else 174):
		clock.advance(.05,app.speed,func():
			var e := MechanismUI.lived_boss(b)
			if b.tick == 17 and key not in ["wave","control"]:
				e.hp = floori(e.max_hp * MechanismUI.Mechanics.boss_spec(b.mechanics.boss).threshold / 100.0)
			m.tick()
			e = MechanismUI.lived_boss(b)
			if not e.is_empty():
				trace.append([b.tick,e.distance,e.target,e.boss.phase,e.boss.warning_until,e.boss.active_until,guard.hp,b.enemies[0].target,e.hp])
			return b.phase == "battle")
		if frame == 0 or b.tick % 20 == 0:
			sync_view_now()
		else:
			app.present_events()
			app.main_view.sync_actors()
			app.main_view.mechanism_cues.queue_redraw()
		if b.tick == 120 and key not in ["wave","control"]:
			check(Ram.passing_full_guard(m,b,MechanismUI.lived_boss(b)) == (key in ["full","fast","reduced"]),key+" full cue")
		if b.tick == 60:
			var enemy := MechanismUI.lived_boss(b)
			if not enemy.is_empty():
				var actor = app.main_view.nodes[enemy.id]
				check((actor is Ram) == (level == "G250"),key+" actor isolation")
				if level == "G250":
					var snapshot := enemy.duplicate(true)
					prediction = Ram.forecast(m,b,enemy)
					check(snapshot == enemy,key+" forecast read-only")
					check(not prediction.is_empty(),key+" warning")
		if DisplayServer.get_name() != "headless":
			await process_frame
			await RenderingServer.frame_post_draw
			var movie := key in ["full","free","fast","reduced"]
			if movie or b.tick in [8,25,60,90,105,120,140,160] or (key == "wave" and b.tick % 40 == 0):
				var img := root.get_texture().get_image()
				if movie:
					check(img.save_jpg(evidence_dir.path_join("%s_%03d.jpg" % [key,frame]),.96)==OK,"frame")
				if b.tick in [8,25,60,90,105,120,140,160] or (key == "wave" and b.tick % 40 == 0):
					check(img.save_png(evidence_dir.path_join("%s_%03d.png" % [key,b.tick]))==OK,"shot")
		frame += 1
	traces[key] = {"ticks":trace,"events":b.report.mechanics.duplicate(true)}
	var kinds: Array = b.report.mechanics.map(func(row):return row.kind)
	if key not in ["wave","control"]:
		var cast: Dictionary = b.report.mechanics.filter(func(row):return row.kind=="boss_cast")[0]
		check(cast.phase == 2 and cast.tick == 94,key+" locked cast")
		var end_tick: int = 111 if key == "free" else trace[cast.tick][5]
		check(prediction.size() == end_tick-cast.tick+1,key+" forecast length")
		for i in prediction.size():
			var actual: Vector2 = m.enemy_position({"lane":appearance.lane,"distance":trace[cast.tick-1+i][1]})
			check(prediction[i].distance_to(actual) < .01,key+" path tick "+str(i))
	check("boss_cast" in kinds, key + " cast")
	if key == "free":
		check("boss_frost_hit" in kinds and trace[110][2] == guard.id, "intercept and frost")
	if key in ["full","fast","reduced","ordinary"]:
		check(not "boss_intercepted" in kinds and trace[153][2] == -1, "pass")
		if key != "ordinary":
			check(trace[153][7] == guard.id,"occupied")
	if key in ["fast","reduced"]:
		for i in trace.size():
			var base: Array = traces.full.ticks[i]
			check(trace[i].slice(0,6) == base.slice(0,6) and trace[i].slice(7) == base.slice(7),key+" boss tick parity")
		check(trace.back()[6] == traces.full.ticks.back()[6],key+" guard final HP")
	print(key," ",b.report.mechanics," ",trace.slice(0,150).filter(func(t):return t[0]%30==0))
