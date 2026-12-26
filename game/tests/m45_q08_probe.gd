extends RefCounted
## Real viewport and normal-economy G200 replay. No force-spawn, HP edits or
## grants; accelerated model ticks BETWEEN captured native frames only.
const Policy=preload("res://tests/m32_test_policy.gd")
const C=preload("res://tests/m45_q08.gd")

static func picture(t,key:String,receipts:Dictionary,data:Dictionary)->void:
	if receipts.has(key):return
	var v=t.app.main_view;var b:Dictionary=t.app.model.state.battle
	v.update_entry_light(0.0);v.refresh();v.sync_actors()
	await t.frames(3);await t.shot("q08-"+key)
	receipts[key]={"wave":b.wave+1,"tick":b.tick,"phase":b.phase,"data":data.duplicate(true)}

static func boss_snapshot(e:Dictionary)->Dictionary:
	return {"actor":e.actor,"id":e.id,"lane":e.lane,"distance":e.distance,"hp":e.hp,"max_hp":e.max_hp,"phase":e.boss.phase,"skill":e.boss.skill,"ready":e.boss.ready,"warning_until":e.boss.warning_until,"active_until":e.boss.active_until,"config_id":e.boss.id}

static func run(t)->void:
	var app=t.app;var m=app.model;var v=app.main_view;var b:Dictionary=m.state.battle
	var c:Dictionary=m.held_candidate
	if c.goal.special.kind!="boss":t.verify(false,"Q08 special probe cannot test another sample");return
	var spec:Dictionary=c.goal.special
	var notes:Dictionary={};var waves:Array=[];var seen_w6_boss_id:=-1;var reached_cleanup:=false;var defeat_retry:={}
	app.set_process(false);app.paused=false;app.speed=1.0
	var atm:Dictionary=v.m32_atmosphere_probe()
	if c.brief.region=="forest":
		t.verify(atm.mode=="forest" and atm.scenery=="B2" and atm.torches.size()>0 and atm.torch_atlas and atm.insects.count>0,"native B2 forest/firefly/torch scene")
	else:
		# The native region id is "region-06", not the producer's "ancient"
		# slug. Check both against their own authoritative side and prove the
		# real fog layer is visible with active textures/patches, not metadata.
		var expected_id:String="region-%02d"%int(c.brief.region_no)
		var fog:Dictionary=atm.get("fog",{})
		var fog_live:bool=v.atmosphere_ancient.is_visible_in_tree() and int(fog.get("textures",0))>0 and int(fog.get("active_patches",0))>0 and int(fog.get("accepted_patches",0))>0
		atm["boss_region_receipt"]={"expected_id":expected_id,"expected_mode":str(c.brief.region),"layout_id":str(m.m1_layout().region),"actual_mode":atm.mode,"actual_id":atm.region,"actual_fog_layer_visible":v.atmosphere_ancient.is_visible_in_tree(),"visible_fog_resources":fog.duplicate(true)}
		t.verify(atm.region==expected_id and atm.region==m.m1_layout().region and atm.mode==c.brief.region and atm.scenery=="B2" and (c.brief.region!="ancient" or fog_live),"native regional B2 boss atmosphere")
	var expected_boss_hp:int=int(m.trial_v4_meta.get("boss",{}).get("effective_hp",spec.boss.hp)) if m.trial_v4_meta.get("boss",null) is Dictionary else int(spec.boss.hp)
	t.verify("low_fog" in b.mechanics.rules and b.mechanics.boss.id==spec.boss.id and int(b.mechanics.boss.hp)==expected_boss_hp and not b.goal.boss_defeated and m.level().waves.size()==7,"native G200 low-fog/boss (HP=%d) and W7 cleanup rules"%expected_boss_hp)
	# Verify original orchard first-prep Boss Alert Plaque fires once, stays clear, dismisses/recalls cleanly!
	if is_instance_valid(v.boss_alert):
		await t.frames(8)
		t.verify(v.boss_alert.alert_history.size()==1 and v.boss_alert.alert_history[0].key=="first","first prep original orchard boss alert fired once")
		await picture(t,"00-alert-first",notes,{"alert":v.boss_alert.active_alert.duplicate(true)})
		# Refresh/pause must NOT re-trigger alert
		app.paused=true;v.refresh();await t.frames(3);app.paused=false;v.refresh();await t.frames(3)
		t.verify(v.boss_alert.alert_history.size()==1,"pause/refresh does not re-trigger first boss alert")
		# Native clock and actual recall button. No invocation of a hidden dismissal path.
		if v.v5_visual:
			# Rebuild removes every previous child; the new plaque must inherit
			# exactly one receipt and resume its remaining time, not re-fire.
			app.paused=true;v.rebuild();await t.frames(3);app.paused=false
			t.verify(is_instance_valid(v.boss_alert) and v.boss_alert.is_inside_tree() and v.boss_alert.alert_history.size()==1 and not v.boss_alert.active_alert.is_empty(),"recreated view resumes the same live warning")
			t.verify(v.boss_alert.get_child_count()==1 and v.boss_alert.get_child(0)==v.boss_alert.recall_btn and v.boss_alert.mouse_filter==Control.MOUSE_FILTER_IGNORE,"V5 banner has only the recall button and no input surface")
			var inner:Rect2=v.boss_alert._banner_rect().grow(-5)
			var badge:Rect2=v.boss_alert._badge_rect(inner)
			t.verify(absf(badge.get_center().y-inner.get_center().y)<=1.0,"wave badge vertically centered")
			await larger_alert(t,"first")
		await t.create_timer(3.45).timeout
		await t.frames(2)
		t.verify(v.boss_alert.active_alert.is_empty() and v.boss_alert.recall_btn.visible,"first alert folds by its real timer")
		await t.click_control(v.boss_alert.recall_btn);await t.frames(2)
		t.verify(v.boss_alert.active_alert.get("recalled",false) and v.boss_alert.alert_history.size()==1,"real recall restores details without firing another event")
		await t.create_timer(3.45).timeout
		await t.frames(2)
	await picture(t,"01-forest-opening",notes,atm)
	# Same decisions as the regular natural model audit; no diagnostic funds.
	var strategy:String="spread"
	for arg:String in OS.get_cmdline_user_args():
		if arg=="--q08-forward":strategy="forward"
	for wi in m.level().waves.size():
		b=m.state.battle
		if b.phase!="prep":break
		var w:Dictionary={"wave":wi+1,"food0":b.food,"hp0":b.hp,"actions":[],"normal_purchases":true}
		Policy.tend(m,wi,strategy,w.actions)
		var kinds:Array=["mushroom","longneck","bigmouth","longneck","mushroom","healer","longneck","bigmouth","mushroom","longneck","healer","mushroom","longneck","bigmouth","mushroom","longneck"]
		if strategy=="forward":kinds=["longneck","bigmouth","longneck","mushroom","healer","bigmouth","mushroom","longneck","mushroom","healer","longneck"]
		for n:int in range(b.guardians.filter(func(g):return g.hp>0).size(),3+wi*2):
			var placed:=false
			for actor:String in [kinds[n%kinds.size()],"longneck","mushroom","bigmouth","healer"]:
				if not m.can_recruit(actor) or actor not in m.state.profile.unlocked or int(m.definition(actor).cost)>b.food:continue
				var pad:=Policy.score_pad(m,actor,strategy,wi)
				if pad>=0 and m.place(actor,pad):
					w.actions.append(["recruit",actor,m.m1_layout().pad_to_cell[pad],b.food]);placed=true;break
			if not placed:break
		if wi>0:
			for g:Dictionary in b.guardians:
				if g.hp>0 and m.eligible(g) and m.train(m.quote(g.id)):w.actions.append(["evolve",g.actor,g.id,m.tier(g.id),b.food]);break
		v.rebuild();await t.frames(2)
		if wi==5 and is_instance_valid(v.boss_alert):
			await t.frames(8)
			t.verify(v.boss_alert.alert_history.size()==2 and v.boss_alert.alert_history[1].key=="imminent","boss-wave prep imminent orchard alert fired once")
			await picture(t,"01b-alert-imminent-w6",notes,{"alert":v.boss_alert.active_alert.duplicate(true)})
			if v.v5_visual:await larger_alert(t,"imminent")
		var queued:Array=m.wave_queue()
		var expected_boss:int=1 if wi==5 else 0
		t.verify(queued.size()>=15 and queued.filter(func(ev):return ev.get("boss",false)).size()==expected_boss,"native W%d inventory and boss position"%(wi+1))
		var ok:bool=m.start_wave()
		t.verify(ok,"normal formation starts W%d"%(wi+1))
		if not ok:break
		if wi==5 and is_instance_valid(v.boss_alert):
			await t.frames(3)
			t.verify(v.boss_alert.active_alert.is_empty(),"entering W6 battle auto-clears boss alert banner")
		v.update_entry_light(0.0)
		if wi==6:
			reached_cleanup=true
			await picture(t,"09-cleanup-w7",notes,{"boss_defeated":b.goal.boss_defeated,"queued":queued.size(),"new_boss":expected_boss})
		var before_events:int=b.report.mechanics.size()
		var natural_steps:=0
		for k:int in range(8000):
			if b.phase!="battle":break
			natural_steps+=1
			if m.order=="" and k%40==0:
				for key:String in ["box","hay","vault"]:
					if m.left.get(key,0)>0 and m.command_box(b.id,b.wave,key):break
			if wi==5:
				var count:Dictionary=v.boss_entry_countdown(b,v.boss_arrivals)
				if not count.is_empty():
					var secs:=int(count.seconds)
					if secs in [5,2] and not notes.has("02-countdown-"+str(secs)):
						t.verify(count.lane==spec.boss_lane,"visible countdown follows actual boss entrance")
						await picture(t,"02-countdown-"+str(secs),notes,count)
			var stamp:int=b.tick;m.events.clear();m.tick()
			if wi==5 and b.phase=="battle":
				for e:Dictionary in b.enemies:
					if not e.has("boss"):continue
					seen_w6_boss_id=int(e.id)
					if not notes.has("03-boss-enter"):
						t.verify(e.boss.id=="lantern_warden" and e.lane==spec.boss_lane and v.boss_entry_countdown(b,v.boss_arrivals).is_empty(),"real W6 native Lantern Warden now on the mapped route; arrival countdown clears")
						app.dispatch_battle_events(wi,stamp)
						await picture(t,"03-boss-enter",notes,boss_snapshot(e))
					var state:Dictionary=e.boss
					if int(state.warning_until)>b.tick:
						var tag:="04-warning-phase-"+str(state.phase)
						if not notes.has(tag):
							app.dispatch_battle_events(wi,stamp)
							await picture(t,tag,notes,boss_snapshot(e))
					elif int(state.active_until)>b.tick:
						var tag:="05-exposure-phase-"+str(state.phase)
						if not notes.has(tag):
							await picture(t,tag,notes,boss_snapshot(e))
					if int(state.phase)==2 and not notes.has("06-boss-phase-two"):
						await picture(t,"06-boss-phase-two",notes,boss_snapshot(e))
				if b.goal.boss_defeated and not notes.has("07-boss-down"):
					app.dispatch_battle_events(wi,stamp)
					await picture(t,"07-boss-down",notes,{"entered_id":seen_w6_boss_id,"defeated":true,"ordinary_remaining":b.enemies.size()})
			if k%160==0:await t.frames(1)
		t.verify(natural_steps<8000,"bounded actual W%d"%(wi+1))
		w.steps=natural_steps;w.mechanics=b.report.mechanics.slice(before_events).duplicate(true)
		w.cards=Policy.cards(t,m,strategy);b=m.state.battle
		if b.phase=="goal":Policy.tend(m,wi,strategy,w.actions);m.complete_goal()
		w.hp=b.hp;w.food=b.food;w.boss_defeated=b.goal.boss_defeated;w.outcome=b.phase;waves.append(w)
		if wi==5:
			await picture(t,"08-boss-wave-end",notes,{"boss_defeated":b.goal.boss_defeated,"next_wave":b.wave+1,"terminal":b.phase})
			t.verify(not b.goal.boss_defeated or b.phase!="victory","W6 boss death cannot settle early")
	b=m.state.battle;var terminal:String=b.phase;var hp:int=b.hp
	var recorded:Array=b.report.mechanics.filter(func(ev):return str(ev.kind).begins_with("boss_"))
	var counts:Dictionary={}
	for e:Dictionary in recorded:counts[e.kind]=int(counts.get(e.kind,0))+1
	t.verify(terminal in ["victory","defeat"],"normal-economy special replay reaches real outcome")
	if reached_cleanup:t.verify(not m.level().waves[6].spawns.any(func(s):return s.get("boss",false)),"actual final W7 is ordinary cleanup")
	if terminal=="victory":
		t.verify(reached_cleanup and bool(b.goal.boss_defeated) and counts.get("boss_enter",0)==1 and counts.get("boss_defeated",0)==1,"boss entry and death once; seven waves before victory")
	if terminal in ["victory","defeat"]:
		app.show_result();await t.frames(5);await t.shot("q08-10-result")
	var alert_log:Array=v.boss_alert.alert_history.duplicate(true) if is_instance_valid(v.boss_alert) else []
	var previous_battle_id:String=str(b.id)
	if terminal=="defeat":
		t.verify(m.restart_campaign(),"real loss retry from native state")
		b=m.state.battle
		defeat_retry={"phase":b.phase,"wave":b.wave,"food":b.food,"guardians":b.guardians.size(),"boss_defeated":b.goal.boss_defeated}
		t.verify(b.phase=="prep" and b.wave==0 and b.guardians.is_empty() and not b.goal.boss_defeated,"retry does not keep defeated boss state")
	if v.v5_visual and terminal in ["defeat","victory"]:
		if terminal=="victory":t.verify(m.restart_campaign(),"re-open won map for a fresh boss warning")
		app.close_modal();v.rebuild();await t.frames(5)
		var reboot=v.boss_alert
		t.verify(str(m.state.battle.id)!=previous_battle_id and is_instance_valid(reboot) and reboot.active_alert.get("key","")=="first" and reboot.alert_history.size()==1,"fresh run gets one new first-wave alert")
		# If the natural replay actually lost early, keep that result. Exercise
		# the second *UI* receipt separately, never turn it into a fake win.
		if is_instance_valid(reboot) and not notes.has("01b-alert-imminent-w6"):
			var actual_wave:int=int(reboot.active_alert.wave)
			preload("res://tests/m45_qualification.gd").selected_wave_boundary(m,actual_wave-1)
			v.rebuild();await t.frames(8)
			var fixture=v.boss_alert
			t.verify(is_instance_valid(fixture) and fixture.active_alert.get("key","")=="imminent" and fixture.alert_history.size()==2,"controlled replay: actual boss-wave prep warning")
			await t.shot("q08-imminent-controlled-only")
			await larger_alert(t,"imminent-controlled-only")
			t.observations.append({"only_ui_fixture":true,"warning_wave":actual_wave,"natural_outcome":terminal,"natural_boss_wave_notice":false})
	t.observations.append({"q08_special":"normal starting economy; actual model and viewport; model accelerated between captured native frames; no forced boss state","strategy":strategy,"boss_hp":int(b.mechanics.boss.hp),"boss_speed_scale":float(m.trial_boss_speed_scale),"boss_alerts":alert_log,"frames":notes,"waves":waves,"boss_mechanics":recorded,"boss_counts":counts,"result":terminal,"hp":hp,"retry":defeat_retry,"phase2_observed":notes.has("06-boss-phase-two"),"phase2_warning_observed":notes.has("04-warning-phase-2"),"phase2_exposure_observed":notes.has("05-exposure-phase-2"),"cleanup_observed":reached_cleanup})


static func larger_alert(t,key:String)->void:
	var original:Vector2i=t.root.size
	t.root.size=Vector2i(1600,900)
	await t.frames(3)
	await t.shot("q08-alert-"+key+"-large")
	var v=t.app.main_view
	var note=v.boss_alert
	var measured:Vector2i=t.root.size
	var live:bool=is_instance_valid(note) and not note.active_alert.is_empty()
	t.observations.append({"alert_large":key,"requested":[1600,900],"actual":[measured.x,measured.y],"active":live})
	t.verify(measured.x>1280 and measured.y>720 and live,"larger live boss warning "+key)
	t.root.size=original
	await t.frames(3)
