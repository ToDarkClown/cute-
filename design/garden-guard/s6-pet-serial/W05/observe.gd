extends "../W03/observe.gd"
## W05. The inherited harness instantiates the real app scene with no typing
## or boss-key worker. The provider is us: no live desktop or input source.
var from_list := {}
var pose_traces := []
var backoffs := []
var exits := []
var declined := []

func virtual_box(side: int, dist: int) -> Rect2i:
	var w: Window = app.companion_window
	var gap := ceili(32.0 * app.desktop_view.window_factor())
	var x := w.position.x+(w.size.x+gap+dist if side>0 else -gap-dist-126)
	return Rect2i(x,roundi(app.desktop_foot().y)-38,126,78)

func arrange(boxes: Array) -> Dictionary:
	var w: Window = app.companion_window
	var shape := Side.actor(w.size,pet.CANVAS,pet.foot(),pet.fit.body)
	shape.gap = ceili(32.0 * app.desktop_view.window_factor())
	var items := []
	var poses := []
	for i in boxes.size():
		items.append({"id":i+1,"kind":"icon","rect":boxes[i]})
	for i in boxes.size():
		var wish := Side.propose(desk.area,items,i+1,1,app.desktop_foot(),shape)
		poses.append(wish.canvas if wish.ok and wish.side in ["left","right"] else Rect2i())
	seq+=1
	sent=pet.clock
	return {"authorized":true,"clear":true,"stable":true,"kind":"icon","state":"normal","sequence":seq,
		"issued_ms":Time.get_ticks_msec(),"revision":1,"work":desk.area,"bounds":boxes,"poses":poses,
		"exposed":true,"visible":true,"complete":true,"pointer_local":Vector2i(12,-22),
		"synthetic_only":true,"real_icons":false}

func refresh() -> void:
	if pet.window_glance!=null and pet.clock-sent>=.47:
		seq+=1
		packet.sequence=seq
		packet.issued_ms=Time.get_ticks_msec()
		sent=pet.clock
		check(pet.offer_icon_snapshot(packet),"stable self fixture")

func begin_icon(boxes: Array, wanted:=1) -> bool:
	packet=arrange(boxes)
	var accepted: bool=pet.offer_icon_snapshot(packet)
	check(accepted,"icon admitted "+str([boxes,packet.poses,app.desktop_foot()]))
	if not accepted:
		return false
	check(pet.window_glance.station.id==wanted,"nearest safe side, not first item")
	due_walk()
	tick(DT)
	check(pet.window_glance!=null and pet.state=="desk_travel","scheduled walk only")
	return pet.window_glance!=null

func protected(boxes: Array) -> bool:
	var canvas:=Rect2i(app.companion_window.position,app.companion_window.size)
	var gap:=ceili(32.0*app.desktop_view.window_factor())
	if not desk.area.encloses(canvas):
		return false
	for b: Rect2i in boxes:
		if canvas.intersects(b.grow(gap)):
			return false
	return true

func still(label: String) -> void:
	check(pet.window_glance==null and pet.desk_goal==Vector2.ZERO and pet.desk_route_points.is_empty(),label+" route released")
	# An idle tick has already advanced the character's normal breathing.
	var size: Vector2=pet.motion.deformation_root.scale
	check(pet.state=="idle" and is_zero_approx(pet.motion.deformation_root.rotation) and is_equal_approx(size.x,1.0) and size.y>=.99999 and size.y<=1.00001+float(pet.config.breath),label+" idle at natural breath scale")

