extends RefCounted
# A legal but deliberately ineffective position lets the authored wave leak.
static func run(t)->void:
	var app=t.app
	var m=app.model
	var v=app.main_view
	var b:Dictionary=m.state.battle
	var guide=app.field_guide
	var rules=preload("res://scripts/garden_guard/s5_onboarding.gd")
	var pad:=-1
	for i in m.map_data().pads.size():
		if m.placement_error("bigmouth",i).is_empty() and is_inf(rules.contact(m.map_data().paths[0],m.pad_position(i),94)):
			pad=i;break
	if pad<0:t.verify(false,"no legal off-route spot");return
	for btn in v.guard_buttons:
		if btn.actor_id=="bigmouth":await t.click_control(btn)
	await t.click_point(v.board.get_global_transform_with_canvas()*m.pad_position(pad))
	var before:int=b.hp
	await t.click_control(v.start)
	for step in 160:
		if not guide.warehouse_hold.is_empty() or b.phase!="battle":break
		if guide.owns_encounter_pause():await t.click_control(guide.encounter_ok)
		elif not app.paused:
			for j in 12:
				if not app.combat_step() or app.paused:break
		await t.frames(2)
	var at:int=b.tick
	var hp:int=b.hp
	await t.frames(10)
	await t.shot("warehouse-real-hit")
	t.verify(guide.is_visible_in_tree() and guide.modulate.a>.95,"readable warehouse prompt")
	t.verify(not b.report.leaks.is_empty() and at==b.report.leaks[0].tick+1,"no extra simulation tick after loss")
	t.verify(guide.current=="warehouse" and b.leaks==1 and app.paused and b.tick==at and hp==before-int(b.report.leaks[0].amount) and b.hp==hp,"one actual loss and frozen tick")
	t.opening.leak={"pad":pad,"before":before,"after":hp,"at":at,"events":b.report.leaks.duplicate(true)}
	await t.click_control(guide.close_button)
	await t.frames(5)
	t.verify(not app.paused and guide.current!="warehouse" and b.tick>at and b.hp==hp,"acknowledgement resumes once")
	t.opening.leak.resumed=b.tick
