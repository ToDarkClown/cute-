extends RefCounted
## Actual window, actual W1 spawns, harvest, cash, two recruit inputs and effects.
## Battle clock advances one authoritative tick at a time to photograph exact
## moments. Not an ordinary FPS run, natural draft, player victory or full wave.
const Shop=preload("res://tests/m3_play_gallery.gd")
const Grid=preload("res://tests/m1_g134_gallery.gd")
const Road=preload("res://scripts/garden_guard/s5_routes.gd")

static func pair(m)->Array:
	var cells:Array=Shop.free_ids(m)
	var exposure:Array=[]
	for path:Array in m.m1_layout().paths:
		var lane:Array=Road.expand(path)
		for i in lane.size():
			var q:Array=lane[i]
			var at:=Vector2(60+56*int(q[0]),88+56*int(q[1]))
			exposure.append([at,1.+maxf(0.,1.-float(i)/maxf(lane.size(),1.))])
	var ids:Array=[]
	var best:=-INF
	var views:Dictionary={}
	for key in ["claude","fog"]:
		var r:float=m.guardian_stats({"id":-1,"pad":-999,"actor":key}).radius
		views[key]={}
		for c:int in cells:
			var pad:int=m.m1_layout().cell_to_pad[c]
			if not m.placement_error(key,pad).is_empty():continue
			var center:Vector2=m.pad_position(pad)
			var inside:Dictionary={}
			for i in exposure.size():
				if center.distance_squared_to(exposure[i][0])<=r*r:inside[i]=true
			views[key][c]=inside
	for c:int in views.claude:
		for f:int in views.fog:
			if c==f:continue
			var score:=0.
			for i in views.claude[c]:
				if views.fog[f].has(i):score+=exposure[i][1]
			if score>best:best=score;ids=[c,f]
	return ids

