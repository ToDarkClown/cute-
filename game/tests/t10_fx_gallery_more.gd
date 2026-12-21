extends RefCounted
const Camera=preload("res://tests/rework_r2_frame_clock.gd")
## Isolated event-gallery fixture on the real G134 map. The combat resolver creates
## every observed event. Placement/available grain and the starting mobs are controlled;
## this is not a natural play-through, nor a balance verdict.
const SETS=[
	["bigmouth","","bite"],["deepseek","","shot"],["claude","","shot"],["fog","","pulse"],["bell","","beat"],
	["deepseek","deepseek_rebound","bounce"],["deepseek","deepseek_pool","follow"],
	["claude","claude_fold","shield"],["claude","claude_trap","bind"],
	["fog","fog_corridor","strip"],["fog","fog_runner","relay"],
	["bell","bell_duet","duet"],["bell","bell_watch","watch"],
	["bigmouth","bigmouth_bump","bump"],["bigmouth","bigmouth_cover","cover"]]
const RECEIPTS={"bounce":"rebound","follow":"pool","shield":"shield","bind":"slow","strip":"mist","relay":"slow","duet":"duet","watch":"watch","bump":"bump","cover":"cover"}

static func at_near(m,p:Vector2)->Dictionary:
	var out={"lane":0,"distance":0.0,"gap":INF}
	for lane in m.map_data().paths.size():
		for d in range(4,int(m.path_length(lane))-4,4):
			var where=m.enemy_position({"lane":lane,"distance":d})
			var gap=p.distance_squared_to(where)
			if gap<out.gap:out={"lane":lane,"distance":float(d),"gap":gap}
	return out

static func far_shot(f)->Dictionary:
	# Reachable lane point around 75% of the real attack radius; favour lateral travel.
	var center:Vector2=f.c.pad(f.g)
	var radius:float=f.c.values(f.g).radius
	var best:float=INF
	var out:Dictionary=f.at
	for lane in f.m.map_data().paths.size():
		for d in range(8,int(f.m.path_length(lane))-8,6):
			var p:Vector2=f.m.enemy_position({"lane":lane,"distance":d})
			var dist:float=p.distance_to(center)
			if dist>radius-8 or dist<radius*.62:continue
			var score:float=absf(dist-radius*.78)+absf(p.y-center.y)*.28
			if score<best:
				best=score;out={"lane":lane,"distance":float(d),"gap":dist*dist}
	return out

static func foe(f,d:float,key:String="slime")->Dictionary:
	var row={"lane":f.at.lane,"enemy":key}
	if key=="shell_thrower":row.throw_damage=8
	f.c.spawn(row)
	var e:Dictionary=f.b.enemies.back()
	e.distance=clampf(d,0.0,f.m.path_length(f.at.lane))
	e.hp=180;e.max_hp=180
	return e

static func pals_for(g:String)->Array:
	if g=="bell":return ["longneck","mushroom"]
	if g=="claude" or g=="bigmouth":return ["healer","longneck"]
	return []

static func prepare(t,g:String,rid:String)->Dictionary:
	var m=t.app.model
	if not m.restart_campaign():return {}
	var b=m.state.battle
	b.food=90
	t.app.paused=true
	m.state.settings.reduced_motion=false
	if not m.place(g,2 if rid=="claude_fold" else 4):return {}
	var main:Dictionary=b.guardians.back()
	var extras:Array=[]
	for friend in pals_for(g):
		var pads=[]
		for i in m.map_data().pads.size():
			if m.placement_error(friend,i)=="":pads.append(i)
		pads.sort_custom(func(a,c):return m.pad_position(main.pad).distance_squared_to(m.pad_position(a))<m.pad_position(main.pad).distance_squared_to(m.pad_position(c)))
		if pads.is_empty() or not m.place(friend,pads[0]):return {}
		extras.append(b.guardians.back())
	if rid!="":
		m.chosen_routes[g]=rid
		if not m.train(m.quote(main.id)):return {}
		if m.t10_growth and not m.train(m.quote(main.id)):return {}
	if not m.start_wave():return {}
	m.combat.rebuild_values()
	return {"m":m,"b":b,"c":m.combat,"g":main,"u":extras,"at":at_near(m,m.pad_position(main.pad))}

static func direct_hit(f,g,e,amt=7):
	var hit=f.c.action(g.id,e.id,amt,g.actor)
	hit.primary=true;hit.x=f.c.pos(e).x;hit.y=f.c.pos(e).y
	f.c.apply_attack(hit,{})

static func cast(f,what:String):
	var g=f.g
	var c=f.c
	if what=="shot":f.at=far_shot(f)
	var d:float=f.at.distance
	var a=foe(f,d)
	var b=a if what=="shot" else foe(f,d-30)
	var z=a if what=="shot" else foe(f,d-52)
	if what=="shot":f.aim=c.pos(a)
	f.m.events.clear()
	match what:
		"shot","bite":
			g.skill_in=160
			for friend in f.u:friend.cooldown=200;friend.skill_in=200
			var hits=[]
			c.block_enemies();c.guardians(hits,[])
			for hit in hits:c.apply_attack(hit,{})
		"pulse","strip":c.fog_fields()
		"beat":c.bells()
		"bounce":
			c.tidal(g);f.b.tick+=1;c.move_enemies()
		"follow":
			c.tidal(g);f.b.tick+=1;c.move_enemies()
			a.distance+=225;c.move_enemies()
		"shield":
			# Put a hurt-box on the nearest ally's adjacent lane, then break the real shield.
			var close=at_near(f.m,c.pad(f.u[0]))
			a.lane=close.lane;a.distance=close.distance
			b.lane=close.lane;b.distance=close.distance-4
			z.lane=close.lane;z.distance=close.distance-6
			c.paper(g)
			for o in [g]+f.u:
				if o.shield>0:
					c.apply_attack(c.action(99091,o.id,25,"slime","enemy"),{})
					break
		"bind":c.paper(g)
		"relay":
			a.move_up_until=60;b.move_up_until=60;c.fog_fields()
			a.move_up_until=0;f.b.tick+=1;c.fog_fields()
		"duet":
			c.bells()
			for friend in f.u:friend.cooldown=40;direct_hit(f,friend,a)
		"watch":
			c.bells();g.cooldown=100
			for friend in f.u:c.apply_attack(c.action(99091,friend.id,7,"slime","enemy"),{})
		"bump":
			c.block_enemies();g.hp-=5
			c.settle_heals([{"from":f.u[0].id,"to":g.id,"amount":5,"snail":false}])
			direct_hit(f,g,a)
		"cover":
			c.block_enemies()
			var slinger=foe(f,d-110,"shell_thrower")
			c.hit_throw(slinger.id,slinger.actor,9,f.u[0],{})