func behavior(who:String,scope:String,factor:float,side:int,phase:String) -> void:
	scenario(who,scope,factor)
	var origin: Vector2i=app.companion_window.position
	var home: Vector2=app.pet_anchor
	var before:=balance()
	var distance:=roundi(58.0*factor)
	var target:=virtual_box(side,distance)
	var other:=virtual_box(-side,roundi(83.0*factor))
	var bounds: Array=[other,target]
	var label:=who+"/"+scope+"/"+str(factor)+"/"+str(side)+"/"+phase
	if not begin_icon(bounds,2):
		return
	var seen:=0
	var shifted:=0
	var old:=0
	var leg:=0
	var recoil:=0
	var trigger:=-1
	var high:=-1.0
	var low:=1.0
	var safe:=true
	var step_ok:=true
	var stable:=true
	var aimed:=true
	for i in 900:
		refresh()
		tick(DT)
		var at: Vector2i=app.companion_window.position
		var amount: int=(at.x-origin.x)*side
		safe=safe and protected(bounds) and app.pet_can_reach(app.desktop_foot()) and at.y==origin.y
		if old!=amount:
			if who!="fog" and pet.state=="desk_travel":
				step_ok=step_ok and pet.motion.body.animation==pet.walk_clip()
			shifted+=1
			leg=maxi(leg,amount)
			if trigger>=0:
				recoil+=1
				stable=stable and amount<=old
			old=amount
		if pet.state=="desk_glance":
			seen+=1
			var tilt: float=pet.motion.deformation_root.rotation*side
			high=maxf(high,tilt)
			low=minf(low,tilt)
			aimed=aimed and pet.facing==side and at==packet.poses[1].position
		if trigger<0 and ((phase=="walk" and amount>=roundi(31.0*factor)) or (phase=="pose" and seen>=12)):
			trigger=amount
			var edge:=Vector2i(target.position.x if side>0 else target.end.x-1,target.get_center().y)
			var far:=edge-Vector2i(side*roundi(24*factor),0)
			pet.icon_pointer_local(far-at)
			check(pet.window_glance!=null and not pet.window_glance.backing and app.companion_window.position==at,label+" outside proximity")
			var tip:=edge-Vector2i(side*roundi(18*factor),0)-at
			check(not target.has_point(tip+at),label+" withdraw before reaching the item")
			# Inject a local coordinate, NOT an OS event, click, cursor move or hit.
			pet.icon_pointer_local(tip)
			check(pet.state=="desk_travel" and pet.window_glance!=null and pet.window_glance.backing and app.companion_window.position.x==at.x-side,label+" starts retreat in callback")
			check(is_zero_approx(pet.motion.deformation_root.rotation) and pet.motion.deformation_root.scale.is_equal_approx(Vector2.ONE) and protected(bounds),label+" pose dropped with no overlap")
			var last: Vector2i=app.companion_window.position
			pet.icon_pointer_local(target.position-last)
			check(app.companion_window.position==last,label+" repeated tip cannot kick twice")
		if pet.state=="idle":
			break
	still(label)
	var result_dx: int=(app.companion_window.position.x-origin.x)*side
	check(step_ok and safe and aimed and stable and shifted>5,label+" stride, facing, envelope and direction")
	check(app.pet_anchor==home and before==balance() and not pet.offer_icon_snapshot(packet),label+" same home, no economy, rearm")
	var row:={"case":label,"approach":leg,"steps":shifted,"held":seen,"final":result_dx,"safe":safe,"aimed":aimed}
	if phase=="still":
		check(seen>28 and seen<=47 and result_dx==distance,label+" fixed brief pause")
		check(high>.021 and (who!="deepseek" or low<-.04),label+" glance or single feint")
		row.high=high
		row.low=low
		pose_traces.append(row)
	else:
		check(trigger>0 and recoil>=4 and result_dx==trigger-roundi(24.0*factor),label+" one bounded return")
		row.trigger=trigger
		backoffs.append(row)

func icon_cancellation(why:String,phase:String) -> void:
	scenario()
	var target:=virtual_box(1,55)
	if not begin_icon([target]):
		return
	for i in 480:
		refresh()
		tick(DT)
		if (phase=="walk" and i==15) or (phase!="walk" and pet.state=="desk_glance" and pet.remaining<.78):
			break
	if phase=="return":
		pet.icon_pointer_local(target.get_center()-app.companion_window.position)
		check(pet.window_glance!=null and pet.window_glance.backing,"intervene in retreat")
	else:
		check(pet.state==("desk_travel" if phase=="walk" else "desk_glance"),"intervention phase "+phase)
	var before: Vector2i=app.companion_window.position
	var changed:=packet.duplicate(true)
	changed.sequence+=1
	changed.issued_ms=Time.get_ticks_msec()
	match why:
		"removed": pet.revoke_window_snapshot()
		"visible","clear","exposed","complete","authorized","stable":
			changed[why]=false
			pet.offer_icon_snapshot(changed)
		"moved":
			changed.bounds[0].position.x+=15
			changed.poses[0].position.x+=15
			pet.offer_icon_snapshot(changed)
		"generation":
			changed.revision+=1
			pet.offer_icon_snapshot(changed)
		"coverage_changed":
			changed.bounds.append(virtual_box(-1,65))
			changed.poses.append(Rect2i())
			pet.offer_icon_snapshot(changed)
		"expired": pet.window_glance.received_ms-=751
		"stopped": pet.window_glance.accepted_at-=.76
		"pointer_corridor": pet.icon_pointer_local(Vector2i(100,101))
		"hide": pet.advance(DT,false,true)
		"locked": settings.pet_locked=true
		"fixed": settings.pet_range="fixed"
		"low": settings.pet_low_power=true
		"reduced": settings.reduced_motion=true
		"typing": app.model.state.mode="typing"
		"focus": pet.life.mode="focus"
		"sleep": camp.sleep=true
		"layout": desk.layout_revision+=1
		"work": desk.area.position.y-=3
		"press": pet.advance(DT,true,false)
	if why not in ["hide","press"]:
		pet.advance(DT,false,false)
	if why=="typing":
		app.model.state.mode="pet"
	still(why+"/"+phase)
	check(before==app.companion_window.position,"no jump "+why)
	exits.append({"phase":phase,"why":why,"stopped":pet.window_glance==null})

