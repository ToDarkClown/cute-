extends RefCounted
## Separate native-input failure branches; never accepted as a normal campaign
## victory. The fallen-target fixture uses the actual damage resolver with one
## living native enemy and its unmodified normal attack, repeated explicitly.
const Old=preload("res://tests/m67_guide_probe.gd")
const Q=preload("res://tests/m9_guide_probe.gd")
const Rules=preload("res://scripts/garden_guard/s5_onboarding.gd")

static func named(t,root:Node,key:String)->bool:
	var x:Control=root.find_child(key,true,false)
	t.verify(is_instance_valid(x) and x.is_visible_in_tree(),"reachable "+key)
	if not is_instance_valid(x) or not x.is_visible_in_tree():return false
	await t.click_control(x)
	return true

static func advance(t)->void:
	var a=t.app
	var b:Dictionary=a.model.state.battle
	if a.field_guide.owns_encounter_pause():await t.click_control(a.field_guide.encounter_ok)
	elif a.field_guide.owns_skill_pause():
		var target:Dictionary=a.model.quick_tool_target("whistle_focus",Vector2.INF)
		if not target.is_empty():
			await Old.key(t,KEY_Q)
			await t.click_point(a.main_view.board.get_global_transform_with_canvas()*Vector2(target.point))
		else:await t.click_control(a.field_guide.close_button)
	elif b.phase=="battle" and not a.paused and not a.modal_open:
		for j in 12:
			if not a.combat_step() or b.phase!="battle" or a.paused:break
	await t.frames(3)

static func boundary(t,reward:bool)->bool:
	var app=t.app;var b:Dictionary=app.model.state.battle
	var timeout:=Time.get_ticks_msec()+40000
	while Time.get_ticks_msec()<timeout:
		if reward and b.phase=="reward" and app.modal_open and app.modal.find_child("RewardCardRow",true,false)!=null:return true
		if not reward and b.phase=="prep" and not app.wave_outro_active() and not app.modal_open:return true
		if b.phase in ["victory","defeat"]:break
		# Finishing the controlled W2 casualty can enter the ordinary legal
		# supply menu before prep. It is NOT a stuck phase. Use the real
		# player's control, including the normal "later" reopen path.
		if not reward and b.phase=="reward" and not app.wave_outro_active():
			if not app.modal_open:
				await t.click_control(app.main_view.start)
				await t.frames(5)
				continue
			var options:Array=app.reward_buttons.filter(func(card):return is_instance_valid(card) and card.is_visible_in_tree() and not card.disabled)
			if not options.is_empty():
				var choice:Button=options[0]
				for option:Button in options:
					if "粮" in option.accessibility_name and "立即" in option.accessibility_name:choice=option
				var source:String=b.reward_queue[0].source if not b.reward_queue.is_empty() else ""
				var selected:String=str(choice.name)
				await t.shot("m10-casualty-actual-supply")
				await t.click_control(choice)
				await t.frames(5)
				t.verify(b.phase!="reward" or b.reward_queue.is_empty() or b.reward_queue[0].source!=source,"real post-casualty reward resolved by valid native choice")
				t.opening["post_casualty_supply"]={"source":source,"choice":selected,"phase_after":b.phase,"food_after":b.food}
				continue
		await advance(t)
	t.verify(false,"did not reach requested native wave boundary: "+str(b.phase))
	return false

static func toggle(t,on:bool)->bool:
	var app=t.app
	app.open_settings();await t.frames(6)
	var x:CheckBox=app.modal.find_child("Setting_tutorial",true,false)
	t.verify(x!=null,"real tutorial setting present")
	if x==null:return false
	if x.button_pressed!=on:
		app.content_scroll.ensure_control_visible(x)
		await t.frames(5)
		await t.click_control(x)
	app.close_modal();app.clear_notice();await t.frames(5)
	t.verify(app.model.state.settings.tutorial==on,"tutorial switch persisted="+str(on))
	if not on:t.verify(not app.field_guide.visible and not app.field_guide.owns_skill_pause() and not app.field_guide.owns_encounter_pause(),"disabled coach owns no pause")
	return app.model.state.settings.tutorial==on

static func recruit(t,actor:String,pad:int)->int:
	var v=t.app.main_view;var m=t.app.model
	var b:Dictionary=m.state.battle
	if pad<0 or not m.placement_error(actor,pad).is_empty():return -1
	var roster:Array=b.guardians.map(func(g):return int(g.id))
	for button in v.guard_buttons:
		if button.actor_id!=actor:continue
		await t.click_control(button)
		await t.click_point(v.board.get_global_transform_with_canvas()*m.pad_position(pad))
		t.app.clear_notice();break
	for g:Dictionary in b.guardians:
		if g.hp>0 and g.pad==pad and not g.id in roster:return int(g.id)
	return -1

static func restart(t)->bool:
	var app=t.app;var old:Dictionary=app.model.state.battle
	await t.click_control(app.main_view.restart_button)
	await t.frames(4)
	if not await named(t,app.modal,"RestartConfirm"):return false
	await t.frames(10)
	var b:Dictionary=app.model.state.battle
	var ok:bool=not is_same(old,b) and b.phase=="prep" and b.wave==0 and b.guardians.is_empty() and app.model.chosen_routes.is_empty()
	t.verify(ok,"native confirmed restart removes old guard, route, and stage")
	return ok

