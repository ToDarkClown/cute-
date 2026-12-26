extends RefCounted
## Native viewport + equal source W3 direct mechanism trace; no injected enemy,
## grain/HP grant or gate state edit. W3 is a separately selected test wave, not a natural full run.
const G=preload("res://tests/m1_g134_gallery.gd")
const Gate=preload("res://scripts/garden_guard/s7_sluice.gd")
const Ink=preload("res://tests/m3c_gate_ink.gd")

static func shot(t,label:String)->void:
	var v=t.app.main_view
	v.refresh();v.sync_actors();v.update_entry_light(0.)
	await t.frames(3)
	if DisplayServer.get_name()!="headless":await t.shot(label)

## Compare both native and cached placement on the *same* exact input:
## boundary clamping, complete overlap, compact fallback, empty and mixed obstacles.
## Also compare route markers against explicitly sampled native points and directions.
# Independent reconstruction of the approved V4 entrance plate fallback:
# use the raw occupied treasure feet, never the cache's reported fit/rect.
# This still verifies *exact* original placement whenever it is clear.
# Q13 north-mouth overlaps treasure 15 at the unshifted location.
static func native_plate_reference(model,source:Array)->Dictionary:
	var lay:Dictionary=model.m1_layout()
	var blocked:Array[Rect2]=[]
	for k in lay.get("boxes",{}):
		for foot:int in lay.get("box_footprints",{}).get(k,[lay.boxes[k]]):
			blocked.append(Rect2(Vector2(32+(foot%15)*56,60+floori(foot/15.0)*56),Vector2(56,56)))
	var source_pt:=Vector2(source[0],source[1])
	var native:=source_pt+Vector2(-19,-33)
	if source_pt.y<=90:native.x+=40.0
	var offsets:Array[Vector2]=[Vector2(30,-22),Vector2(30,34),Vector2(-19,46),Vector2(48,-33),Vector2(48,46)]
	var bases:Array[Vector2]=[native]
	for off:Vector2 in offsets:
		bases.append((source_pt+off).clamp(Vector2(14,26),Vector2(902,518)))
	for i in bases.size():
		var base:Vector2=bases[i]
		var bg:=Rect2(base-Vector2(6,17),Vector2(47,24))
		var hit:=false
		for obj:Rect2 in blocked:
			if bg.intersects(obj):hit=true;break
		if not hit:return {"base":base,"bg":bg,"shifted":i>0,"clear":true}
	return {"base":native,"bg":Rect2(native-Vector2(6,17),Vector2(47,24)),"shifted":false,"clear":false}

