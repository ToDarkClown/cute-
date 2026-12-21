extends RefCounted
## Native viewport on actual G201. No mock enemies, cart teleport, damage, free food, seeded HP or fake frames.
const OPENING := [["bigmouth",9],["mushroom",7],["longneck",10],["fog",1],["bigmouth",0],["healer",3],["deepseek",8],["bigmouth",4]]
const REPOSITION := {1:[["bigmouth",9,2],["mushroom",7,5]],2:[["longneck",10,6]],
	4:[["bigmouth",2,9],["mushroom",5,10],["longneck",6,13]],
	5:[["bigmouth",9,11],["mushroom",10,9],["longneck",13,10]],
	6:[["bigmouth",11,12],["mushroom",9,11]]}

static func snap(t,label:String,notes:Array)->void:
	var m=t.app.model;var b=m.state.battle
	if t.app.modal_open:t.app.close_modal()
	t.app.main_view.refresh();t.app.main_view.sync_actors()
	await t.frames(5)
	await t.shot(label)
	notes.append({"image":label+".png","wave":b.wave+1,"tick":b.tick,"phase":b.phase,
		"cart_hp":b.goal.cart.hp,"distance":b.goal.cart.distance,"enemies":b.enemies.size(),"food":b.food})

static func run(t)->void:
	var app=t.app;var m=app.model
	app.set_process(false);app.paused=false;app.speed=1
	t.root.size=Vector2i(1280,720)
	await t.frames(4)
	var notes:Array=[];var moves:Array=[]
	var b=m.state.battle
	for w in m.level().waves.size():
		b=m.state.battle
		if b.phase!="prep":break
		for i in b.plots.size():
			if m.mature(i):m.farm(i,false)
			if b.plots[i]<0:m.farm(i,false,"leafy" if m.battle_crop_open("leafy") else "daikon")
		for j in OPENING.size():
			var pair:Array=OPENING[j]
			var have:int=b.guardians.filter(func(g):return g.hp>0 and g.actor==pair[0]).size()
			var need:int=OPENING.slice(0,j+1).filter(func(p):return p[0]==pair[0]).size()
			if have<need and m.placement_error(pair[0],pair[1]).is_empty():m.place(pair[0],pair[1])
		for p in REPOSITION.get(w,[]):
			for g in b.guardians:
				if g.actor==p[0] and g.hp>0 and g.pad==p[1]:
					if m.swap_guardian(g.id,p[2]):moves.append([w+1,g.actor,p[1],p[2]])
					break
		app.main_view.rebuild()
		if w==0:await snap(t,"G201-01-cart-and-fork",notes)
		if w==4:await snap(t,"G201-05-ridge-preparation",notes)
		t.verify(m.start_wave(),"G201 actual station started "+str(w+1))
		b=m.state.battle
		for k in 4200:
			if b.phase!="battle":break
			var stamp:int=b.tick
			m.events.clear();m.tick();b=m.state.battle
			if (w==1 or w==4 or w==6) and stamp==72 and b.phase=="battle":
				app.dispatch_battle_events(w,stamp)
				await snap(t,"G201-W%02d-live-ambush"%[w+1],notes)
			if k%100==0:await t.frames(1)
		for j in 8:
			b=m.state.battle
			if b.phase!="reward" or b.reward_queue.is_empty():break
			var choices:Array=m.current_route_options()
			if choices.is_empty():choices=b.candidates
			if choices.is_empty() or not m.choose_upgrade(choices[0],b.reward_queue[0].source):break
		b=m.state.battle
		if b.phase=="goal":m.complete_goal()
	b=m.state.battle
	t.verify(b.phase in ["defeat","victory"],"G201 naturally terminal")
	if b.phase in ["defeat","victory"]:
		app.show_result()
		await t.frames(10)
		await t.shot("G201-07-result")
		notes.append({"image":"G201-07-result.png","phase":b.phase,"cart_hp":b.goal.cart.hp,"food":b.food})
	t.observations.append({"r2_escort_gallery":true,"skip_idle_ticks":true,"seed":m.t10_seed,
		"mode":"legal model commands, native viewport; not human play","moves":moves,"evidence":notes})
