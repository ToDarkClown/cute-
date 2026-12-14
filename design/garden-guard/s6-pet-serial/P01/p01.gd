extends SceneTree
## P01 ONLY: observational fixture for the pre-fix behaviour, not a release gate.
## Use run_p01.py. Coordinates/deltas here belong exclusively to the test scene.
const AREA := Rect2i(0,0,1920,1040)
const DELTAS := {"direct":0, "click":0, "micro1":1, "micro3":3, "drag36":36}
const CASES := {"near":26, "d150":150, "d160":160, "over280":320, "diagonal":0,
	"edge":75, "obstacle":320, "blocked_first":105, "move_during":32}
const DT := 0.025
var app: Node
var desk
var pet: Node2D
var work: Rect2i
var factor: float
var output: String
var info := {}
var rows := []
var failures := []
var native_events := []
var native_clock := 0
var mirror := false

# A synchronous test-only observer at the Window -> visit call boundary.
# The real pet receives the original call, all simulation uses the real object.
class Observer extends Node2D:
	var real: Node2D
	var calls := []
	var interaction_id: String:
		get:
			return real.interaction_id
	func begin_desk_visit(id: String, manual: bool) -> void:
		calls.append({"id":id, "manual":manual})
		real.app.desktop_view.pet_life = real
		real.begin_desk_visit(id,manual)
	func interrupt() -> void:
		real.interrupt()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)

func xy(p: Vector2) -> Array:
	return [snappedf(p.x,0.001),snappedf(p.y,0.001)] if p.is_finite() else []

func position(id: String, at: Vector2i) -> void:
	var w: Window = desk.windows[id]
	w.position = desk.constrained(at,w.size)
	desk.placements()[id].position = [w.position.x,w.position.y]

