extends RefCounted
## User-facing P/Q launcher. Real purchases, real combat & targets. One deliberately
## preselected route to photograph first-wave storage; not a natural draft or balance run.
const Shop=preload("res://tests/m3_play_gallery.gd")
const Policy=preload("res://tests/m32_test_policy.gd")
const Ink=preload("res://tests/m45_guard_skill_ink.gd")
static func run(t)->void:
	var app=t.app;var m=app.model;var v=app.main_view
	var b:Dictionary=m.state.battle
	if str(m.m3_sample)=="P02":
		await run_front_pair(t);return
	var present=app.get_node_or_null("ReworkPresentation")
	if not is_instance_valid(present) or not is_instance_valid(present.guardian_fx):
		t.verify(false,"live guardian FX installed");return
	var fx=present.guardian_fx;var marks=present.marks
	t.verify(fx.action_ink and marks.action_ink and Ink.elected(v),"current menu enables action-only feedback, not historical skin")
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var shooter:="longneck"
	if shooter not in m.state.profile.unlocked:shooter="bigmouth"
	var pad:=Policy.score_pad(m,shooter,"spread",0)
	if pad<0:t.verify(false,"legal shooter foot");return
	var cid:int=m.m1_cell_at(m.pad_position(pad))
	var sid:=await Shop.buy(t,shooter,cid)
	if sid<0:return
	var near:=-1;var best:=INF
	for cell:int in Shop.free_ids(m):
		var point:Vector2=Vector2(60+56*(cell%15),88+56*floori(cell/15.))
		var gap:float=point.distance_to(m.pad_position(pad))
		if gap<best and gap<=m.stats("healer").radius and m.placement_error("healer",m.m1_layout().cell_to_pad[cell]).is_empty():
			best=gap;near=cell
	if near<0:t.verify(false,"real nearby free field for leaf healer");return
	var hid:=await Shop.buy(t,"healer",near)
	if hid<0:return
	# Diagnostic state: don't claim the wave-1 route was chosen organically.
	m.chosen_routes["healer"]="healer_leaf"
	t.verify(m.route_for(hid)=="healer_leaf","controlled route for deterministic first-wave photos")
	app.set_process(false);app.paused=false
	await t.click_control(v.start)
	if b.phase!="battle":t.verify(false,"real start button entered fight");return
	var saved_charge:=false;var saved_shot:=false;var event_cues:Array=[]
	var old_reduce:bool=m.state.settings.reduced_motion
	for step in 1700:
		if b.phase!="battle":break
		app.combat_step();v.sync_actors()
		# Advance the real presentation receiver at a bounded cadence; it only consumes
		# committed events. A produced shot / charge is photographed on native frames.
		if step%3==0:await t.frames(1)
		var wanted:=""
		if not saved_charge:
			for e in m.route_events:
				if e.id==hid and e.kind=="charge":wanted="charge";break
		if wanted=="" and not saved_shot:
			for e in fx.ledger:
				if e.source==sid and e.kind=="shot":wanted="shot";break
		if wanted=="":
			if saved_charge and saved_shot:break
			continue
		await t.frames(2)
		var seen:=false
		for e in fx.ledger:
			if e.kind==wanted and e.source==(hid if wanted=="charge" else sid):seen=true
		if not seen:continue
		# Wait for rendered ages rather than advancing the battle or seeking an effect.
		var best_age:=0.
		for frame in 46:
			for live in fx.active:
				if live.kind!=wanted or int(live.source)!=(hid if wanted=="charge" else sid):continue
				var fraction:float=float(live.age)/float(live.duration)
				if fraction>best_age:best_age=fraction
			if best_age>=.27:break
			await t.frames(1)
		if best_age<.27:continue
		var label:="02-leaf-storage" if wanted=="charge" else "01-baseline-projectile"
		await t.shot("guard-fx-"+label)
		event_cues.append({"visible_frame":label,"actor":hid if wanted=="charge" else sid,"kind":wanted,"normalized_age":best_age,"wave":int(b.wave)+1,"tick":b.tick,"legacy_caption_spots":marks.spots.size(),"enemy_role_labels":v.cast_origins.roles.keys(),"viewport":DisplayServer.get_name()!="headless"})
		t.verify(marks.spots.is_empty(),"no route callout enqueued: "+wanted)
		if wanted=="charge":saved_charge=true
		else:saved_shot=true
	t.verify(saved_charge and saved_shot,"real stored leaf and real baseline attack reached the native effects renderer")
	# A separate controlled boundary in the same live board. The patient is put just
	# above the rescue threshold; damage and recovery themselves use the real resolver.
	if saved_charge and b.phase=="battle" and not b.enemies.is_empty():
		var friend:Dictionary=m.unit(sid);var owner:Dictionary=m.unit(hid)
		if not friend.is_empty() and not owner.is_empty() and m.route_runtime_view(hid).get("leaf",false):
			m.state.settings.reduced_motion=true
			friend.hp=ceili(float(m.stats(friend.actor).hp)*.35)+1
			var foe:Dictionary=b.enemies[0];var pre:int=friend.hp
			var cursor:int=fx.serial
			m.events.clear()
			m.combat.apply_attack(m.combat.action(foe.id,friend.id,10,foe.actor,"enemy"),{})
			app.dispatch_battle_events(b.wave,b.tick);v.sync_actors();fx.read_routes()
			var rescue:Dictionary={}
			for hit in fx.active:
				if hit.seq>=cursor and hit.source==hid and hit.kind=="rescue":rescue=hit;break
			t.verify(not rescue.is_empty() and not m.route_runtime_view(hid).get("leaf",false),"real emergency heal spends the stored leaf under reduced motion")
			if not rescue.is_empty():
				for frame in 120:
					if rescue.age>=float(rescue.duration)*.71:break
					await t.frames(1)
				await t.shot("guard-fx-03-emergency-reduced")
				event_cues.append({"actor":hid,"kind":"rescue","patient":sid,"low_motion":true,"pre_damage_hp":pre,"resolved_hp":friend.hp,"amount":rescue.amount,"age":rescue.age,"duration":rescue.duration,"legacy_caption_spots":marks.spots.size()})
	t.verify(is_instance_valid(v.cast_origins),"enemy role/cast system untouched")
	m.state.settings.reduced_motion=old_reduce
	t.observations.append({"guard_action_only":true,"controlled":"healer_leaf preselected, natural grain/roster, no fabricated skill event, no natural win claim","captures":event_cues})

