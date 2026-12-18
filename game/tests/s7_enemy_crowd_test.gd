extends SceneTree
const App = preload("res://scenes/garden_guard/app.tscn")
const Model = preload("res://scripts/garden_guard/s5_model.gd")
const Profiles = preload("res://scripts/garden_guard/s7_growth_profiles.gd")
const Layout = preload("res://scripts/garden_guard/s7_enemy_crowd_layout.gd")
const Surface = preload("res://scripts/garden_guard/s5_route_surface.gd")
var failures := []
var samples := {}
var app
var outdir: String
var native: bool

func _initialize():
	call_deferred("run")

func ck(ok: bool, message: String):
	if not ok and message not in failures:
		failures.append(message)
		push_error(message)

func probe(routes: Array):
	var layout = Layout.new()
	var b := {"tick":0,"wave":0,"enemies":[]}
	# Cross-lane fixture: different mouths converge on the same final segment.
	for j in 4:
		b.enemies.append({"id":j+1,"hp":4,"lane":j%2,"distance":250. if j%2==0 else 300.,"pose":"move","target":-1})
	for i in 6:
		b.tick=i;layout.update(b,routes)
	var coords := {}
	for e in b.enemies:
		var off: Vector2=layout.sample(e.id,1.)
		coords[roundi(off.y)]=true
		ck(absf(off.x)<.001 and absf(off.y)<=11.01,"shoulders across merged routes")
	ck(coords.size()==3,"merged cluster has three distinct shoulders")
	b.enemies[0].boss={};b.enemies[1].target=219;b.enemies[2].burrow_state="underground"
	b.tick+=1;layout.update(b,routes)
	for j in 3:ck(layout.sample(j+1,1.)==Vector2.ZERO,"anchored actor "+str(j))
	b.enemies[3].actor="frost_moth";b.tick+=1;layout.update(b,routes)
	ck(layout.sample(4,1.)==Vector2.ZERO,"flying moth stays on course")
	b.enemies[3].actor="slime"
	b.enemies=[b.enemies[3]]
	for i in 6:b.tick+=1;layout.update(b,routes)
	ck(layout.sample(4,1.)==Vector2.ZERO,"single returns to centre")
	for d in [0.,.2,149.8,150.,150.2,599.8,600.]:
		var bend=Surface.ActorRoute.new(PackedVector2Array([Vector2.ZERO,Vector2(150,0),Vector2(150,450)]))
		for i in 3:b.enemies.append({"id":i+10,"hp":1,"lane":0,"distance":d})
		b.enemies.pop_front();layout.clear()
		for i in 6:b.tick+=1;layout.update(b,[bend])
		for e in b.enemies:ck(layout.sample(e.id,1.).length()<.001,"corner/endpoint "+str(d))
		b.enemies=[{"id":30,"hp":1,"lane":0,"distance":d}]
	b.enemies=[]
	for i in 7:
		b.enemies.append({"id":i+1,"hp":4,"lane":0,"distance":220.+i,"pose":"move","target":-1})
	b.enemies[-1].boss={}
	layout.clear()
	for i in 4:
		b.tick+=1;layout.update(b,routes)
		ck(layout.groups.size()==(1 if i==3 else 0),"stable delay before count "+str(i))
	ck(layout.groups[0].n==6,"count excludes adjacent boss")
	var seen_revision: int=layout.revision
	b.enemies.clear();layout.update(b,routes)
	ck(layout.groups.is_empty() and seen_revision!=layout.revision,"empty at same tick invalidates visible count")
	seen_revision=layout.revision;layout.clear()
	ck(seen_revision!=layout.revision,"paused battle replacement invalidates visible count")
	return coords.keys()