func list_case() -> void:
	scenario("claude","nearby",.5)
	var text:=FileAccess.get_file_as_string(get_script().resource_path.get_base_dir().path_join("../W04/fixture.json"))
	var fixture: Dictionary=JSON.parse_string(text)
	check(not fixture.authorized and fixture.synthetic_only and not fixture.real_icons,"W04 evidence is not permission")
	var shift:=Vector2i(-1450,-347)
	desk.area=Rect2i(shift,Vector2i(1280,752))
	app.companion_window.position=shift+Vector2i(835,204)
	app.pet_anchor=app.desktop_foot()
	var rows: Array=[]
	for r in fixture.bounds:
		rows.append(Rect2i(shift+Vector2i(int(r[0]),int(r[1])),Vector2i(int(r[2]),int(r[3]))))
	var snapshot:=rows.duplicate()
	check(not pet.offer_icon_snapshot(fixture),"archived rectangles have no live authority")
	if begin_icon(rows,12):
		var all_safe:=true
		for i in 480:
			refresh()
			tick(DT)
			all_safe=all_safe and protected(rows)
			if pet.state=="desk_glance":
				break
		check(all_safe and pet.state=="desk_glance" and rows==snapshot,"full 12-item exclusion, no layout mutation")
		from_list={"count":rows.size(),"picked":pet.window_glance.station.id,"safe":all_safe,
			"shift":shift,"screen_foot":app.desktop_foot(),"real_icons":false}
		pet.revoke_window_snapshot()
		still("W04 clip")

func limits() -> void:
	scenario()
	due_walk()
	tick(DT)
	var normal: Vector2=pet.desk_goal
	check(pet.state=="desk_travel" and pet.window_glance==null,"ordinary roam without provider")
	for why in ["foreign","unauthorized","unsupported","hidden","missing_tip","already_hovered","mismatch","covered","stale","overlap","detour","far","invalid","other_kind","unknown","untracked_obstacle"]:
		scenario()
		var x:=arrange([virtual_box(1,65)])
		match why:
			"foreign": x.real_icons=true
			"unauthorized": x.authorized=false
			"unsupported": x.synthetic_only=false
			"hidden": x.visible=false
			"missing_tip": x.erase("pointer_local")
			"already_hovered": x.pointer_local=x.bounds[0].position-app.companion_window.position
			"mismatch": x.poses=[]
			"covered": x.exposed=false
			"stale": x.issued_ms-=850
			"overlap":
				x.bounds.append(x.bounds[0])
				x.poses.append(Rect2i())
			"detour": x.poses[0].position.y+=5
			"far": x=arrange([virtual_box(1,145)])
			"invalid": x.bounds[0].size.x=0
			"other_kind": x.kind="window"
			"unknown": x.complete=false
			"untracked_obstacle": x.avoid=[x.poses[0]]
		check(not pet.offer_icon_snapshot(x),why+" refused")
		due_walk()
		tick(DT)
		check(pet.window_glance==null and pet.desk_goal==normal,"fallback "+why)
		declined.append(why)
	prepare_piece("plant","claude","screen",-1,72)
	check(pet.offer_icon_snapshot(arrange([virtual_box(1,55)])),"furniture case")
	tick(DT)
	check(pet.interaction_id=="plant" and pet.window_glance==null,"furniture comes first")
	for phase in ["walk","pose","return"]:
		prepare_piece("plant","claude","screen",-1,72)
		pet.scheduled.furniture=INF
		if begin_icon([virtual_box(1,55)]):
			for i in 460:
				refresh()
				tick(DT)
				if (phase=="walk" and i==17) or (phase!="walk" and pet.state=="desk_glance"):
					break
			if phase=="return":
				pet.icon_pointer_local(packet.bounds[0].get_center()-app.companion_window.position)
			tap("plant")
			check(pet.desk_manual and pet.interaction_id=="plant" and pet.window_glance==null and until("desk_observe"),"manual takeover "+phase)

