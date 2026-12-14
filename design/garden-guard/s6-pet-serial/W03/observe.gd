extends "../P11/observe.gd"
## The only source is our synthetic signed rectangles, or one private empty
## unfocusable test window. Never start the hotkey or typing capture workers.
const Side = preload("../W01/rectangles.gd")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var packet := {}
var seq := 0
var sent := 0.0
var breaks := []
var finished := []
var refusals := []
var records := []
var segments := []

func scenario(actor := "claude",policy := "screen",size := 1.0) -> void:
	settings.pet_low_power=false
	app.companion_window.size=Vector2i(236,200)
	reset_case(actor,policy,"natural",false)
	if DisplayServer.get_name()=="headless":
		desk.area=Rect2i(-2632,-603,2600,1500)
		app.companion_window.size=Vector2i(Vector2(236,200)*size)
		app.companion_window.position=desk.area.get_center()-app.companion_window.size/2
		app.pet_anchor=app.desktop_foot()
	for key in pet.scheduled:
		pet.scheduled[key]=INF
	pet.remaining=5
	pet.activity_seconds.explore=0
	check(pet.window_glance==null and app.boss_key.runner.is_empty() and app.typing_input.worker==null,"no provider or external workers")

func due_walk() -> void:
	pet.remaining=0
	pet.scheduled.walk=0

func frame(side: int, dist: int, obstacle := Rect2i()) -> Dictionary:
	var w: Window=app.companion_window
	var scale: float=app.desktop_view.window_factor()
	var shape:=Side.actor(w.size,pet.CANVAS,pet.foot(),pet.fit.body)
	var gap: int=shape.gap
	var target:=Rect2i(0,roundi(app.desktop_foot().y)-156,245,208)
	target.position.x=w.position.x+(w.size.x+gap+dist if side>0 else -gap-dist-target.size.x)
	var items:=[{"id":1,"kind":"window","rect":target}]
	var avoid:=[]
	if obstacle.has_area():
		items.append({"id":2,"kind":"avoid","rect":obstacle})
		avoid.append(obstacle)
	var plan:=Side.propose(desk.area,items,1,9,app.desktop_foot(),shape)
	if not plan.ok or plan.side not in ["left","right"]:
		return {}
	seq+=1
	sent=pet.clock
	return {"authorized":true,"clear":true,"stable":true,"kind":"window","state":"normal","sequence":seq,
		"issued_ms":Time.get_ticks_msec(),"id":1,"revision":9,"target":target,"work":desk.area,
		"canvas":plan.canvas,"avoid":avoid}

func renew() -> void:
	if pet.window_glance!=null and pet.clock-sent>=.47:
		seq+=1
		packet.sequence=seq
		packet.issued_ms=Time.get_ticks_msec()
		sent=pet.clock
		check(pet.offer_window_snapshot(packet),"stable refresh")

func launch(side := 1, dist := 66) -> bool:
	packet=frame(side,dist)
	if packet.is_empty() or not pet.offer_window_snapshot(packet):
		check(false,"controlled pose refused "+pet.actor+"/"+str(app.companion_window.visible)+"/"+str(pet.WindowGlance.permitted(pet)))
		return false
	due_walk()
	tick(DT)
	check(pet.state=="desk_travel" and pet.window_glance!=null and pet.window_glance.engaged,"scheduled walk admission")
	return pet.window_glance!=null