func test_wave(level: String, counter: int):
	app.close_modal();app.model.state.mission_counter=counter
	app.new_mission(false,level);app.close_modal();app.clear_notice();app.dismiss_resource_floats()
	var m=app.model;var b: Dictionary=m.state.battle
	var waves:Array=m.level().waves
	var wave: int=waves.find_custom(func(row):return row.spawns.any(func(spawn):return spawn.get("boss",false)))
	b.wave=maxi(wave,0);b.food=120
	for a in [[0,"bigmouth"],[1,"healer"],[2,"longneck"],[3,"mushroom"],[4,"deepseek"],[5,"claude"]]:
		if a[0]<b.route.pads.size():m.place(a[1],a[0])
	app.start_or_resume();app.close_modal();app.paused=false;app.accumulator=m.STEP
	app.main_view.sync_scene();app.main_view.sync_actors();app.main_view.refresh();app.dismiss_resource_floats()
	var v=app.main_view
	var routes: Array=v.route_surface.actor_routes
	var scout=Model.new();scout.state=m.state.duplicate(true)
	var scout_layout=Layout.new();var best:=0.;var selected: int=b.tick;var view_costs: Array[int]=[]
	var history: Array[int]=[]
	for i in 1400:
		var sb: Dictionary=scout.state.battle
		if sb.phase!="battle": break
		scout.tick()
		var start:=Time.get_ticks_usec()
		scout_layout.update(sb,routes)
		view_costs.append(Time.get_ticks_usec()-start)
		history.append(sb.hash())
		# Choose the frame where multiple close pairs gain the most visible separation.
		var gain:=0.
		for j in sb.enemies.size():
			var a: Dictionary=sb.enemies[j]
			if a.hp<=0:continue
			var p: Vector2=scout.enemy_position(a)
			var o: Vector2=scout_layout.sample(a.id,1.)
			for k in range(j):
				var c: Dictionary=sb.enemies[k]
				if c.hp<=0:continue
				var q: Vector2=scout.enemy_position(c)
				if p.distance_squared_to(q)<30.*30.:
					gain+=maxf(0.,(p+o).distance_to(q+scout_layout.sample(c.id,1.))-p.distance_to(q))
		var weight:=gain+(1000. if not scout_layout.groups.is_empty() else 0.)
		if weight>best:best=weight;selected=sb.tick
	var observed:=0;var moved:=0;var max_error:=0.;var captured:=false;var details: Dictionary={}
	for i in history.size():
		m.tick()
		v.sync_actors()
		ck(b.hash()==history[i],level+" identical battle, record and HP every tick")
		for e in b.enemies:
			if not v.nodes.has(e.id) or e.hp<=0:continue
			var node=v.nodes[e.id]
			var true_pos: Vector2=m.enemy_position(e)
			max_error=maxf(max_error,node.position.distance_to(true_pos))
			if v.crowd_layout.sample(e.id,1.).length()>.3:moved+=1
			ck(v.skill_actor_anchor(e).is_equal_approx(node.position),level+" skill target tracks actual sprite")
			if e.has("boss") or e.target>=0 or e.burrow_state=="underground":
				ck(v.crowd_layout.sample(e.id,1.)==Vector2.ZERO,level+" pinned")
		observed+=1
		if native and b.tick==selected and not captured:
			captured=true
			var saved: Dictionary={}
			v.crowd_badge.hide()
			var moved_at_peak:=0
			for e in b.enemies:
				var view=v.nodes[e.id]
				var route=routes[int(e.lane)]
				var p: Vector2=m.enemy_position(e)
				var old: Vector2=p+(route.point_at(e.distance)-p).limit_length(12.)
				saved[e.id]=view.position
				if old.distance_to(view.position)>.3:moved_at_peak+=1
				view.position=old
			v.refresh()
			await process_frame;await RenderingServer.frame_post_draw
			ck(root.get_texture().get_image().save_png(outdir.path_join(level+"-before.png"))==OK,level+" before image")
			v.crowd_badge.show()
			for id in saved:
				v.nodes[id].position=saved[id]
			await process_frame;await RenderingServer.frame_post_draw
			ck(root.get_texture().get_image().save_png(outdir.path_join(level+"-after.png"))==OK,level+" after image")
			if level=="G300":ck(not v.crowd_badge.boxes.is_empty(),level+" count has a clear spot at actual merge")
			details={"visible_enemies":saved.size(),"moved_in_frame":moved_at_peak,"group_counts":v.crowd_layout.groups.duplicate(true),"visible_badges":str(v.crowd_badge.boxes)}
			if level=="G300":
				# Rebuild the active view from another battle on the exact same tick,
				# without waiting for unpause or another model step.
				var swapped: Dictionary=b.duplicate(true)
				swapped.enemies=[];app.paused=true;m.state.battle=swapped
				v.sync_actors()
				ck(v.crowd_badge.boxes.is_empty(),level+" paused same-tick battle swap clears old on-screen count")
				m.state.battle=b;app.paused=false;v.sync_actors()
	ck(observed>10 and best>1. and moved>0,level+" natural overlap exercised")
	ck(max_error<=12.01,level+" legacy world-to-art error bound")
	if native:ck(captured,level+" native capture")
	view_costs.sort()
	details.merge({"ticks_equal":observed,"wave":wave+1,"seed":b.seed,"selected_tick":selected,"sum_pair_separation_gained":fmod(best,1000.),"offset_enemy_ticks":moved,"max_error":max_error,"layout_tick_p95_us":view_costs[ceili(view_costs.size()*.95)-1],"layout_tick_max_us":view_costs.max()})
	samples[level]=details
	print("CROWD ",level," ",details)

func run():
	var args=OS.get_cmdline_user_args()
	if args.size()<2 or not "--test-user" in args:quit(2);return
	outdir=args[0].get_base_dir();native=DisplayServer.get_name()!="headless"
	samples["controlled_merge_offsets"]=probe([Surface.ActorRoute.new(PackedVector2Array([Vector2.ZERO,Vector2(500,0)])),Surface.ActorRoute.new(PackedVector2Array([Vector2(0,50),Vector2.ZERO,Vector2(500,0)]))])
	app=App.instantiate();root.add_child(app)
	for i in 10:await process_frame
	app.set_process(false);app.main_view.set_process(false)
	Profiles.install(app.model,"C",299)
	app.model.state.profile.cleared=app.model.campaign.ids().duplicate()
	app.model.state.profile.campaign_recruits=["bigmouth","healer","longneck","fog","mushroom","bell","deepseek","claude"]
	if native:app.main_size=Vector2i(1280,720);app.last_main_window_size=app.main_size;root.size=app.main_size
	await test_wave("G250",7)
	await test_wave("G300",3)
	var f=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"failures":failures,"samples":samples,"backend":DisplayServer.get_name()},"\t"));f.close()
	app.audio.stop_all();quit(0 if failures.is_empty() else 1)
