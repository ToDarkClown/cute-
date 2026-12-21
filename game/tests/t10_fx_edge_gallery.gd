extends RefCounted
## Only the isolated preview can load this native viewport probe. No model or art is fabricated by the renderer.
static func setup(t,mode:String)->Dictionary:
	var app=t.app;var m=app.model
	t.verify(m.start_mission(false,"G134"),"start isolated fixture "+mode)
	var b:Dictionary=m.state.battle
	m.state.settings.tutorial=false;b.food=100
	var pad=-1;var second=-1;var key="";var road=0;var dist=0.;var best=INF
	if mode=="box":
		for candidate in m.points:
			for i in m.map_data().pads.size():
				if m.placement_error("mushroom",i)!="":continue
				var gap=m.pad_position(i).distance_to(m.points[candidate])
				if gap<float(m.stats("mushroom").radius) and absf(gap-142)<best:
					key=candidate;best=absf(gap-142);pad=i
	else:
		# Find positions along the actual sampled road that both guardians can reach legally.
		var c=m.combat
		c.spawn({"lane":0,"enemy":"slime"})
		var probe:Dictionary=b.enemies.pop_back()
		for lane in m.map_data().paths.size():
			probe.lane=lane
			for d in range(70,940,14):
				probe.distance=d;var q:Vector2=m.enemy_position(probe)
				for i in m.map_data().pads.size():
					if m.placement_error("mushroom",i)!="" or m.pad_position(i).distance_to(q)>m.stats("mushroom").radius-10:continue
					for j in m.map_data().pads.size():
						if i==j or m.placement_error("longneck",j)!="" or m.pad_position(j).distance_to(q)>m.stats("longneck").radius-10:continue
						var score=q.distance_to(Vector2(470,180))+absf(m.pad_position(i).distance_to(q)-130)*.1
						if score<best:best=score;road=lane;dist=d;pad=i;second=j
	t.verify(pad>=0,"legal target and guardian reach "+mode)
	if pad<0:return {}
	if mode=="miss":t.verify(m.place("longneck",second),"earlier leaf arrow on legal pad")
	t.verify(m.place("mushroom",pad),"legal mushroom "+mode)
	if b.guardians.is_empty():return {}
	var guard:Dictionary=b.guardians.back()
	t.verify(m.start_wave(),"real wave started "+mode)
	var c=m.combat;c.rebuild_values()
	if mode!="box":
		c.spawn({"lane":road,"enemy":"slime"})
		var foe:Dictionary=b.enemies.back();foe.distance=dist;foe.hp=1
		if mode=="last":
			b.spawn_cursor=m.wave_queue().size()
		if mode=="crowd":
			foe.hp=foe.max_hp if foe.has("max_hp") else m.definition("slime",false).hp
			for j in 17:
				c.spawn({"lane":road,"enemy":"slime"});b.enemies.back().distance=dist-35+j*4
	app.paused=false;m.state.settings.main_speed_index=0;app.main_view.rebuild();app.get_node("ReworkPresentation").sync()
	app.main_view.refresh();app.main_view.sync_actors()
	await t.frames(2)
	var layer=app.get_node("ReworkPresentation").guardian_fx
	t.verify(is_instance_valid(layer),"renderer bound "+mode)
	if not is_instance_valid(layer):return {}
	layer.set_process(false)
	return {"m":m,"b":b,"g":guard,"fx":layer,"box":key}

