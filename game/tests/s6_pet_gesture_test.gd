extends SceneTree
## Independent furniture Window gestures, not the legacy canvas prop.
## Run with tools/run_s5_runtime.py s6_pet_gesture_test; no system cursor moves.
const START := Vector2i(345,260)
const AREA := Rect2i(0,0,1920,1040)
var app: Node
var manager: RefCounted
var failures: Array[String] = []
var checks := 0
var gestures := 0
var limits := {}
var origin := Vector2i.ZERO

class Calls extends Node2D:
	# Only visit / music dispatch is doubled. Keep P12's local avoidance signal
	# on the actual pet and check that the window and button are forwarded once.
	var pet: Node2D
	var actions := 0
	var last_window: Window
	var last_button: InputEventMouseButton
	func note_desk_action(window: Window, event: InputEventMouseButton) -> void:
		actions += 1
		last_window = window
		last_button = event
		pet.note_desk_action(window, event)

	var interaction_id := ""
	var requests := []
	var toggles := 0
	var stops := 0
	var interrupts := 0
	func begin_desk_visit(id: String, manual: bool) -> void:
		requests.append([id,manual])
	func stop_furniture_music() -> void:
		stops += 1
	func toggle_desk_music() -> void:
		toggles += 1
	func interrupt() -> void:
		interrupts += 1
		interaction_id = ""

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures.append(reason)
		if failures.size() <= 10:
			push_error(reason)

func place_at(id: String, at := START) -> void:
	manager.windows[id].position = at
	manager.placements()[id].position = [at.x,at.y]

func button(id: String, down: bool, right := false, canceled := false) -> void:
	var w: Window = manager.windows[id]
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	e.pressed = down
	e.canceled = canceled
	e.position = Vector2(w.content_scale_size)*0.5
	var receiver := app.desktop_view.pet_life as Calls
	var before := receiver.actions if receiver != null else 0
	w.window_input.emit(e)
	if receiver != null:
		check(receiver.actions == before + 1 and receiver.last_window == w and receiver.last_button == e,
			id + " reports exactly one local pointer sample")

func press(id: String) -> void:
	gestures += 1
	button(id,true)
	origin = manager.mouse_start
	check(manager.grabbed == id, id+" receives down")

# Window input uses DisplayServer.mouse_get_position(), not event.position.
# Offset only our headless press sample; never move the desktop pointer.
func move_to(id: String, delta: Vector2i, send_motion := true) -> void:
	manager.mouse_start = origin - delta
	if send_motion:
		var e := InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		manager.windows[id].window_input.emit(e)

func pending() -> bool:
	return app.save_thread != null or not app.pending_save.is_empty()

func verify_thresholds(logbook: Calls) -> void:
	var id := "cushion"
	var w: Window = manager.windows[id]
	manager._set_display_dpi(0)
	check(manager.pointer_scale == 1.0,"missing DPI falls back to 96")
	for dpi in [96,120,144,168,192,240]:
		var px := roundi(4.0 * float(dpi) / 96.0)
		manager._set_display_dpi(dpi)
		check(is_equal_approx(manager.factor,1.45 * minf(2.0,float(dpi)/96.0)),"art multiplier and 2x cap remain independent")
		for x in [0,1,3,px-1,px,px+1,-px,-px-1,36]:
			var label := "dpi=%d delta=%d " % [dpi,x]
			place_at(id)
			check(app.flush_save(),label+"fresh save worker")
			var rev: int = manager.layout_revision
			var mark := logbook.requests.size()
			press(id)
			limits[str(dpi)] = manager.drag_limit
			check(is_equal_approx(manager.drag_limit,float(px)),label+"DPI applied once")
			move_to(id,Vector2i(x,0))
			var drag := absi(x) > px
			var final := START + (Vector2i(x,0) if drag else Vector2i.ZERO)
			check(w.position == final and not pending(),label+"preview position, no save")
			button(id,false)
			button(id,false) # duplicate up must not dispatch a second request
			check(w.position == final and manager.placements()[id].position == [final.x,final.y], label+"final position")
			check(manager.layout_revision == rev + int(drag) and pending() == drag,label+"persist only real moves")
			check(logbook.requests.size() == mark + int(not drag), label+"dispatch count")
			if not drag and logbook.requests.size() > mark:
				check(logbook.requests.back()==[id,true],label+"manual request")
			check(manager.grabbed.is_empty() and manager.drag_peak == 0.0,label+"released")
	# One sample can be the release itself, without any intervening mouse move.
	manager._set_display_dpi(96)
	place_at(id)
	var before := logbook.requests.size()
	press(id)
	move_to(id,Vector2i(3,3),false)
	button(id,false)
	check(w.position==START+Vector2i(3,3) and logbook.requests.size()==before, "Euclidean distance and up-only drag")
	check(app.flush_save(),"finish valid drag commit")
	place_at(id)
	var rev: int = manager.layout_revision
	press(id)
	move_to(id,Vector2i(15,0))
	move_to(id,Vector2i(1,0))
	check(w.position == START + Vector2i(1,0),"drag remains active inside threshold")
	move_to(id,Vector2i.ZERO)
	button(id,false)
	check(logbook.requests.size()==before and w.position==START and not pending() and manager.layout_revision==rev,
		"return to start is neither click nor write")
	place_at(id,Vector2i.ZERO)
	press(id)
	move_to(id,Vector2i(-10,0))
	button(id,false)
	check(logbook.requests.size()==before and w.position==Vector2i.ZERO and not pending(), "clamped drag is not a click")
	place_at(id)
	press(id)
	manager._set_display_dpi(192)
	move_to(id,Vector2i(5,0))
	button(id,false)
	check(logbook.requests.size()==before and w.position==START+Vector2i(5,0), "press-time DPI frozen")
	check(app.flush_save(), "screen-change test committed")

