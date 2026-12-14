extends SceneTree
## User entry through the real companion selection and dispatch methods.
## Headless, isolated profile. Only fixed synthetic events. No global listener.
const App := preload("res://scenes/garden_guard/app.tscn")
const CENTER := Vector2(135,135)
const REST := 0
const TAP := 1
const FLOW := 2
const FAST := 3
var app: Node
var view: Control
var checks := 0
var errors := []
var traces := []
var precise := true
var hz := 60
var folder: String

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks+=1
	if not ok and errors.size()<24:
		errors.append(str(view.actor_id)+":"+str(precise)+":"+why)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--test-user") or DisplayServer.get_name()!="headless":
		quit(2)
		return
	folder=args[0]
	app=App.instantiate()
	root.add_child(app)
	while app.startup_restoring:
		await process_frame
	app.model.state.profile.unlocked.append_array(["deepseek","fog"])
	app.switch_mode("typing")
	view=app.desktop_view.typing_view
	for actor in ["claude","fog","deepseek"]:
		check(app.select_typing_companion(actor) and view.actor_id==actor,"selection")
		check(view.cadence.phase==REST and view.cadence.lean==0.0,"actor transition")
		for enabled in [true,false]:
			precise=enabled
			app.set_typing_key_feedback(precise)
			check(view.key_feedback==precise and view.cadence.last<0.0,"feedback switch reset")
			for speed in [30,60,120]:
				hz=speed
				speeds()
			hz=60
			boundaries()
			repeats()
			pointer()
			motion()
			if not enabled:
				check(private_trace(0)==private_trace(1),"anonymous input invariant")
			begin()
			series(.082,17)
			check(view.cadence.phase==FAST and view.cadence.lean>.85,"prime a live switch")
	app.clear_typing_feedback()
	check(view.cadence.phase==REST and view.cadence.lean==0.0,"clear on exit")
	var out:=FileAccess.open(folder.path_join("result.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":checks,"failures":errors,"traces":traces},"\t"))
	out.close()
	print("T11 app logic ",checks," traces ",traces.size()," errors ",errors)
	quit(0 if errors.is_empty() else 1)

func tick(span: float,low:=false) -> void:
	var frames:=maxi(1,ceili(span*hz))
	for i in frames:
		view.advance(span/frames,CENTER,low)

func begin() -> void:
	app.clear_typing_feedback()
	tick(.2)

func packet(sequence: Array) -> void:
	app.dispatch_typing_events(PackedInt32Array(sequence))

func tap(index: int) -> void:
	var synthetic:=14 if index%2==0 else 1
	packet([synthetic,synthetic|view.RELEASE])

func private_clear() -> bool:
	if not view.held.is_empty() or not view.held_keycaps.is_empty() or not view.bubbles.is_empty() or not view.flashes.is_empty():
		return false
	for s: Dictionary in view.strikes:
		if not s.is_empty() and (not s.key.is_empty() or s.scan!=-1):
			return false
	return true

func series(period: float, count: int, expected:=-1) -> void:
	for i in count:
		tap(i)
		tick(period)
		if expected>=0:
			check(view.cadence.phase==expected,"steady phase")
		if not precise:
			check(private_clear(),"no anonymous identity")

func speeds() -> void:
	begin()
	var c=view.cadence
	var item:={"actor":view.actor_id,"precise":precise,"hz":hz}
	tap(0)
	check(c.phase==TAP,"isolated tap")
	tick(.0561)
	check(view.contacts[0]!=view.rest_hands[0] and c.lean==0.0,"isolated strike")
	tick(.065)
	check(view.strikes[0].is_empty(),"isolated recovery")
	tick(.56)
	check(c.phase==REST,"pause")
	series(.22,8)
	check(c.phase==FLOW and absf(c.lean-.30)<.01,"normal")
	var extrema:=Vector2.ZERO
	for i in 4:
		var hand: int=i%2 if precise else view.next_rhythm_hand
		tap(i)
		tick(.0561)
		var aim: Vector2=view.key_contact(view.key_map[14 if hand==0 else 1],hand) if precise else view.rhythm_targets[hand]
		check(view.contacts[hand].distance_to(aim)<.001,"preserve contact time")
		check((c.roll<-.1 if hand==0 else c.roll>.1),"alternate on actual side")
		extrema[hand]=c.roll
		tick(.1639)
	item["flow_roll"]=[extrema.x,extrema.y]
	var peak:=0.0
	var start: float=view.clock
	var transition:=-1.0
	for i in 28:
		var hand: int=i%2 if precise else view.next_rhythm_hand
		tap(i)
		if transition<0.0 and c.phase==FAST:
			transition=view.clock-start
		tick(.0561)
		peak=maxf(peak,absf(c.crest.value))
		check(view.contacts[hand].y>154.0,"fast real contact")
		check(c.lean>=0 and c.lean<=1.0 and absf(c.roll)<=1.0 and absf(c.crest.value)<.10,"bounded pose")
		tick(.0189)
	check(c.phase==FAST and c.lean>.94 and transition>=.12 and transition<1.3,"adapt to speed")
	item["flow_to_fast"]=snappedf(transition,.001)
	item["crest_peak"]=peak
	check(peak>.004 if view.actor_id=="deepseek" else peak==0.0,"crest owner")
	var last: float=c.lean
	var return_time:=-1.0
	for i in int(hz*1.25):
		tick(1.0/hz)
		if i>int(hz*.155):
			check(c.lean<=last+.00001,"relax monotonic")
			check(view.strikes==[{},{}],"no replay")
		last=c.lean
		if return_time<0.0 and c.lean==0.0:
			return_time=float(i+1)/hz
	item["settled_after_last_tap"]=snappedf(return_time+.075,.001)
	check(return_time>=.4 and return_time<=1.2 and c.phase==REST,"coast reset")
	check(c.roll==0.0 and c.crest.value==0.0 and c.interval==0.0,"no tail")
	traces.append(item)

