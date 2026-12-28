extends RefCounted
## Native-window clock and crowd evidence. Ordinary C budget, actual mouse
## recruitment, actual speed button, true app processing. No manual tick loop.
const Gallery=preload("res://tests/m3_play_gallery.gd")
const Guide=preload("res://tests/m10_guide_probe.gd")
const Space=preload("res://tests/m10_spacing.gd")

class ClockObserver extends RefCounted:
	var samples:Array=[]
	func observe(b:Dictionary,e:Dictionary,m)->void:
		var entities:Array=[]
		for u:Dictionary in b.enemies:
			var p:Vector2=m.enemy_position(u)
			entities.append([u.actor,u.lane,snappedf(float(u.distance),.001),snappedf(p.x,.001),snappedf(p.y,.001),int(u.hp),str(u.pose),str(u.burrow_state)])
		# Native observer fires synchronously at a real simulation tick;
		# a high-refresh window cannot fabricate or skip this model sample.
		samples.append({"tick":int(b.tick),"entrant":str(e.actor),"lane":int(e.lane),"state":entities})

static func speed(t,rate:float)->bool:
	var app=t.app
	for _i:int in range(5):
		if is_equal_approx(float(app.speed),rate):break
		await t.click_control(app.main_view.speed_button)
		await t.frames(2)
	t.verify(is_equal_approx(float(app.speed),rate),"real SpeedButton selects %.1fx"%rate)
	return is_equal_approx(float(app.speed),rate)

static func neighboring(a:int,b:int)->bool:
	var x:=absi(a%15-b%15);var y:=absi(a/15-b/15)
	return x+y==1

static func outfit(t,plan:Array)->Array:
	var app=t.app;var m=app.model;var b:Dictionary=m.state.battle
	var v=app.main_view
	for i:int in range(b.plots.size()):
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var result:Array=[]
	if not plan.is_empty():
		for row:Array in plan:
			if await Gallery.buy(t,str(row[0]),int(row[1]))<0:return []
			result.append(row)
		return result
	# Choose real free adjacent foot cells near the first mouth, enough
	# distance to observe incoming bodies before the first intercept.
	var free:Array=Gallery.free_ids(m)
	var aim:Vector2=m.centerline({"lane":0,"distance":minf(152.,m.path_length(0)*.25)})
	free.sort_custom(func(a,c):
		var ma:Vector2=m.pad_position(m.m1_layout().cell_to_pad[a]);var mc:Vector2=m.pad_position(m.m1_layout().cell_to_pad[c])
		return ma.distance_squared_to(aim)<mc.distance_squared_to(aim))
	var first:=-1
	for c:int in free:
		if not free.any(func(other):return neighboring(c,int(other))):continue
		first=c;break
	if first<0:return []
	if await Gallery.buy(t,"bigmouth",first)<0:return []
	result.append(["bigmouth",first])
	var second_candidates:Array=Gallery.free_ids(m).filter(func(c):return neighboring(first,int(c)))
	var second:=-1
	for c:int in second_candidates:
		if m.placement_error("fog",m.m1_layout().cell_to_pad[c]).is_empty():second=c;break
	var kind:="fog"
	if second<0:
		kind="bigmouth"
		for c:int in second_candidates:
			if m.placement_error(kind,m.m1_layout().cell_to_pad[c]).is_empty():second=c;break
	if second<0 or await Gallery.buy(t,kind,second)<0:return []
	result.append([kind,second])
	# Keep fixed selected-wave controls; no artificial resources. A third
	# nearby healer/ranged guard only if ordinary harvest+start grain pays.
	for actor:String in ["healer","longneck"]:
		for c:int in Gallery.free_ids(m):
			if not neighboring(first,c) and not neighboring(second,c):continue
			if not m.placement_error(actor,m.m1_layout().cell_to_pad[c]).is_empty():continue
			if await Gallery.buy(t,actor,c)>=0:result.append([actor,c])
			break
	return result

