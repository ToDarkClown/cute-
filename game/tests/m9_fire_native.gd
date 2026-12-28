extends RefCounted
## M9 visual QA; one real normal-grain W1 cast plus two EXPLICIT controlled E2 native scenes.
## Uses the project-native captures and genuine combat state, not composed animation stills.
const FireArt=preload("res://tests/m9_fire_ink.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const OldFilm=preload("res://tests/m8_native_action_probe.gd")
const Native=preload("res://tests/m8_native_routes_probe.gd")

static func point(m,s:float)->Vector2:
	return m.enemy_position({"lane":0,"distance":s})

static func curve_pad(m)->Dictionary:
	var best:=-INF;var result:Dictionary={}
	var cell_table:Dictionary=m.m1_layout().cell_to_pad
	var free:Array=Shop.free_ids(m)
	for at in range(112,int(m.path_length(0))-110,8):
		var p:=point(m,at);var behind:=point(m,at-36.)
		var bend:=1.-(p-behind).normalized().dot((behind-point(m,at-72.)).normalized())
		for cell:int in free:
			var pad:int=cell_table[cell]
			if not m.placement_error("claude",pad).is_empty():continue
			var foot:Vector2=m.pad_position(pad)
			var dist:=p.distance_to(foot)
			if dist>72.:continue
			var score:=bend*100.-p.distance_to(Vector2(480,280))*.09-absf(dist-48.)*.08
			if score>best:best=score;result={"at":float(at),"pad":pad,"bend":bend}
	return result

static func controlled(t,route:String)->void:
	var app=t.app;var m=app.model;var gid:String=m.m3_level_id()
	if not m.start_mission(false,gid):t.verify(false,"could not restart native M9");return
	var b:Dictionary=m.state.battle;b.food=100
	var geo:=curve_pad(m)
	if geo.is_empty() or not m.place("claude",geo.pad):t.verify(false,"no legal bend-side cat pad");return
	var g:Dictionary=b.guardians.back();m.chosen_routes["claude"]=route
	var before:int=b.food
	for _i in 2:
		if not m.train(m.quote(g.id)):t.verify(false,"E2 visual fixture failed a real payment");return
	if not m.start_wave():t.verify(false,"cannot start native M9 W1 for film");return
	t.verify(m.tier(g.id)==2 and b.food==before-8,"controlled E2 paid 4+4, "+route)
	var c=m.combat;c.rebuild_values()
	var f:Dictionary={"b":b,"c":c,"targets":[]}
	var host:=Native.spawn(f,geo.at)
	var escort:=Native.spawn(f,geo.at-86. if route=="claude_fold" else geo.at+122.)
	var initial_host_hp:int=host.hp
	# A mission restart invalidates the old board, canvas and all cached nodes.
	# Commit the actual refreshed main view before acquiring its presentation layer.
	app.main_view.refresh()
	await t.frames(3)
	var presentation=app.get_node("ReworkPresentation")
	presentation.sync()
	await t.frames(2)
	var fx=presentation.guardian_fx
	if not is_instance_valid(fx) or fx.get_parent()!=app.main_view.board:
		t.verify(false,"current battle FX canvas was not attached after restart");return
	var a:Dictionary=c.action(g.id,host.id,int(m.guardian_stats(g).damage),g.actor,"normal","arcane")
	a.primary=true;a.x=c.pos(host).x;a.y=c.pos(host).y
	fx.reset_view()
	c.apply_attack(a,{})
	var snaps:Array=[];var confirm_jump:=false
	for age in (57 if route=="claude_trap" else 38):
		b.tick=age
		if age==11 and route=="claude_trap":
			host.distance=geo.at+75.
			t.verify(absf(escort.distance-host.distance)==47.,"two actual enemies separated by legal 47px transfer distance")
		c.fog_fields()
		if route=="claude_fold" and age==24:t.verify(escort.hp==200,"E2 upstream leg is not damaged before its second pulse")
		app.main_view.sync_actors()
		app.dispatch_battle_events(b.wave,b.tick)
		# Resolve from the currently attached canvas; never retain freed board children.
		presentation.sync()
		fx=presentation.guardian_fx
		if not is_instance_valid(fx) or fx.get_parent()!=app.main_view.board:
			t.verify(false,"active FX unavailable at controlled tick "+str(age));return
		fx.read_routes();await t.frames(1)
		if age not in [0,1,2,3,4,5,6,7,8,10,15,23,25,26,27,29,35,36,45,55] and not (route=="claude_trap" and age>=37 and age<=42):continue
		var label:="%s-%02d"%[route,age]
		var field=app.main_view.board.get_node_or_null("M8LivingTerrain")
		if not is_instance_valid(field) or not field.m9_ink:
			t.verify(false,"M9 ground canvas missing after board refresh");return
		var terrain:Array=[]
		for e:Dictionary in field.effects:
			var row:Dictionary={"kind":e.tag}
			if e.tag=="fire":row.samples=e.points.size();row.road=e.points;row.age=e.age
			terrain.append(row)
		var commits:Array=[]
		for event:Dictionary in m.route_events:
			if event.id==g.id and event.tick==age:
				commits.append([event.kind,event.target,event.amount,event.get("m8_leg","")])
				if event.kind=="ember_spread":confirm_jump=true
		await t.shot("m9-fire-"+label)
		var snap:Dictionary={"tick":age,"host_hp":host.hp,"neighbor_hp":escort.hp,"events":commits,"ground":terrain}
		if m.has_method("m10_active") and m.m10_active():
			snap.m10_body=field.burn_ink.last_drawn.duplicate(true)
			snap.host_id=host.id;snap.neighbor_id=escort.id
			snap.body_layer=field.burn_ink.z_index
			# The native scene records the render pass, not just model eligibility.
			for drawn:Dictionary in snap.m10_body.values():
				t.verify(float(drawn.band_bottom)<=drawn.foot.y+2.,"M10 side flames remain above lower HP bar")
		snaps.append(snap)
	t.verify(host.hp<initial_host_hp,"native direct+ground real HP "+route)
	if route=="claude_trap":t.verify(confirm_jump and escort.hp<200,"E2 real transfer and delayed recipient HP both observed")
	else:t.verify(escort.hp<200,"upstream E2 native furrow spends enemy HP on the true road")
	t.observations.append({"m9_fire_controlled":{"id":gid,"route":route,"controlled":true,"initial_grain":100,"selected_pad":geo.pad,"bend_score":geo.bend,"center":str(point(m,geo.at)),"frames":snaps}})

static func run(t)->void:
	if DisplayServer.get_name()=="headless" or t.app.model.get("m9_enabled")!=true:
		t.verify(false,"actual signed M9 + visible window required for fire film");return
	var board=t.app.main_view.board;var floor_ink=board.get_node_or_null("M8LivingTerrain")
	var actors=t.app.main_view.actor_layer
	t.verify(floor_ink!=null and floor_ink.m9_ink and floor_ink.get_index()<actors.get_index() and floor_ink.z_index<=actors.z_index,"M9 live fire canvas below actor canvas, not the cloud air pass")
	var atlas:=FireArt.sheet()
	t.verify(atlas!=null and atlas.get_size()==Vector2(512,192),"single original M9 fire atlas actually loaded")
	await OldFilm.run(t) # normal-grain, real purchases/start; inherited 'm8-action-' filenames retained.
	var app=t.app;var was:bool=app.is_processing();var paused:bool=app.paused;var speed:float=app.speed
	app.set_process(false);app.paused=false;app.speed=1.
	for route in ["claude_fold","claude_trap"]:await controlled(t,route)
	app.paused=paused;app.speed=speed;app.set_process(was)

