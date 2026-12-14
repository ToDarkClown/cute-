extends SceneTree
## Simulated time only. The scene's normal dispatch and desktop refresh paths.
const App := preload("res://scenes/garden_guard/app.tscn")
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const CENTER := Vector2(135,135)
const CUTS := [5.0,20.0,60.0,180.0,300.0]
const IDS := ["claude","fog","deepseek"]
var app: Node
var view: Control
var checks := 0
var errors := []
var traces := []
var crossings := 0
var before := {}
var low := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok and errors.size()<18:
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
	view=app.desktop_view.typing_view
	check(View.IDLE_AFTER==5.0 and View.SCREEN_AFTER==20.0 and View.RELAX_AFTER==60.0 and View.DROWSY_AFTER==180.0 and View.SLEEP_AFTER==300.0,"declared thresholds")
	before=app.model.state.camp.duplicate(true)
	for actor in IDS:
		check(app.select_typing_companion(actor) and view.actor_id==actor,"selection")
		check(view.idle_stage()==0 and view.sleep_mix==0 and not view.anonymous_held,"selection reset")
		for reduced in [false,true]:
			low=reduced
			boundaries()
			for enabled in [false,true]:
				app.set_typing_key_feedback(enabled)
				hold(enabled)
				wakes(enabled)
		low=false
		desktop(true)
		desktop(false)
		check(app.model.state.camp==before,"no garden or companion state changed")
		bed()
		check(view.sleep_mix==1.0,"ready to switch")
	check(crossings==90,"all boundaries")
	app.switch_mode("pet")
	check(not app.typing_mode() and app.typing_rhythm_held.is_empty(),"leave typing")
	app.switch_mode("typing")
	view=app.desktop_view.typing_view
	check(view.idle_stage()==0 and view.sleep_mix==0.0 and view.anonymous_held==false and view.idle_lift==0.0,"fresh typing session")
	app.set_typing_key_feedback(false)
	packet([14])
	check(view.anonymous_held,"anonymous boolean received")
	app.set_typing_key_feedback(true)
	check(not view.anonymous_held and app.typing_rhythm_held.is_empty() and view.held.is_empty(),"feedback clears anonymous hold")
	packet([1])
	app.clear_typing_feedback()
	check(view.idle_stage()==0 and view.held.is_empty() and view.strikes==[{},{}],"session clear")
	var f:=FileAccess.open(args[0].path_join("result.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":checks,"failures":errors,"crossings":crossings,"traces":traces},"\t"))
	f.close()
	print("T12 logic ",checks," crossings ",crossings," desktop ",traces.size()," errors ",errors)
	quit(0 if errors.is_empty() else 1)

func packet(sequence: Array) -> void:
	app.dispatch_typing_events(PackedInt32Array(sequence))

func reset() -> void:
	app.clear_typing_feedback()
	app.desktop_view.typing_cursor=CENTER
	app.desktop_view.overlay_visual_elapsed=0.0
	view.advance(0.0,CENTER,low)

func tick(span: float) -> void:
	if span<=0.0:
		return
	var count:=maxi(1,ceili(span/.085))
	for i in count:
		view.advance(span/count,CENTER,low)

func bed() -> void:
	reset()
	# Seek with the view clock in this test only. The full five minutes
	# are also simulated monotonically in boundaries() and desktop().
	view.last_activity=-297.0
	tick(4.5)
	check(view.idle_stage()==5 and view.sleep_mix==(0.0 if low else 1.0),"bed")

func anonymous_clean() -> bool:
	return view.held.is_empty() and view.held_keycaps.is_empty() and view.flashes.is_empty() and view.bubbles.is_empty()

func boundaries() -> void:
	reset()
	for i in CUTS.size():
		var edge: float=CUTS[i]
		for delta in [-.001,0.0,.001]:
			tick(edge+delta-view.clock)
			var target: int=i if delta<0.0 else i+1
			var tag:=str(edge)+" / "+str(delta)
			check(view.idle_stage()==target and absf(view.quiet_time()-edge-delta)<.00001,"boundary "+tag)
			check(view.strikes==[{},{}] and view.held.is_empty(),"hands returned "+tag)
			if delta<0.0 or edge<300:
				check(view.sleep_mix==0.0,"no early sleep "+tag)
			if low:
				check(view.idle_lift==0.0 and view.sleep_mix==0.0 and view.cloud_fold==0.0 and view.chicken_nap==0 and view.look==Vector2.ZERO,"still "+tag)
			crossings+=1
		tick(4.0)
		if low:
			check(view.idle_nod==0.0 and view.sleep_mix==0.0,"static")
		elif i==0:
			check(view.idle_lift==0.0 and view.look.y>.30,"idle")
		elif i==1:
			check(view.idle_lift< -2.0 and view.look.y<-.6,"screen")
		elif i==2:
			check(view.idle_lift>2.0 and view.look.y>0.0,"relaxed")
		elif i==3:
			tick(.85)
			check(view.idle_nod>.9 and view.idle_lift>4.0 and view.sleep_mix==0.0 and view.chicken_cradle==0.0,"nod not asleep")
		else:
			check(view.sleep_mix==1.0 and view.idle_lift==0.0,"sleep")
			if view.actor_id=="deepseek":
				check(view.chicken_cradle>.99 and view.chicken_nap>.99,"cradle")
			if view.actor_id=="fog":
				check(view.cloud_fold==1.0,"cloud spread")