# Spring P02/G105: deliberately staged legal roster + two close foes. The exact road
# distances, grain and initial scratch are fixture data; both actions use live combat.
static func run_front_pair(t)->void:
	var app=t.app;var m=app.model;var v=app.main_view;var b:Dictionary=m.state.battle
	var fx=app.get_node("ReworkPresentation").guardian_fx
	var marks=app.get_node("ReworkPresentation").marks
	var c=m.combat
	var gap:=INF;var base:=-1;var lane:=0;var along:=0.
	for cell:int in Shop.free_ids(m):
		var pad:int=m.m1_layout().cell_to_pad[cell]
		if not m.placement_error("bigmouth",pad).is_empty():continue
		for l in m.map_data().paths.size():
			var length:float=m.path_length(l)
			for d in range(150,int(length)-80,8):
				var p:Vector2=m.enemy_position({"lane":l,"distance":d})
				var score:float=m.pad_position(pad).distance_squared_to(p)
				if score<gap:gap=score;base=cell;lane=l;along=d
	if base<0:t.verify(false,"staged legal front pad");return
	b.food=40
	var mouth:=await Shop.buy(t,"bigmouth",base)
	if mouth<0:return
	var a:Vector2=m.pad_position(m.unit(mouth).pad)
	var ids={"bigmouth":mouth}
	for actor:String in ["mushroom","healer"]:
		var nearest:=-1;var cost:=INF
		for cell:int in Shop.free_ids(m):
			var pad:int=m.m1_layout().cell_to_pad[cell]
			if not m.placement_error(actor,pad).is_empty():continue
			var ds:float=m.pad_position(pad).distance_to(a)
			if ds<cost:nearest=cell;cost=ds
		if nearest<0:t.verify(false,"legal support pad "+actor);return
		ids[actor]=await Shop.buy(t,actor,nearest)
		if int(ids[actor])<0:return
	m.chosen_routes["bigmouth"]="bigmouth_bump";m.chosen_routes["mushroom"]="mushroom_burst"
	var g:Dictionary=m.unit(mouth);var bomb:Dictionary=m.unit(ids.mushroom)
	app.set_process(false);app.paused=false
	await t.click_control(v.start)
	if b.phase!="battle":t.verify(false,"real start button enters staged pair");return
	var front:Dictionary=preload("res://tests/t10_fx_route_gallery.gd").foe(m,lane,along)
	preload("res://tests/t10_fx_route_gallery.gd").foe(m,lane,along-26.)
	b.focus_id=front.id;c.rebuild_values();c.block_enemies();v.sync_actors()
	t.verify(c.held_by.get(front.id,-1)==mouth,"real front slime blocked by this mouth on actual P02 road")
	m.events.clear();g.hp-=5;c.settle_heals([{"from":ids.healer,"to":mouth,"amount":5,"snail":false}])
	app.dispatch_battle_events(b.wave,b.tick);fx.read_routes()
	var stored:Dictionary={}
	for e in fx.active:
		if e.kind=="charge" and e.source==mouth:stored=e;break
	t.verify(not stored.is_empty() and m.route_runtime_view(mouth).get("leaf",false),"actual heal charged counter-bite")
	if not stored.is_empty():
		await wait_photo(t,stored,.40,"04-counter-stored")
	m.events.clear();g.cooldown=0;bomb.cooldown=0
	var hits:Array=[];var heals:Array=[]
	c.guardians(hits,heals)
	for action in hits:c.apply_attack(action,{})
	app.dispatch_battle_events(b.wave,b.tick);fx.read_routes()
	var shell:Dictionary={};var bump:Dictionary={}
	for e in fx.active:
		if e.source==ids.mushroom and e.kind=="shot" and e.get("held_burst",false):shell=e
		if e.source==mouth and e.kind=="bump":bump=e
	var cues:Array=m.route_events.map(func(e):return [e.kind,e.id,e.target,e.tick])
	t.verify(not shell.is_empty(),"only the committed intercepted-target bomb carries the spore-husk hit")
	t.verify(not bump.is_empty(),"mouth releases its counter in real combat")
	if not shell.is_empty():await wait_photo(t,shell,.84,"05-held-burst")
	t.verify(marks.spots.is_empty(),"spring pair emitted no skill-name callout")
	t.observations.append({"controlled":"P02,40 test grain,two preselected routes,5 hp scratch,2 staged slimes on real road; not natural economy","guard_actors":ids,"now":b.tick,"events":cues,"landed_bomb":not shell.is_empty(),"released_counter":not bump.is_empty(),"legacy_caption_spots":marks.spots.size(),"front":front.id,"midlane":along,"road":lane})

static func wait_photo(t,e:Dictionary,goal:float,title:String)->void:
	for frame in 120:
		if float(e.age)>=float(e.duration)*goal:break
		await t.frames(1)
	await t.shot("guard-fx-"+title)
