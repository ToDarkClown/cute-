extends RefCounted
## Native, CONTROLLED, time-stepped photo fixtures. Uses the signed M67 map,
## legal pads, native 4+4 transactions, real unit IDs and real combat resolvers.
## The 100 grain, selected route, enemy coordinates, wounds/readiness and cast
## window are fixture inputs. No PRNG win claim, synthetic FX or invented hits.
const Camera=preload("res://tests/rework_r2_frame_clock.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const Cases={
	"mushroom_mat":["mushroom"],"longneck_snipe":["longneck"],
	"healer_relay":["healer","bigmouth","bigmouth","bigmouth"],
	"bigmouth_bump":["bigmouth","healer"],"deepseek_rebound":["deepseek"],
	"bell_watch":["bell","longneck","mushroom"]}

static func geometry(m,team:Array)->Dictionary:
	var cells:Array=Shop.free_ids(m);var pos:Dictionary={};var pads:Dictionary={}
	for c:int in cells:
		var pad:int=m.m1_layout().cell_to_pad[c]
		pads[c]=pad;pos[c]=m.pad_position(pad)
	var samples:Array=[]
	for d in range(112,int(m.path_length(0))-104,16):
		samples.append([d,m.enemy_position({"lane":0,"distance":float(d)})])
	var best:=INF;var choice:Dictionary={}
	for home:int in cells:
		if not m.placement_error(team[0],pads[home]).is_empty():continue
		var cluster:Array=[home];var cost:=0.
		for who:String in team.slice(1):
			var next:=-1;var shortest:=INF
			for c:int in cells:
				if c in cluster or not m.placement_error(who,pads[c]).is_empty():continue
				var far:=0.
				for k:int in cluster:far=maxf(far,pos[c].distance_to(pos[k]))
				if far<=125.5 and far<shortest:shortest=far;next=c
			if next<0:break
			cluster.append(next);cost+=shortest*.05
		if cluster.size()!=team.size():continue
		for sample:Array in samples:
			var p:Vector2=sample[1];var gap:float=p.distance_to(pos[home])
			if gap>79:continue
			var score:=gap+cost+p.distance_to(Vector2(430,262))*.064
			if score<best:
				best=score;choice={"cells":cluster.duplicate(),"distance":float(sample[0]),"point":p}
	return choice

static func prepare(t,rid:String)->Dictionary:
	var m=t.app.model;var gid:String=m.m3_level_id()
	if not m.start_mission(false,gid):return {}
	var b:Dictionary=m.state.battle;var team:Array=Cases[rid];b.food=100
	var geo:=geometry(m,team)
	if geo.is_empty():return {}
	var units:Array=[]
	for i in team.size():
		var pad:int=m.m1_layout().cell_to_pad[geo.cells[i]]
		if not m.place(team[i],pad):return {}
		units.append(b.guardians.back())
	var g:Dictionary=units[0]
	m.chosen_routes[g.actor]=rid
	var before:int=b.food
	for i in 2:
		var ticket:Array=m.quote(g.id)
		if ticket.is_empty() or not m.train(ticket) or m.train(ticket):return {}
	if b.food!=before-8 or m.tier(g.id)!=2 or not m.start_wave():return {}
	m.combat.rebuild_values()
	for o:Dictionary in units:o.cooldown=0;o.skill_in=0
	return {"m":m,"b":b,"c":m.combat,"u":units,"g":g,"geo":geo,"rid":rid,"before":before,"after":int(b.food),
		"center":(geo.point+m.pad_position(g.pad))*.5-Vector2(0,18),"trace":[],"shots":[],"targets":[]}

static func spawn(f:Dictionary,d:float,who:String="slime")->Dictionary:
	var q:Dictionary={"lane":0,"enemy":who}
	if who=="shell_thrower":q.throw_damage=6
	f.c.spawn(q)
	var e:Dictionary=f.b.enemies.back();e.distance=d;e.hp=200;e.max_hp=200
	f.targets.append(e)
	return e

static func normal(f:Dictionary)->void:
	var hits:Array=[];var heals:Array=[]
	f.c.guardians(hits,heals)
	f.c.settle_heals(heals)
	var chains:Dictionary={}
	for a:Dictionary in hits:f.c.apply_attack(a,chains)