func hold(precise: bool) -> void:
	var mouse: int=app.TypingInput.MOUSE_PACKET
	for pointer in [false,true]:
		reset()
		var press: int=mouse|1 if pointer else 14
		var release: int=mouse|2 if pointer else 14|View.RELEASE
		packet([press])
		tick(.18)
		if not precise and not pointer:
			check(view.anonymous_held and anonymous_clean(),"anonymous hold has no identity")
		# No key repeat at all: a single held signal must suffice.
		tick(301.0)
		check(view.idle_stage()==0 and view.sleep_mix==0.0 and view.quiet_time()==0.0,"long hold stays awake")
		check(view.strikes==[{},{}],"long hold no repeated lift")
		if not precise:
			check(anonymous_clean(),"still private")
		packet([release])
		check(not view.anonymous_held and view.held.is_empty() and view.mouse_buttons==0,"release")
		tick(4.999)
		check(view.idle_stage()==0,"release start")
		tick(.001)
		check(view.idle_stage()==1,"release clock")
	reset()
	packet([mouse|64])
	tick(4.999)
	check(view.idle_stage()==0,"wheel not yet idle")
	tick(.001)
	check(view.idle_stage()==1,"no extra mouse tail time")
	reset()
	packet([14,1])
	packet([14|View.RELEASE])
	tick(.7)
	check(view.quiet_time()==0.0,"chord still held")
	packet([1|View.RELEASE])
	tick(.02)
	check(absf(view.quiet_time()-.02)<.00001,"last release")

func wakes(precise: bool) -> void:
	var mouse: int=app.TypingInput.MOUSE_PACKET
	for x in [5.,20.,60.,180.,300.]:
		reset()
		view.last_activity=-x
		tick(1.6)
		packet([14])
		tick(.0561)
		var goal: Vector2=view.key_contact(view.key_map[14],0) if precise else view.rhythm_targets[0]
		check(view.idle_stage()==0 and view.sleep_mix<.7 and view.contacts[0].distance_to(goal)<.01,"wake contact "+str(x))
		check(not view.strikes[0].is_empty(),"first strike visible")
		if not precise:
			check(anonymous_clean(),"private wake")
		packet([14|View.RELEASE])
		tick(.65)
		check(view.chicken_nap==0 and view.sleep_mix==0 and view.cloud_fold==0 and view.idle_lift==0,"no second nap")
	for flags in [1,4,64,128]:
		bed()
		packet([mouse|flags])
		tick(.0561)
		check(view.idle_stage()==0 and view.mouse_engaged() and view.mouse_mix>.7 and view.sleep_mix<.70,"pointer wake")
		if flags in [64,128]:
			check(view.wheel_until>view.clock and view.wheel_direction==(1.0 if flags==64 else -1.0),"wheel retained")
		else:
			check(view.mouse_buttons==(1 if flags==1 else 2),"button retained")
		tick(.16)
		check(view.contacts[1].distance_to(view.mouse_contact())<1.0 and view.sleep_mix==0.0,"pointer target")
	bed()
	packet([mouse|1,14])
	tick(.0561)
	check(view.contacts[0].y>155 and view.mouse_mix>.7 and view.mouse_buttons==1 and view.sleep_mix<.7,"simultaneous wake")
	if not precise:
		check(anonymous_clean(),"no key content")
	bed()
	view.advance(.045,CENTER+Vector2(5,0),low)
	check(view.idle_stage()==0 and view.sleep_mix<.8,"motion wake")
	bed()
	packet([14,14|View.RELEASE])
	tick(.0561)
	check(not view.strikes[0].is_empty() and view.contacts[0].y>155,"short tap")

func desktop(power: bool) -> void:
	reset()
	var surface: Control=app.desktop_view
	var samples:=0
	var peak_error:=0.0
	for i in 9060:
		var old: float=view.clock
		surface.advance_typing_frame(1.0/30.0,CENTER,power,false)
		if view.clock!=old:
			samples+=1
		var wall:=float(i+1)/30.0
		peak_error=maxf(peak_error,absf(wall-view.clock))
		if i in [149,599,1799,5399,8999]:
			check(view.idle_stage()==CUTS.find(roundf(wall))+1,"desktop threshold "+str(wall))
	check(peak_error<.081,"bounded idle sampling")
	check(view.sleep_mix==1.0 and view.idle_stage()==5,"desktop asleep")
	check(samples<5000 if power else samples==9060,"idle draw budget")
	traces.append({"actor":view.actor_id,"power":power,"ticks":9060,"updates":samples,"max_buffer":peak_error})
	surface.overlay_visual_elapsed=.078
	packet([14,14|View.RELEASE])
	surface.advance_typing_frame(.045,CENTER,power,false)
	check(not view.strikes[0].is_empty() and view.contacts[0].y>145.0,"idle debt excluded")
	surface.advance_typing_frame(.012,CENTER,power,false)
	check(not view.strikes[0].is_empty() and view.contacts[0].y>155,"first contact")
	bed()
	packet([14,14|View.RELEASE])
	surface.advance_typing_frame(.2,CENTER,power,false)
	check(not view.strikes[0].is_empty() and view.contacts[0].y>155,"long initial frame")
