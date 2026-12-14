extends SceneTree
## Real app scene, isolated storage, synthetic events, no capture worker.
const App := preload("res://scenes/garden_guard/app.tscn")
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const CENTER := Vector2(135,81)
const IDS := ["claude","fog","deepseek"]
var app: Node
var desk: Control
var view: Control
var handle: Control
var checks := 0
var errors := []
var traces := []
var native_outline := []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok and errors.size()<24:
		errors.append(str(view.actor_id)+":"+label)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--test-user") or DisplayServer.get_name()!="headless":
		quit(2)
		return
	app=App.instantiate()
	root.add_child(app)
	while app.startup_restoring:
		await process_frame
	app.model.state.profile.unlocked.append_array(["fog","deepseek"])
	app.switch_mode("typing")
	desk=app.desktop_view
	view=desk.typing_view
	handle=desk.get_node("WindowDragHandle")
	check(app.typing_input.worker==null,"no live input")
	var camp: Dictionary=app.model.state.camp.duplicate(true)
	for actor in IDS:
		check(app.select_typing_companion(actor) and view.actor_id==actor,"selected")
		app.model.state.settings.typing_locked=false
		for factor in [.5,.75,1.0,1.5,2.0,3.0]:
			app.set_companion_scale("typing",factor)
			verify_size(factor)
		app.set_companion_scale("typing",1.0)
		drag_and_hold()
		cancellation()
		stretch()
		check(app.model.state.camp==camp and app.typing_input.worker==null,"no life activity or worker")
	app.model.state.settings.typing_locked=false
	reset()
	button(true,CENTER)
	var menu:=InputEventMouseButton.new()
	menu.position=CENTER
	menu.pressed=true
	menu.button_index=MOUSE_BUTTON_RIGHT
	desk._input(menu)
	check(not view.tap_origin.is_finite() and view.tap_started<0,"menu cancels")
	button(false,CENTER)
	await process_frame
	await process_frame
	check(app.companion_menu.visible and app.modal_open and view.tap_started<0,"typing menu")
	app.close_modal()
	reset()
	click()
	app.switch_mode("pet")
	app.switch_mode("typing")
	view=desk.typing_view
	check(view.tap_started<0 and not view.tap_origin.is_finite(),"mode reset")
	check(app.typing_input.worker==null,"worker never started")
	var f:=FileAccess.open(args[0].path_join("result.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":checks,"failures":errors,"traces":traces,"outline":native_outline},"\t"))
	f.close()
	print("T14 logic ",checks," traces ",traces.size()," errors ",errors)
	quit(0 if errors.is_empty() else 1)

func button(pressed: bool,at: Vector2) -> void:
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=pressed
	ev.position=at-handle.position
	handle.gui_input.emit(ev)

func move(at: Vector2) -> void:
	var ev:=InputEventMouseMotion.new()
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT
	ev.position=at-handle.position
	handle.gui_input.emit(ev)

func click(at:=CENTER) -> void:
	button(true,at)
	button(false,at)

func reset(low:=false) -> void:
	app.clear_typing_feedback()
	view.advance(.01,CENTER,low)
	check(view.tap_started<0 and not view.tap_origin.is_finite(),"reset")

func verify_size(factor: float) -> void:
	reset()
	var poly: PackedVector2Array=desk.input_polygon()
	var scale_: float=desk.window_factor()
	check(absf(scale_-factor)<.004,"size")
	check(Geometry2D.is_point_in_polygon(CENTER*scale_,poly),"inside")
	check(not Geometry2D.is_point_in_polygon(Vector2(24,31)*scale_,poly),"outside passes through")
	check(view.head_at(CENTER) and not view.head_at(Vector2(24,31)) and not view.head_at(Vector2(130,173)),"visible head only")
	var empty: Vector2={"claude":Vector2(90,25),"fog":Vector2(85,35),"deepseek":Vector2(94,18)}[view.actor_id]
	check(Geometry2D.is_point_in_polygon(empty*scale_,poly) and not view.head_at(empty),"transparent area within polygon")
	click(empty)
	check(view.tap_started<0,"no rectangular head")
	click(Vector2(135,173))
	check(view.tap_started<0 and app.window_drag_handle==null,"keyboard drag only")
	button(true,CENTER)
	check(app.window_drag_handle==handle and view.tap_origin.is_finite(),"shared left capture")
	var jitter:=CENTER+Vector2(3.5/scale_,0.0)
	move(jitter)
	button(false,jitter)
	view.advance(.08,CENTER,false)
	check(view.tap_amount()>.3 and app.window_drag_handle==null,"click with jitter")
	check(desk.input_polygon()==poly,"native outline stable")
	if factor==1 and native_outline.is_empty():
		for p in poly:
			native_outline.append([p.x,p.y])
	var window: Window=app.companion_window
	var original:=window.position
	app.model.state.settings.typing_locked=true
	reset()
	button(true,CENTER)
	check(app.window_drag_handle==null,"no drag when locked")
	button(false,CENTER)
	check(view.tap_started>=0 and window.position==original,"tap when locked")
	reset()
	button(true,CENTER)
	move(CENTER+Vector2(6.5/scale_,0))
	button(false,CENTER)
	check(view.tap_started<0 and window.position==original,"drag cancels even after return")
	app.model.state.settings.typing_locked=false
	traces.append({"actor":view.actor_id,"scale":factor,"polygon":poly.size()})