func reset(id: String, policy: String, scenario: String) -> Dictionary:
	pet.interrupt()
	app.model.state.camp.sleep = false
	app.model.camp_goals.animate("idle")
	app.model.state.settings.pet_range = policy
	pet.rng.seed = 65513
	pet.cooldowns.clear()
	desk.cooldowns.clear()
	pet.facing = 1.0
	pet.offset = 0.0
	pet.ground_depth = 0.0
	pet.leaving_cushion = false
	desk.area = work
	# Reproduce the dimensions observed on this run's Win10 monitor, headless.
	if mirror:
		desk.factor = 2.9
		for name in desk.windows:
			desk.windows[name].size = Vector2i(Vector2(desk.ART[name][1]) * desk.factor)
	app.companion_window.position = work.position + Vector2i(160,165)
	app.pet_anchor = app.desktop_foot()
	var home: Vector2 = app.pet_home()
	app.companion_window.position -= Vector2i(roundi(16.0 * factor),0)
	var foot: Vector2 = app.desktop_foot()
	var win: Window = desk.windows[id]
	var size := Vector2(win.size)
	var margin: float = (float(pet.fit.footprint) * 0.5 + 5.0) * factor
	var target := home + Vector2(float(CASES[scenario])*factor,0.0)
	if scenario == "diagonal":
		target = Vector2(work.end) - Vector2(360,215)
	var at := Vector2i((target + Vector2(margin,-size.y * 0.9)).round())
	if scenario == "edge":
		at.y = work.end.y - win.size.y
	position(id,at)
	var r: Rect2 = desk.bounds(id)
	var left := r.position + Vector2(-margin, size.y * 0.9)
	var seat := r.position + r.size * Vector2(0.5,0.56) + Vector2(pet.fit.seat)*factor
	if desk.windows.has("plant"):
		var plant := Vector2(desk.windows.plant.size)
		var obstacle := left if scenario == "blocked_first" else left.lerp(foot,0.5)
		var pos := Vector2i((obstacle - plant * Vector2(0.5,0.90)).round())
		position("plant",pos if scenario in ["obstacle","blocked_first"] else work.position + Vector2i(8,8))
	var entry: Vector2 = pet.desk_entry(id)
	var options := []
	var chosen_path: Array[Vector2] = []
	var path_len := 0.0
	for approach: Vector2 in [left, left + Vector2(size.x+2.0*margin,0), Vector2(r.get_center().x,r.end.y+margin)]:
		var reachable: bool = app.pet_can_reach(approach)
		var path: Array[Vector2] = []
		if reachable:
			path = pet.desktop_path(foot,approach)
		if entry.is_finite() and approach.is_equal_approx(entry):
			chosen_path = path
		options.append({"at":xy(approach), "reachable":reachable, "path_vertices":path.size()})
	var previous := foot
	var points := []
	for p in chosen_path:
		path_len += previous.distance_to(p)
		previous = p
		points.append(xy(p))
	var reason := ""
	if not app.pet_can_roam():
		reason = "roam_disabled"
	elif not desk.available(id,true):
		reason = "unavailable"
	elif not entry.is_finite():
		reason = "entry_range" if policy == "nearby" and home.distance_to(left)>155*factor else "entry_clamp"
	elif not pet.can_walk():
		reason = "no_gait"
	elif chosen_path.is_empty():
		reason = "no_path"
	var seat_feasible: bool = id == "cushion" and app.pet_can_reach(seat)
	return {"id":id,"policy":policy,"case":scenario,"home":xy(home),"foot":xy(foot),
		"piece_at":xy(r.position),"piece_size":xy(size),"candidates":options,"chosen":xy(entry),
		"home_to_nominal_entry":home.distance_to(left)/factor,"foot_to_nominal_entry":foot.distance_to(left)/factor,
		"foot_to_chosen":foot.distance_to(entry)/factor if entry.is_finite() else null,
		"seat":xy(seat) if id == "cushion" else [],"home_to_seat":home.distance_to(seat)/factor if id == "cushion" else null,
		"seat_reachable":seat_feasible,"predicted_gate":reason,"candidate_path":points,
		"candidate_path_px":path_len,"ideal_walk_s":path_len/(factor*float(pet.config.speed)) if path_len > 0 else null,
		"press":false,"release":false,"drag_px":0,"request":false,"manual":false,
		"started":false,"arrival_s":null,"board_s":null,"sleep_s":null,"first_motion_s":null,
		"mid_move_s":null,"timeline":[],"outcome":""}

