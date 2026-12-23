extends RefCounted
## Real viewport clicks on the same scene as the independent first-batch launcher.
const G = preload("res://tests/m1_g134_gallery.gd")
const Store = preload("res://tests/m3_play_gallery.gd")

static func cleared(t,label:String)->void:
	var v=t.app.main_view
	t.verify(v.m3_inspect_id<0 and is_zero_approx(v.m3_inspect_radius),label)

static func showing(t,id:int,label:String)->void:
	var m=t.app.model;var v=t.app.main_view;var u:Dictionary=m.unit(id)
	t.verify(not u.is_empty() and v.m3_inspect_id==id and v.m3_inspect_center.is_equal_approx(m.pad_position(u.pad)) and is_equal_approx(v.m3_inspect_radius,float(m.guardian_stats(u).radius)),label+" · instance, pad and effective radius")
	t.verify(not is_instance_valid(v.guard_tip) and v.selected_guard_id<0 and v.selected.is_empty() and not v.m1_grid_visible(),label+" · read only, no card/grid/relocation")

static func run(t)->void:
	var m=t.app.model;var v=t.app.main_view;var b:Dictionary=m.state.battle;var lay:Dictionary=m.m1_layout()
	t.verify(b.phase=="prep","real sample and natural prep")
	if not ("m3_inspect_id" in v):t.verify(false,"feedback-specific view implementation missing");return
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var hi:int=lay.highground_cell;var near:=-1
	for k:int in [hi-15,hi+15,hi-1,hi+1]:
		if m.m1_cell_state(k)=="free" and G.p(k).distance_to(G.p(hi))<=56.1:near=k;break
	var a:int=await Store.buy(t,"longneck",hi)
	var d:int=await Store.buy(t,"longneck",near) if near>=0 else -1
	if a<0 or d<0:t.verify(false,"two naturally paid neighbouring longnecks");return
	var ah:float=m.guardian_stats(m.unit(a)).radius;var dh:float=m.guardian_stats(m.unit(d)).radius
	t.verify(is_equal_approx(ah-dh,32.0 if "highground" in m.level().enabled_terrain else 0.0),"same actor effective range follows this map highground rule")
	var saved_food:int=b.food
	for item:Array in [[hi,a],[near,d],[hi,a]]:
		await G.tap(t,item[0]);showing(t,item[1],"left actual foot "+str(item[0]))
	t.verify(b.food==saved_food and b.guardians.size()==2,"inspection did not spend or recruit")
	await t.shot("01-prep-highground-ring")
	await G.tap(t,near,MOUSE_BUTTON_RIGHT)
	t.verify(is_instance_valid(v.guard_tip) and v.guard_tip.get_meta("m2_guard_id",-1)==d,"right adjacent actual foot opens correct instance card")
	cleared(t,"right inspection removes old ring");await t.shot("02-right-card")
	var accessible:bool=is_instance_valid(v.guard_tip) and not v.guard_tip.get_rect().has_point(G.p(hi))
	t.verify(accessible,"adjacent foot remains outside inspection card")
	if accessible:
		await G.tap(t,hi);showing(t,a,"one left click from other guardian card")
	await G.escape(t)
	await G.tap(t,hi);await G.tap(t,Store.free_ids(m)[0]);cleared(t,"empty foot clears ring")
	await G.tap(t,near);await G.escape(t);cleared(t,"escape clears ring")
	await G.tap(t,hi);await t.click_control(v.find_child("M3PreviewSwitch",true,false));cleared(t,"map preview clears ring");v.m3_preview("scene")
	await G.tap(t,near);await G.select_guard(t,"bigmouth");cleared(t,"recruit picker clears ring");await G.escape(t)
	if lay.sample!="S0":
		await G.tap(t,hi);showing(t,a,"post-picker")
		await t.click_control(v.start);await G.tap(t,near);showing(t,d,"live battle foot")
		t.verify(m.restart_campaign(),"restart on same sample");v.rebuild();await t.frames(4);cleared(t,"restart clears prior instance")
		return
	var seal:int=lay.seals[0];var bank:int=b.food
	await G.tap(t,hi);await G.tap(t,seal);cleared(t,"seal single-click not swallowed");t.verify(b.food==bank and m.m1_cell_state(seal)=="sealed","single seal only explains")
	await G.tail(t,seal);t.verify(b.food==bank-2 and m.m1_cell_state(seal)=="free","real seal double-click still costs exactly two")
	var skill:="bean_bomb"
	if skill not in m.state.profile.tools or not m.tool_open(skill):skill="whistle_focus"
	t.verify(m.equip_tools([skill,""]),"legally equip an unlocked skill before battle")
	await G.tap(t,hi);await t.click_control(v.start)
	t.verify(b.phase=="battle","real start button")
	await G.tap(t,near);showing(t,d,"in combat")
	await t.shot("03-battle-ring")
	var box:=""
	for k in lay.boxes:
		if m.covers(m.unit(a),k) or m.covers(m.unit(d),k):box=k;break
	if box!="":
		await G.tap(t,lay.boxes[box]);t.verify(m.order==box,"legitimate treasure order through real left click");cleared(t,"treasure click removed old ring")
	else:t.verify(false,"test needs reachable, unbroken treasure")
	t.app.use_tool_slot(0)
	t.verify(t.app.skill_aim_active(),"real active skill enters aim")
	var prior:int=b.commands_left
	await G.tap(t,hi);cleared(t,"left during aiming does not inspect guard")
	t.verify(not is_instance_valid(v.guard_tip) and (t.app.skill_aim_active() or b.commands_left==prior-1),"skill input retains control or consumes its real charge")
	t.app.cancel_aim()
	await G.tap(t,hi,MOUSE_BUTTON_RIGHT)
	t.verify(is_instance_valid(v.guard_tip) and v.guard_tip.get_meta("m2_guard_id",-1)==a,"combat right opens correct card")
	t.observations.append({"highground_cell":hi,"normal_cell":near,"highground_range":ah,"normal_range":dh,"treasure":box,"skill":skill,"phase":b.phase})
