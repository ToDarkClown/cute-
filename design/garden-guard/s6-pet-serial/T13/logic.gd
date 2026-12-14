extends SceneTree
## Synthetic packets through the normal dispatch. No subscription, key data
## or text in the result: only static case names, counts and pose metrics.
const App := preload("res://scenes/garden_guard/app.tscn")
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Cue := View.KeyCue
const CENTER := Vector2(135,135)
const IDS := ["claude","fog","deepseek"]
const END := View.RELEASE
var app: Node
var view: Control
var checks := 0
var errors := []
var traces := []
var reduced := false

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
	view=app.desktop_view.typing_view
	var camp: Dictionary=app.model.state.camp.duplicate(true)
	check(app.typing_input.worker==null,"no live input")
	check(view.key_map[28].id=="enter" and view.key_map[14].id=="bs" and view.key_map[31].id=="s","current key map")
	check(view.key_map[29].id=="lctrl" and view.key_map[157].id=="lctrl","current modifiers")
	for actor in IDS:
		check(app.select_typing_companion(actor) and view.actor_id==actor,"selection")
		app.set_typing_key_feedback(true)
		impact()
		erase_run()
		nod()
		recover()
		privacy()
		check(app.model.state.camp==camp and app.typing_input.worker==null,"no state change or listener")
		packet([28])
		check(view.key_cue.kind==Cue.IMPACT,"reaction before switch")
	app.switch_mode("pet")
	app.switch_mode("typing")
	view=app.desktop_view.typing_view
	check(empty() and view.held.is_empty(),"new session")
	var f:=FileAccess.open(args[0].path_join("result.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":checks,"failures":errors,"traces":traces},"\t"))
	f.close()
	print("T13 logic ",checks," traces ",traces.size()," errors ",errors)
	quit(0 if errors.is_empty() else 1)

func packet(seq: Array) -> void:
	app.dispatch_typing_events(PackedInt32Array(seq))

func tap(code: int) -> void:
	packet([code,code|END])

func reset(low:=false) -> void:
	reduced=low
	app.clear_typing_feedback()
	view.advance(0.0,CENTER,reduced)
	check(empty(),"clean reset")

func tick(span: float) -> void:
	var count:=maxi(1,ceili(span/.0166667))
	for i in count:
		view.advance(span/count,CENTER,reduced)

func empty() -> bool:
	var c=view.key_cue
	return c.kind==Cue.NONE and c.started<0 and c.ready<0 and c.run==0 and c.deadline<0 and c.drop==0 and c.squash==0 and c.tilt==0 and not c.blink

func impact() -> void:
	reset()
	packet([28])
	var c=view.key_cue
	check(c.kind==Cue.IMPACT and view.strike_sequence==1,"first edge")
	tick(.0561)
	check(c.drop>2.8 and c.squash>.05 and c.tilt==0,"contact emphasis")
	var tip: Vector2=view.rendered_paw_tip(0,view.live_body_transform())
	var drift:=tip.distance_to(view.key_contact(view.key_map[28],0))
	check(drift<1.60,"first impact tip")
	traces.append({"actor":view.actor_id,"pose":"contact","delta":drift,"drop":c.drop})
	tick(.09)
	check(c.drop< -1.45 and c.squash<0,"subtle rebound")
	for i in 32:
		packet([28])
		tick(.05)
		check(view.strike_sequence==1 and c.ready==(Cue.COOLDOWN if view.clock<Cue.COOLDOWN else -1.0),"no repeat")
	check(c.kind==Cue.NONE,"no repeat after cooldown")
	packet([28|END])
	packet([28])
	check(c.kind==Cue.IMPACT and view.strike_sequence==2,"new down")
	reset()
	tap(28)
	tick(.31)
	for i in 4:
		tap(28)
		tick(.1)
		check(c.kind==Cue.NONE,"cooldown")
	check(view.strike_sequence==5,"ordinary beats preserved")
	tick(.05)
	tap(28)
	check(c.kind==Cue.IMPACT,"ready")
	tick(.6)
	check(c.kind==Cue.NONE and c.ready>view.clock,"pose cleared during cooldown")
	tick(.175)
	check(empty(),"cooldown timestamp cleared")
	tap(28)
	view.advance(.6,CENTER,false)
	check(empty(),"single excess frame clears")