func chain(actor: String, policy: String, side: int, scale: float) -> void:
	scenario(actor,policy,scale)
	var start: Vector2=app.desktop_foot()
	var anchor_before=app.pet_anchor
	var before:=balance()
	var extent:=roundi(56*scale)
	if not launch(side,extent):
		return
	var moved:=0
	var path:=0.0
	var at:=start
	var peak:=0.0
	var settled:=0
	var escaped:=false
	var walked:=true
	var stable:=true
	var laid_out:=true
	var protected: Rect2i=packet.target.grow(ceili(8*scale))
	for i in 850:
		renew()
		tick(DT)
		var point: Vector2=app.desktop_foot()
		var canvas:=Rect2i(app.companion_window.position,app.companion_window.size)
		escaped = escaped or not desk.area.encloses(canvas) or canvas.intersects(protected) or not app.pet_can_reach(point)
		if point!=at:
			moved+=1
			path+=point.distance_to(at)
			if pet.state=="desk_travel" and actor!="fog" and pet.motion.body.animation!=pet.walk_clip():
				walked=false
			at=point
		if pet.state=="desk_glance":
			settled+=1
			peak=maxf(peak,-side*pet.motion.deformation_root.rotation)
			stable=stable and canvas==packet.canvas and pet.facing==side
			laid_out=laid_out and pet.motion.body.flip_h==(side<0 if actor=="claude" else side>0)
		if pet.state=="idle":
			break
	var label:=actor+"/"+policy+"/"+str(side)+"/"+str(scale)
	check(peak>.09 and moved>=12 and absf(extent-path)<.1 and walked,label+" walk, look and direction")
	check(settled>=60 and settled<=64 and stable and laid_out and not escaped,label+" reserved side and foot")
	check(app.pet_anchor==anchor_before and balance()==before and pet.state=="idle" and pet.window_glance==null,label+" no state or reward drift")
	check(not pet.desk_manual and pet.desk_route_points.is_empty() and pet.desk_goal==Vector2.ZERO and is_zero_approx(pet.motion.deformation_root.rotation),label+" no leftover geometry or pose")
	check(not pet.offer_window_snapshot(frame(side,extent)),"cannot immediately follow again")
	finished.append({"id":label,"path":path,"steps":moved,"look_steps":settled,"radians":peak,"safe":not escaped,"same_foot":stable})

func stop_case(kind: String,look: bool) -> void:
	scenario()
	if not launch():
		return
	for i in 260:
		renew()
		tick(DT)
		if (not look and i==17) or (look and pet.state=="desk_glance" and pet.remaining<1.08):
			break
	check(pet.state==("desk_glance" if look else "desk_travel"),kind+" intervention stage")
	var before: Vector2=app.desktop_foot()
	var next:=packet.duplicate(true)
	next.sequence+=1
	next.issued_ms=Time.get_ticks_msec()
	match kind:
		"closed": pet.revoke_window_snapshot()
		"moved":
			next.target.position.x+=15
			next.canvas.position.x+=15
			pet.offer_window_snapshot(next)
		"maximized":
			next.state="maximized"
			pet.offer_window_snapshot(next)
		"covered":
			next.clear=false
			pet.offer_window_snapshot(next)
		"generation":
			next.revision+=1
			pet.offer_window_snapshot(next)
		"expired","duplicate":
			for i in 40:
				if kind=="duplicate" and pet.window_glance!=null:
					pet.offer_window_snapshot(packet)
				tick(DT)
				if pet.window_glance==null: break
				before=app.desktop_foot()
		"hidden": pet.advance(DT,false,true)
		"press": pet.advance(DT,true,false)
		"focus": pet.life.mode="focus"
		"low": settings.pet_low_power=true
		"reduced": settings.reduced_motion=true
		"locked": settings.pet_locked=true
		"fixed": settings.pet_range="fixed"
		"quiet": pet.life.activity="quiet"
		"sleep": camp.sleep=true
		"typing": app.model.state.mode="typing"
		"desktop": desk.area.position.x-=4
		"furniture": desk.layout_revision+=1
		"drag": app.desktop_view.dragging=true
		"moved_self":
			app.companion_window.position+=Vector2i(-20,-15)
			before=app.desktop_foot()
		"wall_clock":
			pet.window_glance.received_ms-=751
		"menu": app.companion_menu.visible=true
	if kind not in ["hidden","press","expired","duplicate"]:
		pet.advance(DT,false,false)
	if kind=="typing": app.model.state.mode="pet"
	if kind=="drag":app.desktop_view.dragging=false
	if kind=="menu":app.companion_menu.visible=false
	check(pet.window_glance==null and pet.state=="idle" and pet.desk_goal==Vector2.ZERO and pet.desk_route_points.is_empty(),kind+" revoked")
	check(is_zero_approx(pet.motion.deformation_root.rotation) and app.desktop_foot()==before,kind+" no passive movement")
	breaks.append({"why":kind,"looking":look,"stopped":pet.window_glance==null})