func verify_cancel(logbook: Calls) -> void:
	var id := "cushion"
	var w: Window = manager.windows[id]
	manager._set_display_dpi(96)
	var count := logbook.requests.size()
	var rev: int = manager.layout_revision
	for reason in ["lost","focus","hidden","right","canceled","modal"]:
		for delta in [1,24]:
			var label: String = reason+" "+str(delta)
			place_at(id)
			press(id)
			move_to(id,Vector2i(delta,0))
			match reason:
				"lost":
					manager.advance(0.016) # no OS button held in this isolated test
				"focus":
					w.focus_exited.emit()
				"hidden":
					w.hide()
					w.show()
				"right":
					button(id,true,true)
				"canceled":
					button(id,false,false,true)
				"modal":
					app.modal_open = true
					button(id,false)
					app.modal_open = false
			check(manager.grabbed.is_empty() and manager.drag_peak==0.0, label+" reset")
			button(id,false)
			check(logbook.requests.size()==count and w.position==START and manager.placements()[id].position==[START.x,START.y],
				label+" no click and placement restored")
			check(manager.layout_revision==rev and not pending(), label+" no placement write")
	# Interrupt a running target only when threshold has actually been crossed.
	logbook.interaction_id = id
	var old_interrupts := logbook.interrupts
	press(id)
	move_to(id,Vector2i(3,0))
	check(logbook.interrupts==old_interrupts,"micro-move does not cancel target in drag handler")
	move_to(id,Vector2i(14,0))
	move_to(id,Vector2i.ZERO)
	move_to(id,Vector2i(12,0))
	button(id,true,true)
	check(logbook.interrupts==old_interrupts+1,"one drag interrupts its target once")

func verify_semantics(logbook: Calls) -> void:
	var before := logbook.requests.size()
	for i in range(10):
		press("cushion")
		move_to("cushion",Vector2i(1,0))
		button("cushion",false)
		check(logbook.requests.size()==before+i+1,"rapid taps: one visit per up")
	before = logbook.requests.size()
	for id in ["plant","bowl","music_box"]:
		press(id)
		move_to(id,Vector2i(2,0))
		button(id,false)
		check(logbook.requests.back()==[id,true], id+" manual visit")
	check(logbook.toggles==1 and logbook.requests.size()==before+3,"music toggles once")
	before = logbook.requests.size()
	for id in ["music_box","bell_ball"]:
		press(id)
		move_to(id,Vector2i(19,0))
		move_to(id,Vector2i.ZERO)
		button(id,false)
	check(logbook.stops == 1,"real music-box drag stops existing music once")
	check(manager.rolled.is_empty() and logbook.toggles==1 and logbook.requests.size()==before,"drag-back not a music or ball tap")
	press("bell_ball")
	move_to("bell_ball",Vector2i(3,0))
	button("bell_ball",false)
	check(manager.rolled=="bell_ball" and manager.roll_speed!=0.0 and logbook.requests.size()==before,"ball rolls, no visit")
	manager.rolled = ""
	press("bed")
	button("bed",false)
	check(logbook.requests.size()==before+1 and logbook.requests.back()==["bed",true],"owned legacy bed: one manual visit")
	press("chair")
	button("chair",false)
	check(logbook.requests.size()==before+1,"same rest_mat icon does not make a chair a bed")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<2 or "--test-user" not in args or DisplayServer.get_name()!="headless":
		quit(2)
		return
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var camp: Dictionary = app.model.state.camp
	camp.pet_life.furniture.assign(["cushion","plant","bowl","bell_ball","music_box","bed","chair"])
	camp.pet_life.placed = ""
	app.model.state.settings.pet_locked = false
	app.model.state.settings.reduced_motion = false
	app.model.state.settings.pet_range = "screen"
	app.switch_mode("pet")
	await process_frame
	manager = app.desk_furniture
	for item in camp.pet_life.furniture:
		manager.place(item)
	manager.area = AREA
	check(app.flush_save(),"initial placement saved")
	# Count synchronous handoffs without exercising the separate reach policy.
	var pet: Node2D = app.desktop_view.pet_life
	var receiver := Calls.new()
	receiver.pet = pet
	app.desktop_view.pet_life = receiver
	verify_thresholds(receiver)
	verify_cancel(receiver)
	verify_semantics(receiver)
	var mark := receiver.requests.size()
	press("cushion")
	move_to("cushion",Vector2i(24,0))
	manager.sync(false)
	check(manager.grabbed.is_empty() and manager.windows.is_empty() and receiver.requests.size()==mark,
		"hiding all furniture clears capture")
	app.desktop_view.pet_life = pet
	receiver.free()
	manager.sync(true)
	manager.area = AREA
	button("plant",true,true)
	await process_frame
	check(not manager.placed("plant") and manager.placed("cushion"),"independent right click stores only its target")
	app.audio.stop_all()
	check(app.flush_save(),"save worker finished")
	var report := {"assertions":checks,"gestures":gestures,"limits":limits,"failures":failures}
	var f := FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"\t"))
	f.close()
	print("P02 ",JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
