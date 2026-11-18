extends SceneTree

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")
var app: Node
var assertions := 0
var failures := []
var scores := {}

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error(message)

func frames() -> void:
	await process_frame
	await process_frame
	await process_frame

func mouse_button(window: Window, point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	window.push_input(event, true)

func click(window: Window, point: Vector2) -> void:
	mouse_button(window, point, true)
	mouse_button(window, point, false)
	await frames()

func check_header_drag(description: String, point: Vector2) -> void:
	var window: Window = app.companion_window
	mouse_button(window, point, true)
	check(is_instance_valid(app.window_drag_handle), description + " starts window drag at " + str(point))
	mouse_button(window, point, false)
	check(app.window_drag_handle == null, description + " releases window drag")

func check_header_edges(description: String) -> void:
	var width: int = app.companion_window.content_scale_size.x
	check_header_drag(description, Vector2(2, 24))
	check_header_drag(description, Vector2(width - 2, 24))

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	app.current_window().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir() + "/s5_arcade_" + name + ".png")

func events(a: Dictionary, kind: String) -> Array:
	return a.events.filter(func(event): return event.kind == kind)

func aiming(kind: String) -> Dictionary:
	var a := Rules.new_game(kind, 12345, false)
	Rules.tick(a, 2)
	for attempt in range(16):
		if a.ended or a.score >= Arcade.GOALS[kind][1]:
			break
		if a.stage_wait > 0:
			Rules.tick(a, 2)
		var points := []
		if kind == "play_bubble":
			for b in a.grid:
				points.append(Rules.bubble_position(b))
		else:
			for i in range(a.chain.size()):
				points.append(Rules.path_point(a.progress - i * 30))
		var best := {}
		for swap in [false, true]:
			for point in points:
				var trial := a.duplicate(true)
				if swap:
					Rules.input(trial, point, false, true)
				if not Rules.input(trial, point, true):
					continue
				Rules.tick(trial, 1.1)
				if best.is_empty() or (not trial.ended and trial.score > best.score):
					best = trial
		if best.is_empty():
			break
		a = best
	check(a.score >= Arcade.GOALS[kind][0], kind + " reaches goal from shots: " + str(a.score))
	check(Rules.valid(a), kind + " live trajectory remains valid")
	return a

func simulate(a: Dictionary) -> void:
	Rules.tick(a, 2)
	for i in range(7800):
		if a.ended:
			break
		var p := Vector2(240, 300)
		match a.kind:
			"play_pea":
				var candidates: Array = a.seeds.filter(func(seed): return seed.y < 317)
				candidates.sort_custom(func(left,right): return left.y > right.y)
				if not candidates.is_empty():
					var seed: Dictionary = candidates[0]
					p.x = seed.x
					Rules.input(a,p,seed.kind < 2 and seed.kind != a.color)
			"play_ball":
				Rules.input(a, Vector2(a.ball[0] + 10 * sin(i * .11), 300))
				if a.await_launch:
					Rules.launch(a)
			"play_pinball":
				if a.await_launch:
					Rules.launch(a)
				else:
					Rules.input(a,p,true)
		Rules.tick(a, 1.0 / 60)
		if i % 180 == 0 and not Rules.valid(a):
			check(false, a.kind + " invalid after play " + str(i))
			break
	check(a.score >= Arcade.GOALS[a.kind][0], a.kind + " reaches goal through physics: " + str(a.score))

func guards() -> void:
	var m = app.model
	m.start_mission(false, "G001")
	m.farm(0)
	var b: Dictionary = m.state.battle
	b.food = 20
	check(m.place("bigmouth", 0) and m.place("healer", 1), "two guards available")
	app.main_view.rebuild()
	await frames()
	var start_food: int = b.food
	var first: Dictionary = b.guardians[0].duplicate(true)
	var second: Dictionary = b.guardians[1].duplicate(true)
	var origin: Vector2 = app.main_view.board.position
	await click(root, origin + m.pad_position(0))
	await click(root, origin + m.pad_position(1))
	check(app.main_view.selected_guard_id == second.id and not app.modal_open, "second guard is selected without modal")
	check(b.guardians == [first, second] and b.food == start_food, "selection never swaps guards or changes food")
	await click(root, origin + m.pad_position(2))
	check(b.guardians == [first, second] and b.food == start_food, "empty pad does not move or duplicate selected guard")
	await click(root, origin + m.pad_position(1))
	app.main_view.recall_selected()
	check(b.guardians.size() == 1 and b.food == start_food + m.definition("healer").cost, "explicit recall gives full refund")
	app.main_view.selected = "healer"
	await click(root, origin + m.pad_position(2))
	check(b.guardians.size() == 2 and b.guardians[1].pad == 2 and b.food == start_food, "explicit recruiting places new guard on chosen pad")

func inject_seed(a: Dictionary, color: int, x: float = 240, y: float = 292) -> void:
	a.seeds.append({"id":Rules.id(a),"kind":color,"x":x,"y":y,"vx":0.0})
	Rules.tick(a, 1.0 / 120)