func fallback() -> void:
	scenario()
	due_walk()
	tick(DT)
	var normal: Vector2=pet.desk_goal
	check(pet.state=="desk_travel" and pet.window_glance==null,"no provider keeps ordinary stroll")
	for why in ["unapproved","stale","unknown","unsteady","icon","above","negative_size","overlap","wrong_screen","blocked_route","remove"]:
		scenario()
		var x:=frame(1,74)
		match why:
			"unapproved": x.authorized=false
			"stale": x.issued_ms-=1000
			"unknown": x.clear=false
			"unsteady": x.stable=false
			"icon": x.kind="icon"
			"above": x.canvas.position.y-=210
			"negative_size": x.target.size.x=-1
			"overlap": x.avoid=[x.canvas]
			"wrong_screen": x.work.position.y-=1
			"blocked_route": x.avoid=[Rect2i(app.companion_window.position+Vector2i(15,35),Vector2i(28,55))]
			"remove": x={}
		var accepted: bool=pet.offer_window_snapshot(x)
		check(accepted==(why=="blocked_route"),why+" admission boundary")
		due_walk()
		tick(DT)
		check(pet.window_glance==null and pet.desk_goal==normal,why+" original wander unchanged")
		refusals.append(why)
	scenario("claude","nearby")
	check(pet.offer_window_snapshot(frame(1,225)),"outside radius held for reachability check")
	due_walk()
	tick(DT)
	check(pet.window_glance==null and app.pet_can_reach(pet.desk_goal),"no autonomous radius extension")
	prepare_piece("plant","claude","screen",-1,72)
	var x:=frame(1,60)
	check(pet.offer_window_snapshot(x),"plant setup")
	tick(DT)
	check(pet.interaction_id=="plant" and pet.window_glance==null,"furniture priority")
	check(not pet.offer_window_snapshot(x),"active interaction protected")
	prepare_piece("plant","claude","screen",-1,72)
	pet.scheduled.furniture=INF
	if launch():
		for i in 11: tick(DT)
		tap("plant")
		check(pet.desk_manual and pet.interaction_id=="plant" and pet.window_glance==null and until("desk_observe"),"manual takes over")
	scenario()
	pet.offer_window_snapshot(frame(1,73))
	pet.revoke_window_snapshot()
	check(pet.window_glance==null and pet.state=="idle","external revoke discards pending wish")

func simulate() -> void:
	for actor in ACTORS:
		for policy in ["nearby","screen"]:
			for sign_x in [-1,1]:
				for factor in [.5,1.0,1.25,2.0]:
					chain(actor,policy,sign_x,factor)
		await process_frame
	for key in ["closed","moved","maximized","covered","generation","expired","duplicate","hidden","press","focus","low","reduced","locked","fixed","quiet","sleep","typing","desktop","furniture","drag","moved_self","wall_clock","menu"]:
		stop_case(key,false)
		stop_case(key,true)
	await process_frame
	fallback()
	check(finished.size()==128 and breaks.size()==46 and refusals.size()==11,"all cases recorded")
	result={"finished":finished,"cancelled":breaks,"fallback":refusals}