static func run(t)->void:
	if DisplayServer.get_name()=="headless":
		t.verify(false,"M8 action capture requires native screen");return
	var app=t.app;var m=app.model;var b:Dictionary=m.state.battle;var view=app.main_view
	var fx=app.get_node_or_null("ReworkPresentation")
	if not m.m8_enabled or not m.m8_fx or not is_instance_valid(fx) or not is_instance_valid(fx.guardian_fx):
		t.verify(false,"M8 combat and presentation must both be enabled");return
	if b.phase!="prep" or not m.can_recruit("claude") or not m.can_recruit("fog"):
		t.verify(false,"select a regular prepared G143 C/D with cat+cloud unlocked");return
	var grain:int=b.food
	for i in b.plots.size():
		if m.mature(i):await t.click_control(view.plot_buttons[i])
	var paid_start:int=b.food
	var places:=pair(m)
	if places.size()!=2 or paid_start<int(m.definition("claude").cost)+int(m.definition("fog").cost):
		t.verify(false,"no legal overlapping placement or natural starting grain");return
	var cat:=await Shop.buy(t,"claude",places[0])
	var cloud:=await Shop.buy(t,"fog",places[1])
	if cat<0 or cloud<0:return
	var cash:int=b.food
	t.verify(cash==paid_start-int(m.definition("claude").cost)-int(m.definition("fog").cost),"both units recruited with harvested/normal grain, no injected resources")
	var foot:Vector2=m.pad_position(m.unit(cloud).pad)
	var capture:Dictionary={}
	var frames:Array=[]
	var old_paused:bool=app.paused
	var old_process:bool=app.is_processing()
	app.set_process(false);app.paused=false
	await t.click_control(view.start)
	if b.phase!="battle":
		t.verify(false,"actual start button did not enter combat");app.paused=old_paused;app.set_process(old_process);return
	var found_return:=false
	var shot_tick:=-1000
	var hit_tick:=-1000
	var pressure_seen:=false
	for _step in 1500:
		if b.phase!="battle":break
		app.combat_step();view.sync_actors()
		await t.frames(1)
		# The authoritative clock increments after settlement. Events and field
		# born/start name the settled tick, not the next tick's counter.
		var tick:int=b.tick-1
		var cr:Dictionary=m.route_runtime_view(cat);var dr:Dictionary=m.route_runtime_view(cloud)
		var shot:Dictionary=cr.get("m8_shot",{});var field:Dictionary=cr.get("m8_fire",{});var rain:Dictionary=dr.get("m8_cloud",{})
		var tag:=""
		if not shot.is_empty() and shot_tick<0:shot_tick=int(shot.start)
		if not field.is_empty() and hit_tick<0:hit_tick=int(field.born)
		if not shot.is_empty() and int(shot.start)==shot_tick:
			var elapsed:int=tick-shot_tick
			if elapsed in [1,3]:tag="fire-flight-%d"%elapsed
		if not field.is_empty() and int(field.born)==hit_tick:
			var elapsed:int=tick-hit_tick
			if elapsed in [0,10,20]:tag="fire-ground-%02d"%elapsed
		var ph:=str(rain.get("phase",""))
		if ph=="return":found_return=true
		if tag=="":
			if ph in ["lift","travel","rain","return"] and not capture.has("cloud-"+ph) and tick-int(rain.start)>=1:
				tag="cloud-"+ph
			elif found_return and ph=="" and not capture.has("cloud-back-home"):tag="cloud-back-home"
			elif ph=="rain" and not field.is_empty() and not capture.has("live-fire-and-rain"):tag="live-fire-and-rain"
		if tag.is_empty() or capture.has(tag):continue
		await t.frames(1) # renderer consumes the same settled event before frame_post_draw
		var actor=view.nodes.get(cloud)
		var anchored:bool=is_instance_valid(actor) and actor.position.is_equal_approx(foot) and m.pad_position(m.unit(cloud).pad).is_equal_approx(foot)
		t.verify(anchored,"cloud click/target foot remains fixed at "+tag)
		var receipt:Array=[]
		for i in range(m.route_events.size()-1,maxi(-1,m.route_events.size()-33),-1):
			var event:Dictionary=m.route_events[i]
			if tick-int(event.tick)>2:break
			if int(event.id) not in [cat,cloud]:continue
			receipt.append({"kind":event.kind,"tick":event.tick,"source":event.id,"target":event.target,"amount":event.amount})
			if event.kind=="fire_tick" and event.amount>0:pressure_seen=true
		var floor_ink=view.board.get_node_or_null("M8LivingTerrain")
		var painted:Array=[]
		if is_instance_valid(floor_ink):
			for item:Dictionary in floor_ink.effects:painted.append(item.tag)
		var flying:bool=fx.guardian_fx.active.any(func(e):return e.kind=="fire_throw" and int(e.source)==cat)
		var visual_delta:Vector2=actor.sprite.offset*actor.sprite.scale if anchored else Vector2.ZERO
		if tag.begins_with("fire-flight-"):t.verify(flying,"flying committed carrot ink was active "+tag)
		if tag.begins_with("fire-ground-"):t.verify("fire" in painted,"actual live fire layer "+tag)
		if tag=="cloud-rain":t.verify("rain" in painted and visual_delta.length()>4.,"real rain and visibly airborne cloud "+tag)
		if tag=="cloud-back-home":t.verify(visual_delta.length()<.5,"cloud's visible body restored to the unchanged foot")
		frames.append({"frame":tag,"tick":tick,"wave":b.wave+1,"cat":cat,"cloud":cloud,"phase":ph,"shot_active":flying,"ground_renderers":painted,"foot":str(foot),"cloud_visual_offset":str(actor.sprite.offset*actor.sprite.scale) if anchored else "unavailable","nearby_actual_cues":receipt,"live_enemies":b.enemies.size()})
		capture[tag]=true
		await t.shot("m8-action-"+tag)
		if m.has_method("m10_active") and m.m10_active() and is_instance_valid(floor_ink):
			frames.back().m10_body=floor_ink.burn_ink.last_drawn.duplicate(true)
		if capture.size()>=11:break
	app.paused=old_paused;app.set_process(old_process)
	t.verify(capture.has_all(["fire-flight-1","fire-flight-3","fire-ground-00","fire-ground-10","fire-ground-20"]),"five native frames of the same real throw/landing/ground field")
	t.verify(capture.has_all(["cloud-lift","cloud-travel","cloud-rain","cloud-return","cloud-back-home"]),"actual cloud lifts/leaves/rains/returns and original footprint remains")
	t.observations.append({"m8_native_actions":{"kind":"real W1 / normal grain / user-input purchases / tick-stepped visual trace; not a playthrough or FPS benchmark","initial_grain":grain,"harvested":paid_start-grain,"after_both":cash,"pads":places,"fire_damage_observed_on_captured_ticks":pressure_seen,"frames":frames}})