func check_seed_rules() -> void:
	var a := Rules.new_game("play_pea", 79, false)
	a.ready_for=0.0
	inject_seed(a, 0)
	check(a.score == -1 and Rules.valid(a), "wrong color deducts one from zero and can be saved")
	Rules.input(a, Vector2(240, 300), true)
	inject_seed(a, 0)
	check(a.score == 0 and a.streak == 1, "swapping to the matching color scores one")
	inject_seed(a, 0, 50, 334.99)
	check(a.score == 0 and a.streak == 0, "misses only break the streak")
	for i in range(5):
		inject_seed(a, 0)
	check(a.score == 5 and is_equal_approx(a.frenzy_for, 5.0), "five matches start five full frenzy seconds")
	inject_seed(a, 1)
	check(a.score == 7, "frenzy accepts the opposite color for two points")
	Rules.tick(a, 1.0)
	check(a.seeds.size() >= 7 and a.seeds.all(func(seed): return seed.kind == 2) and Rules.valid(a), "frenzy spawns a rush of rainbow seeds in a valid round")
	Rules.tick(a, 3.995)
	check(a.frenzy_for == 0.0 and a.seeds.all(func(seed): return seed.kind != 2), "rainbow seeds clear as frenzy expires")
	var late := Rules.new_game("play_pea", 79, false)
	late.ready_for=0.0
	late.elapsed=119.8
	for i in range(5):
		inject_seed(late, 1)
	check(is_equal_approx(late.duration-late.elapsed, 5.0) and Rules.valid(late), "last-second streak receives the full frenzy")

