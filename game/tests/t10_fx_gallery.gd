extends RefCounted
const Camera=preload("res://tests/rework_r2_frame_clock.gd")
## Photography of committed combat events in the real game viewport, NOT a natural win.
## The deterministic setup selects G134 legal pads, a real road position, and wounded patients.
## Preparation money, the slimes' starting distances and pre-selected routes belong to the fixture.
static func pad_for(m,actor:String,prefer:Vector2)->int:
	var best=-1;var dist=INF
	for i in m.map_data().pads.size():
		if m.placement_error(actor,i)!="":continue
		var cost=m.pad_position(i).distance_to(prefer)
		if cost<dist:dist=cost;best=i
	return best

static func medic_pads(m)->Array:
	var free=[]
	for i in m.map_data().pads.size():
		if m.placement_error("healer",i)=="":free.append(i)
	var best=[];var best_mid=INF
	for h in free:
		for one in free:
			if one==h or m.pad_position(h).distance_to(m.pad_position(one))>m.stats("healer").radius:continue
			for two in free:
				if two in [h,one] or m.pad_position(h).distance_to(m.pad_position(two))>m.stats("healer").radius or m.pad_position(one).distance_to(m.pad_position(two))>126:continue
				for three in free:
					if three in [h,one,two] or m.pad_position(two).distance_to(m.pad_position(three))>126:continue
					var cost=m.pad_position(h).distance_to(Vector2(440,245))
					if cost<best_mid:best_mid=cost;best=[h,one,two,three]
	return best