static func capture(t,label:String)->Dictionary:
	var app=t.app;var m=app.model;var b:Dictionary=m.state.battle;var v=app.main_view
	var body_positions:Array=[]
	for e:Dictionary in b.enemies:
		var at:Vector2=m.enemy_position(e);var view=v.nodes.get(e.id)
		var p:Vector2=view.position if is_instance_valid(view) else Vector2.INF
		var dims:=Space.entity_body(m,e)
		body_positions.append([int(e.id),e.actor,e.lane,e.distance,at.x,at.y,p.x,p.y,dims.x,dims.y,e.pose])
	var stamp:=int(b.tick)
	await t.shot(label)
	return {"sample_tick":stamp,"after_shot_tick":b.tick,"frames_drawn":Engine.get_frames_drawn(),"speed":app.speed,"bodies":body_positions,"file":label+".png"}

static func run(t)->void:
	var app=t.app;var m=app.model
	if DisplayServer.get_name()=="headless" or not m.m10_active():
		t.verify(false,"native M10 crowd window required");return
	# C is selected by signed launcher; test coaching disabled through its
	# real settings button, not by assigning free food or pausing the clock.
	if m.state.settings.tutorial and not await Guide.toggle(t,false):return
	var formation:Array=[];var result:Array=[];var reference:Array=[]
	for rate:float in [1.0,2.0,3.0]:
		if not result.is_empty():
			if not await Guide.restart(t):return
		if not await speed(t,rate):return
		var b:Dictionary=m.state.battle
		var current:Array=await outfit(t,formation)
		if current.is_empty():t.verify(false,"ordinary budget cannot establish adjacent probe formation");return
		if formation.is_empty():formation=current
		t.verify(current==formation and formation.size()>=2 and neighboring(int(formation[0][1]),int(formation[1][1])),"identical paid adjacent defenders")
		var opening_food:int=b.food
		var clock:=ClockObserver.new()
		var observer:Callable=m.combat.spawn_observer
		m.combat.spawn_observer=clock.observe.bind(m)
		app.paused=false
		await t.click_control(app.main_view.start)
		t.verify(b.phase=="battle","native start button launches actual W1")
		var started:=Time.get_ticks_msec();var first_frame:=Engine.get_frames_drawn()
		var shots:Array=[];var next:=0;var stops:Array=[120,240,360,420]
		var last:=0;var frame_count:=0
		while Time.get_ticks_msec()-started<42000 and b.phase=="battle" and int(b.tick)<440:
			await t.process_frame
			frame_count+=1
			var tick:int=b.tick
			if tick<last:
				t.verify(false,"native time reversed within one live wave");break
			last=tick
			if next<stops.size() and tick>=int(stops[next]):
				shots.append(await capture(t,"m10-crowd-%dx-t%03d"%[int(rate),tick]));next+=1
		var end_tick:int=b.tick
		var elapsed:=Time.get_ticks_msec()-started
		m.combat.spawn_observer=observer
		app.paused=true
		t.verify(end_tick>=120 and not clock.samples.is_empty() and shots.size()>=1 and frame_count>0,"native frame clock and entrance samples collected")
		var cmp:=0;var identical:=true
		if reference.is_empty():reference=clock.samples.duplicate(true)
		else:
			cmp=mini(reference.size(),clock.samples.size())
			for i:int in range(cmp):
				if reference[i]!=clock.samples[i]:identical=false;break
			t.verify(cmp>=3 and identical,"actual same-tick spawn model state unchanged by real speed %.1fx"%rate)
		result.append({"speed":rate,"opening_food_after_paid_formation":opening_food,"same_tick_samples_compared":cmp,"same_tick_equal":identical,
			"actual_end_tick":end_tick,"elapsed_ms":elapsed,"process_frames":frame_count,"rendered_frames":Engine.get_frames_drawn()-first_frame,
			"sampled_birth_states":clock.samples,"screenshots":shots,"phase":b.phase,"warehouse":b.hp})
		app.paused=false
	t.opening.m10_spacing_window={"formation":formation,"old_spacing":not m.m10_spacing_enabled(),"runs":result,"scope":"real normal C start and native UI clock; exact spawn-tick states compared, screenshots sample nearest displayed frame; not victory or full performance benchmark"}
	await t.frames(2)