func run() -> void:
	await super.run()
	print("W05 verification ",assertions," checks, ",failures.size()," failed (inherited W03 runner)")

func simulate() -> void:
	for who in ACTORS:
		for side in [-1,1]:
			for policy in ["nearby","screen"]:
				for factor in [.5,1.0,1.25,2.0]:
					behavior(who,policy,factor,side,"still")
			for phase in ["walk","pose"]:
				for factor in [.5,1.0,1.25,2.0]:
					behavior(who,"nearby",factor,side,phase)
		await process_frame
	if failures.is_empty():
		for phase in ["walk","pose","return"]:
			for why in ["removed","visible","clear","exposed","complete","authorized","stable","moved","generation","coverage_changed","expired","stopped","pointer_corridor","hide","locked","fixed","low","reduced","typing","focus","sleep","layout","work","press"]:
				icon_cancellation(why,phase)
			await process_frame
		list_case()
		limits()
	check(pose_traces.size()==128 and backoffs.size()==128 and exits.size()==72 and declined.size()==16 and not from_list.is_empty(),"W05 complete")
	print("W05 sim ",pose_traces.size()," ",backoffs.size()," ",exits.size()," ",declined.size()," ",from_list)
	result={"still":pose_traces,"retreat":backoffs,"revocations":exits,"declined":declined,"controlled_list":from_list}

# A private, stationary, abstract seed badge, not a file or shell surface.
func layer(icon: Window, box: Rect2, hue: String, radius: int, angle:=0.0) -> void:
	var part:=Panel.new()
	part.mouse_filter=Control.MOUSE_FILTER_IGNORE
	part.focus_mode=Control.FOCUS_NONE
	part.position=box.position
	part.size=box.size
	part.pivot_offset=box.size*.5
	part.rotation=angle
	var appearance:=StyleBoxFlat.new()
	appearance.bg_color=Color(hue)
	appearance.set_corner_radius_all(radius)
	part.add_theme_stylebox_override("panel",appearance)
	icon.add_child(part)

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
	layer(card,Rect2(0,0,126,78),"628274",14)
	layer(card,Rect2(34,6,58,54),"45665c",14)
	layer(card,Rect2(34,4,58,53),"f3ead2",14)
	layer(card,Rect2(61,21,4,19),"4b8169",2)
	layer(card,Rect2(47,19,19,10),"88b260",6,.46)
	layer(card,Rect2(60,14,20,11),"50906b",6,-.52)
	layer(card,Rect2(51,33,24,15),"bb7447",6)
	layer(card,Rect2(48,30,30,7),"e79e59",4)
	layer(card,Rect2(42,65,42,5),"b3cfaa",3)
	card.show()
	return card

func record_native() -> void:
	await private_demo("claude",1,false)
	await private_demo("deepseek",-1,true)
	await private_demo("fog",1,false)
	result={"frames":records,"segments":segments,"user_desktop":false,"pointer":"local injection only"}
	print("W05 own icons ",segments)