func boundaries() -> void:
	begin()
	var c=view.cadence
	series(.47,6,TAP)
	series(.219,8)
	check(c.phase==FLOW,"establish flow")
	series(.37,8,FLOW) # 2.70/s stays above the exit rate
	series(.155,12,FLOW) # 6.45/s below the fast entry rate
	series(.074,16)
	check(c.phase==FAST,"fast entry")
	series(.155,12,FAST) # same 6.45/s stays above the fast exit rate
	series(.21,8)
	check(c.phase==FLOW,"fast exit")
	series(.49,6)
	check(c.phase==TAP,"flow exit")
	begin()
	series(.03,12,TAP)
	tick(.7)
	check(c.phase==REST and c.lean==0.0,"short burst never creates a delayed lean")
	begin()
	for i in 90:
		tap(0)
		tick(.012)
		check(view.strikes.size()==2 and view.bubbles.size()<=4,"bounded rapid input")
	check(c.phase==FAST,"same side cadence")
	tick(.13)
	check(view.strikes==[{},{}] and view.held.is_empty(),"rapid stop")
	tick(.29)
	check(view.bubbles.is_empty() and view.flashes.is_empty(),"no stale keycaps")
	begin()
	var batch: Array=[]
	for i in 48:
		var k:=14 if i%2==0 else 1
		batch.append_array([k,k|view.RELEASE])
	packet(batch)
	check(c.phase==TAP and c.interval==0.0,"chord is one instant")
	tick(.13)
	check(view.strikes==[{},{}],"batch does not queue")

func repeats() -> void:
	begin()
	packet([14])
	var sample: float=view.strikes[0].start
	for i in 45:
		packet([14])
		tick(.03)
		check(view.strikes[1].is_empty(),"repeat no alternate")
		if i<3:
			check(view.strikes[0].start==sample,"no restarted press")
		elif i>5:
			check(view.strikes[0].is_empty(),"no re-lift")
			if precise:
				check(view.contacts[0].distance_to(view.key_contact(view.key_map[14],0))<.01,"held cap")
			else:
				check(private_clear() and view.contacts[0]==view.rest_hands[0],"anonymous held")
		check(view.cadence.phase<=TAP,"no false burst")
	packet([14|view.RELEASE])
	tick(.37)
	check(view.cadence.phase==REST and view.held.is_empty() and app.typing_rhythm_held.is_empty(),"held clears")

func pointer() -> void:
	begin()
	var mouse: int=app.TypingInput.MOUSE_PACKET
	packet([mouse|1])
	tick(.25)
	for i in 15:
		tap(0)
		tick(.0561)
		check(view.mouse_engaged() and view.contacts[1].distance_to(view.mouse_contact())<.01,"pointer parked")
		check(view.strikes[1].is_empty() and not view.strikes[0].is_empty(),"one hand typing")
		if not precise:
			check(private_clear(),"anonymous mixed")
		tick(.0689)
	check(view.cadence.phase==FAST,"mixed cadence")
	# More taps than a single left paw can represent: the pointer is
	# never stolen, and old strikes are not queued for later replay.
	for i in 36:
		tap(0)
		tick(.032)
		check(view.strikes[1].is_empty() and view.contacts[1].distance_to(view.mouse_contact())<.01,"pointer during burst")
	tick(.126)
	check(view.strikes==[{},{}],"no pending pointer beats")
	packet([mouse|2,mouse|64])
	check(view.wheel_direction>0 and view.mouse_buttons==0,"wheel up")
	packet([mouse|128])
	check(view.wheel_direction<0,"wheel down")
	tick(1.2)
	check(view.cadence.phase==REST,"wheel not a key")
	for i in 18:
		packet([mouse|1,mouse|2])
		tick(.07)
	check(view.cadence.phase==REST and view.cadence.lean==0.0,"mouse only")

func motion() -> void:
	begin()
	series(.085,15)
	check(view.cadence.phase==FAST,"before reduced")
	tick(.02,true)
	for i in 18:
		tap(i)
		tick(.07,true)
		check(view.cadence.phase==REST and view.cadence.roll==0.0 and view.cadence.lean==0.0 and view.cadence.crest.value==0.0,"reduced pose")
	tick(.14)
	check(view.cadence.phase==REST,"no delayed replay after reduced")
	series(.095,15)
	view.advance(.6,CENTER,false)
	check(view.cadence.phase==REST and view.strikes==[{},{}],"frame gap reset")
	begin()
	series(.075,17)
	tick(25.9)
	check(view.sleep_mix==0.0 and view.cadence.lean==0.0,"sleep duration unchanged")
	tick(.57)
	check(view.sleep_mix==1.0,"asleep")
	var hand: int=0 if precise else view.next_rhythm_hand
	tap(0)
	tick(.0561)
	check(view.sleep_mix<1.0 and view.contacts[hand].y>155 and view.cadence.phase==TAP,"wake contact")

func private_trace(offset: int) -> Array:
	begin()
	var result: Array=[]
	for i in 20:
		tap(i+offset)
		tick(.093)
		check(private_clear(),"anonymous filters labels")
		result.append([view.cadence.phase,view.cadence.lean,view.cadence.roll,view.contacts.duplicate()])
	return result