static func run(t):
	var report=[]
	var old_scale:=Engine.time_scale;Engine.time_scale=.56
	var app=t.app
	var m=app.model
	var mv=app.main_view
	app.set_process(false)
	app.focused=true;app.paused=true
	if app.modal_open:app.close_modal()
	for job in SETS:
		var f=prepare(t,job[0],job[1])
		t.verify(not f.is_empty(),"five-gallery fixture "+str(job[2]))
		if f.is_empty():continue
		var key:String=job[0]+"-"+job[2]
		mv.rebuild();await t.frames(2)
		var ui=app.get_node("ReworkPresentation")
		ui.sync()
		var surface=ui.guardian_fx
		mv.sync_actors()
		if is_instance_valid(surface):
			surface.sync_identity()
		app.paused=false
		cast(f,job[2])
		mv.sync_actors()
		var events=f.m.events.duplicate(true)
		for ev in events:mv.present(ev)
		if is_instance_valid(surface):surface.read_routes()
		var receipt=""
		if RECEIPTS.has(job[2]):
			var required:String=RECEIPTS[job[2]]
			var fired:Array=f.m.route_events.filter(func(e):return e.kind==required)
			if required=="pool" and fired.size()<2:fired.clear()
			receipt=required if fired.size()>0 else "not-observed"
			t.verify(receipt==required,"observed real route: "+key)
		var inks:Array=[]
		if is_instance_valid(surface):
			for fx in surface.active:inks.append([fx.actor,fx.kind,fx.tier,fx.a,fx.b,fx.tag,fx.points])
			t.verify(not inks.is_empty(),"new ink from committed actions: "+key)
			if RECEIPTS.has(job[2]):t.verify(inks.any(func(ink):return ink[1]==RECEIPTS[job[2]]),"corresponding native effect: "+key)
		report.append({"sample":key,"kind":"controlled G134 resolver event, not natural battle","seed":f.b.seed,"tier":m.tier(f.g.id),
			"guard_pad":f.g.pad,"expected_receipt":receipt,"events":events,"routes":f.m.route_events.duplicate(true),
			"ink":inks,"sample_seconds":[.055,.19,.39,.52],"aim_distance":f.c.pad(f.g).distance_to(f.aim) if f.has("aim") else -1,
			"hp":f.b.guardians.map(func(o):return o.hp),"enemy_hp":f.b.enemies.map(func(o):return o.hp),"food":f.b.food})
		if f.has("aim"):
			t.verify(f.c.pad(f.g).distance_to(f.aim)>125.0 and f.c.pad(f.g).distance_to(f.aim)<=f.c.values(f.g).radius,"normal distant projectile: "+key)
		var origin:Vector2=m.pad_position(f.g.pad)
		var center:Vector2=(origin.lerp(f.aim,.48)-Vector2(0,22) if f.has("aim") else origin-Vector2(4,38))
		var rect:=Camera.native_rect(t,center,Vector2i(540,290))
		if f.has("aim"):
			var xf:Transform2D=mv.board.get_global_transform_with_canvas()
			var scale_v:=Vector2(t.root.get_texture().get_size())/Vector2(t.root.get_visible_rect().size)
			t.verify(rect.has_point(Vector2i((xf*origin)*scale_v)) and rect.has_point(Vector2i((xf*f.aim)*scale_v)),"crop contains both endpoints: "+key)
		var cues=[]
		for at in [.055,.19,.39,.52]:cues.append({"when":at,"label":"shared-clock","name":"five_"+key+"_"+str(roundi(at*1000))+"ms.png"})
		var native:Array=await Camera.capture(t,surface,cues,key,rect,1 if key=="deepseek-shot" else -1)
		report[-1].shared_clock_frames=native
		if is_instance_valid(surface) and f.has("aim") and native.size()>=3:
			for idx in [0,1]:
				t.verify(not native[idx].items.any(func(x):return x.kind=="number" and not x.scheduled),"no numbers in flight: "+key+"/"+str(native[idx].rendered_s))
			t.verify(native[2].items.any(func(x):return x.kind=="number" and not x.scheduled),"number after contact: "+key)
	Engine.time_scale=old_scale
	var file=FileAccess.open(t.report_path.get_base_dir().path_join("five-fx-events.json"),FileAccess.WRITE)
	if file:file.store_string(JSON.stringify(report,"\t"));file.close()
	t.observations.append({"five_fx_scenarios":report.size(),"evidence":"five-fx-events.json","not_observed":report.filter(func(row):return row.expected_receipt=="not-observed").map(func(row):return row.sample)})

