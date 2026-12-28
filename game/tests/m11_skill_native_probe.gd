extends RefCounted
## Genuine pointer, key and menu input through the native M11 app.
## Controlled setup changes grain, talent context, wounds and remaining queue.
## This is UI/transaction verification, not a normal-grain or human playtest.
const NativeKeys=preload("res://tests/m67_guide_probe.gd")

static func by_text(node:Node,copy:String)->Button:
	if node is Button and node.text==copy and node.is_visible_in_tree():return node
	for child in node.get_children():
		var button:=by_text(child,copy)
		if is_instance_valid(button):return button
	return null

static func named(t,root:Node,id:String)->bool:
	var button:Control=root.find_child(id,true,false)
	t.verify(is_instance_valid(button) and button.is_visible_in_tree(),"native clickable "+id)
	if not is_instance_valid(button) or not button.is_visible_in_tree():return false
	if button is Button and button.disabled:return false
	await t.click_control(button)
	return true

static func close(t)->void:
	if t.app.modal_open:await NativeKeys.key(t,KEY_ESCAPE)
	await t.frames(3)

static func prep_slot(t,slot:int,id:String)->bool:
	var app=t.app
	var b:Dictionary=app.model.state.battle
	if app.modal_open:await close(t)
	if b.phase!="prep":return false
	# Q/W acts on a genuine native slot, even if the current slot is empty.
	await NativeKeys.key(t,KEY_Q if slot==0 else KEY_W)
	t.verify(app.modal_open and app.modal.find_child("BattleSkillConfig",true,false)!=null,"real prep shortcut opens corresponding skill menu")
	if not app.modal_open:return false
	if b.tools[slot]!=id:
		if id.is_empty():
			var clear:=by_text(app.modal,"清空当前槽")
			t.verify(is_instance_valid(clear),"real clear slot button")
			if not is_instance_valid(clear):return false
			await t.click_control(clear)
		elif not await named(t,app.modal,"Equip_"+id):return false
	await close(t)
	t.verify(str(b.tools[slot])==id,"real slot assignment "+str(slot)+" "+id)
	return b.tools[slot]==id

static func field_point(t,p:Vector2)->Vector2:
	return t.app.main_view.board.get_global_transform_with_canvas()*p

static func receipt(b:Dictionary)->Array:
	return [int(b.food),b.tool_events.duplicate(),b.report.commands.duplicate(true)]

