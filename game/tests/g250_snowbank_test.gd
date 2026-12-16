extends SceneTree

const AppScene = preload("res://scenes/garden_guard/app.tscn")
const Plate = preload("res://scripts/garden_guard/s7_boss_plate.gd")
const MechanismUI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var app
var output := ""
var checks := 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var _shots: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		print("FAIL ",label)

func enter(id: String) -> void:
	app.close_modal()
	app.new_mission(false,id)
	app.paused = true
	app.close_modal()
	app.clear_notice()
	app.dismiss_resource_floats()
	await process_frame
	await process_frame
	check(app.model.state.battle.level == id,id+" real level")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	output = args[0]
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await process_frame
	await process_frame
	app.model.state.settings.reduced_motion = false
	app.model.state.profile.cleared = app.model.campaign.ids().duplicate()
	if DisplayServer.get_name() == "headless":
		for n in range(201,251):
			var id := "G%03d"%n
			await enter(id)
			measure(id)
	else:
		await capture_levels()
	for id in ["G200","G251","G001"]:
		await enter(id)
		check(not is_instance_valid(app.main_view.snowbank),id+" non-snow scene clean")
		for p in app.main_view.decor_nodes:
			check(not p.has_meta("snow_holiday_prop"),id+" no leaked Christmas art")
	app.audio.stop_all()
	check(app.flush_save(),"isolated flush")
	var file := FileAccess.open(output,FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"levels":rows,"screenshots":_shots},"  "))
	file.close()
	print("SNOW VALLEY ",checks," failures ",failures)
	quit(int(not failures.is_empty()))

func measure(id: String) -> void:
	var view = app.main_view
	var bank = view.snowbank
	check(is_instance_valid(bank),id+" holiday installed")
	if not is_instance_valid(bank):
		return
	check(bank.last_status == "ok" and bank.animals.size() >= 3 and bank.animals.size() <= 5,id+" 3–5 squirrels")
	var firs := 0
	var pines := 0
	for tree in bank.placed:
		var role := str(tree.get_meta("snow_holiday_tree",""))
		firs += int(role == bank.FIR)
		pines += int(role == bank.PINE)
		check(bank._clear_of_play(bank._rect(tree)),id+" holiday prop independent of board interactions " + str(role))
		check(bank.clear_of_landforms(bank._rect(tree)),id+" trees clear of original vista landforms")
	check(firs >= (4 if id == "G250" else 2) and pines >= 1,id+" festive spruce and snowy pine")
	var links := 0
	for i in bank.targets.size():
		var target: Sprite2D = bank.targets[i]
		var cover: float = bank.coverage[i]
		check(cover >= 0.985 and bank.get_index() < target.get_index(),id+" real alpha cover and depth")
		for j in bank.paths[i]:
			links += 1
			check(bank.route_clear(bank.anchors[i],bank.anchors[j]),id+" trajectory clears play "+str(i)+"→"+str(j))
	if id == "G250":
		check(bank._find_alias("s74_snow_sprite_012") != null and bank._find_alias("s74_snow_sprite_013") == null,id+" one pavilion remains between lanes")
		check(bank.is_postcard,id+" preserved sample artwork")
	var worst := 0
	var before := JSON.stringify(app.model.state.battle)
	view.scenery_feedback.clear()
	for frame in range(1200):
		var previous: int = bank.bounces
		view.scenery_feedback.advance(1.0/30.0)
		bank.advance(1.0/30.0,true,false,false)
		worst = maxi(worst,bank.active)
		if bank.bounces > previous:
			check(bank.bounces == previous+1,id+" applied one bounce for one landing")
			for animal in bank.animals:
				if animal.destination < 0 and animal.here == bank.last_arrival and animal.rest > 1.59:
					check(not animal.sprite.visible,id+" shelter arrives hidden")
	for animal in bank.animals:
		check(animal.landings > 0,id+" all installed squirrels actually run")
	var landed := 0
	for n in bank.arrivals:
		landed += n
	check(bank.bounces == landed and landed >= bank.animals.size(),id+" actual landings and rebounds match")
	check(worst <= (1 if bank._escort or bank._board.lanes >= 3 else 2),id+" staggered under visual load")
	for animal in bank.animals:
		if animal.destination >= 0:
			check(absf(animal.duration-0.366*animal._hops)<0.0001,id+" approved half speed")
	# Reduced motion never leaves a visible squirrel or queues a new landing.
	var bounced: int = bank.bounces
	for n in 200:
		bank.advance(0.05,true,true,false)
	for animal in bank.animals:
		check(not animal.sprite.visible,id+" reduced keeps grove static")
	check(bank.bounces == bounced and before == JSON.stringify(app.model.state.battle),id+" no frozen or cosmetic simulation alters battle")
	var row := {"level":id,"trees":[firs,pines],"squirrels":bank.animals.size(),"perches":bank.targets.size(),
		"links":links,"landings":landed,"peak_moving":worst,"escort":bank._escort,"lanes":bank._board.lanes,
		"near":bank.near_departures,"long":bank.long_departures,"build_ms":bank.build_ms}
	rows.append(row)
	print(JSON.stringify(row))

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	check(pic.save_png(output.get_base_dir().path_join(name+".png")) == OK,name+" screenshot")
	_shots.append(name+".png")

