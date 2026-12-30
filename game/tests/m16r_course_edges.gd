extends "res://tests/m15_player_journey.gd"
## Optional second native course: one deliberate legal deviation, save/close,
## reopen only the successful temporary QA banks, then restart via real controls.

func prep_food(m,v,minimum:int)->void:
	var b:Dictionary=m.state.battle
	for i in b.plots.size():
		if b.food>=minimum:break
		if m.mature(i):
			await click_control(v.plot_buttons[i]);app.clear_notice();await frames(3)

func other_foot(m,v)->void:
	var b:Dictionary=m.state.battle
	var guide=app.field_guide
	var nominal:int=guide.m16_opening_pad(b)
	var options:Array=[]
	for pad in m.map_data().pads.size():
		if pad==nominal or not m.placement_error("bigmouth",pad).is_empty():continue
		var pt:Vector2=m.pad_position(pad)
		var radius:float=m.guardian_stats({"actor":"bigmouth","pad":pad}).radius
		if Teaching.lanes(m).all(func(l):return is_finite(Teaching.contact(m.map_data().paths[l],pt,radius))):options.append(pad)
	if not require_(nominal>=0 and not options.is_empty(),"independent real legal alternate with both-lane reach"):return
	options.sort_custom(func(a,c):return m.pad_position(a).distance_squared_to(m.pad_position(nominal))<m.pad_position(c).distance_squared_to(m.pad_position(nominal)))
	var alternate:int=options[0]
	var card:Button
	for c in v.guard_buttons:
		if c.actor_id=="bigmouth":card=c
	if not require_(card!=null and not card.disabled,"real corgi can be purchased"):return
	await click_control(card)
	await acknowledge()
	var before:int=b.food
	await click_point(v.board.get_global_transform_with_canvas()*m.pad_position(alternate))
	var live:Array=guide.m16_live(b)
	if not require_(live.size()==1 and live[0].pad==alternate and before-b.food==2,"real non-recommended foot charged exactly two"):return
	var follow:int=guide.m16_opening_pad(b)
	verify(follow>=0 and follow!=alternate,"remaining rear recommendation recalculated for actual first placement")
	opening["deviation"]={"nominal_pad":nominal,"actual_pad":alternate,"rear_pad":follow,"food_before":before,"food_after":b.food,"uid":live[0].id}

func observe_game()->void:
	var m=app.model
	if task=="course":
		if not require_(not host.had_save and host.current=="G001" and m.state.profile.coins==6000,"actual fresh profile, no stage skip or grain fixture"):return
		await course(m,app.main_view,m.state.battle)
		for i in 220:
			if host.current=="G002" and not host.loading:break
			await frames(1)
		app=host.app;m=app.model
		if not require_(host.current=="G002" and m.state.profile.cleared.filter(func(id):return str(id).begins_with("G"))==["G001"],"earned G002 from genuine G001 victory"):return
		var v=app.main_view
		await prep_food(m,v,4)
		await other_foot(m,v)
		if not failures.is_empty():return
		# Normal acknowledgement invokes the player's own persistent checkpoint.
		app.clear_notice();await acknowledge();await frames(5)
		if not require_(host.save_checkpoint(),"actual production checkpoint during G002 preparation"):return
		opening["mid_cold"]={"level":host.current,"coins":m.state.profile.coins,"cleared":m.state.profile.cleared.duplicate(),"read":m.read_lessons.duplicate(true)}
		await shot("edge-exit-after-first-paid")
	else:
		if not require_(task=="resume" and host.had_save and host.current=="G002","independent cold process resumes the genuine partial G002 account"):return
		var source:Variant=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("GG_M14_EXPECTED")))
		if not require_(source is Dictionary and source.get("complete",false) and source.get("ready",{}).has("mid_cold"),"source is the actual preceding edge run, not unrelated play"):return
		var pre:Dictionary=source.ready.mid_cold
		verify(m.state.profile.coins==pre.coins and m.state.profile.cleared==pre.cleared,"no lost/repeated global entitlement on cold reopen")
		for key in pre.read:verify(m.read_lessons.has(key),"acknowledgement survived cold reboot: "+key)
		await shot("edge-cold")
		var v=app.main_view
		await click_control(v.restart_button)
		var button=app.modal.find_child("RestartConfirm",true,false)
		if not require_(button!=null and button.is_visible_in_tree(),"normal restart confirmation is accessible"):return
		await click_control(button)
		for i in 120:
			if not host.loading and not host.app.modal_open and host.app.model.state.battle.wave==0 and host.app.model.state.battle.guardians.is_empty():break
			await frames(2)
		app=host.app;m=app.model;v=app.main_view
		var b:Dictionary=m.state.battle
		if not require_(b.level=="G002" and b.wave==0 and b.phase=="prep" and b.guardians.is_empty() and m.state.profile.coins==pre.coins,"retry clears temporary hires but not account or previous wins"):return
		await prep_food(m,v,4);await other_foot(m,v)
		if not failures.is_empty():return
		# Repeated normal input on the occupied alternate cell cannot debit again.
		var food:int=b.food
		var pos:Vector2=v.board.get_global_transform_with_canvas()*m.pad_position(opening.deviation.actual_pad)
		await click_point(pos);await click_point(pos)
		verify(b.food==food and b.guardians.size()==1,"repeated occupied-foot input after restart spent nothing")
		var rear:int=app.field_guide.m16_opening_pad(b)
		var btn:Button
		for c in v.guard_buttons:
			if c.actor_id=="bigmouth":btn=c
		if not require_(rear>=0 and btn!=null and not btn.disabled,"second paid hire remains available after deviation and restart"):return
		await click_control(btn);await acknowledge()
		await click_point(v.board.get_global_transform_with_canvas()*m.pad_position(rear))
		verify(b.guardians.size()==2 and food-b.food==2 and m.can_start(),"actual second rear hire completes restarted two-corgi formation")
		await shot("edge-cold-two-corgis")