func private_demo(who: String, side: int, retreat: bool) -> void:
	scenario(who)
	await process_frame
	var start_i:=records.size()
	var w: Window=app.companion_window
	var home: Vector2i=w.position
	var before:=balance()
	var item:=virtual_box(side,54)
	packet=arrange([item])
	var card:=sample_card(item)
	await process_frame
	await RenderingServer.frame_post_draw
	var previous:=Rect2i(card.position,card.size)
	await create_timer(.47).timeout
	check(previous==item and Rect2i(card.position,card.size)==previous and card.visible,"stable private badge")
	packet.issued_ms=Time.get_ticks_msec()
	check(pet.offer_icon_snapshot(packet),"private icon authority")
	due_walk()
	var left:=mini(home.x,card.position.x)-30
	var top:=mini(home.y,card.position.y)-20
	var board:=Rect2i(left,top,maxi(home.x+w.size.x,card.position.x+card.size.x)+30-left,240)
	var t0:=Time.get_ticks_usec()
	var next:=0.0
	var prior: String=""
	var watching:=-1.0
	var end:=-1.0
	var dropped:=-1.0
	var peak:=0.0
	var low:=0.0
	var immediate:=0
	var safe:=true
	var home_ok:=false
	var focus_ok:=true
	var frames: Array=[]
	var pinned:=true
	var still_image:=true
	var reference: PackedByteArray
	app.desktop_view.set_process(true)
	while true:
		await RenderingServer.frame_post_draw
		var t:=(Time.get_ticks_usec()-t0)/1000000.0
		if t>10 or (end>=0 and t-end>.6):break
		if pet.state=="desk_glance" and watching<0:
			watching=t
			app.remember_window()
			home_ok=settings.pet_window.position==[home.x,home.y]
		if retreat and dropped<0 and watching>=0 and t-watching>=.80:
			var now:=w.position
			var near:=Vector2i(item.position.x-18 if side>0 else item.end.x+17,item.get_center().y)
			check(not item.has_point(near) and item.grow(20).has_point(near),"approach before local item")
			pet.icon_pointer_local(near-w.position)
			immediate=(now.x-w.position.x)*side
			check(immediate==1 and pet.window_glance!=null and pet.window_glance.backing,"already backing in local callback")
			dropped=t
		pinned=pinned and Rect2i(card.position,card.size)==previous and card.visible and card.mode==Window.MODE_WINDOWED
		if not pinned:
			pet.revoke_window_snapshot()
			break
		refresh()
		if t>.12 and pet.state=="idle" and end<0:end=t
		var amount: int=(w.position.x-home.x)*side
		safe=safe and protected([item]) and amount>=0 and amount<=54 and w.position.y==home.y
		focus_ok=focus_ok and w.unfocusable and card.unfocusable and not w.has_focus() and not card.has_focus()
		if t<next and prior==pet.state:continue
		prior=pet.state
		next=t+.045
		var sprite:=w.get_texture().get_image()
		var icon:=card.get_texture().get_image()
		if sprite==null or icon==null or sprite.get_size()!=w.size or icon.get_size()!=card.size:
			check(false,"invalid private viewport")
			break
		var tilt: float=pet.motion.deformation_root.rotation
		peak=maxf(peak,side*tilt)
		low=minf(low,side*tilt)
		if pet.state=="desk_glance":
			check(w.position==packet.poses[0].position,"icon pose stays planted")
		sprite.convert(Image.FORMAT_RGBA8)
		icon.convert(Image.FORMAT_RGBA8)
		if reference.is_empty():
			reference=icon.get_data()
		still_image=still_image and reference==icon.get_data()
		var picture:=Image.create_empty(board.size.x,board.size.y,false,Image.FORMAT_RGBA8)
		picture.fill(Color("758a80"))
		picture.blend_rect(icon,Rect2i(Vector2i.ZERO,card.size),card.position-board.position)
		picture.blend_rect(sprite,Rect2i(Vector2i.ZERO,w.size),w.position-board.position)
		records.append({"s":t,"state":pet.state,"tilt":tilt,"dx":w.position.x-home.x,"dy":w.position.y-home.y,
			"actor":who,"animation":pet.motion.body.animation,"index":pet.motion.body.frame,"injected":dropped>=0})
		frames.append(picture.save_png_to_buffer())
	app.desktop_view.set_process(false)
	var ended: int=(w.position.x-home.x)*side
	card.hide()
	card.queue_free()
	await process_frame
	check(focus_ok and safe and home_ok and pinned and still_image,who+" private badge unchanged, margin, focus and home")
	check(watching>0 and peak>.019 and end>watching and pet.window_glance==null,who+" complete motion")
	check((ended==30 and low<-.035 and immediate==1) if retreat else ended==54,who+" correct destination")
	check(before.coins==balance().coins and before.stock==balance().stock,"no reward")
	still(who)
	for i in frames.size():
		var f:=FileAccess.open(output.path_join("frame%04d.png"%(start_i+i)),FileAccess.WRITE)
		check(f!=null and f.store_buffer(frames[i]),"save viewport")
		f.close()
	segments.append({"actor":who,"first":start_i,"last":records.size(),"frames":frames.size(),"focus_ok":focus_ok,
		"safe":safe,"home":home_ok,"same_image":still_image,"pinned":pinned,"peak":peak,"low":low,
		"watching":watching,"ended":end,"injected":dropped,"immediate":immediate,"distance":ended})