static func record(t,f:Dictionary,label:String)->void:
	var cash={"tick":int(f.b.tick),"stage":label,"friendly":[],"enemy":[],"events":f.m.events.duplicate(true)}
	for o:Dictionary in f.u:
		cash.friendly.append([int(o.id),str(o.actor),int(o.hp),int(o.shield),int(o.cooldown),int(o.target)])
	for e:Dictionary in f.targets:
		cash.enemy.append([int(e.id),str(e.actor),int(e.hp),float(e.distance),int(e.get("throw_at",-1)),int(e.target)])
	f.trace.append(cash)
	t.app.main_view.sync_actors()
	t.app.dispatch_battle_events(f.b.wave,f.b.tick)
	var fx=t.app.get_node("ReworkPresentation").guardian_fx
	fx.read_routes()
	cash["dispatched_native_ink"]=[]
	for item:Dictionary in fx.active:
		if int(item.get("source",-1))==int(f.g.id):cash.dispatched_native_ink.append({"seq":item.seq,"kind":item.kind,"age":item.age,"duration":item.duration,"commit":item.commit})

static func photos(t,f:Dictionary,label:String,times:Array)->void:
	var dir:String=t.report_path.get_base_dir()
	var fx=t.app.get_node("ReworkPresentation").guardian_fx
	var plan:Array=[]
	for i in times.size():
		plan.append({"when":float(times[i]),"label":label+" "+str(i+1),"name":"skill-%s-%s-%02d.png"%[f.rid,label,i+1]})
	var result:Array=await Camera.capture(t,fx,plan,f.rid+"/"+label,Camera.native_rect(t,f.center,Vector2i(520,330)))
	f.shots.append_array(result)
	t.verify(FileAccess.file_exists(dir.path_join(plan.back().name)),"native route crop saved "+f.rid+"/"+label)

static func events(f:Dictionary,kind:String)->Array:
	return f.m.route_events.filter(func(e):return e.id==f.g.id and e.kind==kind)

static func stage(t,f:Dictionary)->void:
	var d:float=f.geo.distance;var e:Dictionary={};var friend:Dictionary={};var other:Dictionary={}
	match str(f.rid):
		"mushroom_mat":
			for off in [0.,-19.,-38.]:spawn(f,d+off)
		"longneck_snipe":
			spawn(f,d+10);e=spawn(f,d,"shell_thrower")
			e.throw_at=int(f.b.tick)+24;e.throw_target=f.g.id
		"healer_relay":
			for j in range(1,f.u.size()):f.u[j].hp-=24-j
			f.center=(f.m.pad_position(f.g.pad)+f.m.pad_position(f.u.back().pad))*.5-Vector2(0,18)
		"bigmouth_bump":
			e=spawn(f,d);other=spawn(f,d-58.);f.g.hp-=8;f.c.block_enemies()
			t.verify(e.target==f.g.id and f.c.held_by.get(e.id,-1)==f.g.id,"real block on native road")
		"deepseek_rebound":
			e=spawn(f,d);other=spawn(f,d-34.)
		"bell_watch":
			e=spawn(f,d,"shell_thrower");friend=f.u[1];other=f.u[2]
			f.center=(f.m.pad_position(friend.pad)+f.m.pad_position(other.pad))*.5-Vector2(0,20)
	var view=t.app.main_view;view.rebuild();t.app.get_node("ReworkPresentation").sync()
	view.refresh();view.sync_actors();await t.frames(3)
	f.m.events.clear()
	await t.shot("skill-"+f.rid+"-00-board")
	var key=""
	match str(f.rid):
		"mushroom_mat":
			normal(f);record(t,f,"real-bomb-fired")
			t.verify(events(f,"mat").size()==1 and events(f,"mat")[0].get("m8_mat_armed",false),"paid mat armed by real projectile hit")
			await photos(t,f,"plant",[.035,.17,.35])
			var hp:int=f.targets[0].hp
			f.b.tick+=28;f.c.settle_throws({});record(t,f,"real-mature-blast")
			t.verify(f.targets[0].hp<hp and events(f,"echo").size()==1,"mature blast cost actual target HP")
			await photos(t,f,"blast",[.025,.135,.30])
			var newcomer:=spawn(f,d-6.)
			hp=newcomer.hp;f.b.tick+=12;f.c.settle_throws({});record(t,f,"real-newcomer-aftershock")
			t.verify(newcomer.hp<hp and events(f,"echo").size()==2 and newcomer.id in events(f,"echo")[-1].get("m8_victim_ids",[]),"E2 later enemy hit independently")
			await photos(t,f,"aftershock",[.035,.16,.31]);key="echo"
		"longneck_snipe":
			var start:int=e.throw_at
			normal(f);record(t,f,"normal-arrow-interrupts")
			t.verify(e.hp<200 and e.throw_at<0 and events(f,"interrupt").size()==1 and events(f,"interrupt")[0].get("m8_cancelled_cast_tick",-2)==start,"actual arrow cancelled a live shell windup")
			await photos(t,f,"interrupt",[.035,.15,.32,.48]);key="interrupt"
		"healer_relay":
			var before:Array=f.u.map(func(o):return int(o.hp))
			normal(f);record(t,f,"three-distinct-patients")
			t.verify(events(f,"relay").size()==2 and f.u[1].hp>before[1] and f.u[2].hp>before[2] and f.u[3].hp>before[3],"one real primary heal and two real relay HP gains")
			await photos(t,f,"relay",[.035,.17,.30,.45,.61,.77]);key="relay"
		"bigmouth_bump":
			var hp:int=other.hp;var at:float=other.distance
			normal(f);record(t,f,"real-heal-and-block-bite")
			t.verify(other.hp<hp and other.push_at==f.b.tick+1 and not events(f,"bump").is_empty(),"real block+healing charge impacted genuine rear enemy")
			await photos(t,f,"strike",[.04,.18])
			f.b.tick+=1;f.c.move_enemies();record(t,f,"rear-enemy-moved")
			t.verify(at-other.distance>40.0,"actual E2 rear displacement on polyline")
			await photos(t,f,"push",[.04,.18,.34]);key="bump"
		"deepseek_rebound":
			var at:float=e.distance;var at2:float=other.distance
			f.c.tidal(f.g);record(t,f,"tidal-reserves-push")
			await photos(t,f,"launch",[.035,.16])
			var hp:int=e.hp+other.hp
			f.b.tick+=1;f.c.move_enemies();record(t,f,"two-real-pushes-and-rebound")
			t.verify(at>e.distance and at2>other.distance and e.hp+other.hp<hp and not events(f,"rebound").is_empty(),"rebound damaged actual victims after both moved back")
			await photos(t,f,"rebound",[.035,.16,.31,.48]);key="rebound"
		"bell_watch":
			f.c.bells();record(t,f,"real-bell-granted-two-shields")
			t.verify(friend.shield>0 and other.shield>0,"real protective pulse")
			await photos(t,f,"cast",[.035,.16,.31])
			var cd:int=f.g.cooldown
			for ally:Dictionary in [friend,other]:
				f.c.hit_throw(e.id,e.actor,3,ally,{})
			record(t,f,"two-native-shell-hits-shield-absorbed")
			t.verify(events(f,"m8_watch_absorb").size()==2 and cd-f.g.cooldown==30 and not events(f,"watch").is_empty(),"two recipients lost this source's shield, E2 advanced next pulse 30 ticks")
			await photos(t,f,"shield-break",[.035,.15,.31]);key="m8_watch_absorb"
	t.verify(not events(f,key).is_empty(),"confirmed skill resolver "+f.rid)
	var painted:Dictionary={}
	for stage_row:Dictionary in f.trace:
		for item:Dictionary in stage_row.get("dispatched_native_ink",[]):
			if item.kind==key:painted[int(item.seq)]=true
	var visible:=false
	for pic:Dictionary in f.shots:
		for item:Dictionary in pic.items:
			if painted.has(int(item.seq)) and item.kind==key and item.age>=0. and item.age<item.duration:visible=true
	t.verify(visible,"actual source and effect visible in native capture "+f.rid+"/"+key)
	f.trace.append({"result":key,"actual_route_events":f.m.route_events.duplicate(true)})