static func run(t)->void:
	var app=t.app;var m=app.model;var v=app.main_view;var b:Dictionary=m.state.battle
	t.verify(m.has_method("m10_active") and m.m10_active() and b.level=="G003" and m.level().waves.size()==5,"M10 signed G003 five-wave fixture")
	if not m.m10_active() or b.level!="G003":return
	await Old.run(t)
	if not await boundary(t,true):return
	var opts:Array=m.current_route_options().duplicate()
	var food:int=b.food
	var source:String=b.reward_queue[0].source
	if not await named(t,app.modal,"EvolutionLater"):return
	await t.frames(6)
	t.verify(not app.modal_open and b.phase=="reward" and m.chosen_routes.is_empty() and m.current_route_options()==opts and b.food==food,"later leaves actual offer, funds and decision unchanged")
	await t.shot("m10-choice-deferred")
	await t.click_control(v.start);await t.frames(8)
	t.verify(app.modal_open and b.reward_queue[0].source==source and m.current_route_options()==opts,"resuming deferred offer uses same source and candidates")
	if not await named(t,app.modal,"SkipEvolution"):return
	await t.frames(8)
	t.verify(m.chosen_routes.is_empty() and b.food==food and b.phase=="prep" and m.can_start(),"real abandonment returns prep with no paid/free hidden choice")
	await t.shot("m10-abandoned-free-course")
	# Disable via real GUI and prove that dismissing the coach did not alter
	# the active game, then exercise the existing chapter skip implementation.
	var before:Array=[b.id,b.wave,b.food,b.guardians.duplicate(true),m.state.profile.coins]
	if not await toggle(t,false):return
	t.verify(before==[b.id,b.wave,b.food,b.guardians,m.state.profile.coins],"turning guide off does not consume or modify the battle")
	if not await toggle(t,true):return
	app.guide_skip("main");await t.frames(6)
	t.verify(not app.guide_enabled("main") and not app.field_guide.visible,"existing chapter skip state releases coach (API; no separate skip button in M10)")
	if not await toggle(t,false):return
	if not await toggle(t,true):return
	t.verify(app.guide_enabled("main"),"real settings reopen guide after skip")
	# Rebuild a second, separate real battle (not a fabricated cleared stage).
	if not await restart(t):return
	b=m.state.battle
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
		if b.plots[i]<0:await t.click_control(v.plot_buttons[i])
	var front:int=app.field_guide.m10_opening_pad()
	var uid:int=await recruit(t,"bigmouth",front)
	t.verify(uid>=0 and m.m1_cell_at(m.pad_position(front))==53,"after restart same recommended junction remains legal")
	var reserve:Dictionary=Rules.recommend(m,"bigmouth",Rules.lanes(m))
	var second:int=await recruit(t,"bigmouth",int(reserve.pad))
	t.verify(second>=0,"real paid backup defender for casualty fixture")
	if uid<0 or second<0:return
	await t.click_control(v.start)
	if not await boundary(t,true):return
	var route_row:Control=app.modal.find_child("RewardCardRow",true,false)
	if route_row==null:return
	await Q.pick(t,route_row)
	await t.frames(5)
	var rid:String=m.route_for(uid)
	t.verify(not rid.is_empty(),"after restart real shared direction selected for casualty fixture")
	if rid.is_empty():return
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var target:Dictionary=m.unit(uid)
	if target.is_empty():return
	await t.click_point(v.board.get_global_transform_with_canvas()*m.pad_position(target.pad),MOUSE_BUTTON_RIGHT)
	await t.frames(6)
	var btn:Button=v.guard_tip.find_child("Train",true,false) if is_instance_valid(v.guard_tip) else null
	t.verify(btn!=null and not btn.disabled,"legal quote for target casualty")
	if btn==null or btn.disabled:return
	var paid:int=b.food
	await t.click_control(btn)
	await Q.paid(t,uid,paid,0,rid)
	var guard_ref:Dictionary=m.unit(uid)
	await t.click_control(v.start)
	var limit:=Time.get_ticks_msec()+10000
	while Time.get_ticks_msec()<limit and b.phase=="battle" and b.enemies.is_empty():
		await advance(t)
	if b.phase!="battle" or b.enemies.is_empty():t.verify(false,"native enemy available in casualty fixture");return
	# Explicit controlled hit fixture: use a REAL current enemy and its actual
	# amount/mitigation, NOT a test-only HP mutation or invented resource.
	var enemy:Dictionary=b.enemies[0]
	var damage:int=ceili(m.definition(enemy.actor,false).damage*(1.2 if enemy.get("elite",false) else 1.0))
	var hits:=0
	while guard_ref.hp>0 and hits<150 and damage>0:
		var a:Dictionary=m.combat.action(enemy.id,uid,damage,enemy.actor,"enemy")
		m.combat.apply_attack(a,{})
		hits+=1
	t.verify(guard_ref.hp==0 and m.unit(uid).is_empty() and m.tier(uid)==0,"actual combat resolver kills target and target is not evolvable")
	t.opening.casualty={"scope":"controlled repeated actual enemy normal attacks (not natural wave performance)","uid":uid,"enemy":enemy.actor,"attack":damage,"hits":hits,"hp_after":guard_ref.hp}
	if not await boundary(t,false):return
	t.verify(b.guardians.any(func(g):return g.id==uid and g.hp<=0),"fallen instance survives in board as a valid replacement space")
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var repl:int=await recruit(t,"bigmouth",front)
	t.verify(repl>=0 and repl!=uid and m.route_for(repl)==rid and m.tier(repl)==0,"real replacement gets shared free direction, not a paid tier")
	t.verify(m.can_start(),"casualty and pending teaching do not block legal next wave")
	await t.shot("m10-actual-replacement")