func sample_card(bounds: Rect2i) -> Window:
	var card:=Window.new()
	card.visible=false
	card.force_native=true
	card.transparent=true
	card.transparent_bg=true
	card.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	card.content_scale_size=bounds.size
	card.borderless=true
	card.unfocusable=true
	card.unresizable=true
	card.transient=false
	card.position=bounds.position
	card.size=bounds.size
	card.title=""
	app.add_child(card)
	for line in [[Rect2i(0,0,245,208),"ebe9da"],[Rect2i(0,0,245,26),"446461"],[Rect2i(10,10,6,6),"f4d38d"],[Rect2i(23,10,6,6),"a9d6ad"],[Rect2i(39,10,6,6),"e8ba9e"],[Rect2i(22,47,200,28),"c5d7c6"],[Rect2i(22,93,121,9),"d0d0b9"],[Rect2i(22,114,174,9),"d0d0b9"]]:
		var fill:=ColorRect.new()
		fill.mouse_filter=Control.MOUSE_FILTER_IGNORE
		fill.position=line[0].position
		fill.size=line[0].size
		fill.color=Color(line[1])
		card.add_child(fill)
	card.show()
	return card

func record_native() -> void:
	await clip(false)
	await clip(true)
	result={"frames":records,"segments":segments}

func clip(revoke: bool) -> void:
	scenario()
	await process_frame
	var start_i:=records.size()
	var side: int = -1 if revoke else 1
	var w: Window=app.companion_window
	var home: Vector2i=w.position
	var before:=balance()
	packet=frame(side,66)
	check(not packet.is_empty(),"native layout fits")
	if packet.is_empty():
		return
	var card:=sample_card(packet.target)
	await process_frame
	await RenderingServer.frame_post_draw
	var previous:=Rect2i(card.position,card.size)
	await create_timer(.47).timeout
	check(previous==packet.target and Rect2i(card.position,card.size)==previous and card.visible,"unmoved private window")
	packet.issued_ms=Time.get_ticks_msec()
	check(pet.offer_window_snapshot(packet),"stable private offer")
	due_walk()
	var left:=mini(home.x,card.position.x)-52
	var top:=mini(home.y,card.position.y)-18
	var board:=Rect2i(left,top,maxi(home.x+w.size.x,card.position.x+card.size.x)+52-left,260)
	var t0:=Time.get_ticks_usec()
	var next:=0.0
	var prior: String=""
	var watching:=-1.0
	var end:=-1.0
	var dropped:=-1.0
	var peak:=0.0
	var count:=0
	var safe:=true
	var home_ok:=false
	var focus_ok:=true
	var tag:="withdraw" if revoke else "look"
	var frames:=[]
	app.desktop_view.set_process(true)
	while true:
		await RenderingServer.frame_post_draw
		var t:=(Time.get_ticks_usec()-t0)/1000000.0
		if t>9 or (end>=0 and t-end>.65):break
		if pet.state=="desk_glance" and watching<0:
			watching=t
			app.remember_window()
			home_ok=settings.pet_window.position==[home.x,home.y]
		if revoke and dropped<0 and watching>=0 and t-watching>=.51:
			# Move only the blank fixture. Immediately rescind the test lease.
			card.position+=Vector2i(-27,9)
			pet.revoke_window_snapshot()
			dropped=t
		if pet.window_glance!=null and pet.clock-sent>=.47:
			if not card.visible or card.mode!=Window.MODE_WINDOWED or Rect2i(card.position,card.size)!=previous:
				pet.revoke_window_snapshot()
			else:
				renew()
		if t>.12 and pet.state=="idle" and end<0:end=t
		if t<next and prior==pet.state:continue
		prior=pet.state
		next=t+.043
		var rect:=Rect2i(w.position,w.size)
		safe=safe and not rect.intersects(Rect2i(card.position,card.size).grow(8)) and desk.area.encloses(rect)
		focus_ok=focus_ok and w.unfocusable and card.unfocusable and not w.has_focus() and not card.has_focus()
		var body:=w.get_texture().get_image()
		var backdrop:=card.get_texture().get_image()
		if body==null or backdrop==null or body.get_size()!=w.size or backdrop.get_size()!=card.size:
			check(false,"viewport invalid "+str([body.get_size() if body!=null else "null",w.size,backdrop.get_size() if backdrop!=null else "null",card.size]))
			break
		var tilt: float = pet.motion.deformation_root.rotation
		peak=maxf(peak,-side*tilt)
		if watching>=0:
			check(w.position==packet.canvas.position,"foot fixed at side")
		body.convert(Image.FORMAT_RGBA8)
		backdrop.convert(Image.FORMAT_RGBA8)
		var combined:=Image.create_empty(board.size.x,board.size.y,false,Image.FORMAT_RGBA8)
		combined.fill(Color("758a80"))
		combined.blend_rect(backdrop,Rect2i(Vector2i.ZERO,card.size),card.position-board.position)
		combined.blend_rect(body,Rect2i(Vector2i.ZERO,w.size),w.position-board.position)
		records.append({"s":t,"state":pet.state,"tilt":tilt,"delta":w.position-home,"card_delta":card.position-previous.position,"actor":pet.actor,
			"animation":pet.motion.body.animation,"index":pet.motion.body.frame,"looking":pet.window_glance!=null})
		frames.append(combined.save_png_to_buffer())
		count+=1
	app.desktop_view.set_process(false)
	card.hide()
	card.queue_free()
	await process_frame
	check(focus_ok and safe and home_ok,tag+" own windows: focus, clearance, home "+str([focus_ok,safe,home_ok]))
	check(watching>0 and peak>.09 and end>watching and pet.window_glance==null,tag+" complete motion")
	check((not revoke or (dropped>0 and end==dropped)) and is_zero_approx(pet.motion.deformation_root.rotation),tag+" controlled cleanup")
	check(before.coins==balance().coins and before.stock==balance().stock,"no reward")
	for i in frames.size():
		var f:=FileAccess.open(output.path_join("frame%04d.png"%(start_i+i)),FileAccess.WRITE)
		check(f!=null and f.store_buffer(frames[i]),"save viewport")
		f.close()
	segments.append({"actor":tag,"first":start_i,"last":records.size(),"frames":count,"focus_ok":focus_ok,"safe":safe,"home":home_ok,"peak":peak,
		"watching":watching,"ended":end,"dropped":dropped})

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size()<2:
		quit(2)
		return
	output = args[0].get_base_dir()
	var visible := DisplayServer.get_name()!="headless"
	if visible:
		root.unfocusable = true
		root.mode = Window.MODE_MINIMIZED
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	root.add_child(app)
	await process_frame
	camp = app.model.state.camp
	settings = app.model.state.settings
	settings.pet_scale = 1.0
	settings.pet_fullscreen_hide = false
	settings.pet_locked = false
	settings.pet_mute = true
	settings.global_mute = true
	settings.reduced_motion = false
	settings.pet_range = "screen"
	for actor in ACTORS:
		if actor not in app.model.state.profile.unlocked:
			app.model.state.profile.unlocked.append(actor)
	camp.pet_life.furniture.assign(PIECES.keys())
	if "bell_ball" not in camp.companion_affection.toys:
		camp.companion_affection.toys.append("bell_ball")
	app.switch_mode("pet",Vector2i(180,220))
	await process_frame
	await process_frame
	app.set_process(false)
	app.desktop_view.set_process(false)
	desk = app.desk_furniture
	pet = app.desktop_view.pet_life
	if visible:
		await record_native()
	else:
		await simulate()
	app.audio.stop_all()
	result.assertions = assertions
	result.failures = failures
	var f := FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify(result,"\t"))
	f.close()
	print("W03 ",assertions," checks; errors:",failures.slice(0,12)," matrix:",matrix.size()," gait:",gait.size())
	quit(0 if failures.is_empty() else 1)