static func run(t)->void:
	var app=t.app
	var m=app.model
	var b:Dictionary=m.state.battle
	if not m.has_method("m11_active") or not m.m11_active() or b.level!="G291" or b.phase!="prep":
		t.verify(false,"native G291 M11 prep required");return
	# Explicit disposable visual fixture, not a profile purchase or a win.
	if "commands" not in b.tree:b.tree.append("commands")
	b.food=12
	var pad:=-1
	for i in m.map_data().pads.size():
		if m.placement_error("bigmouth",i).is_empty() and Rect2(120,110,720,320).has_point(m.pad_position(i)):
			pad=i;break
	if pad<0 or not m.place("bigmouth",pad):
		t.verify(false,"controlled guard at safe visible native foot");return
	var g:Dictionary=b.guardians.back()
	var at:Vector2=m.pad_position(g.pad)
	app.refresh_active_views();await t.frames(3)
	if not await prep_slot(t,0,"whistle_focus") or not await prep_slot(t,1,"radish_aid"):return
	# The real start/Space pause controls are used, not direct paused writes.
	await t.click_control(app.main_view.start)
	t.verify(b.phase=="battle","native battle start")
	if b.phase!="battle":return
	if not app.paused:await NativeKeys.key(t,KEY_SPACE)
	t.verify(app.paused,"native Space toggled pause")
	var frozen_tick:int=b.tick
	await t.frames(8)
	t.verify(b.tick==frozen_tick,"paused battle tick stays fixed")
	b.food=1;g.hp=1
	app.refresh_active_views();await t.frames(3)
	var initial:=receipt(b)
	await NativeKeys.key(t,KEY_W)
	t.verify(app.aim_tool=="radish_aid","one grain first-discount aiming allowed")
	if app.aim_tool!="radish_aid":return
	# Select the farthest safe field point from the only controlled guard.
	var invalid:=Vector2(740,420) if at.distance_to(Vector2(740,420))>at.distance_to(Vector2(150,140)) else Vector2(150,140)
	await t.click_point(field_point(t,invalid))
	t.verify(app.aim_tool=="radish_aid" and receipt(b)==initial,"invalid mouse target preserves discount and aim")
	await t.click_point(field_point(t,invalid),MOUSE_BUTTON_RIGHT)
	t.verify(app.aim_tool.is_empty() and receipt(b)==initial,"actual right click cancels without payment")
	await NativeKeys.key(t,KEY_W);await NativeKeys.key(t,KEY_ESCAPE)
	t.verify(app.aim_tool.is_empty() and receipt(b)==initial,"actual Esc cancels without payment or discount")
	# Closing the actual loadout menu during combat must not debit or admit edits.
	await named(t,app.main_view,"ActiveSkillsButton")
	var slot_button:Button=app.modal.find_child("EquipSlot_Q",true,false)
	t.verify(app.modal_open and is_instance_valid(slot_button) and slot_button.disabled,"combat loadout menu read only")
	await close(t)
	t.verify(receipt(b)==initial,"closing battle skill menu is free")
	# Click real W HUD then visible wounded foot. The business cast must cost 1.
	await t.click_control(app.main_view.tool_buttons[1])
	t.verify(app.aim_tool=="radish_aid","real skill button starts discounted aim")
	await t.shot("m11_skill_native_first_quote")
	await t.click_point(field_point(t,at))
	t.verify(app.aim_tool.is_empty() and b.food==0 and b.tool_events.size()==1 and b.report.commands.back().get("grain_paid",-1)==1,"real wounded-target cast paid exactly first grain")
	await t.shot("m11_skill_native_first_receipt")
	var single:=receipt(b)
	await t.click_point(field_point(t,at))
	t.verify(app.aim_tool.is_empty() and receipt(b)==single,"immediate repeated field click is not a second cast")
	b.food=1;g.hp=1;app.refresh_active_views()
	await NativeKeys.key(t,KEY_W)
	t.verify(app.aim_tool.is_empty() and b.food==1 and b.tool_events.size()==1,"consumed first use: one grain cannot re-aim")
	# Two more actual paid mouse casts in the same paused wave.
	b.food=4;app.refresh_active_views()
	for i in 2:
		g.hp=1
		app.refresh_active_views()
		await NativeKeys.key(t,KEY_W)
		t.verify(app.aim_tool=="radish_aid","repeat cast "+str(i)+" remains available without charges")
		await t.click_point(field_point(t,at))
		t.verify(app.aim_tool.is_empty() and b.food==2-2*i and b.tool_events.size()==2+i and b.report.commands.back().get("grain_paid",-1)==2,"repeat actual mouse cast paid once "+str(i))
	t.verify(app.paused and b.tick==frozen_tick,"successful cast while paused does not advance time")
	await NativeKeys.key(t,KEY_SPACE)
	var before_resume:int=b.tick
	await t.frames(12)
	t.verify(not app.paused and b.tick>before_resume,"real Space resumes simulation")
	if not app.paused:await NativeKeys.key(t,KEY_SPACE)
	# Advance through the real next-wave transition; draining the queue is an
	# explicit synthetic setup rather than a pretend victory.
	var successful:Array=b.tool_events.duplicate()
	b.enemies.clear();b.spawn_cursor=m.wave_queue().size()
	var old_wave:int=b.wave
	m.finish_wave()
	app.refresh_active_views()
	await t.frames(3)
	t.verify(b.wave==old_wave+1 and b.tool_events==successful and m.active_skill_food_cost()==2,"real next-wave boundary keeps consumed discount")
	for i in 4:
		if b.phase!="reward":break
		if not app.modal_open:await NativeKeys.key(t,KEY_SPACE)
		if not app.modal_open:break
		await t.create_timer(.45).timeout
		if app.reward_buttons.is_empty():break
		await t.click_control(app.reward_buttons[0]);await t.frames(6)
	t.verify(b.phase=="prep","native reward resolved into next prep")
	if b.phase!="prep":return
	await close(t)
	var retained_food:int=b.food
	if not await prep_slot(t,0,"radish_aid") or not await prep_slot(t,1,"whistle_focus"):return
	if not await prep_slot(t,0,"") or not await prep_slot(t,1,""):return
	t.verify(b.tools==["",""] and b.food==retained_food and b.tool_events==successful,"next prep real swapped and emptied slots, no debit")
	await NativeKeys.key(t,KEY_Q)
	t.verify(app.modal_open,"Q on actual empty slot still reaches prep menu")
	await t.shot("m11_skill_native_later_prep")
	await close(t)
	t.opening["m11_skill_native"]={"scope":"controlled native input; synthetic grain, talent, wounds and drained queue; not a played win or owner QA","commands":b.report.commands.duplicate(true),"wave":int(b.wave),"food":int(b.food),"tools":b.tools.duplicate(),"paused_tick":frozen_tick,"resumed_tick":before_resume}