static func parity(t,view,model,b:Dictionary)->void:
	var ink=view.cast_origins
	t.verify(ink.trial_fast_layout,"Q05 isolated cue optimisation selected")
	var rng:=RandomNumberGenerator.new();rng.seed=709054
	var mismatches:=0
	var cells:Array[Rect2]=[]
	for trial in 96:
		cells.clear()
		for i in trial%38:
			var x:=rng.randi_range(-100,900);var y:=rng.randi_range(-90,520)
			cells.append(Rect2(x,y,rng.randi_range(8,180),rng.randi_range(8,170)))
		if trial%8==0:cells.append(Rect2(-40,-40,1100,640))
		var head:=Vector2(rng.randi_range(-40,998),rng.randi_range(-40,574))
		var width:float=[18.,34.,48.,72.,112.][trial%5]
		ink.trial_fast_layout=false
		var expected:Rect2=ink._safe_tag(head,width,cells)
		ink.trial_fast_layout=true
		var actual:Rect2=ink._safe_tag(head,width,cells)
		if expected!=actual:mismatches+=1
	t.verify(mismatches==0,"96 same-input rectangles, original and cached layout exactly equal")
	var errors:=0
	for fs:int in [13,14]:
		for label:String in ["减速","加速","瞄准","冻结","攻击·慢","投出"]:
			var width:=maxf(34.,ceilf(ink.font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+21.)
			if ink._trial_tag_width(label,fs)!=width or ink._trial_tag_width(label,fs)!=width:errors+=1
	t.verify(errors==0,"24 cached label widths equal original native font measurement")
	var cache=view.q05_cue_cache;var start:int=cache.geometry_builds;var started_outlets:int=cache.outlet_builds
	var samples:=0
	for side:int in [0,1,0,1]:
		var data:Dictionary=cache.geometry(model,b,side)
		for entrance:int in 2:
			var inlet:Dictionary=data.approaches[entrance];var count:=0
			for d in range(18,int(Gate.fork_distance(b,entrance))-40,115):
				var at:Vector2=model.enemy_position({"lane":entrance,"distance":d})
				var to:Vector2=model.enemy_position({"lane":entrance,"distance":d+12})
				if inlet.arrows[count]!=[at,at.direction_to(to)]:errors+=1
				count+=1;samples+=1
			if inlet.arrows.size()!=count:errors+=1
			var expected_plate:=native_plate_reference(model,b.route.lanes[entrance][0])
			if inlet.base!=expected_plate.base or inlet.bg!=expected_plate.bg or inlet.shifted!=expected_plate.shifted:errors+=1
			t.verify(expected_plate.clear,"approved gate plate's selected shoulder is clear of all treasure feet: "+str([side,entrance]))
		var count:=0;var active:=side*2
		for d in range(int(Gate.fork_distance(b,0))+50,int(model.path_length(active))-75,106):
			var at:Vector2=model.enemy_position({"lane":active,"distance":d})
			var to:Vector2=model.enemy_position({"lane":active,"distance":d+12})
			if data.outlet[count]!=[at,at.direction_to(to)]:errors+=1
			count+=1;samples+=1
		if data.outlet.size()!=count:errors+=1
	t.verify(errors==0 and samples>0,"both gate outlets equal direct native samples; entrance plates equal independently reconstructed clear V4 shoulder fit")
	t.verify(cache.geometry_builds-start<=1 and cache.outlet_builds-started_outlets<=2,"same route reuses both geometry caches without rebuild per frame")
	t.observations.append({"cue_geometry_samples":samples,"label_rectangles":96,"mismatches":mismatches+errors,"cached_routes":cache.geometry_builds,"cached_outlets":cache.outlet_builds})

static func run(t)->void:
	var app=t.app;var m=app.model;var v=app.main_view
	var b:Dictionary=m.state.battle;var lay:Dictionary=m.m1_layout()
	var s:Dictionary=m.held_candidate.goal.special
	t.verify(m.held_candidate.goal.special.kind=="sluice" and Gate.automatic(b) and Gate.valid_level(b.balance_level,lay.paths),"G124 native auto sluice actual initialized")
	if not Gate.automatic(b):return
	parity(t,v,m,b)
	if OS.get_environment("M45_CACHE_ROAD")=="1" and m.m3_sample=="Q13" and v.v5_visual and DisplayServer.get_name()!="headless":
		await preload("res://tests/m45_q_sluice_ground_probe.gd").run(t)
	var mouths:Array=Ink.geometry(lay,v.m3c_region())
	t.verify(mouths.size()==2 and lay.paths.size()==4 and mouths.all(func(p):return p.lanes.size()==2),"two real gates, four paired route traces; one badge per real mouth")
	t.verify(not m.level().allow_gate_switch and not b.has("sluice_lane"),"no manual gate override")
	await shot(t,"q05-00-first-wave")
	# Select the authored switching wave for this controlled branch test. Full
	# natural-grain rounds use the separate --battle launcher from W1.
	var switch_wave:=-1
	for w in s.schedule.size():
		if s.schedule[w].has("switch_tick"):switch_wave=w
	t.verify(switch_wave>=0,"native source switching wave exists")
	if switch_wave<0:return
	b.wave=switch_wave
	var row:Dictionary=Gate.schedule(b)
	t.verify(Gate.destination(b)==row.open and Gate.next_destination(b)==row.then and Gate.valid_level(b.balance_level,lay.paths),"native W3 pre-wave gate state and upcoming outlet")
	var food:int=b.food
	var eligible:bool=m.can_recruit("bigmouth") and int(m.definition("bigmouth").cost)<=food
	var free:=-1;var far:=-1.0
	if eligible:
		for k:int in lay.pad_to_cell:
			if m.m1_cell_state(k)!="free":continue
			var p:Vector2=m.pad_position(lay.cell_to_pad[k])
			var nearest:=INF
			for lane in [0,2,1,3]:
				var total:float=m.path_length(lane)
				for d in range(0,ceili(total),56):
					var q:Vector2=m.enemy_position({"lane":lane,"distance":d})
					nearest=minf(nearest,p.distance_squared_to(q))
			if nearest>far:free=k;far=nearest
	t.verify(free>=0 and eligible and await G.select_guard(t,"bigmouth"),"legal normal-grain attacking defender on the farthest available grass")
	if free<0:return
	await G.tap(t,free)
	t.verify(b.guardians.size()==1 and b.food==food-int(m.definition("bigmouth").cost),"actual clicked placement uses ordinary food")
	if b.guardians.is_empty():return
	await shot(t,"q05-01-switch-announced")
	await t.click_control(v.start)
	b=m.state.battle
	t.verify(b.phase=="battle","real start-wave input")
	if b.phase!="battle":return
	app.set_process(false)
	var committed:Dictionary={};var north:Array=[];var south:Array=[];var transitions:Array=[]
	var wet:Array=[];var before_shot:=false;var after_shot:=false;var wet_shot:=false
	var rewrites:=0;var wrong_branch:=0;var gate_jumps:=0;var old_state:=int(row.open);var survival:=0
	var switch_tick:=int(row.switch_tick)
	var peak:=0;var ticks:=0
	while b.phase=="battle" and ticks<2800:
		var at_tick:int=b.tick;var positions:Dictionary={}
		for e:Dictionary in b.enemies:positions[e.id]=m.enemy_position(e)
		var selected:int=Gate.destination(b)
		if selected!=old_state:transitions.append({"tick":at_tick,"from":old_state,"to":selected});old_state=selected
		if Gate.upcoming(b) and not before_shot:
			t.verify(Gate.next_destination(b)==row.then,"native countdown announces next bank")
			await shot(t,"q05-02-before-switch");before_shot=true
		m.events.clear();m.tick();ticks+=1;peak=maxi(peak,b.enemies.size())
		for e:Dictionary in b.enemies:
			var pos:Vector2=m.enemy_position(e)
			if bool(e.get("sluice_committed",false)):
				if not committed.has(e.id):
					committed[e.id]=int(e.lane)
					var outlet:int=floori(int(e.lane)/2.0)
					if outlet!=selected:wrong_branch+=1
					if positions.has(e.id) and pos.distance_to(positions[e.id])>24.0:gate_jumps+=1
					var trace:Dictionary={"id":e.id,"actor":e.actor,"lane":e.lane,"tick":at_tick,"position":str(pos)}
					if outlet==0:north.append(trace)
					else:south.append(trace)
				else:
					if committed[e.id]!=e.lane:rewrites+=1
					if at_tick>=switch_tick and int(committed[e.id])<2:survival+=1
			elif int(e.lane)>1:wrong_branch+=1
			if int(e.lane)>=2 and bool(e.get("sluice_committed",false)) and float(e.get("slow",0.0))>=.149:
				for cell:Array in b.route.wetland_cells:
					var point:=Vector2(60.0+56*int(cell[0]),88.0+56*int(cell[1]))
					if point.distance_to(pos)<=40.0:
						if wet.size()<12:wet.append({"id":e.id,"actor":e.actor,"tick":at_tick,"slow":e.slow,"cell":cell,"position":str(pos)})
						if not wet_shot:
							await shot(t,"q05-04-wetland-slow");wet_shot=true
						break
		if at_tick>=switch_tick and not after_shot and not south.is_empty():
			await shot(t,"q05-03-after-switch");after_shot=true
	t.verify(transitions.size()==1 and int(transitions[0].tick)==switch_tick if not transitions.is_empty() else false,"exact automatic transition at frozen tick")
	t.verify(before_shot and after_shot and north.size()>0 and south.size()>0,"both real outlet choices visible during one native W3")
	t.verify(rewrites==0 and wrong_branch==0 and gate_jumps==0 and survival>0,"committed old-route actors remain old route, no teleport at fork or after switch")
	t.verify(wet.size()>0,"short-bank wetland causes actual slow in movement model")
	t.verify(b.phase!="battle","bounded controlled trace resolved")
	t.observations.append({"scope":"controlled selection of switching wave, natural food one distant bigmouth (2 grain); not a natural win","source":m.m3_level_id(),"phase":b.phase,"warehouse":b.hp,"peak":peak,"ticks":ticks,"switch":switch_tick,"switches":transitions,"north":north,"south":south,"old-route-after-switch-actor-ticks":survival,"wrong_branch":wrong_branch,"rewrites":rewrites,"gate_jump":gate_jumps,"wetland_hits":wet})
	await shot(t,"q05-05-result")
	app.set_process(true)