func sample_ambient_motion() -> void:
	var start := Time.get_ticks_msec()
	var previous := -100
	var samples: Array[Image] = []
	var stamps: Array[int] = []
	var bank = app.main_view.snowbank
	while Time.get_ticks_msec() - start < 10000 and samples.size() < 250:
		await RenderingServer.frame_post_draw
		var t := Time.get_ticks_msec() - start
		if t - previous < 42:
			continue
		previous = t
		var frame := root.get_texture().get_image()
		var board_rect := Rect2i(Vector2i(frame.get_width()*0.009,frame.get_height()*0.125),Vector2i(frame.get_width()*0.75,frame.get_height()*0.75))
		var crop := frame.get_region(board_rect)
		crop.resize(960,540,Image.INTERPOLATE_BILINEAR)
		samples.append(crop)
		stamps.append(t)
	var directory := output.get_base_dir().path_join("motion")
	DirAccess.make_dir_absolute(directory)
	for i in samples.size():
		check(samples[i].save_jpg(directory.path_join("frame%04d.jpg"%i),0.91)==OK,"live motion frame")
	var stamp_file := FileAccess.open(directory.path_join("timestamps.json"),FileAccess.WRITE)
	stamp_file.store_string(JSON.stringify(stamps))
	stamp_file.close()
	var observed := []
	for animal in bank.animals:
		observed.append(animal.landings)
		check(animal.landings >= 1,"G250 each squirrel moved in real preparation")
	print("G250 native squirrel landings ",observed)

func capture_levels() -> void:
	for id in ["G208","G225","G250"]:
		await enter(id)
		var view = app.main_view
		var bank = view.snowbank
		if not is_instance_valid(bank) or bank.animals.is_empty():
			check(false,id+" visible holiday system")
			continue
		print(id," holiday plan ",bank.animals.size()," squirrels / ",bank.targets.size()," shelters / ",bank.build_ms," ms")
		check(bank.animals.size() >= 3 and bank.animals.size() <= 5,id+" visible squirrel count")
		check(bank._obstacles.any(func(items): return not items.is_empty()),id+" clearance grid populated")
		if id == "G250":
			app.atmosphere_weather._active_tier = 2
			view.sync_scene()
			check(view.atmosphere_snow_tier == 2,"G250 heavy snowfall")
		await shot(id+"-prep")
		if id == "G225":
			var m: RefCounted = app.model
			var b: Dictionary = m.state.battle
			check(b.mechanics.has("escort"),"G225 real escort")
			check(m.place("bigmouth",0),"G225 legal guard")
			check(m.start_wave(),"G225 escort battle starts")
			for i in range(75):
				m.tick()
			app.clear_notice()
			app.dismiss_resource_floats()
			check(b.phase == "battle" and b.goal.cart.spawned,"G225 actual escort live")
			view.escort_cart.update_cart(0.0,false)
			await process_frame
			await process_frame
			await shot("G225-escort")
		elif id == "G250":
			await sample_ambient_motion()
			var m: RefCounted = app.model
			var b: Dictionary = m.state.battle
			var appearance := MechanismUI.boss_appearance(m.level())
			check(not appearance.is_empty(),"G250 real boss appearance")
			if not appearance.is_empty():
				b.wave = appearance.wave-1
				b.food = 80
				check(m.place("bigmouth",b.route.pads.size()-1),"G250 legal guard")
				var queue: Array = m.wave_queue()
				var boss: Array = queue.filter(func(row): return row.get("boss",false))
				check(not boss.is_empty() and m.start_wave(),"G250 official boss wave starts")
				if not boss.is_empty():
					b.spawn_cursor = queue.size()
					m.combat.spawn(boss[0])
					var e: Dictionary = b.enemies.back()
					e.distance = 63.0
					while b.phase=="battle" and e.boss.warning_until < b.tick and b.tick < 200:
						m.tick()
					check(e.boss.warning_until >= b.tick and not Plate.telegraph(b,e).is_empty(),"G250 genuine charge telegraph")
					app.clear_notice()
					app.dismiss_resource_floats()
					await process_frame
					await process_frame
					await shot("G250-heavy-snow-charge")
