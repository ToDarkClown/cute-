extends RefCounted
## Formal combat + normal AppScene event dispatch. For edge-boundary checks the presenter advances by 1/120s;
## these are deterministic timing checks, not human play or evidence of real-frame performance.
const Route=preload("res://tests/t10_fx_route_gallery.gd")
const More=preload("res://tests/t10_fx_gallery_more.gd")

static func view(t):
	t.app.paused=false;t.app.speed=1.;t.app.main_view.rebuild();t.app.get_node("ReworkPresentation").sync()
	t.app.main_view.refresh();t.app.main_view.sync_actors()
	var layer=t.app.get_node("ReworkPresentation").guardian_fx
	layer.set_process(false);layer.reset_view()
	return layer

static func send(t,f,layer):
	t.app.dispatch_battle_events(f.b.wave,f.b.tick);layer.read_routes()

static func ink(layer,who:int,kind:String)->Array:
	return layer.active.filter(func(x):return x.source==who and x.kind==kind)

static func routes(t,actor:String,rid:String):
	var f=Route.prepare(t,actor,rid)
	t.verify(not f.is_empty(),"real trained II sample "+rid)
	if f.is_empty():return
	Route.make_targets(f)
	var z=view(t);f.m.events.clear();Route.cast(f)
	var receipts=f.m.events.duplicate(true)
	send(t,f,z)
	var who:int=f.g.id
	var kind="pierce" if actor=="longneck" else "echo"
	var ds=ink(z,who,"number").filter(func(x):return x.has("r2_receipt"))
	var frames=ink(z,who,kind)
	var nums=ds.filter(func(x):return x.r2_receipt.leg==kind)
	t.verify(not nums.is_empty() and not frames.is_empty(),rid+": real derived hits are visible")
	var actual={}
	for e in receipts:
		if e.kind=="hit" and e.from==who and e.t10_receipt.hp>0:
			var key=[int(e.to),str(e.t10_receipt.leg)]
			actual[key]=actual.get(key,0)+e.t10_receipt.hp
	var drawn={}
	for a in ds:
		var key=[int(a.r2_receipt.id),str(a.r2_receipt.leg)]
		drawn[key]=drawn.get(key,0)+int(a.amount)
	t.verify(actual==drawn,rid+": exact HP per target/leg; no second number")
	if kind=="pierce":
		t.verify(nums.size()==2 and frames.size()==2,"II reaches two actual further targets")
		if nums.size()==2 and frames.size()==2:
			var main=ink(z,who,"shot")[0]
			t.verify(is_equal_approx(nums[0].r2_delay,main.duration*.62+frames[0].duration*.62),"first pierce number at first extra contact")
			t.verify(is_equal_approx(nums[1].r2_delay,nums[0].r2_delay+frames[1].duration*.62),"second pierce number at second extra contact")
	elif not frames.is_empty():
		for n in nums:t.verify(absf(n.r2_delay+frames[0].age)<.0001,"second blast numbers coincide with second detonation")
	for i in 84:
		var elapsed=float(i+1)/120.
		z._process(1./120.)
		for n in ds:
			if absf(elapsed-float(n.r2_delay))<.0001:continue
			if n.get("r2_released",false)!=(elapsed>n.r2_delay):t.verify(false,rid+": early/late number or hit reaction");return
	t.verify(z.contacts.observed.size()==ds.size() and z.contacts.pending.is_empty(),rid+": exactly one arrival and reaction per receipt")
	t.observations.append({"sample":rid,"committed":actual.size(),"contacts":z.contacts.observed.duplicate(true)})