func erase_run() -> void:
	reset()
	var c=view.key_cue
	for i in 2:
		tap(14)
		tick(.135)
		check(c.kind==Cue.NONE and c.run==i+1,"count")
	tap(14)
	tick(.176)
	check(c.kind==Cue.PUZZLED and c.tilt< -.14 and c.drop< -1.3,"third distinct edge")
	traces.append({"actor":view.actor_id,"pose":"cock","tilt":c.tilt,"drop":c.drop})
	var first: float=c.ready
	for i in 18:
		tap(14)
		tick(.13)
		check(c.ready==(first if view.clock<first else -1.0) and c.run==4,"one per run")
	tick(.4)
	check(c.run==0 and c.kind==Cue.NONE and c.tilt==0,"forget run")
	for middle in [[1,1|END],[511,511|END],[app.TypingInput.MOUSE_PACKET|64],[]]:
		reset()
		tap(14)
		tick(.11)
		tap(14)
		tick(.11)
		if middle.is_empty():
			tick(.34)
		else:
			packet(middle)
		tap(14)
		check(c.run==1 and c.kind==Cue.NONE,"run interrupted")
	reset()
	packet([14])
	for i in 21:
		packet([14])
		tick(.081)
		check(c.kind==Cue.NONE and view.strike_sequence==1,"held is one edge")
	packet([14|END])
	reset()
	packet([14,14|END,14,14|END,14,14|END])
	check(c.kind==Cue.PUZZLED and view.strike_sequence==3,"one packet batch")

func nod() -> void:
	var c=view.key_cue
	for ctrl in [29,157]:
		for batched in [false,true]:
			reset()
			if batched:
				packet([ctrl,31,31|END,ctrl|END])
			else:
				packet([ctrl])
				tick(.08)
				check(c.kind==Cue.NONE,"modifier alone")
				packet([31])
			check(c.kind==Cue.NOD,"both modifiers")
			tick(.17)
			check(c.drop>5.2 and c.blink and c.squash>.03,"nod apex")
			if not batched:
				traces.append({"actor":view.actor_id,"pose":"dip","drop":c.drop})
				for i in 15:
					packet([31])
					tick(.073)
					check(c.ready<.85 and view.strike_sequence==2,"held chord once")
				packet([31|END,ctrl|END])
			tick(.46)
			check(c.kind==Cue.NONE and not c.blink and c.drop==0,"nod rests")
	for seq in [[31],[31,29],[29,29|END,31],[29,30,31],[29,42,31],[29,54,31],[29,56,31],[29,184,31],[29,219,31],[29,220,31],[29,44],[29,28],[29,14],[42,28],[156]]:
		reset()
		packet(seq)
		tick(.17)
		check(empty(),"not eligible")
	reset()
	packet([29,157,29|END,31])
	check(c.kind==Cue.NOD,"other ctrl remains down")
	reset()
	tap(28)
	tick(.12)
	packet([29,31,29|END,31|END])
	tick(.7)
	check(c.kind==Cue.NONE and view.strike_sequence==3,"no deferred feedback")

func recover() -> void:
	var surface: Control=app.desktop_view
	for low_power in [true,false]:
		reset()
		view.last_activity=-297.0
		tick(4.0)
		check(view.sleep_mix==1.0,"asleep")
		surface.typing_cursor=CENTER
		surface.overlay_visual_elapsed=.07
		tap(28)
		surface.advance_typing_frame(.19,CENTER,low_power,false)
		var tip: Vector2=view.rendered_paw_tip(0,view.live_body_transform())
		check(view.key_cue.drop>2.8 and view.sleep_mix<.7 and tip.distance_to(view.key_contact(view.key_map[28],0))<1.6,"first hit with idle debt")
		tick(.55)
		check(view.sleep_mix==0 and view.key_cue.kind==Cue.NONE and view.strikes==[{},{}],"awake")
	reset()
	packet([29,31])
	tick(.16)
	app.typing_listening=true
	app.sync_typing_input(false)
	check(empty() and view.held.is_empty() and view.bubbles.is_empty() and app.typing_rhythm_held.is_empty(),"stop")
	tap(31)
	check(empty(),"no stale modifier")

func privacy() -> void:
	for low in [false,true]:
		reset(low)
		packet([29,31])
		tick(.163)
		check(empty() if low else view.key_cue.blink,"motion setting")
		app.set_typing_key_feedback(false)
		check(not view.key_feedback and empty(),"permission revoked")
		for seq in [[28,28|END],[14,14|END,14,14|END,14,14|END],[29,31],[31,29],[31|END,29|END]]:
			packet(seq)
			tick(.158)
			check(empty() and view.flashes.is_empty() and view.held.is_empty() and view.held_keycaps.is_empty() and view.bubbles.is_empty(),"anonymous")
			view.feed(PackedInt32Array(seq))
			check(empty() and view.held.is_empty(),"guarded view")
		packet([29])
		check(view.anonymous_held and empty(),"anonymous boolean only")
		app.set_typing_key_feedback(true)
		tap(31)
		check(empty() and app.typing_rhythm_held.is_empty(),"permission restored without stale state")
	reset(true)
	for seq in [[28,28|END],[14,14|END,14,14|END,14,14|END],[29,31]]:
		packet(seq)
		tick(.165)
		check(empty() and view.bubbles.is_empty(),"low motion")
	reset()
	packet([29,31])
	view.advance(.16,CENTER,true)
	check(empty(),"low motion mid nod")
	reset()