static func box_edges(t):
	var x=await setup(t,"box")
	if x.is_empty():return
	var m=x.m;var b:Dictionary=x.b;var layer=x.fx;var key=x.box
	t.verify(m.command_box(b.id,b.wave,key) and m.command_box(b.id,b.wave,key),"order and cancel same real treasure")
	var start=int(m.left[key])
	m.clean_step();layer.read_chips()
	t.verify(m.order=="" and int(m.left[key])==start and layer.active.is_empty(),"cancel before shot: no lost durability, no fake box fx")
	var g:Dictionary=x.g;m.state.settings.reduced_motion=true
	t.verify(m.command_box(b.id,b.wave,key),"new focus after cancellation")
	m.clean_step();layer.read_chips()
	var items=layer.active.filter(func(f):return f.kind=="box")
	t.verify(items.size()==1 and m.left[key]==start-1,"one committed chip creates one projectile at real treasure")
	if items.is_empty():return
	var shot:Dictionary=items[0]
	t.verify(shot.reduced and (shot.b as Vector2).distance_to(m.points[key])<.01,"reduced mode retains actual endpoint")
	layer._process(.06);t.app.paused=true
	var at=float(shot.age);layer._process(.1)
	t.verify(is_equal_approx(at,float(shot.age)),"pause freezes active projectile")
	await t.shot("01-pause-reduced-960")
	t.app.paused=false
	for i in 3:t.app.cycle_speed()
	t.verify(is_equal_approx(t.app.speed,3.),"actual speed setting reached 3x")
	layer._process(.04)
	t.verify(is_equal_approx(float(shot.age)-at,.12),"3x advances 0.04 s by 0.12 presentation seconds")
	await t.shot("02-3x-reduced-960")
	var dur_before=int(m.left[key]);layer._process(.1)
	t.verify(m.left[key]==dur_before and g.cooldown>0,"presentation never spends another durability or resets cooldown")
	t.verify(m.start_mission(false,"G134"),"restart while old effect pending")
	layer.sync_identity()
	t.verify(layer.active.is_empty() and layer.prior.is_empty(),"restart clears prior projectile/timers")
	m.state.settings.main_speed_index=0;m.state.settings.reduced_motion=false

static func combat_edge(t,mode:String):
	var x=await setup(t,mode)
	if x.is_empty():return
	var m=x.m;var b:Dictionary=x.b;var g:Dictionary=x.g;var layer=x.fx
	var w=int(b.wave);var k=int(b.tick)
	if mode=="last":m.tick()
	else:
		var a=[];var h=[];m.events=[];m.combat.guardians(a,h)
		a.sort_custom(func(one,two):return one.from<two.from if one.from!=two.from else one.to<two.to)
		var chains={}
		for shot in a:m.combat.apply_attack(shot,chains)
		m.combat.departures()
	var receipts=m.events.duplicate(true)
	t.app.dispatch_battle_events(w,k);layer.read_routes()
	var shots=layer.active.filter(func(f):return f.actor=="mushroom" and f.kind=="shot")
	var attempts=receipts.filter(func(ev):return ev.kind=="hit" and ev.get("from",-1)==g.id and ev.get("amount",0)>0)
	var hits=attempts.filter(func(ev):return ev.get("splash_landed",true))
	var numbers=layer.active.filter(func(f):return f.kind=="number" and f.source==g.id)
	if mode=="miss":
		t.verify(attempts.size()==1 and hits.is_empty(),"one attempted splash but zero real HP loss")
		t.verify(numbers.is_empty(),"no false mushroom damage numeral on previously killed foe")
		t.verify(not receipts.filter(func(ev):return ev.kind=="hit" and ev.get("from",-1)!=g.id).is_empty(),"earlier real leaf arrow removes target")
		t.verify(shots.size()==1 and hits.is_empty() and not shots[0].commit,"late mushroom declaration: no fake blast/damage after removed target")
	elif mode=="last":
		t.verify(b.phase!="battle" and b.enemies.is_empty(),"real final kill transitions out of the wave")
		t.verify(not hits.is_empty() and shots.size()==1 and shots[0].commit,"final kill retains only confirmed landing after transition")
		t.verify(not layer.active.filter(func(f):return f.kind=="number" and f.source==g.id).is_empty(),"final hit retains committed numeral without retarget")
	else:
		var cap=int(m.guardian_stats(g).max_targets)
		t.verify(b.enemies.size()==18 and hits.size()==cap and numbers.size()==cap and shots.size()==1 and shots[0].commit,"18 real foes, one blast and exactly the configured hit cap: "+str(cap))
	layer._process(.08 if mode=="last" else .12)
	await t.shot("edge-"+mode+"-960")
	t.observations.append({"edge":mode,"wave_before":w,"tick_before":k,"phase_after":b.phase,"shots":shots.size(),"damage_receipts":hits.size(),"receipts":receipts,"client_size":t.root.size})

static func run(t):
	t.app.set_process(false);t.root.size=Vector2i(960,540);await t.frames(4)
	t.verify(t.root.size==Vector2i(960,540),"actual 960x540 window")
	await box_edges(t)
	await combat_edge(t,"miss")
	await combat_edge(t,"last")
	await combat_edge(t,"crowd")