static func focus(t,actor:String):
	var f=More.prepare(t,actor,"")
	t.verify(not f.is_empty(),"legal ordinary guard "+actor)
	if f.is_empty():return
	var e=More.foe(f,f.at.distance)
	for friend in f.u:friend.skill_in=180;friend.cooldown=180
	f.g.skill_in=200
	var z=view(t)
	var attacks:Array=[];f.c.block_enemies();f.m.events.clear();f.c.guardians(attacks,[])
	var committed=attacks.filter(func(x):return x.from==f.g.id and x.to==e.id)
	t.verify(not committed.is_empty(),"queued real basic hit for "+actor)
	if committed.is_empty():return
	# Two previously declared effects now settle on the same 1-HP enemy. First is an independent
	# formal strike; test that the real guard's later attempt cannot produce another contact.
	e.hp=1
	var other=f.c.action(-991,e.id,90,"probe","enemy")
	f.c.apply_attack(other,{})
	for a in committed:f.c.apply_attack(a,{})
	var lost=f.m.events.filter(func(x):return x.kind=="hit" and x.from==f.g.id)
	send(t,f,z)
	t.verify(lost.size()==1 and lost[0].amount>0 and lost[0].t10_receipt.hp==0,actor+": raw damage exists but actual loss is zero")
	t.verify(ink(z,f.g.id,"number").is_empty(),actor+": no false damage number")
	var shots=ink(z,f.g.id,"shot")
	t.verify(shots.size()==1 and not shots[0].commit,actor+": one declaration; contact ink disarmed")
	# Same path in a fresh tick, this time real overkill: show 1, not nominal damage.
	f.b.tick+=1;var next=More.foe(f,f.at.distance);next.hp=1
	f.g.cooldown=0;f.c.block_enemies();f.m.events.clear();attacks=[];f.c.guardians(attacks,[])
	t.app.main_view.sync_actors()
	for a in attacks:
		if a.from==f.g.id:f.c.apply_attack(a,{})
	f.c.departures()
	send(t,f,z)
	var nums=ink(z,f.g.id,"number")
	t.verify(nums.size()==1 and nums[0].amount==1 and nums[0].r2_receipt.id==next.id,actor+": one real HP, never switches target")
	var tomb=z.contacts.poses.get(next.id,{})
	t.verify(not t.app.main_view.nodes.has(next.id) and tomb.get("terminal",false),actor+": outgoing sprite kept only in FX, not selectable")
	for j in 72:z._process(1./120.)
	t.verify(not z.contacts.poses.has(next.id),actor+": terminal sprite retired after true contact")

static func support(t):
	var f=More.prepare(t,"bell","bell_watch")
	t.verify(not f.is_empty(),"real shield recipients")
	if f.is_empty():return
	var z=view(t)
	for o in f.u:f.c.grant_shield(o,10,"fixture")
	f.m.events.clear();f.c.bells()
	var pulses=f.m.events.filter(func(e):return e.kind=="bell_pulse")
	t.verify(pulses.size()==1 and not pulses[0].targets.is_empty() and pulses[0].t10_shield_ids.is_empty(),"capped shield still casts but no successful recipient")
	send(t,f,z)
	t.verify(ink(z,f.g.id,"skill").is_empty() and ink(z,f.g.id,"shield").is_empty(),"no shield-gain FX at cap")
	var o=f.u[0];var hp:int=o.hp
	var absorb=f.c.apply_attack(f.c.action(-900,o.id,3,"slime","enemy"),{})
	var raw=f.m.events.filter(func(e):return e.kind=="hit").back()
	t.verify(absorb==0 and o.hp==hp and raw.t10_receipt.hp==0 and raw.t10_receipt.shield>0,"pure absorbed hit distinct from lost HP")
	f.b.tick+=1;f.g.cooldown=0;f.m.events.clear();f.c.bells()
	pulses=f.m.events.filter(func(e):return e.kind=="bell_pulse")
	t.verify(pulses.size()==1 and pulses[0].t10_shield_ids==[o.id],"single partially spent shield chooses only actual gain")
	send(t,f,z)
	t.verify(ink(z,f.g.id,"skill").size()==1 and ink(z,f.g.id,"skill")[0].points.size()==1,"only one shield-recipient endpoint")
	f=Route.prepare(t,"healer","healer_leaf")
	t.verify(not f.is_empty(),"real healer and eligible ally")
	if f.is_empty():return
	z=view(t);o=f.friend;o.hp=f.m.stats(o.actor).hp-1
	var h={"from":f.g.id,"to":o.id,"amount":9,"snail":false}
	f.m.events.clear();f.c.settle_heals([h,h])
	var heals=f.m.events.filter(func(e):return e.kind=="heal")
	send(t,f,z)
	var nums=ink(z,f.g.id,"number")
	t.verify(heals.size()==1 and heals[0].amount==1 and nums.size()==1 and nums[0].amount==1,"1 HP missing, two declared heals: only one +1")
	t.verify(ink(z,f.g.id,"shot").size()==1,"zero recovery produces no second transfer")
	
static func run(t):
	t.app.set_process(false)
	t.verify(t.app.model.t10_r2_fx,"R2 trial flag enabled")
	if not t.app.model.t10_r2_fx:return
	routes(t,"longneck","longneck_pierce")
	routes(t,"mushroom","mushroom_burst")
	for actor in ["bigmouth","longneck","mushroom","deepseek","claude","fog"]:focus(t,actor)
	support(t)