func button(w: Window, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = Vector2(w.content_scale_size) * 0.5
	e.pressed = down
	w.window_input.emit(e)

func trigger(row: Dictionary, method: String) -> void:
	var id: String = row.id
	var w: Window = desk.windows[id]
	var before := w.position
	var observer := Observer.new()
	observer.real = pet
	if method == "direct":
		observer.begin_desk_visit(id,true)
	else:
		button(w,true)
		row.press = desk.grabbed == id
		check(row.press, "window press")
		# The production input reads the system cursor rather than e.position.
		# Headless has no moving pointer: adjust ONLY this test's down baseline.
		desk.mouse_start -= Vector2i(int(DELTAS[method]),0)
		if DELTAS[method] != 0:
			w.window_input.emit(InputEventMouseMotion.new())
		app.desktop_view.pet_life = observer
		button(w,false)
		app.desktop_view.pet_life = pet
		row.release = desk.grabbed.is_empty()
		row.drag_px = w.position.x-before.x
		row.saved_position = desk.placements()[id].position.duplicate()
		check(row.release,"window release")
	row.request = not observer.calls.is_empty()
	row.manual = row.request and observer.calls[0].manual
	observer.free()

func observe(row: Dictionary) -> void:
	var start: Vector2 = app.desktop_foot()
	row.started = pet.state == "desk_travel"
	row.timeline.append([0.0,pet.state])
	if not row.started:
		if row.drag_px != 0:
			row.outcome = "placement"
		elif not row.request:
			row.outcome = "decorative" if row.id == "bed" else "no_dispatch"
		else:
			row.outcome = row.predicted_gate if not row.predicted_gate.is_empty() else "early_exit"
		row.end_foot = xy(start)
		return
	var goal: Vector2 = pet.desk_goal
	for n in range(1,700):
		var t := DT * n
		var old: String = pet.state
		var remaining: float = pet.remaining
		if row.case == "move_during" and n == 18:
			var w: Window = desk.windows[row.id]
			button(w,true)
			desk.mouse_start -= Vector2i(36,0)
			w.window_input.emit(InputEventMouseMotion.new())
			button(w,false)
			row.mid_move_s = t
		else:
			pet.advance(DT,false,false)
		if row.first_motion_s == null and app.desktop_foot() != start:
			row.first_motion_s = t
		if old != pet.state:
			row.timeline.append([t,pet.state])
		if old == "desk_travel" and pet.state != old:
			if pet.state == "desk_board" or (app.desktop_foot().distance_to(goal)<2.2 and remaining > DT):
				row.arrival_s = t
		if pet.state == "desk_board" and row.board_s == null:
			row.board_s = t
		if pet.state == "desk_sleep":
			row.sleep_s = t
			row.outcome = "slept"
			row.lip = pet.desk_lip.visible
			break
		if pet.state == "idle":
			if row.mid_move_s != null:
				row.outcome = "moved_cancelled"
			elif row.arrival_s != null and not row.seat_reachable:
				row.outcome = "seat_range" if row.policy == "nearby" and row.home_to_seat > 155 else "seat_clamp"
			elif remaining <= DT + 0.0001:
				row.outcome = "timeout"
			else:
				row.outcome = "interrupted"
			break
	row.end_foot = xy(app.desktop_foot())
	check(not row.outcome.is_empty(), "finish trace")

func matrix() -> void:
	for id in ["bed","cushion"]:
		if not desk.placed(id):
			desk.place(id)
		for policy in ["nearby","screen"]:
			for scenario in CASES:
				for method in DELTAS:
					for repeat in range(3):
						var row := reset(id,policy,scenario)
						if row.is_empty():
							failures.append("empty matrix setup")
							return
						row.repeat = repeat + 1
						row.method = method
						trigger(row,method)
						observe(row)
						rows.append(row)
		pet.interrupt()
		desk.store_piece(id)
	check(rows.size() == 540, "complete matrix")

func native_listener(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		native_events.append({"id":id,"down":event.pressed,"state":pet.state,
			"grabbed":desk.grabbed,"ms":Time.get_ticks_msec()-native_clock})

func native() -> void:
	var helper: String = get_script().resource_path.get_base_dir().path_join("post_p01.py")
	var python := OS.get_environment("P01_PYTHON")
	for id in ["bed","cushion"]:
		if not desk.placed(id):
			desk.place(id)
		var w: Window = desk.windows[id]
		w.window_input.connect(native_listener.bind(id))
		var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,w.get_window_id())
		for policy in ["nearby","screen"]:
			for scenario in ["near","d160"]:
				for repeat in range(3):
					var row := reset(id,policy,scenario)
					row.method = "win32_post"
					row.repeat = repeat + 1
					await process_frame
					native_events.clear()
					var before := w.position
					var logs := []
					native_clock = Time.get_ticks_msec()
					var ret := OS.execute(python,["-B",helper,str(OS.get_process_id()),str(handle)],logs,true,false)
					for frame in range(12):
						await process_frame
						if native_events.size() >= 2:
							break
					row.post_exit = ret
					row.events = native_events.duplicate(true)
					row.press = row.events.any(func(e):return e.down and e.grabbed == id)
					row.release = row.events.any(func(e):return not e.down and e.grabbed == "")
					row.drag_px = w.position.x - before.x
					row.started = pet.state == "desk_travel"
					row.request = true if row.started else null
					row.manual = null
					row.timeline.append([0.0,pet.state])
					row.outcome = "travel" if row.started else "unresolved_no_travel"
					if not row.press or not row.release:
						row.outcome = "messages_not_observed"
					elif id == "bed":
						row.outcome = "decorative"
					elif not row.predicted_gate.is_empty():
						row.outcome = row.predicted_gate
					if row.started:
						var at: Vector2 = app.desktop_foot()
						for k in range(1,10):
							pet.advance(DT,false,false)
							if app.desktop_foot()!=at:
								row.first_motion_s = k * DT
								break
					rows.append(row)
					if desk.grabbed != "":
						desk.cancel_drag()
					if ret != 0 or not row.press or not row.release:
						info.native_issue = {"exit":ret, "observed":row.events}
						return
		pet.interrupt()
		desk.store_piece(id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size()<2 or args[0].begins_with("--"):
		quit(2)
		return
	output = args[0]
	var visible := DisplayServer.get_name()!="headless"
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var camp: Dictionary = app.model.state.camp
	var settings: Dictionary = app.model.state.settings
	settings.reduced_motion = false
	settings.pet_locked = false
	settings.pet_scale = 1.0
	settings.pet_range = "nearby"
	settings.pet_fullscreen_hide = false
	if "claude" not in app.model.state.profile.unlocked:
		app.model.state.profile.unlocked.append("claude")
	app.model.camp_goals.select_actor("claude")
	camp.pet_life.furniture.assign(["cushion","plant","bed"])
	camp.pet_life.mode = "free"
	camp.pet_life.activity = "natural"
	camp.pet_life.erase("desktop_furniture")
	camp.pet_life.placed = "bed"
	camp.pet_life.furniture_x = 0.75
	info.legacy_valid = app.store.valid(app.model.state)
	if not visible:
		info.legacy_saved = app.flush_save() and app.store.save(app.model.state)
		var restored: Variant = app.store.load_state()
		info.legacy_read = restored is Dictionary and restored.camp.pet_life.placed == "bed"
		if info.legacy_read:
			app.model.state = restored
	app.switch_mode("pet")
	await process_frame
	await process_frame
	app.set_process(false)
	app.desktop_view.set_process(false)
	desk = app.desk_furniture
	pet = app.desktop_view.pet_life
	factor = app.desktop_view.window_factor()
	mirror = not visible and "--win10-geometry" in args
	work = desk.area if visible else AREA
	if mirror:
		work = Rect2i(0,0,3072,1824)
		desk.factor = 2.9
	info["win10_geometry_replay"] = mirror
	info.merge({"actor":pet.actor,"mode":pet.life.mode,"activity":pet.life.activity,"display":DisplayServer.get_name(),
		"legacy_migrated":desk.placed("bed") and pet.life.placed.is_empty(),"bed_use":desk.USE.has("bed"),
		"walk":pet.can_walk(),"locked":app.position_locked(),"reduced":app.model.state.settings.reduced_motion,
		"area":[work.position.x,work.position.y,work.size.x,work.size.y],"window_factor":factor,
		"furniture_factor":desk.factor,"dt":DT,"speed":pet.config.speed,"native":visible})
	check(pet.actor=="claude" and pet.can_walk() and app.pet_can_roam(), "default walking cat")
	check(info.legacy_migrated and info.legacy_valid, "legacy bed preserved")
	if visible:
		await native()
	else:
		check(info.legacy_read,"isolated disk legacy read")
		desk.place("plant")
		matrix()
	var by_method := {}
	for r in rows:
		var key := str(r.id)+"/"+str(r.method)+"/"+str(r.outcome)
		by_method[key] = int(by_method.get(key,0))+1
	app.audio.stop_all()
	check(app.flush_save(),"flush clean")
	var f := FileAccess.open(output,FileAccess.WRITE)
	if f == null:
		quit(2)
		return
	f.store_string(JSON.stringify({"info":info,"rows":rows,"outcomes":by_method,"failures":failures}))
	f.close()
	print("P01 ",JSON.stringify(info)," rows=",rows.size()," ",JSON.stringify(by_method)," failures=",failures.slice(0,8))
	quit(0 if failures.is_empty() else 1)
