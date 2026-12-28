extends RefCounted
## Controlled native UI fixture, not a normal-budget victory, not human QA.
## Same G143/two actors/receipt/foot in both M8 and M9. Engine started only by
## the single-instance isolated launcher. Progress in the player's save untouched.
const Grid=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")

static func run(t)->void:
	if DisplayServer.get_name()=="headless":
		t.verify(false,"card evidence requires native screen");return
	var app=t.app;var m=app.model;var v=app.main_view;var b:Dictionary=m.state.battle
	var nine:bool=m.has_method("m9_active") and m.m9_active()
	var version:="M9" if nine else "M8"
	if not m.m8_enabled or not b.guardians.is_empty() or b.phase!="prep":
		t.verify(false,"needs a clean prepared M8/M9 native G143");return
	var cells:=Shop.free_ids(m)
	cells.sort_custom(func(a:int,h:int):return Grid.p(a).distance_squared_to(Vector2(410,265))<Grid.p(h).distance_squared_to(Vector2(410,265)))
	var owned:Array=[]
	for actor in ["bigmouth","healer"]:
		for cell:int in cells:
			if cell not in owned and m.place(actor,m.m1_layout().cell_to_pad[cell]):
				owned.append(cell);break
	if owned.size()!=2:
		t.verify(false,"two normally recruited selectable guards");return
	var g:Dictionary=b.guardians[0];var other:Dictionary=b.guardians[1]
	m.chosen_routes[g.actor]="bigmouth_bump"
	m.chosen_routes[other.actor]="healer_relay"
	# Fixed inspector state, including the unaffordable case, is deliberate.
	b.food=12
	app.refresh_active_views();app.clear_notice();await t.frames(6)
	await Grid.tap(t,owned[0],MOUSE_BUTTON_LEFT)
	t.verify(v.m3_inspect_id==g.id and is_equal_approx(v.m3_inspect_radius,float(m.guardian_stats(g).radius)),"left uses genuine instance radius")
	await Grid.tap(t,owned[0],MOUSE_BUTTON_RIGHT)
	if not is_instance_valid(v.guard_tip):t.verify(false,"right click opened real card");return
	await t.shot(version+"-card-basic")
	if not nine:
		t.verify(v.guard_tip.get_meta("m9_card",false)==false,"M8 retains its old property card")
		t.observations.append({"native_card_version":"M8","controlled":true,"size":str(v.guard_tip.size)})
		return
	var card:Control=v.guard_tip
	var original_point=Grid.at(t,Grid.p(owned[0]))
	t.verify(card.get_meta("m2_guard_id")==g.id and card.find_child("GuardPortrait",true,false).texture!=null,"true identity plus portrait")
	t.verify(card.find_child("Stat0",true,false).text=="%d/%d"%[g.hp,m.guardian_stats(g).hp],"live HP; not base definition")
	t.verify(card.find_child("EvolutionQuote",true,false).text==preload("res://tests/m9_guard_card_data.gd").gains(m,g,0),"quote uses placed guardian at its current cell")
	var prect:=card.get_rect()
	var outside:Vector2=v.start.get_global_transform_with_canvas()*(v.start.size*.5)
	await t.click_point(outside);await t.frames(3)
	t.verify(not is_instance_valid(v.guard_tip) and b.phase=="prep","outside start click dismisses without starting battle")
	await t.click_point(original_point,MOUSE_BUTTON_RIGHT);await t.frames(3)
	if not is_instance_valid(v.guard_tip):t.verify(false,"reopen for budget check");return
	b.food=3;v.guard_tip.refresh();await t.frames(2)
	var buy:Button=v.guard_tip.find_child("Train",true,false)
	t.verify(buy.disabled and "1" in buy.text and m.tier(g.id)==0,"shows exact shortfall; zero debit")
	await t.click_control(buy);await t.shot("M9-card-short-one")
	t.verify(is_instance_valid(v.guard_tip) and b.food==3 and m.tier(g.id)==0,"insufficient budget keeps card; no FX or debit")
	b.food=12;v.guard_tip.refresh();await t.frames(2)
	await t.click_control(buy);await t.frames(2)
	t.verify(not is_instance_valid(v.guard_tip) and m.tier(g.id)==1 and b.food==8,"first purchase closes immediately exactly once")
	await t.create_timer(.48).timeout
	await t.click_point(original_point,MOUSE_BUTTON_RIGHT);await t.frames(4)
	if not is_instance_valid(v.guard_tip):t.verify(false,"reopen after first payment");return
	t.verify(v.guard_tip.find_child("CurrentEffect",true,false).text.contains(str(m.route_info("bigmouth_bump").up)),"first tier has its own current skill")
	await t.shot("M9-card-stage-one")
	await t.click_control(v.guard_tip.find_child("Train",true,false));await t.frames(2)
	t.verify(not is_instance_valid(v.guard_tip) and m.tier(g.id)==2 and b.food==4,"second purchase closes; no auto reopen")
	await t.create_timer(.48).timeout
	await t.click_point(original_point,MOUSE_BUTTON_RIGHT);await t.frames(4)
	if not is_instance_valid(v.guard_tip):t.verify(false,"reopen fully evolved guardian");return
	t.verify(v.guard_tip.find_child("Train",true,false)==null and is_instance_valid(v.guard_tip.find_child("EvolutionComplete",true,false)),"full stage is not purchasable")
	await t.shot("M9-card-complete")
	var state:Array=[b.food,b.guardians.size()]
	var button:Button=v.guard_tip.find_child("Recall",true,false)
	await t.click_control(button)
	t.verify([b.food,b.guardians.size()]==state and button.text=="确认撤回？","first recall click is harmless")
	await t.click_point(outside,MOUSE_BUTTON_RIGHT);await t.frames(3)
	t.verify(not is_instance_valid(v.guard_tip) and b.phase=="prep","right outside also dismisses without other action")
	await Grid.tap(t,owned[1],MOUSE_BUTTON_RIGHT);await t.frames(3)
	if not is_instance_valid(v.guard_tip):t.verify(false,"switching to medic opened card");return
	t.verify(v.guard_tip.get_meta("m2_guard_id")==other.id and v.guard_tip.find_child("Stat1",true,false).text==str(m.guardian_stats(other).heal),"switching instance shows real heal, not attack")
	b.food=4
	root_resize(t,Vector2i(1024,648));await t.frames(10)
	var rect:Rect2=v.guard_tip.get_rect();t.verify(Rect2(Vector2.ZERO,v.board.size).encloses(rect),"smaller window clamps card to board")
	await t.shot("M9-card-medic-smaller-window")
	root_resize(t,Vector2i(1280,720));await t.frames(4)
	t.observations.append({"native_card_version":"M9","controlled":true,"base_rect":str(prect),"small_rect":str(rect),"stage":m.tier(g.id),"tested_clicks":"left range, right card, external left/right, failed/success/terminal, recall arming","scope":"controlled UI not campaign win"})

static func root_resize(t,p:Vector2i)->void:t.root.size=p

