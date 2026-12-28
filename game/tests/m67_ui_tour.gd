extends RefCounted
## Native G-map tour. Teaching maps deliberately have no locked land or treasure;
## absence and unavailable guardian unlocks are explicit applicability, not errors.
const G=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const FarmPolicy=preload("res://tests/m32_test_policy.gd")
const Raid=preload("res://scripts/garden_guard/s7_counterraid.gd")
static func run(t)->void:
	var m=t.app.model;var v=t.app.main_view;var b:Dictionary=m.state.battle;var lay:Dictionary=m.m1_layout()
	var scope:Dictionary={"map":str(b.level),"seal":"not_configured","treasure":"not_configured","recruit":"untested","battle":"not_attempted"}
	t.opening.tour=scope
	await t.shot("01-start")
	var toggle:Control=v.find_child("M3PreviewSwitch",true,false)
	if not is_instance_valid(toggle):t.verify(false,"actual native preview switch");return
	for mode:String in ["paths","occupancy","range","scene"]:
		await t.click_control(toggle)
		t.verify(v.preview_mode==mode,"actual native "+mode)
		if mode!="scene":await t.shot("02-"+mode)
	for i:int in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var unit:Dictionary={}
	var key:=""
	var ranked:=-INF
	if not lay.boxes.is_empty():
		scope.treasure="no_legal_affordable_ranged_opening"
		for actor:String in ["longneck","mushroom","deepseek","claude"]:
			if not m.can_recruit(actor) or b.food<int(m.definition(actor).cost):continue
			for cell:int in Shop.free_ids(m):
				var pad:int=lay.cell_to_pad[cell]
				if not m.placement_error(actor,pad).is_empty():continue
				var radius:float=m.guardian_stats({"actor":actor,"id":-1,"pad":pad}).radius
				var pos:=G.p(cell)
				for box:String in lay.boxes:
					if not m.points.has(box) or pos.distance_to(m.points[box])>radius-7:continue
					var rank:float=radius-pos.distance_to(m.points[box])-float(m.definition(actor).cost)*2.0
					if rank>ranked:ranked=rank;key=box;unit={"actor":actor,"cell":cell}
	if unit.is_empty():
		for actor:String in ["bigmouth","longneck","mushroom","deepseek","claude"]:
			if not m.can_recruit(actor) or b.food<int(m.definition(actor).cost):continue
			var place:=FarmPolicy.score_pad(m,actor,"spread",0)
			if place>=0:unit={"actor":actor,"cell":lay.pad_to_cell[place]};break
	if unit.is_empty():t.verify(false,"normal opening lacks actual legal purchase");return
	var id:=await Shop.buy(t,unit.actor,unit.cell)
	if id<0:return
	scope.recruit=unit.duplicate(true)
	await G.tap(t,int(unit.cell))
	t.verify(v.m3_inspect_id==id and v.m3_inspect_radius>0,"actual left-foot range")
	await t.shot("05-range")
	await G.tap(t,int(unit.cell),MOUSE_BUTTON_RIGHT)
	t.verify(is_instance_valid(v.guard_tip) and v.guard_tip.visible,"actual right attribute card")
	await t.shot("06-guard")
	if m.m67_active():
		var paid:int=b.food
		for mouse in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			if mouse==MOUSE_BUTTON_RIGHT:await G.tap(t,int(unit.cell),MOUSE_BUTTON_RIGHT)
			t.verify(is_instance_valid(v.guard_tip),"card open before outside click")
			var plot:Control=v.plot_buttons[0]
			await t.click_point(plot.get_global_transform_with_canvas()*(plot.size*.5),mouse)
			t.verify(not is_instance_valid(v.guard_tip) and not t.app.modal_open and paid==b.food and b.guardians.size()==1,"consume outside click "+str(mouse))
	else:v.close_guard_tip()
	if not lay.seals.is_empty():
		scope.seal="not_tested_remaining_opening_food_below_2"
		if b.food>=2:
			var cell:int=lay.seals.front();var before:int=b.food
			await G.tap(t,cell);await t.shot("03-sealed");await G.tail(t,cell)
			var ok:bool=m.m1_cell_state(cell)=="free" and before-int(b.food)==2
			t.verify(ok,"actual paid 2-grain double click")
			scope.seal="opened" if ok else "failed"
			await t.shot("04-opened")
	if key.is_empty():return
	await G.tap(t,int(lay.boxes[key]));await t.shot("07-treasure-inspect")
	if Raid.awaiting(b):
		scope.battle="not_attempted_unselected_counterraid"
		scope.treasure="inspected_requires_real_counterraid_choice"
		return
	await t.click_control(v.start)
	if b.phase!="battle":
		t.verify(false,"real battle start");return
	var hp:int=m.left[key]
	# Pause on introductory enemy cards, rather than consuming the prompt while
	# model ticks run. The dedicated tutorial suite tests the prompt separately.
	await G.tap(t,int(lay.boxes[key]))
	var end:=Time.get_ticks_msec()+9000
	while Time.get_ticks_msec()<end and b.phase=="battle" and int(m.left[key])==hp:
		if t.app.field_guide.owns_encounter_pause():
			await t.click_control(t.app.field_guide.encounter_ok)
		if m.order.is_empty():await G.tap(t,int(lay.boxes[key]))
		await t.frames(3)
	var hit:bool=int(m.left[key])<hp
	t.verify(hit,"actual in-range treasure command and hit")
	scope.battle="started";scope.treasure="hit" if hit else "failed_to_hit"
	t.observations.append({"treasure":key,"foot":unit.cell,"hp_before":hp,"actual_hp":m.left[key],"wave":b.wave+1,"tick":b.tick})
	await t.shot("08-treasure-hit")
	var ink:Control=v.board.find_child("ReworkTreasure",true,false) as Control
	if ink!=null:
		var deadline:int=ink.until
		var order:String=m.order
		while Time.get_ticks_msec()<deadline+150:await t.frames(2)
		t.verify(ink.until==deadline and not ink.old_caption,"hover and hits do not extend caption")
		t.verify(m.order==order or m.left[key]<=0,"dismissal preserves focus until destruction")
		t.opening.tour.expiry={"deadline":deadline,"at":Time.get_ticks_msec(),"order":m.order,"hp":m.left[key]}
		await t.shot("09-treasure-expired")