static func record(t,actor:String,route:String,rank:int,stamp:String,crowd:bool=false):
	var app=t.app;var m=app.model
	var level="G017" if actor=="healer" else "G134"
	t.verify(m.start_mission(false,level),"start fixture "+stamp)
	var b=m.state.battle
	m.state.settings.tutorial=false
	b.food=100 # isolated encounter setup only
	# Reuse a naturally available three-recipient support chain recorded on this authored map.
	var team=[]
	if actor=="healer":
		var pads=medic_pads(m)
		t.verify(pads.size()==4,level+" legal 4-pad healer chain")
		if pads.size()!=4:return
		for j in 4:
			var who="healer" if j==0 else "bigmouth"
			t.verify(m.place(who,pads[j]),"legal "+who+" placement")
			team.append(b.guardians.back())
	else:
		var i=pad_for(m,actor,Vector2(480,250))
		t.verify(i>=0 and m.place(actor,i),"legal "+actor+" placement")
		if b.guardians.is_empty():return
		team.append(b.guardians[0])
	var g:Dictionary=team[0]
	if route!="":
		m.chosen_routes[actor]=route
		for j in rank:t.verify(m.train(m.quote(g.id)),"actual 4 grain training for test "+stamp+" "+str(j))
	t.verify(m.start_wave(),"start real encounter "+stamp)
	var c=m.combat;c.rebuild_values()
	var p=m.pad_position(g.pad)
	if actor!="healer":
		c.spawn({"lane":0,"enemy":"slime"})
		var foe:Dictionary=b.enemies.back()
		var best=INF;var chosen=.0
		var span=float(m.guardian_stats(g).radius)
		for dist in range(10,1400,4):
			foe.distance=dist;var q=m.enemy_position(foe)
			var gap=q.distance_to(p)
			if gap>=span-8:continue
			var score=absf(gap-minf(138,span*.77))+.12*q.distance_to(Vector2(430,250))
			if score<best:best=score;chosen=dist
		t.verify(best<INF,"true target inside normal range")
		foe.distance=chosen
		if crowd:
			b.focus_id=foe.id
			for gap in [-27.,-13.,16.,31.,44.]:
				c.spawn({"lane":0,"enemy":"slime"})
				b.enemies.back().distance=clampf(chosen+float(gap),0,m.path_length(0)-2)
		if route=="longneck_pierce":g.attack_count=3
	else:
		for j in range(1,4):
			var cap:int=m.stats(team[j].actor).hp
			# Fix relative missing HP so the committed chain uses the contiguous legal ordering.
			team[j].hp=maxi(1,roundi(cap*[0.,.42,.62,.80][j]))
	app.paused=false;app.speed=1;app.main_view.rebuild();app.get_node("ReworkPresentation").sync()
	app.main_view.refresh();app.main_view.sync_actors()
	await t.frames(3)
	var attacks=[];var heals=[]
	m.events.clear();c.guardians(attacks,heals)
	for a in attacks:c.apply_attack(a,{})
	c.settle_heals(heals)
	var source_events=m.events.duplicate(true)
	t.verify(not source_events.filter(func(ev):return ev.kind in ["heal","hit"] and ev.get("from",-1)==g.id and ev.get("amount",0)>0).is_empty(),"real committed target "+stamp)
	if crowd:
		var confirmed:Array=source_events.filter(func(ev):return ev.kind=="hit" and ev.get("from",-1)==g.id and ev.get("splash_landed",false))
		t.verify(confirmed.size()==int(m.guardian_stats(g).max_targets),"six real foes; one bomb at configured contact cap "+stamp)
	var layer=app.get_node("ReworkPresentation").guardian_fx
	var previous:int=layer.serial if is_instance_valid(layer) else 0
	app.dispatch_battle_events(b.wave,b.tick)
	if is_instance_valid(layer):layer.read_routes();layer.read_chips()
	var cam=app.main_view.board.get_global_transform_with_canvas()
	var view=app.get_viewport()
	var recipients=[]
	for ev in source_events:
		if ev.kind in ["hit","heal"] and ev.get("from",-1)==g.id:
			var where=Vector2.ZERO
			if actor=="healer":where=m.pad_position(m.unit(ev.to).pad)
			else:
				for en in b.enemies:
					if en.id==ev.to:where=m.enemy_position(en)
			recipients.append({"to":ev.to,"position":where,"amount":ev.amount})
	var new_fx:Array=[]
	if is_instance_valid(layer):
		for z in layer.ledger:
			if z.seq>=previous:new_fx.append(z.duplicate(true))
		t.verify(not new_fx.is_empty(),"window presenter recorded receipt "+stamp)
		if actor=="healer" and route=="healer_relay":t.verify(new_fx.filter(func(z):return z.kind=="relay").size()==2,"two actual sequential healer links")
	var base={}
	for ev in new_fx:
		if ev.kind in ["shot","rescue"]:base=ev;break
	var d:=float(base.get("duration",.35))
	var decay:=d+.14 if actor=="mushroom" and m.t10_r2_fx else d*.915
	var timeline=[.0,.12*d,.31*d,.46*d,.565*d,.623*d,.79*d,.865*d,decay,maxf(decay+.04,.51),maxf(decay+.13,.65),maxf(decay+.23,.79)]
	var labels=["launch","wind-up","flight","down","pre-contact","contact","impact","falloff","decay","follow","echo","end"]
	var cues=[]
	for i in timeline.size():cues.append({"when":timeline[i],"label":labels[i],"name":stamp+"_%02d.png"%i})
	var native:Array=await Camera.capture(t,layer,cues,stamp)
	if not base.is_empty():Camera.verify_primary(t,native,base,stamp)
	t.observations.append({"capture":stamp,"seed":m.t10_seed,"fixture":level+" formal combat; deterministic target distances / wounded patients; not a natural win","tier":m.tier(g.id),"source":g.id,"crowd_setup":crowd,"source_pad":p,"screen_origin":cam.origin,"screen_scale":cam.get_scale(),"viewport":view.get_visible_rect().size,"receipts":source_events,"targets":recipients,"fx":new_fx,"routes":m.route_events.duplicate(true),"timeline_s":timeline,"shared_clock_frames":native})

static func run(t):
	t.app.set_process(false)
	t.root.size=Vector2i(1280,720)
	var before=Engine.time_scale
	Engine.time_scale=.28
	var jobs=[["mushroom","",0,"01-mushroom"],["longneck","",0,"02-longneck"],["healer","",0,"03-healer"],["healer","healer_relay",2 if t.app.model.t10_growth else 1,"04-relay"]]
	if t.app.model.t10_r2_fx and t.app.model.t10_growth:jobs.append_array([["mushroom","mushroom_burst",1,"05-mushroom-I"],["mushroom","mushroom_burst",2,"06-mushroom-II"]])
	for row in jobs:
		await record(t,row[0],row[1],row[2],row[3])
	Engine.time_scale=before
	if "t10_r2_hunt" in t.app.model and t.app.model.t10_r2_hunt:await load("res://tests/rework_r2_treasure_gallery.gd").run(t)


static func run_weight(t):
	t.app.set_process(false);t.root.size=Vector2i(1280,720)
	var saved:=Engine.time_scale
	Engine.time_scale=.30
	for row in [["",0,"01-mushroom"],["mushroom_burst",1,"05-mushroom-I"],["mushroom_burst",2,"06-mushroom-II"]]:
		await record(t,"mushroom",row[0],row[1],row[2],true)
	Engine.time_scale=saved
