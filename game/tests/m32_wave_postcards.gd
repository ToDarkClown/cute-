extends RefCounted
## Accelerated native model checkpoints. Separate from the real-time M32 gallery and its timings.
const Policy=preload("res://tests/m32_test_policy.gd")
const Raid=preload("res://scripts/garden_guard/s7_counterraid.gd")
static func capture(t,key:String,rows:Array):
	var v=t.app.main_view;var b:Dictionary=t.app.model.state.battle
	if t.app.modal_open:t.app.close_modal()
	v.refresh();v.sync_actors();await t.frames(3)
	await t.shot(key)
	rows.append({"file":key+".png","phase":b.phase,"wave_index":b.wave,"tick":b.tick,"enemies":b.enemies.size(),"guards":b.guardians.size(),"grain":b.food,"hp":b.hp})
static func special_frame(m,wi:int,b:Dictionary)->String:
	if m.m3_sample=="P12" and wi==5:
		for e:Dictionary in b.enemies:
			if e.has("boss"):
				return "boss-telegraph" if int(e.boss.get("warning_until",0))>int(b.tick) else "boss-on-map"
	if m.m3_sample=="P11" and int(b.goal.get("cart",{}).get("wait_left",0))>0:return "cart-at-stop"
	if m.m3_sample=="P06" and wi==2:
		var flip_at:int=m.Sluice.schedule(b).switch_tick
		if b.tick==flip_at-2:return "before-gate"
		if b.tick==flip_at+3:return "after-gate"
	if m.m3_sample=="P03" and b.has("outpost") and int(b.outpost.get("swings",0))>0:
		return "outpost-fell" if int(b.outpost.hp)==0 else "outpost-fighting"
	return ""
static func run(t,field_special:bool=false):
	var app=t.app;var m=app.model
	app.set_process(false);app.paused=false;app.speed=1
	var notes:=[];var b:Dictionary=m.state.battle
	var special_states:Dictionary={}
	var observer=load("res://tests/m3c_field_special_probe.gd") if field_special else null
	var strategy:="dualposts" if m.m3_sample=="P10" else "spread"
	for wi in m.level().waves.size():
		b=m.state.battle
		if b.phase!="prep":break
		if Raid.awaiting(b):
			if field_special:
				if not await observer.dispatch(t,special_states):break
			else:Raid.choose(m,"north");Raid.arrive(m)
			b=m.state.battle
		Policy.tend(m,wi,"spread",[])
		var kinds:Array=["mushroom","longneck","bigmouth","longneck","mushroom","healer","longneck","bigmouth","mushroom","longneck","healer","mushroom","longneck","bigmouth","mushroom","longneck"]
		if strategy=="dualposts":kinds=["mushroom","longneck","longneck","bigmouth","mushroom","mushroom","longneck","longneck","healer","bigmouth","mushroom","longneck"]
		for n in range(b.guardians.filter(func(g):return g.hp>0).size(),(4 if strategy=="dualposts" else 3)+wi*2):
			var placed:=false
			for actor:String in [kinds[n%kinds.size()],"longneck","mushroom","bigmouth","healer"]:
				if not m.can_recruit(actor) or actor not in m.state.profile.unlocked or int(m.definition(actor).cost)>b.food:continue
				var pad:=Policy.score_pad(m,actor,strategy,wi)
				if pad>=0 and m.place(actor,pad):placed=true;break
			if not placed:break
		if wi>0:
			for g:Dictionary in b.guardians:
				if g.hp>0 and m.eligible(g) and m.train(m.quote(g.id)):break
		app.main_view.rebuild()
		if field_special:await observer.prep(t,special_states)
		var ok:bool=m.start_wave()
		t.verify(ok,"natural postcard starts W"+str(wi+1))
		if not ok:break
		var captured:=false;var marks:={}
		for k in 8000:
			if b.phase!="battle":break
			if m.order=="" and k%40==0:
				for key in ["box","hay","vault"]:
					if m.left.get(key,0)>0 and m.command_box(b.id,b.wave,key):break
			var stamp:int=b.tick
			m.events.clear();m.tick();b=m.state.battle
			if field_special and b.phase=="battle":await observer.observe(t,wi,b,special_states)
			if not captured and b.phase=="battle" and ((k>=80 and b.enemies.size()>=2) or (k>=125 and not b.enemies.is_empty())):
				app.dispatch_battle_events(wi,stamp)
				await capture(t,"06-W%02d-live"%(wi+1),notes);captured=true
			var mark:String=special_frame(m,wi,b) if b.phase=="battle" else ""
			if mark!="" and not marks.has(mark):
				marks[mark]=true
				await capture(t,"08-W%02d-%s"%[wi+1,mark],notes)
			if k%160==0:await t.frames(1)
		Policy.cards(t,m,"spread");b=m.state.battle
		if b.phase=="goal":Policy.tend(m,wi,"spread",[]);m.complete_goal()
		if not captured:await capture(t,"06-W%02d-end"%(wi+1),notes)
	b=m.state.battle
	if field_special:observer.result(t,special_states)
	t.verify(b.phase in ["victory","defeat"],"natural postcard run reached a real terminal phase")
	if b.phase in ["victory","defeat"]:
		app.show_result();await t.frames(4);await t.shot("07-result")
	t.observations.append({"postcards":"normal economy / actual model and viewport / accelerated between labeled checkpoints / no grants or forced combat","phase":b.phase,"tick":b.tick,"seed":m.t10_seed,"strategy":strategy,"records":notes})