func drag_and_hold() -> void:
	reset()
	var w: Window=app.companion_window
	w.position=Vector2i(130,120)
	button(true,CENTER)
	var dest:=Vector2i(162,135)
	# Headless display. Simulate the drag using the established window offset,
	# without sending any event or moving a pointer outside this test.
	app.window_drag_mouse_offset=Vector2i.ZERO-dest
	move(CENTER+Vector2(32,15))
	check(w.position.distance_to(dest)<1 and app.window_drag_handle==handle,"drag reaches destination")
	button(false,CENTER)
	check(view.tap_started<0 and app.window_drag_handle==null,"drag not tap")
	reset()
	button(true,CENTER)
	for i in 8:
		view.advance(.08,CENTER,false)
	button(false,CENTER)
	check(view.tap_started<0,"long hold not a tap")
	reset(true)
	click()
	view.advance(.08,CENTER,true)
	check(view.tap_amount()==0 and view.tap_started<0,"motion reduced")
	reset()
	view.last_activity=-297.0
	for i in 60:
		view.advance(.08,CENTER,false)
	click()
	check(view.sleep_mix==1 and view.tap_started<0,"asleep uses normal wake")
	view.feed_mouse(1)
	view.advance(.056,CENTER,false)
	check(view.sleep_mix<.7 and view.mouse_buttons==1,"normal wake unaffected")

func cancellation() -> void:
	for exact in [true,false]:
		app.set_typing_key_feedback(exact)
		reset()
		click()
		for i in 14:
			desk.advance_typing_frame(.05,CENTER,true,false)
			check(view.tap_amount()>0.0,"full short cue in low power")
		view.advance(.08,CENTER,false)
		check(view.tap_started<0 and view.tap_amount()==0,"ended")
		reset()
		button(true,CENTER)
		app.dispatch_typing_events(PackedInt32Array([14]))
		button(false,CENTER)
		check(view.tap_started<0,"input during click")
		reset()
		click()
		view.advance(.09,CENTER,false)
		app.dispatch_typing_events(PackedInt32Array([14,14|View.RELEASE]))
		view.advance(.0561,CENTER,false)
		check(view.tap_started<0 and view.contacts[0].y>155,"typing interrupts")
		for flags in [1,4,64,128]:
			reset()
			click()
			view.advance(.09,CENTER,false)
			app.dispatch_typing_events(PackedInt32Array([app.TypingInput.MOUSE_PACKET|flags]))
			check(view.tap_started<0 and view.mouse_engaged(),"mouse interrupts")
		reset()
		click()
		app.dispatch_typing_events(PackedInt32Array([app.TypingInput.MOUSE_PACKET|1,app.TypingInput.MOUSE_PACKET|2]))
		view.advance(.09,CENTER,false)
		check(view.tap_amount()>.6,"own queued release")
		view.advance(.05,CENTER+Vector2(14,0),false)
		check(view.tap_started<0,"real pointer movement")
		reset()
		click()
		view.advance(.07,CENTER,true)
		check(view.tap_started<0,"motion setting cancels")

func stretch() -> void:
	for low in [false,true]:
		reset(low)
		view.last_activity=-View.STRETCH_AFTER+.04
		for i in 11:
			desk.advance_typing_frame(.05,CENTER,true,low)
		check(view.stretch_amount()==(0 if low else 1),"one stretch")
		view.feed_rhythm(1)
		view.advance(.0561,CENTER,low)
		check(view.stretch_amount()==0 and view.contacts[0].y>155,"instant interruption")
	reset()
	view.last_activity=-View.STRETCH_AFTER-2
	check(view.stretch_amount()==0,"no looping stretch")
