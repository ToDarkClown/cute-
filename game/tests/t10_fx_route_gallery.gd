extends RefCounted
const Camera=preload("res://tests/rework_r2_frame_clock.gd")
## Real committed resolver casts with explicitly staged opponents/wounds; not natural campaign balance.
const Gallery=preload("res://tests/t10_fx_gallery.gd")
static func foe(m,lane:int,dist:float,key:String="slime"):
	var row={"lane":lane,"enemy":key}
	if key=="shell_thrower":row.throw_damage=6
	m.combat.spawn(row)
	var e:Dictionary=m.state.battle.enemies.back()
	e.distance=clampf(dist,0,m.path_length(lane)-5);e.hp=170;e.max_hp=170
	return e
static func prepare(t,actor:String,rid:String):
	var m=t.app.model
	if not m.start_mission(false,"G134"):return {}
	var b=m.state.battle
	b.food=100
	var pad=0 if actor=="longneck" else 2
	if actor=="healer":pad=3
	if not m.place(actor,pad):return {}
	var g:Dictionary=b.guardians.back()
	var friend={}
	if rid=="mushroom_burst" or rid=="healer_leaf":
		if not m.place("bigmouth",4 if rid=="mushroom_burst" else 5):return {}
		friend=b.guardians.back()
	m.chosen_routes[actor]=rid
	if not m.train(m.quote(g.id)) or not m.train(m.quote(g.id)) or not m.start_wave():return {}
	m.combat.rebuild_values()
	var f={"m":m,"b":b,"c":m.combat,"g":g,"friend":friend,"rid":rid,"actor":actor}
	return f

static func make_targets(f):
	var m=f.m
	var dist=0.;var best=INF
	var g=f.g
	if f.rid=="healer_leaf":
		for j in 41:
			f.c.guardians([],[]);f.b.tick+=1
		return
	var origin:Vector2=m.pad_position(g.pad)
	if f.rid=="mushroom_burst":origin=m.pad_position(f.friend.pad)
	else:origin+=Vector2(150,-56)
	for j in range(5,int(m.path_length(0))-5,3):
		var p:Vector2=m.enemy_position({"lane":0,"distance":float(j)})
		var gap=p.distance_squared_to(origin)
		if gap<best:best=gap;dist=j
	var front=foe(m,0,dist,"shell_thrower" if f.rid=="longneck_snipe" else "slime")
	if f.rid=="mushroom_burst":
		foe(m,0,dist-1.42*f.c.values(g).splash_radius)
		f.c.block_enemies();f.friend.cooldown=110
	if f.rid=="mushroom_mat":
		var old=foe(m,0,dist-65.)
		var first=f.c.action(g.id,old.id,8,g.actor);first.primary=true
		first.x=f.c.pos(old).x;first.y=f.c.pos(old).y
		f.c.apply_attack(first,{})
		f.b.tick+=1
	if f.rid=="longneck_pierce":
		foe(m,0,dist+24);foe(m,0,dist+48)
	if f.rid=="longneck_snipe":front.throw_at=f.b.tick+20
	if f.actor=="longneck":g.attack_count=3
	f.b.focus_id=front.id
static func cast(f):
	if f.rid=="healer_leaf":
		var o=f.friend
		o.hp=ceili(f.m.stats(o.actor).hp*.35)+1
		f.c.apply_attack(f.c.action(99211,o.id,10,"slime","enemy"),{})
	else:
		var hits=[]
		f.c.guardians(hits,[])
		for a in hits:f.c.apply_attack(a,{})

static func run(t):
	var app=t.app;var m=app.model
	if not m.t10_growth:return
	var results=[]
	var old_scale:=Engine.time_scale;Engine.time_scale=.42
	var cases=[["mushroom","mushroom_burst","echo"],["mushroom","mushroom_mat","echo"],["longneck","longneck_pierce","pierce"],["longneck","longneck_snipe","interrupt"],["healer","healer_leaf","rescue"]]
	for row in cases:
		var actor=str(row[0]);var rid=str(row[1]);var required=str(row[2])
		var f=prepare(t,actor,rid)
		t.verify(not f.is_empty(),"G134 real paid II "+rid)
		if f.is_empty():continue
		make_targets(f)
		app.paused=false;app.speed=1;app.main_view.rebuild();app.get_node("ReworkPresentation").sync()
		app.main_view.refresh();app.main_view.sync_actors();await t.frames(2)
		var seq=0 if m.route_events.is_empty() else int(m.route_events[-1].seq)
		m.events.clear();cast(f)
		var events=m.events.duplicate(true)
		var receipts=m.route_events.filter(func(e):return e.seq>seq and e.kind==required)
		t.verify(not receipts.is_empty(),"committed route "+rid+"/"+required)
		var layer=app.get_node("ReworkPresentation").guardian_fx
		app.dispatch_battle_events(f.b.wave,f.b.tick)
		if is_instance_valid(layer):
			layer.read_routes()
		var xf=app.main_view.board.get_global_transform_with_canvas()
		var graph=[] if not is_instance_valid(layer) else layer.active.duplicate(true)
		var dest=m.pad_position(f.g.pad) if receipts.is_empty() else receipts[-1].point
		var mid=(m.pad_position(f.g.pad)+dest)*.5
		var cues=[]
		var last:=.38
		for fx in graph:
			if fx.kind!=required:continue
			last=maxf(last,-float(fx.age)+float(fx.duration)*.82)
		for at in [.035,.15,.265,.38,maxf(.48,last),maxf(.58,last+.13)]:
			cues.append({"when":at,"label":"cast / transfers","name":"route-%s-%d.png"%[rid,cues.size()]})
		var native:Array=await Camera.capture(t,layer,cues,rid,Camera.native_rect(t,mid-Vector2(0,22),Vector2i(452,274)))
		results.append({"route":rid,"level":f.b.level,"tier":m.tier(f.g.id),"expected":required,"receipt":receipts,"formal":events,"ink":graph,"balance_case":false,"native_clock":native})
	Engine.time_scale=old_scale
	var file=FileAccess.open(t.report_path.get_base_dir().path_join("priority-route-events.json"),FileAccess.WRITE)
	if file:file.store_string(JSON.stringify(results,"\t"));file.close()