func run() -> void:
	check_seed_rules()
	for x in [174.0, 306.0]:
		var table := Rules.new_game("play_pinball", 982, false)
		table.ready_for = 0.0
		table.await_launch = false
		table.ball = [x, 311.0]
		table.velocity = [0.0, 250.0]
		Rules.input(table, Vector2(x, 310.0), true)
		Rules.tick(table, 1.0 / 120)
		check(table.velocity[1] < -550.0 and events(table, "flipper").size() == 1, "strong upward strike at x=" + str(x))
		Rules.tick(table, 1.0 / 120)
		check(table.velocity[1] < -550.0 and Rules.valid(table), "boosted ball keeps its speed and passes save validation at x=" + str(x))
	var m := Model.new()
	m.start_mission()
	m.state.mode = "pet"
	var store := Store.new()
	store.folder = "user://arcade_deluxe"
	m.camp_goals.start_activity("play_pea")
	var negative: Dictionary = m.state.camp.activity
	negative.ready_for=0.0
	inject_seed(negative, 0)
	check(store.save(m.state) and store.load_state().camp.activity.score == -1, "negative round scores survive saving")
	Rules.end(negative, true)
	negative.end_for=0.0
	m.camp_goals.activity_tick(.01)
	check(store.save(m.state) and store.load_state().camp.activity_result.score == -1, "negative result scores survive saving")
	for kind in Rules.KINDS:
		var a: Dictionary
		if kind in ["play_marble", "play_bubble"]:
			a = aiming(kind)
		else:
			a = Rules.new_game(kind, 982, true)
			simulate(a)
		scores[kind] = a.score
		m.camp_goals.stop_activity()
		check(m.camp_goals.start_activity(kind), "new game starts " + kind)
		var before: Dictionary = Model.normalize(m.state.camp.activity.duplicate(true))
		m.state.camp.activity.paused = true
		check(store.save(m.state), "save round from older version with paused flag " + kind + " " + store.error)
		var loaded: Variant = store.load_state()
		check(loaded != null and loaded.camp.activity == before, "restore old round ready to play " + kind)
		a.id = m.state.camp.activity.id
		a.actor = m.state.camp.activity.actor
		m.state.camp.activity = a
		m.state.profile.supply = 0
		Rules.end(a,true)
		a.end_for = 0
		m.camp_goals.activity_tick(.01)
		var supply: int = m.state.profile.supply
		m.camp_goals.finish_activity()
		check(supply > 0 and m.state.profile.supply == supply, "real score settles once " + kind)
	var bubble := Rules.new_game("play_bubble", 2, false)
	bubble.grid = [{"id":1,"row":0,"col":2,"color":0},{"id":2,"row":1,"col":2,"color":1},{"id":3,"row":1,"col":3,"color":1},{"id":4,"row":2,"col":3,"color":2}]
	Rules.attach_bubble(bubble, Rules.bubble_position({"row":1,"col":1}), 1)
	check(bubble.score == 50 and bubble.grid.size() == 1, "bubble pop and detached ball scored correctly")
	check(events(bubble,"pop")[0].balls.size() == 3 and events(bubble,"fall")[0].balls.size() == 1, "separate pop and fall event payloads")
	var chain := Rules.new_game("play_marble", 2, false)
	chain.chain = [0,0,1,1,0,0]
	Rules.insert_marble(chain,3,1)
	check(chain.score == 70 and chain.stage_wait > 0 and events(chain,"chain").size() == 2, "chain reaction scores and advances")
	chain.ready_for=0
	Rules.tick(chain, 2)
	check(chain.stage == 2 and not chain.chain.is_empty(), "clear opens playable next board")
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await frames()
	await guards()
	app.switch_mode("pet")
	for kind in Rules.KINDS:
		app.model.camp_goals.stop_activity()
		app.model.camp_goals.start_activity(kind)
		app.resize_companion()
		await frames()
		var active: Dictionary = app.model.state.camp.activity
		check(app.desktop_view.find_children("*", "Button", true, false).all(
			func(button): return not (button.text.begins_with("暂停") or button.text.begins_with("继续"))),
			"no pause or resume button " + kind)
		app.companion_window.focus_exited.emit()
		var ready_for: float = active.ready_for
		app._process(.25)
		check(active.ready_for < ready_for and not active.paused, "game advances after focus loss " + kind)
		active.ready_for = 0
		check(app.companion_window.content_scale_size == Vector2i(480,400), kind + " opens standard arcade window")
		check_header_edges(kind)
		var view: Node = app.desktop_view.get_child(0)
		if kind == "play_bubble":
			active.grid = [{"id":101,"row":0,"col":2,"color":0},{"id":102,"row":1,"col":2,"color":1},{"id":103,"row":1,"col":3,"color":1},{"id":104,"row":2,"col":3,"color":2}]
			active.next_id = 105
			Rules.attach_bubble(active,Rules.bubble_position({"row":1,"col":1}),1)
			await frames()
			check(view.effects.any(func(effect): return effect.kind=="pop") and view.effects.any(func(effect): return effect.kind=="fall"), "visual layer receives both animations")
			await shot("bubble_pop")
			var drop: Dictionary = view.effects.filter(func(effect): return effect.kind=="fall")[0]
			while drop.age < .35:
				active.paused = false
				await process_frame
			await shot("bubble_fall")
			check(active.score == 50, "animation cannot modify score")
			Rules.end(active, true)
			active.end_for = 0.0
			app.model.camp_goals.activity_tick(.01)
			await frames()
			check(app.companion_window.content_scale_size == Vector2i(480,400), "modern result stays in same size window")
			check(app.model.state.camp.activity_result.score == 50, "result shows committed score")
			check_header_edges("arcade result")
			await shot("result")
			await click(app.companion_window, Vector2(76,358))
			check(not app.model.state.camp.activity.is_empty() and app.model.state.camp.activity.score == 0, "replay starts fresh game from result")
			active = app.model.state.camp.activity
			active.ready_for = 0
			active.paused = false
		elif kind in ["play_ball","play_pinball"]:
			await click(app.companion_window,Vector2(240,192))
			check(not active.await_launch, kind + " launches from normal pointer input")
		elif kind == "play_marble":
			await click(app.companion_window,Vector2(155,160))
			check(active.shots == 1, "marble pointer launches")
		else:
			var original_color: int = active.color
			await click(app.companion_window, Vector2(100,295))
			check(active.pet_x == 100 and active.color != original_color, "left click moves the catcher and switches color")
			Rules.tick(active, .8)
		await shot(kind)
		var toolbar: HBoxContainer = app.desktop_view.find_child("ArcadeToolbar", true, false)
		check(toolbar.get_children().map(func(b): return str(b.name)) == ["ZoomOut","ZoomIn","Exit"], kind + " packs zoom and exit icons into one row")
		await click(app.companion_window,Vector2(450,359))
		check(app.model.state.camp.activity.is_empty(), kind + " exits through visible control")
	for kind in [Arcade.Slots.REELS, Arcade.Slots.FRUIT]:
		check(app.model.camp_goals.start_activity(kind), kind + " opens cabinet")
		app.resize_companion()
		await frames()
		check_header_edges(kind)
		var toolbar: HBoxContainer = app.desktop_view.find_child("ArcadeToolbar", true, false)
		var zoom_out: Button = toolbar.get_node("ZoomOut")
		var zoom_in: Button = toolbar.get_node("ZoomIn")
		var zoom_gap := (zoom_out.get_global_rect().end.x + zoom_in.get_global_rect().position.x) * .5
		check_header_drag(kind + " toolbar gap", Vector2(zoom_gap, 24))
		var scale: float = app.arcade_scale()
		await click(app.companion_window, zoom_in.get_global_rect().get_center())
		check(app.arcade_scale() > scale, kind + " zoom button stays clickable")
		await click(app.companion_window, zoom_out.get_global_rect().get_center())
		check(is_equal_approx(app.arcade_scale(), scale), kind + " zoom out restores scale")
		var exit_button: Button = toolbar.get_node("Exit")
		await click(app.companion_window, exit_button.get_global_rect().get_center())
		check(app.model.state.camp.activity.is_empty(), kind + " header exit stays clickable")
	app.audio.stop_all()
	var report := {"assertions":assertions,"failures":failures,"scores":scores}
	var f := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"\t"))
	f.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