static func run(t)->void:
	if DisplayServer.get_name()=="headless" or not t.app.model.m8_enabled or not t.app.model.m8_fx:
		t.verify(false,"six-skill route film needs native signed full M8");return
	var app=t.app;var active:bool=app.is_processing();var paused:bool=app.paused;var speed:float=app.speed
	app.set_process(false);app.paused=false;app.speed=1
	var results:Array=[]
	var wall:=Time.get_ticks_usec()
	for rid:String in Cases:
		var f:=prepare(t,rid)
		t.verify(not f.is_empty(),"paid both real tiers on legal current map "+rid)
		if f.is_empty():continue
		await stage(t,f)
		results.append({"route":rid,"family":f.g.actor,"level":f.b.level,"pads":f.geo.cells,"grain_before_two_payments":f.before,
			"grain_after_two_payments":f.after,"tier":f.m.tier(f.g.id),"receipts":f.trace,"frames":f.shots})
	app.paused=paused;app.speed=speed;app.set_process(active)
	var receipt={"scope":"Controlled native signed M8 resolver/action captures; selected branches, diagnostic grain, first enemy location/HP, windup, wounds and clock. Not a natural win, balance or performance sample.","time_s":(Time.get_ticks_usec()-wall)/1e6,"cases":results}
	t.observations.append({"m8_native_six_routes":receipt})
	var out:=FileAccess.open(t.report_path.get_base_dir().path_join("m8-native-routes.json"),FileAccess.WRITE)
	t.verify(out!=null,"write native route receipts")
	if out:out.store_string(JSON.stringify(receipt,"\t"));out.close()

